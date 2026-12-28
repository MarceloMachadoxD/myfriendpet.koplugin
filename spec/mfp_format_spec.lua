-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Tests for the monster .txt parser, including the bundled monsters.
local Format = require("mfp_format")

-- Lists the bundled monster files (not templates) through the OS shell.
local function bundledFiles()
    local windows = package.config:sub(1, 1) == "\\"
    local cmd = windows and 'dir /b "monsters\\*.txt" 2>nul' or 'ls monsters/*.txt 2>/dev/null'
    local files = {}
    local pipe = assert(io.popen(cmd))
    for line in pipe:lines() do
        local name = line:gsub("\r$", ""):match("([^/\\]+)$")
        if name and name:match("%.txt$") and name:sub(1, 1) ~= "_" then
            files[#files + 1] = name
        end
    end
    pipe:close()
    table.sort(files)
    return files
end

local G = require("spec.helpers.generator")
local Printer = require("spec.helpers.txt_printer")

-- Returns a random string of length 1..max drawn from `alphabet` (a string of single chars).
local function randomText(rng, alphabet, max)
    local t = {}
    for i = 1, rng(1, max) do
        local k = rng(#alphabet)
        t[i] = alphabet:sub(k, k)
    end
    return table.concat(t)
end

-- Returns a random definition: some metadata keys and some frames per pose.
local function randomDefinition(rng)
    local def = { meta = {}, poses = {} }
    for _, key in ipairs(Printer.META_KEYS) do
        if rng(2) == 1 then
            -- No edge spaces: the parser trims them.
            local edge = "abcXYZ019_"
            local mid = randomText(rng, "abcXYZ019_ :-", 8)
            local k1, k2 = rng(#edge), rng(#edge)
            def.meta[key] = edge:sub(k1, k1) .. mid .. edge:sub(k2, k2)
        end
    end
    for _, pose in ipairs(Printer.POSE_ORDER) do
        local frames = {}
        for f = 1, rng(0, 3) do
            local rows = {}
            for r = 1, rng(1, 8) do
                -- Rows end in a non-space glyph: the parser strips trailing spaces.
                rows[r] = randomText(rng, ".#=-o ", 12) .. randomText(rng, ".#=-o", 1)
            end
            frames[f] = rows
        end
        if #frames > 0 then def.poses[pose] = frames end
    end
    return def
end

describe("monster file round trip", function()
    -- Feature: i18n-english-codebase, Property 7: English monster file round trip
    -- **Validates: Requirements 7.1, 7.2**
    it("parseTxt(print(def)) returns def", function()
        G.property("monster file round trip", 100, function(rng)
            local def = randomDefinition(rng)
            local meta, poses = Format.parseTxt(Printer.lines(Printer.print(def)))
            assert.are.same(def.meta, meta)
            assert.are.same(def.poses, poses)
        end)
    end)
end)

describe("bundled monsters", function()
    local files = bundledFiles()

    it("finds the bundled monster files", function()
        assert.is_true(#files > 0)
    end)

    for _, name in ipairs(files) do
        it("parses " .. name, function()
            local ok, meta, poses = pcall(function()
                return Format.parseTxt(io.lines("monsters/" .. name))
            end)
            assert.is_true(ok, tostring(meta))
            assert.is_table(meta)
            -- A metadata-only .txt takes its drawing from a PNG with the same name.
            local png = io.open("monsters/" .. name:gsub("%.txt$", ".png"), "rb")
            if png then
                png:close()
            else
                assert.is_not_nil(poses.normal, name .. " has no [normal] pose")
            end
        end)
    end
end)

describe("monster parser errors", function()
    -- Returns the error message raised by parseTxt for the given lines.
    local function parseError(list)
        local i = 0
        local ok, err = pcall(Format.parseTxt, function()
            i = i + 1
            return list[i]
        end)
        assert.is_false(ok)
        return tostring(err)
    end

    it("rejects a frame taller than the maximum", function()
        local list = { "[normal]" }
        for r = 1, Format.MAX_SIDE + 1 do list[#list + 1] = "##" end
        assert.matches("frame taller than 64 rows", parseError(list), 1, true)
    end)

    it("rejects a row longer than the maximum", function()
        local list = { "[normal]", string.rep("#", Format.MAX_SIDE + 1) }
        assert.matches("row longer than 64 characters", parseError(list), 1, true)
    end)

    it("accepts a frame of exactly the maximum size", function()
        local list = { "[normal]" }
        for r = 1, Format.MAX_SIDE do list[#list + 1] = string.rep("#", Format.MAX_SIDE) end
        local i = 0
        local _, poses = Format.parseTxt(function() i = i + 1; return list[i] end)
        assert.are.equal(Format.MAX_SIDE, #poses.normal[1])
    end)

    it("rejects an unknown pose", function()
        assert.matches("unknown pose: [flying]", parseError({ "[flying]", "##" }), 1, true)
    end)

    it("rejects an unknown key", function()
        assert.matches("unknown key: color", parseError({ "color: red" }), 1, true)
    end)

    it("rejects an invalid character", function()
        assert.matches("invalid character: 'x'", parseError({ "[normal]", "#x#" }), 1, true)
    end)

    it("rejects a line outside a pose that is not a key", function()
        assert.matches("line outside a [pose]", parseError({ "just text" }), 1, true)
    end)
end)
