local addonName, ns = ...
local L = ns.L

-- ==========================================
-- MAPAS DE MAZMORRA
-- ==========================================
-- Los planos de Data/Maps.lua (mapas de Blizzard de WoW Classic; WoW Forever
-- no trae mapas de mazmorra), en la pestana Mapa de cada mazmorra (UI/PlacePage.lua,
-- con su leyenda) y, dentro de la mazmorra, en el mapa del
-- mundo (M), con la cara de cada jefe. Al pulsar un jefe se abre su botin. La entrada
-- y las escaleras llevan los iconos del mapa del juego; pulsar una escalera lleva a su
-- planta.

local ART = "Interface\\AddOns\\" .. addonName .. "\\Art\\Maps\\"
ns.MAP_CREDIT_URL = "https://sreyesmaps.com/"
local MAP_W, MAP_H = 1002, 668 -- lo que se ve de las 4x3 piezas de 256
local PIN = 24                 -- la cara; con el aro, la chincheta mide ~1,5 veces
local PLAYER = 26              -- tu flecha en el plano (Core/Locator.lua)
local MAX_ZOOM, ZOOM_STEP = 4, 1.25 -- rueda del raton: zoom hacia el cursor

-- Planos de una mazmorra (o nil)
function ns.DungeonMaps(d)
    return d and ns.Maps[d.key]
end

-- Planta en la que esta la chincheta de un jefe (por su posicion en ns.Bosses), o nil
function ns.BossFloor(d, bossIndex)
    for f, floor in ipairs(ns.DungeonMaps(d) or {}) do
        for _, p in ipairs(floor.pins) do
            if p[1] == bossIndex then return f end
        end
    end
end

local FLOOR_BUTTON_W, FLOOR_BUTTON_H = 96, 22 -- botones de planta
local FLOOR_PAD, FLOOR_GAP = 7, 3              -- margen de su placa y hueco entre botones

-- Chincheta de jefe: su cara recortada en circulo dentro de un aro, como los
-- botones del minimapa (medidas de LibDBIcon: aro de 53 con el hueco de 20 en
-- 7,-5; aqui escaladas a PIN)
-- Estrella dorada que late detras de una marca o una cara. Devuelve su animacion.
local function CreateFocusStar(holder, size)
    local star = holder:CreateTexture(nil, "OVERLAY", nil, 7)
    star:SetTexture("Interface\\Cooldown\\star4")
    star:SetBlendMode("ADD")
    star:SetVertexColor(1, 0.8, 0.2)
    star:SetSize(size, size)
    star:SetPoint("CENTER")
    local pulse = star:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local fade = pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.35)
    fade:SetDuration(0.45)
    local grow = pulse:CreateAnimation("Scale")
    grow:SetScaleFrom(0.8, 0.8)
    grow:SetScaleTo(1.25, 1.25)
    grow:SetDuration(0.45)
    return pulse
end

