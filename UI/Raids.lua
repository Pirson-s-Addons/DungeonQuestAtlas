local _, ns = ...
local L = ns.L
local unpack = unpack or table.unpack

-- ==========================================
-- SECCION: BANDAS
-- ==========================================
-- Pestana de abajo de la ventana (contrato de seccion: SECTIONS en UI/MainFrame.lua).
-- Como la pestana Bandas de la Guia de aventuras: franja "Bandas" y una tarjeta
-- por banda anunciada de Forever (Data/Raids.lua) con su tamano y la fecha en la
-- que abre (o cuenta atras); detras, tarjetas "Proximamente" con candado para lo
-- anunciado sin nombre (ns.Upcoming). Pulsar una banda abre su libro, como el de
-- las mazmorras: cabecera y jefes a la izquierda y, a la derecha, la pestana
-- lateral elegida: Resumen, Botin, Modelo y, si la banda lo pide, Requisito de
-- acceso (la cadena de misiones de la llave, por faccion).

-- Columnas, tamano de tarjeta y titulo: ns.GridLayout al montar la cuadricula (2 a 5 por fila)
local COLS, CARD_W, CARD_H, GAP_X, TITLE, OFFSET_X, BANNER = 3, 236, 130, 14, 18, 0, false
local GAP_Y = 12
local EJ = "Interface\\EncounterJournal\\"
local DEFAULT_BG = EJ .. "UI-EJ-BACKGROUND-Default"
local LOCK = "Interface\\PetBattles\\PetBattle-LockIcon"
local LOADSCREEN = "Interface\\Glues\\LoadingScreens\\"
-- Arte por banda (nombres del listfile de wowdev). card: tarjeta; page: la
-- franja ancha del resumen y el fondo del modelo. Se usa el primero que el
-- cliente tenga; si ninguno, el fondo generico del Diario.
local CROP = {
    button = { 0, 0.68359375, 0, 0.75 },
    bgCard = { 0, 0.77, 0.1, 0.6 }, bgPage = { 0, 0.77, 0.15, 0.55 },
    loadCard = { 0, 1, 0.2, 0.75 }, loadPage = { 0, 1, 0.25, 0.65 },
    own = { 0.09, 0.91, 0, 1 }, -- Art/UI/card_<CLAVE> (2,2:1): el centro, a la proporcion de la tarjeta
}
local ART = {
    ONYXIA = {
        card = { { EJ .. "UI-EJ-DUNGEONBUTTON-Onyxia", CROP.button }, { EJ .. "UI-EJ-BACKGROUND-OnyxiasLair", CROP.bgCard } },
        page = { { EJ .. "UI-EJ-BACKGROUND-OnyxiasLair", CROP.bgPage } },
    },
    -- Arte propio, provisional hasta que el Diario las traiga (_project/tools/dqa_art/lore_frames.py):
    -- tarjeta, Resumen con marco como el del Diario (lore_) y, detras del modelo, la imagen sin marco (bg)
    HYJAL = {
        card = { { ns.ART .. "card_HYJAL", CROP.own }, { LOADSCREEN .. "LoadScreenHyjal", CROP.loadCard } },
        page = { { ns.ART .. "lore_HYJAL" }, { LOADSCREEN .. "LoadScreenHyjal", CROP.loadPage } },
        bg = { { ns.ART .. "card_HYJAL", CROP.own } },
    },
    BARROW = { -- una de sus entradas esta en Hyjal
        card = { { ns.ART .. "card_BARROW", CROP.own }, { LOADSCREEN .. "LoadScreenHyjal", CROP.loadCard } },
        page = { { ns.ART .. "lore_BARROW" }, { LOADSCREEN .. "LoadScreenHyjal", CROP.loadPage } },
        bg = { { ns.ART .. "card_BARROW", CROP.own } },
    },
}
local PANELS = { "overview", "loot", "model", "map", "sets", "quests", "attune", "unlock" }
local TABS = { "overview", "loot", "sets", "model", "quests", "attune", "unlock" } -- Conjuntos, junto al Botin -- el mapa se abre con "Ver mapa" del Resumen
local SIDE_ICON = { overview = "TabOverview", loot = "TabLoot", model = "TabModel" }
local QUEST_ICON = "Interface\\GossipFrame\\AvailableQuestIcon"
local KEY_ICON = "Interface\\Icons\\INV_Misc_Key_14"
local RAID_ICON = "Interface\\LFGFrame\\LFGIcon-Raid"
local SEP = "  ·  "

-- ------------------------------------------
-- Datos: fecha, estado y arte
-- ------------------------------------------

-- "2026-12-09" -> 2026, 12, 9
local function ParseDate(s)
    local y, m, d = (s or ""):match("^(%d+)-(%d+)-(%d+)$")
    if y then return tonumber(y), tonumber(m), tonumber(d) end
end

-- "9 diciembre 2026": meses del juego si los tiene (CALENDAR_FULLDATE_MONTH_NAMES)
function ns.FormatRaidDate(s)
    local y, m, d = ParseDate(s)
    if not y then return "" end
    local months = CALENDAR_FULLDATE_MONTH_NAMES
    return L.RAID_DATE:format(d, months and months[m] or tostring(m), y)
end

-- Dias que faltan para la fecha (0 o menos: ya abierta); nil sin fecha o sin reloj
function ns.DaysUntil(s)
    local y, m, d = ParseDate(s)
    if not (y and time) then return end
    local target = time({ year = y, month = m, day = d, hour = 0 })
    return math.ceil((target - time()) / 86400)
end

-- Segundos hasta la apertura (unlockAt, hora exacta en UTC) o nil
function ns.RaidSecondsLeft(raid)
    if not (raid and raid.unlockAt) then return end
    return raid.unlockAt - (GetServerTime and GetServerTime() or time())
end

-- "1 dia 6 h 12 min 30 s" en el idioma del cliente (SecondsToTime del juego)
function ns.FormatCountdown(left)
    left = math.max(0, math.floor(left))
    if SecondsToTime then
        local ok, text = pcall(SecondsToTime, left, false, false, 4)
        if ok and type(text) == "string" and text ~= "" then return text end
    end
    local f = math.floor
    return ("%d:%02d:%02d:%02d"):format(f(left / 86400), f(left % 86400 / 3600), f(left % 3600 / 60), left % 60)
end

-- Texto de cuando abre: "Disponible", "Faltan 58 dias" o la temporada
local function WhenText(raid)
    if raid.season then return L["RAID_SEASON_" .. raid.season] end
    local left = ns.RaidSecondsLeft(raid)
    if left then
        if left <= 0 then return "|cff40c040" .. L.RAID_AVAILABLE .. "|r" end
        if left < 86400 * 2 then return L.RAID_COUNTDOWN:format(ns.FormatCountdown(left)) end
    end
    local days = ns.DaysUntil(raid.unlock)
    if days and days <= 0 then return "|cff40c040" .. L.RAID_AVAILABLE .. "|r" end
    if days then return L.RAID_IN_DAYS:format(days) end
    return ns.FormatRaidDate(raid.unlock)
end

local function ZoneText(raid)
    if raid.zone == "hyjal" then return L.RAID_ZONE_HYJAL end
    return raid.zoneMapID and ns.ZoneName and ns.ZoneName(raid.zoneMapID) or nil
end

-- Banda en el Diario del juego (si Forever ya la tiene): por nombre, en todos los niveles
local ejIndex
local function JournalRaid(raid)
    if not ejIndex then
        ejIndex = {}
        if EJ_GetNumTiers and EJ_SelectTier and EJ_GetInstanceByIndex then
            pcall(function()
                local current = EJ_GetCurrentTier and EJ_GetCurrentTier()
                for tier = 1, EJ_GetNumTiers() do
                    EJ_SelectTier(tier)
                    for i = 1, 100 do
                        local id, name, description, bg, button, lore = EJ_GetInstanceByIndex(i, true)
                        if not id then break end
                        ejIndex[name] = { description = description, bg = bg, button = button, lore = lore }
                    end
                end
                if current then EJ_SelectTier(current) end
            end)
        end
    end
    return ejIndex[ns.DungeonName(raid)] or ejIndex[raid.name]
end

local function Valid(t) return t ~= nil and t ~= 0 and t ~= "" end

