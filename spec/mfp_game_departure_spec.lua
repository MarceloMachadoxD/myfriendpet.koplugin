-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Property test of the departure (abandon) threshold (no KOReader).
local Game = require("mfp_game")
local G = require("helpers.generator")

describe("mfp_game, departure threshold", function()
    -- Feature: pending-fixes, Property 1: Abandon threshold
    -- **Validates: Requirements 1.2, 1.3, 3.7**
    it("Care Mode marks the monster as departed iff neglect_hours >= HOURS_UNTIL_DEPARTURE", function()
        local limit = Game.HOURS_UNTIL_DEPARTURE
        -- An empty catalog stops check() right after the departure test.
        local catalog = { by_id = {}, starters = {} }
        local now = 1700000000
        G.property("departure threshold", 100, function(rng, i)
            local s = G.newState(rng, now)
            -- Bias half of the runs toward the boundary, where off-by-one errors live.
            local hours
            if i % 2 == 0 then
                hours = limit + rng(-2, 2)
            else
                hours = rng(0, 2 * limit)
            end
            s.neglect_hours = hours
            s.departed = false
            Game.check(s, catalog, true, now, rng)
            assert.are.equal(hours >= limit, s.departed)

            -- Reading mode never marks departure, whatever the hours.
            local r = G.newState(rng, now)
            r.neglect_hours = hours
            r.departed = false
            Game.check(r, catalog, false, now, rng)
            assert.is_false(r.departed)
        end)
    end)
end)
