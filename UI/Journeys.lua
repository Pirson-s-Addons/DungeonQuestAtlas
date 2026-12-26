local _, ns = ...
local L = ns.L

-- ==========================================
-- LO QUE TE ESPERA: el siguiente paso de tus cadenas y lo anunciado (Inicio y Bandas)
-- ==========================================

local MAX_CHAINS = 6

-- "AAAA-MM-DD" -> segundos (mediodia, para no caer en el dia de al lado)
local function ParseDate(s)
    local y, m, d = (s or ""):match("^(%d+)-(%d+)-(%d+)$")
    if y then return time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 }), tonumber(y),
        tonumber(m), tonumber(d) end
end

-- Fecha en el idioma del cliente: L.JOURNEY_DATE con {d} dia, {m} mes con nombre
-- (el del juego si lo tiene), {n} mes en numero y {y} ano
function ns.FormatDate(s)
    local _, y, m, d = ParseDate(s)
    if not y then return s end
    local names = CALENDAR_FULLDATE_MONTH_NAMES
    local month = names and names[m] or tostring(m)
    return (L.JOURNEY_DATE:gsub("{(%a)}", { d = tostring(d), m = month, n = tostring(m), y = tostring(y) }))
end

local SEASON = {
    spring2027 = function() return L.JOURNEY_SPRING:format(2027) end,
    summer2027 = function() return L.JOURNEY_SUMMER:format(2027) end,
}

-- Lo anunciado que aún no ha llegado: { when = texto, title }
function ns.JourneyTimeline()
    local entries = {}
    -- Bandas con nombre, juntas por fecha (o temporada)
    local groups, order = {}, {}
    for _, r in ipairs(ns.Raids) do
        local when = r.unlock or r.season or "?"
        local at = ParseDate(when)
        if not at or at > time() then
            if not groups[when] then groups[when] = {}; order[#order + 1] = when end
            table.insert(groups[when], L.JOURNEY_SIZE:format(ns.DungeonName(r), r.size or 0))
        end
    end
    for _, when in ipairs(order) do
        entries[#entries + 1] = { when = SEASON[when] and SEASON[when]() or ns.FormatDate(when),
            title = L.JOURNEY_RAIDS_OPEN:format(table.concat(groups[when], ", ")) }
    end
    entries[#entries + 1] = { when = L.JOURNEY_WINTER, title = L.JOURNEY_HARDCORE }

    -- Anuncios sin nombre
    for _, u in ipairs(ns.Upcoming) do
        local parts = {}
        local raids = u.raids or {}
        if type(raids[1]) == "number" then
            parts[#parts + 1] = L.JOURNEY_NEW_RAIDS:format(#raids, table.concat(raids, " / "))
        elseif #raids > 0 then
            parts[#parts + 1] = L.JOURNEY_REVAMP_RAIDS
        end
        if (u.dungeons or 0) > 0 then parts[#parts + 1] = L.JOURNEY_NEW_DUNGEONS:format(u.dungeons) end
        entries[#entries + 1] = { when = SEASON[u.season](), title = table.concat(parts, " · ") }
    end
    return entries
end

local function InLog(id)
    return C_QuestLog.GetLogIndexForQuestID(id) ~= nil
end

-- Paso en el que vas de una cadena, o nil si no la has empezado o la
-- has acabado. Va tras el ultimo hecho: un paso opcional saltado no te devuelve atras.
local function ChainStep(fullChain)
    -- Las previas opcionales no son "el siguiente paso", pero hacerlas si empieza la cadena
    local chain, started = ns.RequiredSteps(fullChain), false
    for _, id in ipairs(fullChain) do
        if ns.IsBreadcrumb(id) and (ns.IsQuestDone(id) or InLog(id)) then started = true end
    end
    local last = 0
    for i, id in ipairs(chain) do
        if ns.IsQuestDone(id) then last = i
        elseif InLog(id) then last = i - 1 end
    end
    local id = chain[last + 1]
    if not id then return end
    started = started or last > 0 or InLog(id)
    for _, before in ipairs(ns.Quests[id] and ns.Quests[id].after or {}) do
        started = started or C_QuestLog.IsQuestFlaggedCompleted(before)
    end
    if started then return id end
end

local function EventOpen(q)
    local ev = q.event and ns.EventByKey[q.event]
    return not ev or ev.item ~= nil or ns.EventActive(ev)
end

-- El siguiente paso de las cadenas que lleva a medias este personaje, por nivel: { { id, level, step, total }... }
function ns.JourneyChains()
    local list, seen = {}, {}
    local faction = UnitFactionGroup("player")
    local function Mine(q) return ns.MatchesFaction(q, faction) and ns.IsForMe(q) end
    for _, q in pairs(ns.Quests) do
        -- La misma cadena la llevan todos sus pasos: por su tabla y, si son copias, por sus números
        local new = type(q.chain) == "table" and not seen[q.chain] and Mine(q)
        local key = new and table.concat(q.chain, ",")
        if new then seen[q.chain] = true end
        if new and not seen[key] then
            seen[key] = true
            local nextID = ChainStep(q.chain)
            local nq = nextID and ns.Quests[nextID]
            -- Una vez, aunque sigan por él varias ramas
            if nq and not seen[nextID] and Mine(nq) and EventOpen(nq) and ns.QuestStatus(nextID) ~= ns.STATUS_READY then
                seen[nextID] = true
                local steps = ns.NumberSteps(type(nq.chain) == "table" and nq.chain or q.chain)
                list[#list + 1] = { id = nextID, level = nq.level or 0, step = steps.number[nextID], total = steps.total }
            end
        end
    end
    table.sort(list, function(a, b)
        if a.level ~= b.level then return a.level < b.level end
        return a.id < b.id
    end)
    for i = #list, MAX_CHAINS + 1, -1 do list[i] = nil end
    return list
end
