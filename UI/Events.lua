local _, ns = ...
local L = ns.L
local ALL = "ALL"

-- ------------------------------------------
-- Fechas de cada evento
-- ------------------------------------------

local calendar = {} -- [clave del evento] = { start, finish, title } del calendario del juego

local function Epoch(t)
    return time({ year = t.year, month = t.month, day = t.monthDay or t.day, hour = t.hour or 0, min = t.minute or 0 })
end

local function Parse(text) -- "2026-09-21 10:00"
    local y, m, d, h, mi = text:match("(%d+)-(%d+)-(%d+) (%d+):(%d+)")
    return time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = tonumber(h), min = tonumber(mi) })
end

local byHoliday -- [holidayID del calendario] = evento
local function EventOfHoliday(id)
    if not byHoliday then
        byHoliday = {}
        for _, ev in ipairs(ns.EventList) do
            for _, h in ipairs(ev.holidays or {}) do byHoliday[h] = ev end
        end
    end
    return byHoliday[id]
end

-- Recorre este mes y los dos siguientes del calendario del juego. Para cada evento se queda la
-- primera ventana que aún no ha acabado. Todo con pcall: si no las da, las de los datos, "(aprox.)"
function ns.ScanEventCalendar()
    local C = C_Calendar
    if not (C and C.GetMonthInfo and C.GetNumDayEvents and C.GetDayEvent) then return end
    local now = time()
    for offset = 0, 2 do
        local ok, info = pcall(C.GetMonthInfo, offset)
        for day = 1, ok and info and info.numDays or 0 do
            local okN, n = pcall(C.GetNumDayEvents, offset, day)
            for i = 1, okN and n or 0 do
                local okE, e = pcall(C.GetDayEvent, offset, day, i)
                local ev = okE and e and e.calendarType == "HOLIDAY" and e.startTime and e.endTime
                    and EventOfHoliday(e.eventID)
                if ev then
                    local s, f = Epoch(e.startTime), Epoch(e.endTime)
                    local cur = calendar[ev.key]
                    if f > now and (not cur or cur.finish <= now or s < cur.start) then
                        calendar[ev.key] = { start = s, finish = f, title = ns.PlainText(e.title) }
                    end
                end
            end
        end
    end
end

-- El calendario llega tarde: se pide al abrir la ventana por primera vez
local asked
function ns.AskCalendar()
    if asked then return end
    asked = true
    ns.On("CALENDAR_UPDATE_EVENT_LIST", function() ns.ScanEventCalendar(); ns.RequestRefresh() end)
    if C_Calendar and C_Calendar.OpenCalendar then pcall(C_Calendar.OpenCalendar) end
    ns.ScanEventCalendar()
end

-- Primer domingo del mes (la Feria de la Luna Negra empieza ese dia en Retail)
local function FirstSunday(year, month)
    local first = time({ year = year, month = month, day = 1, hour = 0 })
    local wday = date("*t", first).wday -- 1 = domingo
    return first + ((8 - wday) % 7) * 86400
end

-- start, finish (epoch) de la ventana actual o la proxima, y approx = true si
-- no vienen del calendario del juego
function ns.EventWindow(ev, now)
    now = now or time()
    local c = calendar[ev.key]
    if c and c.finish > now then return c.start, c.finish, false end
    for _, w in ipairs(ev.dates or {}) do
        local s, f = Parse(w[1]), Parse(w[2])
        if f > now then return s, f, true end
    end
    local t = date("*t", now)
    if ev.monthly then
        for k = 0, 1 do
            local month, year = t.month + k, t.year
            if month > 12 then month, year = 1, year + 1 end
            local s = FirstSunday(year, month)
            if s + ev.hours * 3600 > now then return s, s + ev.hours * 3600, true end
        end
    end
    if ev.yearly then
        for k = -1, 1 do -- el del ano pasado puede seguir (Fiesta del Invierno en enero)
            local s = time({ year = t.year + k, month = ev.yearly[1], day = ev.yearly[2], hour = ev.yearly[3] or 10 })
            if s + ev.hours * 3600 > now then return s, s + ev.hours * 3600, true end
        end
    end
end

function ns.EventActive(ev, now)
    now = now or time()
    local s, f = ns.EventWindow(ev, now)
    return s ~= nil and s <= now and now < f
end

-- "19d 16h" / "5h 20m"
function ns.FormatDuration(seconds)
    seconds = math.max(0, math.floor(seconds))
    local d, h, m = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600), math.floor(seconds % 3600 / 60)
    if d > 0 then return L.EV_DAYS_HOURS:format(d, h) end
    return L.EV_HOURS_MINUTES:format(h, m)
end

-- Nombre del evento: el del calendario del juego o el de los datos en el idioma
-- de la ventana (en ingles en los idiomas sin cliente oficial)
function ns.EventName(ev)
    local itemName = ev.item and C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(ev.item)
    if itemName then return itemName end
    local c = calendar[ev.key]
    if c and c.title and c.title ~= "" and ns.UILANG == ns.LOCALE then return c.title end
    return ev.names[ns.UILANG] or ev.names.enUS
end

-- ------------------------------------------
-- Misiones
-- ------------------------------------------

-- Misiones de un evento (o de todos, "ALL") que se ven: la faccion del selector, tu nivel si
-- myLevel y el buscador
function ns.EventQuests(key, myLevel, search)
    local list, faction, level = {}, ns.FactionFilter and ns.FactionFilter(), UnitLevel("player")
    search = search and search ~= "" and search:lower() or nil
    for _, ev in ipairs(ns.EventList) do
        if key == ALL or ev.key == key then
            for _, id in ipairs(ev.quests) do
                local q = ns.Quests[id] or {}
                if ns.MatchesFaction(q, faction) and not (myLevel and q.minLevel and q.minLevel > level)
                    and (not search or ns.QuestTitle(id):lower():find(search, 1, true)) then
                    list[#list + 1] = id
                end
            end
        end
    end
    table.sort(list, function(a, b)
        local qa, qb = ns.Quests[a] or {}, ns.Quests[b] or {}
        if (qa.minLevel or 0) ~= (qb.minLevel or 0) then return (qa.minLevel or 0) < (qb.minLevel or 0) end
        -- Mismo nivel: en el orden de su cadena (1/5, 2/5...); las sueltas, delante
        local function Step(q, id)
            for i, c in ipairs(q.chain or {}) do if c == id then return i end end
            return 0
        end
        local sa, sb = Step(qa, a), Step(qb, b)
        if sa ~= sb then return sa < sb end
        return a < b
    end)
    return list
end

-- Hechas / total de un evento para tu faccion
function ns.EventProgress(key)
    local list, done = ns.EventQuests(key), 0
    for _, id in ipairs(list) do
        if ns.QuestStatus(id) == ns.STATUS_COMPLETED then done = done + 1 end
    end
    return done, #list
end
