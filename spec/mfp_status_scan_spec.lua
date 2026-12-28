-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Text scans of the shared status code: no writes, no wallpaper, no Game.check.

local function read(path)
    local f = assert(io.open(path, "rb"))
    local text = f:read("*a")
    f:close()
    return text
end

-- Drops "--" comments so words in explanations do not count as code.
local function code_only(text)
    local lines = {}
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do
        lines[#lines + 1] = (line:gsub("%-%-.*$", ""))
    end
    return table.concat(lines, "\n")
end

describe("mfp_status.lua text scan", function()
    local source = read("mfp_status.lua")
    local code = code_only(source)

    local FORBIDDEN = {
        "Game.check", "screensaver_type", "G_reader_settings", "flush", "saveSetting",
    }
    for _, word in ipairs(FORBIDDEN) do
        it("code does not mention " .. word, function()
            assert.is_nil(code:find(word, 1, true))
        end)
    end

    it("stays ASCII", function()
        assert.is_nil(source:find("[\128-\255]"))
    end)

    it("starts with the SPDX header and the copyright line", function()
        local first, second = source:match("^([^\r\n]*)\r?\n([^\r\n]*)")
        assert.are.equal("-- SPDX-License-Identifier: AGPL-3.0-only", first)
        assert.are.equal("-- Copyright (C) 2026 autores do MyFriend.PET", second)
    end)
end)

describe("main.lua getStatus wrapper text scan", function()
    local code = code_only(read("main.lua"))
    -- The wrapper runs from "function getStatus()" to the next top-level "end".
    local body = code:match("\nfunction getStatus%(%)(.-)\nend")

    it("calls Status.register once", function()
        local count = 0
        for _ in code:gmatch("Status%.register%(") do count = count + 1 end
        assert.are.equal(1, count)
    end)

    it("finds the wrapper body", function()
        assert.is_string(body)
    end)

    for _, word in ipairs({ "screensaver_type", "flush", "saveSetting", "prepare(" }) do
        it("wrapper does not mention " .. word, function()
            assert.is_nil(body:find(word, 1, true))
        end)
    end

    it("wrapper does not mention the scheduler", function()
        assert.is_nil(body:lower():find("scheduler", 1, true))
    end)

    it("Monsters.load appears only behind a not catalog test", function()
        local count = 0
        for _ in body:gmatch("Monsters%.load") do count = count + 1 end
        assert.are.equal(1, count)
        assert.is_truthy(body:match("if not catalog then%s*[^\n]*Monsters%.load[^\n]*%s*end")
            or body:match("if not catalog then%s*\n%s*[%w_]+%s*=%s*Monsters%.load"))
    end)
end)
