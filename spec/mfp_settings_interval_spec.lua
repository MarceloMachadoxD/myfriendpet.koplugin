-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Property test for mfp_settings: the effective interval of a stored value.
local Settings = require("mfp_settings")
local G = require("helpers.generator")

-- Returns a store that holds one stored interval value.
local function storeWith(value)
    return {
        readSetting = function(_, key)
            if key == "myfriendpet_interval" then return value end
        end,
    }
end

-- Returns a random stored value of any type, biased toward the interesting numbers.
local function anyStored(rng)
    local kind = rng(1, 9)
    if kind == 1 then return nil end
    if kind == 2 then return rng(2) == 1 end
    if kind == 3 then return "60" end
    if kind == 4 then return {} end
    if kind == 5 then
        local specials = { 0 / 0, math.huge, -math.huge, -1, 0, 1, 4, 4.999, 5, 60, 120, 240, 5.5 }
        return specials[rng(1, #specials)]
    end
    if kind == 6 then return rng(-50, 4) end
    if kind == 7 then return rng(5, 3000) end
    if kind == 8 then return rng(5, 3000) + 0.5 end
    return rng(-100000, 100000)
end

-- Restates the rule: valid means a finite whole number of at least 5.
local function isValid(v)
    return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
        and v == math.floor(v) and v >= 5
end

describe("mfp_settings effective interval", function()
    -- Feature: wake-cycle, Property 2: Effective interval keeps 0 and valid values, and maps everything else to 0
    -- **Validates: Requirements 1.8, 7.3**
    it("Property 2: effectiveInterval keeps 0 and valid values, and maps the rest to 0", function()
        G.property("effectiveInterval", 200, function(rng)
            local stored = anyStored(rng)
            local expected = (stored == 0 or isValid(stored)) and stored or 0
            assert.are.equal(expected, Settings.effectiveInterval(stored))
            -- The getter applies the same rule to the stored value.
            assert.are.equal(expected, Settings.new(storeWith(stored)):getIntervalMinutes())
        end)
    end)

    it("keeps 60, 120 and 240 unchanged", function()
        for _, m in ipairs({ 60, 120, 240 }) do
            assert.are.equal(m, Settings.effectiveInterval(m))
        end
    end)
end)
