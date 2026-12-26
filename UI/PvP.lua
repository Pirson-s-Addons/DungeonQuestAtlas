local _, ns = ...
local L, K = ns.L, ns.Kit
local unpack = unpack or table.unpack

-- ==========================================
-- PERSONAJE > JcJ
-- ==========================================
-- A la izquierda, Honor y rangos y los cuatro campos de batalla; a la derecha, el elegido. Honor: tu rango, los conjuntos
-- Premier (raro de nivel 55 y su mejora épica de 60, con su coste al pasar el ratón), lo que da cada rango y las armas
-- de rango 14. Campo de batalla: tu reputación, su intendente y las recompensas de cada nivel, cada objeto en la versión
-- del tuyo y con todos sus niveles al lado. Facción: el selector de arriba (Ambas, las dos, la tuya primero).
-- Datos: Data/PvP.lua.

local HONOR = "HONOR"
local PVP_RANK_FACTION = 2800 -- la "facción" del rango de honor (Camelot/PVPRankFrame.lua)

local function PlayerFaction()
    local f = UnitFactionGroup("player")
    return (f == "Alliance" or f == "Horde") and f or "Alliance"
end

-- Las facciones de las listas: la del selector o, con Ambas, las dos (la tuya primero)
local function Sides()
    local f = ns.FactionFilter and ns.FactionFilter()
    if f then return { f } end
    local mine = PlayerFaction()
    return { mine, mine == "Alliance" and "Horde" or "Alliance" }
end

local function Level() return UnitLevel("player") or 1 end

function ns.PvPName(bg)
    if bg.key == HONOR then return L.PVP_HONOR end
    local ok, info = pcall(function() return C_Map.GetMapInfo(bg.uiMap) end)
    return ok and info and info.name and info.name ~= "" and info.name or bg.name
end

-- La version de tu nivel: la de mas nivel que ya puedes llevar (o la primera).
-- row: { itemID, nivel, itemID, nivel, ... }. Devuelve itemID, nivel e indice.
function ns.PvPVersion(row, level)
    local pick = 1
    for i = 3, #row, 2 do if row[i + 1] <= level then pick = i end end
    return row[pick], row[pick + 1], pick
end

