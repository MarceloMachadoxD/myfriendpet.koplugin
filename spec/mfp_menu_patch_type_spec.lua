-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Tests for mfp_menu_patch type selection (isSelected, effectiveType).
-- Feature: wallpaper-menu-entry, Property 1: Selection depends only on the type string.
local MenuPatch = require("mfp_menu_patch")
local G = require("helpers.generator")

local ALPHABET = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_ -"

-- Returns a random string of 0 to 14 characters.
local function randomString(rng)
    local n = rng(0, 14)
    local parts = {}
    for i = 1, n do
        local k = rng(1, #ALPHABET)
        parts[i] = ALPHABET:sub(k, k)
    end
    return table.concat(parts)
end

-- Returns nil, a near miss of the plugin type, a stock KOReader type or a random string.
local function randomType(rng)
    local pick = rng(1, 5)
    if pick == 1 then return nil end
    if pick == 2 then
        local variants = { "MyFriendPet", "myfriendpet ", " myfriendpet", "myfriendpe", "myfriendpets", "" }
        return variants[rng(1, #variants)]
    end
    if pick == 3 then
        local stock = { "cover", "random_image", "document", "disable", "bookstatus", "message" }
        return stock[rng(1, #stock)]
    end
    if pick == 4 then return MenuPatch.TYPE end
    return randomString(rng)
end

-- Returns a fake settings table plus has/read functions over it.
local function fakeStore(values)
    local function has(key) return values[key] ~= nil end
    local function read(key) return values[key] end
    return has, read
end

describe("mfp_menu_patch type selection", function()
    it("uses the documented plugin type", function()
        assert.are.equal("myfriendpet", MenuPatch.TYPE)
        assert.is_true(MenuPatch.isSelected("myfriendpet"))
        assert.is_false(MenuPatch.isSelected(nil))
        assert.is_false(MenuPatch.isSelected("cover"))
    end)

    it("Property 1: isSelected is true exactly for the plugin type", function()
        G.property("isSelected", 100, function(rng)
            local t = randomType(rng)
            assert.are.equal(t == "myfriendpet", MenuPatch.isSelected(t))
        end)
    end)

    it("Property 1: effectiveType reads the prefixed key when it exists, else the plain key", function()
        G.property("effectiveType", 100, function(rng)
            local event = randomString(rng)
            if rng(1, 4) == 1 then event = "suspend" end
            local plain = randomType(rng)
            local prefixed = randomType(rng)
            local values = { screensaver_type = plain }
            if rng(1, 2) == 1 then values[event .. "_screensaver_type"] = prefixed end
            local has, read = fakeStore(values)

            local expected
            if event ~= "" and values[event .. "_screensaver_type"] ~= nil then
                expected = values[event .. "_screensaver_type"]
            else
                expected = values.screensaver_type
            end
            assert.are.equal(expected, MenuPatch.effectiveType(has, read, event))
            assert.are.equal(expected == "myfriendpet",
                MenuPatch.isSelected(MenuPatch.effectiveType(has, read, event)))
        end)
    end)

    it("Property 1: a missing or non-string event uses the plain key", function()
        G.property("effectiveType plain", 100, function(rng)
            local plain = randomType(rng)
            local has, read = fakeStore({ screensaver_type = plain, _screensaver_type = "myfriendpet" })
            local events = { false, 0, "", {} }
            local event = events[rng(1, #events)]
            if rng(1, 2) == 1 then event = nil end
            assert.are.equal(plain, MenuPatch.effectiveType(has, read, event))
        end)
    end)

    it("falls back to nil when read or has raises, or read is missing", function()
        local function boom() error("boom") end
        assert.is_nil(MenuPatch.effectiveType(function() return true end, boom, "suspend"))
        assert.are.equal("cover",
            MenuPatch.effectiveType(boom, function() return "cover" end, "suspend"))
        assert.is_nil(MenuPatch.effectiveType(nil, nil, "suspend"))
    end)
end)
