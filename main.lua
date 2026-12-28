-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Plugin class: menu, gesture action, page counting, sleep screen and lock-screen wake-up.

local ConfirmBox = require("ui/widget/confirmbox")
local DataStorage = require("datastorage")
local Device = require("device")
local Dispatcher = require("dispatcher")
local ImageWidget = require("ui/widget/imagewidget")
local InfoMessage = require("ui/widget/infomessage")
local LuaSettings = require("luasettings")
local Screensaver = require("ui/screensaver")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local Game = require("mfp_game")
local I18n = require("mfp_i18n")
local MenuPatch = require("mfp_menu_patch")
local Monsters = require("mfp_monsters")
local Pages = require("mfp_pages")
local Cycle = require("mfp_cycle")
local Scheduler = require("mfp_scheduler")
local Settings = require("mfp_settings")
local Wakeup = require("mfp_wakeup")
local Album = require("mfp_album")
local Starter = require("mfp_starter")
local Status = require("mfp_status")
local View = require("mfp_view")

local tr = I18n.tr

local USER_FOLDER = DataStorage:getDataDir() .. "/myfriendpet"
local KEY_CARE_MODE = "myfriendpet_care_mode"

-- Shared between the file manager and the reader.
local config, pet, catalog
local plugin_dir  -- set by init, used by getStatus to load the catalog
local getStatus   -- defined after loadConfig

local function careMode() return G_reader_settings:isTrue(KEY_CARE_MODE) end

-- Lock-screen refresh.
local photo      -- monster image sent to the sleep screen
local frame = 1
local settings, scheduler -- built once by build(), shared by every plugin instance
local active     -- the plugin instance that owns the pending wake-up
-- Wake-cycle runners, defined after MyFriendPet:takePhoto.
local runCycle, runCycleWhenClosed

-- Seconds to wait after painting before suspending again, so the e-ink panel
-- finishes refreshing and the frame stays on screen while asleep.
local SETTLE_SECONDS = 5
-- After an RTC wake-up KOReader closes the old sleep screen 1 to 2 seconds
-- later. An image drawn before that lands on the old widget and is closed with
-- it. The cycle polls every second, at most this many times, for it to close.
local CLOSE_POLL_SECONDS = 1
local CLOSE_POLL_LIMIT = 10

-- Log helpers. A failing log call must never break the caller.
local function info(msg)
    pcall(function() logger.info("MyFriend.PET: " .. tostring(msg)) end)
end

local function warn(msg)
    pcall(function() logger.warn("MyFriend.PET: " .. tostring(msg)) end)
end

-- Runs fn(...) and logs a failure instead of raising it. Every event handler
-- goes through this: an uncaught error in a plugin event could break KOReader.
local function guard(name, fn, ...)
    local ok, result = pcall(fn, ...)
    if not ok then
        warn(name .. " failed: " .. tostring(result))
        return nil
    end
    return result
end

local function wallpaperSelected()
    return MenuPatch.isSelected(G_reader_settings:readSetting("screensaver_type"))
end

-- Returns something only when our photo is really what is on screen.
local function photoOnScreen()
    local screen = Screensaver.screensaver_widget
    local container = screen and screen[1]
    local image = container and container[1]
    if photo and image and image.image == photo then return screen, container, image end
end

-- Creates the settings and the scheduler once, with every KOReader object
-- injected, so the pure modules never require KOReader.
local function build()
    settings = Settings.new(G_reader_settings, warn)
    local function powerd() return Device:getPowerDevice() end
    scheduler = Scheduler.new{
        settings = settings,
        decide = Wakeup.shouldSchedule,
        wakeup_mgr = Device.wakeup_mgr,
        is_kindle = function() return Device:isKindle() end,
        powerd = powerd(),
        ui_manager = UIManager,
        plugin_share = require("pluginshare"),
        is_charging = function() return powerd():isCharging() == true end,
        battery = function() return powerd():getCapacity() end,
        -- No wake-up without a save: there is no monster to redraw yet.
        selected = function()
            return wallpaperSelected() and active ~= nil and active:hasSave() == true
        end,
        -- Charging timer: the screen is awake, so refresh without suspending.
        on_timer = function() if runCycle then runCycle(false) end end,
        translate = tr,
        log = warn,
        info = info,
    }
