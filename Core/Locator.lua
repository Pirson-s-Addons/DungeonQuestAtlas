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
-- Como se mide (16-12-2026; aligerado el 24-12, que daba tirones):
-- * Cada nodo se lee en cuanto el juego lo pinta: al empezar y cada 10 s se sostiene un nodo 8 cuadros
--   y se mira en que cuadro deja de moverse el punto; esa es la espera por nodo (la mayor de las 3
--   ultimas medidas).
-- * Los nodos se eligen en anillo (los de muy cerca de la instancia no): sin camara aun, el mas cercano de
--   cada uno de 16 rumbos y, en cuanto sale uno en pantalla, los de ese lado; con camara, los que tiene a la
--   vista. Alternando, para que dos seguidos caigan lejos. Si 5 que deberian verse no salen, has girado la
--   camara: se vuelve a mirar a todos lados.
-- * Parado y situado solo se vigila: pocos nodos y un calculo por segundo, hasta que uno no sale donde debe.
-- * Cada cambio de nodo hacia repintarse la lista de objetivos y el mapa del juego: no se enteran (ver Mute).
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
local STILL_MAX = 60      -- parado: lecturas que entran como mucho
local MIN_POINTS = 6      -- lecturas en pantalla para calcular (5 incognitas)
local RMS_MAX = 0.004     -- error medio en pantalla (de -1 a 1) para aceptar una posicion
local SPREAD_MAX = 2.5    -- yardas: posicion que con ese error en pantalla podria caer mas lejos no se ensena
local NOISE_FLOOR = 0.0005 -- error en pantalla que se supone como poco (medio pixel)
local SOLVE_EVERY = 0.2   -- s entre calculos
local BLIND = 5           -- nodos seguidos que deberian verse y no salen: has girado la camara
local PACE = 0.035        -- s entre nodos: con mas cuadros por segundo no hace falta medir mas
local IDLE_PACE, IDLE_SOLVE = 0.12, 1 -- s entre nodos y entre calculos parado y ya situado: solo se vigila
local IDLE_POINTS = 12    -- nodos que cuadran parado para medir menos
local FIX_TTL = 3         -- s que se sigue ensenando una posicion sin renovarla
local HEAD = 1.5          -- yardas: la camara mira a la cabeza, no a los pies
local SMOOTH = 0.5        -- andando: cuanto se acerca la posicion prevista a cada calculo nuevo (0-1)
local HEAR = 0.2          -- s que se espera para que la interfaz del juego se entere de lo que elige el jugador
local SLOW = 0.05         -- s: cuadro que se nota como un tiron (solo para el diagnostico)
local PREDICT_MAX = 3     -- s que se adelanta la posicion con la velocidad sin un calculo nuevo
local FAR = 1500          -- yardas desde el centro de la instancia: mas lejos es un calculo que no vale
local KEEP_AWAY = 900     -- yardas: nodos mas cerca de la instancia que esto no se usan (pueden darse por alcanzados)
local SECTORS, RING = 16, 20 -- rumbos del anillo y nodos que lleva como poco
local VIEW_MAX, VIEW_MIN, POI_MAX = 24, 12, 4 -- con camara: nodos a la vista que lleva (los mas cercanos), los que lleva como poco y puntos sin altura
local RING_TURN = 0.25    -- giro de camara (rad) para rehacer el anillo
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
local around, aroundX, aroundY = {}, nil, nil -- puntos que valen, por cercania, y desde donde se miro
local ring, ri, ringYaw = {}, 0, nil
local current             -- nodo pedido { pin, age, probe }
local last                -- ultima lectura { u, v, clamped, pin }
local hold, probes, nextProbe = PROBE_FRAMES, {}, 0 -- cuadros por nodo, ultimas medidas, cuando medir otra vez
local seenSector = {}     -- rumbo -> ultima vez que un nodo suyo salio en pantalla
local stillSince, movingSince
local readings = {}       -- { x, y, z, u, v, time, clamped = bool }
local poiSeen = {}        -- lecturas de puntos de interes sin altura { pin, u, v, time }
local pose                -- ultima camara calculada { X, Y, Z, yaw, pitch, k, rms, count, time }
local fix                 -- ultima posicion del personaje { x, y, z, time, rms, count, still }
local jumped              -- personaje que salto lejos del de antes (se acepta si el siguiente coincide)
local candidate           -- primera posicion de una busqueda, a falta de otra que la confirme
local nextSolve, nextSwitch, pauseUntil, idle = 0, 0, 0, false
local blind = 0           -- nodos seguidos que deberian verse y no han salido en pantalla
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
local cos, sin, atan, atan2, abs, sqrt, max = math.cos, math.sin, math.atan, math.atan2, math.abs, math.sqrt, math.max
local ofYaw, ofPitch, pc, ps, pct, pst -- senos de la ultima camara (se proyectan muchos nodos con la misma)
local function Project(p, x, y, z, aspect)
    if p[4] ~= ofYaw or p[5] ~= ofPitch then
        ofYaw, ofPitch = p[4], p[5]
        pc, ps, pct, pst = cos(ofYaw), sin(ofYaw), cos(ofPitch), sin(ofPitch)
    end
    local dx, dy, dz = x - p[1], y - p[2], z - p[3]
    local h = dx * pc + dy * ps
    local zc = h * pct + dz * pst
    if zc <= 1 then return end
    return (dx * ps - dy * pc) / zc * p[6], (dz * pct - h * pst) / zc * p[6] * aspect
