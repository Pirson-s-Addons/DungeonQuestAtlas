local _, ns = ...
local L = ns.L

-- ==========================================
-- VENTANA PRINCIPAL: como la Guia de aventuras
-- ==========================================
-- Marco de Blizzard con retrato (PortraitFrameTemplate), del tamano del Diario.
-- Arriba, las migas ("Principal > Mazmorra", NavBar del juego), el idioma y el
-- buscador. Tres vistas:
--   portada: "Mazmorras", los filtros y la cuadricula de tarjetas;
--   mazmorra: el libro del Diario, la cabecera y los jefes a la izquierda y, a
--   la derecha, lo que digan las pestanas de su borde derecho (ui.sideTabs):
--   Resumen, Botin y Modelo (de la mazmorra o del jefe elegido) y Misiones (con
--   Misiones, la izquierda pasa a ser la lista de misiones);
--   mapa ("Ver mapa"): el plano de la mazmorra, "Principal > Mazmorra > Mapa".
-- Pestanas abajo, las secciones de la Guia: Viajes, Reputaciones, Registro de viajero,
-- Mazmorras, Bandas, JcJ, Probador, Coleccion y Tutoriales (SECTIONS). Mazmorras es la de antes (portada,
-- libro y mapa); cada una de las demas vive en su fichero de UI/ y cumple el
-- contrato de seccion (ver SECTIONS).
-- Se arrastra, se cierra con Esc, recuerda su posicion y cambia de tamano con
-- clic derecho mantenido. Nada protegido: se puede usar en combate.

local unpack = unpack or table.unpack
local BOOK = ns.BOOK
local FRAME_W, FRAME_H = 6 + BOOK.width + 6, 60 + BOOK.height + 7
local LOGO = "Interface\\AddOns\\DungeonQuestAtlas\\img\\logo_dqa"

local frame, ui
local filters = { myRange = false, kind = "all", faction = nil, search = "" }

function ns.FactionFilter()
    return filters.faction
end

function ns.GetFilter(key) return filters[key] end

-- Lo que marca el jugador se recuerda al cerrar y volver a abrir, tambien tras /reload (por
-- personaje, ns.char.filters): Mi nivel, el tipo, la faccion y Mostrar ocultas. El buscador no.
local PERSIST = { myRange = false, kind = "all", faction = "Both", showHidden = false } -- su "vacio"
function ns.SetFilter(key, value)
    filters[key] = value
    if PERSIST[key] ~= nil and ns.char then
        ns.char.filters = ns.char.filters or {}
        if value == nil then value = PERSIST[key] end
        ns.char.filters[key] = value
    end
    if key == "faction" and ui then
        if ui.faction then ui.faction:SetValue(value or "Both") end
        if ui.bookFaction and ui.bookFaction.GenerateMenu then ui.bookFaction:GenerateMenu() end
    end
    -- Buscar lleva a la portada, donde salen los resultados (como en el Diario)
    if key == "search" and value ~= "" then ns.char.view = "home" end
    ns.RefreshUI()
end

local function SelectedDungeon()
    return ns.char.dungeon and ns.DungeonByKey[ns.char.dungeon]
end

-- Si no hay ninguna elegida: la primera de tu nivel
local function DefaultDungeon()
    local list = ns.FilterDungeons({ myRange = true, kind = "all", faction = filters.faction })
    return list[1] or ns.Dungeons[1]
end

local PANELS = { "overview", "loot", "sets", "model", "quests", "attune" } -- Conjuntos, junto al Botin
-- Pestanas guardadas por versiones anteriores
local OLD_TABS = { bosses = "loot" }

-- Secciones (pestanas de abajo). Contrato de las que tienen create:
--   local section = ns.CreateXxxSection(parent) -- parent: el area de contenido
--   section.frame       marco con SetAllPoints(parent); se muestra y se esconde aqui
--   section:Refresh()   en cada ns.RefreshUI mientras se ve
--   section:Crumbs()    opcional: migas tras "Principal", { { name =, OnClick = }, ... }
--   section:Home()      opcional: lo que hace "Principal" (volver a su portada)
--   section.search      opcional: true si usa el buscador (ns.GetSearch())
local SECTIONS = {
    { key = "journeys", label = "TAB_JOURNEYS", create = "CreateJourneysSection" },
    { key = "reputations", label = "TAB_REPUTATIONS", create = "CreateReputationsSection" },
    { key = "events", label = "TAB_EVENTS", create = "CreateEventsSection" },
    { key = "dungeons", label = "TAB_DUNGEONS" },
    { key = "raids", label = "TAB_RAIDS", create = "CreateRaidsSection" },
    { key = "raidgear", label = "TAB_RAIDGEAR", create = "CreateRaidGearSection" }, -- Tier 1 y legendarios (UI/RaidExtras.lua)
    { key = "pvp", label = "TAB_PVP", create = "CreatePvPSection" },
    { key = "class", label = "TIER_MY_CLASS", create = "CreateClassSection" }, -- cadenas de tu clase (UI/ClassQuests.lua)
    { key = "wardrobe", label = "TAB_WARDROBE", create = "CreateWardrobeSection" },
    { key = "collect", label = "TAB_COLLECT", create = "CreateCollectSection" },
    { key = "tutorials", label = "TAB_TUTORIALS", create = "CreateTutorialsSection" },
}

-- Pestanas de abajo: 5 grupos. Los de varias secciones llevan arriba un selector entre ellas
-- (UpdateSwitch); Tutoriales va en el "?" de la barra del titulo
local GROUPS = {
    { key = "start", label = "TAB_START", sections = { "journeys", "events" } },
    { key = "dungeons", label = "TAB_DUNGEONS", sections = { "dungeons" } },
    { key = "raids", label = "TAB_RAIDS", sections = { "raids", "raidgear" } },
    { key = "character", label = "TAB_CHARACTER", sections = { "reputations", "pvp", "class" } },
    { key = "collection", label = "TAB_COLLECT", sections = { "collect", "wardrobe" } },
}
local function GroupOf(section)
    for _, g in ipairs(GROUPS) do
        if tContains(g.sections, section) then return g end
    end
end
local SECTION_LABEL = {}
for _, sec in ipairs(SECTIONS) do SECTION_LABEL[sec.key] = sec.label end

function ns.GetSearch()
    return filters.search
end

local ShowTab

-- Migas tras "Principal": { { name =, OnClick =, listFunc = }, ... }. listFunc
-- (opcional) pone la flecha del desplegable, como en el Diario: devuelve
-- { { text =, id =, func = }, ... } (NavButtonTemplate_SetupDropdown). key evita
-- rehacerlas en cada refresco.
local function SetNav(key, crumbs)
    local nav = ui.nav
    if nav.key == key then return end
    nav.key, nav.crumbs = key, crumbs
    if nav.fallback then return nav:Reset(crumbs) end
    NavBar_Reset(nav)
    for _, c in ipairs(crumbs or {}) do
        NavBar_AddButton(nav, { name = c.name, OnClick = c.OnClick or function() end, listFunc = c.listFunc })
    end
end

-- Entrada de un desplegable de las migas: la NavBar quita las migas de detras
-- antes de llamarla, asi que se rehacen aunque la clave no cambie
local function NavEntry(text, id, action)
    return { text = text, id = id, func = function() ui.nav.key = nil; action() end }
end

local function DungeonCrumbList()
    local list = {}
    for i, d in ipairs(ns.Dungeons) do
        list[i] = NavEntry(ns.DungeonName(d), i, function() ns.SelectDungeon(d) end)
    end
    return list
end

