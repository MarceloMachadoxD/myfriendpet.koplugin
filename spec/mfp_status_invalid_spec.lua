-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Status.build with invalid saves: nil plus a reason, never a raise.
local Status = require("mfp_status")
local G = require("spec.helpers.generator")

local NOW = 1700000000
local NEEDS = { "fullness", "happiness", "energy", "hygiene" }

local function build(saved, extra)
    local opts = { saved = saved, now = NOW, care_mode = false, catalog = { by_id = {}, starters = {} } }
    for k, v in pairs(extra or {}) do opts[k] = v end
    return Status.build(opts)
end

-- Returns a random value that is not a table with a valid monster.
local function junk(rng)
    local kind = rng(8)
    if kind == 1 then return nil end
    if kind == 2 then return rng(-1000, 1000) / 7 end
    if kind == 3 then return string.rep("x", rng(0, 12)) end
    if kind == 4 then return rng(2) == 1 end
    if kind == 5 then return {} end
    if kind == 6 then return { monster = rng(0, 999) } end -- not a string
    if kind == 7 then return { monster = "", fullness = 50 } end
    return { monster = { "gotinha" }, fullness = 50, happiness = 50, energy = 50, hygiene = 50 }
end

-- Returns a wrong value for a need, or nil (missing).
local function wrongNeed(rng)
    local kind = rng(5)
    if kind == 1 then return nil end
    if kind == 2 then return tostring(rng(0, 100)) end
    if kind == 3 then return rng(2) == 1 end
    if kind == 4 then return {} end
    return function() end
end

describe("Status.build with invalid saves", function()
    -- Feature: pet-status-share, Property 2
    -- Validates: Requirements 2.1, 2.2, 2.3, 2.4, 2.6
    it("Feature: pet-status-share, Property 2: junk saves give nil and a reason", function()
        G.property("Feature: pet-status-share, Property 2 (junk)", 100, function(rng)
            local ok, status, reason = pcall(build, junk(rng))
            assert.is_true(ok, "raised: " .. tostring(status))
            assert.is_nil(status)
            assert.is_string(reason)
        end)
    end)

    it("Feature: pet-status-share, Property 2: missing or wrong-typed needs give nil and a reason", function()
        G.property("Feature: pet-status-share, Property 2 (needs)", 100, function(rng)
            local s = G.newState(rng, NOW)
            local k = NEEDS[rng(#NEEDS)]
            s[k] = wrongNeed(rng)
            local ok, status, reason = pcall(build, s)
            assert.is_true(ok, "raised: " .. tostring(status))
            assert.is_nil(status)
            assert.is_string(reason)
        end)
    end)

    it("Feature: pet-status-share, Property 2: wrong-typed updated_at gives nil and a reason", function()
        G.property("Feature: pet-status-share, Property 2 (updated_at)", 100, function(rng)
            local s = G.newState(rng, NOW)
            s.updated_at = ({ "yesterday", true, {}, function() end })[rng(4)]
            local ok, status, reason = pcall(build, s)
            assert.is_true(ok, "raised: " .. tostring(status))
            assert.is_nil(status)
            assert.is_string(reason)
        end)
    end)

    it("returns nil and a reason when the translator raises", function()
        local s = G.newState(G.generator(1), NOW)
        local status, reason = build(s, { translate = function() error("boom") end })
        assert.is_nil(status)
        assert.is_string(reason)
    end)

    it("uses now when updated_at is missing", function()
        local s = G.newState(G.generator(2), NOW)
        s.updated_at = nil
        s.sleeping = false
        local status = build(s)
        assert.is_table(status)
        for _, k in ipairs(NEEDS) do
            assert.are.equal(math.floor(s[k]), status.needs[k])
        end
    end)

    it("leaves the needs unchanged when updated_at is in the future", function()
        local s = G.newState(G.generator(3), NOW)
        s.updated_at = NOW + 7 * 24 * 3600
        local status = build(s)
        assert.is_table(status)
        for _, k in ipairs(NEEDS) do
            assert.are.equal(math.floor(s[k]), status.needs[k])
        end
    end)
end)
