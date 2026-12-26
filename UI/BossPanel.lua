local _, ns = ...
local L = ns.L
-- Jefe que hay que invocar (una llama) u opcional: lo mismo en el libro, las bandas, el plano
-- (UI/DungeonMap.lua) y la ventana de la partida (UI/RunTracker.lua)
local FLAME = "Interface\\Icons\\Spell_Fire_Fire"
function ns.BossKindTag(boss)
    return boss.summon and L.BOSS_SUMMONED or boss.optional and L.BOSS_OPTIONAL or nil
end
-- Llama redonda: quien la crea la coloca y la ensena con boss.summon
function ns.CreateSummonFlame(parent, size)
    local flame = parent:CreateTexture(nil, "OVERLAY", nil, 2)
    flame:SetSize(size, size)
    flame:SetTexture(FLAME)
    flame:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    flame:Hide()
    return flame
end
-- Lineas del tooltip: que es y como se invoca
function ns.AddBossKind(tooltip, boss)
    if boss.summon then
        tooltip:AddLine(L.RUN_SUMMONED, 1, 0.55, 0.2, true)
        local how = L[boss.summon.text]
        if how then tooltip:AddLine(how, 1, 1, 1, true) end
    elseif boss.optional then
        tooltip:AddLine(L.RUN_OPTIONAL, 0.7, 0.7, 0.7, true)
    end
end
local ICON = {
    trash = "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01",
    object = "Interface\\Icons\\INV_Box_01",
    recipes = "Interface\\Icons\\INV_Scroll_05",
    unknown = "Interface\\Icons\\INV_Misc_QuestionMark",
}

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

-- Probabilidad (%) de un objeto en el botin de un jefe, si se conoce
function ns.LootChance(boss, itemID)
    for _, it in ipairs(boss and boss.loot or {}) do
        if it[1] == itemID then return it[2] end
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

-- ------------------------------------------
-- El modelo 3D de un jefe o de una criatura: arrastrar gira, la rueda acerca
-- ------------------------------------------
-- Bandas y colección, con la escena (encuadra entero cualquier tamaño); mazmorras, con el visor de siempre. Se carga
-- solo al cambiar de criatura (cada refresco reiniciaba su animación) o al volver a la vista (oculto, el juego lo suelta).
function ns.CreateBossModel(parent)
    local m = CreateFrame("Frame", nil, parent)
    m:EnableMouse(true)
    m:EnableMouseWheel(true)
    m.icon = m:CreateTexture(nil, "ARTWORK")
    m.icon:SetSize(64, 64)
    m.icon:SetPoint("CENTER")
    local views, view = {}, nil
    local function View(scene)
        local key = scene and "scene" or "player"
        if views[key] == nil then
            local ok, v = pcall(scene and ns.CreateSceneModel or ns.CreatePlayerModel, m)
            views[key] = ok and v or false
            if ok then v:SetAllPoints() end
        end
        return views[key] or scene and View(false) or nil
    end
    function m:Set(d, boss)
        local display = boss and boss.display
        self:SetShown(boss ~= nil)
        if boss == nil or (display and display == self.display) then return end
        self.display = display
        if view then view:Hide() end
        view = display and View(d.minLevel == nil) or nil
        self.icon:SetShown(view == nil)
        if not view then return ns.SetBossPortrait(self.icon, boss) end
        view:Show()
        view:Load(display, boss.modelZoom, boss.modelShift)
    end
    m:SetScript("OnHide", function(self) self.display, self.dragX = nil, nil end)
    m:SetScript("OnMouseWheel", function(_, delta) if view then view:Zoom(delta) end end)
    function m:padTurn(dx) if view then view:Rotate(dx) end end -- con mando (UI/GamepadNav.lua)
    m:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
    m:SetScript("OnMouseUp", function(self) self.dragX = nil end)
    m:SetScript("OnUpdate", function(self)
        if not view then return end
        view:Tick()
        if not self.dragX then return end
        local x = GetCursorPosition()
        view:Rotate((x - self.dragX) / 80)
        self.dragX = x
    end)
    return m
end
