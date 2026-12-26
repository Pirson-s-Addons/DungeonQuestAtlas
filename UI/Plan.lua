local _, ns = ...
local L, K = ns.L, ns.Kit

-- ==========================================
-- QUÉ TE TOCA HACER
-- ==========================================
-- De los estados de las misiones salen la ruta de cuatro paradas (recoge, viaja, derrota, entrega), el
-- botón rojo y los avisos de la barra lateral. Siempre para tu personaje: el selector de facción solo
-- cambia lo que se lista.

-- Lo mismo se pregunta varias veces en cada refresco: vale mientras dura ese cuadro
local cache, stamp = {}, nil
local function Cached(key, fn)
    local now = GetTime()
    if stamp ~= now then cache, stamp = {}, now end
    if cache[key] == nil then cache[key] = fn() end
    return cache[key]
end

local function ByLevel(a, b)
    local la, lb = (ns.Quests[a] or {}).level or 0, (ns.Quests[b] or {}).level or 0
    if la ~= lb then return la < lb end
    return a < b
end

-- Todas las que llevas terminadas y sin entregar
function ns.ReadyQuests()
    return Cached("ready", function()
        local list = {}
        for id in pairs(ns.Quests) do
            if C_QuestLog.GetLogIndexForQuestID(id) and ns.QuestStatus(id) == ns.STATUS_READY then list[#list + 1] = id end
        end
        table.sort(list, ByLevel)
        return list
    end)
end

-- "now" (puedes entrar y aún da experiencia), "later" (te faltan niveles) o "past" (superada)
function ns.DungeonGroup(d)
    local level = UnitLevel("player")
    return d.minLevel > level and "later" or d.maxLevel < level and "past" or "now"
end

-- Cómo te queda, con palabra y color (sobre placa oscura)
function ns.DungeonFit(d)
    local level, group = UnitLevel("player"), ns.DungeonGroup(d)
    if group == "later" then return L.FIT_FROM:format(d.minLevel), "soft" end
    if group == "past" then return L.FIT_PAST, "soft" end
    local at = d.maxLevel > d.minLevel and (level - d.minLevel) / (d.maxLevel - d.minLevel) or 1
    if level >= ns.MAX_LEVEL then return L.FIT_YOURS, "gold" end
    if at < 0.25 then return L.FIT_HARD, "warn" end
    if at < 0.8 then return L.FIT_YOURS, "gold" end
    return L.FIT_EASY, "good"
end

-- El paso que toca para hacer una misión: ella misma o, si le faltan pasos de su cadena, el primero que
-- puedes coger o llevas. nil: aún no puedes (nivel, clase...)
function ns.NextStepOf(id)
    local status = ns.QuestStatus(id)
    if status ~= ns.STATUS_BLOCKED then return id, status end
    local q, mine = ns.Quests[id] or {}, UnitFactionGroup("player")
    if not ns.IsForMe(q) or q.unavailable or ns.IsQuestLost(id) then return end
    for _, list in ipairs({ q.prereqs or {}, q.after or {} }) do
        for _, pre in ipairs(list) do
            local pq = ns.Quests[pre] or {}
            if ns.MatchesFaction(pq, mine) and ns.IsForMe(pq) and not ns.IsQuestDone(pre) then
                local s = ns.QuestStatus(pre)
                if s ~= ns.STATUS_BLOCKED then return pre, s end
                return
            end
        end
    end
end

-- Todo lo de una mazmorra o banda para tu personaje:
-- pick (por recoger fuera), inside (se cogen dentro), log, ready, later, done: { { id, step }, ... } por cadena
function ns.Plan(d)
    return Cached(d, function()
        local mine = UnitFactionGroup("player")
        local p = { d = d, pick = {}, inside = {}, log = {}, ready = {}, later = {}, done = {}, chains = nil }
        local rows, chains = ns.CollapseChains(ns.DungeonQuests({ quests = d.quests or {} }, mine), mine)
        p.chains = chains
        for _, id in ipairs(rows) do
            local q = ns.Quests[id] or {}
            if ns.IsForMe(q) and not q.unavailable and not ns.IsQuestLost(id) then
                local step, status = ns.NextStepOf(id)
                local group = "later"
                if status == ns.STATUS_COMPLETED then group = "done"
                elseif status == ns.STATUS_READY then group = "ready"
                elseif status == ns.STATUS_IN_LOG then group = "log"
                elseif status == ns.STATUS_AVAILABLE then group = ns.QuestPickup(step, d) == "inside" and "inside" or "pick" end
                -- Las repetibles no cuentan como pendientes: siempre lo estarían
                if not (q.repeatable and (group == "pick" or group == "inside")) then table.insert(p[group], { id = id, step = step or id }) end
            end
        end
        if d.size then
            local week = ns.RaidWeek(d)
            p.killed, p.bosses = week and week.count or 0, week and week.total or d.bossCount or #(d.bosses or {})
        else
            p.finished, p.total = ns.DungeonProgress(d, mine)
            p.killed, p.bosses = ns.BossKillProgress(d)
            p.xp = ns.PredictXP(d, mine)
        end
        local inside = ns.CurrentDungeon()
        p.here = inside ~= nil and inside == d
        p.stop = p.here and 3 or #p.pick > 0 and 1 or 2
        return p
    end)
end

-- ------------------------------------------
-- Que te lleve
-- ------------------------------------------
-- A quién hay que ir en una misión ahora: "start" (te la da) o "end" (se le entrega)
function ns.QuestTarget(id)
    local step = ns.NextStepOf(id) or id
    local status = ns.QuestStatus(step)
    local act = (status == ns.STATUS_IN_LOG or status == ns.STATUS_READY) and "end" or "start"
    local list = ns.QuestPlaces(step, act == "end" and "ends" or "starts")
    local place = list[1]
    for _, p in ipairs(list) do if p.mapID then place = p break end end -- el primero con coordenadas
    return step, act, place
end

local function DungeonWith(id)
    local d = ns.DungeonOfQuest(id)
    return d and tContains(d.quests, id) and d or nil
end

-- Hay a dónde llevarte: de un par de ancestros del Festival Lunar aún no se sabe el sitio
function ns.CanTake(id)
    local step, _, place = ns.QuestTarget(id)
    return place and (place.mapID or place.dungeon) and true or DungeonWith(step) ~= nil
end

-- "Llévame": la flecha hasta quien la da o la recoge. Si está dentro y tiene sitio en el plano, el plano
function ns.TakeMe(id, act)
    local step, now, place = ns.QuestTarget(id)
    if act and act ~= now then
        step, now = id, act
        place = ns.QuestPlaces(id, act == "end" and "ends" or "starts")[1]
    end
    local d = place and place.inside and ns.InsideOf(place, step, now, DungeonWith(step)) or DungeonWith(step)
    if d and (not place or not place.mapID or place.inside) and ns.ShowQuestOnDungeonMap(d, step, now) then return end
    ns.LeadTo(place, place and ns.PlaceName(place) or ns.QuestTitle(step), now, step, d)
end

-- Varias de una vez: una parada por PNJ, de la más cercana a la más lejana. La flecha va a la última
-- que se añade, así que se ponen al revés
function ns.TakeAll(list, thenEntrance)
    local stops, seen = {}, {}
    for _, e in ipairs(list) do
        local step, act, place = ns.QuestTarget(e.step or e)
        if place and place.mapID and not place.inside then
            local key = place.mapID .. ":" .. place.x .. ":" .. place.y
            if not seen[key] then
                seen[key] = true
                local _, _, far = ns.NavigationVector({ mapID = place.mapID, x = place.x, y = place.y })
                stops[#stops + 1] = { place = place, id = step, act = act, far = far or 1e9 }
            end
        end
    end
    if #stops == 0 then return thenEntrance and ns.GoToEntrance(thenEntrance) end
    table.sort(stops, function(a, b)
        if a.far ~= b.far then return a.far < b.far end
        return a.id < b.id
    end)
    if ns.db.waypointMode ~= "own" then -- el pin del juego y TomTom llevan un punto: el más cercano
        local s = stops[1]
        ns.MarkPlace(s.place, ns.PlaceName(s.place), nil, s.act, s.id)
        ns.RefreshUI()
        return ns.OpenMapAt(s.place.mapID)
    end
    ns.ClearMarkers()
    local entrance = thenEntrance and ns.Entrance(thenEntrance)
    if entrance then ns.AddMarker(entrance, ns.DungeonName(thenEntrance), "entrance") end
    for i = #stops, 1, -1 do
        local s = stops[i]
        ns.AddMarker(s.place, ns.PlaceName(s.place), s.act, s.id)
    end
    ns.RefreshUI()
    ns.OpenMapAt(stops[1].place.mapID)
end

function ns.GoToEntrance(d)
    local entrance = ns.Entrance(d)
    if not entrance then return ns.Print(L.NO_ENTRANCE:format(d.key)) end
    if ns.db.waypointMode == "own" and ns.Route(d) then
        ns.ClearMarkers()
        ns.StartRoute(d)
    else
        ns.SetWaypoint(entrance, ns.DungeonName(d), "entrance")
    end
    ns.RefreshUI()
    ns.OpenMapAt(entrance.mapID)
end

-- El botón rojo de una mazmorra: qué dice y qué hace
function ns.MainAction(d)
    local p = ns.Plan(d)
    if p.here and ns.DungeonMaps(d) then return L.VIEW_MAP, function() ns.ShowDungeonMap(d) end end
    if #p.pick > 0 then
        return #p.pick == 1 and L.ACT_PICK_ONE or L.ACT_PICK:format(#p.pick), function() ns.TakeAll(p.pick, d) end
    end
    if #p.ready > 0 then
        return #p.ready == 1 and L.ACT_TURN_IN_ONE or L.ACT_TURN_IN:format(#p.ready), function() ns.TakeAll(p.ready) end
    end
    return L.ACT_ENTRANCE, function() ns.GoToEntrance(d) end
end

function ns.XPText(n) return L.XP_CHIP:format(ns.Num(n)) end

-- Zona de la entrada
function ns.ZoneOf(d)
    local entrance = ns.Entrance(d)
    local id = entrance and entrance.mapID or d.zoneMapID
    return id and ns.ZoneName(id) or d.zone == "hyjal" and L.RAID_ZONE_HYJAL or ""
end

-- ------------------------------------------
-- Los cuatro pasos de una mazmorra (Inicio y ficha), con los símbolos del juego
-- ------------------------------------------
-- Recoger: qué dice y si está hecho. Si solo te faltan niveles o pasos de antes, ni recogidas ni hechas: más adelante
function ns.PickStep(p)
    if #p.pick > 0 then return L.TO_PICK:format(#p.pick), false end
    if p.total > 0 and p.finished == p.total then return L.ALL_DONE, true end
    if #p.later > 0 and #p.log + #p.ready + #p.inside == 0 then return L.GROUP_LATER, false end
    return L.NOTHING_TO_PICK, true
end

-- ! recoge, el portal, la calavera de los jefes y ? entrega. El que toca, enmarcado en oro; los hechos, con su visto
function K.Route(parent)
    local r = CreateFrame("Frame", nil, parent)
    r:SetHeight(86)
    r.stops = {}
    for i, title in ipairs({ L.ROUTE_1, L.ROUTE_2, L.ROUTE_3, L.ROUTE_4 }) do
        local s = CreateFrame("Frame", nil, r)
        s:SetHeight(86)
        s.now = K.Atlas(s, "common-button-tertiary-depressed-normal-glow", nil, nil, "BACKGROUND")
        s.now:SetPoint("TOPLEFT", -2, 4)
        s.now:SetPoint("BOTTOMRIGHT", 2, -4)
        s.icon = K.Icon(s, ({ "pick", "door", "skull", "give" })[i], 38, 38)
        s.icon:SetPoint("TOP", 0, -4)
        s.check = K.Icon(s, "check", 24, 22, "ARTWORK", 3)
        s.check:SetPoint("CENTER", s.icon, "BOTTOMRIGHT", -3, 5)
        s.title = K.Text(s, 12, "text")
        s.title:SetPoint("TOP", 0, -45)
        s.title:SetSpacing(0)
        s.title:SetMaxLines(2)
        s.title:SetJustifyH("CENTER")
        s.title:SetText(title)
        s.sub = K.Line1(s, 11, "dim")
        s.sub:SetPoint("TOP", s.title, "BOTTOM", 0, -3)
        s.sub:SetJustifyH("CENTER")
        if i < 4 then
            s.arrow = K.Icon(s, "right", 20, 20, "ARTWORK", 2)
            s.arrow:SetPoint("CENTER", s, "TOPRIGHT", 0, -24)
            s.arrow:SetAlpha(0.75)
        end
        r.stops[i] = s
    end
    local function Place(self)
        local w = self:GetWidth() / 4
        for i, s in ipairs(self.stops) do
            s:SetWidth(w)
            s:SetPoint("TOPLEFT", (i - 1) * w, 0)
            s.title:SetWidth(w - 8)
            s.sub:SetWidth(w - 8)
        end
    end
    r:SetScript("OnSizeChanged", Place)
    function r:Set(p)
        local xp = p.xp and p.xp.gained or 0
        local info = {
            { ns.PickStep(p) },
            { ns.ZoneOf(p.d), p.here },
            { L.N_OF_M:format(p.killed, p.bosses), p.bosses > 0 and p.killed >= p.bosses },
            { #p.ready > 0 and L.READY_NOW:format(#p.ready) or xp > 0 and ns.XPText(xp) or L.ALL_DONE, #p.ready == 0 and xp == 0 },
        }
        for i, s in ipairs(self.stops) do
            local now, done = i == p.stop or (i == 4 and #p.ready > 0), info[i][2]
            s.now:SetShown(now)
            s.check:SetShown(done and not now)
            s.icon:SetAlpha(now and 1 or 0.7)
            s.sub:SetText(info[i][1])
            s.title:SetTextColor(K.C(now and "head" or "text"))
        end
        Place(self)
    end
    return r
end
