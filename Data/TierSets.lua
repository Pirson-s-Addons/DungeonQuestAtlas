local _, ns = ...

-- ==========================================
-- CONJUNTOS DE TIER (pagina "Conjuntos de tier" de la portada, UI/TierSets.lua)
-- ==========================================
-- Por clase, sus conjuntos: las ocho piezas en este orden: cabeza, hombros, pecho, munecas,
-- manos, cintura, piernas, pies. Tier 0 (Dungeon Set 1) cae de jefes de
-- mazmorra: su jefe sale del botin de Data/Bosses.lua. Tier 0.5 (Dungeon Set 2)
-- es la recompensa de los cuatro cambios de la cadena de Tier 0.5 (misiones
-- de Data/Quests.lua, una por faccion, clase y paso): uno por funcion (role), y no son las piezas de
-- Classic. Sacados de lo que dan esas misiones (respuesta del servidor) y de lo que llevan sus bolsas.
-- Sin Tier 2: la Onyxia de Forever no suelta los cascos de Classic, sino los Corrupted Helm
-- (fichas de Forever, botin de Data/Raids.lua). Si llegan mas tiers o mas piezas, van aqui.
-- tier: el numero que se ensena ("Tier %s", ns.ItemTier).
-- name: el nombre ingles del conjunto, hasta que el juego de el suyo. role: TANK, HEALER, MELEE o CASTER
-- (sin role: la clase solo tiene uno).

ns.TierSets = {
    {
        key = "T0", tier = "0",
        WARRIOR = { { name = "Battlegear of Valor", 16731, 16733, 16730, 16735, 16737, 16736, 16732, 16734 } },
        PALADIN = { { name = "Lightforge Armor", 16727, 16729, 16726, 16722, 16724, 16723, 16728, 16725 } },
        HUNTER = { { name = "Beaststalker Armor", 16677, 16679, 16674, 16681, 16676, 16680, 16678, 16675 } },
        ROGUE = { { name = "Shadowcraft Armor", 16707, 16708, 16721, 16710, 16712, 16713, 16709, 16711 } },
        PRIEST = { { name = "Vestments of the Devout", 16693, 16695, 16690, 16697, 16692, 16696, 16694, 16691 } },
        SHAMAN = { { name = "The Elements", 16667, 16669, 16666, 16671, 16672, 16673, 16668, 16670 } },
        MAGE = { { name = "Magister's Regalia", 16686, 16689, 16688, 16683, 16684, 16685, 16687, 16682 } },
        WARLOCK = { { name = "Dreadmist Raiment", 16698, 16701, 16700, 16703, 16705, 16702, 16699, 16704 } },
        DRUID = { { name = "Wildheart Raiment", 16720, 16718, 16706, 16714, 16717, 16716, 16719, 16715 } },
    },
    {
        key = "T05", tier = "0.5",
        WARRIOR = {
            { name = "Battlegear of Heroism", role = "MELEE", 226860, 226858, 226862, 226863, 226861, 226864, 226859, 226857 },
            { name = "Battlegear of Heroism", role = "TANK", 226869, 226867, 226872, 226865, 226870, 226866, 226868, 226871 },
        },
        PALADIN = {
            { name = "Soulforge Armor", role = "MELEE", 226976, 226969, 226973, 226970, 226975, 226971, 226972, 226974 },
            { name = "Soulforge Armor", role = "HEALER", 226981, 226979, 226984, 226977, 226982, 226978, 226980, 226983 },
            { name = "Soulforge Armor", role = "TANK", 226989, 226987, 226992, 226985, 226990, 226986, 226988, 226991 },
        },
        HUNTER = { { name = "Beastmaster Armor", 226887, 226884, 226886, 226885, 226883, 226888, 226882, 226881 } },
        ROGUE = { { name = "Darkmantle Armor", 226829, 226826, 226825, 226830, 226828, 226832, 226827, 226831 } },
        PRIEST = {
            { name = "Vestments of the Virtuous", role = "HEALER", 226947, 226951, 226945, 226949, 226950, 226948, 226946, 226952 },
            { name = "Vestments of the Virtuous", role = "CASTER", 226957, 226955, 226960, 226953, 226958, 226954, 226956, 226959 },
        },
        SHAMAN = {
            { name = "The Five Thunders", role = "HEALER", 227013, 227011, 227016, 227009, 227014, 227010, 227012, 227015 },
            { name = "The Five Thunders", role = "MELEE", 227021, 227019, 227024, 227017, 227022, 227018, 227020, 227023 },
            { name = "The Five Thunders", role = "CASTER", 227002, 227003, 227004, 227001, 227006, 227008, 227005, 227007 },
        },
        MAGE = { { name = "Sorcerer's Regalia", 226935, 226936, 226932, 226929, 226930, 226934, 226933, 226931 } },
        WARLOCK = { { name = "Deathmist Raiment", 226909, 226912, 226906, 226907, 226911, 226905, 226910, 226908 } },
        DRUID = {
            { name = "Feralheart Raiment", role = "HEALER", 226786, 226785, 226783, 226782, 226784, 226780, 226787, 226781 },
            { name = "Feralheart Raiment", role = "TANK", 226801, 226798, 226804, 226796, 226802, 226797, 226799, 226803 },
            { name = "Feralheart Raiment", role = "CASTER", 226773, 226778, 226776, 226775, 226777, 226772, 226779, 226774 },
            { name = "Feralheart Raiment", role = "MELEE", 226792, 226790, 226795, 226788, 226793, 226789, 226791, 226794 },
        },
        -- Que cambio de la cadena da cada pieza (indice en quests), en el orden de las piezas
        pieceQuest = { 4, 3, 4, 1, 2, 2, 3, 3 },
        -- An Earnest Proposition, Just Compensation, Anthion's Parting Words, Saving the Best for Last
        quests = {
            Alliance = { WARRIOR = { 84154, 84170, 84186, 84202 }, PALADIN = { 84150, 84166, 84182, 84198 }, HUNTER = { 84148, 84164, 84180, 84196 }, ROGUE = { 84152, 84168, 84184, 84200 }, PRIEST = { 84151, 84167, 84183, 84199 }, SHAMAN = { 97447, 97448, 97449, 97450 }, MAGE = { 84149, 84165, 84181, 84197 }, WARLOCK = { 84153, 84169, 84185, 84201 }, DRUID = { 84147, 84163, 84179, 84195 } },
            Horde = { WARRIOR = { 84162, 84178, 84194, 84210 }, PALADIN = { 97411, 97412, 97413, 97414 }, HUNTER = { 84156, 84172, 84188, 84204 }, ROGUE = { 84159, 84175, 84191, 84207 }, PRIEST = { 84158, 84174, 84190, 84206 }, SHAMAN = { 84160, 84176, 84192, 84208 }, MAGE = { 84157, 84173, 84189, 84205 }, WARLOCK = { 84161, 84177, 84193, 84209 }, DRUID = { 84155, 84171, 84187, 84203 } },
        },
    },
}

