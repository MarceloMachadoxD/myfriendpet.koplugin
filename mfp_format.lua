-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Monster .txt parser. Pure: no KOReader requires, so it runs under busted.
local Format = {}

-- Largest frame side, in characters (pixels once drawn).
Format.MAX_SIDE = 64

local POSES = { normal = true, happy = true, sleeping = true, sad = true, eating = true }
local KEYS = {
    name = true, evolves_to = true, evolves_with = true,
    evolves_days = true, evolves_bad = true,
}
-- Painted glyphs and transparent glyphs.
local PAINTED = { ["#"] = true, ["="] = true, ["-"] = true, ["o"] = true }
local TRANSPARENT = { ["."] = true, [" "] = true }

-- Raises an error when a frame is too big or has an invalid character.
local function checkFrame(rows)
    assert(#rows <= Format.MAX_SIDE, "frame taller than " .. Format.MAX_SIDE .. " rows")
    for _, row in ipairs(rows) do
        assert(#row <= Format.MAX_SIDE, "row longer than " .. Format.MAX_SIDE .. " characters")
        for i = 1, #row do
            local c = row:sub(i, i)
            assert(PAINTED[c] or TRANSPARENT[c], "invalid character: '" .. c .. "'")
        end
    end
end

-- Parses a monster .txt from an iterator of lines.
-- Returns meta (string values by key) and poses ({ [pose] = { frame, ... } },
-- each frame a list of row strings). Raises English errors for unknown keys,
-- unknown poses, invalid characters and frames larger than 64 by 64.
function Format.parseTxt(lines)
    local meta, poses = {}, {}
    local rows, pose
    local function closeFrame()
        if pose and #rows > 0 then
            checkFrame(rows)
            poses[pose] = poses[pose] or {}
            table.insert(poses[pose], rows)
        end
        pose, rows = nil, nil
    end
    local first = true
    for line in lines do
        if first then
            line = line:gsub("^\239\187\191", "") -- UTF-8 BOM
            first = false
        end
        line = line:gsub("%s+$", "")
        local header = line:match("^%[(%a+)%]$")
        if line:sub(1, 1) == ";" then -- comment
        elseif header then
            closeFrame()
            assert(POSES[header], "unknown pose: [" .. header .. "]")
            pose, rows = header, {}
        elseif line == "" then
            closeFrame()
        elseif pose then
            table.insert(rows, line)
        else
            local key, value = line:match("^([%a_]+)%s*:%s*(.-)$")
            assert(key, "line outside a [pose]: " .. line)
            assert(KEYS[key], "unknown key: " .. key)
            meta[key] = value
        end
    end
    closeFrame()
    return meta, poses
end

return Format
