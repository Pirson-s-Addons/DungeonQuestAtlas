local _, ns = ...
local L, K = ns.L, ns.Kit

-- ==========================================
-- MODO DE LA GUIA: ATLAS COMPLETO O MODO AVENTURA
-- ==========================================
-- Cada personaje lo elige en una ventana que sale una vez al entrar al juego
-- (y con /dqa mode; tambien en Opciones). ns.char.journalMode: "full" o "rpg".
--   - Atlas completo: todo abierto, como siempre.
--   - Modo aventura: cada mazmorra empieza bloqueada (tarjeta a oscuras con
--     candado, su pagina no se abre) hasta que este personaje mata a su jefe
--     final. Una barra en la portada mide el viaje: QUEST_POINTS por mision de
--     mazmorra hecha y PAGE_POINTS por pagina desbloqueada.
-- Los desbloqueos se apuntan siempre (ns.char.unlocked), tambien en el atlas
-- completo: pasar a aventura mas tarde no pierde lo ya hecho.

local QUEST_POINTS, PAGE_POINTS = 5, 10
ns.JOURNEY_POINTS = { quest = QUEST_POINTS, page = PAGE_POINTS }

-- Jefe final de cada mazmorra (y banda): el ultimo jefe de verdad de Data/Bosses.lua,
-- salvo donde la lista pone otro detras (nombre ingles)
local FINAL = {
    DM = "Edwin VanCleef",
    RFD = "Amnennar the Coldbringer",
    LORDAERON = "Rath'mael",
    STOCKS = "Bazil Thredd",
    HYJAL = "The Wild King",
}

function ns.FinalBoss(d)
    local want, last = FINAL[d.key], nil
    -- Bandas (d.size): sus jefes van en Data/Raids.lua; el ultimo de verdad (sin la fila de bichos)
    for _, boss in ipairs((d.size and d.bosses) or ns.Bosses[d.key] or {}) do
        if boss.kind == nil and not boss.optional then -- los opcionales (Umbrinoth) no cierran nada
            if boss.name == want then return boss end
            last = boss
        end
    end
    return last
end

function ns.IsRPGMode()
    return ns.char ~= nil and ns.char.journalMode == "rpg"
end

-- Las que aun no tienen jefes (no abren en la beta) no se bloquean: no habria
-- con que abrirlas
function ns.IsDungeonLocked(d)
    return d ~= nil and ns.IsRPGMode() and not ns.IsUnlocked(d.key) and ns.FinalBoss(d) ~= nil
end

-- Desbloqueada por este personaje o, con "Desbloqueos de cuenta", por cualquiera
-- de la cuenta (ns.db.unlocked se apunta siempre)
function ns.IsUnlocked(key)
    return ns.char.unlocked[key] or (ns.db.rpgAccount and ns.db.unlocked[key]) or false
end

-- "Ver misiones de las bloqueadas": su pagina se abre, pero solo en Misiones
function ns.CanPeekQuests(d)
    return ns.db.rpgShowQuests and ns.IsDungeonLocked(d)
end

-- Bloqueada del todo: su pagina no se abre por ningun camino
function ns.IsPageClosed(d)
    return ns.IsDungeonLocked(d) and not ns.db.rpgShowQuests
end

function ns.SetJournalMode(mode)
    ns.char.journalMode = mode == "rpg" and "rpg" or "full"
    ns.RefreshUI()
end

-- Tooltip y chat de una tarjeta bloqueada
function ns.LockedHint(d)
    local boss = ns.FinalBoss(d)
    return L.RPG_LOCKED_TIP:format(boss and ns.BossName(boss, d) or "?")
end

-- ------------------------------------------
-- Barra del viaje (cabecera de la portada)
-- ------------------------------------------

function ns.JourneyProgress()
    local faction = UnitFactionGroup("player")
    local quests, questTotal, pages, pageTotal = 0, 0, 0, 0
    for _, d in ipairs(ns.Dungeons) do
        if ns.FinalBoss(d) then
            pageTotal = pageTotal + 1
            if ns.IsUnlocked(d.key) then pages = pages + 1 end
        end
        local done, total = ns.DungeonProgress(d, faction)
        quests, questTotal = quests + done, questTotal + total
    end
    return quests * QUEST_POINTS + pages * PAGE_POINTS, questTotal * QUEST_POINTS + pageTotal * PAGE_POINTS,
        quests, questTotal, pages, pageTotal
end

-- ------------------------------------------
-- Aviso de pagina desbloqueada
-- ------------------------------------------
-- Como un logro: aparece arriba, suena la fanfarria, se queda mientras tengas
-- el raton encima y se va solo. Clic: la pagina de esa mazmorra.

