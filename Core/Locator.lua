local ADDON, ns = ...

-- ==========================================
-- POSICION DENTRO DE LA MAZMORRA
-- ==========================================
-- Dentro de una instancia el juego no da la posicion (UnitPosition es nil y Forever no tiene
-- los uiMap de las mazmorras). Hasta la build 71309 (05-12-2026) se sacaba de la distancia a
-- maestros de vuelo (C_Navigation.GetDistance); ahora esa funcion da nil dentro. Lo que si da el
-- juego es DONDE pinta en pantalla el punto que sigue la flecha de navegacion (C_Navigation.GetFrame):
-- se siguen, uno tras otro y con la flecha oculta, maestros de vuelo y puntos de interes cuyas
-- coordenadas se conocen (Data/Locator.lua; el juego los proyecta aunque esten en otro continente) y
-- con lo que sale en pantalla se calcula desde donde mira la camara (posicion, giro e inclinacion:
-- cinco incognitas, minimos cuadrados; el campo de vision sale de cameraFov). El personaje esta
-- delante de la camara a GetCameraZoom.
-- Comprobado el 08-12 en Sima Ignea: 29 nodos en pantalla, error de 0,3 pixeles.
-- Solo corre mientras algun plano de la mazmorra en la que estas esta a la vista
-- (UI/DungeonMap.lua: ns.Locator.Want / Release). /dqa locate: diagnostico.
--
-- Como se mide (16-12-2026):
-- * Cada nodo se lee en cuanto el juego lo pinta: al empezar y cada 10 s se sostiene un nodo 8 cuadros
--   y se mira en que cuadro deja de moverse el punto; esa es la espera por nodo (la mayor de las 3
--   ultimas medidas).
-- * Los nodos se eligen en anillo: el mas cercano de cada uno de 16 rumbos (los de muy cerca de la
--   instancia no) mas los que la camara tiene a la vista, alternando para que dos seguidos caigan lejos.
-- * Un nodo pegado al borde (fuera de la vista o detras) tambien cuenta: la camara buena no puede
--   ponerlo dentro de la pantalla.
-- * Los puntos de interes no traen altura: se aprende con las posiciones buenas (DungeonQuestAtlasDB.locPoiZ)
--   y desde ahi cuentan como los demas.
-- * Entre calculos la posicion avanza con la velocidad y las teclas de movimiento.
-- * Si otro addon usa la misma flecha para lo mismo, se para y lo dice en el plano.

local Locator = {}
ns.Locator = Locator

local PROBE_FRAMES = 8    -- cuadros que se sostiene un nodo para medir lo que tarda el juego en pintarlo
local PROBE_EVERY, PROBE_KEEP = 10, 3 -- s entre medidas y medidas que cuentan (manda la mayor)
local JUMP = 0.02         -- cambio en pantalla que cuenta como "ya es el nodo nuevo"
local WINDOW = 0.6        -- s que vale una lectura para el calculo (girar la camara las invalida)
local WINDOW_MOVING = 0.6 -- andando, sin camara aun: la busqueda desde cero no sabe que te mueves
local WINDOW_MOVING_MODEL = 1.2 -- andando con camara: el calculo cuenta con que se mueve y gira
local MIN_MOVING = 6      -- lecturas en pantalla para el calculo andando
local MOVING_NODES = 5    -- nodos distintos entre ellas (8 incognitas: el mismo nodo dos veces casi no suma)
local MAX_SPEED = 45      -- yardas/s: un salto mayor desde la posicion de antes no se cree (a la primera)
local KEEP = 20           -- s que se guardan las lecturas
local STILL_WINDOW = 4    -- parado y ya situado: lecturas de los ultimos s (si giras la camara, cuadra con las nuevas)
local MIN_POINTS = 6      -- lecturas en pantalla para calcular (5 incognitas)
local RMS_MAX = 0.004     -- error medio en pantalla (de -1 a 1) para aceptar una posicion
local SPREAD_MAX = 2.5    -- yardas: posicion que con ese error en pantalla podria caer mas lejos no se ensena
local NOISE_FLOOR = 0.0005 -- error en pantalla que se supone como poco (medio pixel)
local SOLVE_EVERY = 0.2   -- s entre calculos
local BUDGET = 4          -- ms por cuadro para la busqueda desde cero (de una vez daba tirones)
local IDLE_SWEEP = 1      -- s entre barridos parado y ya situado (cada cambio repinta el rastreador)
local IDLE_POINTS = 12    -- nodos que cuadran parado para medir menos
local FIX_TTL = 3         -- s que se sigue ensenando una posicion sin renovarla
local HEAD = 1.5          -- yardas: la camara mira a la cabeza, no a los pies
local SMOOTH = 0.5        -- andando: cuanto se acerca la posicion prevista a cada calculo nuevo (0-1)
local PREDICT_MAX = 3     -- s que se adelanta la posicion con la velocidad sin un calculo nuevo
local FAR = 1500          -- yardas desde el centro de la instancia: mas lejos es un calculo que no vale
local KEEP_AWAY = 900     -- yardas: nodos mas cerca de la instancia que esto no se usan (pueden darse por alcanzados)
local SECTORS, RING = 16, 20 -- rumbos del anillo y nodos que lleva como poco
local VIEW_MAX, POI_MAX = 24, 4 -- con camara: nodos a la vista que lleva (los mas cercanos) y puntos sin altura
local RING_TTL, RING_TURN = 1, 0.25 -- s y giro de camara (rad) para rehacer el anillo
local POSE_FRESH = 1.5    -- s que vale la camara calculada para saber que nodos se ven
local SEEN_FOR = 3        -- s que un rumbo que salio en pantalla sigue mirandose entero (sin camara aun)
local REBUILD = 150       -- yardas que te mueves para rehacer el anillo
local REFUSE_AFTER = 3    -- veces que el juego no deja seguir un punto antes de dejarlo
local POI_SAMPLES, POI_SPREAD = 3, 15 -- alturas medidas de un punto de interes para usarlo, y lo que pueden diferir
local POI_SURE = 1        -- yardas: posicion que vale para medir alturas
local CONFIRM = 3         -- yardas entre dos busquedas para fiarse de la primera posicion
local OTHER_CALLS, OTHER_GAP, OTHER_HOLD = 3, 1.5, 3 -- otro addon que cambia el punto 3 veces en 1,5 s: se le dejan 3 s
local BEHIND_SHARE = 0.1  -- sin posicion y con casi todo pegado al borde: pedir que gire la camara

local TYPES = Enum and Enum.SuperTrackingMapPinType
local TRACK = Enum and Enum.SuperTrackingType

