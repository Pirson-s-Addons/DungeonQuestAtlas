local _, ns = ...
local L, K = ns.L, ns.Kit
local unpack = unpack or table.unpack

-- ==========================================
-- MISIONES: la lista por grupos, la hoja y la sección (el libro abierto)
-- ==========================================
-- Los grupos dicen qué puedes hacer con cada una: entregarla, recogerla, terminarla... Cada cadena es una fila,
-- la del paso en el que vas; sus pasos están en la hoja.

-- "Azshara 41.8, 38.8" o "dentro de Las Minas de la Muerte"
local function Where(place, d)
    if not place then return "" end
    if place.mapID then
        return ns.ZoneName(place.mapID) .. " " .. ns.FormatCoords(place) .. (place.under and " · " .. L.UNDERGROUND or "")
    end
    if place.itemID and not place.inside then return "" end
    return place.inside and d and L.INSIDE:format(ns.DungeonName(d)) or L.PLACE_UNKNOWN
end

local function ZoneOfPlace(list)
    for _, p in ipairs(list) do if p.mapID then return ns.ZoneName(p.mapID) end end
end

-- ------------------------------------------
-- La lista
-- ------------------------------------------
local ORDER = { "ready", "pick", "log", "inside", "again", "later", "done", "never", "Alliance", "Horde" }
local TITLE = { ready = "TRIP_READY", pick = "GROUP_PICK", log = "GROUP_LOG", inside = "GROUP_INSIDE", later = "GROUP_LATER",
    done = "GROUP_DONE", again = "GROUP_AGAIN", never = "GROUP_NEVER", Alliance = "BOSS_ALLIANCE_ONLY", Horde = "BOSS_HORDE_ONLY" }

-- Grupo de una misión, el paso que toca hacer y su estado
function ns.QuestGroup(id, d)
    local q, status, reason = ns.Quests[id] or {}, ns.QuestStatus(id)
    if status == ns.STATUS_COMPLETED then return "done", id, status end
    if not ns.MatchesFaction(q, UnitFactionGroup("player")) then return q.faction, id, status end
    if status == ns.STATUS_READY then return "ready", id, status end
    if status == ns.STATUS_IN_LOG then return "log", id, status end
    if not ns.IsForMe(q) or ns.IsQuestLost(id) then return "never", id, status, reason end
    local step, now = ns.NextStepOf(id)
    if not step then return "later", id, status, reason end
    if now ~= ns.STATUS_AVAILABLE then return "log", step, now end -- llevas un paso anterior
    if q.repeatable then return "again", step, now end
    return ns.QuestPickup(step, d or ns.DungeonOfQuest(step)) == "inside" and "inside" or "pick", step, now
end

-- Estado de un paso de un requisito de acceso: hasta hacer el que toca (next), los demás no se pueden coger
function ns.StepStatus(id, next)
    local status = ns.QuestStatus(id)
    return next and id ~= next and status == ns.STATUS_AVAILABLE and ns.STATUS_BLOCKED or status
end

