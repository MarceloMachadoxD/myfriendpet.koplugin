-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Tests of Game.check, Game.draw and Game.brokenLinks safety (no KOReader).
local Game = require("mfp_game")
local G = require("helpers.generator")
local Catalog = require("helpers.catalog")

local NOW = 1700000000
local DAY = 86400

-- Chain a -> b (b is final), bad branch a -> x (x is final), plus a spare starter c.
local function standardCatalog()
    return Catalog.build({
        { id = "a", evolves_to = "b", evolves_bad = "x", evolves_with = 10, evolves_days = 2 },
        { id = "b", evolves_with = 12, evolves_days = 3 },
        { id = "x", evolves_with = 12, evolves_days = 3 },
        { id = "c", evolves_with = 12, evolves_days = 3 },
    })
end

-- Returns a state for monster `id`, just inside the form, with a given care average.
-- care_hours is fixed at 100, so care_sum = care * 100.
local function stateWith(id, care)
    local s = Game.new(id, NOW)
    s.care_hours = 100
    s.care_sum = care * 100
    s.neglect_hours = 0
    return s
end

local function deepCopy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = deepCopy(v) end
    return c
end

-- A rand that must never be called.
local function forbiddenRand()
    error("rand must not be called")
end

describe("mfp_game check, evolution", function()
    local catalog = standardCatalog()

    -- Feature: test-coverage, Property 3: Good evolution moves to the next form
    -- **Validates: Requirements 2.1, 2.4**
    it("moves to evolves_to when the threshold is reached with good care or in reading mode", function()
        G.property("good evolution", 100, function(rng)
            local care_mode = rng(2) == 1
            local s = stateWith("a", rng(50, 100))
            s.form_pages = 10 + rng(0, 20)
            local extra = rng(0, 5)
            s.form_since = NOW - 2 * DAY - extra * 3600
            s.neglect_hours = rng(0, Game.HOURS_UNTIL_DEPARTURE - 1)
            assert.is_true(Game.check(s, catalog, care_mode, NOW, rng))
            assert.are.equal("b", s.monster)
            assert.is_true(s.album.b)
            assert.are.equal(0, s.form_pages)
            assert.are.equal(0, s.care_hours)
            assert.are.equal("evolved", s.notice.kind)
            assert.are.equal("a", s.notice.from)
            assert.are.equal("b", s.notice.to)
        end)
    end)

    -- Feature: test-coverage, Property 4: Low care takes the bad branch
    -- **Validates: Requirements 2.2, 2.4**
    it("moves to evolves_bad in Care Mode when care is below the minimum", function()
        G.property("bad evolution", 100, function(rng)
            local s = stateWith("a", rng(0, 49))
            s.form_since = NOW - 2 * DAY - rng(0, 5) * 3600
            assert.is_true(Game.check(s, catalog, true, NOW, rng))
            assert.are.equal("x", s.monster)
            assert.is_true(s.album.x)
            assert.are.equal("evolved", s.notice.kind)
            assert.are.equal("x", s.notice.to)
        end)
    end)

    it("uses care exactly at the minimum as good, and just below as bad", function()
        local function run(care)
            local s = stateWith("a", care)
            s.form_since = NOW - 2 * DAY
            Game.check(s, catalog, true, NOW, math.random)
            return s.monster
        end
        assert.are.equal("x", run(49.99))
        assert.are.equal("b", run(50))
        assert.are.equal("b", run(50.01))
    end)
end)

