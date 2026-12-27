-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Carrega monstrinhos de arquivos .txt (desenho com caracteres) e/ou .png.
local Blitbuffer = require("ffi/blitbuffer")
local RenderImage = require("ui/renderimage")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")

local Monsters = {}

local CORES = {
    ["#"] = Blitbuffer.COLOR_BLACK,
    ["="] = Blitbuffer.COLOR_GRAY_6,
    ["-"] = Blitbuffer.COLOR_LIGHT_GRAY,
    ["o"] = Blitbuffer.COLOR_WHITE,
}
local TRANSPARENTE = { ["."] = true, [" "] = true }
local POSES = { normal = true, feliz = true, dormindo = true, triste = true, comendo = true }
-- Ordem dos quadros numa tira PNG.
local ORDEM_PNG = { "normal", "normal", "feliz", "dormindo", "triste", "comendo" }
local MAX_LADO = 64

-- Converte linhas de texto em retângulos horizontais, prontos para pintar.
local function montarQuadro(linhas)
    local quadro = { w = 0, h = #linhas, blocos = {} }
    assert(#linhas <= MAX_LADO, "desenho maior que " .. MAX_LADO .. " linhas")
    for y, linha in ipairs(linhas) do
        assert(#linha <= MAX_LADO, "linha maior que " .. MAX_LADO .. " caracteres")
        quadro.w = math.max(quadro.w, #linha)
        local x = 1
        while x <= #linha do
            local c = linha:sub(x, x)
            local fim = x
            while linha:sub(fim + 1, fim + 1) == c do fim = fim + 1 end
            if CORES[c] then
                table.insert(quadro.blocos, { x = x - 1, y = y - 1, w = fim - x + 1, cor = CORES[c] })
            else
                assert(TRANSPARENTE[c], "caractere inválido: '" .. c .. "'")
            end
            x = fim + 1
        end
    end
    return quadro
end

local function lerTxt(caminho)
    local meta, poses = {}, {}
    local linhas, pose
    local function fechar()
        if pose and #linhas > 0 then
            poses[pose] = poses[pose] or {}
            table.insert(poses[pose], montarQuadro(linhas))
        end
        pose, linhas = nil, nil
    end
    local primeira = true
    for linha in io.lines(caminho) do
        if primeira then linha = linha:gsub("^\239\187\191", ""); primeira = false end -- BOM
        linha = linha:gsub("%s+$", "")
        local nova = linha:match("^%[(%a+)%]$")
        if linha:sub(1, 1) == ";" then -- comentário
        elseif nova then
            fechar()
            assert(POSES[nova], "pose desconhecida: [" .. nova .. "]")
            pose, linhas = nova, {}
        elseif linha == "" then
            fechar()
        elseif pose then
            table.insert(linhas, linha)
        else
            local chave, valor = linha:match("^([%a_]+)%s*:%s*(.-)$")
            assert(chave, "linha fora de uma [pose]: " .. linha)
            meta[chave] = valor
        end
    end
    fechar()
    return meta, poses
end

local function pixelParaChar(cor)
    local c = cor:getColorRGB32()
    if c.alpha < 128 then return "." end
    local tom = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
    if tom < 64 then return "#" elseif tom < 160 then return "=" elseif tom < 232 then return "-" end
    return "o"
end

-- Tira horizontal de quadros quadrados (lado = altura da imagem).
local function lerPng(caminho)
    local bb = RenderImage:renderImageFile(caminho)
    assert(bb, "não consegui abrir o PNG")
    local lado, largura = bb:getHeight(), bb:getWidth()
    local ok, poses = pcall(function()
        assert(lado <= MAX_LADO, "PNG alto demais: exporte sem ampliar (máx. " .. MAX_LADO .. " px)")
        assert(largura % lado == 0, "a largura deve ser múltipla da altura")
        local poses = {}
        for i = 1, math.min(largura / lado, #ORDEM_PNG) do
            local linhas, vazio = {}, true
            for y = 0, lado - 1 do
                local chars = {}
                for x = 0, lado - 1 do
                    chars[x + 1] = pixelParaChar(bb:getPixel((i - 1) * lado + x, y))
                    if chars[x + 1] ~= "." then vazio = false end
                end
                linhas[y + 1] = table.concat(chars)
            end
            if not vazio then
                local pose = ORDEM_PNG[i]
                poses[pose] = poses[pose] or {}
                table.insert(poses[pose], montarQuadro(linhas))
            end
        end
        return poses
    end)
    bb:free()
    assert(ok, poses)
    return poses
end

local function carregarUm(id, arq)
    local meta, poses = {}, {}
    if arq.txt then meta, poses = lerTxt(arq.txt) end
    if not next(poses) and arq.png then poses = lerPng(arq.png) end
    assert(poses.normal, "falta a pose [normal]")
    local m = {
        id = id,
        nome = meta.nome or (id:sub(1, 1):upper() .. id:sub(2)),
        evolui_para = meta.evolui_para,
        evolui_com = tonumber(meta.evolui_com) or 100,
        evolui_mal = meta.evolui_mal,
        evolui_dias = tonumber(meta.evolui_dias) or 3,
        poses = poses, w = 1, h = 1,
    }
    for _, quadros in pairs(poses) do
        for _, q in ipairs(quadros) do
            m.w, m.h = math.max(m.w, q.w), math.max(m.h, q.h)
        end
    end
    return m
end

-- Lê as pastas na ordem dada; a última vence se o nome se repetir.
function Monsters.carregar(pastas)
    local arquivos = {}
    for _, pasta in ipairs(pastas) do
        if lfs.attributes(pasta, "mode") == "directory" then
            local desta = {}
            for nome in lfs.dir(pasta) do
                local id, ext = nome:match("^([^_%.].*)%.(%a+)$")
                ext = ext and ext:lower()
                if ext == "txt" or ext == "png" then
                    desta[id] = desta[id] or {}
                    desta[id][ext] = pasta .. "/" .. nome
                end
            end
            for id, arq in pairs(desta) do arquivos[id] = arq end
        end
    end

    local catalogo = { por_id = {}, ids = {}, erros = {} }
    for id, arq in pairs(arquivos) do
        local ok, m = pcall(carregarUm, id, arq)
        if ok then
            catalogo.por_id[id] = m
            table.insert(catalogo.ids, id)
        else
            local motivo = tostring(m):gsub("^.*%.lua:%d+: ", "")
            table.insert(catalogo.erros, id .. ": " .. motivo)
            logger.warn("MyFriend.PET: monstro ignorado", id, m)
        end
    end
    table.sort(catalogo.ids)
    catalogo.iniciais = Monsters.iniciais(catalogo)
    catalogo.familias = Monsters.familias(catalogo)
    return catalogo
end

-- Formas iniciais (quem não é evolução de ninguém).
function Monsters.iniciais(catalogo)
    local evolucao = {}
    for _, m in pairs(catalogo.por_id) do
        if m.evolui_para then evolucao[m.evolui_para] = true end
        if m.evolui_mal then evolucao[m.evolui_mal] = true end
    end
    local lista = {}
    for _, id in ipairs(catalogo.ids) do
        if not evolucao[id] then table.insert(lista, id) end
    end
    return #lista > 0 and lista or catalogo.ids
end

-- Cada família é a lista de formas de uma linha evolutiva, da primeira à última.
function Monsters.familias(catalogo)
    local vistos, familias = {}, {}
    for _, inicial in ipairs(catalogo.iniciais) do
        local familia, fila = {}, { inicial }
        while #fila > 0 do
            local m = catalogo.por_id[table.remove(fila, 1)]
            if m and not vistos[m.id] then
                vistos[m.id] = true
                table.insert(familia, m.id)
                if m.evolui_para then table.insert(fila, m.evolui_para) end
                if m.evolui_mal then table.insert(fila, m.evolui_mal) end
            end
        end
        if #familia > 0 then table.insert(familias, familia) end
    end
    return familias
end

Monsters.montarQuadro = montarQuadro

return Monsters
