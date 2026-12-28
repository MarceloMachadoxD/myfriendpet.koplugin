-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Property and example tests of Game.start (starter choice, new game). No KOReader.
local Game = require("mfp_game")
local G = require("helpers.generator")

-- Returns a list of n distinct ids made from the random source.
local function randomStarters(rng, n)
    local list = {}
    for i = 1, n do list[i] = string.format("m%d_%d", i, rng(0, 9999)) end
    return list
end

describe("mfp_game, start", function()
    -- Feature: starter-choice-new-game, Property 1: Picking a Starter creates a clean game
    -- **Validates: Requirements 1.5, 1.8, 5.1, 5.2**
    it("Property 1: start equals new and the album holds only the picked id", function()
        G.property("Feature: starter-choice-new-game, Property 1", 100, function(rng)
            local starters = randomStarters(rng, rng(1, 12))
            local id = starters[rng(#starters)]
            local now = rng(0, 2000000000)

            local s = Game.start(starters, id, now)

            assert.are.same(Game.new(id, now), s)
            local keys = 0
            for k in pairs(s.album) do
                keys = keys + 1
                assert.are.equal(id, k)
            end
            assert.are.equal(1, keys)
        end)
    end)

    -- Feature: starter-choice-new-game, Property 2: Ids outside the Starter list create nothing
    -- **Validates: Requirements 2.1**
    it("Property 2: an id outside the list returns nil and never raises", function()
        G.property("Feature: starter-choice-new-game, Property 2", 100, function(rng)
            local starters = randomStarters(rng, rng(0, 12))
            local present = {}
            for _, s in ipairs(starters) do present[s] = true end
            local now = rng(0, 2000000000)

            -- Candidates that look like a starter but are not one.
            local candidates = { "", " ", "gotinha", "unknown_" .. rng(0, 9999) }
            for _, s in ipairs(starters) do
                candidates[#candidates + 1] = s:sub(1, rng(0, #s - 1)) -- strict prefix
                candidates[#candidates + 1] = s:upper()               -- different case
                candidates[#candidates + 1] = s .. "x"                -- suffix
                candidates[#candidates + 1] = " " .. s                -- leading space
            end
            for _, id in ipairs(candidates) do
                if not present[id] then
                    assert.is_nil(Game.start(starters, id, now))
                end
            end

            -- Non-string ids: no error, no state.
            for _, id in ipairs({ rng(0, 9999), -1, 0.5 }) do
                local ok, result = pcall(Game.start, starters, id, now)
                assert.is_true(ok)
                assert.is_nil(result)
            end
            local ok, result = pcall(Game.start, starters, nil, now)
            assert.is_true(ok)
            assert.is_nil(result)
        end)
    end)

    -- Feature: starter-choice-new-game, Property 3: A saved monster is recognized
    -- **Validates: Requirements 3.1, 2.1**
    it("Property 3: hasSave is true for real states and false for anything else", function()
        G.property("Feature: starter-choice-new-game, Property 3", 100, function(rng)
            local now = rng(0, 2000000000)

            -- States from Game.new and from random Game.switch sequences.
            local s = Game.new(string.format("m_%d", rng(0, 9999)), now)
            assert.is_true(Game.hasSave(s))
            for _ = 1, rng(0, 10) do
                Game.switch(s, string.format("m_%d", rng(0, 9999)), now + rng(0, 100000))
                assert.is_true(Game.hasSave(s))
            end

            -- Values that are not a saved monster.
            local invalid = {
                false, true, rng(0, 9999), -rng(1, 9999), 0.5,
                "", "m_" .. rng(0, 9999),
                {},
                { monster = nil },
                { monster = "" },
                { monster = rng(0, 9999) },
                { monster = true },
                { monster = false },
                { monster = {} },
                { fullness = 70, treats = rng(0, 99) },
            }
            for _, v in ipairs(invalid) do
                local ok, result = pcall(Game.hasSave, v)
                assert.is_true(ok)
                assert.is_false(result)
            end
            local ok, result = pcall(Game.hasSave, nil)
            assert.is_true(ok)
            assert.is_false(result)
        end)
    end)

    -- Requirements 6.1: an empty Starter list creates nothing.
    it("returns nil for an empty Starter list without raising", function()
        local ok, result = pcall(Game.start, {}, "gotinha", 0)
        assert.is_true(ok)
        assert.is_nil(result)
    end)

    it("returns nil for a non-table starters value without raising", function()
        local ok, result = pcall(Game.start, nil, "gotinha", 0)
        assert.is_true(ok)
        assert.is_nil(result)
    end)

    it("does not call math.random", function()
        local original = math.random
        math.random = function() error("math.random must not be called") end
        local ok, result = pcall(Game.start, { "gotinha", "ovinho" }, "gotinha", 0)
        math.random = original
        assert.is_true(ok)
        assert.is_table(result)
    end)
end)
