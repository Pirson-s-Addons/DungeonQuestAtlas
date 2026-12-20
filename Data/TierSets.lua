local _, ns = ...

-- ==========================================
-- CONJUNTOS DE TIER (pagina "Conjuntos de tier" de la portada, UI/TierSets.lua)
-- ==========================================
-- Por clase, las ocho piezas en este orden: cabeza, hombros, pecho, munecas,
-- manos, cintura, piernas, pies. Tier 0 (Dungeon Set 1) cae de jefes de
-- mazmorra: su jefe sale del botin de Data/Bosses.lua. Tier 0.5 (Dungeon Set 2)
-- es la recompensa de los cuatro cambios de la cadena de Tier 0.5 (misiones
-- 8905-9022, una por clase y paso; los nombres son los mismos para todas).
-- Sin Tier 2: la Onyxia de Forever no suelta los cascos de Classic, sino los Corrupted Helm
-- (fichas de Forever, botin de Data/Raids.lua). Si llegan mas tiers o mas piezas, van aqui.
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
}

-- Tier 1 de Forever (bandas): varios conjuntos por clase (uno por rol), seis piezas en este orden:
-- cabeza, hombros, pecho, manos, piernas, pies. Cada pieza se cambia por la ficha "Corrupted ...
-- of the Warden / Sentinel / Harbinger" de su ranura (botin de Data/Raids.lua). Los 108 IDs de las
-- piezas y las 18 fichas, comprobados en la API de tooltips de Wowhead Forever (11-12-2026): clase,
-- ranura y orden; las fichas dicen sus clases. Conjuntos y roles: ForeverDungeonJournal 3.0.7.
-- role: TANK, HEALER, MELEE o CASTER (sin role: la clase solo tiene uno).
ns.RaidTier = {
    key = "T1", tier = "1",
    -- [ranura] = { Warden, Sentinel, Harbinger }
    tokens = {
        { 279031, 279032, 279033 }, -- casco
        { 279028, 279029, 279030 }, -- hombros
        { 279024, 279025, 279026 }, -- pecho
        { 279034, 279035, 279036 }, -- guantes
        { 279037, 279038, 279039 }, -- piernas
        { 279040, 279041, 279042 }, -- botas
    },
    -- Mision que cambia la ficha por tu pieza (Data/Raids.lua), una por grupo de clases (Wowhead Forever)
    quests = {
        { 98970, 98974, 98969 },
        { 99004, 98979, 98981 },
        { 99020, 99025, 99019 },
        { 99008, 99010, 99015 },
        { 99033, 99030, 99027 },
        { 99042, 99039, 99036 },
    },
    group = { HUNTER = 1, MAGE = 1, DRUID = 1, PALADIN = 2, ROGUE = 2, PRIEST = 2, WARRIOR = 3, SHAMAN = 3, WARLOCK = 3 },
    WARRIOR = {
        { name = "Battlegear of Glory", role = "MELEE", 280904, 280903, 280902, 280899, 280901, 280900 },
        { name = "Battleplate of Glory", role = "TANK", 280910, 280909, 280908, 280905, 280907, 280906 },
    },
    PALADIN = {
        { name = "Justice Battlegear", role = "MELEE", 280930, 280929, 280928, 280925, 280927, 280926 },
        { name = "Justice Armor", role = "HEALER", 280936, 280935, 280934, 280931, 280933, 280932 },
        { name = "Justice Battleplate", role = "TANK", 280937, 280942, 280941, 280938, 280940, 280939 },
    },
    HUNTER = { { name = "Wildstalker Armor", 280898, 280897, 280896, 280893, 280895, 280894 } },
    ROGUE = { { name = "Grimstitch Armor", 280877, 280876, 280879, 280875, 280872, 280878 } },
    PRIEST = {
        { name = "Vestments of Conviction", role = "HEALER", 280918, 280917, 280912, 280913, 280915, 280914 },
        { name = "Raiments of Conviction", role = "CASTER", 280924, 280923, 280919, 280920, 280922, 280921 },
    },
    SHAMAN = {
        { name = "The Spiritcaller", role = "HEALER", 280951, 280944, 280950, 280949, 280947, 280945 },
        { name = "The Spiritcaller's Rage", role = "MELEE", 280957, 280956, 280955, 280952, 280954, 280953 },
        { name = "The Spiritcaller's Storm", role = "CASTER", 280963, 280962, 280961, 280958, 280960, 280959 },
    },
    MAGE = { { name = "Manaflare Regalia", 280455, 280454, 280450, 280451, 280453, 280452 } },
    WARLOCK = { { name = "Demonheart Raiment", 280887, 280882, 280883, 280888, 280886, 280889 } },
    DRUID = {
        { name = "Grovekeeper Raiment", role = "HEALER", 280977, 280976, 280974, 280965, 280971, 280967 },
        { name = "Grovekeeper Rage", role = "TANK", 280986, 280987, 280988, 280991, 280989, 280990 },
        { name = "Grovekeeper Eclipse", role = "CASTER", 280998, 280999, 281000, 281003, 281001, 281002 },
        { name = "Grovekeeper Ferocity", role = "MELEE", 280992, 280993, 280994, 280997, 280995, 280996 },
    },
}

