local _, ns = ...
local L = ns.L

-- ==========================================
-- SECCION: REPUTACIONES
-- ==========================================
-- Todas las reputaciones de Forever (Data/Reputations.lua) en tarjetas, por grupo
-- (nuevas, ciudades, cartel, bandas, JcJ, mundo), con las favoritas arriba. Filtro:
-- que mostrar (en curso, descubiertas, todas), grupos ocultos y faccion; tambien el
-- buscador. Al pulsar una tarjeta, su ficha: nivel, intendente, recompensas por nivel
-- y las misiones que la suben (una fila por cadena, que se despliega al pulsarla), con las
-- cuentas y los reinicios diario y semanal.
-- Pestana de abajo de la ventana (contrato de seccion: SECTIONS en UI/MainFrame.lua).

local LOCK = "QuestSharing-QuestLog-Padlock"
local ICON = "Interface\\Icons\\Achievement_Reputation_01"
local CARD_H, GAP = 84, 10
local MAX_QUESTS = 40 -- filas de misiones en la ficha (las ciudades tienen cientos)
local GOLD = { 0.32, 0.22, 0.04 }
local STONE = { 0.13, 0.12, 0.11 }
-- Piezas de la tarjeta de renombre de Retail (Blizzard_Journeys.xml, rama forever:
-- RenownCardButtonTemplate). Ese fichero solo carga en mainline, asi que se
-- comprueba que el atlas este; si no, caja oscura y el aro del minimapa.
local CARD_ATLAS, RING_ATLAS = "ui-journeys-renown-button", "ui-journeys-renown-radial-bar"
local ICON_SIZE = 40
-- Grupos, en el orden de la lista (f.group en Data/Reputations.lua)
local GROUPS = { "new", "cities", "goblin", "raid", "pvp", "world" }
local GROUP_LABEL = { new = "REP_GROUP_NEW", cities = "REP_GROUP_CITIES", goblin = "REP_GROUP_GOBLIN",
    raid = "REP_GROUP_RAID", pvp = "REP_GROUP_PVP", world = "REP_GROUP_WORLD" }
-- Orden de las misiones en la ficha: lo que puedes hacer ya, primero
local STATUS_RANK = { READY = 1, IN_LOG = 2, AVAILABLE = 3, BLOCKED = 4, COMPLETED = 5 }

local function HasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) and true or false
end

-- Icono de la faccion: el primero de f.icons que tenga el cliente (SetTexture da
-- false si el fichero no existe); si ninguno, el generico de reputacion
local function SetFactionIcon(texture, f)
    for _, name in ipairs(f.icons or {}) do
        if texture:SetTexture("Interface\\Icons\\" .. name) ~= false then return end
    end
    texture:SetTexture(ICON)
end

-- Filtro, por personaje: show = "active" (las que llevas en curso), "known" (las que
-- tienes) o "all"; hidden[grupo] = true oculta ese grupo. La faccion, el selector compartido.
local function Filter()
    ns.char.repFilter = ns.char.repFilter or { show = "known", hidden = {} }
    local flt = ns.char.repFilter
    flt.hidden = flt.hidden or {}
    return flt
end

-- Reputacion en curso: la tienes, le falta para el siguiente nivel y ya has hecho algo
local function InProgress(s)
    return s and s.max > 0 and (s.value > 0 or (s.reaction or 0) > 4)
end

function ns.IsFavoriteFaction(id)
    return ns.db ~= nil and ns.db.favoriteFactions[id] == true
end

-- Si una faccion pasa el filtro y el buscador (locked: sin descubrir o de la otra faccion)
function ns.ReputationVisible(f, locked)
    local flt = Filter()
    if flt.hidden[f.group] then return false end
    local faction = ns.FactionFilter and ns.FactionFilter()
    if faction and f.side and f.side ~= faction then return false end
    local search = (ns.GetSearch and ns.GetSearch() or ""):lower()
    if search ~= "" then
        local s = ns.FactionStanding(f.id)
        local name = (s and s.name or f.name):lower()
        if not (name:find(search, 1, true) or f.name:lower():find(search, 1, true)) then return false end
    end
    if flt.show == "known" then return not locked end
    if flt.show == "active" then return not locked and InProgress(ns.FactionStanding(f.id)) and true or false end
    return true
