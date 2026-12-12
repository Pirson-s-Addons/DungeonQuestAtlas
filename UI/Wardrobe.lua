local _, ns = ...
local L = ns.L

-- ==========================================
-- SECCION: PROBADOR
-- ==========================================
-- Pestana de abajo de la ventana (contrato de seccion: SECTIONS en UI/MainFrame.lua).
-- Para planear el aspecto del personaje (la transfiguracion de Forever, "Apariencias").
-- Derecha, el catalogo, en tres vistas:
--   Conjuntos: los de mazmorras y bandas (Data/ItemSets.lua, con su Tier si lo es), Tier 0.5
--     (Data/TierSets.lua) y los Premier de JcJ (Data/PvP.lua). Clic en el conjunto: entero;
--     clic en una pieza: solo esa.
--   Por ranura: todo el equipo del atlas de esa ranura (y el de JcJ), por tipo de armadura y
--     clase; clic: a la ranura.
--   Te falta: las piezas del atuendo que no tienes, con de donde salen; clic: alli.
-- Izquierda, tu personaje con el atuendo (DressUpModel de UI/DressingRoom.lua) y sus ranuras
-- alrededor, como la ventana de personaje: clic, esa ranura en el catalogo; clic derecho,
-- vaciarla. Encima, los atuendos guardados (por personaje); debajo, Desvestir / Mi equipo /
-- Vaciar. Marca verde: la apariencia ya esta en tu coleccion (C_TransmogCollection).
-- Guardado: ns.char.wardrobe (el atuendo en curso) y ns.char.outfits (los guardados).

local unpack = unpack or table.unpack
local CHECK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:16:16|t"
local PIECE, PGAP, SET_ROW_H = 28, 3, 56
local SLOT_SIZE, SLOT_STEP = 34, 40

-- Ranuras: { clave, ranura de inventario, nombre global del juego, huecos INVTYPE que admite }
local SLOTS = {
    { "HEAD", 1, "HEADSLOT", { INVTYPE_HEAD = true } },
    { "SHOULDER", 3, "SHOULDERSLOT", { INVTYPE_SHOULDER = true } },
    { "BACK", 15, "BACKSLOT", { INVTYPE_CLOAK = true } },
    { "CHEST", 5, "CHESTSLOT", { INVTYPE_CHEST = true, INVTYPE_ROBE = true } },
    { "SHIRT", 4, "SHIRTSLOT", { INVTYPE_BODY = true } },
    { "TABARD", 19, "TABARDSLOT", { INVTYPE_TABARD = true } },
    { "WRIST", 9, "WRISTSLOT", { INVTYPE_WRIST = true } },
    { "HANDS", 10, "HANDSSLOT", { INVTYPE_HAND = true } },
    { "WAIST", 6, "WAISTSLOT", { INVTYPE_WAIST = true } },
    { "LEGS", 7, "LEGSSLOT", { INVTYPE_LEGS = true } },
    { "FEET", 8, "FEETSLOT", { INVTYPE_FEET = true } },
    { "MAINHAND", 16, "MAINHANDSLOT", { INVTYPE_WEAPON = true, INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true } },
    { "SECONDARYHAND", 17, "SECONDARYHANDSLOT", { INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true,
        INVTYPE_WEAPONOFFHAND = true, INVTYPE_WEAPON = true } },
    { "RANGED", 18, "RANGEDSLOT", { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true } },
}
-- Ranuras con tipo de armadura (tela, cuero, malla, placas): en las demas (espalda, camisa,
-- tabardo, armas, escudos...) el filtro de armadura no sirve, ni se ensena ni se aplica
local ARMOR_SLOTS = { HEAD = true, SHOULDER = true, CHEST = true, WRIST = true, HANDS = true, WAIST = true, LEGS = true, FEET = true }
local EMPTY_ICON = { BACK = "Chest", WRIST = "Wrists", MAINHAND = "MainHand", SECONDARYHAND = "SecondaryHand" }
local SLOT_BY_KEY = {}
for _, s in ipairs(SLOTS) do SLOT_BY_KEY[s[1]] = s end
local HAND = { MAINHAND = "MAINHANDSLOT", SECONDARYHAND = "SECONDARYHANDSLOT" }

local function Instant(id)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if f then return f(id) end
end

-- La ranura de un objeto (para los conjuntos): la primera que admite su hueco
local function SlotOf(id)
    local _, _, _, equipLoc = Instant(id)
    for _, s in ipairs(SLOTS) do if equipLoc and s[4][equipLoc] then return s[1] end end
end

local function SlotName(s) return _G[s[3]] or s[1] end
local function ClassName(c) return (LOCALIZED_CLASS_NAMES_MALE or {})[c] or c end

-- La apariencia ya esta en tu coleccion: esa pieza o, si no, otra que se ve igual
function ns.AppearanceCollected(id)
    local T = C_TransmogCollection
    if not T then return false end
    local ok, has = pcall(T.PlayerHasTransmog, id)
    if ok and has then return true end
    local okI, _, source = pcall(T.GetItemInfo, id)
    if okI and source and T.GetAppearanceInfoBySource then
        local okA, info = pcall(T.GetAppearanceInfoBySource, source)
        if okA and type(info) == "table" and info.appearanceIsCollected then return true end
    end
    return false
