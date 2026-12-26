local _, ns = ...
local L, K = ns.L, ns.Kit

-- ==========================================
-- BOTÍN > PROBADOR
-- ==========================================
-- Para planear el aspecto del personaje (la transfiguración de Forever, «Apariencias»). A la izquierda, tu personaje
-- con el atuendo y sus ranuras alrededor, como la ventana de personaje: clic, esa ranura en el catálogo; clic derecho,
-- vaciarla. A la derecha, el catálogo: conjuntos (mazmorras, bandas, Tier 0.5 y 1, y los Premier de JcJ), todo el equipo
-- del atlas por ranura, o las piezas del atuendo que te faltan y de dónde salen. Marca verde: la apariencia ya está en tu
-- colección (C_TransmogCollection). Guardado: ns.char.wardrobe (el atuendo en curso) y ns.char.outfits.

local unpack = unpack or table.unpack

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

local page -- la página (para vestir el modelo)

function ns.WardrobeSetItem(slotKey, id)
    local o = Outfit()
    o.items[slotKey], o.dirty = id, true
    K.Click()
    if page then page:Dress() end
end

-- Un conjunto entero: cada pieza a su ranura
function ns.WardrobeApplySet(ids)
    local o = Outfit()
    for _, id in ipairs(ids) do
        local key = SlotOf(id)
        if key then o.items[key] = id end
    end
    o.dirty = true
    K.Click()
    if page then page:Dress() end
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
    if page then page:Dress() end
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
-- La página
-- ------------------------------------------
-- Una ranura como la de la ventana de personaje: b:Put(icono, calidad, apagada); sin icono, la silueta vacía del juego.
-- b.check: el visto; b.ring: el marco de la elegida. También en Botín > Buscar (UI/LootPage.lua)
function ns.CreateGearSlot(parent, s, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.slot = s
    b.icon = K.ItemIcon(b, size)
    b.icon:SetAllPoints()
    b.check = K.Icon(b.icon, "check", 18, 17, "OVERLAY", 3)
    b.check:SetPoint("BOTTOMRIGHT", 3, -2)
    b.ring = K.Atlas(b.icon, "transmog-gearslot-selected", size * 1.32, size * 1.32, "OVERLAY", 2)
    b.ring:SetPoint("CENTER")
    b.ring:Hide()
    local light = b:CreateTexture(nil, "HIGHLIGHT")
    light:SetAllPoints()
    light:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    light:SetBlendMode("ADD")
    local ok, _, empty = pcall(GetInventorySlotInfo, s[3])
    b.empty = ok and empty or ("Interface\\PaperDoll\\UI-PaperDoll-Slot-" .. (EMPTY_ICON[s[1]] or (s[1]:sub(1, 1) .. s[1]:sub(2):lower())))
    function b:Put(icon, quality, faded)
        self.icon:Set(icon or self.empty, quality)
        local v = icon and faded and 0.5 or 1
        self.icon.tex:SetVertexColor(v, v, v)
    end
    b.check:Hide()
    return b
end

local SIZE, STEP = 36, 45

-- Una ranura del atuendo: su pieza, la que llevas (apagada) o la silueta vacía
local function CreateSlot(parent, s, left)
    local b = ns.CreateGearSlot(parent, s, SIZE)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.padAlt = "WR_CLEAR" -- con mando, X la vacía (UI/GamepadNav.lua)
    b:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then ns.WardrobeSetItem(s[1], nil); return ns.RefreshUI() end
        K.Click()
        ns.ShowWardrobe("slot", s[1])
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, left and "ANCHOR_LEFT" or "ANCHOR_RIGHT") -- hacia fuera: no tapa al personaje
        local id = Outfit().items[s[1]]
        if id then
            GameTooltip:SetItemByID(id)
            local has = ns.AppearanceCollected(id)
            GameTooltip:AddLine(has and L.WR_COLLECTED or L.WR_NOT_COLLECTED, has and 0.25 or 1, has and 0.85 or 0.4, 0.25)
        elseif self.worn then
            GameTooltip:SetInventoryItem("player", s[2])
            GameTooltip:AddLine(L.TRYON_MINE, 0.6, 0.6, 0.6)
        else
            GameTooltip:SetText(SlotName(s), 1, 0.82, 0)
        end
        GameTooltip:AddLine(L.WR_SLOT_TIP, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    function b:Sync(state)
        local id, info = Outfit().items[s[1]], nil
        self.worn = not id and Outfit().base ~= "naked" and GetInventoryItemID("player", s[2]) or nil
        if id then info = ns.ItemInfo(id) end
        self:Put(info and info.icon or self.worn and C_Item.GetItemIconByID(self.worn), info and info.quality, not id)
        self.check:SetShown(id ~= nil and ns.AppearanceCollected(id))
        self.ring:SetShown(state.mode == "slot" and state.slot == s[1])
    end
    return b
end

-- Objetos de una ranura: los del atlas y los de JcJ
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

local function ArmorName(sub) return sub == 0 and L.WR_ALL_TYPES or ns.LootArmorName(sub) end

function ns.CreateWardrobePage(host)
    -- Vista, ranura, armadura y Mi clase: como los dejó el jugador
    ns.char.wardrobeView = ns.char.wardrobeView or { mode = "sets", slot = "HEAD", armor = 0, mine = true }
    local state = ns.char.wardrobeView
    local p = { frame = CreateFrame("Frame", nil, host), state = state }
    page = p
    local f = p.frame
    local left, right = K.Book(f)

    -- Izquierda ----------------------------------------------------------------
    local outfits = K.Dropdown(left, 190, function(_, root)
        root:CreateTitle(L.WR_OUTFITS)
        for i, o in ipairs(Outfits()) do
            root:CreateRadio(o.name, function() return ns.char.outfitSel == i end, function() ns.WardrobeLoadOutfit(i); ns.RefreshUI() end)
        end
    end)
    outfits:SetPoint("TOPLEFT", 6, -10)
    -- El nombre se escribe en una caja propia, no en un StaticPopup: esos diálogos son compartidos y, abiertos desde un
    -- addon, quedan contaminados (con Esc, el juego acababa culpando a DQA de SpellStopCasting)
    local name = CreateFrame("EditBox", nil, left, "InputBoxTemplate")
    name:SetPoint("TOPLEFT", outfits, 7, 0)
    name:SetPoint("BOTTOMRIGHT", outfits, -4, 0)
    name:SetAutoFocus(false)
    name:SetMaxLetters(40)
    name:Hide()
    local function Close() name:ClearFocus(); name:Hide(); outfits:Show() end
    local function Save()
        local text = strtrim(name:GetText() or "")
        Close()
        if text ~= "" then ns.WardrobeSaveOutfit(text); ns.RefreshUI() end
    end
    name:SetScript("OnEnterPressed", Save)
    name:SetScript("OnEscapePressed", Close)
    local save = K.Button(left, nil, L.WR_SAVE, function()
        if name:IsShown() then return Save() end
        local current = Outfits()[ns.char.outfitSel or 0]
        outfits:Hide()
        name:SetText(current and current.name or "")
        name:Show()
        name:SetFocus()
        name:HighlightText()
    end)
    save:SetPoint("LEFT", outfits, "RIGHT", 8, 0)
    K.Tip(save, L.WR_SAVE_TIP)
    local delete = K.Button(left, nil, L.WR_DELETE, function() ns.WardrobeDeleteOutfit(ns.char.outfitSel); ns.RefreshUI() end)
    delete:SetPoint("LEFT", save, "RIGHT", 6, 0)
    K.Tip(delete, L.WR_DELETE_TIP)

    local stage = ns.CreateDressStage(left)
    stage:SetPoint("TOPLEFT", 6 + SIZE + 8, -46)
    stage:SetPoint("TOPRIGHT", -6 - SIZE - 8, -46)
    stage:SetHeight(6 * STEP + SIZE)
    local model = stage.model
    p.slots = {}
    for i, s in ipairs(SLOTS) do
        local b = CreateSlot(left, s, i <= 7)
        b:SetPoint(i <= 7 and "TOPLEFT" or "TOPRIGHT", i <= 7 and 6 or -6, -46 - (i - 1) % 7 * STEP)
        p.slots[i] = b
    end
    local summary = K.Line1(left, 12, "text")
    summary:SetPoint("TOP", stage, "BOTTOM", 0, -9)
    summary:SetWidth(380)
    summary:SetJustifyH("CENTER")
    local base = CreateFrame("Frame", nil, left)
    base:SetHeight(26)
    base:SetPoint("TOP", summary, "BOTTOM", 0, -9)
    local function Base(text, tip, run)
        local b = K.Button(base, nil, text, run)
        K.Tip(b, tip)
        return b
    end
    local undress = Base(L.TRYON_UNDRESS, L.WR_UNDRESS_TIP, function() Outfit().base = "naked"; p:Dress() end)
    undress:SetPoint("LEFT")
    local mine = Base(L.TRYON_MINE, L.WR_MINE_TIP, function() Outfit().base = "mine"; p:Dress() end)
    mine:SetPoint("LEFT", undress, "RIGHT", 8, 0)
    local clear = Base(L.WR_CLEAR, L.WR_CLEAR_TIP, function()
        local o = Outfit()
        o.items, o.dirty = {}, true
        p:Dress()
        ns.RefreshUI()
    end)
    clear:SetPoint("LEFT", mine, "RIGHT", 8, 0)
    base:SetWidth(undress:GetWidth() + mine:GetWidth() + clear:GetWidth() + 16)

    -- Viste el modelo con el atuendo: tu equipo (o nada) y encima sus piezas
    function p:Dress()
        local o, ids, hand = Outfit(), {}, {}
        for _, s in ipairs(SLOTS) do
            local id = o.items[s[1]]
            if id then
                ids[#ids + 1] = id
                hand[id] = HAND[s[1]]
            end
        end
        model.ids, model.off, model.hand, model.naked = ids, {}, hand, o.base == "naked"
        ns.WearModel(model)
        self:SyncSlots()
    end
    function p:SyncSlots()
        local worn, has = 0, 0
        for _, b in ipairs(self.slots) do b:Sync(state) end
        for _, id in pairs(Outfit().items) do
            worn = worn + 1
            if ns.AppearanceCollected(id) then has = has + 1 end
        end
        summary:SetText(L.WR_SUMMARY:format(worn, has))
    end
    f:SetScript("OnShow", function() model:Load({}); p:Dress() end) -- tu personaje de nuevo, por si cambiaste de equipo

    -- Derecha ------------------------------------------------------------------
    local mode = K.Segment(right, { { "sets", L.LOOT_SETS }, { "slot", L.WR_MODE_SLOT }, { "missing", L.WR_MODE_MISSING } },
        function() return state.mode end, function(v) state.mode = v; ns.RefreshUI() end)
    mode:SetPoint("TOPLEFT", 2, -10)
    local slot = K.Dropdown(right, 130, function(_, root)
        for _, s in ipairs(SLOTS) do root:CreateRadio(SlotName(s), function() return state.slot == s[1] end, function() state.slot = s[1]; ns.RefreshUI() end) end
    end)
    slot:SetPoint("TOPLEFT", 2, -45)
    local armor = K.Dropdown(right, 116, function(_, root)
        for sub = 0, 4 do root:CreateRadio(ArmorName(sub), function() return state.armor == sub end, function() state.armor = sub; ns.RefreshUI() end) end
    end)
    local own = K.Toggle(right, L.FOR_MY_CLASS, function() return state.mine end, function(on) state.mine = on; ns.RefreshUI() end)
    p.list = K.List(right, ns.Kinds)
    p.list:SetPoint("BOTTOMRIGHT", -2, 6)
    p.mode, p.slot, p.armor, p.own = mode, slot, armor, own

    function p:Set(_, fresh)
        local class, faction = select(2, UnitClass("player")), ns.FactionFilter()
        local armorSlot, bySlot = ARMOR_SLOTS[state.slot], state.mode == "slot"
        mode:Sync()
        slot:SetShown(bySlot)
        slot:SetLabel(SlotName(SLOT_BY_KEY[state.slot]))
        armor:SetShown(bySlot and armorSlot or false)
        armor:SetLabel(ArmorName(state.armor))
        armor:SetPoint("LEFT", slot, "RIGHT", 8, 0)
        own:SetShown(state.mode ~= "missing")
        own:Sync()
        own:ClearAllPoints()
        if not bySlot then own:SetPoint("TOPLEFT", 2, -45)
        else own:SetPoint("LEFT", armorSlot and armor or slot, "RIGHT", 8, 0) end
        self.list:SetPoint("TOPLEFT", 0, state.mode == "missing" and -46 or -78)
        local sel = Outfits()[ns.char.outfitSel or 0]
        outfits:SetLabel(sel and sel.name .. (Outfit().dirty and " *" or "") or L.WR_UNSAVED)
        delete:SetShown(sel ~= nil)
        outfits:SetWidth(381 - save:GetWidth() - (sel and delete:GetWidth() + 6 or 0)) -- hasta el borde de las ranuras

        local rows, items = {}, Outfit().items
        if state.mode == "sets" then
            for _, e in ipairs(Catalog()) do
                if (not state.mine or SetForClass(e, class)) and (not e.faction or not faction or e.faction == faction) then
                    rows[#rows + 1] = { kind = "set", title = e.name(), sub = (e.faction and ns.FactionMarkup(e.faction, 14) .. " " or "") .. e.label, items = e.ids, owned = ns.AppearanceCollected,
                        click = function(id) ns.WardrobeApplySet({ id }); ns.RefreshUI() end, action = { L.WR_WEAR, function() ns.WardrobeApplySet(e.ids); ns.RefreshUI() end } }
                end
            end
        elseif bySlot then
            for _, id in ipairs(SlotItems(state.slot)) do
                local _, _, _, _, _, classID, sub = Instant(id)
                if (state.armor == 0 or not armorSlot or (classID == 4 and sub == state.armor)) and (not state.mine or ns.ClassCanUse(id, class)) then
                    rows[#rows + 1] = { kind = "wear", key = id, id = id, on = items[state.slot] == id, run = function() ns.WardrobeSetItem(state.slot, id); ns.RefreshUI() end }
                end
            end
        else
            for _, id in ipairs(ns.WardrobeMissing()) do
                rows[#rows + 1] = { kind = "wear", key = id, id = id, source = SourceText(id), run = function() OpenSource(id) end }
            end
        end
        if #rows == 0 then rows[1] = { kind = "text", color = "dim", top = 14, text = state.mode == "missing" and L.WR_NOTHING_MISSING or L.LOOT_NO_RESULTS } end
        self.list:SetRows(rows, not fresh and self.shown == state.mode .. state.slot)
        self.shown = state.mode .. state.slot
        self:SyncSlots()
    end
    return p
end

-- Una pieza del catálogo: { kind = "wear", id, on, source (de dónde sale), run }
ns.Kinds.wear = { h = 44, gap = K.GAP, button = true, new = function(f)
    K.RowSkin(f)
    f.icon = K.ItemIcon(f, 34)
    f.icon:SetPoint("LEFT", 6, 0)
    f.name = K.Line1(f, 13, "white")
    f.name:SetPoint("TOPLEFT", 48, -8)
    f.name:SetPoint("TOPRIGHT", -34, -8)
    f.sub = K.Line1(f, 11, "soft")
    f.sub:SetPoint("TOPLEFT", 48, -25)
    f.sub:SetPoint("TOPRIGHT", -34, -25)
    f.check = K.Icon(f, "check", 19, 18)
    f.check:SetPoint("RIGHT", -10, 0)
    ns.ItemClicks(f, function(self) self.row.run() end)
end, set = function(f, r)
    local info = ns.ItemInfo(r.id)
    f.itemID = r.id
    f:SetOn(r.on)
    f.icon:Set(info.icon, info.quality)
    f.name:SetText(info.name or L.LOADING)
    f.name:SetTextColor(K.C(K.Quality(info.quality, true)))
    f.sub:SetText(r.source or info.kind or "")
    f.check:SetShown(ns.AppearanceCollected(r.id))
end }

-- Abre el Probador en una vista ("sets", "slot", "missing") y, en "slot", una ranura ("HEAD")
function ns.ShowWardrobe(mode, slot)
    local v = ns.char.wardrobeView or { mode = "sets", slot = "HEAD", armor = 0, mine = true }
    ns.char.wardrobeView = v
    v.mode, v.slot = mode or v.mode, slot or v.slot
    ns.Go("loot", { tab = "wardrobe" })
end

ns.On("PLAYER_EQUIPMENT_CHANGED", function() if page and page.frame:IsVisible() then page:Dress() end end)