local toast
local function CreateToast()
    local t = CreateFrame("Button", "DungeonQuestAtlasUnlockToast", UIParent)
    t:SetSize(338, 72)
    t:SetPoint("TOP", 0, -150)
    t:SetFrameStrata("FULLSCREEN_DIALOG")
    t:Hide()
    -- El aviso de «mazmorra completada» del juego, con su ilustración
    t.art = t:CreateTexture(nil, "BACKGROUND")
    t.art:SetSize(52, 52)
    t.art:SetPoint("LEFT", 10, 0)
    K.Atlas(t, "ui-lfg-dungeontoast", 338, 72, "BORDER"):SetPoint("CENTER")
    t.header = K.Line1(t, 11, "white")
    t.header:SetPoint("TOPLEFT", 78, -17)
    t.header:SetPoint("RIGHT", -16, 0)
    t.name = K.Text(t, 16, "gold", "title")
    t.name:SetPoint("TOPLEFT", 78, -33)
    t.name:SetPoint("RIGHT", -16, 0)
    t.name:SetMaxLines(1)

    local fadeIn = t:CreateAnimationGroup()
    local a = fadeIn:CreateAnimation("Alpha")
    a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.3)
    t.fadeIn = fadeIn
    local fadeOut = t:CreateAnimationGroup()
    local b = fadeOut:CreateAnimation("Alpha")
    b:SetFromAlpha(1); b:SetToAlpha(0); b:SetDuration(1)
    fadeOut:SetScript("OnFinished", function() t:Hide() end)
    t.fadeOut = fadeOut

    t:SetScript("OnUpdate", function(self, elapsed)
        if self:IsMouseOver() then return end
        self.left = self.left - elapsed
        if self.left <= 0 and not self.fadeOut:IsPlaying() then self.fadeOut:Play() end
    end)
    t:SetScript("OnEnter", function(self)
        self.fadeOut:Stop()
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(L.RPG_TOAST_HINT, 1, 1, 1)
        GameTooltip:Show()
    end)
    t:SetScript("OnLeave", GameTooltip_Hide)
    t:SetScript("OnClick", function(self)
        GameTooltip:Hide()
        self:Hide()
        if self.dungeon then (self.dungeon.size and ns.OpenRaid or ns.OpenDungeon)(self.dungeon) end -- banda o mazmorra
    end)
    return t
end

local function ShowToast(d)
    toast = toast or CreateToast()
    toast.dungeon = d
    toast.header:SetText(L.RPG_UNLOCKED)
    toast.name:SetText(ns.DungeonName(d))
    K.SetArt(toast.art, d, 52, 52)
    toast.left = 6
    toast.fadeOut:Stop()
    toast:Show()
    toast.fadeIn:Play()
    -- Fanfarria de logro (UI_Alert_AchievementGained); si el cliente no la tiene, la de mision
    if not (pcall(PlaySound, 12891, "Master")) and SOUNDKIT then pcall(PlaySound, SOUNDKIT.IG_QUEST_LIST_COMPLETE) end
end

-- Lo llama Core/BossKills.lua con cada jefe que muere
function ns.OnBossKilled(d, boss)
    if ns.char.unlocked[d.key] or boss ~= ns.FinalBoss(d) then return end
    local was = ns.IsUnlocked(d.key)
    ns.char.unlocked[d.key] = true
    ns.db.unlocked[d.key] = true
    if ns.IsRPGMode() and not was then
        ns.Print("|cff40ff40" .. L.RPG_UNLOCKED_MSG:format(ns.DungeonName(d)) .. "|r")
        ShowToast(d)
    end
end

-- Mazmorra hecha antes de instalar el addon: se desbloquea a mano (Mayus + clic derecho
-- en su tarjeta, UI/Pages.lua)
function ns.MarkDungeonDone(d)
    ns.char.unlocked[d.key] = true
    ns.db.unlocked[d.key] = true
    ns.Print(L.RPG_MARKED_DONE:format(ns.DungeonName(d)))
    if ns.RefreshUI then ns.RefreshUI() end
end

