-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Tests for the time-dependent rules of mfp_game: update, care, mood and resetCare.
local Game = require("mfp_game")
local G = require("helpers.generator")

local NOW = 1700000000
local HOUR = 3600
local EPS = 1e-6

-- Returns a shallow copy of the state, with a copy of the album.
local function snapshot(s)
    local c = {}
    for k, v in pairs(s) do c[k] = v end
    c.album = {}
    for k, v in pairs(s.album or {}) do c.album[k] = v end
    return c
end

-- Returns a plain state with chosen needs, awake, with no care history.
local function make(fullness, happiness, energy, hygiene, sleeping)
    local s = Game.new("gotinha", NOW)
    s.fullness, s.happiness, s.energy, s.hygiene = fullness, happiness, energy, hygiene
    s.sleeping = sleeping or false
    return s
end

-- Reference for Game.mood, written separately from the module: first matching rule wins.
local function referenceMood(s)
    if s.sleeping then return "sleeping" end
    if s.fullness < 30 then return "sad" end
    if s.hygiene < 40 then return "sad" end
    if s.energy < 25 then return "sad" end
    if s.happiness < 30 then return "sad" end
    if (s.fullness + s.happiness + s.energy + s.hygiene) / 4 >= 75 then return "happy" end
    return "normal"
end

describe("mfp_game.update, sleeping", function()
    it("wakes the monster when energy reaches 100", function()
        local s = make(70, 70, 90, 90, true)
        Game.update(s, NOW + HOUR)
        assert.are.equal(100, s.energy)
        assert.is_false(s.sleeping)
    end)

    it("keeps the monster asleep while energy is below 100", function()
        local s = make(70, 70, 50, 90, true)
        Game.update(s, NOW + HOUR)
        assert.are.equal(70, s.energy)
        assert.is_true(s.sleeping)
    end)
end)

describe("mfp_game.care", function()
    it("returns the current average with less than 1 hour of history", function()
        local s = make(40, 60, 80, 100)
        s.care_hours, s.care_sum = 0.5, 999
        assert.are.equal(70, Game.care(s))
        s.care_hours = 0
        assert.are.equal(70, Game.care(s))
    end)

    it("returns the stored average from 1 hour of history", function()
        local s = make(40, 60, 80, 100)
        s.care_hours, s.care_sum = 2, 90
        assert.are.equal(45, Game.care(s))
    end)
end)

describe("mfp_game.mood boundaries", function()
    local function pose(s) return (Game.mood(s)) end

    it("sleeping beats every other rule", function()
        assert.are.equal("sleeping", pose(make(0, 0, 0, 0, true)))
    end)

    it("hungry below 30 fullness, not at 30", function()
        assert.are.equal("sad", pose(make(29.99, 100, 100, 100)))
        assert.are_not.equal("sad", pose(make(30, 100, 100, 100)))
    end)

    it("dirty below 40 hygiene, not at 40", function()
        assert.are.equal("sad", pose(make(100, 100, 100, 39.99)))
        assert.are_not.equal("sad", pose(make(100, 100, 100, 40)))
    end)

    it("sleepy below 25 energy, not at 25", function()
        assert.are.equal("sad", pose(make(100, 100, 24.99, 100)))
        assert.are_not.equal("sad", pose(make(100, 100, 25, 100)))
    end)

    it("bored below 30 happiness, not at 30", function()
        assert.are.equal("sad", pose(make(100, 29.99, 100, 100)))
        assert.are_not.equal("sad", pose(make(100, 30, 100, 100)))
    end)

    it("happy from an average of 75, normal below it", function()
        assert.are.equal("happy", pose(make(75, 75, 75, 75)))
        assert.are.equal("normal", pose(make(75, 75, 75, 74.99)))
    end)

    it("the phrase follows the winning rule", function()
        local _, hungry = Game.mood(make(0, 0, 0, 0))
        assert.are.equal("I'm hungry...", hungry)
        local _, dirty = Game.mood(make(100, 100, 100, 0))
        assert.are.equal("I need a bath.", dirty)
        local _, sleepy = Game.mood(make(100, 100, 0, 100))
        assert.are.equal("So sleepy...", sleepy)
        local _, bored = Game.mood(make(100, 0, 100, 100))
        assert.are.equal("Play with me?", bored)
    end)
end)

describe("mfp_game, time and care properties", function()
    -- Feature: test-coverage, Property 9: Clock jumps are bounded
    -- **Validates: Requirements 4.2, 4.3**
    it("caps a jump at 30 days and ignores a clock that went back", function()
        G.property("clock jumps are bounded", 100, function(rng)
            local base = G.newState(rng, NOW)
            local over = 30 * 86400 + rng(1, 10 * 86400)

            local a, b = snapshot(base), snapshot(base)
            Game.update(a, NOW + 30 * 86400)
            Game.update(b, NOW + over)
            a.updated_at, b.updated_at = nil, nil
            assert.are.same(a, b)

            local c = snapshot(base)
            local back = NOW - rng(0, 100 * 86400)
            Game.update(c, back)
            local expected = snapshot(base)
            expected.updated_at = back
            assert.are.same(expected, c)
        end)
    end)

    -- Feature: test-coverage, Property 10: Care bookkeeping stays in range
    -- **Validates: Requirements 4.1, 4.4**
    it("care_hours grows by the hours applied and the average stays in 0..100", function()
        G.property("care bookkeeping stays in range", 100, function(rng)
            local s = G.newState(rng, NOW)
            local prior = rng(0, 50)
            s.care_hours = prior
            s.care_sum = prior * rng(0, 100)
            local seconds = rng(0, 40 * 86400)
            Game.update(s, NOW + seconds)

            local applied = math.min(seconds / 3600, 24 * 30)
            assert.is_true(math.abs(s.care_hours - (prior + applied)) < EPS)
            if s.care_hours > 0 then
                local avg = s.care_sum / s.care_hours
                assert.is_true(avg >= -EPS and avg <= 100 + EPS, "average out of range: " .. avg)
            end
            if s.energy >= 100 then assert.is_false(s.sleeping) end
        end)
    end)

    -- Feature: test-coverage, Property 11: Mood follows the priority order
    -- **Validates: Requirements 4.5**
    it("mood equals the reference priority function", function()
        G.property("mood follows the priority order", 100, function(rng)
            local s = G.newState(rng, NOW)
            -- Whole numbers hit the thresholds often; half steps cover the averages.
            s.fullness = rng(0, 200) / 2
            s.happiness = rng(0, 200) / 2
            s.energy = rng(0, 200) / 2
            s.hygiene = rng(0, 200) / 2
            local pose, phrase = Game.mood(s)
            assert.are.equal(referenceMood(s), pose)
            assert.is_string(phrase)
        end)
    end)

    -- Feature: test-coverage, Property 12: resetCare sets start values and is idempotent
    -- **Validates: Requirements 4.7**
    it("resetCare sets the start values and a second call changes nothing", function()
        G.property("resetCare is idempotent", 100, function(rng)
            local s = G.newState(rng, NOW)
            s.care_sum, s.care_hours = rng(0, 5000), rng(0, 100)
            s.neglect_hours, s.departed = rng(0, 200), rng(2) == 1
            local at = NOW + rng(0, 10 * 86400)

            Game.resetCare(s, at)
            assert.are.equal(at, s.form_since)
            assert.are.equal(0, s.care_sum)
            assert.are.equal(0, s.care_hours)
            assert.are.equal(0, s.neglect_hours)
            assert.is_false(s.departed)

            local once = snapshot(s)
            Game.resetCare(s, at)
            assert.are.same(once, s)
        end)
    end)
end)
