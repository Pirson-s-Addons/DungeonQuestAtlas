local _, ns = ...
local L = ns.L

-- ==========================================
-- SECCION: JcJ
-- ==========================================
-- Pestana de abajo de la ventana (contrato de seccion: SECTIONS en UI/MainFrame.lua).
-- Portada: una tarjeta por campo de batalla (su pantalla de carga) y la de Honor y rangos.
-- Campo de batalla: sus recompensas por nivel de reputacion (la tuya marcada) y los
-- suministros, con el intendente para marcarlo. Cada objeto, en la version de tu nivel; al
-- lado, todos sus niveles (gris los que ya pasaste, verde el tuyo, rojo los que faltan).
-- Honor y rangos: tu rango (el de la pestana JcJ del personaje), los conjuntos Premier por
-- clase (raro de nivel 55 a la izquierda y su mejora epica de nivel 60 a la derecha, con su
-- coste en el tooltip), las recompensas por rango y las armas de rango 14.
-- Filtros: el selector de faccion de siempre (Ambas = la tuya) y, en Honor, la clase.
-- Datos: Data/PvP.lua.

local unpack = unpack or table.unpack
local HEADER_H = 74
local HONOR_CARD = { key = "HONOR" }
local PVP_RANK_FACTION = 2800 -- la "faccion" del rango de honor (Camelot/PVPRankFrame.lua)
local FALLBACK = "Interface\\EncounterJournal\\UI-EJ-BACKGROUND-Default"
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t"
local CLASS_ICONS = "Interface\\GLUES\\CHARACTERCREATE\\UI-CharacterCreate-Classes"
local PIECE, PIECE_GAP = 34, 4
local NO_QUESTS = {} -- las piezas de tier piden un "set"; las de JcJ no tienen misiones

local function PlayerFaction()
    local f = UnitFactionGroup("player")
    return (f == "Alliance" or f == "Horde") and f or "Alliance"
end

-- La faccion que se ensena: la del selector o, con Ambas, la tuya
local function Side()
    return ns.FactionFilter and ns.FactionFilter() or PlayerFaction()
end

-- Las facciones de las listas: la del selector o, con Ambas, las dos (la tuya primero)
local function Sides()
    local f = ns.FactionFilter and ns.FactionFilter()
    if f then return { f } end
    local mine = PlayerFaction()
    return { mine, mine == "Alliance" and "Horde" or "Alliance" }
end

local function Level() return UnitLevel("player") or 1 end

function ns.PvPName(bg)
    if bg == HONOR_CARD then return L.PVP_HONOR end
    local ok, info = pcall(function() return C_Map.GetMapInfo(bg.uiMap) end)
    return ok and info and info.name and info.name ~= "" and info.name or bg.name
end

-- La version de tu nivel: la de mas nivel que ya puedes llevar (o la primera).
-- row: { itemID, nivel, itemID, nivel, ... }. Devuelve itemID, nivel e indice.
function ns.PvPVersion(row, level)
    local pick = 1
    for i = 3, #row, 2 do if row[i + 1] <= level then pick = i end end
    return row[pick], row[pick + 1], pick
end

