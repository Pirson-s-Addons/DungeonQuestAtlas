local _, ns = ...
local L, K = ns.L, ns.Kit

-- ==========================================
-- FICHA DE UNA MAZMORRA O BANDA: el libro de la Guía de aventuras
-- ==========================================
-- Sus marcapáginas: Resumen (qué es, quién te espera y tus pasos), Misiones, Jefes y botín, Mapa y, si los tiene, el
-- requisito de acceso, los conjuntos y los jefes bloqueados.

-- ------------------------------------------
-- Buscar grupo
-- ------------------------------------------
-- La ventana del juego no se puede abrir desde el código de un addon: la abre un /click que lanza el jugador
-- (InsecureActionButtonTemplate). Ya abierta no se vuelve a pulsar, solo se busca; si está en otra pestaña, un
-- aviso junto a la lupa. La búsqueda solo vale en el clic, no en un temporizador.
local function CreateFindGroup(parent, place)
    local b = K.Button(parent, nil, L.FIND_GROUP, nil, "InsecureActionButtonTemplate", "DungeonQuestAtlasFindGroup")
    b:RegisterForClicks("LeftButtonUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("macrotext", "/click LFDMicroButton")
    b:SetScript("PreClick", function(self)
        if not InCombatLockdown() then self:SetAttribute("type", not ns.GroupFinderShown() and "macro" or nil) end
    end)
    b:SetScript("PostClick", function()
        if not ns.GroupFinderShown() then return end
        local main = DungeonQuestAtlasFrame
        -- Con mando no se toca el panel del juego: lo gestiona su navegación (acción bloqueada)
        if main and not InCombatLockdown() and not ns.GamepadUI() and LFGParentFrame:GetFrameStrata() ~= main:GetFrameStrata() then
            LFGParentFrame:SetFrameStrata(main:GetFrameStrata())
            LFGParentFrame:SetFrameLevel(main:GetFrameLevel() + 50)
        end
        if not ns.GroupBrowserShown() then return ns.ShowGroupBrowserHint() end
        ns.SearchGroups(place())
    end)
    b:SetMotionScriptsWhileDisabled(true)
    K.Tip(b, function() return place().instanceID and L.FIND_GROUP_TOOLTIP or L.FIND_GROUP_NONE end)
    return b
end

-- ------------------------------------------
-- Jefes
-- ------------------------------------------
local function CountText(n) return n == 1 and L.ITEM_ONE or L.LOOT_RESULTS:format(n) end

local function BossKilled(d, boss, index)
    if not d.size then return ns.IsBossKilled(d, boss) end
    local week = ns.RaidWeek(d)
    return week and week.killed[index] or false
end

-- "Nivel 57 · Planta 1 · Invocado"
local function BossMeta(d, boss, index, long)
    local parts = {}
    local level = type(boss.level) == "table" and table.concat(boss.level, "–") or boss.level
    if long and level and level ~= 0 then parts[1] = LEVEL .. " " .. level end
    if boss.kind == "rare" then parts[#parts + 1] = L.RARE end
    local maps, floor = ns.DungeonMaps(d), long and ns.BossFloor(d, index)
    if floor and #maps > 1 then parts[#parts + 1] = L.MAP_FLOOR_SHORT:format(floor) end
    local tag = ns.BossKindTag(boss)
    if tag then parts[#parts + 1] = tag end
    if boss.faction and boss.faction ~= "Both" then parts[#parts + 1] = boss.faction == "Horde" and L.BOSS_HORDE_ONLY or L.BOSS_ALLIANCE_ONLY end
    if d.gate and tContains(d.gate.bosses, index) and not ns.GateOpen(d) then parts[#parts + 1] = L.GATE_LOCKED_SHORT end
    if not long and #(boss.loot or {}) > 0 then parts[#parts + 1] = CountText(#boss.loot) end
    return table.concat(parts, " · ")
end

local function BossRows(d, selected)
    local rows, _, total = {}, ns.BossNumbers(d)
    local reals = {}
    for _, boss in ipairs(ns.RealBosses(d)) do reals[boss] = ns.RealLooted(d, boss) and "done" or "yes" end
    local open = function(i) ns.Change({ boss = i }) end
    local groups = { { L.TAB_BOSSES, {} }, { L.GROUP_RARE, {} }, { L.GROUP_ALSO, {} } }
    for i, boss in ipairs(ns.BossesOf(d)) do
        local g = groups[boss.kind == nil and 1 or boss.kind == "rare" and 2 or 3][2]
        g[#g + 1] = { kind = "boss", key = "b" .. i, d = d, boss = boss, index = i, killed = BossKilled(d, boss, i),
            sub = BossMeta(d, boss, i), on = i == selected, open = open, real = reals[boss] }
    end
    if #ns.DungeonLoot(d) > 0 then
        table.insert(groups[3][2], 1, { kind = "boss", key = "b0", d = d, boss = { kind = "object", loot = {} }, index = 0, title = L.LOOT_ALL,
            sub = CountText(#ns.DungeonLoot(d)), on = selected == 0, open = open })
    end
    for i, g in ipairs(groups) do
        if #g[2] > 0 then
            rows[#rows + 1] = { kind = "group", text = g[1], count = i == 1 and total or #g[2] }
            for _, r in ipairs(g[2]) do rows[#rows + 1] = r end
        end
    end
    return rows
end

-- ------------------------------------------
-- Resumen
-- ------------------------------------------
-- Las caras de los jefes en filas: { kind = "faces", d, list = { índice... } }. Clic, su botín
local FACE = 42
local function FacesPerRow(w) return math.max(1, math.floor((w + 4) / FACE)) end
local FACES = { h = function(r, w) return FACE * math.ceil(#r.list / FacesPerRow(w)) + 8 end, new = function(f) f.made = {} end, set = function(f, r)
    local per = FacesPerRow(f:GetWidth())
    local left = (f:GetWidth() - math.min(#r.list, per) * FACE) / 2
    for i = 1, math.max(#r.list, #f.made) do
        local b, index = f.made[i], r.list[i]
        if not b then
            b = CreateFrame("Button", nil, f)
            b:SetSize(FACE - 4, FACE - 4)
            b.face = ns.RoundFace(b, FACE - 6)
            b.face:SetPoint("CENTER")
            b.cross = b.face:CreateTexture(nil, "OVERLAY", nil, 4)
            b.cross:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
            b.cross:SetPoint("CENTER")
            b.cross:SetSize(26, 26)
            b:SetScript("OnEnter", function(self) self.face.ring:SetVertexColor(1, 1, 0.8) end)
            b:SetScript("OnLeave", function(self) self.face.ring:SetVertexColor(0.86, 0.74, 0.52) end)
            b:SetScript("OnClick", function(self) K.Page(); ns.Change({ tab = "bosses", boss = self.index }) end)
            K.Tip(b, function(self)
                return K.X("gold", ns.BossName(self.boss, self.d)) .. "\n" .. BossMeta(self.d, self.boss, self.index, true) .. "\n" .. K.X("good", L.MAP_PIN_TOOLTIP)
            end)
            f.made[i] = b
        end
        b:SetShown(index ~= nil)
        if index then
            local boss = ns.BossesOf(r.d)[index]
            local killed = BossKilled(r.d, boss, index)
            b.d, b.boss, b.index = r.d, boss, index
            b:SetPoint("TOPLEFT", left + (i - 1) % per * FACE, -FACE * math.floor((i - 1) / per))
            b.face:SetBoss(boss)
            b.face.face:SetDesaturated(killed)
            b.cross:SetShown(killed)
        end
    end
end }

-- Un paso: el símbolo del juego, qué es y cómo vas. El que toca, dorado
local STEP_H = 54
local function CreateStep(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(STEP_H)
    K.RowSkin(b)
    b.icon = K.Icon(b, "pick", 36, 36)
    b.icon:SetPoint("CENTER", b, "LEFT", 30, 0)
    b.check = K.Icon(b, "check", 24, 22)
    b.check:SetPoint("RIGHT", -14, 0)
    b.title = K.Line1(b, 14, "gold")
    b.title:SetPoint("TOPLEFT", 60, -11)
    b.title:SetPoint("TOPRIGHT", -44, -11)
    b.sub = K.Line1(b, 12, "soft")
    b.sub:SetPoint("TOPLEFT", 60, -30)
    b.sub:SetPoint("TOPRIGHT", -44, -30)
    b:SetScript("OnClick", function(self) K.Page(); self.run() end)
    -- s: { icono, título, frase, hecho, es el que toca, función, ayuda }
    function b:Set(s)
        K.SetIcon(self.icon, s[1])
        self.icon:SetAlpha(s[4] and 0.6 or 1)
        self.title:SetText(s[2])
        self.sub:SetText(s[3])
        self.check:SetShown(s[4] and not s[5])
        self:SetOn(s[5])
        K.Ink(self.title, s[5] and "white" or "gold")
        self.run = s[6]
        K.Tip(self, s[7])
    end
    return b
end

local function Tab(key) return function() ns.Change({ tab = key }) end end

local function DungeonSteps(d, p)
    local xp = p.xp and p.xp.gained or 0
    local pay = #p.ready > 0
    local pick, picked = ns.PickStep(p)
    return {
        { "pick", L.ROUTE_1, pick, picked, p.stop == 1, Tab("quests"), L.STEP_TIP_QUESTS },
        { "door", L.ROUTE_2, ns.ZoneOf(d), p.here, p.stop == 2, function() ns.GoToEntrance(d) end, L.STEP_TIP_GO },
        { "skull", L.ROUTE_3, L.BOSSES_DOWN:format(p.killed, p.bosses), p.bosses > 0 and p.killed >= p.bosses, p.stop == 3, Tab("bosses"), L.STEP_TIP_BOSSES },
        { "give", L.ROUTE_4, pay and L.READY_NOW:format(#p.ready) or xp > 0 and ns.XPText(xp) or L.ALL_DONE, not pay and xp == 0, pay, Tab("quests"), L.STEP_TIP_QUESTS },
    }
end

local function RaidSteps(d, p)
    local steps = {}
    local attune = ns.RaidAttunement(d, UnitFactionGroup("player"))
    local ready = true
    if attune then
        local done = 0
        for _, id in ipairs(attune) do if ns.IsQuestDone(id) then done = done + 1 end end
        ready = done == #attune
        steps[1] = { "lock", L.RAID_TAB_ATTUNE, L.N_OF_M:format(done, #attune), ready, not ready, Tab("attune"), L.STEP_TIP_ATTUNE }
    end
    steps[#steps + 1] = { "raid", L.ROUTE_2, ns.ZoneOf(d), p.here, ready and not p.here, function() ns.GoToEntrance(d) end, L.STEP_TIP_GO }
    steps[#steps + 1] = { "skull", L.ROUTE_3, L.RAID_THIS_WEEK:format(p.killed, p.bosses), p.bosses > 0 and p.killed >= p.bosses, p.here, Tab("bosses"), L.STEP_TIP_BOSSES }
    local quests = #ns.RaidQuests(d)
    if quests > 0 then steps[#steps + 1] = { "give", L.TAB_QUESTS, L.RAID_QUESTS_SUB:format(quests), false, false, Tab("quests"), L.STEP_TIP_QUESTS } end
    if d.gate then steps[#steps + 1] = { "lock", L.GATE_TAB, ns.FactionName(d.gate.faction), ns.GateOpen(d), false, Tab("gate"), L.GATE_TITLE } end
    return steps
end

-- Lo mejor que cae aquí para tu clase: primero lo que te mejora y luego por rareza
local BEST = 18
local function BestLoot(d)
    local list, class = {}, select(2, UnitClass("player"))
    for i, item in ipairs(ns.SortLootByRarity(ns.DungeonLoot(d))) do
        local id, slot = item[1], ns.LootCategory(item[1])
        if (slot == "weapons" or slot == "armor" or slot == "accessories" or slot == "relics") and ns.ClassCanUse(id, class) then
            list[#list + 1] = { id, ns.UpgradeGain(id) or 0, i }
        end
    end
    table.sort(list, function(a, b)
        if a[2] ~= b[2] then return a[2] > b[2] end
        return a[3] < b[3]
    end)
    local ids = {}
    for i = 1, math.min(BEST, #list) do ids[i] = list[i][1] end
    return ids
end

-- El botón rojo de una banda: su plano si estás dentro o la entrada
local function RaidAction(d, p)
    if d.unlockAt and time() < d.unlockAt then return end
    if p.here and ns.DungeonMaps(d) then return L.VIEW_MAP, function() ns.ShowDungeonMap(d) end end
    if ns.Entrance(d) then return L.ACT_ENTRANCE, function() ns.GoToEntrance(d) end end
end

local function OverviewPane(host)
    local p = { frame = CreateFrame("Frame", nil, host), steps = {}, facts = {} }
    local left, right = K.Book(p.frame)
    local pic = K.Picture(left, 368, 150)
    pic:SetPoint("TOP", 0, -14)
    p.pic = pic
    p.title = K.Text(left, 25, "text", "title")
    p.title:SetPoint("TOP", pic, "BOTTOM", 0, -11)
    p.title:SetWidth(384)
    p.title:SetJustifyH("CENTER")
    p.title:SetMaxLines(2)
    p.meta = K.Line1(left, 12, "dim")
    p.meta:SetPoint("TOP", p.title, "BOTTOM", 0, -4)
    p.meta:SetWidth(384)
    p.meta:SetJustifyH("CENTER")
    p.story = K.List(left, ns.NewKinds({ faces = FACES }))
    p.story:SetPoint("TOPLEFT", p.meta, "BOTTOMLEFT", -2, -8)
    p.story:SetPoint("BOTTOMRIGHT", 0, 8)

    local head = K.Line1(right, 22, "head", "title")
    head:SetPoint("TOPLEFT", 4, -18)
    p.head = head
    p.reset = K.Line1(right, 11, "dim")
    p.reset:SetPoint("BOTTOMRIGHT", right, "TOPRIGHT", -6, -40)
    p.main = K.Button(right, "main", nil, function() if p.run then p.run() end end)
    p.main:SetHeight(40)
    p.group = CreateFindGroup(right, function() return p.d end)
    p.group:SetHeight(29)

    function p:Set(d)
        self.d = d
        local plan = ns.Plan(d)
        pic:SetArt(d)
        self.title:SetText(ns.DungeonName(d))
        local meta, zone = { d.size and L.RAID_PLAYERS:format(d.size) or L.LEVELS:format(d.minLevel, d.maxLevel) }, ns.ZoneOf(d)
        if zone ~= "" then meta[2] = zone end
        if d.isForever then meta[#meta + 1] = L.NEW_IN_FOREVER end
        self.meta:SetText(table.concat(meta, " · "))

        local faces = {}
        for i, boss in ipairs(ns.BossesOf(d)) do if boss.kind == nil or boss.kind == "rare" then faces[#faces + 1] = i end end
        local rows, journal = {}, ns.Journal(d)
        if #faces > 0 then
            rows[1] = { kind = "group", text = L.TAB_BOSSES, count = L.N_OF_M:format(plan.killed, plan.bosses) }
            rows[2] = { kind = "faces", d = d, list = faces }
        end
        local best = BestLoot(d)
        if #best > 0 then
            rows[#rows + 1] = { kind = "group", text = L.BEST_LOOT }
            rows[#rows + 1] = { kind = "icons", items = best, plain = true, x = 2, click = function(id) ns.OpenItemSource(id) end }
        end
        local text = journal and journal.description
        if text and text ~= "" then
            rows[#rows + 1] = { kind = "group", text = L.LORE }
            rows[#rows + 1] = { kind = "text", text = text, size = 13, top = 2, bottom = 12 }
        end
        self.story:SetRows(rows)

        head:SetText(L.PLACE_STEPS)
        local left7 = d.size and C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset and C_DateAndTime.GetSecondsUntilWeeklyReset()
        self.reset:SetText(d.unlockAt and time() < d.unlockAt and L.RAID_COUNTDOWN:format(ns.FormatDuration(d.unlockAt - time()))
            or left7 and left7 > 0 and L.RESETS_IN:format(ns.FormatDuration(left7)) or "")
        local steps = d.size and RaidSteps(d, plan) or DungeonSteps(d, plan)
        local y = -50
        for i, s in ipairs(steps) do
            local b = self.steps[i]
            if not b then b = CreateStep(right); self.steps[i] = b end
            b:SetPoint("TOPLEFT", 0, y)
            b:SetPoint("TOPRIGHT", -4, y)
            b:Set(s)
            b:Show()
            y = y - STEP_H - 4
        end
        for i = #steps + 1, #self.steps do self.steps[i]:Hide() end

        local label
        if d.size then label, self.run = RaidAction(d, plan) else label, self.run = ns.MainAction(d) end
        self.main:SetShown(label ~= nil)
        y = y - 14
        if label then
            self.main:SetLabel(label)
            self.main:SetPoint("TOP", -2, y)
            y = y - 48
        end
        self.group:SetShown(not d.size)
        if not d.size then
            self.group:SetEnabled(d.instanceID ~= nil)
            self.group:SetPoint("TOP", -2, y)
            y = y - 40
        end

        -- Lo que da la visita: experiencia, reales y Legado
        local facts = {}
        if plan.xp then facts[1] = "|TInterface\\Icons\\XP_Icon:16:16:0:0:64:64:5:59:5:59|t  " .. L.XP_AFTER:format(ns.FormatPrediction(plan.xp)) end
        local got, reals = 0, 0
        if not d.size then got, reals = ns.RealCount(d) end
        if reals > 0 then facts[#facts + 1] = "|T" .. ns.REAL_ICON .. ":16:16:0:0:64:64:5:59:5:59|t  " .. ns.RealName() .. ": " .. L.N_OF_M:format(got, reals) end
        local account = not d.size and ns.db.legacyShield and ns.LegacyAccount()
        if account and account.ach[d.key] then facts[#facts + 1] = K.Mark("legacy", 13, 19) .. "  " .. (account.done[d.key] and L.LEGACY_DONE or L.LEGACY_TODO) end
        for i = 1, 3 do
            local t = self.facts[i]
            if not t then t = K.Line1(right, 12, "text"); t:SetWidth(380); t:SetJustifyH("CENTER"); self.facts[i] = t end
            t:SetPoint("TOP", 0, y - (i - 1) * 21)
            t:SetText(facts[i] or "")
        end
    end
    return p
end

-- ------------------------------------------
-- Jefes y botín
-- ------------------------------------------
-- Al pasar el ratón: qué bichos lo sueltan (item.mobs, item.all) o, si son varios jefes, cuáles y con qué probabilidad
local function DropLine(d, item)
    if item.all then return L.DROPS_FROM_ALL end
    if item.mobs then return L.DROPS_FROM:format((item.mobs:gsub(" / ", ", "))) end
    if not item.from or #item.from < 2 then return end
    local names = {}
    for i, index in ipairs(item.from) do
        local boss = ns.BossesOf(d)[index]
        local chance = ns.LootChance(boss, item[1])
        names[i] = ns.BossName(boss, d) .. (chance and " " .. chance .. "%" or "")
    end
    return L.DROPS_FROM:format(table.concat(names, ", "))
end

-- Filtra y ordena el botín: filas y cuántos se quedan fuera. "Solo mejoras": lo que el juego aún no ha cargado cuenta
-- como pendiente, no como descartado
local function LootRows(d, boss, choice)
    local items = boss and boss.loot or ns.DungeonLoot(d)
    local recipes = boss and boss.kind == "recipes"
    items = recipes and ns.SortRecipesUniqueFirst(items) or ns.SortLootByRarity(items)
    local rows, hidden, loading = {}, 0, 0
    local class = select(2, UnitClass("player"))
    for _, item in ipairs(items) do
        local id = item[1]
        local keep = true
        if ns.db.lootMine and not ns.ClassCanUse(id, class) then keep = false end
        local gain = not recipes and ns.UpgradeGain(id) or nil
        if keep and ns.db.lootUpgrades and not recipes then
            if ns.UpgradeGain(id) == nil then loading = loading + 1; ns.ItemInfo(id) end
            keep = gain and gain ~= false
        end
        if keep and choice then keep = recipes and ns.RecipeProfession(id) == choice or ns.LootCategory(id) == choice or choice == "sets" and ns.ItemSetOf(id) ~= nil end
        if keep then
            local from = item.from and ns.BossesOf(d)[item.from[1]]
            local extra = from and ns.BossName(from, d) .. (#item.from > 1 and " +" .. #item.from - 1 or "") or nil
            rows[#rows + 1] = { kind = "loot", key = "i" .. id, id = id, chance = ns.LootExtra(item), gain = gain, extra = extra, tip = DropLine(d, item),
                source = ns.OpenTokenQuest(id) or from and function() ns.Change({ boss = item.from[1] }) end or nil, glow = ns.glowItem == id }
        else
            hidden = hidden + 1
        end
    end
    return rows, #items, hidden, loading
end

local WELL_H = 156
local function BossPane(host)
    local p = { frame = CreateFrame("Frame", nil, host) }
    local left, right = K.Book(p.frame)
    p.list = K.List(left, ns.NewKinds())
    p.list:SetPoint("TOPLEFT", 4, -4)
    p.list:SetPoint("BOTTOMRIGHT", 0, 4)
    p.side = right
    -- El jefe en su escenario: su modelo, su nombre y su sitio en el plano
    local well = K.Well(right)
    well:SetPoint("TOPLEFT", 6, -14)
    well:SetPoint("TOPRIGHT", -8, -14)
    well:SetHeight(WELL_H)
    p.model = ns.CreateBossModel(well)
    p.model:SetPoint("TOPLEFT", 120, -4)
    p.model:SetPoint("BOTTOMRIGHT", -4, 4)
    local top = CreateFrame("Frame", nil, well)
    top:SetAllPoints()
    top:SetFrameLevel(well:GetFrameLevel() + 8)
    p.title = K.Text(top, 22, "gold", "title")
    p.title:SetPoint("TOPLEFT", 16, -14)
    p.title:SetMaxLines(3)
    p.meta = K.Text(top, 12, "white")
    p.meta:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -6)
    p.meta:SetMaxLines(3)
    p.map = K.Button(top, nil, L.VIEW_ON_MAP, function() ns.ShowDungeonMap(p.d, p.index) end)
    p.map:SetPoint("BOTTOMLEFT", 14, 13)

    -- "Botín 2 de 3" y los filtros
    local bar = CreateFrame("Frame", nil, right)
    bar:SetHeight(32)
    bar:SetPoint("TOPLEFT", well, "BOTTOMLEFT", -2, -12)
    bar:SetPoint("TOPRIGHT", well, "BOTTOMRIGHT", 4, -12)
    p.loot = K.Line1(bar, 17, "head")
    p.loot:SetPoint("LEFT", 0, 0)
    p.count = K.Line1(bar, 12, "dim")
    p.count:SetPoint("BOTTOMLEFT", p.loot, "BOTTOMRIGHT", 7, 1)
    p.up = K.Toggle(bar, L.ONLY_UPGRADES, function() return ns.db.lootUpgrades end, function(on) ns.db.lootUpgrades = on; ns.RefreshUI() end)
    p.up:SetPoint("RIGHT")
    p.mine = K.Toggle(bar, L.FOR_MY_CLASS, function() return ns.db.lootMine end, function(on) ns.db.lootMine = on; ns.RefreshUI() end)
    -- Con todo el botín junto, de qué tipo; en las recetas, de qué profesión
    p.kind = K.Dropdown(bar, 120, function(_, root)
        local function Radio(text, value)
            root:CreateRadio(text, function() return p.choice == value end, function() p.choice = value; ns.RefreshUI() end)
        end
        Radio(L.LOOT_ALL, nil)
        if p.recipes then
            local seen = {}
            for _, item in ipairs(ns.BossesOf(p.d)[p.index].loot or {}) do
                local prof = ns.RecipeProfession(item[1])
                if prof and not seen[prof] then seen[prof] = true; Radio(ns.RecipeProfessionName(prof), prof) end
            end
        else
            for i = 2, #ns.LOOT_FILTERS do Radio(L[ns.LOOT_FILTERS[i][2]], ns.LOOT_FILTERS[i][1]) end
        end
    end)
    p.kind:SetPoint("LEFT", 0, 0)
    p.items = K.List(right, ns.NewKinds())
    p.items:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -4)
    p.items:SetPoint("BOTTOMRIGHT", -2, 6)

    function p:Set(d, s, fresh)
        local bosses = ns.BossesOf(d)
        local index = s.boss
        if not index or index > #bosses then -- el primero que siga vivo
            index = 0
            for i, boss in ipairs(bosses) do
                if boss.kind == nil and not BossKilled(d, boss, i) then index = i break end
            end
            if index == 0 and bosses[1] then index = 1 end
        end
        if d ~= self.d or index ~= self.index then self.choice = nil end
        local same = d == self.d and index == self.index
        self.d, self.index = d, index
        self.list:SetRows(BossRows(d, index), true)
        if fresh then self.list:Reveal("b" .. index) end
        right:SetShown(#bosses > 0)
        if #bosses == 0 then
            self.list:SetRows({ { kind = "text", text = d.size and L.RAID_NO_BOSSES or L.NO_BOSSES, color = "dim", top = 18 } })
            return
        end
        local boss = bosses[index]
        self.recipes = boss ~= nil and boss.kind == "recipes"
        local wide = well:GetWidth() - 32 - (boss and boss.display and 170 or 0)
        self.title:SetWidth(wide)
        self.meta:SetWidth(wide)
        self.title:SetText(boss and ns.BossName(boss, d) or L.LOOT_ALL)
        local killed = boss and BossKilled(d, boss, index)
        self.meta:SetText(boss and (killed and K.X("bad", L.BOSS_KILLED) .. " · " or "") .. BossMeta(d, boss, index, true) or ns.DungeonName(d))
        self.map:SetShown(boss ~= nil and ns.BossFloor(d, index) ~= nil)
        self.model:Set(d, boss)

        -- Con todo el botín o las recetas hace falta el desplegable; con un jefe, sobra
        local choose = index == 0 or self.recipes
        self.kind:SetShown(choose)
        self.loot:SetShown(not choose)
        self.count:SetShown(not choose)
        self.up:SetShown(not self.recipes)
        self.up:Sync()
        self.mine:Sync()
        self.mine:ClearAllPoints()
        if self.recipes then self.mine:SetPoint("RIGHT") else self.mine:SetPoint("RIGHT", self.up, "LEFT", -4, 0) end
        self.loot:SetText(L.LOOT)
        local rows, total, hidden, loading = LootRows(d, boss, self.choice)
        self.count:SetText(L.N_OF_M:format(#rows, total))
        local label = L.LOOT_ALL
        if self.recipes and self.choice then label = ns.RecipeProfessionName(self.choice) end
        for _, f in ipairs(ns.LOOT_FILTERS) do if f[1] == self.choice then label = L[f[2]] end end
        self.kind:SetLabel(label)
        self.kind:SetWidth(math.max(100, math.min(170, bar:GetWidth() - 10 - self.mine:GetWidth() - (self.recipes and 0 or self.up:GetWidth() + 4))))

        local all = {}
        if boss and boss.summon then
            all[1] = { kind = "group", text = L.SUMMON_HEADER }
            all[2] = { kind = "text", text = L[boss.summon.text] }
            for _, id in ipairs(boss.summon.items or {}) do
                local place, name = ns.ItemPlaces[id], ns.ItemInfo(id).name or L.LOADING
                local where = place and " · " .. ns.ZoneName(place.mapID) .. " " .. ns.FormatCoords(place) or ""
                all[#all + 1] = { kind = "need", id = id, plain = name .. where, text = name .. K.X("link", where),
                    open = place and function() ns.LeadTo(place, name, "item") end or nil }
            end
        end
        if boss and boss.members then
            local names = {}
            for i, m in ipairs(boss.members) do
                names[i] = (ns.IsMemberKilled(d, boss, m) and K.Mark("check", 13) .. " " or "") .. (ns.PlaceName(m) or m.name)
            end
            all[#all + 1] = { kind = "text", color = "dim", top = 4, text = table.concat(names, ", ") }
        end
        for _, r in ipairs(rows) do all[#all + 1] = r end
        if loading > 0 then all[#all + 1] = { kind = "text", color = "dim", top = 12, text = L.LOOT_LOADING:format(loading) }
        elseif total == 0 then all[#all + 1] = { kind = "text", color = "dim", top = 12, text = d.size and L.RAID_NO_LOOT or L.LOOT_NONE }
        elseif hidden > 0 then
            all[#all + 1] = { kind = "more", text = hidden == 1 and L.LOOT_HIDDEN_ONE or L.LOOT_HIDDEN:format(hidden), action = { L.SHOW_ALL, function()
                ns.db.lootMine, ns.db.lootUpgrades, self.choice = false, false, nil
                ns.RefreshUI()
            end } }
        end
        if index == 0 and ns.AtlasLootAvailable() and not d.size then
            all[#all + 1] = { kind = "buttons", list = { { "AtlasLoot", function() ns.OpenAtlasLoot(d) end, nil, L.VIEW_LOOT_TOOLTIP } } }
        end
        local lore = boss and boss.name and ns.JournalBoss(d, boss)
        if lore and lore.description and lore.description ~= "" then
            all[#all + 1] = { kind = "group", text = L.LORE }
            all[#all + 1] = { kind = "text", size = 13, text = lore.description, bottom = 16 }
        end
        self.items:SetRows(all, same)
        if ns.glowItem then self.items:Reveal("i" .. ns.glowItem) end
    end
    return p
end

-- ------------------------------------------
-- Mapa y su leyenda
-- ------------------------------------------
-- El plano enmarcado y, en un pergamino, quién y qué hay en él: el ratón encima de una línea la señala en el plano
local MAP_KINDS = {
    floor = { h = 32, gap = 5, button = true, new = function(f)
        K.RowSkin(f)
        f.text = K.Line1(f, 13, "gold")
        f.text:SetPoint("LEFT", 12, 0)
        f.text:SetPoint("RIGHT", -8, 0)
        f:SetScript("OnClick", function(self) K.Page(); self.row.open() end)
    end, set = function(f, r)
        f:SetOn(r.on)
        f.text:SetText(r.text)
        K.Ink(f.text, r.on and "white" or "gold")
    end },
    -- { kind = "pin", boss (o icon: nombre de K.Icon), text, dim, open, point = función al señalarla }
    pin = { h = function(r, w) r.th = K.TextHeight(r.text, 12, w - 42, "body", 4); return math.max(34, r.th + 12) end, button = true, new = function(f)
        f.over = K.Fill(f, 0.45, 0.25, 0.05, 0.16)
        f.over:SetAllPoints()
        f.over:Hide()
        f.face = ns.RoundFace(f, 27)
        f.face:SetPoint("LEFT", 4, 0)
        f.icon = f:CreateTexture(nil, "ARTWORK")
        f.icon:SetSize(24, 24)
        f.icon:SetPoint("CENTER", f, "LEFT", 17, 0)
        f.text = K.Text(f, 12)
        f.text:SetPoint("LEFT", 38, 0)
        f.text:SetMaxLines(4)
        f:SetScript("OnEnter", function(self) self.over:Show(); if self.row.point then self.row.point(true) end end)
        f:SetScript("OnLeave", function(self) self.over:Hide(); if self.row.point then self.row.point(false) end end)
        f:SetScript("OnHide", function(self) self.over:Hide() end)
        f:SetScript("OnClick", function(self) if self.row.open then K.Click(); self.row.open() end end)
    end, set = function(f, r)
        f.face:SetShown(r.boss ~= nil)
        f.icon:SetShown(r.boss == nil)
        if r.boss then
            f.face:SetBoss(r.boss)
            f.face.face:SetDesaturated(r.dim or false)
        else
            f.icon:SetTexCoord(0, 1, 0, 1)
            K.SetIcon(f.icon, r.icon)
        end
        f.text:SetWidth(f:GetWidth() - 42)
        f.text:SetText(r.text)
        K.Ink(f.text, r.dim and "dim" or "text")
    end },
}

local function Legend(d, floors, index, plan)
    local rows, numbers = {}, ns.BossNumbers(d)
    for i, floor in ipairs(floors) do
        if #floors > 1 then
            rows[#rows + 1] = { kind = "floor", key = "f" .. i, text = floor.name and i .. ". " .. floor.name or L.MAP_FLOOR_SHORT:format(i), on = i == index,
                open = function() ns.Change({ floor = i, mapBoss = ns.NONE, mapQuest = ns.NONE }) end }
        end
        if i == index then
            local marks = ns.MapMarks[d.key] and ns.MapMarks[d.key][i] or {}
            for _, m in ipairs(marks) do
                if m[1] == "entrance" then
                    local point = m[4]
                    local at = point or ns.Entrance(d)
                    rows[#rows + 1] = { kind = "pin", icon = d.size and "raid" or "door", text = L.MAP_ENTRANCE .. (at and " · " .. ns.ZoneName(at.mapID) or ""),
                        open = function() ns.ShowEntranceOnWorldMap(d, point) end }
                end
            end
            local list = {}
            for _, p in ipairs(floor.pins) do list[#list + 1] = p[1] end
            table.sort(list, function(a, b)
                local na, nb = tonumber(numbers[a]) or 99, tonumber(numbers[b]) or 99
                if na ~= nb then return na < nb end
                return a < b
            end)
            for _, b in ipairs(list) do
                local boss = ns.BossesOf(d)[b]
                if boss then
                    local killed = BossKilled(d, boss, b)
                    rows[#rows + 1] = { kind = "pin", boss = boss, dim = killed, text = ns.BossName(boss, d) .. (killed and "  " .. K.Mark("check", 13) or ""),
                        open = function() ns.Change({ tab = "bosses", boss = b }) end, point = function(on) plan:Point(on and b or nil) end }
                end
            end
            for _, m in ipairs(marks) do
                if m[1] == "up" or m[1] == "down" or m[1] == "floor" then
                    local text = m[1] == "up" and L.MAP_GO_UP or m[1] == "down" and L.MAP_GO_DOWN or L.MAP_GO_TO
                    rows[#rows + 1] = { kind = "pin", icon = m[1] == "up" and "poi-door-up" or m[1] == "down" and "poi-door-down" or "poi-door", text = text:format(m[4]),
                        open = function() ns.Change({ floor = m[4], mapBoss = ns.NONE, mapQuest = ns.NONE }) end }
                end
            end
            for _, spot in ipairs(ns.MapQuestSpots(d, i)) do
                for _, e in ipairs(spot.entries) do
                    rows[#rows + 1] = { kind = "pin", icon = spot.kind == "quest_start" and "pick" or "give", text = ns.QuestTitle(e[1]) .. "\n" .. K.X("dim", ns.QuestActText(e)),
                        open = function() ns.ShowQuest(e[1]) end }
                end
            end
        end
    end
    return rows
end

local PLAN_W, PLAN_H = 645, 430
local function MapPane(host)
    local p = { frame = CreateFrame("Frame", nil, host) }
    K.Gallery(p.frame)
    local holder = K.Well(p.frame)
    holder:SetSize(PLAN_W, PLAN_H)
    local plan = ns.CreatePlan(holder, nil, nil)
    plan.apart, plan.compact = true, true
    plan.viewport:SetPoint("TOPLEFT", 1, -1)
    plan.viewport:SetPoint("BOTTOMRIGHT", -1, 1)
    plan.sizeBar:Hide()
    plan.questBar:Hide()
    plan.floorBar:Hide()
    -- El crédito de los mapas de Santiago Reyes, condición de su permiso (los de Blizzard llevan un número)
    local credit = CreateFrame("Button", nil, holder)
    credit:SetPoint("BOTTOMLEFT", 8, 8)
    credit:SetFrameLevel(plan.viewport:GetFrameLevel() + 12)
    K.Atlas(credit, "common-currencybox-a", nil, nil, "BACKGROUND"):SetAllPoints()
    credit.text = K.Line1(credit, 11, "white")
    credit.text:SetPoint("LEFT", 9, 0)
    credit.text:SetText(L.MAP_CREDIT)
    credit:SetSize(credit.text:GetUnboundedStringWidth() + 18, 21)
    credit:SetScript("OnClick", function() ns.ShowCopyDialog(L.MAP_CREDIT_LINK, ns.MAP_CREDIT_URL) end)
    K.Tip(credit, L.MAP_CREDIT_TOOLTIP)
    p.plan, p.credit = plan, credit
    local hint = K.Line1(p.frame, 12, "soft")
    hint:SetPoint("TOP", holder, "BOTTOM", 0, -13)
    hint:SetWidth(PLAN_W)
    hint:SetJustifyH("CENTER")
    hint:SetText(L.MAP_HINT)
    local paper = K.Parchment(p.frame, 224, PLAN_H + 58, nil, true)
    paper:SetPoint("TOPLEFT", holder, "TOPRIGHT", 8, 14)
    p.list = K.List(paper, MAP_KINDS)
    p.list:SetPoint("TOPLEFT", 18, -30)
    p.list:SetPoint("BOTTOMRIGHT", -14, 24)
    function p:Set(d, s, fresh)
        -- Con la barra de la guía abierta hay menos alto: fuera la pista
        local short = ns.Target() ~= nil
        holder:SetPoint("TOPLEFT", 22, short and -16 or -24)
        paper:SetPoint("BOTTOMLEFT", holder, "BOTTOMRIGHT", 8, short and -13 or -44)
        hint:SetShown(not short and not ns.WindowParts().padOn) -- con mando, lo dice su barra
        local floors = ns.DungeonMaps(d)
        local own = type(floors[1].id) == "string"
        credit:SetShown(own)
        plan.keepOut = own and { credit:GetWidth() + 10, 32 } or nil
        if plan.dungeon ~= d then plan:SetDungeon(d, floors) end
        if fresh and s.mapBoss then
            plan:FocusBoss(s.mapBoss)
            s.floor = plan.index
        elseif fresh and s.mapQuest and s.floor then
            plan:FocusQuest(s.mapQuest, s.floor)
        else
            plan:ShowFloor(s.floor or plan.index or 1)
        end
        plan.onFloor = function(i) if s.floor ~= i then s.floor = i; self.list:SetRows(Legend(d, floors, i, plan)) end end
        s.floor = plan.index
        self.list:SetRows(Legend(d, floors, plan.index, plan), not fresh)
        if #floors > 1 then self.list:Reveal("f" .. plan.index) end
    end
    return p
end

-- ------------------------------------------
-- Requisito de acceso: el nivel y la cadena, con la hoja de cada paso
-- ------------------------------------------
local function AttunePane(host)
    local view = ns.QuestView(host)
    local p = { frame = view }
    function p:Set(d, s, fresh)
        local a = d.attunement
        local steps = ns.RaidAttunement(d, ns.FactionFilter() or UnitFactionGroup("player")) or {}
        local open = function(id) ns.Change({ qid = id }) end
        local done, now, rows = 0, nil, {}
        for _, id in ipairs(steps) do
            if ns.IsQuestDone(id) then done = done + 1 elseif not now then now = id end
        end
        local selected = s.qid and tContains(steps, s.qid) and s.qid or now or steps[1]
        rows[1] = { kind = "group", text = L.RAID_TAB_ATTUNE, count = L.N_OF_M:format(done, #steps) }
        if a.item then
            rows[2] = { kind = "text", x = 2, color = "dim", bottom = 6,
                text = L.RAID_ATTUNE_KEY:format(ns.ItemInfo(a.item).name or L.LOADING) .. (a.warning and " " .. L.RAID_ATTUNE_WARNING or not d.size and " " .. L.ATTUNE_ONE_KEY or "") }
        end
        ns.StepRows(rows, steps, function(id, i)
            local q, place = ns.Quests[id] or {}, ns.QuestPlaces(id, "starts")[1]
            return { key = "q" .. id, n = i, status = ns.StepStatus(id, now), on = id == selected, open = open, tip = true, d = d,
                sub = (id == now and L.ATTUNE_NEXT .. " · " or "") .. L.COL_LEVEL:format(q.level or 0) .. (place and place.mapID and " · " .. ns.ZoneName(place.mapID) or "") }
        end)
        local path = ns.NumberSteps({ unpack(steps) })
        path.next = now
        view:Set(rows, { [steps[1] or 0] = path }, selected, d, fresh)
    end
    return p
end

-- ------------------------------------------
-- Conjuntos de objetos y la puerta de Las Cavernas del Túmulo
-- ------------------------------------------
local function SetsPane(host)
    local p = { frame = CreateFrame("Frame", nil, host) }
    K.Scroll(p.frame)
    local title = K.Line1(p.frame, 24, "text", "title")
    title:SetPoint("TOPLEFT", 46, -30)
    title:SetText(L.LOOT_SETS)
    p.list = K.List(p.frame, ns.NewKinds())
    p.list:SetPoint("TOPLEFT", 46, -64)
    p.list:SetPoint("BOTTOMRIGHT", -34, 26)
    function p:Set(d, _, fresh)
        local rows = {}
        for _, set in ipairs(ns.ItemSetsIn(d)) do
            rows[#rows + 1] = { kind = "set", title = ns.ItemSetName(set), items = ns.ItemSetPieces(set) }
        end
        self.list:SetRows(rows, not fresh)
    end
    return p
end

-- A la izquierda, qué hay detrás y cuánto te falta; a la derecha, los pasos
local function GatePane(host)
    local p = { frame = CreateFrame("Frame", nil, host) }
    p.about, p.list = K.Split(p.frame, ns.NewKinds({ faces = FACES }))
    function p:Set(raid, _, fresh)
        local gate = raid.gate
        local faction, names = ns.FactionName(gate.faction), {}
        for i, index in ipairs(gate.bosses) do names[i] = ns.BossName(raid.bosses[index], raid) end
        local standing = ns.FactionStanding(gate.faction) or { reaction = 0, value = 0, max = 1 }
        local function Label(n) return _G["FACTION_STANDING_LABEL" .. n] or tostring(n) end
        local open = standing.reaction >= gate.standing
        local shards = 0
        for _, id in ipairs(gate.shards) do if ns.HasTierPiece(id) then shards = shards + 1 end end
        local brooch = gate.brooch and (ns.HasTierPiece(gate.brooch) or gate.broochQuest and ns.IsQuestDone(gate.broochQuest)) or false
        self.about:SetRows({
            { kind = "text", size = 22, face = "title", top = 12, bottom = 10, text = L.GATE_TITLE },
            { kind = "faces", d = raid, list = gate.bosses },
            { kind = "text", size = 13, top = 6, bottom = 14, text = L.GATE_DESC:format(table.concat(names, ", "), Label(gate.standing), faction) },
            { kind = "bar", value = standing.value / math.max(1, standing.max), color = open and "good" or "gold",
                text = L.GATE_REP:format(faction, Label(math.max(1, standing.reaction)), standing.value, standing.max) },
            { kind = "gap" },
            { kind = "buttons", list = { { L.GATE_MARK_VENDOR, function()
                for _, f in ipairs(ns.Reputations) do
                    if f.id == gate.faction and f.vendor then ns.LeadTo(f.vendor, ns.PlaceName(f.vendor), "vendor") end
                end
            end, "red" } } },
            { kind = "text", color = "dim", top = 8, text = L.GATE_NOTE, bottom = 16 },
        }, not fresh)
        local rows = { { kind = "group", text = L.PLACE_STEPS }, { kind = "gap", height0 = 6 } }
        local function Step(n, done, text, more)
            rows[#rows + 1] = { kind = "todo", n = n, done = done, text = text }
            if more then rows[#rows + 1] = more end
        end
        Step(1, standing.reaction >= gate.friendly, L.GATE_STEP1:format(Label(gate.friendly), faction))
        Step(2, open or shards == #gate.shards, L.GATE_STEP2:format(shards, #gate.shards), { kind = "icons", items = gate.shards, x = 30 })
        Step(3, open, L.GATE_STEP3, { kind = "icons", items = { gate.statuette }, x = 30, click = function() ns.ShowQuest(gate.quest) end })
        Step(4, open, L.GATE_STEP4:format(Label(gate.standing), faction))
        Step(5, brooch, L.GATE_STEP5, { kind = "icons", items = { gate.brooch }, x = 30, click = gate.broochQuest and function() ns.ShowQuest(gate.broochQuest) end })
        Step(6, false, L.GATE_STEP6)
        self.list:SetRows(rows, not fresh)
    end
    return p
end

-- ------------------------------------------
-- Misiones
-- ------------------------------------------
local function QuestPane(host)
    local view = ns.QuestView(host)
    local p = { frame = view }
    function p:Set(d, s, fresh)
        local ids = d.size and ns.RaidQuests(d) or ns.DungeonQuests(d, ns.FactionFilter())
        local opts = { d = d, selected = s.qid, open = function(id) ns.Change({ qid = id }) end }
        local rows, chains, first = ns.QuestRows(ids, opts)
        if not s.qid and first then opts.selected = first; rows, chains = ns.QuestRows(ids, opts) end
        view:Set(rows, chains, s.qid or first, d, fresh)
    end
    return p
end

-- ------------------------------------------
-- La ficha
-- ------------------------------------------
local PANES = { overview = OverviewPane, quests = QuestPane, bosses = BossPane, map = MapPane, attune = AttunePane, sets = SetsPane, gate = GatePane }
local ICON = "Interface\\Icons\\"

local function Marks(s)
    local d = ns.StatePlace(s)
    if not d then return {} end
    if not d.size and ns.CanPeekQuests(d) then return { { "quests", L.TAB_QUESTS, "QuestLog" } }, "quests" end -- modo aventura, bloqueada
    local list, plan = { { "overview", L.TAB_OVERVIEW, ICON .. "INV_Misc_Book_09" } }, ns.Plan(d)
    local quests = d.size and ns.RaidQuests(d) or d.quests
    if #quests > 0 then
        list[2] = { "quests", L.TAB_QUESTS, "QuestLog", not d.size and plan.total > 0 and plan.finished .. "/" .. plan.total or #quests }
    end
    list[#list + 1] = { "bosses", L.TAB_BOSSES_LOOT, ICON .. "INV_Misc_Bone_HumanSkull_01", plan.bosses > 0 and plan.killed .. "/" .. plan.bosses or nil }
    if ns.DungeonMaps(d) then list[#list + 1] = { "map", L.MAP, "FullMap" } end
    if ns.RaidAttunement(d, UnitFactionGroup("player")) then list[#list + 1] = { "attune", L.RAID_TAB_ATTUNE, ICON .. "INV_Misc_Key_10" } end
    if #ns.ItemSetsIn(d) > 0 then list[#list + 1] = { "sets", L.LOOT_SETS, ICON .. "INV_Chest_Plate16", #ns.ItemSetsIn(d) } end
    if d.gate then list[#list + 1] = { "gate", L.GATE_TAB, ICON .. "INV_Misc_LockBox_1" } end
    for _, m in ipairs(list) do if m[1] == s.tab then return list, s.tab end end
    return list, list[1][1]
end

ns.Pages.dungeon = { section = function(s) return s.raid and "raids" or "dungeons" end, marks = Marks, place = function(s) return ns.StatePlace(s) end,
    pick = function(key) ns.Change({ tab = key, qid = ns.NONE, boss = ns.NONE, mapBoss = ns.NONE, mapQuest = ns.NONE }) end,
    create = function(host)
        local page = { frame = CreateFrame("Frame", nil, host), panes = {} }
        function page:Set(s, fresh)
            local d = ns.StatePlace(s)
            if not d then return ns.Go(s.raid and "raids" or "dungeons") end
            local _, tab = Marks(s)
            s.tab = tab
            local pane = self.panes[tab]
            if not pane then
                pane = PANES[tab](self.frame)
                pane.frame:SetAllPoints()
                self.panes[tab] = pane
            end
            for key, other in pairs(self.panes) do other.frame:SetShown(key == tab) end
            pane:Set(d, s, fresh)
        end
        return page
    end }
