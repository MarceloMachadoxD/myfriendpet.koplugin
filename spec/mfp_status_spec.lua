-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Tests for mfp_status: the Status matches a reference projection of the saved state.
local Game = require("mfp_game")
local Status = require("mfp_status")
local G = require("helpers.generator")

local NOW = 1700000000
local HOUR = 3600
local NEEDS = { "fullness", "happiness", "energy", "hygiene" }

-- Marker translator: proves that phrase goes through the injected function.
local function marker(source) return "T<" .. source .. ">" end

local function deepCopy(v)
    if type(v) ~= "table" then return v end
    local c = {}
    for k, x in pairs(v) do c[k] = deepCopy(x) end
    return c
end

-- Reference model, written apart from the module: deep copy, update, mood, floor.
local function reference(saved, now, care_mode, name)
    local s = deepCopy(saved)
    Game.update(s, now)
    local pose, source = Game.mood(s)
    local ref = {
        version = 1,
        monster = s.monster,
        name = name or s.monster,
        needs = {},
        sleeping = s.sleeping == true,
        departed = (care_mode and s.departed == true) and true or false,
        pose = pose,
        phrase = marker(source),
        needs_care = pose == "sad",
    }
    for _, k in ipairs(NEEDS) do ref.needs[k] = math.floor(s[k]) end
    return ref
end

-- Asserts that the Status equals the reference. The evolution and sprite fields
-- are covered by other properties and are not compared here.
local function assertMatches(status, ref)
    assert.is_table(status)
    for _, k in ipairs({ "version", "monster", "name", "sleeping", "departed", "pose", "phrase", "needs_care" }) do
        assert.are.equal(ref[k], status[k], k)
    end
    for _, k in ipairs(NEEDS) do
        assert.are.equal(ref.needs[k], status.needs[k], "needs." .. k)
    end
end

local function catalogFor(id, name)
    return { by_id = { [id] = { name = name } }, starters = {} }
end

-- Returns a valid state with fractional needs, a random mode and time offset.
local function randomState(rng)
    local s = G.newState(rng, NOW)
    for _, k in ipairs(NEEDS) do s[k] = rng(0, 1000) / 10 end
    if rng(4) == 1 then s.departed = true end
    return s
end

describe("mfp_status.build, reference projection", function()
    -- Feature: pet-status-share, Property 3
    -- Validates: Requirements 3.1, 3.2, 3.5, 3.7, 3.8, 3.9, 3.10, 3.11, 4.1, 4.4
    it("matches the reference model for any valid state, time and mode", function()
        G.property("Feature: pet-status-share, Property 3", 150, function(rng)
            local saved = randomState(rng)
            local now = NOW + rng(-2 * HOUR, 40 * 24 * HOUR)
            local care_mode = rng(2) == 1
            local named = rng(2) == 1
            local catalog = named and catalogFor(saved.monster, "Name" .. rng(99)) or { by_id = {}, starters = {} }
            local status = Status.build{
                saved = saved, now = now, care_mode = care_mode,
                catalog = catalog, translate = marker,
            }
            local name = named and catalog.by_id[saved.monster].name or nil
            assertMatches(status, reference(saved, now, care_mode, name))
        end)
    end)
end)

