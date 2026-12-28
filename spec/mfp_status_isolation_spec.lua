-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Tests for mfp_status isolation: the saved state is not modified (Property 5).
-- Properties 6 and 10 are appended below as their own describe blocks.
local Status = require("mfp_status")
local G = require("helpers.generator")

local NOW = 1700000000
local HOUR = 3600
local NEEDS = { "fullness", "happiness", "energy", "hygiene" }

local function deepCopy(v)
    if type(v) ~= "table" then return v end
    local c = {}
    for k, x in pairs(v) do c[k] = deepCopy(x) end
    return c
end

-- Returns a catalog with one monster that has a drawing and a next form.
local function catalogFor(id)
    return {
        by_id = {
            [id] = {
                name = "Test", evolves_to = "next", evolves_with = 10, evolves_days = 2,
                rows = { normal = { { "##", "=-" } }, sad = { { "o#" } } },
            },
            next = { name = "Next" },
        },
        starters = { id },
    }
end

describe("mfp_status.build, saved state isolation", function()
    -- Feature: pet-status-share, Property 5
    -- Validates: Requirements 4.1, 5.1, 5.2
    it("leaves the saved state deeply equal, including updated_at and album", function()
        G.property("Feature: pet-status-share, Property 5", 150, function(rng)
            local s = G.newState(rng, NOW)
            for _, k in ipairs(NEEDS) do s[k] = rng(0, 1000) / 10 end
            s.updated_at = NOW - rng(0, 40 * 24) * HOUR
            s.album = { [s.monster] = true }
            for i = 1, rng(0, 4) do s.album["m" .. i] = rng(2) == 1 end
            if rng(3) == 1 then s.departed = true end
            if rng(3) == 1 then s.notice = { kind = "evolved", from = "a", to = "b" } end
            local before = deepCopy(s)
            local later = NOW + rng(-5, 40 * 24) * HOUR + rng(0, 3599)
            local out = Status.build{
                saved = s, now = later, care_mode = rng(2) == 1,
                catalog = catalogFor(s.monster), translate = function(x) return x end,
            }
            assert.is_table(out)
            assert.are.same(before, s)
            assert.are.equal(before.updated_at, s.updated_at)
            assert.are.same(before.album, s.album)
        end)
    end)
end)

-- Collects every table reachable from v into the set seen.
local function collectTables(v, seen)
    if type(v) ~= "table" then return seen end
    seen[v] = true
    for _, x in pairs(v) do collectTables(x, seen) end
    return seen
end

-- Changes every field of v in place, recursively, and adds a new key to each table.
local function mutateAll(v)
    for k, x in pairs(v) do
        if type(x) == "table" then
            mutateAll(x)
        elseif type(x) == "number" then
            v[k] = x + 1000
        elseif type(x) == "boolean" then
            v[k] = not x
        else
            v[k] = tostring(x) .. "!"
        end
    end
    v.extra = {}
end

describe("mfp_status.build, returned data isolation", function()
    -- Feature: pet-status-share, Property 6
    -- Validates: Requirements 3.14, 5.8, 7.11, 7.12
    it("is unaffected by changes to an earlier Status and shares no table", function()
        G.property("Feature: pet-status-share, Property 6", 150, function(rng)
            local s = G.newState(rng, NOW)
            for _, k in ipairs(NEEDS) do s[k] = rng(0, 100) end
            s.updated_at = NOW - rng(0, 10 * 24) * HOUR
            s.sleeping = rng(2) == 1
            local catalog = catalogFor(s.monster)
            -- Without a sad frame, a sad or sleeping pose gets an icon.
            if rng(2) == 1 then catalog.by_id[s.monster].rows = { normal = { { "##", "=-" } } } end
            local opts = {
                saved = s, now = NOW + rng(0, 48) * HOUR, care_mode = rng(2) == 1,
                catalog = catalog, translate = function(x) return x end,
            }
            local first = Status.build(opts)
            assert.is_table(first)
            assert.is_table(first.sprite)
            local pristine = deepCopy(first)
            mutateAll(first)
            local second = Status.build(opts)
            assert.are.same(pristine, second)
            local a, b = collectTables(first, {}), collectTables(second, {})
            for t in pairs(b) do assert.is_nil(a[t]) end
        end)
    end)
end)

describe("mfp_status.build, evolution data isolation", function()
    -- Feature: pet-status-share, Property 10
    -- Validates: Requirements 10.15
    it("keeps the next Status evolution equal and apart from a modified one", function()
        G.property("Feature: pet-status-share, Property 10", 150, function(rng)
            local s = G.newState(rng, NOW)
            -- Well-fed and recent, so Care Mode never marks the pet departed.
            for _, k in ipairs(NEEDS) do s[k] = rng(50, 100) end
            s.updated_at = NOW - rng(0, 24) * HOUR
            s.sleeping = false
            s.departed = nil
            local opts = {
                saved = s, now = NOW + rng(0, 12) * HOUR, care_mode = rng(2) == 1,
                catalog = catalogFor(s.monster), translate = function(x) return x end,
            }
            local first = Status.build(opts)
            assert.is_table(first)
            assert.is_table(first.evolution)
            local pristine = deepCopy(first.evolution)
            mutateAll(first.evolution)
            local second = Status.build(opts)
            assert.is_table(second.evolution)
            assert.are.same(pristine, second.evolution)
            local a, b = collectTables(first.evolution, {}), collectTables(second.evolution, {})
            for t in pairs(b) do assert.is_nil(a[t]) end
        end)
    end)
end)
