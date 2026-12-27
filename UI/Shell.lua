local _, ns = ...
local L, K = ns.L, ns.Kit

-- ==========================================
-- LA VENTANA
-- ==========================================
-- El marco de metal del juego. Se navega siempre por los mismos dos sitios, los dos con nombre:
--   abajo, las siete secciones (las pestañas del juego);
--   a la derecha, los marcapáginas: lo que hay dentro de la sección o de la mazmorra abierta.
-- Arriba, Atrás, dónde estás, un buscador para todo y la facción. Cada pantalla es una página (ns.Pages[clave]):
--   section   la sección que se ilumina abajo (o una función del estado que la da)
--   marks     function(estado) -> { { clave, texto, icono, número }, ... }, la elegida; pick(clave): qué hace pulsar uno
--   place     function(estado) -> la mazmorra o banda abierta (sale en "dónde estás")
--   create(host) -> { frame, Set = function(self, estado, nueva) }   nueva: acabas de llegar (no es un refresco)
-- estado = { p = clave, ... }: lo que se está viendo. ns.Go apunta la pantalla de antes en "Atrás";
-- ns.Change cambia algo de la misma (la página, la misión elegida).

local W, H, HEAD, GUIDE_H = 920, 575, 62, 46
local frame, ui
local state, history = nil, {}

-- ------------------------------------------
-- Filtros compartidos
-- ------------------------------------------
local filters = { faction = nil, search = "" }
function ns.FactionFilter() return filters.faction end

-- Lo que marca el jugador se recuerda por personaje, también tras /reload
function ns.SetFilter(key, value)
    filters[key] = value
    if key ~= "search" and ns.char then
        ns.char.filters = ns.char.filters or {}
        if key == "faction" and value == nil then ns.char.filters.faction = "Both" else ns.char.filters[key] = value end
    end
    if key == "faction" and ui.faction then ui.faction:Sync() end
    ns.RefreshUI()
end

-- Al abrir por primera vez: lo guardado o, sin elegir nunca facción, la tuya
local function LoadFilters()
    local saved = ns.char.filters or {}
    for key, value in pairs(saved) do filters[key] = value end
    if saved.faction == "Both" then
        filters.faction = nil
    elseif not saved.faction and ns.db.autoFaction ~= false then
        filters.faction = UnitFactionGroup("player")
    end
end

-- ------------------------------------------
-- Ir de una pantalla a otra
-- ------------------------------------------
local function Render(fresh)
    if not (frame and frame:IsShown() and state) then return end
    ns.memo = { at = GetTime(), done = {}, status = {}, reason = {}, open = {} } -- Core/QuestStatus.lua
    local def = ns.Pages[state.p]
    local page = ui.pages[state.p]
    if not page then
        page = def.create(ui.content)
        page.frame:SetAllPoints(ui.content)
        ui.pages[state.p] = page
    end
    for key, other in pairs(ui.pages) do other.frame:SetShown(key == state.p) end
    ui.UpdateGuide()
    page:Set(state, fresh)
    ui.UpdateNav(def) -- después: la página puede haber elegido qué enseñar
    ns.memo = nil
end

function ns.State() return state end
function ns.WindowParts() return ui end -- para el recorrido (UI/ExtraPages.lua) y las pruebas
function ns.RefreshUI() Render(false); ns.RefreshSearch() end

local function Open()
    if not frame then ui.Create() end
    if not frame:IsShown() then frame:Show() end
end