end
Locator.Project = Project

-- ==========================================
-- EL CALCULO
-- ==========================================
-- Minimos cuadrados (Levenberg-Marquardt) sobre las lecturas from..to de una lista. Incognitas: X, Y, Z,
-- giro e inclinacion de la camara quieta; andando, X, Y, Z es la cabeza del personaje, que se mueve a
-- (vx, vy), y la camara va detras a la distancia zoom girando a ritmo fijo (vx, vy y giro/s: 8 en total).
-- Se hace entero en un cuadro, varias veces por segundo: con derivadas numericas y cientos de tablas
-- nuevas por calculo daba tirones (24-12-2026). Aqui las derivadas son exactas y las tablas, siempre
-- las mismas.
local Spread
do -- en su bloque: Lua no admite mas de 200 variables locales por fichero
local OUTLIER = 4                         -- veces el error medio: lectura que no cuadra con las demas
local V_WEIGHT, TURN_WEIGHT = 0.003, 0.002 -- lo que se le pide a la marcha (ver SolveMoving)
local GAIN = 1e-4                         -- mejora (en parte del error) con la que ya no se sigue
local job = {}                            -- list, from, to, skip, aspect, k, zoom, n; andando: now, speed, facing, lead
local at, trial = {}, {}                  -- incognitas: las de ahora y las que se prueban
local eq, eqNew = {}, {}                  -- lo que deja Evaluate de cada una
local low, inv, step = {}, {}, {}         -- de Linear
local found = {}                          -- camara calculada: X, Y, Z, giro, inclinacion y turn (giro/s)

