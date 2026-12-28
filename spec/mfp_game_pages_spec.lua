-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Property test for pages per treat.
local Game = require("mfp_game")
local G = require("helpers.generator")

describe("pages per treat", function()
    -- Feature: pending-fixes, Property 4: Pages per treat
    -- **Validates: Requirements 3.4**
    it("reading PAGES_PER_TREAT pages raises treats by exactly 1", function()
        G.property("pages per treat", 100, function(rng)
            local s = G.newState(rng)
            s.progress = rng(0, Game.PAGES_PER_TREAT - 1)
            local treats, pages = s.treats, s.pages
            local earned = 0
            for _ = 1, Game.PAGES_PER_TREAT do
                if Game.readPage(s) then earned = earned + 1 end
            end
            assert.are.equal(treats + 1, s.treats)
            assert.are.equal(1, earned)
            assert.are.equal(pages + Game.PAGES_PER_TREAT, s.pages)
            assert.is_true(s.progress >= 0 and s.progress < Game.PAGES_PER_TREAT)
        end)
    end)
end)