function ns.Go(p, args)
    local new = args or {}
    new.p = p
    if not frame then ui.Create() end
    if state and not ns.touring then
        local same = state.p == p
        for k, v in pairs(new) do same = same and state[k] == v end
        if not same then
            history[#history + 1] = state
            if #history > 40 then table.remove(history, 1) end
        end
    end
    state = new
    ns.HideSearch()
    if frame:IsShown() then Render(true) else frame:Show() end -- OnShow pinta
end

-- La misma pantalla con otra página, otra misión... (sin pasar por Atrás)
function ns.Change(args)
    for k, v in pairs(args) do
        if v == ns.NONE then state[k] = nil else state[k] = v end
    end
    Render(true)
end
ns.NONE = {}

function ns.CanGoBack() return #history > 0 end
function ns.GoBack()
    if #history == 0 then return false end
    state = table.remove(history)
    K.Page()
    ns.HideSearch()
    Render(true)
    return true
end

-- ------------------------------------------
-- Construcción
-- ------------------------------------------
local function SavePosition()
    local point, _, relPoint, x, y = frame:GetPoint()
    local w = ns.db.window
    w.point, w.relPoint, w.x, w.y = point, relPoint, x, y
end

function ns.ApplyScale() if frame then frame:SetScale(ns.db.scale) end end

-- Abajo, las secciones. ready: "?" del juego cuando hay algo que entregar
local SECTIONS = { { "home", "TAB_START" }, { "dungeons", "TAB_DUNGEONS" }, { "raids", "TAB_RAIDS" }, { "quests", "TAB_QUESTS" },
    { "loot", "LOOT" }, { "collection", "TAB_COLLECT" }, { "character", "TAB_CHARACTER" } }

local function CreateTabs()
    ui.nav = {}
    local tabs = {}
    for i, def in ipairs(SECTIONS) do
        local t = CreateFrame("Button", "DungeonQuestAtlasTab" .. i, frame, "PanelTabButtonTemplate")
        t:SetID(i)
        t.Text:SetText(L[def[2]])
        local over = CreateFrame("Frame", nil, t) -- el marco de la ventana va en el nivel 500 y la taparía
        over:SetAllPoints()
        over:SetFrameLevel(511)
        t.mark = K.Icon(over, "give", 18, 18, "OVERLAY")
        t.mark:SetPoint("TOPRIGHT", 4, 6)
        t.mark:Hide()
        t:SetScript("OnClick", function()
            if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
            ns.OpenSection(def[1])
        end)
        if i == 1 then t:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 14, 2) else t:SetPoint("LEFT", tabs[i - 1], "RIGHT", 4, 0) end
        tabs[i], ui.nav[def[1]] = t, t
    end
    -- La plantilla las mide al enseñarse con estos datos del marco. Las largas (ruso, alemán) se reparten el ancho
    local width, room = 0, W - 30 - 4 * #tabs
    frame.tabPadding = 16
    for _, t in ipairs(tabs) do PanelTemplates_TabResize(t, 16); width = width + t:GetWidth() end
    if width > room then frame.tabPadding, frame.maxTabWidth = 0, room / #tabs end
    for _, t in ipairs(tabs) do PanelTemplates_TabResize(t, frame.tabPadding, nil, nil, frame.maxTabWidth) end
end

function ns.OpenSection(key)
    ns.Go(key)
end

-- A la derecha, los marcapáginas: icono y nombre
local MARK_W, MARK_H = 142, 44
local function CreateMark(i)
    local b = CreateFrame("Button", nil, frame)
    b:SetSize(MARK_W, MARK_H)
    b:SetPoint("TOPLEFT", frame, "TOPRIGHT", -1, -70 - (i - 1) * (MARK_H + 5))
    b:SetFrameLevel(math.max(0, frame:GetFrameLevel() - 1))
    b.back = K.Slice(b, "common-sidetab", 4, 18, 20, 18, "BACKGROUND", 0, 0.8)
    b.back:SetOutset(0, 3, 5, 3)
    b.over = K.Slice(b, "common-sidetab-hover", 14, 18, 20, 18, "BORDER", 0, 0.8)
    b.over:SetOutset(6, 3, 5, 3)
    b.over:SetShown(false)
    b.on = K.Slice(b, "common-sidetab-selected", 14, 18, 20, 18, "BORDER", 1, 0.8)
    b.on:SetOutset(6, 3, 5, 3)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(30, 30)
    b.icon:SetPoint("LEFT", 9, 0)
    b.label = K.Text(b, 12, "gold")
    b.label:SetPoint("LEFT", 46, 0.5)
    b.label:SetMaxLines(2)
    b.label:SetSpacing(1)
    b.count = K.Line1(b, 11, "soft")
    b.count:SetPoint("RIGHT", -13, 0)
    b:SetScript("OnEnter", function(self) self.over:SetShown(not self.selected); K.Ink(self.label, "white") end)
    b:SetScript("OnLeave", function(self) self.over:SetShown(false); K.Ink(self.label, self.selected and "white" or "gold") end)
    b:SetScript("OnMouseDown", function(self) self.icon:SetPoint("LEFT", 10, -1) end)
    b:SetScript("OnMouseUp", function(self) self.icon:SetPoint("LEFT", 9, 0) end)
    b:SetScript("OnClick", function(self) K.Page(); self.pick(self.key) end)
    ui.marks[i] = b
    return b
end

-- Si el nombre cabe en dos líneas sin partir palabras
local function Fits(text, room)
    for word in text:gmatch("%S+") do if K.TextWidth(word, 12) > room then return false end end
    return K.TextHeight(text, 12, room) < 36
end

