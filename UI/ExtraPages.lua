local _, ns = ...
local L, K = ns.L, ns.Kit

-- ==========================================
-- COLECCIÓN, PERSONAJE, AYUDA Y EL RECORRIDO
-- ==========================================
-- Todas en el libro: a la izquierda la lista y a la derecha la hoja de lo elegido.

local ROWS = ns.NewKinds({
    -- Dato y valor, en tinta: { left, right, dim, item = fila del historial (tooltip), run }
    fact = { h = 27, button = true, new = function(f)
        f.over = K.Fill(f, 0.45, 0.25, 0.05, 0.16)
        f.over:SetAllPoints()
        f.over:Hide()
        f.face = ns.BossFace(f, 23)
        f.face:SetPoint("LEFT", 2, 0)
        f.icon = K.ItemIcon(f, 21)
        f.icon:SetPoint("LEFT", 3, 0)
        f.right = K.Line1(f, 12, "dim")
        f.right:SetPoint("RIGHT", -4, 0)
        f.left = K.Line1(f, 12)
        local line = K.Rule(f, 0.35)
        line:SetPoint("BOTTOMLEFT")
        line:SetPoint("BOTTOMRIGHT")
        f:SetScript("OnEnter", function(self)
            self.over:SetShown(self.row.item ~= nil)
            if self.row.item then ns.RunRowTooltip(self, self.row.item) end
        end)
        f:SetScript("OnLeave", function(self) self.over:Hide(); GameTooltip:Hide() end)
        f:SetScript("OnHide", function(self) self.over:Hide() end)
    end, set = function(f, r)
        f.face:SetShown(r.boss ~= nil)
        if r.boss then f.face:Set(r.boss, r.killed) end
        f.icon:SetShown(r.icon ~= nil)
        if r.icon then f.icon:Set(r.icon, r.quality) end
        f.right:SetText(r.right or "")
        K.Ink(f.right, "dim")
        f.left:ClearAllPoints()
        f.left:SetPoint("LEFT", (r.boss or r.icon) and 32 or 4, 0)
        f.left:SetPoint("RIGHT", f.right, "LEFT", -10, 0)
        f.left:SetText(r.left)
        K.Ink(f.left, r.dim and "dim" or "text")
    end },
    -- Una mazmorra y los Reales que ya has sacado hoy; al señalarla, qué jefes los sueltan
    realplace = { h = 32, gap = 5, button = true, new = function(f)
        K.RowSkin(f)
        f.count = K.Line1(f, 12, "soft")
        f.count:SetPoint("RIGHT", -12, 0)
        f.text = K.Line1(f, 13, "gold")
        f.text:SetPoint("LEFT", 12, 0)
        f.text:SetPoint("RIGHT", f.count, "LEFT", -8, 0)
        f:SetScript("OnClick", function(self) K.Page(); ns.OpenDungeon(self.row.d, "bosses") end)
        K.Hook(f, "OnEnter", function(self)
            local d = self.row.d
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(ns.DungeonName(d), 1, 0.82, 0)
            for _, boss in ipairs(ns.RealBosses(d)) do
                local done, worth = ns.RealLooted(d, boss), ns.REAL_WORTH[boss.name]
                local c = done and 0.5 or 1
                GameTooltip:AddLine((done and K.Mark("check", 14) .. " " or "") .. ns.BossName(boss, d) .. (worth and " x" .. worth or ""), c, c, c)
            end
            GameTooltip:Show()
        end)
        K.Hook(f, "OnLeave", GameTooltip_Hide)
    end, set = function(f, r)
        local all = r.got == r.total
        f.text:SetText(ns.DungeonName(r.d))
        f.count:SetText(L.N_OF_M:format(r.got, r.total))
        f.count:SetTextColor(K.C(all and "good" or "soft"))
    end },
    -- Recompensa por Reales: objeto, para quién y su precio
    reward = { h = 46, gap = K.GAP, button = true, new = function(f)
        K.RowSkin(f)
        f.icon = K.ItemIcon(f, 36)
        f.icon:SetPoint("LEFT", 6, 0)
        f.name = K.Line1(f, 13, "white")
        f.name:SetPoint("TOPLEFT", 50, -8)
        f.sub = K.Line1(f, 11, "soft")
        f.sub:SetPoint("BOTTOMLEFT", 50, 9)
        f.coin = f:CreateTexture(nil, "ARTWORK")
        f.coin:SetSize(18, 18)
        f.coin:SetTexture(ns.REAL_ICON)
        f.coin:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        f.coin:SetPoint("RIGHT", -11, 0)
        f.cost = K.Line1(f, 14, "gold")
        f.cost:SetPoint("RIGHT", f.coin, "LEFT", -6, 0)
        f.name:SetPoint("RIGHT", f.cost, "LEFT", -10, 0)
        ns.ItemClicks(f)
    end, set = function(f, r)
        local info = ns.ItemInfo(r.id)
        f.itemID = r.id
        f.icon:Set(info.icon, info.quality)
        f.name:SetText(info.name or L.LOADING)
        f.name:SetTextColor(K.C(K.Quality(info.quality, true)))
        local gain = ns.GainText(ns.UpgradeGain(r.id))
        f.sub:SetText((info.kind or "") .. (ns.HasTierPiece(r.id) and "  " .. K.X("good", L.COL_OWNED) or gain ~= "" and "  " .. K.X("good", gain) or ""))
        f.cost:SetText(r.cost)
        K.Ink(f.cost, r.have >= r.cost and "good" or "gold")
    end },
})

