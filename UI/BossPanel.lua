local _, ns = ...
local L = ns.L

-- ==========================================
-- JEFES Y BOTIN
-- ==========================================
-- Pagina izquierda del libro: botones de jefe del Diario, con la cara del jefe
-- en el hueco redondo del boton (ns.CreateBossList). Pestanas laterales de la
-- pagina derecha: Botin (ns.CreateLootPanel) y Modelo (ns.CreateModelPanel).
-- Nombre e historia salen del Diario del juego si lo conoce (Core/Journal.lua);
-- si no, el nombre de Data/Bosses.lua.

local unpack = unpack or table.unpack
-- Delante de "Raro" sobre el papel: el dragon plateado de los raros del juego (el
-- texto, en tinta: ningun color claro se lee sobre el pergamino)
ns.RARE_PREFIX = "|A:nameplates-icon-elite-silver:14:14|a "
local ICON = {
    trash = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
    object = "Interface\\Icons\\INV_Box_01",
    recipes = "Interface\\Icons\\INV_Scroll_05",
    unknown = "Interface\\Icons\\INV_Misc_QuestionMark",
}
local SEP = "  ·  "
-- Distancia de la camara del modelo 3D: el cuerpo entero en la pagina
local MODEL_DISTANCE = 2

-- Retrato del jefe con su modelo (displayID); si el cliente no puede, un icono
function ns.SetBossPortrait(texture, boss)
    texture:SetTexture(nil)
    if boss.display and SetPortraitTextureFromCreatureDisplayID then
        pcall(SetPortraitTextureFromCreatureDisplayID, texture, boss.display)
        if texture:GetTexture() then return end
    end
    texture:SetTexture(ICON[boss.kind] or ICON.unknown)
end

-- Nombre en el idioma del cliente: el del Diario si conoce al jefe; si no, el
-- del tooltip del juego por su npcID (como los PNJ de las misiones)
function ns.BossName(boss, d)
    if boss.kind == "trash" then return L.TRASH end
    if boss.kind == "recipes" then return L.RECIPES end
    local journal = d and ns.JournalBoss(d, boss)
    if journal then return journal.name end
    -- Nombre en el idioma del cliente de Data/BossNames.lua (de Wowhead Forever)
    local names = boss.npcID and ns.BossNames and ns.BossNames[boss.npcID]
    if names and names[ns.LOCALE] then return names[ns.LOCALE] end
    -- Nombre visto dentro de la mazmorra (en el idioma del cliente) antes que el tooltip,
    -- que a veces aun no tiene al PNJ en cache y devuelve el ingles de los datos
    local seen = boss.npcID and ns.RunSeenName and ns.RunSeenName(boss.npcID)
    if seen then return seen end
    return boss.npcID and ns.PlaceName(boss) or boss.name
end