-- Tier 1 de Forever (bandas): varios conjuntos por clase (uno por rol), seis piezas en este orden:
-- cabeza, hombros, pecho, manos, piernas, pies. Cada pieza se cambia por la ficha "Corrupted ...
-- of the Warden / Sentinel / Harbinger" de su ranura (botin de Data/Raids.lua). Los 108 IDs de las
-- piezas y las 18 fichas, comprobados en la API de tooltips de Wowhead Forever (11-12-2026): clase,
-- ranura y orden; las fichas dicen sus clases. Conjuntos y roles: otra guía.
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

-- Pieza -> { tier, set, class, slot }; ficha de Tier 1 -> { slot, group }
local pieces, tokens
local function Build()
    pieces, tokens = {}, {}
    for _, tier in ipairs({ ns.TierSets[1], ns.TierSets[2], ns.RaidTier }) do
        for _, c in ipairs(CLASSES) do
            for _, set in ipairs(tier[c]) do
                for slot, id in ipairs(set) do pieces[id] = { tier = tier, set = set, class = c, slot = slot } end
            end
        end
    end
    for slot, ids in ipairs(ns.RaidTier.tokens) do
        for group, id in ipairs(ids) do tokens[id] = { slot = slot, group = group } end
    end
end
local function Piece(id)
    if not pieces then Build() end
    return pieces[id]
end
local function Token(id)
    if not tokens then Build() end
    return tokens[id]
end

-- La ficha que da una pieza de Tier 1 (itemID), o nil
function ns.RaidTierToken(id)
    local e = Piece(id)
    return e and e.tier == ns.RaidTier and e.tier.tokens[e.slot][e.tier.group[e.class]] or nil
end

-- La mision que da una pieza de Tier 0.5 (no cae de nadie), la de tu faccion o la que estes mirando; o nil
function ns.TierQuest(id)
    local e = Piece(id)
    local quests = e and e.tier.pieceQuest and e.tier.quests[ns.FactionFilter() or UnitFactionGroup("player")]
    return quests and quests[e.class][e.tier.pieceQuest[e.slot]]
end

-- Clases de una ficha de Tier 1 ({ "HUNTER", "MAGE", "DRUID" }) y su ranura, o nil
function ns.RaidTierTokenClasses(id)
    local e = Token(id)
    if not e then return end
    local list = {}
    for _, c in ipairs(CLASSES) do if ns.RaidTier.group[c] == e.group then list[#list + 1] = c end end
    return list, e.slot
end

-- La mision que cambia una ficha de Tier 1 por la pieza, o nil
function ns.RaidTierQuest(id)
    local e = Token(id)
    return e and ns.RaidTier.quests[e.slot][e.group] or nil
end

-- Los conjuntos de Tier 1 de una clase, en orden
function ns.RaidTierSets(class) return ns.RaidTier[class] or {} end

-- "Tier 0.5", el nombre del conjunto y su clase ("WARRIOR") de un objeto, o nil (UI/ItemSource.lua, UI/Items.lua)
function ns.ItemTier(id)
    local e = Piece(id)
    if e then return ns.L.TIER_N:format(e.tier.tier), ns.TierSetName(e.set), e.class end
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
