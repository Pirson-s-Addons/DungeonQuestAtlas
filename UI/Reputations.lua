local _, ns = ...
local L, K = ns.L, ns.Kit
local unpack = unpack or table.unpack

-- ==========================================
-- PERSONAJE > REPUTACIONES
-- ==========================================
-- Todas las de Forever (Data/Reputations.lua). A la izquierda, por grupo, con tus favoritas arriba y las que aún no
-- conoces recogidas al final; a la derecha, la elegida: por qué nivel vas, dónde está su intendente, qué vende en
-- cada nivel y las misiones que la suben (una fila por cadena), con las cuentas y los reinicios.

local ICON = "Interface\\Icons\\Achievement_Reputation_01"
-- Grupos, en el orden de la lista (f.group en Data/Reputations.lua)
local GROUPS = { "new", "cities", "goblin", "raid", "pvp", "world" }
local GROUP_LABEL = { new = "REP_GROUP_NEW", cities = "REP_GROUP_CITIES", goblin = "REP_GROUP_GOBLIN",
    raid = "REP_GROUP_RAID", pvp = "REP_GROUP_PVP", world = "REP_GROUP_WORLD" }
-- Orden de las misiones en la ficha: lo que puedes hacer ya, primero
local STATUS_RANK = { READY = 1, IN_LOG = 2, AVAILABLE = 3, BLOCKED = 4, COMPLETED = 5 }

-- Icono de la facción: el primero de f.icons que tenga el cliente
local function FactionIcon(f)
    for _, name in ipairs(f.icons or {}) do
        local file = "Interface\\Icons\\" .. name
        if not GetFileIDFromPath or GetFileIDFromPath(file) then return file end
    end
    return ICON
end

function ns.IsFavoriteFaction(id)
    return ns.db ~= nil and ns.db.favoriteFactions[id] == true
end

-- Lo que el juego sabe de una faccion: nombre, nivel (reaction 1-8) y progreso
-- dentro del nivel. nil si no la conoce (sin descubrir). Retail 11+ tiene
-- C_Reputation.GetFactionDataByID; los clientes antiguos, GetFactionInfoByID.
function ns.FactionStanding(id)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, data = pcall(C_Reputation.GetFactionDataByID, id)
        if ok and type(data) == "table" and data.name and data.name ~= "" then
            return { name = data.name, reaction = data.reaction,
                value = (data.currentStanding or 0) - (data.currentReactionThreshold or 0),
                max = (data.nextReactionThreshold or 0) - (data.currentReactionThreshold or 0) }
        end
    end
    if GetFactionInfoByID then
        local ok, name, _, reaction, barMin, barMax, barValue = pcall(GetFactionInfoByID, id)
        if ok and name and name ~= "" then
            return { name = name, reaction = reaction, value = (barValue or 0) - (barMin or 0),
                max = (barMax or 0) - (barMin or 0) }
        end
    end
end

local function Standing(n) return _G["FACTION_STANDING_LABEL" .. n] or tostring(n) end

-- Segundos hasta el reinicio diario o semanal del juego (nil si el cliente no lo da)
local function ResetIn(fn)
    local api = C_DateAndTime and C_DateAndTime[fn]
    if not api then return nil end
    local ok, left = pcall(api)
    left = ok and tonumber(ns.PlainText(left)) or nil
    return left and left > 0 and left or nil
end

-- Mision de una ficha que puede hacer tu faccion (q[4]: "A", "H" o false)
local function ForMySide(q)
    local side = UnitFactionGroup and UnitFactionGroup("player")
    return not q[4] or (q[4] == "A") == (side == "Alliance")
end

-- Estado de una mision de la ficha; las repetibles nunca quedan hechas. Muchas no son del atlas y no se sabe lo que piden:
-- esas, solo si las llevas o las has hecho
local function RepQuestStatus(q)
    local status, reason = ns.QuestStatus(q[1])
    if q[5] and status == ns.STATUS_COMPLETED then status = ns.STATUS_AVAILABLE end
    if status == ns.STATUS_AVAILABLE and not ns.Quests[q[1]] then return nil end
    return status, reason
end

