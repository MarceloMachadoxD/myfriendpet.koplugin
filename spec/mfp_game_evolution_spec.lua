-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Tests of Game.evolution and Game.formDue against Game.check (no KOReader).
local Game = require("mfp_game")
local G = require("helpers.generator")
local Catalog = require("helpers.catalog")

local NOW = 1700000000
local DAY = 86400

local function deepCopy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = deepCopy(v) end
    return c
end

local function deepEqual(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for k, v in pairs(a) do
        if not deepEqual(v, b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

local function one() return 1 end

-- A rand that fails when called.
local function forbiddenRand()
    error("rand must not be called")
end

-- Returns a random catalog list. Links may point to a missing id or to nothing.
local function randomList(rng)
    local n = rng(1, 6)
    local ids = {}
    for i = 1, n do ids[i] = "m" .. i end
    local function link()
        local r = rng(1, 4)
        if r == 1 then return nil end
        if r == 2 then return "ghost" end
        return ids[rng(1, n)]
    end
    local list = {}
    for i = 1, n do
        table.insert(list, {
            id = ids[i], evolves_to = link(), evolves_bad = link(),
            evolves_with = rng(0, 30), evolves_days = rng(0, 5),
        })
    end
    return list, ids
end

-- Returns a catalog and a flag telling whether every starter exists.
-- kind: 1 default starters, 2 empty, 3 with a missing id.
local function randomCatalog(rng)
    local list, ids = randomList(rng)
    local kind = rng(1, 4)
    local catalog
    if kind == 2 then
        catalog = Catalog.build(list, { starters = {} })
    elseif kind == 3 then
        catalog = Catalog.build(list, { starters = { ids[rng(1, #ids)], "ghost" } })
    else
        catalog = Catalog.build(list)
    end
    local allExist = true
    for _, id in ipairs(catalog.starters) do
        if not catalog.by_id[id] then allExist = false end
    end
    return catalog, allExist, ids
end

local function randomState(rng, ids, care_mode)
    local s = Game.new(ids[rng(1, #ids)], NOW)
    s.form_pages = rng(0, 40)
    s.fullness, s.happiness = rng(0, 100), rng(0, 100)
    s.energy, s.hygiene = rng(0, 100), rng(0, 100)
    if care_mode then
        s.form_since = NOW - rng(0, 6 * DAY)
        if rng(5) == 1 then s.form_since = nil end
        s.care_hours = rng(0, 200)
        s.care_sum = rng(0, 100) * s.care_hours
        s.neglect_hours = rng(0, 120)
        s.departed = rng(6) == 1
    end
    return s
end

describe("Game.evolution", function()
    it("agrees with Game.check #property", function()
        -- Feature: pet-status-share, Property 9
        -- Validates: Requirements 10.4-10.13, 10.16
        G.property("evolution agrees with check", 200, function(rng)
            local catalog, allExist, ids = randomCatalog(rng)
            local care_mode = rng(2) == 1
            local s = randomState(rng, ids, care_mode)
            local before = deepCopy(s)
            local evo = Game.evolution(s, catalog, care_mode, NOW)

            assert(deepEqual(s, before), "state was changed")
            assert(s.notice == nil, "notice was set")

            local copy = deepCopy(s)
            local changed = Game.check(copy, catalog, care_mode, NOW, one)

            local def = catalog.by_id[s.monster]
            if not def or (care_mode and s.departed) then
                assert(evo == nil, "expected nil forecast")
                return
            end
            assert(evo ~= nil, "expected a forecast")

            local ready = evo.ready
            if allExist then
                assert(ready == (changed == true),
                    "ready=" .. tostring(ready) .. " check=" .. tostring(changed))
            elseif ready then
                -- A missing starter never gives a capture forecast.
                local good = not care_mode or Game.care(s) >= Game.GOOD_CARE_MIN
                local target = good and def.evolves_to or def.evolves_bad
                assert(target and catalog.by_id[target], "ready without a real target")
            end

            assert(evo.progress == math.floor(evo.progress))
            assert(evo.progress >= 0 and evo.progress <= 100)
            assert(evo.remaining == math.floor(evo.remaining) and evo.remaining >= 0)
            if evo.remaining == 0 then assert(evo.progress == 100) end
            if ready then assert(evo.remaining == 0) end
            assert(evo.unit == (care_mode and "days" or "pages"))
            assert(evo.kind == (def.evolves_to and "evolve" or "new_monster"))
        end)
    end)

    it("never calls rand or sets notice", function()
        local catalog = Catalog.build({ { id = "a", evolves_with = 0, evolves_days = 0 } })
        local s = Game.new("a", NOW)
        local saved = math.random
        math.random = forbiddenRand
        local ok, evo = pcall(Game.evolution, s, catalog, false, NOW)
        math.random = saved
        assert.is_true(ok)
        assert.is_true(evo.ready)
        assert.is_nil(s.notice)
    end)

    local chain = function()
        return Catalog.build({
            { id = "a", evolves_to = "b", evolves_bad = "x", evolves_with = 10, evolves_days = 2 },
            { id = "b", evolves_with = 12, evolves_days = 3 },
            { id = "x", evolves_with = 12, evolves_days = 3 },
        })
    end

    it("reading mode: one page before the threshold is not ready", function()
        local s = Game.new("a", NOW)
        s.form_pages = 9
        local evo = Game.evolution(s, chain(), false, NOW)
        assert.is_false(evo.ready)
        assert.are.equal(1, evo.remaining)
        assert.are.equal(90, evo.progress)
        assert.are.equal("evolve", evo.kind)
        assert.are.equal("pages", evo.unit)
    end)

    it("reading mode: at the threshold is ready", function()
        local s = Game.new("a", NOW)
        s.form_pages = 10
        local evo = Game.evolution(s, chain(), false, NOW)
        assert.is_true(evo.ready)
        assert.are.equal(0, evo.remaining)
        assert.are.equal(100, evo.progress)
    end)

    it("Care Mode: one second before and at the threshold", function()
        local s = Game.new("a", NOW)
        s.form_since = NOW - 2 * DAY + 1
        local evo = Game.evolution(s, chain(), true, NOW)
        assert.is_false(evo.ready)
        assert.are.equal(1, evo.remaining) -- rounded up to a whole day
        assert.are.equal("days", evo.unit)
        s.form_since = NOW - 2 * DAY
        evo = Game.evolution(s, chain(), true, NOW)
        assert.is_true(evo.ready)
        assert.are.equal(0, evo.remaining)
        assert.are.equal(100, evo.progress)
    end)

    it("evolves_with = 0 is ready at once with progress 100", function()
        local catalog = Catalog.build({
            { id = "a", evolves_to = "b", evolves_with = 0 },
            { id = "b", evolves_with = 5 },
        })
        local evo = Game.evolution(Game.new("a", NOW), catalog, false, NOW)
        assert.is_true(evo.ready)
        assert.are.equal(100, evo.progress)
        assert.are.equal(0, evo.remaining)
    end)

    it("end of family with good care forecasts a capture", function()
        local catalog = Catalog.build({
            { id = "a", evolves_to = "b", evolves_with = 1 },
            { id = "b", evolves_with = 1, evolves_days = 1 },
        }, { starters = { "a" } })
        local s = Game.new("b", NOW)
        s.form_pages = 1
        local evo = Game.evolution(s, catalog, false, NOW)
        assert.is_true(evo.ready)
        assert.are.equal("new_monster", evo.kind)
    end)

    it("end of family with poor care in Care Mode is not ready", function()
        local catalog = Catalog.build({
            { id = "a", evolves_to = "b", evolves_with = 1, evolves_days = 1 },
            { id = "b", evolves_with = 1, evolves_days = 1 },
        }, { starters = { "a" } })
        local s = Game.new("b", NOW)
        s.form_since = NOW - 5 * DAY
        s.care_hours, s.care_sum = 10, 10 * 20
        local evo = Game.evolution(s, catalog, true, NOW)
        assert.is_false(evo.ready)
        assert.are.equal(0, evo.remaining)
        assert.are.equal(100, evo.progress)
        local copy = deepCopy(s)
        assert.is_nil(Game.check(copy, catalog, true, NOW, one))
    end)

    it("missing target is not ready", function()
        local catalog = Catalog.build({
            { id = "a", evolves_to = "ghost", evolves_with = 1 },
        })
        local s = Game.new("a", NOW)
        s.form_pages = 5
        assert.is_false(Game.evolution(s, catalog, false, NOW).ready)
    end)

    it("empty starters at the end of a family is not ready", function()
        local catalog = Catalog.build({ { id = "a", evolves_with = 1 } }, { starters = {} })
        local s = Game.new("a", NOW)
        s.form_pages = 5
        assert.is_false(Game.evolution(s, catalog, false, NOW).ready)
    end)

    it("a missing starter is not ready in the capture case", function()
        local catalog = Catalog.build({ { id = "a", evolves_with = 1 } },
            { starters = { "a", "ghost" } })
        local s = Game.new("a", NOW)
        s.form_pages = 5
        assert.is_false(Game.evolution(s, catalog, false, NOW).ready)
    end)

    it("unknown monster gives nil", function()
        local s = Game.new("nobody", NOW)
        assert.is_nil(Game.evolution(s, chain(), false, NOW))
    end)

    it("departed in Care Mode gives nil, but not in reading mode", function()
        local s = Game.new("a", NOW)
        s.departed = true
        s.form_pages = 10
        assert.is_nil(Game.evolution(s, chain(), true, NOW))
        assert.is_true(Game.evolution(s, chain(), false, NOW).ready)
    end)

    it("neglect past the limit is not ready in Care Mode", function()
        local s = Game.new("a", NOW)
        s.form_since = NOW - 5 * DAY
        s.neglect_hours = Game.HOURS_UNTIL_DEPARTURE
        assert.is_false(Game.evolution(s, chain(), true, NOW).ready)
        assert.is_false(s.departed)
    end)
end)

describe("Game.formDue", function()
    local def = { evolves_with = 10, evolves_days = 2 }

    it("reading mode: before and at the threshold", function()
        local s = { form_pages = 9, born_at = NOW }
        local due, progress, left = Game.formDue(s, def, false, NOW)
        assert.is_false(due)
        assert.are.equal(1, left)
        assert.is_true(progress > 0.89 and progress < 0.91)
        s.form_pages = 10
        due, progress, left = Game.formDue(s, def, false, NOW)
        assert.is_true(due)
        assert.are.equal(1, progress)
        assert.are.equal(0, left)
    end)

    it("Care Mode: one second before and at the threshold", function()
        local s = { form_since = NOW - 2 * DAY + 1, born_at = NOW - 9 * DAY }
        local due, _, left = Game.formDue(s, def, true, NOW)
        assert.is_false(due)
        assert.are.equal(1, left)
        s.form_since = NOW - 2 * DAY
        due, _, left = Game.formDue(s, def, true, NOW)
        assert.is_true(due)
        assert.are.equal(0, left)
    end)

    it("Care Mode falls back to born_at", function()
        local s = { born_at = NOW - 3 * DAY }
        assert.is_true((Game.formDue(s, def, true, NOW)))
    end)

    it("a zero threshold is due with progress 1", function()
        local s = { form_pages = 0, born_at = NOW }
        local due, progress, left = Game.formDue(s, { evolves_with = 0 }, false, NOW)
        assert.is_true(due)
        assert.are.equal(1, progress)
        assert.are.equal(0, left)
    end)

    it("does not change the state", function()
        local s = { form_pages = 4, born_at = NOW }
        local before = deepCopy(s)
        Game.formDue(s, def, false, NOW)
        assert.is_true(deepEqual(s, before))
    end)
end)
