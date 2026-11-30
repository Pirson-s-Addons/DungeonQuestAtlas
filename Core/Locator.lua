local _, ns = ...

-- ==========================================
-- POSICION DENTRO DE LA MAZMORRA
-- ==========================================
-- Dentro de una instancia el juego no da la posicion (UnitPosition es nil y Forever no tiene
-- los uiMap de las mazmorras). Lo que si da es la distancia al punto que sigue la flecha de
-- navegacion (C_Navigation.GetDistance). El localizador va siguiendo, uno tras otro y con la
-- flecha oculta, maestros de vuelo cuyas coordenadas conoce (Data/Locator.lua) y con cuatro o
-- mas distancias saca la posicion (trilateracion, minimos cuadrados). Al pararse devuelve lo
-- que el jugador tenia seguido.
-- Solo corre mientras algun plano de la mazmorra en la que estas esta a la vista
-- (UI/DungeonMap.lua: ns.Locator.Want / Release). /dqa locate: diagnostico.

local Locator = {}
ns.Locator = Locator

local ACTIVE = 6           -- nodos en el ciclo; los demas, de reserva por si alguno no contesta
local SAME = 3             -- yardas: una distancia que salta mas que esto ya es la del nodo nuevo
local STEADY = 0.5         -- yardas entre dos cuadros (mas lo que da tiempo a correr) para fiarse
local MAX_SPEED = 45       -- yardas/s
local SETTLE = 0.3         -- s que se espera a la respuesta antes de fiarse de la prediccion
local TIMEOUT = 0.6        -- s sin respuesta: fallo
local MAX_AGE = 1.5        -- s que vale una distancia para el calculo
local GATE = 25            -- yardas de diferencia con lo previsto que se aceptan
local RESIDUAL_MAX = 15    -- yardas de error medio para aceptar una posicion
local REJECTS_TO_LOSE = 4  -- posiciones rechazadas seguidas: se empieza de cero
local BURST = 1            -- lecturas como mucho en un cuadro (cuando el juego contesta en el acto)
local GAP = 0.3           -- s entre cambios de nodo cuando hay que esperar
local FIX_TTL = 3          -- s que se sigue ensenando una posicion sin renovarla

local PIN_TYPE = Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode
local TRACK = Enum and Enum.SuperTrackingType

local users = {}
local running, instanceID
local anchors, pool, cur = {}, {}, 0
local before, seen, seenAt, switchedAt, nextSwitch = nil, nil, 0, 0, 0
local fix, rejects = nil, 0
local saved, savedAlpha
local stats

local driver = CreateFrame("Frame")
driver:Hide()

-- La distancia al punto seguido, o nil (sin punto, o secreta)
local function Distance()
    local d = ns.PlainText(C_Navigation.GetDistance())
    if type(d) == "number" and d > 0 then return d end
end

local function Range(a, x, y, z)
    local dx, dy, dz = x - a.x, y - a.y, z - a.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

-- Sistema 3x3 (simetrico) por Cramer
local function Solve3(a, b, c, d, e, f, r1, r2, r3)
    -- | a b c |   | x |   | r1 |
    -- | b d e | * | y | = | r2 |
    -- | c e f |   | z |   | r3 |
    local det = a * (d * f - e * e) - b * (b * f - e * c) + c * (b * e - d * c)
    if det == 0 or det ~= det then return end
    local x = (r1 * (d * f - e * e) - b * (r2 * f - e * r3) + c * (r2 * e - d * r3)) / det
    local y = (a * (r2 * f - e * r3) - r1 * (b * f - e * c) + c * (b * r3 - r2 * c)) / det
    local z = (a * (d * r3 - r2 * e) - b * (b * r3 - r2 * c) + r1 * (b * e - d * c)) / det
    return x, y, z
end

-- Primera estimacion sin punto de partida: restando la ecuacion del primer nodo a las demas
-- queda un sistema lineal (minimos cuadrados)
local function Linear(list)
    local p = list[1]
    local base = p.x * p.x + p.y * p.y + p.z * p.z - p.dist * p.dist
    local a, b, c, d, e, f, r1, r2, r3 = 0, 0, 0, 0, 0, 0, 0, 0, 0
    for i = 2, #list do
        local q = list[i]
        local ax, ay, az = 2 * (q.x - p.x), 2 * (q.y - p.y), 2 * (q.z - p.z)
        local k = q.x * q.x + q.y * q.y + q.z * q.z - q.dist * q.dist - base
        a, b, c, d, e, f = a + ax * ax, b + ax * ay, c + ax * az, d + ay * ay, e + ay * az, f + az * az
        r1, r2, r3 = r1 + ax * k, r2 + ay * k, r3 + az * k
    end
    return Solve3(a, b, c, d, e, f, r1, r2, r3)