local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }

-- Pieza de Tier 1 -> { set, clase, ranura }; ficha -> { ranura, grupo }
local raidPiece, raidToken
local function BuildRaid()
    raidPiece, raidToken = {}, {}
    local t = ns.RaidTier
    for _, c in ipairs(CLASSES) do
        for _, set in ipairs(t[c] or {}) do
            for slot, id in ipairs(set) do raidPiece[id] = { set = set, class = c, slot = slot } end
        end
    end
    for slot, ids in ipairs(t.tokens) do
        for group, id in ipairs(ids) do raidToken[id] = { slot = slot, group = group } end
    end
end

-- La ficha que da una pieza de Tier 1 (itemID), o nil
function ns.RaidTierToken(id)
    if not raidPiece then BuildRaid() end
    local e = raidPiece[id]
    return e and ns.RaidTier.tokens[e.slot][ns.RaidTier.group[e.class]]
end

-- Clases de una ficha de Tier 1 ({ "HUNTER", "MAGE", "DRUID" }) y su ranura, o nil
function ns.RaidTierTokenClasses(id)
    if not raidToken then BuildRaid() end
    local e = raidToken[id]
    if not e then return end
    local list = {}
    for _, c in ipairs(CLASSES) do if ns.RaidTier.group[c] == e.group then list[#list + 1] = c end end
    return list, e.slot
end

-- La mision que cambia una ficha de Tier 1 por la pieza, o nil
function ns.RaidTierQuest(id)
    if not raidToken then BuildRaid() end
    local e = raidToken[id]
    return e and ns.RaidTier.quests[e.slot][e.group] or nil
end

-- Los conjuntos de Tier 1 de una clase, en orden
function ns.RaidTierSets(class) return ns.RaidTier[class] or {} end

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
    if not e then
        if not raidPiece then BuildRaid() end
        local r = raidPiece[id]
        if not r then return end
        e = { ns.RaidTier.tier, r.set.name, r.class }
    end
    -- El nombre del conjunto en el idioma del juego si lo da (setID del objeto)
    local get = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
    local setID = get and select(16, get(id))
    local name = setID and C_Item and C_Item.GetItemSetInfo and C_Item.GetItemSetInfo(setID)
    return ns.L.TIER_N:format(e[1]), type(name) == "string" and name ~= "" and name or e[2], e[3] -- y su clase
end

-- Nivel al que sale solo el icono de la portada (los conjuntos son de nivel 50 y pico)
ns.TIER_ICON_LEVEL = 50

-- Recompensa de las misiones de Tier 1: las piezas de tu clase (una por conjunto, a elegir)
do
    local mine = UnitClass and select(2, UnitClass("player"))
    for slot, ids in ipairs(ns.RaidTier.tokens) do
        for group, token in ipairs(ids) do
            local id = ns.RaidTierQuest(token)
            local q = id and ns.Quests[id]
            if q then
                local pieces = {}
                for _, c in ipairs(q.classes) do
                    if c == mine or ns.RaidTier.group[mine] ~= group then
                        for _, set in ipairs(ns.RaidTierSets(c)) do pieces[#pieces + 1] = set[slot] end
                    end
                end
                q[#pieces > 1 and "choice" or "rewards"] = pieces
            end
        end
    end
end
