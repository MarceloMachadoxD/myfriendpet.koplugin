-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriendPet

-- Loads monsters from .txt (character drawing) and .png (frame strip) files.
local Blitbuffer = require("ffi/blitbuffer")
local RenderImage = require("ui/renderimage")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local Format = require("mfp_format")
local Frame = require("mfp_frame")
local Game = require("mfp_game")

local Monsters = {}

local COLORS = {
    ["#"] = Blitbuffer.COLOR_BLACK,
    ["="] = Blitbuffer.COLOR_GRAY_6,
    ["-"] = Blitbuffer.COLOR_LIGHT_GRAY,
    ["o"] = Blitbuffer.COLOR_WHITE,
}
-- Frame order in a PNG strip.
local PNG_ORDER = { "normal", "normal", "happy", "sleeping", "sad", "eating" }
local MAX_SIDE = Format.MAX_SIDE

-- Returns a frame { w, h, blocks } from a list of row strings (see mfp_frame).
local function buildFrame(rows)
    return Frame.buildFrame(rows, COLORS)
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
    return meta, poses, rawPoses
end

-- Returns the character that stands for a pixel: '.' for transparent, or one
-- of the four gray tones.
local function pixelToChar(color)
    local c = color:getColorRGB32()
    return Frame.toneChar(c.r, c.g, c.b, c.alpha)
end

-- Reads a horizontal strip of square frames (side = image height).
local function readPng(path)
    local bb = RenderImage:renderImageFile(path)
    assert(bb, "could not open the PNG")
    local side, width = bb:getHeight(), bb:getWidth()
    local ok, poses, rawPoses = pcall(function()
        assert(side <= MAX_SIDE, "PNG too tall: export without scaling (max. " .. MAX_SIDE .. " px)")
        assert(width % side == 0, "the width must be a multiple of the height")
        local rawPoses = Frame.stripRows(width, side, function(x, y)
            return pixelToChar(bb:getPixel(x, y))
        end, PNG_ORDER)
        local poses = {}
        for pose, list in pairs(rawPoses) do
            poses[pose] = {}
            for _, rows in ipairs(list) do
                table.insert(poses[pose], buildFrame(rows))
            end
        end
        return poses, rawPoses
    end)
    bb:free()
    assert(ok, poses)
    return poses, rawPoses
end

-- Returns the width and height of a PNG from its IHDR chunk, without decoding it.
local function pngSize(path)
    local f = assert(io.open(path, "rb"), "could not open the PNG")
    local head = f:read(24)
    f:close()
    assert(head and #head == 24 and head:sub(1, 8) == "\137PNG\r\n\26\n" and head:sub(13, 16) == "IHDR",
        "not a PNG file")
    local function int32(i)
        local a, b, c, d = head:byte(i, i + 3)
        return ((a * 256 + b) * 256 + c) * 256 + d
    end
    return int32(17), int32(21)
end

-- Reads the drawing of a monster: { poses, rows, w, h }. source is
-- { png = path } or { txt = path }. Raises an English error when it fails.
local function readDrawing(source)
    local poses, rawPoses
    if source.png then
        poses, rawPoses = readPng(source.png)
    else
        local _
        _, poses, rawPoses = readTxt(source.txt)
    end
    assert(poses.normal, "missing the [normal] pose")
    local w, h = 1, 1
    for _, frames in pairs(poses) do
        for _, f in ipairs(frames) do
            w, h = math.max(w, f.w), math.max(h, f.h)
        end
    end
    -- rows feed the sprite of the shared pet status.
    return { poses = poses, rows = rawPoses, w = w, h = h }
end

-- How many drawings stay decoded at once. The widgets ask for the monster on
-- screen and for one album page, so a small cache is enough. Oldest out first.
local CACHE_MAX = 64

-- The drawing shown when a file that passed the load checks fails later.
local function placeholder()
    return { poses = { normal = { buildFrame({ "#" }) } }, rows = { normal = { { "#" } } }, w = 1, h = 1 }