-- Legacy Challenges de Forever (logros de la cuenta, Blizzard_LegacySystem): los logros cuyos
-- criterios nombran mazmorras (3 o mas, y casi todos) desbloquean las que tienen el criterio
-- hecho. Por nombre, en el idioma del cliente o en ingles, sin signos ni "the": asi casan
-- tambien las alas ("Scarlet Monastery: Graveyard" con "Scarlet Monastery (Graveyard)").
-- Ademas guarda, por mazmorra, los logros en que cuenta y si su criterio esta hecho
-- (ns.LegacyAccount: el escudo de Legado de las tarjetas, UI/Pages.lua).
local function NormName(s)
    s = (s or ""):lower():gsub("[%(%):,%.]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return (s:gsub("^the ", ""))
end
local legacyAccount = { done = {}, ach = {} }
function ns.LegacyAccount() return legacyAccount end
function ns.LegacyUnlocks()
    if type(GetCategoryList) ~= "function" or type(GetCategoryNumAchievements) ~= "function"
        or type(GetAchievementNumCriteria) ~= "function" or type(GetAchievementCriteriaInfo) ~= "function" then
        return {}
    end
    local byName, twice = {}, {}
    for _, d in ipairs(ns.Dungeons) do
        for _, name in ipairs({ NormName(ns.DungeonName(d)), NormName(d.name) }) do
            if name ~= "" then
                if byName[name] and byName[name] ~= d then twice[name] = true end
                byName[name] = d
            end
        end
    end
    local found = {}
    local account = { done = {}, ach = {} }
    local okL, cats = pcall(GetCategoryList)
    for _, cat in ipairs(okL and type(cats) == "table" and cats or {}) do
        local okN, n = pcall(GetCategoryNumAchievements, cat, true)
        for i = 1, okN and tonumber(n) or 0 do
            local okA, id, achName, _, whole = pcall(GetAchievementInfo, cat, i)
            local okC, count = pcall(GetAchievementNumCriteria, okA and id or 0)
            local hits, done, seen = 0, {}, {}
            for j = 1, okA and okC and tonumber(count) or 0 do
                local ok, text, _, isDone = pcall(GetAchievementCriteriaInfo, id, j)
                local name = ok and NormName(text)
                local d = name and not twice[name] and byName[name]
                if d then
                    hits = hits + 1
                    seen[#seen + 1] = { d = d, done = (isDone or whole) and true or false }
                    if isDone or whole then done[#done + 1] = d end
                end
            end
            if hits >= 3 and hits >= (tonumber(count) or 0) * 0.6 then
                for _, d in ipairs(done) do found[d.key] = d end
                for _, e in ipairs(seen) do
                    local list = account.ach[e.d.key] or {}
                    account.ach[e.d.key] = list
                    list[#list + 1] = { name = type(achName) == "string" and achName or "", done = e.done }
                    if e.done then account.done[e.d.key] = true end
                end
            end
        end
    end
    legacyAccount = account
    return found
end

local function ApplyLegacy()
    if not (ns.char and ns.db) then return end
    local names = {}
    for key, d in pairs(ns.LegacyUnlocks()) do
        if not ns.char.unlocked[key] then names[#names + 1] = ns.DungeonName(d) end
        ns.char.unlocked[key] = true
        ns.db.unlocked[key] = true
    end
    if #names > 0 then
        table.sort(names)
        if ns.IsRPGMode() then ns.Print(L.RPG_LEGACY_UNLOCKED:format(table.concat(names, ", "))) end
    end
    if ns.RefreshUI then ns.RefreshUI() end -- tambien el escudo de Legado de las tarjetas
end
ns.ApplyLegacyUnlocks = ApplyLegacy

-- ------------------------------------------
-- Ventana para elegir el modo
-- ------------------------------------------

local chooser
-- Un pergamino en el tablón de tu facción, con su cuadro
local function OptionCard(root, x, art, title, desc, mode)
    local c = K.Parchment(root, 296, 340)
    c:SetPoint("TOPLEFT", x, -46)
    local pic = K.Picture(c, 246, 104)
    pic:SetPoint("TOP", 0, -32)
    pic:SetArt(ns.DungeonByKey[art])
    c.title = K.Line1(c, 22, "head", "title")
    c.title:SetPoint("TOP", pic, "BOTTOM", 0, -14)
    c.title:SetWidth(250)
    c.title:SetJustifyH("CENTER")
    c.title:SetText(L[title])
    c.desc = K.Text(c, 13)
    c.desc:SetPoint("TOP", c.title, "BOTTOM", 0, -8)
    c.desc:SetWidth(238)
    c.desc:SetJustifyH("CENTER")
    c.desc:SetText(L[desc])
    c.pick = K.Button(c, "red", L.MODE_CHOOSE, function()
        ns.SetJournalMode(mode)
        chooser:Hide()
    end)
    c.pick:SetPoint("BOTTOM", 0, 22)
    return c
end

function ns.ShowModeChooser()
    if not chooser or chooser.stale then
        local root
        chooser, root = K.Window("DungeonQuestAtlasModeChooser", 660, 444, L.MODE_TITLE, "FULLSCREEN_DIALOG")
        K.Board(root)
        local sub = K.Text(root, 13, "white")
        sub:SetPoint("TOP", 0, -20)
        sub:SetWidth(560)
        sub:SetJustifyH("CENTER")
        sub:SetText(L.MODE_SUB)
        chooser.full = OptionCard(root, 20, "DALARAN", "MODE_FULL", "MODE_FULL_DESC", "full")
        chooser.rpg = OptionCard(root, 328, "SCHOLO", "MODE_RPG", "MODE_RPG_DESC", "rpg")
        -- Cerrar (X o Esc) sin elegir: el atlas completo, y no vuelve a salir
        chooser:SetScript("OnHide", function()
            if ns.char.journalMode == nil then ns.SetJournalMode("full") end
        end)
    end
    chooser:Show()
end

-- ------------------------------------------
-- Exportar / importar el progreso
-- ------------------------------------------
-- Un codigo de texto con las mazmorras desbloqueadas ("DQA1:DM,RFD,..."): se
-- copia en un ordenador y se pega en otro. Importar suma, no quita nada.

local CODE_PREFIX = "DQA1:"

function ns.ExportProgress()
    local keys = {}
    for _, d in ipairs(ns.Dungeons) do
        if ns.IsUnlocked(d.key) then keys[#keys + 1] = d.key end
    end
    return CODE_PREFIX .. table.concat(keys, ",")
end

-- Devuelve cuantas son nuevas, o nil si el codigo no vale
function ns.ImportProgress(code)
    code = (code or ""):gsub("%s", "")
    if code:sub(1, #CODE_PREFIX) ~= CODE_PREFIX then return nil end
    local known = {}
    for _, d in ipairs(ns.Dungeons) do known[d.key] = true end
    local added = 0
    for key in code:sub(#CODE_PREFIX + 1):gmatch("[^,]+") do
        if not known[key] then return nil end
        if not ns.char.unlocked[key] then added = added + 1 end
        ns.char.unlocked[key] = true
        ns.db.unlocked[key] = true
    end
    if ns.RefreshUI then ns.RefreshUI() end
    return added
end

local function EditBoxOf(dialog)
    return dialog.GetEditBox and dialog:GetEditBox() or dialog.editBox
end

StaticPopupDialogs["DQA_EXPORT_PROGRESS"] = {
    text = "%s", button1 = OKAY, hasEditBox = true, editBoxWidth = 320,
    OnShow = function(self, data)
        local box = EditBoxOf(self)
        box:SetText(data or "")
        box:HighlightText()
        box:SetFocus()
    end,
    EditBoxOnEscapePressed = StaticPopup_StandardEditBoxOnEscapePressed,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
StaticPopupDialogs["DQA_IMPORT_PROGRESS"] = {
    text = "%s", button1 = ACCEPT, button2 = CANCEL, hasEditBox = true, editBoxWidth = 320,
    OnAccept = function(self)
        local box = EditBoxOf(self)
        local added = ns.ImportProgress(box:GetText())
        ns.Print(added and L.RPG_IMPORT_DONE:format(added) or ("|cffff6060" .. L.RPG_IMPORT_BAD .. "|r"))
    end,
    EditBoxOnEscapePressed = StaticPopup_StandardEditBoxOnEscapePressed,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

function ns.ShowExportProgress()
    StaticPopup_Show("DQA_EXPORT_PROGRESS", L.RPG_EXPORT_TEXT, nil, ns.ExportProgress())
end

function ns.ShowImportProgress()
    StaticPopup_Show("DQA_IMPORT_PROGRESS", L.RPG_IMPORT_TEXT)
end

-- Primera vez de cada personaje: la ventana, unos segundos despues de entrar.
-- Y lo desbloqueado por este personaje pasa a la cuenta (desbloqueos de cuenta)
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
pcall(login.RegisterEvent, login, "ACHIEVEMENT_EARNED")
pcall(login.RegisterEvent, login, "CRITERIA_EARNED") -- un criterio de Legado hecho (escudo de la tarjeta)
login:SetScript("OnEvent", function(_, event)
    if event == "ACHIEVEMENT_EARNED" or event == "CRITERIA_EARNED" then return C_Timer.After(1, ApplyLegacy) end
    C_Timer.After(6, ApplyLegacy) -- los logros ya cargados
    if ns.char and ns.db then
        for key in pairs(ns.char.unlocked) do ns.db.unlocked[key] = true end
    end
    C_Timer.After(3, function()
        if ns.char and ns.char.journalMode == nil then ns.ShowModeChooser() end
    end)
end)