-- Lo que se aleja la camara p de lo que pinto el juego: la suma de cuadrados. Deja en e las ecuaciones
-- normales (matriz de 8 x 8 por filas, solo de la diagonal hacia arriba, y desde el 65 el gradiente), lo que
-- suman las lecturas solas (data), cuantas hay en pantalla (free) y la que peor cuadra (worst, worstSq).
-- Un nodo pegado al borde solo dice que esta fuera de la vista: si la camara lo pondria dentro, cuesta
-- lo que le falta para salir por ese borde.
local function Evaluate(p, e)
    local list, skip, zoom, k, ka, now = job.list, job.skip, job.zoom, job.k, job.k * job.aspect, job.now
    local moving = job.n == 8
    local X, Y, Z, yaw, vx, vy, w = p[1], p[2], p[3], p[4], p[6], p[7], p[8]
    local c, s, ct, st = cos(yaw), sin(yaw), cos(p[5]), sin(p[5])
    local data, free, worst, worstSq = 0, 0, nil, 0
    local a11, a12, a13, a14, a15, a22, a23, a24, a25, a33, a34, a35, a44, a45, a55 = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    local g1, g2, g3, g4, g5, g6, g7, g8 = 0, 0, 0, 0, 0, 0, 0, 0
    -- Andando: las mismas sumas por el tiempo de cada lectura y por su cuadrado
    local t11, t12, t13, t14, t15, t22, t23, t24, t25, t34, t44, t45 = 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
    local q11, q12, q14, q22, q24, q44 = 0, 0, 0, 0, 0, 0
    for i = job.from, job.to do
        if i ~= skip then
            local o = list[i]
            local clamped, ou, ov, dt = o.clamped, o[4], o[5], 0
            local dx, dy, dz = o[1] - X, o[2] - Y, o[3] - Z
            if moving then
                dt = o[6] - now
                dx, dy = dx - vx * dt, dy - vy * dt
                local a = yaw + w * dt
                c, s = cos(a), sin(a)
            end
            if not clamped then free = free + 1 end
            local h, xc = dx * c + dy * s, dx * s - dy * c
            local along = h * ct + dz * st
            local zc = along + zoom
            if zc > 1 then
                local yc, ku, kv = dz * ct - h * st, k / zc, ka / zc
                local uz, vz = ku * xc, kv * yc
                local eu, ev = uz - ou, vz - ov
                uz, vz = uz / zc, vz / zc
                if clamped then
                    -- El punto esta en ese borde o mas alla (el juego lo pega un poco por dentro)
                    if abs(ou) >= abs(ov) then
                        ev, kv, vz = 0, 0, 0
                        if eu * ou >= 0 then eu = nil end
                    else
                        eu, ku, uz = 0, 0, 0
                        if ev * ov >= 0 then eu = nil end
                    end
                end
                if eu then
                    local sq = eu * eu + ev * ev
                    data = data + sq
                    if sq > worstSq then worst, worstSq = i, sq end
                    local cct, sct, xct = c * ct, s * ct, xc * ct
                    local kst = kv * st
                    local u1, u2, u3, u4, u5 = uz * cct - ku * s, uz * sct + ku * c, uz * st, uz * xct + ku * h, -uz * yc
                    local v1, v2, v3, v4, v5 = vz * cct + kst * c, vz * sct + kst * s, vz * st - kv * ct, vz * xct + kst * xc, -vz * yc - kv * along
                    local m11, m12, m13, m14, m15 = u1 * u1 + v1 * v1, u1 * u2 + v1 * v2, u1 * u3 + v1 * v3, u1 * u4 + v1 * v4, u1 * u5 + v1 * v5
                    local m22, m23, m24, m25 = u2 * u2 + v2 * v2, u2 * u3 + v2 * v3, u2 * u4 + v2 * v4, u2 * u5 + v2 * v5
                    local m34, m44, m45 = u3 * u4 + v3 * v4, u4 * u4 + v4 * v4, u4 * u5 + v4 * v5
                    local n1, n2, n4 = u1 * eu + v1 * ev, u2 * eu + v2 * ev, u4 * eu + v4 * ev
                    a11, a12, a13, a14, a15 = a11 + m11, a12 + m12, a13 + m13, a14 + m14, a15 + m15
                    a22, a23, a24, a25 = a22 + m22, a23 + m23, a24 + m24, a25 + m25
                    a33, a34, a35 = a33 + u3 * u3 + v3 * v3, a34 + m34, a35 + u3 * u5 + v3 * v5
                    a44, a45, a55 = a44 + m44, a45 + m45, a55 + u5 * u5 + v5 * v5
                    g1, g2, g3, g4, g5 = g1 - n1, g2 - n2, g3 - u3 * eu - v3 * ev, g4 - n4, g5 - u5 * eu - v5 * ev
                    if moving then
                        t11, t12, t13, t14, t15 = t11 + dt * m11, t12 + dt * m12, t13 + dt * m13, t14 + dt * m14, t15 + dt * m15
                        t22, t23, t24, t25 = t22 + dt * m22, t23 + dt * m23, t24 + dt * m24, t25 + dt * m25
                        t34, t44, t45 = t34 + dt * m34, t44 + dt * m44, t45 + dt * m45
                        g6, g7, g8 = g6 - dt * n1, g7 - dt * n2, g8 - dt * n4
                        dt = dt * dt
                        q11, q12, q14 = q11 + dt * m11, q12 + dt * m12, q14 + dt * m14
                        q22, q24, q44 = q22 + dt * m22, q24 + dt * m24, q44 + dt * m44
                    end
                end
            elseif not clamped then -- detras, y el juego lo pinta en pantalla
                data = data + 50
                if worstSq < 50 then worst, worstSq = i, 50 end
            end
        end
    end
    e.data, e.free, e.worst, e.worstSq = data, free, worst, worstSq
    e[1], e[2], e[3], e[4], e[5], e[10], e[11], e[12], e[13] = a11, a12, a13, a14, a15, a22, a23, a24, a25
    e[19], e[20], e[21], e[28], e[29], e[37] = a33, a34, a35, a44, a45, a55
    e[65], e[66], e[67], e[68], e[69] = g1, g2, g3, g4, g5
    if not moving then return data end
    -- Lo que se le pide a la marcha: ir a speed hacia donde andas y girar poco
    local way = (job.facing or yaw) + job.lead
    local wx, wy = job.speed * cos(way), job.speed * sin(way)
    local rx, ry, rw = (vx - wx) * V_WEIGHT, (vy - wy) * V_WEIGHT, w * TURN_WEIGHT
    local bx, by = 0, 0 -- sin el rumbo del juego vale el de la camara, y entonces tambien cuenta en el giro
    if not job.facing then bx, by = wy * V_WEIGHT, -wx * V_WEIGHT end
    e[6], e[7], e[8], e[14], e[15], e[16], e[22], e[23], e[24] = t11, t12, t14, t12, t22, t24, t13, t23, t34
    e[28], e[30], e[31], e[32] = a44 + bx * bx + by * by, t14 + bx * V_WEIGHT, t24 + by * V_WEIGHT, t44
    e[38], e[39], e[40] = t15, t25, t45
    e[46], e[47], e[48], e[55], e[56], e[64] = q11 + V_WEIGHT * V_WEIGHT, q12, q14, q22 + V_WEIGHT * V_WEIGHT, q24, q44 + TURN_WEIGHT * TURN_WEIGHT
    e[68], e[70], e[71], e[72] = g4 - rx * bx - ry * by, g6 - rx * V_WEIGHT, g7 - ry * V_WEIGHT, g8 - rw * TURN_WEIGHT
    return data + rx * rx + ry * ry + rw * rw
end

-- Resuelve por Cholesky (matriz de e + lambda veces su diagonal) x step = el gradiente de e, o la columna
-- unit de la identidad (para la covarianza). false si no se puede.
local function Linear(e, n, lambda, unit)
    for i = 1, n do
        local ri = i * 8 - 8
        for j = 1, i do
            local rj = j * 8 - 8
            local sum = e[rj + i]
            for m = 1, j - 1 do sum = sum - low[ri + m] * low[rj + m] end
            if j < i then
                low[ri + j] = sum * inv[j]
            else
                sum = sum + lambda * e[ri + i]
                if not (sum > 1e-16) then return false end
                inv[i] = 1 / sqrt(sum)
            end
        end
    end
    for i = 1, n do
        local ri, sum = i * 8 - 8, unit and (i == unit and 1 or 0) or e[64 + i]
        for m = 1, i - 1 do sum = sum - low[ri + m] * step[m] end
        step[i] = sum * inv[i]
    end
    for i = n, 1, -1 do
        local sum = step[i]
        for m = i + 1, n do sum = sum - low[m * 8 - 8 + i] * step[m] end
        step[i] = sum * inv[i]
    end
    return true