-- "Nivel 19 · Raro · 3 objetos"; rarePrefix: lo que va delante de "Raro"
function ns.BossInfo(boss, rarePrefix)
    local info = {}
    local level = type(boss.level) == "table" and table.concat(boss.level, "-") or boss.level
    if level then info[#info + 1] = L.LEVEL .. " " .. level end
    if boss.kind == "rare" then info[#info + 1] = (rarePrefix or "") .. L.RARE end
    -- Solo una faccion puede atacarlo: su emblema y "Solo Horda"
    if boss.faction then
        info[#info + 1] = ns.FactionMarkup(boss.faction, 14) .. (boss.faction == "Horde" and L.BOSS_HORDE_ONLY or L.BOSS_ALLIANCE_ONLY)
    end
    info[#info + 1] = L.ITEMS:format(#boss.loot)
    return table.concat(info, SEP)
end

-- Probabilidad (%) de un objeto en el botin de un jefe, si se conoce
function ns.LootChance(boss, itemID)
    for _, it in ipairs(boss and boss.loot or {}) do
        if it[1] == itemID then return it[2] end
    end
end

-- Imagen del Diario (128x64) o, si no, la cara del jefe (retrato redondo)
local function SetBossImage(creature, portrait, boss, d)
    local journal = ns.JournalBoss(d, boss)
    creature:SetShown(journal and journal.icon ~= nil)
    portrait:SetShown(not (journal and journal.icon))
    if journal and journal.icon then
        creature:SetTexture(journal.icon)
    else
        ns.SetBossPortrait(portrait, boss)
    end
end

-- Marca de jefe muerto: la X roja del juego (size px; quien la crea la coloca)
-- y una placa oscura "Derrotado" (ancho segun el texto). Las dos ocultas.
function ns.CreateSlainMark(parent, size)
    local cross = parent:CreateTexture(nil, "OVERLAY", nil, 3)
    cross:SetSize(size, size)
    cross:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
    cross:Hide()
    local slain = ns.CreateDarkBox(parent, 10)
    slain:SetFrameLevel(parent:GetFrameLevel() + 5)
    slain:SetHeight(16)
    local text = slain:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetPoint("CENTER", 0, 0)
    text:SetTextColor(1, 0.3, 0.25)
    text:SetText(L.BOSS_KILLED)
    slain:SetWidth(math.max(56, text:GetStringWidth() + 16))
    slain:Hide()
    return cross, slain
end

-- Marco del retrato como el del objetivo del juego: el dragon plateado en los
-- raros (reflejado: rodea la cara por la izquierda y no tapa el nombre) y el
-- nivel en la moneda negra con aro dorado, abajo a la derecha ("??" si no se sabe).
-- Borde interior del arco en el atlas del dragon reflejado (80x79): circulo ajustado
-- a su borde, centro (42,9, 41) y radio 27,3. El hueco del boton del Diario es un
-- circulo de radio 30,5 con centro 8 px por debajo de la cara, cortado por abajo: el
-- dragon siguiendolo entero quedaba bajo. Va centrado en lo que se ve (la cara y la
-- cupula), en (36, 28,5) desde la esquina de la fila, con radio 27,5 (maqueta).
local DRAGON, LEVEL_RING = "ui-hud-unitframe-target-portraiton-boss-rare-silver",
    "ui-hud-unitframe-target-portraiton-boss-iconring"

local function AtlasInfo(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
end

local function DecoratePortrait(row)
    -- Sobresale de la fila (como en el marco de objetivo): va en su propio marco, por
    -- encima de las filas vecinas.
    local k = 27.5 / 27.3
    local holder = CreateFrame("Frame", nil, row)
    holder:SetAllPoints()
    holder:SetFrameLevel(row:GetFrameLevel() + 8)
    local dragon = holder:CreateTexture(nil, "OVERLAY")
    local info = AtlasInfo(DRAGON)
    if info and info.file then
        dragon:SetTexture(info.file)
        dragon:SetTexCoord(info.rightTexCoord, info.leftTexCoord, info.topTexCoord, info.bottomTexCoord)
    end
    dragon:SetSize(80 * k, 79 * k)
    dragon:SetPoint("TOPLEFT", row, "TOPLEFT", 36 - 42.9 * k, -(28.5 - 41 * k))
    dragon:Hide()
    row.dragon, row.hasDragon = dragon, info and info.file and true

    local badge = CreateFrame("Frame", nil, row)
    badge:SetSize(22, 22)
    badge:SetPoint("CENTER", row, "LEFT", ns.JOURNAL_HOLE_X + 16, -15)
    badge:SetFrameLevel(row:GetFrameLevel() + 9) -- encima del dragon de los raros (+8)
    local ring = badge:CreateTexture(nil, "ARTWORK")
    ring:SetAllPoints()
    if AtlasInfo(LEVEL_RING) then
        ring:SetAtlas(LEVEL_RING)
    else
        ring:SetColorTexture(0, 0, 0, 0.9)
        ring:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    end
    badge.text = badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    badge.text:SetPoint("CENTER", 0, 0)
    row.levelBadge = badge
end

local function UpdatePortraitFrame(row, boss)
    row.dragon:SetShown(boss.kind == "rare" and row.hasDragon or false)
    local level = type(boss.level) == "table" and boss.level[1] or boss.level
    row.levelBadge:SetShown(boss.kind == nil or boss.kind == "rare") -- cofres, objetos, recetas: sin nivel
    row.levelBadge.text:SetText(level and tostring(level) or "??")
end

-- ------------------------------------------
-- Lista de jefes (pagina izquierda del libro)
-- ------------------------------------------
-- Los botones de jefe del Diario, con la cara del jefe en el hueco redondo.
-- Clic: onSelect(indice); clic derecho: derrotado o no. :SetDungeon(d, elegido)
function ns.CreateBossList(parent, onSelect)
    local list = { dungeon = nil, index = nil }

    local empty = ns.PaperText(parent, "QuestFont")
    empty:SetPoint("TOP", 0, -30)
    empty:SetText(L.NO_BOSSES)

    local rows = ns.CreateScrollList(parent, 54, function(row)
        ns.SetupJournalButton(row)
        -- Imagen del Diario: donde la pone Blizzard (sale un poco por arriba)
        row.creature = row:CreateTexture(nil, "OVERLAY")
        row.creature:SetSize(128, 64)
        row.creature:SetPoint("TOPLEFT", -4, 13)
        -- Sin ella, la cara del jefe, redonda, en el centro del hueco
        row.portrait = row:CreateTexture(nil, "ARTWORK")
        ns.PlaceInHole(row.portrait, row)
        row.portrait:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormalMed3")
        row.label:SetPoint("TOPLEFT", 72, -11) -- fuera del borde curvo del hueco
        row.label:SetPoint("RIGHT", -12, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        ns.RowText(row.label)
        row.info = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.info:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -4)
        row.info:SetTextColor(unpack(ns.PARCHMENT_SUB))
        ns.RowText(row.info)
        -- Jefe muerto: cruz roja sobre la cara y la placa "Derrotado" debajo
        row.cross, row.slain = ns.CreateSlainMark(row, ns.JOURNAL_HOLE_SIZE + 4)
        ns.PlaceInHole(row.cross, row, ns.JOURNAL_HOLE_SIZE + 4)
        row.slain:SetPoint("BOTTOM", row, "BOTTOMLEFT", ns.JOURNAL_HOLE_X, 1)
        -- Moneda de Undermine (ns.RealBosses, Core/RunLog.lua): encendida si aun puede soltarla hoy
        row.real = row:CreateTexture(nil, "OVERLAY", nil, 3)
        row.real:SetSize(16, 16)
        row.real:SetPoint("RIGHT", -12, 1)
        row.real:SetTexture(ns.REAL_ICON)
        row.real:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        DecoratePortrait(row)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.padAlt = "PAD_KILLED" -- con mando (UI/GamepadNav.lua): que hace el clic derecho
        row:SetScript("OnClick", function(self, button)
            if button == "RightButton" then
                if self.kind == "recipes" then return end
                ns.ToggleBossKill(list.dungeon, ns.Bosses[list.dungeon.key][self.index])
            else
                if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN) end
                onSelect(self.index)
            end
        end)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.label:GetText())
            if self.real:IsShown() then
                local looted = self.realLooted
                GameTooltip:AddLine((looted and L.REAL_BOSS_DONE or L.REAL_BOSS_OPEN):format(ns.RealName()),
                    looted and 0.6 or 1, looted and 0.6 or 0.82, looted and 0.6 or 0, true)
            end
            if self.kind ~= "recipes" then GameTooltip:AddLine(L.BOSS_KILL_HINT, 1, 1, 1, true) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", GameTooltip_Hide)
    end, function(row, item)
        local boss, d = item.boss, list.dungeon
        row.index, row.kind = item.index, boss.kind
        SetBossImage(row.creature, row.portrait, boss, d)
        UpdatePortraitFrame(row, boss)
        row.label:SetText((boss.kind == "rare" and "|cffc0c0ff" or "") .. ns.BossName(boss, d) .. "|r")
        local killed = ns.IsBossKilled(d, boss)
        row.info:SetText(ns.BossInfo(boss))
        row.creature:SetDesaturated(killed)
        row.portrait:SetDesaturated(killed)
        row.label:SetAlpha(killed and 0.6 or 1)
        row.cross:SetShown(killed)
        row.slain:SetShown(killed)
        local canReal = false
        for _, b in ipairs(ns.RealBosses(d)) do if b == boss then canReal = true break end end
        row.realLooted = canReal and ns.RealLooted(d, boss)
        row.real:SetShown(canReal)
        row.real:SetDesaturated(row.realLooted or false)
        row.real:SetAlpha(row.realLooted and 0.35 or 1)
        row.label:SetPoint("RIGHT", canReal and -32 or -12, 0)
        ns.SetJournalButtonSelected(row, item.index == list.index)
    end)

    function list:SetShown(shown)
        parent:SetShown(shown)
    end

    function list:SetDungeon(d, index)
        self.dungeon, self.index = d, index
        local bosses = d and ns.Bosses[d.key] or {}
        empty:SetShown(#bosses == 0)
        local items = {}
        for i, boss in ipairs(bosses) do items[i] = { index = i, boss = boss } end
        rows:SetItems(items)
    end

    return list
end

-- ------------------------------------------
-- Botin (pestana lateral)
-- ------------------------------------------
-- Sin jefe elegido: todo el botin de la mazmorra, cada objeto con "Jefe: X"
-- debajo (clic, ese jefe); con jefe, solo el suyo y su probabilidad. Arriba un
-- desplegable por tipo de objeto (ns.LOOT_FILTERS).

-- Tipo de un objeto para el filtro: classID e INVTYPE de GetItemInfoInstant
-- (sin el objeto en cache, solo "Todo" lo muestra)
local ACCESSORY = { INVTYPE_NECK = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true }
function ns.LootCategory(itemID)
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not instant then return nil end
    local _, _, _, equipLoc, _, classID = instant(itemID)
    if classID == 2 then return "weapons" end
    if classID == 9 then return "recipes" end
    if equipLoc == "INVTYPE_RELIC" then return "relics" end -- idolos, libros y totems
    if classID == 4 then return ACCESSORY[equipLoc] and "accessories" or "armor" end
    if classID then return "other" end
end
ns.LOOT_FILTERS = { { "all", "LOOT_ALL" }, { "weapons", "LOOT_WEAPONS" }, { "armor", "LOOT_ARMOR" },
    { "accessories", "LOOT_ACCESSORIES" }, { "relics", "LOOT_RELICS" }, { "sets", "LOOT_SETS" }, { "recipes", "RECIPES" }, { "other", "LOOT_OTHER" } }

-- Lo que se ve a la derecha de un objeto: su %, o "Probable" si nadie lo ha visto caer aun
function ns.LootExtra(item)
    if item.probable then return L.LOOT_PROBABLE end
    return item[2] and (item[2] .. "%")
end

-- Todo el botin de la mazmorra: { itemID, %, from = { jefes } }, sin repetir objetos
-- (las recetas caen de varios jefes: el primero que la suelta y "+N")
-- Jefes de una mazmorra (Data/Bosses.lua) o de una banda (los suyos, en Data/Raids.lua)
function ns.BossesOf(d)
    return d and (ns.Bosses[d.key] or d.bosses) or {}
end

function ns.DungeonLoot(d)
    local items, seen = {}, {}
    for i, boss in ipairs(ns.BossesOf(d)) do
        if boss.kind ~= "recipes" then
            for _, it in ipairs(boss.loot or {}) do
                local item = seen[it[1]]
                if item then
                    item.from[#item.from + 1] = i
                else
                    item = { it[1], it[2], from = { i }, probable = it.probable }
                    seen[it[1]] = item
                    items[#items + 1] = item
                end
            end
        end
    end
    return items
end

-- Filtro por clase, como el del Diario: lo que esa clase lleva (armadura de su
-- tipo y armas que sabe usar, reglas de vanilla). Los guerreros y paladines ven
-- mallas y placas (placas desde el 40); cazadores y chamanes, cuero y mallas.
-- Cuellos, anillos, abalorios, capas y lo que no se equipa: para todas.
ns.LOOT_CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local ARMOR = { -- subclase de armadura (classID 4) -> clases
    [1] = "PRIEST MAGE WARLOCK", [2] = "ROGUE DRUID HUNTER SHAMAN", [3] = "HUNTER SHAMAN WARRIOR PALADIN",
    [4] = "WARRIOR PALADIN", [6] = "WARRIOR PALADIN SHAMAN", [7] = "PALADIN", [8] = "DRUID", [9] = "SHAMAN",
}
local WEAPON = { -- subclase de arma (classID 2) -> clases
    [0] = "WARRIOR PALADIN HUNTER SHAMAN", [1] = "WARRIOR PALADIN HUNTER SHAMAN",
    [2] = "WARRIOR HUNTER ROGUE", [3] = "WARRIOR HUNTER ROGUE", [18] = "WARRIOR HUNTER ROGUE", [16] = "WARRIOR HUNTER ROGUE",
    [4] = "WARRIOR PALADIN ROGUE SHAMAN PRIEST DRUID", [5] = "WARRIOR PALADIN SHAMAN DRUID",
    [6] = "WARRIOR PALADIN HUNTER DRUID", [7] = "WARRIOR PALADIN HUNTER ROGUE MAGE WARLOCK", [8] = "WARRIOR PALADIN HUNTER",
    [10] = "WARRIOR HUNTER SHAMAN DRUID PRIEST MAGE WARLOCK", [13] = "WARRIOR HUNTER ROGUE SHAMAN DRUID",
    [15] = "WARRIOR HUNTER ROGUE SHAMAN DRUID PRIEST MAGE WARLOCK", [19] = "PRIEST MAGE WARLOCK",
}
local ANY_CLASS = { INVTYPE_NECK = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true, INVTYPE_CLOAK = true }
local OFF_HAND = "PRIEST MAGE WARLOCK DRUID SHAMAN PALADIN" -- INVTYPE_HOLDABLE

-- nil (sin datos del objeto): se muestra
function ns.ClassCanUse(itemID, class)
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not instant then return true end
    local _, _, _, equipLoc, _, classID, subID = instant(itemID)
    local list
    if ANY_CLASS[equipLoc] then return true
    elseif equipLoc == "INVTYPE_HOLDABLE" then list = OFF_HAND
    elseif classID == 4 then list = ARMOR[subID]
    elseif classID == 2 then list = WEAPON[subID]
    end
    if not list then return true end
    return list:find(class, 1, true) ~= nil
end

-- Profesion de una receta (subclase del juego, classID 9) y su icono
local PROF_SIZE = 22
local PROF_ICONS = { [1] = "Trade_LeatherWorking", [2] = "Trade_Tailoring", [3] = "Trade_Engineering",
    [4] = "Trade_BlackSmithing", [5] = "INV_Misc_Food_15", [6] = "Trade_Alchemy", [7] = "Spell_Holy_SealOfSacrifice",
    [8] = "Trade_Engraving", [9] = "Trade_Fishing", [10] = "INV_Misc_Gem_01" }
function ns.RecipeProfession(itemID)
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not instant then return nil end
    local _, _, _, _, _, classID, subID = instant(itemID)
    if classID == 9 and PROF_ICONS[subID] then return subID end
end
function ns.RecipeProfessionName(sub)
    local info = C_Item and C_Item.GetItemSubClassInfo or GetItemSubClassInfo
    local name = info and info(9, sub)
    return type(name) == "string" and name ~= "" and name or ("#" .. sub)
end

local function FilterLoot(items, filter, class)
    if filter == "all" and not class then return items end
    local out = {}
    for _, it in ipairs(items) do
        if (filter == "all" or (filter == "sets" and ns.ItemSetOf(it[1])) or ns.LootCategory(it[1]) == filter)
            and (not class or ns.ClassCanUse(it[1], class)) then
            out[#out + 1] = it
        end
    end
    return out
end

-- Botin por rareza (epico, raro, poco comun, comun), con los materiales al final. Sin datos
-- del objeto aun, cuenta como comun; al llegar, ITEM_DATA_LOAD_RESULT refresca y se recoloca
local function RarityRank(itemID)
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local classID = instant and select(6, instant(itemID))
    if classID == 7 then return -1 end
    return C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(itemID) or 1
end

function ns.SortLootByRarity(items)
    local rows = {}
    for i, item in ipairs(items) do rows[i] = { item = item, index = i, rank = RarityRank(item[1]) } end
    table.sort(rows, function(a, b)
        if a.rank ~= b.rank then return a.rank > b.rank end
        return a.index < b.index
    end)
    local out = {}
    for i, row in ipairs(rows) do out[i] = row.item end
    return out
end

-- "Recetas y patrones": primero las propias de la mazmorra (las del juego original, ID por
-- debajo de 250000, y las sueltas de Forever de UNIQUE_RECIPES), luego las series de Forever
-- que caen en todas partes; cada grupo en su orden.
local UNIQUE_RECIPES = { [252893] = true, [251453] = true, [274049] = true } -- Timbermaw Tunic, Breastplate of Salvation, 9-60 Battery Pack
function ns.SortRecipesUniqueFirst(items)
    local own, rest = {}, {}
    for _, item in ipairs(items) do
        local list = (item[1] < 250000 or UNIQUE_RECIPES[item[1]]) and own or rest
        list[#list + 1] = item
    end
    for _, item in ipairs(rest) do own[#own + 1] = item end
    return own
end

-- page: la pagina derecha entera; bar: la franja de arriba (desplegables)
function ns.CreateLootPanel(page, bar)
    -- Tipo de objeto y clase: los que dejo el jugador (ns.char.lootFilter / lootClass).
-- Lo usan Mazmorras y Bandas (UI/Raids.lua): panel.onSelectBoss elige un jefe al pulsar su nombre.
    local panel = { dungeon = nil, index = nil, filter = ns.char and ns.char.lootFilter or "all",
        class = ns.char and ns.char.lootClass or nil }
    local frame = CreateFrame("Frame", nil, page)
    frame:SetPoint("TOPLEFT", 0, -34)
    frame:SetPoint("BOTTOMRIGHT")

    local filter = CreateFrame("DropdownButton", nil, bar, "WowStyle1DropdownTemplate")
    filter:SetWidth(150)
    filter:SetPoint("RIGHT", bar, "RIGHT", -150, 0)
    if filter.SetupMenu then
        filter:SetupMenu(function(_, root)
            for _, o in ipairs(ns.LOOT_FILTERS) do
                root:CreateRadio(L[o[2]], function() return panel.filter == o[1] end,
                    function() panel.filter = o[1]; ns.char.lootFilter = o[1]; panel:Refresh() end)
            end
        end)
    end
    panel.filterButton = filter

    -- Clase: un desplegable mas no cabe en la franja; boton redondo con el icono
    -- de la clase (gris = todas) y el menu con los nombres y colores del juego
    local CIRCLES = "Interface\\TargetingFrame\\UI-Classes-Circles"
    local classFilter = CreateFrame("DropdownButton", nil, bar)
    classFilter:SetSize(26, 26)
    classFilter:SetPoint("RIGHT", filter, "LEFT", -6, 0)
    classFilter.icon = classFilter:CreateTexture(nil, "ARTWORK")
    classFilter.icon:SetAllPoints()
    classFilter.icon:SetTexture(CIRCLES)
    local hl = classFilter:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    hl:SetBlendMode("ADD")
    function classFilter:Update()
        local class = panel.class or select(2, UnitClass("player"))
        local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
        if coords then self.icon:SetTexCoord(unpack(coords)) end
        self.icon:SetDesaturated(panel.class == nil)
        self.icon:SetAlpha(panel.class and 1 or 0.7)
    end
    classFilter:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local class = panel.class
        GameTooltip:SetText(class and ((LOCALIZED_CLASS_NAMES_MALE or {})[class] or class) or L.LOOT_CLASS_ALL)
        GameTooltip:Show()
    end)
    classFilter:SetScript("OnLeave", GameTooltip_Hide)
    classFilter:Update()
    if classFilter.SetupMenu then
        classFilter:SetupMenu(function(_, root)
            root:CreateRadio(L.LOOT_CLASS_ALL, function() return panel.class == nil end,
                function() panel.class = nil; ns.char.lootClass = nil; panel:Refresh() end)
            for _, class in ipairs(ns.LOOT_CLASSES) do
                local name = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]) or class
                local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
                if color and color.WrapTextInColorCode then name = color:WrapTextInColorCode(name) end
                root:CreateRadio(name, function() return panel.class == class end,
                    function() panel.class = class; ns.char.lootClass = class; panel:Refresh() end)
            end
        end)
    end
    panel.classButton = classFilter

    -- Recetas por profesion (como FDJ 2.0.7, codigo propio): fila de iconos encima de la lista
    -- con las profesiones que hay; clic, solo las de esa; otro clic, todas. Nombres, del juego.
    local profBar = CreateFrame("Frame", nil, frame)
    profBar:SetPoint("TOPLEFT", 4, 0)
    profBar:SetSize(1, PROF_SIZE)
    local profButtons = {}
    local function ProfButton(i)
        local b = profButtons[i]
        if b then return b end
        b = CreateFrame("Button", nil, profBar)
        b:SetSize(PROF_SIZE, PROF_SIZE)
        b:SetPoint("LEFT", (i - 1) * (PROF_SIZE + 4), 0)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        local h = b:CreateTexture(nil, "HIGHLIGHT")
        h:SetAllPoints()
        h:SetColorTexture(1, 1, 1, 0.25)
        b:SetScript("OnClick", function(self)
            panel.profession = panel.profession ~= self.sub and self.sub or nil
            panel:Refresh()
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(ns.RecipeProfessionName(self.sub) .. " (" .. self.count .. ")")
            GameTooltip:AddLine(L.RECIPE_PROF_TIP, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        profButtons[i] = b
        return b
    end

    -- Enseña la fila con las profesiones de items (2 o mas) y deja solo la elegida
    local function ProfessionFilter(items, show)
        local count, subs = {}, {}
        if show then
            for _, it in ipairs(items) do
                local sub = ns.RecipeProfession(it[1])
                if sub then
                    if not count[sub] then subs[#subs + 1] = sub end
                    count[sub] = (count[sub] or 0) + 1
                end
            end
        end
        if #subs < 2 then subs = {} end
        table.sort(subs)
        if not count[panel.profession or -1] or #subs == 0 then panel.profession = nil end
        for i, sub in ipairs(subs) do
            local b = ProfButton(i)
            b.sub, b.count = sub, count[sub]
            b.icon:SetTexture("Interface\\Icons\\" .. PROF_ICONS[sub])
            local off = panel.profession and panel.profession ~= sub
            b.icon:SetDesaturated(off)
            b:SetAlpha(off and 0.5 or 1)
            b:Show()
        end
        for i = #subs + 1, #profButtons do profButtons[i]:Hide() end
        profBar:SetShown(#subs > 0)
        local top = #subs > 0 and -(PROF_SIZE + 6) or 0
        for _, area in ipairs({ panel.bossArea, panel.allArea }) do
            area:ClearAllPoints()
            area:SetPoint("TOPLEFT", 0, top)
            area:SetPoint("BOTTOMRIGHT")
        end
        if not panel.profession then return items end
        local out = {}
        for _, it in ipairs(items) do
            if ns.RecipeProfession(it[1]) == panel.profession then out[#out + 1] = it end
        end
        return out
    end

    local empty = ns.PaperText(frame, "QuestFont")
    empty:SetPoint("TOP", 0, -30)
    empty:SetWidth(300)
    empty:SetJustifyH("CENTER")

    -- Con jefe: recetas a la derecha con el jefe que mas la suelta ("+N" si hay
    -- mas); clic en el, su botin, y el tooltip con todos los que la sueltan
    local function SourceButton(row, anchor)
        local source = CreateFrame("Button", nil, row)
        source:SetPoint("TOPLEFT", anchor, "TOPLEFT", -3, 3)
        source:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", 3, -3)
        source:SetFrameLevel(row:GetFrameLevel() + 2)
        source:SetScript("OnClick", function(self) (panel.onSelectBoss or ns.SelectBoss)(self.from[1]) end)
        source:SetScript("OnEnter", function(self)
            anchor:SetTextColor(unpack(ns.INK_HEADER)) -- sobre el papel: granate, no dorado
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(L.TAB_BOSSES)
            local list, d = ns.BossesOf(panel.dungeon), panel.dungeon
            for _, i in ipairs(self.from) do
                local pct = ns.LootChance(list[i], self.itemID)
                GameTooltip:AddDoubleLine(ns.BossName(list[i], d), pct and (pct .. "%") or "", 1, 1, 1, 1, 1, 1)
            end
            GameTooltip:AddLine(L.MAP_PIN_TOOLTIP, 0.6, 0.8, 1)
            GameTooltip:Show()
        end)
        source:SetScript("OnLeave", function()
            anchor:SetTextColor(unpack(anchor.color))
            GameTooltip_Hide()
        end)
        return source
    end

    local function BossLabel(from)
        local d = panel.dungeon
        local boss = from and d and ns.BossesOf(d)[from[1]]
        return boss and (ns.BossName(boss, d) .. (#from > 1 and (" +" .. (#from - 1)) or ""))
    end

    -- Botin de los bichos: quien lo suelta (item.mobs) o cualquiera (item.all), en el tooltip
    local function MobsLine(item)
        if item.all then return L.DROPS_FROM_ALL end
        if item.mobs then return L.DROPS_FROM:format((item.mobs:gsub(" / ", ", "))) end
    end

    local bossArea = CreateFrame("Frame", nil, frame)
    bossArea:SetAllPoints()
    panel.bossArea = bossArea
    local bossLoot = ns.CreateScrollList(bossArea, ns.ITEM_ROW_HEIGHT + 2, function(row)
        ns.SetupItemButton(row)
        row.extra.color = ns.INK
        row.source = SourceButton(row, row.extra)
    end, function(row, item)
        local extra = ns.LootExtra(item)
        local from = BossLabel(item.from)
        if from then extra = from .. (extra and ("  " .. extra) or "") end
        ns.SetItemButton(row, item[1], nil, extra)
        row.onPlainClick = ns.OpenTokenQuest(item[1])
        row.tipLine = MobsLine(item)
        row.source.from, row.source.itemID = item.from, item[1]
        row.source:SetShown(from ~= nil)
    end)

    -- Sin jefe: la fila de botin y "Jefe: X" debajo, sobre el papel (tinta)
    local allArea = CreateFrame("Frame", nil, frame)
    allArea:SetAllPoints()
    panel.allArea = allArea
    local allLoot = ns.CreateScrollList(allArea, ns.ITEM_ROW_HEIGHT + 16, function(row)
        local item = CreateFrame("Button", nil, row)
        item:SetPoint("TOPLEFT")
        item:SetPoint("TOPRIGHT")
        item:SetHeight(ns.ITEM_ROW_HEIGHT)
        ns.SetupItemButton(item)
        row.item = item
        -- En tinta oscura y a la altura del nombre: la franja oscura de la fila ya
        -- se ha desvanecido ahi y el gris claro no se leia sobre el papel
        row.boss = ns.PaperText(row, "GameFontBlack", ns.INK)
        row.boss:SetPoint("TOPLEFT", item, "BOTTOMLEFT", 52, -1)
        row.boss.color = ns.INK
        row.source = SourceButton(row, row.boss)
    end, function(row, item)
        ns.SetItemButton(row.item, item[1], nil, ns.LootExtra(item))
        row.item.onPlainClick = ns.OpenTokenQuest(item[1])
        row.item.tipLine = MobsLine(item)
        row.boss:SetText(L.LOOT_BOSS:format(BossLabel(item.from) or "?"))
        row.source.from, row.source.itemID = item.from, item[1]
    end)

    function panel:SetShown(shown)
        frame:SetShown(shown)
        filter:SetShown(shown)
        classFilter:SetShown(shown)
    end
    function panel:IsShown() return frame:IsShown() end
    panel.empty = empty

    function panel:Refresh()
        local d = self.dungeon
        local boss = d and self.index and ns.BossesOf(d)[self.index]
        local items = boss and boss.loot or ns.DungeonLoot(d)
        items = FilterLoot(items, self.filter, self.class)
        items = ProfessionFilter(items, (boss and boss.kind == "recipes") or (not boss and self.filter == "recipes"))
        if not (boss and boss.kind == "recipes") then items = ns.SortLootByRarity(items)
        else items = ns.SortRecipesUniqueFirst(items) end
        classFilter:Update()
        allArea:SetShown(boss == nil)
        bossArea:SetShown(boss ~= nil)
        if boss then bossLoot:SetItems(items) else allLoot:SetItems(items) end
        empty:SetShown(#items == 0)
        empty:SetText((self.filter == "all" and not self.class and not self.profession) and (self.emptyText or L.NO_BOSSES) or L.LOOT_NONE)
        self.items = items
    end

    function panel:SetDungeon(d, index)
        if d ~= self.dungeon then self.profession = nil end
        self.dungeon, self.index = d, index
        self:Refresh()
    end

    return panel
end

-- ------------------------------------------
-- Modelo (pestana lateral)
-- ------------------------------------------
-- El modelo 3D del jefe en grande sobre el fondo de la mazmorra, con su nombre
-- abajo (la vista de modelo del Diario). Se gira arrastrando; rueda y + / -
-- acercan. Sin modelo (bichos normales, cofres), su icono.
function ns.CreateModelPanel(page)
    local panel = { dungeon = nil, index = nil }
    local frame = CreateFrame("Frame", nil, page)
    frame:SetAllPoints()
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", -8, 8)
    bg:SetPoint("BOTTOMRIGHT", 8, -6)
    local model = CreateFrame("PlayerModel", nil, frame)
    model:SetPoint("TOPLEFT", 0, -4)
    model:SetPoint("BOTTOMRIGHT", 0, 36)
    -- Cuerpo entero: la camara automatica encuadra muy cerca; se aleja cuando
    -- el modelo ha cargado
    model:SetScript("OnModelLoaded", function(self)
        self:SetPortraitZoom(0)
        self:SetCamDistanceScale(self.distance or MODEL_DISTANCE)
    end)
    local function Zoom(delta)
        model.distance = math.max(0.5, math.min(4, (model.distance or MODEL_DISTANCE) - delta * 0.2))
        model:SetCamDistanceScale(model.distance)
    end
    model:EnableMouseWheel(true)
    model:SetScript("OnMouseWheel", function(_, delta) Zoom(delta) end)
    for i, step in ipairs({ 1, -1 }) do
        local b = CreateFrame("Button", nil, frame)
        b:SetSize(22, 22)
        b:SetPoint("TOPRIGHT", -6 - (2 - i) * 24, -6)
        b:SetFrameLevel(model:GetFrameLevel() + 2)
        local name = step > 0 and "Plus" or "Minus"
        b:SetNormalTexture("Interface\\Buttons\\UI-" .. name .. "Button-Up")
        b:SetPushedTexture("Interface\\Buttons\\UI-" .. name .. "Button-Down")
        b:SetHighlightTexture("Interface\\Buttons\\UI-PlusButton-Hilight", "ADD")
        b:SetScript("OnClick", function() Zoom(step) end)
    end
    model:EnableMouse(true)
    model:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
    model:SetScript("OnMouseUp", function(self) self.dragX = nil end)
    model:SetScript("OnUpdate", function(self)
        if not self.dragX then return end
        local x = GetCursorPosition()
        self.facing = (self.facing or 0) + (x - self.dragX) / 80
        self.dragX = x
        self:SetFacing(self.facing)
    end)
    -- Ver al jefe en el mapa de la mazmorra (si tiene chincheta)
    local onMap = CreateFrame("Button", nil, frame)
    onMap:SetSize(30, 30)
    onMap:SetPoint("TOPLEFT", 6, -6)
    onMap:SetFrameLevel(model:GetFrameLevel() + 2)
    local mapIcon = onMap:CreateTexture(nil, "ARTWORK")
    mapIcon:SetAllPoints()
    mapIcon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
    mapIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    onMap:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    onMap:SetScript("OnClick", function() ns.ShowDungeonMap(panel.dungeon, panel.index) end)
    ns.AddTooltip(onMap, L.VIEW_ON_MAP)
    local icon = frame:CreateTexture(nil, "ARTWORK")
    icon:SetSize(72, 72)
    icon:SetPoint("CENTER", 0, 20)
    local shadow = frame:CreateTexture(nil, "OVERLAY")
    shadow:SetPoint("BOTTOMLEFT", -8, -6)
    shadow:SetPoint("BOTTOMRIGHT", 8, -6)
    shadow:SetHeight(76)
    ns.SetEJTexture(shadow, "BossNameShadow")
    local title = frame:CreateFontString(nil, "OVERLAY", "QuestTitleFontBlackShadow")
    ns.SetTitleFont(title, 22)
    title:SetTextColor(1, 0.82, 0)
    title:SetPoint("BOTTOM", 0, 26) -- separado del borde de abajo
    title:SetPoint("LEFT", 8, 0)
    title:SetPoint("RIGHT", -8, 0)
    panel.title = title

    function panel:SetShown(shown)
        frame:SetShown(shown)
        if not shown then model.boss = nil end -- al volver, el modelo otra vez desde cero
    end

    function panel:SetDungeon(d, index)
        self.dungeon, self.index = d, index
        local boss = d and index and ns.Bosses[d.key][index]
        ns.SetDungeonArt(bg, d, "bg")
        if not boss then
            model:Hide(); icon:Hide(); onMap:Hide()
            title:SetText("")
            return
        end
        model:SetShown(boss.display ~= nil)
        icon:SetShown(boss.display == nil)
        -- Solo al cambiar de jefe: cada refresco (datos de objetos, misiones)
        -- reiniciaba el modelo y su animacion en bucle
        if boss.display and model.boss ~= boss then
            model.boss = boss
            model:ClearModel()
            model:SetDisplayInfo(boss.display)
            model:SetPortraitZoom(0)
            model.distance = MODEL_DISTANCE
            model:SetCamDistanceScale(MODEL_DISTANCE)
            model.facing = 0.35
            model:SetFacing(model.facing)
        elseif not boss.display then
            model.boss = nil
            ns.SetBossPortrait(icon, boss)
        end
        onMap:SetShown(ns.BossFloor(d, index) ~= nil)
        title:SetText(ns.BossName(boss, d))
    end

    return panel
end
