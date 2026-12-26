local _, ns = ...
local L, K = ns.L, ns.Kit

-- ==========================================
-- BUSCADOR PARA TODO
-- ==========================================
-- Una caja, siempre arriba: mazmorras y bandas, jefes, misiones, objetos y secciones. El resultado señalado (con el
-- ratón, el mando o las flechas del teclado) sale en dorado; Intro lo abre.

local MAX_ROWS = 5

-- Sin mayúsculas ni tildes: "sima ignea" encuentra Sima Ígnea
local PLAIN = {}
for plain, list in pairs({ a = "áàâäãåÁÀÂÄÃÅą", e = "éèêëÉÈÊËęě", i = "íìîïÍÌÎÏ", o = "óòôöõøÓÒÔÖÕØ", u = "úùûüÚÙÛÜů",
    n = "ñÑńň", c = "çÇćč", s = "śš", z = "źżž", l = "łŁ", y = "ý", r = "ř", d = "ď", t = "ť" }) do
    for ch in list:gmatch("[\194-\244][\128-\191]+") do PLAIN[ch] = plain end
end
for i = 0, 31 do -- ruso: mayúsculas a minúsculas
    PLAIN["\208" .. string.char(144 + i)] = i < 16 and "\208" .. string.char(176 + i) or "\209" .. string.char(112 + i)
end
function ns.Fold(text)
    return ((text or ""):lower():gsub("[\194-\244][\128-\191]+", PLAIN))
end

local function Has(text, find) return text ~= nil and ns.Fold(text):find(find, 1, true) ~= nil end

-- Título de una misión sin pedírselo al servidor (son 1700): con el que haya
local function Title(id, q)
    return C_QuestLog.GetTitleForQuestID(id) or q.name
end

