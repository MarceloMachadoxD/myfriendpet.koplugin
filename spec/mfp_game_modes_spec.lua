-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Property test: evolution depends only on the active mode.
-- Feature: pending-fixes, Property 7
local Game = require("mfp_game")
local G = require("helpers.generator")

local function deepCopy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = deepCopy(x) end
    return t
end

-- Small catalog: a -> b (good) / c (bad); b, c and d are final forms.
local function makeCatalog(rng)
    local function mon(id, to, bad)
        return { id = id, evolves_to = to, evolves_bad = bad,
                 evolves_with = rng(1, 50), evolves_days = rng(1, 10) }
    end
    return {
        by_id = { a = mon("a", "b", "c"), b = mon("b"), c = mon("c"), d = mon("d") },
        starters = { "a", "d" },
    }
end

local function fixedRand() return 1 end

-- Runs check on a copy of s and returns the result flag and the final state.
local function run(s, catalog, careMode, now)
    local copy = deepCopy(s)
    local changed = Game.check(copy, catalog, careMode, now, fixedRand)
    return changed, copy
end

local function assertSameTable(a, b, path)
    path = path or "state"
    if type(a) ~= "table" or type(b) ~= "table" then
        assert(a == b, string.format("%s differs: %s vs %s", path, tostring(a), tostring(b)))
        return
    end
    for k, v in pairs(a) do assertSameTable(v, b[k], path .. "." .. tostring(k)) end
    for k in pairs(b) do assert(a[k] ~= nil, path .. "." .. tostring(k) .. " only in second") end
end

describe("Game.check mode independence", function()
    local NOW = 1700000000

    it("reading mode ignores the days spent in the form", function()
        -- **Validates: Requirements 3.8**
        G.property("reading mode ignores days", 100, function(rng)
            local catalog = makeCatalog(rng)
            local s = G.newState(rng, NOW)
            s.monster = ({ "a", "b", "c", "d" })[rng(4)]
            s.base = "a"
            s.album = { [s.monster] = true }
            s.form_since = NOW - rng(0, 20) * 86400
            s.born_at = s.form_since
            local other = deepCopy(s)
            other.form_since = NOW - rng(0, 20) * 86400
            other.born_at = other.form_since

            local c1, s1 = run(s, catalog, false, NOW)
            local c2, s2 = run(other, catalog, false, NOW)
            assert(c1 == c2, "result changed with the days in the form")
            -- The time fields may differ; everything else must be equal.
            for _, st in ipairs({ s1, s2 }) do st.form_since, st.born_at = nil, nil end
            assertSameTable(s1, s2)
        end)
    end)

    it("Care Mode ignores the pages read in the form", function()
        -- **Validates: Requirements 3.8**
        G.property("care mode ignores pages", 100, function(rng)
            local catalog = makeCatalog(rng)
            local s = G.newState(rng, NOW)
            s.monster = ({ "a", "b", "c", "d" })[rng(4)]
            s.base = "a"
            s.album = { [s.monster] = true }
            s.form_since = NOW - rng(0, 20) * 86400
            s.born_at = s.form_since
            s.care_hours = rng(0, 100)
            s.care_sum = s.care_hours * rng(0, 100)
            s.departed = false
            local other = deepCopy(s)
            other.form_pages = rng(0, 500)

            local c1, s1 = run(s, catalog, true, NOW)
            local c2, s2 = run(other, catalog, true, NOW)
            assert(c1 == c2, "result changed with the pages read in the form")
            -- form_pages is reset or kept by the rules; compare everything else.
            s1.form_pages, s2.form_pages = nil, nil
            assertSameTable(s1, s2)
        end)
    end)
end)
