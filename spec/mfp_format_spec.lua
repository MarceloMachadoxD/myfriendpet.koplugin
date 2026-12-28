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
            assert.is_not_nil(poses.normal, name .. " has no [normal] pose")
        end)
    end
end)
