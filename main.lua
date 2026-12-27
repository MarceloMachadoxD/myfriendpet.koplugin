-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

local ConfirmBox = require("ui/widget/confirmbox")
local DataStorage = require("datastorage")
local Device = require("device")
local Dispatcher = require("dispatcher")
local ImageWidget = require("ui/widget/imagewidget")
local InfoMessage = require("ui/widget/infomessage")
local LuaSettings = require("luasettings")
local Screensaver = require("ui/screensaver")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")
local Game = require("mfp_game")
local Monsters = require("mfp_monsters")
local Album = require("mfp_album")
local View = require("mfp_view")

-- Virar páginas mais rápido que isso não conta (evita "farmar" petiscos).
local SEGUNDOS_MIN_POR_PAGINA = 5

local PASTA_USUARIO = DataStorage:getDataDir() .. "/myfriendpet"
local CHAVE_DESCANSO = "myfriendpet_descanso"
local CHAVE_INTERVALO = "myfriendpet_intervalo" -- minutos; 0 = desligado
local CHAVE_CLASSICO = "myfriendpet_classico"
local BATERIA_MINIMA = 20 -- abaixo disso (%) o aparelho não é acordado

-- Compartilhados entre o gerenciador de arquivos e o leitor.
local config, pet, catalogo

local function classico() return G_reader_settings:isTrue(CHAVE_CLASSICO) end

-- Atualização com a tela bloqueada.
local foto      -- imagem do monstrinho enviada à tela de descanso
local despertar -- função chamada pelo despertador do aparelho
local quadro = 1

local function intervalo() return (G_reader_settings:readSetting(CHAVE_INTERVALO) or 0) * 60 end

-- Só devolve algo se a nossa foto é mesmo o que está na tela.
local function fotoNaTela()
    local tela = Screensaver.screensaver_widget
    local moldura = tela and tela[1]
    local imagem = moldura and moldura[1]
    if foto and imagem and imagem.image == foto then return tela, moldura, imagem end
end

local function agendarDespertar()
    if not despertar or not Device.wakeup_mgr or intervalo() <= 0 or not fotoNaTela() then return end
    if Device:getPowerDevice():getCapacity() < BATERIA_MINIMA then return end
    Device.wakeup_mgr:addTask(intervalo(), despertar)
    logger.info("MyFriend.PET: próximo despertar em", intervalo(), "s")
end

local function cancelarDespertar()
    if despertar and Device.wakeup_mgr then Device.wakeup_mgr:removeTasks(nil, despertar) end
end

local MyFriendPet = WidgetContainer:extend{
    name = "myfriendpet",
    is_doc_only = false,
}

-- Troca o que a tela de descanso mostraria pela "foto" do monstrinho.
-- Se algo falhar, fica a tela de descanso normal.
local function instalarDescanso(plugin)
    if Screensaver.myfriendpet then return end
    Screensaver.myfriendpet = true
    local original = Screensaver.setup
    Screensaver.setup = function(tela, ...)
        foto = nil
        original(tela, ...)
        if not tela.ui or not G_reader_settings:isTrue(CHAVE_DESCANSO) then return end
        local ok, nova = pcall(plugin.fotografar, plugin)
        if ok and nova then
            if tela.image then tela.image:free() end
            foto = nova
            tela.screensaver_type, tela.image, tela.image_file = "cover", foto, nil
            tela.screensaver_background, tela.show_message = "white", false
        elseif not ok then
            logger.warn("MyFriend.PET: tela de descanso falhou", nova)
        end
    end

    -- O aparelho acordou sozinho: redesenha, agenda o próximo e volta a dormir.
    despertar = function()
        local tela, moldura, antiga = fotoNaTela()
        if not tela then return end
        quadro = quadro + 1
        local ok, nova = pcall(plugin.fotografar, plugin)
        if ok and nova then
            moldura[1] = ImageWidget:new{ image = nova, image_disposable = true,
                width = antiga.width, height = antiga.height }
            antiga:free()
            foto = nova
            UIManager:setDirty(tela, "full")
            UIManager:forceRePaint()
        end
        logger.info("MyFriend.PET: despertou; redesenhou =", ok and nova ~= nil)
        agendarDespertar() -- não cancelar aqui: o KOReader remove a tarefa atual depois
    end
