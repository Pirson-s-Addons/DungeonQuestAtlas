local _, ns = ...
local L = ns.L

-- ==========================================
-- ESTADO DE LAS MISIONES Y FILTROS
-- ==========================================

ns.STATUS_COMPLETED = "COMPLETED"
ns.STATUS_READY = "READY" -- en el registro con los objetivos hechos: falta entregarla
ns.STATUS_IN_LOG = "IN_LOG"
ns.STATUS_AVAILABLE = "AVAILABLE"
ns.STATUS_BLOCKED = "BLOCKED"
-- Orden de la leyenda: el de una mision de principio a fin
ns.STATUS_ORDER = { "AVAILABLE", "IN_LOG", "READY", "COMPLETED", "BLOCKED" }

-- Hecha. q.alt: otras misiones que cumplen el mismo paso (vale con una de ellas)
local function IsCompleted(id)
    if C_QuestLog.IsQuestFlaggedCompleted(id) then return true end
    local q = ns.Quests and ns.Quests[id]
    for _, other in ipairs(q and q.alt or {}) do
        if C_QuestLog.IsQuestFlaggedCompleted(other) then return true end
    end
    return false
end
ns.IsQuestDone = IsCompleted

local function IsInLog(id)
    return C_QuestLog.GetLogIndexForQuestID(id) ~= nil
end

local function IsReady(id)
    return C_QuestLog.IsComplete and C_QuestLog.IsComplete(id) and true or false
end

