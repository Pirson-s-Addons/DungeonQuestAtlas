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
local MOVE_AGE = 3         -- s que vale andando: el calculo con velocidad sabe donde estabas en cada una
local MIN_MOVING = 6       -- lecturas para sacar tambien la velocidad (5 incognitas)
local AHEAD_MAX = 1        -- s como mucho que se adelanta la posicion con la velocidad
local V_PRIOR = 0.1        -- tira de la velocidad hacia 0 si no hay otra cosa (estabiliza)
local V_SPEED = 2          -- peso de "vas a la velocidad que dice el juego" (GetUnitSpeed)
local Z_PRIOR = 0.5        -- andando la altura cambia poco: tira hacia la de antes (la Z sale floja)
local GATE = 25            -- yardas de diferencia con lo previsto que se aceptan
local RESIDUAL_MAX = 15    -- yardas de error medio para aceptar una posicion
local REJECTS_TO_LOSE = 4  -- posiciones rechazadas seguidas: se empieza de cero
local BURST = 1            -- lecturas como mucho en un cuadro (cuando el juego contesta en el acto)
local GAP = 0.3           -- s entre cambios de nodo cuando hay que esperar
local IDLE_CHECK = 0.5    -- s entre miradas a si el jugador se mueve, parado y ya situado
local FIX_TTL = 3          -- s que se sigue ensenando una posicion sin renovarla
local IDLE_MAX = 2         -- s como mucho sin medir aunque el juego diga que estas parado

local PIN_TYPE = Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode
local TRACK = Enum and Enum.SuperTrackingType

local users = {}
local floorFor, floorNow, near = nil, nil, {} -- planta seguida (ver PLANTA) y en que instancia
local running, instanceID
local anchors, pool, cur = {}, {}, 0
local before, seen, seenAt, switchedAt, nextSwitch = nil, nil, 0, 0, 0
local fix, rejects = nil, 0
local history = {}        -- todas las lecturas de los ultimos MOVE_AGE s (para el calculo con velocidad)
local speed, stoppedAt -- GetUnitSpeed (nil si no se puede leer) y desde cuando estas parado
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

-- Sistema n x n por eliminacion de Gauss con pivote (M por filas; se modifica)
local function SolveN(M, r, n)
    for c = 1, n do
        local p = c
        for k = c + 1, n do
            if math.abs(M[k][c]) > math.abs(M[p][c]) then p = k end
        end
        if math.abs(M[p][c]) < 1e-12 then return end
        M[c], M[p], r[c], r[p] = M[p], M[c], r[p], r[c]
        for k = c + 1, n do
            local f = M[k][c] / M[c][c]
            for b = c, n do M[k][b] = M[k][b] - f * M[c][b] end
            r[k] = r[k] - f * r[c]
        end
    end
    local s = {}
    for c = n, 1, -1 do
        local sum = r[c]
        for b = c + 1, n do sum = sum - M[c][b] * s[b] end
        s[c] = sum / M[c][c]
        if s[c] ~= s[c] then return end
    end
    return s
end

