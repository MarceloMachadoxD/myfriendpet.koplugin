-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Tests for mfp_scheduler with fake injected KOReader objects.
local Scheduler = require("mfp_scheduler")
local Wakeup = require("mfp_wakeup")
local G = require("helpers.generator")

-- Fake wake-up manager: a list of tasks, removed by callback like KOReader does.
local function fakeWakeupMgr()
    local wm = { tasks = {}, add_calls = 0, fail_add = false }
    function wm:addTask(seconds, cb)
        self.add_calls = self.add_calls + 1
        if self.fail_add then error("addTask boom") end
        self.tasks[#self.tasks + 1] = { seconds = seconds, cb = cb }
    end
    function wm:removeTasks(_, cb)
        for i = #self.tasks, 1, -1 do
            if self.tasks[i].cb == cb then table.remove(self.tasks, i) end
        end
    end
    -- Like KOReader: run the callback, then drop the task.
    function wm:fire()
        local task = self.tasks[1]
        if not task then return end
        task.cb()
        for i, t in ipairs(self.tasks) do
            if t == task then table.remove(self.tasks, i) break end
        end
    end
    return wm
end

-- Fake UI manager: a list of timers.
local function fakeUI()
    local ui = { timers = {}, fail_schedule = false }
    function ui:scheduleIn(seconds, cb)
        if self.fail_schedule then error("scheduleIn boom") end
        self.timers[#self.timers + 1] = { seconds = seconds, cb = cb }
    end
    function ui:unschedule(cb)
        for i = #self.timers, 1, -1 do
            if self.timers[i].cb == cb then table.remove(self.timers, i) end
        end
    end
    function ui:fire()
        local timer = table.remove(self.timers, 1)
        if timer then timer.cb() end
    end
    return ui
end

-- Builds a scheduler with fakes. `o` overrides the defaults.
local function build(o)
    o = o or {}
    local f = {
        wm = fakeWakeupMgr(),
        ui = fakeUI(),
        share = { pause_auto_suspend = o.pause },
        power = { toggles = 0, fail = false },
        charging = o.charging == true,
        battery = o.battery == nil and 80 or o.battery,
        interval = o.interval or 60,
        threshold = o.threshold or 20,
        selected = o.selected ~= false,
        timer_runs = 0,
        logs = {},
    }
    function f.power:toggleSuspend()
        self.toggles = self.toggles + 1
        if self.fail then error("toggle boom") end
    end
    local settings = {}
    function settings:getIntervalMinutes() return f.interval end
    function settings:getMinBattery() return f.threshold end
    local wm = f.wm
    if o.no_manager then wm = nil end
    f.sched = Scheduler.new{
        settings = settings,
        decide = Wakeup.shouldSchedule,
        wakeup_mgr = wm,
        is_kindle = o.kindle ~= false,
        powerd = f.power,
        ui_manager = f.ui,
        plugin_share = f.share,
        is_charging = function() return f.charging end,
        battery = function() return f.battery end,
        selected = function() return f.selected end,
        on_timer = function() f.timer_runs = f.timer_runs + 1 end,
        translate = function(t) return "T:" .. t end,
        log = function(m) f.logs[#f.logs + 1] = m end,
    }
    return f
end

describe("mfp_scheduler", function()
    describe("support", function()
        it("is supported for a Kindle with a manager", function()
            local f = build()
            assert.is_true(f.sched:isSupported())
            assert.is_nil(f.sched:unsupportedNote())
        end)
        it("is not supported for a Kindle without a manager", function()
            local f = build{ no_manager = true }
            assert.is_false(f.sched:isSupported())
            assert.are.equal("T:" .. Scheduler.MSG_UNSUPPORTED, f.sched:unsupportedNote())
        end)
        it("is not supported on a non-Kindle device", function()
            local f = build{ kindle = false }
            assert.is_false(f.sched:isSupported())
            assert.is_string(f.sched:unsupportedNote())
        end)
        it("accepts is_kindle as a function and survives one that raises", function()
            local f = build()
            f.sched.deps.is_kindle = function() return true end
            assert.is_true(f.sched:isSupported())
            f.sched.deps.is_kindle = function() error("x") end
            assert.is_false(f.sched:isSupported())
        end)
        it("does not schedule on an unsupported device", function()
            local f = build{ kindle = false }
            assert.is_false(f.sched:refresh())
            assert.are.equal(0, #f.wm.tasks)
        end)
    end)

    describe("scheduling", function()
        it("queues one RTC task of interval x 60 seconds on battery", function()
            local f = build{ interval = 5 }
            assert.is_true(f.sched:refresh())
            assert.are.equal(1, #f.wm.tasks)
            assert.are.equal(300, f.wm.tasks[1].seconds)
            assert.are.equal(0, #f.ui.timers)
        end)
        it("finds the task again through the stable callback", function()
            local f = build()
            f.sched:refresh()
            f.sched:refresh()
            assert.are.equal(1, #f.wm.tasks)
            f.sched:cancel()
            assert.are.equal(0, #f.wm.tasks)
        end)
        it("uses a timer and holds auto-suspend while charging", function()
            local f = build{ charging = true, pause = false }
            assert.is_true(f.sched:refresh())
            assert.are.equal(0, #f.wm.tasks)
            assert.are.equal(0, f.wm.add_calls)
            assert.are.equal(1, #f.ui.timers)
            assert.are.equal(3600, f.ui.timers[1].seconds)
            assert.is_true(f.share.pause_auto_suspend)
        end)
        it("does not schedule below the threshold on battery", function()
            local f = build{ battery = 10 }
            assert.is_false(f.sched:refresh())
            assert.are.equal(0, #f.wm.tasks)
        end)
        it("rejects a bad number of minutes", function()
            local f = build()
            assert.is_false(f.sched:schedule(0))
            assert.is_false(f.sched:schedule("x"))
            assert.is_false(f.sched:schedule(0 / 0))
        end)
        it("logs and continues when addTask raises", function()
            local f = build()
            f.wm.fail_add = true
            assert.is_false(f.sched:refresh())
            assert.is_true(#f.logs > 0)
            assert.truthy(f.logs[1]:find("MyFriend.PET:", 1, true))
        end)
        it("releases the hold when the timer cannot be scheduled", function()
            local f = build{ charging = true, pause = false }
            f.ui.fail_schedule = true
            assert.is_false(f.sched:refresh())
            assert.is_false(f.share.pause_auto_suspend)
        end)
        it("switches mechanism on charging and not charging", function()
            local f = build()
            f.sched:refresh()
            f.charging = true
            f.sched:onCharging()
            assert.are.equal(0, #f.wm.tasks)
            assert.are.equal(1, #f.ui.timers)
            f.charging = false
            f.sched:onNotCharging()
            assert.are.equal(1, #f.wm.tasks)
            assert.are.equal(0, #f.ui.timers)
        end)
    end)

    describe("callbacks", function()
        it("the timer fire runs on_timer and releases the hold", function()
            local f = build{ charging = true, pause = false }
            f.sched:refresh()
            f.ui:fire()
            assert.are.equal(1, f.timer_runs)
            assert.is_false(f.share.pause_auto_suspend)
            assert.are.equal(0, #f.ui.timers)
        end)
        it("the alarm marks the cycle once and toggles suspend", function()
            local f = build()
            f.sched:refresh()
            f.wm:fire()
            assert.are.equal(1, f.power.toggles)
            assert.is_true(f.sched:consumeCyclePending())
            assert.is_false(f.sched:consumeCyclePending())
        end)
    end)

    describe("properties", function()
        it("Feature: wake-cycle, Property 10: at most one wake-up is pending, and the mechanism matches the power state", function()
            -- Removal never fails here: a failing removeTasks would keep a stale task by design.
            G.property("scheduler one pending", 100, function(rng)
                local f = build{
                    charging = rng(2) == 1,
                    battery = rng(5) == 1 and nil or rng(0, 100),
                    interval = rng(4) == 1 and 0 or rng(5, 1440),
                    threshold = rng(0, 100),
                    selected = rng(5) ~= 1,
                    kindle = rng(6) ~= 1,
                }
                local expected_minutes
                for _ = 1, rng(5, 30) do
                    f.wm.fail_add = rng(4) == 1
                    f.ui.fail_schedule = rng(4) == 1
                    f.power.fail = rng(3) == 1
                    local op = rng(9)
                    if op == 1 then
                        local m = rng(1, 2000)
                        if f.sched:schedule(m) then expected_minutes = m end
                    elseif op == 2 then
                        if f.sched:refresh() then expected_minutes = f.interval end
                    elseif op == 3 then
                        f.sched:cancel()
                        assert.are.equal(0, #f.wm.tasks)
                        assert.are.equal(0, #f.ui.timers)
                    elseif op == 4 then
                        f.charging = true
                        if f.sched:onCharging() then expected_minutes = f.interval end
                    elseif op == 5 then
                        f.charging = false
                        if f.sched:onNotCharging() then expected_minutes = f.interval end
                    elseif op == 6 then
                        f.wm:fire()
                    elseif op == 7 then
                        f.ui:fire()
                    elseif op == 8 then
                        f.battery = rng(3) == 1 and nil or rng(0, 100)
                    else
                        f.interval = rng(3) == 1 and 0 or rng(5, 1440)
                    end
                    assert.is_true(#f.wm.tasks <= 1)
                    assert.is_true(#f.ui.timers <= 1)
                    assert.is_true(#f.wm.tasks + #f.ui.timers <= 1)
                    if f.charging then
                        assert.are.equal(0, #f.wm.tasks)
                    else
                        assert.are.equal(0, #f.ui.timers)
                    end
                    local pending = f.wm.tasks[1] or f.ui.timers[1]
                    if pending then
                        assert.are.equal(expected_minutes * 60, pending.seconds)
                    end
                end
            end)
        end)
    end)
end)
