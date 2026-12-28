-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Starter screen: full-screen list where the player picks the first monster.
local Menu = require("ui/widget/menu")
local UIManager = require("ui/uimanager")
local tr = require("mfp_i18n").tr

local Starter = {}

-- Returns the Menu widget. opts.catalog supplies starters and by_id.
-- opts.on_pick(id) runs once, after the widget is closed, when the player taps
-- a monster. Closing the widget without a tap calls nothing.
function Starter.show(opts)
    local catalog = opts.catalog
    local menu
    local items = {}
    for _, id in ipairs(catalog.starters or {}) do
        local monster = catalog.by_id[id]
        if monster then
            items[#items + 1] = {
                text = monster.name,
                callback = function()
                    UIManager:close(menu)
                    if opts.on_pick then opts.on_pick(id) end
                end,
            }
        end
    end
    menu = Menu:new{
        title = tr("Choose your first monster"),
        item_table = items,
        covers_fullscreen = true,
        is_borderless = true,
        is_popout = false,
    }
    menu.show_parent = menu
    UIManager:show(menu)
    return menu
end

return Starter