-- Andando: cada distancia se leyo en un momento distinto. Se buscan la posicion en tref y la
-- velocidad (x, y, z, vx, vy) que mejor explican todas: en la lectura i estabas en
-- p + v * (t_i - tref). speed (GetUnitSpeed, o nil) fija cuanto mide v.
local function RefineMoving(list, x, y, z, vx, vy, tref, speed, z0)
    for _ = 1, 8 do
        local M, r = {}, { 0, 0, 0, 0, 0 }
        for i = 1, 5 do M[i] = { 0, 0, 0, 0, 0 } end
        local function Add(g, miss, w)
            for a = 1, 5 do
                r[a] = r[a] - w * g[a] * miss
                for b = 1, 5 do M[a][b] = M[a][b] + w * g[a] * g[b] end
            end
        end
        for _, q in ipairs(list) do
            local dt = q.time - tref
            local px, py = x + vx * dt, y + vy * dt
            local dx, dy, dz = px - q.x, py - q.y, z - q.z
            local range = math.sqrt(dx * dx + dy * dy + dz * dz)
            if range > 0 then
                local ux, uy, uz = dx / range, dy / range, dz / range
                Add({ ux, uy, uz, ux * dt, uy * dt }, range - q.dist, 1)
            end
        end
        local v = math.sqrt(vx * vx + vy * vy)
        if speed and speed > 0 and v > 0.01 then
            Add({ 0, 0, 0, vx / v, vy / v }, v - speed, V_SPEED * V_SPEED)
        elseif speed ~= 0 then
            Add({ 0, 0, 0, 1, 0 }, vx, V_PRIOR)
            Add({ 0, 0, 0, 0, 1 }, vy, V_PRIOR)
        end
        if z0 then Add({ 0, 0, 1, 0, 0 }, z - z0, Z_PRIOR) end
        local damp = 1e-3 * (M[1][1] + M[2][2] + M[3][3])
        for i = 1, 5 do M[i][i] = M[i][i] + damp + 1e-9 end
        local s = SolveN(M, r, 5)
        if not s then return end
        x, y, z, vx, vy = x + s[1], y + s[2], z + s[3], vx + s[4], vy + s[5]
        if s[1] * s[1] + s[2] * s[2] + s[3] * s[3] < 1e-4 then break end
    end
    return x, y, z, vx, vy
end

