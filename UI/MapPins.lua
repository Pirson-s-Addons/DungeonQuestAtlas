local _, ns = ...
local L = ns.L

-- ==========================================
-- PINES EN EL MAPA DEL MUNDO
-- ==========================================
-- Un proveedor de datos del mapa, como los de Blizzard (MapCanvasDataProviderMixin):
-- pinta todos los marcadores en el mapa que estes viendo (su zona o el
-- continente). Clic izquierdo: la flecha guia a ese. Clic derecho: quitarlo.

local TEMPLATE = "DungeonQuestAtlasPinTemplate"
local provider

-- Con un addon de mapa que pinta sus iconos en una capa propia sobre el
-- ScrollContainer (no en el lienzo), esos iconos tapan cualquier pin del lienzo, sea
-- cual sea su nivel. Cada pin pasa su dibujo y su raton a un boton de una capa nuestra
-- al mismo nivel, por encima de la suya y bajo sus barras y la flecha del jugador
-- (8800-9500). El boton sigue al pin (dos anclas: posicion y tamano con el zoom) y se
-- ve solo mientras se ve el pin.
local lift

local function Lift(pin)
    if pin.lifted or not (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("OpenMap")) then return end
    if not lift then
        local sc = WorldMapFrame.ScrollContainer
        lift = CreateFrame("Frame", nil, sc)
        lift:SetAllPoints(sc)
        lift:SetClipsChildren(true) -- como el lienzo: nada fuera del mapa
        lift:SetFrameLevel(math.min(sc:GetFrameLevel() + 8500, 8900))
    end
    local b = CreateFrame("Button", nil, lift)
    b:SetPoint("TOPLEFT", pin)
    b:SetPoint("BOTTOMRIGHT", pin)
    b:SetFrameLevel(lift:GetFrameLevel() + 1)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnEnter", function() pin:OnMouseEnter() end)
    b:SetScript("OnLeave", function() pin:OnMouseLeave() end)
    b:SetScript("OnClick", function(_, button) pin:OnMouseClickAction(button) end)
    for _, region in ipairs({ pin:GetRegions() }) do region:SetParent(b) end
    pin:HookScript("OnShow", function() b:Show() end)
    pin:HookScript("OnHide", function() b:Hide() end)
    b:SetShown(pin:IsShown())
    pin.lifted = b
end

local function ApplyFrameLevel(pin)
    MapCanvasPinMixin.ApplyFrameLevel(pin)
    Lift(pin)
end

