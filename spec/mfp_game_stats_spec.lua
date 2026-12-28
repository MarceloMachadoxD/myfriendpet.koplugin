-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Property test: the four needs stay within 0..100 after Game.update.
local Game = require("mfp_game")
local G = require("helpers.generator")

describe("Game.update stats range", function()
    -- Feature: pending-fixes, Property 3: Stats stay in range
    -- **Validates: Requirements 3.3**
    it("keeps fullness, happiness, energy and hygiene in 0..100", function()
        G.property("stats stay in range", 100, function(rng)
            local now = 1700000000
            local s = G.newState(rng, now)
            -- Elapsed time from zero up to well past the 30-day cap, in seconds.
            local elapsed = rng(0, 24 * 60 * 60 * 60)
            Game.update(s, now + elapsed)
            for _, k in ipairs({ "fullness", "happiness", "energy", "hygiene" }) do
                assert.is_true(s[k] >= 0 and s[k] <= 100,
                    k .. " out of range: " .. tostring(s[k]))
            end
        end)
    end)
end)