end

local function Residual(list, x, y, z)
    local sum = 0
    for _, q in ipairs(list) do
        local miss = Range(q, x, y, z) - q.dist
        sum = sum + miss * miss
    end
    return math.sqrt(sum / #list)
end

-- Gauss-Newton con un poco de amortiguacion: los nodos estan lejos y casi a la misma altura,
-- asi que la Z queda floja y sin ella el paso puede dispararse
local function Refine(list, x, y, z)
    for _ = 1, 6 do
        local a, b, c, d, e, f, r1, r2, r3 = 0, 0, 0, 0, 0, 0, 0, 0, 0
        for _, q in ipairs(list) do
            local range = Range(q, x, y, z)
            if range > 0 then
                local ux, uy, uz = (x - q.x) / range, (y - q.y) / range, (z - q.z) / range
                local miss = range - q.dist
                a, b, c, d, e, f = a + ux * ux, b + ux * uy, c + ux * uz, d + uy * uy, e + uy * uz, f + uz * uz
                r1, r2, r3 = r1 - ux * miss, r2 - uy * miss, r3 - uz * miss
            end
        end
        local damp = 1e-3 * (a + d + f)
        local sx, sy, sz = Solve3(a + damp, b, c, d + damp, e, f + damp, r1, r2, r3)
        if not sx then break end
        x, y, z = x + sx, y + sy, z + sz
        if sx * sx + sy * sy + sz * sz < 1e-4 then break end
    end
    return x, y, z
end

-- Posicion a partir de las distancias recientes, o nil y por que no
function Locator.Solve(list, start)
    if #list < 4 then return nil, "few" end
    local x, y, z
    if start then
        x, y, z = start.x, start.y, start.z
    else
        x, y, z = Linear(list)
        if not x then return nil, "singular" end
    end
    x, y, z = Refine(list, x, y, z)
    local residual = Residual(list, x, y, z)
    if residual ~= residual or residual > RESIDUAL_MAX then return nil, "residual", residual end
    return { x = x, y = y, z = z, residual = residual, count = #list }
end

local function Recent(now)
    local list = {}
    for _, a in ipairs(anchors) do
        if a.time and now - a.time <= MAX_AGE then list[#list + 1] = a end
    end
    return list
end

local function Lose()
    fix, rejects = nil, 0
    for _, a in ipairs(anchors) do a.dist, a.time = nil, nil end
    stats.lost = stats.lost + 1
end

local function Store(a, d, now)
    a.dist, a.time, a.misses = d, now, 0
    stats.readings = stats.readings + 1
    local result, why, residual = Locator.Solve(Recent(now), fix)
    if result then
        result.time, fix, rejects = now, result, 0
        stats.fixes = stats.fixes + 1
    elseif why == "residual" then
        stats.lastResidual = residual
        rejects = rejects + 1
        if rejects >= REJECTS_TO_LOSE then Lose() end
    end
end

-- Un nodo que no contesta dos veces seguidas pasa a la reserva y entra otro
local function Missed(a)
    stats.misses = stats.misses + 1
    a.misses = (a.misses or 0) + 1
    if a.misses >= 2 and #pool > 0 then
        local id = table.remove(pool, 1)
        local n = ns.LocatorNodes[id]
        anchors[cur] = { id = id, x = n[1], y = n[2], z = n[3] }
        pool[#pool + 1] = a.id
        stats.swaps = stats.swaps + 1
    end
end

-- Otro seguimiento (una mision, un waypoint) se ha puesto por encima del nuestro
local function Outranked()
    local top = C_SuperTrack.GetHighestPrioritySuperTrackingType and C_SuperTrack.GetHighestPrioritySuperTrackingType()
    if top ~= nil and TRACK and top ~= TRACK.MapPin then
        stats.outranked = top
        return true
    end
    local kind, id = C_SuperTrack.GetSuperTrackedMapPin()
    return id ~= nil and not (kind == PIN_TYPE and id == anchors[cur].id)
end

-- Pasa al nodo siguiente. Si el juego contesta en la misma llamada (la distancia salta),
-- la lectura vale ya: devuelve true para leer otro en el mismo cuadro.
local function Switch(now)
    cur = cur % #anchors + 1
    before = Distance()
    C_SuperTrack.SetSuperTrackedMapPin(PIN_TYPE, anchors[cur].id)
    local after = Distance()
    switchedAt, seen, seenAt = now, after, now
    stats.switches = stats.switches + 1
    if before and after and math.abs(after - before) > SAME then
        stats.answered = stats.answered + 1
        Store(anchors[cur], after, now)
        return true
    end
end

-- Espera la distancia del nodo de ahora. Devuelve true si ha terminado con el (leido o fallo).
local function Wait(now)
    local a = anchors[cur]
    local waited = now - switchedAt
    local d = Distance()
    if waited >= 0.1 and Outranked() then
        Missed(a)
        return true
    end
    if d then
        local steady = seen and math.abs(d - seen) <= STEADY + MAX_SPEED * (now - seenAt)
        seen, seenAt = d, now
        local changed = not before or math.abs(d - before) > SAME
        local expected = fix and Range(a, fix.x, fix.y, fix.z)
        if (changed and steady) or (expected and waited >= SETTLE and math.abs(d - expected) <= GATE) then
            Store(a, d, now)
            return true
        end
    end
    if waited >= TIMEOUT then
        Missed(a)
        return true
    end
end

local waiting
local function Step(now)
    if waiting then
        if not Wait(now) then return end
        waiting = false
    end
    if now < nextSwitch then return end
    -- shortcut: un cambio cada GAP aunque el jugador este quieto (DungeonNav espacia mas en
    -- reposo porque cada cambio repinta el rastreador de misiones); si se nota, espaciar
    for _ = 1, BURST do
        if not Switch(now) then
            waiting = true
            return
        end
    end
    nextSwitch = now + GAP
end

local reported
driver:SetScript("OnUpdate", function()
    local now = GetTime()
    local ok, err = pcall(Step, now)
    if not ok then
        stats.lastError = err
        nextSwitch = now + 1
        if not reported then
            reported = true
            geterrorhandler()(err)
        end
    end
end)

-- La flecha de navegacion se pone transparente mientras se usa para medir
local function ShowArrow(shown)
    local frame = SuperTrackedFrame
    local states = Enum and Enum.NavigationState
    if not (frame and states and frame.SetTargetAlphaForState) then return end
    if not shown then
        savedAlpha = savedAlpha or {}
        for name, state in pairs(states) do
            local alpha = frame.navStateToTargetAlpha and frame.navStateToTargetAlpha[state]
            if savedAlpha[name] == nil then savedAlpha[name] = alpha or false end
            frame:SetTargetAlphaForState(state, 0)
        end
    elseif savedAlpha then
        for name, alpha in pairs(savedAlpha) do
            -- shortcut: sin la tabla del juego se ponen las de Retail (0,6 tapado, 1 a la vista)
            if alpha == false then alpha = (name == "InRange" and 1) or (name == "Occluded" and 0.6) or 0 end
            frame:SetTargetAlphaForState(states[name], alpha)
        end
        savedAlpha = nil
    end
end

-- Lo que el jugador seguia antes (mision, waypoint, otro punto del mapa)
local function Remember()
    local st = C_SuperTrack
    local s = {}
    s.quest = st.GetSuperTrackedQuestID and st.GetSuperTrackedQuestID()
    s.waypoint = st.IsSuperTrackingUserWaypoint and st.IsSuperTrackingUserWaypoint()
    local kind, id = st.GetSuperTrackedMapPin()
    if id ~= nil and kind ~= PIN_TYPE then s.pinKind, s.pinID = kind, id end
    return s
end

local function Restore(s)
    local st = C_SuperTrack
    st.ClearSuperTrackedMapPin()
    if not s then return end
    if s.pinID then st.SetSuperTrackedMapPin(s.pinKind, s.pinID) end
    if s.waypoint and st.SetSuperTrackedUserWaypoint then st.SetSuperTrackedUserWaypoint(true) end
    if s.quest and s.quest ~= 0 and st.SetSuperTrackedQuestID then st.SetSuperTrackedQuestID(s.quest) end
end

local function Supported()
    return C_Navigation and C_Navigation.GetDistance and C_SuperTrack and C_SuperTrack.SetSuperTrackedMapPin
        and C_SuperTrack.GetSuperTrackedMapPin and C_SuperTrack.ClearSuperTrackedMapPin and PIN_TYPE ~= nil
end

local function Stop()
    if not running then return end
    running = false
    driver:Hide()
    Restore(saved)
    saved = nil
    ShowArrow(true)
    fix = nil
end

local function Start(id)
    local list = ns.LocatorAnchors[id]
    if not (list and Supported()) then return false end
    Stop()
    anchors, pool = {}, {}
    for i, nodeID in ipairs(list) do
        local n = ns.LocatorNodes[nodeID]
        if i <= ACTIVE then
            anchors[#anchors + 1] = { id = nodeID, x = n[1], y = n[2], z = n[3] }
        else
            pool[#pool + 1] = nodeID
        end
    end
    running, instanceID = true, id
    cur, before, seen, switchedAt, nextSwitch, waiting = 0, nil, nil, 0, 0, false
    fix, rejects = nil, 0
    stats = { start = GetTime(), switches = 0, answered = 0, readings = 0, misses = 0, swaps = 0, fixes = 0, lost = 0 }
    saved = Remember()
    ShowArrow(false)
    driver:Show()
    return true
end

-- Instancia en la que esta el jugador (0 fuera)
function Locator.CurrentInstance()
    local inInstance = IsInInstance()
    return inInstance and select(8, GetInstanceInfo()) or 0
end

-- Un plano a la vista pide la posicion en la instancia id; corre mientras alguno la pida
function Locator.Want(user, id)
    if not ns.db.mapLocate then return Locator.Release(user) end
    users[user] = id
    if running and instanceID == id then return true end
    return Start(id)
end

function Locator.Release(user)
    users[user] = nil
    if next(users) == nil then Stop() end
end

-- x, y, z de la instancia y su antiguedad en s, o nil
function Locator.Get()
    if not (running and fix) then return end
    local age = GetTime() - fix.time
    if age > FIX_TTL then return end
    return fix.x, fix.y, fix.z, age
end

function Locator.IsRunning() return running end

-- Hacia donde mira la camara: el juego pinta el nodo seguido en pantalla (C_Navigation.GetFrame,
-- con la flecha transparente). Devuelve x, y del nodo y su angulo respecto al centro de la vista
-- (positivo a la derecha), o nil si no se ve o acaba de cambiar.
-- ponytail: proyeccion aproximada con el campo de vision del cvar; vale para orientar la flecha
function Locator.ViewAngle()
    local a = running and anchors[cur]
    if not (a and C_Navigation.GetFrame) or GetTime() - switchedAt < 0.15 then return end
    if C_Navigation.WasClampedToScreen and ns.PlainText(C_Navigation.WasClampedToScreen()) then return end
    local f = C_Navigation.GetFrame()
    local fx = f and ns.PlainText(f:GetCenter())
    if not fx then return end
    local w = UIParent:GetWidth()
    local u = (fx * f:GetEffectiveScale() / UIParent:GetEffectiveScale() - w / 2) / (w / 2)
    if u < -1 or u > 1 then return end
    local fov = math.rad(tonumber(GetCVar and GetCVar("cameraFov")) or 90)
    return a.x, a.y, math.atan(u * math.tan(fov / 2))
end

-- Rectangulo de mundo de una planta de Data/Maps.lua -> x, y 0-1 sobre su plano
function Locator.ToPlan(floorID, x, y)
    local r = ns.LocatorFloors[floorID]
    if not r then return end
    return (r[4] - y) / (r[4] - r[2]), (r[3] - x) / (r[3] - r[1])
end

-- ==========================================
-- GRUPO: cada uno con DQA manda su posicion al grupo (los mensajes de addon al grupo
-- llegan dentro de la mazmorra) y el plano pinta un punto por companero.
-- ==========================================
local PREFIX, SHARE_EVERY, PARTY_TTL = "DQALOC", 1, 4
local party = {}   -- nombre corto -> { x, y, instancia, hora }
local lastShare = 0

function Locator.Party()
    local now = GetTime()
    for name, p in pairs(party) do
        if now - p[4] > PARTY_TTL then party[name] = nil end
    end
    return party
end

local share = CreateFrame("Frame")
share:RegisterEvent("PLAYER_LOGIN")
share:RegisterEvent("CHAT_MSG_ADDON")
share:SetScript("OnEvent", function(_, event, prefix, message, _, sender)
    if event == "PLAYER_LOGIN" then
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
        return
    end
    prefix, message, sender = ns.PlainText(prefix), ns.PlainText(message), ns.PlainText(sender)
    if prefix ~= PREFIX or type(message) ~= "string" or type(sender) ~= "string" then return end
    local x, y, id = message:match("^(%-?[%d.]+),(%-?[%d.]+),(%d+)")
    if not x then return end
    -- Forever: el nombre puede llevar apellido o reino; se casa por la primera palabra
    local name = sender:match("^[^%s%-]+")
    if name == UnitName("player") then return end
    party[name] = { tonumber(x), tonumber(y), tonumber(id), GetTime(), message:match(",(%u+)$") }
end)
share:SetScript("OnUpdate", function()
    local now = GetTime()
    if now - lastShare < SHARE_EVERY then return end
    lastShare = now
    local x, y = Locator.Get()
    if not (x and IsInGroup() and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    local channel = IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and "INSTANCE_CHAT" or "PARTY"
    pcall(C_ChatInfo.SendAddonMessage, PREFIX, ("%.1f,%.1f,%d,%s"):format(x, y, instanceID or 0, select(2, UnitClass("player")) or ""), channel)
end)

local leaving = CreateFrame("Frame")
leaving:RegisterEvent("PLAYER_ENTERING_WORLD")
leaving:SetScript("OnEvent", function()
    if running and Locator.CurrentInstance() ~= instanceID then Stop() end
end)

-- ==========================================
-- /dqa locate: diagnostico (en ingles, es para depurar)
-- ==========================================
local function Show(label, value) ns.Print(("|cff80c0ff%s|r %s"):format(label, tostring(value))) end
local function F(v) return type(v) == "number" and ("%.1f"):format(v) or tostring(v) end

-- /dqa locate test: un solo maestro de vuelo, sin el localizador: lo que contesta el juego
local function RawTest()
    if not Supported() then
        Show("API", "missing: C_Navigation.GetDistance / C_SuperTrack map pins")
        return
    end
    local id = Locator.CurrentInstance()
    local list = ns.LocatorAnchors[id] or { 80 }
    local node = list[1]
    local raw = C_Navigation.GetDistance()
    Show("before:", ("%s (secret: %s)"):format(F(ns.PlainText(raw)), tostring(issecretvalue and issecretvalue(raw) or false)))
    local s = Remember()
    C_SuperTrack.SetSuperTrackedMapPin(PIN_TYPE, node)
    raw = C_Navigation.GetDistance()
    Show("node " .. node .. " at once:", ("%s (secret: %s)"):format(F(ns.PlainText(raw)), tostring(issecretvalue and issecretvalue(raw) or false)))
    local kind, pin = C_SuperTrack.GetSuperTrackedMapPin()
    Show("tracked pin:", ("%s %s, top type %s"):format(tostring(kind), tostring(pin),
        tostring(C_SuperTrack.GetHighestPrioritySuperTrackingType and C_SuperTrack.GetHighestPrioritySuperTrackingType())))
    C_Timer.After(0.5, function()
        local later = C_Navigation.GetDistance()
        Show("node " .. node .. " after 0.5 s:", F(ns.PlainText(later)))
        local n = ns.LocatorNodes[node]
        Show("node xyz:", ("%s %s %s"):format(F(n[1]), F(n[2]), F(n[3])))
        Restore(s)
    end)
end

function Locator.Command(arg)
    if arg == "test" then return RawTest() end
    local id = Locator.CurrentInstance()
    local ux, uy = UnitPosition("player")
    Show("instance:", id .. (ns.LocatorAnchors[id] and " (has nodes)" or " (no nodes for it)"))
    Show("UnitPosition:", ("%s %s"):format(F(ns.PlainText(ux)), F(ns.PlainText(uy))))
    Show("GetPlayerFacing:", F(ns.PlainText(GetPlayerFacing and GetPlayerFacing())))
    Show("API:", Supported() and "ok" or "missing")
    Show("option:", ns.db.mapLocate and "on" or "off")
    if not stats then
        Show("locator:", "never ran (open the dungeon map inside the dungeon)")
        return
    end
    local secs = GetTime() - stats.start
    Show("locator:", ("%s, %.0f s: %d switches (%d at once), %d readings, %d misses, %d swaps, %d fixes, %d lost")
        :format(running and "running" or "stopped", secs, stats.switches, stats.answered, stats.readings,
            stats.misses, stats.swaps, stats.fixes, stats.lost))
    if stats.outranked then Show("outranked by type:", stats.outranked) end
    if stats.lastResidual then Show("last rejected residual:", F(stats.lastResidual)) end
    if stats.lastError then Show("error:", stats.lastError) end
    local ids = {}
    for _, a in ipairs(anchors) do ids[#ids + 1] = a.id .. (a.time and ("=" .. F(a.dist)) or "") end
    Show("nodes:", table.concat(ids, " "))
    if fix then
        Show("position:", ("X %s Y %s Z %s, error %s yd from %d nodes, %.1f s ago"):format(
            F(fix.x), F(fix.y), F(fix.z), F(fix.residual), fix.count, GetTime() - fix.time))
        for floorID, r in pairs(ns.LocatorFloors) do
            if r[5] == id then
                local px, py = Locator.ToPlan(floorID, fix.x, fix.y)
                if px >= 0 and px <= 1 and py >= 0 and py <= 1 then
                    Show("on plan " .. floorID .. ":", ("%.3f, %.3f"):format(px, py))
                end
            end
        end
    end
end
