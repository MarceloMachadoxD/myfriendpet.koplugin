-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Tests for the wake-up scheduling decision (mfp_wakeup).
local Wakeup = require("mfp_wakeup")
local G = require("spec.helpers.generator")

-- Returns args that satisfy every condition.
local function good()
    return {
        image_on_screen = true,
        option_on = true,
        interval = 3600,
        battery = 80,
        pending = false,
        manager = true,
    }
end

describe("Wakeup.shouldSchedule", function()
    it("schedules when every condition holds", function()
        assert.is_true(Wakeup.shouldSchedule(good()))
    end)

    it("does not schedule at battery 19 but does at 20", function()
        local a = good()
        a.battery = 19
        assert.is_false(Wakeup.shouldSchedule(a))
        a.battery = 20
        assert.is_true(Wakeup.shouldSchedule(a))
    end)

    it("does not schedule when the battery is unknown", function()
        local a = good()
        a.battery = nil
        assert.is_false(Wakeup.shouldSchedule(a))
    end)

    it("treats a missing pending flag as failing", function()
        local a = good()
        a.pending = nil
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

    it("fails when any single field is missing", function()
        for k in pairs(good()) do
            local a = good()
            a[k] = nil
            assert.is_false(Wakeup.shouldSchedule(a), k)
        end
    end)

    it("fails when any single boolean condition is false", function()
        for _, k in ipairs({ "image_on_screen", "option_on", "manager" }) do
            local a = good()
            a[k] = false
            assert.is_false(Wakeup.shouldSchedule(a), k)
        end
        local a = good()
        a.pending = true
        assert.is_false(Wakeup.shouldSchedule(a))
    end)

    -- Feature: test-coverage, Property 15: Wake-up is scheduled only when every condition holds
    -- **Validates: Requirements 6.1, 6.2, 6.3, 6.4, 6.6**
    it("property: true exactly when all conditions hold", function()
        G.property("wakeup conditions", 300, function(rng)
            local function bool() return rng(2) == 1 end
            local a = {
                image_on_screen = bool(),
                option_on = bool(),
                manager = bool(),
                pending = bool(),
                interval = rng(-10, 10) * 600,
                battery = rng(10) == 1 and nil or rng(0, 100),
            }
            local expected = a.image_on_screen and a.option_on and a.manager
                and not a.pending and a.interval > 0
                and a.battery ~= nil and a.battery >= 20
            assert.are.equal(expected and true or false, Wakeup.shouldSchedule(a))
        end)
    end)
end)

describe("Wakeup.afterFire", function()
    it("never cancels the firing task and clears pending", function()
        local r = Wakeup.afterFire()
        assert.is_false(r.cancel)
        assert.is_false(r.pending)
    end)
end)
