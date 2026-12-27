-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Regras do jogo. Sem interface: só números. Mexa aqui para equilibrar.
local Game = {}

-- Pontos perdidos por hora (acordado). 4/h = barra cheia esvazia em ~1 dia.
Game.PERDA = { barriga = 4, alegria = 3, energia = 3, higiene = 2 }
-- Variação por hora enquanto dorme.
Game.SONO = { barriga = -2, alegria = 0, energia = 20, higiene = -1 }
Game.PAGINAS_POR_PETISCO = 5
-- Só no modo Cuidado:
Game.CUIDADO_BOM = 50        -- média mínima (%) para a evolução boa
Game.HORAS_ATE_PARTIR = 96   -- horas seguidas de barriga zerada (4 dias)

local function limitar(v) return math.max(0, math.min(100, v)) end
local function media(s) return (s.barriga + s.alegria + s.energia + s.higiene) / 4 end

-- Zera o acompanhamento do modo Cuidado (forma, média, abandono). Não retorna valor.
function Game.reiniciarCuidado(s, agora)
    s.forma_desde, s.cuidado_soma, s.cuidado_horas = agora, 0, 0
    s.abandono, s.partiu = 0, false
end

-- Retorna um estado novo (tabela) para o monstrinho, com os valores iniciais do jogo.
function Game.novo(monstro, agora)
    local s = {
        monstro = monstro, base = monstro,
        barriga = 70, alegria = 70, energia = 80, higiene = 90,
        petiscos = 3, paginas = 0, progresso = 0, paginas_forma = 0, album = { [monstro] = true },
        dormindo = false, atualizado = agora, nascimento = agora,
    }
    Game.reiniciarCuidado(s, agora)
    return s
end

-- Troca de criatura sem perder álbum, petiscos e total de páginas.
-- Não retorna nada: altera s no lugar.
function Game.trocar(s, monstro, agora)
    local n = Game.novo(monstro, agora)
    n.petiscos, n.paginas, n.progresso = s.petiscos, s.paginas, s.progresso
    n.album = s.album or {}
    n.album[monstro] = true
    for k in pairs(s) do s[k] = nil end -- mesma tabela: a tela continua apontando para ela
    for k, v in pairs(n) do s[k] = v end
end

-- Completa estados salvos por versões anteriores.
-- Não retorna nada: altera s no lugar.
function Game.completar(s, familias)
    s.paginas_forma = s.paginas_forma or s.paginas
    s.album = s.album or {}
    s.album[s.monstro] = true
    for _, familia in ipairs(familias) do
        for _, id in ipairs(familia) do
            if id == s.monstro then s.base = familia[1]; s.album[familia[1]] = true end
        end
    end
end

