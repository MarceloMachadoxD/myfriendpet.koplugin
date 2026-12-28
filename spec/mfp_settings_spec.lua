-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Tests for mfp_settings: interval validation, defaults and storage.
local Settings = require("mfp_settings")
local G = require("helpers.generator")

-- Returns a fake store backed by a table. opts.flush_error makes flush raise.
local function fakeStore(initial, opts)
    local store = { data = initial or {}, flushes = 0 }
    function store:readSetting(key) return self.data[key] end
    function store:saveSetting(key, value) self.data[key] = value end
    function store:flush()
        self.flushes = self.flushes + 1
        if opts and opts.flush_error then error("disk full") end
    end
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
        local specials = { 0 / 0, math.huge, -math.huge, -1, 0, 4.999, 5.5 }
        return specials[rng(1, #specials)]
    end
    if kind == 6 then return rng(-50, 4) end
    if kind == 7 then return rng(5, 3000) end
    if kind == 8 then return rng(5, 3000) + 0.5 end
    return rng(-100000, 100000)
end

-- Restates the rule: a finite whole number of at least 5.
local function expectedOk(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
        and v == math.floor(v) and v >= 5
end

describe("mfp_settings", function()
    it("lists the presets, minimum and default threshold", function()
        assert.are.same({ 0, 60, 180, 360, 720, 1440 }, Settings.PRESETS)
        assert.are.equal(5, Settings.MIN_INTERVAL)
        assert.are.equal(20, Settings.DEFAULT_MIN_BATTERY)
        assert.are.equal("myfriendpet_interval", Settings.KEYS.interval)
        assert.are.equal("myfriendpet_min_battery", Settings.KEYS.min_battery)
    end)

    it("uses the defaults on an empty store", function()
        local s = Settings.new(fakeStore())
        assert.are.equal(0, s:getIntervalMinutes())
        assert.are.equal(20, s:getMinBattery())
    end)

    it("keeps stored 60, 120 and 240 unchanged", function()
        for _, m in ipairs({ 60, 120, 240 }) do
            local s = Settings.new(fakeStore({ myfriendpet_interval = m }))
            assert.are.equal(m, s:getIntervalMinutes())
        end
    end)

    it("treats an invalid stored interval as off", function()
        local s = Settings.new(fakeStore({ myfriendpet_interval = 3 }))
        assert.are.equal(0, s:getIntervalMinutes())
    end)

    it("warns only below 60 minutes", function()
        assert.is_true(Settings.validateInterval(5).warn_short)
        assert.is_true(Settings.validateInterval(59).warn_short)
        assert.is_false(Settings.validateInterval(60).warn_short)
        assert.is_false(Settings.validateInterval(4).warn_short)
    end)

    it("logs a flush failure and still stores the value", function()
        local logs = {}
        local store = fakeStore({}, { flush_error = true })
        local s = Settings.new(store, function(msg) logs[#logs + 1] = msg end)
        assert.is_true(s:setIntervalMinutes(60))
        assert.are.equal(60, s:getIntervalMinutes())
        assert.are.equal(1, #logs)
        assert.is_truthy(logs[1]:find("^MyFriend%.PET:"))
    end)

    it("flushes after an accepted value and not after a rejected one", function()
        local store = fakeStore()
        local s = Settings.new(store)
        assert.is_false(s:setIntervalMinutes(4))
        assert.are.equal(0, store.flushes)
        assert.is_true(s:setIntervalMinutes(0))
        assert.are.equal(1, store.flushes)
    end)

    -- Feature: wake-cycle, Property 1: Interval validation accepts exactly the finite whole numbers of at least 5
    -- **Validates: Requirements 1.3, 1.5, 9.4**
    it("Property 1: validateInterval accepts exactly finite whole numbers of at least 5", function()
        G.property("validateInterval", 200, function(rng)
            local v = anyValue(rng)
            local r = Settings.validateInterval(v)
            assert.are.equal(expectedOk(v), r.ok)
            if r.ok then
                assert.are.equal(v, r.minutes)
                assert.are.equal(v < 60, r.warn_short)
            else
                assert.is_nil(r.minutes)
                assert.is_false(r.warn_short)
            end
        end)
    end)
end)
