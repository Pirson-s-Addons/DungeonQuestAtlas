local _, ns = ...
local L = ns.L

-- ==========================================
-- FLECHA DE GUIA Y PIN DEL MINIMAPA
-- ==========================================
-- La flecha apunta al marcador objetivo segun hacia donde miras, con su nombre
-- y la distancia; al llegar, el marcador se quita solo. Arrastrar para moverla,
-- clic derecho para quitar el marcador. Solo se actualiza mientras se ve.
-- Clic izquierdo, si el marcador es un PNJ: lo selecciona y le pone una
-- estrella (/targetexact + /tm). Un
-- InsecureActionButtonTemplate hace la accion con el clic del jugador, fuera de
-- combate, sin volver protegida la flecha (se puede mover y ocultar en combate).
-- Arte propio (img/): la flecha 3D y el marcador (los mismos que Azeroth AI).

local INTERVAL = 0.05
local TWO_PI = 2 * math.pi
-- img/arrow_dqa: hoja de 1024x1024 con la flecha 3D ya renderizada desde FRAMES
-- angulos (9 columnas x 12 filas de 112x84, sentido antihorario desde "recto"; la
-- misma que Azeroth AI). Girar una sola imagen aplastaria la perspectiva: se
-- elige el fotograma del angulo.
local SHEET, COLUMNS, CELL_W, CELL_H, FRAMES = 1024, 9, 112, 84, 108

local function SetDirection(image, angle)
    local cell = math.floor(angle / TWO_PI * FRAMES + 0.5) % FRAMES
    local column, row = cell % COLUMNS, math.floor(cell / COLUMNS)
    image:SetTexCoord(column * CELL_W / SHEET, (column + 1) * CELL_W / SHEET,
        row * CELL_H / SHEET, (row + 1) * CELL_H / SHEET)
end
-- Marca de banda para el PNJ (1 = estrella). "!" no la quita si ya la tiene.
local RAID_MARK = 1

local arrow, minimapPin, elapsedSum = nil, nil, 0
local nameAt = 0 -- ultima vez que se pidio el nombre del PNJ al cliente
local shown = {} -- el retrato: { npcID, ready, triedAt }
-- Tarjeta: retrato (solo si es un PNJ), textos y flecha, en una fila
local HEIGHT, PAD, ART_W, ART_H = 64, 7, 64, 48
local MIN_TEXT, MAX_TEXT = 90, 260
local CARD = { 13 / 255, 10 / 255, 8 / 255 } -- el mismo color que las esquinas de img/portrait_ring
local FACE, RETRY = 50, 2 -- lado del retrato; cada cuanto se vuelve a pedir un modelo que no llega

-- Retrato 3D del PNJ, siempre que el marcador lo sea: los de Classic por su displayID
-- (ns.NpcDisplays), los nuevos de Forever por su npcID. Mientras el juego no lo tiene, un "?".
local function UpdateFace(face, npcID)
    face:SetShown(npcID ~= nil)
    if not npcID then return end
    local model = face.model
    if shown.npcID ~= npcID then
        shown = { npcID = npcID }
        model:ClearModel()
        face.unknown:Show()
    end
    if shown.ready or (shown.triedAt and GetTime() - shown.triedAt < RETRY) then return end
    shown.triedAt = GetTime()
    local display = ns.NpcDisplays[npcID]
    if display then pcall(model.SetDisplayInfo, model, display) else pcall(model.SetCreature, model, npcID) end
end

-- "Ve a <zona>" si no estas en el mapa del marcador (ni dentro de el)
local function Destination(target)
    if not target.mapID or not C_Map.GetBestMapForUnit then return end
    local mapID = C_Map.GetBestMapForUnit("player")
    while mapID and mapID > 0 do
        if mapID == target.mapID then return end
        local info = C_Map.GetMapInfo(mapID)
        mapID = info and info.parentMapID
    end
    local info = C_Map.GetMapInfo(target.mapID)
    return info and info.name and L.ARROW_GET_TO:format(info.name)
end

-- Pin en el borde si el marcador queda fuera del minimapa
local function UpdateMinimapPin(dx, dy)
    local radius = C_Minimap and C_Minimap.GetViewRadius and C_Minimap.GetViewRadius()
    if not radius or radius <= 0 then
        minimapPin:Hide()
        return
    end
    local sx, sy = dx, -dy -- este, norte
    if GetCVar("rotateMinimap") == "1" then
        local a = -(GetPlayerFacing() or 0)
        sx, sy = sx * math.cos(a) - sy * math.sin(a), sx * math.sin(a) + sy * math.cos(a)
    end
    local half = Minimap:GetWidth() / 2
    local px, py = sx / radius * half, sy / radius * half
    local len, limit = math.sqrt(px * px + py * py), half - 6
    local edge = len > limit
    if edge then px, py = px * limit / len, py * limit / len end
    minimapPin:SetAlpha(edge and 0.6 or 1)
    minimapPin:ClearAllPoints()
    minimapPin:SetPoint("CENTER", Minimap, "CENTER", px, py)
    minimapPin:Show()