end
local MyFriendPet = WidgetContainer:extend{
    name = "myfriendpet",
    is_doc_only = false,
}

-- Radio item for KOReader's Screen > Sleep screen > Wallpaper list.
local function wallpaperItem()
    return {
        text_func = function() return tr("MyFriend.PET") end,
        radio = true,
        [MenuPatch.MARK] = true,
        checked_func = function()
            return MenuPatch.isSelected(G_reader_settings:readSetting("screensaver_type"))
        end,
        callback = function()
            G_reader_settings:saveSetting("screensaver_type", MenuPatch.TYPE)
            local ok, err = pcall(function() G_reader_settings:flush() end)
            if not ok then logger.warn("MyFriend.PET: failed to save the wallpaper choice", err) end
        end,
    }
end

-- Adds our item to the Wallpaper list when KOReader loads screensaver_menu.lua.
-- dofile is wrapped once and restored right after that file loads. The loaded
-- menu table is always returned, patched or not.
local dofilePatched = false
local function patchWallpaperMenu()
    if dofilePatched then return end
    dofilePatched = true
    local originalDofile = dofile
    local function patched(path, ...)
        local results = table.pack(originalDofile(path, ...))
        if type(path) == "string" and path:match("screensaver_menu%.lua$") then
            if dofile == patched then dofile = originalDofile end
            local ok, status = pcall(MenuPatch.inject, results[1], wallpaperItem())
            if not ok then
                logger.warn("MyFriend.PET: wallpaper menu patch failed", status)
            elseif status == "not_found" then
                logger.warn("MyFriend.PET: wallpaper menu patch failed: Wallpaper list not found")
            end
        end
        return (unpack or table.unpack)(results, 1, results.n)
    end
    dofile = patched
end

-- Replaces what the sleep screen would show with the monster "photo".
-- If anything fails, the normal sleep screen stays.
local function installSleepScreen(plugin)
    if Screensaver.myfriendpet then return end
    Screensaver.myfriendpet = true
    local original = Screensaver.setup
    Screensaver.setup = function(screen, event, ...)
        -- Buffer owned by a still-open widget of ours, which frees it on close.
        local _, _, live = photoOnScreen()
        local live_bb = live and live.image
        photo = nil
        local has = function(key) return G_reader_settings:has(key) end
        local read = function(key) return G_reader_settings:readSetting(key) end
        local key = MenuPatch.typeKey(has, event)
        if not MenuPatch.isSelected(MenuPatch.effectiveType(has, read, event)) then
            return original(screen, event, ...)
        end
        -- KOReader does not know our type, so the original setup runs with a
        -- harmless one and the previous value is restored right after.
        local called, err = MenuPatch.callWithType(G_reader_settings, key,
            MenuPatch.HARMLESS_TYPE, original, screen, event, ...)
        if not called then logger.warn("MyFriend.PET: original sleep screen setup failed", err) end
        if not screen.ui then return end
        local ok, new = pcall(plugin.takePhoto, plugin)
        if ok and new then
            -- Free a leftover buffer only when no open widget owns it.
            if screen.image and screen.image ~= live_bb then screen.image:free() end
            photo = new
            screen.screensaver_type, screen.image, screen.image_file = "cover", photo, nil
            screen.screensaver_background, screen.show_message = "white", false
        elseif not ok then
            logger.warn("MyFriend.PET: sleep screen failed", new)
        end
    end
end

function MyFriendPet:check()
    -- Game.check returns nil when nothing changed; save() only skips the disk with false.
    self:save(Game.check(pet, catalog, careMode(), os.time()) and true or false)
end