describe("mfp_game check, capture from a final form", function()
    local catalog = standardCatalog()

    -- Feature: test-coverage, Property 5: Capture from a final form
    -- **Validates: Requirements 2.3**
    it("switches to a starter and sets a captured notice", function()
        G.property("capture", 100, function(rng)
            local care_mode = rng(2) == 1
            local s = stateWith("b", rng(50, 100))
            s.form_pages = 12 + rng(0, 10)
            s.form_since = NOW - 3 * DAY - rng(0, 5) * 3600
            local treats, pages = s.treats, s.pages
            local same = s
            assert.is_true(Game.check(s, catalog, care_mode, NOW, rng))
            assert.are.equal(same, s)
            local is_starter = false
            for _, id in ipairs(catalog.starters) do
                if id == s.monster then is_starter = true end
            end
            assert.is_true(is_starter)
            assert.are.equal("captured", s.notice.kind)
            assert.are.equal("b", s.notice.from)
            assert.are.equal(s.monster, s.notice.to)
            assert.is_true(s.album.b)
            assert.are.equal(treats, s.treats)
            assert.are.equal(pages, s.pages)
        end)
    end)

    -- Documents the confirmed behavior (Open Question 1): no capture with low care.
    it("leaves the state unchanged for a final form with low care in Care Mode", function()
        local s = stateWith("b", 10)
        s.form_since = NOW - 10 * DAY
        local before = deepCopy(s)
        assert.is_nil(Game.check(s, catalog, true, NOW, math.random))
        assert.are.same(before, s)
    end)
end)

describe("mfp_game check, thresholds", function()
    local catalog = standardCatalog()

    -- Feature: test-coverage, Property 6: Nothing happens before the threshold
    -- **Validates: Requirements 2.5, 2.6**
    it("changes nothing below the pages threshold or below the days threshold", function()
        G.property("below threshold", 100, function(rng)
            local id = rng(2) == 1 and "a" or "b"
            local def = catalog.by_id[id]
            local care_mode = rng(2) == 1
            local s = stateWith(id, rng(0, 100))
            if care_mode then
                s.form_since = NOW - def.evolves_days * DAY + rng(1, 5000)
            else
                s.form_pages = rng(0, def.evolves_with - 1)
            end
            local before = deepCopy(s)
            assert.is_nil(Game.check(s, catalog, care_mode, NOW, rng))
            assert.are.same(before, s)
        end)
    end)

    it("acts exactly at evolves_days * 86400 seconds, not one second before", function()
        local s = stateWith("a", 100)
        s.form_since = NOW - 2 * DAY + 1
        assert.is_nil(Game.check(s, catalog, true, NOW, math.random))
        assert.are.equal("a", s.monster)
        s.form_since = NOW - 2 * DAY
        assert.is_true(Game.check(s, catalog, true, NOW, math.random))
        assert.are.equal("b", s.monster)
    end)

    it("acts exactly at evolves_with form pages, not one page before", function()
        local s = stateWith("a", 100)
        s.form_pages = 9
        assert.is_nil(Game.check(s, catalog, false, NOW, math.random))
        assert.are.equal("a", s.monster)
        s.form_pages = 10
        assert.is_true(Game.check(s, catalog, false, NOW, math.random))
        assert.are.equal("b", s.monster)
    end)
end)

describe("mfp_game check, departure", function()
    local catalog = standardCatalog()

    -- Feature: test-coverage, Property 7: Departure only in Care Mode
    -- **Validates: Requirements 2.7**
    it("sets departed only in Care Mode at or above HOURS_UNTIL_DEPARTURE", function()
        local limit = Game.HOURS_UNTIL_DEPARTURE
        G.property("departure only in care mode", 100, function(rng)
            local care_mode = rng(2) == 1
            local hours = rng(0, 2 * limit)
            local s = stateWith("a", rng(0, 100))
            s.neglect_hours = hours
            s.form_pages = rng(0, 30)
            s.form_since = NOW - rng(0, 5) * DAY
            Game.check(s, catalog, care_mode, NOW, rng)
            assert.are.equal(care_mode and hours >= limit, s.departed)
            if s.departed then
                assert.are.equal("departed", s.notice.kind)
                assert.are.equal("a", s.notice.from)
            end
        end)
    end)
end)

