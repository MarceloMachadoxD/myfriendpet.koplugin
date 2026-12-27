-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Álbum: uma família por linha; o que não foi descoberto aparece como sombra.
local Blitbuffer = require("ffi/blitbuffer")
local ButtonTable = require("ui/widget/buttontable")
local Device = require("device")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local HorizontalGroup = require("ui/widget/horizontalgroup")
local InputContainer = require("ui/widget/container/inputcontainer")
local Size = require("ui/size")
local TextWidget = require("ui/widget/textwidget")
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Widget = require("ui/widget/widget")
local Screen = Device.screen

local Mini = Widget:extend{ quadro = nil, largura = 0, lado = 0, sombra = false }

function Mini:getSize() return Geom:new{ w = self.largura, h = self.lado } end

function Mini:paintTo(bb, x, y)
    local q = self.quadro
    local e = math.max(1, math.floor(self.lado / math.max(q.w, q.h)))
    local ox, oy = x + math.floor((self.largura - q.w * e) / 2), y + self.lado - q.h * e
    for _, b in ipairs(q.blocos) do
        bb:paintRect(ox + b.x * e, oy + b.y * e, b.w * e, e, self.sombra and Blitbuffer.COLOR_GRAY or b.cor)
    end
end

local Album = InputContainer:extend{ catalogo = nil, pet = nil, pagina = 1, covers_fullscreen = true }

function Album:init()
    if Device:hasKeys() then self.key_events.Close = { { Device.input.group.Back } } end
    self:montar()
end

function Album:montar()
    local largura, altura = Screen:getWidth(), Screen:getHeight()
    self.dimen = Geom:new{ x = 0, y = 0, w = largura, h = altura }
    local total, descobertos = #self.catalogo.ids, 0
    for _, id in ipairs(self.catalogo.ids) do
        if self.pet.album[id] then descobertos = descobertos + 1 end
    end
    local titulo = TitleBar:new{
        width = largura, with_bottom_line = true, show_parent = self,
        title = string.format("Álbum  %d/%d", descobertos, total),
        close_callback = function() self:onClose() end,
    }

    local fonte = Font:getFace("cfont", 13)
    local alt_texto = TextWidget:new{ text = "Ág", face = fonte }:getSize().h
    local lado = 16 * math.max(2, math.floor(math.min(largura / 4 * 0.7, altura / 9) / 16))
    local alt_linha = lado + alt_texto + Size.padding.large
    local alt_botoes = Screen:scaleBySize(50)
    local por_pagina = math.max(1, math.floor((altura - titulo:getSize().h - alt_botoes) / alt_linha))
    local familias = self.catalogo.familias
    local paginas = math.max(1, math.ceil(#familias / por_pagina))
    self.pagina = math.min(self.pagina, paginas)

    local corpo = VerticalGroup:new{ align = "left", titulo }
    for i = (self.pagina - 1) * por_pagina + 1, math.min(#familias, self.pagina * por_pagina) do
        local familia = familias[i]
        local largura_celula = math.floor(largura / math.max(4, #familia))
        local linha = HorizontalGroup:new{ align = "top" }
        for _, id in ipairs(familia) do
            local m = self.catalogo.por_id[id]
            local visto = self.pet.album[id]
            local nome = visto and m.nome or "???"
            if id == self.pet.monstro then nome = "• " .. nome end
            local texto = TextWidget:new{ text = nome, face = fonte, bold = id == self.pet.monstro,
                max_width = largura_celula - Size.padding.small }
            local celula = VerticalGroup:new{
                align = "center",
                Mini:new{ quadro = m.poses.normal[1], largura = largura_celula, lado = lado, sombra = not visto },
                texto,
            }
            table.insert(linha, celula)
        end
        table.insert(corpo, VerticalSpan:new{ width = Size.padding.large })
        table.insert(corpo, linha)
    end

    local tela = FrameContainer:new{
        width = largura, height = altura, background = Blitbuffer.COLOR_WHITE,
        bordersize = 0, padding = 0, corpo,
    }
    if paginas > 1 then
        local usado = corpo:getSize().h
        table.insert(corpo, VerticalSpan:new{ width = math.max(0, altura - usado - alt_botoes) })
        table.insert(corpo, ButtonTable:new{
            width = largura, show_parent = self,
            buttons = { {
                { text = "Anterior", enabled = self.pagina > 1, callback = function() self:virar(-1) end },
                { text = self.pagina .. "/" .. paginas, callback = function() end },
                { text = "Próxima", enabled = self.pagina < paginas, callback = function() self:virar(1) end },
            } },
        })
        corpo:resetLayout()
    end
    self[1] = tela
end

function Album:virar(passo)
    self.pagina = self.pagina + passo
    self:montar()
    UIManager:setDirty(self, "ui")
end

function Album:onShow() UIManager:setDirty(self, "full") end
function Album:onClose()
    UIManager:close(self)
    return true
end
function Album:onCloseWidget() UIManager:setDirty(nil, "flashui") end

return Album