-- Misiones de clase: q.classes = { "WARLOCK", ... } (fichas de UnitClass).
-- Nombres en el idioma del cliente y, si color, en el de la clase.
function ns.ClassNames(q, color)
    local names = {}
    for _, token in ipairs(q.classes or {}) do
        local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[token] or token
        local c = color and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
        names[#names + 1] = c and c.colorStr and ("|c%s%s|r"):format(c.colorStr, name) or name
    end
    return #names > 0 and table.concat(names, ", ") or nil
end

-- q.rep = { factionID, nivel (1 Odiado ... 4 Neutral ... 8 Exaltado) }: "Requiere Madera
-- Muerta - Neutral" con los textos del juego, en verde si lo tienes y en rojo si no.
function ns.RepRequirement(q)
    local rep = q.rep
    if not (rep and ITEM_REQ_REPUTATION and C_Reputation and C_Reputation.GetFactionDataByID) then return nil end
    local data = C_Reputation.GetFactionDataByID(rep[1])
    local label = _G["FACTION_STANDING_LABEL" .. rep[2]]
    if not (data and data.name and label) then return nil end
    local ok = (data.reaction or 0) >= rep[2]
    return (ok and "|cff1a6b1a" or "|cff8c1a0d") .. ITEM_REQ_REPUTATION:format(data.name, label) .. "|r"
end

function ns.IsMyClass(q)
    if not q.classes then return true end
    local _, mine = UnitClass("player")
    for _, token in ipairs(q.classes) do
        if token == mine then return true end
    end
    return false
end

-- Misiones de profesion (q.profession) y de raza (q.notRaces: las razas que no la pueden coger).
-- Profesion: por su linea de habilidad (igual en todos los idiomas); el nombre, el del hechizo.
local PROFESSIONS = {
    MINING = { line = 186, spell = 2575 }, BLACKSMITHING = { line = 164, spell = 2018 },
    LEATHERWORKING = { line = 165, spell = 2108 }, TAILORING = { line = 197, spell = 3908 },
    ALCHEMY = { line = 171, spell = 2259 }, ENGINEERING = { line = 202, spell = 4036 },
    ENCHANTING = { line = 333, spell = 7411 }, SKINNING = { line = 393, spell = 8613 },
    HERBALISM = { line = 182, spell = 2366 },
}
function ns.ProfessionName(token)
    local p = PROFESSIONS[token]
    local name = p and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(p.spell)
    return ns.PlainText(name) or token
end

function ns.HasProfession(token)
    local p = PROFESSIONS[token]
    if not p or not GetProfessions or not GetProfessionInfo then return true end -- sin forma de saberlo: no se bloquea
    local list = { GetProfessions() }
    for i = 1, 6 do
        local index = list[i]
        if index then
            local skillLine = select(7, GetProfessionInfo(index))
            if skillLine == p.line then return true end
        end
    end
    return false
end

function ns.IsMyRace(q)
    if not q.notRaces then return true end
    local _, race = UnitRace("player")
    for _, token in ipairs(q.notRaces) do
        if token == race then return false end
    end
    return true
end

-- La puede hacer este personaje: su clase, su raza y su profesion
function ns.IsForMe(q)
    return ns.IsMyClass(q) and ns.IsMyRace(q) and (not q.profession or ns.HasProfession(q.profession))
end

-- Ya no se puede hacer: q.lostIf es la mision que la cierra al entregarla sin hacer esta
function ns.IsQuestLost(id)
    local q = ns.Quests[id]
    return q ~= nil and q.lostIf ~= nil and IsCompleted(q.lostIf) and not IsCompleted(id) and not IsInLog(id)
end

-- Mision previa opcional (breadcrumb): solo te manda a quien da la siguiente; no cuenta en la cadena
function ns.IsBreadcrumb(id)
    local q = ns.Quests[id]
    return q ~= nil and q.breadcrumb == true
end

-- Los pasos obligatorios de una cadena (sin las previas opcionales), para numerarla y seguirla
function ns.RequiredSteps(chain)
    local list = {}
    for _, id in ipairs(type(chain) == "table" and chain or {}) do
        if not ns.IsBreadcrumb(id) then list[#list + 1] = id end
    end
    return list
end

-- Devuelve el estado y, si esta bloqueada, el motivo
function ns.QuestStatus(id)
    if IsCompleted(id) then return ns.STATUS_COMPLETED end
    if IsInLog(id) then return IsReady(id) and ns.STATUS_READY or ns.STATUS_IN_LOG end
    local q = ns.Quests[id] or {}
    if q.unavailable then return ns.STATUS_BLOCKED, L.BLOCKED_UNAVAILABLE end
    if ns.IsQuestLost(id) then return ns.STATUS_BLOCKED, L.BLOCKED_LOST end
    if not ns.IsMyClass(q) then return ns.STATUS_BLOCKED, L.BLOCKED_CLASS:format(ns.ClassNames(q)) end
    if not ns.IsMyRace(q) then return ns.STATUS_BLOCKED, L.BLOCKED_RACE end
    if q.profession and not ns.HasProfession(q.profession) then
        return ns.STATUS_BLOCKED, L.BLOCKED_PROFESSION:format(ns.ProfessionName(q.profession))
    end
    for _, pre in ipairs(q.prereqs or {}) do
        if not IsCompleted(pre) then return ns.STATUS_BLOCKED, L.BLOCKED_PREREQ end
    end
    if q.minLevel and UnitLevel("player") < q.minLevel then
        return ns.STATUS_BLOCKED, L.BLOCKED_LEVEL:format(q.minLevel)
    end
    return ns.STATUS_AVAILABLE
end

-- faction: "Alliance", "Horde" o nil (todas)
function ns.MatchesFaction(entry, faction)
    return not faction or not entry.faction or entry.faction == "Both" or entry.faction == faction
end

-- Misiones de una mazmorra que se ven con los filtros actuales
function ns.DungeonQuests(d, faction, hideCompleted)
    local list = {}
    for _, id in ipairs(d.quests) do
        local q = ns.Quests[id] or {}
        if ns.MatchesFaction(q, faction) and not (hideCompleted and IsCompleted(id))
            and not (ns.db.hideOtherClasses and not ns.IsForMe(q)) then
            list[#list + 1] = id
        end
    end
    local last = ns.db.completedLast
    table.sort(list, function(a, b)
        if last then -- las completadas, al final
            local ca, cb = IsCompleted(a), IsCompleted(b)
            if ca ~= cb then return cb end
        end
        local la, lb = (ns.Quests[a] or {}).level or 0, (ns.Quests[b] or {}).level or 0
        if la ~= lb then return la < lb end
        return a < b
    end)
    return list
end

-- Una fila por cadena: de las misiones de la lista que son de la misma cadena (una esta en
-- la cadena de la otra), solo la del paso en el que vas (la primera sin completar; si estan
-- todas, la ultima). Al elegirla, la lista despliega la cadena entera (UI/QuestPanel.lua)
function ns.CollapseChains(ids)
    local group = {}
    local function Root(id)
        while group[id] and group[id] ~= id do id = group[id] end
        return id
    end
    for _, id in ipairs(ids) do group[id] = id end
    for _, a in ipairs(ids) do
        local chain = (ns.Quests[a] or {}).chain
        if type(chain) == "table" then
            for _, b in ipairs(chain) do
                if group[b] and Root(a) ~= Root(b) then group[Root(b)] = Root(a) end
            end
        end
    end
    local function Pos(id)
        local chain = (ns.Quests[id] or {}).chain
        if type(chain) == "table" then
            for i, s in ipairs(chain) do if s == id then return i end end
        end
        return 0
    end
    local best = {}
    for _, id in ipairs(ids) do
        local r, cur = Root(id), best[Root(id)]
        local done, curDone = IsCompleted(id), cur and IsCompleted(cur)
        -- La primera sin completar en el orden de la cadena; si todas estan hechas, la ultima
        if not cur or (curDone and not done) or (curDone == done and (done and Pos(id) > Pos(cur) or not done and Pos(id) < Pos(cur))) then
            best[r] = id
        end
    end
    local out = {}
    for _, id in ipairs(ids) do
        if best[Root(id)] == id then out[#out + 1] = id end
    end
    return out
end

-- "3/7 completadas", contando solo las de la faccion y las de tu clase (una de
-- brujo no cuenta si no eres brujo: no la puedes hacer). Lo usan la lista, la
-- cabecera del libro y el "pendientes" del minimapa.
function ns.DungeonProgress(d, faction)
    local done, total = 0, 0
    for _, id in ipairs(d.quests) do
        local q = ns.Quests[id] or {}
        if ns.MatchesFaction(q, faction) and ns.IsForMe(q) and not q.unavailable and not q.repeatable and not ns.IsQuestLost(id) then
            total = total + 1
            if IsCompleted(id) then done = done + 1 end
        end
    end
    return done, total
end

-- PE para pasar de cada nivel al siguiente (tabla de WoW Classic, la misma de Forever:
-- 44 -> 45 = 111800, comprobado en el juego). Si UnitXPMax no coincide en tu nivel, se escala.
local XP_TABLE = { 400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8800, 10100, 11400, 12900,
    14400, 16000, 17700, 19400, 21300, 23200, 25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400,
    44300, 47400, 50800, 54500, 58600, 62800, 67100, 71600, 76100, 80800, 85700, 90700, 95800, 101000,
    106300, 111800, 117500, 123200, 129100, 135100, 141200, 147500, 153900, 160400, 167100, 173900,
    180800, 187900, 195000, 202300, 209800 }
ns.XP_TABLE = XP_TABLE
ns.MAX_LEVEL = #XP_TABLE + 1

-- XP de Classic segun lo que te pasas del nivel de la mision (6 niveles: 80 %... 10+: 10 %)
local function ScaledXP(xp, questLevel, level)
    local diff = level - (questLevel or level)
    if diff <= 5 then return xp end
    local f = ({ 0.8, 0.6, 0.4, 0.2 })[diff - 5] or 0.1
    return math.floor(xp * f / 5 + 0.5) * 5
end

-- Media de PE de bichos y jefes en tus partidas terminadas de esa mazmorra (sin misiones)
function ns.RunXPAverage(d)
    local sum, n = 0, 0
    for _, run in ipairs(ns.char and ns.char.runLog or {}) do
        if run.key == d.key and run.finished and (run.xp or 0) > 0 then sum, n = sum + run.xp, n + 1 end
    end
    if n > 0 then return math.floor(sum / n) end
end

-- Prediccion: nivel y PE tras entregar las misiones pendientes de la mazmorra (y, si se pide,
-- los bichos de la media de tus partidas). Va mision a mision de menor a mayor nivel, porque al
-- subir a mitad las siguientes pueden dar menos. Devuelve nil a nivel maximo o sin nada que sumar.
-- { level, xp, xpMax, gained, count, approx }
function ns.PredictXP(d, faction, extra)
    local level = UnitLevel("player")
    if level >= ns.MAX_LEVEL then return end
    local xp, curMax = UnitXP("player"), UnitXPMax("player")
    local scale = (curMax and curMax > 0 and XP_TABLE[level]) and curMax / XP_TABLE[level] or 1
    local pending = {}
    for _, id in ipairs(d.quests) do
        local q = ns.Quests[id] or {}
        if ns.MatchesFaction(q, faction) and ns.IsForMe(q) and not q.unavailable and not q.repeatable
            and not ns.IsQuestLost(id) and not IsCompleted(id) then
            pending[#pending + 1] = { id = id, q = q }
        end
    end
    if #pending == 0 and not extra then return end
    table.sort(pending, function(a, b) return (a.q.level or 0) < (b.q.level or 0) end)
    local gained, approx = 0, false
    local function Add(amount)
        gained = gained + amount
        xp = xp + amount
        while level < ns.MAX_LEVEL and xp >= math.floor(XP_TABLE[level] * scale) do
            xp = xp - math.floor(XP_TABLE[level] * scale)
            level = level + 1
        end
    end
    for _, p in ipairs(pending) do
        local fromLog = GetQuestLogRewardXP and GetQuestLogRewardXP(p.id)
        if fromLog and fromLog > 0 then
            Add(fromLog)
        elseif p.q.xp then
            approx = true
            Add(ScaledXP(p.q.xp, p.q.level, level))
        end
    end
    if extra then approx = true; Add(extra) end
    if gained == 0 then return end
    local xpMax = level < ns.MAX_LEVEL and math.floor(XP_TABLE[level] * scale) or 0
    return { level = level, xp = xp, xpMax = xpMax, gained = gained, count = #pending, approx = approx }
end

function ns.Num(n) return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end

-- "45 (5 %)" o "Nv 60"
function ns.FormatPrediction(p)
    if p.xpMax == 0 then return tostring(p.level) end
    return ("%d (%d%%)"):format(p.level, math.floor(p.xp / p.xpMax * 100))
end

-- Color como la dificultad de mision, con el nivel medio de la mazmorra:
-- rojo / naranja / amarillo / verde / gris
local COLORS = { red = "ffff1a1a", orange = "ffff8040", yellow = "ffffff00", green = "ff40c040", gray = "ff808080" }
function ns.LevelColor(minLevel, maxLevel, playerLevel)
    local diff = math.floor((minLevel + maxLevel) / 2) - playerLevel
    local greenRange = GetQuestGreenRange and GetQuestGreenRange() or 8
    if diff >= 5 then return COLORS.red end
    if diff >= 3 then return COLORS.orange end
    if diff >= -2 then return COLORS.yellow end
    if -diff <= greenRange then return COLORS.green end
    return COLORS.gray
end

-- En tu rango: puedes entrar ya (2 niveles de margen) y aun da experiencia
function ns.InRange(d, playerLevel)
    return playerLevel + 2 >= d.minLevel and playerLevel <= d.maxLevel
end

-- Atajos del buscador y de /dqa <atajo> (las claves de Data/Dungeons.lua ya valen:
-- rfk, sfk, brd...). Un atajo puede dar varias alas.
local ALIASES = {
    stocks = { "STOCKS" }, stockade = { "STOCKS" }, gnomer = { "GNOMER" }, gnomeregan = { "GNOMER" },
    vc = { "DM" }, deadmines = { "DM" }, wailing = { "WC" }, ulda = { "ULDA" }, uldaman = { "ULDA" },
    zf = { "ZF" }, mara = { "MARA" }, sunken = { "ST" }, scholo = { "SCHOLO" }, scholomance = { "SCHOLO" },
    strat = { "STRAT_LIVE", "STRAT_UD" }, stratlive = { "STRAT_LIVE" }, stratud = { "STRAT_UD" },
    sm = { "SM_GY", "SM_LIB", "SM_ARM", "SM_CATH" }, smgy = { "SM_GY" }, gy = { "SM_GY" },
    smlib = { "SM_LIB" }, lib = { "SM_LIB" }, smarm = { "SM_ARM" }, arm = { "SM_ARM" },
    smcath = { "SM_CATH" }, cath = { "SM_CATH" },
    diremaul = { "DM_E", "DM_W", "DM_N" }, dme = { "DM_E" }, dmw = { "DM_W" }, dmn = { "DM_N" },
    dala = { "DALARAN" }, dalaran = { "DALARAN" }, exca = { "EXCAVATION" }, thanes = { "THANES" },
    ruins = { "LORDAERON" }, rol = { "LORDAERON" }, drowned = { "DROWNED" }, kroldok = { "KROLDOK" },
    alcaz = { "ALCAZ" }, blackmaw = { "BLACKMAW" }, shapers = { "SHAPERS" },
}

-- Atajo o clave -> lista de mazmorras (nil si no es ninguno)
function ns.DungeonsByAlias(text)
    text = (text or ""):lower()
    local keys = ALIASES[text] or (ns.DungeonByKey[text:upper()] and { text:upper() })
    if not keys then return end
    local list = {}
    for _, key in ipairs(keys) do list[#list + 1] = ns.DungeonByKey[key] end
    return list
end

-- Oculta en la portada: a mano (clic derecho en la tarjeta) o por las opciones
-- de nivel superado y misiones hechas (menu "Ocultas" de la portada)
function ns.IsDungeonHidden(d)
    if ns.char.hiddenDungeons[d.key] then return true end
    if ns.db.hideOutleveled and UnitLevel("player") > d.maxLevel then return true end
    if ns.db.hideDoneDungeons then
        local done, total = ns.DungeonProgress(d, UnitFactionGroup("player"))
        if total > 0 and done == total then return true end
    end
    return false
end

-- filters: { myRange, kind = "all"|"classic"|"forever", faction, search }
function ns.FilterDungeons(filters)
    local level = UnitLevel("player")
    local search = filters.search and filters.search:lower() or ""
    local aliased = ns.DungeonsByAlias(search) or {}
    local list = {}
    filters.hiddenCount = 0
    for _, d in ipairs(ns.Dungeons) do
        local hidden = ns.IsDungeonHidden(d)
        if hidden then filters.hiddenCount = filters.hiddenCount + 1 end
        local ok = (not hidden or filters.showHidden) and (not filters.myRange or ns.InRange(d, level))
            and (filters.kind ~= "classic" or not d.isForever)
            and (filters.kind ~= "forever" or d.isForever)
            and ns.MatchesFaction(d, filters.faction)
        if ok and search ~= "" then
            ok = ns.DungeonName(d):lower():find(search, 1, true) ~= nil
                or d.name:lower():find(search, 1, true) ~= nil
                or tContains(aliased, d)
            for _, boss in ipairs(not ok and ns.Bosses and ns.Bosses[d.key] or {}) do
                if boss.name and (boss.name:lower():find(search, 1, true)
                    or (boss.npcID and ns.PlaceName and (ns.PlaceName(boss) or ""):lower():find(search, 1, true))) then -- nombre del juego
                    ok = true break
                end
            end
        end
        if ok then list[#list + 1] = d end
    end
    return list
end

-- Para el tooltip del minimapa: misiones sin hacer de las mazmorras de tu rango
function ns.PendingInRange()
    local level, faction, count = UnitLevel("player"), UnitFactionGroup("player"), 0
    for _, d in ipairs(ns.Dungeons) do
        if ns.InRange(d, level) then
            local done, total = ns.DungeonProgress(d, faction)
            count = count + total - done
        end
    end
    return count
end

-- ------------------------------------------
-- Donde se hace una mision: mazmorra o capital
-- ------------------------------------------
-- Para distinguir, en las cadenas, en Registro de viajero y en Viajes, las misiones de
-- mazmorra de las del mundo (peticion de un jugador en CurseForge). De mazmorra: las de
-- la lista de alguna mazmorra. De capital: las que empiezan en una (su PNJ en ese mapa).
local questDungeon -- questID -> mazmorra (la primera que la lista)
function ns.DungeonOfQuest(id)
    if not questDungeon then
        questDungeon = {}
        for _, d in ipairs(ns.Dungeons) do
            for _, qid in ipairs(d.quests or {}) do questDungeon[qid] = questDungeon[qid] or d end
        end
        -- Ancestros del Festival Lunar que estan dentro de una mazmorra (Data/Events.lua)
        for qid, key in pairs(ns.EventDungeon or {}) do
            questDungeon[qid] = questDungeon[qid] or ns.DungeonByKey[key]
        end
    end
    return questDungeon[id]
end

-- uiMapID de Forever de las capitales -> icono del portal de mago a esa ciudad
local CITY_ICON = {
    [1453] = "Spell_Arcane_TeleportStormWind", [1454] = "Spell_Arcane_TeleportOrgrimmar",
    [1455] = "Spell_Arcane_TeleportIronForge", [1456] = "Spell_Arcane_TeleportThunderBluff",
    [1457] = "Spell_Arcane_TeleportDarnassus", [1458] = "Spell_Arcane_TeleportUnderCity",
}

-- Icono de un hechizo en el texto, sin su borde (para que todos se vean del mismo tamano)
local function IconMarkup(icon, size)
    return ("|TInterface\\Icons\\%s:%d:%d:0:0:64:64:5:59:5:59|t"):format(icon, size, size)
end

local function DungeonMarkup(size)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("dungeon") then
        -- el atlas trae margen alrededor del portal: algo mas grande para igualar a los iconos
        local s = math.floor(size * 1.35 + 0.5)
        return ("|A:dungeon:%d:%d|a"):format(s, s)
    end
    return IconMarkup("Spell_Nature_AstralRecal", size)
end

-- Icono (texto) y nombre del sitio: la mazmorra si es de mazmorra (salvo `except`, la
-- mazmorra que ya estas viendo: ahi lo son todas) o la capital donde empieza. nil si ninguno.
function ns.QuestWhere(id, size, except)
    size = size or 14
    local d = ns.DungeonOfQuest(id)
    if d then
        if except and tContains(except.quests or {}, id) then return end
        return DungeonMarkup(size), ns.DungeonName(d)
    end
    local place = (ns.QuestPlaces(id, "starts") or {})[1]
    local icon = place and CITY_ICON[place.mapID]
    if icon then
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(place.mapID)
        return IconMarkup(icon, size), info and info.name or ""
    end
end

-- Donde se coge (para la lista de la propia mazmorra, donde todas son de mazmorra: saber
-- desde fuera si hay que entrar para cogerla). "inside": dentro de la mazmorra (su PNJ esta
-- dentro, o empieza con un objeto que suelta un jefe de ella); "city": en una capital (y el
-- icono de su portal); "world": en otra zona. Con el nombre de la mazmorra o de la zona.
function ns.QuestPickup(id, d)
    d = d or ns.DungeonOfQuest(id)
    local place = (ns.QuestPlaces(id, "starts") or {})[1]
    if not place then return end
    if place.inside then return "inside", d and ns.DungeonName(d) or "" end
    if place.itemID then
        for _, src in ipairs(ns.ItemSources and ns.ItemSources(place.itemID) or {}) do
            if src.boss and src.d == d then return "inside", ns.DungeonName(d) end
        end
        return
    end
    if not place.mapID then return end
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(place.mapID)
    local zone = info and info.name or ""
    if CITY_ICON[place.mapID] then return "city", zone, "Interface\\Icons\\" .. CITY_ICON[place.mapID] end
    return "world", zone
end

-- Se entrega dentro de la mazmorra (su PNJ u objeto esta dentro)
function ns.QuestEndsInside(id)
    local place = (ns.QuestPlaces(id, "ends") or {})[1]
    return place and place.inside and true or false
end
