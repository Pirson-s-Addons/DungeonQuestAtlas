local _, ns = ...
local L = ns.L

-- ==========================================
-- LO QUE DICE EL JUEGO MANDA
-- ==========================================
-- Los datos del atlas están comprobados misión a misión, pero WoW Forever cambia. Mientras juegas se cotejan con él y,
-- donde no coinciden, gana el juego:
-- 1. Existe: se piden al servidor, poco a poco y fuera de combate, las misiones de tu facción que el juego aún no tiene.
--    La que dice que no conoce, dos veces, desaparece del atlas (se le vuelve a preguntar a la semana y con cada versión).
-- 2. Te la dan: al hablar con un PNJ se compara lo que ofrece con lo que dice el atlas. La que ya deberías poder coger y no
--    te da deja de proponerse hasta que subas de nivel o te la ofrezca; la que te ofrece y salía bloqueada, se desbloquea.
-- 3. Está ahí: si quien da la misión está en otro sitio, se corrige.
-- Con todo ello, el botón «Informar de un fallo» de cada misión y /dqa bug escriben el informe, listo para copiar y pegar:
-- un addon no puede mandar nada por su cuenta. No lleva el nombre del personaje.

local PER_SECOND = 5
local ASK_AGAIN = 7 * 24 * 60 * 60
local FAR = 40 -- yardas: más de lo que da el redondeo de las coordenadas

ns.offered = {} -- [questID] = true: un PNJ te la ha ofrecido en esta sesión
local gone = {} -- las que se han quitado, por si el servidor cambia de opinión
local blocked = {} -- [questID] = motivo: ofrecidas por un PNJ cuando el atlas las daba por bloqueadas

local function Version()
    local version, build = GetBuildInfo()
    return ("%s %s.%s"):format(ns.VERSION, tostring(version), tostring(build))
end

-- ------------------------------------------
-- 1. Existe
-- ------------------------------------------
local function Remove(list, id)
    for i = #(list or {}), 1, -1 do
        local entry = list[i]
        if entry == id or type(entry) == "table" and entry[1] == id then table.remove(list, i) end
    end
end

-- Fuera de todas las listas; las que la pedían dejan de pedirla (ns.MissingSteps)
local function Drop(id)
    gone[id], ns.Quests[id] = ns.Quests[id], nil
    for _, places in ipairs({ ns.Dungeons, ns.Raids, ns.EventList, ns.Reputations }) do
        for _, d in ipairs(places) do Remove(d.quests, id) end
    end
    for _, chain in ipairs(ns.Chains) do Remove(chain, id) end
end
function ns.IsQuestGone(id) return gone[id] ~= nil end

local queue, failed, silent = nil, {}, {}
local ticker, hurry
local function Tick()
    if InCombatLockdown() then return end
    for _ = 1, PER_SECOND do
        local id = table.remove(queue)
        if not id then ticker:Cancel(); ticker = nil return end
        silent[id] = true
        C_QuestLog.RequestLoadQuestByID(id)
    end
end

