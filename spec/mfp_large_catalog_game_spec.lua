-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriendPet
-- Game rules against a large synthetic catalog (about 3000 monsters). No KOReader.
local Game = require("mfp_game")
local Catalog = require("helpers.catalog")
local Large = require("helpers.large_catalog")
local G = require("helpers.generator")

local N = 3000
local NOW = 1700000000
-- Generous ceiling in CPU seconds. It only catches quadratic behavior.
local TIME_LIMIT = 20

describe("mfp_game, large catalog", function()
    local defs, catalog
    setup(function()
        defs = Large.defs(N)
        catalog = Catalog.build(defs)
    end)

    it("builds a catalog where every id is in exactly one family", function()
        assert.are.equal(N, #catalog.ids)
        local seen, total = {}, 0
        for _, family in ipairs(catalog.families) do
            for _, id in ipairs(family) do
                assert.is_nil(seen[id])
                seen[id] = true
                total = total + 1
            end
        end
        assert.are.equal(N, total)
    end)

    it("has no broken links", function()
        assert.are.same({}, Game.brokenLinks(catalog))
    end)

    it("reports one broken link per missing target", function()
        local broken = Catalog.build({
            { id = "a", evolves_to = "missing_1" },
            { id = "b", evolves_bad = "missing_2" },
        })
        assert.are.equal(2, #Game.brokenLinks(broken))
    end)

    it("starts from any starter and rejects ids outside the list", function()
        local now = os.clock()
        for _, id in ipairs(catalog.starters) do
            local s = Game.start(catalog.starters, id, NOW)
            assert.are.equal(id, s.monster)
        end
        assert.is_nil(Game.start(catalog.starters, "not_a_monster", NOW))
        assert.is_true(os.clock() - now < TIME_LIMIT)
    end)

    it("switches through every monster and keeps one album entry each", function()
        local s = Game.start(catalog.starters, catalog.starters[1], NOW)
        s.treats, s.pages = 7, 123
        local started = os.clock()
        for _, id in ipairs(catalog.ids) do
            Game.switch(s, id, NOW)
        end
        assert.is_true(os.clock() - started < TIME_LIMIT)
        local entries = 0
        for _ in pairs(s.album) do entries = entries + 1 end
        assert.are.equal(N, entries)
        assert.are.equal(7, s.treats)
        assert.are.equal(123, s.pages)
    end)

    it("evolves along every line with Game.check", function()
        local rng = G.generator(G.seed())
        local started = os.clock()
        local evolved = 0
        for _, id in ipairs(catalog.ids) do
            local def = catalog.by_id[id]
            if def.evolves_to then
                local s = Game.new(id, NOW)
                s.form_pages = def.evolves_with
                local changed = Game.check(s, catalog, false, NOW, rng)
                assert.is_true(changed)
                assert.are.equal(def.evolves_to, s.monster)
                evolved = evolved + 1
            end
        end
        assert.is_true(evolved > 0)
        assert.is_true(os.clock() - started < TIME_LIMIT)
    end)

    it("captures a new monster at the end of a line", function()
        local rng = G.generator(G.seed())
        local last
        for _, id in ipairs(catalog.ids) do
            if not catalog.by_id[id].evolves_to then last = id break end
        end
        local s = Game.new(last, NOW)
        s.form_pages = catalog.by_id[last].evolves_with
        assert.is_true(Game.check(s, catalog, false, NOW, rng))
        assert.are.equal("captured", s.notice.kind)
        assert.is_not_nil(catalog.by_id[s.monster])
    end)
end)
