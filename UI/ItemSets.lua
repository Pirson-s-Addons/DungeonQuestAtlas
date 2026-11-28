local _, ns = ...
local L = ns.L

-- ==========================================
-- CONJUNTOS DE OBJETOS (pestana lateral "Conjuntos" de Mazmorras y Bandas)
-- ==========================================
-- Los conjuntos con alguna pieza en el botin de la mazmorra o banda (Data/ItemSets.lua):
-- su nombre (el del juego si lo da), cuantas piezas tienes y sus piezas, tambien las que
-- caen en otro sitio (el tooltip dice de donde). "Probar" y su vista previa, como en los
-- conjuntos de tier (UI/DressingRoom.lua). El filtro "Conjuntos" del botin usa ns.ItemSetOf.

local PIECE, GAP, ROW_H = 34, 4, 66

local bySet, byItem -- setID -> conjunto; itemID -> conjunto
local function Index()
    if bySet then return end
    bySet, byItem = {}, {}
    for _, s in ipairs(ns.ItemSets) do
        bySet[s[1]] = s
        for i = 3, #s do byItem[s[i]] = s end
    end
end

function ns.ItemSetOf(itemID)
    Index()
    return itemID and byItem[itemID]
end

-- Nombre del conjunto: el del juego si lo da, si no el ingles de los datos
function ns.ItemSetName(set)
    local name = C_Item and C_Item.GetItemSetInfo and C_Item.GetItemSetInfo(set[1])
    return type(name) == "string" and name ~= "" and name or set[2]
end

-- Las piezas que el atlas sabe de donde salen (las demas no estan en Forever)
function ns.ItemSetPieces(set)
    local list = {}
    for i = 3, #set do
        if ns.ItemSources(set[i]) then list[#list + 1] = set[i] end
    end
    return list
end

-- Conjuntos con alguna pieza en esta mazmorra o banda (d: su tabla de Data/Dungeons.lua o Data/Raids.lua)
local cache = {}
function ns.ItemSetsIn(d)
    if cache[d] then return cache[d] end
    local list = {}
    for _, set in ipairs(ns.ItemSets) do
        local here = false
        for i = 3, #set do
            for _, e in ipairs(ns.ItemSources(set[i]) or {}) do
                if e.d == d and not e.quest then here = true break end
            end
            if here then break end
        end
        if here then list[#list + 1] = set end
    end
    cache[d] = list
    return list
end

-- ------------------------------------------
-- Panel
-- ------------------------------------------

-- Pagina derecha del libro. Lo usan Mazmorras (SetDungeon) y Bandas (Set).
function ns.CreateSetsPanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints()
    local header = ns.CreatePaperHeader(panel, L.LOOT_SETS)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    local area = CreateFrame("Frame", nil, panel)
    area:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -4)
    area:SetPoint("BOTTOMRIGHT")
    local list = ns.CreateScrollList(area, ROW_H, function(row)
        row.name = ns.PaperText(row, "GameFontNormal", ns.INK)
        row.name:SetPoint("TOPLEFT", 2, -5)
        row.name:SetWordWrap(false)
        row.try = ns.CreateTryOnButton(row)
        row.try:SetPoint("TOPRIGHT", -2, -2)
        row.count = ns.PaperText(row, "GameFontNormal", ns.INK)
        row.count:SetPoint("RIGHT", row.try, "LEFT", -8, 0)
        row.name:SetPoint("RIGHT", row.count, "LEFT", -6, 0)
        row.pieces = {}
        for i = 1, 8 do
            local p = ns.CreateTierPiece(row)
            p:SetSize(PIECE, PIECE)
            p:SetPoint("TOPLEFT", 2 + (i - 1) * (PIECE + GAP), -26)
            row.pieces[i] = p
        end
    end, function(row, set)
        local name, ids, owned = ns.ItemSetName(set), ns.ItemSetPieces(set), 0
        for i, p in ipairs(row.pieces) do
            p:SetShown(ids[i] ~= nil)
            if ids[i] and ns.SetTierPiece(p, {}, i, ids[i], {}) then owned = owned + 1 end
        end
        row.name:SetText(name)
        row.count:SetText(owned .. "/" .. #ids)
        row.try.ids, row.try.title = ids, name
    end)

    function panel:Set(d)
        list:SetItems(ns.ItemSetsIn(d))
    end
    function panel:SetDungeon(d) self:Set(d) end -- contrato de los paneles de Mazmorras
    return panel
end

-- Icono de la pestana: la primera pieza del primer conjunto
function ns.ItemSetsIcon(d)
    local set = ns.ItemSetsIn(d)[1]
    local id = set and ns.ItemSetPieces(set)[1]
    return id and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id) or "Interface\\Icons\\INV_Chest_Chain_05"
end