-- El cliente tiene el fichero: GetFileIDFromPath si existe (un fichero que falta
-- no siempre hace que SetTexture devuelva false: salia la tarjeta en negro)
local function SetIfExists(texture, path)
    -- Los del addon (Art/UI) no estan en los datos del juego: se sabe que van (ns.ART_FILES)
    if type(path) == "string" and path:sub(1, #ns.ART) == ns.ART then
        return texture:SetTexture(path) ~= false
    end
    if type(path) == "string" and GetFileIDFromPath and not GetFileIDFromPath(path) then return false end
    return texture:SetTexture(path) ~= false
end

-- Arte de la banda: kind "card" (tarjeta), "page" (resumen) o "bg" (detras del modelo; si
-- no tiene, el de "page")
local chosen = {}
local function SetRaidArt(texture, raid, kind)
    local j = JournalRaid(raid)
    local list = {}
    if j and kind == "card" and Valid(j.button) then list[#list + 1] = { j.button, CROP.button } end
    if j and kind == "page" and Valid(j.lore) then list[#list + 1] = { j.lore, { 0, 0.7617187, 0, 0.5 } } end
    local art = ART[raid.key] or {}
    for _, c in ipairs(art[kind] or (kind == "bg" and art.page) or {}) do list[#list + 1] = c end
    list[#list + 1] = { DEFAULT_BG, kind == "card" and CROP.bgCard or CROP.bgPage }
    if kind == "bg" and j and Valid(j.lore) then table.insert(list, 1, { j.lore, { 0, 0.7617187, 0, 0.5 } }) end
    local key = raid.key .. kind
    local pick = chosen[key]
    for i = pick or 1, pick or #list do
        local c = list[i]
        if i == #list or SetIfExists(texture, c[1]) then
            if i == #list then texture:SetTexture(c[1]) end
            texture:SetTexCoord(unpack(c[2] or { 0, 1, 0, 1 }))
            chosen[key] = i
            return
        end
    end
end

ns.SetRaidArt = SetRaidArt -- tambien las tarjetas de las noticias de Viajes

-- Tarjetas "Proximamente": una por banda sin nombre de ns.Upcoming
local function UpcomingCards()
    local cards = {}
    for _, u in ipairs(ns.Upcoming or {}) do
        for _, r in ipairs(u.raids or {}) do
            local title = type(r) == "number" and L.RAID_UPCOMING_SIZE:format(r)
                or r == "revamp" and L.RAID_UPCOMING_REVAMP or L.RAID_UPCOMING_NEW
            cards[#cards + 1] = { upcoming = true, title = title, season = u.season }
        end
    end
    return cards
end

-- Bandas que pasan el buscador (y, sin buscar, las de Proximamente al final)
function ns.RaidCards(search)
    search = (search or ""):lower()
    local cards = {}
    for _, raid in ipairs(ns.Raids or {}) do
        local name = ns.DungeonName(raid)
        local match = search == "" or name:lower():find(search, 1, true) or raid.name:lower():find(search, 1, true)
        if not match then
            for _, b in ipairs(raid.bosses or {}) do
                if b.name:lower():find(search, 1, true) then match = true break end
            end
        end
        if match then cards[#cards + 1] = { raid = raid } end
    end
    if search == "" then
        for _, c in ipairs(UpcomingCards()) do cards[#cards + 1] = c end
    end
    return cards
end

-- Nombre de un jefe: el del juego por su npcID si se sabe
local function BossName(boss)
    if boss.kind == "trash" then return L.TRASH end
    return boss.npcID and ns.PlaceName and ns.PlaceName(boss) or boss.name
end

-- Misiones del requisito de acceso de tu faccion (o nil si la banda o mazmorra no lo pide)
function ns.RaidAttunement(raid, faction)
    local a = raid and raid.attunement
    if not a then return end
    return a.Both or a[faction] or a[faction == "Horde" and "Horde" or "Alliance"]
end


-- ------------------------------------------
-- Portada: cuadricula de tarjetas
-- ------------------------------------------
-- Tarjeta: el nombre arriba (dos lineas como mucho, con hueco a la derecha para
-- el candado) y abajo dos lineas a la izquierda: tamano y "Nueva" / fecha o
-- cuenta atras. Nada comparte linea, asi no se pisa en ningun idioma.

-- ------------------------------------------
-- Progreso de la semana (el guardado de banda del juego)
-- ------------------------------------------
-- GetSavedInstanceInfo / GetSavedInstanceEncounterInfo (lo que ensena la ventana de Info de banda).
-- La banda se reconoce por su instanceID (valor 14) o su nombre; cada encuentro, por el nombre del
-- jefe (ingles, del juego o boss.encounter, el del encuentro si es otro) y, si no casa ninguno, por
-- su puesto en raid.encounterOrder. Se pide al abrir Bandas (RequestRaidInfo) y llega con
-- UPDATE_INSTANCE_INFO.
local function Norm(text)
    if type(text) ~= "string" then return "" end
    return (text:lower():gsub("\226\128\153", "'"):gsub("^the%s+", ""))
end

local weekCache
local function ReadWeek()
    weekCache = {}
    if not (GetNumSavedInstances and GetSavedInstanceInfo) then return end
    local okN, count = pcall(GetNumSavedInstances)
    for i = 1, okN and tonumber(count) or 0 do
        local info = { pcall(GetSavedInstanceInfo, i) }
        local name, reset, locked, encounters, instanceID = info[2], tonumber(info[4]), info[6], tonumber(info[12]) or 0, info[15]
        if info[1] and locked and (not reset or reset > 0) then
            for _, raid in ipairs(ns.Raids or {}) do
                if (raid.instanceID and instanceID == raid.instanceID) or Norm(name) == Norm(raid.name)
                        or Norm(name) == Norm(ns.DungeonName(raid)) then
                    local byName = {}
                    for b, boss in ipairs(raid.bosses or {}) do
                        if not boss.kind then
                            for _, n in ipairs({ boss.name, ns.BossName and ns.BossName(boss), boss.encounter }) do
                                if Norm(n) ~= "" then byName[Norm(n)] = b end
                            end
                        end
                    end
                    local order = raid.encounterOrder
                    local week = { killed = {}, count = 0, total = encounters }
                    for j = 1, encounters do
                        local ok, bossName, _, isKilled = pcall(GetSavedInstanceEncounterInfo, i, j)
                        if ok and isKilled then
                            week.count = week.count + 1
                            local b = byName[Norm(bossName)]
                            -- bossCount: sin el opcional del final (Umbrinoth)
                            if not b and order and (#order == encounters or raid.bossCount == encounters) then b = byName[Norm(order[j])] end
                            if b then week.killed[b] = true end
                        end
                    end
                    weekCache[raid.key] = week
                end
            end
        end
    end
end

-- { killed = { [indice del jefe] = true }, count, total } de esta semana
-- Sin guardado y con la banda abierta: 0 de sus jefes (el juego solo da guardado tras el primer jefe)
function ns.RaidWeek(raid)
    if not weekCache then ReadWeek() end
    if not raid then return end
    local week = weekCache[raid.key]
    if week then return week end
    if raid.bossCount and raid.unlockAt and time() >= raid.unlockAt then
        return { killed = {}, count = 0, total = raid.bossCount }
    end
end

local lastAsk = 0
local function AskWeek()
    if not RequestRaidInfo or GetTime() - lastAsk < 10 then return end
    lastAsk = GetTime()
    pcall(RequestRaidInfo)
end

local weekEvents = CreateFrame("Frame")
weekEvents:RegisterEvent("UPDATE_INSTANCE_INFO")
weekEvents:SetScript("OnEvent", function()
    weekCache = nil
    if ns.RefreshUI then ns.RefreshUI() end
end)

local function CreateCard(row, onSelect)
    local card = CreateFrame("Button", nil, row)
    card:SetSize(CARD_W, CARD_H)
    local border = card:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    ns.SetEJTexture(border, "InstanceButton")
    card.art = card:CreateTexture(nil, "BORDER")
    card.art:SetPoint("TOPLEFT", 6, -6)
    card.art:SetPoint("BOTTOMRIGHT", -6, 6)
    local shade = card:CreateTexture(nil, "ARTWORK")
    shade:SetAllPoints(card.art)
    if CreateColor and shade.SetGradient then
        shade:SetColorTexture(1, 1, 1, 1)
        shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.9), CreateColor(0, 0, 0, 0.15))
    else
        shade:SetColorTexture(0, 0, 0, 0.45)
    end
    card.hl = card:CreateTexture(nil, "HIGHLIGHT")
    card.hl:SetAllPoints()
    ns.SetEJTexture(card.hl, "DungeonButtonHighlight")
    card.hl:SetBlendMode("ADD")
    card.name = card:CreateFontString(nil, "OVERLAY", "QuestTitleFontBlackShadow")
    ns.SetTitleFont(card.name, math.max(11, TITLE - 2)) -- la fuente de la plantilla, a su tamano, se salia por arriba
    -- Ancho y alto fijos de dos lineas: anclado por los lados se quedaba en una
    card.name:SetPoint("TOP", 0, -14)
    card.name:SetSize(CARD_W - 52, math.floor(math.max(11, TITLE - 2) * 2.5))
    card.name:SetJustifyH("CENTER")
    card.name:SetJustifyV("TOP")
    card.name:SetWordWrap(true)
    card.name:SetMaxLines(2)
    card.name:SetTextColor(1, 0.82, 0)
    card.when = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.when:SetPoint("BOTTOMLEFT", 12, 10)
    card.when:SetPoint("BOTTOMRIGHT", -12, 10)
    card.when:SetJustifyH("LEFT")
    card.when:SetWordWrap(false)
    card.info = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.info:SetPoint("BOTTOMLEFT", card.when, "TOPLEFT", 0, 3)
    card.info:SetPoint("BOTTOMRIGHT", card.when, "TOPRIGHT", 0, 3)
    card.info:SetJustifyH("LEFT")
    card.info:SetWordWrap(false)
    card.lock = card:CreateTexture(nil, "OVERLAY")
    card.lock:SetSize(16, 16)
    card.lock:SetPoint("TOPRIGHT", -9, -9)
    card.lock:SetTexture(LOCK)
    card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    card:SetScript("OnClick", function(self, mouse)
        if not self.raid then return end
        if ns.IsDungeonLocked(self.raid) then -- modo aventura (UI/JournalMode.lua)
            if mouse == "RightButton" and IsShiftKeyDown() then return ns.MarkDungeonDone(self.raid) end
            ns.Print(ns.LockedHint(self.raid))
            -- El requisito de acceso si se ve: hay que hacerlo antes de entrar
            if self.raid.attunement then ns.ShowRaid(self.raid, nil, "attune") end
            return
        end
        if mouse == "RightButton" then return end
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN) end
        onSelect(self.raid)
    end)
    card:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local raid = self.raid
        if raid then
            GameTooltip:SetText(ns.DungeonName(raid), 1, 0.82, 0)
            GameTooltip:AddLine(L.RAID_PLAYERS:format(raid.size), 1, 1, 1)
            GameTooltip:AddLine(L.RAID_OPENS:format(ns.FormatRaidDate(raid.unlock)), 1, 1, 1)
            if raid.bossCount then GameTooltip:AddLine((raid.bossCount == 1 and L.BOSS_COUNT_ONE or L.BOSS_COUNT):format(raid.bossCount), 1, 1, 1) end
            local week = ns.RaidWeek(raid)
            if week then GameTooltip:AddLine(L.RAID_WEEK:format(week.count, week.total), 1, 0.5, 0.25) end
            if ns.IsDungeonLocked(raid) then
                GameTooltip:AddLine(" ")
                GameTooltip:AddLine(ns.LockedHint(raid), 1, 0.3, 0.3, true)
                GameTooltip:AddLine(L.RPG_MARK_DONE_HINT, 0.5, 0.5, 0.5, true)
            end
        else
            GameTooltip:SetText(self.title, 1, 0.82, 0)
            GameTooltip:AddLine(L.RAID_TBA .. SEP .. L["RAID_SEASON_" .. self.season], 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    card:SetScript("OnLeave", GameTooltip_Hide)
    if BANNER then
        ns.MakeBannerCard(card, TITLE, nil, card.info, card.when)
        card.when:SetJustifyH("RIGHT")
    end
    ns.AddCardHover(card) -- se ilumina y sube al pasar el raton
    return card
end

local function UpdateCard(card, item)
    local raid = item.raid
    card.raid, card.title, card.season = raid, item.title, item.season
    local locked = raid and ns.IsDungeonLocked(raid)
    card.lock:SetShown(raid == nil or locked)
    card.art:SetDesaturated(locked or false)
    if raid then
        SetRaidArt(card.art, raid, "card")
        card.name:SetText(ns.DungeonName(raid))
        local week = ns.RaidWeek(raid)
        card.info:SetText(L.RAID_PLAYERS:format(raid.size)
            .. (week and ("  |cffff8040" .. L.RAID_WEEK:format(week.count, week.total) .. "|r")
                or raid.isForever and ("  |cffd597ff" .. L.NEW_TAG .. "|r") or ""))
        card.when:SetText(locked and ("|cffff6060" .. L.RPG_LOCKED .. "|r") or WhenText(raid))
    else
        -- Las anunciadas sin nombre: la puerta sellada (arte propio; si no, el fondo del Diario en gris)
        if SetIfExists(card.art, ns.ART .. "card_UPCOMING") then
            card.art:SetTexCoord(unpack(CROP.own))
        else
            card.art:SetTexture(DEFAULT_BG)
            card.art:SetTexCoord(unpack(CROP.bgCard))
            card.art:SetDesaturated(true)
        end
        card.name:SetText(item.title)
        card.info:SetText(L["RAID_SEASON_" .. item.season])
        card.when:SetText("|cffb0b0b0" .. L.RAID_TBA .. "|r")
    end
    ns.CropBannerArt(card.art, card)
end

local function CreateHome(parent, onSelect)
    local home = CreateFrame("Frame", nil, parent)
    home:SetAllPoints()
    local bg = home:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    ns.SetSkin(bg, "home")
    local band = home:CreateTexture(nil, "BORDER") -- franja oscura del titulo, como en la Guia
    band:SetPoint("TOPLEFT")
    band:SetPoint("TOPRIGHT")
    band:SetHeight(54)
    band:SetColorTexture(0, 0, 0, 0.45)
    local title = home:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    ns.SetTitleFont(title, 24)
    title:SetPoint("TOPLEFT", 20, -10)
    title:SetText(L.TAB_RAIDS)
    home.subtitle = home:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    home.subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -3)
    -- Cuenta atras en directo hasta la apertura (unlockAt), al lado de la fecha, cada segundo
    home.countdown = home:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    home.countdown:SetPoint("LEFT", home.subtitle, "RIGHT", 10, 0)
    local tick = 0
    function home.UpdateCountdown()
        local left = ns.RaidSecondsLeft(home.countRaid)
        home.countdown:SetText(left and left > 0 and L.RAID_COUNTDOWN:format(ns.FormatCountdown(left)) or "")
    end
    home:HookScript("OnUpdate", function(_, elapsed)
        tick = tick + elapsed
        if tick < 1 then return end
        tick = 0
        home.UpdateCountdown()
    end)

    COLS, CARD_W, CARD_H, GAP_X, TITLE, OFFSET_X, BANNER = ns.GridLayout("gridRaids", 66)
    local gridArea = CreateFrame("Frame", nil, home)
    gridArea:SetPoint("TOP", 0, -66)
    gridArea:SetPoint("BOTTOM", 0, 6)
    gridArea:SetWidth(ns.GRID_WIDTH + 24) -- con la barra de scroll (las tarjetas, centradas: OFFSET_X)
    home.list = ns.CreateScrollList(gridArea, CARD_H + GAP_Y, function(row)
        row.cards = {}
        for i = 1, COLS do
            local card = CreateCard(row, onSelect)
            card:SetPoint("TOPLEFT", OFFSET_X + (i - 1) * (CARD_W + GAP_X), 0)
            row.cards[i] = card
        end
    end, function(row, item)
        for i, card in ipairs(row.cards) do
            card:SetShown(item[i] ~= nil)
            if item[i] then UpdateCard(card, item[i]) end
        end
    end)
    home.empty = home:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
    home.empty:SetPoint("CENTER", 0, -20)
    home.empty:SetText(L.RAID_NO_RESULTS)
    return home
end

-- ------------------------------------------
-- Libro de una banda
-- ------------------------------------------

-- Pagina izquierda: los jefes con los botones del Diario
local function CreateBossList(parent, onSelect)
    local list = ns.CreateScrollList(parent, 54, function(row)
        ns.SetupJournalButton(row)
        row.portrait = row:CreateTexture(nil, "ARTWORK")
        ns.PlaceInHole(row.portrait, row)
        row.portrait:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormalMed3")
        row.label:SetPoint("TOPLEFT", 72, -11)
        row.label:SetPoint("RIGHT", -12, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        ns.RowText(row.label)
        row.info = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.info:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -4)
        ns.RowText(row.info)
        row.info:SetTextColor(unpack(ns.PARCHMENT_SUB))
        -- Candado de los jefes tras la puerta (raid.gate): se abre con la reputacion
        row.gate = row:CreateTexture(nil, "OVERLAY", nil, 3)
        row.gate:SetSize(14, 14)
        row.gate:SetPoint("LEFT", row.info, "LEFT", 0, 0)
        row.gate:SetTexture(LOCK)
        -- Muerto esta semana (ns.RaidWeek): la cruz y la placa de las mazmorras
        row.cross, row.slain = ns.CreateSlainMark(row, ns.JOURNAL_HOLE_SIZE + 4)
        ns.PlaceInHole(row.cross, row, ns.JOURNAL_HOLE_SIZE + 4)
        row.slain:SetPoint("BOTTOM", row, "BOTTOMLEFT", ns.JOURNAL_HOLE_X, 1)
        row:SetScript("OnClick", function(self)
            if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN) end
            onSelect(self.index)
        end)
    end, function(row, item)
        row.index = item.index
        ns.SetBossPortrait(row.portrait, item.boss)
        row.label:SetText(BossName(item.boss))
        row.gate:SetShown(item.gated or false)
        local killed = item.killed or false
        row.portrait:SetDesaturated(killed)
        row.label:SetAlpha(killed and 0.6 or 1)
        row.cross:SetShown(killed)
        row.slain:SetShown(killed)
        row.info:SetText(item.boss.kind and "" or item.gated and ("    " .. L.GATE_LOCKED_SHORT)
            or L.RAID_BOSS_N:format(item.index, item.total))
        ns.SetJournalButtonSelected(row, item.selected)
    end)
    return list
end

-- Resumen: la banda (o el jefe elegido) con su ilustracion, datos e historia
local function CreateOverview(page)
    local panel = CreateFrame("Frame", nil, page)
    panel:SetAllPoints()
    local art = panel:CreateTexture(nil, "BACKGROUND")
    art:SetPoint("TOPLEFT", -6, 4)
    art:SetPoint("TOPRIGHT", 6, 4)
    art:SetHeight(180)
    local nameBg = panel:CreateTexture(nil, "ARTWORK")
    nameBg:SetSize(256, 64)
    nameBg:SetPoint("TOP", art, "TOP", 0, -20)
    ns.SetEJTexture(nameBg, "DungeonNameBg")
    local title = panel:CreateFontString(nil, "OVERLAY", "QuestFont_Super_Huge")
    title:SetPoint("CENTER", nameBg, "CENTER", 0, 4)
    title:SetWidth(330)
    title:SetWordWrap(false)
    title:SetTextColor(1, 0.82, 0)

    local scroll = ns.CreateScrollFrame(panel)
    scroll:SetPoint("TOPLEFT", art, "BOTTOMLEFT", 6, -10)
    scroll:SetPoint("BOTTOMRIGHT", -18, 0)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    local facts = ns.PaperText(content, "QuestFont")
    facts:SetPoint("TOPLEFT")
    facts:SetSpacing(5)
    local note = ns.PaperText(content, "GameFontBlack", ns.INK)
    note:SetPoint("TOPLEFT", facts, "BOTTOMLEFT", 0, -10)
    note:SetSpacing(2)
    local lore = ns.PaperText(content, "QuestFont")
    lore:SetPoint("TOPLEFT", note, "BOTTOMLEFT", 0, -10)
    lore:SetSpacing(3)
    local function Fit()
        local width = math.max(100, scroll:GetWidth())
        content:SetWidth(width)
        for _, fs in ipairs({ facts, note, lore }) do fs:SetWidth(width) end
        content:SetHeight(facts:GetStringHeight() + note:GetStringHeight() + lore:GetStringHeight() + 30)
    end
    scroll:SetScript("OnSizeChanged", Fit)
    panel.title, panel.facts, panel.note = title, facts, note

    -- Botones sobre la ilustracion, los de la pagina de mazmorra (UI/OverviewPanel.lua):
    -- el plano en la misma pagina, marcar la entrada y la ruta hasta ella
    local map = ns.ArtButton(panel, L.VIEW_MAP, "Interface\\Icons\\INV_Misc_Map_01",
        function() ns.ShowRaid(panel.raid, nil, "map") end,
        function() return ns.DungeonMaps(panel.raid) and L.VIEW_MAP_TOOLTIP or L.NO_MAP end)
    local entrance = ns.ArtButton(panel, L.MAP_ENTRANCE, "Interface\\Icons\\Spell_Arcane_TeleportIronForge", function()
        local point = ns.Entrance(panel.raid)
        if ns.SetWaypoint(point, ns.DungeonName(panel.raid), "entrance") then ns.OpenMapAt(point.mapID) end
    end, function()
        local point = panel.raid and ns.Entrance(panel.raid)
        if not point then return L.NO_ENTRANCE:format(panel.raid and panel.raid.key or "") end
        return L.MARK_ENTRANCE_TOOLTIP .. "\n|cffffffff" .. ns.ZoneName(point.mapID) .. " " .. ns.FormatCoords(point) .. "|r"
    end)
    local route = ns.ArtButton(panel, L.ROUTE, "Interface\\Icons\\INV_Misc_Spyglass_03",
        function() ns.StartRoute(panel.raid) end,
        function()
            local r = panel.raid
            return r and ns.Route(r) and L.ROUTE_TOOLTIP or L.ROUTE_NONE:format(r and r.key or "")
        end)
    panel.buttons = { map = map, entrance = entrance, route = route }
    -- Sombra abajo de la ilustracion: el texto claro de los botones se lee (regla de contraste)
    local shade = panel:CreateTexture(nil, "BORDER")
    shade:SetPoint("BOTTOMLEFT", art)
    shade:SetPoint("BOTTOMRIGHT", art)
    shade:SetHeight(64)
    if CreateColor and shade.SetGradient then
        shade:SetColorTexture(1, 1, 1, 1)
        shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.85), CreateColor(0, 0, 0, 0))
    else
        shade:SetColorTexture(0, 0, 0, 0.5)
    end
    panel.shade = shade
    local order = { map, entrance, route }
    for i, b in ipairs(order) do b:SetPoint("BOTTOMLEFT", art, "BOTTOMLEFT", 12 + (i - 1) * 88, 8) end

    function panel:Set(raid, index)
        self.raid = raid
        SetRaidArt(art, raid, "page")
        local boss = index and raid.bosses[index]
        title:SetText(boss and BossName(boss) or ns.DungeonName(raid))
        -- Los botones, solo en el resumen de la banda (con jefe, la ilustracion es suya)
        for _, b in ipairs(order) do b:SetShown(not boss) end
        shade:SetShown(not boss)
        map:SetEnabled(ns.DungeonMaps(raid) ~= nil)
        entrance:SetEnabled(ns.Entrance(raid) ~= nil)
        route:SetEnabled(ns.Route(raid) ~= nil)
        local lines = {}
        if boss then
            lines[1] = L.RAID_BOSS_N:format(index, #raid.bosses) .. SEP .. ns.DungeonName(raid)
        else
            lines[1] = L.RAID_PLAYERS:format(raid.size) .. (raid.isForever and (SEP .. L.KIND_FOREVER) or "")
            local when = WhenText(raid):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            lines[2] = L.RAID_OPENS:format(ns.FormatRaidDate(raid.unlock)) .. "  (" .. when .. ")"
            local zone = ZoneText(raid)
            if zone then lines[#lines + 1] = L.RAID_ZONE:format(zone) end
            if raid.bossCount then lines[#lines + 1] = (raid.bossCount == 1 and L.BOSS_COUNT_ONE or L.BOSS_COUNT):format(raid.bossCount) end
            local week = ns.RaidWeek(raid)
            if week then lines[#lines + 1] = L.RAID_WEEK:format(week.count, week.total) end
        end
        facts:SetText(table.concat(lines, "\n"))
        note:SetText(raid.bossSource and L.RAID_BOSSES_NOTE or (#(raid.bosses or {}) == 0 and L.RAID_NO_BOSSES or ""))
        local j = JournalRaid(raid)
        lore:SetText(not boss and j and Valid(j.description) and j.description or "")
        Fit()
        if self.shown ~= (raid.key .. tostring(index)) then scroll:SetVerticalScroll(0) end
        self.shown = raid.key .. tostring(index)
    end
    return panel
end

-- Botin: el mismo panel que en Mazmorras (UI/BossPanel.lua): filtro por tipo, por clase y por
-- profesion; sin jefe, todo el de la banda con "Botin: jefe" debajo de cada objeto
local function CreateLoot(page, section)
    local bar = CreateFrame("Frame", nil, page)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("TOPRIGHT")
    bar:SetHeight(26)
    bar:SetFrameLevel(page:GetFrameLevel() + 10)
    local holder = CreateFrame("Frame", nil, page)
    holder:SetAllPoints()
    local loot = ns.CreateLootPanel(holder, bar)
    -- Los filtros en el mismo sitio que en Mazmorras (alli, a su derecha va la faccion)
    loot.emptyText = L.RAID_NO_LOOT -- jefes sin botin conocido aun (Ravus, Del'lynar, Sonya)
    loot.onSelectBoss = function(index)
        section.boss = index
        ns.RefreshUI()
    end
    function loot:Set(raid, index) self:SetDungeon(raid, index) end -- contrato de las pestanas de Bandas
    return loot
end

-- Mapa: el plano de la banda (UI/DungeonMap.lua) tapando las dos paginas, como
-- la vista de mapa de Mazmorras; sus chinchetas abren el botin del jefe
local function CreateMapPanel(page)
    local panel = CreateFrame("Frame", nil, page)
    panel:SetPoint("TOPLEFT", 12, -12)
    panel:SetPoint("BOTTOMRIGHT", -12, 12)
    panel:SetFrameLevel(page:GetFrameLevel() + 15) -- encima del libro, bajo las pestanas
    local bg = panel:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.03, 0.025, 0.02, 1)
    local plan = ns.CreateDungeonPlan(panel)
    plan.viewport:SetAllPoints()
    plan.floorBar:SetPoint("TOPLEFT", 10, -10)
    plan.floorBar:SetFrameLevel(plan.viewport:GetFrameLevel() + 10)
    panel.plan = plan
    function panel:Set(raid)
        if plan.dungeon ~= raid then plan:SetDungeon(raid, ns.DungeonMaps(raid)) else plan:ShowFloor(plan.index) end
    end
    return panel
end

-- Misiones de la banda: lista en la pagina izquierda (en lugar de los jefes) y hoja en la derecha.
-- De las de Tier 1, solo las de tu clase (las otras no puedes cogerlas)
function ns.RaidQuests(raid)
    local ids = {}
    for _, id in ipairs(raid.quests and ns.DungeonQuests(raid, ns.FactionFilter(), ns.db.hideCompleted) or {}) do
        if ns.IsForMe(ns.Quests[id]) then ids[#ids + 1] = id end
    end
    return ids
end

local function CreateQuests(left, right)
    local panel = {}
    local area, sheet = CreateFrame("Frame", nil, left), CreateFrame("Frame", nil, right)
    area:SetAllPoints()
    sheet:SetAllPoints()
    local detail = ns.CreateQuestDetail(sheet)
    local list = ns.CreateQuestList(area, function(id)
        panel.questID = id
        panel:Set(panel.raid)
    end)
    local empty = ns.PaperText(area, "QuestFont")
    empty:SetPoint("TOP", 0, -30)
    empty:SetText(L.NO_QUESTS)
    function panel:SetShown(shown) area:SetShown(shown); sheet:SetShown(shown) end
    function panel:IsShown() return area:IsShown() end
    function panel:Set(raid)
        self.raid = raid
        local ids = ns.CollapseChains(ns.RaidQuests(raid))
        -- La elegida se respeta aunque un filtro la oculte; la de otra banda, no
        if not tContains(raid.quests, self.questID) then
            self.questID = ids[1]
            for _, id in ipairs(ids) do
                if ns.QuestStatus(id) ~= ns.STATUS_COMPLETED then self.questID = id break end
            end
        end
        empty:SetShown(#ids == 0)
        list:Refresh(ids, self.questID, raid)
        sheet:SetShown(self.questID ~= nil)
        detail.dungeon = raid
        if self.questID then detail:Show(self.questID) end
    end
    return panel
end

-- Visor del modelo. ModelScene (el del Diario de Retail): la camara se coloca a mano.
-- Con PlayerModel la pone el propio modelo y en los enormes (Onyxia) mira desde abajo;
-- ni SetPitch ni SetPosition lo arreglan. Aqui mira al centro del modelo desde un poco
-- por encima (PITCH) y a la distancia que hace caber su caja entera. Los dos visores
-- tienen Load(display), Reset() y Rotate(dx); el PlayerModel queda de respaldo.
local PITCH, YAW = 0.32, 0.6 -- radianes: camara inclinada hacia abajo; jefe de tres cuartos
local FRAME_MARGIN = 1.1 -- aire alrededor del modelo

-- Caja del modelo como seis numeros (la API actual da dos vectores), o nil si aun carga
local function BoundingBox(actor)
    local x1, y1, z1, x2, y2, z2 = actor:GetActiveBoundingBox()
    if type(x1) == "table" and type(y1) == "table" then
        x1, y1, z1, x2, y2, z2 = x1.x, x1.y, x1.z, y1.x, y1.y, y1.z
    end
    if type(x1) == "number" and type(z2) == "number" and z2 > z1 then return x1, y1, z1, x2, y2, z2 end
end

local function CreateSceneModel(panel)
    local model = CreateFrame("ModelScene", nil, panel)
    local actor = model:CreateActor()
    -- Girar alrededor del centro del modelo, no de sus patas: si no, se sale del recuadro al girar
    local centered = actor.SetUseCenterForOrigin ~= nil
    if centered then actor:SetUseCenterForOrigin(true, true, true) end
    -- Una escena nueva no trae luz: de frente y por arriba
    if model.SetLightVisible then
        model:SetLightVisible(true)
        if model.SetLightDirection then model:SetLightDirection(1, 0, -0.6) end
        if model.SetLightAmbientColor then model:SetLightAmbientColor(0.75, 0.75, 0.75) end
        if model.SetLightDiffuseColor then model:SetLightDiffuseColor(0.85, 0.85, 0.85) end
    end
    model.zoom, model.yaw = 1, YAW
    -- true si ya pudo encuadrar (el modelo tarda en cargar: se reintenta en OnUpdate)
    function model:ApplyView()
        local x1, y1, z1, x2, y2, z2 = BoundingBox(actor)
        if not x1 then return false end
        -- La esfera que envuelve la caja: cabe entera gire como gire (alas incluidas)
        local radius = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2 + (z2 - z1) ^ 2) / 2
        -- El campo de vision es el vertical; si el recuadro es mas alto que ancho, manda el horizontal
        local fov = (self.GetCameraFieldOfView and self:GetCameraFieldOfView()) or 0.8
        local w, h = self:GetSize()
        if w and h and h > 0 and w < h then fov = 2 * math.atan(math.tan(fov / 2) * w / h) end
        local distance = radius / math.sin(fov / 2) * FRAME_MARGIN * self.zoom
        -- Con el modelo centrado en su origen, la camara mira a (0, 0, 0); si no, al centro de la caja
        local cz = centered and 0 or (z1 + z2) / 2
        -- Como OrbitCameraMixin: la camara, detras del objetivo segun su orientacion
        self:SetCameraOrientationByYawPitchRoll(0, PITCH, 0)
        -- shift: { izquierda, arriba } en radios del modelo, para los que no tienen el origen en medio
        local shift = self.shift or {}
        self:SetCameraPosition(-math.cos(PITCH) * distance, (shift[1] or 0) * radius,
            cz + math.sin(PITCH) * distance + (shift[2] or 0) * radius)
        actor:SetYaw(math.pi + self.yaw) -- yaw 0 mira hacia +x, lejos de la camara
        return true
    end
    function model:Load(display, zoom, shift)
        self.zoom, self.yaw, self.shift = zoom or 1, YAW, shift
        actor:SetModelByCreatureDisplayID(display)
        self.pending = not self:ApplyView()
    end
    function model:Zoom(delta)
        self.zoom = math.max(0.15, math.min(1.8, self.zoom - delta * 0.1))
        self:ApplyView()
    end
    function model:Rotate(dx)
        self.yaw = self.yaw + dx
        actor:SetYaw(math.pi + self.yaw)
    end
    function model:Tick()
        if self.pending then self.pending = not self:ApplyView() end
    end
    return model
end

local function CreatePlayerModel(panel)
    local model = CreateFrame("PlayerModel", nil, panel)
    model:SetScript("OnModelLoaded", function(self)
        self:SetPortraitZoom(0)
        self:SetCamDistanceScale(self.distance)
    end)
    function model:Load(display)
        self.distance, self.facing = 2, YAW
        self:ClearModel()
        self:SetDisplayInfo(display)
        self:SetPortraitZoom(0)
        self:SetCamDistanceScale(self.distance)
        self:SetFacing(self.facing)
    end
    function model:Zoom(delta)
        self.distance = math.max(0.5, math.min(6, self.distance - delta * 0.3))
        self:SetCamDistanceScale(self.distance)
    end
    function model:Rotate(dx)
        self.facing = self.facing + dx
        self:SetFacing(self.facing)
    end
    function model:Tick() end
    return model
end

-- Modelo: el jefe en grande sobre el arte de la banda, con su nombre abajo
local function CreateModel(page)
    local panel = CreateFrame("Frame", nil, page)
    panel:SetAllPoints()
    local bg = panel:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", -8, 8)
    bg:SetPoint("BOTTOMRIGHT", 8, -6)
    -- Si el cliente no deja montar la escena, el visor de siempre: la ventana no se rompe
    local ok, model = pcall(CreateSceneModel, panel)
    if not ok then
        if ns.db and ns.db.debug then ns.Print("ModelScene: " .. tostring(model)) end
        model = CreatePlayerModel(panel)
    end
    model:SetPoint("TOPLEFT", 0, -4)
    model:SetPoint("BOTTOMRIGHT", 0, 50)
    model:EnableMouseWheel(true)
    model:SetScript("OnMouseWheel", function(self, delta) self:Zoom(delta) end)
    model:EnableMouse(true)
    model:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
    model:SetScript("OnMouseUp", function(self) self.dragX = nil end)
    model:SetScript("OnUpdate", function(self)
        self:Tick()
        if not self.dragX then return end
        local x = GetCursorPosition()
        self:Rotate((x - self.dragX) / 80)
        self.dragX = x
    end)
    -- Sin modelo: el aviso, claro sobre una caja oscura (regla de contraste)
    local none = ns.CreateDarkBox(panel)
    none:SetSize(240, 40)
    none:SetPoint("CENTER", 0, 20)
    none.text = none:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    none.text:SetPoint("CENTER")
    none.text:SetText(L.RAID_NO_MODEL)
    local shadow = panel:CreateTexture(nil, "OVERLAY")
    shadow:SetPoint("BOTTOMLEFT", -8, -6)
    shadow:SetPoint("BOTTOMRIGHT", 8, -6)
    shadow:SetHeight(64)
    ns.SetEJTexture(shadow, "BossNameShadow")
    local title = panel:CreateFontString(nil, "OVERLAY", "QuestTitleFontBlackShadow")
    ns.SetTitleFont(title, 22)
    title:SetTextColor(1, 0.82, 0)
    title:SetPoint("BOTTOM", 0, 22) -- centrado en la sombra, no pegado al borde
    title:SetPoint("LEFT", 8, 0)
    title:SetPoint("RIGHT", -8, 0)
    panel.title, panel.model, panel.none = title, model, none

    function panel:Set(raid, index)
        SetRaidArt(bg, raid, "bg")
        local boss = raid.bosses and raid.bosses[index or 1]
        title:SetText(boss and BossName(boss) or "")
        local display = boss and boss.display
        model:SetShown(display ~= nil)
        none:SetShown(display == nil)
        if display and model.boss ~= boss then
            model.boss = boss
            local ok, err = pcall(model.Load, model, display, boss.modelZoom, boss.modelShift) -- un fallo del visor no rompe la pagina
            if not ok and ns.db and ns.db.debug then ns.Print("Model: " .. tostring(err)) end
        end
    end
    return panel
end

-- Requisito de acceso: la llave, el aviso y los pasos de tu faccion con su estado
-- Como Misiones en las mazmorras: los pasos en la pagina izquierda (en lugar de
-- los jefes) y la hoja de la mision elegida en la derecha. Tambien en el libro de
-- mazmorras (UI/MainFrame.lua): Set / SetDungeon con cualquier tabla con attunement
function ns.CreateAttunePanel(leftPage, rightPage)
    local panel = CreateFrame("Frame", nil, leftPage)
    panel:SetAllPoints()
    local sheet = CreateFrame("Frame", nil, rightPage)
    sheet:SetAllPoints()
    local detail = ns.CreateQuestDetail(sheet)
    -- Un paso de la cadena de la hoja se abre aqui, sin saltar a la mazmorra de esa mision
    panel.stepping = false -- false, no nil (el marco de los tests se inventa los campos nil)
    detail.onStep = function(id)
        panel.stepping = true
        panel:Select(id)
    end
    local frameSetShown = panel.SetShown
    function panel:SetShown(shown)
        frameSetShown(self, shown)
        sheet:SetShown(shown)
    end
    local header = ns.CreatePaperHeader(panel, L.RAID_TAB_ATTUNE)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    -- La cadena de la faccion del selector (Ambas: la de tu personaje)
    local faction = ns.CreateFactionToggle(panel, 18)
    faction:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -2, 6)
    local key = ns.PaperText(panel, "GameFontBlack", ns.INK)
    key:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -6)
    key:SetPoint("RIGHT")
    local warn = ns.CreateDarkBox(panel, 10)
    warn:SetPoint("TOPLEFT", key, "BOTTOMLEFT", -2, -6)
    warn:SetPoint("RIGHT")
    warn.text = warn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    warn.text:SetPoint("TOPLEFT", 8, -7)
    warn.text:SetPoint("RIGHT", -8, 0)
    warn.text:SetJustifyH("LEFT")
    warn.text:SetTextColor(unpack(ns.TEXT_ON_DARK))
    local area = CreateFrame("Frame", nil, panel)
    area:SetPoint("BOTTOMRIGHT")
    -- El camino como un esquema: una caja por paso unida a la siguiente por una linea (verde si
    -- ese paso ya esta hecho). Arriba, el nivel que hace falta. Cajas oscuras con el texto claro
    -- (regla de contraste); el borde dice el estado: verde hecha, dorado la siguiente, gris el resto
    local NODE_H, GAP = 42, 14
    local GREEN, GOLD, GREY = { 0.35, 0.8, 0.3 }, { 1, 0.78, 0.2 }, { 0.42, 0.38, 0.32 }
    local function Line(row, top)
        local l = row:CreateTexture(nil, "BACKGROUND")
        l:SetWidth(3)
        l:SetPoint("TOP", row, "TOP", 0, top and 0 or -(GAP / 2 + NODE_H))
        l:SetHeight(GAP / 2) -- media separacion por arriba y por abajo: se juntan con la de la caja vecina
        return l
    end
    local steps
    steps = ns.CreateScrollList(area, NODE_H + GAP, function(row)
        row.up, row.down = Line(row, true), Line(row, false)
        local box = CreateFrame("Frame", nil, row, "BackdropTemplate")
        box:SetPoint("TOPLEFT", 30, -GAP / 2)
        box:SetPoint("TOPRIGHT", -30, -GAP / 2)
        box:SetHeight(NODE_H)
        box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        box:EnableMouse(false)
        row.box = box
        row.status = box:CreateTexture(nil, "ARTWORK")
        row.status:SetSize(24, 24)
        row.status:SetPoint("LEFT", 10, 0)
        row.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.title:SetPoint("TOPLEFT", 42, -7)
        row.title:SetPoint("RIGHT", -10, 0) -- la etiqueta aun no existe: Update lo ancla a ella
        row.title:SetJustifyH("LEFT")
        row.title:SetWordWrap(false)
        row.info = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.info:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -3)
        row.info:SetPoint("RIGHT", -10, 0)
        row.info:SetJustifyH("LEFT")
        row.info:SetWordWrap(false)
        row.info:SetTextColor(0.72, 0.7, 0.65)
        -- La elegida: franja dorada a la izquierda, fondo mas claro y halo dorado alrededor
        row.accent = box:CreateTexture(nil, "ARTWORK")
        row.accent:SetPoint("TOPLEFT", 3, -3)
        row.accent:SetPoint("BOTTOMLEFT", 3, 3)
        row.accent:SetWidth(4)
        row.accent:SetColorTexture(1, 0.78, 0.2, 1)
        row.glow = row:CreateTexture(nil, "BACKGROUND", nil, 1)
        row.glow:SetPoint("TOPLEFT", box, "TOPLEFT", -6, 6)
        row.glow:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 6, -6)
        row.glow:SetColorTexture(1, 0.75, 0.2, 0.22)
        -- Etiqueta a la derecha: "Siguiente" en el paso que te toca, la marca en los hechos
        row.tag = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.tag:SetPoint("TOPRIGHT", -10, -8)
        local hl = box:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.85, 0.5, 0.06)
        row.hl = hl
        row:SetScript("OnClick", function(self)
            if not self.questID then return end
            if ns.LinkQuestOnModifiedClick(self.questID) then return end
            if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_QUEST_LIST_SELECT) end
            panel.stepping = false
            panel:Select(self.questID)
        end)
        row:SetScript("OnEnter", function(self)
            if not self.questID then return end
            self.hl:Show()
            local status, reason = ns.QuestStatus(self.questID)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(ns.QuestTitle(self.questID), 1, 0.82, 0)
            GameTooltip:AddLine(ns.StatusMarkup(status, 16) .. " " .. ns.STATUS_COLOR[status].light
                .. L["STATUS_" .. status] .. (reason and (": " .. reason) or "") .. "|r")
            GameTooltip:AddLine(L.CLICK_DETAILS, 0.5, 0.8, 1)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
        hl:Hide()
    end, function(row, item)
        local function Color(tex, col, a) tex:SetColorTexture(col[1], col[2], col[3], a or 0.9) end
        row.questID = item.id
        row.up:SetShown(not item.first)
        row.down:SetShown(not item.last)
        Color(row.up, item.prevDone and GREEN or GREY)
        Color(row.down, item.done and GREEN or GREY)
        local selected = item.id ~= nil and item.id == panel.questID
        local border = selected and GOLD or item.done and GREEN or item.current and GOLD or GREY
        if selected then
            row.box:SetBackdropColor(0.22, 0.15, 0.05, 0.97)
        else
            row.box:SetBackdropColor(0.06, 0.04, 0.02, 0.82)
        end
        row.box:SetBackdropBorderColor(border[1], border[2], border[3], (selected or item.current) and 1 or 0.7)
        row.accent:SetShown(selected)
        row.glow:SetShown(selected)
        row.tag:SetText(item.done and ("|cff60e060" .. L.STATUS_COMPLETED .. "|r")
            or item.current and ("|cffffd100" .. L.ATTUNE_NEXT .. "|r") or "")
        row.title:ClearAllPoints()
        if item.level then -- primer paso: el nivel, con tu nivel debajo
            row.status:SetTexture("Interface\\Icons\\Achievement_Level_60")
            row.status:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            row.title:SetPoint("TOPLEFT", 42, -7)
            row.title:SetPoint("RIGHT", row.tag, "LEFT", -6, 0)
            row.title:SetText(L.ATTUNE_LEVEL:format(item.level))
            row.title:SetTextColor(item.done and 0.55 or 1, item.done and 0.9 or 0.82, item.done and 0.45 or 0)
            row.info:SetText(L.ATTUNE_YOUR_LEVEL:format(UnitLevel("player")))
            return
        end
        row.status:SetTexCoord(0, 1, 0, 1)
        row.title:SetPoint("TOPLEFT", 42, -7)
        row.title:SetPoint("RIGHT", row.tag, "LEFT", -6, 0)
        local id = item.id
        ns.SetStatusIcon(row.status, ns.QuestStatus(id))
        local where = ns.QuestWhere(id, 14)
        row.title:SetText(item.n .. ". " .. (where and (where .. " ") or "") .. ns.QuestTitle(id))
        if selected then row.title:SetTextColor(1, 1, 1)
        elseif item.done then row.title:SetTextColor(0.55, 0.9, 0.45)
        else row.title:SetTextColor(1, 0.82, 0) end
        local q = ns.Quests[id] or {}
        local starts = ns.QuestPlaces(id, "starts")[1]
        local info = L.LEVEL .. " " .. (q.level or "?")
        if starts then info = info .. SEP .. L.STARTS .. " " .. ns.PlaceName(starts) end
        row.info:SetText(info)
    end)

    function panel:Set(raid)
        local a = raid.attunement
        local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(a.item) or a.itemName
        key:SetText(L.RAID_ATTUNE_KEY:format(name))
        -- Mazmorras: basta con que la lleve uno. Bandas: sin aviso (la cadena se ve abajo)
        warn:SetShown(not a.warning)
        area:ClearAllPoints()
        area:SetPoint("BOTTOMRIGHT")
        if a.warning then
            area:SetPoint("TOPLEFT", key, "BOTTOMLEFT", 0, -6)
        else
            warn.text:SetText(L.ATTUNE_ONE_KEY)
            warn:SetHeight(warn.text:GetStringHeight() + 14)
            area:SetPoint("TOPLEFT", warn, "BOTTOMLEFT", 2, -6)
        end
        faction:Sync()
        local side = ns.FactionFilter and ns.FactionFilter() or UnitFactionGroup("player")
        local ids = ns.RaidAttunement(raid, side) or {}
        -- Arriba, el nivel minimo del primer paso; luego cada paso, con el siguiente por hacer en dorado
        local items, current = {}, nil
        local first = ns.Quests[ids[1] or 0] or {}
        local need = first.minLevel or first.level
        if need then
            items[1] = { level = need, done = UnitLevel("player") >= need, first = true }
        end
        for n, id in ipairs(ids) do
            local done = ns.QuestStatus(id) == ns.STATUS_COMPLETED
            local prev = items[#items]
            local it = { n = n, id = id, done = done, prevDone = prev and prev.done, first = #items == 0 }
            if not done and not current then current, it.current = id, true end
            items[#items + 1] = it
        end
        if #items > 0 then items[#items].last = true end
        if items[1] and items[1].level and not items[1].done then items[1].current = true end
        -- Sin paso elegido (o de la otra faccion): el primero sin hacer
        local found = false
        for _, it in ipairs(items) do if it.id and it.id == self.questID then found = true end end
        if not found and not (self.stepping and self.questID) then
            self.stepping = false
            self.questID = current or ids[1]
        end
        steps:SetItems(items)
        self.items = items
        detail.dungeon = self.questID and ns.DungeonOfQuest(self.questID)
        detail:Show(self.questID)
    end

    function panel:SetDungeon(d) self:Set(d) end

    function panel:Select(id)
        self.questID = id
        ns.RefreshUI()
    end
    return panel
end

local function CreatePage(parent, section)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()
    local bg = page:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    ns.SetSkin(bg, "book")
    local spine = ns.BOOK and ns.BOOK.spine or 392

    -- Cabecera de la pagina izquierda: icono, nombre y tamano/fecha (como el libro
    -- de las mazmorras); el icono vuelve al resumen de la banda
    local band = page:CreateTexture(nil, "BORDER")
    band:SetPoint("TOPLEFT", 0, -11)
    band:SetSize(386, 60)
    if CreateColor and band.SetGradient then
        band:SetColorTexture(1, 1, 1, 1)
        band:SetGradient("HORIZONTAL", CreateColor(0.08, 0.05, 0.02, 0.92), CreateColor(0.08, 0.05, 0.02, 0.55))
    else
        band:SetColorTexture(0.08, 0.05, 0.02, 0.85)
    end
    local iconButton = CreateFrame("Button", nil, page)
    iconButton:SetSize(64, 61)
    iconButton:SetPoint("TOPLEFT", 0, -3)
    page.icon = iconButton:CreateTexture(nil, "BACKGROUND")
    page.icon:SetSize(40, 40)
    page.icon:SetPoint("CENTER")
    page.icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    local ring = iconButton:CreateTexture(nil, "OVERLAY")
    ring:SetAllPoints()
    ns.SetEJTexture(ring, "BossModelButton")
    iconButton:SetScript("OnClick", function()
        section.boss, section.tab = nil, "overview"
        ns.RefreshUI()
    end)
    ns.AddTooltip(iconButton, L.TAB_OVERVIEW)
    page.title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    page.title:SetPoint("TOPLEFT", iconButton, "TOPRIGHT", 2, -17)
    page.title:SetPoint("RIGHT", page, "LEFT", ns.TITLE_RIGHT or 316, 0) -- a la derecha, las flechas (UI/MainFrame.lua)
    page.title:SetJustifyH("LEFT")
    page.title:SetWordWrap(false)
    page.title:SetTextColor(unpack(ns.TITLE_LIGHT))
    page.subtitle = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    page.subtitle:SetPoint("TOPLEFT", iconButton, "BOTTOMRIGHT", 2, 8)
    page.subtitle:SetPoint("RIGHT", page, "LEFT", 380, 0)
    page.subtitle:SetWordWrap(false)

    local left = CreateFrame("Frame", nil, page)
    left:SetPoint("TOPLEFT", 22, -76)
    left:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", 382, 16)
    page.bossArea = CreateFrame("Frame", nil, left)
    page.bossArea:SetAllPoints()
    page.bosses = CreateBossList(page.bossArea, function(index)
        section.boss = index
        if section.tab == "attune" or section.tab == "quests" then section.tab = "overview" end
        ns.RefreshUI()
    end)
    page.none = ns.PaperText(page.bossArea, "QuestFont")
    page.none:SetPoint("TOP", 0, -30)
    page.none:SetWidth(320)
    page.none:SetJustifyH("CENTER")
    page.none:SetText(L.RAID_NO_BOSSES)

    local right = CreateFrame("Frame", nil, page)
    right:SetPoint("TOPLEFT", spine + 20, -24)
    right:SetPoint("BOTTOMRIGHT", -26, 18)
    page.panels = { overview = CreateOverview(right), loot = CreateLoot(right, section), model = CreateModel(right),
        map = CreateMapPanel(page), attune = ns.CreateAttunePanel(left, right), quests = CreateQuests(left, right), sets = ns.CreateSetsPanel(right),
        unlock = ns.CreateRaidGatePanel(right) } -- los jefes tras la puerta (UI/RaidExtras.lua)

    -- Pestanas del borde derecho, las del Diario (como las del libro de mazmorras)
    page.tabs = {}
    local labels = { overview = L.TAB_OVERVIEW, loot = L.LOOT, model = L.TAB_MODEL, quests = L.TAB_QUESTS, attune = L.RAID_TAB_ATTUNE,
        sets = L.LOOT_SETS, unlock = L.GATE_TAB }
    local previous
    for _, key in ipairs(TABS) do
        local tab = CreateFrame("Button", nil, page)
        tab:SetSize(63, 57)
        tab:SetFrameLevel(page:GetFrameLevel() + 20) -- encima del borde de la ventana
        if previous then
            tab:SetPoint("TOP", previous, "BOTTOM", 0, 2)
        else
            tab:SetPoint("TOPLEFT", page, "TOPRIGHT", -12, -35)
        end
        tab.bg = tab:CreateTexture(nil, "BACKGROUND")
        tab.bg:SetAllPoints()
        local hl = tab:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        ns.SetEJTexture(hl, "TabHighlight")
        hl:SetBlendMode("ADD")
        tab.icon = tab:CreateTexture(nil, "OVERLAY")
        if SIDE_ICON[key] then
            tab.icon:SetSize(48, 43)
            tab.icon:SetPoint("RIGHT", -6, 0)
        else
            tab.icon:SetSize(30, 30)
            tab.icon:SetPoint("CENTER", -2, 0)
            tab.icon:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        end
        function tab:Select(on)
            self.selected = on
            ns.SetEJTexture(self.bg, on and "TabDown" or "TabUp")
            if SIDE_ICON[key] then
                ns.SetEJTexture(self.icon, SIDE_ICON[key] .. (on and "Down" or "Up"))
            else
                self.icon:SetDesaturated(not on)
                self.icon:SetAlpha(on and 1 or 0.75)
            end
        end
        tab:Select(false)
        tab:SetScript("OnClick", function()
            if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
            section.tab = key
            ns.RefreshUI()
        end)
        ns.AddTooltip(tab, labels[key])
        page.tabs[key] = tab
        previous = tab
    end

    function page:SetRaid(raid, index, tab)
        -- Icono redondo (con mascara: SetTexCoord no vale): la cara del primer jefe
        -- con modelo o, si no, el icono de banda del buscador de grupos
        local face = nil
        for _, boss in ipairs(raid.bosses or {}) do if boss.display then face = boss break end end
        if face then ns.SetBossPortrait(self.icon, face) else self.icon:SetTexture(RAID_ICON) end
        self.title:SetText(ns.DungeonName(raid))
        self.subtitle:SetText(L.RAID_PLAYERS:format(raid.size) .. SEP .. WhenText(raid))
        local items, bosses = {}, raid.bosses or {}
        local total = 0 -- sin la fila de bichos
        for _, boss in ipairs(bosses) do if not boss.kind then total = total + 1 end end
        local gated = {}
        for _, i in ipairs(raid.gate and raid.gate.bosses or {}) do gated[i] = true end
        local week = ns.RaidWeek(raid)
        for i, boss in ipairs(bosses) do
            items[i] = { index = i, boss = boss, total = total, selected = i == index, gated = gated[i] and not ns.GateOpen(raid),
                killed = week and week.killed[i] or false }
        end
        self.bosses:SetItems(items)
        self.none:SetShown(#items == 0)
        -- La pestana de acceso solo si la banda lo pide
        local attune = raid.attunement ~= nil
        self.tabs.attune:SetShown(attune)
        if attune then
            self.tabs.attune.icon:SetTexture(C_Item and C_Item.GetItemIconByID
                and C_Item.GetItemIconByID(raid.attunement.item) or KEY_ICON)
        end
        -- Conjuntos solo si alguno tiene pieza aqui (Onyxia: los cascos de Tier 2 y otros)
        local hasSets = #ns.ItemSetsIn(raid) > 0
        self.tabs.sets:SetShown(hasSets)
        if hasSets then self.tabs.sets.icon:SetTexture(ns.ItemSetsIcon(raid)) end
        -- Los jefes tras una puerta (Barrow Deeps): su pestana con el icono del primer fragmento
        local gate = raid.gate ~= nil
        self.tabs.unlock:SetShown(gate)
        if gate then
            self.tabs.unlock.icon:SetTexture(C_Item and C_Item.GetItemIconByID
                and C_Item.GetItemIconByID(raid.gate.shards[1]) or KEY_ICON)
        end
        local quests = raid.quests ~= nil
        self.tabs.quests:SetShown(quests)
        self.tabs.quests.icon:SetTexture(QUEST_ICON)
        if tab == "quests" and not quests then tab = "overview" end
        ns.StackSideTabs(self.tabs, TABS, self)
        if tab == "unlock" and not gate then tab = "overview" end
        if tab == "sets" and not hasSets then tab = "overview" end
        if tab == "attune" and not attune then tab = "overview" end
        if tab == "map" and not ns.DungeonMaps(raid) then tab = "overview" end
        self.bossArea:SetShown(tab ~= "attune" and tab ~= "quests" and tab ~= "map")
        for _, key in ipairs(PANELS) do self.panels[key]:SetShown(key == tab) end
        for _, key in ipairs(TABS) do self.tabs[key]:Select(key == tab) end
        self.panels[tab]:Set(raid, index)
        return tab
    end
    return page
end

-- ------------------------------------------
-- Seccion
-- ------------------------------------------

function ns.CreateRaidsSection(parent)
    local section = { search = true, tab = "overview" }
    section.frame = CreateFrame("Frame", nil, parent)
    section.frame:SetAllPoints()
    local home = CreateHome(section.frame, function(raid)
        section.raid, section.boss, section.tab = raid, nil, "overview"
        ns.RefreshUI()
    end)
    local page = CreatePage(section.frame, section)
    section.home, section.page = home, page

    -- Abre la pagina de una banda desde otra seccion (noticias de Viajes)
    function ns.ShowRaid(raid, boss, tab, questID)
        if questID then page.panels.quests.questID = questID end
        section.raid, section.boss, section.tab = raid, boss, tab or "overview"
        ns.ShowSection("raids")
    end

    function section:Refresh()
        AskWeek() -- progreso de la semana (llega con UPDATE_INSTANCE_INFO)
        -- Escribir en el buscador vuelve a la cuadricula, como en Mazmorras
        local search = ns.GetSearch and ns.GetSearch() or ""
        if search ~= "" and search ~= self.lastSearch then self.raid = nil end
        self.lastSearch = search
        -- Modo aventura: una banda bloqueada no abre su pagina por ningun camino
        if self.raid and ns.IsDungeonLocked(self.raid) and not (self.tab == "attune" and self.raid.attunement) then
            ns.Print(ns.LockedHint(self.raid))
            self.raid, self.boss = nil, nil
        end
        home:SetShown(self.raid == nil)
        page:SetShown(self.raid ~= nil)
        if self.raid then
            self.tab = page:SetRaid(self.raid, self.boss, self.tab or "overview")
            return
        end
        local cards = ns.RaidCards(search)
        local rows = {}
        for i, c in ipairs(cards) do
            local r = math.floor((i - 1) / COLS) + 1
            rows[r] = rows[r] or {}
            rows[r][#rows[r] + 1] = c
        end
        home.list:SetItems(rows)
        home.empty:SetShown(#cards == 0)
        -- La proxima que abre, con su fecha y cuenta atras; si ya estan todas abiertas, cuantas hay
        local next, open = nil, 0
        for _, raid in ipairs(ns.Raids or {}) do
            local left = ns.RaidSecondsLeft(raid)
            if left and left > 0 then next = next or raid else open = open + 1 end
        end
        home.subtitle:SetText(next and L.RAID_OPENS:format(ns.FormatRaidDate(next.unlock)) or L.RAID_OPEN_COUNT:format(open))
        home.countRaid = next or false -- false, no nil (el marco de los tests se inventa los campos nil)
        home.UpdateCountdown()
    end

    function section:Crumbs()
        if not self.raid then return end
        local raid = self.raid
        -- Como en Mazmorras: la banda con el desplegable de todas y el jefe con el de los suyos
        local function Entry(text, id, action)
            return { text = text, id = id, func = function() ns.ui.nav.key = nil; action() end }
        end
        local crumbs = { { name = ns.DungeonName(raid), OnClick = function()
            section.boss, section.tab = nil, "overview"
            ns.RefreshUI()
        end, listFunc = function()
            local list = {}
            for i, r in ipairs(ns.Raids) do
                list[i] = Entry(ns.DungeonName(r), i, function() section:Open(r) end)
            end
            return list
        end } }
        local boss = self.boss and raid.bosses[self.boss]
        if boss then crumbs[2] = { name = BossName(boss), listFunc = function()
            local list = {}
            for i, b in ipairs(raid.bosses) do
                list[i] = Entry(BossName(b), i, function() section.boss = i; ns.RefreshUI() end)
            end
            return list
        end } end
        if self.tab == "map" then crumbs[#crumbs + 1] = { name = L.MAP } end
        return crumbs
    end

    function section:Home()
        self.raid, self.boss = nil, nil
    end

    -- Otra banda en la misma pestana (si la tiene; si no, SetRaid vuelve al Resumen)
    function section:Open(raid)
        self.raid, self.boss = raid, nil
        ns.RefreshUI()
    end

    -- Flechas de anterior y siguiente de la barra de arriba (UI/MainFrame.lua), como en Mazmorras
    section.stepTitles = { L.PREV_RAID, L.NEXT_RAID }
    function section:CanStep() return self.raid ~= nil end
    function section:Neighbour(delta)
        for i, r in ipairs(ns.Raids) do
            if r == self.raid then return ns.Raids[i + delta] end
        end
    end
    function section:Step(delta)
        local r = self:Neighbour(delta)
        if r then self:Open(r) end
    end

    return section
end

-- ------------------------------------------
-- Icono de Onyxia en la portada de Mazmorras
-- ------------------------------------------
-- Su cara redonda junto al historial: abre el requisito de acceso de tu faccion
-- en Bandas (la pestana elige sola el primer paso sin hacer). Sale al llegar al
-- nivel del primer paso y se va con el ultimo hecho (ns.db.onyxiaIcon "auto"); "show" siempre, "hide" nunca.
-- Clic derecho: ocultarlo (Opciones > Modo aventura lo devuelve).

local function OnyxiaRaid()
    for _, raid in ipairs(ns.Raids or {}) do
        if raid.key == "ONYXIA" then return raid end
    end
end

function ns.OnyxiaIconShown()
    local mode, raid = ns.db.onyxiaIcon, OnyxiaRaid()
    if not raid or mode == "hide" then return false end
    if mode == "show" then return true end
    local chain = raid.attunement[UnitFactionGroup("player") == "Horde" and "Horde" or "Alliance"]
    if not chain or (chain[#chain] and ns.IsQuestDone(chain[#chain])) then return false end -- ya con acceso
    local first = ns.Quests[chain[1]]
    return UnitLevel("player") >= (first and first.minLevel or 0)
end

function ns.CreateOnyxiaButton(parent)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(28, 28)
    local portrait = button:CreateTexture(nil, "ARTWORK")
    portrait:SetAllPoints()
    local raid = OnyxiaRaid()
    if raid then ns.SetBossPortrait(portrait, raid.bosses[1]) end
    local hl = button:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.2)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button.padAlt = "PAD_HIDE" -- con mando (UI/GamepadNav.lua)
    button:SetScript("OnClick", function(_, mouse)
        GameTooltip:Hide()
        if mouse == "RightButton" then
            ns.db.onyxiaIcon = "hide"
            return ns.RefreshUI()
        end
        if raid then ns.ShowRaid(raid, nil, "attune") end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(L.ONYXIA_ICON, 1, 0.82, 0)
        GameTooltip:AddLine(L.ONYXIA_ICON_TIP, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    function button:Update() self:SetShown(ns.OnyxiaIconShown()) end
    return button
end
