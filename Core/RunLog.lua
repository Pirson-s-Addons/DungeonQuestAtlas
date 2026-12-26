local _, ns = ...

-- ==========================================
-- PARTIDAS DE MAZMORRA
-- ==========================================
-- Cada copia de una mazmorra es una partida (ns.char.runLog, la mas nueva la primera):
-- tiempo, XP de los bichos, dinero, muertes, bichos, jefes, botin, grupo y objetos a
-- Necesidad. Empieza con el primer combate dentro, el primer muerto de tu grupo o el primer jefe
-- (un cadaver visto no: los hay de adorno). Salir y volver a la misma copia
-- sigue la misma partida; otra copia (zoneUID del GUID) empieza otra.
-- Forever cierra el registro de combate: los muertos salen de PARTY_KILL, UNIT_DIED
-- (si no llegan secretos), los cadaveres que se ven (Core/BossKills.lua) y los jefes de
-- ns.MarkBossKilled. La XP es la diferencia de UnitXP. Lo secreto se ignora.
-- La ventana en pantalla es UI/RunTracker.lua y el historial UI/RunHistory.lua.

local MAX_RUNS = 100
local RESUME_OPEN, RESUME_DONE = 90 * 60, 2 * 60 -- plazo para volver a la misma partida
local XP_WINDOW = 2       -- segundos: la XP que llega con un muerto es suya
local FIRST_CHIME = 4     -- segundos hasta repetir el aviso de un raro; luego el doble cada vez
local NEED_ROLL = 1       -- RollOnLoot(id, 1): Necesidad

local inside              -- instanceID de la mazmorra en la que estas (o nil)
local checkCopy = false   -- falta mirar si esta copia es la de la partida abierta
local lastZone            -- zoneUID del ultimo PNJ visto en esta visita (la copia en la que estas)
local doubt = false       -- has vuelto tras salir vivo (quiza la reiniciaron): lo decide el primer GUID o el primer combate
local seen, rares, names = {}, {}, {} -- bichos vistos vivos, raros encontrados, npcID -> nombre
local critters = {}       -- npcID de alimanas (nivel 1): ni empiezan la partida ni cuentan
local wing                -- ala (clave) del primer jefe visto en esta visita: SM, La Masacre, Cumbre
local lastKill, pendingXP
local prevXP, prevMax, prevMoney
local ignoreXPUntil = 0   -- la XP de una mision entregada dentro no es de bichos
local preXP, preMoney = 0, 0 -- lo ganado dentro antes de que empiece la partida (el primer muerto se ve tarde)

local function Now() return GetServerTime and GetServerTime() or time() end

-- ------------------------------------------
-- Reputacion de la partida: foto al empezar (todas las facciones que se ven en el panel del
-- juego y las nuevas de Forever) y, con cada UPDATE_FACTION dentro, lo ganado desde entonces.
-- (CHAT_MSG_COMBAT_FACTION_CHANGE llega secreto dentro de las mazmorras.)
-- ------------------------------------------
function ns.RepSnapshot()
    local t = {}
    if not (C_Reputation and C_Reputation.GetFactionDataByID) then return t end
    local function Add(id)
        if type(id) ~= "number" or t[id] then return end
        local ok, data = pcall(C_Reputation.GetFactionDataByID, id)
        local v = ok and data and ns.PlainText(data.currentStanding)
        if type(v) == "number" then t[id] = v end
    end
    if C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex then
        local ok, n = pcall(C_Reputation.GetNumFactions)
        for i = 1, ok and tonumber(n) or 0 do
            local okD, data = pcall(C_Reputation.GetFactionDataByIndex, i)
            if okD and data and (not data.isHeader or data.isHeaderWithRep) then Add(data.factionID) end
        end
    end
    for _, r in ipairs(ns.Reputations or {}) do Add(r.id) end
    return t
end