describe("mfp_status.build, examples", function()
    local function state(f, h, e, y, sleeping)
        local s = Game.new("gotinha", NOW)
        s.fullness, s.happiness, s.energy, s.hygiene = f, h, e, y
        s.sleeping = sleeping or false
        return s
    end

    it("applies Game.DECAY for each awake hour", function()
        local st = Status.build{ saved = state(100, 100, 100, 100), now = NOW + 3 * HOUR,
            care_mode = false, catalog = { by_id = {}, starters = {} } }
        for _, k in ipairs(NEEDS) do
            assert.are.equal(100 - 3 * Game.DECAY[k], st.needs[k], k)
        end
    end)

    it("applies Game.SLEEP_RATE for each hour asleep", function()
        local st = Status.build{ saved = state(100, 50, 10, 100, true), now = NOW + 2 * HOUR,
            care_mode = false, catalog = { by_id = {}, starters = {} } }
        assert.are.equal(100 + 2 * Game.SLEEP_RATE.fullness, st.needs.fullness)
        assert.are.equal(50 + 2 * Game.SLEEP_RATE.happiness, st.needs.happiness)
        assert.are.equal(10 + 2 * Game.SLEEP_RATE.energy, st.needs.energy)
        assert.are.equal(100 + 2 * Game.SLEEP_RATE.hygiene, st.needs.hygiene)
        assert.is_true(st.sleeping)
        assert.are.equal("sleeping", st.pose)
        assert.is_false(st.needs_care)
    end)

    it("uses the name of the monster and falls back to its id", function()
        local saved = state(80, 80, 80, 80)
        local named = Status.build{ saved = saved, now = NOW, catalog = catalogFor("gotinha", "Gotinha") }
        assert.are.equal("Gotinha", named.name)
        assert.are.equal("gotinha", named.monster)
        local unknown = Status.build{ saved = saved, now = NOW, catalog = { by_id = {}, starters = {} } }
        assert.are.equal("gotinha", unknown.name)
        local nameless = Status.build{ saved = saved, now = NOW, catalog = catalogFor("gotinha", nil) }
        assert.are.equal("gotinha", nameless.name)
    end)

    it("translates the phrase through the injected function", function()
        local st = Status.build{ saved = state(10, 80, 80, 80), now = NOW, translate = marker,
            catalog = { by_id = {}, starters = {} } }
        assert.are.equal("T<I'm hungry...>", st.phrase)
        assert.are.equal("sad", st.pose)
        assert.is_true(st.needs_care)
    end)

    it("reports departed only in Care Mode", function()
        local saved = state(50, 50, 50, 50)
        saved.departed = true
        local catalog = { by_id = {}, starters = {} }
        assert.is_true(Status.build{ saved = saved, now = NOW, care_mode = true, catalog = catalog }.departed)
        assert.is_false(Status.build{ saved = saved, now = NOW, care_mode = false, catalog = catalog }.departed)
        saved.departed = nil
        assert.is_false(Status.build{ saved = saved, now = NOW, care_mode = true, catalog = catalog }.departed)
    end)

    it("keeps departed false when neglect passed the limit but the game has not set the flag", function()
        local saved = state(50, 50, 50, 50)
        saved.neglect_hours = Game.HOURS_UNTIL_DEPARTURE + 10
        local st = Status.build{ saved = saved, now = NOW, care_mode = true,
            catalog = { by_id = {}, starters = {} } }
        assert.is_false(st.departed)
        assert.is_not_true(saved.departed)
    end)
end)

describe("mfp_status.build, needs range", function()
    -- Feature: pet-status-share, Property 4
    -- Validates: Requirements 3.6, 4.2, 4.3
    it("gives integers from 0 to 100 for any state, including limits and long gaps", function()
        local LIMITS = { 0, 100 }
        G.property("Feature: pet-status-share, Property 4", 150, function(rng)
            local saved = randomState(rng)
            for _, k in ipairs(NEEDS) do
                local pick = rng(3)
                if pick == 1 then saved[k] = LIMITS[rng(2)] end
            end
            saved.sleeping = rng(2) == 1
            -- Up to 45 days, past the 30-day mark.
            local now = NOW + rng(0, 45 * 24 * HOUR)
            local status = Status.build{
                saved = saved, now = now, care_mode = rng(2) == 1,
                catalog = catalogFor(saved.monster, "N"), translate = marker,
            }
            assert.is_table(status)
            for _, k in ipairs(NEEDS) do
                local v = status.needs[k]
                assert.are.equal("number", type(v), k)
                assert.are.equal(v, math.floor(v), k .. " is not an integer")
                assert.is_true(v >= 0 and v <= 100, k .. " out of range: " .. tostring(v))
            end
        end)
    end)
end)
