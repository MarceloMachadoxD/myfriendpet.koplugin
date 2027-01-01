-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriendPet

-- Frame building, tone mapping and monster file choice. No UI, no KOReader.
local Format = require("mfp_format")

local Frame = {}

local MAX_SIDE = Format.MAX_SIDE

Frame.TRANSPARENT = { ["."] = true, [" "] = true }
-- Gray tones from darkest to lightest. A pixel tone below THRESHOLDS[i] gets
-- TONES[i]; anything at or above the last threshold gets the last tone.
Frame.TONES = { "#", "=", "-", "o" }
Frame.THRESHOLDS = { 64, 160, 232 }

-- Returns { w, h, blocks } from a list of row strings. colors maps a drawable
-- character to an opaque value chosen by the caller. Each block is a horizontal
-- run { x, y, w, color } with 0-based x and y. Raises English errors for a frame
-- taller than MAX_SIDE, a row longer than MAX_SIDE or an unknown character.
function Frame.buildFrame(rows, colors)
    local frame = { w = 0, h = #rows, blocks = {} }
    assert(#rows <= MAX_SIDE, "frame taller than " .. MAX_SIDE .. " rows")
    for y, row in ipairs(rows) do
        assert(#row <= MAX_SIDE, "row longer than " .. MAX_SIDE .. " characters")
        frame.w = math.max(frame.w, #row)
        local x = 1
        while x <= #row do
            local c = row:sub(x, x)
            local last = x
            while row:sub(last + 1, last + 1) == c do last = last + 1 end
            if colors[c] then
                table.insert(frame.blocks, { x = x - 1, y = y - 1, w = last - x + 1, color = colors[c] })
            else
                assert(Frame.TRANSPARENT[c], "invalid character: '" .. c .. "'")
            end
            x = last + 1
        end
    end
    return frame
end

-- Returns "." when alpha < 128, otherwise "#" (tone < 64), "=" (< 160),
-- "-" (< 232) or "o". tone = 0.299*r + 0.587*g + 0.114*b; inputs are 0..255.
function Frame.toneChar(r, g, b, alpha)
    if alpha < 128 then return "." end
    -- Integer math (tone * 1000): floating point put pure gray 64 just below 64.
    local tone = 299 * r + 587 * g + 114 * b
    for i, limit in ipairs(Frame.THRESHOLDS) do
        if tone < limit * 1000 then return Frame.TONES[i] end
    end
    return Frame.TONES[#Frame.TONES]
end

-- Small icons drawn next to the monster when its sprite has no frames for the
-- current pose. A monster with a single drawing still shows its state this way.
-- Same characters as a drawing; the shapes stay under 8x8.
Frame.ICONS = {
    sleeping = { "#######.", ".....#..", "....#...", "...#....", "..#.....", ".#......", "#######." },
    sad = { "...#....", "..#o#...", ".#ooo#..", ".#ooo#..", "..###..." },
    happy = { ".##..##.", "#==##==#", "#======#", "#======#", ".#====#.", "..#==#..", "...##..." },
    eating = { ".##.....", ".##..##.", ".....##." },
}
-- Returns the icon rows for pose, or nil. An icon shows only when the monster
-- has no frames for that pose (poses maps pose name to a list of frames).
-- "normal" never has an icon.
function Frame.poseIcon(poses, pose)
    if poses[pose] and #poses[pose] > 0 then return nil end
    return Frame.ICONS[pose]
end
-- Returns { pose = { rows, ... } } from a horizontal strip of square frames.
-- charAt(x, y) gives the drawing character of pixel x, y (0-based) and side is
-- the frame size. Frame i goes to order[i]; frames past #order are ignored and
-- a frame whose characters are all "." is skipped. Each rows is a list of
-- side strings of side characters.
function Frame.stripRows(width, side, charAt, order)
    local poses = {}
    for i = 1, math.min(width / side, #order) do
        local rows, empty = {}, true
        for y = 0, side - 1 do
            local chars = {}
            for x = 0, side - 1 do
                chars[x + 1] = charAt((i - 1) * side + x, y)
                if chars[x + 1] ~= "." then empty = false end
            end
            rows[y + 1] = table.concat(chars)
        end
        if not empty then
            local pose = order[i]
            poses[pose] = poses[pose] or {}
            table.insert(poses[pose], rows)
        end
    end
    return poses
end

-- Returns true when the PNG must be read: the .txt gave no poses and a PNG
-- exists. poses is the table read from the .txt (empty when there is no .txt).
function Frame.needsPng(poses, files)
    return next(poses or {}) == nil and files ~= nil and files.png ~= nil
end

-- Returns files[id] = { txt = path, png = path } from a list of
-- { folder = "path", names = { "unicorn.txt", ... } }, in folder order.
-- Names starting with "_" or "." are skipped (templates, hidden files) and
-- extensions are case-insensitive. A later folder replaces the whole entry of
-- an id, so a user monster overrides a bundled one completely.
function Frame.pickFiles(listings)
    local files = {}
    for _, listing in ipairs(listings) do
        local here = {}
        for _, name in ipairs(listing.names) do
            local id, ext = name:match("^([^_%.].*)%.(%a+)$")
            ext = ext and ext:lower()
            if ext == "txt" or ext == "png" then
                here[id] = here[id] or {}
                here[id][ext] = listing.folder .. "/" .. name
            end
        end
        for id, f in pairs(here) do files[id] = f end
    end
    return files
end

return Frame
