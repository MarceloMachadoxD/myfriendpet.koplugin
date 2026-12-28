-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Tests for the wake-up scheduling decision (mfp_wakeup).
local Wakeup = require("mfp_wakeup")
local G = require("spec.helpers.generator")

-- Returns args that satisfy every condition (on battery, above the threshold).
local function good()
    return {
        supported = true,
        selected = true,
        interval = 60,
        battery = 80,
        threshold = 20,
        charging = false,
    }
end

describe("Wakeup.shouldSchedule", function()
    it("schedules when every condition holds", function()
        assert.is_true(Wakeup.shouldSchedule(good()))
    end)

    it("does not schedule below the threshold but does at it", function()
        local a = good()
        a.battery = 19
        assert.is_false(Wakeup.shouldSchedule(a))
        a.battery = 20
        assert.is_true(Wakeup.shouldSchedule(a))
    end)

    it("honors a custom threshold", function()
        local a = good()
        a.threshold = 50
        a.battery = 49
        assert.is_false(Wakeup.shouldSchedule(a))
        a.battery = 50
        assert.is_true(Wakeup.shouldSchedule(a))
    end)

    it("charging ignores the threshold", function()
        local a = good()
        a.battery = 5
        a.charging = true
        assert.is_true(Wakeup.shouldSchedule(a))
        a.threshold = nil
        assert.is_true(Wakeup.shouldSchedule(a))
    end)

    it("does not schedule when the battery is unknown, charging or not", function()
        local a = good()
        a.battery = nil
        assert.is_false(Wakeup.shouldSchedule(a))
        a.charging = true
        assert.is_false(Wakeup.shouldSchedule(a))
    end)

    it("does not schedule without a threshold while on battery", function()
        local a = good()
        a.threshold = nil
        assert.is_false(Wakeup.shouldSchedule(a))
    end)

    it("does not schedule when the interval is 0 or negative", function()
        local a = good()
        a.interval = 0
        assert.is_false(Wakeup.shouldSchedule(a))
        a.interval = -5
        assert.is_false(Wakeup.shouldSchedule(a))
    end)

    it("does not schedule with an empty args table or no args", function()
        assert.is_false(Wakeup.shouldSchedule({}))
        assert.is_false(Wakeup.shouldSchedule(nil))
    end)

    it("fails when any single required field is missing", function()
        for _, k in ipairs({ "supported", "selected", "interval", "battery", "threshold" }) do
            local a = good()
            a[k] = nil
            assert.is_false(Wakeup.shouldSchedule(a), k)
        end
    end)

    it("fails when supported or selected is false", function()
        for _, k in ipairs({ "supported", "selected" }) do
            local a = good()
            a[k] = false
            assert.is_false(Wakeup.shouldSchedule(a), k)
        end
    end)

    it("no longer exposes the old constant and afterFire", function()
        assert.is_nil(Wakeup.MIN_BATTERY)
        assert.is_nil(Wakeup.afterFire)
    end)

    -- Feature: wake-cycle, Property 6: The schedule decision is true exactly when every condition holds
    -- **Validates: Requirements 2.5, 2.6, 2.7, 3.1, 3.3, 3.4, 7.4**
    it("property: true exactly when every condition holds", function()
        G.property("wakeup decision", 300, function(rng)
            local function bool() return rng(2) == 1 end
            local function maybe_nil(v) return rng(8) == 1 and nil or v end
            local function odd(v)
                -- Occasionally a non-number of another type.
                local r = rng(12)
                if r == 1 then return "10" elseif r == 2 then return true end
                return v
            end
            local a = {
                supported = maybe_nil(bool()),
                selected = maybe_nil(bool()),
                interval = maybe_nil(odd(rng(-10, 10) * 30)),
                battery = maybe_nil(odd(rng(0, 100))),
                threshold = maybe_nil(odd(rng(0, 100))),
                charging = maybe_nil(bool()),
            }
            local expected = a.supported == true and a.selected == true
                and type(a.interval) == "number" and a.interval > 0
                and type(a.battery) == "number"
                and (a.charging == true
                    or (type(a.threshold) == "number" and a.battery >= a.threshold))
                or false
            local first = Wakeup.shouldSchedule(a)
            assert.are.equal(expected, first)
            assert.are.equal(first, Wakeup.shouldSchedule(a))
            -- Removing any single field never turns a false result into true
            -- unless the field was the failing one; check the removal rule directly.
            for k in pairs(a) do
                local b = {}
                for kk, vv in pairs(a) do b[kk] = vv end
                b[k] = nil
                local exp = b.supported == true and b.selected == true
                    and type(b.interval) == "number" and b.interval > 0
                    and type(b.battery) == "number"
                    and (b.charging == true
                        or (type(b.threshold) == "number" and b.battery >= b.threshold))
                    or false
                assert.are.equal(exp, Wakeup.shouldSchedule(b), k)
            end
        end)
    end)
end)
