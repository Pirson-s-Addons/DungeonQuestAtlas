local _, ns = ...

-- ==========================================
-- JEFES MUERTOS EN LA MAZMORRA ACTUAL
-- ==========================================
-- Dentro de una mazmorra, cada jefe de Data/Bosses.lua que muere se tacha en la
-- pestana Jefes (por personaje: ns.char.kills[clave][nombre ingles] = true).
-- Se detecta por varias vias, porque Forever (API de Retail 12) recorta el
-- registro de combate y marca algunos GUID como secretos:
--   - ENCOUNTER_END con exito: por el nombre del encuentro.
--   - Cualquier unidad muerta que se vea (objetivo, foco, placas, raton,
--     boss1-5, objetivos del grupo): por el npcID de su GUID o por su nombre.
--   (COMBAT_LOG_EVENT_UNFILTERED no: Forever lo bloquea con ADDON_ACTION_FORBIDDEN,
--   que no es un error y pcall no lo para.)
--   - A mano: clic derecho en el jefe.
-- Las cruces se quitan (la mazmorra se da por terminada):
--   - al salir vivo, o con todos los jefes muertos;
--   - tras LEFT_RESET fuera si saliste muerto (volver antes las conserva);
--   - DONE_RESET despues de matar al ultimo jefe, aunque sigas dentro;
--   - al entrar en otra copia de la instancia (otro zoneUID en los GUID).
-- Los plazos van con time() (hora real): cuentan tambien con la sesion cerrada.

local LEFT_RESET = 15 * 60
local DONE_RESET = 5 * 60
local currentInstance -- instanceID de la mazmorra en la que estas (o nil)
local finishedRun     -- la mazmorra en la que estas ya se dio por terminada

local function Kills(d)
    ns.char.kills[d.key] = ns.char.kills[d.key] or {}
    return ns.char.kills[d.key]
end

function ns.IsBossKilled(d, boss)
    return ns.char ~= nil and ns.char.kills[d.key] ~= nil and ns.char.kills[d.key][boss.name] == true
end

-- Cuentan los jefes de verdad: ni raros (no siempre salen), ni cofres, ni bichos
-- Grupo oneOf (Anillo de la Ley): cuenta como uno, hecho si murio cualquiera
function ns.OneOfKilled(d, group)
    for _, boss in ipairs(ns.Bosses[d.key] or {}) do
        if boss.oneOf == group and ns.IsBossKilled(d, boss) then return boss end
    end
end

function ns.BossKillProgress(d)
    local done, total, seen = 0, 0, {}
    for _, boss in ipairs(ns.Bosses[d.key] or {}) do
        -- Los de la otra faccion no cuentan: no se pueden atacar
        if boss.kind == nil and (not boss.faction or boss.faction == UnitFactionGroup("player")) then
            if boss.oneOf then
                if not seen[boss.oneOf] then
                    seen[boss.oneOf] = true
                    total = total + 1
                    if ns.OneOfKilled(d, boss.oneOf) then done = done + 1 end
                end
            else
                total = total + 1
                if ns.IsBossKilled(d, boss) then done = done + 1 end
            end
        end
    end
    return done, total
end

-- Uno de un grupo (boss.members): se apunta como "grupo/miembro"
function ns.IsMemberKilled(d, boss, member)
    local kills = ns.char and ns.char.kills[d.key]
    return kills ~= nil and kills[boss.name .. "/" .. member.name] == true
end

local UpdateDone -- (mas abajo)
function ns.ToggleBossKill(d, boss)
    Kills(d)[boss.name] = not ns.IsBossKilled(d, boss) or nil
    UpdateDone(d)
    ns.RequestRefresh()
end

