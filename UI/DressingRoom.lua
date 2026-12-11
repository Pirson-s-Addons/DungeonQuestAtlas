local _, ns = ...
local L = ns.L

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

local W, H = 340, 500
local PIECE = 34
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

-- ------------------------------------------
-- Ventana
-- ------------------------------------------

local function Refresh()
    local model = win.model
    Wear(model)
    for i, p in ipairs(win.pieces) do
        local id = model.ids[i]
        p:SetShown(id ~= nil)
        if id then
            ns.SetTierPiece(p, {}, i, id, {}) -- sin lineas de origen: aqui solo se prueba
            p.icon:SetDesaturated(model.off[id] == true)
            p:SetAlpha(model.off[id] and 0.45 or 1)
        end
    end
end

local function CreateWindow()
    win = CreateFrame("Frame", "DungeonQuestAtlasDressingRoom", UIParent, "PortraitFrameTemplate")
    win:Hide()
    win:SetSize(W, H)
    win:SetFrameStrata("DIALOG") -- encima de la ventana principal (tambien DIALOG)
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    tinsert(UISpecialFrames, "DungeonQuestAtlasDressingRoom")
    ns.GamepadNavFor(DungeonQuestAtlasDressingRoom) -- con mando, sus botones son de la ventana
    if win.SetPortraitToAsset then win:SetPortraitToAsset(ns.LOGO) end

    local bg = win:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetPoint("TOPLEFT", 8, -60)
    bg:SetPoint("BOTTOMRIGHT", -8, 112)
    bg:SetColorTexture(0.05, 0.04, 0.03, 1)

    local model = CreateDressModel(win)
    model:SetAllPoints(bg)
    model.facing, model.zoom = 0, 0
    model:SetFacing(0)
    model:EnableMouseWheel(true)
    model:SetScript("OnMouseWheel", function(self, delta)
        self.zoom = math.max(0, math.min(0.8, self.zoom + delta * 0.1))
        self:SetPortraitZoom(self.zoom)
    end)
    model:EnableMouse(true)
    model:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
    model:SetScript("OnMouseUp", function(self) self.dragX = nil end)
    model:SetScript("OnUpdate", function(self)
        if not self.dragX then return end
        local x = GetCursorPosition()
        self.facing = self.facing + (x - self.dragX) / 80
        self:SetFacing(self.facing)
        self.dragX = x
    end)
    win.model = model

    local hint = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOP", bg, "TOP", 0, -6)
    hint:SetWidth(W - 40)
    hint:SetText(L.TRYON_HINT)

    -- Piezas del conjunto: clic, se quita o se pone
    win.pieces = {}
    for i = 1, 8 do
        local p = ns.CreateTierPiece(win)
        p:SetSize(PIECE, PIECE)
        p:SetPoint("BOTTOMLEFT", 14 + (i - 1) * (PIECE + 5), 66)
        p:SetScript("OnClick", function(self)
            if IsModifiedClick() then
                local link = Link(self.itemID)
                if HandleModifiedItemClick then HandleModifiedItemClick(link) end
                return
            end
            model.off[self.itemID] = not model.off[self.itemID] or nil
            Refresh()
        end)
        win.pieces[i] = p
    end

    local function Button(text, tip, onClick)
        local b = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
        b:SetSize(100, 24)
        b:SetText(text)
        b:SetScript("OnClick", onClick)
        ns.AddTooltip(b, tip)
        return b
    end
    -- Cada boton cambia algo que se ve: un conjunto entero tapa toda la armadura, asi que
    -- "conjunto con o sin tu equipo debajo" se veia igual. Desvestir: nada puesto (clic en las
    -- piezas para ponerlas una a una); Mi equipo: el tuyo sin el conjunto; Todas: el conjunto.
    local function AllOff()
        local off = {}
        for _, id in ipairs(model.ids) do off[id] = true end
        return off
    end
    local undress = Button(L.TRYON_UNDRESS, L.TRYON_UNDRESS_TIP, function()
        model.naked, model.off = true, AllOff()
        Refresh()
    end)
    undress:SetPoint("BOTTOMLEFT", 14, 22)
    local mine = Button(L.TRYON_MINE, L.TRYON_MINE_TIP, function()
        model.naked, model.off = false, AllOff()
        Refresh()
    end)
    mine:SetPoint("LEFT", undress, "RIGHT", 8, 0)
    local all = Button(L.TRYON_ALL, L.TRYON_ALL_TIP, function() model.off = {}; Refresh() end)
    all:SetPoint("LEFT", mine, "RIGHT", 8, 0)
    win.undress, win.mine, win.all = undress, mine, all
end

-- ids: hasta 8 objetos; title: lo que dice la ventana
function ns.TryOnItems(ids, title)
    if not win then CreateWindow() end
    if preview then preview:Hide() end
    if win.SetTitle then win:SetTitle(title or L.TRYON_TITLE) end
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
    -- El marco de los tooltips del juego; sin la plantilla, una caja oscura
    local ok, f = pcall(CreateFrame, "Frame", "DungeonQuestAtlasTryOnPreview", UIParent, "TooltipBackdropTemplate")
    if not ok then f = CreateFrame("Frame", "DungeonQuestAtlasTryOnPreview", UIParent) end
    f:Hide()
    f:SetSize(PREVIEW_W, PREVIEW_H)
    f:SetFrameStrata("TOOLTIP")
    f:SetClampedToScreen(true)
    if not ok then
        local bg = f:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.04, 0.03, 0.02, 0.95)
    end
    f.title = f:CreateFontString(nil, "OVERLAY", "GameTooltipHeaderText")
    f.title:SetPoint("TOPLEFT", 10, -10)
    f.title:SetPoint("TOPRIGHT", -10, -10)
    f.title:SetJustifyH("LEFT")
    f.title:SetWordWrap(false)
    f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.hint:SetPoint("BOTTOMLEFT", 10, 9)
    f.hint:SetPoint("BOTTOMRIGHT", -10, 9)
    f.hint:SetJustifyH("LEFT")
    f.hint:SetText(L.TRYON_TIP)
    local model = CreateDressModel(f)
    model:SetPoint("TOPLEFT", 6, -30)
    model:SetPoint("BOTTOMRIGHT", -6, 36)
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

-- Boton "Probar" para las filas de conjunto (quien lo crea lo coloca): clic, el
-- probador; raton encima, la vista previa
function ns.CreateTryOnButton(parent)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(76, 20)
    b:SetText(L.TRYON)
    b:SetScript("OnClick", function(self)
        if self.ids then ns.TryOnItems(self.ids, self.title) end
    end)
    b:SetScript("OnEnter", function(self) ns.ShowTryOnPreview(self, self.ids, self.title) end)
    b:SetScript("OnLeave", ns.HideTryOnPreview)
    return b
end