end

-- Mejora at hasta que ya no gana nada. Devuelve el error medio en pantalla de las lecturas
local function Refine(rounds, lambda)
    local n = job.n
    local cost = Evaluate(at, eq)
    for _ = 1, rounds do
        local was = cost
        if Linear(eq, n, lambda) then
            for i = 1, n do trial[i] = at[i] + step[i] end
            local c = Evaluate(trial, eqNew)
            if c < cost then at, trial, eq, eqNew, cost = trial, at, eqNew, eq, c end
        end
        if cost < was then
            if was - cost <= GAIN * was then break end
            lambda = lambda * 0.1
        else
            lambda = max(lambda * 10, 1e-6)
            if lambda > 1e3 then break end
        end
    end
    return sqrt(eq.data / (2 * max(eq.free, 1)))
end

-- Una lectura que no cuadra con las demas (de otro nodo, un cuadro tarde) tira de todo el calculo: si la
-- peor se sale mucho, otra vez sin ella (una sola, y si quedan least en pantalla)
local function Fit(rounds, lambda, least)
    job.skip = nil
    local rms = Refine(rounds, lambda)
    local worst = eq.worst
    if worst and sqrt(eq.worstSq) > OUTLIER * max(rms, NOISE_FLOOR)
        and eq.free - (job.list[worst].clamped and 0 or 1) >= least then
        job.skip = worst
        rms = Refine(rounds, lambda)
    end
    return rms
end

-- Sin camara de antes: cada nodo en pantalla dice por si solo hacia donde mira (su rumbo desde el centro
-- de la instancia y lo desviado que sale). Cuanto mas lejos esta, menos importa no saber el sitio
-- exacto: media con la distancia como peso
local function Guess(X, Y, Z)
    local k, ka = job.k, job.k * job.aspect
    local gx, gy, pitch, total = 0, 0, 0, 1
    for i = job.from, job.to do
        local o = job.list[i]
        if not o.clamped then
            local dx, dy, off = o[1] - X, o[2] - Y, atan(o[4] / k)
            local d, a = sqrt(dx * dx + dy * dy), atan2(dy, dx) + off
            gx, gy, total = gx + d * cos(a), gy + d * sin(a), total + d
            pitch = pitch + d * (atan2(o[3] - Z, d * cos(off)) - atan(o[5] / ka))
        end
    end
    at[1], at[2], at[3], at[4], at[5] = X, Y, Z, atan2(gy, gx), pitch / total
end

-- Cuanto puede moverse en el suelo la camara p sin que las lecturas lo noten: con lecturas de un solo
-- lado o muy lejanas, mucho aunque cuadren (covarianza de X e Y)
function Spread(p, list, from, to, aspect, k, rms)
    job.list, job.from, job.to, job.skip, job.aspect, job.k, job.zoom, job.n = list, from, to, nil, aspect, k, 0, 5
    Evaluate(p, eqNew)
    if not Linear(eqNew, 5, 0, 1) then return math.huge end
    local var = step[1]
    Linear(eqNew, 5, 0, 2)
    return max(rms, NOISE_FLOOR) * sqrt(max(var + step[2], 0))
end

-- Camara quieta que mejor explica las lecturas from..to. start: la de antes, o nil: se empieza por Guess
-- desde (cx, cy, cz). Devuelve la camara (siempre la misma tabla) y el error medio en pantalla
function Locator.SolveCamera(list, from, to, aspect, k, start, cx, cy, cz)
    job.list, job.from, job.to, job.aspect, job.k, job.zoom, job.n = list, from, to, aspect, k, 0, 5
    if start then
        for i = 1, 5 do at[i] = start[i] end
    else
        Guess(cx, cy, cz)
    end
    local rms = Fit(start and 15 or 25, start and 1e-6 or 1e-3, MIN_POINTS)
    for i = 1, 5 do found[i] = at[i] end
    found.turn = nil
    return found, rms
end