-- Error medio de las distancias con el movimiento descontado
local function ResidualMoving(list, x, y, z, vx, vy, tref)
    local sum = 0
    for _, q in ipairs(list) do
        local dt = q.time - tref
        local miss = Range(q, x + vx * dt, y + vy * dt, z) - q.dist
        sum = sum + miss * miss
    end
    return math.sqrt(sum / #list)
end

-- Como Solve pero sacando tambien la velocidad. start: posicion (y velocidad) de partida.
-- Devuelve la posicion en la lectura mas nueva (time) y la velocidad, o nil y por que no.
function Locator.SolveMoving(list, start, speed)
    if #list < MIN_MOVING then return nil, "few" end
    local tref = list[1].time
    for _, q in ipairs(list) do
        if q.time > tref then tref = q.time end
    end
    local x, y, z, vx, vy
    if start then
        x, y, z, vx, vy = start.x, start.y, start.z, start.vx or 0, start.vy or 0
    else
        x, y, z = Linear(list)
        if not x then return nil, "singular" end
        vx, vy = 0, 0
    end
    x, y, z, vx, vy = RefineMoving(list, x, y, z, vx, vy, tref, speed, start and start.z)
    if not x or vx * vx + vy * vy > MAX_SPEED * MAX_SPEED then return nil, "singular" end
    local residual = ResidualMoving(list, x, y, z, vx, vy, tref)
    if residual ~= residual or residual > RESIDUAL_MAX then return nil, "residual", residual end
    return { x = x, y = y, z = z, vx = vx, vy = vy, time = tref, residual = residual, count = #list }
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

-- Distancias leidas en los ultimos age s (y despues de since, si se da)
local function Recent(now, age, since)
    local list = {}
    for _, a in ipairs(anchors) do
        if a.time and now - a.time <= age and (not since or a.time >= since) then list[#list + 1] = a end
    end
    return list
end

-- Donde estas ahora: la ultima posicion adelantada con su velocidad (hasta que te paraste)
local function Predict(now)
    if not fix then return end
    local t = stoppedAt and math.min(now, stoppedAt) or now
    local dt = math.max(0, math.min(AHEAD_MAX, t - fix.time))
    return fix.x + (fix.vx or 0) * dt, fix.y + (fix.vy or 0) * dt, fix.z
end

local function Lose()
    fix, rejects, history = nil, 0, {}
    for _, a in ipairs(anchors) do a.dist, a.time = nil, nil end
    stats.lost = stats.lost + 1
end

local function Store(a, d, now)
    a.dist, a.time, a.misses = d, now, 0
    stats.readings = stats.readings + 1
    while history[1] and now - history[1].time > MOVE_AGE do table.remove(history, 1) end
    history[#history + 1] = { x = a.x, y = a.y, z = a.z, dist = d, time = now }
    local px, py, pz = Predict(now)
    local start = px and { x = px, y = py, z = pz, vx = fix.vx, vy = fix.vy }
    local result, why, residual
    -- Parado: solo lo leido desde que te paraste. Andando: con velocidad si hay lecturas para
    -- ello; si no (al empezar), como siempre.
    local still = speed == 0 and Recent(now, math.huge, stoppedAt) -- parado, todas valen
    if still and #still >= 4 then
        result, why, residual = Locator.Solve(still, start)
        if result then result.still = true end
    else
        -- Sin velocidad legible (secreta), como antes: el ajuste no distingue andar de estar
        -- quieto (los nodos estan tan lejos que lecturas en marcha casan con un punto fijo) y el
        -- ruido se tomaria por velocidad
        if speed and speed > 0 and #history >= MIN_MOVING then result, why, residual = Locator.SolveMoving(history, start, speed) end
        if not result then result, why, residual = Locator.Solve(Recent(now, MAX_AGE), start) end
    end
    if result then
        result.time, fix, rejects = now, result, 0
        stats.fixes = stats.fixes + 1
        Locator.Follow(fix.x, fix.y, fix.z, now)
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
        local ex, ey, ez = Predict(now)
        local expected = ex and Range(a, ex, ey, ez)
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

-- La lectura mas vieja de los nodos activos: parado no se mide hasta que todos tengan una reciente
local function Oldest()
    local t = math.huge
    for _, a in ipairs(anchors) do t = math.min(t, a.time or 0) end
    return t
end

local waiting
local function Step(now)
    speed = GetUnitSpeed and ns.PlainText(GetUnitSpeed("player"))
    if type(speed) ~= "number" then speed = nil end
    if speed == 0 then stoppedAt = stoppedAt or now else stoppedAt = nil end
    if waiting then
        if not Wait(now) then return end
        waiting = false
    end
    if now < nextSwitch then return end
    -- Parado y ya situado: la posicion no cambia y cada cambio de nodo repinta el rastreador
    -- de misiones del juego. Con una posicion medida ya parado no se mide mas; vale hasta que
    -- te muevas. (Sin velocidad legible, secreta, se mide como siempre.)
    -- Con todos los nodos: con los 4 primeros la posicion puede salir mal (los dos de Everlook
    -- estan casi en el mismo sitio) y no se corregiria.
    -- ponytail: se vuelve a medir (todos los nodos) cada IDLE_MAX s aunque speed diga 0 (en Dalaran y Brazanegra
    -- la posicion se quedo congelada andando); el rastreador repinta como mucho cada 2 s parado.
    if speed == 0 and fix and fix.still and fix.count >= #anchors and now - Oldest() <= IDLE_MAX then
        fix.time = now
        nextSwitch = now + IDLE_CHECK
        return
    end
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
    -- Las de Forever no tienen nodos elegidos: valen los de Las Minas (repartidos y a varias alturas)
    local list = ns.LocatorAnchors[id] or ns.LocatorAnchors[36]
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
    if floorFor ~= id then
        local last = ns.char and ns.char.locFloor -- tras un /reload dentro sigue en la misma
        floorFor, floorNow, near = id, last and last[1] == id and last[2] or nil, {}
    end
    running, instanceID = true, id
    cur, before, seen, switchedAt, nextSwitch, waiting = 0, nil, nil, 0, 0, false
    fix, rejects, history = nil, 0, {}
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
    local now = GetTime()
    local age = now - fix.time
    if age > FIX_TTL then return end
    local x, y, z = Predict(now)
    return x, y, z, age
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

-- ==========================================
-- PLANOS SIN RECTANGULO Y CALIBRACION
-- ==========================================
-- Las plantas de Forever no tienen rectangulo de mundo. Se calibran en el juego (/dqa locate
-- calib): parado, Ctrl+clic en el plano donde estas. Con 3 puntos o mas por planta sale la
-- conversion (afin, minimos cuadrados). Los puntos van a DungeonQuestAtlasDB.locCalib y, una
-- vez comprobados, se pasan aqui (ns.LocatorFit / ns.LocatorLinks). Si una planta con
-- rectangulo tiene 3 puntos o mas, mandan los puntos (para corregirla si cae desplazada).
ns.LocatorFit = ns.LocatorFit or {}     -- planta -> { a, b, c, d, e, f }: u = a + b*X + c*Y, v = d + e*X + f*Y
ns.LocatorLinks = ns.LocatorLinks or {} -- instanceID -> { { {planta, X, Y, Z}, {planta, X, Y, Z} }, ... }
-- Medido en el juego el 02-12-2026 (DALARAN1: 13 puntos, peor 2,8 %, sin el de la entrada, que
-- salio desplazado; DALARAN2: 4 puntos, peor 0,9 %)
ns.LocatorFit.DALARAN1 = ns.LocatorFit.DALARAN1 or { 1.22646, -0.00180908, -0.000787352, -9.63308e-05, -0.0012035, 0.00259925 }
ns.LocatorFit.DALARAN2 = ns.LocatorFit.DALARAN2 or { 0.737407, 0.000288601, -0.000994028, 1.0685, -0.00129327, -0.000620821 }
-- Cavernas de Brazanegra: paso de la planta 1 a la 2; Ciudad de Dalaran: rampa de las cloacas
ns.LocatorLinks[48] = ns.LocatorLinks[48] or { { { 222, -544.08, -47.84, -39.29 }, { 221, -553.63, 11.00, -45.61 } } }
ns.LocatorLinks[2959] = ns.LocatorLinks[2959] or { { { "DALARAN1", 179.37, 282.53, 77.72 }, { "DALARAN2", 177.80, 272.13, 98.79 } } }

local function Calib()
    ns.db.locCalib = ns.db.locCalib or {}
    local c = ns.db.locCalib
    c.points, c.links = c.points or {}, c.links or {}
    return c
end

local fits = {} -- planta -> conversion sacada de los puntos (false: no se puede)
local function Fit(floorID)
    local pts = ns.db and ns.db.locCalib and ns.db.locCalib.points and ns.db.locCalib.points[floorID]
    if pts and #pts >= 3 then
        if fits[floorID] == nil then
            local M, ru, rv = { { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }, { 0, 0, 0 }, { 0, 0, 0 }
            for _, p in ipairs(pts) do -- p = { u, v, X, Y, Z }
                local g = { 1, p[3], p[4] }
                for a = 1, 3 do
                    ru[a], rv[a] = ru[a] + g[a] * p[1], rv[a] + g[a] * p[2]
                    for b = 1, 3 do M[a][b] = M[a][b] + g[a] * g[b] end
                end
            end
            local function Copy() return { { unpack(M[1]) }, { unpack(M[2]) }, { unpack(M[3]) } } end
            local su, sv = SolveN(Copy(), ru, 3), SolveN(Copy(), rv, 3)
            fits[floorID] = su and sv and { su[1], su[2], su[3], sv[1], sv[2], sv[3] } or false
        end
        if fits[floorID] then return fits[floorID] end
    end
    return ns.LocatorFit[floorID]
end

-- Mundo de la instancia -> x, y 0-1 sobre el plano de esa planta (Data/Maps.lua), o nil
function Locator.ToPlan(floorID, x, y)
    local f = Fit(floorID)
    if f then return f[1] + f[2] * x + f[3] * y, f[4] + f[5] * x + f[6] * y end
    local r = ns.LocatorFloors[floorID]
    if not r then return end
    return (r[4] - y) / (r[4] - r[2]), (r[3] - x) / (r[3] - r[1])
end

function Locator.CalibCount(floorID)
    local pts = ns.db and ns.db.locCalib and ns.db.locCalib.points and ns.db.locCalib.points[floorID]
    return pts and #pts or 0
end

function Locator.HasPlan(floorID)
    return (Fit(floorID) or ns.LocatorFloors[floorID]) and true or false
end

-- ==========================================
-- PLANTA EN LA QUE ESTAS
-- ==========================================
-- UI/DungeonMap.lua decide la planta: 1) la que da el juego (C_Map.GetBestMapForUnit, si es
-- una del plano); 2) la que se sigue aqui por los pasos medidos entre plantas (escaleras,
-- rampas, agujeros): estar cerca de un extremo y luego del otro te deja en la planta de ese
-- otro; 3) la unica planta que contiene tu posicion. Llama a SetFloor con la que elige, y es
-- la que se manda al grupo.
-- shortcut: los pasos solo se ven con el plano abierto (el localizador no corre cerrado); al
-- abrirlo se corrige por 1) o 3). Si se queda corto, dejar correr el localizador sin plano.
local LINK_NEAR, LINK_Z, LINK_MEMORY = 8, 12, 30 -- yardas, yardas de altura, s entre extremos

