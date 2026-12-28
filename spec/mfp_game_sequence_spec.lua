-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Random action sequences against the Game invariants (no KOReader).
local Game = require("mfp_game")
local G = require("helpers.generator")
local Catalog = require("helpers.catalog")

-- G.newState starts as "gotinha", so the Catalog must hold it.
-- gotinha -> gosma (final), bad branch -> lama (final), plus a spare starter "egg".
local function testCatalog()
    return Catalog.build({
        { id = "gotinha", evolves_to = "gosma", evolves_bad = "lama", evolves_with = 8, evolves_days = 2 },
        { id = "gosma", evolves_with = 10, evolves_days = 3 },
        { id = "lama", evolves_with = 10, evolves_days = 3 },
        { id = "egg", evolves_to = "pinto", evolves_with = 6, evolves_days = 1 },
        { id = "pinto", evolves_with = 10, evolves_days = 3 },
    })
end

local function inRange(v) return type(v) == "number" and v >= 0 and v <= 100 end

-- Asserts every Invariant; `where` names the step for the failure message.
local function assertInvariants(s, catalog, where)
    for _, k in ipairs({ "fullness", "happiness", "energy", "hygiene" }) do
        assert(inRange(s[k]), where .. ": " .. k .. " out of range: " .. tostring(s[k]))
    end
    assert(s.treats >= 0, where .. ": treats below 0: " .. tostring(s.treats))
    assert(s.progress >= 0 and s.progress < Game.PAGES_PER_TREAT,
        where .. ": progress out of range: " .. tostring(s.progress))
    assert(catalog.by_id[s.monster], where .. ": monster not in Catalog: " .. tostring(s.monster))
    assert(s.album and s.album[s.monster], where .. ": monster not in album: " .. tostring(s.monster))
end

local function copyAlbum(album)
    local c = {}
    for k, v in pairs(album) do c[k] = v end
    return c
end

describe("mfp_game action sequences", function()
    local catalog = testCatalog()

    -- Feature: test-coverage, Property 1: Invariants hold after every action
    -- **Validates: Requirements 1.1, 1.2, 1.4**
    it("keeps every invariant after each step of a random sequence", function()
        G.property("sequence invariants", 200, function(rng)
            local now = 1700000000
            local s = G.newState(rng, now)
            local care_mode = rng(2) == 1
            local random = function(n) return rng(n) end
            assertInvariants(s, catalog, "start")

            for step = 1, rng(10, 60) do
                local op = rng(8)
                local name
                if op == 1 then name = "feed"; Game.feed(s, care_mode)
                elseif op == 2 then name = "play"; Game.play(s)
                elseif op == 3 then name = "clean"; Game.clean(s)
                elseif op == 4 then name = "sleep"; Game.sleep(s)
                elseif op == 5 then name = "readPage"; Game.readPage(s)
                elseif op == 6 then
                    -- Mostly small gaps; sometimes beyond the 30 day cap.
                    local gap = rng(10) == 1 and rng(0, 60 * 86400) or rng(0, 20 * 3600)
                    now = now + gap
                    name = "update"; Game.update(s, now)
                elseif op == 7 then name = "check"; Game.check(s, catalog, care_mode, now, random)
                else
                    name = "switch"
                    Game.switch(s, catalog.ids[rng(#catalog.ids)], now)
                end
                assertInvariants(s, catalog, "step " .. step .. " (" .. name .. ")")
            end
        end)
    end)

    -- Feature: test-coverage, Property 2: Switch keeps player progress
    -- **Validates: Requirements 1.3, 4.8**
    it("keeps table identity, album, treats, pages and progress on switch", function()
        G.property("switch keeps progress", 100, function(rng)
            local now = 1700000000
            local s = G.newState(rng, now)
            for _ = 1, rng(0, 3) do s.album[catalog.ids[rng(#catalog.ids)]] = true end
            local before = copyAlbum(s.album)
            local album_table = s.album
            local treats, pages, progress = s.treats, s.pages, s.progress
            local target = catalog.ids[rng(#catalog.ids)]
            local later = now + rng(0, 1000000)
            local same = s

            Game.switch(s, target, later)

            assert(s == same, "state table identity changed")
            assert(s.album == album_table, "album table was replaced")
            for id in pairs(before) do assert(s.album[id], "album lost " .. id) end
            assert(s.album[target], "target missing from album")
            assert(s.treats == treats and s.pages == pages and s.progress == progress,
                "treats, pages or progress changed")
            assert(s.monster == target and s.base == target)
            assert(s.fullness == 70 and s.happiness == 70 and s.energy == 80 and s.hygiene == 90,
                "needs not reset to start values")
            assert(s.sleeping == false and s.updated_at == later)
        end)
    end)

    -- Feature: test-coverage, Property 2 (inside a sequence): Switch keeps player progress
    -- **Validates: Requirements 1.3**
    it("keeps identity and player progress when switch is mixed with other actions", function()
        G.property("switch within sequence", 100, function(rng)
            local now = 1700000000
            local s = G.newState(rng, now)
            local care_mode = rng(2) == 1
            local random = function(n) return rng(n) end
            local same = s
            local album_table = s.album

            for step = 1, rng(5, 40) do
                local op = rng(5)
                if op == 1 then Game.readPage(s)
                elseif op == 2 then Game.feed(s, care_mode)
                elseif op == 3 then
                    now = now + rng(0, 10 * 3600)
                    Game.update(s, now)
                elseif op == 4 then Game.check(s, catalog, care_mode, now, random)
                else
                    local seen = copyAlbum(s.album)
                    local treats, pages, progress = s.treats, s.pages, s.progress
                    Game.switch(s, catalog.ids[rng(#catalog.ids)], now)
                    assert(s == same and s.album == album_table, "identity lost at step " .. step)
                    for id in pairs(seen) do assert(s.album[id], "album lost " .. id) end
                    assert(s.treats == treats and s.pages == pages and s.progress == progress,
                        "progress changed at step " .. step)
                end
                assert(s == same and s.album == album_table, "identity lost at step " .. step)
                assertInvariants(s, catalog, "step " .. step)
            end
        end)
    end)
end)