-- Andando: camara que se mueve en linea recta y gira a ritmo fijo durante las lecturas.
-- Con nodos tan lejanos la pantalla apenas distingue moverse de estar en otro sitio: se le pide que
-- la velocidad sea la del juego (speed, yardas/s) hacia donde andas (facing, de GetPlayerFacing, o si
-- no la da, hacia donde mira la camara, que va detras), girada lo que digan las teclas (lead), y que
-- el giro sea pequeno. Devuelve la camara de ahora, el error medio y la velocidad calculada.
function Locator.SolveMoving(list, from, to, aspect, k, start, cx, cy, cz, now, speed, facing, lead, zoom)
    job.list, job.from, job.to, job.aspect, job.k, job.zoom, job.n = list, from, to, aspect, k, zoom, 8
    job.now, job.speed, job.facing, job.lead = now, speed, facing, lead
    if start then
        local ct = zoom * cos(start[5])
        at[1], at[2], at[3] = start[1] + ct * cos(start[4]), start[2] + ct * sin(start[4]), start[3] + zoom * sin(start[5])
        at[4], at[5] = start[4], start[5]
    else
        Guess(cx, cy, cz)
    end
    local way = (facing or at[4]) + lead
    at[6], at[7], at[8] = speed * cos(way), speed * sin(way), 0
    local rms = Fit(start and 15 or 25, start and 1e-6 or 1e-3, MIN_MOVING)
    local ct = zoom * cos(at[5])
    found[1], found[2], found[3] = at[1] - ct * cos(at[4]), at[2] - ct * sin(at[4]), at[3] - zoom * sin(at[5])
    found[4], found[5], found.turn = at[4], at[5], at[8]
    return found, rms, sqrt(at[6] * at[6] + at[7] * at[7])
end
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

local function Sector(b) return math.floor((b + math.pi) / (2 * math.pi) * SECTORS) % SECTORS end

local function Coprime(a, b)
    while b ~= 0 do a, b = b, a % b end
    return a == 1
end

