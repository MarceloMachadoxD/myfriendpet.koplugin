-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Property test for the auto-suspend hold of mfp_scheduler, with fake injected objects.
local Scheduler = require("mfp_scheduler")
local Wakeup = require("mfp_wakeup")
local G = require("helpers.generator")

-- Fake UI manager: a list of timers, removed by callback like KOReader does.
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

-- Builds a charging scheduler. `initial` is the starting pause_auto_suspend (nil, true or false).
local function build(initial)
    local f = {
        ui = fakeUI(),
        share = { pause_auto_suspend = initial },
        timer_runs = 0,
        fail_timer = false,
    }
    local wm = {}
    function wm:addTask() end
    function wm:removeTasks() end
    local settings = {}
    function settings:getIntervalMinutes() return 60 end
    function settings:getMinBattery() return 20 end
    f.sched = Scheduler.new{
        settings = settings,
        decide = Wakeup.shouldSchedule,
        wakeup_mgr = wm,
        is_kindle = true,
        powerd = { toggleSuspend = function() end },
        ui_manager = f.ui,
        plugin_share = f.share,
        is_charging = function() return true end,
        battery = function() return 80 end,
        selected = function() return true end,
        on_timer = function()
            f.timer_runs = f.timer_runs + 1
            if f.fail_timer then error("cycle boom") end
        end,
    }
    return f
end

describe("mfp_scheduler auto-suspend hold", function()
    it("Feature: wake-cycle, Property 11: the auto-suspend hold is restored", function()
        local initials = { false, true, "nil" }
        G.property("scheduler hold restored", 100, function(rng)
            local pick = initials[rng(3)]
            local initial = pick ~= "nil" and pick or nil
            local f = build(initial)
            for _ = 1, rng(3, 30) do
                f.ui.fail_schedule = rng(4) == 1
                f.fail_timer = rng(3) == 1
                local op = rng(4)
                if op == 1 then
                    f.sched:schedule(rng(1, 2000))
                elseif op == 2 then
                    f.sched:refresh()
                elseif op == 3 then
                    f.sched:cancel()
                    assert.are.equal(initial, f.share.pause_auto_suspend)
                else
                    local had_timer = #f.ui.timers > 0
                    local runs = f.timer_runs
                    f.ui:fire()
                    if had_timer then
                        assert.are.equal(runs + 1, f.timer_runs)
                        assert.are.equal(initial, f.share.pause_auto_suspend)
                    end
                end
                if #f.ui.timers > 0 then
                    assert.is_true(f.share.pause_auto_suspend)
                else
                    assert.are.equal(initial, f.share.pause_auto_suspend)
                end
            end
            f.sched:cancel()
            assert.are.equal(initial, f.share.pause_auto_suspend)
        end)
    end)
end)
