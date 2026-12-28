-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Property test for the battery threshold of mfp_settings.
local Settings = require("mfp_settings")
local G = require("helpers.generator")

local KEY = "myfriendpet_min_battery"

-- Returns a fake store backed by a table, counting flushes.
local function fakeStore(initial)
    local store = { data = initial or {}, flushes = 0 }
    function store:readSetting(key) return self.data[key] end
    function store:saveSetting(key, value) self.data[key] = value end
    function store:flush() self.flushes = self.flushes + 1 end
    return store
end

-- Returns a random value of any type, biased toward the range edges.
local function anyValue(rng)
    local kind = rng(1, 8)
    if kind == 1 then return nil end
    if kind == 2 then return rng(2) == 1 end
    if kind == 3 then return "50" end
    if kind == 4 then return {} end
    if kind == 5 then
        local specials = { 0 / 0, math.huge, -math.huge, -1, 0, 100, 101, 99.5, 0.5, 20 }
        return specials[rng(1, #specials)]
    end
    if kind == 6 then return rng(0, 100) end
    if kind == 7 then return rng(0, 100) + 0.5 end
    return rng(-1000, 1000)
end

-- Restates the rule: a whole number from 0 to 100.
local function expectedValid(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
        and v == math.floor(v) and v >= 0 and v <= 100
end

describe("mfp_settings battery threshold", function()
    -- Feature: wake-cycle, Property 5: The battery threshold accepts exactly the whole numbers from 0 to 100
    -- **Validates: Requirements 2.2, 2.3, 2.4**
    it("Property 5: accepts exactly the whole numbers from 0 to 100", function()
        G.property("battery threshold", 200, function(rng)
            local stored = anyValue(rng)
            local candidate = anyValue(rng)

            -- Reading: the stored value when valid, otherwise the default 20.
            local store = fakeStore({ [KEY] = stored })
            local s = Settings.new(store)
            local before = expectedValid(stored) and stored or 20
            assert.are.equal(before, s:getMinBattery())
            assert.are.equal(expectedValid(stored), Settings.validBattery(stored))

            -- Writing: stored and flushed only when valid; otherwise unchanged.
            local ok = s:setMinBattery(candidate)
            if expectedValid(candidate) then
                assert.is_true(ok)
                assert.are.equal(candidate, s:getMinBattery())
                assert.are.equal(candidate, store.data[KEY])
                assert.are.equal(1, store.flushes)
            else
                assert.is_false(ok)
                assert.are.equal(before, s:getMinBattery())
                -- NaN is never equal to itself, so compare with a NaN-safe check.
                local kept = store.data[KEY]
                assert.is_true(kept == stored or (kept ~= kept and stored ~= stored))
                assert.are.equal(0, store.flushes)
            end
        end)
    end)
end)
