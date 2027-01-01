-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriendPet
-- Tests for mfp_status: a monster drawn by a PNG strip gets a sprite.
local Game = require("mfp_game")
local Frame = require("mfp_frame")
local Status = require("mfp_status")
local Catalog = require("helpers.catalog")
local G = require("helpers.generator")
local Painter = require("helpers.frame_painter")

local NOW = 1700000000
local CHARS = { "#", "=", "-", "o", "." }
local PNG_ORDER = { "normal", "normal", "happy", "sleeping", "sad", "eating" }
local POSES = { "normal", "happy", "sad", "sleeping" }

local function readFile(path)
    local f = assert(io.open(path, "r"))
    local text = f:read("*a")
    f:close()
    return text
end

-- Inverse of Status.GRAY: block color back to the drawing character.
local INVERSE = {}
for ch, gray in pairs(Status.GRAY) do INVERSE[gray] = ch end
-- Rows as the painter returns them: transparent is ".", padded on the right to w.
local function normalized(rows)
    local w = 0
    for _, r in ipairs(rows) do w = math.max(w, #r) end
    local out = {}
    for i, r in ipairs(rows) do
        out[i] = r:gsub(" ", "."):gsub("%s", "") .. string.rep(".", w - #r)
    end
    return out
end
-- Inverse of Status.GRAY: block color back to the drawing character.
local INVERSE = {}
for ch, gray in pairs(Status.GRAY) do INVERSE[gray] = ch end
-- Rows as the painter returns them: transparent is ".", padded on the right to w.
local function normalized(rows)
    local w = 0
    for _, r in ipairs(rows) do w = math.max(w, #r) end
    local out = {}
    for i, r in ipairs(rows) do
        out[i] = r:gsub(" ", "."):gsub("%s", "") .. string.rep(".", w - #r)
    end
    return out
end
-- Returns a fake strip: width, side and a charAt(x, y) over a random grid.
-- Frame 1 always has an opaque pixel, so the strip is never empty.
local function fakeStrip(rng)
    local side = rng(1, 8)
    local count = rng(1, 6)
    local width = side * count
    local grid = {}
    for y = 0, side - 1 do
        grid[y] = {}
        for x = 0, width - 1 do grid[y][x] = CHARS[rng(#CHARS)] end
    end
    grid[0][0] = "#"
    return width, side, function(x, y) return grid[y][x] end
end

-- Returns a state that Game.mood maps to the given pose.
local function stateFor(pose)
    local s = Game.new("gotinha", NOW)
    s.fullness, s.happiness, s.energy, s.hygiene = 100, 100, 100, 100
    if pose == "sleeping" then
        s.sleeping = true
    elseif pose == "sad" then
        s.hygiene = 0
    elseif pose == "normal" then
        s.happiness = 50
    end
    return s
end

local function buildStatus(rows, pose)
    local catalog = Catalog.build({ { id = "gotinha", name = "Gotinha", rows = rows } })
    return Status.build{
        saved = stateFor(pose), now = NOW, care_mode = false, catalog = catalog,
    }
end

describe("mfp_monsters, PNG rows (text scan)", function()
    local text = readFile("mfp_monsters.lua")

    -- Feature: png-monster-sprite, Property 1
    -- Validates: Requirements 1.1, 1.3, 2.1, 2.3
    it("does not guard m.rows behind the PNG case", function()
        assert.is_nil(text:find("if not fromPng then m.rows", 1, true))
    end)

    it("sets m.rows from the result of readPng", function()
        assert.is_truthy(text:find("poses, rawPoses = readPng(", 1, true))
        assert.is_truthy(text:find("m.rows = rawPoses", 1, true))
        assert.is_truthy(text:find("Frame.stripRows", 1, true))
    end)
end)

describe("mfp_status.build, PNG-only monster", function()
    -- Feature: png-monster-sprite, Property 1
    -- Validates: Requirements 2.1, 2.2, 2.5
    it("builds the sprite from rows made by Frame.stripRows", function()
        assert.is_function(Frame.stripRows)
        G.property("Feature: png-monster-sprite, Property 1", 100, function(rng)
            local width, side, charAt = fakeStrip(rng)
            local rows = Frame.stripRows(width, side, charAt, PNG_ORDER)
            local want = POSES[rng(#POSES)]
            local status = buildStatus(rows, want)
            assert.is_table(status)
            local frames = rows[status.pose]
            local source = frames and frames[1] or (rows.normal and rows.normal[1])
            assert.is_table(source)
            assert.is_table(status.sprite)
            local expected = Frame.buildFrame(source, Status.GRAY)
            assert.are.equal(expected.w, status.sprite.w)
            assert.are.equal(expected.h, status.sprite.h)
            assert.are.same(expected.blocks, status.sprite.blocks)
        end)
    end)
end)

-- Feature: png-monster-sprite, Property 4
-- Preservation: .txt monsters and the Status shape stay the same. These
-- examples do not use Frame.stripRows.
describe("mfp_status.build, preservation", function()
    local TXT_ROWS = { normal = { { "#=-", "o.#", "-=o" } } }

    -- Validates: Requirements 3.1
    it("still gives a sprite to a monster with rows", function()
        local status = buildStatus(TXT_ROWS, "normal")
        assert.is_table(status)
        assert.is_table(status.sprite)
        local expected = Frame.buildFrame(TXT_ROWS.normal[1], Status.GRAY)
        assert.are.equal(expected.w, status.sprite.w)
        assert.are.equal(expected.h, status.sprite.h)
        assert.are.same(expected.blocks, status.sprite.blocks)
    end)

    -- Validates: Requirements 3.6
    it("keeps Status.VERSION at 1", function()
        assert.are.equal(1, Status.VERSION)
        local status = buildStatus(TXT_ROWS, "normal")
        assert.are.equal(1, status.version)
    end)

    -- Validates: Requirements 3.6
    it("gives no sprite and no error to a monster without rows", function()
        local status
        assert.has_no.errors(function() status = buildStatus(nil, "normal") end)
        assert.is_table(status)
        assert.is_nil(status.sprite)
        assert.are.equal("gotinha", status.monster)
    end)

    -- Validates: Requirements 3.2
    it("keeps the .txt drawing winning over a PNG", function()
        local files = { png = "monsters/x.png", txt = "monsters/x.txt" }
        assert.is_false(Frame.needsPng({ normal = { {} } }, files))
        assert.is_true(Frame.needsPng({}, files))
        assert.is_true(Frame.needsPng(nil, files))
        assert.is_false(Frame.needsPng({}, { txt = "monsters/x.txt" }))
    end)
end)

-- Returns width, side, charAt for a strip made of the given frames (row lists).
local function stripOf(frames)
    local side = #frames[1]
    return side * #frames, side, function(x, y)
        local f = frames[math.floor(x / side) + 1]
        return f[y + 1]:sub(x % side + 1, x % side + 1)
    end
end
local function stripRowsOf(frames)
    local width, side, charAt = stripOf(frames)
    return Frame.stripRows(width, side, charAt, PNG_ORDER)
end
local function frameOf(ch, side)
    local rows = {}
    for y = 1, side do
        rows[y] = (y == 1) and string.rep("#", side) or (ch .. string.rep(".", side - 1))
    end
    return rows
end
-- Like buildStatus, but a "normal" pose gets needs that Game.mood reads as normal.
local function pngStatus(rows, pose)
    local s = stateFor(pose)
    if pose == "normal" then s.fullness, s.happiness, s.energy, s.hygiene = 60, 60, 60, 60 end
    local catalog = Catalog.build({ { id = "gotinha", name = "Gotinha", rows = rows } })
    return Status.build{ saved = s, now = NOW, care_mode = false, catalog = catalog }
end
describe("mfp_status.build, PNG strips", function()
    -- Feature: png-monster-sprite, Property 1
    -- Validates: Requirements 2.1, 2.2, 2.5, 2.6
    it("gives a one-frame strip a sprite, with the sad and sleeping icons", function()
        local frame = { "#=-o", "o-=#", "#=-o", "o-=#" }
        local rows = stripRowsOf({ frame })
        assert.are.same({ normal = { frame } }, rows)
        local normal = pngStatus(rows, "normal")
        assert.are.equal("normal", normal.pose)
        assert.are.same(normalized(frame), Painter.paint(normal.sprite, INVERSE))
        assert.is_nil(normal.sprite.icon)
        for _, pose in ipairs({ "sad", "sleeping" }) do
            local status = pngStatus(rows, pose)
            assert.are.equal(pose, status.pose)
            assert.are.same(normalized(frame), Painter.paint(status.sprite, INVERSE))
            assert.are.same(Frame.buildFrame(Frame.ICONS[pose], Status.GRAY), status.sprite.icon)
            assert.are.same(normalized(Frame.ICONS[pose]),
                Painter.paint(status.sprite.icon, INVERSE))
        end
    end)
    it("paints a six-frame strip back for every pose, with no icon", function()
        local drawn = {}
        for i, ch in ipairs({ "=", "-", "o", "=", "-", "o" }) do
            drawn[i] = frameOf(ch, 4)
            drawn[i][4] = string.rep(ch, math.min(i, 4)) .. string.rep(".", 4 - math.min(i, 4))
        end
        local rows = stripRowsOf(drawn)
        assert.are.equal(2, #rows.normal)
        local first = { normal = drawn[1], happy = drawn[3], sleeping = drawn[4], sad = drawn[5] }
        for _, pose in ipairs(POSES) do
            local status = pngStatus(rows, pose)
            assert.are.equal(pose, status.pose)
            assert.are.same(normalized(first[pose]), Painter.paint(status.sprite, INVERSE))
            assert.is_nil(status.sprite.icon)
        end
    end)
end)
