-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Property tests for mfp_menu_patch.inject on unexpected menu structures.
local MenuPatch = require("mfp_menu_patch")
local G = require("spec.helpers.generator")

-- Deep copy that keeps shared references and cycles.
local function copy(v, map)
    if type(v) ~= "table" then return v end
    map = map or {}
    if map[v] then return map[v] end
    local out = {}
    map[v] = out
    for k, x in pairs(v) do out[copy(k, map)] = copy(x, map) end
    return out
end

-- Deep equality that tolerates cycles by remembering the pairs being compared.
local function equal(a, b, seen)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    seen = seen or {}
    seen[a] = seen[a] or {}
    if seen[a][b] then return true end
    seen[a][b] = true
    for k, x in pairs(a) do
        if not equal(x, b[k], seen) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

local function radioItem(rng)
    return { text = "r" .. rng(1000), radio = true, callback = function() end }
end

local function plainItem(rng)
    return { text = "p" .. rng(1000), callback = function() end }
end

-- Returns a random value that holds no Wallpaper list reachable within the depth limit.
local function junk(rng, depth)
    local kind = rng(depth >= 3 and 5 or 9)
    if kind == 1 then return nil end
    if kind == 2 then return rng(0, 1000) end
    if kind == 3 then return "s" .. rng(100) end
    if kind == 4 then return rng(2) == 1 end
    if kind == 5 then return function() end end
    if kind == 6 then
        -- a list whose first item is not a radio item (radio items later do not count)
        local list = { plainItem(rng) }
        for _ = 1, rng(0, 3) do list[#list + 1] = radioItem(rng) end
        return { sub_item_table = list }
    end
    if kind == 7 then return { sub_item_table = junk(rng, depth + 1) } end
    if kind == 8 then
        local menu = {}
        for i = 1, rng(0, 4) do menu[i] = junk(rng, depth + 1) end
        return menu
    end
    -- radio list of non-table entries, or an empty list
    return { sub_item_table = { "x", rng(10), false } }
end

-- Returns a menu with a real radio list buried below the search depth limit.
local function buried(rng)
    local node = { sub_item_table = { radioItem(rng), radioItem(rng) } }
    for _ = 1, rng(8, 14) do
        node = { sub_item_table = { node } }
    end
    return { node }
end

-- Returns a structure in which the same tables are reachable again (cycles).
local function cyclic(rng)
    local menu = { plainItem(rng) }
    local child = { sub_item_table = { plainItem(rng) } }
    menu[2] = child
    child.sub_item_table[2] = menu
    child.sub_item_table[3] = child
    menu.sub_item_table = child.sub_item_table
    if rng(2) == 1 then menu[3] = menu end
    return menu
end

describe("mfp_menu_patch unexpected structures", function()
    it("Feature: wallpaper-menu-entry, Property 4: unexpected structures stay unchanged and never raise", function()
        -- **Validates: Requirements 4.2, 4.4**
        G.property("menu_patch unexpected structures", 150, function(rng)
            local pick = rng(3)
            local menu
            if pick == 1 then menu = junk(rng, 0)
            elseif pick == 2 then menu = buried(rng)
            else menu = cyclic(rng) end

            local before = copy(menu)
            local item = { text = "MyFriend.PET", radio = true }
            local ok, result = pcall(MenuPatch.inject, menu, item)

            assert.is_true(ok)
            assert.are.equal("not_found", result)
            assert.is_true(equal(before, menu))
            assert.is_nil(item[MenuPatch.MARK])
            assert.is_nil(MenuPatch.findWallpaperList(menu))
        end)
    end)

    it("never raises and returns not_found when the item is not a table", function()
        G.property("menu_patch non-table item", 100, function(rng)
            local menu = { { sub_item_table = { radioItem(rng) } } }
            local before = copy(menu)
            local bad = ({ "text", rng(100), true, false })[rng(4)]
            local ok, result = pcall(MenuPatch.inject, menu, bad)
            assert.is_true(ok)
            assert.are.equal("not_found", result)
            assert.is_true(equal(before, menu))
            local ok2, result2 = pcall(MenuPatch.inject, menu, nil)
            assert.is_true(ok2)
            assert.are.equal("not_found", result2)
        end)
    end)

    it("never raises on a menu whose fields raise on access", function()
        G.property("menu_patch hostile menu", 100, function(rng)
            local hostile = setmetatable({}, {
                __index = function() error("boom") end,
                __pairs = function() error("boom") end,
            })
            local menu = rng(2) == 1 and hostile or { plainItem(rng), hostile }
            local ok, result = pcall(MenuPatch.inject, menu, { radio = true })
            assert.is_true(ok)
            assert.are.equal("not_found", result)
            local ok2 = pcall(MenuPatch.findWallpaperList, menu)
            assert.is_true(ok2)
        end)
    end)
end)