-- "18 28 38 48 58": apagados los que ya pasaste, verde el tuyo, rojo los que aún no
function ns.PvPLevelsText(row, level)
    local _, _, pick = ns.PvPVersion(row, level)
    local parts = {}
    for i = 1, #row, 2 do
        local lv = row[i + 1]
        if lv > 0 then parts[#parts + 1] = K.X(lv > level and "bad" or i == pick and "good" or "Q0", lv) end
    end
    return table.concat(parts, " ")
end

local function Standing(n) return _G["FACTION_STANDING_LABEL" .. n] or tostring(n) end

-- Tu rango de honor: nivel, puntos y los que pide el siguiente
function ns.PvPRank()
    local ok, info = pcall(function() return C_MajorFactions.GetMajorFactionProgressionInfo(PVP_RANK_FACTION) end)
    if ok and type(info) == "table" then
        return info.renownLevel or 0, info.renownReputationEarned, info.renownLevelThreshold
    end
    return 0
end

-- "Rango 3: Sargento" con los textos del juego (como la pestana JcJ del personaje)
function ns.PvPRankTitle(rank, faction)
    if not rank or rank <= 0 then return PVP_RANK_0_NAME or "-" end
    local base = Enum and Enum.PvPRanks and Enum.PvPRanks.Rank_1
    local ok, title = pcall(function()
        return GetText("PVP_RANK_" .. (base + rank - 1) .. "_" .. (faction == "Alliance" and 1 or 0), UnitSex("player"))
    end)
    if ok and type(title) == "string" and title ~= "" and not title:find("^PVP_RANK_") then
        local okF, text = pcall(string.format, PVP_RANK_NUMBER_AND_TITLE or "%d: %s", rank, title)
        if okF then return text end
    end
    return (RANK or "Rank") .. " " .. rank
end

local function Number(n) return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end

local function ItemText(id)
    local info = ns.ItemInfo(id)
    return "|T" .. (info.icon or 134400) .. ":14:14|t " .. (info.name or ("#" .. id))
end

local function Cost(honor, mark, marks)
    local parts = {}
    if honor and honor > 0 then parts[#parts + 1] = Number(honor) .. " " .. (_G.HONOR or "Honor") end
    if mark then parts[#parts + 1] = marks .. " " .. ItemText(mark) end
    if #parts == 0 then return nil end
    return L.PVP_COST:format(table.concat(parts, " + "))
end

-- ------------------------------------------
-- La página
-- ------------------------------------------
-- Con las dos facciones, cada cabecera lleva el emblema de la suya
local function Head(rows, text, side, sides, count)
    rows[#rows + 1] = { kind = "shead", text = #sides > 1 and ns.FactionMarkup(side, 20) .. " " .. text or text, count = count }
end

-- El intendente, con su sitio: pulsarlo lleva hasta él
local function Vendor(rows, v)
    if v then rows[#rows + 1] = ns.VendorRow(v) end
end

local function Icons(rows, list) -- { itemID, honor, marca, marcas }
    local row = { kind = "icons", items = {}, tips = {} }
    for i, e in ipairs(list) do row.items[i], row.tips[i] = e[1], Cost(e[2], e[3], e[4]) end
    rows[#rows + 1] = row
end

local function HonorRows(sides, class)
    local H, rank, points, next = ns.PvP.honor, ns.PvPRank()
    local rows = {
        { kind = "bar", value = next and next > 0 and (points or 0) / next or 0, color = "gold",
            text = ns.PvPRankTitle(rank, sides[1]) .. (points and next and next > 0 and "  " .. K.X("soft", L.N_OF_M:format(points, next)) or "") },
    }
    Vendor(rows, H.vendors[sides[1]])
    for _, side in ipairs(sides) do
        Head(rows, L.PVP_SETS, side, sides)
        for _, cl in ipairs(class and { class } or ns.LOOT_CLASSES) do
            for _, set in ipairs(H.sets[side][cl] or {}) do
                local rare = { kind = "set", title = set[1], sub = ns.ClassLabel(cl) .. " · " .. L.COL_LEVEL:format(55), items = {}, tips = {}, click = ns.Nothing }
                local epic = { kind = "set", title = set[1], sub = ns.ClassLabel(cl) .. " · " .. L.COL_LEVEL:format(60), items = {}, tips = {}, click = ns.Nothing }
                for i = 2, #set do
                    local slot, r, e = set[i][1], set[i][2], set[i][3]
                    local price, seal = H.slotCost[slot], H.seals[slot]
                    rare.items[i - 1], rare.tips[i - 1] = r, price and Cost(unpack(price)) or nil
                    epic.items[i - 1] = e
                    epic.tips[i - 1] = (seal and L.PVP_UPGRADE:format(ItemText(seal[1]), seal[2], Number(seal[3])) .. "\n" or "") .. L.PVP_UPGRADE_FROM:format(ItemText(r))
                end
                rows[#rows + 1], rows[#rows + 2] = rare, epic
            end
        end
    end
    for _, side in ipairs(sides) do
        Head(rows, L.PVP_RANK_REWARDS, side, sides)
        local ranks = {}
        for r in pairs(H.ranks[side]) do ranks[#ranks + 1] = r end
        table.sort(ranks)
        for _, r in ipairs(ranks) do
            rows[#rows + 1] = { kind = "text", color = r <= rank and "green" or "text", text = ns.PvPRankTitle(r, side) }
            Icons(rows, H.ranks[side][r])
        end
    end
    for _, side in ipairs(sides) do
        Head(rows, L.PVP_WEAPONS, side, sides)
        Icons(rows, H.weapons[side])
    end
    rows[#rows + 1] = { kind = "gap" }
    return rows
end

local function BattlegroundRows(bg, sides)
    local rows = { { kind = "text", size = 21, face = "title", top = 10, bottom = 5, text = ns.PvPName(bg) },
        { kind = "text", color = "dim", bottom = 8, text = LEVEL .. " " .. bg.levels .. " · " .. bg.size } }
    for _, side in ipairs(sides) do
        local t = bg[side]
        local s = ns.FactionStanding(t.faction)
        if s then
            rows[#rows + 1] = { kind = "bar", value = s.max > 0 and s.value / s.max or 1, color = s.reaction >= 5 and "good" or "gold",
                text = s.name .. ": " .. Standing(s.reaction) .. (s.max > 0 and "  " .. K.X("soft", L.N_OF_M:format(s.value, s.max)) or "") }
        end
        Vendor(rows, t.vendor)
        local function Rewards(list)
            for _, r in ipairs(list) do
                local id = ns.PvPVersion(r, Level())
                rows[#rows + 1] = { kind = "loot", key = side .. id, id = id, extra = ns.PvPLevelsText(r, Level()), gain = ns.UpgradeGain(id) }
            end
        end
        for n = 5, 8 do
            if t[n] then
                Head(rows, Standing(n), side, sides, s and s.reaction >= n and K.Mark("check", 16, 15) or nil)
                Rewards(t[n])
            end
        end
        if t.supplies then
            Head(rows, L.PVP_SUPPLIES, side, sides)
            Rewards(t.supplies)
        end
    end
    rows[#rows + 1] = { kind = "gap" }
    return rows
end

function ns.CreatePvPPage(host)
    local p = { frame = CreateFrame("Frame", nil, host) }
    local right
    p.list, p.sheet, p.left, right = K.Split(p.frame, ns.Kinds)
    p.class = ns.ClassDropdown(right, "pvpClass")
    p.class:SetPoint("TOPRIGHT", -8, -10)
    p.title = K.Line1(right, 22, "text", "title")
    p.title:SetPoint("TOPLEFT", 0, -13)
    p.title:SetPoint("RIGHT", p.class, "LEFT", -8, 0)
    p.title:SetText(L.PVP_HONOR)
    function p:Set(s, fresh)
        local key, sides, chosen, class = s.bg or HONOR, Sides(), nil, self.class:Sync()
        self.class:SetShown(key == HONOR)
        self.title:SetShown(key == HONOR)
        self.sheet:SetPoint("TOPLEFT", 0, key == HONOR and -46 or -4)
        local function Row(k, r)
            r.kind, r.key, r.on, r.open = "thing", k, k == key, function() ns.Change({ bg = k }) end
            return r
        end
        local rows = { Row(HONOR, { atlas = ns.FACTION_CREST[sides[1]], title = L.PVP_HONOR, sub = ns.PvPRankTitle(ns.PvPRank(), sides[1]) }) }
        for _, bg in ipairs(ns.PvP.battlegrounds) do
            if bg.key == key then chosen = bg end
            rows[#rows + 1] = Row(bg.key, { icon = bg.art, coords = { 0.3, 0.7, 0.25, 0.75 }, title = ns.PvPName(bg), sub = LEVEL .. " " .. bg.levels .. " · " .. bg.size })
        end
        self.list:SetRows(rows, true)
        self.sheet:SetRows(chosen and BattlegroundRows(chosen, sides) or HonorRows(sides, class), not fresh)
    end
    return p
end

-- "WSG", "AB", "DI", "AV" o "HONOR"
function ns.ShowPvP(key) ns.Go("character", { tab = "pvp", bg = key }) end
