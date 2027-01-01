-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriendPet
-- Language scan: no Portuguese outside the allowed places, no old identifiers.

local windows = package.config:sub(1, 1) == "\\"

local function list(dir, pattern)
    local cmd
    if windows then
        cmd = string.format('dir /b "%s\\%s" 2>nul', dir:gsub("/", "\\"), pattern)
    else
        cmd = string.format("ls %s/%s 2>/dev/null", dir, pattern)
    end
    local pipe = assert(io.popen(cmd))
    local files = {}
    for name in pipe:lines() do
        name = name:gsub("\r", ""):match("([^/\\]+)$")
        if name and name ~= "" then
            files[#files + 1] = dir == "." and name or (dir .. "/" .. name)
        end
    end
    pipe:close()
    return files
end

local function append(target, source)
    for _, v in ipairs(source) do target[#target + 1] = v end
end

-- This spec lists Portuguese words on purpose, so it does not scan itself.
local SELF = "spec/language_scan_spec.lua"

local textFiles = {
    "README.md", "scripts/release.ps1", ".busted",
    "scripts/convert_monster.py", "scripts/tests/test_convert_monster.py",
}
append(textFiles, list(".", "*.lua"))
append(textFiles, list("spec", "*.lua"))
append(textFiles, list("spec/helpers", "*.lua"))
append(textFiles, list("monsters", "*.txt"))
append(textFiles, list(".kiro/steering", "*.md"))

local luaFiles = {}
for _, path in ipairs(textFiles) do
    if path:match("%.lua$") then luaFiles[#luaFiles + 1] = path end
end

local COPYRIGHT = "-- Copyright (C) 2026 autores do MyFriendPet"

-- Words that are Portuguese and not English (whole-word match, lowercase).
local WORDS = {}
for w in ([[
    não nao você voce para uma uns umas dos das mais muito quando ainda também
    tambem pelo pela seu sua seus suas são está esta estão então entao porque
    você aqui onde como_ bicho monstro fome sono limpar brincar alimentar
    dormir dias páginas paginas leitura ler nome pasta arquivo arquivos
    caracteres desenho desenhos aviso erro_ esconder mostrar jogo jogador
    mensagem tela salvar carregar petisco petiscos barriga felicidade
    energia_ higiene_ ovo gosto cuidado cuidados
]]):gmatch("%S+") do
    if not w:match("_$") then WORDS[w] = true end
end

-- Old Portuguese identifiers that must not survive the rename.
local OLD_IDENTIFIERS = {
    "catalogo", "familias", "despertar", "petiscos", "petisco", "barriga",
    "felicidade", "higiene", "energia", "alimentar", "brincar", "limpar",
    "dormir", "bichinho", "monstros", "modelo", "gerador", "paginas",
    "dias_ate", "abrir", "fechar", "acordar", "fome", "sono",
}

-- Bundled monster metadata that keeps its Portuguese name.
local function skipLine(path, line)
    if line == COPYRIGHT then return true end
    -- The language link to the Portuguese README is written in Portuguese.
    if path == "README.md" and line == "Leia em português: [README.pt-BR.md](README.pt-BR.md)" then
        return true
    end
    if path:match("^monsters/") and line:match("^%s*name%s*[:=]") then return true end
    return false
end

local function hasAccent(line)
    -- UTF-8 lead bytes C3 (Latin-1 letters) and C2 cover the accents used in pt-BR.
    return line:find("\195[\128-\191]") ~= nil
end

local function portugueseWords(line)
    local found = {}
    for word in line:lower():gmatch("[%a\195][%a\128-\191]*") do
        if WORDS[word] then found[#found + 1] = word end
    end
    return found
end

local function readLines(path)
    local f = assert(io.open(path, "rb"))
    local lines = {}
    for line in f:lines() do lines[#lines + 1] = (line:gsub("\r$", "")) end
    f:close()
    return lines
end

describe("language scan", function()
    it("finds the files to scan", function()
        assert.is_true(#textFiles > 10)
    end)

    it("has no Portuguese accents or words in code, docs, scripts and steering", function()
        local hits = {}
        for _, path in ipairs(textFiles) do
            if path ~= SELF then
                for n, line in ipairs(readLines(path)) do
                    if not skipLine(path, line) then
                        if hasAccent(line) then
                            hits[#hits + 1] = string.format("%s:%d: accent: %s", path, n, line)
                        end
                        local words = portugueseWords(line)
                        if #words > 0 then
                            hits[#hits + 1] = string.format("%s:%d: word %s: %s",
                                path, n, table.concat(words, ","), line)
                        end
                    end
                end
            end
        end
        assert.are.equal("", table.concat(hits, "\n"))
    end)

    it("has no old Portuguese identifiers in Lua files", function()
        local hits = {}
        for _, path in ipairs(luaFiles) do
            if path ~= SELF then
                for n, line in ipairs(readLines(path)) do
                    for word in line:lower():gmatch("[%w_]+") do
                        for _, old in ipairs(OLD_IDENTIFIERS) do
                            if word == old then
                                hits[#hits + 1] = string.format("%s:%d: old name %s", path, n, old)
                            end
                        end
                    end
                end
            end
        end
        assert.are.equal("", table.concat(hits, "\n"))
    end)
end)