end

-- ------------------------------------------
-- Datos: atuendo en curso, guardados y catalogo
-- ------------------------------------------

local function Outfit()
    ns.char.wardrobe = ns.char.wardrobe or { items = {}, base = "mine" }
    return ns.char.wardrobe
end

local function Outfits()
    ns.char.outfits = ns.char.outfits or {}
    return ns.char.outfits
end

-- Objetos de JcJ y su pagina (para "Te falta" y la vista por ranura)
local pvpItems
local function PvPItems()
    if pvpItems then return pvpItems end
    pvpItems = {}
    for _, bg in ipairs(ns.PvP.battlegrounds) do
        for _, side in ipairs({ "Alliance", "Horde" }) do
            for n = 5, 8 do
                for _, row in ipairs(bg[side][n] or {}) do
                    for i = 1, #row, 2 do pvpItems[row[i]] = bg.key end
                end
            end
        end
    end
    local H = ns.PvP.honor
    for _, side in ipairs({ "Alliance", "Horde" }) do
        for _, sets in pairs(H.sets[side]) do
            for _, set in ipairs(sets) do
                for i = 2, #set do pvpItems[set[i][2]], pvpItems[set[i][3]] = "HONOR", "HONOR" end
            end
        end
        for _, e in ipairs(H.weapons[side]) do pvpItems[e[1]] = "HONOR" end
    end
    return pvpItems
end

-- Conjuntos del catalogo: { name = fn, label, ids, class, faction }
local catalogSets
local function Catalog()
    if catalogSets then return catalogSets end
    catalogSets = {}
    for _, s in ipairs(ns.ItemSets) do
        local ids = ns.ItemSetPieces(s)
        if #ids > 0 then
            local tier, _, class = ns.ItemTier(ids[1])
            local src = (ns.ItemSources(ids[1]) or {})[1]
            catalogSets[#catalogSets + 1] = { name = function() return ns.ItemSetName(s) end, ids = ids, class = class,
                label = tier or (src and ns.DungeonName(src.d)) or "" }
        end
    end
    local t05 = ns.TierSets[2]
    for _, c in ipairs(ns.LOOT_CLASSES) do
        local ids = t05[c]
        catalogSets[#catalogSets + 1] = { name = function() return select(2, ns.ItemTier(ids[1])) or ids.name end,
            ids = ids, class = c, label = L.TIER_N:format(t05.tier) }
    end
    -- Tier 1 de las bandas: un conjunto por rol (Data/TierSets.lua)
    for _, c in ipairs(ns.LOOT_CLASSES) do
        for _, set in ipairs(ns.RaidTierSets(c)) do
            local ids = { unpack(set) }
            catalogSets[#catalogSets + 1] = { name = function() return select(2, ns.ItemTier(ids[1])) or set.name end,
                ids = ids, class = c, label = L.TIER_N:format(ns.RaidTier.tier) }
        end
    end
    for _, side in ipairs({ "Alliance", "Horde" }) do
        for _, c in ipairs(ns.LOOT_CLASSES) do
            for _, set in ipairs(ns.PvP.honor.sets[side][c] or {}) do
                for v = 2, 3 do
                    local ids = {}
                    for i = 2, #set do ids[#ids + 1] = set[i][v] end
                    local level = v == 2 and 55 or 60
                    catalogSets[#catalogSets + 1] = { name = function() return ClassName(c) .. " - " .. set[1] end, ids = ids,
                        class = c, faction = side, label = L.TAB_PVP .. " · " .. (LEVEL or "Level") .. " " .. level }
                end
            end
        end
    end
    return catalogSets
end

-- Un conjunto vale para la clase: el suyo si es de clase; si no, si puede llevar su primera pieza
local function SetForClass(e, class)
    if e.class then return e.class == class end
    return ns.ClassCanUse(e.ids[1], class)
end

-- ------------------------------------------
-- API (tambien para los tests)
-- ------------------------------------------

local section -- la seccion (para refrescar y vestir el modelo)