local function CreatePin(canvas, onClick)
    local k = PIN / 20
    local pin = CreateFrame("Button", nil, canvas)
    pin:SetSize(PIN, PIN)
    pin.portrait = pin:CreateTexture(nil, "ARTWORK")
    pin.portrait:SetAllPoints()
    local mask = pin:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(pin.portrait)
    pin.portrait:AddMaskTexture(mask) -- los iconos cuadrados (cofres, objetos) tambien, redondos
    local ring = pin:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(53 * k, 53 * k)
    ring:SetPoint("TOPLEFT", -7 * k, 5 * k)
    pin.ring = ring
    pin.flame = ns.CreateSummonFlame(pin, 12) -- hay que invocarlo
    pin.flame:SetPoint("TOPRIGHT", 4, 4)
    pin.cross = ns.CreateSlainMark(pin, PIN + 6) -- jefe muerto (sin placa: no cabe)
    pin.cross:SetPoint("CENTER")
    -- Brillo al pasar el raton: del tamano del boton del minimapa (31 con el aro de
    -- 53 en su esquina), no solo de la cara, para que coincida con el aro
    pin:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")
    local glow = pin:GetHighlightTexture()
    if glow then
        glow:ClearAllPoints()
        glow:SetSize(31 * k, 31 * k)
        glow:SetPoint("TOPLEFT", -7 * k, 5 * k)
    end
    -- Jefe buscado desde "Ver en el mapa": estrella dorada detras de la cara, grande y
    -- latiendo (brillo y tamano), y el aro encendido. pin.focus es un marco del plano
    -- (no de la chincheta, para quedar detras de ella): con Show/Hide arranca y para todo.
    pin.focus = CreateFrame("Frame", nil, canvas)
    pin.focus:SetAllPoints(pin)
    pin.focus:Hide()
    local pulse = CreateFocusStar(pin.focus, PIN * 3.4)
    pin.focus:SetScript("OnShow", function()
        pin:SetFrameLevel(pin:GetParent():GetFrameLevel() + 5) -- encima de caras y marcas, bajo los botones de planta
        pin.focus:SetFrameLevel(pin:GetFrameLevel() - 1)
        pin:LockHighlight()
        pulse:Play()
    end)
    pin.focus:SetScript("OnHide", function()
        pulse:Stop()
        pin:UnlockHighlight()
        pin:SetFrameLevel(pin:GetParent():GetFrameLevel() + 1)
    end)
    pin:SetScript("OnClick", function(self)
        ns.ShowBoss(self.dungeon, self.index)
        if onClick then onClick() end
    end)
    pin:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.BossName(self.boss, self.dungeon), nil, nil, nil, nil, true)
        ns.AddBossKind(GameTooltip, self.boss)
        GameTooltip:AddLine(L.MAP_PIN_TOOLTIP, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", GameTooltip_Hide)
    return pin
end

-- Marcas de la planta: la entrada (el portal de las entradas de mazmorra del mapa
-- del mundo) y las escaleras (las puertas con flecha de los mapas de Blizzard).
-- Si el cliente no tiene el atlas, unas flechas y un icono clasicos.
local MARK_ICON = {
    entrance = { atlas = "dungeon", file = "Interface\\Icons\\Spell_Nature_AstralRecal", size = 30 },
    up = { atlas = "poi-door-up", file = "Interface\\Buttons\\Arrow-Up-Up", size = 28 },
    down = { atlas = "poi-door-down", file = "Interface\\Buttons\\Arrow-Down-Up", size = 28 },
    floor = { atlas = "poi-door", file = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up", size = 28 },
    item = { size = 16 }, -- el icono del propio objeto
    -- Como llegar a un jefe: escalera de mano propia (_project/tools/dqa_art/ladder.py)
    note = { file = "Interface\\AddOns\\DungeonQuestAtlas\\Art\\UI\\ladder", size = 30 },
    -- Estatuas de serpiente del Templo Sumergido, con su numero de orden debajo
    statue = { file = "Interface\\Icons\\Ability_Hunter_Pet_WindSerpent", size = 22 },
    -- Otro sitio donde puede estar un jefe que cambia de sala: su cara, atenuada
    spawn = { size = 24 },
    -- Misiones (Data/MapQuests.lua): ! empieza, ? se entrega, la gema, hay que hacer algo ahi
    quest_start = { atlas = "QuestNormal", file = "Interface\\GossipFrame\\AvailableQuestIcon", size = 22 },
    quest_end = { atlas = "QuestTurnin", file = "Interface\\GossipFrame\\ActiveQuestIcon", size = 22 },
    quest_do = { file = "Interface\\AddOns\\DungeonQuestAtlas\\img\\pin_dqa", size = 20 },
    quest_repeat = { atlas = "QuestRepeatableTurnin", file = "Interface\\GossipFrame\\ActiveQuestIcon", size = 22 },
}

local function HasAct(entry, act)
    for i = 2, #entry do
        if entry[i] == act then return true end
    end
end

-- Sitios de mision de una planta, uno por lugar: solo lo que le queda por hacer a este
-- personaje (su faccion y su clase, sin entregar). { x, y, kind, entries }
local function QuestSpots(d, floor)
    local spots, byPlace = {}, {}
    local faction = UnitFactionGroup("player")
    for _, spot in ipairs(ns.MapQuests[d.key] and ns.MapQuests[d.key][floor] or {}) do
        for i = 4, #spot do
            local e, q = spot[i], ns.Quests[spot[i][1]]
            if q and ns.MatchesFaction(q, faction) and ns.IsForMe(q)
                and ns.QuestStatus(e[1]) ~= ns.STATUS_COMPLETED then
                local key = spot[1] .. ":" .. spot[2]
                local place = byPlace[key]
                if not place then
                    place = { x = spot[1], y = spot[2], entries = {} }
                    byPlace[key] = place
                    spots[#spots + 1] = place
                end
                place.entries[#place.entries + 1] = e
            end
        end
    end
    for _, place in ipairs(spots) do
        local turnIn, start, anyEnd
        for _, e in ipairs(place.entries) do
            local status = ns.QuestStatus(e[1])
            local inLog = status == ns.STATUS_IN_LOG or status == ns.STATUS_READY
            anyEnd = anyEnd or HasAct(e, "end")
            turnIn = turnIn or (inLog and HasAct(e, "end"))
            start = start or (not inLog and HasAct(e, "start"))
        end
        place.kind = (turnIn and "quest_end") or (start and "quest_start") or (anyEnd and "quest_end") or "quest_do"
        -- Solo repetibles: la ? azul
        local allRepeatable = true
        for _, e in ipairs(place.entries) do
            if not (ns.Quests[e[1]] and ns.Quests[e[1]].repeatable) then allRepeatable = false end
        end
        if allRepeatable and place.kind ~= "quest_do" then place.kind = "quest_repeat" end
        -- Solo hay que coger un objeto: su icono en vez de la gema (si hay varios distintos, la gema)
        for i, e in ipairs(place.kind == "quest_do" and place.entries or {}) do
            local item = HasAct(e, "loot") and e.item
            if i == 1 then place.itemID = item or nil elseif place.itemID ~= item then place.itemID = nil break end
        end
    end
    return spots
end

local function QuestActText(e)
    local parts = {}
    if HasAct(e, "start") then parts[#parts + 1] = L.MAP_QUEST_START end
    if HasAct(e, "end") then parts[#parts + 1] = L.MAP_QUEST_END end
    if HasAct(e, "loot") then
        local item = e.item and ns.ItemInfo(e.item)
        parts[#parts + 1] = L.MAP_QUEST_LOOT:format(item and item.name or ("#" .. tostring(e.item)))
    end
    if HasAct(e, "use") then parts[#parts + 1] = L.MAP_QUEST_USE end
    if HasAct(e, "explore") then parts[#parts + 1] = L.MAP_QUEST_EXPLORE end
    return table.concat(parts, " / ")
end

-- La mision buscada esta en este sitio del plano
local function HasQuest(entries, questID)
    for _, e in ipairs(entries) do
        if e[1] == questID then return true end
    end
    return false
end

-- Planta donde esta el sitio de una mision ("start" o "end"), si lo tiene
function ns.QuestSpotFloor(d, questID, act)
    for floor, spots in pairs(ns.MapQuests[d.key] or {}) do
        for _, spot in ipairs(spots) do
            for i = 4, #spot do
                if spot[i][1] == questID and HasAct(spot[i], act) then return floor end
            end
        end
    end
end

local function SetMarkIcon(texture, kind, itemID, boss)
    if kind == "item" then return texture:SetTexture(ns.ItemInfo(itemID).icon) end
    if kind == "spawn" then
        if boss then ns.SetBossPortrait(texture, boss) end
        return
    end
    local icon = MARK_ICON[kind]
    if icon.atlas and texture.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(icon.atlas) then
        texture:SetAtlas(icon.atlas)
    else
        texture:SetTexture(icon.file)
    end
end

-- Marca: icono con su rotulo debajo, dorado con contorno como los del mapa del
-- juego (se lee sobre cualquier plano); tooltip y, en las escaleras, clic
local function CreateMark(canvas, plan)
    local mark = CreateFrame("Button", nil, canvas)
    mark.icon = mark:CreateTexture(nil, "ARTWORK")
    mark.icon:SetAllPoints()
    mark.glow = mark:CreateTexture(nil, "HIGHLIGHT")
    mark.glow:SetAllPoints()
    mark.glow:SetBlendMode("ADD")
    mark.label = mark:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local font = mark.label:GetFont()
    if font then mark.label:SetFont(font, 13, "OUTLINE") end
    mark.label:SetPoint("TOP", mark, "BOTTOM", 0, -1)
    -- Mision buscada desde su hoja: la marca late unos segundos
    mark.focus = CreateFrame("Frame", nil, canvas)
    mark.focus:SetAllPoints(mark)
    mark.focus:Hide()
    local markPulse = CreateFocusStar(mark.focus, 72)
    mark.focus:SetScript("OnShow", function()
        mark.focus:SetFrameLevel(mark:GetFrameLevel() - 1)
        markPulse:Play()
    end)
    mark.focus:SetScript("OnHide", function() markPulse:Stop() end)
    mark:SetScript("OnClick", function(self)
        if self.kind == "entrance" then return ns.ShowEntranceOnWorldMap(plan.dungeon, self.point) end
        if self.kind == "item" or self.kind == "note" or self.kind == "statue" or self.kind == "spawn" then return end
        if self.entries then
            ns.char.dungeon = plan.dungeon.key
            ns.ShowQuest(self.entries[1][1])
            if plan.onPinClick then plan.onPinClick() end
            return
        end
        if self.to and plan.floors[self.to] then plan:ShowFloor(self.to) end
    end)
    ns.AddTooltip(mark, function()
        if mark.entries then
            local lines = {}
            for _, e in ipairs(mark.entries) do
                lines[#lines + 1] = "|cffffd100" .. ns.QuestTitle(e[1]) .. "|r\n|cffffffff" .. QuestActText(e) .. "|r"
            end
            return table.concat(lines, "\n") .. "\n|cff59ff59" .. L.MAP_QUEST_CLICK .. "|r"
        end
        if mark.kind == "entrance" then
            local point = mark.point or plan.dungeon and ns.Entrance(plan.dungeon)
            return L.MAP_ENTRANCE .. (point and ("\n|cffffffff" .. ns.ZoneName(point.mapID) .. " "
                .. ns.FormatCoords(point) .. "|r\n"
                .. (ns.db.mapEntrances and L.MAP_ENTRANCE_SHOW or L.MARK_ENTRANCE_TOOLTIP)) or "")
        end
        if mark.kind == "item" then
            local item = ns.ItemInfo(mark.itemID)
            return ns.QualityColor(item.quality) .. (item.name or ("#" .. mark.itemID)) .. "|r\n|cffffffff"
                .. L[mark.hint] .. (mark.spots > 1 and ("\n" .. L.MAP_ITEM_SPOT) or "") .. "|r"
        end
        if mark.kind == "statue" then
            return L.MAP_STATUE:format(mark.order, L[mark.hint]) .. "\n|cffffffff" .. L.MAP_STATUE_HINT .. "|r"
        end
        if mark.kind == "note" or mark.kind == "spawn" then
            local boss = ns.Bosses[plan.dungeon.key] and ns.Bosses[plan.dungeon.key][mark.boss]
            return "|cff59ff59" .. L[mark.hint]:format(boss and ns.BossName(boss, plan.dungeon) or "?") .. "|r"
        end
        local title = (mark.kind == "up" and L.MAP_UP) or (mark.kind == "down" and L.MAP_DOWN)
            or L.MAP_FLOOR_SHORT:format(mark.to)
        return title .. "\n|cffffffff" .. L.MAP_GO_FLOOR:format(mark.to) .. "|r"
    end)
    return mark
end

-- Tamano de las caras de jefe (ns.db.mapBossScale), de 0 (escondidas) a 150 %
local BOSS_SCALE_MAX, BOSS_SCALE_STEP = 1.5, 0.1
local plans = {}
function ns.RefreshPlans() -- al cambiar las caras o las misiones, aquí o en Opciones
    for _, plan in ipairs(plans) do
        plan:UpdateBossScale()
        if plan.dungeon and plan.index then plan:ShowFloor(plan.index) end
    end
end
local function SetBossScale(value)
    ns.db.mapBossScale = math.floor(math.max(0, math.min(BOSS_SCALE_MAX, value)) * 10 + 0.5) / 10
    for _, plan in ipairs(plans) do plan:UpdateBossScale() end
end

-- Los jefes de una mazmorra o banda, numerados: 1, 2, 3... y "R" los raros (orden de la leyenda del
-- plano). Y cuántos son, como en ns.BossKillProgress: los del
-- Anillo de la Ley comparten número (sale uno de seis) y los de la otra facción no cuentan
function ns.BossNumbers(d)
    local list, n, total, group = {}, 0, 0, {}
    for i, boss in ipairs(ns.BossesOf(d)) do
        if boss.kind == "rare" then
            list[i] = "R"
        elseif boss.kind == nil then
            list[i] = group[boss.oneOf or 0]
            if not list[i] then
                n = n + 1
                list[i] = n
                if boss.oneOf then group[boss.oneOf] = n end
                local mine = not boss.faction or boss.faction == UnitFactionGroup("player")
                if mine and not (d.size and boss.optional) then total = total + 1 end
            end
        end
    end
    return list, total
end

-- En la ventana, las marcas de una misma sala se apartan lo justo para que se lean todas; con zoom vuelven a su
-- sitio. keep = { ancho, alto }: la esquina de abajo a la izquierda, del crédito del mapa
local APART = 31
local function Spread(list, mw, mh, keep)
    for _ = 1, 16 do
        local moved = false
        for i, a in ipairs(list) do
            for j = i + 1, #list do
                local b = list[j]
                local dx, dy = b.px - a.px, b.py - a.py
                local gap = math.sqrt(dx * dx + dy * dy)
                if gap < APART - 0.5 then
                    local push = (APART - gap) / 2
                    if gap < 1 then dx, dy = math.cos(j), math.sin(j); gap = 1 end -- en el mismo punto: cada una hacia un lado
                    dx, dy = dx / gap * push, dy / gap * push
                    a.px, a.py, b.px, b.py = a.px - dx, a.py - dy, b.px + dx, b.py + dy
                    moved = true
                end
            end
            a.px, a.py = math.max(15, math.min(mw - 15, a.px)), math.max(15, math.min(mh - 15, a.py))
            if keep and a.px < keep[1] + 15 and a.py > mh - keep[2] - 15 then a.py = mh - keep[2] - 15 end
        end
        if not moved then return end
    end
end

-- Plano: viewport que recorta y, dentro, el plano a escala con sus 12 piezas
-- (la ultima columna y la ultima fila se recortan) y las chinchetas. El plano
-- cabe entero en el viewport (centrado si sobra sitio) y la rueda hace zoom.
-- Arrastrar mueve el plano si es mas grande que el viewport; si no, llama a
-- onIdleDrag(true/false). Los botones de planta (plan.floorBar) los coloca quien crea el plano.
local function CreatePlan(parent, onIdleDrag, onPinClick)
    local plan = { onPinClick = onPinClick }
    local viewport = CreateFrame("Frame", nil, parent)
    viewport.padMain, viewport.padAlt = "PAD_NEXT_FLOOR", "PAD_ZONE" -- con mando (UI/GamepadNav.lua)
    viewport:SetClipsChildren(true)
    plan.viewport = viewport
    local canvas = CreateFrame("Frame", nil, viewport)
    local tiles = {}
    for n = 1, 12 do
        tiles[n] = canvas:CreateTexture(nil, "BACKGROUND")
        local w, h = math.min(256, MAP_W - (n - 1) % 4 * 256), math.min(256, MAP_H - math.floor((n - 1) / 4) * 256)
        tiles[n]:SetTexCoord(0, w / 256, 0, h / 256)
    end
    local pins, marks = {}, {}
    local zoom, ox, oy = 1, 0, 0

    -- Coloca piezas y chinchetas para el zoom y el desplazamiento actuales
    -- (las chinchetas no crecen: siguen siendo botones del mismo tamano)
    local function Layout()
        local w, h = viewport:GetSize()
        if type(w) ~= "number" or w <= 0 or h <= 0 then return end
        local s = math.min(w / MAP_W, h / MAP_H) * zoom
        local mw, mh = MAP_W * s, MAP_H * s
        ox = mw <= w and (mw - w) / 2 or math.max(0, math.min(ox, mw - w))
        oy = mh <= h and (mh - h) / 2 or math.max(0, math.min(oy, mh - h))
        canvas:SetSize(mw, mh)
        canvas:ClearAllPoints()
        canvas:SetPoint("TOPLEFT", -ox, oy)
        for n, tile in ipairs(tiles) do
            local col, row = (n - 1) % 4, math.floor((n - 1) / 4)
            tile:SetSize(math.min(256, MAP_W - col * 256) * s, math.min(256, MAP_H - row * 256) * s)
            tile:SetPoint("TOPLEFT", col * 256 * s, -row * 256 * s)
        end
        -- Caras de jefe al tamano elegido (SetScale: su punto va en su propia escala)
        -- plan.pinScale: caras y marcas mas pequenas en el plano en pantalla (compacto)
        local bossScale = ns.db and ns.db.mapBossScale or 1
        if plan.apart then
            local list = {}
            for _, from in ipairs({ pins, marks }) do
                for _, pin in ipairs(from) do
                    if pin.x then
                        list[#list + 1] = pin
                        pin.px, pin.py = pin.x * mw, pin.y * mh
                    end
                end
            end
            Spread(list, mw, mh, zoom == 1 and plan.keepOut or nil)
            for _, pin in ipairs(list) do
                pin:Show()
                pin:ClearAllPoints()
                pin:SetPoint("CENTER", canvas, "TOPLEFT", pin.px, -pin.py)
            end
            return
        end
        for _, list in ipairs({ pins, marks }) do
            for _, pin in ipairs(list) do
                if pin.x then
                    local k = plan.pinScale or 1
                    if list == pins then
                        pin:SetShown(bossScale > 0)
                        k = math.max(bossScale, 0.1) * k
                    end
                    pin:SetScale(k)
                    pin:ClearAllPoints()
                    pin:SetPoint("CENTER", canvas, "TOPLEFT", pin.x * mw / k, -pin.y * mh / k)
                end
            end
        end
    end
    viewport:SetScript("OnSizeChanged", Layout)

    -- Zoom con la rueda; (cx, cy): el cursor dentro del viewport, que no se mueve
    function plan:GetZoom() return zoom end
    local function Zoom(delta, cx, cy)
        local old = zoom
        zoom = math.max(1, math.min(MAX_ZOOM, zoom * ZOOM_STEP ^ delta))
        ox = (cx + ox) * zoom / old - cx
        oy = (cy + oy) * zoom / old - cy
        Layout()
    end
    plan.Zoom = function(_, ...) Zoom(...) end

    -- Plantas: un boton del juego por planta, en columna sobre una placa oscura;
    -- la de ahora, iluminada y en blanco. Solo si
    -- hay mas de una. Caben todas: si no hay alto para 22 px por boton, menguan
    -- (minimo 16). Lo coloca quien crea el plano (plan.floorBar, anclado por arriba).
    local floorBar = ns.CreateDarkBox(parent, 10)
    floorBar:SetFrameLevel(viewport:GetFrameLevel() + 10)
    local floorButtons = {}
    plan.floorBar, plan.floorButtons = floorBar, floorButtons

    local function UpdateFloorButtons()
        local floors = plan.floors
        if not floors then return end
        local n = #floors
        local room = viewport:GetHeight()
        room = (type(room) == "number" and room > 0) and room or 400
        local h = math.max(16, math.min(FLOOR_BUTTON_H, math.floor((room - 20 - 2 * FLOOR_PAD) / n) - FLOOR_GAP))
        for i = 1, math.max(n, #floorButtons) do
            local b = floorButtons[i]
            if i <= n and n > 1 then
                if not b then
                    b = CreateFrame("Button", nil, floorBar, "UIPanelButtonTemplate")
                    b:SetScript("OnClick", function(self) plan:ShowFloor(self.floor) end)
                    floorButtons[i] = b
                end
                b:SetSize(FLOOR_BUTTON_W, h)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", FLOOR_PAD, -FLOOR_PAD - (i - 1) * (h + FLOOR_GAP))
                b.floor = i
                b:SetText(L.MAP_FLOOR_SHORT:format(i))
                local current = i == plan.index
                if current then b:LockHighlight() else b:UnlockHighlight() end
                local text = b:GetFontString()
                if text then
                    if current then text:SetTextColor(1, 1, 1) else text:SetTextColor(1, 0.82, 0) end
                end
                b:Show()
            elseif b then
                b:Hide()
            end
        end
        floorBar:SetSize(FLOOR_BUTTON_W + 2 * FLOOR_PAD, n * (h + FLOOR_GAP) - FLOOR_GAP + 2 * FLOOR_PAD)
        floorBar:SetShown(n > 1 and not plan.compact)
    end
    viewport:HookScript("OnSizeChanged", UpdateFloorButtons)

    -- Tamano de las caras de jefe: placa abajo a la izquierda con - y +; el mismo
    -- en todos los planos
    local sizeBar = ns.CreateDarkBox(parent, 10)
    sizeBar:SetFrameLevel(viewport:GetFrameLevel() + 10)
    sizeBar:SetSize(190, 30)
    sizeBar:SetPoint("BOTTOMLEFT", viewport, "BOTTOMLEFT", 10, 10)
    local sizeText = sizeBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sizeText:SetPoint("CENTER")
    local function SizeButton(text, delta, point, x)
        local b = CreateFrame("Button", nil, sizeBar, "UIPanelButtonTemplate")
        b:SetSize(24, 20)
        b:SetText(text)
        b:SetPoint(point, x, 0)
        b:SetScript("OnClick", function() SetBossScale(ns.db.mapBossScale + delta) end)
        ns.AddTooltip(b, L.MAP_BOSS_ICONS_TOOLTIP)
        return b
    end
    local minus = SizeButton("-", -BOSS_SCALE_STEP, "LEFT", 5)
    local plus = SizeButton("+", BOSS_SCALE_STEP, "RIGHT", -5)
    function plan:UpdateBossScale()
        local v = ns.db.mapBossScale
        sizeText:SetText(L.MAP_BOSS_ICONS:format(math.floor(v * 100 + 0.5)))
        minus:SetEnabled(v > 0)
        plus:SetEnabled(v < BOSS_SCALE_MAX)
        Layout()
    end
    plans[#plans + 1] = plan

    -- A su derecha, la casilla de las misiones (! ? y gemas); la misma en todos los planos
    local questBar = ns.CreateDarkBox(parent, 10)
    questBar:SetFrameLevel(viewport:GetFrameLevel() + 10)
    questBar:SetSize(120, 30)
    questBar:SetPoint("LEFT", sizeBar, "RIGHT", 6, 0)
    local questCheck = CreateFrame("CheckButton", nil, questBar, "UICheckButtonTemplate")
    questCheck:SetSize(24, 24)
    questCheck:SetPoint("LEFT", 4, 0)
    local questText = questBar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    questText:SetPoint("LEFT", questCheck, "RIGHT", 0, 0)
    questCheck:SetScript("OnClick", function(self)
        ns.db.mapQuests = self:GetChecked() and true or false
        ns.RefreshPlans()
    end)
    ns.AddTooltip(questCheck, L.MAP_QUESTS_TOOLTIP)
    plan.questCheck = questCheck
    plan.sizeBar, plan.questBar = sizeBar, questBar

    -- Credito de los mapas de Santiago Reyes (condicion de su permiso), encima de la placa de
    -- los iconos: abajo a la izquierda, lejos de su marca de agua (abajo a la derecha del dibujo)
    local credit = CreateFrame("Frame", nil, parent)
    credit:SetFrameLevel(viewport:GetFrameLevel() + 10)
    credit:SetHeight(14)
    credit:SetPoint("BOTTOMLEFT", sizeBar, "TOPLEFT", 0, 4)
    credit.bg = credit:CreateTexture(nil, "BACKGROUND")
    credit.bg:SetAllPoints()
    credit.bg:SetColorTexture(0, 0, 0, 0.4)
    credit.bg:Hide() -- solo al pasar el raton: los mapas ya llevan su marca de agua
    credit.text = credit:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    credit.text:SetPoint("LEFT", 4, 0)
    local font, _, flags = credit.text:GetFont()
    if font then credit.text:SetFont(font, 9, flags) end -- discreta: sin quitar protagonismo al plano
    credit:SetAlpha(0.4)
    credit:EnableMouse(true)
    credit:SetScript("OnEnter", function(self)
        self:SetAlpha(1)
        self.bg:Show()
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L.MAP_CREDIT_LINK, 1, 0.82, 0)
        GameTooltip:AddLine(L.MAP_CREDIT_TOOLTIP, 1, 1, 1, true)
        GameTooltip:AddLine(ns.MAP_CREDIT_URL, 0.6, 0.8, 1)
        GameTooltip:Show()
    end)
    credit:SetScript("OnLeave", function(self)
        self:SetAlpha(0.4)
        self.bg:Hide()
        GameTooltip_Hide()
    end)
    credit:Hide()
    plan.credit = credit
    local updateScale = plan.UpdateBossScale
    function plan:UpdateBossScale()
        updateScale(self)
        questText:SetText(L.MAP_QUESTS)
        questCheck:SetChecked(ns.db.mapQuests)
    end

    -- Otra planta: zoom fuera. La misma (refresco de jefes muertos): se queda como esta
    function plan:ShowFloor(index)
        local floors = self.floors
        if index ~= self.index then zoom, ox, oy = 1, 0, 0 end
        self.index = index
        local floor = floors[index]
        -- Siempre las piezas del addon: las del cliente (Interface\WorldMap) pueden no pintarse
        -- aunque SetTexture devuelva true, y el plano queda negro
        for n, tile in ipairs(tiles) do tile:SetTexture(ART .. floor.id .. "_" .. n) end
        -- Los planos con clave de texto son los de Santiago Reyes; los de numero, de Blizzard
        local own = type(floor.id) == "string"
        if own then
            credit.text:SetText(L.MAP_CREDIT)
            credit:SetWidth(credit.text:GetStringWidth() + 8)
        end
        credit:SetShown(own and not self.compact)
        for _, pin in ipairs(pins) do pin:Hide(); pin.focus:Hide() end
        for k, p in ipairs(floor.pins) do
            local pin = pins[k] or CreatePin(canvas, onPinClick)
            pins[k] = pin
            local boss = (ns.Bosses[self.dungeon.key] or self.dungeon.bosses)[p[1]] -- bandas: los suyos
            pin.dungeon, pin.index, pin.boss = self.dungeon, p[1], boss
            ns.SetBossPortrait(pin.portrait, boss)
            local killed = ns.IsBossKilled(self.dungeon, boss)
            pin.portrait:SetDesaturated(killed)
            pin.cross:SetShown(killed)
            pin.flame:SetShown(boss.summon ~= nil)
            pin.x, pin.y = p[2], p[3]
            pin.focus:SetShown(p[1] == self.focus)
            pin:Show()
        end
        for k = #floor.pins + 1, #pins do pins[k].x = nil end
        for _, mark in ipairs(marks) do mark:Hide(); mark.focus:Hide(); mark.x = nil end
        local floorMarks = ns.MapMarks[self.dungeon.key] and ns.MapMarks[self.dungeon.key][index] or {}
        for k, m in ipairs(floorMarks) do
            local mark = marks[k] or CreateMark(canvas, self)
            marks[k] = mark
            local item, statue = m[1] == "item", m[1] == "statue"
            local note = m[1] == "note" or m[1] == "spawn"
            mark.kind, mark.x, mark.y, mark.entries = m[1], m[2], m[3], nil
            mark.point = m[1] == "entrance" and m[4] or nil -- banda con varias puertas: la de esta marca
            mark.to = not (item or note or statue or mark.point) and m[4] or nil
            mark.order = statue and m[4] or nil
            mark.boss = note and m[4] or nil
            mark.itemID, mark.hint = item and m[4] or nil, m[5]
            -- Sitios del mismo objeto en la planta: con uno solo, no es "uno de estos sitios"
            mark.spots = 0
            for _, o in ipairs(floorMarks) do
                if item and o[1] == "item" and o[4] == m[4] then mark.spots = mark.spots + 1 end
            end
            local boss = m[1] == "spawn" and (ns.Bosses[self.dungeon.key] or {})[m[4]] or nil
            SetMarkIcon(mark.icon, m[1], mark.itemID, boss)
            SetMarkIcon(mark.glow, m[1], mark.itemID, boss)
            mark.icon:SetAlpha(m[1] == "spawn" and 0.55 or 1)
            -- Entrada de una banda (tiene size): verde, como su portal en el mapa del mundo
            local raid = m[1] == "entrance" and self.dungeon.size ~= nil
            ns.TintPortal(mark.icon, raid)
            ns.TintPortal(mark.glow, raid)
            mark:SetSize(MARK_ICON[m[1]].size, MARK_ICON[m[1]].size)
            mark.label:SetText(m[1] == "entrance" and L.MAP_ENTRANCE or statue and tostring(m[4])
                or (item or note) and "" or L.MAP_FLOOR_SHORT:format(m[4]))
            mark:SetFrameLevel(canvas:GetFrameLevel() + 2) -- encima de las caras si coinciden
            mark:Show()
        end
        -- Misiones: con la casilla apagada, solo la que se acaba de marcar
        local spots = {}
        for _, spot in ipairs(QuestSpots(self.dungeon, index)) do
            if ns.db.mapQuests or self.apart or (self.focusQuest and HasQuest(spot.entries, self.focusQuest)) then
                spots[#spots + 1] = spot
            end
        end
        for k, spot in ipairs(spots) do
            local n = #floorMarks + k
            local mark = marks[n] or CreateMark(canvas, self)
            marks[n] = mark
            mark.kind, mark.x, mark.y, mark.entries = spot.kind, spot.x, spot.y, spot.entries
            mark.to, mark.boss, mark.itemID, mark.hint, mark.order = nil, nil, nil, nil, nil
            SetMarkIcon(mark.icon, spot.itemID and "item" or spot.kind, spot.itemID)
            SetMarkIcon(mark.glow, spot.itemID and "item" or spot.kind, spot.itemID)
            ns.TintPortal(mark.icon, false)
            ns.TintPortal(mark.glow, false)
            mark:SetSize(MARK_ICON[spot.kind].size, MARK_ICON[spot.kind].size)
            mark.label:SetText("")
            mark:SetFrameLevel(canvas:GetFrameLevel() + 2)
            mark:Show()
            mark.focus:SetShown(self.focusQuest ~= nil and HasQuest(spot.entries, self.focusQuest))
        end
        self:UpdateBossScale()
        UpdateFloorButtons()
        if self.onFloor then self.onFloor(index) end -- la ventana: su leyenda
    end

    -- "Ver en el mapa": va a la planta del jefe y lo resalta 3 s, para ver cual es
    -- (nil: quita el resalte)
    function plan:FocusBoss(bossIndex)
        self.focus = bossIndex
        self:ShowFloor(bossIndex and ns.BossFloor(self.dungeon, bossIndex) or self.index)
        if not bossIndex then return end
        local token = {}
        self.focusToken = token
        C_Timer.After(3, function()
            if self.focusToken ~= token then return end
            self.focus = nil
            for _, pin in ipairs(pins) do pin.focus:Hide() end
        end)
    end

    -- El raton encima de un jefe en la leyenda: se ilumina en el plano (nil: se apaga)
    function plan:Point(bossIndex)
        for _, pin in ipairs(pins) do
            local on = pin.x ~= nil and pin:IsShown() and pin.index == bossIndex
            pin.focus:SetShown(on)
            if on and zoom > 1 then -- con zoom, al centro: con mando no se arrastra el plano
                ox, oy = pin.x * canvas:GetWidth() - viewport:GetWidth() / 2, pin.y * canvas:GetHeight() - viewport:GetHeight() / 2
                Layout()
            end
        end
    end

    -- Hoja de una mision que se coge o se entrega dentro: su planta, con la marca latiendo 3 s
    function plan:FocusQuest(questID, floor)
        self.focusQuest = questID
        self:ShowFloor(floor)
        local token = {}
        self.focusToken = token
        C_Timer.After(3, function()
            if self.focusToken ~= token then return end
            self.focusQuest = nil
            for _, mark in ipairs(marks) do mark.focus:Hide() end
        end)
    end

    function plan:SetDungeon(d, floors)
        self.dungeon, self.floors, self.index, self.focus, self.focusQuest = d, floors, nil, nil, nil
        self:ShowFloor(1)
    end

    -- Tu posicion (Core/Locator.lua), mientras el plano esta a la vista y es el de la
    -- mazmorra en la que estas. Flecha del minimapa, como en Retail: gira con lo que da el
    -- juego o, dentro (GetPlayerFacing nil), con la direccion en la que te mueves.
    local player = CreateFrame("Frame", nil, canvas)
    player:SetSize(PLAYER, PLAYER)
    player:SetFrameLevel(canvas:GetFrameLevel() + 6)
    player.icon = player:CreateTexture(nil, "OVERLAY")
    player.icon:SetAllPoints()
    player.icon:SetTexture("Interface\\WorldMap\\WorldMapArrow")
    local heading, lastX, lastY = 0, nil, nil
    local gx, gy, glideFloor -- donde se pinta (se desliza hacia player.tx, ty)
    -- Gira cada cuadro hacia el rumbo y se desliza a la posicion nueva, sin saltos
    local shown = 0
    player:SetScript("OnUpdate", function(self, elapsed)
        local diff = (heading - shown + math.pi) % (2 * math.pi) - math.pi
        shown = shown + diff * math.min(1, elapsed * 12)
        player.icon:SetRotation(shown)
        if not (gx and self.tx) then return end
        local k = math.min(1, elapsed / 0.12)
        gx, gy = gx + (self.tx - gx) * k, gy + (self.ty - gy) * k
        self:SetPoint("CENTER", canvas, "TOPLEFT", gx * canvas:GetWidth(), -gy * canvas:GetHeight())
    end)
    player:Hide()
    -- Companeros con DQA: un punto con el color de su clase
    local dots = {}
    local function Dot(i)
        local d = dots[i]
        if not d then
            d = CreateFrame("Frame", nil, canvas)
            d:SetSize(12, 12)
            d:SetFrameLevel(canvas:GetFrameLevel() + 5)
            d.border = d:CreateTexture(nil, "OVERLAY")
            d.border:SetAllPoints()
            d.border:SetTexture("Interface\\COMMON\\Indicator-Gray")
            d.border:SetVertexColor(0, 0, 0)
            d.fill = d:CreateTexture(nil, "OVERLAY", nil, 1)
            d.fill:SetPoint("CENTER")
            d.fill:SetSize(9, 9)
            d.fill:SetTexture("Interface\\COMMON\\Indicator-Gray")
            d:EnableMouse(true)
            d:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText(self.name, self.r, self.g, self.b)
                GameTooltip:Show()
            end)
            d:SetScript("OnLeave", GameTooltip_Hide)
            dots[i] = d
        end
        return d
    end
    local function HideDots(from)
        for i = from, #dots do dots[i]:Hide() end
    end
    local locateText = viewport:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    locateText:SetPoint("TOP", 0, -12)
    local tracker = CreateFrame("Frame", nil, viewport)
    -- Tu flecha cada 0,2 s (el localizador no da mas a menudo; la gira suave el OnUpdate de
    -- player). El grupo cada 1 s (llega cada SHARE_EVERY), o en el acto con zoom o planta nueva.
    local nextCheck, nextParty, partyFloor, partyW = 0, 0, nil, nil
    local autoFloor, autoFor -- la ultima planta a la que se cambio solo (si la cambias a mano, se respeta)
    tracker:SetScript("OnHide", function()
        nextParty, autoFloor = 0, nil
        ns.Locator.view = nil
        ns.Locator.Release(plan)
        player:Hide()
        HideDots(1)
        locateText:SetText("")
    end)
    tracker:SetScript("OnUpdate", function()
        local now = GetTime()
        if now < nextCheck and canvas:GetWidth() == partyW then return end -- con zoom, en el acto
        nextCheck = now + 0.2
        local floors, here, d = plan.floors, ns.Locator.CurrentInstance(), plan.dungeon
        local rect = floors and type(floors[1].id) == "number" and ns.LocatorFloors[floors[1].id]
        local inside = d and d.instanceID == here
        local mapped = rect and rect[5] == here
        for _, floor in ipairs(inside and not mapped and floors or {}) do
            mapped = mapped or ns.Locator.HasPlan(floor.id) -- las de Forever, una vez calibradas
        end
        -- Calibrando, tambien sin datos (para tomar los puntos)
        if not ((mapped or (inside and ns.Locator.calibrating)) and ns.Locator.Want(plan, here)) then
            ns.Locator.Release(plan)
            player:Hide()
            HideDots(1)
            nextParty, partyW = 0, canvas:GetWidth() -- sin esto, el corte de arriba no salta
            -- Dentro de esta mazmorra, pero sin datos para situarte (las de Forever, por ahora)
            locateText:SetText(not mapped and ns.db.mapLocate and inside and L.MAP_LOCATE_TBD or "")
            return
        end
        ns.Locator.view = floors[plan.index].id
        -- Grupo: los de esta planta y esta instancia
        local cw = canvas:GetWidth()
        if now >= nextParty or partyFloor ~= plan.index or partyW ~= cw then
            nextParty, partyFloor, partyW = now + 1, plan.index, cw
            local n = 0
            local floor = floors[plan.index]
            local members = ns.db.mapParty and ns.Locator.Party() or {}
            for u = 1, 4 do
                local unit = "party" .. u
                local name = UnitExists(unit) and ns.PlainText(UnitName(unit))
                local p = name and members[name:match("^[^%s%-]+")]
                local px, py
                -- p[6]: su planta (versiones de antes no la mandan: donde caiga)
                if p and p[3] == here and floor and (p[6] == nil or p[6] == floor.id) then
                    px, py = ns.Locator.ToPlan(floor.id, p[1], p[2])
                end
                if px and px >= 0 and px <= 1 and py >= 0 and py <= 1 then
                    n = n + 1
                    local d = Dot(n)
                    local color = RAID_CLASS_COLORS[p[5] or ns.PlainText(select(2, UnitClass(unit))) or ""] or NORMAL_FONT_COLOR
                    d.fill:SetVertexColor(color.r, color.g, color.b)
                    d.name, d.r, d.g, d.b = name, color.r, color.g, color.b
                    d:ClearAllPoints()
                    d:SetPoint("CENTER", canvas, "TOPLEFT", px * canvas:GetWidth(), -py * canvas:GetHeight())
                    d:Show()
                end
            end
            HideDots(n + 1)
        end
        local x, y, z = ns.Locator.Get()
        player:Hide()
        if not x then
            local rival = ns.Locator.Rival()
            locateText:SetText(rival and L.MAP_LOCATE_RIVAL:format(rival)
                or ns.Locator.Behind() and L.MAP_LOCATE_TURN or L.MAP_LOCATING)
            return
        end
        -- Calibrando una planta sin plano: ya se puede marcar (texto de depuracion, en ingles)
        local calib = ns.Locator.calibrating and not ns.Locator.HasPlan(floors[plan.index].id)
        locateText:SetText(calib and ("Calibration: stand still, Ctrl+click where you are (%d/3)"):format(
            ns.Locator.CalibCount(floors[plan.index].id)) or "")
        -- Planta: la que da el juego, la seguida por los pasos entre plantas (Core/Locator.lua),
        -- la unica que te contiene o la de la subzona. Si caes en varias y nada lo decide, se pinta en la que
        -- se ve si es una de ellas.
        local best = C_Map.GetBestMapForUnit and ns.PlainText(C_Map.GetBestMapForUnit("player"))
        local followed = ns.Locator.Floor()
        local at, matches, byGame, byLink = {}, {}, nil, nil
        for i, floor in ipairs(floors) do
            local px, py = ns.Locator.ToPlan(floor.id, x, y)
            if px and px >= 0 and px <= 1 and py >= 0 and py <= 1 and ns.Locator.AtHeight(floor.id, z) ~= false then
                at[i], matches[#matches + 1] = { px, py }, i
                if floor.id == followed then byLink = i end
            end
            if best and floor.id == best then byGame = i end
        end
        -- Subzona: solo si es una de las que te contienen (o ninguna lo hace)
        local bySub = ns.Locator.SubzoneFloor(floors)
        if bySub and #matches > 0 and not at[bySub] then bySub = nil end
        local sure = byGame or byLink or (#matches == 1 and matches[1])
        local mine = sure or bySub or nil
        if mine then ns.Locator.SetFloor(floors[mine].id) end
        if sure then ns.Locator.LearnSubzone(floors[sure].id) end
        -- Cambia sola una vez por planta nueva; si luego miras otra a mano, se respeta
        if autoFor ~= plan.dungeon then autoFor, autoFloor = plan.dungeon, nil end
        if mine and mine ~= autoFloor then
            autoFloor = mine
            if mine ~= plan.index then
                plan:ShowFloor(mine)
                return
            end
        end
        local here2 = (mine == nil or mine == plan.index) and at[plan.index]
        if not here2 then
            local other = mine or matches[1]
            if other and other ~= plan.index then locateText:SetText(L.MAP_LOCATE_FLOOR:format(other)) end
            return
        end
        local floor, px, py = floors[plan.index], here2[1], here2[2]
        local facing = ns.PlainText(GetPlayerFacing and GetPlayerFacing())
        local nx, ny, angle = ns.Locator.ViewAngle()
        if nx then nx, ny = ns.Locator.ToPlan(floor.id, nx, ny) end
        if facing then
            heading = facing
        elseif nx then
            -- rumbo al nodo en el plano, girado lo que se ve desviado en pantalla
            local dx, dy = (nx - px) * canvas:GetWidth(), (ny - py) * canvas:GetHeight()
            heading = math.atan2(-dx, -dy) + angle
            lastX, lastY = px, py
        elseif not lastX then
            lastX, lastY = px, py
        else
            -- en el plano: x a la derecha, y hacia abajo; rotacion 0 = arriba
            local dx, dy = (px - lastX) * canvas:GetWidth(), (py - lastY) * canvas:GetHeight()
            if dx * dx + dy * dy > 2 then
                heading = math.atan2(-dx, -dy)
                lastX, lastY = px, py
            end
        end
        -- Salto grande u otra planta: se pone ahi; si no, la desliza el OnUpdate de player
        if glideFloor ~= plan.index or not gx or math.abs(px - gx) + math.abs(py - gy) > 0.05 then gx, gy = px, py end
        glideFloor, player.tx, player.ty = plan.index, px, py
        player:ClearAllPoints()
        player:SetPoint("CENTER", canvas, "TOPLEFT", gx * canvas:GetWidth(), -gy * canvas:GetHeight())
        player:Show()
    end)

    viewport:EnableMouseWheel(true)
    viewport:SetScript("OnMouseWheel", function(self, delta)
        local x, y = GetCursorPosition()
        local scale = self:GetEffectiveScale()
        Zoom(delta, x / scale - self:GetLeft(), self:GetTop() - y / scale)
    end)
    function viewport:padTurn(dx) ox = ox + dx * 120; Layout() end -- con mando y zoom, a los lados
    viewport:EnableMouse(true)
    viewport:RegisterForDrag("LeftButton")
    viewport:SetScript("OnDragStart", function(self)
        if zoom == 1 then
            if onIdleDrag then onIdleDrag(true) end
            return
        end
        local x, y = GetCursorPosition()
        local startX, startY, startOx, startOy, scale = x, y, ox, oy, self:GetEffectiveScale()
        self:SetScript("OnUpdate", function()
            local cx, cy = GetCursorPosition()
            ox, oy = startOx - (cx - startX) / scale, startOy + (cy - startY) / scale
            Layout()
        end)
    end)
    viewport:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        if onIdleDrag then onIdleDrag(false) end
    end)
    -- Clic derecho: atras, al mapa del mundo en la zona de la entrada (como el mapa de
    -- Retail); izquierdo: planta siguiente, y de la ultima a la 1 (no al soltar un arrastre)
    local downX, downY
    viewport:HookScript("OnMouseDown", function() downX, downY = GetCursorPosition() end)
    viewport:HookScript("OnMouseUp", function(_, button)
        local x, y = GetCursorPosition()
        if not downX or math.abs(x - downX) + math.abs(y - downY) > 8 then return end
        -- Calibrando (/dqa locate calib): Ctrl+clic es "estoy aqui", no cambia de planta
        if button == "LeftButton" and ns.Locator.calibrating and IsControlKeyDown() then
            local scale = canvas:GetEffectiveScale()
            return ns.Locator.AddPoint(plan.floors[plan.index].id, (x / scale - canvas:GetLeft()) / canvas:GetWidth(),
                (canvas:GetTop() - y / scale) / canvas:GetHeight())
        end
        if button == "RightButton" then
            if plan.onRightClick then return plan.onRightClick() end
            return ns.ShowEntranceOnWorldMap(plan.dungeon)
        end
        if button == "LeftButton" and #plan.floors > 1 then plan:ShowFloor(plan.index % #plan.floors + 1) end
    end)
    return plan
end

-- ==========================================
-- EN EL MAPA DEL MUNDO (M), DENTRO DE LA MAZMORRA
-- ==========================================
-- Al abrir el mapa del mundo
-- dentro de una mazmorra con plano, el plano tapa el mapa. Un boton vuelve al
-- mapa del mundo; al entrar en otra mazmorra se empieza otra vez por el plano.
-- Fuera de ella, el plano de la mazmorra cuya entrada pulses en el mapa
-- (UI/MapPins.lua) hasta volver, cambiar de mapa o cerrarlo.

local overlay, toggle
local wantWorld = false -- el mapa del mundo en vez del plano (opcion worldMapPlan apagada, o el boton)
local shown -- mazmorra abierta desde su entrada en el mapa del mundo

ns.CreatePlan = CreatePlan
ns.MapQuestSpots, ns.QuestActText = QuestSpots, QuestActText

local function CreateOverlay()
    local host = WorldMapFrame.ScrollContainer or WorldMapFrame
    overlay = CreateFrame("Frame", nil, WorldMapFrame)
    overlay:SetAllPoints(host)
    -- Encima de los pines del mapa; con otro addon que pone su propio plano encima del
    -- mapa (hasta el nivel 9950), el nuestro por delante
    local loaded = C_AddOns and C_AddOns.IsAddOnLoaded
    local rivals = loaded and (loaded("OpenMap") or loaded("ForeverDungeonJournal"))
    overlay:SetFrameLevel(rivals and math.min(host:GetFrameLevel() + 9900, 9960) or host:GetFrameLevel() + 20)
    overlay:EnableMouse(true) -- que los clics no lleguen al mapa de debajo
    local bg = overlay:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.03, 0.025, 0.02, 1)
    local plan = CreatePlan(overlay, nil, function()
        ns.HideWorldMap() -- que se vea el libro
    end)
    overlay.plan = plan
    plan.viewport:SetAllPoints()
    plan.viewport:SetFrameLevel(overlay:GetFrameLevel() + 1)

    toggle = CreateFrame("Button", nil, WorldMapFrame, "UIPanelButtonTemplate")
    toggle:SetSize(170, 26)
    toggle:SetPoint("TOPRIGHT", host, "TOPRIGHT", -8, -8)
    toggle:SetFrameLevel(overlay:GetFrameLevel() + 30)
    toggle:SetText(L.VIEW_MAP)
    ns.SetButtonIcon(toggle, "Interface\\Icons\\INV_Misc_Map_01")
    -- Plantas: arriba a la izquierda del plano, como en la ventana
    plan.floorBar:SetPoint("TOPLEFT", host, "TOPLEFT", 10, -10)
    plan.floorBar:SetFrameLevel(plan.viewport:GetFrameLevel() + 10)
    toggle:SetScript("OnClick", function()
        if shown then shown = nil else wantWorld = not wantWorld end
        ns.UpdateWorldMapOverlay()
    end)
    -- A su izquierda: deja una copia pequena del plano en pantalla y cierra el mapa
    overlay.mini = CreateFrame("Button", nil, WorldMapFrame, "UIPanelButtonTemplate")
    overlay.mini:SetText(L.MINI_PLAN)
    overlay.mini:SetSize(overlay.mini:GetFontString():GetStringWidth() + 48, 26)
    overlay.mini:SetPoint("RIGHT", toggle, "LEFT", -6, 0)
    overlay.mini:SetFrameLevel(toggle:GetFrameLevel())
    ns.SetButtonIcon(overlay.mini, "Interface\\Icons\\INV_Misc_Map02")
    ns.AddTooltip(overlay.mini, L.MINI_PLAN_TOOLTIP)
    overlay.mini:SetScript("OnClick", function()
        ns.db.miniPlan = true
        ns.UpdateMiniPlan()
        ns.HideWorldMap()
    end)
end

-- Banda en la que estas (Data/Raids.lua, por instanceID), o nil
local function CurrentRaid()
    local id = GetInstanceInfo and select(8, GetInstanceInfo())
    for _, raid in ipairs(ns.Raids or {}) do
        if id and raid.instanceID == id then return raid end
    end
end

function ns.UpdateWorldMapOverlay()
    local d = WorldMapFrame and WorldMapFrame:IsShown() and (shown or ns.CurrentDungeon() or CurrentRaid())
    local floors = ns.DungeonMaps(d)
    if not floors then
        if overlay then overlay:Hide(); toggle:Hide(); overlay.mini:Hide() end
        return
    end
    if not overlay then CreateOverlay() end
    toggle:SetText((wantWorld and not shown) and L.VIEW_MAP or (WORLD_MAP or L.VIEW_MAP))
    toggle:Show()
    -- En pantalla: solo el plano de donde estas, no el abierto desde una entrada
    overlay.mini:SetShown(not shown and not wantWorld)
    if wantWorld and not shown then overlay:Hide() return end
    local plan = overlay.plan
    if plan.dungeon ~= d then
        plan:SetDungeon(d, floors)
    else
        plan:ShowFloor(plan.index) -- jefes muertos al dia
    end
    overlay:Show()
end

-- Entrada del plano: abre el mapa del mundo en su zona (fuera de la mazmorra:
-- desde la Sima Ignea, Orgrimmar) con su portal (UI/MapPins.lua) latiendo unos
-- segundos. Con los portales apagados en opciones, un marcador. En M, quita el plano.
-- at: otra puerta que la principal ({ mapID, x, y, key = mazmorra por la que se entra })
function ns.ShowEntranceOnWorldMap(d, at)
    local point = at or d and ns.Entrance(d)
    if not point then return end
    if ns.db.mapEntrances then
        ns.entranceHighlight = { key = point.key or d.key, untilTime = GetTime() + ns.HIGHLIGHT_TIME }
    else
        ns.SetWaypoint(point, ns.DungeonName(d), "entrance")
    end
    wantWorld, shown = true, nil
    ns.UpdateWorldMapOverlay()
    ns.OpenMapAt(point.mapID)
    ns.RefreshMapPins() -- si el mapa ya estaba en esa zona, no se repinta solo
end

-- Clic en la entrada de una mazmorra en el mapa del mundo: su plano encima
function ns.ShowDungeonOnWorldMap(d)
    if not ns.DungeonMaps(d) then return end
    shown = d
    ns.UpdateWorldMapOverlay()
end

local function ForgetShown()
    if not shown then return end
    shown = nil
    ns.UpdateWorldMapOverlay()
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGIN")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        if not WorldMapFrame then return end
        WorldMapFrame:HookScript("OnShow", ns.UpdateWorldMapOverlay)
        WorldMapFrame:HookScript("OnHide", ForgetShown)
        -- Ir a otro mapa (migas, rueda) quita el plano abierto desde una entrada
        if WorldMapFrame.OnMapChanged then hooksecurefunc(WorldMapFrame, "OnMapChanged", ForgetShown) end
        return
    end
    wantWorld = not ns.db.worldMapPlan
    ns.UpdateWorldMapOverlay()
    C_Timer.After(1, ns.UpdateMiniPlan) -- tras saber en que instancia estas (Core/BossKills.lua)
end)

-- Opcion "Plano de la mazmorra en el mapa del mundo": vale ya, sin salir de la mazmorra
function ns.ApplyWorldMapPlan()
    wantWorld = not ns.db.worldMapPlan
    ns.UpdateWorldMapOverlay()
end

-- ==========================================
-- PLANO EN PANTALLA
-- ==========================================
-- Copia pequena del plano de la mazmorra en la que estas, mientras juegas (boton "En
-- pantalla" del plano en M). Sale sola al entrar en otra mazmorra hasta que la cierras (X).
-- Arrastrar la mueve; rueda, zoom; clic, planta siguiente (la sigue sola con tu posicion);
-- clic derecho mantenido, tamano. Sin barras de plantas ni de tamano: no caben.
local mini

local function SaveMini()
    local point, _, rel, x, y = mini:GetPoint()
    ns.db.miniPlanPos = { point, rel, x, y }
    ns.db.miniPlanScale = mini:GetScale()
end

local function MiniTitle()
    local plan = mini.plan
    local text = ns.DungeonName(plan.dungeon)
    if plan.floors and #plan.floors > 1 then text = text .. "  |cffd9c9a8" .. L.MAP_FLOOR_SHORT:format(plan.index) .. "|r" end
    mini.title:SetText(text)
end

local function CreateMini()
    mini = CreateFrame("Frame", "DungeonQuestAtlasMiniPlan", UIParent, "BackdropTemplate")
    ns.miniPlan = mini
    mini:SetSize(312, 230)
    mini:SetFrameStrata("MEDIUM")
    mini:SetClampedToScreen(true)
    mini:SetMovable(true)
    mini:EnableMouse(true)
    mini:RegisterForDrag("LeftButton")
    mini:SetScript("OnDragStart", mini.StartMoving)
    mini:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SaveMini() end)
    mini:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    mini:SetBackdropColor(0.03, 0.025, 0.02, 0.92)
    mini:SetBackdropBorderColor(0.55, 0.43, 0.24)
    mini.title = mini:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mini.title:SetPoint("TOPLEFT", 8, -7)
    mini.title:SetPoint("RIGHT", -24, 0)
    mini.title:SetJustifyH("LEFT")
    mini.title:SetWordWrap(false)
    local close = CreateFrame("Button", nil, mini, "UIPanelCloseButton")
    close:SetSize(20, 20)
    close:SetPoint("TOPRIGHT", 0, 0)
    close:SetScript("OnClick", function()
        ns.db.miniPlan = false
        mini:Hide()
    end)
    local plan = CreatePlan(mini, function(start)
        if start then mini:StartMoving() else mini:StopMovingOrSizing(); SaveMini() end
    end)
    plan.compact, plan.pinScale = true, 0.6
    plan.onRightClick = function() end -- el clic derecho es para el tamano
    plan.sizeBar:Hide()
    plan.questBar:Hide()
    plan.viewport:SetPoint("TOPLEFT", 5, -22)
    plan.viewport:SetPoint("BOTTOMRIGHT", -5, 5)
    local showFloor = plan.ShowFloor
    function plan:ShowFloor(index)
        showFloor(self, index)
        MiniTitle()
    end
    mini.plan = plan
    ns.AddTooltip(mini, L.MINI_PLAN_HINT)
    ns.EnableRightDragScale(mini, { mini, plan.viewport }, SaveMini)
    local pos = ns.db.miniPlanPos
    if pos then
        mini:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        mini:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -200, -220)
    end
    mini:SetScale(ns.db.miniPlanScale or 1)
    -- Jefes muertos al dia (ns.Refresh: tras cada cambio de misiones o jefes)
    hooksecurefunc(ns, "Refresh", function()
        if mini:IsShown() and plan.dungeon then plan:ShowFloor(plan.index) end
    end)
end

function ns.UpdateMiniPlan()
    local d = ns.db and ns.db.miniPlan and (ns.CurrentDungeon() or CurrentRaid())
    local floors = ns.DungeonMaps(d)
    if not floors then
        if mini then mini:Hide() end
        return
    end
    if not mini then CreateMini() end
    if mini.plan.dungeon ~= d then mini.plan:SetDungeon(d, floors) end
    mini:Show()
end
