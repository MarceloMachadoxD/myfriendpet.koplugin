-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Property 3 for mfp_menu_patch: injection is idempotent.
local MenuPatch = require("mfp_menu_patch")
local G = require("helpers.generator")

-- Returns a deep copy of a cycle-free table. Functions are shared, not cloned.
local function deepCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = deepCopy(v) end
    return copy
end

-- Returns a fake Wallpaper menu: a few stock radio items, optionally a radio item
-- from another plugin, then non-radio items. The list is wrapped in one or two
-- levels of menu tables, with unrelated siblings around it.
local function buildMenu(rng)
    local list = {}
    for i = 1, rng(1, 6) do
        list[#list + 1] = {
            text = "Stock " .. i,
            radio = true,
            checked_func = function() return false end,
            callback = function() return i end,
        }
    end
    if rng(2) == 1 then
        list[#list + 1] = { text = "Other plugin", radio = true, callback = function() end }
    end
    list[#list].separator = rng(2) == 1 or nil
    for i = 1, rng(0, 4) do
        list[#list + 1] = { text = "Plain " .. i, callback = function() end }
    end
    local wallpaper = { text = "Wallpaper", sub_item_table = list }
    local menu = {}
    for i = 1, rng(0, 2) do menu[#menu + 1] = { text = "Before " .. i } end
    menu[#menu + 1] = wallpaper
    for i = 1, rng(0, 2) do menu[#menu + 1] = { text = "After " .. i } end
    if rng(2) == 1 then menu = { { text = "Screen", sub_item_table = menu } } end
    return menu
end

local function newItem(rng)
    return { text = "MyFriend.PET", radio = true, id = rng(1000) }
end

describe("mfp_menu_patch idempotence", function()
    it("Feature: wallpaper-menu-entry, Property 3: second inject returns already and changes nothing", function()
        -- Validates: Requirements 4.5
        G.property("inject idempotent", 150, function(rng)
            local menu = buildMenu(rng)
            local item = newItem(rng)
            assert.are.equal("injected", MenuPatch.inject(menu, item))
            local snapshot = deepCopy(menu)
            local list = MenuPatch.findWallpaperList(menu)
            local size = #list

            -- A second item (even a fresh table) must not be inserted.
            assert.are.equal("already", MenuPatch.inject(menu, newItem(rng)))
            assert.are.equal("already", MenuPatch.inject(menu, item))

            assert.are.equal(size, #list)
            assert.are.same(snapshot, menu)
            local marked = 0
            for _, entry in ipairs(list) do
                if entry[MenuPatch.MARK] then marked = marked + 1 end
            end
            assert.are.equal(1, marked)
            assert.are.equal(item, list[(function()
                for i, e in ipairs(list) do if e == item then return i end end
            end)()])
        end)
    end)
end)