local function Click()
    if PlaySound and SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
        pcall(PlaySound, SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end
end

function ns.WardrobeSetItem(slotKey, id)
    local o = Outfit()
    o.items[slotKey], o.dirty = id, true
    Click()
    if section then section:Dress() end
end

-- Un conjunto entero: cada pieza a su ranura
function ns.WardrobeApplySet(ids)
    local o = Outfit()
    for _, id in ipairs(ids) do
        local key = SlotOf(id)
        if key then o.items[key] = id end
    end
    o.dirty = true
    Click()
    if section then section:Dress() end
end

-- Piezas del atuendo que no tienes (ni la pieza ni su apariencia), en el orden de las ranuras
function ns.WardrobeMissing()
    local list, items = {}, Outfit().items
    for _, s in ipairs(SLOTS) do
        local id = items[s[1]]
        if id and not ns.HasTierPiece(id) and not ns.AppearanceCollected(id) then list[#list + 1] = id end
    end
    return list
end

function ns.WardrobeSaveOutfit(name)
    local o = Outfit()
    local copy = {}
    for k, v in pairs(o.items) do copy[k] = v end
    local list = Outfits()
    for i, saved in ipairs(list) do
        if saved.name == name then
            saved.items, saved.base, o.dirty = copy, o.base, false
            ns.char.outfitSel = i
            return saved
        end
    end
    list[#list + 1] = { name = name, items = copy, base = o.base }
    ns.char.outfitSel, o.dirty = #list, false
    return list[#list]
end

function ns.WardrobeLoadOutfit(index)
    local saved = Outfits()[index]
    if not saved then return end
    local items = {}
    for k, v in pairs(saved.items) do items[k] = v end
    ns.char.wardrobe = { items = items, base = saved.base or "mine" }
    ns.char.outfitSel = index
    if section then section:Dress() end
end

function ns.WardrobeDeleteOutfit(index)
    table.remove(Outfits(), index)
    ns.char.outfitSel = nil
end

-- De donde sale un objeto: la linea del atlas o, si es de JcJ, su pagina
local function SourceText(id)
    local line = ns.ItemSourceLine(id)
    if line then return line end
    local key = PvPItems()[id]
    if key == "HONOR" then return L.TAB_PVP .. ": " .. L.PVP_HONOR end
    for _, bg in ipairs(ns.PvP.battlegrounds) do
        if bg.key == key then return L.TAB_PVP .. ": " .. ns.PvPName(bg) end
    end
    return ""
end

local function OpenSource(id)
    if ns.OpenItemSource(id) then return end
    local key = PvPItems()[id]
    if key and ns.ShowPvP then ns.ShowPvP(key) end
end

-- ------------------------------------------
-- Seccion
-- ------------------------------------------

-- El nombre del atuendo se escribe en una caja propia, no en un StaticPopup del juego: esos
-- dialogos son compartidos y, abiertos (o su tabla StaticPopupDialogs escrita) desde un addon,
-- quedan contaminados; con Esc el juego acababa culpando a DQA de SpellStopCasting.

function ns.CreateWardrobeSection(parent)
    section = { search = true }
    -- Vista, ranura, armadura y Mi clase: como los dejo el jugador (ns.char.wardrobeView, la misma tabla)
    ns.char.wardrobeView = ns.char.wardrobeView or { mode = "sets", slot = "HEAD", armor = 0, mine = true }
    local state = ns.char.wardrobeView
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    section.frame = frame
    local spine = ns.BOOK and ns.BOOK.spine or 392
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    ns.SetSkin(bg, "book")

    -- Derecha: el catalogo (sus tooltips salen hacia fuera y no tapan al personaje) -----
    local catalog = CreateFrame("Frame", nil, frame)
    catalog:SetPoint("TOPLEFT", spine + 20, -24)
    catalog:SetPoint("BOTTOMRIGHT", -26, 16)

    local function Dropdown(parentFrame, width, build)
        local dd = CreateFrame("DropdownButton", nil, parentFrame, "WowStyle1DropdownTemplate")
        dd:SetWidth(width)
        if dd.SetupMenu then dd:SetupMenu(build) end
        return dd
    end
    local MODES = { { "sets", L.LOOT_SETS }, { "slot", L.WR_MODE_SLOT }, { "missing", L.WR_MODE_MISSING } }
    local modeMenu = Dropdown(catalog, 150, function(_, root)
        for _, m in ipairs(MODES) do
            root:CreateRadio(m[2], function() return state.mode == m[1] end, function() state.mode = m[1]; ns.RefreshUI() end)
        end
    end)
    modeMenu:SetPoint("TOPLEFT", 0, 0)
    local slotMenu = Dropdown(catalog, 150, function(_, root)
        for _, s in ipairs(SLOTS) do
            root:CreateRadio(SlotName(s), function() return state.slot == s[1] end, function() state.slot = s[1]; ns.RefreshUI() end)
        end
    end)
    slotMenu:SetPoint("LEFT", modeMenu, "RIGHT", 8, 0)
    local function ArmorName(sub)
        if sub == 0 then return L.WR_ALL_TYPES end
        return (C_Item and C_Item.GetItemSubClassInfo and C_Item.GetItemSubClassInfo(4, sub))
            or (GetItemSubClassInfo and GetItemSubClassInfo(4, sub)) or tostring(sub)
    end
    local armorMenu = Dropdown(catalog, 150, function(_, root)
        for _, sub in ipairs({ 0, 1, 2, 3, 4 }) do
            root:CreateRadio(ArmorName(sub), function() return state.armor == sub end, function() state.armor = sub; ns.RefreshUI() end)
        end
    end)
    armorMenu:SetPoint("TOPLEFT", modeMenu, "BOTTOMLEFT", 0, -6)
    local mine = CreateFrame("CheckButton", nil, catalog, "UICheckButtonTemplate")
    mine:SetSize(24, 24)
    mine:SetPoint("LEFT", armorMenu, "RIGHT", 8, 0)
    local mineText = ns.PaperText(catalog, "GameFontNormal", ns.INK)
    mineText:SetPoint("LEFT", mine, "RIGHT", 2, 0)
    mineText:SetText(L.TIER_MY_CLASS)
    mine:SetScript("OnClick", function(self) state.mine = self:GetChecked() and true or false; ns.RefreshUI() end)
    ns.AddTooltip(mine, L.WR_MY_CLASS_TIP)

    local listArea = CreateFrame("Frame", nil, catalog)
    listArea:SetPoint("TOPLEFT", 0, -62)
    listArea:SetPoint("BOTTOMRIGHT")
    local empty = ns.PaperText(catalog, "QuestFont")
    empty:SetPoint("TOP", listArea, "TOP", 0, -30)
    empty:SetWidth(320)
    empty:SetJustifyH("CENTER")

    -- Cada lista en su marco, para ensenar una u otra
    local setArea = CreateFrame("Frame", nil, listArea)
    setArea:SetAllPoints()
    local itemArea = CreateFrame("Frame", nil, listArea)
    itemArea:SetAllPoints()

    -- Lista de conjuntos: el nombre y su origen; debajo, las piezas
    local setList = ns.CreateScrollList(setArea, SET_ROW_H, function(row)
        row.name = ns.PaperText(row, "GameFontNormal", ns.INK)
        row.name:SetPoint("TOPLEFT", 2, -3)
        row.name:SetWordWrap(false)
        row.label = ns.PaperText(row, "GameFontNormalSmall", ns.INK) -- tinta oscura: la clara no se leia
        row.label:SetPoint("TOPRIGHT", -2, -5)
        row.name:SetPoint("RIGHT", row.label, "LEFT", -6, 0)
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(0.4, 0.25, 0.05, 0.12)
        -- Conjunto entero puesto: banda dorada suave
        row.worn = row:CreateTexture(nil, "BACKGROUND")
        row.worn:SetAllPoints()
        row.worn:SetColorTexture(1, 0.8, 0.2, 0.18)
        row.pieces = {}
        for i = 1, 8 do
            local p = ns.CreateTierPiece(row)
            p:SetSize(PIECE, PIECE)
            p:SetPoint("TOPLEFT", 2 + (i - 1) * (PIECE + PGAP), -22)
            p:SetScript("OnClick", function(self)
                if IsModifiedClick() then
                    local link = select(2, GetItemInfo(self.itemID))
                    if link and HandleModifiedItemClick then HandleModifiedItemClick(link) end
                    return
                end
                local key = SlotOf(self.itemID)
                if key then ns.WardrobeSetItem(key, self.itemID) end
            end)
            row.pieces[i] = p
        end
        row:SetScript("OnClick", function(self) if self.entry then ns.WardrobeApplySet(self.entry.ids) end end)
        ns.AddTooltip(row, L.WR_SET_TIP)
    end, function(row, e)
        row.entry = e
        local items, all = Outfit().items, true
        for _, id in ipairs(e.ids) do if items[SlotOf(id) or ""] ~= id then all = false break end end
        row.worn:SetShown(all)
        row.name:SetText(e.name())
        row.label:SetText((e.faction and (ns.FactionMarkup(e.faction, 14) .. " ") or "") .. e.label)
        for i, p in ipairs(row.pieces) do
            local id = e.ids[i]
            p:SetShown(id ~= nil)
            if id then
                ns.SetTierPiece(p, {}, i, id, {})
                p.check:SetShown(ns.AppearanceCollected(id))
            end
        end
    end)

    -- Lista de objetos (por ranura y "Te falta"): la fila de botin de siempre
    local itemList = ns.CreateScrollList(itemArea, ns.ITEM_ROW_HEIGHT + 4, function(row)
        ns.SetupItemButton(row)
        row:SetHeight(ns.ITEM_ROW_HEIGHT)
    end, function(row, item)
        ns.SetItemButton(row, item.id, nil, ns.AppearanceCollected(item.id) and CHECK or nil)
        if item.missing then row.info:SetText(SourceText(item.id)) end
        row.glow:SetShown(not item.missing and Outfit().items[item.slot] == item.id) -- la que llevas en esa ranura
        row.onPlainClick = item.missing and function() OpenSource(item.id) end
            or function() ns.WardrobeSetItem(item.slot, item.id) end
    end)

    -- Izquierda: tu personaje y sus ranuras ------------------------------------
    local dresser = CreateFrame("Frame", nil, frame)
    dresser:SetPoint("TOPLEFT", 22, -24)
    dresser:SetPoint("BOTTOMRIGHT", frame, "BOTTOMLEFT", 382, 16)

    local outfitMenu = Dropdown(dresser, 170, function(_, root)
        root:CreateTitle(L.WR_OUTFITS)
        for i, o in ipairs(Outfits()) do
            root:CreateRadio(o.name, function() return ns.char.outfitSel == i end, function()
                ns.WardrobeLoadOutfit(i); ns.RefreshUI()
            end)
        end
    end)
    outfitMenu:SetPoint("TOPLEFT", 0, 0)
    local function Button(text, w, tip, onClick)
        local b = CreateFrame("Button", nil, dresser, "UIPanelButtonTemplate")
        b:SetSize(w, 22)
        b:SetText(text)
        b:SetScript("OnClick", onClick)
        if tip then ns.AddTooltip(b, tip) end
        return b
    end
    -- Guardar: en el sitio del desplegable sale la caja del nombre (con el del atuendo elegido);
    -- Intro o Guardar otra vez lo guarda, Esc lo cancela
    local nameBox = CreateFrame("EditBox", nil, dresser, "InputBoxTemplate")
    nameBox:SetSize(160, 22)
    nameBox:SetPoint("LEFT", outfitMenu, "LEFT", 8, 0)
    nameBox:SetAutoFocus(false)
    nameBox:SetMaxLetters(40)
    nameBox:Hide()
    local function CloseNameBox()
        nameBox:ClearFocus()
        nameBox:Hide()
        outfitMenu:Show()
    end
    local function SaveName()
        local name = strtrim and strtrim(nameBox:GetText() or "") or (nameBox:GetText() or "")
        CloseNameBox()
        if name ~= "" then ns.WardrobeSaveOutfit(name); ns.RefreshUI() end
    end
    nameBox:SetScript("OnEnterPressed", SaveName)
    nameBox:SetScript("OnEscapePressed", CloseNameBox)
    ns.AddTooltip(nameBox, L.WR_SAVE_PROMPT)
    local save = Button(L.WR_SAVE, 80, L.WR_SAVE_TIP, function()
        if nameBox:IsShown() then return SaveName() end
        local current = Outfits()[ns.char.outfitSel or 0]
        outfitMenu:Hide()
        nameBox:SetText(current and current.name or "")
        nameBox:Show()
        nameBox:SetFocus()
        nameBox:HighlightText()
    end)
    save:SetPoint("LEFT", outfitMenu, "RIGHT", 6, 0)
    local delete = Button(L.WR_DELETE, 80, L.WR_DELETE_TIP, function()
        if ns.char.outfitSel then ns.WardrobeDeleteOutfit(ns.char.outfitSel); ns.RefreshUI() end
    end)
    delete:SetPoint("LEFT", save, "RIGHT", 4, 0)

    -- Escenario: marco oscuro con el fondo de tu raza (el del probador del juego en Forever,
    -- Interface\DressUpFrame\DressUpBackground-<Raza>1..4, colocado como en DressUpFrames.xml)
    local box = ns.CreateDarkBox(dresser, 10)
    box:SetPoint("TOPLEFT", SLOT_SIZE + 6, -30)
    box:SetPoint("BOTTOMRIGHT", -(SLOT_SIZE + 6), 32)
    local stage = CreateFrame("Frame", nil, box)
    stage:SetPoint("TOPLEFT", 4, -4)
    stage:SetPoint("BOTTOMRIGHT", -4, 4)
    local backdrop = stage:CreateTexture(nil, "BACKGROUND")
    backdrop:SetAllPoints()
    backdrop:SetColorTexture(0.05, 0.04, 0.03, 1)
    local art = "Interface\\DressUpFrame\\DressUpBackground-" .. (UnitRace and select(2, UnitRace("player")) or "Orc")
    local RIGHT_W, BOTTOM_H = 68, 78
    local tiles = {}
    for i = 1, 4 do
        tiles[i] = stage:CreateTexture(nil, "BACKGROUND", nil, 1)
        tiles[i]:SetTexture(art .. i)
    end
    tiles[3]:SetPoint("BOTTOMLEFT")
    tiles[3]:SetPoint("BOTTOMRIGHT", -RIGHT_W, 0)
    tiles[3]:SetHeight(BOTTOM_H)
    tiles[3]:SetTexCoord(0, 1, 0, 0.588)
    tiles[4]:SetPoint("BOTTOMRIGHT")
    tiles[4]:SetSize(RIGHT_W, BOTTOM_H)
    tiles[4]:SetTexCoord(0, 1, 0, 0.588)
    tiles[1]:SetPoint("TOPLEFT")
    tiles[1]:SetPoint("BOTTOMRIGHT", tiles[3], "TOPRIGHT")
    tiles[2]:SetPoint("TOPRIGHT")
    tiles[2]:SetPoint("BOTTOMLEFT", tiles[4], "TOPLEFT")
    -- Sombra arriba y abajo: el titulo y los botones se leen sobre cualquier fondo
    local function Shade(point, from, to)
        local t = stage:CreateTexture(nil, "BORDER")
        t:SetPoint(point .. "LEFT")
        t:SetPoint(point .. "RIGHT")
        t:SetHeight(56)
        t:SetColorTexture(1, 1, 1, 1)
        if CreateColor and t.SetGradient then
            t:SetGradient("VERTICAL", CreateColor(0, 0, 0, from), CreateColor(0, 0, 0, to))
        else
            t:SetColorTexture(0, 0, 0, 0.4)
        end
    end
    Shade("TOP", 0, 0.75)
    Shade("BOTTOM", 0.75, 0)

    local model = ns.CreateDressModel(stage)
    model:SetAllPoints(stage)
    model.hand, model.facing, model.zoom = {}, 0, 0
    model:EnableMouse(true)
    model:EnableMouseWheel(true)
    local function ResetView()
        model.facing, model.zoom = 0, 0
        model:SetFacing(0)
        model:SetPortraitZoom(0)
    end
    model:SetScript("OnMouseWheel", function(self, delta)
        self.zoom = math.max(0, math.min(0.8, self.zoom + delta * 0.1))
        self:SetPortraitZoom(self.zoom)
    end)
    model:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition(); self.downX = self.dragX end)
    model:SetScript("OnMouseUp", function(self)
        -- Doble clic sin arrastrar: la vista de partida
        local now = GetTime and GetTime() or 0
        if self.downX and math.abs(GetCursorPosition() - self.downX) < 3 then
            if self.lastClick and now - self.lastClick < 0.35 then ResetView(); self.lastClick = nil
            else self.lastClick = now end
        end
        self.dragX = nil
    end)
    model:SetScript("OnUpdate", function(self, elapsed)
        if self.spin then -- boton de girar mantenido
            self.facing = self.facing + self.spin * (elapsed or 0) * 2.5
            self:SetFacing(self.facing)
        end
        if not self.dragX then return end
        local x = GetCursorPosition()
        self.facing = self.facing + (x - self.dragX) / 80
        self:SetFacing(self.facing)
        self.dragX = x
    end)
    ns.AddTooltip(model, L.WR_MODEL_TIP)
    section.model = model

    -- Encima del modelo: el nombre del atuendo y cuantas piezas llevas y tienes
    local title = stage:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -8)
    title:SetPoint("LEFT", 8, 0)
    title:SetPoint("RIGHT", -8, 0)
    title:SetWordWrap(false)
    local summary = stage:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    summary:SetPoint("TOP", title, "BOTTOM", 0, -3)

    -- Debajo: girar a izquierda y derecha mientras se mantiene pulsado (iconos del juego)
    local function Rotate(dir, atlas, x)
        local b = CreateFrame("Button", nil, stage)
        b:SetSize(28, 28)
        b:SetPoint("BOTTOM", x, 8)
        b:SetFrameLevel(model:GetFrameLevel() + 5)
        local bg = b:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.65)
        if bg.SetMask then bg:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask") end
        local icon = b:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("CENTER")
        icon:SetSize(18, 18)
        if not pcall(icon.SetAtlas, icon, atlas) or not icon:GetAtlas() then
            icon:SetTexture(dir < 0 and "Interface\\Buttons\\UI-RotationLeft-Button-Up" or "Interface\\Buttons\\UI-RotationRight-Button-Up")
        end
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.82, 0, 0.25)
        if hl.SetMask then hl:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask") end
        b:SetScript("OnMouseDown", function() model.spin = dir end)
        b:SetScript("OnMouseUp", function() model.spin = nil end)
        b:SetScript("OnHide", function() model.spin = nil end)
        return b
    end
    Rotate(-1, "common-icon-rotateleft", -18)
    Rotate(1, "common-icon-rotateright", 18)

    -- Ranuras: 7 a la izquierda del modelo y 7 a la derecha
    local slotButtons = {}
    for i, s in ipairs(SLOTS) do
        local b = CreateFrame("Button", nil, dresser)
        b:SetSize(SLOT_SIZE, SLOT_SIZE)
        local col, rowIndex = i <= 7 and 0 or 1, (i - 1) % 7
        if col == 0 then
            b:SetPoint("TOPLEFT", 0, -32 - rowIndex * SLOT_STEP)
        else
            b:SetPoint("TOPRIGHT", 0, -32 - rowIndex * SLOT_STEP)
        end
        -- Fondo y borde siempre visibles: la ranura vacia se ve aunque el icono vacio no cargue
        local bg = b:CreateTexture(nil, "BACKGROUND")
        bg:SetPoint("TOPLEFT", -2, 2)
        bg:SetPoint("BOTTOMRIGHT", 2, -2)
        bg:SetColorTexture(0.35, 0.3, 0.22, 1)
        local inner = b:CreateTexture(nil, "BORDER")
        inner:SetAllPoints()
        inner:SetColorTexture(0.05, 0.05, 0.05, 0.9)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b.border = b:CreateTexture(nil, "OVERLAY")
        b.border:SetTexture("Interface\\Common\\WhiteIconFrame")
        b.border:SetAllPoints()
        b.check = b:CreateTexture(nil, "OVERLAY", nil, 2)
        b.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
        b.check:SetSize(16, 16)
        b.check:SetPoint("BOTTOMRIGHT", 4, -4)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.2)
        -- Brillo dorado: la ranura que ensena el catalogo
        b.glow = b:CreateTexture(nil, "OVERLAY", nil, 3)
        b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        b.glow:SetBlendMode("ADD")
        b.glow:SetPoint("CENTER")
        b.glow:SetSize(SLOT_SIZE * 1.9, SLOT_SIZE * 1.9)
        b.glow:Hide()
        local ok, _, emptyIcon = pcall(GetInventorySlotInfo or error, s[3])
        -- Respaldo: las siluetas de la ventana de personaje (Classic nombra Wrists y SecondaryHand)
        b.emptyIcon = ok and emptyIcon or ("Interface\\PaperDoll\\UI-PaperDoll-Slot-"
            .. (EMPTY_ICON[s[1]] or (s[1]:sub(1, 1) .. s[1]:sub(2):lower())))
        b.slot = s
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b.padAlt = "WR_CLEAR" -- con mando, X la vacia (UI/GamepadNav.lua)
        b:SetScript("OnClick", function(self, mouse)
            if mouse == "RightButton" then
                ns.WardrobeSetItem(s[1], nil)
            else
                state.mode, state.slot = "slot", s[1]
            end
            ns.RefreshUI()
        end)
        b:SetScript("OnEnter", function(self)
            -- Hacia fuera del personaje: la columna izquierda a la izquierda
            GameTooltip:SetOwner(self, i <= 7 and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
            local id = Outfit().items[s[1]]
            if id and GameTooltip.SetItemByID then
                GameTooltip:SetItemByID(id)
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(ns.AppearanceCollected(id) and L.WR_COLLECTED or L.WR_NOT_COLLECTED,
                    ns.AppearanceCollected(id) and 0.25 or 1, ns.AppearanceCollected(id) and 0.85 or 0.4, 0.25)
            elseif self.worn and GameTooltip.SetInventoryItem then
                GameTooltip:SetInventoryItem("player", s[2])
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(L.TRYON_MINE, 0.6, 0.6, 0.6)
            else
                GameTooltip:SetText(SlotName(s), 1, 0.82, 0)
            end
            GameTooltip:AddLine(L.WR_SLOT_TIP, 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        slotButtons[i] = b
    end

    local undress = Button(L.TRYON_UNDRESS, 104, L.WR_UNDRESS_TIP, function()
        Outfit().base = "naked"; section:Dress()
    end)
    undress:SetPoint("BOTTOMLEFT", 0, 4)
    local mineBtn = Button(L.TRYON_MINE, 104, L.WR_MINE_TIP, function()
        Outfit().base = "mine"; section:Dress()
    end)
    mineBtn:SetPoint("LEFT", undress, "RIGHT", 6, 0)
    local clear = Button(L.WR_CLEAR, 104, L.WR_CLEAR_TIP, function()
        local o = Outfit()
        o.items, o.dirty = {}, true
        section:Dress(); ns.RefreshUI()
    end)
    clear:SetPoint("LEFT", mineBtn, "RIGHT", 6, 0)

    -- Viste el modelo con el atuendo: tu equipo (o nada) y encima sus piezas
    function section:Dress()
        local o = Outfit()
        local ids, hand = {}, {}
        for _, s in ipairs(SLOTS) do
            local id = o.items[s[1]]
            if id then
                ids[#ids + 1] = id
                hand[id] = HAND[s[1]]
            end
        end
        model.ids, model.off, model.hand, model.naked = ids, {}, hand, o.base == "naked"
        ns.WearModel(model)
        self:RefreshSlots()
    end

    function section:RefreshSlots()
        local items = Outfit().items
        for _, b in ipairs(slotButtons) do
            local id = items[b.slot[1]]
            if id then
                local info = ns.ItemInfo(id)
                b.icon:SetTexture(info.icon)
                local color = info.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[info.quality]
                b.border:SetShown(color ~= nil)
                if color then b.border:SetVertexColor(color.r, color.g, color.b) end
                b.check:SetShown(ns.AppearanceCollected(id))
            else
                -- Con "Mi equipo" debajo: la pieza que llevas en esa ranura, apagada (no es del atuendo)
                local worn = Outfit().base ~= "naked" and GetInventoryItemID and GetInventoryItemID("player", b.slot[2])
                b.worn = worn or nil
                b.icon:SetTexture(worn and (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(worn)
                    or ns.ItemInfo(worn).icon) or b.emptyIcon)
                b.border:Hide()
                b.check:Hide()
            end
            b.icon:SetAlpha(id == nil and b.worn and 0.45 or 1)
            if id then b.worn = nil end
            b.glow:SetShown(state.mode == "slot" and state.slot == b.slot[1])
        end
        -- Titulo: el atuendo guardado (con * si lo has cambiado) o "sin guardar"; y el resumen
        local o, sel = Outfit(), Outfits()[ns.char.outfitSel or 0]
        title:SetText(sel and (sel.name .. (o.dirty and " *" or "")) or L.WR_UNSAVED)
        local worn, collected = 0, 0
        for _, id in pairs(items) do
            worn = worn + 1
            if ns.AppearanceCollected(id) then collected = collected + 1 end
        end
        summary:SetText(L.WR_SUMMARY:format(worn, collected))
    end

    -- Al entrar en la pestana: tu personaje de nuevo (por si cambiaste de equipo) y vestido
    frame:SetScript("OnShow", function()
        model:Load({})
        section:Dress()
    end)

    local function Search()
        local s = ns.GetSearch and ns.GetSearch() or ""
        return s ~= "" and s:lower() or nil
    end

    -- Objetos de una ranura: los del atlas y los de JcJ, por tipo de armadura y clase
    local slotCache = {}
    local function SlotItems(key)
        if slotCache[key] then return slotCache[key] end
        local list, seen, accepts = {}, {}, SLOT_BY_KEY[key][4]
        local function Add(id)
            if seen[id] then return end
            seen[id] = true
            local _, _, _, equipLoc = Instant(id)
            if equipLoc and accepts[equipLoc] then list[#list + 1] = id end
        end
        for _, id in ipairs(ns.ItemSourceIDs()) do Add(id) end
        for id in pairs(PvPItems()) do Add(id) end
        table.sort(list)
        slotCache[key] = list
        return list
    end

    function section:Refresh()
        local search, class = Search(), select(2, UnitClass("player"))
        modeMenu:OverrideText(state.mode == "sets" and L.LOOT_SETS or state.mode == "slot" and L.WR_MODE_SLOT or L.WR_MODE_MISSING)
        slotMenu:SetShown(state.mode == "slot")
        slotMenu:OverrideText(SlotName(SLOT_BY_KEY[state.slot]))
        local armorSlot = ARMOR_SLOTS[state.slot]
        armorMenu:SetShown(state.mode == "slot" and armorSlot)
        mine:ClearAllPoints() -- sin desplegable de armadura, "Mi clase" ocupa su sitio
        if armorMenu:IsShown() then mine:SetPoint("LEFT", armorMenu, "RIGHT", 8, 0)
        else mine:SetPoint("TOPLEFT", modeMenu, "BOTTOMLEFT", 4, -6) end
        armorMenu:OverrideText(ArmorName(state.armor))
        mine:SetShown(state.mode ~= "missing")
        mineText:SetShown(state.mode ~= "missing")
        mine:SetChecked(state.mine)
        setArea:SetShown(state.mode == "sets")
        itemArea:SetShown(state.mode ~= "sets")
        self:RefreshSlots()
        local faction = ns.FactionFilter and ns.FactionFilter()
        if state.mode == "sets" then
            local list = {}
            for _, e in ipairs(Catalog()) do
                if (not state.mine or SetForClass(e, class)) and (not e.faction or not faction or e.faction == faction)
                    and (not search or e.name():lower():find(search, 1, true) or e.label:lower():find(search, 1, true)) then
                    list[#list + 1] = e
                end
            end
            setList:SetItems(list)
            empty:SetText(L.LOOT_NONE or "")
            empty:SetShown(#list == 0)
        elseif state.mode == "slot" then
            local list = {}
            for _, id in ipairs(SlotItems(state.slot)) do
                local _, _, _, _, _, classID, sub = Instant(id)
                local ok = (state.armor == 0 or not armorSlot or (classID == 4 and sub == state.armor))
                    and (not state.mine or ns.ClassCanUse(id, class))
                if ok and search then
                    local name = GetItemInfo(id)
                    ok = name ~= nil and name:lower():find(search, 1, true) ~= nil
                end
                if ok then list[#list + 1] = { id = id, slot = state.slot } end
            end
            itemList:SetItems(list)
            empty:SetText(L.LOOT_NONE or "")
            empty:SetShown(#list == 0)
        else
            local list = {}
            for _, id in ipairs(ns.WardrobeMissing()) do list[#list + 1] = { id = id, missing = true } end
            itemList:SetItems(list)
            empty:SetText(L.WR_NOTHING_MISSING)
            empty:SetShown(#list == 0)
        end
        local sel = Outfits()[ns.char.outfitSel or 0]
        outfitMenu:OverrideText(sel and sel.name or L.WR_OUTFITS)
        delete:SetEnabled(sel ~= nil)
    end

    -- Coleccion, bolsas o equipo que cambian: marcas y "Te falta" al dia
    local events = CreateFrame("Frame", nil, frame)
    for _, e in ipairs({ "TRANSMOG_COLLECTION_UPDATED", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED" }) do
        pcall(events.RegisterEvent, events, e)
    end
    events:SetScript("OnEvent", function(_, event)
        if not frame:IsVisible() then return end
        if event == "PLAYER_EQUIPMENT_CHANGED" then section:Dress() end
        ns.RefreshUI()
    end)

    -- Abre el Probador en una vista ("sets", "slot", "missing") y, en "slot", una ranura ("HEAD")
    function ns.ShowWardrobe(mode, slot)
        state.mode, state.slot = mode or state.mode, slot or state.slot
        ns.ShowSection("wardrobe")
    end

    section.state = state
    return section
end