-- Shows (once) the last evolution, capture or departure.
function MyFriendPet:notify()
    if not pet or not pet.notice then return end
    local source, ids = Game.describeNotice(pet.notice)
    local names = {}
    for i, id in ipairs(ids) do
        local m = catalog and catalog.by_id[id]
        names[i] = m and m.name or id -- the id when the monster is gone
    end
    local ok, text = pcall(string.format, tr(source), (unpack or table.unpack)(names))
    if not ok then text = source end
    UIManager:show(InfoMessage:new{ text = text, timeout = 8 })
    pet.notice = nil
    self:save(true)
end

function MyFriendPet:openAlbum()
    self:reload()
    if self:gateStarter(function() self:openAlbum() end) then return end
    if self:prepare() then UIManager:show(Album:new{ catalog = catalog, pet = pet }) end
end

function MyFriendPet:takePhoto()
    if not self:prepare() then return end
    self:check()
    self:save(true)
    return View.photo(pet, catalog, careMode(), frame)
end

-- Returns a new monster image from the state already in memory, for the wake
-- cycle: no catalog reload, no Game.check, no notice, no disk write (state is
-- saved on suspend, flush and close). Loads once through prepare() only when
-- the catalog or the pet is missing.
function MyFriendPet:takeLightPhoto()
    if not catalog or not pet then
        if not self:prepare() then return end
    end
    Game.update(pet, os.time())
    return View.photo(pet, catalog, careMode(), frame)
end

local function makeImage(bb)
    local screen = Device.screen
    return ImageWidget:new{
        image = bb,
        image_disposable = true,
        file_do_cache = false,
        width = screen:getWidth(),
        height = screen:getHeight(),
        scale_factor = 0, -- fit, keeping the aspect ratio
    }
end

-- Paints a new monster image on the lock screen. When our image is on screen
-- it is swapped in place (closing the widget would reset screen_saver_mode).
-- Otherwise only the RTC path (rtc == true) builds a fresh ScreenSaverWidget:
-- the charging timer runs while the user may be reading, so it paints nothing.
-- The image comes from takeLightPhoto(): memory only, nothing is written to disk.
-- Returns true when a new image is on screen; raises on failure.
local function redrawLockScreen(plugin, rtc)
    -- Cheap check first: skip building an image nobody will see.
    if not rtc and not photoOnScreen() then
        info("charging timer: our image is not on screen, nothing to refresh")
        return false
    end
    frame = frame + 1
    local new = plugin:takeLightPhoto()
    if not new then error("no monster image") end
    local screen, container = photoOnScreen()
    local widget
    if screen then
        local old = container[1]
        local image = makeImage(new)
        container[1] = image
        screen.widget = image
        -- Screensaver.image still points to the buffer the old widget frees below.
        if Screensaver.image == photo then Screensaver.image = new end
        -- The old widget owns the previous image (image_disposable) and frees it.
        if old and old.free then pcall(old.free, old) end
        widget = screen
    elseif rtc then
        local ScreenSaverWidget = require("ui/widget/screensaverwidget")
        local Blitbuffer = require("ffi/blitbuffer")
        -- Nothing owns `new` until the widget exists: free it if the build raises.
        local built, result = pcall(function()
            return ScreenSaverWidget:new{
                widget = makeImage(new),
                background = Blitbuffer.COLOR_WHITE,
                covers_fullscreen = true,
            }
        end)
        if not built then
            pcall(new.free, new)
            error(result, 0)
        end
        widget = result
        widget.modal = true
        widget.dithered = true
        Device.screen_saver_mode = true
        Screensaver.screensaver_widget = widget
        UIManager:show(widget, "full")
    else
        -- Our image went away while the photo was being built.
        new:free()
        return false
    end
    photo = new
    UIManager:setDirty(widget, "full")
    UIManager:forceRePaint()
    return true
end

