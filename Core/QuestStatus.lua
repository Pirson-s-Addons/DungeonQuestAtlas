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

-- Pintar una pantalla pregunta lo mismo miles de veces: mientras dura (ns.memo, UI/Shell.lua) se recuerda lo
-- hecha que está cada misión y su estado. at: si la pantalla falla a medias, al cuadro siguiente ya no vale
local function Memo()
    local memo = ns.memo
    return memo and memo.at == GetTime() and memo or nil
end

-- Al entregarla, el juego tarda un momento en darla por hecha, y el PNJ ya está enseñando la siguiente
local turned = {}
ns.On("QUEST_TURNED_IN", function(id)
    local q = ns.Quests[id]
    if q and not q.repeatable and not ns.db.questFrequency[id] then turned[id] = true end
end)

-- Hecha. q.alt: otras misiones que cumplen el mismo paso (vale con una de ellas)
local function Completed(id)
    if turned[id] or C_QuestLog.IsQuestFlaggedCompleted(id) then return true end
    local q = ns.Quests and ns.Quests[id]
    for _, other in ipairs(q and q.alt or {}) do
        if turned[other] or C_QuestLog.IsQuestFlaggedCompleted(other) then return true end
    end
    return false
end
local function IsCompleted(id)
    local memo = Memo()
    if not memo then return Completed(id) end
    local done = memo.done[id]
    if done == nil then done = Completed(id); memo.done[id] = done end
    return done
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

-- La reputacion que pide una mision (q.rep = { faccion, minimo o false, maximo }, en puntos desde Neutral): el texto
-- ("Requiere Madera Muerta - Neutral", con los del juego) y si la cumples. Sin saber la tuya, se da por cumplida
local STANDINGS = { -42000, -6000, -3000, 0, 3000, 9000, 21000, 42000 } -- de Odiado a Exaltado
function ns.RepRequirement(q)
    local rep = q.rep
    if not rep then return nil, true end
    local data = C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(rep[1])
    local mine = data and ns.PlainText(data.currentStanding)
    local name = data and data.name or ns.FactionName(rep[1])
    if rep[3] and (not rep[2] or mine and mine >= rep[3]) then
        return L.BLOCKED_REP_MAX:format(ns.Num(rep[3]), name), not mine or mine < rep[3]
    end
    local n = 1
    for i, from in ipairs(STANDINGS) do if rep[2] >= from then n = i end end
    local label, extra = _G["FACTION_STANDING_LABEL" .. n] or tostring(n), rep[2] - STANDINGS[n]
    if extra > 0 then label = ("%s (%s/%s)"):format(label, ns.Num(extra), ns.Num(STANDINGS[n + 1] - STANDINGS[n])) end
    return (ITEM_REQ_REPUTATION or "%s - %s"):format(name, label), not mine or mine >= rep[2]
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
    HERBALISM = { line = 182, spell = 2366 }, COOKING = { line = 185, spell = 2550 },
}
function ns.ProfessionName(token)
    local p = PROFESSIONS[token]
    local name = p and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(p.spell)
    return ns.PlainText(name) or token
end

-- skill: el nivel de ella que hace falta
function ns.HasProfession(token, skill)
    local p = PROFESSIONS[token]
    if not p or not GetProfessions or not GetProfessionInfo then return true end -- sin forma de saberlo: no se bloquea
    local list = { GetProfessions() }
    for i = 1, 6 do
        local index = list[i]
        if index then
            local _, _, rank, _, _, _, line = GetProfessionInfo(index)
            if line == p.line then return (rank or 0) >= (skill or 0) end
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

-- Ya no te la dan: entregaste la que la cierra (lostIf), llevas o has hecho una de las que la quitan (closedBy) u otra que
-- es la misma (alt), o acabaste la que habia que llevar a la vez (with). A una previa opcional la cierran tambien los pasos
-- obligatorios de detras
function ns.IsQuestLost(id)
    local q = ns.Quests[id]
    if not q or IsCompleted(id) or IsInLog(id) or ns.offered[id] then return false end
    if q.lostIf and IsCompleted(q.lostIf) or q.with and IsCompleted(q.with) then return true end
    for _, other in ipairs(q.closedBy or {}) do if IsCompleted(other) or IsInLog(other) then return true end end
    for _, other in ipairs(q.alt or {}) do if IsInLog(other) then return true end end
    local passed = false
    for _, step in ipairs(q.breadcrumb and type(q.chain) == "table" and q.chain or {}) do
        if passed and not ns.IsBreadcrumb(step) and (IsCompleted(step) or IsInLog(step)) then return true end
        passed = passed or step == id
    end
    return false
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

