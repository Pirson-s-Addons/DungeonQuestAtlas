local _, ns = ...
local L = ns.L

-- ==========================================
-- HISTORIAL DE PARTIDAS
-- ==========================================
-- Las partidas de este personaje (Core/RunLog.lua) para Personaje > Tus partidas (UI/ExtraPages.lua): las filas del
-- detalle de una, las estadísticas de todas y el tooltip de cada fila (botín del jefe, tiradas).

local function Header(text) return { header = text } end

local function Plain(link) return type(link) == "string" and (link:match("%[(.-)%]") or link) or "" end

function ns.RunBossCount(run, d)
    local total, killed = 0, 0
    for _, boss in ipairs(d and ns.RunBosses(d) or {}) do
        if boss.kind == nil then
            total = total + 1
            if run.bosses[boss.name] then killed = killed + 1 end
        end
    end
    return killed, total
end

function ns.RunDetailRows(run)
    local d = ns.DungeonByKey[run.key]
    local rows = {
        { left = L.RUN_TIME, right = ns.FormatRunTime(ns.RunDuration(run)) .. (run.closed and "" or ("  (" .. L.RUN_IN_PROGRESS .. ")")) },
        { left = L.RUN_DEATHS, right = tostring(run.deaths) },
        { left = L.RUN_TRASH, right = tostring(run.trashCount) },
        { left = L.RUN_XP, right = tostring(run.xp) },
        { left = L.RUN_GOLD, right = ns.FormatRunMoney(run.money) },
    }
    if run.outside > 0 then rows[#rows + 1] = { left = L.RUN_OUTSIDE, right = ns.FormatRunTime(run.outside) } end
    -- Reputacion ganada (Core/RunLog.lua: UPDATE_FACTION), de mas a menos, nombre del juego
    local reps = {}
    for id, gain in pairs(run.rep or {}) do
        local ok, data = pcall(function() return C_Reputation.GetFactionDataByID(id) end)
        local name = ok and data and ns.PlainText(data.name)
        reps[#reps + 1] = { name = type(name) == "string" and name or ("#" .. id), gain = gain }
    end
    table.sort(reps, function(a, b) return a.gain > b.gain end)
    for _, r in ipairs(reps) do
        rows[#rows + 1] = { left = L.RUN_REP:format(r.name), right = "+" .. r.gain }
    end

    local party = {}
    for name in pairs(run.party) do party[#party + 1] = name end
    table.sort(party)
    if #party > 0 then
        rows[#rows + 1] = Header(L.RUN_GROUP)
        for _, name in ipairs(party) do rows[#rows + 1] = { left = name, class = run.party[name] } end
    end

    if d then
        rows[#rows + 1] = Header(L.RUN_BOSSES)
        for _, boss in ipairs(ns.RunBosses(d)) do
            local killedAt = run.bosses[boss.name]
            local status = killedAt and ns.FormatRunTime(math.max(0, killedAt - (run.first or killedAt)))
                or ((boss.kind == "rare" and not run.found[boss.name]) and L.RUN_NOT_FOUND or L.RUN_NOT_KILLED)
            rows[#rows + 1] = { boss = boss, dungeon = d, killed = killedAt ~= nil, left = ns.BossName(boss, d),
                right = status, loot = ns.RunLootOf(run, boss.name) }
        end
    end

    if #run.needs > 0 then
        rows[#rows + 1] = Header(L.RUN_NEED)
        for _, need in ipairs(run.needs) do
            rows[#rows + 1] = { left = Plain(need.link), link = need.link, itemID = need.id,
                right = need.won and L.RUN_WON or L.RUN_NOT_WON, dim = not need.won,
                rolls = run.rolls and run.rolls[need.id], up = run.upgrades and run.upgrades[need.id] }
        end
    end

    local trash = {}
    for name, entry in pairs(run.trash) do trash[#trash + 1] = { name = name, entry = entry } end
    table.sort(trash, function(a, b)
        if a.entry.n ~= b.entry.n then return a.entry.n > b.entry.n end
        return a.name < b.name
    end)
    if #trash > 0 then
        rows[#rows + 1] = Header(L.RUN_TRASH)
        for _, t in ipairs(trash) do
            rows[#rows + 1] = { left = t.name .. "  x" .. t.entry.n, right = t.entry.xp > 0 and (t.entry.xp .. " XP") or "" }
        end
    end
    return rows
end

-- Estadisticas de todas las partidas: totales y el mejor tiempo de cada mazmorra (solo las
-- terminadas cuentan para el mejor tiempo)
function ns.RunStats(runs)
    local t = { runs = #runs, done = 0, time = 0, deaths = 0, trash = 0, xp = 0, money = 0, best = {} }
    for _, run in ipairs(runs) do
        local dur = ns.RunDuration(run)
        t.time, t.deaths, t.trash = t.time + dur, t.deaths + (run.deaths or 0), t.trash + (run.trashCount or 0)
        t.xp, t.money = t.xp + (run.xp or 0), t.money + (run.money or 0)
        local b = t.best[run.key] or { n = 0 }
        b.n = b.n + 1
        if run.finished then
            t.done = t.done + 1
            if not b.time or dur < b.time then b.time = dur end
        end
        t.best[run.key] = b
    end
    return t
end

function ns.RunStatsRows()
    local t = ns.RunStats(ns.char.runLog)
    local rows = {
        Header(L.RUN_STATS_TOTAL),
        { left = L.RUN_STATS_RUNS, right = L.RUN_STATS_RUNS_VALUE:format(t.runs, t.done) },
        { left = L.RUN_TIME, right = ns.FormatRunTime(t.time) },
        { left = L.RUN_DEATHS, right = tostring(t.deaths) },
        { left = L.RUN_TRASH, right = tostring(t.trash) },
        { left = L.RUN_XP, right = tostring(t.xp) },
        { left = L.RUN_GOLD, right = ns.FormatRunMoney(t.money) },
        Header(L.RUN_BEST),
    }
    local keys = {}
    for key in pairs(t.best) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b)
        local da, db = ns.DungeonByKey[a], ns.DungeonByKey[b]
        if da and db and da.minLevel ~= db.minLevel then return da.minLevel < db.minLevel end
        return a < b
    end)
    for _, key in ipairs(keys) do
        local d, b = ns.DungeonByKey[key], t.best[key]
        rows[#rows + 1] = { left = (d and ns.DungeonName(d) or key) .. "  x" .. b.n,
            right = b.time and ns.FormatRunTime(b.time) or L.RUN_NOT_FINISHED, dim = b.time == nil }
    end
    return rows
end

function ns.RunRowTooltip(self, item)
    if item.boss then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(item.left, 1, 0.82, 0)
        if #item.loot == 0 then GameTooltip:AddLine(L.RUN_NO_LOOT, 0.6, 0.6, 0.6) end
        for _, loot in ipairs(item.loot) do GameTooltip:AddDoubleLine(loot.link, loot.who or "", 1, 1, 1, 0.8, 0.8, 0.8) end
        GameTooltip:Show()
    elseif item.link and not ns.BROKEN_TOOLTIP[item.itemID] then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetHyperlink(item.link)
        -- Lo que saco cada uno, de mayor a menor (la Necesidad gana a la Codicia)
        if item.rolls and #item.rolls > 0 then
            local list = {}
            for _, r in ipairs(item.rolls) do list[#list + 1] = r end
            table.sort(list, function(a, b)
                if a.kind ~= b.kind then return a.kind == "need" end
                return a.roll > b.roll
            end)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L.RUN_ROLLS, 1, 0.82, 0)
            for _, r in ipairs(list) do
                GameTooltip:AddDoubleLine(r.who, (r.kind == "need" and L.RUN_ROLL_NEED or L.RUN_ROLL_GREED):format(r.roll),
                    1, 1, 1, 0.8, 0.8, 0.8)
                -- Necesidad sin que le mejorase, mientras a otro si (Core/RollHistory.lua)
                local others = r.kind == "need" and ns.NeedWithoutUpgrade(item.up, r.who)
                if others then GameTooltip:AddLine("   " .. L.UP_NEED_NOT_UPGRADE:format(others), 1, 0.5, 0.25, true) end
            end
        end
        GameTooltip:Show()
    end
end

function ns.RunDate(run)
    return date("%d/%m %H:%M", run.started)
end

function ns.DeleteRun(run)
    for i, entry in ipairs(ns.char.runLog) do
        if entry == run then
            table.remove(ns.char.runLog, i)
            break
        end
    end
    ns.RefreshUI()
end
StaticPopupDialogs.DUNGEONQUESTATLAS_DELETE_RUN = {
    text = "%s", button1 = YES, button2 = NO, timeout = 0, whileDead = true, hideOnEscape = true,
    OnAccept = function(_, run) ns.DeleteRun(run) end,
}

-- Core/RunLog.lua avisa con cada cambio; /dqa runs y la ventana de la partida lo abren
function ns.RefreshRunHistory() if ns.State() and ns.State().p == "character" then ns.RefreshUI() end end
function ns.ToggleRunHistory() ns.Go("character", { tab = "runs" }) end