-- Runs one wake cycle. With suspend == false (charging timer) it never suspends.
function runCycle(suspend)
    info("wake cycle started (suspend=" .. tostring(suspend) .. ")")
    local plugin = active
    local result = Cycle.run{
        state = function() return scheduler:state() end,
        redraw = function()
            if not plugin then error("no active plugin instance") end
            return redrawLockScreen(plugin, suspend)
        end,
        schedule = function() return scheduler:refresh() end,
        -- Stay awake when the wallpaper changed or no suspend is wanted.
        user_woke = function() return not suspend or not wallpaperSelected() end,
        suspend = function()
            if not suspend then return false end
            UIManager:scheduleIn(SETTLE_SECONDS, function()
                if Device.screen_saver_mode and wallpaperSelected() then
                    info("suspending after the wake cycle")
                    guard("suspend", function() Device:getPowerDevice():toggleSuspend() end)
                else
                    info("not suspending: the user is using the device")
                end
            end)
            return true
        end,
        log = warn,
    }
    info(string.format("wake cycle finished: shown=%s rescheduled=%s suspended=%s",
        tostring(result.shown), tostring(result.rescheduled), tostring(result.suspended)))
    return result
end

-- Runs the RTC cycle once KOReader has closed the old sleep screen
-- (Device.screen_saver_mode false), or after the poll limit.
function runCycleWhenClosed()
    local waited = 0
    local function attempt()
        if Device.screen_saver_mode and waited < CLOSE_POLL_LIMIT then
            waited = waited + 1
            UIManager:scheduleIn(CLOSE_POLL_SECONDS, attempt)
            return
        end
        info("old sleep screen closed after " .. waited .. " s, running the cycle")
        guard("runCycle", runCycle, true)
    end
    attempt()
end

function MyFriendPet:init()
    math.randomseed(os.time()) -- mfp_game does not seed; the draw uses math.random
    I18n.configure{
        dir = self.path,
        readFile = function(path)
            local f, err = io.open(path, "rb")
            if not f then return nil, err end
            local text = f:read("*a")
            f:close()
            return text
        end,
        getLanguage = function() return G_reader_settings:readSetting("language") end,
        warn = function(message) logger.warn("MyFriend.PET:", message) end,
    }
    installSleepScreen(self)
    patchWallpaperMenu()
    guard("init", function()
        if not scheduler then build() end
        active = self
        scheduler:refresh()
    end)
    plugin_dir = self.path
    guard("status", function()
        local ok, err = Status.register(require("pluginshare"), getStatus)
        if ok == false then warn("status: register failed: " .. tostring(err)) end
    end)
    lfs.mkdir(USER_FOLDER)
    Dispatcher:registerAction("myfriendpet_open",
        { category = "none", event = "OpenMyFriendPet", title = "MyFriend.PET", general = true })
    self.ui.menu:registerToMainMenu(self)
end

function MyFriendPet:reload()
    catalog = Monsters.load({ self.path .. "/monsters", USER_FOLDER })
end

-- Skips the disk write only when changed == false (rejected action).
-- With no argument or true, it writes. A disk failure only logs a warning.
function MyFriendPet:save(changed)
    if not pet then return end
    config:saveSetting("pet", pet)
    if changed == false then return end
    local ok, err = pcall(function() config:flush() end)
    if not ok then logger.warn("MyFriend.PET: failed to save the state", err) end
end

-- Opens the settings file once and returns it.
local function loadConfig()
    if not config then
        config = LuaSettings:open(DataStorage:getSettingsDir() .. "/myfriendpet.lua")
    end
    return config
end

-- Read-only status for other plugins (published in pluginshare). Returns a new
-- table, or nil when there is no pet or on failure. The in-memory state wins
-- over the file. The catalog is loaded once and kept; reload() replaces it.
function getStatus()
    local ok, result, reason = pcall(function()
        local saved = pet or loadConfig():readSetting("pet")
        if not catalog then
            catalog = Monsters.load({ plugin_dir .. "/monsters", USER_FOLDER })
        end
        return Status.build{
            saved = saved,
            now = os.time(),
            care_mode = careMode(),
            catalog = catalog,
            translate = tr,
        }
    end)
    if not ok then
        warn("status: " .. tostring(result))
        return nil
    end
    if result == nil then
        if reason ~= nil and reason ~= "no pet" then warn("status: " .. tostring(reason)) end
        return nil
    end
    return result
