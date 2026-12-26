local _, ns = ...
local L, K = ns.L, ns.Kit

-- ==========================================
-- BOTÍN: tu personaje con sus ranuras, y lo que hay para cada una
-- ==========================================
-- A la izquierda, la ventana de personaje: pulsar una ranura enseña a la derecha lo que hay para ella. Debajo, los demás
-- filtros. Marcapáginas: buscar, favoritos, conjuntos y probador (UI/Wardrobe.lua).

local function Accept(...) local t = {} for _, k in ipairs({ ... }) do t["INVTYPE_" .. k] = true end return t end
-- { clave, ranura de inventario, nombre global del juego, huecos que admite }
local DOLL = {
    left = { { "HEAD", 1, "HEADSLOT", Accept("HEAD") }, { "NECK", 2, "NECKSLOT", Accept("NECK") }, { "SHOULDER", 3, "SHOULDERSLOT", Accept("SHOULDER") },
        { "BACK", 15, "BACKSLOT", Accept("CLOAK") }, { "CHEST", 5, "CHESTSLOT", Accept("CHEST", "ROBE") }, { "WRIST", 9, "WRISTSLOT", Accept("WRIST") } },
    right = { { "HANDS", 10, "HANDSSLOT", Accept("HAND") }, { "WAIST", 6, "WAISTSLOT", Accept("WAIST") }, { "LEGS", 7, "LEGSSLOT", Accept("LEGS") },
        { "FEET", 8, "FEETSLOT", Accept("FEET") }, { "FINGER", 11, "FINGER0SLOT", Accept("FINGER") }, { "TRINKET", 13, "TRINKET0SLOT", Accept("TRINKET") } },
    bottom = { { "MAINHAND", 16, "MAINHANDSLOT", Accept("WEAPON", "2HWEAPON", "WEAPONMAINHAND") },
        { "SECONDARYHAND", 17, "SECONDARYHANDSLOT", Accept("SHIELD", "HOLDABLE", "WEAPONOFFHAND", "WEAPON") },
        { "RANGED", 18, "RANGEDSLOT", Accept("RANGED", "RANGEDRIGHT", "THROWN", "RELIC") } },
}
local SIZE, STEP = 38, 46
local filters = { all = true }
local picked -- la ranura elegida

