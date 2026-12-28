-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Tests for MenuPatch.callWithType: the temporary screensaver type is always restored.
local MenuPatch = require("mfp_menu_patch")
local G = require("helpers.generator")

-- Returns a fake settings store backed by a plain table.
local function newStore(initial)
    local data = initial or {}
    local store = { data = data }
    function store:readSetting(key) return self.data[key] end
    function store:saveSetting(key, value) self.data[key] = value; return self end
    function store:delSetting(key) self.data[key] = nil; return self end
    return store
end

-- Returns a random lowercase word.
local function word(rng)
    local chars = {}
    for i = 1, rng(1, 12) do chars[i] = string.char(rng(97, 122)) end
    return table.concat(chars)
end

describe("mfp_menu_patch callWithType", function()
    it("sets the temporary value while fn runs and restores the old one", function()
        local store = newStore({ screensaver_type = "cover" })
        local seen
        local ok, a, b = MenuPatch.callWithType(store, "screensaver_type", "disable", function(x)
            seen = store:readSetting("screensaver_type")
            return x, "two"
        end, "one")
        assert.is_true(ok)
        assert.are.equal("one", a)
        assert.are.equal("two", b)
        assert.are.equal("disable", seen)
        assert.are.equal("cover", store.data.screensaver_type)
    end)

    it("deletes the key when there was no previous value", function()
        local store = newStore()
        MenuPatch.callWithType(store, "screensaver_type", "disable", function() end)
        assert.is_nil(store.data.screensaver_type)
    end)

    it("restores the previous value when fn raises", function()
        local store = newStore({ screensaver_type = "cover" })
        local ok, err = MenuPatch.callWithType(store, "screensaver_type", "disable", function()
            error("boom", 0)
        end)
        assert.is_false(ok)
        assert.are.equal("boom", err)
        assert.are.equal("cover", store.data.screensaver_type)
    end)

    it("Feature: wallpaper-menu-entry, Property 5: Temporary type is restored", function()
        -- **Validates: Requirements 2.3, 2.4**
        G.property("callWithType restores the previous value", 100, function(rng)
            local key = rng(2) == 1 and "screensaver_type" or (word(rng) .. "_screensaver_type")
            local previous = rng(3) == 1 and nil or word(rng)
            local temp = word(rng)
            local initial = { other = word(rng) }
            initial[key] = previous
            local store = newStore(initial)
            local other = initial.other

            local raises = rng(2) == 1
            local count = rng(0, 4)
            local args = {}
            for i = 1, count do args[i] = rng(1000) end
            local seen, receivedArgs
            local function fn(...)
                seen = store:readSetting(key)
                receivedArgs = { ... }
                if raises then error("failure " .. word(rng), 0) end
                return ...
            end

            local results = table.pack(MenuPatch.callWithType(store, key, temp, fn, table.unpack(args, 1, count)))

            assert.are.equal(temp, seen)
            assert.are.equal(previous, store.data[key])
            assert.are.equal(other, store.data.other)
            assert.are.equal(count, #receivedArgs)
            assert.are.equal(not raises, results[1])
            if raises then
                assert.are.equal("string", type(results[2]))
            else
                assert.are.equal(count + 1, results.n)
                for i = 1, count do assert.are.equal(args[i], results[i + 1]) end
            end
        end)
    end)
end)