end

-- Returns true when a valid pet is in memory or in the config file.
function MyFriendPet:hasSave()
    if pet then return true end
    return Game.hasSave(loadConfig():readSetting("pet"))
end

-- Makes sure catalog and state are loaded, with elapsed time already counted.
-- Returns false when there is no valid monster or no valid save (never creates a pet).
function MyFriendPet:prepare()
    if not catalog then self:reload() end
    if #catalog.ids == 0 then return false end
    if not pet then
        local saved = loadConfig():readSetting("pet")
        if not Game.hasSave(saved) then return false end
        pet = saved
    end
    Game.complete(pet, catalog.families)
    Game.update(pet, os.time())
    return true
end

-- Returns true when the player must pick a starter: starters exist and there is no save.
function MyFriendPet:needsStarter()
    if self:prepare() then return false end
    return catalog ~= nil and #catalog.starters > 0
end

-- Shows the starter chooser. After a valid pick it saves the new game and calls after().
function MyFriendPet:chooseStarter(after)
    Starter.show{
        catalog = catalog,
        on_pick = function(id)
            local started = Game.start(catalog.starters, id, os.time())
            if not started then
                warn("starter not available: " .. tostring(id))
                return
            end
            pet = started
            self:save(true)
            if scheduler then guard("refresh", function() scheduler:refresh() end) end
            if after then after() end
        end,
    }
end

-- Returns true when the caller must stop: no valid monsters (message shown)
-- or the starter chooser was opened (it calls after() on a pick).
function MyFriendPet:gateStarter(after)
    if #catalog.starters == 0 then
        UIManager:show(InfoMessage:new{ text = tr("No valid monsters.") .. "\n"
            .. table.concat(catalog.errors, "\n") })
        return true
    end
    if self:needsStarter() then
        self:chooseStarter(after)
        return true
    end
    return false
end

function MyFriendPet:open()
    self:reload() -- lets the user edit drawings without restarting KOReader
    if self:gateStarter(function() self:open() end) then return end
    self:check()
    local view
    view = View:new{
        pet = pet,
        catalog = catalog,
        care_mode = careMode(),
        on_change = function(changed) self:save(changed) end,
        on_album = function() self:openAlbum() end,
        on_close = function() self:save(true) end,
        on_restart = function()
            UIManager:close(view)
            Game.switch(pet, catalog.by_id[pet.base] and pet.base or catalog.starters[1], os.time())
            self:save(true)
            self:open()
        end,
    }
    UIManager:show(view)
    if #catalog.errors > 0 then
        UIManager:show(InfoMessage:new{
            text = tr("Monsters with errors:") .. "\n" .. table.concat(catalog.errors, "\n") })
    end
    self:notify()
end

function MyFriendPet:toggleCareMode()
    local enable = not careMode()
    G_reader_settings:saveSetting(KEY_CARE_MODE, enable)
    if self:prepare() then
        Game.resetCare(pet, os.time())
        self:save(true)
    end
    if enable then
        UIManager:show(InfoMessage:new{ text = tr("Care Mode on.\n\nFood is unlimited. The monster evolves with time, depending on the care it gets, and leaves if it goes about 4 days without eating.") })
    end
end

function MyFriendPet:onOpenMyFriendPet()
    self:open()
    return true
end

function MyFriendPet:adopt(id)
    UIManager:show(ConfirmBox:new{
        text = string.format(tr("Switch to %s?\nThe current one starts over next time (the album is kept)."),
            catalog.by_id[id].name),
        ok_text = tr("Switch"),
        ok_callback = function()
            Game.switch(pet, id, os.time())
            self:save(true)
            self:open()
        end,
    })
end

