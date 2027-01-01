-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriendPet

-- Frame.stripRows: shape, order and agreement with the old readPng loop.
local Frame = require("mfp_frame")
local G = require("helpers.generator")

local ORDER = { "normal", "normal", "happy", "sleeping", "sad", "eating" }
local CHARS = { "#", "=", "-", "o", "." }
local COLORS = { ["#"] = "black", ["="] = "gray", ["-"] = "light", ["o"] = "white" }

-- Returns width, side and a charAt function over a random grid. About a third
-- of the frames are left fully transparent so empty frames are common.
local function randomStrip(rng)
    local side = rng(1, 8)
    local count = rng(1, 9)
    local grid = {}
    for i = 1, count do
        local blank = rng(3) == 1
        for y = 0, side - 1 do
            for x = 0, side - 1 do
                local c = "."
                if not blank then c = CHARS[rng(#CHARS)] end
                grid[(i - 1) * side + x .. "," .. y] = c
            end
        end
    end
    return count * side, side, function(x, y) return grid[x .. "," .. y] end
end

local function isEmpty(rows)
    for _, row in ipairs(rows) do
        if row:find("[^.]") then return false end
    end
    return true
end

-- Copy of the old readPng loop: pixel char grid, skip empty frame, buildFrame.
local function referenceFrames(width, side, charAt)
    local poses = {}
    for i = 1, math.min(width / side, #ORDER) do
        local rows = {}
        local empty = true
        for y = 0, side - 1 do
            local line = ""
            for x = 0, side - 1 do
                local c = charAt((i - 1) * side + x, y)
                if c ~= "." then empty = false end
                line = line .. c
            end
            rows[#rows + 1] = line
        end
        if not empty then
            local pose = ORDER[i]
            poses[pose] = poses[pose] or {}
            table.insert(poses[pose], Frame.buildFrame(rows, COLORS))
        end
    end
    return poses
end

describe("Frame.stripRows", function()
    -- Feature: png-monster-sprite, Property 2
    -- Validates: Requirements 2.3, 2.4, 3.5
    it("returns .txt-shaped rows in PNG order and skips empty frames", function()
        local inOrder = {}
        for _, p in ipairs(ORDER) do inOrder[p] = true end
        G.property("strip rows shape", 100, function(rng)
            local width, side, charAt = randomStrip(rng)
            local poses = Frame.stripRows(width, side, charAt, ORDER)
            local expected = {}
            for i = 1, math.min(width / side, #ORDER) do
                local rows = {}
                for y = 0, side - 1 do
                    local chars = {}
                    for x = 0, side - 1 do chars[#chars + 1] = charAt((i - 1) * side + x, y) end
                    rows[#rows + 1] = table.concat(chars)
                end
                if not isEmpty(rows) then
                    expected[ORDER[i]] = expected[ORDER[i]] or {}
                    table.insert(expected[ORDER[i]], rows)
                end
            end
            for pose, frames in pairs(poses) do
                assert.is_true(inOrder[pose])
                assert.is_true(#frames > 0)
                for _, rows in ipairs(frames) do
                    assert.are.equal(side, #rows)
                    assert.is_false(isEmpty(rows))
                    for _, row in ipairs(rows) do
                        assert.are.equal(side, #row)
                        assert.is_nil(row:find("[^#=%-o.]"))
                    end
                end
            end
            assert.are.same(expected, poses)
        end)
    end)

    -- Feature: png-monster-sprite, Property 3
    -- Validates: Requirements 3.3
    it("builds the same frames as the old readPng loop", function()
        G.property("frames and rows agree", 100, function(rng)
            local width, side, charAt = randomStrip(rng)
            local built = {}
            for pose, list in pairs(Frame.stripRows(width, side, charAt, ORDER)) do
                built[pose] = {}
                for _, rows in ipairs(list) do
                    table.insert(built[pose], Frame.buildFrame(rows, COLORS))
                end
            end
            assert.are.same(referenceFrames(width, side, charAt), built)
        end)
    end)

    local function stripOf(frames, side)
        -- frames: list of single characters, each filling a whole frame
        return #frames * side, side, function(x)
            return frames[math.floor(x / side) + 1]
        end
    end

    it("skips an empty frame", function()
        local w, s, f = stripOf({ "#", ".", "=" }, 2)
        local poses = Frame.stripRows(w, s, f, ORDER)
        assert.are.equal(1, #poses.normal)
        assert.are.same({ "==", "==" }, poses.happy[1])
        assert.are.same({ "##", "##" }, poses.normal[1])
    end)

    it("ignores frames past the sixth", function()
        local w, s, f = stripOf({ "#", "#", "#", "#", "#", "#", "=", "=" }, 2)
        local poses = Frame.stripRows(w, s, f, ORDER)
        local n = 0
        for _, list in pairs(poses) do n = n + #list end
        assert.are.equal(6, n)
        assert.are.equal(2, #poses.normal)
    end)

    it("gives only normal for a one-frame strip", function()
        local w, s, f = stripOf({ "#" }, 3)
        local poses = Frame.stripRows(w, s, f, ORDER)
        assert.are.same({ "normal" }, (function()
            local keys = {}
            for k in pairs(poses) do keys[#keys + 1] = k end
            return keys
        end)())
        assert.are.equal(1, #poses.normal)
    end)

    it("gives an empty table when every frame is empty", function()
        local w, s, f = stripOf({ ".", ".", "." }, 2)
        assert.are.same({}, Frame.stripRows(w, s, f, ORDER))
    end)
end)