-- "18 28 38 48 58": gris los que ya pasaste, verde el tuyo, rojo los que aun no
function ns.PvPLevelsText(row, level)
    local _, _, pick = ns.PvPVersion(row, level)
    local parts = {}
    for i = 1, #row, 2 do
        local lv = row[i + 1]
        if lv > 0 then
            local color = lv > level and "|cffff5050" or i == pick and "|cff40ff40" or "|cff909090"
            parts[#parts + 1] = color .. lv .. "|r"
        end
    end
    return table.concat(parts, " ")
end

-- Reputacion: nombre y nivel (1-8) de una faccion, del juego
local function Reputation(factionID)
    local ok, data = pcall(function() return C_Reputation.GetFactionDataByID(factionID) end)
    if ok and type(data) == "table" then return data.name, data.reaction end
    if GetFactionInfoByID then
        local name, _, standing = GetFactionInfoByID(factionID)
        return name, standing
    end
end

local function StandingLabel(n) return _G["FACTION_STANDING_LABEL" .. n] or tostring(n) end

-- Tu rango de honor: nivel, puntos y los que pide el siguiente
function ns.PvPRank()
    local ok, info = pcall(function() return C_MajorFactions.GetMajorFactionProgressionInfo(PVP_RANK_FACTION) end)
    if ok and type(info) == "table" then
        return info.renownLevel or 0, info.renownReputationEarned, info.renownLevelThreshold
    end
    return 0
end

-- "Rango 3: Sargento" con los textos del juego (como la pestana JcJ del personaje)
function ns.PvPRankTitle(rank, faction)
    if not rank or rank <= 0 then return PVP_RANK_0_NAME or "-" end
    local base = Enum and Enum.PvPRanks and Enum.PvPRanks.Rank_1
    local ok, title = pcall(function()
        return GetText("PVP_RANK_" .. (base + rank - 1) .. "_" .. (faction == "Alliance" and 1 or 0), UnitSex("player"))
    end)
    if ok and type(title) == "string" and title ~= "" and not title:find("^PVP_RANK_") then
        local okF, text = pcall(string.format, PVP_RANK_NUMBER_AND_TITLE or "%d: %s", rank, title)
        if okF then return text end
    end
    return (RANK or "Rank") .. " " .. rank
end

-- ------------------------------------------
-- Costes (tooltip de las piezas de honor)
-- ------------------------------------------

local function Number(n) return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end

local function ItemText(id)
    local info = ns.ItemInfo(id)
    return "|T" .. (info.icon or 134400) .. ":14:14|t " .. (info.name or ("#" .. id))
end

local function Cost(honor, mark, marks)
    local parts = {}
    if honor and honor > 0 then parts[#parts + 1] = Number(honor) .. " " .. (_G.HONOR or "Honor") end
    if mark then parts[#parts + 1] = marks .. " " .. ItemText(mark) end
    if #parts == 0 then return nil end
    return L.PVP_COST:format(table.concat(parts, " + "))
end

-- ------------------------------------------
-- Portada: tarjetas
-- ------------------------------------------

local COLS, CARD_W, CARD_H, GAP_X, TITLE, OFFSET_X, BANNER = 3, 236, 130, 14, 18, 0, false
local GAP_Y = 12

local function SetCardArt(card, bg)
    card.icon:Hide()
    if bg == HONOR_CARD then
        card.art:SetTexture(FALLBACK)
        card.art:SetTexCoord(0, 0.77, 0.1, 0.6)
        card.icon:SetAtlas(ns.FACTION_CREST[Side()])
        card.icon:Show()
        return
    end
    if card.art:SetTexture(bg.art) == false then
        card.art:SetTexture(FALLBACK)
        card.art:SetTexCoord(0, 0.77, 0.1, 0.6)
    else
        card.art:SetTexCoord(unpack(bg.crop))
    end
end

local function CreateCard(row, onSelect)
    local card = CreateFrame("Button", nil, row)
    card:SetSize(CARD_W, CARD_H)
    local frame = card:CreateTexture(nil, "BACKGROUND")
    frame:SetAllPoints()
    ns.SetEJTexture(frame, "InstanceButton")
    card.art = card:CreateTexture(nil, "BORDER")
    card.art:SetPoint("TOPLEFT", 6, -6)
    card.art:SetPoint("BOTTOMRIGHT", -6, 6)
    card.icon = card:CreateTexture(nil, "BORDER", nil, 2)
    card.icon:SetSize(64, 64)
    card.icon:SetPoint("CENTER", card.art, "CENTER", 0, -4)
    local shade = card:CreateTexture(nil, "ARTWORK")
    shade:SetAllPoints(card.art)
    if CreateColor and shade.SetGradient then
        shade:SetColorTexture(1, 1, 1, 1)
        shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.85), CreateColor(0, 0, 0, 0.25))
    else
        shade:SetColorTexture(0, 0, 0, 0.45)
    end
    local hl = card:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    ns.SetEJTexture(hl, "DungeonButtonHighlight")
    hl:SetBlendMode("ADD")
    card.name = card:CreateFontString(nil, "OVERLAY", "QuestTitleFontBlackShadow")
    ns.SetTitleFont(card.name, TITLE)
    card.name:SetPoint("TOPLEFT", 10, -12)
    card.name:SetPoint("TOPRIGHT", -10, -12)
    card.name:SetJustifyH("CENTER")
    card.name:SetMaxLines(2)
    card.name:SetTextColor(1, 0.82, 0)
    card.levels = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.levels:SetPoint("BOTTOMLEFT", 12, 11)
    card.size = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.size:SetPoint("BOTTOMRIGHT", -12, 11)
    card:SetScript("OnClick", function(self)
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN) end
        onSelect(self.bg)
    end)
    if BANNER then ns.MakeBannerCard(card, TITLE, card.size, card.levels) end
    return card
