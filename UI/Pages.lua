local _, ns = ...
local L, K = ns.L, ns.Kit

-- ==========================================
-- PÁGINAS: Inicio, Mazmorras y Bandas
-- ==========================================

-- "Nivel 55–60 · Azshara · Nueva de Forever"
local function Facts(d, short)
    local parts = { d.size and L.RAID_PLAYERS:format(d.size) or L.LEVELS:format(d.minLevel, d.maxLevel) }
    local zone = ns.ZoneOf(d)
    if zone ~= "" then parts[2] = zone end
    if d.isForever and not short then parts[#parts + 1] = L.NEW_IN_FOREVER end
    return table.concat(parts, " · ")
end

-- Orden: con algo que entregar, con algo que recoger, el resto y, al final, las completas; luego, por nivel
local function Rank(d)
    local p = ns.Plan(d)
    if #p.ready > 0 then return 1 end
    if #p.pick + #p.log + #p.inside > 0 then return 2 end
    return p.finished == p.total and 4 or 3 -- también las que no tienen misiones para ti
end
local function ByUse(a, b)
    local ra, rb = Rank(a), Rank(b)
    if ra ~= rb then return ra < rb end
    if a.minLevel ~= b.minLevel then return a.minLevel < b.minLevel end
    return a.key < b.key
end

-- ------------------------------------------
-- Inicio: el tablón de mando de tu facción
-- ------------------------------------------
-- Dos pergaminos clavados: a la izquierda, la mazmorra que te conviene (con flechas se ven las demás de tu nivel) y sus
-- cuatro pasos; a la derecha, lo que tienes a medias y lo de hoy. Cabe entero, sin desplazarse.
local LEFT_W, RIGHT_W, PAPER_H = 566, 312, 440

-- Las de tu nivel y tu facción, la que más te conviene primero. La que abre: en la que estás o la última que miraste, si le
-- queda algo. Con pocos niveles aún no hay ninguna: la primera que te espera
local function HomeDungeons()
    local list, later, mine = {}, nil, UnitFactionGroup("player")
    for _, d in ipairs(ns.Dungeons) do
        if ns.MatchesFaction(d, mine) and not ns.IsDungeonHidden(d) then
            local group = ns.DungeonGroup(d)
            if group == "now" then list[#list + 1] = d elseif group == "later" then later = later or d end
        end
    end
    table.sort(list, ByUse)
    local first, why = ns.CurrentDungeon(), L.HERO_HERE
    if not first then
        local last = ns.char.dungeon and ns.DungeonByKey[ns.char.dungeon]
        if last and not ns.IsDungeonLocked(last) and tContains(list, last) and Rank(last) < 3 then first, why = last, L.HERO_CONTINUE end
    end
    if first then
        for i = #list, 1, -1 do if list[i] == first then table.remove(list, i) end end
        table.insert(list, 1, first)
    end
    if #list == 0 then list[1] = later or ns.Dungeons[1]; why, first = L.GROUP_LATER, later end
    return list, first and why or L.TRIP_RECOMMENDED
end

-- Una fila que se pulsa: icono, título, frase y, a la derecha, un dato o la flecha "Llévame"
local NOTE_H = 48 -- con el aire de debajo
local function CreateNote(parent, w)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 42)
    K.RowSkin(b)
    b.sign = b:CreateTexture(nil, "ARTWORK")
    b.sign:SetSize(26, 26)
    b.sign:SetPoint("CENTER", b, "LEFT", 22, 0)
    b.value = K.Line1(b, 12, "gold")
    b.value:SetPoint("RIGHT", -11, 0)
    b.go = K.IconButton(b, "pin", 26, 26, L.TAKE_ME, function() if b.take then b.take() end end)
    b.go:SetPoint("RIGHT", -7, 0)
    b.title = K.Line1(b, 13, "gold")
    b.title:SetPoint("TOPLEFT", 42, -7)
    b.sub = K.Line1(b, 11, "soft")
    b.sub:SetPoint("TOPLEFT", 42, -24)
    b:SetScript("OnClick", function(self)
        if self.id and ns.LinkQuestOnModifiedClick(self.id) then return end
        K.Click()
        self.run()
    end)
    K.Hook(b, "OnEnter", function(self) if self.id then ns.QuestTooltip(self, { id = self.id }) end end)
    K.Hook(b, "OnLeave", function() GameTooltip:Hide() end)
    -- n: { sign (icono de K.Icon) o icon (textura), title, sub, value, run, take, id }
    function b:Set(n)
        self.id, self.run, self.take = n.id, n.run, n.take
        if n.icon then
            self.sign:SetTexture(n.icon)
            self.sign:SetTexCoord(0.06, 0.94, 0.06, 0.94)
        else
            K.SetIcon(self.sign, n.sign)
        end
        self.sign:SetDesaturated(n.off or false)
        self.value:SetText(n.value or "")
        self.go:SetShown(n.take ~= nil)
        local room = self:GetWidth() - 42 - 12 - (n.take and 30 or n.value and math.ceil(self.value:GetUnboundedStringWidth()) + 6 or 0)
        self.title:SetWidth(room)
        self.sub:SetWidth(room)
        self.title:SetText(n.title)
        self.sub:SetText(n.sub or "")
        self:Show()
    end
    return b
end

-- Lo que llevas a medias: primero lo que está para entregar y luego el siguiente paso de tus cadenas
local function Pending()
    local list = {}
    for _, id in ipairs(ns.ReadyQuests()) do
        local _, _, place = ns.QuestTarget(id)
        local sub = place and ns.PlaceName(place) or ""
        if place and place.mapID then sub = sub .. ", " .. ns.ZoneName(place.mapID) end
        list[#list + 1] = { sign = "give", id = id, title = ns.QuestTitle(id), sub = sub, run = function() ns.ShowQuest(id) end,
            take = ns.QuestAction(id) and function() ns.TakeMe(id) end or nil }
    end
    for _, e in ipairs(ns.JourneyChains()) do
        local id = e.id
        local chain, status, from = ns.Quests[id].chain, ns.QuestStatus(id), ns.Quests[id].minLevel or 0
        local last = type(chain) == "table" and chain[#chain]
        local soon = status == ns.STATUS_BLOCKED and from > UnitLevel("player") -- le faltan niveles: ni rombo ni color
        list[#list + 1] = { sign = status == ns.STATUS_IN_LOG and "chain_give" or "chain_pick", off = status == ns.STATUS_IN_LOG or soon, id = id, title = ns.QuestTitle(id),
            sub = soon and L.FIT_FROM:format(from) or e.step and e.total and (last and last ~= id and L.STEP_OF:format(e.step, e.total, ns.QuestTitle(last)) or L.TRIP_STEP:format(e.step, e.total)) or L.COL_LEVEL:format(e.level),
            run = function() ns.ShowQuest(id) end, take = not soon and ns.QuestAction(id) and function() ns.TakeMe(id) end or nil }
    end
    return list
end

-- Lo de hoy y lo de esta semana
local function Agenda()
    local list, level = {}, UnitLevel("player")
    if level >= 50 then
        local got, total = 0, 0
        for _, d in ipairs(ns.Dungeons) do
            local n, of = ns.RealCount(d)
            got, total = got + n, total + of
        end
        list[1] = { icon = ns.REAL_ICON, title = L.TAB_REALS, value = L.N_OF_M:format(got, total), sub = L.EVERY_DAY, run = function() ns.Go("collection", { tab = "reals" }) end }
    end
    local left = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset and C_DateAndTime.GetSecondsUntilWeeklyReset()
    for _, raid in ipairs(level >= 58 and ns.Raids or {}) do
        local week = ns.RaidWeek(raid)
        if week then
            list[#list + 1] = { sign = "raid", title = ns.DungeonName(raid), value = L.N_OF_M:format(week.count, week.total),
                sub = left and left > 0 and L.RESETS_IN:format(ns.FormatDuration(left)) or L.TAB_RAIDS, run = function() ns.OpenRaid(raid) end }
        end
    end
    for _, ev in ipairs(ns.EventList) do
        if not ev.item and ns.EventActive(ev) then
            local _, finish = ns.EventWindow(ev)
            local done, total = ns.EventProgress(ev.key)
            table.insert(list, 1, { icon = K.TabIcon("QuestLog"), title = ns.EventName(ev), value = L.N_OF_M:format(done, total),
                sub = L.EV_ENDS_IN:format(ns.FormatDuration(finish - time())), run = function() ns.Go("quests", { tab = "events" }) end })
        end
    end
    return list
end

ns.Pages.home = { section = "home", create = function(host)
    local page = { frame = CreateFrame("Frame", nil, host), at = 1 }
    local f = page.frame
    K.Board(f)
    -- El letrero del tablón, con el emblema de tu facción a los lados
    local sign = CreateFrame("Frame", nil, f)
    sign:SetSize(620, 54)
    sign:SetPoint("TOP", 0, -7)
    local kit = "UI-Frame-" .. K.Side() .. "-Title"
    local mid = K.Atlas(sign, "_" .. kit .. "Middle", nil, nil, "BACKGROUND", 0)
    mid:SetHorizTile(true)
    mid:SetPoint("TOPLEFT", 50, 0)
    mid:SetPoint("BOTTOMRIGHT", -50, 0)
    for i, side in ipairs({ "Left", "Right" }) do
        local t = K.Atlas(sign, kit .. side, 128, 54, "BACKGROUND", 1)
        t:SetPoint(side:upper())
        local crest = K.Atlas(sign, K.Side() .. "Emblem", 62, 62, "ARTWORK")
        crest:SetPoint("CENTER", sign, side:upper(), i == 1 and -8 or 8, 0)
    end
    page.greet = K.Line1(sign, 22, "gold", "title")
    page.greet:SetPoint("CENTER", 0, 1)
    page.sign = sign

    -- Izquierda: la mazmorra
    local left = K.Parchment(f, LEFT_W, PAPER_H, true)
    page.left = left
    local pic = K.Picture(left, LEFT_W - 76, 168)
    pic:SetPoint("TOP", 0, -36)
    page.pic = pic
    page.why = K.Ribbon(left, 230)
    page.why:SetPoint("CENTER", pic, "TOP", 0, -2)
    page.why:SetFrameLevel(left:GetFrameLevel() + 8)
    for i, dir in ipairs({ -1, 1 }) do
        local b = CreateFrame("Button", nil, left)
        b:SetSize(40, 40)
        b:SetFrameLevel(left:GetFrameLevel() + 8)
        b:SetPoint("CENTER", pic, i == 1 and "LEFT" or "RIGHT", 0, -8)
        local path = "Interface\\Buttons\\UI-SpellbookIcon-" .. (i == 1 and "Prev" or "Next") .. "Page-"
        b:SetNormalTexture(path .. "Up")
        b:SetPushedTexture(path .. "Down")
        b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        b:SetScript("OnClick", function() K.Page(); page.at = (page.at - 1 + dir) % #page.list + 1; ns.RefreshUI() end)
        K.Tip(b, i == 1 and L.PREV_DUNGEON or L.NEXT_DUNGEON)
        page[i == 1 and "prev" or "next"] = b
    end
    page.count = K.Line1(pic, 12, "white")
    page.count:SetPoint("BOTTOMRIGHT", -10, 9)
    page.up = K.Chip(pic)
    page.up:SetPoint("BOTTOMLEFT", 9, 8)
    page.title = K.Line1(left, 27, "text", "title")
    page.title:SetPoint("TOP", 0, -212)
    page.title:SetWidth(LEFT_W - 70)
    page.title:SetJustifyH("CENTER")
    page.meta = K.Line1(left, 13, "dim")
    page.meta:SetPoint("TOP", 0, -244)
    page.meta:SetWidth(LEFT_W - 70)
    page.meta:SetJustifyH("CENTER")
    local rule = K.Rule(left)
    rule:SetPoint("TOPLEFT", 60, -268)
    rule:SetPoint("TOPRIGHT", -60, -268)
    page.route = K.Route(left)
    page.route:SetPoint("TOPLEFT", 30, -278)
    page.route:SetPoint("TOPRIGHT", -30, -278)
    page.main = K.Button(left, "main", nil, function() page.run() end)
    page.main:SetHeight(40)
    page.open = K.Button(left, nil, L.SEE_DUNGEON, function() ns.OpenDungeon(page.d) end)
    page.open:SetHeight(30)
    local seal = K.Atlas(left, "Quest-" .. K.Side() .. "-WaxSeal", 58, 54, "ARTWORK", 3)
    seal:SetPoint("BOTTOMRIGHT", -30, 24)

    -- Derecha: lo tuyo
    local right = K.Parchment(f, RIGHT_W, PAPER_H, nil, true)
    right:SetPoint("TOPLEFT", left, "TOPRIGHT", 4, 0)
    page.right = right
    local function Head()
        local h = K.Line1(right, 17, "head")
        h:SetWidth(RIGHT_W - 56)
        h:SetJustifyH("CENTER")
        return h
    end
    page.h1, page.h2 = Head(), Head()
    page.none = K.Text(right, 12, "text")
    page.none:SetWidth(RIGHT_W - 70)
    page.more = K.Button(right, nil, L.TAB_QUESTS, function() ns.Go("quests") end)
    page.notes = {}
    local function Note(i)
        page.notes[i] = page.notes[i] or CreateNote(right, RIGHT_W - 48)
        return page.notes[i]
    end

    function page:Set(_, fresh)
        -- Con la barra de la guía abierta hay menos sitio: fuera el letrero
        local short = ns.Target() ~= nil
        sign:SetShown(not short)
        left:SetPoint("TOPLEFT", 14, short and -8 or -62)
        self.greet:SetText(L.GREETING:format(UnitName("player") or ""))
        local list, why = HomeDungeons()
        self.list = list
        if fresh or self.at > #list then self.at = 1 end
        local d = list[self.at]
        self.d = d
        local p = ns.Plan(d)
        pic:SetArt(d)
        self.why:SetText(self.at == 1 and why or L.TRIP_RECOMMENDED)
        self.count:SetText(#list > 1 and L.N_OF_M:format(self.at, #list) or "")
        self.prev:SetShown(#list > 1)
        self.next:SetShown(#list > 1)
        local up = p.xp and p.xp.level > UnitLevel("player")
        self.up:SetShown(p.xp ~= nil)
        if p.xp then self.up:SetText(ns.XPText(p.xp.gained) .. (up and "   " .. K.X("good", L.UP_TO_LEVEL:format(p.xp.level)) or "")) end
        self.title:SetText(ns.DungeonName(d))
        self.meta:SetText(Facts(d))
        self.route:Set(p)
        local label
        label, self.run = ns.MainAction(d)
        self.main:SetLabel(label)
        local total = self.main:GetWidth() + 14 + self.open:GetWidth()
        self.main:SetPoint("LEFT", left, "BOTTOMLEFT", (LEFT_W - total) / 2, 52)
        self.open:SetPoint("LEFT", self.main, "RIGHT", 14, 0)

        local agenda, todo = Agenda(), Pending()
        for i = #agenda, 4, -1 do agenda[i] = nil end
        local y, n = -30, 0
        self.h1:SetText(L.TRIP_STEPS)
        self.h1:SetPoint("TOP", 0, y)
        y = y - 26
        local bottom = #agenda > 0 and 30 + NOTE_H * #agenda or 0
        local free = PAPER_H - 56 - 28 - bottom
        local room = math.floor(free / NOTE_H)
        if #todo > room then room = math.floor((free - 32) / NOTE_H) end -- sitio para el botón de verlas todas
        self.none:SetShown(#todo == 0)
        if #todo == 0 then
            self.none:SetText(L.HOME_NOTHING_TEXT)
            self.none:SetPoint("TOPLEFT", 35, y - 4)
            y = y - self.none:GetStringHeight() - 18
        end
        for i = 1, math.min(#todo, room) do
            n = n + 1
            local b = Note(n)
            b:SetPoint("TOPLEFT", 24, y)
            b:Set(todo[i])
            y = y - NOTE_H
        end
        self.more:SetShown(#todo > room)
        self.more:SetPoint("TOP", 0, y - 3)
        self.h2:SetShown(#agenda > 0)
        self.h2:SetText(L.AGENDA)
        y = -(PAPER_H - 28 - bottom)
        self.h2:SetPoint("TOP", 0, y)
        y = y - 26
        for _, a in ipairs(agenda) do
            n = n + 1
            local b = Note(n)
            b:SetPoint("TOPLEFT", 24, y)
            b:Set(a)
            y = y - NOTE_H
        end
        for i = n + 1, #self.notes do self.notes[i]:Hide() end
    end
    return page
end }

-- ------------------------------------------
-- Mazmorras: la galería de la Guía de aventuras
-- ------------------------------------------
-- La tarjeta: la ilustración original en el marco de la Guía, su nombre y, debajo, niveles y misiones
local EJ = "Interface\\EncounterJournal\\UI-EncounterJournalTextures"
local CARD_H = 154
local function CreateCard(parent)
    local c = CreateFrame("Button", nil, parent)
    c:SetHeight(CARD_H)
    local function Frame(layer, sub, l, r, t, b)
        local x = c:CreateTexture(nil, layer, nil, sub)
        x:SetTexture(EJ)
        x:SetTexCoord(l, r, t, b)
        x:SetAllPoints()
        return x
    end
    Frame("BACKGROUND", 0, 0.00195313, 0.34179688, 0.42871094, 0.52246094)
    c.art = c:CreateTexture(nil, "BORDER")
    c.art:SetPoint("TOPLEFT", 8, -8)
    c.art:SetPoint("BOTTOMRIGHT", -8, 8)
    local shade = K.Fill(c, 1, 1, 1, 1, "BORDER", 1) -- oscura por abajo, para leer el nombre
    shade:SetPoint("BOTTOMLEFT", 8, 8)
    shade:SetPoint("BOTTOMRIGHT", -8, 8)
    shade:SetHeight(84)
    shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.92), CreateColor(0, 0, 0, 0))
    c.glow = Frame("ARTWORK", 0, 0.34570313, 0.68554688, 0.33300781, 0.42675781) -- todo hecho: el marco en oro
    c.glow:SetBlendMode("ADD")
    c.glow:SetVertexColor(1, 0.75, 0.2)
    local over = Frame("HIGHLIGHT", 0, 0.34570313, 0.68554688, 0.33300781, 0.42675781)
    over:SetBlendMode("ADD")
    c.name = K.Line1(c, 18, "gold", "title")
    c.name:SetPoint("BOTTOMLEFT", 17, 32)
    c.name:SetPoint("BOTTOMRIGHT", -17, 32)
    c.level = K.Line1(c, 12, "white")
    c.level:SetPoint("BOTTOMLEFT", 18, 15)
    c.count = K.Line1(c, 12, "white")
    c.count:SetPoint("BOTTOMRIGHT", -17, 15)
    c.mark = K.Icon(c, "pick", 22, 22)
    c.mark:SetPoint("RIGHT", c.count, "LEFT", 1, 1)
    c.xp = K.Chip(c)
    c.xp:SetPoint("TOPLEFT", 14, -14)
    c.new = K.Chip(c)
    c.new:SetText(K.X("brand", L.NEW_TAG))
    c.legacy = K.Icon(c, "legacy", 24, 35) -- cuenta para un desafío de Legado
    c.legacy:SetPoint("TOPRIGHT", -13, -12)
    c.lock = K.Icon(c, "lock", 40, 48, "OVERLAY")
    c.lock:SetPoint("CENTER", 0, 16)
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    c.padAlt = "PAD_HIDE"
    c:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            if ns.IsDungeonLocked(self.d) then
                if IsShiftKeyDown() then ns.MarkDungeonDone(self.d); ns.RefreshUI() end
                return
            end
            ns.char.hiddenDungeons[self.d.key] = not ns.char.hiddenDungeons[self.d.key] or nil
            return ns.RefreshUI()
        end
        K.Page()
        ns.OpenDungeon(self.d)
    end)
    K.Tip(c, function(self) return ns.DungeonTip(self.d) end)
    function c:Set(d)
        self.d = d
        local p, locked = ns.Plan(d), ns.IsDungeonLocked(d)
        K.SetArt(self.art, d, self:GetWidth() - 16, CARD_H - 16)
        self.art:SetDesaturated(locked)
        local v = locked and 0.45 or 1
        self.art:SetVertexColor(v, v, v)
        self.lock:SetShown(locked)
        -- El nombre entero: los largos, en letra algo menor
        local name, size = ns.DungeonName(d), 18
        while size > 13 and K.TextWidth(name, size, "title") > self:GetWidth() - 34 do size = size - 1 end
        self.name:SetFontObject(K.Font("title", size))
        K.Ink(self.name, "gold")
        self.name:SetText(name)
        local fit, hue = ns.DungeonFit(d)
        self.level:SetText(L.LEVELS:format(d.minLevel, d.maxLevel) .. "  " .. K.X(hue, fit))
        local done = p.total > 0 and p.finished == p.total
        self.glow:SetShown(done and not locked)
        local beaten = p.total == 0 and ns.char.unlocked[d.key] -- sin misiones para ti y con el último jefe muerto
        self.mark:SetShown(p.total > 0 or beaten or false)
        K.SetIcon(self.mark, (done or beaten) and "check" or #p.ready > 0 and "give" or "pick")
        self.mark:SetSize((done or beaten) and 15 or 22, (done or beaten) and 15 or 22)
        self.count:SetText(p.total > 0 and L.N_OF_M:format(p.finished, p.total) or "")
        K.Ink(self.count, done and "good" or "white")
        local up = p.xp and p.xp.level > UnitLevel("player")
        self.xp:SetShown(p.xp ~= nil and not locked)
        if p.xp then self.xp:SetText(ns.XPText(p.xp.gained) .. (up and "  " .. K.X("good", L.UP_TO_LEVEL:format(p.xp.level)) or "")) end
        self.new:SetShown(d.isForever or false)
        self.new:ClearAllPoints()
        if self.xp:IsShown() then self.new:SetPoint("TOPLEFT", 14, -36) else self.new:SetPoint("TOPLEFT", 14, -14) end
        local account = ns.db.legacyShield and ns.LegacyAccount()
        local counts = account and account.ach[d.key] ~= nil or false
        self.legacy:SetShown(counts)
        if counts then
            self.legacy:SetDesaturated(not account.done[d.key])
            self.legacy:SetAlpha(account.done[d.key] and 1 or 0.6)
        end
    end
    return c
end

-- Lo que no cabe en la tarjeta: la experiencia con detalle, los reales, el Legado y qué hacen los clics
function ns.DungeonTip(d)
    local lines = { K.X("gold", ns.DungeonName(d)) }
    if ns.IsDungeonLocked(d) then
        lines[2] = ns.LockedHint(d)
        lines[3] = K.X("Q0", L.RPG_MARK_DONE_HINT)
        return table.concat(lines, "\n")
    end
    local p = ns.Plan(d)
    if #p.ready > 0 then lines[#lines + 1] = K.X("gold", L.READY_NOW:format(#p.ready)) end
    if #p.pick > 0 then lines[#lines + 1] = L.TO_PICK:format(#p.pick) end
    if ns.char.unlocked[d.key] then lines[#lines + 1] = K.X("good", L.LAST_BOSS_KILLED) end
    if p.xp then
        local xp, max = UnitXP("player"), UnitXPMax("player")
        lines[#lines + 1] = L.XP_NOW:format(UnitLevel("player"), ns.Num(xp), ns.Num(max), max > 0 and math.floor(xp / max * 100) or 0)
        lines[#lines + 1] = L.XP_QUESTS:format(p.xp.count, ns.Num(p.xp.gained))
        lines[#lines + 1] = L.XP_AFTER:format(ns.FormatPrediction(p.xp))
        local mobs = ns.RunXPAverage(d)
        local with = mobs and ns.PredictXP(d, UnitFactionGroup("player"), mobs)
        if with then lines[#lines + 1] = L.XP_WITH_MOBS:format(ns.Num(mobs), ns.FormatPrediction(with)) end
    end
    local got, reals = ns.RealCount(d)
    if reals > 0 then lines[#lines + 1] = ns.RealName() .. ": " .. L.N_OF_M:format(got, reals) end
    local account = ns.db.legacyShield and ns.LegacyAccount()
    if account and account.ach[d.key] then
        lines[#lines + 1] = account.done[d.key] and L.LEGACY_DONE or L.LEGACY_TODO
        for _, a in ipairs(account.ach[d.key]) do if a.name ~= "" then lines[#lines + 1] = "   " .. L.LEGACY_ACH:format(a.name) end end
    end
    lines[#lines + 1] = K.X("Q0", ns.char.hiddenDungeons[d.key] and L.CARD_UNHIDE_HINT or L.CARD_HIDE_HINT)
    return table.concat(lines, "\n")
end

-- Los grupos son los marcapáginas: a cualquier mazmorra se llega sin bajar por la lista
local closed = {} -- en "Todas", los plegados
local ICON = "Interface\\Icons\\"
local GROUPS = { { "now", "GROUP_NOW", "GroupFinder" }, { "later", "GROUP_LATER", ICON .. "INV_Misc_Spyglass_03" },
    { "past", "GROUP_PAST", "Titles" }, { "hidden", "GROUP_HIDDEN", ICON .. "Ability_Stealth" } }
local function DungeonGroups()
    local groups = { now = {}, later = {}, past = {}, hidden = {} }
    for _, d in ipairs(ns.Dungeons) do
        local p = ns.Plan(d)
        if (not ns.db.onlyForever or d.isForever) and (not ns.db.onlyPending or p.finished < p.total) and ns.MatchesFaction(d, ns.FactionFilter()) then
            table.insert(groups[ns.IsDungeonHidden(d) and "hidden" or ns.DungeonGroup(d)], d)
        end
    end
    return groups
end
local function DungeonMarks(s)
    local groups, list = DungeonGroups(), {}
    for i, g in ipairs(GROUPS) do list[i] = { g[1], L[g[2]], g[3], #groups[g[1]] } end
    if #groups.hidden == 0 then list[4] = nil end
    table.insert(list, 1, { "all", L.KIND_ALL, ICON .. "INV_Misc_Book_11", #groups.now + #groups.later + #groups.past })
    return list, s.tab or #groups.now > 0 and "now" or "all", groups
end

-- Vista de lista: una línea por mazmorra
local COLUMNS = { { 0.32, "TAB_DUNGEONS" }, { 0.2, "COL_LEVELS" }, { 0.12, "TAB_QUESTS" }, { 0.13, "COL_XP" }, { 0.23, "COL_ZONE" } }
local function PlaceColumns(f)
    local x, w = 16, f:GetWidth() - 24
    for i, c in ipairs(COLUMNS) do
        f.cells[i]:SetPoint("LEFT", x, 0)
        f.cells[i]:SetWidth(w * c[1] - 12)
        x = x + w * c[1]
    end
end

local DUNGEONS = ns.NewKinds({
    cards = { h = CARD_H + 12, new = function(f)
        f.cards = {}
        for i = 1, 3 do f.cards[i] = CreateCard(f) end
    end, set = function(f, r)
        local w = (f:GetWidth() - 24) / 3
        for i, c in ipairs(f.cards) do
            local d = r.list[i]
            c:SetShown(d ~= nil)
            if d then
                c:SetWidth(w)
                c:SetPoint("TOPLEFT", (i - 1) * (w + 12), 0)
                c:Set(d)
            end
        end
    end },
    columns = { h = 24, new = function(f)
        f.cells = {}
        for i, c in ipairs(COLUMNS) do f.cells[i] = K.Line1(f, 11, "soft"); f.cells[i]:SetText(L[c[2]]) end
    end, set = PlaceColumns },
    line = { h = 33, gap = 5, button = true, new = function(f)
        K.RowSkin(f)
        f.cells = {}
        for i = 1, #COLUMNS do f.cells[i] = K.Line1(f, i == 1 and 13 or 12, i == 1 and "gold" or "white") end
        f:SetScript("OnClick", function(self) K.Page(); ns.OpenDungeon(self.row.d) end)
        K.Tip(f, function(self) return ns.DungeonTip(self.row.d) end)
    end, set = function(f, r)
        PlaceColumns(f)
        local d, p, fit, hue = r.d, ns.Plan(r.d), ns.DungeonFit(r.d)
        f.cells[1]:SetText((ns.IsDungeonLocked(d) and K.Mark("lock", 12, 14) .. " " or "") .. ns.DungeonName(d))
        f.cells[2]:SetText(d.minLevel .. "–" .. d.maxLevel .. "  " .. K.X(hue, fit))
        f.cells[3]:SetText(p.total > 0 and L.N_OF_M:format(p.finished, p.total) or ns.char.unlocked[d.key] and K.Mark("check", 13, 13) or "–")
        f.cells[4]:SetText(p.xp and ns.XPText(p.xp.gained) or "–")
        f.cells[5]:SetText(ns.ZoneOf(d))
    end },
})

ns.Pages.dungeons = { section = "dungeons", marks = DungeonMarks, create = function(host)
    local page = { frame = CreateFrame("Frame", nil, host) }
    local f = page.frame
    K.Gallery(f)
    local title = K.Line1(f, 24, "gold", "title")
    title:SetPoint("LEFT", f, "TOPLEFT", 24, -26)
    local function Flag(key) return function() return ns.db[key] end, function(on) ns.db[key] = on; ns.RefreshUI() end end
    page.view = K.Segment(f, { { "cards", L.VIEW_CARDS }, { "list", L.VIEW_LIST } }, function() return ns.db.dungeonView end,
        function(v) ns.db.dungeonView = v; ns.RefreshUI() end)
    page.view:SetPoint("RIGHT", f, "TOPRIGHT", -22, -26)
    page.forever = K.Toggle(f, L.KIND_FOREVER, Flag("onlyForever"))
    page.pending = K.Toggle(f, L.WITH_QUESTS, Flag("onlyPending"))
    for _, t in ipairs({ page.forever, page.pending }) do K.Ink(t.label, "gold") end
    page.forever:SetPoint("RIGHT", page.view, "LEFT", -16, 0)
    page.pending:SetPoint("RIGHT", page.forever, "LEFT", -10, 0)
    page.trip = K.Progress(f, 16) -- modo aventura: la barra del viaje
    page.trip:SetPoint("LEFT", title, "RIGHT", 18, -1)
    page.trip:SetWidth(170)
    page.trip:EnableMouse(true)
    K.Tip(page.trip, function()
        local _, _, quests, questTotal, pages, pageTotal = ns.JourneyProgress()
        return table.concat({ K.X("gold", L.RPG_JOURNEY_TITLE), L.RPG_JOURNEY_QUESTS:format(quests, questTotal),
            L.RPG_JOURNEY_PAGES:format(pages, pageTotal), K.X("Q0", L.RPG_JOURNEY_POINTS:format(ns.JOURNEY_POINTS.quest, ns.JOURNEY_POINTS.page)) }, "\n")
    end)
    page.list = K.List(f, DUNGEONS)
    page.list:SetPoint("TOPLEFT", 22, -56)
    page.list:SetPoint("BOTTOMRIGHT", -12, 10)
    function page:Set(s, fresh)
        local marks, tab, groups = DungeonMarks(s)
        for _, m in ipairs(marks) do if m[1] == tab then title:SetText(m[1] == "all" and L.TAB_DUNGEONS or m[2]) end end
        local rpg, points, max = ns.IsRPGMode(), ns.JourneyProgress()
        self.trip:SetShown(rpg)
        self.trip:Set(max > 0 and points / max or 0, "gold", points .. " / " .. max)
        local rows = {}
        for _, g in ipairs(GROUPS) do
            local key, list = g[1], groups[g[1]]
            if #list > 0 and (tab == key or tab == "all" and key ~= "hidden") then
                table.sort(list, key == "now" and ByUse or function(a, b)
                    if a.minLevel ~= b.minLevel then return a.minLevel < b.minLevel end
                    return a.key < b.key
                end)
                local shut = tab == "all" and closed[key] or false
                if tab == "all" then rows[#rows + 1] = { kind = "banner", key = key, text = L[g[2]], count = #list, closed = shut, toggle = function() closed[key] = not shut; ns.RefreshUI() end } end
                if not shut and ns.db.dungeonView == "list" then
                    rows[#rows + 1] = { kind = "columns", key = "c" .. key }
                    for _, d in ipairs(list) do rows[#rows + 1] = { kind = "line", key = d.key, d = d } end
                elseif not shut then
                    for i = 1, #list, 3 do rows[#rows + 1] = { kind = "cards", key = key .. i, list = { list[i], list[i + 1], list[i + 2] } } end
                end
            end
        end
        if #rows == 0 then rows[1] = { kind = "text", text = L.NO_RESULTS, color = "soft", size = 14, top = 24 } end
        rows[#rows + 1] = { kind = "gap" }
        self.pending:Sync()
        self.forever:Sync()
        self.view:Sync()
        self.list:SetRows(rows, not fresh)
    end
    return page
end }

-- ------------------------------------------
-- Bandas: tres carteles en el tablón
-- ------------------------------------------
local ROLE = { TANK = "roleicon-tiny-tank", HEALER = "roleicon-tiny-healer", MELEE = "roleicon-tiny-dps", CASTER = "roleicon-tiny-dps" }
-- El nombre de una clase (o un texto) en su color, solo sobre placa: en papel no se leería
function ns.ClassLabel(c, text, plate)
    local color = plate and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c]
    local name = text or LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c] or c
    return color and color.colorStr and "|c" .. color.colorStr .. name .. "|r" or name
end

-- Desplegable de clase: la tuya, todas o una. key: dónde se recuerda (ns.char[key])
function ns.ClassDropdown(parent, key, width)
    local d = K.Dropdown(parent, width or 150, function(_, root)
        local function Get(v) return (ns.char[key] or "mine") == v end
        local function Set(v) ns.char[key] = v; ns.RefreshUI() end
        root:CreateRadio(L.FOR_MY_CLASS, Get, Set, "mine")
        root:CreateRadio(L.LOOT_CLASS_ALL, Get, Set, "all")
        for _, c in ipairs(ns.LOOT_CLASSES) do root:CreateRadio(ns.ClassLabel(c, nil, true), Get, Set, c) end
    end)
    function d:Sync()
        local v = ns.char[key] or "mine"
        self:SetLabel(v == "mine" and L.FOR_MY_CLASS or v == "all" and L.LOOT_CLASS_ALL or ns.ClassLabel(v, nil, true))
        return v == "mine" and select(2, UnitClass("player")) or v ~= "all" and v or nil -- la clase, o nil si son todas
    end
    return d
end

local function OpenPoster(raid)
    if ns.IsDungeonLocked(raid) then return raid.attunement and ns.OpenRaid(raid, nil, "attune") or ns.Print(ns.LockedHint(raid)) end
    K.Page()
    ns.OpenRaid(raid)
end

local function CreatePoster(parent, w, h)
    local c = K.Parchment(parent, w, h)
    local pic = K.Picture(c, w - 62, 126)
    pic:SetPoint("TOP", 0, -34)
    c.pic = pic
    c.lock = K.Icon(pic, "lock", 40, 48, "OVERLAY")
    c.lock:SetPoint("CENTER")
    c.title = K.Text(c, 22, "text", "title")
    c.title:SetWidth(w - 56)
    c.title:SetJustifyH("CENTER")
    c.title:SetMaxLines(2)
    c.title:SetPoint("TOP", pic, "BOTTOM", 0, -10)
    c.meta = K.Line1(c, 12, "dim")
    c.meta:SetWidth(w - 56)
    c.meta:SetJustifyH("CENTER")
    c.meta:SetPoint("TOP", c.title, "BOTTOM", 0, -4)
    c.week = K.Line1(c, 13, "head")
    c.week:SetPoint("TOP", c.meta, "BOTTOM", 0, -13)
    c.skulls = K.Skulls(c, 17)
    c.skulls:SetPoint("TOP", c.week, "BOTTOM", 0, -8)
    c.go = K.Button(c, "red", L.SEE_RAID, function() OpenPoster(c.raid) end)
    c.go:SetPoint("BOTTOM", 0, 27)
    c:EnableMouse(true)
    c:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then
            if ns.IsDungeonLocked(self.raid) and IsShiftKeyDown() then ns.MarkDungeonDone(self.raid); ns.RefreshUI() end
        elseif button == "LeftButton" then OpenPoster(self.raid) end
    end)
    K.Tip(c, function(self) return ns.IsDungeonLocked(self.raid) and ns.LockedHint(self.raid) .. "\n" .. L.RPG_MARK_DONE_HINT or nil end)
    function c:Set(raid)
        self.raid = raid
        local locked, week = ns.IsDungeonLocked(raid), ns.RaidWeek(raid)
        pic:SetArt(raid)
        pic.art:SetDesaturated(locked)
        self.lock:SetShown(locked)
        self.title:SetText(ns.DungeonName(raid))
        self.meta:SetText(Facts(raid, true))
        local closedYet = raid.unlockAt and time() < raid.unlockAt
        self.week:SetText(closedYet and L.RAID_COUNTDOWN:format(ns.FormatDuration(raid.unlockAt - time())) or week and L.RAID_THIS_WEEK:format(week.count, week.total) or "")
        self.skulls:SetShown(week ~= nil and not closedYet)
        if week then self.skulls:Set(week.count, week.total, w - 56) end
    end
    return c
end

-- Los conjuntos de Tier 1, cada pieza con la ficha que la da
local function TierRows(class)
    local rows = { { kind = "text", text = L.RAIDTIER_DESC, color = "dim", bottom = 6 } }
    for _, c in ipairs(class and { class } or ns.LOOT_CLASSES) do
        for _, set in ipairs(ns.RaidTierSets(c)) do
            local ids, tokens = {}, {}
            for i, id in ipairs(set) do
                ids[i] = id
                tokens[i] = ns.RaidTier.tokens[i][ns.RaidTier.group[c]]
            end
            rows[#rows + 1] = { kind = "set", key = "t" .. ids[1], title = ns.TierSetName(set), items = ids, tokens = tokens,
                sub = ns.ClassLabel(c) .. (set.role and " · " .. (("|A:%s:14:14|a "):format(ROLE[set.role]) .. L["RAIDTIER_ROLE_" .. set.role]) or "") }
        end
    end
    return rows
end

local function LegendRows()
    local rows = { { kind = "text", text = L.LEGEND_DESC, color = "dim", bottom = 6 } }
    for _, legend in ipairs(ns.Legendaries) do
        for _, r in ipairs(ns.LegendRows(legend)) do rows[#rows + 1] = r end
    end
    return rows
end

ns.Pages.raids = { section = "raids", marks = function(s)
    return { { "raids", L.TAB_RAIDS, "GroupFinder" }, { "tier", L.RAIDTIER_TITLE, "Interface\\Icons\\INV_Helmet_08" }, { "legend", L.LEGEND_TITLE, "Interface\\Icons\\INV_Hammer_Unique_Sulfuras" } }, s.tab or "raids"
end, create = function(host)
    local page = { frame = CreateFrame("Frame", nil, host) }
    local f = page.frame
    -- El tablón
    local board = CreateFrame("Frame", nil, f)
    board:SetAllPoints()
    K.Board(board)
    page.board = board
    local n = #ns.Raids
    local w = math.floor((host:GetWidth() - 24) / n)
    page.posters = {}
    for i in ipairs(ns.Raids) do
        page.posters[i] = CreatePoster(board, w, 344)
        page.posters[i]:SetPoint("TOPLEFT", 12 + (i - 1) * w, -8)
    end
    local soon = K.Line1(board, 18, "gold", "title")
    soon:SetPoint("TOPLEFT", 30, -362)
    soon:SetText(L.JOURNEY_UPCOMING)
    page.soon = {}
    -- Los conjuntos y los legendarios, en el libro
    local book = CreateFrame("Frame", nil, f)
    book:SetAllPoints()
    page.book = book
    page.paper = K.Scroll(book)
    page.title = K.Line1(book, 24, "text", "title")
    page.title:SetPoint("TOPLEFT", 46, -30)
    page.class = ns.ClassDropdown(book, "raidTierClass")
    page.class:SetPoint("TOPRIGHT", -46, -30)
    page.list = K.List(book, ns.NewKinds())
    page.list:SetPoint("TOPLEFT", 46, -66)
    page.list:SetPoint("BOTTOMRIGHT", -34, 26)
    function page:Set(s, fresh)
        local tab = s.tab or "raids"
        board:SetShown(tab == "raids")
        book:SetShown(tab ~= "raids")
        if tab == "raids" then
            for i, raid in ipairs(ns.Raids) do self.posters[i]:Set(raid) end
            -- Lo anunciado que aún no ha llegado
            for i, e in ipairs(ns.JourneyTimeline()) do
                local t = self.soon[i]
                if not t then
                    t = K.Line1(board, 12, "white")
                    t:SetPoint("TOPLEFT", 32, -388 - (i - 1) * 20)
                    t:SetWidth(host:GetWidth() - 64)
                    self.soon[i] = t
                end
                t:SetText(K.X("gold", e.when) .. "   " .. e.title)
            end
            return
        end
        self.title:SetText(tab == "tier" and L.RAIDTIER_TITLE or L.LEGEND_TITLE)
        self.class:SetShown(tab == "tier")
        self.list:SetRows(tab == "tier" and TierRows(self.class:Sync()) or LegendRows(), not fresh)
    end
    return page
end }
