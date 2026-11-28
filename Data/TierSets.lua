local _, ns = ...

-- ==========================================
-- CONJUNTOS DE TIER (pagina "Conjuntos de tier" de la portada, UI/TierSets.lua)
-- ==========================================
-- Por clase, las ocho piezas en este orden: cabeza, hombros, pecho, munecas,
-- manos, cintura, piernas, pies. Tier 0 (Dungeon Set 1) cae de jefes de
-- mazmorra: su jefe sale del botin de Data/Bosses.lua. Tier 0.5 (Dungeon Set 2)
-- es la recompensa de los cuatro cambios de la cadena de Tier 0.5 (misiones
-- 8905-9022, una por clase y paso; los nombres son los mismos para todas).
-- Tier 2: en Forever solo el casco, que suelta Onyxia (botin de Data/Raids.lua); el resto
-- cae en Alanegra, que Forever no tiene. Si llegan mas tiers o mas piezas, van aqui.
-- tier: el numero que se ensena ("Tier %s", ns.ItemTier).
-- name: el nombre ingles del conjunto, hasta que el juego de el suyo.

ns.TierSets = {
    {
        key = "T0", tier = "0",
        WARRIOR = { 16731, 16733, 16730, 16735, 16737, 16736, 16732, 16734, name = "Battlegear of Valor" },
        PALADIN = { 16727, 16729, 16726, 16722, 16724, 16723, 16728, 16725, name = "Lightforge Armor" },
        HUNTER = { 16677, 16679, 16674, 16681, 16676, 16680, 16678, 16675, name = "Beaststalker Armor" },
        ROGUE = { 16707, 16708, 16721, 16710, 16712, 16713, 16709, 16711, name = "Shadowcraft Armor" },
        PRIEST = { 16693, 16695, 16690, 16697, 16692, 16696, 16694, 16691, name = "Vestments of the Devout" },
        SHAMAN = { 16667, 16669, 16666, 16671, 16672, 16673, 16668, 16670, name = "The Elements" },
        MAGE = { 16686, 16689, 16688, 16683, 16684, 16685, 16687, 16682, name = "Magister's Regalia" },
        WARLOCK = { 16698, 16701, 16700, 16703, 16705, 16702, 16699, 16704, name = "Dreadmist Raiment" },
        DRUID = { 16720, 16718, 16706, 16714, 16717, 16716, 16719, 16715, name = "Wildheart Raiment" },
    },
    {
        key = "T05", tier = "0.5",
        WARRIOR = { 21999, 22001, 21997, 21996, 21998, 21994, 22000, 21995, name = "Battlegear of Heroism" },
        PALADIN = { 22091, 22093, 22089, 22088, 22090, 22086, 22092, 22087, name = "Soulforge Armor" },
        HUNTER = { 22013, 22016, 22060, 22011, 22015, 22010, 22017, 22061, name = "Beastmaster Armor" },
        ROGUE = { 22005, 22008, 22009, 22004, 22006, 22002, 22007, 22003, name = "Darkmantle Armor" },
        PRIEST = { 22080, 22082, 22083, 22079, 22081, 22078, 22085, 22084, name = "Vestments of the Virtuous" },
        SHAMAN = { 22097, 22101, 22102, 22095, 22099, 22098, 22100, 22096, name = "The Five Thunders" },
        MAGE = { 22065, 22068, 22069, 22063, 22066, 22062, 22067, 22064, name = "Sorcerer's Regalia" },
        WARLOCK = { 22074, 22073, 22075, 22071, 22077, 22070, 22072, 22076, name = "Deathmist Raiment" },
        DRUID = { 22109, 22112, 22113, 22108, 22110, 22106, 22111, 22107, name = "Feralheart Raiment" },
        -- Que cambio de la cadena da cada pieza (indice en quests), en el orden de las piezas
        pieceQuest = { 4, 3, 4, 1, 2, 2, 3, 3 },
        -- An Earnest Proposition, Just Compensation, Anthion's Parting Words, Saving the Best for Last
        quests = { 8909, 8934, 8955, 9003 },
        questNames = { "An Earnest Proposition", "Just Compensation", "Anthion's Parting Words", "Saving the Best for Last" },
    },
    {
        key = "T2", tier = "2",
        WARRIOR = { 16963, name = "Battlegear of Wrath" },
        PALADIN = { 16955, name = "Judgement Armor" },
        HUNTER = { 16939, name = "Dragonstalker Armor" },
        ROGUE = { 16908, name = "Bloodfang Armor" },
        PRIEST = { 16921, name = "Vestments of Transcendence" },
        SHAMAN = { 16947, name = "The Ten Storms" },
        MAGE = { 16914, name = "Netherwind Regalia" },
        WARLOCK = { 16929, name = "Nemesis Raiment" },
        DRUID = { 16900, name = "Stormrage Raiment" },
    },
}

-- "Tier 2", el nombre del conjunto y su clase ("WARRIOR") de un objeto, o nil (UI/ItemSource.lua, UI/Items.lua)
local byItem
function ns.ItemTier(id)
    if not byItem then
        byItem = {}
        for _, set in ipairs(ns.TierSets) do
            for _, c in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
                for _, item in ipairs(set[c] or {}) do byItem[item] = { set.tier, set[c].name, c } end
            end
        end
    end
    local e = byItem[id]
    if not e then return end
    -- El nombre del conjunto en el idioma del juego si lo da (setID del objeto)
    local get = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
    local setID = get and select(16, get(id))
    local name = setID and C_Item and C_Item.GetItemSetInfo and C_Item.GetItemSetInfo(setID)
    return ns.L.TIER_N:format(e[1]), type(name) == "string" and name ~= "" and name or e[2], e[3] -- y su clase
end

-- Nivel al que sale solo el icono de la portada (los conjuntos son de nivel 50 y pico)
ns.TIER_ICON_LEVEL = 50
