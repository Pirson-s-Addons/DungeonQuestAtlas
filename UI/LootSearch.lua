local _, ns = ...
local L = ns.L

-- { cadena del juego para el nombre, trozos de la clave de GetItemStats, clave de L si
-- el juego no tiene nombre bueno }
local STATS = {
    { "ITEM_MOD_STAMINA_SHORT", { "STAMINA" } },
    { "ITEM_MOD_STRENGTH_SHORT", { "STRENGTH" } },
    { "ITEM_MOD_AGILITY_SHORT", { "AGILITY" } },
    { "ITEM_MOD_INTELLECT_SHORT", { "INTELLECT" } },
    { "ITEM_MOD_SPIRIT_SHORT", { "SPIRIT" } },
    { nil, { "POWER_REGEN0", "MANA_REGENERATION" }, "STAT_MP5" },
    { "ITEM_MOD_ATTACK_POWER_SHORT", { "ATTACK_POWER" } },
    { "ITEM_MOD_SPELL_POWER_SHORT", { "SPELL_POWER", "SPELL_DAMAGE", "SPELL_HEALING" } },
    { "ITEM_MOD_CRIT_RATING_SHORT", { "CRIT" } },
    { "ITEM_MOD_HIT_RATING_SHORT", { "HIT_RATING", "HIT_MELEE", "HIT_RANGED" } },
    { nil, { "HIT_SPELL", "SPELL_HIT" }, "STAT_SPELL_HIT" },
    { "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT", { "DEFENSE" } },
    { "ITEM_MOD_DODGE_RATING_SHORT", { "DODGE" } },
    { "ITEM_MOD_PARRY_RATING_SHORT", { "PARRY" } },
    { "ITEM_MOD_BLOCK_RATING_SHORT", { "BLOCK" } },
    { "RESISTANCE2_NAME", { "RESISTANCE2" } }, -- fuego
    { "RESISTANCE3_NAME", { "RESISTANCE3" } }, -- naturaleza
    { "RESISTANCE4_NAME", { "RESISTANCE4" } }, -- escarcha
    { "RESISTANCE5_NAME", { "RESISTANCE5" } }, -- sombras
    { "RESISTANCE6_NAME", { "RESISTANCE6" } }, -- arcano
    { nil, nil, "STAT_REFLECT", text = true }, -- devuelve dano al atacante (texto del tooltip, no hay clave)
}

-- Palabras del "Equipar:" que devuelve dano (en ingles y en el idioma del cliente): "atacante" y "dano",
-- o "reflejar" y "dano/hechizo"
local REFLECT = {
    enUS = { { "attacker", "damage" }, { "reflect", "damage" }, { "reflect", "spell" } },
    deDE = { { "angreifer", "schaden" }, { "reflekt", "schaden" }, { "reflekt", "zauber" } },
    frFR = { { "attaquant", "dégâts" }, { "assaillant", "dégâts" }, { "renvo", "sort" }, { "renvo", "dégâts" } },
    esES = { { "atacante", "daño" }, { "refleja", "daño" }, { "refleja", "hechizo" } },
    ptBR = { { "atacante", "dano" }, { "reflet", "dano" }, { "reflet", "feitiço" } },
    itIT = { { "attaccante", "dann" }, { "riflett", "dann" }, { "riflett", "incantesim" } },
    ruRU = { { "атакующ", "урон" }, { "отраж", "урон" }, { "отраж", "заклинан" } },
    koKR = { { "공격자", "피해" }, { "반사", "피해" }, { "반사", "주문" } },
    zhCN = { { "攻击者", "伤害" }, { "反射", "伤害" }, { "反射", "法术" } },
    zhTW = { { "攻擊者", "傷害" }, { "反射", "傷害" }, { "反射", "法術" } },
}
REFLECT.esMX = REFLECT.esES

ns.LOOT_STATS = STATS
local function StatName(stat)
    if stat[3] then return L[stat[3]] end
    local text = _G[stat[1]]
    return type(text) == "string" and text ~= "" and text or stat[1]
end

-- Armaduras: subclase de la clase 4 (tela 1, cuero 2, malla 3, placas 4)
local function ArmorName(sub)
    local get = (C_Item and C_Item.GetItemSubClassInfo) or _G.GetItemSubClassInfo
    return get and get(4, sub) or tostring(sub)
end

ns.LootStatName, ns.LootArmorName = StatName, ArmorName

