-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Tests for the wake cycle sequence (mfp_cycle).
local Cycle = require("mfp_cycle")
local G = require("spec.helpers.generator")

-- Builds deps that record the order of calls in `calls`.
local function recording(calls, over)
    over = over or {}
    local function step(name, value)
        return function()
            calls[#calls + 1] = name
            return value
        end
    end
    local deps = {
        state = function()
            calls[#calls + 1] = "state"
            return over.state or { battery = 80, threshold = 20, charging = false }
        end,
        redraw = step("redraw", true),
        schedule = step("schedule", true),
        user_woke = step("user_woke", false),
        suspend = step("suspend", true),
        log = function() end,
    }
    for k, v in pairs(over) do
        if k ~= "state" then deps[k] = v end
    end
    return deps
end

describe("Cycle.run examples", function()
    it("runs the steps in order and reports success", function()
        local calls = {}
        local r = Cycle.run(recording(calls))
        assert.same({ "state", "redraw", "schedule", "user_woke", "suspend" }, calls)
        assert.same({ shown = true, rescheduled = true, suspended = true }, r)
    end)

    it("skips redraw and schedule on low battery but still suspends", function()
        local calls = {}
        local r = Cycle.run(recording(calls, { state = { battery = 10, threshold = 20, charging = false } }))
        assert.same({ "state", "user_woke", "suspend" }, calls)
        assert.same({ shown = false, rescheduled = false, suspended = true }, r)
    end)

    it("charging overrides a low battery", function()
        local calls = {}
        local r = Cycle.run(recording(calls, { state = { battery = 5, threshold = 20, charging = true } }))
        assert.same({ "state", "redraw", "schedule", "user_woke", "suspend" }, calls)
        assert.is_true(r.shown)
        assert.is_true(r.rescheduled)
    end)

    it("does not suspend when the user is active", function()
        local calls = {}
        local r = Cycle.run(recording(calls, { user_woke = function()
            calls[#calls + 1] = "user_woke"
            return true
        end }))
        assert.same({ "state", "redraw", "schedule", "user_woke" }, calls)
        assert.is_false(r.suspended)
    end)

    it("schedules even when the redraw raises", function()
        local calls = {}
        local r = Cycle.run(recording(calls, { redraw = function() error("boom") end }))
        assert.is_false(r.shown)
        assert.is_true(r.rescheduled)
    end)

    it("treats an unknown battery as not low", function()
        local calls = {}
        local r = Cycle.run(recording(calls, { state = { threshold = 20 } }))
        assert.is_true(r.shown)
    end)

    it("returns all-false booleans for no deps", function()
        assert.same({ shown = false, rescheduled = false, suspended = false }, Cycle.run(nil))
    end)
end)

-- Returns a random dependency: missing, raising, or returning a random value.
local function randomFn(rng, values)
    local kind = rng(4)
    if kind == 1 then return nil end
    if kind == 2 then return function() error("boom") end end
    local v = values[rng(#values)]
    return function() return v end
end

describe("Cycle.run properties", function()
    it("Feature: wake-cycle, Property 7: never raises and always returns the result table", function()
        -- **Validates: Requirements 5.2, 5.7, 6.3, 7.7**
        local outputs = { true, false, 0, "x", {} }
        local states = {
            { battery = 10, threshold = 20, charging = false },
            { battery = "x", threshold = {}, charging = 1 },
            { battery = 0 / 0, threshold = 0 / 0 },
            {}, "text", 7, false,
        }
        local nonTables = { 1, "s", true, false, function() end }
        G.property("cycle never raises", 200, function(rng)
            local deps
            if rng(6) == 1 then
                deps = nonTables[rng(#nonTables)]
                if rng(2) == 1 then deps = nil end
            else
                deps = {
                    state = randomFn(rng, states),
                    redraw = randomFn(rng, outputs),
                    schedule = randomFn(rng, outputs),
                    user_woke = randomFn(rng, outputs),
                    suspend = randomFn(rng, outputs),
                }
                local k = rng(3)
                if k == 1 then deps.log = function() error("log boom") end
                elseif k == 2 then deps.log = function() end
                else deps.log = "not a function" end
            end
            local ok, r = pcall(Cycle.run, deps)
            assert.is_true(ok, tostring(r))
            assert.is_table(r)
            assert.is_boolean(r.shown)
            assert.is_boolean(r.rescheduled)
            assert.is_boolean(r.suspended)
        end)
    end)
end)
