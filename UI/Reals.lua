local _, ns = ...
local L = ns.L

-- ==========================================
-- REALES DE UNDERMINE
-- ==========================================
-- El vendedor, las recompensas con su coste y cuantas monedas tienes. Las pinta la pestana de
-- Coleccion (UI/ExtraPages.lua); que jefes las sueltan y cuantas: Core/RunLog.lua (ns.RealBosses,
-- ns.REAL_WORTH).
-- Hechos: objetos y clases, tooltips de Wowhead Forever; vendedor, Wowhead Forever y
-- otra guía (display); costes, esa y la guia de method.gg (16-12-2026), que
-- coinciden en todo menos en la caja (solo el primero). Los tramos de precio estan tambien en
-- ItemExtendedCost del cliente (moneda 3469).
local VENDOR = { npcID = 227853, name = "Pix Xizzix", display = 121329, mapID = 1434, x = 28.4, y = 75.8 }
ns.REAL_VENDOR = VENDOR
-- { titulo (texto del juego o clave de L), coste, { itemID, "CLASE CLASE" }, ... }; sin clase, para todas
ns.RealRewards = {
    { "INVTYPE_WAIST", 100, { 272393, "PRIEST MAGE WARLOCK" }, { 272394, "PRIEST" }, { 272395, "ROGUE" },
        { 272396, "DRUID" }, { 272398, "DRUID" }, { 272401, "DRUID" }, { 272397, "HUNTER" },
        { 272399, "SHAMAN" }, { 272402, "SHAMAN" }, { 272410, "SHAMAN" }, { 272403, "WARRIOR" },
        { 272404, "PALADIN" }, { 272405, "PALADIN" } },
    { "INVTYPE_TRINKET", 125, { 272437 }, { 272438 }, { 272439 }, { 272440 } },
    { "INVTYPE_FINGER", 75, { 272406 }, { 272407 }, { 272408 }, { 272409 } },
    { "INVTYPE_CLOAK", 75, { 272411 }, { 272413 }, { 272414 }, { 272415 } },
    { "LOOT_RELICS", 50, { 272427, "DRUID" }, { 272428, "DRUID" }, { 272429, "DRUID" }, { 272430, "DRUID" },
        { 272431, "SHAMAN" }, { 272432, "SHAMAN" }, { 272433, "SHAMAN" },
        { 272434, "PALADIN" }, { 272435, "PALADIN" }, { 272436, "PALADIN" } },
    { "LOOT_OTHER", 5, { 272151 } },
}

-- Las que tienes: la moneda del juego o, si el cliente no la da, el objeto
function ns.RealOwned()
    local get = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo
    local info = get and get(ns.REAL_CURRENCY)
    local count = C_Item and C_Item.GetItemCount
    return info and tonumber(ns.PlainText(info.quantity)) or count and count(ns.REAL_ITEM, true) or 0
end

-- Filas de la lista para una clase ("mine", "all" o una): cabecera de cada grupo y sus objetos
function ns.RealRewardRows(choice)
    local class = choice == "mine" and select(2, UnitClass("player")) or choice
    local rows = {}
    for _, group in ipairs(ns.RealRewards) do
        local first = true
        for i = 3, #group do
            local id, classes = group[i][1], group[i][2]
            if choice == "all" or not classes or classes:find(class, 1, true) then
                if first then rows[#rows + 1] = { header = _G[group[1]] or L[group[1]], height = 30 } end
                first = false
                rows[#rows + 1] = { id = id, cost = group[2] }
            end
        end
    end
    return rows
end
