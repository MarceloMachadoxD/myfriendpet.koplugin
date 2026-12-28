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