-- Lo que falta entregar antes de una mision (q.needs): por cada requisito, la lista de las que valen para el. Las de otra
-- faccion, raza o clase no cuentan, salvo que otra igual (alt) si sea para ti
local NOTHING = {}
local function IsMet(need) -- una hecha, o que se ha quitado porque el servidor no la conoce
    if type(need) ~= "table" then return IsCompleted(need) or ns.IsQuestGone(need) end
    for _, id in ipairs(need) do if IsMet(id) then return true end end
    return false
end
function ns.MissingSteps(q)
    local missing = {}
    for _, need in ipairs(q.needs or NOTHING) do
        if not IsMet(need) then
            local group, mine = {}, UnitFactionGroup("player")
            if not ns.MatchesFaction(q, mine) then mine = nil end
            for _, id in ipairs(type(need) == "table" and need or { need }) do
                for _, one in ipairs({ id, unpack(ns.Quests[id] and ns.Quests[id].alt or NOTHING) }) do
                    local n = ns.Quests[one]
                    if not n or ns.MatchesFaction(n, mine) and (ns.IsMyClass(n) or not ns.IsMyClass(q))
                        and (ns.IsMyRace(n) or not ns.IsMyRace(q)) then group[#group + 1] = one end
                end
            end
            if #group > 0 then missing[#missing + 1] = group end
        end
    end
    return missing
end

-- Las de un evento, solo mientras dura (el Saco de dormir no tiene fechas)
function ns.EventOpen(q)
    local ev = q.event and ns.EventByKey[q.event]
    if not ev or ev.item then return true, ev end
    local open = Memo() and ns.memo.open or {}
    if open[ev] == nil then open[ev] = ns.EventActive(ev) end
    return open[ev], ev
end

-- El estado y, si esta bloqueada, el motivo. Lo que ha dicho un PNJ manda sobre los datos (Core/QuestCheck.lua)
local function Status(id)
    if IsInLog(id) then return IsReady(id) and ns.STATUS_READY or ns.STATUS_IN_LOG end
    if ns.offered[id] then return ns.STATUS_AVAILABLE end
    if IsCompleted(id) then return ns.STATUS_COMPLETED end
    local q, blocked = ns.Quests[id] or {}, ns.STATUS_BLOCKED
    if ns.IsQuestLost(id) then return blocked, L.BLOCKED_LOST end
    if not ns.IsMyClass(q) then return blocked, L.BLOCKED_CLASS:format(ns.ClassNames(q)) end
    if not ns.IsMyRace(q) then return blocked, L.BLOCKED_RACE end
    if q.profession and not ns.HasProfession(q.profession, q.skill) then
        return blocked, L.BLOCKED_PROFESSION:format(ns.ProfessionName(q.profession) .. (q.skill and " (" .. q.skill .. ")" or ""))
    end
    local open, ev = ns.EventOpen(q)
    if not open then return blocked, L.COL_SRC_EVENT:format(ns.EventName(ev)) end
    if ns.MissingSteps(q)[1] then return blocked, L.BLOCKED_PREREQ end
    if q.with and not IsInLog(q.with) then return blocked, L.BLOCKED_WITH:format(ns.QuestTitle(q.with)) end
    if q.minLevel and UnitLevel("player") < q.minLevel then return blocked, L.BLOCKED_LEVEL:format(q.minLevel) end
    local rep, enough = ns.RepRequirement(q)
    if not enough then return blocked, rep end
    if ns.char.refused[id] == UnitLevel("player") then return blocked, L.BLOCKED_REFUSED end
    return ns.STATUS_AVAILABLE
end

function ns.QuestStatus(id)
    local memo = Memo()
    if not memo then return Status(id) end
    if not memo.status[id] then memo.status[id], memo.reason[id] = Status(id) end
    return memo.status[id], memo.reason[id]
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
    table.sort(list, function(a, b)
        local ca, cb = IsCompleted(a), IsCompleted(b) -- las completadas, al final
        if ca ~= cb then return cb end
        local la, lb = (ns.Quests[a] or {}).level or 0, (ns.Quests[b] or {}).level or 0
        if la ~= lb then return la < lb end
        return a < b
    end)
    return list
end

-- Cada cadena esta escrita una vez (ns.Chains) y aqui cada mision recibe la suya. La que esta en varias (sus ramas, o la de
-- Tier 0.5 de cada clase) lleva la primera que puede hacer entera tu personaje
function ns.IndexChains()
    local mine, first, best = UnitFactionGroup("player"), {}, {}
    for _, chain in ipairs(ns.Chains) do
        local whole = true
        for _, id in ipairs(chain) do
            local q = ns.Quests[id] or {}
            whole = whole and ns.MatchesFaction(q, mine) and ns.IsMyClass(q) and ns.IsMyRace(q)
        end
        for _, id in ipairs(chain) do
            first[id] = first[id] or chain
            best[id] = best[id] or whole and chain or nil
        end
    end
    for id, q in pairs(ns.Quests) do q.chain = best[id] or first[id] end
end

-- Por donde vas en una cadena: lo que llevas, lo que puedes coger (antes lo obligatorio), lo que
-- aun no, lo hecho y, al final, lo que no cuenta: lo de otros personajes y lo que ya no se puede hacer
local function StepRank(id)
    local q, status = ns.Quests[id] or {}, ns.QuestStatus(id)
    if status == ns.STATUS_READY or status == ns.STATUS_IN_LOG then return 1 end
    if status == ns.STATUS_COMPLETED then return 5 end
    if ns.IsQuestLost(id) or not ns.IsForMe(q) then return 6 end
    if status == ns.STATUS_AVAILABLE then return (q.breadcrumb or q.repeatable) and 3 or 2 end
    return q.breadcrumb and 6 or 4
end

-- Mete en all los pasos de otra cadena, de atras adelante: cada uno justo antes del siguiente que ya
-- estaba (los que llevan al mismo sitio) y los que no llevan a ninguno (una rama), al final
local function MergeSteps(all, chain)
    local at = #all + 1
    for i = #chain, 1, -1 do
        local found
        for n, step in ipairs(all) do if step == chain[i] then found = n break end end
        if not found then table.insert(all, at, chain[i]) end
        at = found or at
    end
end

-- El paso en el que vas, de los que cuentan: de lo hecho, el ultimo; de lo demas, el primero
local function CurrentStep(steps, counts)
    local current, best
    for i = #steps, 1, -1 do
        local rank = counts[steps[i]] and StepRank(steps[i])
        if rank and (not best or rank < best or (rank == best and rank ~= 5)) then current, best = steps[i], rank end
    end
    return current
end

-- Numera los pasos de una cadena: steps.number[id], el paso en el que vas (steps.step) y steps.total. Las
-- previas opcionales no cuentan, y las que valen una por otra (alt) llevan el mismo numero. Con un solo
-- paso obligatorio, sin numeros
function ns.NumberSteps(steps)
    local number, total = {}, 0
    for _, id in ipairs(steps) do
        if not ns.IsBreadcrumb(id) then
            for _, other in ipairs(ns.Quests[id] and ns.Quests[id].alt or {}) do number[id] = number[id] or number[other] end
            if not number[id] then
                total = total + 1
                number[id] = total
            end
        end
    end
    steps.number, steps.total = total > 1 and number or {}, total
    steps.step = steps.number[CurrentStep(steps, steps.number)]
    return steps
end

-- Una fila por cadena: de las misiones de la lista que llevan al mismo final, solo la del paso en el
-- que vas. Las que empiezan igual y luego se separan son una fila hasta ahi y despues una por rama.
-- Devuelve esa lista y, de cada una, todos los pasos en orden y numerados si son varios (chains[id]),
-- para desplegarlos bajo su fila (UI/QuestPage.lua). Sin los pasos de otra faccion, raza o clase
function ns.CollapseChains(ids, faction)
    local listed, paths, ends, seen, inner = {}, {}, {}, {}, {}
    local function Mine(id)
        local q = ns.Quests[id] or {}
        return ns.MatchesFaction(q, faction) and ns.IsMyRace(q) and ns.IsMyClass(q)
    end
    for _, id in ipairs(ids) do listed[id] = true end
    for _, id in ipairs(ids) do
        -- La de otra clase, raza o faccion va sola: en tu cadena, solo tus pasos
        local chain = Mine(id) and (ns.Quests[id] or {}).chain
        chain = type(chain) == "table" and chain or { id }
        if not seen[chain] then
            seen[chain] = true
            local path = {}
            for _, step in ipairs(chain) do
                if step == id or Mine(step) then path[#path + 1] = step end
            end
            paths[#paths + 1] = path
            local goal = path[#path]
            ends[goal] = ends[goal] or {}
            table.insert(ends[goal], path)
            for i = 1, #path - 1 do inner[path[i]] = true end
        end
    end
    local out, chains = {}, {}
    for _, path in ipairs(paths) do
        local goal = path[#path]
        if not inner[goal] then -- un final: con el, las cadenas que acaban en el o en uno de sus pasos
            inner[goal] = true
            local all, pending = { goal }, { goal }
            for _, last in ipairs(pending) do -- pending crece dentro del bucle
                for _, other in ipairs(ends[last] or {}) do
                    for _, step in ipairs(other) do if not tContains(all, step) then pending[#pending + 1] = step end end
                    MergeSteps(all, other)
                end
            end
            local current = CurrentStep(all, listed)
            if chains[current] then MergeSteps(chains[current], all) else chains[current] = all end
        end
    end
    for _, id in ipairs(ids) do
        if chains[id] then
            out[#out + 1] = id
            chains[id] = #chains[id] > 1 and ns.NumberSteps(chains[id]) or nil
        end
    end
    return out, chains
end

-- La que da la recompensa de una mision: ella misma o, si es la siguiente (q.prize, solo hablar con alguien), esa
function ns.RewardQuest(id)
    local q = ns.Quests[id] or {}
    return ns.Quests[q.prize] or q
end

-- "3/7 completadas", contando solo las de la faccion y las de tu clase (una de
-- brujo no cuenta si no eres brujo: no la puedes hacer). Lo usan la lista, la
-- cabecera del libro y el "pendientes" del minimapa.
function ns.DungeonProgress(d, faction)
    local done, total = 0, 0
    for _, id in ipairs(d.quests) do
        local q = ns.Quests[id] or {}
        if ns.MatchesFaction(q, faction) and ns.IsForMe(q) and not q.repeatable and not ns.IsQuestLost(id) then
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
        if ns.MatchesFaction(q, faction) and ns.IsForMe(q) and not q.repeatable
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
    local greenRange = UnitQuestTrivialLevelRange("player")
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

-- Oculta a mano (clic derecho en su tarjeta): va al grupo "Ocultas"
function ns.IsDungeonHidden(d) return ns.char.hiddenDungeons[d.key] == true end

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
-- De qué mazmorra es una misión y dónde se coge
-- ------------------------------------------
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

-- La mazmorra en la que está un sitio de dentro. Una misión puede servir en varias alas y su PNJ estar solo en una: la que
-- diga el sitio, la que lo tiene en su plano o, si no, la que se mira
function ns.InsideOf(place, id, act, d)
    if place.dungeon then return ns.DungeonByKey[place.dungeon] or ns.RaidByKey(place.dungeon) end
    if d and ns.QuestSpotFloor(d, id, act) then return d end
    for _, other in ipairs(ns.Dungeons) do if ns.QuestSpotFloor(other, id, act) then return other end end
    return d
end

-- "inside": dentro de la mazmorra (su PNJ está dentro, o empieza con un objeto que suelta un
-- jefe de ella); "world": fuera. Con el nombre de la mazmorra o de la zona.
function ns.QuestPickup(id, d)
    d = d or ns.DungeonOfQuest(id)
    local place = (ns.QuestPlaces(id, "starts") or {})[1]
    if not place then return end
    if place.inside then
        d = ns.InsideOf(place, id, "start", d)
        return "inside", d and ns.DungeonName(d) or ""
    end
    if place.itemID and not place.mapID then
        for _, src in ipairs(ns.ItemSources and ns.ItemSources(place.itemID) or {}) do
            if src.boss and src.d == d then return "inside", ns.DungeonName(d) end
        end
        return
    end
    if not place.mapID then return end
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(place.mapID)
    return "world", info and info.name or ""
end

-- Se entrega dentro de la mazmorra (su PNJ u objeto esta dentro)
function ns.QuestEndsInside(id)
    local place = (ns.QuestPlaces(id, "ends") or {})[1]
    return place and place.inside and true or false
end