end

-- Returns the drawing of a monster, decoding it on the first request. cache is
-- { by_id, order } and belongs to one Monsters.load call, so a reload starts empty.
local function drawingOf(cache, id, source)
    local drawing = cache.by_id[id]
    if drawing then return drawing end
    local ok, result = pcall(readDrawing, source)
    if not ok then
        local reason = tostring(result):gsub("^.*%.lua:%d+: ", "")
        logger.warn("MyFriendPet: could not draw monster " .. id .. ": " .. reason)
        result = placeholder()
    end
    cache.by_id[id] = result
    table.insert(cache.order, id)
    if #cache.order > CACHE_MAX then
        cache.by_id[table.remove(cache.order, 1)] = nil
    end
    return result
end

-- Fields a monster gets from its drawing. They are not stored in the monster:
-- the metatable reads them through drawingOf, so the catalog stays small.
local DRAWING_KEYS = { poses = true, rows = true, w = true, h = true }
local MonsterMeta = {
    __index = function(m, key)
        if DRAWING_KEYS[key] then
            return drawingOf(rawget(m, "_cache"), m.id, rawget(m, "_source"))[key]
        end
    end,
}

-- Returns one monster built from its files ({ txt = path, png = path }).
-- The .txt drawing wins; a PNG only supplies the drawing when the .txt has none.
-- A .txt is parsed here, so its errors are found at load, but its frames are
-- built on first use. A PNG is checked by its header and decoded on first use.
local function loadOne(id, files, cache)
    local meta, rawPoses = {}, {}
    if files.txt then meta, rawPoses = Format.parseTxt(io.lines(files.txt)) end
    local source
    if Frame.needsPng(rawPoses, files) then
        local width, side = pngSize(files.png)
        assert(side >= 1 and side <= MAX_SIDE, "PNG too tall: export without scaling (max. " .. MAX_SIDE .. " px)")
        assert(width % side == 0, "the width must be a multiple of the height")
        source = { png = files.png }
    else
        assert(rawPoses.normal, "missing the [normal] pose")
        source = { txt = files.txt }
    end
    return setmetatable({
        id = id,
        name = meta.name or (id:sub(1, 1):upper() .. id:sub(2)),
        evolves_to = meta.evolves_to,
        evolves_with = tonumber(meta.evolves_with) or 100,
        evolves_bad = meta.evolves_bad,
        evolves_days = tonumber(meta.evolves_days) or 3,
        _source = source, _cache = cache,
    }, MonsterMeta)
end

-- Reads the folders in the given order; the last one wins when an id repeats.
-- Returns { by_id, ids, errors, starters, families }. Never writes to the folders.
-- The drawing fields (poses, rows, w, h) of a monster are decoded when first read.
function Monsters.load(folders)
    local listings = {}
    for _, folder in ipairs(folders) do
        if lfs.attributes(folder, "mode") == "directory" then
            local names = {}
            for name in lfs.dir(folder) do table.insert(names, name) end
            table.insert(listings, { folder = folder, names = names })
        end
    end
    local files = Frame.pickFiles(listings)
    local cache = { by_id = {}, order = {} }
    local catalog = { by_id = {}, ids = {}, errors = {} }
    for id, f in pairs(files) do
        local ok, m = pcall(loadOne, id, f, cache)
        if ok then
            catalog.by_id[id] = m
            table.insert(catalog.ids, id)
        else
            local reason = tostring(m):gsub("^.*%.lua:%d+: ", "")
            table.insert(catalog.errors, id .. ": " .. reason)
            logger.warn("MyFriendPet: ignoring monster " .. id .. ": " .. reason)
        end
    end
    table.sort(catalog.ids)
    catalog.starters = Monsters.starters(catalog)
    catalog.families = Monsters.families(catalog)
    for _, message in ipairs(Game.brokenLinks(catalog)) do
        logger.warn("MyFriendPet: " .. message)
    end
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
