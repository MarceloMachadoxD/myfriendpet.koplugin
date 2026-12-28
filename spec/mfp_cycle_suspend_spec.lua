-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Property test for the suspend decision of the wake cycle (mfp_cycle).
local Cycle = require("mfp_cycle")
local G = require("spec.helpers.generator")

describe("Cycle.run suspend decision", function()
    it("Feature: wake-cycle, Property 9: suspends only when the user is not active", function()
        -- **Validates: Requirements 5.5, 5.6**
        local woke_modes = { "true", "false", "nil", "raise" }
        local suspend_modes = { "true", "false", "nil", "raise" }
        G.property("cycle suspend decision", 200, function(rng)
            local woke_mode = woke_modes[rng(#woke_modes)]
            local suspend_mode = suspend_modes[rng(#suspend_modes)]
            -- Battery state varies too: the suspend decision must not depend on it.
            local battery, threshold = rng(0, 100), rng(0, 100)
            local charging = rng(2) == 1
            local suspend_calls = 0
            local deps = {
                state = function()
                    return { battery = battery, threshold = threshold, charging = charging }
                end,
                redraw = function() return true end,
                schedule = function() return true end,
                user_woke = function()
                    if woke_mode == "raise" then error("boom") end
                    if woke_mode == "true" then return true end
                    if woke_mode == "false" then return false end
                    return nil
                end,
                suspend = function()
                    suspend_calls = suspend_calls + 1
                    if suspend_mode == "raise" then error("boom") end
                    if suspend_mode == "true" then return true end
                    if suspend_mode == "false" then return false end
                    return nil
                end,
                log = function() end,
            }
            local r = Cycle.run(deps)

            local stays_awake = woke_mode == "true"
            if stays_awake then
                assert.are.equal(0, suspend_calls)
                assert.is_false(r.suspended)
            else
                assert.are.equal(1, suspend_calls)
                assert.are.equal(suspend_mode == "true", r.suspended)
            end
        end)
    end)
end)
