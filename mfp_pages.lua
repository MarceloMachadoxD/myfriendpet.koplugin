-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Page counting rule. Pure: no KOReader requires, time comes from the caller.
local Pages = {}

-- Minimum seconds between two counted pages. Flipping faster does not count.
Pages.MIN_SECONDS = 5

-- Returns counted (boolean) and the new last-counted time.
-- previous: page before this update, or nil on the first page after opening.
-- page: the new page. last_counted: time of the last counted page, or nil.
-- now: current time in seconds, passed by the caller.
-- Only forward steps of 1 or 2 pages count; going back or skipping does not.
function Pages.evaluate(previous, page, last_counted, now)
    if previous == nil or page == nil or now == nil then return false, last_counted end
    local step = page - previous
    if step < 1 or step > 2 then return false, last_counted end
    if now - (last_counted or -math.huge) < Pages.MIN_SECONDS then
        return false, last_counted
    end
    return true, now
end

return Pages
