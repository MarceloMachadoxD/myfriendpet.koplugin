-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Property test for the alarm callback of mfp_scheduler (wake-cycle Property 12).
local Scheduler = require("mfp_scheduler")
local Wakeup = require("mfp_wakeup")
local G = require("helpers.generator")

-- Builds a scheduler whose fakes count every call, so the test can prove that
-- onAlarm touches nothing except toggleSuspend.
local function build(rng)
    local f = {
        calls = { addTask = 0, removeTasks = 0, scheduleIn = 0, unschedule = 0, toggle = 0 },
        tasks = {},
        timers = {},
        share = { pause_auto_suspend = ({ true, false, nil })[rng(3)] },
        charging = rng(2) == 1,
        fail_toggle = false,
    }
    local wm = {}
    function wm.addTask(_, seconds, cb)
        f.calls.addTask = f.calls.addTask + 1
        f.tasks[#f.tasks + 1] = { seconds = seconds, cb = cb }
    end
    function wm.removeTasks(_, _, cb)
        f.calls.removeTasks = f.calls.removeTasks + 1
        for i = #f.tasks, 1, -1 do
            if f.tasks[i].cb == cb then table.remove(f.tasks, i) end
        end
    end
    local ui = {}
    function ui.scheduleIn(_, seconds, cb)
        f.calls.scheduleIn = f.calls.scheduleIn + 1
        f.timers[#f.timers + 1] = { seconds = seconds, cb = cb }
    end
    function ui.unschedule(_, cb)
        f.calls.unschedule = f.calls.unschedule + 1
        for i = #f.timers, 1, -1 do
            if f.timers[i].cb == cb then table.remove(f.timers, i) end
        end
    end
    local power = {}
    function power.toggleSuspend()
        f.calls.toggle = f.calls.toggle + 1
        if f.fail_toggle then error("toggle boom") end
    end
    local settings = {}
    function settings.getIntervalMinutes() return 60 end
    function settings.getMinBattery() return 20 end
    f.sched = Scheduler.new{
        settings = settings,
        decide = Wakeup.shouldSchedule,
        wakeup_mgr = wm,
        is_kindle = true,
        powerd = power,
        ui_manager = ui,
        plugin_share = f.share,
        is_charging = function() return f.charging end,
        battery = function() return 80 end,
        selected = function() return true end,
        log = function() end,
    }
    return f
end

local function reset(f)
    for k in pairs(f.calls) do f.calls[k] = 0 end
end

-- Copies the pending list as plain data, to compare before and after.
local function snapshot(list)
    local out = {}
    for i, t in ipairs(list) do out[i] = { cb = t.cb, seconds = t.seconds } end
    return out
end

describe("mfp_scheduler alarm callback", function()
    it("Feature: wake-cycle, Property 12: the alarm callback only marks the cycle and simulates the resume", function()
        -- Validates: Requirements 4.10, 4.12, 5.14
        G.property("alarm only marks and toggles", 100, function(rng)
            local f = build(rng)
            -- Random prior state: schedule, charging switches, flag consumed or not.
            for _ = 1, rng(0, 6) do
                local op = rng(4)
                if op == 1 then
                    f.sched:refresh()
                elseif op == 2 then
                    f.charging = not f.charging
                    f.sched:refresh()
                elseif op == 3 then
                    f.sched:cancel()
                else
                    f.sched:consumeCyclePending()
                end
            end
            f.fail_toggle = rng(2) == 1
            local tasks_before, timers_before = snapshot(f.tasks), snapshot(f.timers)
            local hold_before = f.share.pause_auto_suspend
            reset(f)

            local ok = pcall(f.sched.onAlarm, f.sched)
            assert.is_true(ok)
            assert.are.equal(1, f.calls.toggle)
            assert.are.equal(0, f.calls.addTask)
            assert.are.equal(0, f.calls.removeTasks)
            assert.are.equal(0, f.calls.scheduleIn)
            assert.are.equal(0, f.calls.unschedule)
            assert.are.same(tasks_before, snapshot(f.tasks))
            assert.are.same(timers_before, snapshot(f.timers))
            assert.are.equal(hold_before, f.share.pause_auto_suspend)

            assert.is_true(f.sched:consumeCyclePending())
            assert.is_false(f.sched:consumeCyclePending())
        end)
    end)
end)
