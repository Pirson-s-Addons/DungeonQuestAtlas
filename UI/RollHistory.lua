local _, ns = ...
local L, K = ns.L, ns.Kit

-- ==========================================
-- VENTANA DEL HISTORIAL DE TIRADAS
-- ==========================================
-- Como el "Loot Rolls" del juego antiguo: cada objeto (el mas nuevo arriba) se despliega con
-- [+]/[-] y debajo va cada jugador con su eleccion (dado, moneda, desencantar o pasar), el
-- numero que saco y una marca en el que lo gano. Un aviso marca a quien pidio Necesidad sin
-- que le mejorase mientras a otro si (solo lo ves tu). Datos: Core/RollHistory.lua.
-- Se abre con /dqa rolls, con su tecla o con el logo de la placa de las tiradas.

local ICONS = {
    need = "Interface\\Buttons\\UI-GroupLoot-Dice-Up",
    greed = "Interface\\Buttons\\UI-GroupLoot-Coin-Up",
    disenchant = "Interface\\Buttons\\UI-GroupLoot-DE-Up",
    pass = "Interface\\Buttons\\UI-GroupLoot-Pass-Up",
}
local ORDER = { need = 1, greed = 2, disenchant = 3, pass = 4 }

local win, list
local expanded = {} -- [entrada] = true/false; sin tocar, solo la mas nueva abierta

local function IsOpen(e, i)
    if expanded[e] == nil then return i == 1 end
    return expanded[e]
end

