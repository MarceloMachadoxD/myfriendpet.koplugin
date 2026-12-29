-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriendPet

-- Property test for mfp_menu_patch.inject: adding one item touches nothing else.
-- Feature: wallpaper-menu-entry, Property 2.
local MenuPatch = require("mfp_menu_patch")
local G = require("helpers.generator")

-- Builds a radio item. `wrapped` mimics a sibling callback wrapped by another plugin.
local function radioItem(rng, name, wrapped)
    local original = function() return name end
    local item = { text = name, radio = true, checked_func = function() return false end }
    if wrapped then
        item.callback = function() return original() end
    else
        item.callback = original
    end
    if rng(4) == 1 then item.keep_menu_open = true end
    return item
end

-- Builds a fake screensaver menu with a Wallpaper list. Returns menu, list.
-- The list has a leading radio run, then a separator and plain items. Some
-- lists end with a RandomImage-style radio item, and some also have the
-- wrapped callbacks that RandomImage installs.
local function buildMenu(rng)
    local list = {}
    local radios = rng(1, 8)
    for i = 1, radios do
        list[#list + 1] = radioItem(rng, "radio" .. i, rng(2) == 1)
    end
    list[#list].separator = true
    for i = 1, rng(0, 4) do
        list[#list + 1] = { text = "plain" .. i, callback = function() end }
    end
    if rng(2) == 1 then
        list[#list + 1] = radioItem(rng, "randomimage", true)
    end
    local wallpaper = { text = "Wallpaper", sub_item_table = list }
    local menu = {}
    for i = 1, rng(0, 2) do
        menu[#menu + 1] = { text = "before" .. i, callback = function() end }
    end
    menu[#menu + 1] = wallpaper
    for i = 1, rng(0, 2) do
        menu[#menu + 1] = { text = "after" .. i, sub_item_table = { { text = "leaf" .. i } } }
    end
    return menu, list
end

-- Returns the identity and a shallow copy of every item in `list`.
local function snapshot(list)
    local snap = {}
    for i, item in ipairs(list) do
        local copy = {}
        for k, v in pairs(item) do copy[k] = v end
        snap[i] = { ref = item, fields = copy }
    end
    return snap
end

local function sameFields(a, b)
    for k, v in pairs(a) do
        if b[k] ~= v then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

describe("mfp_menu_patch.inject property", function()
    it("Property 2: injection adds exactly one item and touches nothing else", function()
        G.property("inject adds one item", 100, function(rng)
            local menu, list = buildMenu(rng)
            local before = snapshot(list)
            local count = #list
            -- The divider moves only when the last radio item of the run has one.
            local run0 = 0
            for _, snap in ipairs(before) do
                if snap.ref.radio == true then run0 = run0 + 1 else break end
            end
            local moved = before[run0].fields.separator == true
            local item = { text = "MyFriendPet", radio = true, callback = function() end }

            assert.are.equal("injected", MenuPatch.inject(menu, item))

            assert.are.equal(count + 1, #list)
            -- Exactly one item carries the mark, and it is the new one.
            local marked = 0
            local newItems = {}
            for _, entry in ipairs(list) do
                if entry[MenuPatch.MARK] then marked = marked + 1 end
                local known = false
                for _, snap in ipairs(before) do
                    if snap.ref == entry then known = true end
                end
                if not known then newItems[#newItems + 1] = entry end
            end
            assert.are.equal(1, marked)
            assert.are.equal(1, #newItems)
            assert.are.equal(item, newItems[1])
            assert.is_true(item[MenuPatch.MARK])

            -- The new item sits right after the leading radio run.
            local run = 0
            for _, snap in ipairs(before) do
                if snap.ref.radio == true then run = run + 1 else break end
            end
            assert.are.equal(item, list[run + 1])

            -- Every earlier item is the same table with the same fields, in
            -- order. Only the divider of the last radio item moves to the new one.
            local j = 0
            for _, entry in ipairs(list) do
                if entry ~= item then
                    j = j + 1
                    assert.are.equal(before[j].ref, entry)
                    if j == run and moved then
                        before[j].fields.separator = nil
                    end
                    assert.is_true(sameFields(before[j].fields, entry))
                end
            end
            assert.are.equal(count, j)
            if moved then
                assert.is_true(item.separator)
                assert.is_nil(list[run].separator)
            else
                assert.is_nil(item.separator)
            end
        end)
    end)
end)