local function Links(id)
    local mine = ns.db and ns.db.locCalib and ns.db.locCalib.links and ns.db.locCalib.links[id]
    local baked = ns.LocatorLinks[id]
    if not (mine and baked) then return mine or baked end
    local all = {}
    for _, l in ipairs(baked) do all[#all + 1] = l end
    for _, l in ipairs(mine) do all[#all + 1] = l end
    return all
end

function Locator.SetFloor(floorID)
    if floorID == floorNow then return end
    floorNow = floorID
    if ns.char then ns.char.locFloor = floorFor and floorID and { floorFor, floorID } or nil end
end

function Locator.Floor() return floorNow end

-- Con cada posicion nueva: ¿has llegado al otro extremo de un paso?
function Locator.Follow(x, y, z, now)
    local function Near(p)
        local dx, dy = x - p[2], y - p[3]
        return dx * dx + dy * dy <= LINK_NEAR * LINK_NEAR and math.abs(z - p[4]) <= LINK_Z
    end
    for i, l in ipairs(Links(instanceID) or {}) do
        local a, b = Near(l[1]), Near(l[2])
        if a ~= b then -- cerca de los dos a la vez no dice nada
            local e = a and 1 or 2
            local was = near[i * 2 + 3 - e]
            if was and now - was <= LINK_MEMORY and floorNow ~= l[e][1] then
                Locator.SetFloor(l[e][1])
                if stats then stats.links = (stats.links or 0) + 1 end
            end
            near[i * 2 + e] = now
        end
    end
end

-- ==========================================
-- GRUPO: cada uno con DQA manda su posicion al grupo (los mensajes de addon al grupo
-- llegan dentro de la mazmorra) y el plano pinta un punto por companero.
-- ==========================================
local PREFIX, SHARE_EVERY, PARTY_TTL = "DQALOC", 1, 4
local party = {}   -- nombre corto -> { x, y, instancia, hora, clase, planta }
-- Mensaje: "x,y,instancia,planta,CLASE". La planta va antes de la clase para que las versiones
-- de antes (que leian "x,y,instancia" del principio y la clase del final) lo sigan entendiendo.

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
    local floor = message:match("^[^,]*,[^,]*,[^,]*,([^,]+),%u*$")
    party[name] = { tonumber(x), tonumber(y), tonumber(id), GetTime(), message:match(",(%u+)$"), tonumber(floor) or floor }
end)
C_Timer.NewTicker(SHARE_EVERY, function()
    local x, y = Locator.Get()
    if not (x and IsInGroup() and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    local channel = IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and "INSTANCE_CHAT" or "PARTY"
    pcall(C_ChatInfo.SendAddonMessage, PREFIX, ("%.1f,%.1f,%d,%s,%s"):format(x, y, instanceID or 0,
        tostring(floorNow or ""), select(2, UnitClass("player")) or ""), channel)
end)

local leaving = CreateFrame("Frame")
leaving:RegisterEvent("PLAYER_ENTERING_WORLD")
leaving:SetScript("OnEvent", function()
    local here = Locator.CurrentInstance()
    if running and here ~= instanceID then Stop() end
    -- Fuera: la proxima vez se empieza por la entrada
    if here == 0 then
        floorFor, floorNow = nil, nil
        if ns.char then ns.char.locFloor = nil end
    end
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

-- ==========================================
-- /dqa locate calib | from | to | undo: calibrar plantas y pasos (ver PLANOS SIN RECTANGULO)
-- ==========================================
Locator.calibrating = false
Locator.view = nil -- planta que ensena el plano (la pone UI/DungeonMap.lua)
local pending      -- extremo de un paso apuntado con "from"

local function Here(what)
    local x, y, z = Locator.Get()
    if not x then
        Show(what, "no position yet: open the dungeon map inside the dungeon and wait")
    elseif speed ~= 0 or not (fix and fix.still) then
        Show(what, "stand still until the map shows you (moving positions are less precise)")
    elseif not Locator.view then
        Show(what, "open the dungeon map on the floor you are on")
    else
        return x, y, z
    end
end

-- Ctrl+clic en el plano (UI/DungeonMap.lua): estas aqui
function Locator.AddPoint(floorID, u, v)
    local x, y, z = Here("calib:")
    if not x then return end
    local pts = Calib().points
    pts[floorID] = pts[floorID] or {}
    local list = pts[floorID]
    list[#list + 1] = { u, v, x, y, z }
    fits[floorID] = nil
    Show("calib " .. tostring(floorID) .. ":", ("point %d at %.3f, %.3f (X %s Y %s Z %s)"):format(#list, u, v, F(x), F(y), F(z)))
    local f = Fit(floorID)
    if #list >= 3 and f then
        local worst = 0
        for _, p in ipairs(list) do
            local pu, pv = f[1] + f[2] * p[3] + f[3] * p[4], f[4] + f[5] * p[3] + f[6] * p[4]
            worst = math.max(worst, math.sqrt((pu - p[1]) ^ 2 + (pv - p[2]) ^ 2))
        end
        Show("calib:", ("fit ok, worst point off by %.1f%% of the map (under 2%% is good)"):format(worst * 100))
    elseif #list >= 3 then
        Show("calib:", "points in a line: add one away from the others")
    else
        Show("calib:", ("%d more point(s) for this floor"):format(3 - #list))
    end
end

local function Calibrate(arg)
    if arg == "calib" then
        Locator.calibrating = not Locator.calibrating
        Show("calibration:", Locator.calibrating and "on: stand still, Ctrl+click on the map where you are (3+ spread points per floor)"
            or "off")
    elseif arg == "undo" then
        local list = Locator.view and Calib().points[Locator.view]
        if list and #list > 0 then
            table.remove(list)
            fits[Locator.view] = nil
            Show("calib " .. tostring(Locator.view) .. ":", ("%d point(s) left"):format(#list))
        else
            Show("calib:", "no points on this floor")
        end
    elseif arg == "from" then
        local x, y, z = Here("from:")
        if not x then return end
        pending = { Locator.view, x, y, z }
        Show("from:", ("floor %s, X %s Y %s Z %s. Now cross to the other floor, show it on the map, stand still and /dqa locate to")
            :format(tostring(Locator.view), F(x), F(y), F(z)))
    elseif arg == "to" then
        local x, y, z = Here("to:")
        if not x then return end
        if not pending or pending[1] == Locator.view then
            Show("to:", "first /dqa locate from on the other floor (and show this floor on the map)")
            return
        end
        -- Los dos extremos tienen que poder distinguirse (Follow ignora estar cerca de los dos a la
        -- vez); cuenta tambien la altura: en Dalaran la rampa sube mucho en poco espacio
        local gap = math.sqrt((x - pending[2]) ^ 2 + (y - pending[3]) ^ 2 + (z - pending[4]) ^ 2)
        if gap < 1.5 * LINK_NEAR then
            Show("to:", ("only %.0f yd from the from point: walk further into this floor (%d yd or more) and try again")
                :format(gap, 1.5 * LINK_NEAR))
            return
        end
        local links = Calib().links
        links[instanceID] = links[instanceID] or {}
        table.insert(links[instanceID], { pending, { Locator.view, x, y, z } })
        Show("to:", ("link %s -> %s saved (%d in this dungeon)"):format(tostring(pending[1]), tostring(Locator.view), #links[instanceID]))
        pending = nil
        Locator.SetFloor(Locator.view)
    end
end

function Locator.Command(arg)
    if arg == "test" then return RawTest() end
    if arg == "calib" or arg == "undo" or arg == "from" or arg == "to" then return Calibrate(arg) end
    local id = Locator.CurrentInstance()
    local ux, uy = UnitPosition("player")
    Show("instance:", id .. (ns.LocatorAnchors[id] and " (has nodes)" or " (no nodes for it)"))
    Show("UnitPosition:", ("%s %s"):format(F(ns.PlainText(ux)), F(ns.PlainText(uy))))
    Show("GetPlayerFacing:", F(ns.PlainText(GetPlayerFacing and GetPlayerFacing())))
    local best = C_Map.GetBestMapForUnit and ns.PlainText(C_Map.GetBestMapForUnit("player"))
    local info = best and C_Map.GetMapInfo and C_Map.GetMapInfo(best)
    Show("game map:", ("%s %s, subzone %s"):format(tostring(best), info and ns.PlainText(info.name) or "",
        tostring(GetSubZoneText and ns.PlainText(GetSubZoneText()))))
    Show("speed:", F(speed) .. (stoppedAt and " (stopped)" or ""))
    Show("floor:", ("%s (shown %s), %d link(s) here, calibration %s"):format(tostring(floorNow), tostring(Locator.view),
        #(Links(id) or {}), Locator.calibrating and "on" or "off"))
    Show("API:", Supported() and "ok" or "missing")
    Show("option:", ns.db.mapLocate and "on" or "off")
    if not stats then
        Show("locator:", "never ran (open the dungeon map inside the dungeon)")
        return
    end
    local secs = GetTime() - stats.start
    Show("locator:", ("%s, %.0f s: %d switches (%d at once), %d readings, %d misses, %d swaps, %d fixes, %d lost, %d floor links")
        :format(running and "running" or "stopped", secs, stats.switches, stats.answered, stats.readings,
            stats.misses, stats.swaps, stats.fixes, stats.lost, stats.links or 0))
    if stats.outranked then Show("outranked by type:", stats.outranked) end
    if stats.lastResidual then Show("last rejected residual:", F(stats.lastResidual)) end
    if stats.lastError then Show("error:", stats.lastError) end
    local ids = {}
    for _, a in ipairs(anchors) do ids[#ids + 1] = a.id .. (a.time and ("=" .. F(a.dist)) or "") end
    Show("nodes:", table.concat(ids, " "))
    if fix then
        Show("position:", ("X %s Y %s Z %s, error %s yd from %d nodes, %.1f s ago, %s"):format(
            F(fix.x), F(fix.y), F(fix.z), F(fix.residual), fix.count, GetTime() - fix.time,
            fix.still and "still" or ("moving %s yd/s"):format(F(math.sqrt((fix.vx or 0) ^ 2 + (fix.vy or 0) ^ 2)))))
        for floorID, r in pairs(ns.LocatorFloors) do
            if r[5] == id then
                local px, py = Locator.ToPlan(floorID, fix.x, fix.y)
                if px >= 0 and px <= 1 and py >= 0 and py <= 1 then
                    Show("on plan " .. floorID .. ":", ("%.3f, %.3f"):format(px, py))
                end
            end
        end
        if Locator.view and not ns.LocatorFloors[Locator.view] and Locator.HasPlan(Locator.view) then
            Show("on plan " .. tostring(Locator.view) .. ":", ("%.3f, %.3f"):format(Locator.ToPlan(Locator.view, fix.x, fix.y)))
        end
    end
end
