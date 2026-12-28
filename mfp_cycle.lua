-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Wake cycle sequence run after a wake-up. Pure: no KOReader requires, so it runs under busted.
--
-- Credit: adapted from ri_cycle.lua of randomimage.koplugin (author Marcelo Machado,
-- AGPL-3.0-or-later, https://github.com/MarceloMachadoxD/randomimage.koplugin). The
-- adaptation is by the same author. The approach in RandomImage was inspired by
-- "Active Sleep" in WeatherLockscreen (Andreas Loesel, AGPL-3.0,
-- https://github.com/loeffner/WeatherLockscreen). Only that idea is reused.
local Cycle = {}

-- Runs one dependency under pcall. Returns ok, value. A missing function or a
-- raised error is logged and counts as a failure.
local function guarded(log, name, fn, ...)
    if type(fn) ~= "function" then
        if type(log) == "function" then
            pcall(log, "MyFriend.PET: cycle: " .. name .. " failed: missing function")
        end
        return false, nil
    end
    local ok, value = pcall(fn, ...)
    if not ok then
        if type(log) == "function" then
            pcall(log, "MyFriend.PET: cycle: " .. name .. " failed: " .. tostring(value))
        end
        return false, nil
    end
    return true, value
end

local function truthy(ok, value)
    return ok and value ~= nil and value ~= false
end

-- Returns true only when battery and threshold are numbers, the battery is below
-- the threshold and the device is not charging. An unknown level is not "low".
local function isLowBattery(state)
    if type(state) ~= "table" then return false end
    if state.charging == true then return false end
    if type(state.battery) ~= "number" or type(state.threshold) ~= "number" then return false end
    return state.battery < state.threshold
end

-- deps = {
--   state     = function() -> { battery, threshold, charging },
--   redraw    = function() -> truthy when a new image is on screen; may raise,
--   schedule  = function() -> truthy when a wake-up is pending afterwards; may raise,
--   user_woke = function() -> true to stay awake; may raise (counts as false),
--   suspend   = function() -> truthy when a suspend was requested; may raise,
--   log       = function(msg), optional,
-- }
-- Returns { shown = boolean, rescheduled = boolean, suspended = boolean }. Never raises.
-- The firing alarm task is never cancelled here, because KOReader removes it afterwards.
function Cycle.run(deps)
    if type(deps) ~= "table" then deps = {} end
    local log = deps.log
    local result = { shown = false, rescheduled = false, suspended = false }

    local ok_state, state = guarded(log, "state", deps.state)
    if not ok_state then state = nil end

    if not isLowBattery(state) then
        result.shown = truthy(guarded(log, "redraw", deps.redraw))
        -- Schedule even when the redraw failed, so the next refresh still happens.
        result.rescheduled = truthy(guarded(log, "schedule", deps.schedule))
    end

    local ok_woke, woke = guarded(log, "user_woke", deps.user_woke)
    if ok_woke and woke == true then return result end

    result.suspended = truthy(guarded(log, "suspend", deps.suspend))
    return result
end

return Cycle
