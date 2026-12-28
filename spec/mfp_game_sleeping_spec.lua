-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Property test: a sleeping monster ignores feed, play and clean.
local Game = require("mfp_game")
local G = require("helpers.generator")

-- Returns a copy of the state, with a copy of the album.
local function snapshot(s)
    local c = {}
    for k, v in pairs(s) do c[k] = v end
    c.album = {}
    for k, v in pairs(s.album or {}) do c.album[k] = v end
    return c
end

describe("mfp_game, sleeping monster", function()
    -- Feature: pending-fixes, Property 5: Sleeping monster ignores actions
    -- **Validates: Requirements 3.5**
    it("feed, play and clean leave a sleeping state unchanged", function()
        G.property("sleeping monster ignores actions", 100, function(rng)
            local actions = {
                function(s) return Game.feed(s, false) end,
                function(s) return Game.feed(s, true) end,
                Game.play,
                Game.clean,
            }
            for _, act in ipairs(actions) do
                local s = G.newState(rng)
                s.sleeping = true
                local before = snapshot(s)
                local _, _, changed = act(s)
                assert.is_false(changed)
                for k, v in pairs(before) do
                    if k ~= "album" then
                        assert.are.equal(v, s[k], "field changed: " .. k)
                    end
                end
                assert.are.same(before.album, s.album)
            end
        end)
    end)
end)