-- La primera vez que se busca, el juego va cargando los títulos que no tiene: 20 cada cuarto de segundo
local loading
local function LoadTitles()
    if loading ~= nil or not C_QuestLog.RequestLoadQuestByID then return end
    loading = {}
    local mine = UnitFactionGroup("player")
    for id, q in pairs(ns.Quests) do
        if ns.MatchesFaction(q, mine) and not C_QuestLog.GetTitleForQuestID(id) then loading[#loading + 1] = id end
    end
    if #loading == 0 then return end
    local ticker
    ticker = C_Timer.NewTicker(0.25, function()
        for _ = 1, 20 do
            local id = table.remove(loading)
            if not id then return ticker:Cancel() end
            C_QuestLog.RequestLoadQuestByID(id)
        end
    end)
end

local function Sections()
    local list = { { L.TAB_START, "home" }, { L.TAB_DUNGEONS, "dungeons" }, { L.TAB_RAIDS, "raids" }, { L.RAIDTIER_TITLE, "raids", "tier" },
        { L.LEGEND_TITLE, "raids", "legend" }, { L.TAB_QUESTS, "quests" }, { L.QUESTS_CLASS, "quests", "class" }, { L.QUESTS_EVENTS, "quests", "events" },
        { L.LOOT, "loot" }, { L.LOOT_FAVORITES, "loot", "fav" }, { L.TIER_TITLE, "loot", "sets" }, { L.TAB_WARDROBE, "loot", "wardrobe" },
        { L.TAB_COLLECT, "collection" }, { L.COL_CAT_MOUNT, "collection", "mount" }, { L.COL_CAT_PET, "collection", "pet" }, { L.COL_CAT_TOY, "collection", "toy" },
        { L.TAB_REALS, "collection", "reals" }, { L.TAB_CHARACTER, "character" }, { L.TAB_REPUTATIONS, "character", "rep" }, { L.TAB_PVP, "character", "pvp" },
        { L.RUN_HISTORY, "character", "runs" }, { L.NAV_HELP, "help" }, { L.MAP_MENU_OPTIONS, "options" } }
    return list
end

-- { { título, filas = { { title, sub, icon, quality, open }, ... } }, ... }, objetos por cargar
function ns.SearchAll(text)
    local find = ns.Fold(text:gsub("^%s+", ""):gsub("%s+$", ""))
    local groups = {}
    if #find < 2 then return groups, 0 end
    -- Hasta MAX_ROWS por grupo; primero los que empiezan por lo escrito
    local function Group(title, rows)
        table.sort(rows, function(a, b)
            local sa, sb = ns.Fold(a.title):sub(1, #find) == find, ns.Fold(b.title):sub(1, #find) == find
            if sa ~= sb then return sa end
            return a.title < b.title
        end)
        for i = #rows, MAX_ROWS + 1, -1 do rows[i] = nil end
        if #rows > 0 then groups[#groups + 1] = { title = title, rows = rows } end
    end

    local places, bosses = {}, {}
    local function Place(d, sub, open)
        local name = ns.DungeonName(d)
        if Has(name, find) or Has(d.name, find) or tContains(ns.DungeonsByAlias(text) or {}, d) then
            places[#places + 1] = { title = name, sub = sub, open = open, icon = d }
        end
        for i, boss in ipairs(ns.BossesOf(d)) do
            if boss.kind ~= "trash" and boss.kind ~= "recipes" then
                local bossName = ns.BossName(boss, d)
                if Has(bossName, find) or Has(boss.name, find) then
                    bosses[#bosses + 1] = { title = bossName, sub = name, sign = "skull", open = function() ns.ShowBoss(d, i) end }
                end
            end
        end
    end
    for _, d in ipairs(ns.Dungeons) do
        Place(d, L.LEVELS:format(d.minLevel, d.maxLevel), function() ns.OpenDungeon(d) end)
    end
    for _, raid in ipairs(ns.Raids) do
        Place(raid, L.RAID_PLAYERS:format(raid.size or 0), function() ns.OpenRaid(raid) end)
    end
    Group(L.SEARCH_PLACES, places)
    Group(L.TAB_BOSSES, bosses)

    local quests, faction = {}, ns.FactionFilter()
    for id, q in pairs(ns.Quests) do
        if ns.MatchesFaction(q, faction) and Has(Title(id, q), find) then
            local d = ns.DungeonOfQuest(id)
            quests[#quests + 1] = { title = Title(id, q), sign = "pick", sub = d and ns.DungeonName(d) or q.level and L.COL_LEVEL:format(q.level) or "",
                open = function() ns.ShowQuest(id) end }
        end
    end
    Group(L.TAB_QUESTS, quests)

    local items, left = {}, 0
    local rows, _, pending = ns.SearchLoot({ search = text })
    left = pending or 0
    for i = 1, math.min(#rows, 60) do
        local id = rows[i].id
        local info = ns.ItemInfo(id)
        if info.name then
            local src = (ns.ItemSources(id) or {})[1]
            local from = src and (src.boss and ns.BossName(ns.BossesOf(src.d)[src.boss], src.d) .. ", " .. ns.DungeonName(src.d)
                or src.quest and ns.QuestTitle(src.quest)) or nil
            items[#items + 1] = { title = info.name, sub = (info.kind or "") .. (from and " · " .. from or ""), itemIcon = info.icon,
                quality = info.quality, itemID = id, open = function() ns.OpenItemSource(id) end }
        end
    end
    Group(L.SEARCH_ITEMS, items)

    local sections = {}
    for _, s in ipairs(Sections()) do
        if Has(s[1], find) then
            sections[#sections + 1] = { title = s[1], sub = L.SEARCH_SECTION, sign = "right", open = function() ns.Go(s[2], { tab = s[3] }) end }
        end
    end
    Group(L.SEARCH_SECTIONS, sections)

    -- Por su nombre o por lo que hace: "sonido" lleva a la del aviso de raros
    local settings = {}
    for _, o in ipairs(ns.OptionList()) do
        if Has(o[1], find) or Has(o[2], find) then
            settings[#settings + 1] = { title = o[1], sub = o[5], sign = "options", open = function() ns.OpenOptions(o[3], true, o[4]) end }
        end
    end
    Group(L.MAP_MENU_OPTIONS, settings)
    return groups, left
end

-- ------------------------------------------
-- La caja y su lista
-- ------------------------------------------
local box, panel, list, blocker
local results, current = {}, nil -- las filas que se pulsan y la señalada: la que abre Intro
local mouseX, searched -- dónde estaba el ratón al salir la lista y qué se buscó
local function Select(row)
    if row == current then return end
    current = row
    list:Refresh()
end
local function Move(step)
    for i, row in ipairs(results) do
        if row == current then
            Select(results[(i - 1 + step) % #results + 1])
            return list:Reveal(current.key)
        end
    end
end

local KINDS = {
    head = { h = 26, new = function(f)
        f.text = K.Line1(f, 12, "gold")
        f.text:SetPoint("BOTTOMLEFT", 10, 5)
    end, set = function(f, row) f.text:SetText(row.text) end },
    note = { h = 30, new = function(f)
        f.text = K.Line1(f, 12, "soft")
        f.text:SetPoint("LEFT", 10, 0)
    end, set = function(f, row) f.text:SetText(row.text) end },
    result = { h = 40, gap = 5, button = true, new = function(f)
        K.RowSkin(f)
        f.icon = K.ItemIcon(f, 28)
        f.icon:SetPoint("LEFT", 8, 0)
        f.sign = f:CreateTexture(nil, "ARTWORK")
        f.sign:SetPoint("CENTER", f, "LEFT", 22, 0)
        f.title = K.Line1(f, 13, "white")
        f.title:SetPoint("TOPLEFT", 44, -7)
        f.title:SetPoint("TOPRIGHT", -10, -7)
        f.sub = K.Line1(f, 11, "soft")
        f.sub:SetPoint("TOPLEFT", 44, -23)
        f.sub:SetPoint("TOPRIGHT", -10, -23)
        f:SetScript("OnClick", function(self) K.Click(); self.row.open() end)
        K.Hook(f, "OnEnter", function(self)
            -- Que la lista aparezca bajo un ratón quieto no es señalar: Intro abre la primera
            if not (self:IsMouseOver() and mouseX == GetCursorPosition()) then Select(self.row) end
            if self.row.itemID then ns.ShowItemTooltip(self, self.row.itemID) end
        end)
        K.Hook(f, "OnLeave", function() GameTooltip:Hide() end)
    end, set = function(f, row)
        f.icon:SetShown(row.itemIcon ~= nil or row.icon ~= nil)
        f.sign:SetShown(row.sign ~= nil)
        if row.itemIcon then f.icon:Set(row.itemIcon, row.quality)
        elseif row.icon then f.icon:Set(nil); K.SetArt(f.icon.tex, row.icon, 28, 28)
        elseif row.sign then K.SetIcon(f.sign, row.sign); f.sign:SetSize(24, 24) end
        f.title:SetText(row.title)
        f.title:SetTextColor(K.C(row.itemIcon and K.Quality(row.quality, true) or "white"))
        f.sub:SetText(row.sub or "")
        f:SetOn(row == current)
    end },
}

local function Update()
    local text = box:GetText()
    if #text < 2 or not box:HasFocus() then panel:Hide(); blocker:Hide(); return end
    local groups, left = ns.SearchAll(text)
    -- Otra búsqueda empieza arriba y por la primera; si solo llegan más resultados, todo sigue donde estaba
    local same = text == searched
    local rows, height, before = {}, 0, same and current and current.title .. (current.sub or "")
    results, current, searched = {}, nil, text
    for _, g in ipairs(groups) do
        rows[#rows + 1] = { kind = "head", text = g.title }
        for _, r in ipairs(g.rows) do
            results[#results + 1] = r
            r.kind, r.key = "result", "r" .. #results
            if r.title .. (r.sub or "") == before then current = r end
            rows[#rows + 1] = r
        end
    end
    current = current or results[1]
    if left > 0 then rows[#rows + 1] = { kind = "note", text = L.LOOT_LOADING:format(left) }
    elseif #rows == 0 then rows[#rows + 1] = { kind = "note", text = L.SEARCH_NONE:format(text) } end
    for _, r in ipairs(rows) do height = height + KINDS[r.kind].h + (KINDS[r.kind].gap or 0) end
    panel:SetHeight(math.min(400, height + 14))
    mouseX = GetCursorPosition()
    panel:Show()
    blocker:Show()
    list:SetRows(rows, same)
end

function ns.HideSearch()
    if not box then return end
    box:ClearFocus()
    current, searched = nil, nil
    if box:GetText() ~= "" then box:SetText("") end
    panel:Hide()
    blocker:Hide()
end

function ns.CreateSearchBox(root, ui, width)
    box = CreateFrame("EditBox", nil, root, "SearchBoxTemplate")
    box:SetSize(width, 20)
    box:SetAutoFocus(false)
    box:SetMaxLetters(60)
    if box.Instructions then box.Instructions:SetText(L.SEARCH) end
    K.Tip(box, L.SEARCH_ALL)

    -- Debajo de la lista y encima del resto: un clic fuera la cierra
    blocker = CreateFrame("Button", nil, root)
    blocker:SetPoint("TOPLEFT", 0, -60)
    blocker:SetPoint("BOTTOMRIGHT")
    blocker:SetFrameLevel(root:GetFrameLevel() + 200)
    blocker:SetScript("OnClick", ns.HideSearch)
    blocker:Hide()
    panel = CreateFrame("Frame", nil, root)
    panel:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 0, -6)
    panel:SetWidth(380)
    panel:SetFrameLevel(root:GetFrameLevel() + 210)
    panel:EnableMouse(true)
    local back = K.Atlas(panel, "common-dropdown-bg", nil, nil, "BACKGROUND") -- el de los menús del juego
    back:SetPoint("TOPLEFT", -10, 8)
    back:SetPoint("BOTTOMRIGHT", 10, -14)
    K.Fill(panel, 0.03, 0.02, 0.015, 1, "BACKGROUND", 1):SetAllPoints() -- el del juego deja ver lo de detrás
    list = K.List(panel, KINDS)
    list:SetPoint("TOPLEFT", 8, -6)
    list:SetPoint("BOTTOMRIGHT", -4, 8)
    panel:Hide()

    local wait = 0 -- no se busca en cada letra, sino al parar un momento
    local function Later()
        wait = wait + 1
        local mine = wait
        C_Timer.After(0.12, function() if mine == wait then Update() end end)
    end
    box:HookScript("OnTextChanged", function(self) if self:HasFocus() then Later() end end)
    box:HookScript("OnEditFocusGained", function()
        LoadTitles()
        Later()
    end)
    box:SetScript("OnEscapePressed", ns.HideSearch)
    box:SetScript("OnEnterPressed", function()
        Update()
        if current then K.Click(); current.open() end
    end)
    if box.SetAltArrowKeyMode then box:SetAltArrowKeyMode(false) end
    box:HookScript("OnArrowPressed", function(_, key)
        if panel:IsShown() and (key == "UP" or key == "DOWN") then Move(key == "UP" and -1 or 1) end
    end)
    box:SetScript("OnTabPressed", function() Move(IsShiftKeyDown() and -1 or 1) end)
    ui.search, ui.searchBox, ui.searchPanel, ui.searchList = box, box, panel, list
end

-- Llegan nombres de objetos o de misiones: la lista abierta se completa
function ns.RefreshSearch() if panel and panel:IsShown() then Update() end end
