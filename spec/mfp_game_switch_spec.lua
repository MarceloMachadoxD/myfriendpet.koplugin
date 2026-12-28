-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Property test: switching monsters keeps treats, pages and the album.
local Game = require("mfp_game")
local G = require("helpers.generator")

local IDS = { "gotinha", "blobinho", "gatinho", "ovinho", "dragao", "coruja", "fantasma" }

describe("Game.switch", function()
    -- Feature: pending-fixes, Property 6: Switch keeps progress
    -- **Validates: Requirements 3.6**
    it("keeps treats, pages and every album entry, and adds the target", function()
        G.property("switch keeps progress", 100, function(rng)
            local s = G.newState(rng)
            for _, id in ipairs(IDS) do
                if rng(2) == 1 then s.album[id] = true end
            end
            local target = IDS[rng(#IDS)]
            local before = {}
            for id in pairs(s.album) do before[id] = true end
            local treats, pages = s.treats, s.pages

            Game.switch(s, target, 1700000000 + rng(0, 100000))

            assert.are.equal(treats, s.treats)
            assert.are.equal(pages, s.pages)
            for id in pairs(before) do assert.is_true(s.album[id] == true, "lost " .. id) end
            assert.is_true(s.album[target] == true)
            assert.are.equal(target, s.monster)
        end)
    end)
end)