end

-- Lo que el juego sabe de una faccion: nombre, nivel (reaction 1-8) y progreso
-- dentro del nivel. nil si no la conoce (sin descubrir). Retail 11+ tiene
-- C_Reputation.GetFactionDataByID; los clientes antiguos, GetFactionInfoByID.
function ns.FactionStanding(id)
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, data = pcall(C_Reputation.GetFactionDataByID, id)
        if ok and type(data) == "table" and data.name and data.name ~= "" then
            return { name = data.name, reaction = data.reaction,
                value = (data.currentStanding or 0) - (data.currentReactionThreshold or 0),
                max = (data.nextReactionThreshold or 0) - (data.currentReactionThreshold or 0) }
        end
    end
    if GetFactionInfoByID then
        local ok, name, _, reaction, barMin, barMax, barValue = pcall(GetFactionInfoByID, id)
        if ok and name and name ~= "" then
            return { name = name, reaction = reaction, value = (barValue or 0) - (barMin or 0),
                max = (barMax or 0) - (barMin or 0) }
        end
    end
end

-- "Amistoso  1200/6000  4800 para Honorable"
local function StandingText(s)
    local text = _G["FACTION_STANDING_LABEL" .. (s.reaction or 0)] or ""
    if s.max > 0 then
        text = text .. "  |cffffffff" .. s.value .. "/" .. s.max .. "|r"
        local nextLabel = _G["FACTION_STANDING_LABEL" .. ((s.reaction or 0) + 1)]
        if nextLabel then text = text .. "  |cffa0a0a0" .. L.TRIP_REP_LEFT:format(s.max - s.value, nextLabel) .. "|r" end
    end
    return text
end

-- Faccion con ficha (intendente, recompensas o misiones): su tarjeta se puede pulsar
local function HasDetail(f)
    return f.vendor or f.items or f.quests
end