end

function MyFriendPet:verificar()
    -- verificar() devolve nil quando nada mudou; salvar() só pula o disco com false.
    self:salvar(Game.verificar(pet, catalogo, classico(), os.time()) and true or false)
end

-- Mostra (uma vez) a última evolução ou captura.
function MyFriendPet:avisar()
    if not pet or not pet.aviso then return end
    UIManager:show(InfoMessage:new{ text = pet.aviso, timeout = 8 })
    pet.aviso = nil
    self:salvar(true)
end

function MyFriendPet:abrirAlbum()
    self:recarregar()
    if self:preparar() then UIManager:show(Album:new{ catalogo = catalogo, pet = pet }) end
end

function MyFriendPet:fotografar()
    if not self:preparar() then return end
    self:verificar()
    self:salvar(true)
    return View.foto(pet, catalogo, classico(), quadro)
end

function MyFriendPet:init()
    math.randomseed(os.time()) -- o mfp_game não semeia; o sorteio usa math.random
    instalarDescanso(self)
    lfs.mkdir(PASTA_USUARIO)
    Dispatcher:registerAction("myfriendpet_abrir",
        { category = "none", event = "AbrirMyFriendPet", title = "MyFriend.PET", general = true })
    self.ui.menu:registerToMainMenu(self)
end

function MyFriendPet:recarregar()
    catalogo = Monsters.carregar({ self.path .. "/monstros", PASTA_USUARIO })
end

-- Só pula a gravação em disco quando mudou == false (ação recusada).
-- Sem argumento ou com true, grava. Falha de disco só gera aviso no log.
function MyFriendPet:salvar(mudou)
    if not pet then return end
    config:saveSetting("pet", pet)
    if mudou == false then return end
    local ok, err = pcall(function() config:flush() end)
    if not ok then logger.warn("MyFriend.PET: falha ao gravar o estado", err) end
end

-- Garante catálogo e estado carregados, com o tempo já contabilizado.
function MyFriendPet:preparar()
    if not catalogo then self:recarregar() end
    if #catalogo.ids == 0 then return false end
    if not pet then
        config = LuaSettings:open(DataStorage:getSettingsDir() .. "/myfriendpet.lua")
        pet = config:readSetting("pet")
            or Game.novo(catalogo.por_id.gotinha and "gotinha" or catalogo.iniciais[1], os.time())
    end
    Game.completar(pet, catalogo.familias)
    Game.atualizar(pet, os.time())
    return true
end

function MyFriendPet:abrir()
    self:recarregar() -- assim dá para editar desenhos sem reiniciar o KOReader
    if not self:preparar() then
        UIManager:show(InfoMessage:new{ text = "Nenhum monstrinho válido.\n"
            .. table.concat(catalogo.erros, "\n") })
        return
    end
    self:verificar()
    local tela
    tela = View:new{
        pet = pet,
        catalogo = catalogo,
        classico = classico(),
        ao_mudar = function(mudou) self:salvar(mudou) end,
        ao_album = function() self:abrirAlbum() end,
        ao_fechar = function() self:salvar(true) end,
        ao_recomecar = function()
            UIManager:close(tela)
            Game.trocar(pet, catalogo.por_id[pet.base] and pet.base or catalogo.iniciais[1], os.time())
            self:salvar(true)
            self:abrir()
        end,
    }
    UIManager:show(tela)
    if #catalogo.erros > 0 then
        UIManager:show(InfoMessage:new{
            text = "Monstrinhos com erro:\n" .. table.concat(catalogo.erros, "\n") })
    end
    self:avisar()
end

function MyFriendPet:alternarModo()
    local ligar = not classico()
    G_reader_settings:saveSetting(CHAVE_CLASSICO, ligar)
    if self:preparar() then
        Game.reiniciarCuidado(pet, os.time())
        self:salvar(true)
    end
    if ligar then
        UIManager:show(InfoMessage:new{ text = "Modo Cuidado ligado.\n\n"
            .. "A comida é à vontade. Ele evolui com o tempo, conforme o cuidado que recebe, "
            .. "e vai embora se ficar uns 4 dias sem comer." })
    end
