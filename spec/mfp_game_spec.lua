-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Example and property tests of the game rules (no KOReader).
local Game = require("mfp_game")
local G = require("helpers.generator")

describe("mfp_game, examples", function()
    it("HOURS_UNTIL_DEPARTURE is 96", function()
        assert.are.equal(96, Game.HOURS_UNTIL_DEPARTURE)
    end)

    it("draw without a random source returns an id from the list", function()
        local starters = { "gotinha", "ovinho", "blobinho" }
        local s = Game.new("gotinha", 1700000000)
        for _ = 1, 50 do
            local id = Game.draw(s, starters)
            local found = false
            for _, v in ipairs(starters) do
                if v == id then found = true end
            end
            assert.is_true(found)
        end
    end)

    it("the helper prints the seed when a property fails", function()
        local original = G.output
        local lines = {}
        G.output = function(msg) lines[#lines + 1] = msg end
        local ok = pcall(G.property, "always fails", 100, function() error("boom") end)
        G.output = original
        assert.is_false(ok)
        assert.are.equal(1, #lines)
        assert.is_truthy(lines[1]:find("MFP_SEED=%d+"))
        assert.is_truthy(lines[1]:find("always fails", 1, true))
    end)
end)

-- Feature: i18n-english-codebase, Property 5: Notices are data and describe themselves
-- **Validates: Requirements 5.3**
describe("mfp_game, notices", function()
    -- Builds a catalog with a chain a1 -> a2 (final) and a separate final form b1.
    local function makeCatalog(rng)
        local by_id = {
            a1 = { id = "a1", evolves_to = "a2", evolves_with = rng(1, 50), evolves_days = rng(1, 5) },
            a2 = { id = "a2", evolves_with = rng(1, 50), evolves_days = rng(1, 5) },
            b1 = { id = "b1", evolves_with = rng(1, 50), evolves_days = rng(1, 5) },
            c1 = { id = "c1", evolves_with = rng(1, 50), evolves_days = rng(1, 5) },
        }
        return { by_id = by_id, starters = { "a1", "b1", "c1" } }
    end

    local function countPlaceholders(text)
        local _, n = text:gsub("%%s", "")
        return n
    end

    it("check stores notices as data and describeNotice matches their ids", function()
        local seen = { evolved = 0, captured = 0, departed = 0 }
        G.property("notices are data", 100, function(rng)
            local catalog = makeCatalog(rng)
            local now = 1700000000
            local scenario = rng(3)
            local s = G.newState(rng, now)
            local care_mode = false
            if scenario == 1 then -- evolution
                Game.switch(s, "a1", now)
                s.form_pages = catalog.by_id.a1.evolves_with + rng(0, 20)
            elseif scenario == 2 then -- capture from a final form
                Game.switch(s, rng(2) == 1 and "a2" or "b1", now)
                s.form_pages = catalog.by_id[s.monster].evolves_with + rng(0, 20)
            else -- departure in Care Mode
                Game.switch(s, catalog.starters[rng(#catalog.starters)], now)
                care_mode = true
                s.neglect_hours = Game.HOURS_UNTIL_DEPARTURE + rng(0, 50)
            end
            s.notice = nil

            Game.check(s, catalog, care_mode, now, rng)

            local n = s.notice
            assert.is_table(n)
            assert.is_truthy(({ evolved = true, captured = true, departed = true })[n.kind])
            seen[n.kind] = seen[n.kind] + 1
            assert.is_string(n.from)
            assert.is_not_nil(catalog.by_id[n.from])
            if n.kind ~= "departed" then
                assert.is_string(n.to)
                assert.is_not_nil(catalog.by_id[n.to])
            end

            local source, ids = Game.describeNotice(n)
            assert.is_string(source)
            assert.is_table(ids)
            assert.are.equal(#ids, countPlaceholders(source))
            for _, id in ipairs(ids) do assert.is_not_nil(catalog.by_id[id]) end
        end)
        -- Each kind of notice must have been exercised.
        assert.is_true(seen.evolved > 0)
        assert.is_true(seen.captured > 0)
        assert.is_true(seen.departed > 0)
    end)
end)

-- Feature: i18n-english-codebase, Property 6: Actions return the agreed shape and rejected actions change nothing
-- **Validates: Requirements 5.5, 5.6, 2.3**
describe("mfp_game, action results", function()
    local POSES = { normal = true, happy = true, sleeping = true, sad = true, eating = true }

    local function deepCopy(v)
        if type(v) ~= "table" then return v end
        local c = {}
        for k, x in pairs(v) do c[k] = deepCopy(x) end
        return c
    end

    it("actions return message, pose, changed and rejected ones leave the state untouched", function()
        local rejected, accepted = 0, 0
        G.property("action results", 200, function(rng)
            local s = G.newState(rng)
            local care_mode = rng(2) == 1
            local actions = {
                feed = function() return Game.feed(s, care_mode) end,
                play = function() return Game.play(s) end,
                clean = function() return Game.clean(s) end,
                sleep = function() return Game.sleep(s) end,
            }
            local names = { "feed", "play", "clean", "sleep" }
            local name = names[rng(#names)]
            local before = deepCopy(s)

            local message, pose, changed = actions[name]()

            assert.is_string(message)
            assert.is_true(pose == nil or POSES[pose] == true)
            assert.is_boolean(changed)
            if changed then
                accepted = accepted + 1
            else
                rejected = rejected + 1
                assert.are.same(before, s)
            end
        end)
        assert.is_true(rejected > 0)
        assert.is_true(accepted > 0)
    end)
end)