-- Pide las que faltan. now: todas de una vez en unos segundos, para el buscador (UI/Search.lua)
function ns.AskQuests(now)
    if not (C_QuestLog.RequestLoadQuestByID and C_QuestLog.GetTitleForQuestID) then return end
    if not queue then
        queue = {}
        local mine = UnitFactionGroup("player")
        for id, q in pairs(ns.Quests) do
            -- Las de un evento cerrado, cuando se abra: antes el servidor puede no contestar
            if ns.MatchesFaction(q, mine) and ns.EventOpen(q) and not C_QuestLog.GetTitleForQuestID(id) then queue[#queue + 1] = id end
        end
    end
    hurry = hurry or now
    if ticker then ticker:Cancel() end
    ticker = C_Timer.NewTicker(hurry and 0.06 or 1, Tick)
end

-- Respuesta del servidor. true si cambia algo que se ve
function ns.QuestAnswer(id, success)
    if not ns.Quests[id] then return false end
    silent[id] = nil
    if success then return hurry end -- se está buscando: un título más
    failed[id] = (failed[id] or 0) + 1
    if failed[id] == 1 then
        C_Timer.After(30, function() C_QuestLog.RequestLoadQuestByID(id) end)
        return false
    end
    ns.db.check.gone[id] = time()
    Drop(id)
    ns.IndexChains()
    return true
end

-- ------------------------------------------
-- 2 y 3. Te la dan, y está ahí
-- ------------------------------------------
local byNpc -- [npcID] = { quests = { las que da }, places = { claves de ns.Places } }
local function Npc(npcID)
    if not byNpc then
        byNpc = {}
        for key, p in pairs(ns.Places) do
            for _, n in ipairs(p.npcIDs or { p.npcID }) do
                byNpc[n] = byNpc[n] or { quests = {}, places = {} }
                table.insert(byNpc[n].places, key)
            end
        end
        for id, q in pairs(ns.Quests) do
            for _, key in ipairs(q.starts or {}) do
                local p = ns.Places[key]
                for _, n in ipairs(p and (p.npcIDs or { p.npcID }) or {}) do table.insert(byNpc[n].quests, id) end
            end
        end
    end
    return byNpc[npcID]
end

local function MovePlace(key, here)
    local p = ns.Places[key]
    if not p then return end
    p.mapID, p.x, p.y = here.mapID, here.x, here.y
    for _, item in pairs(ns.Places) do -- el objeto que se consigue de él
        if item.from == key then item.mapID, item.x, item.y = here.mapID, here.x, here.y end
    end
end

-- Yardas de donde estás al sitio que da el atlas; nil si no se pueden medir
local function Distance(place, here)
    if place.mapID ~= here.mapID then return (select(3, ns.NavigationVector(place))) end
    local width, height = C_Map.GetMapWorldSize(here.mapID)
    if not width then return end
    local dx, dy = (place.x - here.x) / 100 * width, (place.y - here.y) / 100 * height
    return math.sqrt(dx * dx + dy * dy)
end

local function CheckPlace(npc)
    local here = ns.PlayerPosition() -- dentro de una mazmorra no hay
    for _, key in ipairs(here and npc.places or {}) do
        local p = ns.Places[key]
        local yards = p.mapID and Distance(p, here)
        if not p.inside and (not p.mapID or yards and yards > FAR) then -- sin sitio: ahora ya se sabe
            ns.db.check.moved[key] = { mapID = here.mapID, x = here.x, y = here.y, was = { mapID = p.mapID, x = p.x, y = p.y } }
            MovePlace(key, here)
            ns.RequestRefresh()
        end
    end
end

local function Offered(id)
    if not ns.Quests[id] or ns.offered[id] then return end
    local status, reason = ns.QuestStatus(id)
    if status == ns.STATUS_BLOCKED or status == ns.STATUS_COMPLETED and not ns.Quests[id].repeatable then blocked[id] = reason or status end
    ns.offered[id], ns.char.refused[id] = true, nil
    ns.RequestRefresh()
end

-- list: { [questID] = true } con todo lo que enseña el PNJ, o nil si solo se ha visto una (questID)
local function Talk(list, questID)
    if questID then Offered(questID) end
    for id in pairs(list or {}) do Offered(id) end
    local npc = Npc(ns.NpcIDFromGUID(UnitGUID("npc")) or 0)
    if not npc then return end
    local gives = #npc.quests == 0 -- solo recoge misiones
    for _, id in ipairs(npc.quests) do
        gives = gives or ns.offered[id] ~= nil
        local q = ns.Quests[id] or {}
        local ev = ns.EventByKey[q.event]
        local guess = ev and select(3, ns.EventWindow(ev)) -- sin el calendario del juego, puede no haber empezado
        -- Con varios que la dan puede tenerla otro, y una repetible puede pedir algo que no llevas
        if list and not list[id] and not q.repeatable and not guess and #ns.QuestPlaces(id, "starts") == 1
            and ns.QuestStatus(id) == ns.STATUS_AVAILABLE then
            ns.char.refused[id] = UnitLevel("player")
            ns.Print(L.QUEST_REFUSED:format(ns.QuestTitle(id)))
            ns.RequestRefresh()
        end
    end
    -- Quien te escolta o te acompaña acaba en otra parte: su sitio es donde da la misión
    if gives then CheckPlace(npc) end
end

ns.On("GOSSIP_SHOW", function()
    local list = {}
    for _, info in ipairs(C_GossipInfo.GetAvailableQuests()) do list[info.questID] = true end
    Talk(list)
end)
ns.On("QUEST_GREETING", function()
    local list = {}
    for i = 1, GetNumAvailableQuests() do list[select(5, GetAvailableQuestInfo(i))] = true end
    Talk(list)
end)
ns.On("QUEST_DETAIL", function() Talk(nil, GetQuestID()) end)
ns.On("QUEST_COMPLETE", function() Talk() end)
ns.On("QUEST_TURNED_IN", function(id) ns.offered[id] = nil end)

-- ------------------------------------------
-- Al entrar
-- ------------------------------------------
function ns.StartQuestCheck()
    local check = ns.db.check
    if check.version ~= Version() then -- otra versión, del juego o del addon: se empieza de cero
        check.version, check.gone, check.moved = Version(), {}, {}
    end
    if ns.char.refusedIn ~= Version() then ns.char.refusedIn, ns.char.refused = Version(), {} end
    for id, when in pairs(check.gone) do
        if time() - when < ASK_AGAIN then Drop(id) else check.gone[id] = nil end
    end
    for key, here in pairs(check.moved) do MovePlace(key, here) end
    ns.IndexChains()
    C_Timer.After(20, function()
        ns.AskCalendar() -- sin él, las fechas de los eventos son aproximadas
        ns.AskQuests()
    end)
end

-- ------------------------------------------
-- El informe (en inglés: lo lee el autor)
-- ------------------------------------------
local function At(p) return p and p.mapID and ("map %d %.1f, %.1f"):format(p.mapID, p.x, p.y) or "?" end

local function Ids(set)
    local list = {}
    for id in pairs(set) do list[#list + 1] = id end
    table.sort(list)
    return table.concat(list, ", ")
end

-- id: la misión de la que se informa, o nil
function ns.QuestReport(id)
    local _, class = UnitClass("player")
    local _, race = UnitRace("player")
    local version, build = GetBuildInfo()
    local out = { ("Dungeon Quest Atlas %s · WoW %s (%s) · %s"):format(ns.VERSION, tostring(version), tostring(build), GetLocale()),
        ("Level %d %s %s, %s"):format(UnitLevel("player"), tostring(race), tostring(class), tostring(UnitFactionGroup("player"))) }
    local function Add(name, text) if text ~= "" then out[#out + 1] = name .. ": " .. text end end
    local q = ns.Quests[id]
    if q then
        local status, reason = ns.QuestStatus(id)
        Add("Quest", ("%d %s"):format(id, q.name))
        Add("Status", status .. (reason and " (" .. reason .. ")" or ""))
        for _, which in ipairs({ "starts", "ends" }) do
            for _, key in ipairs(q[which] or {}) do Add(which, key .. " " .. (ns.Places[key].name or "") .. " " .. At(ns.Places[key])) end
        end
        Add("I am at", At(ns.PlayerPosition()))
    end
    Add("Not offered by their NPC", Ids(ns.char.refused))
    for quest, why in pairs(blocked) do Add("Offered but locked here", quest .. " (" .. why .. ")") end
    Add("Unknown to the server", Ids(ns.db.check.gone))
    if not ticker then Add("No answer from the server", Ids(silent)) end
    for key, p in pairs(ns.db.check.moved) do Add("Moved", key .. " " .. At(p.was) .. " -> " .. At(p)) end
    return table.concat(out, "\n")
end