-- Retorna o id de um monstrinho ainda não descoberto; com o álbum completo, de outra família.
-- azar(n) devolve um inteiro em 1..n (padrão math.random); os testes injetam uma fonte fixa.
function Game.sortear(s, iniciais, azar)
    azar = azar or math.random
    local novos, outros = {}, {}
    for _, id in ipairs(iniciais) do
        if not s.album[id] then table.insert(novos, id) end
        if id ~= s.base then table.insert(outros, id) end
    end
    local lista = #novos > 0 and novos or #outros > 0 and outros or iniciais
    return lista[azar(#lista)]
end

local function aplicar(s, taxas, horas, sinal)
    for k, v in pairs(taxas) do s[k] = limitar(s[k] + sinal * v * horas) end
end

-- Calcula o que aconteceu desde a última visita, de hora em hora.
-- Não retorna nada: altera s no lugar.
function Game.atualizar(s, agora)
    s.cuidado_soma, s.cuidado_horas, s.abandono =
        s.cuidado_soma or 0, s.cuidado_horas or 0, s.abandono or 0
    local horas = math.min(math.max(0, agora - s.atualizado) / 3600, 24 * 30)
    s.atualizado = agora
    while horas > 0 do
        local passo = math.min(1, horas)
        horas = horas - passo
        if s.dormindo then
            aplicar(s, Game.SONO, passo, 1)
            if s.energia >= 100 then s.dormindo = false end
        else
            aplicar(s, Game.PERDA, passo, -1)
        end
        s.cuidado_soma = s.cuidado_soma + media(s) * passo
        s.cuidado_horas = s.cuidado_horas + passo
        s.abandono = s.barriga <= 0 and s.abandono + passo or 0
    end
end

-- Retorna a média (0..100) dos quatro atributos ao longo da forma atual.
-- Com menos de 1 hora de histórico, retorna a média atual.
function Game.cuidado(s)
    if (s.cuidado_horas or 0) < 1 then return media(s) end
    return s.cuidado_soma / s.cuidado_horas
end

-- Retorna true quando a página rendeu um petisco.
function Game.lerPagina(s)
    s.paginas = s.paginas + 1
    s.paginas_forma = (s.paginas_forma or 0) + 1
    s.alegria = limitar(s.alegria + 0.5)
    s.progresso = s.progresso + 1
    if s.progresso >= Game.PAGINAS_POR_PETISCO then
        s.progresso = 0
        s.petiscos = s.petiscos + 1
        return true
    end
    return false
end

-- Cada ação retorna: mensagem, pose para mostrar (ou nil), mudou.
-- mudou é true quando o estado mudou e false quando a ação foi recusada.
-- Retorna mensagem, pose e mudou. Recusa se dorme, se está cheio ou (modo leitura) sem petiscos.
function Game.alimentar(s, classico)
    if s.dormindo then return "Shhh... está dormindo.", nil, false end
    if s.barriga >= 95 then return "Está de barriga cheia.", nil, false end
    if not classico then
        if s.petiscos < 1 then return "Sem petiscos. Leia algumas páginas!", nil, false end
        s.petiscos = s.petiscos - 1
    end
    s.barriga = limitar(s.barriga + 25)
    s.abandono = 0
    return "Nhac nhac!", "comendo", true
end

-- Retorna mensagem, pose e mudou. Recusa se dorme ou se a energia está abaixo de 15.
function Game.brincar(s)
    if s.dormindo then return "Shhh... está dormindo.", nil, false end
    if s.energia < 15 then return "Cansado demais para brincar.", nil, false end
    s.alegria = limitar(s.alegria + 20)
    s.energia = limitar(s.energia - 12)
    s.barriga = limitar(s.barriga - 5)
    return "Que divertido!", "feliz", true
end

-- Retorna mensagem, pose e mudou. Recusa se a higiene já está em 95 ou mais.
function Game.limpar(s)
    if s.higiene >= 95 then return "Já está brilhando.", nil, false end
    s.higiene = 100
    return "Banho tomado!", "feliz", true
end

-- Retorna mensagem, pose (nil) e mudou. Alterna dormir/acordar e sempre muda o estado (true).
function Game.dormir(s)
    s.dormindo = not s.dormindo
    return s.dormindo and "Boa noite..." or "Bom dia!", nil, true
end

-- Retorna a pose atual e uma frase de estado.
function Game.humor(s)
    if s.dormindo then return "dormindo", "Zzz..." end
    if s.barriga < 30 then return "triste", "Estou com fome..." end
    if s.higiene < 40 then return "triste", "Preciso de um banho." end
    if s.energia < 25 then return "triste", "Que sono..." end
    if s.alegria < 30 then return "triste", "Brinca comigo?" end
    if media(s) >= 75 then return "feliz", "Estou muito feliz!" end
    return "normal", "Tudo bem por aqui."
end

-- Aplica partida, evolução e captura. O que aconteceu fica em s.aviso.
-- Modo leitura: conta páginas na forma atual. Modo Cuidado: dias na forma e cuidado.
-- evolui_com / evolui_dias de uma forma final = quanto falta para atrair um novo monstrinho.
-- azar é opcional (padrão math.random); a semente é feita uma vez pelo main.lua.
-- Retorna true se houve evolução ou captura; caso contrário, retorna nil.
function Game.verificar(s, catalogo, classico, agora, azar)
    if classico and (s.abandono or 0) >= Game.HORAS_ATE_PARTIR then s.partiu = true end
    local atual = catalogo.por_id[s.monstro]
    if not atual or (classico and s.partiu) then return end
    if classico then
        if agora - (s.forma_desde or s.nascimento) < atual.evolui_dias * 86400 then return end
    elseif s.paginas_forma < atual.evolui_com then
        return
    end

    local bem = not classico or Game.cuidado(s) >= Game.CUIDADO_BOM
    local destino = atual.evolui_para
    if not bem then destino = atual.evolui_mal end
    local proximo = destino and catalogo.por_id[destino]
    if proximo then
        s.monstro = proximo.id
        s.album[proximo.id] = true
        s.forma_desde, s.cuidado_soma, s.cuidado_horas, s.paginas_forma = agora, 0, 0, 0
        s.aviso = string.format("%s evoluiu para %s!", atual.nome, proximo.nome)
        return true
    end

    if atual.evolui_para or not bem then return end -- ainda não é o fim da linha
    local novo = catalogo.por_id[Game.sortear(s, catalogo.iniciais, azar)]
    Game.trocar(s, novo.id, agora)
    s.aviso = string.format("%s ficou guardado no álbum, e um novo monstrinho apareceu: %s!",
        atual.nome, novo.nome)
    return true
end

return Game