-- Encima de la hoja, el escenario con el modelo
local function ModelWell(right, height)
    local well = K.Well(right)
    well:SetPoint("TOPLEFT", 6, -14)
    well:SetPoint("TOPRIGHT", -8, -14)
    well:SetHeight(height)
    well.model = ns.CreateBossModel(well)
    well.model:SetPoint("TOPLEFT", 4, -4)
    well.model:SetPoint("BOTTOMRIGHT", -4, 4)
    return well
end

-- ------------------------------------------
-- Colección
-- ------------------------------------------
local CATS = { { "mount", "Mounts" }, { "pet", "PetJournal" }, { "toy", "ToyBox" }, { "useful", "Professions" } }

local function CollectSheet(c)
    local info = ns.CollectibleInfo(c)
    local owned = ns.CollectibleOwned(c)
    local meta = { K.X(owned and "green" or "dim", owned and L.COL_OWNED or L.COL_NOT_OWNED) }
    if c.faction then meta[#meta + 1] = c.faction == "Alliance" and L.FACTION_ALLIANCE or L.FACTION_HORDE end
    if c.level then meta[#meta + 1] = L.COL_LEVEL:format(c.level) end
    local rows = {
        { kind = "text", text = info.name or L.LOADING, size = 21, face = "title", top = 10, bottom = 5 },
        { kind = "text", text = table.concat(meta, " · "), color = "dim", bottom = 8 },
    }
    if info.use then rows[#rows + 1] = { kind = "text", size = 13, text = info.use, bottom = 6 } end
    rows[#rows + 1] = { kind = "group", text = L.COL_HOW }
    rows[#rows + 1] = { kind = "gap", height0 = 6 }
    local n, notes = 0, {}
    for _, src in ipairs(c.src) do
        if src[1] == "note" then
            notes[#notes + 1] = L[src[2]]
        else
            n = n + 1
            local text, run, label = ns.CollectibleLine(src)
            rows[#rows + 1] = { kind = "todo", n = n, text = text, run = run }
            if run then rows[#rows + 1] = { kind = "buttons", x = 30, list = { { label or L.COL_ACT_MARK, run, n == 1 and "red" or nil } } } end
        end
    end
    for _, note in ipairs(notes) do rows[#rows + 1] = { kind = "text", color = "dim", top = 6, text = note } end
    rows[#rows + 1] = { kind = "gap" }
    return rows, info
end

local WELL_H = 176
local function CreateCollect(host)
    local p = { frame = CreateFrame("Frame", nil, host) }
    local right
    p.list, p.sheet, p.left, right = K.Split(p.frame, ROWS)
    p.well = ModelWell(right, WELL_H)
    p.model = p.well.model
    function p:Set(cat, s, fresh)
        local rows, chosen = {}, nil
        local list = ns.CollectibleList(cat)
        local groups = ns.CollectibleGroups(list)
        for _, c in ipairs(list) do if ns.CollectibleKey(c) == s.item then chosen = c end end
        chosen = chosen or groups[1] and groups[1][3][1]
        for _, g in ipairs(groups) do
            rows[#rows + 1] = { kind = "group", key = g[1], text = g[1], count = L.N_OF_M:format(g[2], #g[3]) }
            for _, c in ipairs(g[3]) do
                local info = c.id and ns.ItemInfo(c.id) or ns.CollectibleInfo(c)
                local key = ns.CollectibleKey(c)
                rows[#rows + 1] = { kind = "thing", key = key, itemID = c.id, icon = info.icon, quality = c.id and info.quality, title = info.name or L.LOADING,
                    sub = function() return ns.CollectibleSummary(c) end, done = ns.CollectibleOwned(c), on = c == chosen, open = function() ns.Change({ item = key }) end }
            end
        end
        self.list:SetRows(rows, true)
        if fresh and chosen then self.list:Reveal(ns.CollectibleKey(chosen)) end
        self.sheet:SetShown(chosen ~= nil)
        local sheet, info = nil, nil
        if chosen then sheet, info = CollectSheet(chosen) end
        self.well:SetShown(info ~= nil and info.display ~= nil)
        if not chosen then return end
        self.model:Set({}, info.display and { display = info.display } or nil)
        self.sheet:SetPoint("TOPLEFT", 0, info.display and -WELL_H - 20 or -4)
        self.sheet:SetRows(sheet, chosen == self.chosen)
        self.chosen = chosen
    end
    return p
end

-- Reales: cuántos tienes, quién los cambia y los de hoy; a la derecha, en qué gastarlos
local function CreateReals(host)
    local p = { frame = CreateFrame("Frame", nil, host) }
    local right
    p.list, p.sheet, p.left, right = K.Split(p.frame, ROWS)
    p.class = ns.ClassDropdown(right, "realsClass")
    p.class:SetPoint("TOPRIGHT", -8, -10)
    p.sheet:SetPoint("TOPLEFT", 0, -42)
    local title = K.Line1(right, 22, "head", "title")
    title:SetPoint("TOPLEFT", 2, -13)
    title:SetText(L.REWARD)
    function p:Set(fresh)
        local have, vendor = ns.RealOwned(), ns.REAL_VENDOR
        local rows = {
            { kind = "text", size = 21, face = "title", top = 10, bottom = 5, text = "|T" .. ns.REAL_ICON .. ":22:22:0:0:64:64:5:59:5:59|t " .. L.REAL_HAVE:format(have) },
            { kind = "text", size = 13, text = L.REAL_INFO, bottom = 4 },
            { kind = "pair", a = { L.REAL_VENDOR, ns.PlaceName(vendor), ns.ZoneName(vendor.mapID) .. " " .. ns.FormatCoords(vendor),
                function() ns.LeadTo(vendor, ns.PlaceName(vendor), "vendor") end, vendor.display } },
            { kind = "group", text = L.REAL_DUNGEONS },
        }
        for _, d in ipairs(ns.Dungeons) do
            local got, total = ns.RealCount(d)
            if total > 0 then
                rows[#rows + 1] = { kind = "realplace", d = d, got = got, total = total }
            end
        end
        self.list:SetRows(rows, not fresh)
        local sheet = {}
        for _, r in ipairs(ns.RealRewardRows(self.class:Sync() or "all")) do
            if r.header then sheet[#sheet + 1] = { kind = "group", text = r.header }
            else sheet[#sheet + 1] = { kind = "reward", key = "r" .. r.id, id = r.id, cost = r.cost, have = have } end
        end
        self.sheet:SetRows(sheet, not fresh)
    end
    return p
end

ns.Pages.collection = { section = "collection", marks = function(s)
    local list = {}
    for i, cat in ipairs(CATS) do
        local have, total = ns.CollectibleProgress(cat[1])
        list[i] = { cat[1], L["COL_CAT_" .. cat[1]:upper()], cat[2], have .. "/" .. total }
    end
    list[#list + 1] = { "reals", L.TAB_REALS, "Currency", ns.RealOwned() }
    return list, s.tab or "mount"
end, pick = function(key) ns.Change({ tab = key, item = ns.NONE }) end, create = function(host)
    local page = { frame = CreateFrame("Frame", nil, host) }
    function page:Set(s, fresh)
        local reals = s.tab == "reals"
        if reals and not self.reals then self.reals = CreateReals(self.frame); self.reals.frame:SetAllPoints() end
        if not reals and not self.collect then self.collect = CreateCollect(self.frame); self.collect.frame:SetAllPoints() end
        if self.reals then self.reals.frame:SetShown(reals) end
        if self.collect then self.collect.frame:SetShown(not reals) end
        if reals then self.reals:Set(fresh) else self.collect:Set(s.tab or "mount", s, fresh) end
    end
    return page
end }

-- ------------------------------------------
-- Personaje
-- ------------------------------------------
-- Tus partidas: la lista a la izquierda y el detalle de una (o las estadísticas) a la derecha
local function CreateRuns(host)
    local p = { frame = CreateFrame("Frame", nil, host) }
    p.list, p.sheet = K.Split(p.frame, ROWS)
    function p:Set(s, fresh)
        local runs = ns.char.runLog
        local run = s.run and tContains(runs, s.run) and s.run or s.run == nil and runs[1] or nil
        local rows = {}
        if #runs > 0 then
            rows[1] = { kind = "thing", icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", title = L.RUN_STATS, sub = L.RUN_STATS_SUB, on = run == nil, open = function() ns.Change({ run = false }) end }
        else
            rows[1] = { kind = "text", size = 13, color = "dim", top = 14, text = L.RUN_NONE }
        end
        for _, r in ipairs(runs) do
            local d = ns.DungeonByKey[r.key]
            local killed, total = ns.RunBossCount(r, d)
            rows[#rows + 1] = { kind = "thing", key = r, art = d, title = d and ns.DungeonName(d) or r.key, on = r == run,
                sub = ns.RunDate(r) .. " · " .. ns.FormatRunTime(ns.RunDuration(r)) .. " · " .. L.N_OF_M:format(killed, total), open = function() ns.Change({ run = r }) end }
        end
        self.list:SetRows(rows, true)
        local d = run and ns.DungeonByKey[run.key]
        local sheet = {}
        if run then
            sheet[1] = { kind = "text", size = 21, face = "title", top = 10, bottom = 5, text = d and ns.DungeonName(d) or run.key }
            sheet[2] = { kind = "text", color = "dim", text = ns.RunDate(run) }
            local actions = { { L.RUN_DELETE, function() StaticPopup_Show("DUNGEONQUESTATLAS_DELETE_RUN", L.RUN_DELETE_CONFIRM, nil, run) end } }
            if not run.closed and ns.RunInside() then table.insert(actions, 1, { L.RUN_TRACK, ns.ShowRunTracker }) end
            if d then table.insert(actions, 1, { L.SEE_DUNGEON, function() ns.OpenDungeon(d) end }) end
            sheet[3] = { kind = "buttons", list = actions }
        elseif #runs > 0 then
            sheet[1] = { kind = "text", size = 21, face = "title", top = 10, bottom = 5, text = L.RUN_STATS }
        end
        for _, item in ipairs(run and ns.RunDetailRows(run) or #runs > 0 and ns.RunStatsRows() or {}) do
            if item.header then sheet[#sheet + 1] = { kind = "group", text = item.header }
            else
                local icon = item.itemID and C_Item.GetItemIconByID(item.itemID)
                sheet[#sheet + 1] = { kind = "fact", left = item.class and ns.ClassLabel(item.class, item.left) or item.left, right = item.right, dim = item.dim,
                    boss = item.boss, killed = item.killed, icon = icon, item = (item.boss or item.link) and item or nil }
            end
        end
        sheet[#sheet + 1] = { kind = "gap" }
        self.sheet:SetRows(sheet, not fresh)
    end
    return p
end

ns.Pages.character = { section = "character", marks = function(s)
    return { { "rep", L.TAB_REPUTATIONS, "Reputation2" }, { "pvp", L.TAB_PVP, "Honor_" .. K.Side() },
        { "runs", L.RUN_HISTORY, "Interface\\Icons\\INV_Misc_PocketWatch_01", #ns.char.runLog } }, s.tab or "rep"
end, create = function(host)
    local page = { frame = CreateFrame("Frame", nil, host), parts = {} }
    local CREATE = { rep = ns.CreateReputationsPage, pvp = ns.CreatePvPPage, runs = CreateRuns }
    function page:Set(s, fresh)
        local tab = s.tab or "rep"
        if not self.parts[tab] then
            self.parts[tab] = CREATE[tab](self.frame)
            self.parts[tab].frame:SetAllPoints()
        end
        for key, part in pairs(self.parts) do part.frame:SetShown(key == tab) end
        self.parts[tab]:Set(s, fresh)
    end
    return page
end }

-- ------------------------------------------
-- Ayuda
-- ------------------------------------------
local HELP = ns.NewKinds({
    sign = { h = 37, new = function(f)
        f.icon = f:CreateTexture(nil, "ARTWORK")
        f.icon:SetPoint("CENTER", f, "LEFT", 22, 0)
        f.text = K.Text(f, 13)
        f.text:SetPoint("LEFT", 48, 0)
        f.text:SetPoint("RIGHT")
        f.text:SetMaxLines(2)
        local line = K.Rule(f, 0.35)
        line:SetPoint("BOTTOMLEFT")
        line:SetPoint("BOTTOMRIGHT")
    end, set = function(f, r)
        if r.file then f.icon:SetTexture(r.file); f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else K.SetIcon(f.icon, r.icon, r.off) end
        f.icon:SetSize(r.w or 28, r.h or r.w or 28)
        f.text:SetText(r.text)
    end },
    want = { h = 33, gap = 5, button = true, new = function(f)
        K.RowSkin(f)
        f.go = K.Icon(f, "right", 20, 20)
        f.go:SetPoint("RIGHT", -8, 0)
        f.text = K.Line1(f, 13, "gold")
        f.text:SetPoint("LEFT", 13, 0)
        f.text:SetPoint("RIGHT", f.go, "LEFT", -6, 0)
        f:SetScript("OnClick", function(self) K.Page(); self.row.run() end)
    end, set = function(f, r) f.text:SetText(r.text) end },
})

ns.Pages.help = { section = "help", create = function(host)
    local page = { frame = CreateFrame("Frame", nil, host) }
    local left, right
    page.signs, page.wants, left, right = K.Split(page.frame, HELP)
    for parent, text in pairs({ [left] = L.HELP_SIGNS, [right] = L.HELP_WANT }) do
        local t = K.Line1(parent, 22, "head", "title")
        t:SetPoint("TOPLEFT", 6, -14)
        t:SetText(text)
    end
    page.signs:SetPoint("TOPLEFT", 4, -48)
    page.wants:SetPoint("TOPLEFT", 0, -48)
    page.wants:SetPoint("BOTTOMRIGHT", -2, 56)
    page.tour = K.Button(right, "main", L.HELP_TOUR, function() ns.StartTour() end)
    page.tour:SetPoint("BOTTOM", -4, 14)
    page.signs:SetRows({
        { kind = "sign", icon = "pick", text = L.HELP_SIGN_PICK },
        { kind = "sign", icon = "give", text = L.HELP_SIGN_READY },
        { kind = "sign", icon = "give", off = true, text = L.HELP_SIGN_LOG },
        { kind = "sign", icon = "chain_pick", w = 24, h = 24, text = L.HELP_SIGN_CHAIN },
        { kind = "sign", icon = "check", w = 22, h = 20, text = L.HELP_SIGN_DONE },
        { kind = "sign", icon = "lock", w = 21, h = 25, text = L.HELP_SIGN_LATER },
        { kind = "sign", icon = "door", text = L.HELP_SIGN_DOOR },
        { kind = "sign", icon = "raid", text = L.HELP_SIGN_RAID },
        { kind = "sign", icon = "star_on", w = 24, h = 22, text = L.HELP_SIGN_FAV },
        { kind = "sign", file = ns.REAL_ICON, w = 23, text = L.HELP_SIGN_REAL },
        { kind = "sign", icon = "legacy", w = 20, h = 29, text = L.HELP_SIGN_LEGACY },
    })
    local function To(p, tab) return function() ns.Go(p, { tab = tab }) end end
    page.wants:SetRows({
        { kind = "want", text = L.WANT_NOW, run = To("home") },
        { kind = "want", text = L.WANT_DUNGEONS, run = To("dungeons") },
        { kind = "want", text = L.WANT_TURN_IN, run = To("quests") },
        { kind = "want", text = L.WANT_UPGRADE, run = To("loot") },
        { kind = "want", text = L.WANT_CLASS, run = To("quests", "class") },
        { kind = "want", text = L.WANT_MAP, run = function() ns.ShowDungeonMap(ns.CurrentDungeon() or ns.DungeonByKey[ns.char.dungeon] or ns.Dungeons[1]) end },
        { kind = "want", text = L.WANT_REALS, run = To("collection", "reals") },
        { kind = "want", text = L.WANT_TIME, run = To("character", "runs") },
        { kind = "want", text = L.WANT_COMMANDS, run = To("options") },
    })
    function page:Set() end
    return page
end }
