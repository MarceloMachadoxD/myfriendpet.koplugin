-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Test-only printer for the monster .txt format. Inverse of Format.parseTxt.
local Printer = {}

local META_KEYS = { "name", "evolves_to", "evolves_with", "evolves_days", "evolves_bad" }
local POSE_ORDER = { "normal", "happy", "sleeping", "sad", "eating" }

Printer.META_KEYS = META_KEYS
Printer.POSE_ORDER = POSE_ORDER

-- Returns the .txt text of a definition { meta = { key = value }, poses = { pose = { rows, ... } } }.
-- Each frame is a list of row strings; a repeated pose header makes one more frame.
function Printer.print(def)
    local out = {}
    for _, key in ipairs(META_KEYS) do
        if def.meta[key] ~= nil then
            out[#out + 1] = key .. ": " .. def.meta[key]
        end
    end
    out[#out + 1] = ""
    for _, pose in ipairs(POSE_ORDER) do
        for _, frame in ipairs(def.poses[pose] or {}) do
            out[#out + 1] = "[" .. pose .. "]"
            for _, row in ipairs(frame) do
                out[#out + 1] = row
            end
            out[#out + 1] = ""
        end
    end
    return table.concat(out, "\n") .. "\n"
end

-- Returns an iterator over the lines of a text, like io.lines.
function Printer.lines(text)
    return text:gmatch("([^\n]*)\n")
end

return Printer
