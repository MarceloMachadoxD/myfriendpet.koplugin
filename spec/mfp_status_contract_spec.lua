-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Contract spec: Status.FIELDS matches a built Status and both README sections.
local Game = require("mfp_game")
local Status = require("mfp_status")
local Catalog = require("helpers.catalog")

local NOW = 1700000000

local function readAll(path)
    local f = assert(io.open(path, "rb"), "cannot open " .. path)
    local text = f:read("*a")
    f:close()
    return text
end

-- Returns the text from the heading line (a Lua pattern) to the next heading of the same level.
local function section(text, heading)
    local level = heading:match("^%^(#+)")
    local out, inside = {}, false
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do
        if inside then
            local h = line:match("^(#+) ")
            if h and #h <= #level then break end
            out[#out + 1] = line
        elseif line:match(heading) then
            inside = true
        end
    end
    assert(inside, "heading not found: " .. heading)
    return table.concat(out, "\n")
end

-- Adds the dotted path of every leaf. sprite.blocks and sprite.icon.blocks stay leaves.
local function flatten(t, prefix, out)
    for k, v in pairs(t) do
        local path = prefix .. k
        if type(v) == "table" and k ~= "blocks" then
            flatten(v, path .. ".", out)
        else
            out[#out + 1] = path
        end
    end
    return out
end

-- A full Status: .txt rows with only [normal], pose sad, Care Mode, a next form.
local function fullStatus()
    local s = Game.new("tucovo", NOW)
    s.fullness = 10
    local catalog = Catalog.build({
        { id = "tucovo", evolves_to = "tucano", evolves_with = 50, evolves_days = 3,
          rows = { normal = { { "#=", "-o" } } } },
        { id = "tucano" },
    })
    return Status.build({ saved = s, now = NOW, care_mode = true, catalog = catalog })
end

describe("mfp_status contract", function()
    it("Status.FIELDS equals the paths of a Status with every optional part", function()
        local status = fullStatus()
        assert.is_table(status)
        assert.are.equal("sad", status.pose)
        assert.is_table(status.evolution)
        assert.is_table(status.sprite)
        assert.is_table(status.sprite.icon)
        local paths = flatten(status, "", {})
        table.sort(paths)
        assert.are.same(Status.FIELDS, paths)
    end)

    for _, case in ipairs({
        { "README.md", "^## Status for other plugins$" },
        { "README.pt-BR.md", "^## Status p[a]ra outros plugins$" },
    }) do
        it(case[1] .. " documents every field name in backticks", function()
            local text = section(readAll(case[1]), case[2])
            for _, path in ipairs(Status.FIELDS) do
                local name = path:match("([^.]+)$")
                assert.is_truthy(text:find("`" .. name .. "`", 1, true),
                    case[1] .. " lacks `" .. name .. "` (" .. path .. ")")
            end
        end)
    end
end)
