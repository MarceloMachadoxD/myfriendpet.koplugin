-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Loads monsters from .txt (character drawing) and .png (frame strip) files.
local Blitbuffer = require("ffi/blitbuffer")
local RenderImage = require("ui/renderimage")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local Format = require("mfp_format")

local Monsters = {}

local COLORS = {
    ["#"] = Blitbuffer.COLOR_BLACK,
    ["="] = Blitbuffer.COLOR_GRAY_6,
    ["-"] = Blitbuffer.COLOR_LIGHT_GRAY,
    ["o"] = Blitbuffer.COLOR_WHITE,
}
local TRANSPARENT = { ["."] = true, [" "] = true }
-- Frame order in a PNG strip.
local PNG_ORDER = { "normal", "normal", "happy", "sleeping", "sad", "eating" }
local MAX_SIDE = Format.MAX_SIDE

-- Returns a frame { w, h, blocks } from a list of row strings. Each block is a
-- horizontal run { x, y, w, color }, ready to paint.
local function buildFrame(rows)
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
            if COLORS[c] then
                table.insert(frame.blocks, { x = x - 1, y = y - 1, w = last - x + 1, color = COLORS[c] })
            else
                assert(TRANSPARENT[c], "invalid character: '" .. c .. "'")
            end
            x = last + 1
        end
    end
    return frame
end

-- Returns meta and poses (frames already built) read from a .txt file.
local function readTxt(path)
    local meta, rawPoses = Format.parseTxt(io.lines(path))
    local poses = {}
    for pose, frames in pairs(rawPoses) do
        poses[pose] = {}
        for _, rows in ipairs(frames) do
            table.insert(poses[pose], buildFrame(rows))
        end
    end
    return meta, poses
end

-- Returns the character that stands for a pixel: '.' for transparent, or one
-- of the four gray tones.
local function pixelToChar(color)
    local c = color:getColorRGB32()
    if c.alpha < 128 then return "." end
    local tone = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
    if tone < 64 then return "#" elseif tone < 160 then return "=" elseif tone < 232 then return "-" end
    return "o"
end

-- Reads a horizontal strip of square frames (side = image height).
local function readPng(path)
    local bb = RenderImage:renderImageFile(path)
    assert(bb, "could not open the PNG")
    local side, width = bb:getHeight(), bb:getWidth()
    local ok, poses = pcall(function()
        assert(side <= MAX_SIDE, "PNG too tall: export without scaling (max. " .. MAX_SIDE .. " px)")
        assert(width % side == 0, "the width must be a multiple of the height")
        local poses = {}
        for i = 1, math.min(width / side, #PNG_ORDER) do
            local rows, empty = {}, true
            for y = 0, side - 1 do
                local chars = {}
                for x = 0, side - 1 do
                    chars[x + 1] = pixelToChar(bb:getPixel((i - 1) * side + x, y))
                    if chars[x + 1] ~= "." then empty = false end
                end
                rows[y + 1] = table.concat(chars)
            end
            if not empty then
                local pose = PNG_ORDER[i]
                poses[pose] = poses[pose] or {}
                table.insert(poses[pose], buildFrame(rows))
            end
        end
        return poses
    end)
    bb:free()
    assert(ok, poses)
    return poses
end

-- Returns one monster built from its files ({ txt = path, png = path }).
-- The .txt drawing wins; a PNG only supplies the drawing when the .txt has none.
local function loadOne(id, files)
    local meta, poses = {}, {}
    if files.txt then meta, poses = readTxt(files.txt) end
    if not next(poses) and files.png then poses = readPng(files.png) end
    assert(poses.normal, "missing the [normal] pose")
    local m = {
        id = id,
        name = meta.name or (id:sub(1, 1):upper() .. id:sub(2)),
        evolves_to = meta.evolves_to,
        evolves_with = tonumber(meta.evolves_with) or 100,
        evolves_bad = meta.evolves_bad,
        evolves_days = tonumber(meta.evolves_days) or 3,
        poses = poses, w = 1, h = 1,
    }
    for _, frames in pairs(poses) do
        for _, f in ipairs(frames) do
            m.w, m.h = math.max(m.w, f.w), math.max(m.h, f.h)
        end
    end
    return m
end

-- Reads the folders in the given order; the last one wins when an id repeats.
-- Returns { by_id, ids, errors, starters, families }. Never writes to the folders.
function Monsters.load(folders)
    local files = {}
    for _, folder in ipairs(folders) do
        if lfs.attributes(folder, "mode") == "directory" then
            local here = {}
            for name in lfs.dir(folder) do
                -- Names starting with "_" are templates, not monsters.
                local id, ext = name:match("^([^_%.].*)%.(%a+)$")
                ext = ext and ext:lower()
                if ext == "txt" or ext == "png" then
                    here[id] = here[id] or {}
                    here[id][ext] = folder .. "/" .. name
                end
            end
            for id, f in pairs(here) do files[id] = f end
        end
    end

    local catalog = { by_id = {}, ids = {}, errors = {} }
    for id, f in pairs(files) do
        local ok, m = pcall(loadOne, id, f)
        if ok then
            catalog.by_id[id] = m
            table.insert(catalog.ids, id)
        else
            local reason = tostring(m):gsub("^.*%.lua:%d+: ", "")
            table.insert(catalog.errors, id .. ": " .. reason)
            logger.warn("MyFriend.PET: ignoring monster " .. id .. ": " .. reason)
        end
    end
    table.sort(catalog.ids)
    catalog.starters = Monsters.starters(catalog)
    catalog.families = Monsters.families(catalog)
    return catalog
end

-- Returns the first forms (monsters that are nobody's evolution).
function Monsters.starters(catalog)
    local evolved = {}
    for _, m in pairs(catalog.by_id) do
        if m.evolves_to then evolved[m.evolves_to] = true end
        if m.evolves_bad then evolved[m.evolves_bad] = true end
    end
    local list = {}
    for _, id in ipairs(catalog.ids) do
        if not evolved[id] then table.insert(list, id) end
    end
    return #list > 0 and list or catalog.ids
end

-- Returns the families: each one is the list of forms of an evolution line,
-- from the first to the last.
function Monsters.families(catalog)
    local seen, families = {}, {}
    for _, starter in ipairs(catalog.starters) do
        local family, queue = {}, { starter }
        while #queue > 0 do
            local m = catalog.by_id[table.remove(queue, 1)]
            if m and not seen[m.id] then
                seen[m.id] = true
                table.insert(family, m.id)
                if m.evolves_to then table.insert(queue, m.evolves_to) end
                if m.evolves_bad then table.insert(queue, m.evolves_bad) end
            end
        end
        if #family > 0 then table.insert(families, family) end
    end
    return families
end

Monsters.buildFrame = buildFrame

return Monsters
