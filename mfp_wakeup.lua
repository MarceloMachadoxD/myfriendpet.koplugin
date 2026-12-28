-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Wake-up scheduling decision. Pure: no KOReader requires, so it runs under busted.
local Wakeup = {}

-- Below this battery level (%) the device is not woken up. Battery comes first.
Wakeup.MIN_BATTERY = 20

-- Returns true when a wake-up task should be queued, false otherwise.
-- args = {
--   image_on_screen = boolean,    -- the plugin image is what is on screen
--   option_on       = boolean,    -- true when screensaver_type == "myfriendpet"
--   interval        = number,     -- seconds; 0 or less means off
--   battery         = number|nil, -- percent; nil means unknown, which does not schedule
--   pending         = boolean,    -- a task of this plugin is already queued
--   manager         = boolean,    -- the device has a wake-up manager
-- }
-- A missing field counts as the failing value.
function Wakeup.shouldSchedule(args)
    if type(args) ~= "table" then return false end
    if args.image_on_screen ~= true then return false end
    if args.option_on ~= true then return false end
    if args.manager ~= true then return false end
    if args.pending ~= false then return false end
    if type(args.interval) ~= "number" or not (args.interval > 0) then return false end
    if type(args.battery) ~= "number" or not (args.battery >= Wakeup.MIN_BATTERY) then return false end
    return true
end

-- Returns { cancel = false, pending = false }: what the alarm callback does about
-- the task that is firing. It never cancels it, because KOReader removes it
-- afterwards, and it is no longer pending once it fires.
function Wakeup.afterFire()
    return { cancel = false, pending = false }
end

return Wakeup