-- El mixin lo pide la plantilla de UI/MapPins.xml por su nombre global. Se crea
-- al entrar al juego: MapCanvasPinMixin es de Blizzard_MapCanvas.
local function CreatePinMixin()
    DungeonQuestAtlasPinMixin = CreateFromMixins(MapCanvasPinMixin)
    function DungeonQuestAtlasPinMixin:OnLoad()
        self:UseFrameLevelType("PIN_FRAME_LEVEL_TOPMOST")
        self:SetScalingLimits(1, 1.0, 1.2)
    end
    DungeonQuestAtlasPinMixin.ApplyFrameLevel = ApplyFrameLevel

    function DungeonQuestAtlasPinMixin:OnAcquired(marker, x, y)
        self.marker = marker
        local size = ns.db.pinSize
        -- Donde se entrega una mision: la ? del juego, algo mas grande; el resto, la gema
        local turnIn = marker.kind == "end" and self.Gem and self.Gem.SetAtlas
            and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("QuestTurnin")
        if turnIn then
            self.Gem:SetAtlas("QuestTurnin")
            size = size * 1.3
        elseif self.Gem then
            self.Gem:SetTexture("Interface\\AddOns\\DungeonQuestAtlas\\img\\pin_dqa")
            self.Gem:SetTexCoord(0, 1, 0, 1)
        end
        self:SetSize(size, size)
        self:SetPosition(x, y)
        -- Halo solo en el recien marcado y solo unos segundos: luego, la gema sola
        local h = ns.highlight
        local left = h and h.marker == marker and h.untilTime - GetTime() or 0
        if not (self.Glow and self.Pulse) then return end
        self.Glow:SetSize(size * 1.6, size * 1.6)
        self.Glow:SetShown(left > 0)
        if left <= 0 then
            self.Pulse:Stop()
            return
        end
        self.Pulse:Play()
        if C_Timer then
            C_Timer.After(left, function()
                if self.marker == marker then
                    self.Pulse:Stop()
                    self.Glow:Hide()
                end
            end)
        end
    end

    function DungeonQuestAtlasPinMixin:OnMouseEnter()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.marker.title or "?")
        GameTooltip:AddLine(ns.ZoneName(self.marker.mapID) .. " " .. ns.FormatCoords(self.marker), 1, 1, 1)
        GameTooltip:AddLine(L.PIN_TOOLTIP, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end

    function DungeonQuestAtlasPinMixin:OnMouseLeave()
        GameTooltip:Hide()
    end

    -- Por defecto el clic derecho pasa al mapa (alejar); aqui quita el marcador
    function DungeonQuestAtlasPinMixin:ShouldMouseButtonBePassthrough()
        return false
    end
    -- AcquirePin la llama siempre y en combate es protegida (ADDON_ACTION_BLOCKED
    -- al abrir M). Ningun boton pasa al mapa, asi que no hace falta
    DungeonQuestAtlasPinMixin.SetPassThroughButtons = function() end

    -- El mapa lo llama al soltar el clic encima del pin
    function DungeonQuestAtlasPinMixin:OnMouseClickAction(button)
        if button == "RightButton" then
            ns.RemoveMarker(self.marker)
        else
            ns.SetTarget(self.marker)
        end
    end
end

local function CreateProvider()
    provider = CreateFromMixins(MapCanvasDataProviderMixin)

    function provider:RemoveAllData()
        self:GetMap():RemoveAllPinsByTemplate(TEMPLATE)
    end

    function provider:RefreshAllData()
        self:RemoveAllData()
        local mapID = self:GetMap():GetMapID()
        if not mapID then return end
        for _, marker in ipairs(ns.Markers()) do
            local x, y = ns.TranslatePoint(marker.mapID, marker.x / 100, marker.y / 100, mapID)
            if x then self:GetMap():AcquirePin(TEMPLATE, marker, x, y) end
        end
    end

    WorldMapFrame:AddDataProvider(provider)
end

-- ==========================================
-- ENTRADAS DE MAZMORRA EN EL MAPA DEL MUNDO
-- ==========================================
-- El portal de cada mazmorra en el mapa de
-- su zona y en el del continente. Clic: su plano encima del mapa del mundo
-- (UI/DungeonMap.lua); clic derecho: su pagina en la ventana del addon.
-- Las bandas con entrada (Data/Raids.lua), con el mismo portal en verde; clic, su pagina.

local ENTRANCE_TEMPLATE = "DungeonQuestAtlasEntrancePinTemplate"
local entranceProvider

local function SetPortal(texture)
    if texture.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("dungeon") then
        texture:SetAtlas("dungeon")
    else
        texture:SetTexture("Interface\\Icons\\Spell_Nature_AstralRecal")
    end
end

local function CreateEntrancePinMixin()
    DungeonQuestAtlasEntrancePinMixin = CreateFromMixins(MapCanvasPinMixin)
    local mixin = DungeonQuestAtlasEntrancePinMixin
    function mixin:OnLoad()
        self:UseFrameLevelType("PIN_FRAME_LEVEL_AREA_POI")
        self:SetScalingLimits(1, 1.0, 1.2)
        SetPortal(self.Icon)
        SetPortal(self.Highlight)
    end
    mixin.ApplyFrameLevel = ApplyFrameLevel

    function mixin:OnAcquired(d, x, y, isRaid)
        self.dungeon, self.isRaid = d, isRaid
        local size = ns.db.entranceSize -- el atlas trae aire alrededor: a 22 apenas se veia
        self:SetSize(size, size)
        for _, tex in ipairs({ self.Icon, self.Highlight }) do ns.TintPortal(tex, isRaid) end
        self:SetPosition(x, y)
        -- Estrella que late unos segundos en la entrada a la que se llega desde su plano
        local h = ns.entranceHighlight
        local left = h and h.key == d.key and h.untilTime - GetTime() or 0
        if not (self.Glow and self.Pulse) then return end
        self.Glow:SetSize(size * 2.2, size * 2.2)
        self.Glow:SetShown(left > 0)
        if left <= 0 then
            self.Pulse:Stop()
            return
        end
        self.Pulse:Play()
        if C_Timer then
            C_Timer.After(left, function()
                if self.dungeon == d then
                    self.Pulse:Stop()
                    self.Glow:Hide()
                end
            end)
        end
    end

    function mixin:OnMouseEnter()
        local d = self.dungeon
        if self.isRaid then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(ns.DungeonName(d))
            GameTooltip:AddLine((RAID or L.TAB_RAIDS) .. " · " .. L.RAID_PLAYERS:format(d.size), 1, 1, 1)
            GameTooltip:AddLine(" ")
            if ns.DungeonMaps(d) then
                GameTooltip:AddLine(L.RAID_MAP_CLICK, 0.8, 0.8, 0.8)
                GameTooltip:AddLine(L.ENTRANCE_RCLICK, 0.8, 0.8, 0.8)
            else
                GameTooltip:AddLine(L.RAID_ENTRANCE_CLICK, 0.8, 0.8, 0.8)
            end
            GameTooltip:Show()
            return
        end
        local color = ns.LevelColor(d.minLevel, d.maxLevel, UnitLevel("player"))
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(ns.DungeonName(d) .. " |c" .. color .. "(" .. d.minLevel .. "-" .. d.maxLevel .. ")|r")
        GameTooltip:AddLine(LFG_TYPE_DUNGEON or L.TAB_DUNGEONS, 1, 1, 1)
        local done, total = ns.DungeonProgress(d, UnitFactionGroup("player"))
        if total > 0 then GameTooltip:AddLine(L.PROGRESS:format(done, total), 1, 0.82, 0) end
        GameTooltip:AddLine(" ")
        if ns.DungeonMaps(d) then GameTooltip:AddLine(L.ENTRANCE_CLICK, 0.8, 0.8, 0.8) end
        GameTooltip:AddLine(L.ENTRANCE_RCLICK, 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end

    function mixin:OnMouseLeave()
        GameTooltip:Hide()
    end

    function mixin:ShouldMouseButtonBePassthrough()
        return false
    end
    mixin.SetPassThroughButtons = function() end -- protegida en combate (ver el otro pin)

    -- Sin plano (las nuevas que aun no lo tienen), el clic izquierdo tambien abre la ventana
    function mixin:OnMouseClickAction(button)
        local d = self.dungeon
        if self.isRaid and not (button == "LeftButton" and ns.DungeonMaps(d)) then
            ns.HideWorldMap()
            return ns.OpenRaid(d)
        end
        if button == "LeftButton" and ns.DungeonMaps(d) then -- mazmorras y bandas con plano
            ns.ShowDungeonOnWorldMap(d)
            return
        end
        ns.HideWorldMap() -- que se vea la ventana
        ns.OpenDungeon(d)
    end
end

-- En zonas y en continentes, segun las opciones: en el mapa de Azeroth serian demasiados
local function ShowsEntrances(mapID)
    local info = C_Map.GetMapInfo(mapID)
    local continent = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
    if not (info and info.mapType) then return false end
    if info.mapType == continent then return ns.db.mapEntrancesContinent end
    return info.mapType > continent and ns.db.mapEntrances
end

-- Si DQA pinta las entradas en ese mapa del mundo (API publica: el plugin de HandyNotes
-- de las mismas entradas no pinta las suyas donde salen las de DQA)
function ns.ShowsMapEntrances(mapID)
    return entranceProvider ~= nil and ns.db ~= nil and mapID ~= nil and ShowsEntrances(mapID) or false
end

local function CreateEntranceProvider()
    entranceProvider = CreateFromMixins(MapCanvasDataProviderMixin)

    function entranceProvider:RemoveAllData()
        self:GetMap():RemoveAllPinsByTemplate(ENTRANCE_TEMPLATE)
    end

    function entranceProvider:RefreshAllData()
        self:RemoveAllData()
        local mapID = self:GetMap():GetMapID()
        if not (mapID and ShowsEntrances(mapID)) then return end
        for _, d in ipairs(ns.Dungeons) do
            local e = ns.Entrance(d)
            local x, y
            if e then x, y = ns.TranslatePoint(e.mapID, e.x / 100, e.y / 100, mapID) end
            if x then self:GetMap():AcquirePin(ENTRANCE_TEMPLATE, d, x, y) end
        end
        for _, raid in ipairs(ns.Raids or {}) do
            -- Las bandas con varias puertas (Barrow Deeps) llevan las demas en extraEntrances
            for k, e in ipairs({ raid.entrance, unpack(raid.extraEntrances or {}) }) do
                local x, y = ns.TranslatePoint(e.mapID, e.x / 100, e.y / 100, mapID)
                if x then self:GetMap():AcquirePin(ENTRANCE_TEMPLATE, raid, x, y, true) end
            end
        end
    end

    WorldMapFrame:AddDataProvider(entranceProvider)
end

function ns.RefreshMapPins()
    if ns.UpdateMapButton then ns.UpdateMapButton() end -- las opciones tambien cambian su icono
    -- El plugin de HandyNotes de las entradas mira ShowsMapEntrances: que se repinte
    if HandyNotes and HandyNotes.SendMessage then
        pcall(HandyNotes.SendMessage, HandyNotes, "HandyNotes_NotifyUpdate", "DungeonRaidLocationsForever")
    end
    if provider and provider:GetMap() and provider:GetMap():IsShown() then provider:RefreshAllData() end
    if entranceProvider and entranceProvider:GetMap() and entranceProvider:GetMap():IsShown() then
        entranceProvider:RefreshAllData()
    end
end

-- Boton redondo del mapa del mundo: un
-- desplegable con todos los ajustes de las entradas, con el menu del juego
-- (DropdownButton + SetupMenu). Va en la columna de botones de arriba a la
-- izquierda; si otro addon trae una libreria de botones del mapa, se apila con ella para
-- no pisar su boton. Queda por debajo del plano de mazmorra (UI/DungeonMap.lua).
local ENTRANCE_SIZES = { 24, 28, 34, 40, 48, 56 }
local mapButton

function ns.UpdateMapButton()
    if not mapButton then return end
    local any = ns.db.mapEntrances or ns.db.mapEntrancesContinent
    mapButton.Icon:SetDesaturated(not any)
    mapButton.Icon:SetAlpha(any and 1 or 0.6)
end

local function Toggle(key)
    return function()
        ns.db[key] = not ns.db[key]
        ns.RefreshMapPins()
    end
end

local function SetupMenu(button)
    button:SetupMenu(function(_, root)
        root:CreateTitle(L.MAP_MENU_SHOW)
        root:CreateCheckbox(L.MAP_ENTRANCES, function() return ns.db.mapEntrances end, Toggle("mapEntrances"))
        root:CreateCheckbox(L.MAP_ENTRANCES_CONTINENT, function() return ns.db.mapEntrancesContinent end,
            Toggle("mapEntrancesContinent"))
        local sizes = root:CreateButton(L.ENTRANCE_SIZE)
        for _, size in ipairs(ENTRANCE_SIZES) do
            sizes:CreateRadio(tostring(size), function() return ns.db.entranceSize == size end, function()
                ns.db.entranceSize = size
                ns.RefreshMapPins()
            end)
        end
        root:CreateCheckbox(L.WORLD_MAP_PLAN, function() return ns.db.worldMapPlan end, function()
            ns.db.worldMapPlan = not ns.db.worldMapPlan
            ns.ApplyWorldMapPlan()
        end)
        root:CreateCheckbox(L.MAP_LOCATE, function() return ns.db.mapLocate end, Toggle("mapLocate"))
        root:CreateCheckbox(L.MAP_PARTY, function() return ns.db.mapParty end, Toggle("mapParty"))
        root:CreateDivider()
        root:CreateButton(L.MAP_MENU_OPEN, function()
            ns.HideWorldMap()
            ns.ToggleMainFrame()
        end)
        root:CreateButton(L.MAP_MENU_OPTIONS, function()
            ns.HideWorldMap()
            ns.OpenOptions()
        end)
    end)
end

-- Columna de botones de Forever: arriba a la izquierda del lienzo, de 32 en 32,
-- debajo del de los pines de seguimiento del juego
local function PlaceAlone(button)
    local below = 0
    local pinButton = WorldMapTrackingPinButtonMixin and WorldMapTrackingPinButtonMixin.OnLoad
    for _, f in ipairs(WorldMapFrame.overlayFrames or {}) do
        if pinButton and f.OnLoad == pinButton then below = below + 1 end
    end
    button:SetPoint("TOPLEFT", WorldMapFrame:GetCanvasContainer(), "TOPLEFT", 3, -32 * below)
end

local function CreateMapButton()
    DungeonQuestAtlasMapButtonMixin = {}
    function DungeonQuestAtlasMapButtonMixin:OnLoad()
        SetPortal(self.Icon)
        SetupMenu(self)
    end
    function DungeonQuestAtlasMapButtonMixin:OnEnter()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("|cffd597ffDungeon Quest Atlas|r")
        GameTooltip:AddLine(L.MAP_BUTTON_TOOLTIP, 1, 1, 1)
        GameTooltip:Show()
    end
    function DungeonQuestAtlasMapButtonMixin:OnLeave() GameTooltip:Hide() end
    function DungeonQuestAtlasMapButtonMixin:Refresh() end -- la llama la libreria de botones al cambiar de mapa

    local krowi = LibStub and LibStub("Krowi_WorldMapButtons-1.4", true)
    if krowi then
        mapButton = krowi:Add("DungeonQuestAtlasMapButtonTemplate", "DropdownButton")
    else
        mapButton = CreateFrame("DropdownButton", "DungeonQuestAtlasMapButton", WorldMapFrame,
            "DungeonQuestAtlasMapButtonTemplate")
        PlaceAlone(mapButton)
    end
    ns.UpdateMapButton()
end

-- Al abrir el mapa la primera vez: para entonces ya han cargado los demas addons
-- (si alguno trae una libreria de botones del mapa, el boton se pone en su columna)
local function MapButtonOnFirstShow()
    if mapButton or not WorldMapFrame.GetCanvasContainer then return end
    local ok, err = pcall(CreateMapButton)
    if not ok and ns.db.debug then print(ns.PREFIX .. tostring(err)) end
end

-- El mapa del mundo puede cargarse despues que el addon
local function Setup()
    if not (WorldMapFrame and MapCanvasDataProviderMixin and MapCanvasPinMixin and CreateFromMixins) then return end
    CreatePinMixin()
    CreateProvider()
    CreateEntrancePinMixin()
    CreateEntranceProvider()
    WorldMapFrame:HookScript("OnShow", MapButtonOnFirstShow)
end

function ns.SetupMapPins()
    if WorldMapFrame then
        Setup()
    elseif EventUtil and EventUtil.ContinueOnAddOnLoaded then
        EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", Setup)
    end
end