local function DungeonsOf(instanceID)
    local list = {}
    for _, d in ipairs(ns.Dungeons) do
        if instanceID and d.instanceID == instanceID then list[#list + 1] = d end
    end
    return list
end
ns.DungeonsOf = DungeonsOf

-- Alas que comparten instancia (Monasterio, La Masacre, Stratholme): la de la puerta
-- por la que entras, antes de ver a ningun jefe. Fuera, tu sitio en el mapa de esas
-- entradas (cada segundo y al cargar otra zona); al entrar, la entrada mas cercana de
-- Data/Dungeons.lua. Cumbre de Roca Negra no: sus dos alas tienen la misma puerta.
local wingMaps, lastDoor
local lastBest, onWingMap -- mapa del jugador; si en el no hay entrada de alas, no se mira hasta cambiar
local DOOR_FRESH, DOOR_RADIUS = 60, 3 -- segundos; puntos del mapa (0-100)
function ns.SampleDoor()
    if currentInstance or not (C_Map and C_Map.GetPlayerMapPosition) then return end
    if not wingMaps then
        wingMaps = {}
        for _, d in ipairs(ns.Dungeons) do
            if d.part and d.entrance then wingMaps[d.entrance.mapID] = true end
        end
    end
    local best = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if best ~= lastBest or not best then lastBest, onWingMap = best, true end
    if not onWingMap then return end
    for mapID in pairs(wingMaps) do
        local pos = C_Map.GetPlayerMapPosition(mapID, "player")
        local x, y
        if pos then x, y = pos:GetXY() end
        x, y = ns.PlainText(x), ns.PlainText(y)
        if type(x) == "number" and type(y) == "number" and (x > 0 or y > 0) then
            lastDoor = { mapID = mapID, x = x * 100, y = y * 100, at = GetTime() }
            return
        end
    end
    onWingMap = false
end

function ns.WingByDoor(instanceID)
    if not (lastDoor and GetTime() - lastDoor.at <= DOOR_FRESH) then return nil end
    local best, bestDist, second = nil, math.huge, math.huge
    for _, d in ipairs(DungeonsOf(instanceID)) do
        local e = d.part and d.entrance
        if e and e.mapID == lastDoor.mapID then
            local dist = math.sqrt((e.x - lastDoor.x) ^ 2 + (e.y - lastDoor.y) ^ 2)
            if dist < bestDist then
                best, bestDist, second = d, dist, bestDist
            elseif dist < second then
                second = dist
            end
        end
    end
    -- Dos puertas a la misma distancia (Cumbre): no se sabe
    if best and bestDist <= DOOR_RADIUS and second - bestDist > 0.1 then return best end
end

-- Mazmorra en la que estas (o nil): la elegida en la ventana si es de esta
-- instancia (alas de SM, La Masacre, Stratholme), si no la primera
function ns.CurrentDungeon()
    local list = DungeonsOf(currentInstance)
    local chosen = ns.DungeonByKey[ns.char.dungeon]
    return tContains(list, chosen) and chosen or list[1]
end

local function Reset(instanceID)
    for _, d in ipairs(DungeonsOf(instanceID)) do
        ns.char.kills[d.key] = nil
        ns.char.done[d.key] = nil
    end
    ns.char.left[instanceID] = nil
    ns.RequestRefresh()
end

-- Todos los jefes de verdad muertos: desde cuando (para DONE_RESET)
function UpdateDone(d)
    local done, total = ns.BossKillProgress(d)
    ns.char.done[d.key] = total > 0 and done == total and (ns.char.done[d.key] or time()) or nil
end

-- Quita las cruces de las mazmorras que se dan por terminadas
function ns.ExpireBossKills()
    if not ns.char then return end
    local now = time()
    for instanceID, since in pairs(ns.char.left) do
        if instanceID ~= currentInstance and now - since >= LEFT_RESET then
            ns.Debug("fuera de la mazmorra %d min: cruces fuera", LEFT_RESET / 60)
            Reset(instanceID)
        end
    end
    for key, since in pairs(ns.char.done) do
        if now - since >= DONE_RESET then
            ns.Debug("ultimo jefe muerto hace %d min: cruces fuera", DONE_RESET / 60)
            ns.char.kills[key], ns.char.done[key] = nil, nil
            -- Sigues dentro: los cadaveres ya no vuelven a tachar nada hasta que salgas
            local d = ns.DungeonByKey[key]
            if d and d.instanceID == currentInstance then finishedRun = currentInstance end
            ns.RequestRefresh()
        end
    end
end

-- Un jefe de la mazmorra actual ha muerto: por npcID, por el ID del encuentro
-- (ENCOUNTER_END: el del Diario o ns.BossEncounters de Data/Bosses.lua) o por nombre (el del cliente, el
-- ingles o el del encuentro del Diario; sin distinguir mayusculas)
local function Same(a, b)
    return type(a) == "string" and type(b) == "string" and a:lower() == b:lower()
end

-- El encuentro es de este jefe (ns.BossEncounters: un nombre o la lista del encuentro de varios)
local function InEncounter(encounterID, boss)
    local e = ns.BossEncounters and ns.BossEncounters[encounterID]
    if type(e) == "table" then return tContains(e, boss.name) end
    return e == boss.name
end

function ns.MarkBossKilled(npcID, name, encounterID, source)
    if finishedRun and finishedRun == currentInstance then return false end
    local marked = false
    for _, d in ipairs(DungeonsOf(currentInstance)) do
        for _, boss in ipairs(ns.Bosses[d.key] or {}) do
            local journal = ns.JournalBoss(d, boss)
            -- Grupo: el miembro que ha muerto; el grupo, cuando ya estan todos
            local member
            for _, m in ipairs(boss.members or {}) do
                -- Con el GUID secreto solo queda el nombre, que llega en el idioma del cliente
                if (npcID and m.npcID == npcID) or (name and (Same(name, m.name) or Same(name, ns.BossName(m)))) then
                    member = m
                end
            end
            if member and not ns.IsMemberKilled(d, boss, member) then
                Kills(d)[boss.name .. "/" .. member.name] = true
                ns.Debug("miembro muerto (%s): %s", source or "?", member.name)
                marked = true
            end
            local all = boss.members ~= nil
            for _, m in ipairs(boss.members or {}) do all = all and ns.IsMemberKilled(d, boss, m) end
            local match = (npcID and boss.npcID == npcID) or (member and all)
                or (encounterID and ((journal and journal.encounterID == encounterID)
                    or InEncounter(encounterID, boss)))
                or (name and (Same(name, boss.name) or Same(name, ns.BossName(boss, d))
                    or (journal and (Same(name, journal.name) or Same(name, journal.encounter)))))
            if match and boss.kind ~= "trash" and not ns.IsBossKilled(d, boss) then
                Kills(d)[boss.name] = true
                UpdateDone(d)
                ns.OnBossKilled(d, boss) -- jefe final: su pagina en el modo aventura
                if ns.RunLogBossKilled then ns.RunLogBossKilled(d, boss) end
                marked = true
                -- Final del encuentro de dos (Gyth y Rend): el otro tambien ha caido
                if source == "encuentro" and boss.pair then
                    for _, other in ipairs(ns.Bosses[d.key]) do
                        if other.name == boss.pair and not ns.IsBossKilled(d, other) then
                            Kills(d)[other.name] = true
                            if ns.RunLogBossKilled then ns.RunLogBossKilled(d, other) end
                        end
                    end
                    UpdateDone(d)
                end
                ns.Debug("jefe muerto (%s): %s", source or "?", boss.name)
            end
        end
    end
    if marked then ns.RequestRefresh() end
    return marked
end

-- "Creature-0-<servidor>-<instancia>-<zoneUID>-<npcID>-<spawn>"
-- Con UNIT_HEALTH llega el mismo GUID muchas veces por segundo: se trocea una vez
local parsed, parsedCount = {}, 0
function ns.ParseCreatureGUID(guid)
    guid = ns.PlainText(guid)
    if type(guid) ~= "string" then return end
    local p = parsed[guid]
    if not p then
        local kind, _, _, instance, zone, npcID, spawn = strsplit("-", guid)
        p = (kind == "Creature" or kind == "Vehicle") and { tonumber(instance), zone, tonumber(npcID), spawn } or false
        if parsedCount >= 500 then wipe(parsed); parsedCount = 0 end
        parsed[guid], parsedCount = p, parsedCount + 1
    end
    if p then return p[1], p[2], p[3], p[4] end
end

-- Otra copia de la instancia (se ha reiniciado): cruces fuera. Solo con el
-- primer bicho que se ve al entrar: a mitad de la mazmorra, un zoneUID
-- distinto no puede borrar lo ya tachado.
local checkRun = false
local function CheckRun(instance, zone)
    if not (checkRun and zone and instance == currentInstance) then return end
    checkRun = false
    local runs = ns.char.runs
    if runs[instance] and runs[instance] ~= zone then
        ns.Debug("otra copia de la instancia: cruces fuera")
        Reset(instance)
    end
    runs[instance] = zone
end

-- Muerta: UnitIsDead o, si el juego lo da como secreto, la vida a 0
local function IsDead(unit)
    local dead = ns.PlainText(UnitIsDead(unit))
    if dead ~= nil then return dead end
    return ns.PlainText(UnitHealth(unit)) == 0
end

function ns.CheckBossUnit(unit)
    if not currentInstance or not UnitExists(unit) then return end
    -- jugadores (el grupo, a cada golpe con UNIT_HEALTH): ni jefes ni raros
    if UnitIsPlayer and ns.PlainText(UnitIsPlayer(unit)) == true then return end
    local instance, zone, npcID, spawn = ns.ParseCreatureGUID(UnitGUID(unit))
    CheckRun(instance, zone)
    local dead = IsDead(unit)
    if ns.RunLogUnit then ns.RunLogUnit(unit, instance, zone, npcID, spawn, dead) end
    if not dead then return end
    local name = ns.PlainText(UnitName(unit))
    if not (npcID or name) then ns.Debug("%s muerto, pero nombre y GUID secretos", unit) end
    ns.MarkBossKilled(npcID, name, nil, unit)
end

-- Al cambiar de zona: si sales de una mazmorra con todos sus jefes muertos, se
-- reinicia para poder volver a hacerla
function ns.UpdateInstance()
    local _, kind, _, _, _, _, _, instanceID = GetInstanceInfo()
    local now = kind == "party" and instanceID or nil
    if currentInstance and currentInstance ~= now then
        ns.char.left[currentInstance] = time() -- para LEFT_RESET
        -- Salir vivo (portal, piedra de hogar) termina la mazmorra; salir muerto
        -- (liberar el espiritu) guarda las cruces LEFT_RESET por si vuelves
        local finished = not UnitIsDeadOrGhost("player")
        for _, d in ipairs(DungeonsOf(currentInstance)) do
            local done, total = ns.BossKillProgress(d)
            if total > 0 and done == total then finished = true end
        end
        if finished then
            ns.Debug("fuera de la mazmorra: cruces fuera")
            Reset(currentInstance)
            ns.char.runs[currentInstance] = nil
        end
        ns.RequestRefresh()
    end
    if now then ns.char.left[now] = nil end -- de vuelta a tiempo: las cruces siguen
    -- Al entrar, esta mazmorra queda elegida (su tarjeta abre su pagina); en las alas,
    -- la de la puerta por la que has entrado
    if now and now ~= currentInstance then
        local d = ns.WingByDoor(now)
        if not d and not tContains(DungeonsOf(now), ns.DungeonByKey[ns.char.dungeon]) then d = DungeonsOf(now)[1] end
        if d then ns.char.dungeon = d.key end
    end
    if now and now ~= currentInstance then checkRun = true end
    if now ~= currentInstance then finishedRun = nil end
    currentInstance = now
    ns.ExpireBossKills()
end

if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(30, function() ns.ExpireBossKills() end) end

ns.On("PLAYER_ENTERING_WORLD", ns.UpdateInstance)
ns.On("PLAYER_LEAVING_WORLD", function() ns.SampleDoor() end) -- el ultimo paso antes del portal
ns.On("ZONE_CHANGED_NEW_AREA", ns.UpdateInstance)

ns.On("ENCOUNTER_END", function(encounterID, name, _, _, success)
    ns.Debug("ENCOUNTER_END %s %s exito=%s", tostring(ns.PlainText(encounterID)), tostring(ns.PlainText(name)),
        tostring(ns.PlainText(success)))
    if ns.PlainText(success) == 1 then
        ns.MarkBossKilled(nil, ns.PlainText(name), ns.PlainText(encounterID), "encuentro")
        if ns.OnRaidEncounter then ns.OnRaidEncounter(ns.PlainText(name)) end -- bandas (UI/RaidExtras.lua)
    end
end)

-- NAME_PLATE_UNIT_REMOVED: la placa de un bicho que muere se quita, pero la
-- unidad aun se puede leer durante el evento
for _, event in ipairs({ "UNIT_HEALTH", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }) do
    ns.On(event, ns.CheckBossUnit)
end
-- Lo que no avisa con eventos: los objetivos del grupo, el foco y boss1-5
local POLLED = { "target", "focus", "mouseover", "boss1", "boss2", "boss3", "boss4", "boss5" }
for i = 1, 4 do POLLED[#POLLED + 1] = "party" .. i .. "target" end
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(1, function()
        if not currentInstance then return ns.SampleDoor() end
        for _, unit in ipairs(POLLED) do ns.CheckBossUnit(unit) end
    end)
end
ns.On("PLAYER_TARGET_CHANGED", function() ns.CheckBossUnit("target") end)
ns.On("UPDATE_MOUSEOVER_UNIT", function() ns.CheckBossUnit("mouseover") end)

-- Al saquear un cadaver: de quien es el botin (por su GUID)
ns.On("LOOT_OPENED", function()
    if not (currentInstance and GetNumLootItems and GetLootSourceInfo) then return end
    for slot = 1, GetNumLootItems() do
        local sources = { GetLootSourceInfo(slot) } -- guid, cantidad, guid, cantidad...
        for i = 1, #sources, 2 do
            local _, _, npcID = ns.ParseCreatureGUID(sources[i])
            if npcID then ns.MarkBossKilled(npcID, nil, nil, "botin") end
        end
    end
end)

-- PARTY_KILL (alguien del grupo mata algo), si el cliente lo tiene: registrar
-- un evento que no existe da error, de ahi el pcall
local partyKill = CreateFrame("Frame")
if pcall(partyKill.RegisterEvent, partyKill, "PARTY_KILL") then
    partyKill:SetScript("OnEvent", function(_, _, _, targetGUID)
        if not currentInstance then return end
        local _, _, npcID = ns.ParseCreatureGUID(targetGUID)
        if npcID then ns.MarkBossKilled(npcID, nil, nil, "grupo") end
    end)
end
