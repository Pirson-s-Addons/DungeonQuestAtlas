local _, ns = ...
local L, K = ns.L, ns.Kit

-- ==========================================
-- PROBADOR
-- ==========================================
-- Ventana propia con tu personaje en 3D (DressUpModel, el modelo del probador del juego)
-- y un conjunto puesto encima de lo que llevas. Abajo, sus piezas: clic en una la quita o
-- la vuelve a poner. "Desvestir": nada puesto; "Mi equipo": lo que llevas, sin el conjunto;
-- "Todas": el conjunto entero. Arrastrar gira el modelo y la rueda acerca. Nada protegido: tambien en combate.
-- ns.TryOnItems(ids, titulo) lo abre (botones "Probar" de UI/TierSets.lua y UI/PvP.lua).
-- Raton encima de "Probar": una vista previa como un tooltip, con el conjunto puesto y el
-- personaje quieto, de frente (ns.ShowTryOnPreview).

local PREVIEW_W, PREVIEW_H = 230, 300
local win, preview

local function Link(id)
    local get = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
    return select(2, get(id)) or ("item:" .. id)
end

-- Tu equipo, ranura a ranura (las que se ven en el modelo). Dress() no sirve: con el vestido
-- automatico apagado deja el modelo desnudo (visto en el juego con "Mi equipo").
local GEAR = { 1, 3, 4, 5, 6, 7, 8, 9, 10, 15, 19 } -- cabeza a manos, capa y tabardo
local HANDS = { [16] = "MAINHANDSLOT", [17] = "SECONDARYHANDSLOT", [18] = "RANGEDSLOT" }

local function WearMyGear(model)
    if not GetInventoryItemLink then return end
    for _, slot in ipairs(GEAR) do
        local link = GetInventoryItemLink("player", slot)
        if link then pcall(model.TryOn, model, link) end
    end
    for slot, hand in pairs(HANDS) do
        local link = GetInventoryItemLink("player", slot)
        if link then pcall(model.TryOn, model, link, hand) end
    end
end

-- Viste un modelo con lo suyo: model.ids (las piezas), model.off (las quitadas) y
-- model.naked (sin tu equipo debajo). Desnudo, encima tu equipo (si no naked) y encima las
-- piezas del conjunto: asi se combinan pieza a pieza. Undress recarga el modelo y lanza
-- OnModelLoaded en el acto, que vuelve aqui: el cerrojo evita el bucle (desbordaba la pila).
local applying, waitLoad = {}, {} -- por modelo (fuera del marco: no se pisan con sus campos)
local function Wear(model)
    if applying[model] then return end
    applying[model] = true
    pcall(model.Undress, model)
    if not model.naked then WearMyGear(model) end
    for _, id in ipairs(model.ids) do
        -- model.hand[id]: la mano de un arma (Probador de la seccion: "SECONDARYHANDSLOT")
        if not model.off[id] then pcall(model.TryOn, model, Link(id), model.hand and model.hand[id]) end
    end
    applying[model] = nil
end

