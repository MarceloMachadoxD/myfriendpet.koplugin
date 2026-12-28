-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Property test for Game.draw: the draw uses only the injected random source.
local Game = require("mfp_game")
local G = require("helpers.generator")

-- Mirrors the documented candidate rules, independent of the implementation.
local function candidates(s, starters)
    local new, others = {}, {}
    for _, id in ipairs(starters) do
        if not s.album[id] then new[#new + 1] = id end
        if id ~= s.base then others[#others + 1] = id end
    end
    if #new > 0 then return new end
    if #others > 0 then return others end
    return starters
end

describe("Game.draw", function()
    -- Feature: pending-fixes, Property 2: Draw uses only the injected source
    -- **Validates: Requirements 2.2, 2.5**
    it("returns the element picked by the injected source and never touches math.random", function()
        G.property("draw uses injected source", 100, function(rng)
            local s = G.newState(rng)
            local starters = {}
            for i = 1, rng(1, 8) do starters[i] = "m" .. i end
            s.base = starters[rng(#starters)]
            s.album = {}
            for _, id in ipairs(starters) do
                if rng(2) == 1 then s.album[id] = true end
            end

            local list = candidates(s, starters)
            local k = rng(#list)
            local asked
            local function fixed(n)
                asked = n
                return k
            end

            local real = math.random
            math.random = function() error("math.random must not be used") end
            local ok, first = pcall(Game.draw, s, starters, fixed)
            local ok2, second = pcall(Game.draw, s, starters, fixed)
            math.random = real

            assert(ok, first)
            assert(ok2, second)
            assert.are.equal(#list, asked)
            assert.are.equal(list[k], first)
            assert.are.equal(first, second)
        end)
    end)
end)