end

-- Textos alineados y centrados en alto, y el ancho justo para el mas largo (de 10 en 10, para
-- que no baile al cambiar la distancia)
local function Layout(self)
    local lines, width, height = { self.title, self.distance, self.dest }, MIN_TEXT, 0
    for i, line in ipairs(lines) do
        local has = (line:GetText() or "") ~= ""
        line:SetShown(has)
        if has then
            width = math.max(width, line:GetUnboundedStringWidth())
            height = height + line:GetStringHeight() + (i > 1 and 3 or 0)
        end
    end
    width = math.min(MAX_TEXT, math.ceil(width / 10) * 10)
    local left = PAD + (self.face:IsShown() and FACE + 9 or 4)
    local y = (HEIGHT - height) / 2
    for _, line in ipairs(lines) do
        if line:IsShown() then
            line:ClearAllPoints()
            line:SetPoint("TOPLEFT", left, -y)
            line:SetWidth(width)
            y = y + line:GetStringHeight() + 3
        end
    end
    self:SetWidth(left + width + 6 + ART_W + PAD)
end

local function Update(self, elapsed)
    elapsedSum = elapsedSum + elapsed
    if elapsedSum < INTERVAL then return end
    elapsedSum = 0

    local target = ns.Target()
    if not target then
        self:Hide()
        return
    end
    local dx, dy, distance = ns.NavigationVector(target)
    if ns.CheckArrival(target, distance) then return end

    -- Nombre del PNJ en el idioma del cliente: si al marcarlo aun no lo tenia
    -- en cache, llega luego (se pide cada segundo). /targetexact lo necesita.
    if target.npcID and GetTime() - nameAt > 1 then
        nameAt = GetTime()
        target.title = ns.PlaceName({ npcID = target.npcID, name = target.title })
    end
    -- El macro del clic izquierdo (flecha y retrato): solo cambia al cambiar de objetivo o de nombre
    local npc = target.npcID and target.title
    if self.npc ~= npc and not InCombatLockdown() then
        self.npc = npc
        for _, b in ipairs({ self, self.face }) do
            b:SetAttribute("type1", npc and "macro" or nil)
            b:SetAttribute("macrotext1", npc and ("/targetexact %s\n/tm !%d"):format(npc, RAID_MARK) or nil)
        end
    end
    UpdateFace(self.face, target.npcID)

    self.title:SetText(target.title or "")
    if not distance then
        -- En otro continente, a dónde hay que ir; dentro de una instancia no hay guía
        local inside = IsInInstance and IsInInstance()
        self.distance:SetText(inside and L.NO_GUIDANCE or L.ARROW_GET_TO:format(ns.ZoneName(target.mapID)))
        self.dest:SetText(inside and "" or ns.ZoneName(ns.ContinentOf(target.mapID)))
        Layout(self)
        self.image:SetAlpha(0.3)
        minimapPin:Hide()
        return
    end
    local yards = L.YARDS:format(math.floor(distance + 0.5))
    self.distance:SetText(target.under and (yards .. " · " .. L.UNDERGROUND) or yards)
    self.dest:SetText(Destination(target) or "")
    Layout(self)
    local angle = ns.ArrowAngle(dx, dy)
    self.image:SetAlpha(angle and 1 or 0.3)
    if angle then SetDirection(self.image, angle) end
    UpdateMinimapPin(dx, dy)
end

local function SavePosition()
    local point, _, relPoint, x, y = arrow:GetPoint()
    local pos = ns.db.arrow
    pos.point, pos.relPoint, pos.x, pos.y = point, relPoint, x, y
end

-- Lo que comparten la flecha y el retrato: arrastrar, clic izquierdo (macro) y derecho (quitar)
local function SetupClicks(button)
    button:EnableMouse(true)
    button:RegisterForDrag("LeftButton")
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:SetAttribute("useOnKeyDown", false)
    button:SetScript("OnDragStart", function() arrow:StartMoving() end)
    button:SetScript("OnDragStop", function()
        arrow:StopMovingOrSizing()
        SavePosition()
    end)
    -- PostClick: el OnClick es el de la plantilla, que lanza el macro
    button:SetScript("PostClick", function(_, click)
        local target = click == "RightButton" and ns.Target()
        if target then ns.RemoveMarker(target) end
    end)
    ns.AddTooltip(button, L.ARROW_TOOLTIP)
end

