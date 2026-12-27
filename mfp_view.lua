-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Tela cheia do monstrinho.
local Blitbuffer = require("ffi/blitbuffer")
local ButtonTable = require("ui/widget/buttontable")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local HorizontalSpan = require("ui/widget/horizontalspan")
local InputContainer = require("ui/widget/container/inputcontainer")
local LeftContainer = require("ui/widget/container/leftcontainer")
local OverlapGroup = require("ui/widget/overlapgroup")
local ProgressWidget = require("ui/widget/progresswidget")
local Size = require("ui/size")
local TextBoxWidget = require("ui/widget/textboxwidget")
local TextWidget = require("ui/widget/textwidget")
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Widget = require("ui/widget/widget")
local Game = require("mfp_game")
local Monsters = require("mfp_monsters")
local Screen = Device.screen

local INTERVALO = 1.5  -- segundos entre quadros
local MAX_QUADROS = 40 -- depois disso a animação para (poupa bateria)

local SUJEIRA = { "....#...", "...##...", "..#==#..", "..####..", ".#====#.", ".######.", "#======#", "########" }

-- Aparece quando o monstrinho vai embora (modo Cuidado).
local BILHETE = Monsters.montarQuadro({
    "############", "##oooooooo##", "#o#oooooo#o#", "#oo#oooo#oo#",
    "#ooo####ooo#", "#oooooooooo#", "#oooooooooo#", "############" })

local Sprite = Widget:extend{ quadros = nil, indice = 1, escala = 1, cols = 16, linhas = 16, sujo = false }

function Sprite:getSize()
    return Geom:new{ w = self.width, h = self.linhas * self.escala }
end