local function CreateCard(parent)
    local card = ns.CreateDarkBox(parent, 14)
    card:SetHeight(CARD_H)
    -- Fondo de piedra de Retail si el cliente lo trae (la caja oscura queda, invisible)
    if HasAtlas(CARD_ATLAS) then
        card.art = card:CreateTexture(nil, "BORDER")
        card.art:SetAllPoints()
        card.art:SetAtlas(CARD_ATLAS)
    end
    -- Icono redondo con su aro: el de Retail o el del minimapa (medidas de LibDBIcon:
    -- aro de 53 con el hueco de 20 en 7,-5, escaladas al icono)
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(ICON_SIZE, ICON_SIZE)
    card.icon:SetPoint("LEFT", 22, 0)
    card.icon:SetTexture(ICON)
    local mask = card:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(card.icon)
    card.icon:AddMaskTexture(mask)
    local ring = card:CreateTexture(nil, "OVERLAY")
    if HasAtlas(RING_ATLAS) then
        ring:SetAtlas(RING_ATLAS)
        ring:SetSize(ICON_SIZE * 1.5, ICON_SIZE * 1.5)
        ring:SetPoint("CENTER", card.icon)
    else
        local k = ICON_SIZE / 20
        ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        ring:SetSize(53 * k, 53 * k)
        ring:SetPoint("TOPLEFT", card.icon, -7 * k, 5 * k)
    end
    card.ring = ring
    -- Emblema de la Alianza o de la Horda (las de las dos, sin emblema)
    card.side = card:CreateTexture(nil, "OVERLAY")
    card.side:SetSize(22, 22)
    card.name = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    card.name:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 18, -2)
    card.name:SetPoint("RIGHT", -86, 0)
    card.name:SetJustifyH("LEFT")
    card.name:SetWordWrap(false)
    card.standing = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    card.standing:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -5)
    card.bar = CreateFrame("StatusBar", nil, card)
    card.bar:SetPoint("BOTTOMLEFT", card.icon, "BOTTOMRIGHT", 18, -2)
    card.bar:SetPoint("RIGHT", -22, 0)
    card.bar:SetHeight(5)
    card.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    card.bar:SetStatusBarColor(1, 0.75, 0.1)
    local barBg = card.bar:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints()
    barBg:SetColorTexture(0, 0, 0, 0.6)
    card.lock = card:CreateTexture(nil, "OVERLAY")
    card.lock:SetSize(20, 20)
    card.lock:SetPoint("TOPRIGHT", -14, -12)
    card.lock:SetAtlas(LOCK)
    card.side:SetPoint("TOPRIGHT", -38, -11)
    -- Estrella de favorita: apagada si no lo es; un clic la cambia
    card.fav = CreateFrame("Button", nil, card)
    card.fav:SetSize(22, 22)
    card.fav:SetPoint("TOPRIGHT", -62, -10)
    card.fav.star = ns.CreateFavoriteStar(card.fav, card.fav)
    card.fav.star:ClearAllPoints()
    card.fav.star:SetAllPoints()
    card.fav.star:Show()
    card.fav:SetScript("OnClick", function(self)
        local id = self:GetParent().faction.id
        ns.db.favoriteFactions[id] = not ns.IsFavoriteFaction(id) or nil
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
        ns.RefreshUI()
    end)
    card.fav:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.REP_FAVORITE_TIP, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    card.fav:SetScript("OnLeave", GameTooltip_Hide)
    card:EnableMouse(true)
    card:SetScript("OnEnter", function(self)
        local f = self.faction
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(self.name:GetText(), 1, 0.82, 0)
        if f.side then
            GameTooltip:AddLine(ns.FactionMarkup(f.side) .. " " .. L[f.side == "Alliance" and "FACTION_ALLIANCE" or "FACTION_HORDE"], 1, 1, 1)
        end
        if f.zone then GameTooltip:AddLine(L.JOURNEY_ZONE:format(f.mapID and ns.ZoneName(f.mapID) or f.zone), 1, 1, 1) end
        local raid
        for _, r in ipairs(ns.Raids or {}) do if r.key == f.raid then raid = r end end
        if raid then GameTooltip:AddLine(L.JOURNEY_LINKED_RAID:format(ns.DungeonName(raid)), 1, 1, 1) end
        local d = f.dungeon and ns.DungeonByKey[f.dungeon]
        if d then GameTooltip:AddLine(L.JOURNEY_LINKED_DUNGEON:format(ns.DungeonName(d)), 1, 1, 1) end
        if f.pvp then GameTooltip:AddLine(L.JOURNEY_PVP, 1, 1, 1) end
        if f.rewards then GameTooltip:AddLine(L.JOURNEY_REWARDS:format(f.rewards), 0.8, 0.8, 0.8) end
        if self:GetParent().section and HasDetail(f) then GameTooltip:AddLine(L.CLICK_DETAILS, 0.4, 0.8, 1) end
        GameTooltip:Show()
    end)
    card:SetScript("OnLeave", GameTooltip_Hide)
    card:SetScript("OnMouseUp", function(self)
        local sec = self:GetParent().section -- la tarjeta de la propia ficha no abre nada
        if not (sec and HasDetail(self.faction)) then return end
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN) end
        sec:OpenFaction(self.faction.id)
    end)
    return card
end

