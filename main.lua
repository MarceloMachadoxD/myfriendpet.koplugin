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
local Wakeup = require("mfp_wakeup")
local Album = require("mfp_album")
local View = require("mfp_view")

local tr = I18n.tr

local USER_FOLDER = DataStorage:getDataDir() .. "/myfriendpet"
local KEY_INTERVAL = "myfriendpet_interval" -- minutes; 0 = off
local KEY_CARE_MODE = "myfriendpet_care_mode"

-- Shared between the file manager and the reader.
local config, pet, catalog

local function careMode() return G_reader_settings:isTrue(KEY_CARE_MODE) end

-- Lock-screen refresh.
local photo      -- monster image sent to the sleep screen
local wakeUp     -- function called by the device alarm
local frame = 1
local pending = false -- a wake-up task of this plugin is queued

local function interval() return (G_reader_settings:readSetting(KEY_INTERVAL) or 0) * 60 end

-- Returns something only when our photo is really what is on screen.
local function photoOnScreen()
    local screen = Screensaver.screensaver_widget
    local container = screen and screen[1]
    local image = container and container[1]
    if photo and image and image.image == photo then return screen, container, image end
end

local function scheduleWakeUp()
    if not wakeUp then return end
    -- An unknown battery level (the call fails) counts as "do not schedule".
    local ok, battery = pcall(function() return Device:getPowerDevice():getCapacity() end)
    if not Wakeup.shouldSchedule{
        image_on_screen = photoOnScreen() ~= nil,
        option_on = MenuPatch.isSelected(G_reader_settings:readSetting("screensaver_type")),
        interval = interval(),
        battery = ok and battery or nil,
        pending = pending,
        manager = Device.wakeup_mgr ~= nil,
    } then return end
    Device.wakeup_mgr:addTask(interval(), wakeUp)
    pending = true
    logger.info("MyFriend.PET: next wake-up in", interval(), "s")
end

local function cancelWakeUp()
    if wakeUp and Device.wakeup_mgr then Device.wakeup_mgr:removeTasks(nil, wakeUp) end
    pending = false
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
            if screen.image then screen.image:free() end
            photo = new
            screen.screensaver_type, screen.image, screen.image_file = "cover", photo, nil
            screen.screensaver_background, screen.show_message = "white", false
        elseif not ok then
            logger.warn("MyFriend.PET: sleep screen failed", new)
        end
    end

    -- The device woke up by itself: redraw, schedule the next one and sleep again.
    wakeUp = function()
        -- The firing task is gone (or about to be removed by KOReader): not pending.
        pending = Wakeup.afterFire().pending
        local screen, container, old = photoOnScreen()
        if not screen then return end
        frame = frame + 1
        local ok, new = pcall(plugin.takePhoto, plugin)
        if ok and new then
            container[1] = ImageWidget:new{ image = new, image_disposable = true,
                width = old.width, height = old.height }
            old:free()
            photo = new
            UIManager:setDirty(screen, "full")
            UIManager:forceRePaint()
        end
        logger.info("MyFriend.PET: woke up; redrew =", ok and new ~= nil)
        scheduleWakeUp() -- do not cancel here: KOReader removes the current task afterwards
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
    if self:prepare() then UIManager:show(Album:new{ catalog = catalog, pet = pet }) end
end

function MyFriendPet:takePhoto()
    if not self:prepare() then return end
    self:check()
    self:save(true)
    return View.photo(pet, catalog, careMode(), frame)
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

-- Makes sure catalog and state are loaded, with elapsed time already counted.
function MyFriendPet:prepare()
    if not catalog then self:reload() end
    if #catalog.ids == 0 then return false end
    if not pet then
        config = LuaSettings:open(DataStorage:getSettingsDir() .. "/myfriendpet.lua")
        pet = config:readSetting("pet")
            or Game.new(catalog.by_id.gotinha and "gotinha" or catalog.starters[1], os.time())
    end
    Game.complete(pet, catalog.families)
    Game.update(pet, os.time())
    return true
end

function MyFriendPet:open()
    self:reload() -- lets the user edit drawings without restarting KOReader
    if not self:prepare() then
        UIManager:show(InfoMessage:new{ text = tr("No valid monsters.") .. "\n"
            .. table.concat(catalog.errors, "\n") })
        return
    end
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

function MyFriendPet:intervalItems()
    local items = {}
    local options = {
        { 0, function() return tr("Off") end },
        { 60, function() return tr("Every hour") end },
        { 120, function() return tr("Every 2 hours") end },
        { 240, function() return tr("Every 4 hours") end },
    }
    for _, option in ipairs(options) do
        table.insert(items, {
            text_func = option[2], radio = true,
            checked_func = function() return interval() == option[1] * 60 end,
            callback = function() G_reader_settings:saveSetting(KEY_INTERVAL, option[1]) end,
        })
    end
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
            { text_func = function() return tr("Care Mode (time and affection)") end,
              checked_func = careMode,
              callback = function() self:toggleCareMode() end },
            {
                text_func = function() return tr("Refresh while locked") end,
                enabled_func = function()
                    return Device.wakeup_mgr ~= nil
                        and MenuPatch.isSelected(G_reader_settings:readSetting("screensaver_type"))
                end,
                sub_item_table = self:intervalItems(),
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
    self:save(true)
    cancelWakeUp()
    scheduleWakeUp()
end
function MyFriendPet:onResume() cancelWakeUp() end
function MyFriendPet:onCloseDocument() self:save(true) end

return MyFriendPet