end

local function UpdateCard(card, bg)
    card.bg = bg
    SetCardArt(card, bg)
    ns.CropBannerArt(card.art, card)
    card.name:SetText(ns.PvPName(bg))
    if bg == HONOR_CARD then
        card.levels:SetText(ns.PvPRankTitle(ns.PvPRank(), Side()))
        card.size:SetText("")
        return
    end
    card.levels:SetText((Level() < bg.minLevel and "|cffff5050" or "") .. (LEVEL or "Level") .. " " .. bg.levels .. "|r")
    card.size:SetText(bg.size)
end

-- ------------------------------------------
-- Filas de las paginas
-- ------------------------------------------

-- Cabecera de grupo, sobre el papel
local function SetupHeader(row)
    row.header = ns.PaperText(row, "GameFontNormal", ns.INK_HEADER)
    ns.SetPaperTitleFont(row.header, 15)
    row.header:SetPoint("BOTTOMLEFT", 4, 6)
    row.line = row:CreateTexture(nil, "ARTWORK")
    row.line:SetColorTexture(ns.INK_HEADER[1], ns.INK_HEADER[2], ns.INK_HEADER[3], 0.45)
    row.line:SetHeight(1)
    row.line:SetPoint("BOTTOMLEFT", 0, 3)
    row.line:SetPoint("BOTTOMRIGHT", 0, 3)
end

local function ShowHeader(row, text)
    row.header:SetText(text or "")
    row.header:SetShown(text ~= nil)
    row.line:SetShown(text ~= nil)
end

-- ------------------------------------------
-- Seccion
-- ------------------------------------------