-- La fila de la búsqueda no pide nada al juego hasta que se ve
local LOOT = ns.NewKinds({ item = { h = 46, gap = K.GAP, button = true, new = ns.Kinds.loot.new, set = function(f, r)
    local src = ns.ItemSources(r.id)
    local one = src and src[1]
    local boss = one and one.boss and ns.BossesOf(one.d)[one.boss]
    local who = boss and ns.BossName(boss, one.d) or one and one.quest and ns.QuestTitle(one.quest)
    r.extra = who and who .. (#src > 1 and " +" .. #src - 1 or "") or nil
    r.chance = boss and ns.LootChance(boss, r.id) and ns.LootChance(boss, r.id) .. "%" or nil
    r.gain = ns.UpgradeGain(r.id)
    r.source = function() ns.OpenItemSource(r.id) end
    ns.Kinds.loot.set(f, r)
    if one then f.sub:SetText((who and K.X("white", r.extra) .. " · " or "") .. (one.d and ns.DungeonName(one.d) or L.TAB_QUESTS)) end
end } })

-- Conjuntos de una clase (o de todas): los tiers de mazmorra y los del juego que el atlas sabe de dónde salen
local function SetRows(class)
    local rows = {}
    for _, tier in ipairs(ns.TierSets) do
        rows[#rows + 1] = { kind = "shead", key = "h" .. tier.key, text = L.TIER_N:format(tier.tier) }
        for _, c in ipairs(class and { class } or ns.LOOT_CLASSES) do
            if tier[c] then
                local ids, tips = {}, tier.quests and {}
                for i, id in ipairs(tier[c]) do ids[i] = id end
                for i, n in ipairs(tier.pieceQuest or {}) do -- Tier 0.5: no cae, la da una misión
                    local id = tier.quests[n]
                    local name = ns.QuestTitle(id)
                    if name == L.QUEST_FALLBACK:format(id) then name = tier.questNames[n] end
                    tips[i] = L.TIER05_FROM:format(name)
                end
                rows[#rows + 1] = { kind = "set", key = tier.key .. c, title = ns.TierSetName(tier[c]), sub = ns.ClassLabel(c), items = ids,
                    tips = tips, click = tips and function() ns.Print(L.TIER05_HOWTO) end }
            end
        end
    end
    rows[#rows + 1] = { kind = "shead", text = L.SETS_DUNGEON }
    for _, set in ipairs(ns.ItemSets) do
        local ids = ns.ItemSetPieces(set)
        if #ids > 1 and (not class or ns.ClassCanUse(ids[1], class)) and not (ns.ItemTier and ns.ItemTier(ids[1])) then
            local src = ns.ItemSources(ids[1])[1]
            rows[#rows + 1] = { kind = "set", key = "s" .. set[1], title = ns.ItemSetName(set), sub = src.d and ns.DungeonName(src.d) or nil, items = ids }
        end
    end
    rows[#rows + 1] = { kind = "gap" }
    return rows
end

-- Buscar y favoritos
local function CreateSearch(host)
    local p = { frame = CreateFrame("Frame", nil, host), slots = {} }
    local left, right = K.Book(p.frame)
    local hint = K.Line1(left, 13, "text")
    hint:SetPoint("TOP", 0, -14)
    hint:SetWidth(385)
    hint:SetJustifyH("CENTER")
    hint:SetText(L.LOOT_DOLL_HINT)
    local stage = ns.CreateDressStage(left)
    stage:SetPoint("TOPLEFT", 6 + SIZE + 8, -40)
    stage:SetPoint("TOPRIGHT", -6 - SIZE - 8, -40)
    stage:SetHeight(5 * STEP + SIZE)
    p.stage = stage
    local function Slot(s, side)
        local b = ns.CreateGearSlot(left, s, SIZE)
        b:SetScript("OnClick", function()
            K.Click()
            picked = picked ~= s and s or nil
            ns.RefreshUI()
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, side == "left" and "ANCHOR_LEFT" or "ANCHOR_RIGHT") -- hacia fuera: no tapa al personaje
            if not (GetInventoryItemID("player", s[2]) and GameTooltip:SetInventoryItem("player", s[2])) then GameTooltip:SetText(_G[s[3]] or s[1], 1, 0.82, 0) end
            GameTooltip:AddLine(L.LOOT_DOLL_TIP, 0.35, 0.9, 0.35, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        p.slots[#p.slots + 1] = b
        return b
    end
    for i, s in ipairs(DOLL.left) do Slot(s, "left"):SetPoint("TOPLEFT", 6, -40 - (i - 1) * STEP) end
    for i, s in ipairs(DOLL.right) do Slot(s, "right"):SetPoint("TOPRIGHT", -6, -40 - (i - 1) * STEP) end
    for i, s in ipairs(DOLL.bottom) do Slot(s, "right"):SetPoint("TOP", stage, "BOTTOM", (i - 2) * (SIZE + 10), -8) end
    p.frame:SetScript("OnShow", function() stage.model:Load({}); ns.WearModel(stage.model) end)

    -- Debajo: estadística, clase, tipo de armadura y solo mejoras
    local y, half = -40 - 5 * STEP - SIZE - 8 - SIZE - 14, 190
    local function Choice(key, value, text, root)
        root:CreateRadio(text, function() return filters[key] == value end, function() filters[key] = value; ns.RefreshUI() end)
    end
    p.stat = K.Dropdown(left, half, function(_, root)
        Choice("stat", nil, L.LOOT_STAT_ANY, root)
        for i, s in ipairs(ns.LOOT_STATS) do Choice("stat", i, ns.LootStatName(s), root) end
        if root.SetScrollMode then root:SetScrollMode(420) end
    end)
    p.stat:SetPoint("TOPLEFT", 6, y)
    p.class = ns.ClassDropdown(left, "lootClass", half)
    p.class:SetPoint("LEFT", p.stat, "RIGHT", 9, 0)
    p.armor = K.Dropdown(left, half, function(_, root)
        Choice("armor", nil, L.LOOT_ARMOR_ANY, root)
        for sub = 1, 4 do Choice("armor", sub, ns.LootArmorName(sub), root) end
    end)
    p.armor:SetPoint("TOPLEFT", p.stat, "BOTTOMLEFT", 0, -7)
    p.up = K.Toggle(left, L.ONLY_UPGRADES, function() return ns.db.lootUpgrades end, function(on) ns.db.lootUpgrades = on; ns.RefreshUI() end)
    p.up:SetPoint("LEFT", p.armor, "RIGHT", 12, 0)

    p.title = K.Line1(right, 22, "head", "title")
    p.title:SetPoint("TOPLEFT", 2, -13)
    p.count = K.Line1(right, 12, "dim")
    p.count:SetPoint("BOTTOMLEFT", p.title, "BOTTOMRIGHT", 8, 2)
    p.clear = K.Button(right, nil, L.LOOT_CLEAR, function()
        picked, filters.stat, filters.armor, ns.db.lootUpgrades = nil, nil, nil, false
        ns.RefreshUI()
    end)
    p.clear:SetPoint("TOPRIGHT", -4, -11)
    p.list = K.List(right, LOOT)
    p.list:SetPoint("TOPLEFT", 0, -46)
    p.list:SetPoint("BOTTOMRIGHT", -2, 6)

    function p:Set(favorites, saved, fresh)
        for _, b in ipairs(self.slots) do
            local worn = GetInventoryItemID("player", b.slot[2])
            local info = worn and ns.ItemInfo(worn)
            b:Put(info and info.icon, info and info.quality, not worn)
            b.ring:SetShown(picked == b.slot)
        end
        filters.slots = picked and picked[4] or nil
        filters.class = self.class:Sync()
        filters.favorites = favorites or nil
        filters.upgrades = ns.db.lootUpgrades or nil
        self.up:Sync()
        self.stat:SetLabel(filters.stat and ns.LootStatName(ns.LOOT_STATS[filters.stat]) or L.LOOT_STAT_ANY)
        self.armor:SetLabel(filters.armor and ns.LootArmorName(filters.armor) or L.LOOT_ARMOR_ANY)
        self.title:SetText(picked and (_G[picked[3]] or picked[1]) or favorites and L.LOOT_FAVORITES or L.LOOT_ALL)
        self.clear:SetShown((picked or filters.stat or filters.armor or filters.upgrades) ~= nil)
        local ids, total, loading = ns.SearchLoot(filters)
        self.count:SetText(total)
        local rows = {}
        for i, id in ipairs(ids) do rows[i] = { kind = "item", key = id, id = id } end
        if loading > 0 then rows[#rows + 1] = { kind = "text", color = "dim", top = 12, text = L.LOOT_LOADING:format(loading) }
        elseif total == 0 then rows[1] = { kind = "text", color = "dim", top = 12, size = 13, text = favorites and saved == 0 and L.LOOT_FAV_EMPTY or L.LOOT_NO_RESULTS } end
        self.list:SetRows(rows, not fresh and self.shown == picked)
        self.shown = picked
    end
    return p
end

local function CreateSets(host)
    local p = { frame = CreateFrame("Frame", nil, host) }
    K.Scroll(p.frame)
    local title = K.Line1(p.frame, 24, "text", "title")
    title:SetPoint("TOPLEFT", 46, -30)
    title:SetText(L.LOOT_SETS)
    p.class = ns.ClassDropdown(p.frame, "tierClass")
    p.class:SetPoint("TOPRIGHT", -46, -30)
    p.list = K.List(p.frame, LOOT)
    p.list:SetPoint("TOPLEFT", 46, -64)
    p.list:SetPoint("BOTTOMRIGHT", -34, 26)
    function p:Set(_, fresh) self.list:SetRows(SetRows(self.class:Sync()), not fresh) end
    return p
end

local function Favorites()
    local n = 0
    for _ in pairs(ns.db.favorites) do n = n + 1 end
    return n
end

ns.Pages.loot = { section = "loot", marks = function(s)
    local n = Favorites()
    return { { "search", L.SEARCH_TAB, "GroupBrowsing" }, { "fav", L.LOOT_FAVORITES, "Interface\\Icons\\INV_Misc_Gem_Variety_01", n > 0 and n or nil },
        { "sets", L.LOOT_SETS, "Interface\\Icons\\INV_Chest_Plate16" }, { "wardrobe", L.TAB_WARDROBE, "Interface\\Icons\\INV_Helmet_03" } }, s.tab or "search"
end, create = function(host)
    local page = { frame = CreateFrame("Frame", nil, host), parts = {} }
    local CREATE = { search = CreateSearch, sets = CreateSets, wardrobe = ns.CreateWardrobePage }
    function page:Set(s, fresh)
        local tab = s.tab or "search"
        local key = tab == "fav" and "search" or tab
        for k, part in pairs(self.parts) do if k ~= key then part.frame:Hide() end end
        local part = self.parts[key]
        if not part then
            part = CREATE[key](self.frame)
            part.frame:Hide() -- así OnShow, que carga el modelo, llega también la primera vez
            part.frame:SetAllPoints()
            self.parts[key] = part
        end
        part.frame:Show()
        if key ~= "search" then
            ns.StopLootLoader()
            return part:Set(s, fresh)
        end
        part:Set(tab == "fav", Favorites(), fresh)
    end
    return page
end }
