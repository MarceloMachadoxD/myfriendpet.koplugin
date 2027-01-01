-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriendPet
-- Ties scripts/convert_monster.py to the Lua side. Needs no Python: it reads the
-- Python source as text and parses the Golden_File with the plugin's own parser.
local Format = require("mfp_format")
local Frame = require("mfp_frame")

local FIXTURE = "spec/fixtures/converted_sample.txt"
local CONVERTER = "scripts/convert_monster.py"

local function readAll(path)
    local f = assert(io.open(path, "rb"), "cannot open " .. path)
    local text = f:read("*a")
    f:close()
    return text
end

-- Collapses line breaks so a phrase can wrap in the README.
local function flat(text)
    return (text:gsub("%s+", " "))
end

describe("converted sample (Golden_File)", function()
    local poses

    setup(function()
        local _
        _, poses = Format.parseTxt(io.lines(FIXTURE))
    end)

    it("has a normal pose", function()
        assert.is_table(poses.normal)
        assert.is_true(#poses.normal >= 1)
    end)

    it("uses only the four tone characters and stays within 64 by 64", function()
        local count = 0
        for _, frames in pairs(poses) do
            for _, frame in ipairs(frames) do
                assert.is_true(#frame >= 1 and #frame <= 64)
                for _, row in ipairs(frame) do
                    assert.is_true(#row >= 1 and #row <= 64)
                    assert.is_nil(row:find("[^#=%-o%.]"), "bad character in row: " .. row)
                end
                count = count + 1
            end
        end
        assert.is_true(count >= 1)
    end)
end)

describe("Converter constants", function()
    local source = readAll(CONVERTER)

    it("THRESHOLDS equals Frame.THRESHOLDS", function()
        local a, b, c = source:match("\nTHRESHOLDS%s*=%s*%(%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)%s*,?%s*%)")
        assert.is_truthy(a, "THRESHOLDS not found in " .. CONVERTER)
        assert.same(Frame.THRESHOLDS, { tonumber(a), tonumber(b), tonumber(c) })
    end)

    it("MAX_SIDE equals Format.MAX_SIDE", function()
        local n = source:match("\nMAX_SIDE%s*=%s*(%d+)")
        assert.is_truthy(n, "MAX_SIDE not found in " .. CONVERTER)
        assert.equals(Format.MAX_SIDE, tonumber(n))
    end)

    it("TONES equals the concatenated Frame.TONES", function()
        local tones = source:match("\nTONES%s*=%s*\"([^\"]+)\"")
        assert.is_truthy(tones, "TONES not found in " .. CONVERTER)
        assert.equals(table.concat(Frame.TONES), tones)
    end)
end)

describe("Converter source", function()
    local source = readAll(CONVERTER)

    it("starts with the SPDX and copyright lines", function()
        local found = {}
        local n = 0
        for line in (source .. "\n"):gmatch("(.-)\r?\n") do
            n = n + 1
            if n > 6 then break end
            if line == "# SPDX-License-Identifier: AGPL-3.0-only" then found.spdx = n end
            if line:match("^# Copyright %(C%) 2026 ") then found.copyright = n end
        end
        assert.is_truthy(found.spdx, "SPDX line missing")
        assert.is_truthy(found.copyright, "copyright line missing")
    end)

    it("has no accented letters", function()
        assert.is_nil(source:find("[\195][\128-\191]"))
    end)
end)

describe("release script", function()
    it("does not pack the scripts folder", function()
        local script = readAll("scripts/release.ps1")
        for line in (script .. "\n"):gmatch("(.-)\r?\n") do
            if line:match("^%$files") or line:match("^%$folders") then
                assert.is_nil(line:find("scripts", 1, true), line)
            end
        end
    end)
end)

describe("READMEs", function()
    it("README.md mentions the Converter and says it is not in the plugin", function()
        local text = flat(readAll("README.md"))
        assert.is_truthy(text:find("convert_monster.py", 1, true))
        assert.is_truthy(text:find("is not part of the plugin zip", 1, true))
    end)

    it("README.pt-BR.md mentions the Converter and says it is not in the plugin", function()
        local text = flat(readAll("README.pt-BR.md"))
        assert.is_truthy(text:find("convert_monster.py", 1, true))
        assert.is_truthy(text:find("faz parte do zip do plugin", 1, true))
    end)
end)