-- Misiones de la ficha para tu faccion, en orden: lo que puedes hacer ya (listas,
-- en el registro, disponibles), luego las bloqueadas y al final las hechas; por nivel
function ns.RepQuests(f)
    local list, rank = {}, {}
    for _, q in ipairs(f.quests or {}) do
        if ForMySide(q) then
            list[#list + 1] = q
            rank[q] = STATUS_RANK[RepQuestStatus(q)] or 4
        end
    end
    table.sort(list, function(a, b)
        if rank[a] ~= rank[b] then return rank[a] < rank[b] end
        if (a[3] or 0) ~= (b[3] or 0) then return (a[3] or 0) < (b[3] or 0) end
        return a[1] < b[1]
    end)
    return list
end

-- Cuentas de la ficha: misiones de una vez que te quedan y cuanta reputacion dan
function ns.RepQuestsLeft(f)
    local left, amount = 0, 0
    for _, q in ipairs(f.quests or {}) do
        if ForMySide(q) and not q[5] and not ns.IsQuestDone(q[1]) then left, amount = left + 1, amount + q[2] end
    end
    return left, amount
end

-- ------------------------------------------
-- La página
-- ------------------------------------------
-- El intendente, con su cara y su sitio: pulsarlo lleva hasta él. También en JcJ (UI/PvP.lua)
function ns.VendorRow(v)
    return { kind = "pair", a = { L.PVP_VENDOR, ns.PlaceName(v), ns.ZoneName(v.mapID) .. " " .. ns.FormatCoords(v),
        function() ns.LeadTo(v, ns.PlaceName(v), "vendor") end, ns.DisplayOf(v.npcID), "Interface\\Icons\\INV_Misc_Bag_10_Blue" } }
end

-- "+150 · Repetible · 12 entregas para Honorable · Los Baldíos"
local function QuestSub(q, chain, need, nextLabel)
    local id, amount, parts = q[1], q[2], {}
    if amount then parts[1] = K.X("good", "+" .. amount) end
    local freq = ns.db.questFrequency and ns.db.questFrequency[id]
    if q[5] then
        parts[#parts + 1] = L.REP_REPEATABLE
        if amount and need and need > 0 and nextLabel then parts[#parts + 1] = L.REP_TURN_INS:format(math.ceil(need / amount), nextLabel) end
    elseif freq == 1 or freq == 2 then
        local left = ResetIn(freq == 1 and "GetSecondsUntilDailyReset" or "GetSecondsUntilWeeklyReset")
        parts[#parts + 1] = freq == 1 and L.REP_DAILY or L.REP_WEEKLY
        if left then parts[#parts + 1] = L.REP_RESETS_IN:format(ns.FormatCountdown(left)) end
    end
    if q[3] and q[3] > 0 then parts[#parts + 1] = L.COL_LEVEL:format(q[3]) end
    if chain and chain.step then parts[#parts + 1] = L.CHAIN_SHORT:format(chain.step, chain.total) end
    local place = ns.Quests[id] and ns.QuestPlaces(id, "starts")[1]
    if place and place.mapID then parts[#parts + 1] = ns.ZoneName(place.mapID) end
    return table.concat(parts, " · ")
end

local function Sheet(f)
    local s = ns.FactionStanding(f.id)
    local reaction, meta = s and s.reaction or 0, {}
    if f.side then meta[1] = f.side == "Alliance" and L.FACTION_ALLIANCE or L.FACTION_HORDE end
    if f.zone then meta[#meta + 1] = f.mapID and ns.ZoneName(f.mapID) or f.zone end
    for _, r in ipairs(ns.Raids) do if r.key == f.raid then meta[#meta + 1] = ns.DungeonName(r) end end
    local d = f.dungeon and ns.DungeonByKey[f.dungeon]
    if d then meta[#meta + 1] = ns.DungeonName(d) end
    local rows = {
        { kind = "text", size = 21, face = "title", top = 10, bottom = 5, text = s and s.name or f.name },
        { kind = "text", color = "dim", bottom = 9, text = #meta > 0 and table.concat(meta, " · ") or L[GROUP_LABEL[f.group]] },
    }
    local nextLabel = s and s.max > 0 and _G["FACTION_STANDING_LABEL" .. (reaction + 1)]
    if s then
        local text = Standing(reaction)
        if s.max > 0 then text = text .. "  " .. K.X("soft", L.N_OF_M:format(s.value, s.max)) end
        rows[#rows + 1] = { kind = "bar", value = s.max > 0 and s.value / s.max or 1, text = text, color = reaction >= 5 and "good" or "gold" }
        if s.max > 0 and nextLabel then rows[#rows + 1] = { kind = "text", color = "dim", center = true, bottom = 8, text = L.TRIP_REP_LEFT:format(s.max - s.value, nextLabel) } end
    else
        rows[#rows + 1] = { kind = "text", color = "orange", text = L.JOURNEY_LOCKED }
    end
    local v, fav = f.vendor, ns.IsFavoriteFaction(f.id)
    if v then rows[#rows + 1] = ns.VendorRow(v) end
    rows[#rows + 1] = { kind = "buttons", list = { { fav and L.FAV_OFF or L.FAV_ON, function() ns.db.favoriteFactions[f.id] = not fav or nil; ns.RefreshUI() end } } }
    if f.rewards and not f.items then rows[#rows + 1] = { kind = "text", color = "dim", top = 4, text = L.JOURNEY_REWARDS:format(f.rewards) } end
    for level = 4, 8 do
        local items = f.items and f.items[level]
        if items then
            rows[#rows + 1] = { kind = "shead", text = Standing(level), count = reaction >= level and K.Mark("check", 16, 15) or nil }
            for i = 1, #items, 2 do rows[#rows + 1] = { kind = "rewards", items = { { items[i] }, items[i + 1] and { items[i + 1] } or nil } } end
        end
    end
    local quests = ns.RepQuests(f)
    if #quests > 0 then
        rows[#rows + 1] = { kind = "shead", text = L.TAB_QUESTS, count = #quests }
        rows[#rows + 1] = { kind = "text", color = "dim", bottom = 4, text = L.REP_GRIND:format(ns.RepQuestsLeft(f)) }
        local daily, weekly = ResetIn("GetSecondsUntilDailyReset"), ResetIn("GetSecondsUntilWeeklyReset")
        if daily and weekly then rows[#rows + 1] = { kind = "text", color = "dim", text = L.REP_RESETS:format(ns.FormatCountdown(daily), ns.FormatCountdown(weekly)) } end
        local byID, ids = {}, {}
        for i, q in ipairs(quests) do byID[q[1]], ids[i] = q, q[1] end
        local list, chains = ns.CollapseChains(ids, (UnitFactionGroup("player")))
        for _, id in ipairs(list) do
            local q = byID[id] or { id, nil, ns.Quests[id] and ns.Quests[id].level }
            rows[#rows + 1] = { kind = "quest", key = "q" .. id, id = id, status = RepQuestStatus(q), title = ns.QuestTitle(id), tip = ns.Quests[id] ~= nil,
                sub = QuestSub(q, chains[id], s and s.max > 0 and s.max - s.value, nextLabel), open = function()
                    if ns.Quests[id] then ns.ShowQuest(id) else ns.ShowCopyDialog(ns.QuestTitle(id), ns.WowheadURL(id)) end
                end }
        end
    end
    rows[#rows + 1] = { kind = "gap" }
    return rows
end

function ns.CreateReputationsPage(host)
    local p = { frame = CreateFrame("Frame", nil, host) }
    local f = p.frame
    p.list, p.sheet = K.Split(f, ns.Kinds)
    local showLocked
    function p:Set(s, fresh)
        local mine, side, rows, chosen, locked = UnitFactionGroup("player"), ns.FactionFilter(), {}, nil, {}
        local groups = { fav = {} }
        for _, g in ipairs(GROUPS) do groups[g] = {} end
        for _, r in ipairs(ns.Reputations) do
            if not side or not r.side or r.side == side then
                local st = ns.FactionStanding(r.id)
                local list = ns.IsFavoriteFaction(r.id) and groups.fav or (not st or (r.side and r.side ~= mine)) and locked or groups[r.group]
                list[#list + 1] = { r, st }
                if r.id == s.faction then chosen = r end
            end
        end
        local function Add(list)
            for _, e in ipairs(list) do
                local r, st = e[1], e[2]
                chosen = chosen or r
                rows[#rows + 1] = { kind = "thing", key = r.id, icon = FactionIcon(r), off = not st, title = st and st.name or r.name, on = r == chosen, star = ns.IsFavoriteFaction(r.id),
                    sub = st and Standing(st.reaction) .. (st.max > 0 and " · " .. L.N_OF_M:format(st.value, st.max) or "") or L.JOURNEY_LOCKED, open = function() ns.Change({ faction = r.id }) end }
            end
        end
        for i, g in ipairs({ "fav", unpack(GROUPS) }) do
            if #groups[g] > 0 then
                rows[#rows + 1] = { kind = "group", text = i == 1 and L.REP_FAVORITES or L[GROUP_LABEL[g]], count = #groups[g] }
                Add(groups[g])
            end
        end
        if #locked > 0 then
            for _, e in ipairs(locked) do if e[1] == chosen then showLocked = true end end
            local open = showLocked or chosen == nil
            rows[#rows + 1] = { kind = "fold", text = L.REP_UNKNOWN, count = #locked, closed = not open, toggle = function() showLocked = not showLocked; ns.RefreshUI() end }
            if open then Add(locked) end
        end
        self.list:SetRows(rows, true)
        if fresh and chosen then self.list:Reveal(chosen.id) end
        self.sheet:SetRows(chosen and Sheet(chosen) or {}, chosen == self.chosen)
        self.chosen = chosen
    end
    return p
end