local function UpdateMarks(def)
    local list, current = nil, nil
    if def.marks then list, current = def.marks(state) end
    list = list and #list > 1 and list or {}
    -- Todos del mismo ancho: el que pida el más largo (alemán, sueco...)
    local wide = MARK_W
    for _, m in ipairs(list) do
        local count = m[4] and K.TextWidth(tostring(m[4]), 11) + 5 or 0
        while wide < 210 and K.TextWidth(m[2], 12) > wide - 56 and not Fits(m[2], wide - 56 - count) do wide = wide + 8 end
    end
    for i, m in ipairs(list) do
        local b = ui.marks[i] or CreateMark(i)
        b.key, b.pick, b.selected = m[1], def.pick or function(key) ns.Change({ tab = key }) end, m[1] == current
        b.on:SetShown(b.selected)
        b.icon:SetTexture(tonumber(m[3]) or m[3]:find("\\") and m[3] or K.TabIcon(m[3]))
        b.icon:SetTexCoord(0.04, 0.96, 0.04, 0.96)
        b.count:SetText(m[4] or "")
        -- El número va debajo del nombre si este cabe en una línea; si no, a su derecha
        b:SetWidth(wide)
        local room, count = wide - 56, m[4] and math.ceil(b.count:GetUnboundedStringWidth()) + 5 or 0
        local under = count > 0 and K.TextWidth(m[2], 12) <= room
        b.label:SetWidth(under and room or room - count)
        b.label:SetText(m[2])
        b.label:SetPoint("LEFT", 46, under and 8 or 0.5)
        b.count:ClearAllPoints()
        if under then b.count:SetPoint("LEFT", 46, -8) else b.count:SetPoint("RIGHT", -13, 0) end
        K.Ink(b.label, b.selected and "white" or "gold")
        b:Show()
    end
    for i = #list + 1, #ui.marks do ui.marks[i]:Hide() end
    ui.markCount = #list
    if ui.pad then ui.pad.Place() end
end

-- Arriba, dónde estás: "Mazmorras > Zul'Farrak v" con las migas del juego. El desplegable lleva a otra
local function PlaceList()
    local list, raid = {}, state.raid
    for i, d in ipairs(raid and ns.Raids or ns.Dungeons) do
        if raid or not ns.IsDungeonHidden(d) then
            list[#list + 1] = { text = ns.DungeonName(d), id = i, func = function()
                ui.crumbs.key = nil -- las migas quitan las de detrás antes de llamar
                if raid then ns.OpenRaid(d, nil, state.tab) else ns.OpenDungeon(d, state.tab) end
            end }
        end
    end
    return list
end

