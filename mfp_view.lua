-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Full-screen monster view.
local Blitbuffer = require("ffi/blitbuffer")
local ButtonTable = require("ui/widget/buttontable")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local ProgressWidget = require("ui/widget/progresswidget")
local Size = require("ui/size")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Widget = require("ui/widget/widget")
local Frame = require("mfp_frame")
local Game = require("mfp_game")
local Monsters = require("mfp_monsters")
local tr = require("mfp_i18n").tr
local Screen = Device.screen

local INTERVAL = 1.5   -- seconds between frames
local MAX_FRAMES = 40  -- the animation stops after this many frames (saves battery)

local DIRT = { "....#...", "...##...", "..#==#..", "..####..", ".#====#.", ".######.", "#======#", "########" }

-- Shown when the monster leaves (Care Mode).
local NOTE = Monsters.buildFrame({
    "############", "##oooooooo##", "#o#oooooo#o#", "#oo#oooo#oo#",
    "#ooo####ooo#", "#oooooooooo#", "#oooooooooo#", "############" })

local Sprite = Widget:extend{ frames = nil, icon = nil, index = 1, scale = 1, cols = 16, rows = 16, dirty = false }

function Sprite:getSize()
    return Geom:new{ w = self.width, h = self.rows * self.scale }
end

function Sprite:paintTo(bb, x, y)
    local height = self.rows * self.scale
    self.dimen = Geom:new{ x = x, y = y, w = self.width, h = height }
    local frame = self.frames[(self.index - 1) % #self.frames + 1]
    local sc = self.scale
    local ox = x + math.floor((self.width - frame.w * sc) / 2)
    local oy = y + height - frame.h * sc
    for _, b in ipairs(frame.blocks) do
        bb:paintRect(ox + b.x * sc, oy + b.y * sc, b.w * sc, sc, b.color)
    end
    if self.icon then
        -- Top right corner of the drawing, same pixel size as the dirt below.
        local p = math.max(1, math.floor(self.cols * sc / 32))
        local sx = math.min(ox + frame.w * sc, x + self.width - self.icon.w * p)
        for _, b in ipairs(self.icon.blocks) do
            bb:paintRect(sx + b.x * p, oy + b.y * p, b.w * p, p, b.color)
        end
    end
    if self.dirty then
        local p = math.max(1, math.floor(self.cols * sc / 32))
        local sx = math.min(ox + frame.w * sc, x + self.width - 8 * p)
        for j, row in ipairs(DIRT) do
            for i = 1, 8 do
                local c = row:sub(i, i)
                if c ~= "." then
                    bb:paintRect(sx + (i - 1) * p, y + height - (9 - j) * p, p, p,
                        c == "#" and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_GRAY_6)
                end
            end
        end
    end
end

local View = InputContainer:extend{
    pet = nil,         -- saved state
    catalog = nil,     -- loaded monsters
    on_change = nil,   -- called after each action
    on_close = nil,
    on_album = nil,    -- called by the Album button
    on_restart = nil,  -- called by the Start over button (Care Mode, monster left)
    covers_fullscreen = true,
}

function View:init()
    if Device:hasKeys() then
        self.key_events.Close = { { Device.input.group.Back } }
    end
    self.index = self.index or 1
    self.tick = function() self:animate() end
    self:build()
    if not self.screensaver then self:schedule() end
end

-- Still image, without buttons, for the sleep screen (always portrait).
function View.photo(pet, catalog, care_mode, index)
    local w, h = Screen:getWidth(), Screen:getHeight()
    if w > h then w, h = h, w end
    local view = View:new{ pet = pet, catalog = catalog, care_mode = care_mode, index = index,
        screensaver = true, width = w, height = h }
    local bb = Blitbuffer.new(w, h, Blitbuffer.TYPE_BB8)
    bb:fill(Blitbuffer.COLOR_WHITE)
    view[1]:paintTo(bb, 0, 0)
    view[1]:free()
    return bb
end

function View:build()
    local s = self.pet
    local m = self.catalog.by_id[s.monster] or self.catalog.by_id[self.catalog.ids[1]]
    local width, height = self.width or Screen:getWidth(), self.height or Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = width, h = height }
    local inner = math.floor(width * 0.9)
    local font = Font:getFace("cfont", 19)
    local gap = VerticalSpan:new{ width = Size.padding.large }
    local departed = self.care_mode and s.departed

    local mood, phrase = Game.mood(s)
    local pose = self.temp_pose or mood
    local frames = m.poses[pose] or (pose == "eating" and m.poses.happy) or m.poses.normal
    local icon_rows = Frame.poseIcon(m.poses, pose)
    phrase = tr(phrase)

    if departed then
        icon_rows = nil
        frames, phrase = { NOTE }, string.format(tr("%s left and left a note."), m.name)
    end

    -- Battery in the top left corner (same icon as the KOReader footer).
    local battery
    if Device:hasBattery() then
        local powerd = Device:getPowerDevice()
        local level = powerd:getCapacity()
        local icon = powerd:getBatterySymbol(powerd:isCharged(), powerd:isCharging(), level)
        battery = TextWidget:new{ text = icon .. " " .. level .. "%", face = font }
    end

    local title_bar = TitleBar:new{
        width = width,
        -- reserves the battery space, so a long name does not run over it
        title_h_padding = battery and battery:getSize().w + 2 * Size.padding.large or nil,
        title = m.name,
        with_bottom_line = true,
        close_callback = not self.screensaver and function() self:onClose() end or nil,
        show_parent = self,
    }
    local top = title_bar
    if battery then
        top = OverlapGroup:new{
            dimen = Geom:new{ w = width, h = title_bar:getSize().h },
            title_bar,
            LeftContainer:new{
                dimen = Geom:new{ w = width, h = title_bar:getSize().h },
                HorizontalGroup:new{ HorizontalSpan:new{ width = Size.padding.large }, battery },
            },
        }
    end

    local body = VerticalGroup:new{
        align = "center",
        TextBoxWidget:new{ text = departed and phrase or self.message and tr(self.message) or phrase,
            face = Font:getFace("cfont", 22), width = inner, alignment = "center" },
        gap,
    }
    local label_w = math.floor(inner * 0.25)
    for _, stat in ipairs({ { "fullness", tr("Belly") }, { "happiness", tr("Happiness") },
                            { "energy", tr("Energy") }, { "hygiene", tr("Hygiene") } }) do
        local label = TextWidget:new{ text = stat[2], face = font }
        local h = label:getSize().h
        table.insert(body, HorizontalGroup:new{
            LeftContainer:new{ dimen = Geom:new{ w = label_w, h = h }, label },
            ProgressWidget:new{ width = math.floor(inner * 0.6), height = math.floor(h * 0.6),
                percentage = s[stat[1]] / 100 },
            HorizontalSpan:new{ width = Size.padding.large },
            LeftContainer:new{ dimen = Geom:new{ w = math.floor(inner * 0.12), h = h },
                TextWidget:new{ text = tostring(math.floor(s[stat[1]])), face = font } },
        })
        table.insert(body, VerticalSpan:new{ width = Size.padding.small })
    end

    local info
    if self.care_mode then
        local age = math.floor((os.time() - s.born_at) / 86400)
        info = string.format(tr("Age in days: %d    Care: %d%%"), age, math.floor(Game.care(s)))
        local remaining = m.evolves_days - (os.time() - (s.form_since or s.born_at)) / 86400
        local text
        if remaining > 0 then
            local days = math.ceil(remaining)
            if m.evolves_to or m.evolves_bad then
                text = string.format(tr("Days until next form: %d"), days)
            else
                text = string.format(tr("Days until new monster: %d"), days)
            end
        else
            text = tr("Needs more care")
        end
        info = info .. "\n" .. text
    else
        info = string.format(tr("Treats: %d    Pages read: %d"), s.treats, s.pages)
        local pages = math.max(0, m.evolves_with - s.form_pages)
        local text
        if m.evolves_to then
            text = string.format(tr("Pages until evolving: %d"), pages)
        else
            text = string.format(tr("Pages until new monster: %d"), pages)
        end
        info = info .. "\n" .. text
    end
    if self.screensaver then
        info = info .. "\n" .. string.format(tr("Updated at %s"), os.date("%H:%M", os.time()))
    end
    table.insert(body, gap)
    table.insert(body, TextBoxWidget:new{ text = info, face = font, width = inner, alignment = "center" })
    table.insert(body, gap)

    local function button(text, action)
        return { text = text, callback = function() self:act(action) end }
    end
    if departed and not self.screensaver then
        table.insert(body, ButtonTable:new{
            width = inner,
            buttons = { { { text = tr("Start over"), callback = function() self.on_restart() end } } },
            show_parent = self,
        })
    elseif not self.screensaver then
        table.insert(body, ButtonTable:new{
            width = inner,
            buttons = {
                { button(tr("Feed"), Game.feed), button(tr("Play"), Game.play) },
                { button(tr("Clean"), Game.clean),
                  button(s.sleeping and tr("Wake up") or tr("Sleep"), Game.sleep) },
                { { text = tr("Album"), callback = function() self.on_album() end } },
            },
            show_parent = self,
        })
    end

    -- The monster takes the remaining space, always at an integer scale.
    local free = height - title_bar:getSize().h - body:getSize().h - 3 * Size.padding.large
    local scale = math.max(1, math.floor(math.min(free / m.h, width * 0.7 / m.w)))
    self.sprite = Sprite:new{ width = width, frames = frames,
        icon = icon_rows and Monsters.buildFrame(icon_rows), index = self.index,
        scale = scale, cols = m.w, rows = m.h, dirty = not departed and s.hygiene < 40 }
    local spare = math.max(0, free - m.h * scale)

    self[1] = FrameContainer:new{
        width = width, height = height,
        background = Blitbuffer.COLOR_WHITE,
        bordersize = 0, padding = 0,
        VerticalGroup:new{
            align = "center",
            top,
            VerticalSpan:new{ width = math.floor(spare / 2) },
            self.sprite,
            VerticalSpan:new{ width = math.floor(spare / 2) + Size.padding.large },
            body,
        },
    }
