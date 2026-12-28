-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

local I18n = require("mfp_i18n")
local G = require("spec.helpers.generator")
local PoFormat = require("spec.helpers.po_format")

-- Pieces that stress the escapes, placeholders and UTF-8.
-- Non-ASCII pieces are written as decimal byte escapes (a-tilde, c-cedilla, e-acute,
-- n-tilde, two CJK characters, a paw emoji) to keep the source files ASCII.
local PIECES = {
    "a", "Z", "feed", " ", "  ", "\n", "\t", "\r", '"', "\\", "\\n", "%s", "%d", "%%",
    "\195\163", "\195\167", "\195\169", "\195\177", "\230\151\165\230\156\172", "\240\159\144\190", "#", "msgid", ".", "'",
}

local function randomString(rng)
    local parts = {}
    for i = 1, rng(1, 8) do parts[i] = PIECES[rng(#PIECES)] end
    return table.concat(parts)
end

describe("mfp_i18n.parsePo", function()
    -- Feature: i18n-english-codebase, Property 1: PO parse round trip
    -- **Validates: Requirements 3.1, 3.5**
    it("returns the same map that the formatter wrote", function()
        G.property("po round trip", 100, function(rng)
            local map = {}
            for _ = 1, rng(0, 12) do map[randomString(rng)] = randomString(rng) end
            local parsed = I18n.parsePo(PoFormat.format(map))
            assert.are.same(map, parsed)
        end)
    end)
end)

-- Blocks of lines the parser must skip. Each one is a separate paragraph.
local MALFORMED = {
    'msgid no quotes here',
    'msgid "unterminated',
    'msgid "bad "inner" quote"\nmsgstr "never used"',
    'msgstr "orphan translation"',
    'msgctxt "context"\nmsgid_plural "plural"',
    'stray text without keyword',
    '"continuation without entry"',
    'msgid "half entry"',
}

describe("mfp_i18n.parsePo malformed input", function()
    -- Feature: i18n-english-codebase, Property 2: Malformed lines do not hide valid entries
    -- **Validates: Requirements 3.4**
    it("keeps every valid entry when malformed blocks are mixed in", function()
        G.property("po malformed lines", 100, function(rng)
            local map = {}
            for _ = 1, rng(0, 12) do map[randomString(rng)] = randomString(rng) end
            local blocks = {}
            for block in (PoFormat.format(map) .. "\n"):gmatch("(.-)\n\n") do
                blocks[#blocks + 1] = block
                for _ = 1, rng(0, 2) do
                    blocks[#blocks + 1] = MALFORMED[rng(#MALFORMED)]
                end
            end
            local ok, parsed = pcall(I18n.parsePo, table.concat(blocks, "\n\n") .. "\n")
            assert.is_true(ok)
            assert.are.same(map, parsed)
        end)
    end)
end)
describe("mfp_i18n translator fallback", function()
    -- Feature: i18n-english-codebase, Property 3: Translator falls back to the Source_String
    -- **Validates: Requirements 3.2, 3.3, 4.2**
    it("returns the Source_String when no translation is usable", function()
        G.property("translator fallback", 100, function(rng)
            local source = randomString(rng)
            local other = {}
            for _ = 1, rng(0, 5) do other[randomString(rng)] = randomString(rng) end
            other[source] = nil
            local empty = {}
            for k, v in pairs(other) do empty[k] = v end
            empty[source] = ""

            local others = { "en", "en_US", "de", "es_ES", "pt", "pt_PT", "", "../x", "pt_BR/../x", 42, false }
            local case = rng(6)
            local lang, reader = "pt_BR", nil
            if case == 1 then
                reader = function() return PoFormat.format(other) end
            elseif case == 2 then
                local text = PoFormat.format(empty)
                reader = function() return text end
            elseif case == 3 then
                reader = function() return nil, "no such file" end
            elseif case == 4 then
                reader = function() error("boom") end
            elseif case == 5 then
                lang = nil
                reader = function() return PoFormat.format({ [source] = "translated" }) end
            else
                lang = others[rng(#others)]
                reader = function() return PoFormat.format({ [source] = "translated" }) end
            end

            local t = I18n.new({
                dir = "plugin",
                readFile = reader,
                getLanguage = function() return lang end,
                warn = function() end,
            })
            local ok, result = pcall(t.tr, source)
            assert.is_true(ok)
            assert.are.equal(source, result)
        end)
    end)
end)

describe("mfp_i18n language mapping", function()
    -- Feature: i18n-english-codebase, Property 4: Brazilian Portuguese spellings select the pt_BR file
    -- **Validates: Requirements 4.1**
    it("reads l10n/pt_BR/koreader.po for every pt_BR spelling", function()
        G.property("language mapping", 100, function(rng)
            local spelling = {}
            for i, part in ipairs({ "pt", rng(2) == 1 and "_" or "-", "br" }) do
                spelling[i] = part:gsub("%a", function(c)
                    return rng(2) == 1 and c:upper() or c:lower()
                end)
            end
            local lang = table.concat(spelling)
            local suffixes = { "", ".UTF-8", ".utf-8", ".utf8", ".UTF8" }
            lang = lang .. suffixes[rng(#suffixes)]

            local map = {}
            for _ = 1, rng(1, 8) do map[randomString(rng)] = randomString(rng) end
            local text = PoFormat.format(map)
            local requested = {}
            local t = I18n.new({
                dir = "plugin",
                readFile = function(path)
                    requested[#requested + 1] = path
                    return text
                end,
                getLanguage = function() return lang end,
                warn = function() end,
            })
            for source, translation in pairs(map) do
                assert.are.equal(translation, t.tr(source))
            end
            assert.are.equal("pt_BR", I18n.normalizeLanguage(lang))
            assert.are.same({ "plugin/l10n/pt_BR/koreader.po" }, requested)
        end)
    end)
end)

describe("mfp_i18n unit examples", function()
    local function translator(text, lang, extra)
        local opts = {
            dir = "plugin",
            readFile = function() return text end,
            getLanguage = function() return lang end,
            warn = function() end,
        }
        for k, v in pairs(extra or {}) do opts[k] = v end
        return I18n.new(opts)
    end

    it("skips the header entry", function()
        local map = I18n.parsePo('msgid ""\nmsgstr ""\n"Content-Type: text/plain; charset=UTF-8\\n"\n\nmsgid "Hi"\nmsgstr "Oi"\n')
        assert.are.same({ Hi = "Oi" }, map)
    end)

    it("skips fuzzy entries", function()
        local map = I18n.parsePo('#, fuzzy\nmsgid "A"\nmsgstr "a"\n\nmsgid "B"\nmsgstr "b"\n')
        assert.are.same({ B = "b" }, map)
    end)

    it("joins a multi-line msgstr", function()
        local map = I18n.parsePo('msgid "Long"\nmsgstr ""\n"first "\n"second\\n"\n')
        assert.are.same({ Long = "first second\n" }, map)
    end)

    it("follows a language change between two calls", function()
        local lang = "pt_BR"
        local t = I18n.new({
            dir = "plugin",
            readFile = function() return 'msgid "Hi"\nmsgstr "Oi"\n' end,
            getLanguage = function() return lang end,
        })
        assert.are.equal("Oi", t.tr("Hi"))
        lang = "en"
        assert.are.equal("Hi", t.tr("Hi"))
        lang = "pt-BR"
        assert.are.equal("Oi", t.tr("Hi"))
    end)

    it("logs one warning when the reader raises", function()
        local warnings = {}
        local t = translator(nil, "pt_BR", {
            readFile = function() error("boom") end,
            warn = function(m) warnings[#warnings + 1] = m end,
        })
        assert.are.equal("Hi", t.tr("Hi"))
        assert.are.equal("Bye", t.tr("Bye"))
        assert.are.equal(1, #warnings)
        assert.is_truthy(warnings[1]:find("MyFriend.PET:", 1, true))
    end)

    it("reads no file for the value ../x", function()
        local reads = 0
        local t = translator(nil, "../x", { readFile = function() reads = reads + 1 end })
        assert.are.equal("Hi", t.tr("Hi"))
        assert.are.equal(0, reads)
    end)
end)