-- ------------------------------------------
-- Moneda de Undermine (Tarnished Undermine Real): cada jefe de las mazmorras de nivel 52+ (y
-- el Templo Sumergido) la suelta una vez al dia, salvo los de ns.REAL_NONE. Se apunta al
-- abrir su cadaver con ella dentro y vale hasta el reinicio diario. Por personaje.
-- Hechos (que mazmorras y jefes, objeto y moneda): otra guía y la guia de method.gg
-- (16-12-2026): los totales por mazmorra salen iguales. Solo cuentan los encuentros del cliente
-- (ns.BossEncounters) y los que se pelean juntos, una vez (ns.REAL_WITH). La pagina con las recompensas y el
-- vendedor: UI/Reals.lua.
-- ------------------------------------------
ns.REAL_ITEM, ns.REAL_CURRENCY = 226404, 3469
ns.REAL_NONE = { -- encuentros que no la sueltan
    LBRS = { ["Quartermaster Zigris"] = true },
    DM_N = { ["Guard Mol'dar"] = true, ["Stomper Kreeg"] = true, ["Guard Fengus"] = true, ["Guard Slip'kik"] = true,
        ["Captain Kromcrush"] = true, ["Cho'Rush the Observer"] = true },
    STRAT_LIVE = { ["Crimson Hammersmith"] = true },
    STRAT_UD = { ["Black Guard Swordsmith"] = true },
    ST = { ["Ogom the Wretched"] = true, Weaver = true, Hazzas = true }, -- se pelean en pareja: una sola moneda (ns.REAL_WITH)
    BRD = { ["High Interrogator Gerstahn"] = true, ["Lord Roccor"] = true, ["Houndmaster Grebmar"] = true,
        ["Warder Stilgiss"] = true, ["Plugger Spazzring"] = true, ["Princess Moira Bronzebeard"] = true,
        ["Chest of The Seven"] = true },
}

-- Si el cadaver que la lleva es el del companero, se apunta al jefe que cuenta
ns.REAL_WITH = { ["Ogom the Wretched"] = "Jammal'an the Prophet", Weaver = "Dreamscythe", Hazzas = "Morphaz" }
-- Cuantas suelta (los demas, 1)
ns.REAL_WORTH = { ["Overlord Wyrmthalak"] = 3, ["General Drakkisath"] = 3, ["King Gordok"] = 3,
    ["Emperor Dagran Thaurissan"] = 2, ["Baron Rivendare"] = 2 }

function ns.RealDayStart()
    local now, left = Now(), nil
    if C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset then
        local ok, v = pcall(C_DateAndTime.GetSecondsUntilDailyReset)
        left = ok and tonumber(ns.PlainText(v)) or nil
    end
    if not left or left <= 0 or left > 86400 then return now - now % 86400 end
    return now + left - 86400
end

local encounters -- los jefes con encuentro en el cliente
local function HasEncounter(boss)
    if not encounters then
        encounters = {}
        for _, names in pairs(ns.BossEncounters) do
            for _, name in ipairs(type(names) == "table" and names or { names }) do encounters[name] = true end
        end
    end
    return encounters[boss.name]
end

