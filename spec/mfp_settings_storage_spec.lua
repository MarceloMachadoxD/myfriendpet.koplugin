-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Tests for mfp_settings interval storage: a rejected value never changes the store.
local Settings = require("mfp_settings")
local G = require("helpers.generator")

-- Returns a fake store backed by a table. It counts saves and flushes.
local function fakeStore(initial)
    local store = { data = initial or {}, saves = 0, flushes = 0 }
    function store:readSetting(key) return self.data[key] end
    function store:saveSetting(key, value)
        self.saves = self.saves + 1
        self.data[key] = value
    end
    function store:flush() self.flushes = self.flushes + 1 end
    return store
end

-- Returns a random value of any type, biased toward the interesting numbers.
local function anyValue(rng)
    local kind = rng(1, 9)
    if kind == 1 then return nil end
    if kind == 2 then return rng(2) == 1 end
    if kind == 3 then return "10" end
    if kind == 4 then return {} end
    if kind == 5 then
        local specials = { 0 / 0, math.huge, -math.huge, -1, 0, 4.999, 5.5, 5, 60 }
        return specials[rng(1, #specials)]
    end
    if kind == 6 then return rng(-50, 4) end
    if kind == 7 then return rng(5, 3000) end
    if kind == 8 then return rng(5, 3000) + 0.5 end
    return rng(-100000, 100000)
end

-- Restates the rule: 0, or a finite whole number of at least 5.
local function expectedAccepted(v)
    if v == 0 then return true end
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
        and v == math.floor(v) and v >= 5
end

describe("mfp_settings interval storage", function()
    it("keeps the old value when a rejected interval is set", function()
        local store = fakeStore({ myfriendpet_interval = 60 })
        local s = Settings.new(store)
        assert.is_false(s:setIntervalMinutes(4))
        assert.is_false(s:setIntervalMinutes(7.5))
        assert.is_false(s:setIntervalMinutes("30"))
        assert.are.equal(60, store.data.myfriendpet_interval)
        assert.are.equal(0, store.saves)
    end)

    -- Feature: wake-cycle, Property 3: A rejected interval never changes the store, an accepted one round-trips
    -- **Validates: Requirements 1.2, 1.4, 1.6, 9.4**
    it("Property 3: rejected intervals leave the store alone, accepted ones round-trip", function()
        G.property("interval storage", 200, function(rng)
            local previous = anyValue(rng)
            local candidate = anyValue(rng)
            local store = fakeStore({ myfriendpet_interval = previous })
            local s = Settings.new(store)

            local result = s:setIntervalMinutes(candidate)

            if expectedAccepted(candidate) then
                assert.is_true(result)
                assert.are.equal(candidate, store.data.myfriendpet_interval)
                assert.are.equal(candidate, s:getIntervalMinutes())
                assert.are.equal(1, store.saves)
                assert.are.equal(1, store.flushes)
            else
                assert.is_false(result)
                -- Raw stored value is untouched, even when it was itself invalid.
                local same = store.data.myfriendpet_interval == previous
                    or (previous ~= previous and store.data.myfriendpet_interval ~= store.data.myfriendpet_interval)
                assert.is_true(same)
                assert.are.equal(0, store.saves)
                assert.are.equal(0, store.flushes)
            end
        end)
    end)
end)
