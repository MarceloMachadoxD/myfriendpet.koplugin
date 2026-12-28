-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Property test for the battery rule and the step order of the wake cycle (mfp_cycle).
local Cycle = require("mfp_cycle")
local G = require("spec.helpers.generator")

-- Returns a step that records its name, then raises, returns false or returns true.
local function step(calls, name, mode)
    return function()
        calls[#calls + 1] = name
        if mode == "raise" then error("boom") end
        return mode == "ok"
    end
end

local function index(calls, name)
    for i, n in ipairs(calls) do
        if n == name then return i end
    end
    return nil
end

describe("Cycle.run battery rule and step order", function()
    it("Feature: wake-cycle, Property 8: follows the battery rule and the step order", function()
        -- **Validates: Requirements 5.1, 5.3, 5.4**
        local modes = { "ok", "false", "raise" }
        local levels = { 0, 1, 19, 20, 21, 50, 100 }
        G.property("cycle battery rule and order", 200, function(rng)
            local battery, threshold
            if rng(5) ~= 1 then battery = levels[rng(#levels)] end
            if rng(5) ~= 1 then threshold = levels[rng(#levels)] end
            local charging = ({ true, false, nil })[rng(3)]
            local calls = {}
            local deps = {
                state = function()
                    calls[#calls + 1] = "state"
                    return { battery = battery, threshold = threshold, charging = charging }
                end,
                redraw = step(calls, "redraw", modes[rng(3)]),
                schedule = step(calls, "schedule", modes[rng(3)]),
                user_woke = step(calls, "user_woke", modes[rng(3)]),
                suspend = step(calls, "suspend", modes[rng(3)]),
                log = function() end,
            }
            local r = Cycle.run(deps)

            local low = type(battery) == "number" and type(threshold) == "number"
                and battery < threshold and charging ~= true
            assert.are.equal("state", calls[1])
            if low then
                assert.is_nil(index(calls, "redraw"))
                assert.is_nil(index(calls, "schedule"))
                assert.is_false(r.shown)
                assert.is_false(r.rescheduled)
            else
                -- schedule runs even when redraw failed.
                local ir, is = index(calls, "redraw"), index(calls, "schedule")
                assert.is_truthy(ir)
                assert.is_truthy(is)
                assert.is_true(ir < is)
                assert.is_true(index(calls, "state") < ir)
            end
            -- user_woke always runs after the earlier steps and before suspend.
            local iw = index(calls, "user_woke")
            assert.is_truthy(iw)
            assert.is_true(iw > (index(calls, "schedule") or index(calls, "state")))
            local isus = index(calls, "suspend")
            if isus then assert.is_true(iw < isus) end
            -- A boolean result for every field.
            assert.is_boolean(r.shown)
            assert.is_boolean(r.rescheduled)
            assert.is_boolean(r.suspended)
        end)
    end)
end)