end

function MyFriendPet:onAbrirMyFriendPet()
    self:abrir()
    return true
end

function MyFriendPet:adotar(id)
    UIManager:show(ConfirmBox:new{
        text = "Trocar para " .. catalogo.por_id[id].nome .. "?\nO atual recomeça do zero na próxima vez "
            .. "(o álbum fica).",
        ok_text = "Trocar",
        ok_callback = function()
            Game.trocar(pet, id, os.time())
            self:salvar(true)
            self:abrir()
        end,
    })
end

function MyFriendPet:menuAdocao()
    self:recarregar()
    self:preparar()
    local itens = {}
    for _, id in ipairs(catalogo.iniciais) do
        if pet and pet.album[id] then -- só famílias já descobertas
            table.insert(itens, {
                text = catalogo.por_id[id].nome,
                checked_func = function() return pet.base == id end,
                callback = function() self:adotar(id) end,
            })
        end
    end
    return itens
end

function MyFriendPet:itensIntervalo()
    local itens = {}
    for _, op in ipairs({ { 0, "Desligado" }, { 60, "A cada 1 hora" },
                          { 120, "A cada 2 horas" }, { 240, "A cada 4 horas" } }) do
        table.insert(itens, {
            text = op[2], radio = true,
            checked_func = function() return intervalo() == op[1] * 60 end,
            callback = function() G_reader_settings:saveSetting(CHAVE_INTERVALO, op[1]) end,
        })
    end
    return itens
end

function MyFriendPet:addToMainMenu(menu_items)
    menu_items.myfriendpet = {
        text = "MyFriend.PET",
        sorting_hint = "tools",
        sub_item_table = {
            { text = "Ver meu monstrinho", callback = function() self:abrir() end },
            { text = "Álbum", callback = function() self:abrirAlbum() end },
            { text = "Trocar de monstrinho", sub_item_table_func = function() return self:menuAdocao() end },
            { text = "Modo Cuidado (tempo e carinho)", checked_func = classico,
              callback = function() self:alternarModo() end },
            {
                text = "Mostrar na tela de descanso",
                enabled_func = function() return Device:supportsScreensaver() end,
                checked_func = function() return G_reader_settings:isTrue(CHAVE_DESCANSO) end,
                callback = function() G_reader_settings:flipNilOrFalse(CHAVE_DESCANSO) end,
            },
            {
                text = "Atualizar com a tela bloqueada",
                enabled_func = function()
                    return Device.wakeup_mgr ~= nil and G_reader_settings:isTrue(CHAVE_DESCANSO)
                end,
                sub_item_table = self:itensIntervalo(),
            },
            {
                text = "Como criar monstrinhos",
                keep_menu_open = true,
                callback = function()
                    UIManager:show(InfoMessage:new{ text =
                        "Coloque arquivos .txt ou .png na pasta:\n" .. PASTA_USUARIO
                        .. "\n\nO modelo está em:\n" .. self.path .. "/monstros/_modelo.txt" })
                end,
            },
        },
    }
end

-- Disparado pelo leitor a cada mudança de página.
function MyFriendPet:onPageUpdate(pagina)
    local anterior = self.pagina_anterior
    self.pagina_anterior = pagina
    if not anterior or not pagina then return end
    local passo = pagina - anterior
    if passo < 1 or passo > 2 then return end -- voltar ou saltar não conta
    local agora = os.time()
    if agora - (self.ultima_contagem or 0) < SEGUNDOS_MIN_POR_PAGINA then return end
    self.ultima_contagem = agora
    if not self:preparar() then return end
    local ganhou = Game.lerPagina(pet)
    self:salvar(ganhou and true or false)
    self:verificar()
    self:avisar()
end

function MyFriendPet:onFlushSettings() self:salvar(true) end
function MyFriendPet:onSuspend()
    self:salvar(true)
    cancelarDespertar()
    agendarDespertar()
end
function MyFriendPet:onResume() cancelarDespertar() end
function MyFriendPet:onCloseDocument() self:salvar(true) end

return MyFriendPet