-- Asks for confirmation, erases the saved game and opens the starter chooser.
-- Care Mode, refresh settings and the user monsters folder are not touched.
function MyFriendPet:newGame()
    UIManager:show(ConfirmBox:new{
        text = tr("Start a new game?\nThe album, the current monster, treats and pages will be erased. This cannot be undone."),
        ok_text = tr("Erase and start over"),
        ok_callback = function()
            local cfg = loadConfig()
            cfg:delSetting("pet")
            local ok, err = pcall(function() cfg:flush() end)
            if not ok then logger.warn("MyFriend.PET: failed to erase the saved game", err) end
            pet = nil
            if scheduler then guard("refresh", function() scheduler:refresh() end) end
            self:chooseStarter(function() self:open() end)
        end,
    })
end

function MyFriendPet:adoptionMenu()
    self:reload()
    self:prepare()
    local items = {}
    for _, id in ipairs(catalog.starters) do
        if pet and pet.album[id] then -- only families already discovered
            table.insert(items, {
                text = catalog.by_id[id].name,
                checked_func = function() return pet.base == id end,
                callback = function() self:adopt(id) end,
            })
        end
    end
    return items
end

local function updateItems(touchmenu_instance)
    if touchmenu_instance and touchmenu_instance.updateItems then
        touchmenu_instance:updateItems()
    end
end

-- Applies the new settings to the pending wake-up and redraws the menu.
local function applyChange(touchmenu_instance)
    guard("refresh", function() scheduler:refresh() end)
    updateItems(touchmenu_instance)
end

