-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Read-only pet Status for other plugins, and its registration in pluginshare. No UI, no KOReader.
local Game = require("mfp_game")
local Frame = require("mfp_frame")

local Status = {}

-- Contract version. Adding a field keeps it; removing a field or changing the
-- meaning, type or range of one raises it.
Status.VERSION = 1

-- Gray tone (0 black to 255 white) of each drawing character. Plain integers,
-- so the Consumer needs no Blitbuffer. Same grays the monster view paints.
Status.GRAY = { ["#"] = 0, ["="] = 102, ["-"] = 204, ["o"] = 255 }

-- Dotted path of every field a Status can hold, sorted. Lists and Block fields
-- are not listed (sprite.blocks stands for the whole list). The contract spec
-- compares it with a built Status and with both READMEs.
Status.FIELDS = {
    "departed", "evolution.kind", "evolution.progress", "evolution.ready",
    "evolution.remaining", "evolution.unit", "monster", "name", "needs.energy",
    "needs.fullness", "needs.happiness", "needs.hygiene", "needs_care", "phrase",
    "pose", "sleeping", "sprite.blocks", "sprite.h", "sprite.icon.blocks",
    "sprite.icon.h", "sprite.icon.w", "sprite.w", "version",
}

local NEEDS = { "fullness", "happiness", "energy", "hygiene" }

local function deepCopy(v)
    if type(v) ~= "table" then return v end
    local copy = {}
    for k, x in pairs(v) do copy[deepCopy(k)] = deepCopy(x) end
    return copy
end

-- Floor, not round: Game.mood tests integer thresholds, so 29.9 must show as 29 (below 30).
local function whole(n)
    return math.max(0, math.min(100, math.floor(n)))
end

-- Returns a Sprite from the first frame of the pose (else of "normal"), or nil.
-- The icon has its own pcall: a bad icon must not cost the Sprite. PNG-only
-- monsters have no rows, so they have no Sprite in this first cut.
local function buildSprite(m, pose)
    if not m or type(m.rows) ~= "table" then return nil end
    local frames = m.rows[pose]
    local rows = frames and frames[1] or (m.rows.normal and m.rows.normal[1])
    if not rows then return nil end
    local sprite = Frame.buildFrame(rows, Status.GRAY)
    local ok, icon = pcall(function()
        local icon_rows = Frame.poseIcon(m.rows, pose)
        return icon_rows and Frame.buildFrame(icon_rows, Status.GRAY) or nil
    end)
    sprite.icon = ok and icon or nil
    return sprite
end

local function project(opts)
    local saved = opts.saved
    if not Game.hasSave(saved) then return nil, "no pet" end
    local now = opts.now
    -- Deep copy: Game.update changes its argument and the real state (including
    -- updated_at) must stay as saved. The game flow alone advances it.
    local s = deepCopy(saved)
    if s.updated_at == nil then s.updated_at = now end
    if type(s.updated_at) ~= "number" then return nil, "invalid state" end
    for _, k in ipairs(NEEDS) do
        if type(s[k]) ~= "number" then return nil, "invalid state" end
    end
    -- Time only. Game.check is not called: evolution, capture and departure
    -- belong to the game flow, never to a read.
    Game.update(s, now)
    local pose, source = Game.mood(s)
    local translate = opts.translate or function(text) return text end
    local status = {
        version = Status.VERSION,
        monster = s.monster,
        name = s.monster,
        needs = {},
        sleeping = s.sleeping == true,
        -- Only the flag the game already saved; a departure not yet applied is not reported.
        departed = opts.care_mode and s.departed == true or false,
        pose = pose,
        phrase = translate(source),
        needs_care = pose == "sad",
    }
    for _, k in ipairs(NEEDS) do status.needs[k] = whole(s[k]) end

    local catalog = opts.catalog
    local m = type(catalog) == "table" and type(catalog.by_id) == "table" and catalog.by_id[s.monster] or nil
    if m and type(m.name) == "string" and m.name ~= "" then status.name = m.name end
    local ok, sprite = pcall(buildSprite, m, pose)
    status.sprite = ok and sprite or nil
    -- Own pcall: a bad catalog costs the evolution field only. Game.evolution
    -- is read only and returns a fresh table; s is already updated.
    local eok, evolution = pcall(Game.evolution, s, catalog, opts.care_mode, now)
    status.evolution = eok and type(evolution) == "table" and evolution or nil
    return status
end

-- Returns a new Status table, or nil plus an English reason when there is no
-- pet or the state cannot be projected. Never raises.
-- opts: saved (not modified), now, care_mode, catalog { by_id, starters }, translate.
function Status.build(opts)
    local ok, status, reason = pcall(project, opts)
    if not ok then return nil, tostring(status) end
    return status, reason
end

-- Returns true after setting version and getStatus on share.myfriendpet, or
-- false plus the error message. Another plugin may own the table already, so a
-- table is never replaced and no other field is touched.
function Status.register(share, getStatus)
    local ok, err = pcall(function()
        if type(share.myfriendpet) ~= "table" then share.myfriendpet = {} end
        share.myfriendpet.version = Status.VERSION
        share.myfriendpet.getStatus = getStatus
    end)
    if not ok then return false, tostring(err) end
    return true
end

return Status
