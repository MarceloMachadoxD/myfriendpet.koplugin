-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Album: one family per row; undiscovered monsters appear as shadows.
local Blitbuffer = require("ffi/blitbuffer")
local ButtonTable = require("ui/widget/buttontable")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local InputContainer = require("ui/widget/container/inputcontainer")
local Size = require("ui/size")
local TextWidget = require("ui/widget/textwidget")
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Widget = require("ui/widget/widget")
local tr = require("mfp_i18n").tr
local Screen = Device.screen

local Thumb = Widget:extend{ frame = nil, width = 0, side = 0, shadow = false }

function Thumb:getSize() return Geom:new{ w = self.width, h = self.side } end

function Thumb:paintTo(bb, x, y)
    local f = self.frame
    local e = math.max(1, math.floor(self.side / math.max(f.w, f.h)))
    local ox, oy = x + math.floor((self.width - f.w * e) / 2), y + self.side - f.h * e
    for _, b in ipairs(f.blocks) do
        bb:paintRect(ox + b.x * e, oy + b.y * e, b.w * e, e, self.shadow and Blitbuffer.COLOR_GRAY or b.color)
    end
end

local Album = InputContainer:extend{ catalog = nil, pet = nil, page = 1, covers_fullscreen = true }

function Album:init()
    if Device:hasKeys() then self.key_events.Close = { { Device.input.group.Back } } end
    self:build()
end

function Album:build()
    local width, height = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = width, h = height }
    local total, discovered = #self.catalog.ids, 0
    for _, id in ipairs(self.catalog.ids) do
        if self.pet.album[id] then discovered = discovered + 1 end
    end
    local title = TitleBar:new{
        width = width, with_bottom_line = true, show_parent = self,
        title = string.format(tr("Album  %d/%d"), discovered, total),
        close_callback = function() self:onClose() end,
    }

    local font = Font:getFace("cfont", 13)
    local text_height = TextWidget:new{ text = "Ag", face = font }:getSize().h
    local side = 16 * math.max(2, math.floor(math.min(width / 4 * 0.7, height / 9) / 16))
    local row_height = side + text_height + Size.padding.large
    local buttons_height = Screen:scaleBySize(50)
    local per_page = math.max(1, math.floor((height - title:getSize().h - buttons_height) / row_height))
    local families = self.catalog.families
    local pages = math.max(1, math.ceil(#families / per_page))
    self.page = math.min(self.page, pages)

    local body = VerticalGroup:new{ align = "left", title }
    for i = (self.page - 1) * per_page + 1, math.min(#families, self.page * per_page) do
        local family = families[i]
        local cell_width = math.floor(width / math.max(4, #family))
        local row = HorizontalGroup:new{ align = "top" }
        for _, id in ipairs(family) do
            local m = self.catalog.by_id[id]
            local seen = self.pet.album[id]
            local name = seen and m.name or "???"
            if id == self.pet.monster then name = "• " .. name end
            local label = TextWidget:new{ text = name, face = font, bold = id == self.pet.monster,
                max_width = cell_width - Size.padding.small }
            local cell = VerticalGroup:new{
                align = "center",
                Thumb:new{ frame = m.poses.normal[1], width = cell_width, side = side, shadow = not seen },
                label,
            }
            table.insert(row, cell)
        end
        table.insert(body, VerticalSpan:new{ width = Size.padding.large })
        table.insert(body, row)
    end

    local screen = FrameContainer:new{
        width = width, height = height, background = Blitbuffer.COLOR_WHITE,
        bordersize = 0, padding = 0, body,
    }
    if pages > 1 then
        local used = body:getSize().h
        table.insert(body, VerticalSpan:new{ width = math.max(0, height - used - buttons_height) })
        table.insert(body, ButtonTable:new{
            width = width, show_parent = self,
            buttons = { {
                { text = tr("Previous"), enabled = self.page > 1, callback = function() self:flip(-1) end },
                { text = self.page .. "/" .. pages, callback = function() end },
                { text = tr("Next"), enabled = self.page < pages, callback = function() self:flip(1) end },
            } },
        })
        body:resetLayout()
    end
    self[1] = screen
end

function Album:flip(step)
    self.page = self.page + step
    self:build()
    UIManager:setDirty(self, "ui")
end

function Album:onShow() UIManager:setDirty(self, "full") end
function Album:onClose()
    UIManager:close(self)
    return true
end
function Album:onCloseWidget() UIManager:setDirty(nil, "flashui") end

return Album