-- Rellena una tarjeta; devuelve true si esta bloqueada (sin descubrir o de la otra faccion)
local function UpdateCard(card, f)
    card.faction = f
    local s = ns.FactionStanding(f.id)
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    local locked = not s or (f.side and f.side ~= mine)
    local c = locked and STONE or GOLD
    if card.art then
        card:SetBackdropColor(0, 0, 0, 0)
        card:SetBackdropBorderColor(0, 0, 0, 0)
        card.art:SetDesaturated(locked)
        local v = locked and 0.55 or 1
        card.art:SetVertexColor(v, v, v)
    else
        card:SetBackdropColor(c[1], c[2], c[3], 0.95)
        card:SetBackdropBorderColor(locked and 0.4 or 0.75, locked and 0.38 or 0.6, locked and 0.35 or 0.3)
    end
    SetFactionIcon(card.icon, f)
    card.icon:SetDesaturated(locked)
    card.ring:SetDesaturated(locked)
    card.lock:SetShown(locked)
    local fav = ns.IsFavoriteFaction(f.id)
    card.fav.star:SetDesaturated(not fav)
    card.fav.star:SetAlpha(fav and 1 or 0.35)
    local atlas = f.side and ns.FACTION_ATLAS[f.side]
    if atlas then card.side:SetAtlas(atlas) end
    card.side:SetShown(atlas ~= nil)
    card.name:SetText(s and s.name or f.name)
    card.name:SetTextColor(locked and 0.75 or 1, locked and 0.75 or 1, locked and 0.75 or 1)
    if locked then
        card.standing:SetText(L.JOURNEY_LOCKED)
        card.bar:Hide()
        return true
    end
    card.standing:SetText(StandingText(s))
    card.bar:SetShown(s.max > 0)
    card.bar:SetMinMaxValues(0, math.max(1, s.max))
    card.bar:SetValue(s.value)
    return false
end

-- ------------------------------------------
-- Misiones de la ficha
-- ------------------------------------------
-- Cada una: { questID, reputacion, nivel, lado, repetible } (Data/Reputations.lua)

-- Segundos hasta el reinicio diario o semanal del juego (nil si el cliente no lo da)
local function ResetIn(fn)
    local api = C_DateAndTime and C_DateAndTime[fn]
    if not api then return nil end
    local ok, left = pcall(api)
    left = ok and tonumber(ns.PlainText(left)) or nil
    return left and left > 0 and left or nil
end

-- Mision de una ficha que puede hacer tu faccion (q[4]: "A", "H" o false)
local function ForMySide(q)
    local side = UnitFactionGroup and UnitFactionGroup("player")
    return not q[4] or (q[4] == "A") == (side == "Alliance")
end

-- Estado de una mision de la ficha; las repetibles nunca quedan hechas
local function RepQuestStatus(q)
    local status, reason = ns.QuestStatus(q[1])
    if q[5] and status == ns.STATUS_COMPLETED then status = ns.STATUS_AVAILABLE end
    return status, reason
end

-- Fila de una mision: estado, nombre, nivel, cuanta da, si es repetible (y cuantas
-- entregas faltan para el siguiente nivel: need/nextLabel), si es diaria o semanal
-- (lo apunta Core/Core.lua al cogerla) y donde empieza. Los pasos de una cadena desplegada
-- (step) van numerados; los que no dan reputacion, sin cuanta
local function RepQuestEntry(q, need, nextLabel, chain, step)
    local id, amount = q[1], q[2]
    local status, reason = RepQuestStatus(q)
    local known = ns.Quests[id] ~= nil
    local place = known and ns.QuestPlaces(id, "starts")[1]
    local detail = amount and "|cff66ccff+" .. amount .. "|r" or ""
    local freq = ns.db.questFrequency and ns.db.questFrequency[id]
    if q[5] then
        detail = detail .. "  " .. L.REP_REPEATABLE
        if need and need > 0 and nextLabel then detail = detail .. "  " .. L.REP_TURN_INS:format(math.ceil(need / amount), nextLabel) end
    elseif freq == 1 or freq == 2 then
        local left = ResetIn(freq == 1 and "GetSecondsUntilDailyReset" or "GetSecondsUntilWeeklyReset")
        detail = detail .. "  " .. (freq == 1 and L.REP_DAILY or L.REP_WEEKLY)
            .. (left and ("  |cffa0a0a0" .. L.REP_RESETS_IN:format(ns.FormatCountdown(left)) .. "|r") or "")
    end
    if reason then detail = detail .. "  " .. reason end
    local title = ns.QuestTitle(id)
    if step then
        title = ns.IsBreadcrumb(id) and title .. " (" .. L.BREADCRUMB_TAG .. ")"
            or chain.number[id] and chain.number[id] .. ". " .. title or title
    end
    if q[3] and q[3] > 0 then title = ("%s  |c%s%d|r"):format(title, ns.LevelColor(q[3], q[3], UnitLevel("player")), q[3]) end
    return { mark = ns.StatusMarkup(status, 18), title = title, detail = detail:match("^%s*(.*)$"),
        place = status == ns.STATUS_AVAILABLE and place or nil, dungeon = known and ns.QuestDungeon(id) or nil,
        kind = "start", button = L.MARK_START,
        open = function() if known then ns.OpenJourneyQuest(id) end end }