-- Tu personaje. Carga despues de SetUnit: se viste otra vez al llegar, una sola vez
-- (vestirlo con cada OnModelLoaded seria un bucle).
local function CreateDressModel(parent)
    local model = CreateFrame("DressUpModel", nil, parent)
    model.ids, model.off, model.naked = {}, {}, false
    if model.SetAutoDress then model:SetAutoDress(false) end
    model:SetScript("OnModelLoaded", function(self)
        if waitLoad[self] and self:IsVisible() then
            waitLoad[self] = nil
            Wear(self)
        end
    end)
    function model:Load(ids)
        self.ids, self.off = {}, {}
        for i = 1, math.min(8, #ids) do
            self.ids[i] = ids[i]
            -- Solo las que el juego no tiene: cada respuesta refresca la ventana de DQA
            -- (ITEM_DATA_LOAD_RESULT), y pedirlas todas cada vez hacia parpadear la vista previa
            local cached = C_Item and C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(ids[i])
            if not cached and C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(ids[i]) end
        end
        waitLoad[self] = true
        self:SetUnit("player") -- quien carga lo viste despues (Wear)
    end
    -- Las piezas que el juego aun no tenia: se prueba esa sola al llegar (vestir entero
    -- recarga el modelo, y con cada pieza que llegaba parecia reiniciarse en bucle)
    model:RegisterEvent("ITEM_DATA_LOAD_RESULT")
    model:SetScript("OnEvent", function(self, _, id)
        if self:IsVisible() and tContains(self.ids, id) and not self.off[id] then pcall(self.TryOn, self, Link(id)) end
    end)
    return model
end

-- Para la seccion Probador (UI/Wardrobe.lua): el mismo modelo y su forma de vestirlo
ns.CreateDressModel, ns.WearModel = CreateDressModel, Wear

-- El personaje en la sala de su clase (la del probador del juego), con marco de bronce
function ns.CreateDressStage(parent)
    local stage = K.Well(parent)
    local art = "dressingroom-background-" .. (select(2, UnitClass("player")) or "WARRIOR"):lower()
    stage.back:SetAlpha(0)
    stage.room = stage:CreateTexture(nil, "BACKGROUND", nil, -2)
    stage.room:SetAllPoints()
    stage:HookScript("OnSizeChanged", function(self, w, h) K.Crop(self.room, art, w, h) end)
    local model = CreateDressModel(stage)
    model:SetPoint("TOPLEFT", 2, -2)
    model:SetPoint("BOTTOMRIGHT", -2, 2)
    model.hand, model.facing, model.zoom = {}, 0, 0
    model:EnableMouse(true)
    model:EnableMouseWheel(true)
    model:SetScript("OnMouseWheel", function(self, delta)
        self.zoom = math.max(0, math.min(0.8, self.zoom + delta * 0.1))
        self:SetPortraitZoom(self.zoom)
    end)
    model:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
    model:SetScript("OnMouseUp", function(self) self.dragX = nil end)
    function model:padTurn(dx) -- también con mando (UI/GamepadNav.lua)
        self.facing = self.facing + dx
        self:SetFacing(self.facing)
    end
    model:SetScript("OnUpdate", function(self)
        if not self.dragX then return end
        local x = GetCursorPosition()
        self:padTurn((x - self.dragX) / 80)
        self.dragX = x
    end)
    ns.AddTooltip(model, L.WR_MODEL_TIP)
    stage.model = model
    return stage
end

-- ------------------------------------------
-- Ventana
-- ------------------------------------------
local function Refresh()
    local model = win.model
    Wear(model)
    for i, p in ipairs(win.pieces) do
        local id = model.ids[i]
        p:SetShown(id ~= nil)
        if id then p:Set(id, not model.off[id], nil, p.click) end
    end
end

local function CreateWindow()
    local root
    win, root = K.Window("DungeonQuestAtlasDressingRoom", 372, 540)
    K.Sheet(root)
    local stage = ns.CreateDressStage(root)
    stage:SetPoint("TOPLEFT", 18, -36)
    stage:SetPoint("BOTTOMRIGHT", -18, 132)
    local model = stage.model
    win.model = model

    -- Piezas del conjunto: clic, se quita o se pone
    win.pieces = {}
    for i = 1, 8 do
        local p = ns.IconButton(root, 35)
        p:SetPoint("BOTTOMLEFT", 17 + (i - 1) * 41, 86)
        p.click = function(id) model.off[id] = not model.off[id] or nil; Refresh() end
        win.pieces[i] = p
    end
    local hint = K.Text(root, 12, "text")
    hint:SetPoint("BOTTOMLEFT", 18, 48)
    hint:SetWidth(320)
    hint:SetMaxLines(2)
    hint:SetText(L.TRYON_HINT)

    -- Desvestir: nada puesto (clic en las piezas para ponerlas una a una); Mi equipo: el tuyo sin el conjunto; Todas: el
    -- conjunto. Un conjunto entero tapa toda la armadura: "con o sin tu equipo debajo" se veía igual
    local function AllOff()
        local off = {}
        for _, id in ipairs(model.ids) do off[id] = true end
        return off
    end
    local function Button(text, tip, run)
        local b = K.Button(root, nil, text, function() run(); Refresh() end)
        K.Tip(b, tip)
        return b
    end
    win.undress = Button(L.TRYON_UNDRESS, L.TRYON_UNDRESS_TIP, function() model.naked, model.off = true, AllOff() end)
    win.undress:SetPoint("BOTTOMLEFT", 17, 13)
    win.mine = Button(L.TRYON_MINE, L.TRYON_MINE_TIP, function() model.naked, model.off = false, AllOff() end)
    win.mine:SetPoint("LEFT", win.undress, "RIGHT", 8, 0)
    win.all = Button(L.TRYON_ALL, L.TRYON_ALL_TIP, function() model.off = {} end)
    win.all:SetPoint("LEFT", win.mine, "RIGHT", 8, 0)
end

-- ids: hasta 8 objetos; title: lo que dice la ventana
function ns.TryOnItems(ids, title)
    if not win or win.stale then CreateWindow() end
    if preview then preview:Hide() end
    win:SetTitleText(title or L.TRYON_TITLE)
    if not win:IsShown() then
        win:ClearAllPoints()
        local main = DungeonQuestAtlasFrame
        if main and main:IsShown() then
            win:SetPoint("TOPLEFT", main, "TOPRIGHT", 6, 0)
        else
            win:SetPoint("CENTER")
        end
        win:Show()
    end
    win.model:Load(ids)
    Refresh()
end

-- ------------------------------------------
-- Vista previa (raton encima de "Probar")
-- ------------------------------------------

local function CreatePreview()
    local f = CreateFrame("Frame", "DungeonQuestAtlasTryOnPreview", UIParent)
    f:Hide()
    f:SetSize(PREVIEW_W, PREVIEW_H)
    f:SetFrameStrata("TOOLTIP")
    f:SetClampedToScreen(true)
    local stage = K.Well(f)
    stage:SetAllPoints()
    local model = CreateDressModel(stage)
    model:SetPoint("TOPLEFT", 6, -30)
    model:SetPoint("BOTTOMRIGHT", -6, 46)
    local text = CreateFrame("Frame", nil, stage)
    text:SetAllPoints()
    text:SetFrameLevel(model:GetFrameLevel() + 2)
    f.title = K.Line1(text, 13, "gold")
    f.title:SetPoint("TOPLEFT", 10, -10)
    f.title:SetPoint("TOPRIGHT", -10, -10)
    f.hint = K.Text(text, 11, "soft")
    f.hint:SetPoint("BOTTOMLEFT", 10, 9)
    f.hint:SetPoint("BOTTOMRIGHT", -10, 9)
    f.hint:SetText(L.TRYON_TIP)
    f.model = model
    -- Se va cuando el boton deja de verse o el raton sale de el (no con OnHide del boton:
    -- la lista lo esconde y lo vuelve a ensenar al refrescarse). Elegido con mando, el raton
    -- no esta encima: se va con el OnLeave que lanza UI/GamepadNav.lua.
    f:SetScript("OnUpdate", function(self)
        local owner = self.owner
        if not (owner and owner:IsVisible() and (self.byPad or owner:IsMouseOver())) then self:Hide() end
    end)
    return f
end

function ns.ShowTryOnPreview(owner, ids, title)
    if not (ids and #ids > 0) then return end
    preview = preview or CreatePreview()
    -- El mismo conjunto ya a la vista (la lista se rehace y vuelve a lanzar OnEnter): se deja
    local key = table.concat(ids, ",")
    preview.byPad = not owner:IsMouseOver()
    if preview:IsShown() and preview.key == key then
        preview.owner = owner
        return
    end
    preview.key, preview.owner = key, owner
    preview.title:SetText(title or L.TRYON_TITLE)
    preview:ClearAllPoints()
    preview:SetPoint("BOTTOMLEFT", owner, "TOPRIGHT", 4, 0)
    preview:Show()
    preview.model:Load(ids)
    preview.model:SetFacing(0) -- quieto y de frente
    Wear(preview.model)
end

function ns.HideTryOnPreview()
    if preview then preview:Hide() end
end
