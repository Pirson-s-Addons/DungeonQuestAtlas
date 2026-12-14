local _, ns = ...

-- ==========================================
-- POSICION DENTRO DE LA MAZMORRA
-- ==========================================
-- Dentro de una instancia el juego no da la posicion (UnitPosition es nil y Forever no tiene
-- los uiMap de las mazmorras). Hasta la build 71309 (05-12-2026) se sacaba de la distancia a
-- maestros de vuelo (C_Navigation.GetDistance); ahora esa funcion da nil dentro. Lo que si da el
-- juego es DONDE pinta en pantalla el punto que sigue la flecha de navegacion (C_Navigation.GetFrame):
-- se siguen, uno tras otro y con la flecha oculta, maestros de vuelo cuyas coordenadas se conocen
-- (Data/Locator.lua; el juego los proyecta aunque esten en otro continente) y con los que caen en
-- pantalla se calcula desde donde mira la camara (posicion, giro, inclinacion y campo de vision:
-- seis incognitas, minimos cuadrados). El personaje esta delante de la camara a GetCameraZoom.
-- Comprobado el 08-12 en Sima Ignea: 29 nodos en pantalla, error de 0,3 pixeles.
-- Solo corre mientras algun plano de la mazmorra en la que estas esta a la vista
-- (UI/DungeonMap.lua: ns.Locator.Want / Release). /dqa locate: diagnostico.

local Locator = {}
ns.Locator = Locator

local LAG_START = 12      -- cuadros que se espera tras cambiar de nodo hasta medir lo que tarda el juego
local JUMP = 0.02         -- cambio en pantalla que cuenta como "ya es el nodo nuevo"
local LAG_SAMPLES = 5     -- cambios medidos que se tienen en cuenta (se usa el mayor, mas uno)
local WINDOW = 0.6        -- s que vale una lectura para el calculo (girar la camara las invalida)
local WINDOW_MOVING = 0.6 -- andando, sin camara aun: la busqueda desde cero no sabe que te mueves
local WINDOW_MOVING_MODEL = 1.2 -- andando con camara: el calculo cuenta con que se mueve y gira
local MIN_MOVING = 6      -- lecturas para el calculo andando (8 incognitas; la velocidad del juego ayuda)
local SEARCH_EVERY = 2    -- s entre busquedas desde cero (son caras: daban tirones)
local MAX_SPEED = 45      -- yardas/s: un salto mayor desde la posicion de antes no se cree (a la primera)
local FIRST_WINDOW = 20   -- sin camara aun se recorren todos los nodos (unos segundos): valen las de todo el barrido
local STILL_WINDOW = 4    -- parado y ya situado: lecturas de los ultimos s (si giras la camara, cuadra con las nuevas)
local MIN_POINTS = 6      -- lecturas en pantalla para calcular (6 incognitas)
local RMS_MAX = 0.004     -- error medio en pantalla (de -1 a 1) para aceptar una posicion
local SOLVE_EVERY = 0.25  -- s entre calculos
local IDLE_SWEEP = 1      -- s entre barridos parado y ya situado (cada cambio repinta el rastreador)
local IDLE_POINTS = 20    -- lecturas parado para dejar de medir un rato
local EXPLORE = 4         -- nodos fuera de la vista que se prueban en cada barrido (al girar entran)
local FIX_TTL = 3         -- s que se sigue ensenando una posicion sin renovarla
local HEAD = 1.5          -- yardas: la camara mira a la cabeza, no a los pies
local SMOOTH = 0.35       -- andando: cuanto se acerca la posicion a cada calculo nuevo (0-1)
local FAR = 1500          -- yardas desde el centro de la instancia: mas lejos es un calculo que no vale

local PIN_TYPE = Enum and Enum.SuperTrackingMapPinType and Enum.SuperTrackingMapPinType.TaxiNode
local TRACK = Enum and Enum.SuperTrackingType

