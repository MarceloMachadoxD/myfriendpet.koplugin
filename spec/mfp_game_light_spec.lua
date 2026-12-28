-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Tests for the in-memory update the light lock-screen redraw relies on.
local Game = require("mfp_game")
local G = require("helpers.generator")
local NOW = 1700000000
local HOUR = 3600

-- Returns a shallow copy of the state, with a copy of the album.
local function snapshot(s)
    local c = {}
    for k, v in pairs(s) do c[k] = v end
    c.album = {}
    for k, v in pairs(s.album or {}) do c.album[k] = v end
    return c
end

-- Asserts that two states hold the same values, album included.
local function assertSame(a, b)
    for k, v in pairs(a) do
        if k ~= "album" then assert.are.equal(v, b[k], k) end
    end
    for k in pairs(b) do
        if k ~= "album" then assert.is_not_nil(a[k], k) end
    end
    assert.are.same(a.album, b.album)
end

describe("mfp_game.update, in-memory use", function()
    it("runs on a fresh state with no catalog", function()
        local s = Game.new("gotinha", NOW)
        assert.has_no.errors(function() Game.update(s, NOW + 5 * HOUR) end)
        assert.are.equal(NOW + 5 * HOUR, s.updated_at)
    end)

    it("applying the same now twice equals applying it once", function()
        local s = Game.new("gotinha", NOW)
        Game.update(s, NOW + 7 * HOUR)
        local once = snapshot(s)
        Game.update(s, NOW + 7 * HOUR)
        assertSame(once, s)
    end)

    it("does nothing when now equals updated_at", function()
        local s = Game.new("gotinha", NOW)
        s.fullness = 42
        local before = snapshot(s)
        Game.update(s, NOW)
        assert.are.equal(before.fullness, s.fullness)
        assert.are.equal(before.energy, s.energy)
        assert.are.equal(before.hygiene, s.hygiene)
    end)

    describe("properties", function()
        G.property("same now twice equals once", 100, function(rng)
            local s = G.newState(rng, NOW)
            local now = NOW + rng(0, 72 * HOUR)
            Game.update(s, now)
            local once = snapshot(s)
            Game.update(s, now)
            assertSame(once, s)
        end)

        G.property("update leaves treats, pages, monster and album alone", 100, function(rng)
            local s = G.newState(rng, NOW)
            local before = snapshot(s)
            Game.update(s, NOW + rng(0, 72 * HOUR))
            assert.are.equal(before.treats, s.treats)
            assert.are.equal(before.pages, s.pages)
            assert.are.equal(before.progress, s.progress)
            assert.are.equal(before.monster, s.monster)
            assert.are.same(before.album, s.album)
            assert.are.equal(before.notice, s.notice)
        end)

        G.property("needs stay within 0..100", 100, function(rng)
            local s = G.newState(rng, NOW)
            Game.update(s, NOW + rng(0, 24 * 40 * HOUR))
            for _, k in ipairs({ "fullness", "happiness", "energy", "hygiene" }) do
                assert.is_true(s[k] >= 0 and s[k] <= 100, k)
            end
        end)
    end)
end)