-- Retrato redondo: la cabeza del PNJ en 3D bajo el aro dorado, y la estrella que le pone el clic
local function CreateFace()
    local face = CreateFrame("Button", nil, arrow, "InsecureActionButtonTemplate")
    face:SetSize(FACE, FACE)
    face:SetPoint("LEFT", PAD, 0)
    SetupClicks(face)
    local back = face:CreateTexture(nil, "BACKGROUND")
    back:SetPoint("TOPLEFT", 2, -2)
    back:SetPoint("BOTTOMRIGHT", -2, 2)
    back:SetColorTexture(0.16, 0.13, 0.10, 1)
    face.unknown = face:CreateTexture(nil, "ARTWORK")
    face.unknown:SetPoint("TOPLEFT", 2, -2)
    face.unknown:SetPoint("BOTTOMRIGHT", -2, 2)
    face.unknown:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    local model = CreateFrame("PlayerModel", nil, face)
    model:SetPoint("TOPLEFT", 2, -2)
    model:SetPoint("BOTTOMRIGHT", -2, 2)
    model:EnableMouse(false) -- el clic es del boton
    model:SetScript("OnModelLoaded", function(self)
        shown.ready = true
        face.unknown:Hide()
        self:SetPortraitZoom(1)
    end)
    model:SetScript("OnHide", function() shown = {} end) -- al volver a salir, se carga otra vez
    face.model = model
    local top = CreateFrame("Frame", nil, face) -- por encima del modelo
    top:SetAllPoints()
    top:SetFrameLevel(model:GetFrameLevel() + 2)
    local ring = top:CreateTexture(nil, "ARTWORK")
    ring:SetAllPoints()
    ring:SetTexture(ns.IMG .. "portrait_ring")
    local star = top:CreateTexture(nil, "OVERLAY")
    star:SetSize(16, 16)
    star:SetPoint("BOTTOMRIGHT", 1, -1)
    star:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. RAID_MARK)
    -- Con el raton encima, el retrato se aclara
    local light = top:CreateTexture(nil, "BACKGROUND")
    light:SetPoint("TOPLEFT", 2, -2)
    light:SetPoint("BOTTOMRIGHT", -2, 2)
    light:SetColorTexture(1, 0.85, 0.5, 0.16)
    light:Hide()
    face:HookScript("OnEnter", function() light:Show() end)
    face:HookScript("OnLeave", function() light:Hide() end)
    face:Hide()
    return face
end

local function CreateArrow()
    arrow = CreateFrame("Button", "DungeonQuestAtlasArrow", UIParent, "InsecureActionButtonTemplate,BackdropTemplate")
    arrow:SetSize(220, HEIGHT)
    local pos = ns.db.arrow
    arrow:SetPoint(pos.point or "TOP", UIParent, pos.relPoint or "TOP", pos.x or 0, pos.y or -140)
    arrow:SetClampedToScreen(true)
    arrow:SetMovable(true)
    SetupClicks(arrow)

    arrow.image = arrow:CreateTexture(nil, "ARTWORK")
    arrow.image:SetSize(ART_W, ART_H)
    arrow.image:SetPoint("RIGHT", -PAD, 0)
    arrow.image:SetTexture(ns.IMG .. "arrow_dqa")
    SetDirection(arrow.image, 0)

    arrow:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    arrow:SetBackdropColor(CARD[1], CARD[2], CARD[3], 1)
    arrow:SetBackdropBorderColor(0.72, 0.57, 0.28, 1)
    local function Line(font)
        local line = arrow:CreateFontString(nil, "OVERLAY", font)
        line:SetJustifyH("LEFT")
        line:SetWordWrap(false)
        return line
    end
    arrow.title, arrow.distance, arrow.dest = Line("GameFontNormal"), Line("GameFontHighlight"), Line("GameFontHighlightSmall")
    arrow.dest:SetTextColor(0.6, 0.85, 1)
    arrow.face = CreateFace()
    arrow:SetScript("OnUpdate", Update)

    minimapPin = CreateFrame("Frame", nil, Minimap)
    minimapPin:SetSize(ns.db.pinSize, ns.db.pinSize)
    minimapPin:SetFrameLevel(Minimap:GetFrameLevel() + 5)
    local gem = minimapPin:CreateTexture(nil, "ARTWORK")
    gem:SetAllPoints()
    gem:SetTexture(ns.IMG .. "pin_dqa")
    minimapPin:Hide()
end

-- Opcion "Tamano del marcador": minimapa y mapa del mundo
function ns.ApplyPinSize()
    if minimapPin then minimapPin:SetSize(ns.db.pinSize, ns.db.pinSize) end
    if ns.RefreshMapPins then ns.RefreshMapPins() end
end

-- Al anadir, quitar o cambiar el objetivo
function ns.OnMarkersChanged()
    if not arrow then CreateArrow() end
    local target = ns.Target()
    arrow:SetShown(target ~= nil)
    if not target then minimapPin:Hide() end
    elapsedSum = INTERVAL -- que se actualice ya
    if ns.RefreshMapPins then ns.RefreshMapPins() end
    ns.UpdateGuideBar() -- la barra al pie de la ventana
end
