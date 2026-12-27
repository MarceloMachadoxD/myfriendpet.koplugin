-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Gerador com semente para os testes de propriedade. O relógio nunca é lido aqui,
-- exceto em semente(); o tempo do jogo entra sempre como argumento.
local Game = require("mfp_game")

local G = {}

-- Onde as mensagens de falha são escritas. Os testes podem trocar por uma captura.
G.saida = print

local MODULO = 2147483647 -- 2^31 - 1, primo (Park-Miller)

-- Retorna a semente base: a variável MFP_SEED, ou os.time() quando ela não existe.
function G.semente()
    local env = tonumber(os.getenv("MFP_SEED") or "")
    return env and math.floor(env) or os.time()
end

-- Retorna um gerador no estilo math.random: rng() em [0,1), rng(n) em 1..n, rng(a,b) em a..b.
-- Park-Miller em vez de math.random: mesma sequência em qualquer versão de Lua, e
-- o produto (< 2^46) cabe com folga nos 53 bits exatos de um double.
function G.gerador(semente)
    local estado = math.floor(semente) % MODULO
    if estado == 0 then estado = 1 end
    return function(a, b)
        estado = (estado * 16807) % MODULO
        local f = (estado - 1) / (MODULO - 1)
        if a == nil then return f end
        if b == nil then a, b = 1, a end
        return a + math.floor(f * (b - a + 1))
    end
end

-- Retorna um Pet_State válido, com os quatro números entre 0 e 100.
-- `agora` é o instante do estado (segundos); o padrão é uma constante fixa.
function G.novoEstado(rng, agora)
    agora = agora or 1700000000
    local s = Game.novo("gotinha", agora)
    s.barriga, s.alegria = rng(0, 100), rng(0, 100)
    s.energia, s.higiene = rng(0, 100), rng(0, 100)
    s.petiscos, s.paginas = rng(0, 20), rng(0, 500)
    s.progresso = rng(0, Game.PAGINAS_POR_PETISCO - 1)
    s.paginas_forma = rng(0, s.paginas)
    s.dormindo = rng(2) == 1
    s.abandono = rng(0, 200)
    return s
end

-- Roda fn(rng, i) em pelo menos 100 iterações, cada uma com sua semente (base + i).
-- Quando uma falha, escreve a semente e a iteração e repete o erro.
function G.propriedade(nome, n, fn)
    n = math.max(n or 100, 100)
    local base = G.semente()
    for i = 1, n do
        local semente = base + i
        local ok, erro = pcall(fn, G.gerador(semente), i)
        if not ok then
            G.saida(string.format("Propriedade '%s' falhou: MFP_SEED=%d, iteração %d (semente da iteração %d)",
                nome, base, i, semente))
            error(erro, 0)
        end
    end
end

return G