function Sprite:paintTo(bb, x, y)
    local alt = self.linhas * self.escala
    self.dimen = Geom:new{ x = x, y = y, w = self.width, h = alt }
    local q = self.quadros[(self.indice - 1) % #self.quadros + 1]
    local e = self.escala
    local ox = x + math.floor((self.width - q.w * e) / 2)
    local oy = y + alt - q.h * e
    for _, b in ipairs(q.blocos) do
        bb:paintRect(ox + b.x * e, oy + b.y * e, b.w * e, e, b.cor)
    end
    if self.sujo then
        local p = math.max(1, math.floor(self.cols * e / 32))
        local sx = math.min(ox + q.w * e, x + self.width - 8 * p)
        for j, linha in ipairs(SUJEIRA) do
            for i = 1, 8 do
                local c = linha:sub(i, i)
                if c ~= "." then
                    bb:paintRect(sx + (i - 1) * p, y + alt - (9 - j) * p, p, p,
                        c == "#" and Blitbuffer.COLOR_BLACK or Blitbuffer.COLOR_GRAY_6)
                end
            end
        end
    end
end

local View = InputContainer:extend{
    pet = nil,      -- estado salvo
    catalogo = nil, -- monstros carregados
    ao_mudar = nil, -- chamado depois de cada ação
    ao_fechar = nil,
    covers_fullscreen = true,
}

function View:init()
    if Device:hasKeys() then
        self.key_events.Close = { { Device.input.group.Back } }
    end
    self.indice = self.indice or 1
    self.tique = function() self:animar() end
    self:montar()
    if not self.protetor then self:agendar() end
end

-- Imagem parada, sem botões, para a tela de descanso (sempre em retrato).
function View.foto(pet, catalogo, classico, indice)
    local w, h = Screen:getWidth(), Screen:getHeight()
    if w > h then w, h = h, w end
    local tela = View:new{ pet = pet, catalogo = catalogo, classico = classico, indice = indice, protetor = true, largura = w, altura = h }
    local bb = Blitbuffer.new(w, h, Blitbuffer.TYPE_BB8)
    bb:fill(Blitbuffer.COLOR_WHITE)
    tela[1]:paintTo(bb, 0, 0)
    tela[1]:free()
    return bb
end

function View:montar()
    local s = self.pet
    local m = self.catalogo.por_id[s.monstro] or self.catalogo.por_id[self.catalogo.ids[1]]
    local largura, altura = self.largura or Screen:getWidth(), self.altura or Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = largura, h = altura }
    local interna = math.floor(largura * 0.9)
    local fonte = Font:getFace("cfont", 19)
    local folga = VerticalSpan:new{ width = Size.padding.large }
    local partiu = self.classico and s.partiu

    local humor, frase = Game.humor(s)
    local pose = self.pose_temp or humor
    local quadros = m.poses[pose] or (pose == "comendo" and m.poses.feliz) or m.poses.normal

    if partiu then
        quadros, frase = { BILHETE }, m.nome .. " foi embora e deixou um bilhete."
    end

    -- Bateria no canto superior esquerdo (com o mesmo ícone do rodapé do KOReader).
    local bateria
    if Device:hasBattery() then
        local powerd = Device:getPowerDevice()
        local carga = powerd:getCapacity()
        local icone = powerd:getBatterySymbol(powerd:isCharged(), powerd:isCharging(), carga)
        bateria = TextWidget:new{ text = icone .. " " .. carga .. "%", face = fonte }
    end

    local barra_titulo = TitleBar:new{
        width = largura,
        -- reserva o espaço da bateria, para um nome comprido não passar por cima
        title_h_padding = bateria and bateria:getSize().w + 2 * Size.padding.large or nil,
        title = m.nome,
        with_bottom_line = true,
        close_callback = not self.protetor and function() self:onClose() end or nil,
        show_parent = self,
    }
    local topo = barra_titulo
    if bateria then
        topo = OverlapGroup:new{
            dimen = Geom:new{ w = largura, h = barra_titulo:getSize().h },
            barra_titulo,
            LeftContainer:new{
                dimen = Geom:new{ w = largura, h = barra_titulo:getSize().h },
                HorizontalGroup:new{ HorizontalSpan:new{ width = Size.padding.large }, bateria },
            },
        }
    end

    local corpo = VerticalGroup:new{
        align = "center",
        TextBoxWidget:new{ text = partiu and frase or self.mensagem or frase, face = Font:getFace("cfont", 22),
            width = interna, alignment = "center" },
        folga,
    }
    local rotulo_w = math.floor(interna * 0.25)
    for _, stat in ipairs({ { "barriga", "Barriga" }, { "alegria", "Alegria" },
                            { "energia", "Energia" }, { "higiene", "Higiene" } }) do
        local rotulo = TextWidget:new{ text = stat[2], face = fonte }
        local h = rotulo:getSize().h
        table.insert(corpo, HorizontalGroup:new{
            LeftContainer:new{ dimen = Geom:new{ w = rotulo_w, h = h }, rotulo },
            ProgressWidget:new{ width = math.floor(interna * 0.6), height = math.floor(h * 0.6),
                percentage = s[stat[1]] / 100 },
            HorizontalSpan:new{ width = Size.padding.large },
            LeftContainer:new{ dimen = Geom:new{ w = math.floor(interna * 0.12), h = h },
                TextWidget:new{ text = tostring(math.floor(s[stat[1]])), face = fonte } },
        })
        table.insert(corpo, VerticalSpan:new{ width = Size.padding.small })
    end

    local info
    if self.classico then
        local idade = math.floor((os.time() - s.nascimento) / 86400)
        info = string.format("Idade: %d dia(s)    Cuidado: %d%%", idade, math.floor(Game.cuidado(s)))
        local falta = m.evolui_dias - (os.time() - (s.forma_desde or s.nascimento)) / 86400
        local alvo = (m.evolui_para or m.evolui_mal) and "Próxima forma" or "Novo monstrinho"
        info = info .. (falta > 0 and string.format("\n%s em %d dia(s)", alvo, math.ceil(falta))
            or "\nPrecisa de mais cuidado")
    else
        info = string.format("Petiscos: %d    Páginas lidas: %d", s.petiscos, s.paginas)
        info = info .. string.format("\nFaltam %d páginas para %s", math.max(0, m.evolui_com - s.paginas_forma),
            m.evolui_para and "evoluir" or "um novo monstrinho")
    end
    if self.protetor then info = info .. "\nAtualizado às " .. os.date("%H:%M", os.time()) end
    table.insert(corpo, folga)
    table.insert(corpo, TextBoxWidget:new{ text = info, face = fonte, width = interna, alignment = "center" })
    table.insert(corpo, folga)

    local function botao(texto, acao)
        return { text = texto, callback = function() self:agir(acao) end }
    end
    if partiu and not self.protetor then
        table.insert(corpo, ButtonTable:new{
            width = interna,
            buttons = { { { text = "Começar de novo", callback = function() self.ao_recomecar() end } } },
            show_parent = self,
        })
    elseif not self.protetor then
        table.insert(corpo, ButtonTable:new{
            width = interna,
            buttons = {
                { botao("Alimentar", Game.alimentar), botao("Brincar", Game.brincar) },
                { botao("Limpar", Game.limpar), botao(s.dormindo and "Acordar" or "Dormir", Game.dormir) },
                { { text = "Álbum", callback = function() self.ao_album() end } },
            },
            show_parent = self,
        })
    end

    -- O monstrinho ocupa o espaço que sobrar, sempre em escala inteira.
    local livre = altura - barra_titulo:getSize().h - corpo:getSize().h - 3 * Size.padding.large
    local escala = math.max(1, math.floor(math.min(livre / m.h, largura * 0.7 / m.w)))
    self.sprite = Sprite:new{ width = largura, quadros = quadros, indice = self.indice,
        escala = escala, cols = m.w, linhas = m.h, sujo = not partiu and s.higiene < 40 }
    local sobra = math.max(0, livre - m.h * escala)

    self[1] = FrameContainer:new{
        width = largura, height = altura,
        background = Blitbuffer.COLOR_WHITE,
        bordersize = 0, padding = 0,
        VerticalGroup:new{
            align = "center",
            topo,
            VerticalSpan:new{ width = math.floor(sobra / 2) },
            self.sprite,
            VerticalSpan:new{ width = math.floor(sobra / 2) + Size.padding.large },
            corpo,
        },
    }
