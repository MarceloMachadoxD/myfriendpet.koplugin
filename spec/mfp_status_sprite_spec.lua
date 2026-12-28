-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Tests for mfp_status: the Sprite and its pose icon come from the monster rows.
local Game = require("mfp_game")
local Frame = require("mfp_frame")
local Format = require("mfp_format")
local Status = require("mfp_status")
local Painter = require("helpers.frame_painter")
local G = require("helpers.generator")

local NOW = 1700000000
local CHARS = { "#", "=", "-", "o", ".", " " }
local POSES = { "normal", "happy", "sad", "sleeping" }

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

local function randomFrame(rng)
    local rows = {}
    for y = 1, rng(1, 8) do
        local row = {}
        for x = 1, rng(1, 12) do row[x] = CHARS[rng(#CHARS)] end
        rows[y] = table.concat(row)
    end
    return rows
end

-- Returns rows = { pose = { frame, ... } } with a random subset of poses.
local function randomRows(rng)
    local rows = {}
    for _, pose in ipairs(POSES) do
        local present = (pose == "normal") and rng(4) > 1 or rng(2) == 1
        if present then
            rows[pose] = {}
            for i = 1, rng(1, 3) do rows[pose][i] = randomFrame(rng) end
        end
    end
    return rows
end

-- Returns a state that Game.mood maps to the given pose, or a random one.
local function stateFor(rng, pose)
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

local function build(rows, pose, rng)
    local saved = stateFor(rng, pose)
    return Status.build{
        saved = saved, now = NOW, care_mode = false,
        catalog = { by_id = { gotinha = { name = "Gotinha", rows = rows } }, starters = {} },
    }
end

describe("mfp_status.build, sprite and icon", function()
    -- Feature: pet-status-share, Property 7
    -- Validates: Requirements 7.1, 7.2, 7.6, 7.7, 7.14, 7.15, 7.16, 7.17
    it("builds the sprite from the pose frame, falls back to normal, adds the icon", function()
        G.property("Feature: pet-status-share, Property 7", 150, function(rng)
            local rows = randomRows(rng)
            local want = POSES[rng(#POSES)]
            local status = build(rows, want, rng)
            assert.is_table(status)
            local pose = status.pose
            local frames = rows[pose]
            local source = frames and frames[1] or (rows.normal and rows.normal[1])
            if not source then
                assert.is_nil(status.sprite)
                return
            end
            local expected = Frame.buildFrame(source, Status.GRAY)
            local sprite = status.sprite
            assert.is_table(sprite)
            assert.are.equal(expected.w, sprite.w)
            assert.are.equal(expected.h, sprite.h)
            assert.are.same(expected.blocks, sprite.blocks)
            assert.are.same(normalized(source), Painter.paint(sprite, INVERSE))

            local icon_rows = (not frames) and pose ~= "normal" and Frame.ICONS[pose] or nil
            if icon_rows then
                assert.are.same(Frame.buildFrame(icon_rows, Status.GRAY), sprite.icon)
                assert.are.same(normalized(icon_rows), Painter.paint(sprite.icon, INVERSE))
            else
                assert.is_nil(sprite.icon)
            end
        end)
    end)

    it("gives the matching icon to a normal-only monster that is sad or asleep", function()
        local rows = { normal = { { "#=", "-o" } } }
        for _, pose in ipairs({ "sad", "sleeping" }) do
            local status = build(rows, pose, G.generator(1))
            assert.are.equal(pose, status.pose)
            assert.are.same(Frame.buildFrame(Frame.ICONS[pose], Status.GRAY), status.sprite.icon)
        end
    end)

    it("has no icon for a monster that draws every pose", function()
        local rows = {}
        for _, pose in ipairs(POSES) do rows[pose] = { { "#=" } } end
        for _, pose in ipairs(POSES) do
            local status = build(rows, pose, G.generator(1))
            assert.is_table(status.sprite)
            assert.is_nil(status.sprite.icon)
        end
    end)

    it("keeps the sprite when the icon fails to build", function()
        local saved = Frame.ICONS.sad
        Frame.ICONS.sad = { "#?#" }
        local ok, status = pcall(build, { normal = { { "#=" } } }, "sad", G.generator(1))
        Frame.ICONS.sad = saved
        assert.is_true(ok)
        assert.are.equal("sad", status.pose)
        assert.is_table(status.sprite)
        assert.is_nil(status.sprite.icon)
    end)
end)

describe("mfp_status.build, sprite format and size", function()
    local MAX = Format.MAX_SIDE
    local DRAW = { "#", "=", "-", "o", ".", " " }
    local GRAYS = {}
    for _, g in pairs(Status.GRAY) do GRAYS[g] = true end

    -- Returns a frame up to MAX x MAX; sizes hit the limit often.
    local function sizedFrame(rng)
        local function side()
            if rng(4) == 1 then return MAX end
            return rng(1, MAX)
        end
        local rows = {}
        for y = 1, side() do
            local row = {}
            for x = 1, side() do row[x] = DRAW[rng(#DRAW)] end
            rows[y] = table.concat(row)
        end
        return rows
    end

    local function spriteOf(rows)
        local status = Status.build{
            saved = stateFor(nil, "normal"), now = NOW, care_mode = false,
            catalog = { by_id = { gotinha = { name = "Gotinha", rows = rows } }, starters = {} },
        }
        assert.is_table(status)
        return status.sprite
    end

    -- Feature: pet-status-share, Property 8
    -- Validates: Requirements 7.3, 7.4, 7.5, 7.6, 7.7, 7.8, 7.9, 7.10, 7.13
    it("keeps size within MAX_SIDE and every Block inside the sprite with a known gray", function()
        G.property("Feature: pet-status-share, Property 8", 120, function(rng)
            local sprite = spriteOf({ normal = { sizedFrame(rng) } })
            assert.is_table(sprite)
            assert.is_true(sprite.w >= 0 and sprite.w <= MAX)
            assert.is_true(sprite.h >= 1 and sprite.h <= MAX)
            for _, b in ipairs(sprite.blocks) do
                assert.are.equal("number", type(b.x))
                assert.are.equal(b.x, math.floor(b.x))
                assert.are.equal(b.y, math.floor(b.y))
                assert.are.equal(b.w, math.floor(b.w))
                assert.is_true(b.x >= 0 and b.y >= 0 and b.w >= 1)
                assert.is_true(b.x + b.w <= sprite.w)
                assert.is_true(b.y < sprite.h)
                assert.are.equal(b.color, math.floor(b.color))
                assert.is_true(b.color >= 0 and b.color <= 255)
                assert.is_true(GRAYS[b.color])
            end
        end)
    end)

    it("maps drawing characters to the documented grays", function()
        assert.are.same({ ["#"] = 0, ["="] = 102, ["-"] = 204, o = 255 }, Status.GRAY)
    end)

    it("has no sprite without frames or without rows", function()
        assert.is_nil(spriteOf({}))
        assert.is_nil(spriteOf({ normal = {} }))
        assert.is_nil(spriteOf(nil))
    end)

    it("has no sprite when the frame has an invalid character", function()
        assert.is_nil(spriteOf({ normal = { { "#?#" } } }))
    end)

    it("has no sprite when a row is 65 wide", function()
        assert.is_nil(spriteOf({ normal = { { string.rep("#", MAX + 1) } } }))
    end)

    it("accepts a 64 by 64 frame", function()
        local rows = {}
        for y = 1, MAX do rows[y] = string.rep("#", MAX) end
        local sprite = spriteOf({ normal = { rows } })
        assert.are.equal(MAX, sprite.w)
        assert.are.equal(MAX, sprite.h)
        assert.are.equal(MAX, #sprite.blocks)
        assert.are.equal(MAX, sprite.blocks[1].w)
    end)
end)
