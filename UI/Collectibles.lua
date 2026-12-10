local _, ns = ...
local L = ns.L

-- ==========================================
-- SECCION: COLECCION (objetos especiales)
-- ==========================================
-- Pestana de abajo de la ventana (contrato de seccion: SECTIONS en UI/MainFrame.lua).
-- Izquierda: las categorias (Objetos utiles, Juguetes, Monturas, Mascotas) como botones con
-- su icono y cuantos tienes, la barra de progreso de la elegida, el selector de faccion y la
-- lista de sus objetos (Data/Collectibles.lua): marca verde si ya lo tienes y, debajo del
-- nombre, de donde sale ("Mision", "Botin", "Ingenieria 250"...).
-- Derecha: la ficha del objeto elegido: cabecera con icono grande, estado y requisitos;
-- "Que hace" (la linea de Uso de su tooltip, del juego); "Como conseguirlo" en pasos
-- numerados, cada uno con su icono y, si lleva a algun sitio, su boton (abrir la mision o el
-- evento, ver la mazmorra, marcar en el mapa); y "Consejo" con las notas. Se desplaza con la rueda.
-- Guardado: ns.char.collect = { cat = "useful" | "toy" | "mount" | "pet", id = itemID elegido }.

local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:16:16|t"
local ENGINEERING = 3 -- subclase de receta del juego (Ingenieria)
local MAX_STEPS = 8
local CAT_ICON = {
    useful = 211527, -- Saco de dormir acogedor (icono del objeto)
    toy = 1973,      -- Orb of Deception
    mount = "Interface\\Icons\\Ability_Mount_RidingHorse",
    pet = "Interface\\Icons\\INV_Box_Birdcage_01",
}
-- Icono de cada clase de paso
local STEP_ICON = {
    quest = "Interface\\GossipFrame\\AvailableQuestIcon",
    chain = "Interface\\GossipFrame\\AvailableQuestIcon",
    drop = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",
    worlddrop = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",
    npc = "Interface\\GossipFrame\\VendorGossipIcon",
    prof = "Interface\\Icons\\Trade_Engineering",
    event = "Interface\\Icons\\INV_Misc_Gift_01",
    legacy = "Interface\\Icons\\INV_Misc_Book_09",
    store = "Interface\\Icons\\INV_Misc_Coin_01",
    promo = "Interface\\Icons\\INV_Misc_Gift_02",
    zone = "Interface\\Icons\\INV_Misc_Map_01",
    spots = "Interface\\Icons\\INV_Misc_Map_01",
    dungeon = "atlas:dungeon",
    container = "Interface\\Icons\\INV_Misc_Bag_10",
    craft = "Interface\\Icons\\Trade_Engineering",
    raredrop = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",
    rep = "Interface\\Icons\\Achievement_Reputation_01",
}
-- Resumen de una palabra bajo el nombre en la lista (clave de L por clase de paso)
local SUMMARY = { quest = "COL_SUB_QUEST", chain = "COL_SUB_QUEST", drop = "COL_SUB_DROP", worlddrop = "COL_SUB_DROP",
    npc = "COL_SUB_NPC", event = "COL_SUB_EVENT", legacy = "COL_SUB_LEGACY", store = "COL_SUB_STORE",
    promo = "COL_SUB_PROMO", spots = "COL_SUB_SPOTS", dungeon = "COL_SUB_DROP", container = "COL_SUB_DROP",
    raredrop = "COL_SUB_DROP", craft = "COL_SUB_CRAFT", rep = "COL_SUB_REP" }

local section

-- ------------------------------------------
-- Datos
-- ------------------------------------------

function ns.CollectibleOwned(c)
    if c.cat == "toy" and PlayerHasToy then
        local ok, has = pcall(PlayerHasToy, c.id)
        if ok and has then return true end
    end
    -- Monturas y mascotas aprendidas: los diarios, si el cliente los tiene (si no, el objeto en la bolsa)
    local mj, pj = C_MountJournal, C_PetJournal
    if c.cat == "mount" and mj and mj.GetMountFromItem and mj.GetMountInfoByID then
        local ok, mountID = pcall(mj.GetMountFromItem, c.id)
        if ok and mountID and select(11, mj.GetMountInfoByID(mountID)) then return true end
    elseif c.cat == "pet" and pj and pj.GetPetInfoByItemID and pj.GetNumCollectedInfo then
        local ok, species = pcall(function() return select(13, pj.GetPetInfoByItemID(c.id)) end)
        if ok and species and (pj.GetNumCollectedInfo(species) or 0) > 0 then return true end
    end
    local count = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(c.id, true))
        or (GetItemCount and GetItemCount(c.id, true)) or 0
    return count > 0
