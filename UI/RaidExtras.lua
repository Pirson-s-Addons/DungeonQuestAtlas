local _, ns = ...
local L = ns.L
local unpack = unpack or table.unpack

-- ==========================================
-- BANDAS: TIER 1, LEGENDARIOS Y JEFES TRAS LA PUERTA
-- ==========================================
-- Tres cosas de las bandas de Forever que no son una banda:
--   - Conjuntos de Tier 1 (ns.RaidTier, Data/TierSets.lua): una fila por conjunto (clase y rol) con
--     sus seis piezas y, debajo de cada una, la ficha corrupta que la da y quien la suelta.
--   - Objetos legendarios (ns.Legendaries, Data/Raids.lua): el objeto, para quien es y lo que se
--     sabe de como conseguirlo (las pistas abren la banda, el jefe o la zona).
--   - Jefes tras la puerta (raid.gate, Barrow Deeps): pestana lateral con los pasos para abrirla,
--     la reputacion que pide y tus fragmentos.
-- Las dos primeras forman el apartado "Equipo de banda" (ns.CreateRaidGearSection), la segunda
-- seccion del grupo Bandas: se elige arriba, junto al buscador, como Reputaciones y JcJ.
-- Tambien: el modo aventura en las bandas (ns.OnRaidEncounter) y las lineas del tooltip de las
-- piezas, las fichas y la estatuilla de buho (ns.RaidItemLines, UI/ItemSource.lua).

local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local CLASS_ICONS = "Interface\\GLUES\\CHARACTERCREATE\\UI-CharacterCreate-Classes"
local CHECK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local LOCK = "Interface\\PetBattles\\PetBattle-LockIcon"
local GOLD = { 1, 0.82, 0 }
local LEGEND = { 1, 0.5, 0 } -- calidad legendaria
local ROLE_ATLAS = { TANK = "roleicon-tiny-tank", HEALER = "roleicon-tiny-healer", MELEE = "roleicon-tiny-dps", CASTER = "roleicon-tiny-dps" }
local WATCHERS = 2819

local function ClassName(c) return (LOCALIZED_CLASS_NAMES_MALE or {})[c] or c end
local function ClassHex(c)
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c]
    return color and color.colorStr and ("|c" .. color.colorStr) or "|cffffffff"
