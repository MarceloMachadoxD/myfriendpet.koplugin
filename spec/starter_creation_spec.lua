-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Scan: a monster is created only through one Game.start call in main.lua.

local function readLines(path)
    local f = assert(io.open(path, "rb"))
    local lines = {}
    for line in f:lines() do lines[#lines + 1] = (line:gsub("\r$", "")) end
    f:close()
    return lines
end

-- Counts plain occurrences of needle in code lines (lines starting with "--" are skipped).
local function count(path, needle)
    local total = 0
    for _, line in ipairs(readLines(path)) do
        if not line:match("^%s*%-%-") then
            local from = 1
            while true do
                local s, e = line:find(needle, from, true)
                if not s then break end
                total = total + 1
                from = e + 1
            end
        end
    end
    return total
end

describe("starter creation scan", function()
    it("main.lua never calls Game.new(", function()
        assert.are.equal(0, count("main.lua", "Game.new("))
    end)

    it("main.lua calls Game.start( exactly once", function()
        assert.are.equal(1, count("main.lua", "Game.start("))
    end)

    it("mfp_starter.lua calls neither Game.new( nor Game.start(", function()
        assert.are.equal(0, count("mfp_starter.lua", "Game.new("))
        assert.are.equal(0, count("mfp_starter.lua", "Game.start("))
    end)
end)