end

function View:redesenhar()
    self:montar()
    UIManager:setDirty(self, "ui")
end

function View:agir(acao)
    Game.atualizar(self.pet, os.time())
    local mudou
    self.mensagem, self.pose_temp, mudou = acao(self.pet, self.classico)
    self.tiques_pose = 3
    if self.ao_mudar then self.ao_mudar(mudou) end
    self:redesenhar()
    self:agendar()
end

function View:agendar()
    UIManager:unschedule(self.tique)
    self.tiques = 0
    UIManager:scheduleIn(INTERVALO, self.tique)
end

function View:animar()
    self.tiques = self.tiques + 1
    self.indice = self.indice + 1
    if self.pose_temp then
        self.tiques_pose = self.tiques_pose - 1
        if self.tiques_pose <= 0 then
            self.pose_temp = nil
            self:redesenhar()
        end
    end
    if #self.sprite.quadros > 1 then
        self.sprite.indice = self.indice
        UIManager:setDirty(self, function() return "ui", self.sprite.dimen end)
    end
    if self.tiques < MAX_QUADROS then
        UIManager:scheduleIn(INTERVALO, self.tique)
    end
end

function View:onSuspend() UIManager:unschedule(self.tique) end
function View:onResume() self:agendar() end
function View:onScreenResize() self:redesenhar() end

function View:onShow()
    UIManager:setDirty(self, "full")
end

function View:onClose()
    UIManager:close(self)
    return true
end

function View:onCloseWidget()
    UIManager:unschedule(self.tique)
    if self.ao_fechar then self.ao_fechar() end
    UIManager:setDirty(nil, "flashui")
end

return View