function ns.CreatePvPSection(parent)
    local section = {}
    local state = { key = nil }
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    section.frame = frame
    local spine = ns.BOOK and ns.BOOK.spine or 392

    local function Open(bg)
        state.key = bg.key
        ns.RefreshUI()
    end

    -- Portada ------------------------------------------------------------------
    local home = CreateFrame("Frame", nil, frame)
    home:SetAllPoints()
    local homeBg = home:CreateTexture(nil, "BACKGROUND")
    homeBg:SetAllPoints()
    ns.SetSkin(homeBg, "home")
    local band = home:CreateTexture(nil, "BORDER")
    band:SetPoint("TOPLEFT")
    band:SetPoint("TOPRIGHT")
    band:SetHeight(HEADER_H)
    band:SetColorTexture(0, 0, 0, 0.55)
    local title = home:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    ns.SetTitleFont(title, 24)
    title:SetPoint("TOPLEFT", 20, -12)
    title:SetText(L.TAB_PVP)
    local rankText = home:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    rankText:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -10)
    local homeFaction = ns.CreateFactionToggle(home, 22)
    homeFaction:SetPoint("TOPRIGHT", -20, -40)
    ns.CreateGridColumnsButton(home, "gridPvP"):SetPoint("RIGHT", homeFaction, "LEFT", -12, 0)

    COLS, CARD_W, CARD_H, GAP_X, TITLE, OFFSET_X, BANNER = ns.GridLayout("gridPvP", HEADER_H + 8)
    local gridArea = CreateFrame("Frame", nil, home)
    gridArea:SetPoint("TOP", 0, -(HEADER_H + 8))
    gridArea:SetPoint("BOTTOM", 0, 6)
    gridArea:SetWidth(ns.GRID_WIDTH + 24)
    local grid = ns.CreateScrollList(gridArea, CARD_H + GAP_Y, function(row)
        row.cards = {}
        for i = 1, COLS do
            local card = CreateCard(row, Open)
            card:SetPoint("TOPLEFT", OFFSET_X + (i - 1) * (CARD_W + GAP_X), 0)
            row.cards[i] = card
        end
    end, function(row, item)
        for i, card in ipairs(row.cards) do
            card:SetShown(item[i] ~= nil)
            if item[i] then UpdateCard(card, item[i]) end
        end
    end)

    -- Libro: cabecera comun a las dos paginas ----------------------------------
    local book = CreateFrame("Frame", nil, frame)
    book:SetAllPoints()
    local bookBg = book:CreateTexture(nil, "BACKGROUND")
    bookBg:SetAllPoints()
    ns.SetSkin(bookBg, "book")
    local head = book:CreateTexture(nil, "BORDER")
    head:SetPoint("TOPLEFT", 0, -11)
    head:SetPoint("TOPRIGHT", 0, -11)
    head:SetHeight(60)
    if CreateColor and head.SetGradient then
        head:SetColorTexture(1, 1, 1, 1)
        head:SetGradient("HORIZONTAL", CreateColor(0.08, 0.05, 0.02, 0.92), CreateColor(0.08, 0.05, 0.02, 0.55))
    else
        head:SetColorTexture(0.08, 0.05, 0.02, 0.85)
    end
    local iconBox = ns.CreateDarkBox(book, 10)
    iconBox:SetSize(48, 48)
    iconBox:SetPoint("TOPLEFT", 10, -17)
    local icon = iconBox:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", 3, -3)
    icon:SetPoint("BOTTOMRIGHT", -3, 3)
    local bookTitle = book:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    bookTitle:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 10, -4)
    bookTitle:SetJustifyH("LEFT")
    bookTitle:SetWordWrap(false)
    bookTitle:SetTextColor(unpack(ns.TITLE_LIGHT))
    local bookInfo = book:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bookInfo:SetPoint("TOPLEFT", bookTitle, "BOTTOMLEFT", 0, -6)
    bookInfo:SetPoint("RIGHT", book, "LEFT", spine + 60, 0)
    bookInfo:SetJustifyH("LEFT")
    bookInfo:SetWordWrap(false)
    local bookFaction = ns.CreateFactionToggle(book, 20)
    bookFaction:SetPoint("TOPRIGHT", head, "TOPRIGHT", -10, -8)
    local vendor = CreateFrame("Button", nil, book, "UIPanelButtonTemplate")
    vendor:SetSize(130, 22)
    vendor:SetPoint("TOPRIGHT", bookFaction, "BOTTOMRIGHT", 0, -6)
    vendor:SetText(L.PVP_VENDOR)
    vendor:SetScript("OnClick", function(self)
        local v = self.point
        if v and ns.SetWaypoint(v, v.name, "start") then ns.OpenMapAt(v.mapID) end
    end)
    vendor:SetScript("OnEnter", function(self)
        local v = self.point
        if not v then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(v.name, 1, 0.82, 0)
        GameTooltip:AddLine(ns.ZoneName(v.mapID) .. " " .. ns.FormatCoords(v), 1, 1, 1)
        GameTooltip:AddLine(L.PVP_VENDOR_TIP, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    vendor:SetScript("OnLeave", GameTooltip_Hide)
    -- Honor: la clase (como en los conjuntos de tier)
    local classMenu = CreateFrame("DropdownButton", nil, book, "WowStyle1DropdownTemplate")
    classMenu:SetWidth(150)
    classMenu:SetPoint("RIGHT", bookFaction, "LEFT", -12, 0)
    local function ClassName(c) return (LOCALIZED_CLASS_NAMES_MALE or {})[c] or c end
    if classMenu.SetupMenu then
        classMenu:SetupMenu(function(_, root)
            local function Get(v) return (ns.char.pvpClass or "mine") == v end
            local function Set(v) ns.char.pvpClass = v; ns.RefreshUI() end
            root:CreateRadio(L.TIER_MY_CLASS, Get, Set, "mine")
            root:CreateRadio(L.LOOT_CLASS_ALL, Get, Set, "all")
            for _, c in ipairs(ns.LOOT_CLASSES) do root:CreateRadio(ClassName(c), Get, Set, c) end
        end)
    end

    local body = CreateFrame("Frame", nil, book)
    body:SetPoint("TOPLEFT", 16, -78)
    body:SetPoint("BOTTOMRIGHT", -10, 14)
    local COL_W = spine - 16 - 24 -- ancho de una columna (una pagina)
    local RIGHT_X = spine + 8 - 16

    -- Una lista para las dos paginas: filas de cabecera, de objetos (dos por fila, uno en
    -- cada pagina), de conjunto, de rango y de armas
    local list = ns.CreateScrollList(body, ns.ITEM_ROW_HEIGHT + 4, function(row)
        SetupHeader(row)
        row.items = {}
        for i = 1, 2 do
            local b = CreateFrame("Button", nil, row)
            b:SetSize(COL_W, ns.ITEM_ROW_HEIGHT)
            b:SetPoint("TOPLEFT", i == 1 and 0 or RIGHT_X, -2)
            ns.SetupItemButton(b)
            row.items[i] = b
        end
        row.label = ns.PaperText(row, "GameFontNormal", ns.INK)
        row.label:SetWordWrap(false)
        row.label:SetPoint("TOPLEFT", 4, -4)
        row.classIcon = row:CreateTexture(nil, "ARTWORK")
        row.classIcon:SetSize(18, 18)
        row.classIcon:SetTexture(CLASS_ICONS)
        row.classIcon:SetPoint("TOPLEFT", 2, -2)
        -- Cada lado: "Nivel 55/60" y "Probar" en la linea del nombre y sus 8 piezas debajo.
        -- Todo el texto sobre el papel en tinta oscura (el color de clase no se leia).
        row.pieces, row.tags, row.try = {}, {}, {}
        for side = 1, 2 do
            local x = side == 1 and 4 or RIGHT_X + 16 -- la derecha, lejos de la sombra del lomo
            local right = x + 8 * (PIECE + PIECE_GAP) - PIECE_GAP
            -- Probar las 8 piezas de ese lado (UI/DressingRoom.lua)
            row.try[side] = ns.CreateTryOnButton(row)
            row.try[side]:SetPoint("TOPRIGHT", row, "TOPLEFT", right, -2)
            row.tags[side] = ns.PaperText(row, "GameFontNormal", ns.INK)
            if side == 1 then
                row.tags[side]:SetPoint("RIGHT", row.try[side], "LEFT", -8, 0)
            else
                row.tags[side]:SetPoint("TOPLEFT", x, -5)
            end
            for i = 1, 8 do
                local p = ns.CreateTierPiece(row)
                p:SetSize(PIECE, PIECE)
                p.x = x + (i - 1) * (PIECE + PIECE_GAP)
                row.pieces[(side - 1) * 8 + i] = p
            end
        end
    end, function(row, item)
        ShowHeader(row, item.header)
        for i, b in ipairs(row.items) do
            local r = item.rewards and item.rewards[i]
            b:SetShown(r ~= nil)
            if r then
                local id = ns.PvPVersion(r, Level())
                ns.SetItemButton(b, id)
                local kind = ns.ItemInfo(id).kind
                local levels = ns.PvPLevelsText(r, Level())
                b.info:SetText((kind and kind ~= "" and (kind .. "   ") or "") .. levels)
            end
        end
        -- Conjunto, rango o armas: piezas en una o dos filas de 8
        -- Conjunto: el nombre arriba y las piezas debajo; rango y armas: en una linea
        local pieces, y = item.pieces or {}, item.tags and -24 or -5
        for i, p in ipairs(row.pieces) do
            p:ClearAllPoints()
            p:SetPoint("TOPLEFT", p.x, y)
            local e = pieces[i]
            p:SetShown(e ~= nil)
            if e then ns.SetTierPiece(p, NO_QUESTS, i, e.id, e.tip) end
        end
        for side = 1, 2 do
            row.tags[side]:SetText(item.tags and item.tags[side] or "")
            local try = row.try[side]
            try:SetShown(item.tags ~= nil)
            if item.tags then
                try.ids, try.title = {}, item.title
                for i = 1, 8 do
                    local e = pieces[(side - 1) * 8 + i]
                    if e then try.ids[#try.ids + 1] = e.id end
                end
            end
        end
        row.label:SetText(item.label or "")
        local coords = item.class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[item.class]
        row.classIcon:SetShown(coords ~= nil)
        row.label:ClearAllPoints()
        row.label:SetPoint("TOPLEFT", coords and 26 or 4, item.tags and -5 or -15)
        if item.tags then row.label:SetPoint("RIGHT", row.tags[1], "LEFT", -8, 0) else row.label:SetPoint("RIGHT", row, "LEFT", RIGHT_X - 8, 0) end
        if coords then row.classIcon:SetTexCoord(unpack(coords)) end
    end)

    -- Paginas --------------------------------------------------------------------

    local function RewardRows(rows, list)
        for i = 1, #list, 2 do rows[#rows + 1] = { rewards = { list[i], list[i + 1] } } end
    end

    -- Con las dos facciones, cada cabecera lleva el emblema de la suya
    local function Head(text, side, sides)
        return #sides > 1 and (ns.FactionMarkup(side, 18) .. " " .. text) or text
    end

    local function BattlegroundRows(bg, sides)
        local rows = {}
        for _, side in ipairs(sides) do
            local t = bg[side]
            local _, standing = Reputation(t.faction)
            for n = 5, 8 do
                if t[n] then
                    rows[#rows + 1] = { header = Head(StandingLabel(n), side, sides)
                        .. (standing and standing >= n and ("  " .. CHECK) or ""), height = 30 }
                    RewardRows(rows, t[n])
                end
            end
            if t.supplies then
                rows[#rows + 1] = { header = Head(L.PVP_SUPPLIES, side, sides), height = 30 }
                RewardRows(rows, t.supplies)
            end
        end
        return rows
    end

    local function Classes()
        local choice, mine = ns.char.pvpClass or "mine", select(2, UnitClass("player"))
        if choice == "all" then
            local out = { mine }
            for _, c in ipairs(ns.LOOT_CLASSES) do if c ~= mine then out[#out + 1] = c end end
            return out
        end
        return { choice ~= "mine" and choice or mine }
    end

    -- Conjuntos, rangos y armas; con las dos facciones, cada bloque una vez por faccion
    local function SetRows(rows, H, side, sides)
        rows[#rows + 1] = { header = Head(L.PVP_SETS, side, sides), height = 30 }
        for _, class in ipairs(Classes()) do
            for _, set in ipairs(H.sets[side][class] or {}) do
                local pieces = {}
                for i = 2, #set do
                    local slot, rare, epic = set[i][1], set[i][2], set[i][3]
                    local c, s = H.slotCost[slot], H.seals[slot]
                    pieces[i - 1] = { id = rare, tip = { c and Cost(unpack(c)) } }
                    pieces[8 + i - 1] = { id = epic, tip = { s and L.PVP_UPGRADE:format(ItemText(s[1]), s[2], Number(s[3])),
                        L.PVP_UPGRADE_FROM:format(ItemText(rare)) } }
                end
                local name = ClassName(class) .. " - " .. set[1]
                rows[#rows + 1] = { label = name, title = name, class = class, pieces = pieces,
                    tags = { (LEVEL or "Level") .. " 55", (LEVEL or "Level") .. " 60" }, height = 64 }
            end
        end
    end

    local function RankRows(rows, H, side, sides)
        rows[#rows + 1] = { header = Head(L.PVP_RANK_REWARDS, side, sides), height = 30 }
        local ranks = {}
        for r in pairs(H.ranks[side]) do ranks[#ranks + 1] = r end
        table.sort(ranks)
        for _, r in ipairs(ranks) do
            local pieces = {}
            for i, e in ipairs(H.ranks[side][r]) do pieces[8 + i] = { id = e[1], tip = { Cost(e[2], e[3], e[4]) } } end
            rows[#rows + 1] = { label = ns.PvPRankTitle(r, side), pieces = pieces, height = 44 }
        end
    end

    local function WeaponRows(rows, H, side, sides)
        rows[#rows + 1] = { header = Head(L.PVP_WEAPONS, side, sides), height = 30 }
        local weapons = H.weapons[side]
        for i = 1, #weapons, 16 do
            local pieces = {}
            for k = 0, 15 do
                local e = weapons[i + k]
                if e then pieces[k + 1] = { id = e[1], tip = { Cost(e[2], e[3], e[4]) } } end
            end
            rows[#rows + 1] = { pieces = pieces, height = 44 }
        end
    end

    local function HonorRows(sides)
        local H, rows = ns.PvP.honor, {}
        for _, add in ipairs({ SetRows, RankRows, WeaponRows }) do
            for _, side in ipairs(sides) do add(rows, H, side, sides) end
        end
        return rows
    end

    local function RefreshBook(bg)
        local side = Side()
        bookTitle:SetText(ns.PvPName(bg))
        bookFaction:Sync()
        classMenu:SetShown(bg == HONOR_CARD)
        if bg == HONOR_CARD then
            icon:SetAtlas(ns.FACTION_CREST[side])
            local rank, points, next = ns.PvPRank()
            local text = ns.PvPRankTitle(rank, side)
            if points and next and next > 0 then text = text .. "   " .. Number(points) .. " / " .. Number(next) end
            bookInfo:SetText(text)
            vendor.point = ns.PvP.honor.vendors[side]
            local choice = ns.char.pvpClass or "mine"
            if classMenu.OverrideText then
                classMenu:OverrideText(choice == "mine" and L.TIER_MY_CLASS or choice == "all" and L.LOOT_CLASS_ALL or ClassName(choice))
            end
            list:SetItems(HonorRows(Sides()))
            return
        end
        if icon:SetTexture(bg.art) == false then icon:SetTexture(FALLBACK) end
        icon:SetTexCoord(0.3, 0.7, 0.25, 0.75)
        local t = bg[side]
        local repName, standing = Reputation(t.faction)
        bookInfo:SetText((LEVEL or "Level") .. " " .. bg.levels .. "   " .. bg.size
            .. (repName and ("   " .. repName .. ": " .. (standing and StandingLabel(standing) or "-")) or ""))
        vendor.point = t.vendor
        list:SetItems(BattlegroundRows(bg, Sides()))
    end

    local function Current()
        if state.key == HONOR_CARD.key then return HONOR_CARD end
        for _, bg in ipairs(ns.PvP.battlegrounds) do if bg.key == state.key then return bg end end
    end

    function section:Refresh()
        local bg = Current()
        if not bg then state.key = nil end
        home:SetShown(bg == nil)
        book:SetShown(bg ~= nil)
        if bg then return RefreshBook(bg) end
        homeFaction:Sync()
        rankText:SetText(ns.PvPRankTitle(ns.PvPRank(), Side()))
        local cards = {}
        for _, b in ipairs(ns.PvP.battlegrounds) do cards[#cards + 1] = b end
        cards[#cards + 1] = HONOR_CARD
        local rows = {}
        for i, c in ipairs(cards) do
            if (i - 1) % COLS == 0 then rows[#rows + 1] = {} end
            local r = rows[#rows]
            r[#r + 1] = c
        end
        grid:SetItems(rows)
    end

    -- Abre una pagina ("WSG", "AB", "DI", "AV", "HONOR"; nil, la portada)
    function ns.ShowPvP(key)
        state.key = key
        ns.ShowSection("pvp")
    end

    function section:Crumbs()
        local bg = Current()
        if bg then return { { name = ns.PvPName(bg) } } end
    end

    function section:Home()
        state.key = nil
    end

    -- Reputacion o rango que cambian, objetos que llegan: se ve al momento
    local events = CreateFrame("Frame", nil, frame)
    events:RegisterEvent("UPDATE_FACTION")
    events:RegisterEvent("BAG_UPDATE_DELAYED")
    events:SetScript("OnEvent", function() if frame:IsVisible() then ns.RefreshUI() end end)

    section.state, section.home, section.book = state, home, book
    return section
end
