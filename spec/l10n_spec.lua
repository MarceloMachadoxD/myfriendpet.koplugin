-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Consistency of the translation files with the tr()/N_() strings in the sources.

local I18n = require("mfp_i18n")

local SOURCES = { "main.lua", "mfp_view.lua", "mfp_album.lua", "mfp_game.lua", "mfp_monsters.lua", "mfp_starter.lua" }
local POT = "l10n/templates/koreader.pot"
local PO = "l10n/pt_BR/koreader.po"

local function readAll(path)
    local f = assert(io.open(path, "rb"))
    local text = f:read("*a")
    f:close()
    return text
end

local ESCAPES = { n = "\n", t = "\t", r = "\r", ['"'] = '"', ["'"] = "'", ["\\"] = "\\" }
local function unescape(s)
    return (s:gsub("\\(.)", function(c) return ESCAPES[c] or c end))
end

-- Returns the set { [source] = true } of literals passed to tr(...) and N_(...).
local function sourceStrings()
    local set = {}
    for _, path in ipairs(SOURCES) do
        local text = readAll(path)
        for _, quote in ipairs({ '"', "'" }) do
            -- Lua patterns have no alternation, so find both calls by hand.
            local pos = 1
            while true do
                local s, e = text:find("[%s%(,=]tr%s*%(%s*" .. quote, pos)
                local s2, e2 = text:find("[%s%(,=]N_%s*%(%s*" .. quote, pos)
                if s2 and (not s or s2 < s) then s, e = s2, e2 end
                if not s then break end
                local i = e + 1
                local buf = {}
                while i <= #text do
                    local c = text:sub(i, i)
                    if c == "\\" then
                        buf[#buf + 1] = text:sub(i, i + 1)
                        i = i + 2
                    elseif c == quote then
                        break
                    else
                        buf[#buf + 1] = c
                        i = i + 1
                    end
                end
                set[unescape(table.concat(buf))] = true
                pos = i + 1
            end
        end
    end
    return set
end

-- Parses .po/.pot text into a list of { msgid, msgstr } (header entry excluded).
local function parseEntries(text)
    local entries, cur, field = {}, nil, nil
    local function finish()
        if cur and cur.msgid ~= "" then entries[#entries + 1] = cur end
        cur = nil
    end
    for line in (text .. "\n"):gmatch("(.-)\r?\n") do
        local key, str = line:match('^(msg%a+)%s+"(.*)"%s*$')
        if key == "msgid" then
            finish()
            cur = { msgid = unescape(str), msgstr = "" }
            field = "msgid"
        elseif key == "msgstr" and cur then
            cur.msgstr = unescape(str)
            field = "msgstr"
        else
            local cont = line:match('^"(.*)"%s*$')
            if cont and cur and field then cur[field] = cur[field] .. unescape(cont) end
        end
    end
    finish()
    return entries
end

local function idSet(entries)
    local set = {}
    for _, e in ipairs(entries) do set[e.msgid] = true end
    return set
end

local function missingFrom(a, b)
    local out = {}
    for k in pairs(a) do
        if not b[k] then out[#out + 1] = k end
    end
    table.sort(out)
    return table.concat(out, "\n---\n")
end

describe("l10n consistency", function()
    local source = sourceStrings()
    local pot = parseEntries(readAll(POT))
    local po = parseEntries(readAll(PO))

    it("finds strings in the sources and the templates", function()
        assert.is_true(next(source) ~= nil)
        assert.is_true(#pot > 0)
        assert.is_true(#po > 0)
    end)

    it("has every tr()/N_() literal in the .pot, and nothing else", function()
        local potSet = idSet(pot)
        assert.are.equal("", missingFrom(source, potSet))
        assert.are.equal("", missingFrom(potSet, source))
    end)

    it("has the same msgids in the .pot and in pt_BR", function()
        local potSet, poSet = idSet(pot), idSet(po)
        assert.are.equal("", missingFrom(poSet, potSet))
        assert.are.equal("", missingFrom(potSet, poSet))
    end)

    it("has no empty msgstr in pt_BR", function()
        local empty = {}
        for _, e in ipairs(po) do
            if e.msgstr == "" then empty[#empty + 1] = e.msgid end
        end
        assert.are.equal("", table.concat(empty, "\n---\n"))
    end)

    it("keeps placeholders and newlines in the same count and order", function()
        local bad = {}
        for _, e in ipairs(po) do
            local a = table.concat(I18n.placeholders(e.msgid), " ")
            local b = table.concat(I18n.placeholders(e.msgstr), " ")
            local _, nlA = e.msgid:gsub("\n", "")
            local _, nlB = e.msgstr:gsub("\n", "")
            if a ~= b or nlA ~= nlB then bad[#bad + 1] = e.msgid end
        end
        assert.are.equal("", table.concat(bad, "\n---\n"))
    end)

    it("has no plural-dependent wording and no duplicate msgids", function()
        local seen, dup, plural = {}, {}, {}
        for _, e in ipairs(pot) do
            if seen[e.msgid] then dup[#dup + 1] = e.msgid end
            seen[e.msgid] = true
            if e.msgid:find("(s)", 1, true) then plural[#plural + 1] = e.msgid end
        end
        assert.are.equal("", table.concat(dup, "\n"))
        assert.are.equal("", table.concat(plural, "\n"))
    end)

    it("starts both files with SPDX and copyright comments", function()
        for _, path in ipairs({ POT, PO }) do
            local text = readAll(path)
            assert.is_truthy(text:find("# SPDX-License-Identifier: AGPL-3.0-only", 1, true), path)
            assert.is_truthy(text:find("# Copyright (C) 2026", 1, true), path)
            assert.is_truthy(text:find("charset=UTF-8", 1, true), path)
        end
    end)
end)