end

-- Misiones de la ficha para tu faccion, en orden: lo que puedes hacer ya (listas,
-- en el registro, disponibles), luego las bloqueadas y al final las hechas; por nivel
function ns.RepQuests(f)
    local list, rank = {}, {}
    for _, q in ipairs(f.quests or {}) do
        if ForMySide(q) then
            list[#list + 1] = q
            rank[q] = STATUS_RANK[RepQuestStatus(q)] or 4
        end
    end
    table.sort(list, function(a, b)
        if rank[a] ~= rank[b] then return rank[a] < rank[b] end
        if (a[3] or 0) ~= (b[3] or 0) then return (a[3] or 0) < (b[3] or 0) end
        return a[1] < b[1]
    end)
    return list
end

-- Cuentas de la ficha: misiones de una vez que te quedan y cuanta reputacion dan
function ns.RepQuestsLeft(f)
    local left, amount = 0, 0
    for _, q in ipairs(f.quests or {}) do
        if ForMySide(q) and not q[5] and not ns.IsQuestDone(q[1]) then left, amount = left + 1, amount + q[2] end
    end
    return left, amount
end

-- ------------------------------------------
-- Seccion
-- ------------------------------------------

function ns.CreateReputationsSection(parent)
    local section = { search = true }
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetAllPoints()
    section.frame = frame
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.07, 0.06, 0.05, 1)

    -- Lista: favoritas y grupos, en su marco (con una ficha abierta se esconde)
    local listFrame = CreateFrame("Frame", nil, frame)
    listFrame:SetAllPoints()
    local scroll = ns.CreateScrollFrame(listFrame)
    scroll:SetPoint("TOPLEFT", 16, -12)
    scroll:SetPoint("BOTTOMRIGHT", -28, 10)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    content.section = section -- las tarjetas abren su ficha

    local title = ns.JourneyHeader(content, L.TAB_REPUTATIONS)
    title:SetPoint("TOPLEFT", 4, -4)
    local favHead = ns.JourneySubHeader(content, L.REP_FAVORITES)
    local heads = {}
    for _, g in ipairs(GROUPS) do heads[g] = ns.JourneySubHeader(content, L[GROUP_LABEL[g]]) end
    local cards = {}
    for i in ipairs(ns.Reputations) do cards[i] = CreateCard(content) end
    local none = content:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    none:SetText(L.JOURNEY_NONE)

    -- Filtro arriba a la derecha (como "Temporada actual" en Retail): que mostrar y,
    -- debajo, casillas por grupo. Se guarda por personaje.
    local SHOW = { { "active", L.TRIP_SHOW_ACTIVE }, { "known", L.JOURNEY_SHOW_KNOWN }, { "all", L.JOURNEY_SHOW_ALL } }
    local filter = CreateFrame("DropdownButton", nil, content, "WowStyle1DropdownTemplate")
    filter:SetWidth(190)
    filter:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, -2)
    local function FilterLabel()
        local flt = Filter()
        for _, o in ipairs(SHOW) do if o[1] == flt.show then return o[2] end end
        return SHOW[1][2]
    end
    local function Changed()
        if filter.OverrideText then filter:OverrideText(FilterLabel()) end
        section:Refresh()
    end
    if filter.SetupMenu then
        filter:SetupMenu(function(_, root)
            for _, o in ipairs(SHOW) do
                root:CreateRadio(o[2], function() return Filter().show == o[1] end,
                    function() Filter().show = o[1]; Changed() end)
            end
            root:CreateDivider()
            root:CreateTitle(L.JOURNEY_TYPE)
            for _, g in ipairs(GROUPS) do
                root:CreateCheckbox(L[GROUP_LABEL[g]], function() return not Filter().hidden[g] end,
                    function() local h = Filter().hidden; h[g] = not h[g] or nil; Changed() end)
            end
        end)
    end
    ns.AddTooltip(filter, L.JOURNEY_FILTER_TOOLTIP)
    local factionToggle = ns.CreateFactionToggle(content, 22)
    factionToggle:SetPoint("RIGHT", filter, "LEFT", -12, 0)
    section.filter, section.cards = filter, cards
    section.SetFilter = function(_, show) Filter().show = show; Changed() end

    -- Coloca en dos columnas las tarjetas de una lista; devuelve la nueva y
    local function PlaceCards(list, y, half)
        for n, card in ipairs(list) do
            local col = (n - 1) % 2
            card:ClearAllPoints()
            card:SetWidth(half)
            card:SetPoint("TOPLEFT", col * (half + GAP), y)
            card:Show()
            if col == 1 or n == #list then y = y - CARD_H - GAP end
        end
        return y
    end

    local function Layout()
        local width = math.max(400, ns.Width(scroll, 740))
        content:SetWidth(width)
        local half = (width - GAP) / 2
        local y = -42
        local favs, byGroup, total = {}, {}, 0
        for i, f in ipairs(ns.Reputations) do
            local card = cards[i]
            card:Hide()
            if card.visible then
                total = total + 1
                if ns.IsFavoriteFaction(f.id) then
                    favs[#favs + 1] = card
                else
                    byGroup[f.group] = byGroup[f.group] or {}
                    table.insert(byGroup[f.group], card)
                end
            end
        end
        favHead:SetShown(#favs > 0)
        if #favs > 0 then
            favHead:ClearAllPoints()
            favHead:SetPoint("TOPLEFT", 6, y)
            y = PlaceCards(favs, y - 22, half) - 6
        end
        for _, g in ipairs(GROUPS) do
            local list = byGroup[g] or {}
            heads[g]:SetShown(#list > 0)
            if #list > 0 then
                heads[g]:ClearAllPoints()
                heads[g]:SetPoint("TOPLEFT", 6, y)
                y = PlaceCards(list, y - 22, half) - 6
            end
        end
        none:ClearAllPoints()
        none:SetPoint("TOPLEFT", 8, y)
        none:SetShown(total == 0)
        if total == 0 then y = y - 24 end
        content:SetHeight(-y + 8)
    end
    scroll:SetScript("OnSizeChanged", Layout)

    -- Ficha de una faccion ("Principal > Kirin Tor"): su nivel, el intendente, lo que
    -- vende por nivel (el que ya tienes, marcado) y las misiones que la dan, con
    -- cuantas te quedan. Datos: vendor, items y quests de Data/Reputations.lua.
    local rep = CreateFrame("Frame", nil, frame)
    rep:SetAllPoints()
    rep:Hide()
    local repScroll = ns.CreateScrollFrame(rep)
    repScroll:SetPoint("TOPLEFT", 16, -12)
    repScroll:SetPoint("BOTTOMRIGHT", -28, 10)
    local repBody = CreateFrame("Frame", nil, repScroll)
    repBody:SetSize(1, 1)
    repScroll:SetScrollChild(repBody)
    local repCard = CreateCard(repBody)
    repCard:SetPoint("TOPLEFT")
    repCard:SetPoint("TOPRIGHT", -150, 0)
    local repVendor = CreateFrame("Button", nil, repBody, "UIPanelButtonTemplate")
    repVendor:SetSize(130, 24)
    repVendor:SetPoint("LEFT", repCard, "RIGHT", 12, 0)
    repVendor:SetText(L.PVP_VENDOR)
    repVendor:SetScript("OnClick", function(self)
        local v = self.point
        if v and ns.SetWaypoint(v, v.name, "start") then ns.OpenMapAt(v.mapID) end
    end)
    repVendor:SetScript("OnEnter", function(self)
        local v = self.point
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(v.name, 1, 0.82, 0)
        GameTooltip:AddLine(ns.ZoneName(v.mapID) .. " " .. ns.FormatCoords(v), 1, 1, 1)
        GameTooltip:AddLine(L.PVP_VENDOR_TIP, 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    repVendor:SetScript("OnLeave", GameTooltip_Hide)
    local repRewards = ns.JourneyHeader(repBody, L.REWARDS)
    local repQuests = ns.JourneyHeader(repBody, L.TAB_QUESTS)
    local repGrind = repBody:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    repGrind:SetJustifyH("LEFT")
    local repMore = repBody:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    local levelHeads, itemButtons, questRows, openChain = {}, {}, {}, nil

    local function ShowFaction(f, changed)
        local width = math.max(400, ns.Width(repScroll, 740))
        repBody:SetWidth(width)
        UpdateCard(repCard, f)
        repVendor.point = f.vendor
        repVendor:SetShown(f.vendor ~= nil)
        local s = ns.FactionStanding(f.id)
        local reaction = s and s.reaction or 0
        local y = -CARD_H - 16
        repRewards:SetShown(f.items ~= nil)
        if f.items then
            repRewards:ClearAllPoints()
            repRewards:SetPoint("TOPLEFT", 4, y)
            y = y - 34
        end
        local half, nh, nb = (width - GAP) / 2, 0, 0
        for level = 4, 8 do
            local list = f.items and f.items[level]
            if list then
                nh = nh + 1
                local head = levelHeads[nh] or ns.JourneySubHeader(repBody, "")
                levelHeads[nh] = head
                local label = _G["FACTION_STANDING_LABEL" .. level] or tostring(level)
                head:SetText(reaction >= level and (ns.StatusMarkup(ns.STATUS_COMPLETED, 14) .. " " .. label) or label)
                head:ClearAllPoints()
                head:SetPoint("TOPLEFT", 6, y)
                head:Show()
                y = y - 20
                for i, id in ipairs(list) do
                    nb = nb + 1
                    local b = itemButtons[nb]
                    if not b then
                        b = CreateFrame("Button", nil, repBody)
                        b:SetHeight(ns.ITEM_ROW_HEIGHT)
                        ns.SetupItemButton(b)
                        itemButtons[nb] = b
                    end
                    local col = (i - 1) % 2
                    b:ClearAllPoints()
                    b:SetWidth(half)
                    b:SetPoint("TOPLEFT", col * (half + GAP), y)
                    ns.SetItemButton(b, id)
                    b:Show()
                    if col == 1 or i == #list then y = y - ns.ITEM_ROW_HEIGHT - 4 end
                end
                y = y - 8
            end
        end
        for i = nh + 1, #levelHeads do levelHeads[i]:Hide() end
        for i = nb + 1, #itemButtons do itemButtons[i]:Hide() end
        local quests = ns.RepQuests(f)
        repQuests:SetShown(#quests > 0)
        repGrind:SetShown(#quests > 0)
        if #quests > 0 then
            repQuests:ClearAllPoints()
            repQuests:SetPoint("TOPLEFT", 4, y - 8)
            local left, amount = ns.RepQuestsLeft(f)
            local text = L.REP_GRIND:format(left, amount)
            local daily, weekly = ResetIn("GetSecondsUntilDailyReset"), ResetIn("GetSecondsUntilWeeklyReset")
            if daily and weekly then
                text = text .. "\n|cffa0a0a0" .. L.REP_RESETS:format(ns.FormatCountdown(daily), ns.FormatCountdown(weekly)) .. "|r"
            end
            repGrind:SetText(text)
            repGrind:ClearAllPoints()
            repGrind:SetPoint("TOPLEFT", 6, y - 40)
            y = y - 78
        end
        local need = s and s.max > 0 and (s.max - s.value) or nil
        local nextLabel = _G["FACTION_STANDING_LABEL" .. (reaction + 1)]
        -- Una fila por cadena: pulsarla la despliega o la pliega (openChain: su ultimo paso)
        if changed then openChain = nil end
        local byID, ids, used = {}, {}, 0
        for _, q in ipairs(quests) do
            byID[q[1]] = q
            ids[#ids + 1] = q[1]
        end
        local rows, chains = ns.CollapseChains(ids, (UnitFactionGroup("player")))
        local function AddRow(id, chain, step)
            used = used + 1
            local row = questRows[used] or ns.CreateStepRow(repBody)
            questRows[used] = row
            local entry = RepQuestEntry(byID[id] or { id, nil, ns.Quests[id] and ns.Quests[id].level }, need, nextLabel, chain, step)
            if chain and not step then
                local open = openChain == chain[#chain]
                entry.detail = ns.ChainTag(chain, open) .. "  " .. entry.detail
                entry.open = function()
                    openChain = not open and chain[#chain] or nil
                    ShowFaction(f)
                end
            end
            ns.SetStepRow(row, entry)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", step and 24 or 0, y)
            row:SetWidth(width - (step and 28 or 4))
            y = y - ns.STEP_H - 4
        end
        local shown = math.min(#rows, MAX_QUESTS)
        for i = 1, shown do
            local id = rows[i]
            local chain = chains[id]
            AddRow(id, chain)
            for _, stepID in ipairs(chain and openChain == chain[#chain] and chain or {}) do AddRow(stepID, chain, true) end
        end
        for i = used + 1, #questRows do questRows[i]:Hide() end
        repMore:SetShown(#rows > shown)
        if #rows > shown then
            repMore:SetText(L.REP_MORE:format(#rows - shown))
            repMore:ClearAllPoints()
            repMore:SetPoint("TOPLEFT", 8, y - 4)
            y = y - 26
        end
        repBody:SetHeight(-y + 8)
        if changed then repScroll:SetVerticalScroll(0) end
    end

    local function OpenedFaction()
        for _, f in ipairs(ns.Reputations) do
            if f.id == section.factionID then return f end
        end
    end

    function section:OpenFaction(id)
        self.factionID = id
        ns.ShowSection("reputations")
        ns.RefreshUI()
    end

    function section:Crumbs()
        local f = OpenedFaction()
        if not f then return nil end
        local s = ns.FactionStanding(f.id)
        return { { name = s and s.name or f.name } }
    end

    function section:Home()
        self.factionID = nil
    end

    function section:Refresh()
        local f = OpenedFaction()
        if not f then self.factionID = nil end
        rep:SetShown(f ~= nil)
        listFrame:SetShown(f == nil)
        if f then
            local changed = self.shownFaction ~= f.id
            self.shownFaction = f.id
            return ShowFaction(f, changed)
        end
        self.shownFaction = nil
        factionToggle:Sync()
        if filter.OverrideText then filter:OverrideText(FilterLabel()) end
        for i, f in ipairs(ns.Reputations) do
            local locked = UpdateCard(cards[i], f)
            cards[i].visible = ns.ReputationVisible(f, locked)
        end
        Layout()
    end

    -- Reputacion que cambia mientras se ve
    frame:RegisterEvent("UPDATE_FACTION")
    frame:SetScript("OnEvent", function() if frame:IsVisible() then section:Refresh() end end)
    ns.ReputationsSection = section
    return section
end