-- opts: d (mazmorra de la lista: no se repite en cada fila), selected, open(id), only = { grupo = true }, near (primero
-- las de un nivel más parecido al tuyo)
-- Devuelve las filas, los pasos de cada cadena y la primera misión
function ns.QuestRows(ids, opts)
    local faction = ns.FactionFilter()
    local list, chains = ns.CollapseChains(ids, faction)
    local groups = {}
    for _, id in ipairs(list) do
        local group, step, status, reason = ns.QuestGroup(id, opts.d)
        if not opts.only or opts.only[group] then
            local q, chain = ns.Quests[id] or {}, chains[id]
            local sub, d = {}, ns.DungeonOfQuest(id)
            if not opts.d and d then sub[1] = ns.DungeonName(d) else sub[1] = L.COL_LEVEL:format(ns.QuestLevel(q, id) or 0) end
            if group == "pick" then sub[#sub + 1] = ZoneOfPlace(ns.QuestPlaces(step, "starts"))
            elseif group == "ready" then
                local zone = ZoneOfPlace(ns.QuestPlaces(step, "ends"))
                sub[#sub + 1] = zone and L.TURN_IN_AT:format(zone)
            elseif reason then sub[#sub + 1] = reason end
            groups[group] = groups[group] or {}
            table.insert(groups[group], ns.SetChain({ near = math.abs((ns.QuestLevel(q, id) or 0) - UnitLevel("player")), kind = "quest", key = "q" .. id, id = id, status = status, title = ns.QuestTitle(id),
                sub = table.concat(sub, " · "), open = opts.open, tip = true, d = opts.d,
                on = opts.selected ~= nil and (id == opts.selected or tContains(chain or {}, opts.selected)) }, chain))
        end
    end
    local rows, first = {}, nil
    if ns.db.hideCompleted then groups.done = nil end
    for _, key in ipairs(ORDER) do
        if groups[key] then
            if opts.near and key ~= "done" then
                table.sort(groups[key], function(a, b) if a.near ~= b.near then return a.near < b.near end return a.id < b.id end)
            end
            rows[#rows + 1] = { kind = "group", key = "g" .. key, text = L[TITLE[key]], count = #groups[key], urgent = key == "ready" }
            for _, row in ipairs(groups[key]) do rows[#rows + 1] = row; first = first or row.id end
        end
    end
    return rows, chains, first
end

-- Al pasar el ratón: lo que no cabe en la fila
function ns.QuestTooltip(owner, row)
    local id = row.id
    local q, status, reason = ns.Quests[id] or {}, ns.QuestStatus(id)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(ns.QuestTitle(id), 1, 0.82, 0)
    GameTooltip:AddLine(ns.STATUS_COLOR[status] .. L["STATUS_" .. status] .. (reason and ": " .. reason or "") .. "|r")
    if q.minLevel then GameTooltip:AddLine(L.REQUIRES_LEVEL:format(q.minLevel), 1, 1, 1) end
    if q.classes then GameTooltip:AddLine(L.CLASS_ONLY:format(ns.ClassNames(q, true)), 1, 1, 1) end
    local d = row.d or ns.DungeonOfQuest(id)
    local kind, name = ns.QuestPickup(id, d)
    if kind and name ~= "" then GameTooltip:AddLine((kind == "inside" and L.PICKUP_INSIDE or L.PICKUP_OUTSIDE):format(name), 1, 1, 1) end
    if d and ns.QuestEndsInside(id) then GameTooltip:AddLine(L.TURNIN_INSIDE:format(ns.DungeonName(d)), 1, 1, 1) end
    GameTooltip:Show()
end

-- ------------------------------------------
-- La hoja
-- ------------------------------------------
local STATUS_HUE = { COMPLETED = "green", READY = "yellow", AVAILABLE = "yellow", IN_LOG = "link", BLOCKED = "red" }

-- Aviso propio de la misión, con los nombres del juego en sus %s ("quest:ID", "item:ID") y los números tal cual
local function Warning(q)
    local args = {}
    for _, a in ipairs(q.warnArgs or {}) do
        local kind, id = tostring(a):match("^(%a+):(%d+)$")
        id = tonumber(id)
        local name = kind == "quest" and ns.QuestTitle(id) or kind == "item" and ns.ItemInfo(id).name
        args[#args + 1] = name or id and "#" .. id or a
    end
    return #args > 0 and L[q.warn]:format(unpack(args)) or L[q.warn]
end

-- "La amenaza Legashi", con las que valen lo mismo detrás ("A / B")
local function StepTitle(id, steps)
    local label = ns.QuestTitle(id)
    for _, other in ipairs(ns.Quests[id] and ns.Quests[id].alt or {}) do
        local title = ns.QuestTitle(other)
        if not tContains(steps, other) and not label:find(title, 1, true)
            and ns.MatchesFaction(ns.Quests[other] or {}, ns.FactionFilter()) then label = label .. " / " .. title end
    end
    return label
end

-- "A / B", sin repetir las que se llaman igual. Si valen muchas (uno de los 38 libros de la biblioteca), dos y "..."
local function Titles(ids)
    local list = {}
    for _, id in ipairs(ids) do
        local title = #list < 3 and ns.QuestTitle(id)
        if title and not tContains(list, title) then list[#list + 1] = title end
    end
    if list[3] and #ids > 3 then list[3] = "..." end
    return table.concat(list, " / ")
end

-- Quién la da o la recoge, con su cara, para Kinds.pair
local function Person(label, list, d, id, act)
    local place = list[1]
    for _, p in ipairs(list) do if p.mapID then place = p break end end
    if not place then return end
    local name = ns.PlaceName(place)
    if place.inside then d = ns.InsideOf(place, id, act, d) end
    if place.itemID then
        local drop, boss = ns.BossDrop(place.itemID)
        local by = ns.Places[place.from]
        return { L.QUEST_ITEM_START, name, boss or by and ns.PlaceName(by) or place.mapID and ns.ZoneName(place.mapID) or Where(place, d),
            drop and function() ns.ShowBoss(drop.d, drop.boss) end or (place.mapID or d) and function() ns.TakeMe(id, act) end or nil, nil, ns.ItemInfo(place.itemID).icon,
            place.mapID and ns.FormatCoords(place) }
    end
    local where = place.mapID and ns.ZoneName(place.mapID) .. (place.under and " · " .. L.UNDERGROUND or "") or Where(place, d)
    if #list > 1 then where = where .. " (+" .. #list - 1 .. ")" end
    local can = place.mapID or d and (ns.Entrance(d) or ns.DungeonMaps(d))
    return { label, name, where, can and function() ns.TakeMe(id, act) end or nil, ns.DisplayOf(place.npcID),
        not place.npcID and "Interface\\Icons\\INV_Misc_Note_01" or nil, place.mapID and ns.FormatCoords(place) }
end

local function AddRewards(rows, q, id)
    local mine = DungeonQuestAtlasCollectorDB.quests[id]
    local paying = ns.RewardQuest(id)
    local choice, given = paying.choice or mine and mine.rewards or {}, paying.rewards or {}
    local xp, money = ns.QuestXP(q, id), ns.QuestMoney(q, id)
    local paid = {}
    if xp and xp > 0 then paid[1] = "|TInterface\\Icons\\XP_Icon:18:18:0:0:64:64:5:59:5:59|t " .. ns.XPText(xp) end
    if money and money > 0 then paid[#paid + 1] = ns.FormatRunMoney(money) end
    local coin = q.currency and C_CurrencyInfo.GetCurrencyInfo(q.currency[1])
    if coin then paid[#paid + 1] = ("|T%s:18:18:0:0:64:64:5:59:5:59|t %s x%d"):format(coin.iconFileID, coin.name, q.currency[2]) end
    if #paid == 0 and #choice == 0 and #given == 0 and not q.repGain and not q.rewardSpell then return end
    rows[#rows + 1] = { kind = "group", text = L.REWARD }
    if #paid > 0 then rows[#rows + 1] = { kind = "text", size = 14, text = table.concat(paid, "      "), top = 3, bottom = 9 } end
    if q.repGain then
        local data = C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(q.repGain[1])
        rows[#rows + 1] = { kind = "text", text = L.REP_GAIN:format(ns.Num(q.repGain[2]), data and data.name or ns.FactionName(q.repGain[1])) }
    end
    -- El hechizo que enseña (la montura de clase)
    local spell = q.rewardSpell and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(q.rewardSpell)
    if spell then
        rows[#rows + 1] = { kind = "text", size = 14, text = ("|T%s:22:22:0:0:64:64:5:59:5:59|t  %s"):format(tostring(C_Spell.GetSpellTexture(q.rewardSpell)), spell), bottom = 10 }
    end
    local function Items(list)
        for i = 1, #list, 2 do
            local two = { { list[i], q.counts and q.counts[list[i]] } }
            if list[i + 1] then two[2] = { list[i + 1], q.counts and q.counts[list[i + 1]] } end
            rows[#rows + 1] = { kind = "rewards", items = two }
        end
    end
    if q.prize then rows[#rows + 1] = { kind = "text", color = "dim", text = L.REWARD_NEXT:format(ns.QuestTitle(q.prize)) } end
    if #choice > 1 then rows[#rows + 1] = { kind = "text", color = "dim", text = L.REWARD_CHOICE:format(#choice) } end
    Items(choice)
    if #choice > 0 and #given > 0 then rows[#rows + 1] = { kind = "text", color = "dim", top = 3, text = L.ALSO_RECEIVE } end
    Items(given)
end

-- d: la mazmorra o banda desde la que se mira; path: los pasos de su fila; open(id): abrir otro paso
function ns.QuestSheet(id, d, path, open)
    local q, status, reason = ns.Quests[id] or {}, ns.QuestStatus(id)
    local rows = { { kind = "text", text = ns.QuestTitle(id), size = 21, face = "title", top = 12, bottom = 5 } }
    local home = d and tContains(d.quests or {}, id) and d or ns.DungeonOfQuest(id)
    local level = ns.QuestLevel(q, id)
    local meta = { K.X(STATUS_HUE[status], L["STATUS_" .. status] .. (reason and ": " .. reason or "")) }
    if level then meta[2] = q.minLevel and q.minLevel < level and L.QUEST_LEVELS:format(level, q.minLevel) or L.COL_LEVEL:format(level) end
    if q.faction == "Alliance" then meta[#meta + 1] = L.FACTION_ALLIANCE elseif q.faction == "Horde" then meta[#meta + 1] = L.FACTION_HORDE end
    if q.classes then meta[#meta + 1] = L.CLASS_ONLY:format(ns.ClassNames(q, false)) end
    if home then meta[#meta + 1] = ns.DungeonName(home) end
    rows[2] = { kind = "text", text = table.concat(meta, " · "), color = "dim", bottom = 10 }
    local steps = path or ns.NumberSteps(type(q.chain) == "table" and q.chain or {})
    if #steps > 1 and steps.step then
        local last = steps[#steps]
        local over = ns.IsQuestDone(last) -- hecho el último, está acabada aunque el juego no te cuente alguno de antes
        local at = over and steps.total or steps.step
        rows[3] = { kind = "saga", step = over and at + 1 or at, total = steps.total,
            text = last ~= id and L.STEP_OF:format(at, steps.total, ns.QuestTitle(last)) or L.TRIP_STEP:format(at, steps.total) }
    end

    local missing = status == ns.STATUS_BLOCKED and ns.MissingSteps(q) or {}
    if missing[1] then
        rows[#rows + 1] = { kind = "warn", text = L.CHAIN_REQUIRES:format(Titles(missing[1]) .. (missing[2] and " (+" .. #missing - 1 .. ")" or "")) }
    end
    if q.breadcrumb then rows[#rows + 1] = { kind = "text", color = "dim", text = L.BREADCRUMB_NOTE } end
    if q.warn then rows[#rows + 1] = { kind = "warn", text = Warning(q) } end
    local rep, enough = ns.RepRequirement(q)
    if rep then rows[#rows + 1] = { kind = "text", text = K.X(enough and "green" or "red", rep) } end

    -- Llevándola, el progreso de cada objetivo, del juego
    if C_QuestLog.GetLogIndexForQuestID(id) and C_QuestLog.GetQuestObjectives then
        for _, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
            local line = ns.PlainText(o.text)
            if line and line ~= "" then
                rows[#rows + 1] = { kind = "text", size = 13, color = o.finished and "green" or "text", bottom = 5,
                    text = (o.finished and K.Mark("check", 14) or "–") .. " " .. line }
            end
        end
    end
    local objective = ns.QuestObjective(id)
    if objective then rows[#rows + 1] = { kind = "text", size = 13, text = objective, bottom = 10 } end

    -- Lo que pide y quién lo suelta
    for _, n in ipairs(q.need or {}) do
        local item, count = n[1], n[2] or 1
        local info, place = ns.ItemInfo(item), ns.ItemPlaces[item]
        local drop, boss = ns.BossDrop(item)
        local name = (info.name or L.LOADING) .. (count > 1 and " x" .. count or "")
        local from, go
        if place then
            from = Where(place)
            go = function() ns.LeadTo(place, info.name or "", "item") end
        elseif drop then
            from = boss
            go = function() ns.ShowBoss(drop.d, drop.boss) end
        end
        local tail = from and " · " .. (drop and not place and ns.BossesOf(drop.d)[drop.boss].kind ~= "trash" and L.DROPPED_BY or "%s"):format("\1") or ""
        rows[#rows + 1] = { kind = "need", id = item, open = go, plain = name .. tail:gsub("\1", from or ""),
            text = name .. tail:gsub("\1", from and (K.X("link", from):gsub("%%", "%%%%")) or "") }
    end
    if q.cost then rows[#rows + 1] = { kind = "text", size = 13, text = L.PVP_COST:format(ns.FormatRunMoney(q.cost)), top = 4, bottom = 10 } end
    for _, item in ipairs(q.provided or {}) do
        local id2 = type(item) == "table" and item[1] or item
        local text = L.PROVIDED .. ": " .. (ns.ItemInfo(id2).name or L.LOADING)
        rows[#rows + 1] = { kind = "need", id = id2, plain = text, text = text }
    end

    local giver, taker = Person(L.QUEST_GIVER, ns.QuestPlaces(id, "starts"), home, id, "start"), Person(L.QUEST_TAKER, ns.QuestPlaces(id, "ends"), home, id, "end")
    if giver and taker and giver[1] == L.QUEST_GIVER and giver[2] == taker[2] and giver[3] == taker[3] then -- la misma persona: una placa
        if status == ns.STATUS_IN_LOG or status == ns.STATUS_READY then giver = taker end
        giver[1], taker = L.QUEST_BOTH, nil
    end
    if giver or taker then rows[#rows + 1] = { kind = "pair", a = giver or taker, b = giver and taker } end
    AddRewards(rows, q, id)

    if #steps > 1 then
        rows[#rows + 1] = { kind = "group", text = steps.step and L.CHAIN:format(steps.step, steps.total) or L.CHAIN_PART }
        rows[#rows + 1] = { kind = "gap", height0 = 4 }
        ns.StepRows(rows, steps, function(step)
            return { n = steps.number[step] or not ns.IsBreadcrumb(step) and 1 or nil, title = StepTitle(step, steps), status = ns.StepStatus(step, steps.next),
                optional = ns.IsBreadcrumb(step), on = step == id, open = open }
        end)
    end

    local text = ns.QuestText(id)
    rows[#rows + 1] = { kind = "group", text = L.DESCRIPTION }
    rows[#rows + 1] = { kind = "text", size = 13, text = text.desc or L.NO_TEXT, color = text.desc and "text" or "dim", top = 2, bottom = 12 }
    local shareable = ns.QuestShareable(id)
    if shareable ~= nil then rows[#rows + 1] = { kind = "text", color = "dim", text = shareable and L.SHAREABLE or L.NOT_SHAREABLE } end
    rows[#rows + 1] = { kind = "buttons", list = {
        { L.WOWHEAD, function() ns.ShowCopyDialog(ns.QuestTitle(id), ns.WowheadURL(id)) end, nil, L.WOWHEAD_TOOLTIP },
        { L.BUG_REPORT, function() ns.ShowBugReport(id) end, nil, L.BUG_REPORT_TOOLTIP } } }
    return rows
end

-- Lo que puedes hacer con ella ahora: texto y función del botón principal
function ns.QuestAction(id, d)
    local step, status = ns.NextStepOf(id)
    if status == ns.STATUS_COMPLETED or not ns.CanTake(id) then return end
    if status == ns.STATUS_READY then return L.TAKE_TURN_IN, function() ns.TakeMe(id) end end
    local home = d or ns.DungeonOfQuest(step or id)
    if status == ns.STATUS_IN_LOG then
        if home and ns.DungeonMaps(home) then
            local floor = ns.QuestSpotFloor(home, step, "loot") or ns.QuestSpotFloor(home, step, "use") or ns.QuestSpotFloor(home, step, "explore")
            return L.VIEW_ON_MAP, function()
                ns.Go("dungeon", { key = home.key, raid = home.size and true or nil, tab = "map", mapQuest = floor and step or nil, floor = floor })
            end
        end
        return L.TAKE_TURN_IN, function() ns.TakeMe(id) end
    end
    if status == ns.STATUS_AVAILABLE then return L.TAKE_PICK, function() ns.TakeMe(id) end end
    if ns.QuestPlaces(id, "starts")[1] then return L.VIEW_ON_MAP, function() ns.TakeMe(id, "start") end end
end

-- ------------------------------------------
-- Lista y hoja juntas (sección Misiones y ficha de mazmorra o banda)
-- ------------------------------------------
-- view:Set(filas, chains, id, d, nueva)
function ns.QuestView(host)
    local v = CreateFrame("Frame", nil, host)
    local left, right
    v.list, v.sheet, left, right = K.Split(v, ns.NewKinds())
    v.sheet:SetPoint("BOTTOMRIGHT", -2, 50)
    v.bar = CreateFrame("Frame", nil, right)
    v.bar:SetPoint("BOTTOMLEFT", 0, 4)
    v.bar:SetPoint("BOTTOMRIGHT", -4, 4)
    v.bar:SetHeight(40)
    local top = K.Rule(v.bar)
    top:SetPoint("TOPLEFT")
    top:SetPoint("TOPRIGHT")
    v.main = K.Button(v.bar, "red", nil, function() if v.run then v.run() end end)
    v.main:SetHeight(30)
    v.main:SetPoint("LEFT", 0, -2)
    v.share = K.Button(v.bar, nil, L.SHARE, function()
        local index = C_QuestLog.GetLogIndexForQuestID(v.id)
        if index and QuestLogPushQuest then QuestLogPushQuest(index) end
    end)
    v.share:SetMotionScriptsWhileDisabled(true) -- el tooltip explica por qué está apagado
    K.Tip(v.share, L.SHARE_TOOLTIP)
    -- En grupo, todas las de esta mazmorra que llevas, de una en una: el juego no las acepta de golpe
    local sending = false
    v.all = K.Button(v.bar, nil, nil, function(self)
        for i, id in ipairs(self.ids) do
            C_Timer.After((i - 1) * 1.2, function()
                local index = C_QuestLog.GetLogIndexForQuestID(id)
                if index and IsInGroup() then QuestLogPushQuest(index) end
            end)
        end
        sending = true
        self:SetEnabled(false)
        C_Timer.After(#self.ids * 1.2, function() sending = false; ns.RefreshUI() end)
    end)
    K.Tip(v.all, L.SHARE_ALL_TOOLTIP)
    v.link = K.Button(v.bar, nil, L.LINK_IN_CHAT, function() ns.LinkQuest(v.id) end)
    -- Con cualquier clic, el juego le quita el foco al chat y, si la caja está vacía, la cierra antes de que el botón se entere.
    -- Solo con el ratón encima: tocar esa lista en los demás clics contaminaría el cierre del chat
    EventRegistry:RegisterCallback("UI.QueryStickyFocusFrames", function(link, request)
        if link:IsVisible() and link:IsMouseOver() then request:AddFrame(link) end
    end, v.link)
    v.empty = K.Text(left, 13, "dim")
    v.empty:SetPoint("TOPLEFT", 10, -20)
    v.empty:SetWidth(370)

    function v:Set(rows, chains, id, d, fresh)
        self.empty:SetShown(#rows == 0)
        self.empty:SetText(L.NO_QUESTS)
        self.list:SetRows(rows, true)
        if fresh and id then self.list:Reveal("q" .. id) end
        self.sheet:SetShown(id ~= nil)
        self.bar:SetShown(id ~= nil)
        if not id then return end
        local path
        for row, steps in pairs(chains or {}) do if row == id or tContains(steps, id) then path = steps end end
        self.sheet:SetRows(ns.QuestSheet(id, d, path, function(step) ns.Change({ qid = step }) end), self.id == id)
        self.id = id
        local label, run = ns.QuestAction(id, d)
        self.run = run
        self.main:SetShown(label ~= nil)
        if label then self.main:SetLabel(label) end
        local x = label and self.main:GetWidth() + 8 or 0
        local function CanShare(quest)
            return IsInGroup() and C_QuestLog.GetLogIndexForQuestID(quest) and C_QuestLog.IsPushableQuest and C_QuestLog.IsPushableQuest(quest) and true or false
        end
        local logged = C_QuestLog.GetLogIndexForQuestID(id) ~= nil
        self.share:SetShown(logged)
        if logged then
            self.share:SetPoint("LEFT", x, -2)
            self.share:SetEnabled(CanShare(id))
            x = x + self.share:GetWidth() + 8
        end
        local ids = {}
        for _, quest in ipairs(d and d.quests or {}) do if CanShare(quest) then ids[#ids + 1] = quest end end
        self.all:SetShown(#ids > 1)
        if #ids > 1 then
            self.all.ids = ids
            self.all:SetLabel(L.SHARE_ALL:format(#ids))
            self.all:SetEnabled(not sending)
            self.all:SetPoint("LEFT", x, -2)
            x = x + self.all:GetWidth() + 8
        end
        self.link:SetPoint("LEFT", x, -2)
        self.link:SetShown(x + self.link:GetWidth() <= self.bar:GetWidth()) -- en idiomas largos no cabe: Mayús+clic hace lo mismo
    end
    return v
end

-- ------------------------------------------
-- Sección Misiones
-- ------------------------------------------

-- "Todas": las que ahora mismo son para ti
local function Now()
    local ids, seen = {}, {}
    local function Add(id) if not seen[id] then seen[id] = true; ids[#ids + 1] = id end end
    for id, q in pairs(ns.Quests) do
        local s = ns.QuestStatus(id)
        if (s == ns.STATUS_READY or s == ns.STATUS_IN_LOG) and ns.MatchesFaction(q, ns.FactionFilter()) then Add(id) end
    end
    for _, d in ipairs(ns.Dungeons) do
        if ns.DungeonGroup(d) == "now" and not ns.IsDungeonHidden(d) then
            for _, id in ipairs(ns.DungeonQuests(d, ns.FactionFilter(), true)) do Add(id) end
        end
    end
    for _, id in ipairs(ns.ClassQuestList(ns.FactionFilter())) do
        if ns.QuestStatus(id) == ns.STATUS_AVAILABLE and not ns.IsBreadcrumb(id) then Add(id) end
    end
    table.sort(ids)
    return ids, { ready = true, log = true, pick = true, inside = true }
end

local function DungeonIDs()
    local ids, seen = {}, {}
    for _, d in ipairs(ns.Dungeons) do
        for _, id in ipairs(ns.DungeonQuests(d, ns.FactionFilter())) do
            if not seen[id] then seen[id] = true; ids[#ids + 1] = id end
        end
    end
    return ids
end

-- Eventos: cada uno es un grupo que se abre; los que están en marcha, abiertos
local folded = {}
local function EventRows(opts)
    local rows, chains, first = {}, {}, nil
    local list = {}
    for i, ev in ipairs(ns.EventList) do
        local start, finish, approx = ns.EventWindow(ev)
        list[i] = { ev = ev, active = ns.EventActive(ev), start = start or 1e12, finish = finish, approx = approx, i = i }
    end
    table.sort(list, function(a, b)
        if (a.ev.item ~= nil) ~= (b.ev.item ~= nil) then return b.ev.item ~= nil end -- cadenas especiales, al final
        if a.active ~= b.active then return a.active end
        if a.start ~= b.start then return a.start < b.start end
        return a.i < b.i
    end)
    for _, e in ipairs(list) do
        local key = e.ev.key
        local ids = ns.EventQuests(key)
        local has = opts.selected and tContains(ids, opts.selected)
        if folded[key] == nil then folded[key] = not (e.active or e.ev.item) end
        if has and opts.fresh then folded[key] = false end
        local done, total = ns.EventProgress(key)
        local when = e.ev.item and "" or not e.finish and "" or (e.active and L.EV_ENDS_IN:format(ns.FormatDuration(e.finish - time()))
            or L.EV_STARTS_IN:format(ns.FormatDuration(e.start - time()))) .. (e.approx and " " .. L.EV_APPROX or "")
        rows[#rows + 1] = { kind = "fold", key = "e" .. key, text = ns.EventName(e.ev), count = L.N_OF_M:format(done, total), sub = when,
            closed = folded[key], urgent = e.active, toggle = function() folded[key] = not folded[key]; ns.RefreshUI() end }
        if not folded[key] then
            local more, steps, one = ns.QuestRows(ids, opts)
            for _, r in ipairs(more) do rows[#rows + 1] = r; r.key = r.key .. key end
            for id, path in pairs(steps) do chains[id] = path end
            first = first or one
        end
    end
    return rows, chains, first
end

ns.Pages.quests = { section = "quests", marks = function(s)
    local ready = #ns.ReadyQuests()
    return { { "all", L.QUESTS_ALL, "QuestLog", ready > 0 and ready or nil }, { "dungeon", L.QUESTS_DUNGEON, "GroupFinder" },
        { "class", L.QUESTS_CLASS, "Interface\\Icons\\ClassIcon_" .. (select(2, UnitClass("player")) or "WARRIOR") }, { "events", L.QUESTS_EVENTS, "ToyBox" } }, s.tab or "all"
end, pick = function(key) ns.Change({ tab = key, qid = ns.NONE }) end, create = function(host)
    local page = { frame = CreateFrame("Frame", nil, host) }
    local view = ns.QuestView(page.frame)
    view:SetAllPoints()
    page.view = view
    function page:Set(s, fresh)
        local tab = s.tab or "all"
        local open = function(id) ns.Change({ qid = id }) end
        local rows, chains, first, only, ids
        if tab == "events" then
            rows, chains, first = EventRows({ selected = s.qid, open = open, fresh = fresh })
            if not s.qid and first then rows, chains = EventRows({ selected = first, open = open }) end
        else
            if tab == "class" then ids = ns.ClassQuestList(ns.FactionFilter())
            elseif tab == "dungeon" then ids = DungeonIDs()
            else ids, only = Now() end
            -- La elegida, aunque no sea de esta lista (viene de un enlace)
            local opts = { selected = s.qid, open = open, only = only, near = true }
            rows, chains, first = ns.QuestRows(ids, opts)
            if not s.qid and first then opts.selected = first; rows, chains = ns.QuestRows(ids, opts) end
        end
        view:Set(rows, chains, s.qid or first, nil, fresh)
    end
    return page
end }
