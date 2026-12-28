-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- RTC alarm, charging timer and auto-suspend hold. No KOReader requires: every KOReader object is injected.
--
-- Credit: adapted by the same author from ri_scheduler.lua in RandomImage
-- (Marcelo Machado, AGPL-3.0-or-later,
-- https://github.com/MarceloMachadoxD/randomimage.koplugin). The approach in
-- RandomImage was inspired by "Active Sleep" in WeatherLockscreen by Andreas
-- Loesel (AGPL-3.0, https://github.com/loeffner/WeatherLockscreen). Only that
-- idea is reused from WeatherLockscreen; no code is copied from it.
--
-- deps = {
--   settings     = Settings instance (getIntervalMinutes, getMinBattery),
--   decide       = function(args) -> boolean   (Wakeup.shouldSchedule),
--   wakeup_mgr   = { addTask(self, seconds, cb), removeTasks(self, epoch, cb) } | nil,
--   is_kindle    = boolean | function() -> boolean,
--   powerd       = { toggleSuspend(self) } | nil,
--   ui_manager   = { scheduleIn(self, seconds, cb), unschedule(self, cb) } | nil,
--   plugin_share = table | nil,
--   is_charging  = function() -> boolean,
--   battery      = function() -> number|nil,
--   selected     = function() -> boolean,   -- screensaver_type == "myfriendpet"
--   on_timer     = function() | nil,        -- runs the cycle without suspending
--   translate    = function(text) -> text, optional,
--   log          = function(msg), optional (warnings),
--   info         = function(msg), optional (progress),
-- }
local Scheduler = {}
Scheduler.__index = Scheduler

-- Must match an entry in l10n/templates/koreader.pot.
Scheduler.MSG_UNSUPPORTED = "Scheduled wake-ups are not available on this device"

-- Returns a new scheduler. Creates two stable callbacks so removeTasks and
-- unschedule can find the task and the timer again.
function Scheduler.new(deps)
    local self = setmetatable({}, Scheduler)
    self.deps = type(deps) == "table" and deps or {}
    self.cycle_pending = false
    self.charging_timer_active = false
    self.pause_saved = false -- true while this scheduler holds pause_auto_suspend
    self.pause_previous = nil
    self.alarm_callback = function() self:onAlarm() end
    self.timer_callback = function() self:onTimer() end
    return self
end

function Scheduler:_log(msg)
    local f = self.deps.log
    if f then pcall(f, msg) end
end

-- Progress lines for field debugging: the RTC flow cannot be reproduced on a PC.
function Scheduler:_info(msg)
    local f = self.deps.info
    if f then pcall(f, msg) end
end

-- Calls fn(...) in pcall. Returns ok, value. A failure is logged with `what`.
function Scheduler:_call(what, fn, ...)
    if type(fn) ~= "function" then return false end
    local ok, value = pcall(fn, ...)
    if not ok then
        self:_log("MyFriend.PET: " .. what .. " failed: " .. tostring(value))
        return false
    end
    return true, value
end

-- Returns true only for a Kindle that has a wake-up manager.
function Scheduler:isSupported()
    local d = self.deps
    local kindle = d.is_kindle
    if type(kindle) == "function" then
        local ok, value = pcall(kindle)
        kindle = ok and value or false
    end
    return kindle == true and d.wakeup_mgr ~= nil
end

-- Returns the translated unsupported text, or nil when wake-ups are supported.
function Scheduler:unsupportedNote()
    if self:isSupported() then return nil end
    local text = Scheduler.MSG_UNSUPPORTED
    if type(self.deps.translate) == "function" then
        local ok, value = pcall(self.deps.translate, text)
        if ok and type(value) == "string" then return value end
    end
    return text
end

-- Returns true when the device is charging. A failing reader counts as false.
function Scheduler:_charging()
    local ok, value = self:_call("is_charging", self.deps.is_charging)
    return ok and value == true
end

-- Returns the args table for deps.decide. A failing reader yields the failing value.
function Scheduler:state()
    local d = self.deps
    local s = d.settings
    local _, battery = self:_call("battery", d.battery)
    if type(battery) ~= "number" then battery = nil end
    local _, interval = self:_call("getIntervalMinutes", s and s.getIntervalMinutes, s)
    local _, threshold = self:_call("getMinBattery", s and s.getMinBattery, s)
    local _, selected = self:_call("selected", d.selected)
    return {
        supported = self:isSupported(),
        selected = selected == true,
        interval = interval,
        battery = battery,
        threshold = threshold,
        charging = self:_charging(),
    }
end

function Scheduler:_removeAlarm()
    local wm = self.deps.wakeup_mgr
    if wm then
        self:_call("removeTasks", wm.removeTasks, wm, nil, self.alarm_callback)
    end
end

function Scheduler:_stopTimer()
    if self.charging_timer_active then
        local ui = self.deps.ui_manager
        if ui then
            self:_call("unschedule", ui.unschedule, ui, self.timer_callback)
        end
        self.charging_timer_active = false
    end
end

-- Keeps the device awake while the charging timer runs. Saves the previous
-- value once, so nested holds never overwrite it.
function Scheduler:_holdAutoSuspend()
    local share = self.deps.plugin_share
    if type(share) == "table" and not self.pause_saved then
        self.pause_previous = share.pause_auto_suspend
        share.pause_auto_suspend = true
        self.pause_saved = true
    end
end

function Scheduler:_releaseAutoSuspend()
    local share = self.deps.plugin_share
    if type(share) == "table" and self.pause_saved then
        share.pause_auto_suspend = self.pause_previous
        self.pause_previous = nil
        self.pause_saved = false
    end
end

-- Removes the RTC task, the charging timer and the auto-suspend hold.
function Scheduler:cancel()
    self:_removeAlarm()
    self:_stopTimer()
    self:_releaseAutoSuspend()
end

-- Registers the next wake-up `minutes` from now and leaves at most one pending.
-- On battery it is an RTC alarm. While charging the Kindle never deep-suspends,
-- so the alarm would not fire: a UI timer replaces it and auto-suspend is held.
-- Returns true when a wake-up is pending afterwards.
function Scheduler:schedule(minutes)
    if type(minutes) ~= "number" or minutes ~= minutes or minutes < 1 then
        return false
    end
    self:cancel()
    local d = self.deps
    local seconds = minutes * 60
    local charging = self:_charging()
    self:_info(string.format("scheduling the next wake-up in %d s (charging=%s)",
        seconds, tostring(charging)))
    if charging then
        local ui = d.ui_manager
        if not ui then return false end
        self:_holdAutoSuspend()
        local ok = self:_call("scheduleIn", ui.scheduleIn, ui, seconds, self.timer_callback)
        if not ok then
            self:_releaseAutoSuspend()
            return false
        end
        self.charging_timer_active = true
        return true
    end
    local wm = d.wakeup_mgr
    if not wm then return false end
    return (self:_call("addTask", wm.addTask, wm, seconds, self.alarm_callback))
end

-- Makes the pending wake-up match the settings and the device state.
-- Returns true when a wake-up is pending afterwards.
function Scheduler:refresh()
    local st = self:state()
    local ok, should = self:_call("decide", self.deps.decide, st)
    should = ok and should == true
    self:_info(string.format(
        "refresh: supported=%s selected=%s interval=%s battery=%s threshold=%s charging=%s -> schedule=%s",
        tostring(st.supported), tostring(st.selected), tostring(st.interval),
        tostring(st.battery), tostring(st.threshold), tostring(st.charging), tostring(should)))
    if should then
        return self:schedule(st.interval)
    end
    self:cancel()
    return false
end

-- RTC alarm callback. Only marks the cycle and simulates the resume that a
-- Kindle needs. It never schedules or cancels: KOReader removes the firing
-- task itself afterwards.
function Scheduler:onAlarm()
    self:_info("RTC alarm callback fired, simulating a resume")
    self.cycle_pending = true
    local p = self.deps.powerd
    if p then
        self:_call("toggleSuspend", p.toggleSuspend, p)
    end
end

-- Charging timer callback. The screen is awake, so the cycle runs directly.
function Scheduler:onTimer()
    self:_info("charging timer fired")
    self.charging_timer_active = false
    self:_releaseAutoSuspend()
    self:_call("timer cycle", self.deps.on_timer)
end

-- Returns true once after an alarm marked a cycle, then clears the flag.
function Scheduler:consumeCyclePending()
    local pending = self.cycle_pending
    self.cycle_pending = false
    return pending
end

-- Charger plugged in: switch from the RTC alarm to the UI timer.
function Scheduler:onCharging()
    return self:refresh()
end

-- Charger removed: switch back to the RTC alarm.
function Scheduler:onNotCharging()
    return self:refresh()
end

return Scheduler