end

function View:redraw()
    self:build()
    UIManager:setDirty(self, "ui")
end

function View:act(action)
    Game.update(self.pet, os.time())
    local changed
    self.message, self.temp_pose, changed = action(self.pet, self.care_mode)
    self.pose_ticks = 3
    if self.on_change then self.on_change(changed) end
    self:redraw()
    self:schedule()
end

function View:schedule()
    UIManager:unschedule(self.tick)
    self.ticks = 0
    UIManager:scheduleIn(INTERVAL, self.tick)
end

function View:animate()
    self.ticks = self.ticks + 1
    self.index = self.index + 1
    if self.temp_pose then
        self.pose_ticks = self.pose_ticks - 1
        if self.pose_ticks <= 0 then
            self.temp_pose = nil
            self:redraw()
        end
    end
    if #self.sprite.frames > 1 then
        self.sprite.index = self.index
        UIManager:setDirty(self, function() return "ui", self.sprite.dimen end)
    end
    if self.ticks < MAX_FRAMES then
        UIManager:scheduleIn(INTERVAL, self.tick)
    end
end

function View:onSuspend() UIManager:unschedule(self.tick) end
function View:onResume() self:schedule() end
function View:onScreenResize() self:redraw() end

function View:onShow()
    UIManager:setDirty(self, "full")
end

function View:onClose()
    UIManager:close(self)
    return true
end

function View:onCloseWidget()
    UIManager:unschedule(self.tick)
    if self.on_close then self.on_close() end
    UIManager:setDirty(nil, "flashui")
end

return View