local users = {}
local floorFor, floorNow, near = nil, nil, {} -- planta seguida (ver PLANTA) y en que instancia
local running, instanceID
local queue, qi, current = {}, 0, nil
local lastU, lastV, lastSeen, waited, changedAt -- donde salio el nodo anterior (y si salio), cuadros esperando y cuando cambio
local lags, lagFrames = {}, LAG_START -- cuadros que tardo el juego en mover el punto (medidos) y espera
local seenAt = {}         -- nodo -> ultima vez que salio en pantalla (sin camara, se miran primero)
local jumped              -- camara que salto lejos de la de antes (se acepta si la siguiente coincide)
local stillSince, stillK  -- desde cuando estas parado y el campo de vision medido parado
local nextSearch = 0      -- cuando se puede volver a buscar la camara desde cero
local movingSince         -- desde cuando andas
local readings = {}       -- { x, y, z, u, v, time }
local pose                -- ultima camara calculada { X, Y, Z, yaw, pitch, k, rms, count, time }
local fix                 -- ultima posicion del personaje { x, y, z, time, rms, count, still }
local nextSolve, pauseUntil = 0, 0
local saved, savedAlpha
local stats

local driver = CreateFrame("Frame")
driver:Hide()

-- Donde cae en pantalla el punto seguido: u, v de -1 a 1 (centro 0, arriba v > 0), o nil
local function ScreenPoint()
    if not ns.PlainText(C_Navigation.HasValidScreenPosition()) then return end
    if ns.PlainText(C_Navigation.WasClampedToScreen()) then return end
    local f = C_Navigation.GetFrame()
    if not f then return end
    local fx, fy = f:GetCenter()
    fx, fy = ns.PlainText(fx), ns.PlainText(fy)
    if type(fx) ~= "number" or type(fy) ~= "number" then return end
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return fx * k / UIParent:GetWidth() * 2 - 1, fy * k / UIParent:GetHeight() * 2 - 1
end

-- Proyeccion de un punto con la camara p = { X, Y, Z, yaw, pitch, k }: u, v (nil si detras)
local function Project(p, x, y, z, aspect)
    local dx, dy, dz = x - p[1], y - p[2], z - p[3]
    local c, s, ct, st = math.cos(p[4]), math.sin(p[4]), math.cos(p[5]), math.sin(p[5])
    local zc = dx * c * ct + dy * s * ct + dz * st
    if zc <= 1 then return end
    local xc = dx * s - dy * c
    local yc = -dx * c * st - dy * s * st + dz * ct
    return xc / zc * p[6], yc / zc * p[6] * aspect
end
Locator.Project = Project

-- Camara en el instante de una lectura. p = { X, Y, Z, giro, inclinacion, vx, vy, giro/s }: andando la
-- camara se mueve y gira mientras se leen los nodos (dt: s desde ahora, negativo)
local cam = {}
local function CameraAt(p, k, dt)
    cam[1], cam[2], cam[3] = p[1] + (p[6] or 0) * dt, p[2] + (p[7] or 0) * dt, p[3]
    cam[4], cam[5], cam[6] = p[4] + (p[8] or 0) * dt, p[5], k or p[6]
    return cam
end