local users = {}
local floorFor, floorNow, near = nil, nil, {} -- planta seguida (ver PLANTA) y en que instancia
local running, instanceID
local pins, byKey         -- todos los puntos { X, Y, Z, kind, id } (Z nil: punto de interes sin altura aun)
local ring, ri, ringX, ringY, ringAt, ringYaw = {}, 0, nil, nil, 0, nil
local current             -- nodo pedido { pin, age, probe }
local last                -- ultima lectura { u, v, clamped, pin }
local hold, probes, nextProbe = PROBE_FRAMES, {}, 0 -- cuadros por nodo, ultimas medidas, cuando medir otra vez
local seenSector = {}     -- rumbo -> ultima vez que un nodo suyo salio en pantalla
local stillSince, movingSince
local readings = {}       -- { x, y, z, u, v, time, clamped = bool }
local poiSeen = {}        -- lecturas de puntos de interes sin altura { pin, u, v, time }
local search              -- busqueda desde cero en marcha (corrutina)
local pose                -- ultima camara calculada { X, Y, Z, yaw, pitch, k, rms, count, time }
local fix                 -- ultima posicion del personaje { x, y, z, time, rms, count, still }
local jumped              -- personaje que salto lejos del de antes (se acepta si el siguiente coincide)
local candidate           -- primera posicion de una busqueda, a falta de otra que la confirme
local nextSolve, pauseUntil, idle, rested = 0, 0, false, false
local saved, savedAlpha, own, pressed
local other = { at = 0, burst = 0, untilT = 0 }
local stats

local driver = CreateFrame("Frame")
driver:Hide()

-- Donde cae en pantalla el punto seguido: u, v de -1 a 1 (centro 0, arriba v > 0) y si esta pegado
-- al borde, o nil
local function ScreenPoint()
    if not ns.PlainText(C_Navigation.HasValidScreenPosition()) then return end
    local f = C_Navigation.GetFrame()
    if not f then return end
    local fx, fy = f:GetCenter()
    fx, fy = ns.PlainText(fx), ns.PlainText(fy)
    if type(fx) ~= "number" or type(fy) ~= "number" then return end
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return fx * k / UIParent:GetWidth() * 2 - 1, fy * k / UIParent:GetHeight() * 2 - 1,
        ns.PlainText(C_Navigation.WasClampedToScreen()) == true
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

-- Camara en el instante de una lectura (dt: s desde ahora, negativo). Andando, p = { X, Y, Z, giro,
-- inclinacion, vx, vy, giro/s } es la cabeza del personaje, que se mueve a (vx, vy), y la camara va
-- detras a la distancia zoom girando a ritmo fijo
local cam = {}
local function CameraAt(p, k, dt, zoom)
    local yaw = p[4] + (p[8] or 0) * dt
    local ct = math.cos(p[5])
    cam[1] = p[1] + (p[6] or 0) * dt - zoom * ct * math.cos(yaw)
    cam[2] = p[2] + (p[7] or 0) * dt - zoom * ct * math.sin(yaw)
    cam[3] = p[3] - zoom * math.sin(p[5])
    cam[4], cam[5], cam[6] = yaw, p[5], k
    return cam
end