-- Asks for a custom interval in minutes. Rejected input keeps the old value.
local function askCustomInterval(touchmenu_instance)
    local InputDialog = require("ui/widget/inputdialog")
    local dialog
    dialog = InputDialog:new{
        title = tr("Custom interval (minutes)"),
        description = tr("Minimum 5 minutes. The Kindle is ready to suspend about one minute after locking, and KOReader drops an alarm that is already in the past by then."),
        input = tostring(settings:getIntervalMinutes()),
        input_type = "number",
        buttons = {{
            {
                text = require("gettext")("Cancel"),
                id = "close",
                callback = function() UIManager:close(dialog) end,
            },
            {
                text = require("gettext")("OK"),
                is_enter_default = true,
                callback = function()
                    local text = dialog:getInputText()
                    UIManager:close(dialog)
                    local check = Settings.validateInterval(tonumber(text))
                    if not check.ok then
                        UIManager:show(InfoMessage:new{
                            text = tr("Enter a whole number of minutes, 5 or more.") })
                        return
                    end
                    settings:setIntervalMinutes(check.minutes)
                    applyChange(touchmenu_instance)
                    if check.warn_short then
                        UIManager:show(InfoMessage:new{
                            text = tr("Short intervals drain the battery faster.") })
                    end
                end,
            },
        }},
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

-- Items of "Refresh while locked": interval presets, custom interval, battery stop level.
function MyFriendPet:refreshItems()
    local labels = {
        [0] = function() return tr("Off") end,
        [60] = function() return tr("1 hour") end,
        [180] = function() return tr("3 hours") end,
        [360] = function() return tr("6 hours") end,
        [720] = function() return tr("12 hours (recommended, saves battery)") end,
        [1440] = function() return tr("24 hours (recommended, saves battery)") end,
    }
    local items = {}
    for _, minutes in ipairs(Settings.PRESETS) do
        items[#items + 1] = {
            text_func = labels[minutes],
            radio = true,
            keep_menu_open = true,
            checked_func = function()
                return Settings.checkedOption(settings:getIntervalMinutes()) == minutes
            end,
            callback = function(touchmenu_instance)
                settings:setIntervalMinutes(minutes)
                applyChange(touchmenu_instance)
            end,
        }
    end
    items[#items + 1] = {
        text_func = function() return tr("Custom (minutes)...") end,
        radio = true,
        keep_menu_open = true,
        checked_func = function()
            return Settings.checkedOption(settings:getIntervalMinutes()) == "custom"
        end,
        callback = function(touchmenu_instance) askCustomInterval(touchmenu_instance) end,
    }
    items[#items + 1] = {
        text_func = function()
            return string.format(tr("Stop below battery level: %d%%"), settings:getMinBattery())
        end,
        keep_menu_open = true,
        separator = true,
        callback = function(touchmenu_instance)
            local SpinWidget = require("ui/widget/spinwidget")
            UIManager:show(SpinWidget:new{
                title_text = tr("Battery level (%)"),
                value = settings:getMinBattery(),
                value_min = 0,
                value_max = 100,
                value_step = 5,
                value_hold_step = 10,
                callback = function(spin)
                    if settings:setMinBattery(tonumber(spin.value)) then
                        applyChange(touchmenu_instance)
                    else
                        UIManager:show(InfoMessage:new{
                            text = tr("Enter a whole number from 0 to 100.") })
                    end
                end,
            })
        end,
    }
    return items
end

function MyFriendPet:addToMainMenu(menu_items)
    menu_items.myfriendpet = {
        text = "MyFriend.PET",
        sorting_hint = "tools",
        sub_item_table = {
            { text_func = function() return tr("View my monster") end,
              callback = function() self:open() end },
            { text_func = function() return tr("Album") end,
              callback = function() self:openAlbum() end },
            { text_func = function() return tr("Switch monster") end,
              sub_item_table_func = function() return self:adoptionMenu() end },
            { text_func = function() return tr("New game") end,
              enabled_func = function() return self:hasSave() end,
              callback = function() self:newGame() end },
            { text_func = function() return tr("Care Mode (time and affection)") end,
              checked_func = careMode,
              callback = function() self:toggleCareMode() end },
            {
                text_func = function()
                    if scheduler and not scheduler:isSupported() then
                        return tr("Scheduled wake-ups are not available on this device")
                    end
                    return tr("Refresh while locked")
                end,
                enabled_func = function()
                    return scheduler ~= nil and scheduler:isSupported() and wallpaperSelected()
                end,
                sub_item_table_func = function() return self:refreshItems() end,
            },
            {
                text_func = function() return tr("How to create monsters") end,
                keep_menu_open = true,
                callback = function()
                    UIManager:show(InfoMessage:new{ text =
                        string.format(tr("Put .txt or .png files in the folder:\n%s\n\nThe template is at:\n%s"),
                            USER_FOLDER, self.path .. "/monsters/_template.txt") })
                end,
            },
        },
    }
end

-- Fired by the reader on every page change.
function MyFriendPet:onPageUpdate(page)
    local previous = self.previous_page
    self.previous_page = page
    local counted
    counted, self.last_count = Pages.evaluate(previous, page, self.last_count, os.time())
    if not counted then return end
    if not self:prepare() then return end
    local earned = Game.readPage(pet)
    self:save(earned and true or false)
    self:check()
    self:notify()
end

function MyFriendPet:onFlushSettings() self:save(true) end
function MyFriendPet:onSuspend()
    -- A failing save must not skip the scheduler refresh below.
    guard("onSuspend save", function() self:save(true) end)
    guard("onSuspend", function()
        info("onSuspend")
        scheduler:refresh()
    end)
end

-- Two cases: our alarm fired (run the cycle) or the user woke the device
-- (drop the alarm so it cannot suspend a device in use; onSuspend sets it again).
function MyFriendPet:onResume()
    guard("onResume", function()
        if scheduler:consumeCyclePending() then
            info("onResume: scheduled wake-up")
            if runCycleWhenClosed then runCycleWhenClosed() end
        elseif not scheduler:state().charging then
            info("onResume: user wake-up, cancelling the pending alarm")
            scheduler:cancel()
        end
    end)
end

-- A charging device never reaches deep suspend, so the RTC alarm is swapped for a timer.
function MyFriendPet:onCharging()
    guard("onCharging", function() scheduler:onCharging() end)
end

function MyFriendPet:onNotCharging()
    guard("onNotCharging", function() scheduler:onNotCharging() end)
end

function MyFriendPet:onCloseWidget()
    guard("onCloseWidget", function()
        if scheduler and active == self then
            scheduler:cancel()
            active = nil
        end
    end)
end
function MyFriendPet:onCloseDocument() self:save(true) end

return MyFriendPet