end

-- Los de la categoria que se ven: la faccion del selector y el buscador
function ns.CollectibleList(cat, search)
    local faction = ns.FactionFilter and ns.FactionFilter()
    if faction == "Both" then faction = nil end
    search = search and search ~= "" and search:lower() or nil
    local out = {}
    for _, c in ipairs(ns.Collectibles) do
        local okFaction = not (faction and c.faction and c.faction ~= faction)
        local name = search and (ns.ItemInfo(c.id).name or "")
        if (cat == nil or c.cat == cat) and okFaction and (not search or name:lower():find(search, 1, true)) then
            out[#out + 1] = c
        end
    end
    return out
end

local function QuestTitle(id) return ns.QuestTitle and ns.QuestTitle(id) or ("#" .. id) end

-- Abre la hoja de una mision si DQA la tiene; si no, nada
local function OpenQuest(id)
    local q = ns.Quests and ns.Quests[id]
    if not q then return false end
    if q.collect and ns.ShowCollectQuest then ns.ShowCollectQuest(id) return true end
    if q.event and ns.ShowEventQuest then ns.ShowEventQuest(q.event, id) else ns.ShowQuest(id) end
    return true
end

local function EventByKey(key)
    for _, ev in ipairs(ns.Events or {}) do if ev.key == key then return ev end end
end

local function ProfName()
    local f = C_Item and C_Item.GetItemSubClassInfo or GetItemSubClassInfo
    return f and f(9, ENGINEERING) or "Engineering"
end

-- Marca los sitios src[first..] de ese mapa (el primero con la guia elegida, los demas como
-- marcadores propios) y abre el mapa alli
local function MarkSpots(mapID, src, first, title)
    for i = first, #src do
        local p = { mapID = mapID, x = src[i][1], y = src[i][2] }
        if i == first then ns.SetWaypoint(p, title, "start") else ns.AddMarker(p, title, "start") end
    end
    if ns.OpenMapAt then ns.OpenMapAt(mapID) end
end

-- Un paso de "como conseguirlo": texto, accion (o nil), texto de su boton, objeto del tooltip
function ns.CollectibleLine(src)
    local kind = src[1]
    if kind == "quest" or kind == "chain" then
        local text = (kind == "quest" and L.COL_SRC_QUEST or L.COL_SRC_CHAIN):format(QuestTitle(src[2]))
        if ns.Quests and ns.Quests[src[2]] then
            return text, function() OpenQuest(src[2]) end, L.COL_ACT_QUEST
        end
        return text
    elseif kind == "drop" or kind == "npc" then
        local name = ns.PlaceName({ npcID = src[2], name = src[3] })
        local text = (kind == "drop" and L.COL_SRC_DROP or L.COL_SRC_NPC):format(name)
        if src[4] and ns.ZoneName then text = text .. " (" .. ns.ZoneName(src[4]) .. ")" end
        if src[4] and src[5] then
            return text, function() MarkSpots(src[4], src, 5, name) end, L.COL_ACT_MARK
        end
        return text
    elseif kind == "worlddrop" then
        return L.COL_SRC_WORLD:format(src[2])
    elseif kind == "prof" then
        local schematic = ns.ItemInfo(src[3]).name or ("#" .. src[3])
        return L.COL_SRC_PROF:format(ProfName(), src[2], schematic), nil, nil, src[3]
    elseif kind == "event" then
        local ev = EventByKey(src[2])
        local text = L.COL_SRC_EVENT:format(ev and ns.EventName and ns.EventName(ev) or src[2])
        if ev and ns.ShowEventQuest then
            return text, function() ns.ShowEventQuest(src[2]) end, L.COL_ACT_EVENT
        end
        return text
    elseif kind == "legacy" then
        return L.COL_SRC_LEGACY:format(src[2])
    elseif kind == "store" then
        return L.COL_SRC_STORE
    elseif kind == "promo" then
        return L.COL_SRC_PROMO
    elseif kind == "zone" then
        return L.COL_SRC_ZONE:format(ns.ZoneName and ns.ZoneName(src[2]) or "")
    elseif kind == "dungeon" then
        local d = ns.DungeonByKey and ns.DungeonByKey[src[2]]
        if not d then return "" end
        return L.COL_SRC_DUNGEON:format(ns.DungeonName(d)), function() ns.OpenDungeon(d) end, L.COL_ACT_DUNGEON
    elseif kind == "note" then
        return L[src[2]] or ""
    elseif kind == "container" then
        return L.COL_SRC_CONTAINER:format(ns.ItemInfo(src[2]).name or ("#" .. src[2])), nil, nil, src[2]
    elseif kind == "craft" then
        return L.COL_SRC_CRAFT
    elseif kind == "raredrop" then
        return L.COL_SRC_RAREDROP
    elseif kind == "rep" then
        local name = GetFactionInfoByID and GetFactionInfoByID(src[2]) or ("#" .. src[2])
        local text = L.COL_SRC_REP:format(name, _G["FACTION_STANDING_LABEL" .. src[3]] or src[3])
        if ns.ReputationsSection then
            return text, function() ns.ReputationsSection:OpenFaction(src[2]) end, L.COL_ACT_REP
        end
        return text
    elseif kind == "spots" then
        local mapID = src[2]
        local text = L.COL_SRC_SPOTS:format(#src - 2, ns.ZoneName and ns.ZoneName(mapID) or "")
        return text, function() MarkSpots(mapID, src, 3, L.COL_SPOT_TITLE) end, L.COL_ACT_MARK
    end
    return ""
end

-- De donde sale, en pocas palabras (bajo el nombre en la lista): el primer paso que no es nota
function ns.CollectibleSummary(c)
    for _, src in ipairs(c.src) do
        if src[1] == "prof" then return ProfName() .. " " .. src[2] end
        local key = SUMMARY[src[1]]
        if key then return L[key] end
    end
    return ""
end

-- "Que hace": las lineas de Uso / Equipar de su tooltip (del juego, en su idioma)
local function UseText(id)
    if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return nil end
    local ok, info = pcall(C_TooltipInfo.GetItemByID, id)
    if not (ok and type(info) == "table" and type(info.lines) == "table") then return nil end
    local out = {}
    for _, line in ipairs(info.lines) do
        local t = line.leftText
        if type(t) == "string" and ((ITEM_SPELL_TRIGGER_ONUSE and t:find(ITEM_SPELL_TRIGGER_ONUSE, 1, true) == 1)
            or (ITEM_SPELL_TRIGGER_ONEQUIP and t:find(ITEM_SPELL_TRIGGER_ONEQUIP, 1, true) == 1)) then
            out[#out + 1] = t
        end
    end
    return #out > 0 and table.concat(out, "\n") or nil
end

local function SetIcon(tex, icon)
    if type(icon) == "string" and icon:sub(1, 6) == "atlas:" then
        tex:SetAtlas(icon:sub(7))
    elseif type(icon) == "number" then
        tex:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(icon)) or ns.ItemInfo(icon).icon)
    else
        tex:SetTexture(icon)
    end
end

-- ------------------------------------------
-- Seccion
-- ------------------------------------------

local function State()
    ns.char.collect = ns.char.collect or {}
    local s = ns.char.collect
    if not tContains(ns.COLLECT_CATS, s.cat) then s.cat = "useful" end -- "all" de la primera version
    return s
end

local function CatName(cat) return L["COL_CAT_" .. cat:upper()] or cat end

local function Progress(cat)
    local list = ns.CollectibleList(cat)
    local have = 0
    for _, c in ipairs(list) do if ns.CollectibleOwned(c) then have = have + 1 end end
    return have, #list
end

function ns.CreateCollectSection(parent)
    section = { search = true }
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    section.frame = frame
    local spine = ns.BOOK and ns.BOOK.spine or 392
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    ns.SetSkin(bg, "book")

    -- Izquierda --------------------------------------------------------------
    local left = CreateFrame("Frame", nil, frame)
    left:SetPoint("TOPLEFT", 22, -20)
    left:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", spine - 16, 14)
    local leftW = spine - 16 - 22

    -- Categorias: 2 x 2 botones con icono, nombre y "x/y"
    local cats = {}
    local catW = math.floor((leftW - 6) / 2)
    for i, cat in ipairs(ns.COLLECT_CATS) do
        local b = CreateFrame("Button", nil, left)
        b:SetSize(catW, 36)
        b:SetPoint("TOPLEFT", ((i - 1) % 2) * (catW + 6), -math.floor((i - 1) / 2) * 40)
        b.box = ns.CreateDarkBox(b, 10)
        b.box:SetAllPoints()
        b.box:SetFrameLevel(b:GetFrameLevel())
        b.icon = b:CreateTexture(nil, "OVERLAY")
        b.icon:SetSize(26, 26)
        b.icon:SetPoint("LEFT", 6, 0)
        SetIcon(b.icon, CAT_ICON[cat])
        b.name = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.name:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
        b.name:SetText(CatName(cat))
        b.count = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.count:SetPoint("RIGHT", -8, 0)
        b.name:SetPoint("RIGHT", b.count, "LEFT", -4, 0)
        b.name:SetJustifyH("LEFT")
        b.name:SetWordWrap(false)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetPoint("TOPLEFT", 3, -3)
        hl:SetPoint("BOTTOMRIGHT", -3, 3)
        hl:SetColorTexture(1, 0.82, 0.3, 0.12)
        b:SetScript("OnClick", function()
            State().cat, State().id = cat, nil
            section.questID = nil
            if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
            ns.RefreshUI()
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(CatName(cat))
            local have, total = self.have or 0, self.total or 0
            GameTooltip:AddLine(total > 0 and L.COL_COUNT:format(have, total) or L.COL_SOON, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        b.cat = cat
        cats[i] = b
    end

    -- Barra de progreso de la categoria y selector de faccion
    local bar = CreateFrame("StatusBar", nil, left)
    bar:SetPoint("TOPLEFT", 2, -88)
    bar:SetSize(leftW - 100, 16)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetStatusBarColor(0.2, 0.7, 0.25)
    bar:SetMinMaxValues(0, 1)
    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetColorTexture(0, 0, 0, 0.6)
    local barText = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    barText:SetPoint("CENTER")
    local faction = ns.CreateFactionToggle(left, 22)
    faction:SetPoint("TOPRIGHT", left, "TOPRIGHT", -2, -85)

    local listArea = CreateFrame("Frame", nil, left)
    listArea:SetPoint("TOPLEFT", 0, -114)
    listArea:SetPoint("BOTTOMRIGHT")
    local empty = ns.PaperText(left, "GameFontNormal", ns.INK)
    empty:SetPoint("TOP", listArea, "TOP", 0, -40)
    empty:SetWidth(leftW - 40)
    empty:SetJustifyH("CENTER")

    local list = ns.CreateScrollList(listArea, ns.ITEM_ROW_HEIGHT + 4, function(row)
        local b = ns.CreateItemButton(row)
        b:SetPoint("TOPLEFT")
        b:SetPoint("RIGHT", -4, 0)
        b.onPlainClick = function(self)
            State().id = self.itemID
            section.questID = nil
            if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
            ns.RefreshUI()
        end
        row.item = b
        row.sel = row:CreateTexture(nil, "BACKGROUND")
        row.sel:SetAllPoints(b)
        row.sel:SetColorTexture(1, 0.8, 0.2, 0.25)
    end, function(row, c)
        ns.SetItemButton(row.item, c.id, nil, ns.CollectibleOwned(c) and CHECK or "")
        row.item.info:SetText(ns.CollectibleSummary(c) .. (c.faction and ("  " .. ns.FactionMarkup(c.faction, 14)) or ""))
        row.sel:SetShown(State().id == c.id)
    end)

    -- Derecha: la ficha, desplazable -------------------------------------------
    local sheetW = ns.BOOK.width - spine - 18 - 24
    local scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", spine + 18, -20)
    scroll:SetPoint("BOTTOMRIGHT", -24, 14)
    local sheet = CreateFrame("Frame", nil, scroll)
    sheet:SetSize(sheetW, 400)
    scroll:SetScrollChild(sheet)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, sheet:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - delta * 40)))
    end)

    -- Cabecera: icono grande, nombre, tipo y requisitos, estado
    local head = ns.CreateDarkBox(sheet, 12)
    head:SetPoint("TOPLEFT")
    head:SetSize(sheetW, 76)
    local bigIcon = CreateFrame("Button", nil, head)
    bigIcon:SetSize(54, 54)
    bigIcon:SetPoint("LEFT", 11, 0)
    bigIcon.tex = bigIcon:CreateTexture(nil, "ARTWORK")
    bigIcon.tex:SetAllPoints()
    bigIcon.border = bigIcon:CreateTexture(nil, "OVERLAY")
    bigIcon.border:SetTexture("Interface\\Common\\WhiteIconFrame")
    bigIcon.border:SetAllPoints()
    bigIcon:SetScript("OnEnter", function(self)
        if not self.itemID then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.itemID)
        GameTooltip:Show()
    end)
    bigIcon:SetScript("OnLeave", GameTooltip_Hide)
    bigIcon:SetScript("OnClick", function(self)
        local link = self.itemID and select(2, GetItemInfo(self.itemID))
        if link and HandleModifiedItemClick then HandleModifiedItemClick(link) end
    end)
    local title = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", bigIcon, "TOPRIGHT", 10, -1)
    title:SetPoint("RIGHT", -10, 0)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    local kindText = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    kindText:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -5)
    kindText:SetPoint("RIGHT", -10, 0)
    kindText:SetJustifyH("LEFT")
    local status = head:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    status:SetPoint("BOTTOMLEFT", bigIcon, "BOTTOMRIGHT", 10, 1)

    local whatHeader = ns.CreatePaperHeader(sheet, L.COL_WHAT)
    whatHeader:SetWidth(sheetW)
    local whatText = ns.PaperText(sheet, "GameFontNormal", ns.INK)
    whatText:SetWidth(sheetW - 8)
    whatText:SetJustifyH("LEFT")
    local howHeader = ns.CreatePaperHeader(sheet, L.COL_HOW)
    howHeader:SetWidth(sheetW)

    -- Pasos numerados: numero, icono de su clase, texto y boton si lleva a algun sitio
    local TEXT_W = sheetW - 50
    local steps = {}
    for i = 1, MAX_STEPS do
        local s = CreateFrame("Frame", nil, sheet)
        s:SetWidth(sheetW)
        s.num = ns.PaperText(s, "GameFontNormalLarge", ns.INK_HEADER)
        s.num:SetPoint("TOPLEFT", 2, -1)
        s.icon = s:CreateTexture(nil, "ARTWORK")
        s.icon:SetSize(18, 18)
        s.icon:SetPoint("TOPLEFT", 24, -1)
        s.text = ns.PaperText(s, "GameFontNormal", ns.INK)
        s.text:SetPoint("TOPLEFT", s.icon, "TOPRIGHT", 6, -2)
        s.text:SetWidth(TEXT_W)
        s.text:SetJustifyH("LEFT")
        s.button = CreateFrame("Button", nil, s, "UIPanelButtonTemplate")
        s.button:SetHeight(22)
        s.button:SetPoint("TOPLEFT", s.text, "BOTTOMLEFT", 0, -5)
        s.button:SetScript("OnClick", function(self) if self.action then self.action() end end)
        s.button.padMain = "PAD_SELECT"
        -- El esquema de una profesion: su tooltip al pasar el raton por el paso
        s:SetScript("OnEnter", function(self)
            if not self.itemID then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.itemID)
            GameTooltip:Show()
        end)
        s:SetScript("OnLeave", GameTooltip_Hide)
        steps[i] = s
    end

    -- Vista 3D de monturas y mascotas (c.display: displayID de su criatura, de Wowhead), como la
    -- de los jefes: arrastrar gira, la rueda acerca
    local MODEL_H = 220
    local preview = ns.CreateDarkBox(sheet, 12)
    preview:SetSize(sheetW, MODEL_H)
    local model = CreateFrame("PlayerModel", nil, preview)
    model:SetPoint("TOPLEFT", 6, -6)
    model:SetPoint("BOTTOMRIGHT", -6, 6)
    model:SetScript("OnModelLoaded", function(self)
        self:SetPortraitZoom(0)
        self:SetCamDistanceScale(self.distance or 1.6)
    end)
    model:EnableMouse(true)
    model:EnableMouseWheel(true)
    model:SetScript("OnMouseWheel", function(self, delta)
        self.distance = math.max(0.6, math.min(4, (self.distance or 1.6) - delta * 0.2))
        self:SetCamDistanceScale(self.distance)
    end)
    model:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
    model:SetScript("OnMouseUp", function(self) self.dragX = nil end)
    model:SetScript("OnUpdate", function(self)
        if not self.dragX then return end
        local x = GetCursorPosition()
        self.facing = (self.facing or 0.5) + (x - self.dragX) * 0.02
        self.dragX = x
        self:SetFacing(self.facing)
    end)

    -- Consejo: caja oscura con las notas
    local tip = ns.CreateDarkBox(sheet, 12)
    tip:SetWidth(sheetW)
    tip.icon = tip:CreateTexture(nil, "ARTWORK")
    tip.icon:SetSize(18, 18)
    tip.icon:SetPoint("TOPLEFT", 10, -9)
    tip.icon:SetTexture("Interface\\Common\\help-i")
    tip.title = tip:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    tip.title:SetPoint("LEFT", tip.icon, "RIGHT", 4, 0)
    tip.title:SetText(L.COL_TIP)
    tip.text = tip:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    tip.text:SetPoint("TOPLEFT", tip.icon, "BOTTOMLEFT", 2, -6)
    tip.text:SetWidth(sheetW - 26)
    tip.text:SetJustifyH("LEFT")

    local sheetEmpty = ns.PaperText(sheet, "GameFontNormal", ns.INK)
    sheetEmpty:SetPoint("TOP", 0, -60)
    sheetEmpty:SetWidth(sheetW - 40)
    sheetEmpty:SetJustifyH("CENTER")

    local function Place(region, prev, gap)
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -gap)
    end

    local function ShowDetail(c)
        local shown = c ~= nil
        head:SetShown(shown)
        whatHeader:Hide()
        whatText:Hide()
        howHeader:SetShown(shown)
        tip:Hide()
        preview:Hide()
        for _, s in ipairs(steps) do s:Hide() end
        sheetEmpty:SetShown(not shown)
        if not shown then return end

        local info = ns.ItemInfo(c.id)
        bigIcon.itemID = c.id
        bigIcon.tex:SetTexture(info.icon)
        local color = info.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[info.quality]
        if color and color.r then bigIcon.border:SetVertexColor(color.r, color.g, color.b) end
        title:SetText(ns.QualityColor(info.quality) .. (info.name or ("#" .. c.id)) .. "|r")
        local kind = { CatName(c.cat) }
        if c.faction then
            kind[#kind + 1] = ns.FactionMarkup(c.faction, 14) .. " " .. (c.faction == "Alliance" and L.FACTION_ALLIANCE or L.FACTION_HORDE)
        end
        if c.level then kind[#kind + 1] = L.COL_LEVEL:format(c.level) end
        kindText:SetText(table.concat(kind, "   ·   "))
        status:SetText(ns.CollectibleOwned(c) and (CHECK .. " |cff4fd24f" .. L.COL_OWNED .. "|r")
            or ("|cffc8b890" .. L.COL_NOT_OWNED .. "|r"))

        local total = 76 + 10
        local prev = head
        if c.display then
            Place(preview, head, 10)
            preview:Show()
            if model.display ~= c.display then -- solo al cambiar: cada refresco reiniciaba la animacion
                model.display = c.display
                model:ClearModel()
                model:SetDisplayInfo(c.display)
                model.distance, model.facing = 1.6, 0.5
                model:SetCamDistanceScale(1.6)
                model:SetFacing(0.5)
            end
            prev = preview
            total = total + 10 + MODEL_H
        end
        local use = UseText(c.id)
        if use then
            Place(whatHeader, prev, 14)
            whatHeader:Show()
            whatText:SetText(use)
            Place(whatText, whatHeader, 6)
            whatText:Show()
            prev = whatText
            total = total + 14 + 24 + 6 + (whatText:GetStringHeight() or 14)
        end
        Place(howHeader, prev, 14)
        total = total + 14 + 24

        -- Pasos (las notas, aparte: al consejo)
        local notes, n = {}, 0
        prev = howHeader
        for _, src in ipairs(c.src) do
            if src[1] == "note" then
                notes[#notes + 1] = L[src[2]] or ""
            elseif n < MAX_STEPS then
                n = n + 1
                local s = steps[n]
                local text, action, label, itemID = ns.CollectibleLine(src)
                s.num:SetText(n)
                SetIcon(s.icon, STEP_ICON[src[1]] or STEP_ICON.zone)
                s.text:SetText(text)
                s.itemID = itemID
                s:EnableMouse(itemID ~= nil)
                s.button.action = action
                s.button:SetShown(action ~= nil)
                if action then
                    s.button:SetText(label or L.COL_ACT_MARK)
                    local fs = s.button:GetFontString()
                    s.button:SetWidth(math.max(120, (fs and fs:GetStringWidth() or 90) + 30))
                end
                local h = math.max(20, (s.text:GetStringHeight() or 14) + 4) + (action and 29 or 0)
                s:SetHeight(h)
                Place(s, prev, 10)
                s:Show()
                prev = s
                total = total + 10 + h
            end
        end
        if #notes > 0 then
            tip.text:SetText(table.concat(notes, "\n\n"))
            local h = (tip.text:GetStringHeight() or 30) + 44
            tip:SetHeight(h)
            Place(tip, prev, 16)
            tip:Show()
            total = total + 16 + h
        end
        sheet:SetHeight(total + 10)
    end

    -- Hoja de mision (la de Mazmorras y Eventos) en lugar de la ficha: las misiones de monturas,
    -- mascotas y juguetes que no son de mazmorra (q.collect, Data/Collectibles.lua). Sus pasos
    -- de cadena vuelven aqui por ns.ShowQuest. Volver: a la ficha del objeto.
    local questPage = CreateFrame("Frame", nil, frame)
    questPage:SetPoint("TOPLEFT", spine + 18, -20)
    questPage:SetPoint("BOTTOMRIGHT", -24, 14)
    questPage:Hide()
    local back = CreateFrame("Button", nil, questPage, "UIPanelButtonTemplate")
    back:SetSize(110, 22)
    back:SetPoint("TOPLEFT")
    back:SetText("< " .. L.PAD_BACK)
    back:SetScript("OnClick", function()
        section.questID = nil
        ns.RefreshUI()
    end)
    local questArea = CreateFrame("Frame", nil, questPage)
    questArea:SetPoint("TOPLEFT", 0, -28)
    questArea:SetPoint("BOTTOMRIGHT")
    local questDetail = ns.CreateQuestDetail and ns.CreateQuestDetail(questArea)

    function ns.ShowCollectQuest(id)
        section.questID = id
        ns.ShowSection("collect")
        ns.RefreshUI()
    end

    function section:Crumbs()
        if self.questID then return { { name = ns.QuestTitle(self.questID) } } end
    end

    function section:Refresh()
        local state = State()
        local inQuest = self.questID ~= nil and questDetail ~= nil
        questPage:SetShown(inQuest)
        scroll:SetShown(not inQuest)
        if inQuest then questDetail:Show(self.questID) end
        if faction.Sync then faction:Sync() end
        for _, b in ipairs(cats) do
            local have, total = Progress(b.cat)
            b.have, b.total = have, total
            b.count:SetText(total > 0 and (have .. "/" .. total) or "—")
            local on = b.cat == state.cat
            b.box:SetBackdropBorderColor(on and 1 or 0.45, on and 0.82 or 0.38, on and 0.25 or 0.28)
            b.box:SetBackdropColor(on and 0.16 or 0.04, on and 0.11 or 0.03, on and 0.04 or 0.02, on and 0.95 or 0.8)
            b.name:SetTextColor(on and 1 or 0.85, on and 0.82 or 0.78, on and 0.1 or 0.62)
            b.icon:SetDesaturated(total == 0)
        end
        local items = ns.CollectibleList(state.cat, ns.GetSearch and ns.GetSearch())
        local have, total = Progress(state.cat)
        bar:SetMinMaxValues(0, math.max(1, total))
        bar:SetValue(have)
        barText:SetText(total > 0 and L.COL_COUNT:format(have, total) or "")
        empty:SetText(total == 0 and L.COL_SOON or L.COL_EMPTY)
        empty:SetShown(#items == 0)
        local chosen
        for _, c in ipairs(items) do if c.id == state.id then chosen = c end end
        chosen = chosen or items[1]
        state.id = chosen and chosen.id or nil
        list:SetItems(items)
        sheetEmpty:SetText("")
        ShowDetail(chosen)
        -- Arriba solo al cambiar de objeto: cada objeto que llega del servidor refresca
        if self.shownID ~= state.id then scroll:SetVerticalScroll(0) end
        self.shownID = state.id
    end

    function section:Home()
        section.questID = nil
        State().cat, State().id = "useful", nil
    end

    frame:SetScript("OnShow", function() section:Refresh() end)
    return section
end
