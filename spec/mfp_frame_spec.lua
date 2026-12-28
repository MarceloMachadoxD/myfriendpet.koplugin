-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Tests for mfp_frame: frame building, tone mapping and monster file choice.
local Frame = require("mfp_frame")
local Format = require("mfp_format")
local G = require("helpers.generator")
local Painter = require("helpers.frame_painter")

local MAX = Format.MAX_SIDE
-- Opaque colors are plain strings here; the painter maps them back.
local COLORS = { ["#"] = "black", ["="] = "gray", ["-"] = "light", ["o"] = "white" }
local CHARS = { black = "#", gray = "=", light = "-", white = "o" }
local ALPHABET = { "#", "=", "-", "o", ".", " " }

local function randomRows(rng)
    local rows = {}
    for y = 1, rng(1, 12) do
        local t = {}
        for x = 1, rng(0, 20) do t[x] = ALPHABET[rng(#ALPHABET)] end
        rows[y] = table.concat(t)
    end
    return rows
end

local function errorOf(fn, ...)
    local ok, err = pcall(fn, ...)
    assert.is_false(ok)
    return tostring(err)
end

describe("Frame.buildFrame", function()
    it("makes one block per run with 0-based coordinates", function()
        local f = Frame.buildFrame({ "..##=", "o" }, COLORS)
        assert.equals(5, f.w)
        assert.equals(2, f.h)
        assert.same({
            { x = 2, y = 0, w = 2, color = "black" },
            { x = 4, y = 0, w = 1, color = "gray" },
            { x = 0, y = 1, w = 1, color = "white" },
        }, f.blocks)
    end)

    it("raises English errors for oversize frames and unknown characters", function()
        local tall = {}
        for i = 1, MAX + 1 do tall[i] = "#" end
        assert.matches("frame taller than 64 rows", errorOf(Frame.buildFrame, tall, COLORS))
        assert.matches("row longer than 64 characters",
            errorOf(Frame.buildFrame, { string.rep("#", MAX + 1) }, COLORS))
        assert.matches("invalid character: 'x'", errorOf(Frame.buildFrame, { "#x" }, COLORS))
    end)

    it("accepts the largest allowed frame", function()
        local rows = {}
        for i = 1, MAX do rows[i] = string.rep("#", MAX) end
        local f = Frame.buildFrame(rows, COLORS)
        assert.equals(MAX, f.w)
        assert.equals(MAX, f.h)
    end)

    -- Feature: test-coverage, Property 16: Frame round trip
    -- **Validates: Requirements 7.1, 7.2, 7.6**
    it("paints back to the original rows and gives one block per run", function()
        G.property("frame round trip", 100, function(rng)
            local rows = randomRows(rng)
            local f = Frame.buildFrame(rows, COLORS)
            local painted = Painter.paint(f, CHARS)
            local runs = 0
            for y, row in ipairs(rows) do
                local expected = row:gsub(" ", ".")
                expected = expected .. string.rep(".", f.w - #expected)
                assert.equals(expected, painted[y])
                for _, c in ipairs({ "#", "=", "-", "o" }) do
                    for _ in row:gmatch(c .. "+") do runs = runs + 1 end
                end
            end
            assert.equals(runs, #f.blocks)
            for _, b in ipairs(f.blocks) do
                assert.is_true(b.x >= 0 and b.y >= 0 and b.w >= 1)
            end
        end)
    end)

    -- Feature: test-coverage, Property 17: Invalid frames raise English errors
    -- **Validates: Requirements 7.3**
    it("raises an English error for any invalid frame", function()
        G.property("invalid frames", 100, function(rng)
            local kind = rng(3)
            local rows = randomRows(rng)
            local pattern
            if kind == 1 then
                rows = {}
                for i = 1, MAX + rng(1, 5) do rows[i] = "#" end
                pattern = "frame taller than 64 rows"
            elseif kind == 2 then
                rows[rng(#rows)] = string.rep("#", MAX + rng(1, 5))
                pattern = "row longer than 64 characters"
            else
                local i = rng(10)
                local bad = ("xyzXYZ!?@%"):sub(i, i)
                local y = rng(#rows)
                rows[y] = rows[y] .. bad
                pattern = "invalid character: '"
            end
            assert.matches(pattern, errorOf(Frame.buildFrame, rows, COLORS), 1, true)
        end)
    end)
end)

describe("Frame.toneChar", function()
    it("maps the tone boundaries", function()
        assert.equals("#", Frame.toneChar(63, 63, 63, 255))
        assert.equals("=", Frame.toneChar(64, 64, 64, 255))
        assert.equals("=", Frame.toneChar(159, 159, 159, 255))
        assert.equals("-", Frame.toneChar(160, 160, 160, 255))
        assert.equals("-", Frame.toneChar(231, 231, 231, 255))
        assert.equals("o", Frame.toneChar(232, 232, 232, 255))
        assert.equals("#", Frame.toneChar(0, 0, 0, 255))
        assert.equals("o", Frame.toneChar(255, 255, 255, 255))
    end)

    it("is transparent below alpha 128", function()
        assert.equals(".", Frame.toneChar(0, 0, 0, 127))
        assert.equals("#", Frame.toneChar(0, 0, 0, 128))
    end)

    -- Feature: test-coverage, Property 18: Tone mapping is monotonic
    -- **Validates: Requirements 7.4**
    it("is transparent for low alpha and follows the tone otherwise", function()
        local rank = { ["#"] = 1, ["="] = 2, ["-"] = 3, o = 4 }
        G.property("tone mapping", 100, function(rng)
            local r, g, b = rng(0, 255), rng(0, 255), rng(0, 255)
            assert.equals(".", Frame.toneChar(r, g, b, rng(0, 127)))
            local tone = 299 * r + 587 * g + 114 * b
            local expected = tone < 64000 and "#" or tone < 160000 and "=" or tone < 232000 and "-" or "o"
            local got = Frame.toneChar(r, g, b, rng(128, 255))
            assert.equals(expected, got)
            -- Brightening one channel never darkens the result.
            local brighter = Frame.toneChar(math.min(255, r + rng(0, 255)), g, b, 255)
            assert.is_true(rank[brighter] >= rank[Frame.toneChar(r, g, b, 255)])
        end)
    end)
end)

describe("Frame.needsPng", function()
    it("is true only without poses and with a png", function()
        assert.is_true(Frame.needsPng({}, { png = "a.png" }))
        assert.is_true(Frame.needsPng({}, { txt = "a.txt", png = "a.png" }))
        assert.is_false(Frame.needsPng({ normal = {} }, { txt = "a.txt", png = "a.png" }))
        assert.is_false(Frame.needsPng({}, { txt = "a.txt" }))
    end)
end)

describe("Frame.pickFiles", function()
    it("skips templates and hidden files and ignores extension case", function()
        local files = Frame.pickFiles({
            { folder = "f", names = { "_template.txt", ".hidden.txt", "unicorn.TXT", "unicorn.png", "x.jpg" } },
        })
        assert.same({ unicorn = { txt = "f/unicorn.TXT", png = "f/unicorn.png" } }, files)
    end)

    it("lets a later folder replace the whole entry", function()
        local files = Frame.pickFiles({
            { folder = "a", names = { "cat.txt", "cat.png" } },
            { folder = "b", names = { "cat.png" } },
        })
        assert.same({ cat = { png = "b/cat.png" } }, files)
    end)

    -- Feature: test-coverage, Property 19: File choice follows the folder order
    -- **Validates: Requirements 7.5**
    it("matches a reference model and needsPng follows poses", function()
        local pool = { "a.txt", "a.png", "A.PNG", "b.Txt", "b.png", "_t.txt", ".h.png",
                       "c.jpg", "d.txt", "noext" }
        G.property("file choice", 100, function(rng)
            local listings = {}
            for i = 1, rng(0, 4) do
                local names = {}
                for j = 1, rng(0, 6) do names[j] = pool[rng(#pool)] end
                listings[i] = { folder = "dir" .. i, names = names }
            end
            -- Reference: scan folders in reverse, the first one holding an id wins.
            local expected = {}
            for i = #listings, 1, -1 do
                local here = {}
                for _, name in ipairs(listings[i].names) do
                    local first = name:sub(1, 1)
                    local id, ext = name:match("^(.-)%.(%a+)$")
                    if id and id ~= "" and first ~= "_" and first ~= "." then
                        ext = ext:lower()
                        if ext == "txt" or ext == "png" then
                            here[id] = here[id] or {}
                            here[id][ext] = listings[i].folder .. "/" .. name
                        end
                    end
                end
                for id, f in pairs(here) do
                    if not expected[id] then expected[id] = f end
                end
            end
            assert.same(expected, Frame.pickFiles(listings))
            local poses = rng(2) == 1 and {} or { normal = {} }
            local files = { png = rng(2) == 1 and "x.png" or nil }
            assert.equals(next(poses) == nil and files.png ~= nil, Frame.needsPng(poses, files))
        end)
    end)
end)

describe("Frame.poseIcon", function()
    it("gives an icon only for a pose without frames", function()
        assert.equals(Frame.ICONS.sleeping, Frame.poseIcon({ normal = { {} } }, "sleeping"))
        assert.equals(Frame.ICONS.sad, Frame.poseIcon({}, "sad"))
        assert.is_nil(Frame.poseIcon({ sad = { {} } }, "sad"))
        assert.equals(Frame.ICONS.happy, Frame.poseIcon({ sad = {} }, "happy"))
    end)

    it("never gives an icon for normal", function()
        assert.is_nil(Frame.poseIcon({}, "normal"))
    end)

    it("has a drawable icon, at most 8x8, for every pose", function()
        for _, pose in ipairs({ "happy", "sad", "sleeping", "eating" }) do
            local frame = Frame.buildFrame(Frame.ICONS[pose], COLORS)
            assert.is_true(#frame.blocks > 0, pose)
            assert.is_true(frame.w <= 8 and frame.h <= 8, pose)
        end
    end)
end)