-- ------------------------------------------
-- Datos de los objetos sin atascar el juego
-- ------------------------------------------
-- Pedir al servidor miles de objetos de golpe congela el juego (cada respuesta
-- refresca la ventana). Aqui nada se pide sin necesidad: la pagina abierta pide
-- solo sus 40 objetos, y buscar por nombre o estadistica los va pidiendo en
-- tandas pequenas (Loader) mientras se ve el buscador.

local function Cached(itemID)
    local cached = C_Item and C_Item.IsItemDataCachedByID
    if cached then return cached(itemID) and true or false end
    return true -- sin la API, GetItemInfo dira
end

local queue, queued, head = {}, {}, 1
local BATCH, EVERY = 20, 0.25 -- 80 objetos por segundo
local loader = CreateFrame("Frame")
loader:Hide()
local wait = 0
loader:SetScript("OnUpdate", function(self, delta)
    wait = wait + delta
    if wait < EVERY then return end
    wait = 0
    -- Con un PNJ de mision delante no se pide: retrasaria las recompensas de la entrega
    if QuestFrame and QuestFrame:IsShown() then return end
    local request = C_Item and C_Item.RequestLoadItemDataByID
    for _ = 1, BATCH do
        local id = queue[head]
        if not id then
            wipe(queue); head = 1
            return self:Hide()
        end
        head = head + 1
        if request and not Cached(id) then request(id) end
    end
end)
local function Want(itemID)
    if queued[itemID] then return end
    queued[itemID] = true
    queue[#queue + 1] = itemID
    loader:Show()
end
-- El buscador se cierra: lo que falte se deja de pedir
function ns.StopLootLoader()
    for i = head, #queue do queued[queue[i]] = nil end
    wipe(queue); head = 1
    loader:Hide()
end

-- Nombre en minusculas de un objeto cargado (nil si aun no)
local nameCache = {}
local function LowerName(itemID)
    if nameCache[itemID] then return nameCache[itemID] end
    if not Cached(itemID) then return nil end
    local name = ((C_Item and C_Item.GetItemInfo) or _G.GetItemInfo)(itemID)
    if not name then return nil end
    nameCache[itemID] = name:lower()
    return nameCache[itemID]
end

-- Claves de estadistica de un objeto, en mayusculas y juntas (una vez cargado). nil: sin cargar
local statCache = {}
local function StatKeys(itemID)
    if statCache[itemID] then return statCache[itemID] end
    local get = (C_Item and C_Item.GetItemStats) or _G.GetItemStats
    if not get then return "" end
    if not Cached(itemID) then return nil end
    local link = select(2, ((C_Item and C_Item.GetItemInfo) or _G.GetItemInfo)(itemID))
    if not link then return nil end
    local keys = {}
    for key in pairs(get(link) or {}) do keys[#keys + 1] = key end
    statCache[itemID] = table.concat(keys, " "):upper()
    return statCache[itemID]
end

-- Lineas verdes ("Equipar:", "Uso:") del objeto en minusculas, de los datos del tooltip (sin pintarlo:
-- C_TooltipInfo). nil: sin cargar. Los de tooltip roto (ns.BROKEN_TOOLTIP, UI/Items.lua) no se leen
local textCache = {}
local function EffectText(itemID)
    if textCache[itemID] then return textCache[itemID] end
    if ns.BROKEN_TOOLTIP and ns.BROKEN_TOOLTIP[itemID] then return "" end
    local get = C_TooltipInfo and C_TooltipInfo.GetItemByID
    if not get then return "" end
    if not Cached(itemID) then return nil end
    local ok, data = pcall(get, itemID)
    local parts = {}
    for _, line in ipairs(ok and data and data.lines or {}) do
        local text = ns.PlainText and ns.PlainText(line.leftText) or line.leftText
        local c = line.leftColor
        if type(text) == "string" and c and c.g and c.g > 0.9 and (c.r or 0) < 0.2 then parts[#parts + 1] = text:lower() end
    end
    textCache[itemID] = table.concat(parts, "\n")
    return textCache[itemID]
end

local function Reflects(text)
    local locale = GetLocale and GetLocale() or "enUS"
    for _, set in ipairs({ REFLECT.enUS, locale ~= "enUS" and REFLECT[locale] or nil }) do
        for _, pair in ipairs(set) do
            if text:find(pair[1], 1, true) and text:find(pair[2], 1, true) then return true end
        end
    end
    return false
end

-- nil: aun sin cargar
local function HasStat(itemID, stat)
    if stat.text then
        local text = EffectText(itemID)
        if not text then return nil end
        return Reflects(text)
    end
    local keys = StatKeys(itemID)
    if not keys then return nil end
    for _, piece in ipairs(stat[2]) do
        if keys:find(piece, 1, true) then return true end
    end
    return false
end

-- Orden fijo que no pide nada al servidor: por mazmorra (la de su primera fuente, de la más cercana
-- a tu nivel a la más lejana), lo que se equipa primero, jefe y objeto
local ordered
ns.On("PLAYER_LEVEL_UP", function() ordered = nil end)
local function Ordered()
    if ordered then return ordered end
    local rank, level = {}, UnitLevel("player") or 60
    for i, d in ipairs(ns.Dungeons) do rank[d] = math.max(0, d.minLevel - level, level - d.maxLevel) * 100 + i end
    for i, r in ipairs(ns.Raids or {}) do rank[r] = (60 - level) * 100 + 50 + i end
    local key = {}
    local instant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
    ordered = {}
    for itemID, sources in pairs(ns.AllSourceItems()) do
        local e = sources[1]
        local loc = instant and select(4, instant(itemID))
        key[itemID] = { rank[e.d] or 99999, (not loc or loc == "" or loc == "INVTYPE_NON_EQUIP" or loc == "INVTYPE_NON_EQUIP_IGNORE") and 1 or 0, e.boss or 999 }
        ordered[#ordered + 1] = itemID
    end
    table.sort(ordered, function(a, b)
        local ka, kb = key[a], key[b]
        for i = 1, 3 do if ka[i] ~= kb[i] then return ka[i] < kb[i] end end
        return a < b
    end)
    return ordered
end

ns.LOOT_PAGE_SIZE = 40
ns.LOOT_MIN_SEARCH = 2 -- letras para buscar por nombre (una sola pediria todo el botin)

-- upgrades: solo lo que te mejora, de mas a menos (UI/Blocks.lua, ns.UpgradeGain); all: sin paginas
-- filters: search (nombre), stat (indice de STATS), armor (subclase de armadura), slots (huecos INVTYPE
-- de una ranura de la ventana de personaje),
-- class (solo lo que esa clase lleva, ns.ClassCanUse), favorites, page.
-- Devuelve los objetos de la pagina, el total, cuantos faltan por cargar (para saber si tienen
-- el nombre o la estadistica; se van pidiendo) y el numero de paginas
function ns.SearchLoot(filters)
    local search = (filters.search or ""):lower()
    if #search < ns.LOOT_MIN_SEARCH then search = "" end
    local instant = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
    local found, loading = {}, 0
    for _, itemID in ipairs(Ordered()) do
        local ok = not filters.favorites or ns.IsFavorite(itemID)
        if ok and (filters.armor or filters.slots) then
            local _, _, _, equipLoc, _, classID, subID = instant(itemID)
            if filters.armor then ok = classID == 4 and subID == filters.armor end
            if ok and filters.slots then ok = filters.slots[equipLoc] or false end
        end
        if ok and filters.class then ok = ns.ClassCanUse(itemID, filters.class) end
        if ok and filters.stat then
            ok = HasStat(itemID, STATS[filters.stat])
            if ok == nil then loading = loading + 1; Want(itemID) end
        end
        if ok and search ~= "" then
            local name = LowerName(itemID)
            if not name then loading = loading + 1; Want(itemID) end
            ok = name ~= nil and name:find(search, 1, true) ~= nil
        end
        if ok and filters.upgrades then
            local gain = ns.UpgradeGain(itemID)
            if gain == nil then loading = loading + 1; Want(itemID) end
            ok = gain ~= nil and gain ~= false
        end
        if ok then found[#found + 1] = itemID end
    end
    if filters.upgrades then
        table.sort(found, function(a, b)
            local ga, gb = ns.UpgradeGain(a), ns.UpgradeGain(b)
            if ga ~= gb then return ga > gb end
            return a < b
        end)
    end
    local total = #found
    if filters.all then return found, total, loading end
    local pages = math.max(1, math.ceil(total / ns.LOOT_PAGE_SIZE))
    local page = math.min(math.max(filters.page or 1, 1), pages)
    local first = (page - 1) * ns.LOOT_PAGE_SIZE
    local shown = {}
    for i = first + 1, math.min(first + ns.LOOT_PAGE_SIZE, total) do shown[#shown + 1] = { id = found[i] } end
    return shown, total, loading, pages, page
end
