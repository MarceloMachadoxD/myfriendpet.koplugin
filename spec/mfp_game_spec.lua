-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET
-- Testes de exemplo e de propriedade das regras do jogo (sem KOReader).
local Game = require("mfp_game")
local G = require("helpers.gerador")

describe("mfp_game, exemplos", function()
    it("HORAS_ATE_PARTIR vale 96", function()
        assert.are.equal(96, Game.HORAS_ATE_PARTIR)
    end)

    it("sortear sem azar devolve um id da lista", function()
        local iniciais = { "gotinha", "ovinho", "blobinho" }
        local s = Game.novo("gotinha", 1700000000)
        for _ = 1, 50 do
            local id = Game.sortear(s, iniciais)
            local achou = false
            for _, v in ipairs(iniciais) do
                if v == id then achou = true end
            end
            assert.is_true(achou)
        end
    end)

    it("o helper imprime a semente quando uma propriedade falha", function()
        local original = G.saida
        local linhas = {}
        G.saida = function(msg) linhas[#linhas + 1] = msg end
        local ok = pcall(G.propriedade, "sempre falha", 100, function() error("boom") end)
        G.saida = original
        assert.is_false(ok)
        assert.are.equal(1, #linhas)
        assert.is_truthy(linhas[1]:find("MFP_SEED=%d+"))
        assert.is_truthy(linhas[1]:find("sempre falha", 1, true))
    end)
end)
