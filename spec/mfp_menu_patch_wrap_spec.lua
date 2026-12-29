-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriendPet
-- Regression test for mfp_menu_patch.wrapDofile: the item survives repeated menu loads.
local MenuPatch = require("mfp_menu_patch")

local function count(menu)
    local n = 0
    for _, item in ipairs(menu.sub_item_table) do
        if item[MenuPatch.MARK] then n = n + 1 end
    end
    return n
end

describe("MenuPatch.wrapDofile", function()
    local function freshMenu()
        return { sub_item_table = { { text = "A", radio = true }, { text = "B", radio = true } } }
    end

    it("adds the item on every load of screensaver_menu.lua", function()
        local warnings = {}
        local wrapped = MenuPatch.wrapDofile(
            function() return freshMenu() end,
            function() return { text = "MyFriendPet", radio = true, [MenuPatch.MARK] = true } end,
            function(msg) warnings[#warnings + 1] = msg end)
        for _ = 1, 3 do
            local menu = wrapped("/koreader/frontend/ui/elements/screensaver_menu.lua")
            assert.are.equal(1, count(menu))
        end
        assert.are.same({}, warnings)
    end)

    it("does not add a second item when the same table is loaded again", function()
        local menu = freshMenu()
        local wrapped = MenuPatch.wrapDofile(function() return menu end,
            function() return { radio = true, [MenuPatch.MARK] = true } end, function() end)
        for _ = 1, 3 do wrapped("screensaver_menu.lua") end
        assert.are.equal(1, count(menu))
    end)

    it("leaves other files alone and keeps all return values", function()
        local called = 0
        local wrapped = MenuPatch.wrapDofile(function() return 1, 2, nil end,
            function() called = called + 1 return {} end, function() end)
        local a, b, c = wrapped("other.lua")
        assert.are.equal(1, a)
        assert.are.equal(2, b)
        assert.is_nil(c)
        assert.are.equal(0, called)
    end)

    it("warns and still returns the menu when the list is missing or the item fails", function()
        local warnings = {}
        local menu = { x = 1 }
        local w1 = MenuPatch.wrapDofile(function() return menu end,
            function() return { radio = true } end, function(m) warnings[#warnings + 1] = m end)
        assert.are.equal(menu, w1("screensaver_menu.lua"))
        local w2 = MenuPatch.wrapDofile(function() return menu end,
            function() error("boom") end, function(m) warnings[#warnings + 1] = m end)
        assert.are.equal(menu, w2("screensaver_menu.lua"))
        assert.are.equal(2, #warnings)
    end)
end)