-- Los jefes de esa mazmorra que pueden soltarla (vacia si la mazmorra no da)
function ns.RealBosses(d)
    if not d or d.size or not ((d.minLevel or 0) >= 52 or d.key == "ST") then return {} end
    local list, none, faction = {}, ns.REAL_NONE[d.key] or {}, UnitFactionGroup("player")
    for _, boss in ipairs(ns.Bosses[d.key] or {}) do
        if boss.kind == nil and HasEncounter(boss) and not none[boss.name] and not boss.members
            and (not boss.faction or boss.faction == faction) then
            list[#list + 1] = boss
        end
    end
    return list
end

function ns.RealRecord(d, boss)
    if not (ns.char and d and boss) then return end
    ns.char.reals = ns.char.reals or {}
    ns.char.reals[d.key] = ns.char.reals[d.key] or {}
    ns.char.reals[d.key][ns.REAL_WITH[boss.name] or boss.name] = Now()
    if ns.RefreshUI then ns.RefreshUI() end
    if ns.RefreshRunTracker then ns.RefreshRunTracker() end
end

function ns.RealLooted(d, boss)
    local t = ns.char and ns.char.reals and ns.char.reals[d.key]
    return (t and tonumber(t[boss.name]) or 0) >= ns.RealDayStart()
end

-- Cuantas monedas llevas hoy y cuantas da (0, 0 si la mazmorra no da)
function ns.RealCount(d)
    local n, total = 0, 0
    for _, boss in ipairs(ns.RealBosses(d)) do
        local worth = ns.REAL_WORTH[boss.name] or 1
        total = total + worth
        if ns.RealLooted(d, boss) then n = n + worth end
    end
    return n, total
end

-- boss: con " x3" si ese jefe suelta mas de una
function ns.RealName(boss)
    local name = C_Item and C_Item.GetItemNameByID and ns.PlainText(C_Item.GetItemNameByID(ns.REAL_ITEM))
    local worth = boss and ns.REAL_WORTH[boss.name]
    return (type(name) == "string" and name ~= "" and name or "Tarnished Undermine Real") .. (worth and (" x" .. worth) or "")
end
ns.REAL_ICON = "Interface\\Icons\\INV_Misc_Coin_16"

local function Log() return ns.char and ns.char.runLog end

local function Active()
    local log = Log()
    local run = log and log[1]
    return run and not run.closed and run or nil
end
ns.RunActive = Active

function ns.RunInside() return inside end

-- Nombre de un PNJ visto dentro, tal como lo da el cliente (o nil)
function ns.RunSeenName(npcID)
    local name = names[npcID]
    return type(name) == "string" and name ~= "" and name or nil
end

local function Changed()
    if ns.RefreshRunTracker then ns.RefreshRunTracker() end
    if ns.RefreshRunHistory then ns.RefreshRunHistory() end
end

local function Same(a, b)
    return type(a) == "string" and type(b) == "string" and a:lower() == b:lower()
end

-- El jefe o raro (de cualquier ala de esta instancia) de ese npcID o nombre
local function BossFor(npcID, name)
    for _, d in ipairs(ns.DungeonsOf(inside)) do
        for _, boss in ipairs(ns.Bosses[d.key] or {}) do
            if (boss.kind == nil or boss.kind == "rare")
                and ((npcID and boss.npcID == npcID) or (name and (Same(name, boss.name) or Same(name, ns.BossName(boss, d))))) then
                return boss, d
            end
        end
    end
end

-- Los jefes de la ventana y del historial: primero los de verdad, luego los raros
-- Del Anillo de la Ley, una sola cara: el retador que salio (si ya murio) o el primero.
function ns.RunBosses(d)
    local bosses, found, groups = {}, {}, {}
    local run = ns.RunActive and ns.RunActive()
    for _, boss in ipairs(ns.Bosses[d.key] or {}) do
        if not boss.faction or boss.faction == UnitFactionGroup("player") then
            if boss.kind == nil and boss.oneOf then
                local at = groups[boss.oneOf]
                if not at then
                    bosses[#bosses + 1] = boss
                    groups[boss.oneOf] = #bosses
                elseif run and run.bosses and run.bosses[boss.name] then
                    bosses[at] = boss
                end
            elseif boss.kind == nil then bosses[#bosses + 1] = boss
            elseif boss.kind == "rare" then found[#found + 1] = boss end
        end
    end
    for _, boss in ipairs(found) do bosses[#bosses + 1] = boss end
    return bosses
end

-- Terminada: todos los que salen siempre (ni raros ni invocados) muertos
local function IsDone(run, d)
    local any, groups = false, {}
    for _, boss in ipairs(ns.Bosses[d.key] or {}) do
        if boss.kind == nil and not boss.summon and not boss.optional
            and (not boss.faction or boss.faction == UnitFactionGroup("player")) then
            any = true
            if boss.oneOf then
                groups[boss.oneOf] = groups[boss.oneOf] or run.bosses[boss.name] ~= nil
            elseif not run.bosses[boss.name] then
                return false
            end
        end
    end
    for _, killed in pairs(groups) do if not killed then return false end end
    return any
end

-- Segundos del primer muerto al ultimo jefe (o hasta ahora, si sigue en curso)
function ns.RunDuration(run)
    if not run.first then return 0 end
    local finish = run.finished or (run.closed and (run.last or run.first)) or run.leftAt or Now()
    return math.max(0, finish - run.first)
end

function ns.FormatRunTime(seconds)
    seconds = math.floor(seconds)
    if seconds >= 3600 then
        return ("%d:%02d:%02d"):format(math.floor(seconds / 3600), math.floor(seconds % 3600 / 60), seconds % 60)
    end
    return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

function ns.FormatRunMoney(copper)
    return GetMoneyString and GetMoneyString(copper or 0, true) or tostring(copper or 0)
end

function ns.RunIsMaxLevel()
    return GetMaxPlayerLevel ~= nil and UnitLevel("player") >= GetMaxPlayerLevel()
end

local function UpdateParty(run)
    if not run then return end
    for i = 1, 4 do
        local unit = "party" .. i
        if UnitExists(unit) then
            local name = ns.UnitFullName(unit) -- con apellido: en Forever hay nombres repetidos
            local _, class = UnitClass(unit)
            class = ns.PlainText(class)
            if name then run.party[name] = class or run.party[name] or "" end
        end
    end
end

local function Close(run)
    run.closed, run.killed, run.leftAt = true, nil, nil
    for _, need in ipairs(run.needs) do need.base = nil end
    wipe(seen)
    wipe(rares)
    local log = Log()
    if run.trashCount == 0 and next(run.bosses) == nil and log[1] == run then table.remove(log, 1) end
    lastKill = nil
end

local function ResumeLimit(run) return run.closeOnLeave and 0 or run.finished and RESUME_DONE or RESUME_OPEN end

local function StartRun(zone)
    zone = zone or lastZone -- empezada por el combate: la copia del ultimo PNJ visto
    local d = (wing and ns.DungeonByKey[wing]) or ns.CurrentDungeon()
    if not d then return end
    local run = {
        key = d.key, instance = inside, zone = zone, started = Now(), deaths = 0, xp = 0, money = 0, trashCount = 0,
        outside = 0, trash = {}, bosses = {}, found = {}, loot = {}, needs = {}, party = {}, killed = {},
    }
    run.xp, run.money, preXP, preMoney = preXP, preMoney, 0, 0
    run.repBase, run.rep = ns.RepSnapshot(), {}
    for name in pairs(rares) do run.found[name] = true end
    local log = Log()
    table.insert(log, 1, run)
    while #log > MAX_RUNS do table.remove(log) end
    UpdateParty(run)
    return run
end

-- Vuelta tras salir vivo: misma copia (sigue, sin el tiempo de fuera) u otra (se cierra)
local function Resolve(same)
    doubt = false
    local run = Active()
    if not run then return end
    ns.Debug(same and "partida: misma copia, sigue" or "partida: otra copia, empieza otra")
    if not same then Close(run)
    elseif run.leftAt then run.outside, run.leftAt = run.outside + Now() - run.leftAt, nil end
    Changed()
end

-- Con el primer bicho que se ve al entrar: otra copia cierra la partida abierta
local function CheckCopy(zone)
    if not zone then return end
    lastZone = zone
    local run = Active()
    if run and run.instance == inside and not run.zone and not doubt then run.zone = zone end
    if not checkCopy then return end
    checkCopy = false
    if not (run and run.instance == inside and run.zone) then return end
    if run.zone ~= zone then
        Close(run)
        doubt = false
        Changed()
    elseif doubt then
        Resolve(true)
    end
end

local function AddKill(npcID, spawn, zone)
    if doubt then Resolve(false) end -- sin GUID que diga que es la misma copia
    local run = Active()
    if not run then run = StartRun(zone) end
    if not run then return end
    run.zone = run.zone or zone
    local key = npcID .. ":" .. tostring(spawn)
    if run.killed[key] then return end
    run.killed[key] = true
    local now = Now()
    run.first, run.last = run.first or now, now
    local name = names[npcID]
    if BossFor(npcID, name) then return Changed() end -- los jefes van por ns.RunLogBossKilled
    name = name or "?"
    local entry = run.trash[name] or { n = 0, xp = 0 }
    run.trash[name] = entry
    entry.n = entry.n + 1
    run.trashCount = run.trashCount + 1
    lastKill = { entry = entry, at = GetTime() }
    if pendingXP and GetTime() - pendingXP.at <= XP_WINDOW then -- la XP llego antes que el aviso (ya en run.xp)
        entry.xp = entry.xp + pendingXP.amount
    end
    pendingXP = nil
    Changed()
end

-- Lo llama ns.MarkBossKilled con cada jefe nuevo muerto
function ns.RunLogBossKilled(d, boss)
    if not inside then return end
    if doubt then Resolve(false) end
    local run = Active() or StartRun()
    if not run then return end
    if next(run.bosses) == nil then run.key = d.key end -- alas: la del primer jefe
    local now = Now()
    run.bosses[boss.name], run.first, run.last, run.lastBoss = now, run.first or now, now, boss.name
    run.found[boss.name] = true
    rares[boss.name] = nil
    if not run.finished and IsDone(run, d) then run.finished = now end
    Changed()
end

-- ------------------------------------------
-- Raros
-- ------------------------------------------

local function Chime()
    if ns.db.rareChime and PlaySound and SOUNDKIT and SOUNDKIT.MAP_PING then pcall(PlaySound, SOUNDKIT.MAP_PING, "Master") end
end

local function RareFound(boss)
    local active = Active()
    if rares[boss.name] or (active and active.bosses[boss.name]) then return end
    rares[boss.name] = { wait = FIRST_CHIME, nextAt = GetTime() + FIRST_CHIME }
    local run = Active()
    if run then run.found[boss.name] = true end
    -- La tarjeta grande con su sonido (UI/RareAlert.lua); sin ella, el aviso corto de siempre
    if ns.db.rareToast and ns.ShowRareAlert then ns.ShowRareAlert(boss) else Chime() end
    Changed()
end

-- Encontrado vivo y sin atender (brilla y suena)
function ns.RunRareAlive(name)
    local rare = rares[name]
    return rare ~= nil and not rare.ack
end

function ns.RunRareFound(name)
    local run = Active()
    return rares[name] ~= nil or (run ~= nil and run.found[name] == true)
end

function ns.RunAckRare(name)
    if rares[name] then
        rares[name].ack = true
        if ns.HideRareAlert then ns.HideRareAlert(name) end
        Changed()
    end
end

local function ChimeTick()
    for _, rare in pairs(rares) do
        if not rare.ack and GetTime() >= rare.nextAt then
            rare.wait = rare.wait * 2
            rare.nextAt = GetTime() + rare.wait
            return Chime() -- uno por vuelta, aunque haya dos raros
        end
    end
end

-- Lo llama ns.CheckBossUnit con cada unidad que se ve dentro
function ns.RunLogUnit(unit, instance, zone, npcID, spawn, dead)
    if not inside then return end
    -- Sin GUID legible (dentro de la mazmorra suele llegar secreto): al menos los raros, por el
    -- nombre (el ingles o el que da el juego). Sin esto, el raro con placa a la vista no avisaba.
    if not npcID then
        if dead or ns.PlainText(UnitIsFriend("player", unit)) == true or (UnitIsPlayer and ns.PlainText(UnitIsPlayer(unit)) == true) then return end
        local name = ns.PlainText(UnitName(unit))
        local boss = name and BossFor(nil, name)
        if boss and boss.kind == "rare" then return RareFound(boss) end
        -- Tampoco el nombre: el dragon plateado (UnitClassification "rare"/"rareelite") y su
        -- nivel. Si en esta mazmorra solo hay un raro que encaje, es el.
        local class = UnitClassification and ns.PlainText(UnitClassification(unit))
        if class ~= "rare" and class ~= "rareelite" then return end
        local level = ns.PlainText(UnitLevel(unit))
        local match, count = nil, 0
        for _, d in ipairs(ns.DungeonsOf(inside)) do
            for _, b in ipairs(ns.Bosses[d.key] or {}) do
                if b.kind == "rare" and (type(level) ~= "number" or not b.level or b.level == level) then
                    match, count = b, count + 1
                end
            end
        end
        ns.Debug("raro sin GUID: nombre %s, nivel %s, %d candidatos", tostring(name), tostring(level), count)
        if count == 1 then RareFound(match) end
        return
    end
    if instance ~= inside then return end
    CheckCopy(zone)
    if ns.PlainText(UnitIsFriend("player", unit)) == true then return end
    names[npcID] = ns.PlainText(UnitName(unit)) or names[npcID]
    if ns.PlainText(UnitLevel(unit)) == 1 then critters[npcID] = true; return end -- ratas, cucarachas...
    local key = npcID .. ":" .. tostring(spawn)
    -- Muerto y enemigo dentro de tu copia: tuyo (PARTY_KILL y UNIT_DIED pueden no llegar
    -- o llegar secretos, y entonces la partida no empezaba hasta el primer jefe)
    -- Solo con la partida en marcha: un cadaver puesto de adorno no empieza el tiempo
    if dead then
        local run = Active()
        if run and run.first and not doubt then AddKill(npcID, spawn, zone) end
        return
    end
    seen[key] = true
    local boss, d = BossFor(npcID, names[npcID])
    if not boss then return end
    -- Alas que comparten instancia: la del primer jefe que se ve, aunque aun no haya muerto ninguno
    wing = wing or d.key
    local run = Active()
    if run and run.instance == inside and next(run.bosses) == nil and run.key ~= d.key then
        run.key = d.key
        Changed()
    end
    if boss.kind == "rare" then RareFound(boss) end
end

-- ------------------------------------------
-- Botin y tiradas
-- ------------------------------------------

local function ItemIDOf(link)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

local function ItemCount(id)
    local ok, count = pcall(C_Item.GetItemCount, id, true)
    count = ok and ns.PlainText(count)
    return type(count) == "number" and count or 0
end

local function AddLoot(run, link, bossName)
    local id = ItemIDOf(link)
    if not id then return end
    for _, loot in ipairs(run.loot) do
        if loot.id == id and (loot.boss == bossName or not bossName) then return end
    end
    run.loot[#run.loot + 1] = { id = id, link = link, boss = bossName }
end

function ns.RunLootOf(run, bossName)
    local list = {}
    for _, loot in ipairs(run.loot) do
        if loot.boss == bossName then list[#list + 1] = loot end
    end
    return list
end

local function RollLink(rollID)
    if not GetLootRollItemLink then return end
    local ok, link = pcall(GetLootRollItemLink, rollID)
    return ok and ns.PlainText(link) or nil
end

local function OnNeed(rollID, rollType)
    local run = Active()
    if rollType ~= NEED_ROLL or not run then return end
    local link = RollLink(rollID)
    local id = ItemIDOf(link)
    if id then run.needs[#run.needs + 1] = { id = id, link = link, base = ItemCount(id) } end
end
if hooksecurefunc and RollOnLoot then hooksecurefunc("RollOnLoot", OnNeed) end

-- Ganada si ha entrado en las bolsas: no depende del chat, que dentro puede llegar secreto
local function CheckNeeds()
    local run = Active()
    if not run then return end
    local changed = false
    for _, need in ipairs(run.needs) do
        if not need.won and need.base and ItemCount(need.id) > need.base then
            need.won, changed = true, true
        end
    end
    if changed then Changed() end
end

local function LootOpened()
    if GetNumLootItems and GetLootSourceInfo and GetLootSlotLink then
        for slot = 1, GetNumLootItems() do
            local link = ns.PlainText(GetLootSlotLink(slot))
            if type(link) == "string" and (link:find("item:" .. ns.REAL_ITEM .. ":", 1, true)
                or link:find("currency:" .. ns.REAL_CURRENCY, 1, true)) then
                local sources = { GetLootSourceInfo(slot) }
                for i = 1, #sources, 2 do
                    local _, _, npcID = ns.ParseCreatureGUID(sources[i])
                    local boss, d = npcID and BossFor(npcID, names[npcID])
                    if boss then ns.RealRecord(d, boss) end
                end
            end
        end
    end
    local run = Active()
    if not (run and GetNumLootItems and GetLootSourceInfo and GetLootSlotLink) then return end
    for slot = 1, GetNumLootItems() do
        local link = ns.PlainText(GetLootSlotLink(slot))
        local quality = select(5, GetLootSlotInfo(slot))
        if link and type(ns.PlainText(quality)) == "number" and quality >= 2 then
            local sources = { GetLootSourceInfo(slot) } -- guid, cantidad, guid, cantidad...
            for i = 1, #sources, 2 do
                local _, _, npcID = ns.ParseCreatureGUID(sources[i])
                local boss = npcID and BossFor(npcID, names[npcID])
                if boss then AddLoot(run, link, boss.name) end
            end
        end
    end
end

-- "%s recibe botin: %s." -> patron de Lua, en el idioma del cliente
local function Pattern(format)
    return format and "^" .. format:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0"):gsub("%%s", "(.+)") .. "$" or nil
end

-- "Need Roll - %d for %s by %s" -> patron de Lua y que valor va en cada hueco. Otros
-- idiomas los reordenan con "%2$s": order[k] dice que argumento del juego es la captura k.
local function RollPattern(format)
    if type(format) ~= "string" then return end
    local parts, order, i, n = {}, {}, 1, 0
    local function Escape(text) return (text:gsub("[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0")) end
    while true do
        local s, e, pos, kind = format:find("%%(%d*)%$?([sd])", i)
        if not s then break end
        n = n + 1
        parts[#parts + 1] = Escape(format:sub(i, s - 1))
        parts[#parts + 1] = kind == "d" and "(%d+)" or "(.+)"
        order[#order + 1] = tonumber(pos) or n
        i = e + 1
    end
    parts[#parts + 1] = Escape(format:sub(i))
    return "^" .. table.concat(parts) .. "$", order
end
ns.RollPattern = RollPattern

-- Forever pone delante de cada linea del chat de botin una etiqueta que abre el
-- historial ("|HlootHistory:..|h[Botin]|h: ") y los nombres van como enlace de
-- jugador y en el color de su clase: limpios, la linea es la del formato del juego.
-- Los enlaces de objeto se quedan (llevan |H dentro del color y no casan).
function ns.CleanLootLine(message)
    -- El color va dentro del enlace del jugador: primero el color, luego el enlace
    return (message:gsub("|HlootHistory:[^|]*|h.-|h:?%s*", "")
        :gsub("|c%x%x%x%x%x%x%x%x([^|]*)|r", "%1")
        :gsub("|Hplayer:[^|]*|h%[?([^%]|]*)%]?|h", "%1"))
end

-- Capturas de un patron de RollPattern en una linea del chat de botin, o nil. Si no
-- casa entera, otra vez limpia y sin pedir el principio (otra etiqueta delante, que
-- se quita de la primera captura)
function ns.MatchLootLine(pattern, message)
    local caps = { message:match(pattern) }
    if caps[1] then return caps end
    local clean = ns.CleanLootLine(message)
    caps = { clean:match(pattern) }
    if caps[1] then return caps end
    caps = { clean:match((pattern:gsub("^%^", ""))) }
    if not caps[1] then return nil end
    caps[1] = caps[1]:gsub("^%[[^%]|]*%]:?%s*", "")
    return caps
end

-- Formato del juego -> tipo de tirada y posicion de { tirada, objeto, jugador } en sus argumentos
local ROLLS = {
    { "LOOT_ROLL_ROLLED_NEED_ROLE_BONUS", "need", 1, 3, 4 }, -- antes: el general se comeria el bonus en el nombre
    { "LOOT_ROLL_ROLLED_NEED", "need", 1, 2, 3 },
    { "LOOT_ROLL_ROLLED_GREED", "greed", 1, 2, 3 },
    { "LOOT_ROLL_ROLLED_DE", "greed", 1, 2, 3 },
}

-- La tirada de cada jugador, por objeto: run.rolls[itemID] = { { who, roll, kind }, ... }
-- ponytail: por itemID; dos copias del mismo objeto en una partida juntan sus tiradas
local function RollMessage(run, message)
    for _, def in ipairs(ROLLS) do
        local pattern, order = RollPattern(_G[def[1]])
        local caps = pattern and ns.MatchLootLine(pattern, message)
        if caps then
            local args = {}
            for k, v in ipairs(caps) do args[order[k]] = v end
            local roll, id, who = tonumber(args[def[3]]), ItemIDOf(args[def[4]]), args[def[5]]
            if not (roll and id and who) then return true end
            run.rolls = run.rolls or {}
            local list = run.rolls[id] or {}
            run.rolls[id] = list
            for _, r in ipairs(list) do
                if r.who == who and r.roll == roll then return true end
            end
            list[#list + 1] = { who = who, roll = roll, kind = def[2] }
            Changed()
            return true
        end
    end
end

local function LootMessage(message)
    local run = Active()
    message = ns.PlainText(message)
    if not (run and type(message) == "string") then return end
    if RollMessage(run, message) then return end
    local others, own = Pattern(LOOT_ITEM), Pattern(LOOT_ITEM_SELF)
    local who, link
    if others then who, link = unpack(ns.MatchLootLine(others, message) or {}) end
    if not link and own then
        link = (ns.MatchLootLine(own, message) or {})[1]
        who = link and ns.UnitFullName("player")
    end
    local id = ItemIDOf(link)
    if not (id and who) then return end
    for _, loot in ipairs(run.loot) do
        if loot.id == id and not loot.who then
            loot.who = who
            return Changed()
        end
    end
end

-- ------------------------------------------
-- Entrar y salir
-- ------------------------------------------

local function SyncCounters()
    prevXP, prevMax = ns.PlainText(UnitXP("player")), ns.PlainText(UnitXPMax("player"))
    prevMoney = ns.PlainText(GetMoney())
end

local function UpdateZone()
    if not ns.char then return end
    local _, kind, _, _, _, _, _, instanceID = GetInstanceInfo()
    local now = kind == "party" and instanceID or nil
    local run = Active()
    if inside and inside ~= now and run and run.instance == inside then
        -- Muerto (liberar el espiritu) vuelves a la misma copia; vivo, quiza a otra (reinicio)
        run.leftAt, run.leftAlive = Now(), ns.PlainText(UnitIsDeadOrGhost("player")) ~= true
    end
    if now ~= inside then doubt, lastZone = false, nil end
    if now and now ~= inside then
        checkCopy = true
        if run and run.instance == now and (not run.leftAt or Now() - run.leftAt <= ResumeLimit(run)) then
            if run.leftAlive then doubt = true -- el tiempo sigue parado hasta saberlo
            elseif run.leftAt then run.outside, run.leftAt = run.outside + Now() - run.leftAt, nil end
            run.leftAlive = nil
        elseif run then
            Close(run)
        end
    end
    if now ~= inside then preXP, preMoney, pendingXP, wing = 0, 0, nil, nil end
    inside = now
    SyncCounters()
    Changed()
end

-- La X de la ventana con todos los jefes muertos: la partida se cierra nada mas salir, sin
-- esperar RESUME_DONE (dentro no: el siguiente bicho empezaria otra)
function ns.RunCloseFinished()
    local run = Active()
    if run and run.finished then run.closeOnLeave = true end
end

local function ExpireRuns()
    local run = Active()
    if run and run.leftAt and Now() - run.leftAt > ResumeLimit(run) then
        Close(run)
        Changed()
    end
end

local function OnXP()
    local xp, max = ns.PlainText(UnitXP("player")), ns.PlainText(UnitXPMax("player"))
    if not (xp and max and prevXP and prevMax) then return SyncCounters() end
    local gained = xp >= prevXP and xp - prevXP or prevMax - prevXP + xp -- ha subido de nivel
    prevXP, prevMax = xp, max
    if not inside or gained <= 0 or GetTime() < ignoreXPUntil then return end
    local run = Active()
    if not run then
        pendingXP = { amount = gained, at = GetTime() }
        preXP = preXP + gained
        return
    end
    run.xp = run.xp + gained
    if lastKill and GetTime() - lastKill.at <= XP_WINDOW then lastKill.entry.xp = lastKill.entry.xp + gained end
    Changed()
end

local function OnMoney()
    local money = ns.PlainText(GetMoney())
    if not (money and prevMoney) then return SyncCounters() end
    local gained = money - prevMoney
    prevMoney = money
    local run = Active()
    if inside and gained > 0 then
        if not run then preMoney = preMoney + gained; return end
        run.money = run.money + gained
        Changed()
    end
end

local function OnGUID(guid, onlyKnown)
    if not inside then return end
    local instance, zone, npcID, spawn = ns.ParseCreatureGUID(guid)
    if not (npcID and instance == inside) or critters[npcID] then return end
    CheckCopy(zone)
    if not onlyKnown or seen[npcID .. ":" .. tostring(spawn)] or BossFor(npcID, names[npcID]) then
        AddKill(npcID, spawn, zone)
    end
end

-- El primer combate dentro empieza la partida (o el tiempo de una abierta que aun no lo
-- tiene): no depende de leer GUID ni cadaveres, que pueden llegar secretos
local function StartOnCombat()
    if not inside then return end
    if doubt then Resolve(false) end -- tras salir vivo, sin GUID: el primer combate es de otra copia
    local run = Active()
    if run and run.first then return end
    run = run or StartRun()
    if not run then return end
    run.first = Now()
    ns.Debug("partida: empieza con el combate")
    Changed()
end

local HANDLERS = {
    PLAYER_ENTERING_WORLD = UpdateZone,
    ZONE_CHANGED_NEW_AREA = UpdateZone,
    PLAYER_XP_UPDATE = OnXP,
    PLAYER_LEVEL_UP = OnXP,
    PLAYER_MONEY = OnMoney,
    QUEST_TURNED_IN = function() ignoreXPUntil = GetTime() + 1.5 end,
    -- El primer combate dentro empieza la partida: no depende de leer GUID ni cadaveres,
    -- que pueden llegar secretos (entonces no empezaba hasta el primer jefe)
    PLAYER_REGEN_DISABLED = function() StartOnCombat() end,
    PLAYER_DEAD = function()
        local run = Active()
        if inside and run then
            run.deaths = run.deaths + 1
            Changed()
        end
    end,
    GROUP_ROSTER_UPDATE = function()
        UpdateParty(Active())
        Changed()
    end,
    PARTY_KILL = function(_, target) OnGUID(target) end,
    UNIT_DIED = function(guid) OnGUID(guid, true) end, -- solo lo que se ha visto pelear
    LOOT_OPENED = LootOpened,
    START_LOOT_ROLL = function(rollID)
        local run = Active()
        local link = run and RollLink(rollID)
        if link then AddLoot(run, link, run.lastBoss) end
    end,
    CHAT_MSG_LOOT = LootMessage,
    -- "X se ha reiniciado." (fuera de la mazmorra): la partida abierta se cierra ya,
    -- sin esperar al primer bicho de la copia nueva
    CHAT_MSG_SYSTEM = function(message)
        local run = Active()
        message = ns.PlainText(message)
        local reset = Pattern(INSTANCE_RESET_SUCCESS)
        if run and run.leftAt and reset and type(message) == "string" and message:match(reset) then
            Close(run)
            Changed()
        end
    end,
    BAG_UPDATE_DELAYED = CheckNeeds,
    UPDATE_FACTION = function()
        local run = Active()
        if not (run and inside and run.repBase) then return end
        local now = ns.RepSnapshot()
        run.rep = run.rep or {}
        for id, base in pairs(run.repBase) do
            local gain = (now[id] or base) - base
            run.rep[id] = gain > 0 and gain or nil
        end
    end,
}

function ns.RunLogEvent(event, ...) -- tambien para los tests
    if ns.char then HANDLERS[event](...) end
end

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, ...) ns.RunLogEvent(event, ...) end)
for event in pairs(HANDLERS) do pcall(events.RegisterEvent, events, event) end -- un evento que no existe da error

if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(30, function() if ns.char then ExpireRuns() end end)
    C_Timer.NewTicker(1, function()
        ChimeTick()
        -- Por si PLAYER_REGEN_DISABLED no llega
        if ns.char and inside and ns.PlainText(UnitAffectingCombat("player")) == true then StartOnCombat() end
    end)
end