describe("mfp_game check, broken evolution links", function()
    -- Feature: test-coverage, Property 8: Broken evolution links change nothing
    -- **Validates: Requirements 3.1, 3.2**
    it("does not raise, returns nil and keeps the state when a target is missing", function()
        G.property("dangling links", 100, function(rng)
            local care_mode = rng(2) == 1
            local broken_bad = care_mode and rng(2) == 1
            local def = { id = "a", evolves_with = 10, evolves_days = 2 }
            if broken_bad then
                def.evolves_to = "b"
                def.evolves_bad = "missing" .. rng(1, 99)
            else
                def.evolves_to = "missing" .. rng(1, 99)
            end
            local catalog = Catalog.build({ def, { id = "b", evolves_with = 5, evolves_days = 1 } },
                { starters = { "a" } })
            local s = stateWith("a", broken_bad and rng(0, 49) or rng(50, 100))
            s.form_pages = 10 + rng(0, 5)
            s.form_since = NOW - 2 * DAY - rng(0, 5) * 3600
            local before = deepCopy(s)
            local ok, result = pcall(Game.check, s, catalog, care_mode, NOW, rng)
            assert.is_true(ok, tostring(result))
            assert.is_nil(result)
            assert.are.same(before, s)
        end)
    end)

    it("keeps a final form with a low-care bad branch missing unchanged", function()
        local catalog = Catalog.build({
            { id = "a", evolves_to = "b", evolves_bad = "gone", evolves_with = 10, evolves_days = 2 },
            { id = "b", evolves_with = 5, evolves_days = 1 },
        })
        local s = stateWith("a", 10)
        s.form_since = NOW - 3 * DAY
        local before = deepCopy(s)
        assert.is_nil(Game.check(s, catalog, true, NOW, math.random))
        assert.are.same(before, s)
    end)
end)

describe("mfp_game brokenLinks", function()
    -- Feature: test-coverage, Property 8: Broken evolution links change nothing
    -- **Validates: Requirements 3.3**
    it("returns an empty list for a clean Catalog", function()
        assert.are.same({}, Game.brokenLinks(standardCatalog()))
    end)

    it("returns one message per missing id, sorted by monster id then field", function()
        local catalog = Catalog.build({
            { id = "zed", evolves_to = "nope", evolves_with = 5, evolves_days = 1 },
            { id = "amy", evolves_to = "b", evolves_bad = "ghost", evolves_with = 5, evolves_days = 1 },
            { id = "b", evolves_with = 5, evolves_days = 1 },
        })
        assert.are.same({
            "amy: evolves_bad 'ghost' not found",
            "zed: evolves_to 'nope' not found",
        }, Game.brokenLinks(catalog))
    end)

    it("puts evolves_bad before evolves_to for the same monster", function()
        local catalog = Catalog.build({
            { id = "m", evolves_to = "p", evolves_bad = "q", evolves_with = 5, evolves_days = 1 },
        })
        assert.are.same({
            "m: evolves_bad 'q' not found",
            "m: evolves_to 'p' not found",
        }, Game.brokenLinks(catalog))
    end)
end)

describe("mfp_game draw and check, empty or inconsistent starters", function()
    it("draw returns nil for empty starters without calling rand", function()
        local s = Game.new("a", NOW)
        assert.is_nil(Game.draw(s, {}, forbiddenRand))
    end)

    it("check returns nil and keeps the state when there are no starters", function()
        local catalog = Catalog.build({ { id = "b", evolves_with = 5, evolves_days = 1 } },
            { starters = {} })
        local s = stateWith("b", 100)
        s.form_pages = 5
        local before = deepCopy(s)
        local ok, result = pcall(Game.check, s, catalog, false, NOW, forbiddenRand)
        assert.is_true(ok, tostring(result))
        assert.is_nil(result)
        assert.are.same(before, s)
    end)

    it("check returns nil and keeps the state when the drawn id is not in the Catalog", function()
        local catalog = Catalog.build({ { id = "b", evolves_with = 5, evolves_days = 1 } },
            { starters = { "ghost" } })
        local s = stateWith("b", 100)
        s.form_pages = 5
        local before = deepCopy(s)
        local ok, result = pcall(Game.check, s, catalog, false, NOW, function() return 1 end)
        assert.is_true(ok, tostring(result))
        assert.is_nil(result)
        assert.are.same(before, s)
    end)
end)