-- La mazmorra o banda de al lado, en el orden del desplegable y sin las ocultas ni las bloqueadas (modo aventura)
local function Neighbour(delta)
    local place = state and ns.Pages[state.p].place and ns.Pages[state.p].place(state)
    local list, at = {}, nil
    for _, d in ipairs(place and (place.size and ns.Raids or ns.Dungeons) or {}) do
        if d == place or not (ns.IsDungeonHidden(d) or ns.IsDungeonLocked(d)) and ns.MatchesFaction(d, ns.FactionFilter()) then list[#list + 1] = d end
        if d == place then at = #list end
    end
    return at and list[at + delta]
end

-- Sigue en la misma página: de los jefes de una a los de la otra
function ns.StepPlace(delta)
    local d = Neighbour(delta)
    if not d then return end
    K.Page()
    if d.size then ns.OpenRaid(d, nil, state.tab) else ns.OpenDungeon(d, state.tab) end
end

local function UpdateCrumbs(def, section)
    local nav, place = ui.crumbs, def.place and def.place(state)
    nav:SetPoint("RIGHT", ui.searchBox, "LEFT", place and -62 or -12, 0)
    for delta, b in pairs(ui.step) do
        b:SetShown(place ~= nil)
        b:SetEnabled(Neighbour(delta) ~= nil)
    end
    local label = section == "options" and L.MAP_MENU_OPTIONS or L.NAV_HELP
    for _, s in ipairs(SECTIONS) do if s[1] == section then label = L[s[2]] end end
    local key = label .. ">" .. (place and place.key or "")
    if nav.key == key then return end
    nav.key = key
    if not NavBar_Reset then return nav.text:SetText(label .. (place and " > " .. ns.DungeonName(place) or "")) end
    NavBar_Reset(nav)
    local home = nav.homeButton
    home:SetText(label)
    -- Lo que hace su plantilla al crearse: la flecha queda siempre a la derecha del texto
    local width = math.min(128, (home.text or home:GetFontString()):GetUnboundedStringWidth() + 50)
    for i, t in ipairs({ home:GetNormalTexture(), home:GetPushedTexture(), home:GetHighlightTexture() }) do
        t:SetTexCoord(0.703125 - width / 512, 0.703125, 0.0078125 + (i - 1) * 0.25, 0.2421875 + (i - 1) * 0.25)
    end
    home:SetWidth(width)
    home.myclick = function() nav.key = nil; ns.OpenSection(section) end
    if place then
        NavBar_AddButton(nav, { name = ns.DungeonName(place), OnClick = function() nav.key = nil; ns.Change({ tab = ns.NONE, qid = ns.NONE, boss = ns.NONE }) end, listFunc = PlaceList })
        -- Si no cabe ni él solo, el juego lo esconde: en letra pequeña y, si ni así, con "..."
        local b, room = nav.navList[#nav.navList], nav:GetWidth() - nav.widthBuffer - nav.overflowButton:GetWidth() - 53
        b.text:SetWidth(0)
        b.text:SetFontObject(GameFontNormal)
        if b.text:GetUnboundedStringWidth() > room then b.text:SetFontObject(GameFontNormalSmall) end
        if b.text:GetUnboundedStringWidth() > room then b.text:SetWidth(room) end
        b:SetWidth(math.min(room, b.text:GetUnboundedStringWidth()) + 53)
        NavBar_CheckLength(nav)
    end
end

-- Con mando, como las ventanas del juego: LB y RB pasan de sección, LT y RT de marcapáginas, sus iconos salen al lado
-- y la ventana se ilumina
local function PadTabs(delta)
    local at = 0
    for i, s in ipairs(SECTIONS) do if s[1] == ui.section then at = i end end
    ns.OpenSection(SECTIONS[(at - 1 + delta) % #SECTIONS + 1][1])
    return true
end
local function PadPages(delta)
    local n = ui.markCount or 0
    if n == 0 or delta == 0 then return n > 0 end
    for i = 1, n do
        if ui.marks[i].selected then ui.marks[(i - 1 + delta) % n + 1]:Click() return true end
    end
end
local function PadActive(on)
    ui.padOn = on
    if not ui.pad then
        if not on then return end
        local p = CreateFrame("Frame", nil, frame)
        p:SetAllPoints()
        K.Slice(p, "gamepad-uiframemetal-largeportrait-focus", 78, 78, 78, 30, "BACKGROUND"):SetOutset(20, 24, 14, 14)
        local big = CreateFrame("Frame", nil, p) -- los iconos de los botones van en el texto, a tamaño fijo
        big:SetScale(1.7)
        big:SetAllPoints(frame)
        local function Key(key)
            local t = K.Text(big, 12, "white")
            t:SetText(GetBindingText and GetBindingText(key, "KEY_", true) or key)
            return t
        end
        local lb, rb, lt, rt = Key("PADLSHOULDER"), Key("PADRSHOULDER"), Key("PADLTRIGGER"), Key("PADRTRIGGER")
        lb:SetPoint("RIGHT", ui.nav[SECTIONS[1][1]], "LEFT", -3, 0)
        rb:SetPoint("LEFT", ui.nav[SECTIONS[#SECTIONS][1]], "RIGHT", 4, 0)
        function p.Place()
            local n = ui.markCount or 0
            lt:SetShown(n > 0)
            rt:SetShown(n > 0)
            if n == 0 then return end
            lt:SetPoint("BOTTOM", ui.marks[1], "TOP", 0, 4)
            rt:SetPoint("TOP", ui.marks[n], "BOTTOM", 0, -5)
        end
        ui.pad = p
        p.Place()
    end
    ui.pad:SetShown(on and not ns.touring) -- en el recorrido, LB y RB pasan de parada
end

local function UpdateNav(def)
    local section = type(def.section) == "function" and def.section(state) or def.section
    ui.section = section
    for key, t in pairs(ui.nav) do
        if key == section then
            PanelTemplates_SelectTab(t)
            t:Enable() -- dentro de una mazmorra, pulsar su sección vuelve a la lista
            t.Text:SetFontObject(GameFontHighlightSmall)
        else
            PanelTemplates_DeselectTab(t)
            t.Text:SetFontObject(GameFontNormalSmall) -- la plantilla solo lo repone si estaba desactivada
        end
    end
    ui.nav.quests.mark:SetShown(#ns.ReadyQuests() > 0)
    UpdateMarks(def)
    UpdateCrumbs(def, section)
    ui.back:SetEnabled(#history > 0)
end

-- Al pie, mientras hay un marcador: a dónde te lleva la flecha, siguiente parada y parar
local function CreateGuide()
    local g = CreateFrame("Frame", nil, frame)
    g:SetPoint("BOTTOMLEFT", 8, 8)
    g:SetPoint("BOTTOMRIGHT", -8, 8)
    g:SetHeight(GUIDE_H - 6)
    local back = K.Atlas(g, "common-button-list-mid2", nil, nil, "BACKGROUND")
    back:SetPoint("TOPLEFT", -3, 3)
    back:SetPoint("BOTTOMRIGHT", 3, -3)
    local pin = K.Icon(g, "pin", 32)
    pin:SetPoint("LEFT", 12, 0)
    g.stop = K.Button(g, nil, L.GUIDE_STOP, function() ns.ClearMarkers() end)
    g.stop:SetPoint("RIGHT", -12, 0)
    g.next = K.Button(g, nil, L.ATTUNE_NEXT, function()
        -- La siguiente en la lista: la flecha va siempre a la última que se añadió
        local list, target = ns.Markers(), ns.Target()
        for i, m in ipairs(list) do
            if m == target then return ns.SetTarget(list[i - 1] or list[#list]) end
        end
    end)
    g.next:SetPoint("RIGHT", g.stop, "LEFT", -8, 0)
    g.title = K.Line1(g, 13, "gold")
    g.title:SetPoint("TOPLEFT", 52, -6)
    g.sub = K.Line1(g, 12, "white")
    g.sub:SetPoint("TOPLEFT", 52, -22)
    ui.guide = g
end

local function UpdateGuide()
    local m = ns.Target()
    ui.guide:SetShown(m and true or false)
    ui.content:SetPoint("BOTTOMRIGHT", -5, 5 + (m and GUIDE_H or 0))
    if not m then return end
    local count, at = #ns.Markers(), 1
    for i, other in ipairs(ns.Markers()) do if other == m then at = count - i + 1 end end
    local text = m.questID and (m.kind == "end" and L.GUIDE_TURN_IN or L.GUIDE_PICK_UP):format(ns.QuestTitle(m.questID))
        or m.kind == "entrance" and L.GUIDE_ENTER:format(m.title or "") or m.title or ""
    local where = ns.ZoneName(m.mapID) .. " " .. ns.FormatCoords(m)
    if m.questID and m.title then where = m.title .. ", " .. where end
    local g = ui.guide
    g.title:SetText(text)
    g.sub:SetText(where .. (count > 1 and " · " .. L.GUIDE_STOP_N:format(at, count) or ""))
    g.next:SetShown(count > 1)
    local width = g:GetWidth() - 52 - 12 - g.stop:GetWidth() - (count > 1 and g.next:GetWidth() + 8 or 0) - 12
    g.title:SetWidth(width)
    g.sub:SetWidth(width)
end
function ns.UpdateGuideBar() if frame and frame:IsShown() then UpdateGuide() end end

-- Arriba: Atrás, dónde estás, el buscador y la facción; en el título, ayuda y opciones
local function CreateHeader()
    ui.back = CreateFrame("Button", nil, frame)
    ui.back:SetSize(30, 30)
    ui.back:SetPoint("TOPLEFT", 60, -25)
    local path = "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-"
    ui.back:SetNormalTexture(path .. "Up")
    ui.back:SetPushedTexture(path .. "Down")
    ui.back:SetDisabledTexture(path .. "Disabled")
    ui.back:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    ui.back:SetScript("OnClick", ns.GoBack)
    K.Tip(ui.back, L.PAD_BACK)

    -- La facción, con su emblema: la tuya primero
    local mine = K.Side()
    local other = mine == "Alliance" and "Horde" or "Alliance"
    local names = { Alliance = L.FACTION_ALLIANCE, Horde = L.FACTION_HORDE }
    ui.faction = K.Segment(frame, { { mine, names[mine], mine }, { other, names[other], other }, { "Both", L.FACTION_BOTH, { mine, other } } },
        function() return filters.faction or "Both" end,
        function(value) ns.SetFilter("faction", value ~= "Both" and value or nil) end)
    ui.faction:SetPoint("TOPRIGHT", -12, -28)
    ns.CreateSearchBox(frame, ui, 162)
    ui.searchBox:SetPoint("RIGHT", ui.faction, "LEFT", -14, 0)

    local nav
    if NavBar_Initialize then
        nav = CreateFrame("Frame", nil, frame, "NavBarTemplate")
        NavBar_Initialize(nav, "NavButtonTemplate", { name = L.TAB_START, OnClick = ns.Nothing }, nav.home, nav.overflow)
    else
        nav = CreateFrame("Frame", nil, frame)
        nav.text = K.Line1(nav, 13, "gold")
        nav.text:SetPoint("LEFT", 6, 0)
    end
    nav:SetHeight(34)
    nav:SetPoint("TOPLEFT", 94, -23)
    nav:SetPoint("RIGHT", ui.searchBox, "LEFT", -12, 0)
    nav:SetHeight(34)
    ui.crumbs = nav
    -- Con una mazmorra o banda abierta, la anterior y la siguiente
    ui.step = {}
    for i, delta in ipairs({ -1, 1 }) do
        ui.step[delta] = K.IconButton(frame, i == 1 and "left" or "right", 20, 22, function()
            local d = Neighbour(delta)
            if not d then return end
            local label = d.size and (i == 1 and L.PREV_RAID or L.NEXT_RAID) or (i == 1 and L.PREV_DUNGEON or L.NEXT_DUNGEON)
            return K.X("gold", label) .. "\n" .. ns.DungeonName(d)
        end, function() ns.StepPlace(delta) end)
        ui.step[delta]:SetPoint("LEFT", nav, "RIGHT", 2 + (i - 1) * 25, 0)
    end

    local help = K.IconButton(frame, "options", 17, 18, L.MAP_MENU_OPTIONS, function() ns.Go("options") end)
    help:SetPoint("TOPRIGHT", -30, -3)
    help:SetFrameLevel(511)
    local ask = K.IconButton(frame, "QuestTurnin", 20, 20, L.NAV_HELP, function() ns.Go("help") end)
    ask:SetPoint("RIGHT", help, "LEFT", -4, 0)
    ask:SetFrameLevel(511)
    -- El papel claro o el oscuro, de un clic: una luna para pasar al oscuro y un sol para volver
    local dark = ns.IsDarkTheme()
    local theme = K.IconButton(frame, "options", 18, 18, (dark and L.THEME_LIGHT or L.THEME_DARK) .. "\n" .. L.THEME_TOOLTIP,
        function() ns.SetLook(dark and "parchment" or "dark") end)
    for _, t in ipairs({ theme.icon, theme.over }) do t:SetTexture(ns.IMG .. (dark and "theme_sun" or "theme_moon")); t:SetTexCoord(0, 1, 0, 1) end
    theme:SetPoint("RIGHT", ask, "LEFT", -4, 0)
    theme:SetFrameLevel(511)
    ui.options, ui.help, ui.theme = help, ask, theme
end

local function CreateMainFrame()
    ui.pages, ui.marks = {}, {}
    frame = K.Panel("DungeonQuestAtlasFrame", W, H)
    K.root, ui.root = frame, frame
    local w = ns.db.window
    frame:SetPoint(w.point or "CENTER", UIParent, w.relPoint or "CENTER", w.x or 0, w.y or 0)
    frame:SetClampRectInsets(0, 100, 0, -30) -- los marcapáginas y las pestañas también dentro de la pantalla
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        SavePosition()
    end)
    frame:SetScale(ns.db.scale)
    ui.content = CreateFrame("Frame", nil, frame)
    ui.content:SetPoint("TOPLEFT", 5, -HEAD)
    ui.content:SetPoint("BOTTOMRIGHT", -5, 5)
    -- La sombra y las cantoneras de los paneles de Forever, por encima de la página
    local inside = CreateFrame("Frame", nil, ui.content)
    inside:SetAllPoints()
    inside:SetFrameLevel(ui.content:GetFrameLevel() + 60)
    local edge = K.Atlas(inside, "common-insideframe", nil, nil, "OVERLAY")
    edge:SetPoint("TOPLEFT", -3, 3)
    edge:SetPoint("BOTTOMRIGHT", 3, -3)
    ui.inside = inside

    CreateHeader()
    CreateTabs()
    CreateGuide()
    -- Con mando (UI/GamepadNav.lua): B cierra el buscador, vuelve atrás y, en la primera pantalla, cierra
    function frame.padScope() return ui.searchPanel:IsShown() and ui.searchPanel or nil end
    local function Searching() return ui.searchPanel:IsShown() or ui.searchBox:HasFocus() end
    function frame.padCanGoBack() return Searching() or ns.CanGoBack() end
    function frame.padGoBack()
        if not Searching() then return ns.GoBack() end
        ns.HideSearch()
        return true
    end
    frame.padTabs, frame.padPages, frame.padActive, frame.padStart = PadTabs, PadPages, PadActive, ui.content
    ns.EnableRightDragScale(frame, { frame }, function(scale) -- clic derecho mantenido y arrastrar: tamaño
        ns.db.scale = scale
        SavePosition()
    end)
    frame:HookScript("OnMouseUp", function(_, button) if button == "Button4" then ns.GoBack() end end)
    frame:SetScript("OnShow", function()
        ns.AskCalendar()
        if RequestRaidInfo then pcall(RequestRaidInfo) end -- los jefes de banda de esta semana (UI/Raids.lua)
        Render(true)
    end)
    frame:SetScript("OnHide", function() ns.HideSearch(); if ns.StopLootLoader then ns.StopLootLoader() end end)
end
ui = { Create = function() LoadFilters(); CreateMainFrame() end, UpdateNav = UpdateNav, UpdateGuide = UpdateGuide }

-- Lo que llevas, tus monedas, reputaciones y apariencias cambian las marcas de casi todas las páginas
for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "CURRENCY_DISPLAY_UPDATE", "UPDATE_FACTION", "TRANSMOG_COLLECTION_UPDATED" }) do
    ns.On(event, function() if frame and frame:IsShown() then ns.RequestRefresh() end end)
end

-- Rehace la ventana (idioma o aspecto): los textos y colores se ponen al construirla
function ns.RebuildMainFrame()
    if not frame then return end
    local shown = frame:IsShown()
    frame:Hide()
    for i = #K.windows, 1, -1 do -- y las sueltas, la próxima vez que se abran
        local win = table.remove(K.windows, i)
        win:Hide()
        win.stale = true
    end
    CreateMainFrame()
    frame:SetShown(shown)
end

StaticPopupDialogs["DQA_LANGUAGE_RELOAD"] = {
    text = "%s", button1 = RELOADUI, button2 = CANCEL,
    OnAccept = function() (C_UI and C_UI.Reload or ReloadUI)() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
-- Idioma de la ventana ("auto" = el del juego)
function ns.SetLanguage(code)
    ns.db.language = code
    -- Al cargar solo se leyeron el idioma del juego y el que estaba elegido
    if code ~= "auto" and not ns.LOCALES[code] then
        StaticPopup_Show("DQA_LANGUAGE_RELOAD", VIDEO_OPTIONS_NEED_UIRELOAD or RELOADUI)
        return
    end
    ns.ApplyLanguage(code)
    ns.RebuildMainFrame()
end

-- ------------------------------------------
-- Esc cierra las ventanas de DQA, de una en una
-- ------------------------------------------
-- Nunca con RegisterGameMenuEscHandler: llamarla desde un addon contamina Blizzard_GameMenuEsc (4.03). La ventana
-- recibe el teclado: Esc la cierra y no llega al juego; las demás teclas siguen al juego. En combate
-- SetPropagateKeyboardInput está restringida: queda UISpecialFrames. Fuera la ventana de la partida (protegida)
-- y el plano en pantalla.
local ESC_FRAMES = { "DungeonQuestAtlasCopyDialog", "DungeonQuestAtlasModeChooser", "DungeonQuestAtlasDressingRoom",
    "DungeonQuestAtlasRollHistory", "DungeonQuestAtlasFrame" }
function ns.CloseOnEscape()
    for _, name in ipairs(ESC_FRAMES) do
        local f = _G[name]
        if f and f.IsShown and f:IsShown() then
            f:Hide()
            return true
        end
    end
    return false
end
function ns.HookEscape(f)
    if not (f.EnableKeyboard and f.SetPropagateKeyboardInput) then return end
    if InCombatLockdown() then -- abierta por primera vez en combate: se pone al salir
        local wait = CreateFrame("Frame")
        wait:RegisterEvent("PLAYER_REGEN_ENABLED")
        wait:SetScript("OnEvent", function(self)
            self:UnregisterAllEvents()
            ns.HookEscape(f)
        end)
        return
    end
    f:EnableKeyboard(true)
    f:SetPropagateKeyboardInput(true)
    f:SetScript("OnKeyDown", function(self, key)
        if InCombatLockdown() then return end
        local tour, esc = ns.TourKey(key), key == "ESCAPE" -- con el recorrido abierto, las teclas son suyas
        self:SetPropagateKeyboardInput(not (tour or esc))
        if esc and not tour then ns.CloseOnEscape() end
    end)
end

-- ------------------------------------------
-- Entradas desde fuera (chat, minimapa, mapa, tooltips, partida)
-- ------------------------------------------
-- /dqa y el minimapa: la primera vez de la sesión, Inicio; luego, donde lo dejaste
function ns.ToggleMainFrame()
    if frame and frame:IsShown() then return frame:Hide() end
    state = state or { p = "home" }
    Open()
    frame:Raise()
    if not ns.db.tourSeen then
        ns.db.tourSeen = true
        if ns.StartTour then ns.StartTour() end
    end
end

function ns.OpenDungeon(d, tab)
    if ns.IsPageClosed(d) then -- modo aventura (UI/JournalMode.lua)
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_QUEST_FAILED) end
        return ns.Print(ns.LockedHint(d))
    end
    ns.char.dungeon = d.key -- la que se mira: BossKills la usa para saber el ala
    ns.Go("dungeon", { key = d.key, tab = ns.CanPeekQuests(d) and "quests" or tab })
end

function ns.OpenRaid(raid, boss, tab, questID)
    ns.Go("dungeon", { key = raid.key, raid = true, tab = tab or (boss and "bosses") or (questID and "quests"), boss = boss, qid = questID })
end

-- La mazmorra o banda de una pantalla
function ns.StatePlace(s)
    s = s or state
    if not (s and s.key) then return end
    if s.raid then
        for _, raid in ipairs(ns.Raids) do if raid.key == s.key then return raid end end
    end
    return ns.DungeonByKey[s.key]
end

function ns.ShowBoss(d, index)
    if d.size then return ns.OpenRaid(d, index, "bosses") end
    if ns.IsPageClosed(d) or ns.CanPeekQuests(d) then return ns.OpenDungeon(d) end
    ns.char.dungeon = d.key
    ns.Go("dungeon", { key = d.key, tab = "bosses", boss = index })
end

function ns.ShowQuest(id)
    local q = ns.Quests and ns.Quests[id]
    for _, raid in ipairs(ns.Raids) do
        if tContains(raid.quests or {}, id) then return ns.OpenRaid(raid, nil, "quests", id) end
    end
    local d = ns.DungeonOfQuest(id)
    if d and not ns.IsPageClosed(d) then
        ns.char.dungeon = d.key
        return ns.Go("dungeon", { key = d.key, tab = "quests", qid = id })
    end
    ns.Go("quests", { tab = ns.IsClassQuest and ns.IsClassQuest(q) and "class" or q and q.event and "events" or "all", qid = id })
end

function ns.ShowDungeonMap(d, bossIndex)
    if not ns.DungeonMaps(d) then return end
    if not d.size then ns.char.dungeon = d.key end
    ns.Go("dungeon", { key = d.key, raid = d.size and true or nil, tab = "map", mapBoss = bossIndex })
end

-- Misión que se coge ("start") o se entrega ("end") dentro: el plano en su planta con la marca latiendo
function ns.ShowQuestOnDungeonMap(d, questID, act)
    local floor = ns.DungeonMaps(d) and ns.QuestSpotFloor(d, questID, act)
    if not floor then return false end
    ns.Go("dungeon", { key = d.key, raid = d.size and true or nil, tab = "map", mapQuest = questID, floor = floor })
    return true
end

-- ==========================================
-- CAJA PARA COPIAR (Wowhead y /dqa export)
-- ==========================================
-- Un addon no puede abrir el navegador ni escribir en el portapapeles: el texto queda seleccionado para Ctrl+C.
local dialog
function ns.ShowCopyDialog(title, text)
    if not dialog or dialog.stale then
        local body
        dialog, body = K.Window("DungeonQuestAtlasCopyDialog", 520, 300, nil, "FULLSCREEN_DIALOG")
        K.Sheet(body)
        local hint = K.Line1(body, 12, "dim")
        hint:SetPoint("BOTTOMLEFT", 24, 14)
        hint:SetText(L.COPY_HINT)
        local scroll = ns.CreateScrollFrame(body)
        scroll:SetPoint("TOPLEFT", 56, -16)
        scroll:SetPoint("BOTTOMRIGHT", -30, 34)
        local box = CreateFrame("EditBox", nil, scroll)
        box:SetMultiLine(true)
        box:SetFontObject(K.Font("body", 13))
        box:SetTextColor(K.C("text"))
        box:SetSize(410, 180)
        box:SetAutoFocus(true)
        box:SetScript("OnEscapePressed", function() dialog:Hide() end)
        box:SetScript("OnTextChanged", function(self, user) -- solo para copiar: lo que se edite se deshace
            if user then self:SetText(dialog.text); self:HighlightText() end
        end)
        scroll:SetScrollChild(box)
        dialog.box = box
    end
    dialog.text = text
    dialog:SetHeight(text:find("\n") and 300 or 132) -- un enlace o una exportación entera
    dialog:SetTitleText(title)
    dialog.box:SetText(text)
    dialog:Show()
    dialog.box:SetFocus()
    dialog.box:HighlightText()
end