-- Los puntos que valen vistos desde (x, y), de mas cerca a mas lejos (los de muy cerca de la instancia
-- no). Solo al empezar y cada REBUILD yardas: estan tan lejos que moverse menos no cambia nada
local function ByRange(a, b) return a.range < b.range end
local function ByBearing(a, b) return a.bearing < b.bearing end
local function Survey(x, y)
    around, aroundX, aroundY = {}, x, y
    local x1, y1, x2, y2 = Box(instanceID)
    for _, p in ipairs(Pins()) do
        local dx = math.max(x1 - p[1], 0, p[1] - x2)
        local dy = math.max(y1 - p[2], 0, p[2] - y2)
        if dx * dx + dy * dy >= KEEP_AWAY * KEEP_AWAY then
            p.bearing = atan2(p[2] - y, p[1] - x)
            p.sector = Sector(p.bearing)
            p.range = (p[1] - x) ^ 2 + (p[2] - y) ^ 2
            around[#around + 1] = p
        end
    end
    table.sort(around, ByRange)
end

-- El anillo. Con camara: los nodos que se ven (los demas saldrian pegados al borde y no dicen casi nada) y los
-- puntos de interes que se ven sin altura aun (para aprenderla). Sin ella: el mas cercano de cada rumbo y
-- todos los de los rumbos que acaban de salir en pantalla.
-- Ordenados por rumbo y recorridos a saltos de casi media vuelta: dos seguidos caen lejos en pantalla.
local function BuildRing(now)
    -- Una camara vieja no dice que se ve ahora (si has girado, todos saldrian pegados al borde)
    local pose = pose and not pose.lost and now - pose.time < POSE_FRESH and pose or nil
    local x, y = Center(instanceID)
    if fix then x, y = fix.x, fix.y end
    if not aroundX or (x - aroundX) ^ 2 + (y - aroundY) ^ 2 > REBUILD * REBUILD then Survey(x, y) end
    -- Sin camara y con rumbos ya vistos: solo los de alrededor de esos (los demas casi siempre salen
    -- pegados al borde y no dan para el calculo)
    local seen, any = {}, false
    if not pose then
        for s, t in pairs(seenSector) do
            if now - t < SEEN_FOR then
                any = true
                for d = -2, 2 do seen[(s + d) % SECTORS] = seen[(s + d) % SECTORS] or d == 0 and "in" or "near" end
                seen[s] = "in"
            end
        end
    end
    local aspect = Aspect()
    local chosen, taken, done, views, unknown = {}, {}, {}, 0, 0
    for _, p in ipairs(around) do
        local s, take = p.sector, false
        if p.refused then -- el juego no lo deja seguir
        elseif p[3] then
            if not pose then
                p.due = seen[s] == "in"
                take = p.due or not done[s] and (not any or seen[s] ~= nil)
                done[s] = true
            else
                p.due = false
                if views < VIEW_MAX then
                    local u, v = Project(pose, p[1], p[2], p[3], aspect)
                    if u and abs(u) < 1.1 and abs(v) < 1.1 then take, views, p.due = true, views + 1, abs(u) < 0.9 and abs(v) < 0.9 end
                end
            end
        elseif pose and unknown < POI_MAX then
            -- Sin altura no se sabe si cae arriba o abajo: basta con que este de frente
            local u = Project(pose, p[1], p[2], pose[3], aspect)
            if u and abs(u) < 1.1 then take, unknown = true, unknown + 1 end
        end
        if take then taken[p], chosen[#chosen + 1] = true, p end
    end
    for _, p in ipairs(around) do
        if #chosen >= ((pose or any) and VIEW_MIN or RING) then break end
        if p[3] and not p.refused and not taken[p] then chosen[#chosen + 1] = p end
    end
    table.sort(chosen, ByBearing)
    ring, ri, ringYaw = {}, 0, pose and pose[4]
    local n = #chosen
    if n == 0 then return end
    local stride = math.max(1, math.floor(n * 0.45 + 0.5))
    while not Coprime(stride, n) do stride = stride + 1 end
    for i = 1, n do ring[i] = chosen[(i * stride) % n + 1] end
    stats.rings = stats.rings + 1
end

local function NextPin(now)
    ri = ri + 1
    local pose = pose and not pose.lost and now - pose.time < POSE_FRESH and pose or nil
    if not ring[ri] or (pose and (not ringYaw
        or abs((pose[4] - ringYaw + math.pi) % (2 * math.pi) - math.pi) > RING_TURN)) then
        BuildRing(now)
        ri = 1
        stats.sweeps = stats.sweeps + 1
    end
    return ring[ri]
end

-- ==========================================
-- LO QUE TARDA EL JUEGO EN MOVER EL PUNTO
-- ==========================================
-- seq: lo leido en cada cuadro de un nodo sostenido PROBE_FRAMES. Con la camara girando el punto se mueve
-- un poco en todos; el cambio de nodo es un salto: el ultimo cuadro que salta es en el que lo pinta.
-- Si no se ve ninguno (acaba donde estaba el nodo anterior) no se sabe: no cuenta.
local function Probe(seq, now)
    local function Move(a) -- lo que se movio en el cuadro a
        local p, q = seq[a], a > 1 and seq[a - 1] or a == 1 and last and { last.u, last.v }
        if not p then return 0 end
        return q and abs(p[1] - q[1]) + abs(p[2] - q[2]) or math.huge
    end
    local calm, lag = max(Move(PROBE_FRAMES), Move(PROBE_FRAMES - 1)), nil
    for a = PROBE_FRAMES - 2, 1, -1 do
        if Move(a) > JUMP + 4 * calm then lag = a break end
    end
    if not lag then return end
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

-- La primera lectura desde el momento t (van por orden)
local function From(t)
    local i = #readings
    while i > 0 and readings[i][6] >= t do i = i - 1 end
    return i + 1
end

-- Lecturas en pantalla (no pegadas al borde) desde la from, y de cuantos nodos distintos
local tally = 0
local function Count(from)
    local free, nodes = 0, 0
    tally = tally + 1
    for i = from, #readings do
        local o = readings[i]
        if not o.clamped then
            free = free + 1
            if o.pin.tally ~= tally then o.pin.tally, nodes = tally, nodes + 1 end
        end
    end
    return free, nodes
end

-- Fuera las lecturas viejas, muchas de una vez (de una en una hay que mover la lista entera)
local function Forget(now)
    local old = 0
    while readings[old + 1] and now - readings[old + 1][6] > KEEP do old = old + 1 end
    if old < 50 then return end
    for i = 1, #readings do readings[i] = readings[i + old] end
end

-- Una camara calculada: si vale, la posicion nueva
-- El personaje: delante de la camara p, a la distancia del zoom
local function Feet(p)
    local zoom, ct = Zoom(), math.cos(p[5])
    return p[1] + zoom * ct * math.cos(p[4]), p[2] + zoom * ct * math.sin(p[4]), p[3] + zoom * math.sin(p[5]) - HEAD
end

local function Accept(p, rms, from, now, moving, steady)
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
    if fix then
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
    local spread = Spread(p, readings, from, #readings, aspect, k, rms)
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
    pose = { p[1], p[2], p[3], p[4], p[5], k, rms = rms, count = Count(from), time = now, turn = p.turn }

    -- Andando cada calculo lleva pocas lecturas y tiembla: se acerca a donde debias estar
    if moving and fix and now - fix.time < 1 then
        local px, py, pz = Predict(now)
        x, y, z = px + SMOOTH * (x - px), py + SMOOTH * (y - py), pz + SMOOTH * (z - pz)
    end
    fix = { x = x, y = y, z = z, time = now, rms = rms, count = pose.count, still = moving == false }
    stats.fixes = stats.fixes + 1
    stats.first = stats.first or now - stats.start
    if fix.still and not p.turn and pose.count >= MIN_POINTS + 2 and spread <= POI_SURE then LearnHeights(pose, aspect, now) end

    Locator.Follow(fix.x, fix.y, fix.z, now)
    -- Parado y con muchas lecturas que cuadran: se mide menos (cada cambio de nodo repinta el rastreador)
    idle = fix.still and steady and pose.count >= IDLE_POINTS
end

local function Solve(now)
    Forget(now)
    local speed = Speed()
    local moving = Moving(speed)
    local aspect = Aspect()
    local cx, cy = Center(instanceID)
    local k = Locator.FovK(aspect)
    -- Andando la camara de antes sirve de partida aunque tenga unos segundos (el calculo la alcanza)
    local start = pose and not pose.lost and now - pose.time < (moving and 5 or 2) and pose or nil
    if not start then stats.searches = stats.searches + 1 end
    local p, rms, from, steady
    local function Still(since)
        from, p = since, nil
        if Count(from) < MIN_POINTS then return end
        p, rms = Locator.SolveCamera(readings, from, #readings, aspect, k, start, cx, cy, 0)
        return rms <= RMS_MAX
    end
    local function Turning(since)
        from, p = since, nil
        local free, nodes = Count(from)
        if free < MIN_MOVING or nodes < MOVING_NODES then return end
        local v
        p, rms, v = Locator.SolveMoving(readings, from, #readings, aspect, k, start, cx, cy, 0, now, speed, Facing(), Lead(), Zoom())
        if v > speed * 1.5 + 3 then p = nil end -- mas rapido de lo que vas: no vale
        return p and rms <= RMS_MAX
    end
    if moving then
        -- Andando: la camara se mueve y gira durante las lecturas; se calcula con eso (desde que echaste a
        -- andar: mezclar lecturas de parado y andando no casa con una recta). Si no cuadra es que has
        -- cambiado de giro: solo las ultimas. Y si aun son pocas, camara quieta, que al menos dice hacia
        -- donde miras ahora
        local since = movingSince or 0
        if not (Turning(From(math.max(since, now - WINDOW_MOVING_MODEL))) or Turning(From(math.max(since, now - WINDOW)))) and not p then
            Still(From(now - WINDOW_MOVING * hold))
        end
    else
        -- Parado: todas desde que te paraste; si no cuadra (giras la camara, o el juego dice parado y
        -- no lo estas), solo las ultimas, y las de antes ya no cuentan
        steady = Still(math.max(From(math.max(stillSince or (start and now or 0), now - (start and STILL_WINDOW or KEEP))), #readings - STILL_MAX + 1))
        if not steady and (speed == 0 and Turning or Still)(From(now - WINDOW)) and speed == 0 then stillSince = now - WINDOW end
    end
    if p then Accept(p, rms, from, now, moving, steady) end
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

-- Cada cambio de nodo avisa a la interfaz del juego: la lista de objetivos se repinta entera, y un marco sin
-- nombre (hub) avisa a los botones de mision y al mapa del mundo, que rehace todas sus misiones aunque este
-- cerrado (basta con haberlo abierto una vez). Mientras se mide no se enteran; al parar, la devolucion de lo
-- que seguia el jugador los pone al dia.
local Mute, Unmute
do
    local LISTS = { "QuestObjectiveTracker", "CampaignQuestObjectiveTracker", "WorldQuestObjectiveTracker", "AdventureObjectiveTracker" }
    local EVENTS = { "SUPER_TRACKING_CHANGED", "SUPER_TRACKING_PATH_UPDATED" }
    local hub
    local muted = {}

    local function MuteFrame(frame)
        if not (frame and frame.IsEventRegistered) then return end
        for _, event in ipairs(EVENTS) do
            -- pcall: si el juego lo prohibe en alguno de sus marcos (ForbiddenAspect), se mide igual
            local ok, on = pcall(frame.IsEventRegistered, frame, event)
            if ok and on and pcall(frame.UnregisterEvent, frame, event) then muted[#muted + 1] = { frame, event } end
        end
    end

    function Mute()
        MuteFrame(hub)
        for _, name in ipairs(LISTS) do MuteFrame(_G[name]) end
        stats.muted = #muted
    end

    function Unmute()
        for i = #muted, 1, -1 do
            local frame, event = muted[i][1], muted[i][2]
            muted[i] = nil
            local ok, err = pcall(frame.RegisterEvent, frame, event)
            if not ok then geterrorhandler()(err) end
        end
    end

    -- El propio aviso trae el marco que lo manda
    if EventRegistry and EventRegistry.RegisterCallback then
        EventRegistry:RegisterCallback("Supertracking.OnChanged", function(_, frame)
            hub = frame
        end, muted)
    end
end

local function Switch(pin)
    Mute()
    local began = debugprofilestop()
    own = true
    C_SuperTrack.SetSuperTrackedMapPin(pin.kind, pin.id)
    own = false
    stats.game = stats.game + debugprofilestop() - began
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
    elseif speed then
        if idle then fix.time = now end -- parado se calcula de tarde en tarde, pero hasta ahora mismo estabas ahi
        stillSince, pauseUntil, idle, movingSince = nil, 0, false, movingSince or now
    end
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
                    readings[#readings + 1] = { pin[1], pin[2], pin[3], u, v, now, clamped = clamped, pin = pin }
                    stats.readings = stats.readings + 1
                    if clamped then stats.clamped = stats.clamped + 1 end
                elseif not clamped then
                    poiSeen[#poiSeen + 1] = { pin = pin, u = u, v = v, time = now }
                end
                if not clamped then
                    -- Buscando, el primero que sale por un rumbo dice hacia donde miras: anillo nuevo, a por los de ese lado
                    if not pose and now - (seenSector[pin.sector] or 0) > SEEN_FOR then ri = #ring end
                    seenSector[pin.sector] = now
                end
            end
            blind = not clamped and 0 or pin.due and blind + 1 or blind
            last = { u = u, v = v, clamped = clamped, pin = pin }
            -- Vigilando: si un nodo ya no sale donde debe, la camara ha girado (o te han movido)
            if idle and pin[3] and not clamped then
                local pu, pv = Project(pose, pin[1], pin[2], pin[3], Aspect())
                if not pu or abs(pu - u) + abs(pv - v) > JUMP then idle, nextSolve, stillSince = false, now, now end
            end
        else
            stats.invalid = stats.invalid + 1
            if pin.due then blind = blind + 1 end
        end
        current = nil
        -- Nada de lo que deberia verse sale: has girado la camara. Se olvida hacia donde mirabas y se mira a todos lados
        if blind == BLIND then
            seenSector, ri, blind = {}, #ring, 0
            if pose then pose.lost = true end
        end
    end
    if now >= nextSolve then
        nextSolve = now + (idle and IDLE_SOLVE or SOLVE_EVERY)
        Solve(now)
    end
    if now < nextSwitch or now < pauseUntil or Pressed() then return end
    local pin = NextPin(now)
    if pin then
        nextSwitch = now + (idle and IDLE_PACE or PACE)
        Switch(pin)
    end
end

local reported
driver:SetScript("OnUpdate", function(_, elapsed)
    local now = GetTime()
    local began = debugprofilestop()
    local ok, err = pcall(Step, now)
    local ms = debugprofilestop() - began
    stats.frames, stats.ms, stats.peak = stats.frames + 1, stats.ms + ms, max(stats.peak, ms)
    if elapsed and elapsed > SLOW then stats.slow = stats.slow + 1 end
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

-- Lo que el jugador elige seguir mientras se mide es lo que se devuelve al parar. La lista de objetivos y el
-- mapa lo marcan en el momento: se les deja oirlo y el siguiente nodo espera
local function Chosen(key, kind, value)
    if own or not running then return end
    if saved and key then saved[key], saved.top = value, kind end
    current, last = nil, nil
    nextSwitch = GetTime() + HEAR
    Unmute()
end
if hooksecurefunc and C_SuperTrack then
    for name, c in pairs({ SetSuperTrackedQuestID = { "quest", "Quest" }, SetSuperTrackedUserWaypoint = { "waypoint", "UserWaypoint" },
        ClearAllSuperTracked = {} }) do
        if C_SuperTrack[name] then
            hooksecurefunc(C_SuperTrack, name, function(value) Chosen(c[1], TRACK and TRACK[c[2]], value) end)
        end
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
    Unmute()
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
    fix, pose, current = nil, nil, nil
end

local function Start(id)
    if not Supported() then return false end
    Stop()
    if floorFor ~= id then
        local lastFloor = ns.char and ns.char.locFloor -- tras un /reload dentro sigue en la misma
        floorFor, floorNow, near = id, lastFloor and lastFloor[1] == id and lastFloor[2] or nil, {}
    end
    running, instanceID = true, id
    ring, ri, ringYaw, aroundX, current, last, readings, poiSeen = {}, 0, nil, nil, nil, nil, {}, {}
    pose, fix, jumped, candidate, stillSince, movingSince, seenSector = nil, nil, nil, nil, nil, nil, {}
    hold, probes, nextProbe = PROBE_FRAMES, {}, 0
    nextSolve, nextSwitch, pauseUntil, idle, blind = 0, 0, 0, false, 0
    other.untilT = 0
    stats = { start = GetTime(), switches = 0, readings = 0, clamped = 0, sweeps = 0, rings = 0, solves = 0,
        rejected = 0, loose = 0, fixes = 0, searches = 0, valid = 0, invalid = 0, refused = 0, learned = 0, probes = 0,
        frames = 0, ms = 0, peak = 0, game = 0, slow = 0 }
    ns.db.locStats = stats -- queda en las SavedVariables: lo que costo y como fue la ultima vez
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
    for i = From(now - 3), #readings do
        all = all + 1
        if not readings[i].clamped then free = free + 1 end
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
            local aspect = Aspect()
            local cx, cy = Center(id)
            local rms, k = math.huge, 1
            for i = -60, 60 do -- el campo de vision que mejor lo explica, de medio en medio por ciento
                local try = Locator.FovK(aspect) * (1 + i / 200)
                local _, e = Locator.SolveCamera(seen, 1, #seen, aspect, try, nil, cx, cy, 0)
                if e < rms then rms, k = e, try end
            end
            local p = Locator.SolveCamera(seen, 1, #seen, aspect, k, nil, cx, cy, 0)
            local zoom = tonumber(ns.PlainText(GetCameraZoom and GetCameraZoom())) or 0
            local x = p[1] + zoom * math.cos(p[5]) * math.cos(p[4])
            local y = p[2] + zoom * math.cos(p[5]) * math.sin(p[4])
            Show("solve:", ("screen error %.4f, camera yaw %.0f pitch %.0f fov %.0f, you at X %s Y %s"):format(rms,
                math.deg(p[4]) % 360, math.deg(p[5]), 2 * math.deg(math.atan(1 / k)), F(x), F(y)))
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
    Show("cost:", ("%.3f ms/frame (worst %.1f), %.2f ms/switch in the game, %d slow frames of %d, first position in %s s, %d game events muted")
        :format(stats.ms / max(stats.frames, 1), stats.peak, stats.game / max(stats.switches, 1), stats.slow, stats.frames,
            F(stats.first), stats.muted or 0))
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
