-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Wake-up scheduling decision. Pure: no KOReader requires, so it runs under busted.
--
-- Credit: the decision rule is adapted from the wake cycle of RandomImage
-- (randomimage.koplugin, author Marcelo Machado, AGPL-3.0-or-later,
-- https://github.com/MarceloMachadoxD/randomimage.koplugin). The code is
-- adapted by the same author. The approach in RandomImage was inspired by
-- "Active Sleep" in WeatherLockscreen by Andreas Loesel (AGPL-3.0,
-- https://github.com/loeffner/WeatherLockscreen). Only that idea is reused.
local Wakeup = {}

-- Returns true when a wake-up must be pending, false otherwise.
-- args = {
--   supported = boolean,    -- Kindle with a wake-up manager
--   selected  = boolean,    -- screensaver_type == "myfriendpet"
--   interval  = number,     -- effective minutes; 0 or less means off
--   battery   = number|nil, -- percent; nil means unknown, which never schedules
--   threshold = number|nil, -- percent; below it the device is not woken up
--   charging  = boolean,    -- charging ignores the threshold
-- }
-- A missing field counts as the failing value. Reads no global state.
function Wakeup.shouldSchedule(args)
    if type(args) ~= "table" then return false end
    if args.supported ~= true then return false end
    if args.selected ~= true then return false end
    if type(args.interval) ~= "number" or not (args.interval > 0) then return false end
    -- Unknown battery does not schedule, even while charging.
    if type(args.battery) ~= "number" then return false end
    if args.charging == true then return true end
    if type(args.threshold) ~= "number" then return false end
    return args.battery >= args.threshold
end

return Wakeup