end
local function ItemIcon(id)
    local get = C_Item and C_Item.GetItemIconByID
    return get and get(id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end
local function ItemName(id)
    local get = C_Item and C_Item.GetItemNameByID
    local name = get and get(id)
    return type(name) == "string" and name ~= "" and name or ("#" .. id)
end
local function RaidByKey(key)
    for _, r in ipairs(ns.Raids or {}) do if r.key == key then return r end end
end
local function BossIndex(raid, name)
    for i, b in ipairs(raid and raid.bosses or {}) do if b.name == name then return i end end
end
local function Owned(id) return ns.HasTierPiece and ns.HasTierPiece(id) or false end

-- Nombre de una faccion: el del juego o, si aun no la conoce, el ingles de Data/Reputations.lua
function ns.FactionName(id)
    local data = C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(id)
    if data and data.name and data.name ~= "" then return data.name end
    for _, f in ipairs(ns.Reputations or {}) do if f.id == id then return f.name end end
    return "?"
end

-- Reputacion con una faccion: nivel (1-8), valor dentro del nivel y su tope
local function Standing(id)
    local data = C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(id)
    if not data then return 0, 0, 1 end
    local low, high = data.currentReactionThreshold or 0, data.nextReactionThreshold or 1
    return data.reaction or 0, (data.currentStanding or 0) - low, math.max(1, high - low)
end
local function StandingLabel(n) return _G["FACTION_STANDING_LABEL" .. n] or tostring(n) end

-- La puerta esta abierta: reputacion suficiente (no se puede saber si ya tienes el broche)
function ns.GateOpen(raid)
    local gate = raid and raid.gate
    return gate == nil or Standing(gate.faction) >= gate.standing
end

-- ------------------------------------------
-- Tooltips de objetos (UI/ItemSource.lua)
-- ------------------------------------------

local function SourceOf(id)
    return ns.ItemSourceLine and ns.ItemSourceLine(id)
end

-- Objetos de banda que se mejoran con una mision (la guja de Sonya, FDJ 3.0.13): itemID -> questID
ns.RaidUpgradeQuests = { [269027] = 97273 }

-- Ficha de Tier 1 u objeto que se mejora, con mision conocida: la funcion que abre su hoja (clic en el botin), o nil
function ns.OpenTokenQuest(itemID)
    local quest = ns.RaidTierQuest(itemID) or ns.RaidUpgradeQuests[itemID]
    return quest and function() ns.ShowQuest(quest) end or nil
end

-- { { texto, r, g, b }, ... } que se anaden al tooltip de cualquier objeto
function ns.RaidItemLines(id)
    local lines = {}
    local token = ns.RaidTierToken and ns.RaidTierToken(id)
    if token then
        lines[#lines + 1] = { L.RAIDTIER_TOKEN:format(ItemName(token)), 0.4, 0.8, 1 }
        local from = SourceOf(token)
        lines[#lines + 1] = from and { from, 1, 1, 1 } or { L.RAIDTIER_TOKEN_UNSEEN, 0.6, 0.6, 0.6 }
    end
    local classes = ns.RaidTierTokenClasses and ns.RaidTierTokenClasses(id)
    if classes then
        local names = {}
        for i, c in ipairs(classes) do names[i] = ClassHex(c) .. ClassName(c) .. "|r" end
        lines[#lines + 1] = { L.RAIDTIER_TOKEN_FOR:format(table.concat(names, ", ")), 0.4, 0.8, 1 }
        local quest = ns.RaidTierQuest(id)
        if quest then lines[#lines + 1] = { L.RAIDTIER_QUEST:format(ns.QuestTitle(quest)), 1, 0.82, 0 } end
    end
    local upgrade = ns.RaidUpgradeQuests[id]
    if upgrade then lines[#lines + 1] = { L.RAID_UPGRADE_QUEST:format(ns.QuestTitle(upgrade)), 1, 0.82, 0 } end
    for _, raid in ipairs(ns.Raids or {}) do
        local gate = raid.gate
        if gate and id == gate.statuette then
            lines[#lines + 1] = { L.OWL_REP_ONCE:format(ns.FactionName(gate.faction)), 0.4, 0.8, 1 }
        end
    end
    return lines
end

-- ------------------------------------------
-- Modo aventura en las bandas (UI/JournalMode.lua)
-- ------------------------------------------
-- Core/BossKills.lua avisa con cada ENCOUNTER_END ganado: si es el jefe final de una banda
-- (por su nombre ingles o el del juego), la banda se desbloquea como una mazmorra.
local function Norm(s) return type(s) == "string" and s:lower() or "" end
function ns.OnRaidEncounter(name)
    name = Norm(name)
    if name == "" then return end
    for _, raid in ipairs(ns.Raids or {}) do
        local final = ns.FinalBoss(raid)
        if final and (Norm(final.name) == name or Norm(ns.BossName(final)) == name) then
            ns.OnBossKilled(raid, final)
        end
    end
end

-- ------------------------------------------
-- Totales de tu clase
-- ------------------------------------------

local function TierTotals()
    local have, total = 0, 0
    local mine = select(2, UnitClass("player"))
    for _, set in ipairs(ns.RaidTierSets(mine)) do
        for _, id in ipairs(set) do
            total = total + 1
            if Owned(id) then have = have + 1 end
        end
    end
    return have, total
end

-- ------------------------------------------
-- Vistas del apartado
-- ------------------------------------------

-- Cada vista ocupa el area de contenido del apartado (bajo su cabecera)
local function CreateShell(parent, title)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()
    page:Hide()
    page.title = title
    return page
end

-- Panel oscuro con filo dorado (filas de conjuntos, tarjeta del legendario)
local function Panel(frame, alpha)
    local bg = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    bg:SetAllPoints()
    bg:SetColorTexture(0.04, 0.03, 0.02, alpha or 0.62)
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" } }) do
        local edge = frame:CreateTexture(nil, "BORDER")
        edge:SetPoint(side[1])
        edge:SetPoint(side[2])
        edge:SetHeight(1)
        edge:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.28)
    end
    return bg
end

-- ------------------------------------------
-- Conjuntos de Tier 1
-- ------------------------------------------

local SIZE, GAP, ROW_H = 38, 10, 82
local PIECE_X = 268

local function PieceEnter(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.itemID) end -- las lineas de la ficha, de ns.RaidItemLines
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.RAIDTIER_CLICK, 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end
local function PieceClick(self)
    local link = select(2, ((C_Item and C_Item.GetItemInfo) or _G.GetItemInfo)(self.itemID))
    if IsModifiedClick() and link and HandleModifiedItemClick then return HandleModifiedItemClick(link) end
    if not ns.OpenItemSource(self.itemID) then ns.Print(L.RAIDTIER_TOKEN_UNSEEN) end
end

local function CreateTokenIcon(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(18, 18)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetMask(MASK)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetTexture(MASK)
    hl:SetVertexColor(1, 1, 1, 0.3)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.itemID) end
        if ns.RaidTierQuest(self.itemID) then GameTooltip:AddLine(L.RAIDTIER_QUEST_CLICK, 0.6, 0.6, 0.6, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:SetScript("OnClick", function(self)
        local open = ns.OpenTokenQuest(self.itemID)
        if open then return open() end
        if not ns.OpenItemSource(self.itemID) then ns.Print(L.RAIDTIER_TOKEN_UNSEEN) end
    end)
    return b
end

local function SetName(set)
    local get = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
    local setID = get and select(16, get(set[1]))
    local info = setID and C_Item and C_Item.GetItemSetInfo and C_Item.GetItemSetInfo(setID)
    return type(info) == "string" and info ~= "" and info or set.name
end

local function CreateTierPage(parent)
    local page = CreateShell(parent, L.RAIDTIER_TITLE)
    page.desc = L.RAIDTIER_DESC

    -- Barra de la vista: clase a la izquierda, lo tuyo a la derecha
    local label = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("TOPLEFT", 34, -14)
    label:SetText(CLASS or "Class")
    local dd = CreateFrame("DropdownButton", nil, page, "WowStyle1DropdownTemplate")
    dd:SetWidth(180)
    dd:SetPoint("LEFT", label, "RIGHT", 10, 0)
    if dd.SetupMenu then
        dd:SetupMenu(function(_, root)
            local function Get(v) return (ns.char.raidTierClass or "mine") == v end
            local function Set(v) ns.char.raidTierClass = v; page:Refresh() end
            root:CreateRadio(L.TIER_MY_CLASS, Get, Set, "mine")
            root:CreateRadio(L.LOOT_CLASS_ALL, Get, Set, "all")
            for _, c in ipairs(ns.LOOT_CLASSES) do root:CreateRadio(ClassHex(c) .. ClassName(c) .. "|r", Get, Set, c) end
        end)
    end
    page.total = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    page.total:SetPoint("TOPRIGHT", -44, -14)

    local area = CreateFrame("Frame", nil, page)
    area:SetPoint("TOP", 0, -44)
    area:SetPoint("BOTTOM", 0, 6)
    area:SetWidth(ns.GRID_WIDTH + 24)
    local list = ns.CreateScrollList(area, ROW_H + 8, function(row)
        local card = CreateFrame("Frame", nil, row)
        card:SetPoint("TOPLEFT", 0, 0)
        card:SetSize(ns.GRID_WIDTH, ROW_H)
        Panel(card)
        row.stripe = card:CreateTexture(nil, "BORDER", nil, 2) -- franja del color de la clase
        row.stripe:SetPoint("TOPLEFT")
        row.stripe:SetPoint("BOTTOMLEFT")
        row.stripe:SetWidth(3)
        row.classIcon = card:CreateTexture(nil, "ARTWORK")
        row.classIcon:SetSize(40, 40)
        row.classIcon:SetPoint("LEFT", 14, 0)
        row.classIcon:SetTexture(CLASS_ICONS)
        row.name = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        row.name:SetPoint("TOPLEFT", row.classIcon, "TOPRIGHT", 10, 2)
        row.name:SetPoint("RIGHT", card, "LEFT", PIECE_X - 12, 0)
        row.name:SetJustifyH("LEFT")
        row.name:SetWordWrap(false)
        row.class = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.class:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
        row.role = card:CreateTexture(nil, "OVERLAY")
        row.role:SetSize(16, 16)
        row.role:SetPoint("LEFT", row.class, "RIGHT", 6, 0)
        row.roleText = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.roleText:SetPoint("LEFT", row.role, "RIGHT", 3, 0)
        row.pieces, row.tokens = {}, {}
        for i = 1, 6 do
            local p = ns.CreateTierPiece(card)
            p:SetSize(SIZE, SIZE)
            p:ClearAllPoints()
            p:SetPoint("TOPLEFT", PIECE_X + (i - 1) * (SIZE + GAP), -12)
            p:SetScript("OnEnter", PieceEnter)
            p:SetScript("OnClick", PieceClick)
            row.pieces[i] = p
            local t = CreateTokenIcon(card)
            t:SetPoint("TOP", p, "BOTTOM", 0, -5)
            row.tokens[i] = t
        end
        row.try = ns.CreateTryOnButton(card)
        row.try:SetPoint("RIGHT", card, "RIGHT", -14, -12)
        row.count = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.count:SetPoint("BOTTOM", row.try, "TOP", 0, 6)
        row.bar = CreateFrame("StatusBar", nil, card)
        row.bar:SetSize(76, 4)
        row.bar:SetPoint("TOP", row.try, "BOTTOM", 0, -6)
        row.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        row.bar:SetMinMaxValues(0, 6)
        local barBg = row.bar:CreateTexture(nil, "BACKGROUND")
        barBg:SetAllPoints()
        barBg:SetColorTexture(0, 0, 0, 0.6)
    end, function(row, item)
        local set, class = item.set, item.class
        local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
        if coords then row.classIcon:SetTexCoord(unpack(coords)) end
        local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
        if color then row.stripe:SetColorTexture(color.r, color.g, color.b, 0.9) end
        row.name:SetText(SetName(set))
        row.class:SetText(ClassHex(class) .. ClassName(class) .. "|r")
        row.role:SetShown(set.role ~= nil)
        row.roleText:SetShown(set.role ~= nil)
        if set.role then
            row.role:SetAtlas(ROLE_ATLAS[set.role], false)
            row.roleText:SetText(L["RAIDTIER_ROLE_" .. set.role])
        end
        local owned = 0
        local group = ns.RaidTier.group[class]
        for i, p in ipairs(row.pieces) do
            if ns.SetTierPiece(p, set, i, set[i]) then owned = owned + 1 end
            local token = ns.RaidTier.tokens[i][group]
            row.tokens[i].itemID = token
            row.tokens[i].icon:SetTexture(ItemIcon(token))
            -- Ficha que nadie ha visto caer (guantes y piernas): apagada
            row.tokens[i].icon:SetDesaturated(ns.ItemSources(token) == nil)
            row.tokens[i]:SetAlpha(ns.ItemSources(token) and 1 or 0.55)
        end
        row.try.ids, row.try.title = { unpack(set) }, SetName(set)
        row.count:SetText((owned == 6 and "|cff40c040" or "|cffffd100") .. owned .. "/6|r")
        row.bar:SetValue(owned)
        if owned == 6 then row.bar:SetStatusBarColor(0.25, 0.75, 0.25) else row.bar:SetStatusBarColor(0.85, 0.65, 0.1) end
    end)

    function page:Refresh()
        local choice = ns.char.raidTierClass or "mine"
        local mine = select(2, UnitClass("player"))
        if dd.OverrideText then
            dd:OverrideText(choice == "mine" and L.TIER_MY_CLASS or choice == "all" and L.LOOT_CLASS_ALL
                or ClassName(choice))
        end
        local classes = { choice == "mine" and mine or choice }
        if choice == "all" then
            classes = { mine }
            for _, c in ipairs(ns.LOOT_CLASSES) do if c ~= mine then classes[#classes + 1] = c end end
        end
        local items = {}
        for _, c in ipairs(classes) do
            for _, set in ipairs(ns.RaidTierSets(c)) do items[#items + 1] = { set = set, class = c } end
        end
        list:SetItems(items)
        local have, total = TierTotals()
        page.total:SetText(L.RAIDTIER_YOURS:format(have, total))
    end
    local events = CreateFrame("Frame", nil, page)
    events:RegisterEvent("BAG_UPDATE_DELAYED")
    events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    events:SetScript("OnEvent", function() if page:IsVisible() then page:Refresh() end end)
    return page
end

-- ------------------------------------------
-- Objetos legendarios
-- ------------------------------------------

-- Pasos de ns.Legendaries: el texto lleva, en este orden, el objeto, el jefe o la banda, o la zona
local function StepText(step)
    local args = {}
    if step.item then args[#args + 1] = ItemName(step.item) end
    if step.boss then
        local raid = RaidByKey(step.raid)
        local i = BossIndex(raid, step.boss)
        args[#args + 1] = i and ns.BossName(raid.bosses[i]) or step.boss
    elseif step.raid then
        args[#args + 1] = ns.DungeonName(RaidByKey(step.raid))
    end
    if step.zoneName then args[#args + 1] = ns.ZoneName(step.zone) end
    return L[step[1]]:format(unpack(args))
end

local function StepAction(step)
    if step.raid then
        local raid = RaidByKey(step.raid)
        if raid then ns.OpenRaid(raid, step.boss and BossIndex(raid, step.boss), "overview") end
    elseif step.place then
        local mode, point = ns.MarkPlace(step.place, ItemName(step.item), nil, "item")
        if mode and point then ns.OpenMapAt(point.mapID) end
    elseif step.zone then
        ns.OpenMapAt(step.zone)
    end
end

local function CreateStepRow(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(34)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(26, 26)
    b.icon:SetPoint("LEFT", 6, 0)
    b.icon:SetMask(MASK)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 10, 0) -- el ancho lo pone page:Refresh
    b.text:SetJustifyH("LEFT")
    b.arrow = b:CreateTexture(nil, "OVERLAY")
    b.arrow:SetSize(14, 14)
    b.arrow:SetPoint("RIGHT", -8, 0)
    b.arrow:SetAtlas("common-icon-forwardarrow", false)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 0.82, 0, 0.08)
    b:SetScript("OnClick", function(self) if self.step then StepAction(self.step) end end)
    return b
end

local function CreateLegendaryPage(parent)
    local page = CreateShell(parent, L.LEGEND_TITLE)
    page.desc = L.LEGEND_DESC
    local scroll = ns.CreateScrollFrame(page)
    scroll:SetPoint("TOPLEFT", 40, -14)
    scroll:SetPoint("BOTTOMRIGHT", -44, 12)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    page.cards = {}

    local function CreateLegendCard()
        local card = CreateFrame("Frame", nil, content)
        Panel(card, 0.7)
        -- Resplandor naranja detras del icono, como el de los objetos legendarios
        card.glow = card:CreateTexture(nil, "BORDER")
        card.glow:SetSize(150, 150)
        card.glow:SetPoint("TOPLEFT", -22, 22)
        card.glow:SetTexture("Interface\\Cooldown\\star4")
        card.glow:SetVertexColor(LEGEND[1], LEGEND[2], LEGEND[3], 0.55)
        card.glow:SetBlendMode("ADD")
        card.item = CreateFrame("Button", nil, card)
        card.item:SetSize(68, 68)
        card.item:SetPoint("TOPLEFT", 18, -18)
        card.item.icon = card.item:CreateTexture(nil, "ARTWORK")
        card.item.icon:SetAllPoints()
        card.item.border = card.item:CreateTexture(nil, "OVERLAY")
        card.item.border:SetTexture("Interface\\Common\\WhiteIconFrame")
        card.item.border:SetAllPoints()
        card.item.border:SetVertexColor(unpack(LEGEND))
        card.item:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.itemID) end
            GameTooltip:Show()
        end)
        card.item:SetScript("OnLeave", GameTooltip_Hide)
        card.item:SetScript("OnClick", function(self)
            local link = select(2, ((C_Item and C_Item.GetItemInfo) or _G.GetItemInfo)(self.itemID))
            if link and HandleModifiedItemClick then HandleModifiedItemClick(link) end
        end)
        card.name = card:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        ns.SetTitleFont(card.name, 22)
        card.name:SetPoint("TOPLEFT", card.item, "TOPRIGHT", 16, -4)
        card.name:SetPoint("RIGHT", -110, 0)
        card.name:SetJustifyH("LEFT")
        card.name:SetTextColor(unpack(LEGEND))
        card.kind = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        card.kind:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -6)
        card.classes = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        card.classes:SetPoint("TOPLEFT", card.kind, "BOTTOMLEFT", 0, -4)
        card.try = ns.CreateTryOnButton(card)
        card.try:SetPoint("TOPRIGHT", -16, -20)
        card.text = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        card.text:SetPoint("TOPLEFT", card.item, "BOTTOMLEFT", 0, -16)
        card.text:SetPoint("RIGHT", -18, 0)
        card.text:SetJustifyH("LEFT")
        card.text:SetSpacing(3)
        card.howto = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        card.howto:SetPoint("TOPLEFT", card.text, "BOTTOMLEFT", 0, -16)
        card.howto:SetText(L.LEGEND_HOWTO)
        card.howLine = card:CreateTexture(nil, "ARTWORK")
        card.howLine:SetHeight(1)
        card.howLine:SetPoint("TOPLEFT", card.howto, "BOTTOMLEFT", 0, -4)
        card.howLine:SetPoint("RIGHT", -18, 0)
        card.howLine:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.35)
        card.status = card:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        card.status:SetPoint("TOPLEFT", card.howLine, "BOTTOMLEFT", 0, -8)
        card.status:SetPoint("RIGHT", -18, 0)
        card.status:SetJustifyH("LEFT")
        card.status:SetText("|cffb0b0b0" .. L.LEGEND_KNOWN .. "|r")
        card.more = card:CreateFontString(nil, "OVERLAY", "GameFontDisable")
        card.more:SetText(L.LEGEND_MORE)
        card.stepRows = {}
        return card
    end

    function page:Refresh()
        local n = #(ns.Legendaries or {})
        local width = math.max(300, scroll:GetWidth())
        content:SetWidth(width)
        local y = 0
        for i, leg in ipairs(ns.Legendaries or {}) do
            local card = page.cards[i] or CreateLegendCard()
            page.cards[i] = card
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT", 0, -y)
            card:SetWidth(width)
            card.item.itemID = leg.id
            card.item.icon:SetTexture(ItemIcon(leg.id))
            local name = ItemName(leg.id)
            card.name:SetText(name:sub(1, 1) == "#" and leg.name or name)
            local raid = RaidByKey(leg.raid)
            card.kind:SetText(L.LEGEND_KIND:format(raid and ns.DungeonName(raid) or "?"))
            local names = {}
            for j, c in ipairs(leg.classes or {}) do names[j] = ClassHex(c) .. ClassName(c) .. "|r" end
            card.classes:SetText(L.LEGEND_CLASSES:format(table.concat(names, ", ")))
            card.try.ids, card.try.title = { leg.id }, card.name:GetText()
            card.text:SetText(L[leg.text] or "")
            local inner = width - 36
            local top = 8 -- bajo card.status
            for j, step in ipairs(leg.steps or {}) do
                local row = card.stepRows[j] or CreateStepRow(card)
                card.stepRows[j] = row
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", card.status, "BOTTOMLEFT", 0, -top)
                row:SetWidth(inner)
                row.text:SetWidth(inner - 70) -- icono y flecha
                row.step = step
                row.text:SetText("|cffffd100" .. j .. ".|r " .. StepText(step))
                row.icon:SetTexture(step.item and ItemIcon(step.item) or step.icon)
                local clickable = step.raid ~= nil or step.zone ~= nil or step.place ~= nil
                row.arrow:SetShown(clickable)
                row:EnableMouse(clickable)
                local rowH = math.max(34, row.text:GetStringHeight() + 10)
                row:SetHeight(rowH)
                top = top + rowH + 2
                row:Show()
            end
            for j = #(leg.steps or {}) + 1, #card.stepRows do card.stepRows[j]:Hide() end
            card.more:ClearAllPoints()
            card.more:SetPoint("TOPLEFT", card.status, "BOTTOMLEFT", 0, -top - 6)
            -- Alto: lo que miden los textos (se mide tras ponerles ancho)
            local h = 18 + 68 + 16 + card.text:GetStringHeight() + 16 + 24 + 8 + card.status:GetStringHeight()
                + top + 6 + 16 + 20
            card:SetHeight(h)
            card:Show()
            y = y + h + 14
        end
        for i = n + 1, #page.cards do page.cards[i]:Hide() end
        content:SetHeight(math.max(1, y))
    end
    scroll:SetScript("OnSizeChanged", function() if page:IsShown() then page:Refresh() end end)
    -- El alto de un texto recien ajustado de ancho se lee bien un cuadro despues: se mide otra vez
    page:SetScript("OnShow", function()
        if C_Timer and C_Timer.After then C_Timer.After(0, function() if page:IsShown() then page:Refresh() end end) end
    end)
    return page
end

-- ------------------------------------------
-- Apartado "Equipo de banda" (segunda seccion del grupo Bandas, UI/MainFrame.lua)
-- ------------------------------------------
-- Cabecera como la de las portadas (franja oscura, titulo y lo que se ve) y, a la derecha,
-- dos pestanas grandes con su icono: Conjuntos de Tier 1 y Objetos legendarios (ns.char.raidGearView).

local VIEWS = { "tier", "legendary" }

local function CreateViewTab(parent, title, onClick)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetHeight(34)
    b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(22, 22)
    b.icon:SetPoint("LEFT", 9, 0)
    b.icon:SetMask(MASK)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 7, 0)
    b.text:SetText(title)
    b:SetWidth(b.text:GetStringWidth() + 52)
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    b:SetScript("OnClick", function()
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
        onClick()
    end)
    function b:Select(on, accent)
        self:SetBackdropColor(0, 0, 0, on and 0.8 or 0.45)
        local c = on and accent or { 0.45, 0.45, 0.45 }
        self:SetBackdropBorderColor(c[1], c[2], c[3])
        self.text:SetTextColor(on and accent[1] or 0.72, on and accent[2] or 0.72, on and accent[3] or 0.72)
        self.icon:SetDesaturated(not on)
    end
    return b
end

function ns.CreateRaidGearSection(parent)
    local section = {}
    section.frame = CreateFrame("Frame", nil, parent)
    section.frame:SetAllPoints()
    local frame = section.frame
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    ns.SetSkin(bg, "home")
    local band = frame:CreateTexture(nil, "BORDER")
    band:SetPoint("TOPLEFT")
    band:SetPoint("TOPRIGHT")
    band:SetHeight(58)
    band:SetColorTexture(0, 0, 0, 0.45)
    local line = frame:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", band, "BOTTOMLEFT")
    line:SetPoint("TOPRIGHT", band, "BOTTOMRIGHT")
    line:SetHeight(1)
    line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.35)
    local heading = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    ns.SetTitleFont(heading, 24)
    heading:SetPoint("TOPLEFT", 20, -10)
    heading:SetText(L.TAB_RAIDGEAR)
    local subtitle = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", heading, "BOTTOMLEFT", 1, -3)
    subtitle:SetJustifyH("LEFT")
    subtitle:SetWordWrap(false)

    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", 0, -59)
    content:SetPoint("BOTTOMRIGHT")
    local pages = { tier = CreateTierPage(content), legendary = CreateLegendaryPage(content) }
    section.pages = pages

    local accents = { tier = { 0.4, 0.75, 1 }, legendary = LEGEND }
    local tabs = {}
    for i = #VIEWS, 1, -1 do
        local key = VIEWS[i]
        local tab = CreateViewTab(frame, pages[key].title, function()
            ns.char.raidGearView = key
            ns.RefreshUI()
        end)
        if i == #VIEWS then tab:SetPoint("TOPRIGHT", -18, -12) else tab:SetPoint("RIGHT", tabs[VIEWS[i + 1]], "LEFT", -6, 0) end
        tabs[key] = tab
    end
    subtitle:SetPoint("RIGHT", tabs[VIEWS[1]], "LEFT", -16, 0)
    section.tabs = tabs

    function section:View()
        local v = ns.char.raidGearView
        return pages[v] and v or "tier"
    end

    function section:Refresh()
        local view = self:View()
        local mine = select(2, UnitClass("player"))
        local first = ns.RaidTierSets(mine)[1] or ns.RaidTier.WARRIOR[1]
        tabs.tier.icon:SetTexture(ItemIcon(first[3]))
        local leg = ns.Legendaries and ns.Legendaries[1]
        tabs.legendary.icon:SetTexture(leg and ItemIcon(leg.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
        for key, tab in pairs(tabs) do tab:Select(key == view, accents[key]) end
        subtitle:SetText(pages[view].desc or "")
        for key, page in pairs(pages) do
            page:SetShown(key == view)
            if key == view then page:Refresh() end
        end
    end

    -- Migas: la vista elegida
    function section:Crumbs()
        return { { name = pages[self:View()].title } }
    end

    -- Abre el apartado en una vista desde otro sitio
    function ns.ShowRaidGear(view)
        ns.char.raidGearView = view
        ns.ShowSection("raidgear")
    end
    return section
end

-- ------------------------------------------
-- Pestana lateral: los jefes tras la puerta (raid.gate)
-- ------------------------------------------
-- Sobre el papel: tinta oscura. La barra de reputacion va sobre fondo oscuro (su texto, claro).

local function StepBadge(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(24, 24)
    f.ring = f:CreateTexture(nil, "ARTWORK")
    f.ring:SetAllPoints()
    f.ring:SetTexture(MASK)
    f.num = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.num:SetPoint("CENTER", 0, 0)
    f.check = f:CreateTexture(nil, "OVERLAY")
    f.check:SetSize(20, 20)
    f.check:SetPoint("CENTER")
    f.check:SetTexture(CHECK)
    function f:Set(n, done)
        self.num:SetText(n)
        self.num:SetShown(not done)
        self.check:SetShown(done)
        if done then self.ring:SetVertexColor(0.1, 0.35, 0.1, 0.9) else self.ring:SetVertexColor(0.25, 0.16, 0.06, 0.9) end
        self.num:SetTextColor(1, 0.85, 0.4)
    end
    return f
end

local function SmallItem(parent, size, onClick)
    local b = ns.CreateTierPiece(parent)
    b:SetSize(size, size)
    b:ClearAllPoints()
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.itemID) end
        GameTooltip:Show()
    end)
    b:SetScript("OnClick", onClick or function(self)
        local link = select(2, ((C_Item and C_Item.GetItemInfo) or _G.GetItemInfo)(self.itemID))
        if IsModifiedClick() and link and HandleModifiedItemClick then return HandleModifiedItemClick(link) end
        ns.OpenItemSource(self.itemID)
    end)
    return b
end

function ns.CreateRaidGatePanel(parent)
    local panel = CreateFrame("Frame", nil, parent)
    panel:SetAllPoints()
    panel:Hide()
    local scroll = ns.CreateScrollFrame(panel)
    scroll:SetPoint("TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", -18, 0)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)

    local header = ns.CreatePaperHeader(content, L.GATE_TITLE)
    header:SetPoint("TOPLEFT")
    header:SetPoint("RIGHT", content, "RIGHT")
    local desc = ns.PaperText(content, "QuestFont")
    desc:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -8)
    desc:SetSpacing(2)

    -- Los jefes tras la puerta: sus caras (clic: su resumen)
    local faces = {}
    for i = 1, 4 do
        local b = CreateFrame("Button", nil, content)
        b:SetSize(40, 40)
        b.portrait = b:CreateTexture(nil, "ARTWORK")
        b.portrait:SetAllPoints()
        b.portrait:SetMask(MASK)
        b.lock = b:CreateTexture(nil, "OVERLAY")
        b.lock:SetSize(16, 16)
        b.lock:SetPoint("BOTTOMRIGHT", 2, -2)
        b.lock:SetTexture(LOCK)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.label or "", 1, 0.82, 0)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        b:SetScript("OnClick", function(self) ns.ShowRaid(panel.raid, self.index, "overview") end)
        faces[i] = b
    end

    -- Barra de reputacion (oscura, texto claro)
    local bar = CreateFrame("StatusBar", nil, content)
    bar:SetHeight(18)
    bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    local barBg = bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetPoint("TOPLEFT", -1, 1)
    barBg:SetPoint("BOTTOMRIGHT", 1, -1)
    barBg:SetColorTexture(0.08, 0.05, 0.02, 0.9)
    bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.text:SetPoint("CENTER")

    local steps = {}
    for i = 1, 6 do
        local s = { badge = StepBadge(content), text = ns.PaperText(content, "QuestFont") }
        s.text:SetPoint("TOPLEFT", s.badge, "TOPRIGHT", 8, -4)
        s.text:SetSpacing(1)
        steps[i] = s
    end
    local shardButtons = {}
    for i = 1, 5 do shardButtons[i] = SmallItem(content, 30) end
    local owl = SmallItem(content, 30, function() ns.ShowQuest(panel.raid.gate.quest) end)
    -- El Broche de los Guardianes: lo da su mision (gate.broochQuest)
    local brooch = SmallItem(content, 30, function() ns.ShowQuest(panel.raid.gate.broochQuest) end)
    local vendor = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    vendor:SetSize(110, 22)
    vendor:SetText(L.GATE_MARK_VENDOR)
    vendor:SetScript("OnClick", function()
        local f
        for _, r in ipairs(ns.Reputations or {}) do if r.id == panel.raid.gate.faction then f = r end end
        local v = f and f.vendor
        if v and ns.SetWaypoint(v, v.name, "vendor") then ns.OpenMapAt(v.mapID) end
    end)
    local note = ns.PaperText(content, "GameFontBlackSmall", ns.INK_LIGHT)

    local function Layout()
        local width = math.max(200, scroll:GetWidth() - 4)
        content:SetWidth(width)
        desc:SetWidth(width)
        local y = 24 + 8 + desc:GetStringHeight() + 10
        for i, b in ipairs(faces) do
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", (i - 1) * 50, -y)
        end
        y = y + 40 + 14
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", 1, -y)
        bar:SetWidth(width - 2)
        y = y + 18 + 14
        for i, s in ipairs(steps) do
            s.badge:ClearAllPoints()
            s.badge:SetPoint("TOPLEFT", 0, -y)
            s.text:SetWidth(width - 36)
            y = y + math.max(24, s.text:GetStringHeight() + 8)
            local extra
            if i == 2 then
                for j, b in ipairs(shardButtons) do
                    b:ClearAllPoints()
                    b:SetPoint("TOPLEFT", 32 + (j - 1) * 36, -y)
                end
                extra = 36
            elseif i == 3 then
                owl:ClearAllPoints()
                owl:SetPoint("TOPLEFT", 32, -y)
                extra = 36
            elseif i == 5 then
                vendor:ClearAllPoints()
                vendor:SetPoint("TOPLEFT", 32, -y + 4)
                brooch:ClearAllPoints()
                brooch:SetPoint("LEFT", vendor, "RIGHT", 10, 0)
                extra = 30
            end
            y = y + (extra or 0) + 6
        end
        note:ClearAllPoints()
        note:SetPoint("TOPLEFT", 0, -(y + 4))
        note:SetWidth(width)
        content:SetHeight(y + 10 + note:GetStringHeight())
    end
    scroll:SetScript("OnSizeChanged", Layout)

    function panel:Set(raid)
        self.raid = raid
        local gate = raid.gate
        if not gate then return end
        local faction = ns.FactionName(gate.faction)
        local names = {}
        for i, index in ipairs(gate.bosses) do
            local boss = raid.bosses[index]
            names[i] = ns.BossName(boss)
            local face = faces[i]
            if face then
                face.index, face.label = index, names[i]
                ns.SetBossPortrait(face.portrait, boss)
                face.lock:SetShown(not ns.GateOpen(raid))
                face.portrait:SetDesaturated(not ns.GateOpen(raid))
            end
        end
        desc:SetText(L.GATE_DESC:format(table.concat(names, ", "), StandingLabel(gate.standing), faction))
        local reaction, value, max = Standing(gate.faction)
        bar:SetMinMaxValues(0, max)
        bar:SetValue(value)
        if reaction >= gate.standing then bar:SetStatusBarColor(0.25, 0.7, 0.25) else bar:SetStatusBarColor(0.2, 0.45, 0.85) end
        bar.text:SetText(L.GATE_REP:format(faction, StandingLabel(math.max(1, reaction)), value, max))
        local shards = 0
        for j, id in ipairs(gate.shards) do
            ns.SetTierPiece(shardButtons[j], {}, j, id)
            if Owned(id) then shards = shards + 1 end
        end
        ns.SetTierPiece(owl, {}, 1, gate.statuette)
        brooch:SetShown(gate.brooch ~= nil)
        if gate.brooch then ns.SetTierPiece(brooch, {}, 1, gate.brooch) end
        local hasBrooch = gate.brooch and (Owned(gate.brooch) or (gate.broochQuest and ns.IsQuestDone(gate.broochQuest)))
        local open = reaction >= gate.standing
        local texts = {
            L.GATE_STEP1:format(StandingLabel(gate.friendly), faction),
            L.GATE_STEP2:format(shards, #gate.shards),
            L.GATE_STEP3,
            L.GATE_STEP4:format(StandingLabel(gate.standing), faction),
            L.GATE_STEP5,
            L.GATE_STEP6,
        }
        local done = { reaction >= gate.friendly, open or shards == #gate.shards, open, open, hasBrooch or false, false }
        for i, s in ipairs(steps) do
            s.badge:Set(i, done[i])
            s.text:SetText(texts[i])
            s.text:SetTextColor(unpack(done[i] and ns.INK_LIGHT or ns.INK))
        end
        note:SetText(L.GATE_NOTE)
        Layout()
        if C_Timer and C_Timer.After then C_Timer.After(0, Layout) end -- alturas de texto, un cuadro despues
    end
    return panel
end