-- Mazmorras: su nombre (desplegable con todas) y, con un jefe elegido, el jefe
-- (desplegable con los suyos); en la vista del mapa, "Mapa"
local function UpdateNav(d, map, boss)
    if not d then return SetNav("dungeons") end
    local crumbs = { { name = ns.DungeonName(d), listFunc = DungeonCrumbList, OnClick = function()
        ui.boss = nil
        -- Modelo siempre ensena un jefe (elige el primero): la mazmorra es su Resumen
        ShowTab(ns.char.tab == "model" and "overview" or ns.char.tab)
    end } }
    local bosses = ns.Bosses[d.key] or {}
    if boss and bosses[boss] and not map then
        crumbs[2] = { name = ns.BossName(bosses[boss], d), listFunc = function()
            local list = {}
            for i, b in ipairs(bosses) do list[i] = NavEntry(ns.BossName(b, d), i, function() ns.SelectBoss(i) end) end
            return list
        end }
    end
    if map then crumbs[#crumbs + 1] = { name = L.MAP } end
    SetNav("dungeons>" .. d.key .. ">" .. (map and "map" or tostring(boss)), crumbs)
end

-- Selector entre las dos secciones del grupo, arriba (donde iba el idioma); las migas
-- se estrechan para dejarle sitio
local function UpdateSwitch(group)
    local show = group and #group.sections > 1
    for i, b in ipairs(ui.switch) do
        local key = show and group.sections[i]
        b:SetShown(key and true or false)
        if key then
            b.section = key
            b:SetText(L[SECTION_LABEL[key]])
            b:SetWidth(b:GetFontString():GetStringWidth() + 28)
            local on = key == (ns.char.section or "dungeons")
            b:SetBackdropColor(0, 0, 0, on and 0.75 or 0.45)
            b:SetBackdropBorderColor(on and 1 or 0.45, on and 0.82 or 0.45, on and 0 or 0.45)
            b:GetFontString():SetTextColor(on and 1 or 0.7, on and 0.82 or 0.7, on and 0 or 0.7)
        else
            b:SetWidth(1) -- los demas se anclan a el: que no deje hueco
        end
    end
    -- Las migas acaban antes del selector (si no, su fondo lo tapa)
    if ui.nav and not ui.nav.fallback then
        -- Hasta el selector o, sin el, hasta el buscador (anclada: sin depender de medir)
        ui.nav:ClearAllPoints()
        ui.nav:SetPoint("TOPLEFT", frame, "TOPLEFT", 61, -22)
        -- Por la esquina de arriba (RIGHT fijaria tambien el centro vertical y cambiaria el alto):
        -- la barra empieza 9 px por encima del buscador y 7 por encima del selector
        ui.nav:SetPoint("TOPRIGHT", show and ui.switch[1] or ui.search, "TOPLEFT", -10, show and 7 or 9)
        ui.nav:SetHeight(34)
    end
end

local function SelectTab(name)
    local group = GroupOf(name)
    if group then
        ns.char.lastInGroup = ns.char.lastInGroup or {}
        ns.char.lastInGroup[group.key] = name
    end
    for _, g in ipairs(GROUPS) do
        local tab = ui.tabs[g.key]
        if PanelTemplates_SelectTab and PanelTemplates_DeselectTab then
            if g == group then PanelTemplates_SelectTab(tab) else PanelTemplates_DeselectTab(tab) end
        end
        tab.selected = g == group
    end
    UpdateSwitch(group)
end

local function SelectSideTab(name)
    for key, tab in pairs(ui.sideTabs) do tab:Select(key == name) end
end

-- Seccion que no es Mazmorras: su marco y sus migas (key nil: ninguna)
local function RefreshSection(key)
    for k, sec in pairs(ui.sections) do sec.frame:SetShown(k == key) end
    local sec = key and ui.sections[key]
    ui.search:SetShown(not key or (sec and sec.search) and true or false)
    if not key then return end
    if not sec then return SetNav(key) end
    sec:Refresh()
    local crumbs = sec.Crumbs and sec:Crumbs() or nil
    local names = {}
    for i, c in ipairs(crumbs or {}) do names[i] = c.name end
    SetNav(key .. ">" .. table.concat(names, ">"), crumbs)
end

-- Mazmorra anterior o siguiente en el orden de la portada, sin las bloqueadas (modo aventura)
local function NeighbourDungeon(delta)
    local list, current = ns.FilterDungeons(filters), SelectedDungeon()
    local index
    for i, d in ipairs(list) do
        if d == current then index = i break end
    end
    if not index then return nil end
    local i = index + delta
    while list[i] do
        if not ns.IsPageClosed(list[i]) then return list[i] end
        i = i + delta
    end
end
ns.NeighbourDungeon = NeighbourDungeon

-- Sigue en la misma pagina (Resumen, Botin, Misiones... o el mapa, si la otra tiene)
function ns.StepDungeon(delta)
    local d = NeighbourDungeon(delta)
    if not d then return end
    local onMap = ns.char.view == "map"
    ns.SelectDungeon(d)
    if onMap and ns.DungeonMaps(d) then
        ns.char.view = "map"
        ns.RefreshUI()
    end
end

-- Las flechas sirven a Mazmorras y a las secciones con paginas (Bandas): sec:Neighbour(delta)
-- da la anterior o la siguiente y sec:Step(delta) la abre; sec.stepTitles, los tooltips
local function StepSection()
    local key = ns.char.section or "dungeons"
    if key == "dungeons" then return nil end
    local sec = ui.sections and ui.sections[key]
    return sec and sec.Neighbour and sec
end

-- Las flechas van en la cabecera de la pagina izquierda, a la derecha del nombre (el libro de
-- Mazmorras o la pagina de la banda): asi se ve que pasan a la mazmorra o banda de al lado
ns.TITLE_RIGHT = 316 -- el nombre acaba antes de las flechas
-- En el mapa no hay cabecera: van en una placa arriba a la derecha, a los lados del nombre
local STEP_BAR_W = 270
local function PlaceArrows(host, onMap)
    if ui.prevDungeon.host == host then return end
    ui.prevDungeon.host = host
    ui.nextDungeon:ClearAllPoints()
    ui.prevDungeon:ClearAllPoints()
    if onMap then
        ui.nextDungeon:SetPoint("RIGHT", host, "RIGHT", -4, 0)
        ui.prevDungeon:SetPoint("LEFT", host, "LEFT", 4, 0)
    else
        ui.nextDungeon:SetPoint("TOPLEFT", host, "TOPLEFT", 352, -18)
        ui.prevDungeon:SetPoint("RIGHT", ui.nextDungeon, "LEFT", 2, 0)
    end
    for _, b in ipairs({ ui.prevDungeon, ui.nextDungeon }) do
        b:SetParent(host)
        b:SetFrameLevel(host:GetFrameLevel() + (onMap and 2 or 20))
    end
end

-- La placa de un mapa (view: el marco con view.plan); una por vista, se crea la primera vez
local stepBars = {}
local function MapStepBar(view)
    local bar = stepBars[view]
    if not bar then
        bar = ns.CreateDarkBox(view, 10)
        bar:SetSize(STEP_BAR_W, 34)
        bar:SetPoint("TOPRIGHT", -10, -10)
        bar:SetFrameLevel(view.plan.viewport:GetFrameLevel() + 10)
        bar.name = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        bar.name:SetPoint("LEFT", 34, 0)
        bar.name:SetPoint("RIGHT", -34, 0)
        bar.name:SetWordWrap(false)
        stepBars[view] = bar
    end
    return bar
end

-- Tras decidir la vista: en que pagina o mapa estan depende de ella
local function UpdateDungeonArrows()
    local sec = StepSection()
    local view -- el mapa a la vista
    if sec then
        view = sec.raid and sec.tab == "map" and sec.page.panels.map or nil
    elseif ns.char.view == "map" then
        view = ui.map
    end
    if view then
        local bar = MapStepBar(view)
        bar.name:SetText(ns.DungeonName(sec and sec.raid or SelectedDungeon()))
        PlaceArrows(bar, true)
    else
        PlaceArrows(sec and sec.page or ui.book)
    end
    local shown
    if sec then
        shown = sec:CanStep()
    else
        shown = (ns.char.section or "dungeons") == "dungeons" and (ns.char.view == "dungeon" or ns.char.view == "map")
    end
    ui.prevDungeon:SetShown(shown)
    ui.nextDungeon:SetShown(shown)
    if shown then
        local find = sec and function(d) return sec:Neighbour(d) end or NeighbourDungeon
        ui.prevDungeon:SetEnabled(find(-1) ~= nil)
        ui.nextDungeon:SetEnabled(find(1) ~= nil)
    end
end

function ns.RefreshUI()
    if not (frame and frame:IsShown()) then return end
    local section = ns.char.section or "dungeons"
    SelectTab(section)
    if section ~= "dungeons" then
        ui.home:Hide(); ui.book:Hide(); ui.map:Hide()
        RefreshSection(section)
        return UpdateDungeonArrows()
    end
    RefreshSection(nil)
    -- Modo aventura: una mazmorra bloqueada no abre su pagina por ningun camino
    -- (migas, mapa del mundo, saltos a un jefe): la portada. Con "Ver misiones de
    -- las bloqueadas", su pagina abre, pero solo Misiones y sin plano
    if ns.char.view ~= "home" and ns.IsPageClosed(SelectedDungeon()) then ns.char.view = "home" end
    local peek = ns.CanPeekQuests(SelectedDungeon())
    if peek and ns.char.view == "map" then ns.char.view = "dungeon" end
    local map = ns.char.view == "map" and ns.DungeonMaps(SelectedDungeon())
    local home = not map and ns.char.view ~= "dungeon"
    ui.home:SetShown(home)
    ui.book:SetShown(not home and not map)
    ui.map:SetShown(map and true or false)
    if ns.char.view == "map" and not map then ns.char.view = "home" end -- sin plano: es la portada la que se ve
    UpdateDungeonArrows()
    local list = ns.FilterDungeons(filters)
    ui.pending:SetText("|cffffffff" .. L.GREETING:format(UnitName("player") or "") .. "|r   " .. L.DUNGEON_COUNT:format(#list)
        .. "   |cffffd100" .. L.MM_PENDING:format(ns.PendingInRange()) .. "|r")

    if home then
        local rpg = ns.IsRPGMode()
        ui.pending:SetShown(not rpg)
        ui.journey:SetShown(rpg)
        ui.onyxia:Update()
        ui.tier:Update()
        ui.tier:ClearAllPoints() -- a la izquierda de Onyxia, o en su sitio si no sale
        ui.tier:SetPoint("RIGHT", ui.onyxia:IsShown() and ui.onyxia or ui.history, "LEFT", -6, 0)
        if rpg then ui.journey:Update() end
        -- Buscador de botin (UI/LootSearch.lua) en lugar de las tarjetas
        -- Conjuntos de tier (UI/TierSets.lua): otra pagina en lugar de las tarjetas
        local tiers = filters.tiers and ns.TierIconShown() and true or false
        -- Un solo buscador: si ninguna mazmorra casa con lo escrito, busca objetos
        local text = filters.search or ""
        local loot = not tiers and (filters.loot or (#text >= ns.LOOT_MIN_SEARCH and #list == 0)) and true or false
        ui.gridArea:SetShown(not loot and not tiers)
        ui.lootSearch:SetShown(loot)
        ui.tierPage:SetShown(tiers)
        if tiers then ui.tierPage:Refresh() end
        -- Texto fijo: "Filtros (2)" con los que hay puestos
        local n = (filters.myRange and 1 or 0) + (filters.faction and 1 or 0) + ((filters.kind or "all") ~= "all" and 1 or 0)
            + (filters.loot and 1 or 0)
        ui.filterButton:OverrideText(n > 0 and ("%s (%d)"):format(L.FILTERS, n) or L.FILTERS)
        if loot then ui.lootSearch:Refresh() end
        ui.grid:Refresh(list)
        ui.noResults:SetShown(not loot and not tiers and #list == 0)
        UpdateNav(nil)
        return
    end

    local d = SelectedDungeon()
    if not d then
        d = DefaultDungeon()
        ns.char.dungeon = d and d.key
    end
    if not d then return end
    -- El jefe elegido es de su mazmorra; Modelo sin jefe: el primero
    if ui.bossDungeon ~= d.key then ui.boss, ui.bossDungeon = nil, d.key end
    local tab = OLD_TABS[ns.char.tab] or ns.char.tab
    local hasSets = #ns.ItemSetsIn(d) > 0
    if not tContains(PANELS, tab) or (tab == "attune" and not d.attunement) or (tab == "sets" and not hasSets) then
        tab = "overview"
    end
    if peek then tab, ui.boss = "quests", nil end
    ns.char.tab = tab
    if tab == "model" and not ui.boss and #(ns.Bosses[d.key] or {}) > 0 then ui.boss = 1 end
    UpdateNav(d, map, tab ~= "quests" and tab ~= "attune" and ui.boss)
    if map then
        local plan = ui.map.plan
        if plan.dungeon ~= d then plan:SetDungeon(d, map) else plan:ShowFloor(plan.index) end -- jefes muertos al dia
        if ui.mapBoss ~= nil then plan:FocusBoss(ui.mapBoss or nil); ui.mapBoss = nil end
        if ui.mapQuest then plan:FocusQuest(ui.mapQuest.id, ui.mapQuest.floor); ui.mapQuest = nil end
        return
    end

    -- Cabecera de la pagina izquierda: icono, nombre, nivel y progreso
    ns.SetDungeonArt(ui.icon, d, "icon")
    ui.title:SetText(ns.DungeonName(d))
    local done, total = ns.DungeonProgress(d, filters.faction)
    local killed, bossTotal = ns.BossKillProgress(d)
    local parts = { ("%s |c%s%d–%d|r"):format(L.LEVEL, ns.LevelColor(d.minLevel, d.maxLevel, UnitLevel("player")),
        d.minLevel, d.maxLevel) }
    if total > 0 then parts[#parts + 1] = ns.StatusMarkup(ns.STATUS_AVAILABLE, 14) .. " " .. L.PROGRESS:format(done, total) end
    if killed > 0 then parts[#parts + 1] = "|cffff7060" .. L.BOSSES_PROGRESS:format(killed, bossTotal) .. "|r" end
    ui.subtitle:SetText(table.concat(parts, "   "))

    -- Izquierda: los jefes (con Misiones, la lista de misiones). Derecha: la pestana
    -- Requisito de acceso: como Misiones, los pasos a la izquierda (con su selector de faccion)
    local left = tab ~= "quests" and tab ~= "attune"
    ui.bossList:SetShown(left)
    if left then ui.bossList:SetDungeon(d, ui.boss) end
    for _, key in ipairs(PANELS) do ui.panels[key]:SetShown(key == tab) end
    ui.bookFaction:SetShown(tab ~= "model" and tab ~= "attune" and tab ~= "sets")
    local attune, sets = ui.sideTabs.attune, ui.sideTabs.sets
    attune:SetShown(d.attunement ~= nil and not peek)
    sets:SetShown(hasSets and not peek)
    for key, side in pairs(ui.sideTabs) do
        if key ~= "attune" and key ~= "quests" and key ~= "sets" then side:SetShown(not peek) end
    end
    if hasSets then sets.icon:SetTexture(ns.ItemSetsIcon(d)) end
    ns.StackSideTabs(ui.sideTabs, PANELS, ui.book) -- sin huecos de las pestanas que no salen
    if d.attunement then
        attune.icon:SetTexture(C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(d.attunement.item)
            or "Interface\\Icons\\INV_Misc_Key_14")
    end
    SelectSideTab(tab)
    ui.panels[tab]:SetDungeon(d, ui.boss)
end

local function ShowHome()
    ns.char.view = "home"
    ns.RefreshUI()
end

-- Pestana de abajo; Mazmorras vuelve siempre a su portada
function ns.ShowSection(key)
    ns.char.section = key
    if key == "dungeons" then ns.char.view = "home" end
    ns.RefreshUI()
end

-- "Principal": la portada de la seccion en la que estas
local function NavHome()
    local sec = ui.sections[ns.char.section or "dungeons"]
    if sec then
        if sec.Home then sec:Home() end
        return ns.RefreshUI()
    end
    ShowHome()
end

-- Atras (boton B / circulo del mando, UI/GamepadNav.lua): la miga anterior y, con una sola,
-- "Principal". En la portada de la seccion no hay atras: false (el mando cierra la ventana).
function ns.CanGoBack()
    return ui and ui.nav and ui.nav.crumbs and #ui.nav.crumbs > 0 or false
end

function ns.GoBack()
    if not ns.CanGoBack() then return false end
    local crumbs = ui.nav.crumbs
    local previous = crumbs[#crumbs - 1]
    local before = ui.nav.key
    ui.nav.key = nil -- que se rehagan las migas
    if previous and previous.OnClick then
        previous.OnClick()
        ns.RefreshUI()
        -- Si la pagina se queda donde estaba (un panel que vuelve a elegir lo mismo), a "Principal"
        if ui.nav.key == before then ui.nav.key = nil; NavHome() end
    else
        NavHome()
    end
    if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF) end
    return true
end

function ShowTab(name)
    if name == "home" then return ShowHome() end
    if not tContains(PANELS, name) then name = "overview" end
    ns.char.section = "dungeons"
    ns.char.tab = name
    ns.char.view = "dungeon"
    ns.RefreshUI()
end

-- Elige un jefe de la mazmorra abierta (nil: la mazmorra), en la misma pestana
function ns.SelectBoss(index)
    ui.boss = index
    ns.RefreshUI()
end

-- Tarjeta de la portada: abre la mazmorra en la ultima pestana usada
function ns.SelectDungeon(d)
    if ns.IsPageClosed(d) then -- modo aventura (UI/JournalMode.lua)
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_QUEST_FAILED) end
        return ns.Print(ns.LockedHint(d))
    end
    if ui then ui.boss = nil end -- el resumen de la mazmorra, no el de un jefe
    ns.char.section = "dungeons"
    ns.char.dungeon = d and d.key
    ns.char.view = d and "dungeon" or "home"
    ns.RefreshUI()
end

function ns.ApplyScale()
    if frame then frame:SetScale(ns.db.scale) end
end

-- ------------------------------------------
-- Construccion
-- ------------------------------------------

local function SavePosition()
    local point, _, relPoint, x, y = frame:GetPoint()
    local w = ns.db.window
    w.point, w.relPoint, w.x, w.y = point, relPoint, x, y
end

-- Desplegable moderno del juego: options = { { valor, texto }, ... }
local function FilterDropdown(parent, width, options, key)
    local dd = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    dd:SetWidth(width)
    if dd.SetupMenu then
        dd:SetupMenu(function(_, root)
            for _, o in ipairs(options) do
                root:CreateRadio(o[2], function() return filters[key] == o[1] end,
                    function() ns.SetFilter(key, o[1]) end)
            end
        end)
    end
    return dd
end

-- Migas: la NavBar del juego (la del Diario); si el cliente no la tiene, un
-- boton "Principal" y el nombre de la mazmorra al lado
local function CreateNav()
    local ok, nav = pcall(CreateFrame, "Frame", nil, frame, "NavBarTemplate")
    if ok and nav and NavBar_Initialize and nav.home then
        nav:SetPoint("TOPLEFT", 61, -22)
        nav:SetSize(560, 34) -- hasta el idioma: con 340, un nombre largo escondia "Principal"
        NavBar_Initialize(nav, "NavButtonTemplate", { name = L.HOME, OnClick = NavHome }, nav.home, nav.overflow)
        return nav
    end
    nav = CreateFrame("Frame", nil, frame)
    nav:SetPoint("TOPLEFT", 64, -28)
    nav:SetSize(340, 24)
    local homeButton = CreateFrame("Button", nil, nav, "UIPanelButtonTemplate")
    homeButton:SetSize(100, 22)
    homeButton:SetPoint("LEFT")
    homeButton:SetText(L.HOME)
    homeButton:SetScript("OnClick", NavHome)
    local crumb = nav:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    crumb:SetPoint("LEFT", homeButton, "RIGHT", 8, 0)
    nav.fallback = true
    function nav:Reset(crumbs)
        local names = {}
        for i, c in ipairs(crumbs or {}) do names[i] = "> " .. c.name end
        crumb:SetText(table.concat(names, " "))
    end
    return nav
end

local function CreateDungeonArrow(delta, page, title)
    local button = CreateFrame("Button", nil, frame)
    button:SetSize(28, 28)
    local path = "Interface\\Buttons\\UI-SpellbookIcon-" .. page .. "Page-"
    button:SetNormalTexture(path .. "Up")
    button:SetPushedTexture(path .. "Down")
    button:SetDisabledTexture(path .. "Disabled")
    button:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    button:SetScript("OnClick", function()
        local sec = StepSection()
        if sec then sec:Step(delta) else ns.StepDungeon(delta) end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        local sec = StepSection()
        GameTooltip:SetText(sec and sec.stepTitles[delta < 0 and 1 or 2] or title)
        local d
        if sec then d = sec:Neighbour(delta) else d = ns.NeighbourDungeon(delta) end
        if d then GameTooltip:AddLine(ns.DungeonName(d), 1, 1, 1) end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    return button
end

local function CreateTopBar()
    ui.nav = CreateNav()

    local search = CreateFrame("EditBox", nil, frame, "SearchBoxTemplate")
    search:SetSize(160, 20)
    search:SetPoint("TOPRIGHT", -14, -31)
    search:SetAutoFocus(false)
    search:SetText(filters.search) -- al rehacer la ventana (otro idioma) sigue el filtro
    if search.Instructions then search.Instructions:SetText(L.SEARCH) end
    search:HookScript("OnTextChanged", function(self) ns.SetFilter("search", self:GetText()) end)
    ns.AddTooltip(search, L.SEARCH_TOOLTIP)

    -- Selector entre las secciones de un grupo (Inicio, Personaje, Coleccion), a la
    -- izquierda del buscador. El idioma de la ventana va en Opciones > General
    ui.switch = {}
    for i = 3, 1, -1 do
        -- Pestanas planas (fondo oscuro, borde dorado en la elegida), no botones rojos
        local b = CreateFrame("Button", nil, frame, "BackdropTemplate")
        b:SetHeight(24)
        b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        b:SetNormalFontObject("GameFontNormal")
        b:SetText(" ")
        b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        b:SetFrameLevel(frame:GetFrameLevel() + 30) -- encima de las migas
        if i == 3 then b:SetPoint("RIGHT", search, "LEFT", -14, 0) else b:SetPoint("RIGHT", ui.switch[i + 1], "LEFT", -2, 0) end
        b:SetScript("OnClick", function(self)
            if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
            ns.ShowSection(self.section)
        end)
        b:Hide()
        ui.switch[i] = b
    end

    -- Mazmorra o banda anterior y siguiente: las coloca PlaceArrows en la cabecera de la pagina
    ui.nextDungeon = CreateDungeonArrow(1, "Next", L.NEXT_DUNGEON)
    ui.prevDungeon = CreateDungeonArrow(-1, "Prev", L.PREV_DUNGEON)
    ui.search = search
end

-- Portada: titulo "Mazmorras", filtros a la derecha y la cuadricula
local function CreateHome(area)
    local home = CreateFrame("Frame", nil, area)
    home:SetAllPoints()
    local bg = home:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    ns.SetSkin(bg, "home")
    local band = home:CreateTexture(nil, "BORDER") -- franja oscura del titulo, como en la Guia
    band:SetPoint("TOPLEFT")
    band:SetPoint("TOPRIGHT")
    band:SetHeight(54)
    band:SetColorTexture(0, 0, 0, 0.45)

    -- Saludo: la cara del personaje con aro dorado a la izquierda del titulo
    local face = home:CreateTexture(nil, "ARTWORK")
    face:SetSize(42, 42)
    face:SetPoint("TOPLEFT", 16, -6)
    SetPortraitTexture(face, "player")
    local ring = home:CreateTexture(nil, "OVERLAY")
    ring:SetPoint("CENTER", face)
    ring:SetSize(54, 54)
    ring:SetTexture("Interface\\Common\\GoldRing")
    home:HookScript("OnShow", function() SetPortraitTexture(face, "player") end)
    local title = home:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    ns.SetTitleFont(title, 24)
    title:SetPoint("TOPLEFT", face, "TOPRIGHT", 10, -4)
    title:SetText(L.TAB_DUNGEONS)
    ui.pending = home:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.pending:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -3)
    ui.journey = ns.CreateJourneyBar(home) -- en su sitio, en el modo aventura
    ui.journey:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 4, -4)

    -- Filtros: tipo (arriba a la derecha, como "World of Warcraft" en el Diario),
    -- faccion (emblemas) y "Mi nivel", de derecha a izquierda
    -- La primera vez en la sesion: lo que dejo marcado; si nunca eligio faccion, la de su
    -- personaje (Mi faccion automatica). Al rehacer la ventana (idioma, tema) sigue como esta.
    if not filters.started then
        local saved = ns.char.filters or {}
        if saved.myRange ~= nil then filters.myRange = saved.myRange end
        if saved.kind then filters.kind = saved.kind end
        filters.showHidden = saved.showHidden or nil
        if saved.faction then
            filters.faction = saved.faction ~= "Both" and saved.faction or nil
        elseif ns.db.autoFaction then
            filters.faction = UnitFactionGroup("player")
        end
    end
    filters.started = true
    -- Un solo boton "Filtros" (Mi nivel, faccion, tipo, buscar objetos y ocultas); las tarjetas
    -- por fila y el idioma, en Opciones
    local filterButton = CreateFrame("DropdownButton", nil, home, "WowStyle1DropdownTemplate")
    filterButton:SetWidth(150)
    filterButton:SetPoint("TOPRIGHT", -18, -14)
    if filterButton.SetupMenu then
        filterButton:SetupMenu(function(_, root)
            root:CreateCheckbox(L.MY_RANGE, function() return filters.myRange end,
                function() ns.SetFilter("myRange", not filters.myRange) end)
            root:CreateDivider()
            for _, o in ipairs({ { "Both", L.FACTION_ALL }, { "Alliance", L.FACTION_ALLIANCE }, { "Horde", L.FACTION_HORDE } }) do
                root:CreateRadio(o[2], function() return (filters.faction or "Both") == o[1] end,
                    function() ns.SetFilter("faction", o[1] ~= "Both" and o[1] or nil) end)
            end
            root:CreateDivider()
            for _, o in ipairs({ { "all", L.KIND_ALL }, { "classic", L.KIND_CLASSIC }, { "forever", L.KIND_FOREVER } }) do
                root:CreateRadio(o[2], function() return filters.kind == o[1] end, function() ns.SetFilter("kind", o[1]) end)
            end
            root:CreateDivider()
            root:CreateCheckbox(L.LOOT_SEARCH, function() return filters.loot end, function()
                filters.tiers = nil
                ns.SetFilter("loot", not filters.loot or nil)
            end)
            local hidden = root:CreateButton(L.HIDDEN_MENU:format(filters.hiddenCount or 0))
            hidden:CreateCheckbox(L.HIDE_SHOW, function() return filters.showHidden end,
                function() ns.SetFilter("showHidden", not filters.showHidden or nil) end)
            hidden:CreateCheckbox(L.HIDE_OUTLEVELED, function() return ns.db.hideOutleveled end,
                function() ns.db.hideOutleveled = not ns.db.hideOutleveled; ns.RefreshUI() end)
            hidden:CreateCheckbox(L.HIDE_DONE_DUNGEONS, function() return ns.db.hideDoneDungeons end,
                function() ns.db.hideDoneDungeons = not ns.db.hideDoneDungeons; ns.RefreshUI() end)
            hidden:CreateButton(L.HIDE_RESET, function() wipe(ns.char.hiddenDungeons); ns.RefreshUI() end)
        end)
    end
    ui.filterButton = filterButton

    local gridArea = CreateFrame("Frame", nil, home)
    gridArea:SetPoint("TOP", 0, -72)
    gridArea:SetPoint("BOTTOM", 0, 6)
    gridArea:SetWidth(ns.GRID_WIDTH + 24) -- con la barra de scroll
    ui.grid = ns.CreateDungeonGrid(gridArea, ns.SelectDungeon)
    ui.gridArea = gridArea
    local lootArea = CreateFrame("Frame", nil, home)
    lootArea:SetAllPoints(gridArea)
    ui.lootSearch = ns.CreateLootSearch(lootArea, filters)

    -- A la izquierda de Filtros: historial de partidas, requisito de Onyxia y conjuntos de tier
    ui.history = ns.CreateRunHistoryButton(home)
    ui.history:SetPoint("RIGHT", filterButton, "LEFT", -12, 0)
    ui.onyxia = ns.CreateOnyxiaButton(home) -- requisito de acceso de Onyxia (UI/Raids.lua)
    ui.onyxia:SetPoint("RIGHT", ui.history, "LEFT", -6, 0)
    ui.tier = ns.CreateTierButton(home) -- conjuntos de tier (UI/TierSets.lua)
    local tierArea = CreateFrame("Frame", nil, home)
    tierArea:SetAllPoints(gridArea)
    ui.tierPage = ns.CreateTierPage(tierArea)
    ui.noResults = home:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
    ui.noResults:SetPoint("CENTER", 0, -20)
    ui.noResults:SetText(L.NO_RESULTS)
    ui.home = home
end

-- Vista de mazmorra: el libro del Diario, con la cabecera de la pagina izquierda
local function CreateBook(area)
    local book = CreateFrame("Frame", nil, area)
    book:SetAllPoints()
    local bg = book:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    ns.SetSkin(bg, "book")
    ui.book = book

    -- Franja oscura detras del nombre, el nivel y el progreso (colores claros)
    local band = book:CreateTexture(nil, "BORDER")
    band:SetPoint("TOPLEFT", 0, -11)
    band:SetSize(386, 60)
    if CreateColor and band.SetGradient then
        band:SetColorTexture(1, 1, 1, 1)
        band:SetGradient("HORIZONTAL", CreateColor(0.08, 0.05, 0.02, 0.92), CreateColor(0.08, 0.05, 0.02, 0.55))
    else
        band:SetColorTexture(0.08, 0.05, 0.02, 0.85)
    end
    local iconButton = CreateFrame("Button", nil, book)
    iconButton:SetSize(64, 61)
    iconButton:SetPoint("TOPLEFT", 0, -3)
    ui.icon = iconButton:CreateTexture(nil, "BACKGROUND")
    ui.icon:SetSize(40, 40)
    ui.icon:SetPoint("CENTER")
    ui.icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    local ring = iconButton:CreateTexture(nil, "OVERLAY")
    ring:SetAllPoints()
    ns.SetEJTexture(ring, "BossModelButton")
    -- El icono y el nombre: el resumen de la mazmorra (sin jefe), como en el Diario
    iconButton:SetScript("OnClick", function() ui.boss = nil; ShowTab("overview") end)
    ns.AddTooltip(iconButton, L.TAB_OVERVIEW)
    ui.title = book:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    ui.title:SetPoint("TOPLEFT", iconButton, "TOPRIGHT", 2, -17)
    ui.title:SetPoint("RIGHT", book, "LEFT", ns.TITLE_RIGHT, 0)
    ui.title:SetJustifyH("LEFT")
    ui.title:SetWordWrap(false)
    ui.title:SetTextColor(unpack(ns.TITLE_LIGHT))
    ui.subtitle = book:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ui.subtitle:SetPoint("TOPLEFT", iconButton, "BOTTOMRIGHT", 2, 8)
    ui.subtitle:SetPoint("RIGHT", book, "LEFT", 380, 0)
    ui.subtitle:SetWordWrap(false)

    -- Paginas: la izquierda, los jefes o las misiones; la derecha, la pestana
    local leftPage = CreateFrame("Frame", nil, book)
    leftPage:SetPoint("TOPLEFT", 22, -76)
    leftPage:SetPoint("BOTTOMRIGHT", book, "BOTTOMLEFT", 382, 16)
    local rightPage = CreateFrame("Frame", nil, book)
    rightPage:SetPoint("TOPLEFT", BOOK.spine + 20, -24)
    rightPage:SetPoint("BOTTOMRIGHT", -26, 18)
    local function Page(parent)
        local page = CreateFrame("Frame", nil, parent)
        page:SetAllPoints()
        return page
    end
    -- Franja de arriba de la pagina derecha: la faccion (donde el Diario pone la
    -- dificultad) y, en Botin, el tipo de objeto. El contenido va debajo.
    local bar = CreateFrame("Frame", nil, rightPage)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("TOPRIGHT")
    bar:SetHeight(26)
    bar:SetFrameLevel(rightPage:GetFrameLevel() + 10)
    ui.bookFaction = FilterDropdown(bar, 140, { { nil, L.FACTION_ALL }, { "Alliance", L.FACTION_ALLIANCE },
        { "Horde", L.FACTION_HORDE } }, "faction")
    ui.bookFaction:SetPoint("RIGHT")
    local body = CreateFrame("Frame", nil, rightPage)
    body:SetPoint("TOPLEFT", 0, -34)
    body:SetPoint("BOTTOMRIGHT")

    ui.bossList = ns.CreateBossList(Page(leftPage), ns.SelectBoss)
    ui.panels = {
        overview = ns.CreateOverviewPanel(Page(body)),
        loot = ns.CreateLootPanel(Page(rightPage), bar),
        model = ns.CreateModelPanel(Page(rightPage)),
        quests = ns.CreateQuestPanel(Page(leftPage), Page(body)),
        attune = ns.CreateAttunePanel(Page(leftPage), Page(body)),
        sets = ns.CreateSetsPanel(Page(body)),
    }
end

-- Vista del mapa: el plano entero y centrado (sin zoom: no se pierde nada), con
-- los botones de planta arriba a la izquierda. Arrastrar sin zoom mueve la ventana.
local function CreateMapView(area)
    local view = CreateFrame("Frame", nil, area)
    view:SetAllPoints()
    local bg = view:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.03, 0.025, 0.02, 1)
    local plan = ns.CreateDungeonPlan(view, function(start)
        if start then frame:StartMoving() else frame:StopMovingOrSizing(); SavePosition() end
    end)
    plan.viewport:SetAllPoints()
    plan.floorBar:SetPoint("TOPLEFT", 10, -10)
    plan.floorBar:SetFrameLevel(plan.viewport:GetFrameLevel() + 10)
    view.plan = plan
    ui.map = view
end

-- Pestanas de abajo: las secciones (PanelTabButtonTemplate, las de la Guia)
local TAB_MAX_W = math.floor((FRAME_W - 11 - (#SECTIONS - 1) * 3 - 10) / #SECTIONS)
local function CreateTabs()
    ui.tabs = {}
    local previous
    for i, sec in ipairs(GROUPS) do
        local tab = CreateFrame("Button", "DungeonQuestAtlasFrameTab" .. i, frame, "PanelTabButtonTemplate")
        tab:SetText(L[sec.label])
        -- Todas caben bajo la ventana: las largas se recortan ("Registro de...",
        -- como en el Diario) y su tooltip dice el nombre entero
        if PanelTemplates_TabResize then PanelTemplates_TabResize(tab, 0, nil, nil, TAB_MAX_W) end
        tab:HookScript("OnEnter", function(self)
            local text = self.GetFontString and self:GetFontString()
            if text and text.IsTruncated and text:IsTruncated() then
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(L[sec.label])
                GameTooltip:Show()
            end
        end)
        tab:HookScript("OnLeave", GameTooltip_Hide)
        if previous then
            tab:SetPoint("TOPLEFT", previous, "TOPRIGHT", 3, 0)
        else
            tab:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 11, 2)
        end
        tab:SetScript("OnClick", function()
            if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
            local last = ns.char.lastInGroup and ns.char.lastInGroup[sec.key]
            ns.ShowSection(tContains(sec.sections, last) and last or sec.sections[1])
        end)
        ui.tabs[sec.key] = tab
        previous = tab
    end
end

-- Pestanas del borde derecho del libro, las del Diario (EncounterTabTemplate):
-- Resumen (calavera), Botin (cofre), Modelo (criatura) y Misiones ("!" del juego)
local SIDE_ICON = { overview = "TabOverview", loot = "TabLoot", model = "TabModel" }
local QUEST_ICON = "Interface\\GossipFrame\\AvailableQuestIcon"

local function CreateSideTabs()
    ui.sideTabs = {}
    local labels = { overview = L.TAB_OVERVIEW, loot = L.LOOT, model = L.TAB_MODEL, quests = L.TAB_QUESTS,
        attune = L.RAID_TAB_ATTUNE, sets = L.LOOT_SETS }
    local previous
    for _, key in ipairs(PANELS) do
        local tab = CreateFrame("Button", nil, ui.book)
        tab:SetSize(63, 57)
        tab:SetFrameLevel(ui.book:GetFrameLevel() + 20) -- encima del borde de la ventana
        if previous then
            tab:SetPoint("TOP", previous, "BOTTOM", 0, 2)
        else
            tab:SetPoint("TOPLEFT", ui.book, "TOPRIGHT", -12, -35)
        end
        tab.bg = tab:CreateTexture(nil, "BACKGROUND")
        tab.bg:SetAllPoints()
        local hl = tab:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        ns.SetEJTexture(hl, "TabHighlight")
        hl:SetBlendMode("ADD")
        tab.icon = tab:CreateTexture(nil, "OVERLAY")
        if SIDE_ICON[key] then
            tab.icon:SetSize(48, 43)
            tab.icon:SetPoint("RIGHT", -6, 0)
        elseif key == "attune" or key == "sets" then -- la llave o una pieza del conjunto, en RefreshUI
            tab.icon:SetSize(30, 30)
            tab.icon:SetPoint("CENTER", -2, 0)
            tab.icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        else
            tab.icon:SetSize(26, 26)
            tab.icon:SetPoint("CENTER", -2, 0)
            tab.icon:SetTexture(QUEST_ICON)
        end
        function tab:Select(on)
            self.selected = on
            ns.SetEJTexture(self.bg, on and "TabDown" or "TabUp")
            if SIDE_ICON[key] then
                ns.SetEJTexture(self.icon, SIDE_ICON[key] .. (on and "Down" or "Up"))
            else
                self.icon:SetDesaturated(not on)
                self.icon:SetAlpha(on and 1 or 0.75)
            end
        end
        tab:Select(false)
        tab:SetScript("OnClick", function()
            if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
            ShowTab(key)
        end)
        ns.AddTooltip(tab, labels[key])
        ui.sideTabs[key] = tab
        previous = tab
    end
end

-- Secciones que no son Mazmorras: cada una en su fichero de UI/
local function CreateSections(area)
    ui.sections = {}
    for _, sec in ipairs(SECTIONS) do
        local create = sec.create and ns[sec.create]
        if create then
            local obj = create(area)
            obj.frame:Hide()
            ui.sections[sec.key] = obj
        end
    end
end

local function CreateMainFrame()
    ui = {}
    frame = CreateFrame("Frame", "DungeonQuestAtlasFrame", UIParent, "PortraitFrameTemplate")
    frame:Hide()
    frame:SetSize(FRAME_W, FRAME_H)
    local w = ns.db.window
    frame:SetPoint(w.point or "CENTER", UIParent, w.relPoint or "CENTER", w.x or 0, w.y or 0)
    -- DIALOG (como otros diarios de mazmorras): con HIGH, una ventana DIALOG de otro addon nos tapaba.
    -- Con SetToplevel, la ultima pulsada queda encima
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function()
        frame:StopMovingOrSizing()
        SavePosition()
    end)
    frame:SetScript("OnShow", ns.RefreshUI)
    tinsert(UISpecialFrames, "DungeonQuestAtlasFrame") -- respaldo: en combate (ns.HookEscape)
    ns.HookEscape(frame)
    ns.GamepadNavFor(DungeonQuestAtlasFrame) -- con mando, sus botones son de la ventana
    frame.padCanGoBack, frame.padGoBack = ns.CanGoBack, ns.GoBack -- B / circulo: atras antes que cerrar
    -- Clic derecho mantenido y arrastrar: mas grande o mas pequena (la escala de opciones)
    ns.EnableRightDragScale(frame, { frame }, function(scale)
        ns.db.scale = scale
        SavePosition()
    end)
    if frame.SetTitle then frame:SetTitle("|cffd597ffDungeon Quest Atlas Forever|r") end
    if frame.SetPortraitToAsset then frame:SetPortraitToAsset(LOGO) end
    -- Rueda dentada de las opciones en la barra del titulo, a la izquierda de la X
    -- (al nivel de la X: si no, el borde de la plantilla, NineSlice, la tapa)
    local cog = CreateFrame("Button", nil, frame)
    cog:SetSize(20, 20)
    if frame.CloseButton then
        cog:SetPoint("RIGHT", frame.CloseButton, "LEFT", -1, 0)
        cog:SetFrameLevel(frame.CloseButton:GetFrameLevel())
    else
        cog:SetPoint("TOPRIGHT", -28, -3)
        cog:SetFrameLevel(frame:GetFrameLevel() + 10)
    end
    local cogIcon = cog:CreateTexture(nil, "ARTWORK")
    cogIcon:SetAllPoints()
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("questlog-icon-setting") then
        cogIcon:SetAtlas("questlog-icon-setting")
    else
        cogIcon:SetTexture("Interface\\Buttons\\UI-OptionsButton")
    end
    cog:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    cog:SetScript("OnClick", function() ns.OpenOptions() end)
    ns.AddTooltip(cog, L.MAP_MENU_OPTIONS)

    -- Tema claro u oscuro, a la izquierda de la rueda: una luna para pasar al oscuro y un sol
    -- para volver al claro (img/theme_moon y theme_sun, de _project/tools/dqa_art/theme_icons.py;
    -- la mascara redonda no vale sobre colores planos: salian un cuadrado y una "L")
    local theme = CreateFrame("Button", nil, frame)
    theme:SetSize(22, 22)
    theme:SetPoint("RIGHT", cog, "LEFT", -2, 0)
    theme:SetFrameLevel(cog:GetFrameLevel())
    -- "?" de Tutoriales, a la izquierda del tema
    local help = CreateFrame("Button", nil, frame)
    help:SetSize(22, 22)
    help:SetPoint("RIGHT", theme, "LEFT", -2, 0)
    help:SetFrameLevel(cog:GetFrameLevel())
    help:SetNormalTexture("Interface\\Common\\help-i")
    help:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    help:SetScript("OnClick", function() ns.ShowSection("tutorials") end)
    ns.AddTooltip(help, L.TAB_TUTORIALS)
    local themeIcon = theme:CreateTexture(nil, "ARTWORK")
    themeIcon:SetAllPoints()
    themeIcon:SetTexture(ns.IMG .. (ns.IsDarkTheme() and "theme_sun" or "theme_moon"))
    local glow = theme:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAllPoints()
    glow:SetTexture(ns.IMG .. (ns.IsDarkTheme() and "theme_sun" or "theme_moon"))
    glow:SetBlendMode("ADD")
    glow:SetAlpha(0.5)
    theme:SetScript("OnClick", function()
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        ns.SetTheme(ns.IsDarkTheme() and "light" or "dark")
    end)
    theme:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(ns.IsDarkTheme() and L.THEME_LIGHT or L.THEME_DARK, 1, 0.82, 0)
        GameTooltip:AddLine(L.THEME_TOOLTIP, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    theme:SetScript("OnLeave", GameTooltip_Hide)
    ns.ApplyScale()

    CreateTopBar()
    local area = CreateFrame("Frame", nil, frame)
    area:SetPoint("TOPLEFT", 6, -60)
    area:SetPoint("BOTTOMRIGHT", -6, 7)
    CreateHome(area)
    CreateBook(area)
    CreateMapView(area)
    CreateSections(area)
    CreateTabs()
    CreateSideTabs()
    ns.ui = ui
end

-- Cambia el idioma de la ventana ("auto" = el del juego). Los textos se ponen
-- al construirla, asi que se rehace: la vieja se esconde y no se vuelve a usar
-- (una ventana suelta por cambio de idioma, que se hace muy de vez en cuando).
StaticPopupDialogs["DQA_LANGUAGE_RELOAD"] = {
    text = "%s", button1 = RELOADUI, button2 = CANCEL,
    OnAccept = function() (C_UI and C_UI.Reload or ReloadUI)() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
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

-- Rehace la ventana (idioma, tarjetas por fila): lo que depende de eso se monta al construirla
function ns.RebuildMainFrame()
    if not frame then return end
    local shown = frame:IsShown()
    frame:Hide()
    CreateMainFrame()
    frame:SetShown(shown)
end

-- ------------------------------------------
-- Esc cierra las ventanas de DQA
-- ------------------------------------------
-- Forever (wow-ui-source, rama forever, 1.60.1.71139) ya no cierra UISpecialFrames en
-- cuanto se pulsa Esc: ToggleGameMenu recorre los manejadores de Blizzard_GameMenuEsc por
-- prioridad (dialogos, menus, lanzar hechizos, modo mando...) y CloseAllWindows (que es quien
-- mira UISpecialFrames) va casi al final; cualquiera de antes se queda la pulsacion.
-- No se usa RegisterGameMenuEscHandler: llamarla desde un addon escribe en las tablas de
-- Blizzard_GameMenuEsc y contaminaba la barra del mando al cargar (ADDON_ACTION_FORBIDDEN de
-- SetPreferredGamepadInteractTarget, 4.03). La ventana recibe ella el teclado: Esc la cierra
-- (y no llega al juego); las demas teclas siguen al juego. En combate SetPropagateKeyboardInput
-- esta restringida: todo sigue al juego y queda UISpecialFrames.
-- No entra la ventana de la partida (protegida, no se esconde en combate) ni el plano en pantalla.
local ESC_FRAMES = { "DungeonQuestAtlasCopyDialog", "DungeonQuestAtlasModeChooser", "DungeonQuestAtlasDressingRoom",
    "DungeonQuestAtlasRollHistory", "DungeonQuestAtlasRunHistory", "DungeonQuestAtlasFrame" }
function ns.CloseOnEscape()
    for _, name in ipairs(ESC_FRAMES) do
        local f = _G[name]
        -- Una a una, como las capas: primero los dialogos encima y al final la ventana principal
        if f and f.IsShown and f:IsShown() then
            f:Hide()
            return true
        end
    end
    return false
end
function ns.HookEscape(f)
    if not (f.EnableKeyboard and f.SetPropagateKeyboardInput) then return end
    -- Abierta por primera vez en combate: SetPropagateKeyboardInput esta restringida
    -- (ADDON_ACTION_BLOCKED). Hasta salir de combate solo vale UISpecialFrames
    if InCombatLockdown() then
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
        local esc = key == "ESCAPE"
        self:SetPropagateKeyboardInput(not esc)
        if esc then ns.CloseOnEscape() end
    end)
end

-- /dqa y el minimapa: se abre en la ultima pagina que viste (los saltos a
-- una mision o a un jefe, ns.ShowQuest / ns.ShowBoss, van a su pagina)
function ns.ToggleMainFrame()
    if not frame then CreateMainFrame() end
    -- La primera vez (y tras la 4.06, que cambio las pestanas): los tutoriales
    if not frame:IsShown() and not ns.db.tutorialSeen then
        ns.db.tutorialSeen = true
        ns.char.section = "tutorials"
    end
    frame:SetShown(not frame:IsShown())
    if frame:IsShown() then frame:Raise() end -- encima de las demas ventanas de su capa
end

-- Salta a una mision (pasos de una cadena)
function ns.ShowQuest(id)
    -- Las de monturas, mascotas y juguetes fuera de mazmorras: su hoja, en Coleccion
    local q = ns.Quests and ns.Quests[id]
    if q and q.collect and ns.ShowCollectQuest then
        if not frame then CreateMainFrame() end
        frame:Show()
        return ns.ShowCollectQuest(id)
    end
    if not frame then CreateMainFrame() end
    for _, raid in ipairs(ns.Raids) do -- las de las bandas, en su pestana Misiones
        if tContains(raid.quests or {}, id) then return ns.OpenRaid(raid, nil, "quests", id) end
    end
    for _, d in ipairs(ns.Dungeons) do
        if tContains(d.quests, id) then
            ns.char.dungeon = d.key
            break
        end
    end
    -- Las de tu clase que no son de ninguna mazmorra: en Mi clase
    if ns.ShowClassQuest and ns.IsClassQuest(q) and ns.IsForMe(q) and not ns.DungeonOfQuest(id) then
        frame:Show()
        return ns.ShowClassQuest(id)
    end
    frame:Show()
    ShowTab("quests")
    ui.panels.quests:SelectQuest(id)
end

-- Boton "Ver mapa": el plano en la misma ventana; con bossIndex, en la planta de
-- ese jefe y con su chincheta resaltada
function ns.ShowDungeonMap(d, bossIndex)
    if not ns.DungeonMaps(d) then return end
    if not frame then CreateMainFrame() end
    ui.mapBoss = bossIndex or false -- false: "Ver mapa" sin jefe, quita el resalte
    ns.char.section = "dungeons"
    ns.char.dungeon = d.key
    ns.char.view = "map"
    if frame:IsShown() then ns.RefreshUI() else frame:Show() end
end

-- Mision que se coge ("start") o se entrega ("end") dentro de la mazmorra: el plano en su
-- planta, con su marca latiendo. false si no tiene sitio en el plano.
function ns.ShowQuestOnDungeonMap(d, questID, act)
    local floor = ns.DungeonMaps(d) and ns.QuestSpotFloor(d, questID, act)
    if not floor then return false end
    if not frame then CreateMainFrame() end
    ui.mapQuest = { id = questID, floor = floor }
    ns.ShowDungeonMap(d)
    return true
end

-- Abre la ventana en la pagina de una mazmorra (entradas del mapa del mundo)
function ns.OpenDungeon(d)
    if not frame then CreateMainFrame() end
    ns.char.section = "dungeons"
    ns.char.dungeon = d.key
    ns.char.view = "dungeon"
    if frame:IsShown() then ns.RefreshUI() else frame:Show() end
end

-- Pagina de una banda (su entrada en el mapa del mundo)
function ns.OpenRaid(raid, boss, tab, questID)
    if not frame then CreateMainFrame() end
    ns.ShowRaid(raid, boss, tab, questID)
    if not frame:IsShown() then frame:Show() end
end

-- Salta a un jefe (chinchetas del mapa de la mazmorra: su botin). tab: la
-- pestana lateral ("loot" si no se dice)
function ns.ShowBoss(d, index, tab)
    if d.size then return ns.OpenRaid(d, index, tab or "loot") end -- chinchetas del plano de una banda
    if not frame then CreateMainFrame() end
    ns.char.dungeon = d.key
    ui.boss, ui.bossDungeon = index, d.key
    frame:Show()
    ShowTab(tab or "loot")
end

-- ==========================================
-- CAJA PARA COPIAR (Wowhead y /dqa export)
-- ==========================================
-- Un addon no puede abrir el navegador ni escribir en el portapapeles: el
-- texto queda seleccionado para Ctrl+C.

local dialog
function ns.ShowCopyDialog(titleText, text)
    if not dialog then
        dialog = CreateFrame("Frame", "DungeonQuestAtlasCopyDialog", UIParent, "BasicFrameTemplateWithInset")
        dialog:SetSize(520, 300)
        dialog:SetPoint("CENTER")
        dialog:SetFrameStrata("DIALOG")
        dialog:SetMovable(true)
        dialog:EnableMouse(true)
        dialog:RegisterForDrag("LeftButton")
        dialog:SetScript("OnDragStart", dialog.StartMoving)
        dialog:SetScript("OnDragStop", dialog.StopMovingOrSizing)
        tinsert(UISpecialFrames, "DungeonQuestAtlasCopyDialog")
        ns.GamepadNavFor(DungeonQuestAtlasCopyDialog) -- con mando, sus botones son de la ventana

        dialog.title = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        dialog.title:SetPoint("TOP", 0, -5)

        local hint = dialog:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        hint:SetPoint("BOTTOM", 0, 10)
        hint:SetText(L.COPY_HINT)

        local scroll = CreateFrame("ScrollFrame", nil, dialog, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 14, -32)
        scroll:SetPoint("BOTTOMRIGHT", -32, 28)
        dialog.box = CreateFrame("EditBox", nil, scroll)
        dialog.box:SetMultiLine(true)
        dialog.box:SetFontObject("ChatFontNormal")
        dialog.box:SetSize(460, 240)
        dialog.box:SetAutoFocus(true)
        dialog.box:SetScript("OnEscapePressed", function() dialog:Hide() end)
        -- Solo para copiar: cualquier edicion se deshace
        dialog.box:SetScript("OnTextChanged", function(self, user)
            if user then self:SetText(dialog.text); self:HighlightText() end
        end)
        scroll:SetScrollChild(dialog.box)
    end
    dialog.text = text
    dialog.title:SetText(titleText)
    dialog.box:SetText(text)
    dialog:Show()
    dialog.box:SetFocus()
    dialog.box:HighlightText()
end
