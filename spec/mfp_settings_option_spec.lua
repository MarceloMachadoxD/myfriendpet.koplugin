-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Property test for mfp_settings: exactly one option is checked.
local Settings = require("mfp_settings")
local G = require("helpers.generator")

-- Returns a random effective interval: presets, valid customs and edge values.
local function anyMinutes(rng)
    local kind = rng(1, 3)
    if kind == 1 then return Settings.PRESETS[rng(1, #Settings.PRESETS)] end
    if kind == 2 then return rng(5, 3000) end
    return Settings.effectiveInterval(rng(-100, 3000) + (rng(2) == 1 and 0.5 or 0))
end

describe("mfp_settings checked option", function()
    -- Feature: wake-cycle, Property 4: Exactly one option is checked
    -- **Validates: Requirements 1.9**
    it("checks exactly one of the six presets and custom", function()
        G.property("Exactly one option is checked", 100, function(rng)
            local minutes = anyMinutes(rng)
            local options = {}
            for _, p in ipairs(Settings.PRESETS) do options[#options + 1] = p end
            options[#options + 1] = "custom"
            assert.are.equal(7, #options)

            local checked = 0
            for _, option in ipairs(options) do
                if Settings.checkedOption(minutes) == option then checked = checked + 1 end
            end
            assert.are.equal(1, checked)

            local preset
            for _, p in ipairs(Settings.PRESETS) do
                if p == minutes then preset = p end
            end
            if preset ~= nil then
                assert.are.equal(preset, Settings.checkedOption(minutes))
            else
                assert.are.equal("custom", Settings.checkedOption(minutes))
            end
        end)
    end)
end)