-- Diferencias entre donde caerian los nodos con la camara p y donde los pinto el juego. Un nodo pegado
-- al borde solo dice que esta fuera de la vista: si la camara lo pondria dentro, cuesta lo que le
-- falta para salir por ese borde.
local function Residuals(p, list, aspect, k, now, zoom)
    local r = {}
    for _, o in ipairs(list) do
        local u, v = Project(zoom and CameraAt(p, k, o[6] - now, zoom) or p, o[1], o[2], o[3], aspect)
        if o.clamped then
            -- Pegado al borde: el punto esta en ese borde o mas alla (el juego lo pega un poco por dentro)
            local miss = 0
            if u then
                if math.abs(o[4]) >= math.abs(o[5]) then
                    miss = math.max(0, o[4] > 0 and o[4] - u or u - o[4])
                else
                    miss = math.max(0, o[5] > 0 and o[5] - v or v - o[5])
                end
            end
            r[#r + 1], r[#r + 2] = miss, 0
        else
            if not u then u, v = o[4] + 5, o[5] + 5 end
            r[#r + 1], r[#r + 2] = u - o[4], v - o[5]
        end
    end
    return r
end

local function SumSq(r)
    local t = 0
    for _, e in ipairs(r) do t = t + e * e end
    return t
end

-- Nodos distintos con lecturas en pantalla
local function Nodes(list)
    local seen, n = {}, 0
    for _, o in ipairs(list) do
        local key = o[1] .. "," .. o[2]
        if not o.clamped and not seen[key] then seen[key], n = true, n + 1 end
    end
    return n
end

-- Lecturas en pantalla (no pegadas al borde) de una lista
local function Free(list)
    local n = 0
    for _, o in ipairs(list) do
        if not o.clamped then n = n + 1 end
    end
    return n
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
-- primero a lo bruto y luego solo el mejor). k: campo de vision fijo (nil: se calcula). pause: se
-- llama entre prueba y prueba (la busqueda reparte el trabajo entre cuadros)
-- Cuanto puede moverse en el suelo la camara p sin que las lecturas lo noten: con lecturas de un
-- solo lado o muy lejanas, mucho aunque cuadren (minimos cuadrados: covarianza de X e Y).
-- F: los restos de una camara; steps: el paso de cada incognita (5 parada, 8 andando).
local function Spread(F, p, steps, rms)
    local n = #steps
    local r = F(p)
    local J = {}
    for i = 1, n do
        local q = { unpack(p) }
        q[i] = q[i] + steps[i]
        local rq = F(q)
        local col = {}
        for m = 1, #r do col[m] = (rq[m] - r[m]) / steps[i] end
        J[i] = col
    end
    local M = {}
    for i = 1, n do
        M[i] = {}
        for j = 1, n do
            local t = 0
            for m = 1, #r do t = t + J[i][m] * J[j][m] end
            M[i][j] = t + (i == j and 1e-12 or 0)
        end
    end
    local function Var(i)
        local A = {}
        for a = 1, n do A[a] = { unpack(M[a]) } end
        local e = {}
        for a = 1, n do e[a] = a == i and 1 or 0 end
        local s = Locator.SolveN(A, e, n)
        return s and math.max(s[i], 0) or math.huge
    end
    return math.max(rms, NOISE_FLOOR) * math.sqrt(Var(1) + Var(2))
end

-- Una lectura que no cuadra con las demas (de otro nodo, un cuadro tarde) tira de todo el calculo.
-- r: los restos con la camara calculada. Devuelve la lista sin la peor si se sale mucho de las demas.
local OUTLIER = 4 -- veces el error medio
local function Outlier(r, list, rms)
    local worst, at = 0, nil
    for i = 1, #list do
        local e = r[2 * i - 1] ^ 2 + r[2 * i] ^ 2
        if e > worst then worst, at = e, i end
    end
    if not at or math.sqrt(worst) <= OUTLIER * math.max(rms, NOISE_FLOOR) then return end
    local rest = {}
    for i, o in ipairs(list) do
        if i ~= at then rest[#rest + 1] = o end
    end
    return rest
end

function Locator.SolveCamera(list, aspect, start, cx, cy, cz, k, pause)
    local F = function(p) return Residuals(p, list, aspect) end
    local N = k and 5 or 6
    local best, bestCost
    local function Try(p, rounds)
        if k then p[6] = k end
        local q, cost = Refine(p, N, STATIC_STEPS, F, rounds)
        if not bestCost or cost < bestCost then best, bestCost = q, cost end
        if pause then pause() end
    end
    if start then
        Try({ unpack(start, 1, 6) }, 15)
        -- Siguiendo desde la de antes: sin la lectura que no cuadra, otra vez (una sola)
        local rms = math.sqrt(bestCost / (2 * math.max(Free(list), 1)))
        local rest = Outlier(F(best), list, rms)
        if rest and Free(rest) >= MIN_POINTS then
            list, bestCost = rest, nil
            Try(best, 15)
        end
    else
        for i = 0, 23 do Try({ cx or 0, cy or 0, cz or 0, i * math.pi / 12, -0.3, 1.1 }, 6) end
        Try(best, 25)
    end
    return best, math.sqrt(bestCost / (2 * math.max(Free(list), 1)))
end

-- Andando: camara que se mueve en linea recta y gira a ritmo fijo durante las lecturas (k fijo).
-- Con nodos tan lejanos la pantalla apenas distingue moverse de estar en otro sitio: se le pide que
-- la velocidad sea la del juego (speed, yardas/s) hacia donde andas (facing, de GetPlayerFacing, o si
-- no la da, hacia donde mira la camara, que va detras), girada lo que digan las teclas (lead), y que
-- el giro sea pequeno. Devuelve tambien la velocidad calculada.
-- start: la camara de antes; devuelve la de ahora (con la velocidad y el giro). zoom: GetCameraZoom.
local V_WEIGHT, TURN_WEIGHT = 0.003, 0.002
function Locator.SolveMoving(list, aspect, start, k, now, speed, facing, lead, zoom)
    local function Way(p) return (facing or p[4]) + (lead or 0) end
    local F = function(p)
        local r = Residuals(p, list, aspect, k, now, zoom)
        local h = Way(p)
        r[#r + 1] = (p[6] - speed * math.cos(h)) * V_WEIGHT
        r[#r + 1] = (p[7] - speed * math.sin(h)) * V_WEIGHT
        r[#r + 1] = p[8] * TURN_WEIGHT
        return r
    end
    local h, ct = Way(start), math.cos(start[5])
    local head = { start[1] + zoom * ct * math.cos(start[4]), start[2] + zoom * ct * math.sin(start[4]),
        start[3] + zoom * math.sin(start[5]), start[4], start[5], speed * math.cos(h), speed * math.sin(h), 0 }
    local p = Refine(head, 8, MOVING_STEPS, F, 15)
    local rms = math.sqrt(SumSq(Residuals(p, list, aspect, k, now, zoom)) / (2 * math.max(Free(list), 1)))
    local rest = Outlier(Residuals(p, list, aspect, k, now, zoom), list, rms)
    if rest and Free(rest) >= MIN_MOVING then -- sin la lectura que no cuadra, otra vez (una sola)
        list = rest
        p = Refine(p, 8, MOVING_STEPS, F, 15)
        rms = math.sqrt(SumSq(Residuals(p, list, aspect, k, now, zoom)) / (2 * math.max(Free(list), 1)))
    end
    local c = CameraAt(p, k, 0, zoom)
    return { c[1], c[2], c[3], p[4], p[5], p[6], p[7], p[8] }, rms, math.sqrt(p[6] * p[6] + p[7] * p[7])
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
    return 0, 0, true -- sin centro conocido (mazmorras de Forever sin datos)
end

-- Rectangulo de la instancia (sus plantas; sin rectangulo, 300 yardas alrededor del centro)
local function Box(id)
    local x1, y1, x2, y2
    for _, r in pairs(ns.LocatorFloors) do
        if r[5] == id then
            x1, y1 = math.min(x1 or r[1], r[1]), math.min(y1 or r[2], r[2])
            x2, y2 = math.max(x2 or r[3], r[3]), math.max(y2 or r[4], r[4])
        end
    end
    if x1 then return x1, y1, x2, y2 end
    local cx, cy = Center(id)
    return cx - 300, cy - 300, cx + 300, cy + 300
end

-- Campo de vision: el vertical es 0,6 x cameraFov (medido el 08-12: con 90, 54 grados). k = 1 / tan(horizontal / 2)
function Locator.FovK(aspect)
    local fov = tonumber(GetCVar and GetCVar("cameraFov")) or 90
    return 1 / (math.tan(math.rad(fov * 0.6) / 2) * aspect)
end

local function Aspect() return UIParent:GetWidth() / UIParent:GetHeight() end

-- ==========================================
-- NODOS: maestros de vuelo y puntos de interes, y el anillo que se recorre
-- ==========================================
local function Key(kind, id) return kind * 1000000 + id end

local function Pins()
    if pins then return pins end
    pins, byKey = {}, {}
    local function Add(kind, id, x, y, z)
        local p = { x, y, z, kind = kind, id = id }
        pins[#pins + 1], byKey[Key(kind, id)] = p, p
        return p
    end
    for id, n in pairs(ns.LocatorNodes) do Add(TYPES.TaxiNode, id, n[1], n[2], n[3]) end
    if TYPES.AreaPOI then
        local learned = ns.db and ns.db.locPoiZ or {}
        for id, n in pairs(ns.LocatorPOIs or {}) do
            local h = learned[id]
            Add(TYPES.AreaPOI, id, n[1], n[2], h and h[2] >= POI_SAMPLES and h[1] / h[2] or nil).poi = true
        end
    end
    return pins
end

-- Un punto del juego es uno de los nuestros
local function Mine(kind, id)
    Pins()
    return kind ~= nil and id ~= nil and byKey[Key(kind, id)] ~= nil
end

local function Bearing(p, x, y) return math.atan2(p[2] - y, p[1] - x) end
local function Sector(b) return math.floor((b + math.pi) / (2 * math.pi) * SECTORS) % SECTORS end

local function Coprime(a, b)
    while b ~= 0 do a, b = b, a % b end
    return a == 1
end

-- El anillo: el nodo con altura mas cercano de cada rumbo (los de muy cerca de la instancia no) y los
-- que se ven (con camara: los que pinta en pantalla; sin ella: todos los de los rumbos que acaban de
-- salir). Con camara, tambien los puntos de interes que se ven sin altura aun (para aprenderla).
-- Ordenados por rumbo y recorridos a saltos de casi media vuelta: dos seguidos caen lejos en pantalla.
local function BuildRing(now)
    -- Una camara vieja no dice que se ve ahora (si has girado, todos saldrian pegados al borde)
    local pose = pose and now - pose.time < POSE_FRESH and pose or nil
    local x, y = Center(instanceID)
    if fix then x, y = fix.x, fix.y end
    local x1, y1, x2, y2 = Box(instanceID)
    local aspect = Aspect()
    local best, chosen, taken = {}, {}, {}
    local function Take(p)
        if not taken[p] then taken[p], chosen[#chosen + 1] = true, p end
    end
    local usable, inSight, unknown = {}, {}, {}
    for _, p in ipairs(Pins()) do
        local dx = math.max(x1 - p[1], 0, p[1] - x2)
        local dy = math.max(y1 - p[2], 0, p[2] - y2)
        if not p.refused and dx * dx + dy * dy >= KEEP_AWAY * KEEP_AWAY then
            p.bearing = Bearing(p, x, y)
            p.range = (p[1] - x) ^ 2 + (p[2] - y) ^ 2
            local s = Sector(p.bearing)
            local inView
            if pose then
                local u, v = Project(pose, p[1], p[2], p[3] or pose[3], aspect)
                inView = u and math.abs(u) < 1.1 and math.abs(v) < 1.1
            end
            if p[3] then
                usable[#usable + 1] = p
                if not best[s] or p.range < best[s].range then best[s] = p end
                if inView then
                    inSight[#inSight + 1] = p
                elseif not pose and seenSector[s] and now - seenSector[s] < SEEN_FOR then
                    Take(p)
                end
            elseif inView ~= nil and pose then
                -- Sin altura no se sabe si cae arriba o abajo: basta con que este de frente
                local u = Project(pose, p[1], p[2], pose[3], aspect)
                if u and math.abs(u) < 1.1 then unknown[#unknown + 1] = p end
            end
        end
    end
    -- Sin camara y con rumbos ya vistos: solo los de alrededor de esos (los demas casi siempre salen
    -- pegados al borde y no dan para el calculo)
    local seen = {}
    if not pose then
        for s, t in pairs(seenSector) do
            if now - t < SEEN_FOR then
                for d = -2, 2 do seen[(s + d) % SECTORS] = true end
            end
        end
    end
    local any = next(seen) ~= nil
    local function Nearest(list, n)
        table.sort(list, function(a, b) return a.range < b.range end)
        for i = 1, math.min(n, #list) do Take(list[i]) end
    end
    Nearest(inSight, VIEW_MAX)
    Nearest(unknown, POI_MAX)
    for s = 0, SECTORS - 1 do
        if best[s] and (not any or seen[s]) then Take(best[s]) end
    end
    table.sort(usable, function(a, b) return a.range < b.range end)
    for _, p in ipairs(usable) do
        if #chosen >= RING then break end
        Take(p)
    end
    table.sort(chosen, function(a, b) return a.bearing < b.bearing end)
    ring, ri, ringX, ringY, ringAt, ringYaw = {}, 0, x, y, now, pose and pose[4]
    local n = #chosen
    if n == 0 then return end
    local stride = math.max(1, math.floor(n * 0.45 + 0.5))
    while not Coprime(stride, n) do stride = stride + 1 end
    for i = 1, n do ring[i] = chosen[(i * stride) % n + 1] end
    stats.rings = stats.rings + 1
end

local function NextPin(now)
    ri = ri + 1
    local pose = pose and now - pose.time < POSE_FRESH and pose or nil
    local turned = pose and ringYaw and math.abs((pose[4] - ringYaw + math.pi) % (2 * math.pi) - math.pi) > RING_TURN
    if not ring[ri] or (pose and (turned or not ringYaw or now - ringAt > RING_TTL)) then
        -- Parado y situado: una vuelta del anillo cada IDLE_SWEEP s
        if idle and not rested then
            pauseUntil, rested = now + IDLE_SWEEP, true
            ri = ri - 1
            return
        end
        rested = false
        BuildRing(now)
        ri = 1
        stats.sweeps = stats.sweeps + 1
    end
    return ring[ri]
end

-- ==========================================
-- LO QUE TARDA EL JUEGO EN MOVER EL PUNTO
-- ==========================================
-- seq: lo leido en cada cuadro de un nodo sostenido PROBE_FRAMES. El juego lo pinta desde el primer
-- cuadro en que el punto ya no se mueve. Si acaba donde estaba el nodo anterior no se sabe: no cuenta.
local function Probe(seq, now)
    local final = seq[PROBE_FRAMES]
    if not final or last and math.abs(final[1] - last.u) + math.abs(final[2] - last.v) <= JUMP then return end
    local lag = PROBE_FRAMES
    for a = PROBE_FRAMES - 1, 1, -1 do
        local r = seq[a]
        if not (r and math.abs(r[1] - final[1]) + math.abs(r[2] - final[2]) <= JUMP) then break end
        lag = a
    end
    if lag >= PROBE_FRAMES - 1 then return end -- no se ha quedado quieto: el jugador gira la camara
    table.insert(probes, 1, lag)
    probes[PROBE_KEEP + 1] = nil
    local was = hold
    hold = 1
    for _, l in ipairs(probes) do hold = math.max(hold, l) end
    if hold > was and #probes > 1 then readings = {} end -- las de antes pueden ser del nodo anterior
    nextProbe = now + PROBE_EVERY
    stats.probes = stats.probes + 1
end

-- ==========================================
-- LA POSICION
-- ==========================================
local keys = {}
if hooksecurefunc then
    for name, key in pairs({ MoveForward = "ahead", MoveBackward = "back", StrafeLeft = "left", StrafeRight = "right" }) do
        if _G[name .. "Start"] and _G[name .. "Stop"] then
            hooksecurefunc(name .. "Start", function() keys[key] = true end)
            hooksecurefunc(name .. "Stop", function() keys[key] = false end)
        end
    end
end

local function Zoom() return tonumber(ns.PlainText(GetCameraZoom and GetCameraZoom())) or 0 end

-- yardas/s, o nil si el juego no deja saberlo
local function Speed()
    local speed = ns.PlainText(GetUnitSpeed and GetUnitSpeed("player"))
    if type(speed) == "number" then return speed end
    local moving = ns.PlainText(IsPlayerMoving and IsPlayerMoving())
    if moving ~= nil then return moving and 7 or 0 end -- shortcut: velocidad de correr si el juego solo dice si te mueves
end

-- true andando, false parado, nil si el juego no da la velocidad
local function Moving(speed)
    if speed then return speed > 0 end
end

-- Hacia donde mira el personaje (GetPlayerFacing; dentro suele ser nil)
local function Facing()
    local facing = ns.PlainText(GetPlayerFacing and GetPlayerFacing())
    if type(facing) == "number" then return facing end
end

-- Lo que las teclas de lado o de atras giran la marcha respecto a hacia donde miras
local function Lead()
    local ahead = (keys.ahead and 1 or 0) - (keys.back and 1 or 0)
    local side = (keys.left and 1 or 0) - (keys.right and 1 or 0)
    if ahead == 0 and side == 0 then return 0 end
    return math.atan2(side, ahead)
end

-- Hacia donde andas: hacia donde mira el personaje o, si el juego no lo da, la camara (va detras al andar)
local function Heading()
    local facing = Facing() or (pose and pose[4])
    if facing then return facing + Lead() end
end

-- La posicion de ahora: la ultima calculada, adelantada lo que has andado desde entonces
local function Predict(now)
    local x, y, z = fix.x, fix.y, fix.z
    local dt = math.min(now - fix.time, PREDICT_MAX)
    local speed = Speed() or 0
    local h = speed > 0 and dt > 0 and Heading()
    if not h then return x, y, z end
    -- Sin el rumbo del juego vale el de la camara, que sigue girando como giraba al calcularla
    local w = not Facing() and pose and pose.turn or 0
    if math.abs(w) < 1e-3 then return x + math.cos(h) * speed * dt, y + math.sin(h) * speed * dt, z end
    return x + speed / w * (math.sin(h + w * dt) - math.sin(h)), y - speed / w * (math.cos(h + w * dt) - math.cos(h)), z
end

-- Altura de los puntos de interes vistos con la camara buena: la que los pone donde salieron
local function LearnHeights(p, aspect, now)
    local c, s, ct, st = math.cos(p[4]), math.sin(p[4]), math.cos(p[5]), math.sin(p[5])
    ns.db.locPoiZ = ns.db.locPoiZ or {}
    for i = #poiSeen, 1, -1 do
        local o = poiSeen[i]
        local pin = o.pin
        if now - o.time <= 1 and not pin[3] then
            local h = (pin[1] - p[1]) * c + (pin[2] - p[2]) * s
            local a = o.v / (p[6] * aspect)
            if h > 1 and math.abs(ct - a * st) > 1e-6 then
                local z = p[3] + h * (a * ct + st) / (ct - a * st)
                local u = Project(p, pin[1], pin[2], z, aspect)
                if u and math.abs(u - o.u) < 0.01 then
                    local m = ns.db.locPoiZ[pin.id]
                    if not m or math.abs(m[1] / m[2] - z) > POI_SPREAD then m = { 0, 0 } end
                    m[1], m[2] = m[1] + z, m[2] + 1
                    ns.db.locPoiZ[pin.id] = m
                    if m[2] >= POI_SAMPLES then
                        pin[3] = m[1] / m[2]
                        stats.learned = stats.learned + 1
                    end
                end
            end
        end
        table.remove(poiSeen, i)
    end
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

-- Una camara calculada: si vale, la posicion nueva
-- El personaje: delante de la camara p, a la distancia del zoom
local function Feet(p)
    local zoom, ct = Zoom(), math.cos(p[5])
    return p[1] + zoom * ct * math.cos(p[4]), p[2] + zoom * ct * math.sin(p[4]), p[3] + zoom * math.sin(p[5]) - HEAD
end

local function Accept(p, rms, list, now, moving, steady)
    stats.solves = stats.solves + 1
    stats.lastRms = rms
    local cx, cy, unknown = Center(instanceID)
    if rms > RMS_MAX or (not unknown and (math.abs(p[1] - cx) > FAR or math.abs(p[2] - cy) > FAR)) then
        stats.rejected = stats.rejected + 1
        return
    end
    -- Un salto mas largo de lo que has podido andar desde la posicion de antes: se espera a otra que
    -- lo confirme (con la velocidad del juego si la da). Se mira el personaje: la camara, detras,
    -- recorre mucho al girarla
    local x, y, z = Feet(p)
    if fix and now - fix.time < 2 then
        local d = math.sqrt((x - fix.x) ^ 2 + (y - fix.y) ^ 2)
        if d > (Speed() or MAX_SPEED) * (now - fix.time) + CONFIRM * 2 then
            stats.jumps = (stats.jumps or 0) + 1
            if not (jumped and math.abs(x - jumped[1]) + math.abs(y - jumped[2]) < 10) then
                jumped = { x, y }
                return
            end
        end
    end
    jumped = nil
    local aspect = Aspect()
    local k = Locator.FovK(aspect)
    local spread = Spread(function(q) return Residuals(q, list, aspect) end, { p[1], p[2], p[3], p[4], p[5], k },
        { STEP[1], STEP[2], STEP[3], STEP[4], STEP[5] }, rms)
    stats.spread = spread
    -- Sin datos de la mazmorra (para calibrarla) vale una posicion menos fina
    if spread > (unknown and SPREAD_MAX * 3 or SPREAD_MAX) then
        stats.loose = stats.loose + 1
        return
    end
    -- Sin camara de antes, una busqueda puede caer en otro sitio que tambien cuadra: se espera a otra
    -- que caiga en el mismo, contando lo que hayas andado entre las dos hacia donde ibas (y un tercio
    -- de margen por si giraste)
    if not pose then
        local c = candidate
        candidate = { x, y, time = now, yaw = p[4] }
        local go = c and (Speed() or MAX_SPEED) * (now - c.time)
        local h = c and (Facing() or c.yaw) + Lead()
        if not (c and math.sqrt((x - c[1] - go * math.cos(h)) ^ 2 + (y - c[2] - go * math.sin(h)) ^ 2)
                <= CONFIRM + go / 3) then
            stats.unconfirmed = (stats.unconfirmed or 0) + 1
            return
        end
    end
    candidate = nil
    pose = { p[1], p[2], p[3], p[4], p[5], k, rms = rms, count = Free(list), time = now, turn = p[8] }

    -- Andando cada calculo lleva pocas lecturas y tiembla: se acerca a donde debias estar
    if moving and fix and now - fix.time < 1 then
        local px, py, pz = Predict(now)
        x, y, z = px + SMOOTH * (x - px), py + SMOOTH * (y - py), pz + SMOOTH * (z - pz)
    end
    fix = { x = x, y = y, z = z, time = now, rms = rms, count = pose.count, still = moving == false }
    stats.fixes = stats.fixes + 1
    if fix.still and pose.count >= MIN_POINTS + 2 and spread <= POI_SURE then LearnHeights(pose, aspect, now) end

    Locator.Follow(fix.x, fix.y, fix.z, now)
    if ringX and (x - ringX) ^ 2 + (y - ringY) ^ 2 > REBUILD * REBUILD then ri = #ring end -- al acabar este, anillo nuevo
    -- Parado y con muchas lecturas que cuadran: se mide menos (cada cambio de nodo repinta el rastreador)
    idle = fix.still and steady and pose.count >= IDLE_POINTS
end

-- Sin camara: busqueda desde cero repartida entre cuadros (BUDGET ms en cada uno)
local function Search(now)
    if not search then
        local speed = Speed()
        -- Andando: las mismas lecturas tarde lo que tarde el juego en cada nodo
        local list = Last((speed and speed > 0) and Since(now - WINDOW_MOVING * hold)
            or (speed == 0 and stillSince and Since(stillSince)) or readings, 40)
        if Free(list) < MIN_POINTS then return end
        local aspect = Aspect()
        local cx, cy = Center(instanceID)
        local k = Locator.FovK(aspect)
        stats.searches = stats.searches + 1
        search = {
            list = list, moving = Moving(speed),
            co = coroutine.create(function()
                local p, rms = Locator.SolveCamera(list, aspect, nil, cx, cy, 0, k, function()
                    if debugprofilestop() - search.began > BUDGET then coroutine.yield() end
                end)
                -- Andando, la camara quieta de la busqueda se afina con la que se mueve (en otro cuadro)
                local speed = Speed()
                if p and search.moving and speed then
                    local now = coroutine.yield()
                    local moved = Since(now - WINDOW_MOVING_MODEL)
                    if Free(moved) >= MIN_MOVING then
                        local q, qrms, v = Locator.SolveMoving(moved, Aspect(), p, p[6], now, speed, Facing(), Lead(), Zoom())
                        if qrms < rms and v <= speed * 1.5 + 3 then return q, qrms, moved end
                    end
                end
                return p, rms, list
            end),
        }
    end
    search.began = debugprofilestop()
    local ok, p, rms, list = coroutine.resume(search.co, now)
    if not ok then
        search = nil
        error(p)
    end
    if coroutine.status(search.co) == "dead" then
        local moving = search.moving
        search = nil
        if p then Accept(p, rms, list, now, moving) end
    end
end

local function Solve(now)
    for i = #readings, 1, -1 do
        if now - readings[i][6] > KEEP then table.remove(readings, i) end
    end
    local speed = Speed()
    local moving = Moving(speed)
    -- Andando la camara de antes sirve de partida aunque tenga unos segundos (el calculo la alcanza)
    if not (pose and now - pose.time < (moving and 5 or 2)) then return Search(now) end
    search = nil
    local aspect = Aspect()
    local cx, cy = Center(instanceID)
    local k = Locator.FovK(aspect)
    local p, rms, list, steady
    if moving then
        -- Andando: la camara se mueve y gira durante las lecturas; se calcula con eso
        -- (desde que echaste a andar: mezclar lecturas de parado y andando no casa con una recta)
        list = Since(math.max(movingSince or 0, now - WINDOW_MOVING_MODEL))
        if Free(list) >= MIN_MOVING and Nodes(list) >= MOVING_NODES then
            local v
            p, rms, v = Locator.SolveMoving(list, aspect, pose, k, now, speed, Facing(), Lead(), Zoom())
            if v > speed * 1.5 + 3 then p = nil end -- mas rapido de lo que vas: no vale
        else
            -- Aun pocas para eso (acabas de echar a andar): camara quieta con las ultimas, que al menos
            -- dice hacia donde miras ahora
            list = Since(now - WINDOW_MOVING * hold)
            if Free(list) >= MIN_POINTS then p, rms = Locator.SolveCamera(list, aspect, pose, cx, cy, 0, k) end
        end
    else
        -- Parado: todas desde que te paraste; si no cuadra (giraste la camara, o el juego dice parado y
        -- no lo estas), solo las ultimas, y las de antes ya no cuentan
        list = Last(Since(math.max(stillSince or now, now - STILL_WINDOW)), 60)
        if Free(list) >= MIN_POINTS then p, rms = Locator.SolveCamera(list, aspect, pose, cx, cy, 0, k) end
        steady = p and rms <= RMS_MAX
        if not steady then
            list = Since(now - WINDOW)
            p = nil
            if Free(list) >= MIN_POINTS then p, rms = Locator.SolveCamera(list, aspect, pose, cx, cy, 0, k) end
            if p and rms <= RMS_MAX and moving == false then stillSince = now - WINDOW end
        end
    end
    if p then Accept(p, rms, list, now, moving, steady) end
end

-- Otro seguimiento (una mision, un waypoint) se ha puesto por encima del nuestro
local function Outranked(pin)
    local top = C_SuperTrack.GetHighestPrioritySuperTrackingType and C_SuperTrack.GetHighestPrioritySuperTrackingType()
    if top ~= nil and TRACK and top ~= TRACK.MapPin then
        stats.outranked = top
        return true
    end
    local kind, id = C_SuperTrack.GetSuperTrackedMapPin()
    if kind == pin.kind and id == pin.id then return false end
    -- El juego no lo deja seguir: a las REFUSE_AFTER, fuera
    pin.refusals = (pin.refusals or 0) + 1
    if pin.refusals >= REFUSE_AFTER and not pin.refused then
        pin.refused = true
        stats.refused = stats.refused + 1
    end
    return true
end

-- Hay un boton del raton pulsado sobre la interfaz (no el mundo ni el plano): no se cambia de nodo,
-- para no pisar lo que el jugador este eligiendo para seguir
local function Ours(frame)
    for _ = 1, 12 do
        if not frame then return false end
        local ok, name = pcall(frame.GetName, frame)
        if ok and type(name) == "string" and name:find("^DungeonQuestAtlas") then return true end
        local okP, parent = pcall(frame.GetParent, frame)
        frame = okP and parent or nil
    end
    return false
end

local press = CreateFrame("Frame")
press:SetScript("OnEvent", function(_, _, button)
    local focus = GetMouseFoci and GetMouseFoci()[1] or (GetMouseFocus and GetMouseFocus())
    pressed = focus and focus ~= WorldFrame and not Ours(focus) and button or nil
end)

local function Pressed()
    if pressed and not IsMouseButtonDown(pressed) then pressed = nil end
    return pressed ~= nil
end

local function Rival(now) return now < other.untilT end

local function Switch(pin)
    own = true
    C_SuperTrack.SetSuperTrackedMapPin(pin.kind, pin.id)
    own = false
    current = { pin = pin, age = 0, probe = (#probes == 0 or GetTime() >= nextProbe) and {} or nil }
    stats.switches = stats.switches + 1
end

-- Detalles de una mision a la vista en el mapa. Cambiar el punto seguido los cierra
-- (QuestMapFrame_UpdateSuperTrackedQuest), asi que mientras tanto ni se mide ni se restaura.
local function QuestOpen()
    local d = QuestMapFrame and QuestMapFrame.DetailsFrame
    return d and d:IsVisible()
end

local function Step(now)
    if QuestOpen() then
        current, last = nil, nil
        return
    end
    local speed = Speed()
    if speed == 0 then stillSince, movingSince = stillSince or now, nil
    elseif speed then stillSince, pauseUntil, idle, movingSince = nil, 0, false, movingSince or now end
    if Rival(now) then
        current, last = nil, nil
        return
    end
    if current then
        current.age = current.age + 1
        local u, v, clamped = ScreenPoint()
        if current.probe then
            current.probe[current.age] = u and { u, v }
            if current.age < PROBE_FRAMES then return end
            Probe(current.probe, now)
        elseif current.age < hold then
            return
        end
        local pin = current.pin
        if u then
            stats.valid = stats.valid + 1
            if not Outranked(pin) then
                if pin[3] then
                    readings[#readings + 1] = { pin[1], pin[2], pin[3], u, v, now, clamped = clamped }
                    stats.readings = stats.readings + 1
                    if clamped then stats.clamped = stats.clamped + 1 end
                elseif not clamped then
                    poiSeen[#poiSeen + 1] = { pin = pin, u = u, v = v, time = now }
                end
                if not clamped and ringX then seenSector[Sector(Bearing(pin, ringX, ringY))] = now end
            end
            last = { u = u, v = v, clamped = clamped, pin = pin }
        else
            stats.invalid = stats.invalid + 1
        end
        current = nil
    end
    if now >= nextSolve then
        nextSolve = now + SOLVE_EVERY
        Solve(now)
    elseif search then
        Search(now)
    end
    if now < pauseUntil or Pressed() then return end
    local pin = NextPin(now)
    if pin then Switch(pin) end
end

local reported
driver:SetScript("OnUpdate", function()
    local now = GetTime()
    local ok, err = pcall(Step, now)
    if not ok then
        stats.lastError = err
        pauseUntil = now + 1
        current, search = nil, nil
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

-- Lo que el jugador seguia antes (mision, waypoint, contenido, vineta, otro punto del mapa) y que
-- tipo iba por encima
local function Remember()
    local st = C_SuperTrack
    local s = { top = st.GetHighestPrioritySuperTrackingType and ns.PlainText(st.GetHighestPrioritySuperTrackingType()) }
    s.quest = st.GetSuperTrackedQuestID and st.GetSuperTrackedQuestID()
    s.waypoint = st.IsSuperTrackingUserWaypoint and st.IsSuperTrackingUserWaypoint()
    if st.GetSuperTrackedContent then
        local kind, id = st.GetSuperTrackedContent()
        if kind ~= nil and id ~= nil then s.content = { kind, id } end
    end
    s.vignette = st.GetSuperTrackedVignette and st.GetSuperTrackedVignette()
    local kind, id = st.GetSuperTrackedMapPin()
    if id ~= nil and not Mine(kind, id) then s.pin = { kind, id } end
    return s
end

-- Se devuelve todo; el que iba por encima, el ultimo (asi vuelve a quedar arriba)
local function Restore(s)
    local st = C_SuperTrack
    own = true
    st.ClearSuperTrackedMapPin()
    if s then
        local T = TRACK or {}
        local list = {
            { T.MapPin, s.pin and function() st.SetSuperTrackedMapPin(s.pin[1], s.pin[2]) end },
            { T.UserWaypoint, s.waypoint and st.SetSuperTrackedUserWaypoint and function() st.SetSuperTrackedUserWaypoint(true) end },
            { T.Content, s.content and st.SetSuperTrackedContent and function() st.SetSuperTrackedContent(s.content[1], s.content[2]) end },
            { T.Vignette, s.vignette and st.SetSuperTrackedVignette and function() st.SetSuperTrackedVignette(s.vignette) end },
            { T.Quest, s.quest and s.quest ~= 0 and st.SetSuperTrackedQuestID and function() st.SetSuperTrackedQuestID(s.quest) end },
        }
        local top
        for _, e in ipairs(list) do
            if e[2] then
                if s.top ~= nil and e[1] == s.top then top = e[2] else e[2]() end
            end
        end
        if top then top() end
    end
    own = false
end

-- Con los detalles de una mision abiertos el juego la esta siguiendo: se devuelve al cerrarlos
local restorer = CreateFrame("Frame")
restorer:Hide()
restorer:SetScript("OnUpdate", function(self)
    if QuestOpen() then return end
    self:Hide()
    Restore(saved)
    saved = nil
end)

-- Otro addon cambia el punto seguido: si lo hace muchas veces seguidas es que mide como este (se le
-- deja y se avisa); si no, es lo que el jugador quiere seguir y es lo que se devuelve al parar
local function Heard(kind, id)
    if own or not running then return end
    local from
    local stack = debugstack and debugstack(2, 12, 0) or ""
    for name in stack:gmatch("AddOns[/\\]([^/\\]+)[/\\]") do
        if name ~= ADDON and not name:find("^Blizzard_") then
            from = name
            break
        end
    end
    local now = GetTime()
    if from then
        other.burst = now - other.at <= OTHER_GAP and other.burst + 1 or 1
        other.at = now
        if other.burst >= OTHER_CALLS then
            local title = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(from, "Title")
            other.name = type(title) == "string" and title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or from
            other.untilT = now + OTHER_HOLD
            stats.rival = other.name
            return
        end
    end
    if saved and not Mine(kind, id) then saved.pin = kind ~= nil and id ~= nil and { kind, id } or nil end
end
if hooksecurefunc and C_SuperTrack then
    for _, name in ipairs({ "SetSuperTrackedMapPin", "ClearSuperTrackedMapPin", "ClearAllSuperTracked" }) do
        if C_SuperTrack[name] then hooksecurefunc(C_SuperTrack, name, Heard) end
    end
end

local function Supported()
    local N, S = C_Navigation, C_SuperTrack
    return N and N.GetFrame and N.HasValidScreenPosition and N.WasClampedToScreen and S and S.SetSuperTrackedMapPin
        and S.GetSuperTrackedMapPin and S.ClearSuperTrackedMapPin and TYPES and TYPES.TaxiNode ~= nil
end

local function Stop()
    if not running then return end
    running = false
    driver:Hide()
    press:UnregisterAllEvents()
    pressed = nil
    if QuestOpen() then
        own = true
        C_SuperTrack.ClearSuperTrackedMapPin()
        own = false
        restorer:Show()
    else
        Restore(saved)
        saved = nil
    end
    ShowArrow(true)
    fix, pose, current, search = nil, nil, nil, nil
end

local function Start(id)
    if not Supported() then return false end
    Stop()
    if floorFor ~= id then
        local lastFloor = ns.char and ns.char.locFloor -- tras un /reload dentro sigue en la misma
        floorFor, floorNow, near = id, lastFloor and lastFloor[1] == id and lastFloor[2] or nil, {}
    end
    running, instanceID = true, id
    ring, ri, ringX, ringY, current, last, readings, poiSeen = {}, 0, nil, nil, nil, nil, {}, {}
    pose, fix, search, jumped, candidate, stillSince, movingSince, seenSector = nil, nil, nil, nil, nil, nil, nil, {}
    hold, probes, nextProbe = PROBE_FRAMES, {}, 0
    nextSolve, pauseUntil, idle, rested = 0, 0, false, false
    other.untilT = 0
    stats = { start = GetTime(), switches = 0, readings = 0, clamped = 0, sweeps = 0, rings = 0, solves = 0,
        rejected = 0, loose = 0, fixes = 0, searches = 0, valid = 0, invalid = 0, refused = 0, learned = 0, probes = 0 }
    -- Una devolucion pendiente: lo guardado es lo de antes (lo que hay ahora puede ser nuestro)
    if restorer:IsShown() then
        restorer:Hide()
    else
        saved = Remember()
    end
    press:RegisterEvent("GLOBAL_MOUSE_DOWN")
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

-- x, y, z de la instancia y su antiguedad en s, o nil. Andando, adelantada con la velocidad
function Locator.Get()
    if not (running and fix) then return end
    local now = GetTime()
    local age = now - fix.time
    if age > FIX_TTL then return end
    local x, y, z = Predict(now) -- parado, donde estaba
    return x, y, z, age
end

function Locator.IsRunning() return running end

-- Nombre del addon que esta usando la flecha de navegacion para lo mismo (el localizador espera), o nil
function Locator.Rival()
    if running and Rival(GetTime()) then return other.name end
end

-- Sin posicion y casi todos los nodos pegados al borde: la camara mira a donde no hay nodos
function Locator.Behind()
    if not running or fix or not stats or stats.valid < 2 * RING then return false end
    local free, all = 0, 0
    local now = GetTime()
    for _, o in ipairs(readings) do
        if now - o[6] <= 3 then
            all = all + 1
            if not o.clamped then free = free + 1 end
        end
    end
    return all >= RING and free <= BEHIND_SHARE * all
end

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
-- Ruinas de Lordaeron: 3 puntos medidos en el juego (16-12), sin comprobar con mas
ns.LocatorFit.LORDAERON = ns.LocatorFit.LORDAERON or { 0.760059, 1.22673e-05, -0.00104998, 1.85546, -0.000955847, 0.000561116 }
ns.LocatorFit.HYJAL = ns.LocatorFit.HYJAL or { 2.838086, 0, -0.000502072, -3.294092, -0.000752741, 0 }
ns.LocatorFit.HYJAL2 = ns.LocatorFit.HYJAL2 or { 2.802073, 0, -0.000541269, -3.779399, -0.000849107, 0 }
ns.LocatorHeights = ns.LocatorHeights or { HYJAL = { 900, 1500 }, HYJAL2 = { -1000, 750 } } -- planta -> { Z minima, Z maxima }
ns.LocatorCenters = ns.LocatorCenters or { [2981] = { -5030, 4550 }, [2999] = { 1574, 266 } } -- instancias sin rectangulo y lejos de 0, 0
ns.LocatorLinks[48] = ns.LocatorLinks[48] or { { { 222, -544.08, -47.84, -39.29 }, { 221, -553.63, 11.00, -45.61 } } }
ns.LocatorLinks[2959] = ns.LocatorLinks[2959] or { { { "DALARAN1", 179.37, 282.53, 77.72 }, { "DALARAN2", 177.80, 272.13, 98.79 } } }

-- Sistema lineal n x n (minimos cuadrados de la calibracion)
function Locator.SolveN(M, r, n)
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
            local su, sv = Locator.SolveN(Copy(), ru, 3), Locator.SolveN(Copy(), rv, 3)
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
-- otro; 3) la unica planta que contiene tu posicion; 4) la de la subzona del juego. Llama a SetFloor con la que elige, y es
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

-- Subzona del juego (GetSubZoneText): la planta en la que estabas la ultima vez que se supo seguro
-- con esa subzona (DungeonQuestAtlasDB.locSub) o, si no, la unica planta del juego que se llama asi
local function Subzone()
    local sub = ns.PlainText(GetSubZoneText and GetSubZoneText())
    if type(sub) == "string" and sub ~= "" and instanceID then return sub end
end

function Locator.SubzoneFloor(floors)
    local sub = Subzone()
    if not sub then return end
    local learned = ns.db.locSub and ns.db.locSub[instanceID] and ns.db.locSub[instanceID][sub]
    local named
    for i, floor in ipairs(floors) do
        if floor.id == learned then return i end
        local info = type(floor.id) == "number" and C_Map.GetMapInfo and C_Map.GetMapInfo(floor.id)
        if info and ns.PlainText(info.name) == sub then
            if named then named = false elseif named == nil then named = i end
        end
    end
    return named or nil
end

function Locator.LearnSubzone(floorID)
    local sub = Subzone()
    if not (sub and floorID) then return end
    ns.db.locSub = ns.db.locSub or {}
    ns.db.locSub[instanceID] = ns.db.locSub[instanceID] or {}
    ns.db.locSub[instanceID][sub] = floorID
end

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
            C_SuperTrack.SetSuperTrackedMapPin(TYPES.TaxiNode, st.node)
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
    Show("locator:", ("%s, %.0f s: %d switches, %d sweeps, %d readings, %d searches, %d solves (%d rejected), %d fixes, %d floor links")
        :format(running and "running" or "stopped", secs, stats.switches, stats.sweeps, stats.readings, stats.searches,
            stats.solves, stats.rejected, stats.fixes, stats.links or 0))
    Show("wait per node:", ("%d frames (last measures %s, %d in all)"):format(hold, table.concat(probes, " "),
        stats.probes))
    local poi, learned = 0, 0
    for _, p in ipairs(Pins()) do
        if p.poi then
            poi = poi + 1
            if p[3] then learned = learned + 1 end
        end
    end
    Show("nodes:", ("%d in the ring, %d points of interest with height of %d, %d refused, %d clamped readings, %d invalid")
        :format(#ring, learned, poi, stats.refused, stats.clamped, stats.invalid))
    if stats.rival then Show("other addon using the arrow:", stats.rival) end
    if Locator.Behind() then Show("camera:", "facing away from every node, turn it around") end
    if stats.lastRms then Show("last screen error:", ("%.4f (limit %.4f)"):format(stats.lastRms, RMS_MAX)) end
    if stats.spread then
        Show("last spread:", ("%.1f yd (limit %.1f), %d too loose"):format(stats.spread, select(3, Center(instanceID)) and SPREAD_MAX * 3 or SPREAD_MAX, stats.loose))
    end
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