local function SortedRolls(e)
    local rolls = {}
    for _, r in ipairs(e.rolls) do rolls[#rolls + 1] = r end
    table.sort(rolls, function(a, b)
        if (a.won or false) ~= (b.won or false) then return a.won == true end
        local oa, ob = ORDER[a.kind] or 5, ORDER[b.kind] or 5
        if oa ~= ob then return oa < ob end
        return (a.roll or 0) > (b.roll or 0)
    end)
    return rolls
end

local function Rows()
    local rows = {}
    for i, e in ipairs(ns.char and ns.char.rollHistory or {}) do
        rows[#rows + 1] = { kind = "entry", entry = e, open = IsOpen(e, i) }
        if IsOpen(e, i) then
            for _, r in ipairs(SortedRolls(e)) do rows[#rows + 1] = { kind = "roll", roll = r, entry = e } end
            if e.allPassed then rows[#rows + 1] = { kind = "text", x = 71, top = 3, color = "dim", text = L.ROLL_ALL_PASSED } end
        end
    end
    if #rows == 0 then rows[1] = { kind = "text", color = "dim", top = 12, text = L.ROLLS_NONE } end
    return rows
end

local KINDS = ns.NewKinds({
    entry = { h = 42, gap = K.GAP, button = true, new = function(f)
        K.RowSkin(f)
        f.fold = f:CreateTexture(nil, "ARTWORK")
        f.fold:SetSize(16, 16)
        f.fold:SetPoint("LEFT", 9, 0)
        f.icon = K.ItemIcon(f, 32)
        f.icon:SetPoint("LEFT", 31, 0)
        f.time = K.Line1(f, 12, "soft")
        f.time:SetPoint("RIGHT", -12, 0)
        f.name = K.Line1(f, 13, "white")
        f.name:SetPoint("LEFT", 71, 0)
        f.name:SetPoint("RIGHT", f.time, "LEFT", -10, 0)
        f:SetScript("OnClick", function(self)
            local e = self.row.entry
            if IsModifiedClick("CHATLINK") and e.link then
                local insert = ChatFrameUtil and ChatFrameUtil.InsertLink or ChatEdit_InsertLink
                return insert and insert(e.link)
            end
            K.Click()
            expanded[e] = not self.row.open
            ns.RefreshRollHistory()
        end)
        K.Hook(f, "OnEnter", function(self)
            local e = self.row.entry
            if not e.link or (ns.BROKEN_TOOLTIP and ns.BROKEN_TOOLTIP[e.id]) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink(e.link)
            local helped = {}
            for name, pct in pairs(e.up or {}) do
                if pct then helped[#helped + 1] = ("%s (+%d%%)"):format(name, pct) end
            end
            if #helped > 0 then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine("|T" .. ns.LOGO .. ":14:14|t " .. L.UP_HEADER, 0.84, 0.59, 1)
                GameTooltip:AddLine(table.concat(helped, ", "), 0.2, 1, 0.2, true)
            end
            GameTooltip:Show()
        end)
        K.Hook(f, "OnLeave", GameTooltip_Hide)
    end, set = function(f, r)
        local e, name, _, quality = r.entry, C_Item.GetItemInfo(r.entry.id)
        f.fold:SetTexture(r.open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
        f.icon:Set(C_Item.GetItemIconByID(e.id) or 134400, quality)
        f.time:SetText(date("%H:%M", e.at))
        f.name:SetText(name or e.link and e.link:match("%[(.-)%]") or L.LOADING)
        f.name:SetTextColor(K.C(K.Quality(quality, true)))
    end },
    -- Un jugador: dado, moneda, desencantar o pasar, su número y el visto del que lo ganó
    roll = { h = 28, gap = 5, button = true, new = function(f)
        K.RowSkin(f)
        f.check = K.Icon(f, "check", 17, 16)
        f.check:SetPoint("LEFT", 48, 0)
        f.number = K.Line1(f, 14, "white")
        f.number:SetPoint("RIGHT", -12, 0)
        f.number:SetWidth(34)
        f.number:SetJustifyH("RIGHT")
        f.what = f:CreateTexture(nil, "ARTWORK")
        f.what:SetSize(20, 20)
        f.what:SetPoint("RIGHT", f.number, "LEFT", -6, 0)
        f.warn = K.Icon(f, "warn", 11, 18)
        f.warn:SetPoint("RIGHT", f.what, "LEFT", -6, 0)
        f.name = K.Line1(f, 13, "gold")
        f.name:SetPoint("LEFT", 71, 0)
        f.name:SetPoint("RIGHT", f.warn, "LEFT", -6, 0)
        K.Hook(f, "OnEnter", function(self)
            local r = self.row
            local others = r.roll.kind == "need" and ns.NeedWithoutUpgrade(r.entry.up, r.roll.who)
            if not others then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(r.roll.who, 1, 0.82, 0)
            GameTooltip:AddLine(L.UP_NEED_NOT_UPGRADE:format(others), 1, 1, 1, true)
            GameTooltip:Show()
        end)
        K.Hook(f, "OnLeave", GameTooltip_Hide)
    end, set = function(f, row)
        local r = row.roll
        f.check:SetShown(r.won == true)
        f.name:SetText(ns.ClassLabel(r.class, r.who, true))
        f.number:SetText(r.roll or "")
        f.what:SetShown(r.kind ~= nil)
        if r.kind then f.what:SetTexture(ICONS[r.kind]) end
        f.warn:SetShown(r.kind == "need" and ns.NeedWithoutUpgrade(row.entry.up, r.who) ~= nil)
    end },
})

local function Create()
    local root
    win, root = K.Window("DungeonQuestAtlasRollHistory", 400, 480, L.ROLLS_TITLE)
    win:ClearAllPoints()
    win:SetPoint("RIGHT", -260, 40)
    K.Sheet(root)
    list = K.List(root, KINDS)
    list:SetPoint("TOPLEFT", 16, -38)
    list:SetPoint("BOTTOMRIGHT", -8, 16)
end

function ns.RefreshRollHistory()
    if win and win:IsShown() then list:SetRows(Rows(), true) end
end

-- Desde el botón de una tirada: abierta (sin cerrarla si ya lo estaba) y con ese objeto desplegado; se rellena sola
-- mientras cada uno tira
function ns.ShowRollHistory(rollID)
    if not win or win.stale then Create() end
    for _, e in ipairs(ns.char and ns.char.rollHistory or {}) do
        if rollID and e.rollID == rollID then expanded[e] = true end
    end
    if ns.SyncLootHistory then ns.SyncLootHistory() end
    win:Show()
    ns.RefreshRollHistory()
end

function ns.ToggleRollHistory()
    if win and win:IsShown() then return win:Hide() end
    ns.ShowRollHistory()
end
