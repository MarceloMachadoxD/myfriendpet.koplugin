-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Typed access to the refresh interval and the battery threshold. Pure: no KOReader requires, so it runs under busted.
--
-- Credit: adapted from ri_settings.lua of RandomImage (author Marcelo Machado,
-- AGPL-3.0-or-later, https://github.com/MarceloMachadoxD/randomimage.koplugin).
-- The code is adapted by the same author, who holds the copyright of both
-- plugins. The approach in RandomImage was inspired by "Active Sleep" in
-- WeatherLockscreen (Andreas Loesel, AGPL-3.0,
-- https://github.com/loeffner/WeatherLockscreen); only that idea is reused.
local Settings = {}
Settings.__index = Settings

Settings.KEYS = {
    interval = "myfriendpet_interval",
    min_battery = "myfriendpet_min_battery",
}

-- Shortest custom interval (minutes). The Kindle is ready to suspend about a
-- minute after locking, and KOReader drops an alarm already in the past by then.
Settings.MIN_INTERVAL = 5

-- Battery level (%) below which no wake-up is scheduled. Battery comes first.
Settings.DEFAULT_MIN_BATTERY = 20

-- Preset intervals in minutes. 0 is Off.
Settings.PRESETS = { 0, 60, 180, 360, 720, 1440 }

local function isWhole(value)
    return type(value) == "number"
        and value == value -- not NaN
        and value ~= math.huge
        and value ~= -math.huge
        and value == math.floor(value)
end

-- Returns { ok = boolean, minutes = integer|nil, warn_short = boolean }.
-- ok only for a finite whole number of at least MIN_INTERVAL. warn_short is
-- true when ok and the value is below 60 minutes.
function Settings.validateInterval(value)
    if isWhole(value) and value >= Settings.MIN_INTERVAL then
        return { ok = true, minutes = value, warn_short = value < 60 }
    end
    return { ok = false, minutes = nil, warn_short = false }
end

-- Returns the minutes in force for a raw stored value: the value when it is 0
-- or valid, otherwise 0 (off). Never raises.
function Settings.effectiveInterval(raw)
    if raw == 0 then return 0 end
    local result = Settings.validateInterval(raw)
    if result.ok then return result.minutes end
    return 0
end

-- Returns the one checked option for an effective interval: the matching
-- preset in minutes (0 is Off), otherwise the string "custom".
function Settings.checkedOption(minutes)
    for _, preset in ipairs(Settings.PRESETS) do
        if minutes == preset then return preset end
    end
    return "custom"
end

-- Returns true when raw is a whole number from 0 to 100.
function Settings.validBattery(raw)
    return isWhole(raw) and raw >= 0 and raw <= 100
end

-- store needs readSetting(key), saveSetting(key, value) and an optional
-- flush(); G_reader_settings fits. log is an optional function(msg).
function Settings.new(store, log)
    return setmetatable({ store = store, log = log }, Settings)
end

function Settings:_warn(msg)
    if type(self.log) == "function" then
        pcall(self.log, "MyFriend.PET: " .. tostring(msg))
    end
end

function Settings:_read(key)
    local store = self.store
    if type(store) ~= "table" and type(store) ~= "userdata" then return nil end
    local ok, value = pcall(function() return store:readSetting(key) end)
    if ok then return value end
    self:_warn("failed to read setting " .. key .. ": " .. tostring(value))
    return nil
end

-- Returns true when the value was saved. A flush failure is logged and does
-- not undo the save.
function Settings:_write(key, value)
    local store = self.store
    local ok, err = pcall(function() store:saveSetting(key, value) end)
    if not ok then
        self:_warn("failed to save setting " .. key .. ": " .. tostring(err))
        return false
    end
    local flushed, ferr = pcall(function()
        if store.flush then store:flush() end
    end)
    if not flushed then
        self:_warn("failed to flush settings: " .. tostring(ferr))
    end
    return true
end

-- Returns the interval in minutes in force (0 = off).
function Settings:getIntervalMinutes()
    return Settings.effectiveInterval(self:_read(Settings.KEYS.interval))
end

-- Returns true when stored. Accepts 0 or a valid interval; a rejected value is never saved.
function Settings:setIntervalMinutes(minutes)
    if minutes ~= 0 and not Settings.validateInterval(minutes).ok then
        return false
    end
    return self:_write(Settings.KEYS.interval, minutes)
end

-- Returns the stored battery threshold when valid, otherwise the default.
function Settings:getMinBattery()
    local raw = self:_read(Settings.KEYS.min_battery)
    if Settings.validBattery(raw) then return raw end
    return Settings.DEFAULT_MIN_BATTERY
end

-- Returns true when stored; false keeps the old value.
function Settings:setMinBattery(percent)
    if not Settings.validBattery(percent) then return false end
    return self:_write(Settings.KEYS.min_battery, percent)
end

return Settings