-- Diferencias entre donde caerian los nodos con la camara p y donde los pinto el juego
local function Residuals(p, list, aspect, k, now)
    local r = {}
    for _, o in ipairs(list) do
        local u, v = Project(k and now and CameraAt(p, k, o[6] - now) or p, o[1], o[2], o[3], aspect)
        if not u then u, v = o[4] + 5, o[5] + 5 end
        r[#r + 1], r[#r + 2] = u - o[4], v - o[5]
    end
    return r
end

local function SumSq(r)
    local t = 0
    for _, e in ipairs(r) do t = t + e * e end
    return t
end

-- Levenberg-Marquardt con derivadas numericas sobre los N primeros valores de p
local STEP = { 1, 1, 1, 1e-4, 1e-4, 1e-4, 0.1, 0.1, 1e-4 }
local function Refine(p, N, steps, F, rounds)
    local lambda = 1e-3
    local r = F(p)
    local cost = SumSq(r)
    for _ = 1, rounds do
        local J = {}
        for i = 1, N do
            local q = { unpack(p) }
            q[i] = q[i] + steps[i]
            local rq = F(q)
            local col = {}
            for n = 1, #r do col[n] = (rq[n] - r[n]) / steps[i] end
            J[i] = col
        end
        local M = {}
        for i = 1, N do
            local row = {}
            for j = 1, N do
                local t = 0
                for n = 1, #r do t = t + J[i][n] * J[j][n] end
                row[j] = t + (i == j and lambda * (1 + t) or 0)
            end
            local g = 0
            for n = 1, #r do g = g - J[i][n] * r[n] end
            row[N + 1] = g
            M[i] = row
        end
        for i = 1, N do -- Gauss-Jordan
            local piv = i
            for j = i + 1, N do if math.abs(M[j][i]) > math.abs(M[piv][i]) then piv = j end end
            M[i], M[piv] = M[piv], M[i]
            if M[i][i] == 0 then return p, cost end
            for j = 1, N do
                if j ~= i then
                    local f = M[j][i] / M[i][i]
                    for c = i, N + 1 do M[j][c] = M[j][c] - f * M[i][c] end
                end
            end
        end
        local q = { unpack(p) }
        for i = 1, N do q[i] = p[i] + M[i][N + 1] / M[i][i] end
        local rq = F(q)
        local cq = SumSq(rq)
        if cq < cost then
            p, r, cost, lambda = q, rq, cq, lambda * 0.3
            if cost < 1e-12 then break end
        else
            lambda = lambda * 10
            if lambda > 1e8 then break end
        end
    end
    return p, cost
end

local STATIC_STEPS = { STEP[1], STEP[2], STEP[3], STEP[4], STEP[5], STEP[6] }
local MOVING_STEPS = { STEP[1], STEP[2], STEP[3], STEP[4], STEP[5], STEP[7], STEP[8], STEP[9] }

-- Camara quieta que mejor explica las lecturas. start: la de antes (o nil: se prueban 24 giros,
-- primero a lo bruto y luego solo el mejor). k: campo de vision fijo (nil: se calcula)
function Locator.SolveCamera(list, aspect, start, cx, cy, cz, k)
    local F = function(p) return Residuals(p, list, aspect) end
    local N = k and 5 or 6
    local best, bestCost
    local function Try(p, rounds)
        if k then p[6] = k end
        local q, cost = Refine(p, N, STATIC_STEPS, F, rounds)
        if not bestCost or cost < bestCost then best, bestCost = q, cost end
    end
    if start then
        Try({ unpack(start, 1, 6) }, 15)
    else
        for i = 0, 23 do Try({ cx or 0, cy or 0, cz or 0, i * math.pi / 12, -0.3, 1.1 }, 6) end
        Try(best, 25)
    end
    return best, math.sqrt(bestCost / (2 * #list))
end

-- Andando: camara que se mueve en linea recta y gira a ritmo fijo durante las lecturas (k fijo).
-- Con pocas lecturas la velocidad sale disparatada: se le pide que valga lo que dice el juego
-- (speed, yardas/s) y que el giro sea pequeno. Devuelve tambien la velocidad calculada.
local V_WEIGHT, TURN_WEIGHT = 0.0005, 0.002
function Locator.SolveMoving(list, aspect, start, k, now, speed)
    local F = function(p)
        local r = Residuals(p, list, aspect, k, now)
        r[#r + 1] = (math.sqrt(p[6] * p[6] + p[7] * p[7]) - speed) * V_WEIGHT
        r[#r + 1] = p[8] * TURN_WEIGHT
        return r
    end
    local p = Refine({ start[1], start[2], start[3], start[4], start[5], 0, 0, 0 }, 8, MOVING_STEPS, F, 15)
    local rms = math.sqrt(SumSq(Residuals(p, list, aspect, k, now)) / (2 * #list))
    return p, rms, math.sqrt(p[6] * p[6] + p[7] * p[7])
end

-- Centro de la instancia (plantas con rectangulo, o los puntos calibrados) para empezar a buscar
local function Center(id)
    local c = ns.LocatorCenters[id]
    if c then return c[1], c[2] end
    local sx, sy, n = 0, 0, 0
    for _, r in pairs(ns.LocatorFloors) do
        if r[5] == id then sx, sy, n = sx + (r[1] + r[3]) / 2, sy + (r[2] + r[4]) / 2, n + 1 end
    end
    if n > 0 then return sx / n, sy / n end
    return 0, 0
end

-- Campo de vision: el vertical es 0,6 x cameraFov (medido el 08-12: con 90, 54 grados). k = 1 / tan(horizontal / 2)
function Locator.FovK(aspect)
    local fov = tonumber(GetCVar and GetCVar("cameraFov")) or 90
    return 1 / (math.tan(math.rad(fov * 0.6) / 2) * aspect)
end

-- Nodos que la camara de ahora pinta en pantalla (sin camara: los vistos en el ultimo barrido),
-- mas unos pocos al azar; al principio, todos
local function BuildQueue(aspect, now)
    local list, rest = {}, {}
    local any = next(seenAt) ~= nil
    for id, n in pairs(ns.LocatorNodes) do
        local u, v, inside
        if pose then
            u, v = Project(pose, n[1], n[2], n[3], aspect)
            inside = u and math.abs(u) < 1.05 and math.abs(v) < 1.05
        else
            inside = not any or (seenAt[id] and now - seenAt[id] < FIRST_WINDOW)
        end
        if inside then
            list[#list + 1] = id
        else
            rest[#rest + 1] = id
        end
    end
    for _ = 1, math.min(EXPLORE, #rest) do list[#list + 1] = table.remove(rest, math.random(#rest)) end
    return list
end

local function Since(t)
    local list = {}
    for _, o in ipairs(readings) do
        if o[6] >= t then list[#list + 1] = o end
    end
    return list
end

-- Las n lecturas mas recientes (la busqueda desde cero no necesita mas)
local function Last(list, n)
    if #list <= n then return list end
    local out = {}
    for i = #list - n + 1, #list do out[#out + 1] = list[i] end
    return out
end

local function Solve(now)
    local aspect = UIParent:GetWidth() / UIParent:GetHeight()
    for i = #readings, 1, -1 do
        if now - readings[i][6] > FIRST_WINDOW then table.remove(readings, i) end
    end
    local speed = ns.PlainText(GetUnitSpeed and GetUnitSpeed("player"))
    if type(speed) ~= "number" then speed = nil end
    local moving = speed and speed > 0
    -- Andando la camara de antes sirve de partida aunque tenga unos segundos (el calculo la alcanza)
    local recent = pose and now - pose.time < (moving and 5 or 2)
    local cx, cy = Center(instanceID)
    local k = stillK or Locator.FovK(aspect)
    local p, rms, list
    if recent then
        if moving then
            -- Andando: la camara se mueve y gira durante las lecturas; se calcula con eso
            -- (desde que echaste a andar: mezclar lecturas de parado y andando no casa con una recta)
            list = Since(math.max(movingSince or 0, now - WINDOW_MOVING_MODEL))
            if #list >= MIN_MOVING then
                local v
                p, rms, v = Locator.SolveMoving(list, aspect, pose, k, now, speed)
                if v > speed * 1.5 + 3 then p = nil end -- mas rapido de lo que vas: no vale
            end
        else
            -- Parado: todas desde que te paraste y el campo de vision libre (lo mas preciso);
            -- si no cuadra (giraste la camara), solo las ultimas
            list = Since(math.max(stillSince or now, now - STILL_WINDOW))
            if #list >= MIN_POINTS then p, rms = Locator.SolveCamera(Last(list, 40), aspect, pose, cx, cy, 0) end
            if p and rms <= RMS_MAX and #list >= 12 then stillK = p[6] end
            if not p or rms > RMS_MAX then
                list = Since(now - WINDOW)
                if #list >= MIN_POINTS then p, rms = Locator.SolveCamera(list, aspect, pose, cx, cy, 0, k) end
            end
        end
    elseif now >= nextSearch then
        -- Sin camara: busqueda desde cero (la cara), como mucho cada SEARCH_EVERY s
        nextSearch = now + SEARCH_EVERY
        list = Last(moving and Since(now - WINDOW_MOVING) or (speed == 0 and Since(stillSince or now)) or readings, 30)
        if #list >= MIN_POINTS then
            p, rms = Locator.SolveCamera(list, aspect, nil, cx, cy, 0, moving and k or nil)
            stats.searches = (stats.searches or 0) + 1
        end
    end
    if not p then return end
    stats.solves = stats.solves + 1
    stats.lastRms = rms
    if rms > RMS_MAX or math.abs(p[1] - cx) > FAR or math.abs(p[2] - cy) > FAR then
        stats.rejected = stats.rejected + 1
        return
    end
    -- Un salto imposible desde la posicion de antes: se espera a otra que lo confirme
    if pose and now - pose.time < 2 then
        local d = math.sqrt((p[1] - pose[1]) ^ 2 + (p[2] - pose[2]) ^ 2)
        if d > MAX_SPEED * (now - pose.time) + 10 then
            stats.jumps = (stats.jumps or 0) + 1
            if not (jumped and math.abs(p[1] - jumped[1]) + math.abs(p[2] - jumped[2]) < 10) then
                jumped = p
                return
            end
        end
    end
    jumped = nil
    pose = { p[1], p[2], p[3], p[4], p[5], moving and k or p[6], rms = rms, count = #list, time = now }

    -- El personaje: delante de la camara, a la distancia del zoom
    local zoom = tonumber(ns.PlainText(GetCameraZoom and GetCameraZoom())) or 0
    local ct = math.cos(p[5])
    local x, y, z = p[1] + zoom * ct * math.cos(p[4]), p[2] + zoom * ct * math.sin(p[4]), p[3] + zoom * math.sin(p[5]) - HEAD
    -- Andando cada calculo lleva pocas lecturas y tiembla: se suaviza con la posicion de antes
    if moving and fix and now - fix.time < 1 then
        x, y, z = fix.x + SMOOTH * (x - fix.x), fix.y + SMOOTH * (y - fix.y), fix.z + SMOOTH * (z - fix.z)
    end
    fix = { x = x, y = y, z = z, time = now, rms = rms, count = #list, still = speed == 0 }
    stats.fixes = stats.fixes + 1

    Locator.Follow(fix.x, fix.y, fix.z, now)
    -- Parado y con muchas lecturas: se mide menos (cada cambio de nodo repinta el rastreador)
    if fix.still and #list >= IDLE_POINTS then pauseUntil = now + IDLE_SWEEP end
end

-- Otro seguimiento (una mision, un waypoint) se ha puesto por encima del nuestro
local function Outranked(id)
    local top = C_SuperTrack.GetHighestPrioritySuperTrackingType and C_SuperTrack.GetHighestPrioritySuperTrackingType()
    if top ~= nil and TRACK and top ~= TRACK.MapPin then
        stats.outranked = top
        return true
    end
    local kind, pin = C_SuperTrack.GetSuperTrackedMapPin()
    return not (kind == PIN_TYPE and pin == id)
end

local function Step(now)
    local speed = ns.PlainText(GetUnitSpeed and GetUnitSpeed("player"))
    if speed == 0 then stillSince, movingSince = stillSince or now, nil
    elseif speed then stillSince, pauseUntil, movingSince = nil, 0, movingSince or now end
    if current then
        waited = waited + 1
        local u, v = ScreenPoint()
        -- Cuando deja de salir donde el nodo anterior: lo que tarda el juego en moverlo
        -- (un salto de verdad: andando, el mismo punto tiembla un poco de un cuadro a otro)
        -- (o que pase de estar en pantalla a no estarlo, o al reves)
        if not changedAt and lastSeen ~= nil then
            if (u ~= nil) ~= lastSeen or (u and lastU and math.abs(u - lastU) + math.abs(v - lastV) > JUMP) then changedAt = waited end
        end
        if waited < lagFrames then return end
        if changedAt then
            table.insert(lags, 1, changedAt)
            lags[LAG_SAMPLES + 1] = nil
            local m = 0
            for _, l in ipairs(lags) do m = math.max(m, l) end
            if #lags >= 3 then lagFrames = m + 1 end
        end
        lastU, lastV, lastSeen = u, v, u ~= nil
        if u and not Outranked(current) then
            local n = ns.LocatorNodes[current]
            readings[#readings + 1] = { n[1], n[2], n[3], u, v, now }
            seenAt[current] = now
            stats.readings = stats.readings + 1
        end
        current = nil
    end
    if now >= nextSolve then
        nextSolve = now + SOLVE_EVERY
        Solve(now)
    end
    if now < pauseUntil then return end
    qi = qi + 1
    if not queue[qi] then
        queue, qi = BuildQueue(UIParent:GetWidth() / UIParent:GetHeight(), now), 1
        stats.sweeps = stats.sweeps + 1
    end
    current, waited, changedAt = queue[qi], 0, nil
    C_SuperTrack.SetSuperTrackedMapPin(PIN_TYPE, current)
    stats.switches = stats.switches + 1
end

local reported
driver:SetScript("OnUpdate", function()
    local now = GetTime()
    local ok, err = pcall(Step, now)
    if not ok then
        stats.lastError = err
        pauseUntil = now + 1
        current = nil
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
    local N, S = C_Navigation, C_SuperTrack
    return N and N.GetFrame and N.HasValidScreenPosition and N.WasClampedToScreen and S and S.SetSuperTrackedMapPin
        and S.GetSuperTrackedMapPin and S.ClearSuperTrackedMapPin and PIN_TYPE ~= nil
end

local function Stop()
    if not running then return end
    running = false
    driver:Hide()
    Restore(saved)
    saved = nil
    ShowArrow(true)
    fix, pose, current = nil, nil, nil
end

local function Start(id)
    if not Supported() then return false end
    Stop()
    if floorFor ~= id then
        local last = ns.char and ns.char.locFloor -- tras un /reload dentro sigue en la misma
        floorFor, floorNow, near = id, last and last[1] == id and last[2] or nil, {}
    end
    running, instanceID = true, id
    queue, qi, current, readings, pose, fix = {}, 0, nil, {}, nil, nil
    lastU, lastV, lastSeen, lags, lagFrames, seenAt, jumped, stillSince, stillK = nil, nil, nil, {}, LAG_START, {}, nil, nil, nil
    nextSolve, pauseUntil, nextSearch, movingSince = 0, 0, 0, nil
    stats = { start = GetTime(), switches = 0, readings = 0, sweeps = 0, solves = 0, rejected = 0, fixes = 0 }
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
    if not ns.db.mapLocate or Locator.screenTesting then return Locator.Release(user) end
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

-- Hacia donde mira la camara: un punto lejano en esa direccion (el plano gira la flecha hacia el)
function Locator.ViewAngle()
    if not (running and pose and fix) then return end
    return fix.x + 100 * math.cos(pose[4]), fix.y + 100 * math.sin(pose[4]), 0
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
-- salio desplazado; DALARAN2: 4 puntos, peor 0,9 %). Pasado el 11-12 a los mapas de Santiago Reyes
-- (escala y desplazamiento medidos alineando los dos dibujos).
ns.LocatorFit.DALARAN1 = ns.LocatorFit.DALARAN1 or { 1.21816, -0.00178647, -0.00077751, 0.0013104, -0.00119748, 0.00258625 }
ns.LocatorFit.DALARAN2 = ns.LocatorFit.DALARAN2 or { 0.737595, 0.000287879, -0.000991543, 1.06739, -0.00129004, -0.000619269 }
-- Cavernas de Brazanegra: paso de la planta 1 a la 2; Ciudad de Dalaran: rampa de las cloacas
-- Cima Hyjal (2981): sus dos primeras plantas estan una encima de otra; se distinguen por la altura
ns.LocatorFit.HYJAL = ns.LocatorFit.HYJAL or { 2.838086, 0, -0.000502072, -3.294092, -0.000752741, 0 }
ns.LocatorFit.HYJAL2 = ns.LocatorFit.HYJAL2 or { 2.802073, 0, -0.000541269, -3.779399, -0.000849107, 0 }
ns.LocatorHeights = ns.LocatorHeights or { HYJAL = { 900, 1500 }, HYJAL2 = { -1000, 750 } } -- planta -> { Z minima, Z maxima }
ns.LocatorCenters = ns.LocatorCenters or { [2981] = { -5030, 4550 } } -- instancias sin rectangulo y lejos de 0, 0
ns.LocatorLinks[48] = ns.LocatorLinks[48] or { { { 222, -544.08, -47.84, -39.29 }, { 221, -553.63, 11.00, -45.61 } } }
ns.LocatorLinks[2959] = ns.LocatorLinks[2959] or { { { "DALARAN1", 179.37, 282.53, 77.72 }, { "DALARAN2", 177.80, 272.13, 98.79 } } }

-- Sistema lineal n x n (minimos cuadrados de la calibracion)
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

-- true / false: esa planta esta (o no) a esa altura; nil si no se sabe
function Locator.AtHeight(floorID, z)
    local h = ns.LocatorHeights[floorID]
    if h and z then return z >= h[1] and z <= h[2] end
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

-- /dqa locate screen: prueba de la posicion por la pantalla (sin GetDistance, bloqueada desde la
-- build 71309). Recorre los maestros de vuelo y apunta donde los pinta el juego en pantalla; luego
-- pone waypoints propios en coordenadas de la instancia (mapa de continente) y mira si salen.
-- Solo diagnostico: devuelve lo que el jugador seguia al acabar.
local function ScreenOf()
    local okV, valid = pcall(C_Navigation.HasValidScreenPosition)
    local okC, clamped = pcall(C_Navigation.WasClampedToScreen)
    local okS, state = pcall(C_Navigation.GetTargetState)
    local f = C_Navigation.GetFrame()
    local fx, fy
    if f then fx, fy = f:GetCenter() end
    fx, fy = ns.PlainText(fx), ns.PlainText(fy)
    local u, v
    if type(fx) == "number" and type(fy) == "number" then
        local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
        u = fx * k / UIParent:GetWidth() * 2 - 1
        v = fy * k / UIParent:GetHeight() * 2 - 1
    end
    return okV and ns.PlainText(valid), okC and ns.PlainText(clamped), okS and ns.PlainText(state), u, v
end

-- Mapa de continente -> conversion de coordenadas del mundo a 0-1 (afin, de tres esquinas)
local function WorldToMap(uiMapID)
    if not (C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local function W(x, y)
        local _, w = C_Map.GetWorldPosFromMapPos(uiMapID, CreateVector2D(x, y))
        return w
    end
    local o, a, b = W(0, 0), W(1, 0), W(0, 1)
    if not (o and a and b) then return end
    local ax, ay, bx, by = a.x - o.x, a.y - o.y, b.x - o.x, b.y - o.y
    local det = ax * by - ay * bx
    if det == 0 then return end
    return function(X, Y)
        local dx, dy = X - o.x, Y - o.y
        return (dx * by - dy * bx) / det, (ax * dy - ay * dx) / det
    end
end

local function ScreenTest()
    if not (C_Navigation and C_Navigation.GetFrame and C_SuperTrack and C_SuperTrack.SetSuperTrackedMapPin) then
        Show("screen:", "API missing")
        return
    end
    if Locator.screenTesting then return end
    Locator.screenTesting = true
    Stop()
    local id = Locator.CurrentInstance()
    local zoom = GetCameraZoom and ns.PlainText(GetCameraZoom())
    Show("screen:", ("instance %d, fov %s, zoom %s, UI %dx%d. Keep the camera still ~15 s"):format(id,
        tostring(GetCVar and GetCVar("cameraFov")), F(zoom), UIParent:GetWidth(), UIParent:GetHeight()))
    local s = Remember()
    local oldWaypoint = C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
    ShowArrow(false)
    -- Pasos: todos los maestros de vuelo, luego los waypoints
    local steps = {}
    for nodeID in pairs(ns.LocatorNodes) do steps[#steps + 1] = { node = nodeID } end
    table.sort(steps, function(a, b) return a.node < b.node end)
    local rect
    for _, r in pairs(ns.LocatorFloors) do
        if r[5] == id then rect = r break end
    end
    if rect then
        local cx, cy = (rect[1] + rect[3]) / 2, (rect[2] + rect[4]) / 2
        local spots = { { "centre", cx, cy }, { "minX", rect[1], cy }, { "maxX", rect[3], cy }, { "minY", cx, rect[2] }, { "maxY", cx, rect[4] } }
        for _, mapID in ipairs({ 1414, 1415 }) do
            local conv = WorldToMap(mapID)
            if not conv then Show("waypoint " .. mapID .. ":", "no world rect") end
            for _, p in ipairs(conv and spots or {}) do
                local mu, mv = conv(p[2], p[3])
                steps[#steps + 1] = { map = mapID, name = p[1], u = mu, v = mv, X = p[2], Y = p[3] }
            end
        end
    else
        Show("waypoints:", "no world rect for this instance (only the classic dungeons have one)")
    end
    local onScreen, total, i, seen = 0, 0, 0, {}
    local function Finish()
        C_SuperTrack.ClearSuperTrackedMapPin()
        if C_Map.ClearUserWaypoint then C_Map.ClearUserWaypoint() end
        if oldWaypoint and C_Map.SetUserWaypoint then C_Map.SetUserWaypoint(oldWaypoint) end
        Restore(s)
        ShowArrow(true)
        Locator.screenTesting = false
        Show("screen:", ("done: %d of %d flight masters on screen (not clamped)"):format(onScreen, total))
        if #seen >= MIN_POINTS then
            local p, rms = Locator.SolveCamera(seen, UIParent:GetWidth() / UIParent:GetHeight(), nil, Center(id))
            local zoom = tonumber(ns.PlainText(GetCameraZoom and GetCameraZoom())) or 0
            local x = p[1] + zoom * math.cos(p[5]) * math.cos(p[4])
            local y = p[2] + zoom * math.cos(p[5]) * math.sin(p[4])
            Show("solve:", ("screen error %.4f, camera yaw %.0f pitch %.0f fov %.0f, you at X %s Y %s"):format(rms,
                math.deg(p[4]) % 360, math.deg(p[5]), 2 * math.deg(math.atan(1 / p[6])), F(x), F(y)))
            for floorID, r in pairs(ns.LocatorFloors) do
                if r[5] == id then Show("on plan " .. floorID .. ":", ("%.3f, %.3f"):format(Locator.ToPlan(floorID, x, y))) end
            end
        end
    end
    local function Next()
        i = i + 1
        local st = steps[i]
        if not st then return Finish() end
        if st.node then
            C_SuperTrack.SetSuperTrackedMapPin(PIN_TYPE, st.node)
        else
            local ok, wasSet = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(st.map, st.u, st.v))
            if C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
            st.set = ok and tostring(wasSet) or ("error " .. tostring(wasSet))
        end
        C_Timer.After(0.2, function()
            local valid, clamped, state, u, v = ScreenOf()
            local where = u and ("%.3f, %.3f"):format(u, v) or "no frame"
            if st.node then
                total = total + 1
                if valid and not clamped then
                    onScreen = onScreen + 1
                    local n = ns.LocatorNodes[st.node]
                    seen[#seen + 1] = { n[1], n[2], n[3], u, v }
                    Show("node " .. st.node .. ":", ("ON SCREEN %s, state %s"):format(where, tostring(state)))
                end
            else
                Show(("waypoint %d %s:"):format(st.map, st.name), ("map %.3f, %.3f (world %s, %s), set %s, valid %s, clamped %s, state %s, screen %s")
                    :format(st.u, st.v, F(st.X), F(st.Y), st.set, tostring(valid), tostring(clamped), tostring(state), where))
            end
            Next()
        end)
    end
    Next()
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
    elseif not fix.still then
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
    if arg == "test" or arg == "screen" then return ScreenTest() end
    if arg == "calib" or arg == "undo" or arg == "from" or arg == "to" then return Calibrate(arg) end
    local id = Locator.CurrentInstance()
    local ux, uy = UnitPosition("player")
    Show("instance:", id)
    Show("UnitPosition:", ("%s %s"):format(F(ns.PlainText(ux)), F(ns.PlainText(uy))))
    Show("GetPlayerFacing:", F(ns.PlainText(GetPlayerFacing and GetPlayerFacing())))
    local best = C_Map.GetBestMapForUnit and ns.PlainText(C_Map.GetBestMapForUnit("player"))
    local info = best and C_Map.GetMapInfo and C_Map.GetMapInfo(best)
    Show("game map:", ("%s %s, subzone %s"):format(tostring(best), info and ns.PlainText(info.name) or "",
        tostring(GetSubZoneText and ns.PlainText(GetSubZoneText()))))
    Show("speed:", F(GetUnitSpeed and ns.PlainText(GetUnitSpeed("player"))))
    Show("floor:", ("%s (shown %s), %d link(s) here, calibration %s"):format(tostring(floorNow), tostring(Locator.view),
        #(Links(id) or {}), Locator.calibrating and "on" or "off"))
    Show("API:", Supported() and "ok" or "missing")
    Show("option:", ns.db.mapLocate and "on" or "off")
    if not stats then
        Show("locator:", "never ran (open the dungeon map inside the dungeon)")
        return
    end
    local secs = GetTime() - stats.start
    Show("locator:", ("%s, %.0f s: %d switches, %d sweeps, %d on-screen readings, %d solves (%d rejected), %d fixes, %d floor links")
        :format(running and "running" or "stopped", secs, stats.switches, stats.sweeps, stats.readings, stats.solves,
            stats.rejected, stats.fixes, stats.links or 0))
    Show("wait per node:", ("%d frames (%d measured)"):format(lagFrames, #lags))
    if stats.lastRms then Show("last screen error:", ("%.4f (limit %.4f)"):format(stats.lastRms, RMS_MAX)) end
    if stats.outranked then Show("outranked by type:", stats.outranked) end
    if stats.lastError then Show("error:", stats.lastError) end
    if pose then
        Show("camera:", ("X %s Y %s Z %s, yaw %.0f, pitch %.0f, fov %.0f"):format(F(pose[1]), F(pose[2]), F(pose[3]),
            math.deg(pose[4]) % 360, math.deg(pose[5]), 2 * math.deg(math.atan(1 / pose[6]))))
    end
    if fix then
        Show("position:", ("X %s Y %s Z %s, screen error %.4f from %d nodes, %.1f s ago, %s"):format(
            F(fix.x), F(fix.y), F(fix.z), fix.rms, fix.count, GetTime() - fix.time, fix.still and "still" or "moving"))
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
