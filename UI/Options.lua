local ADDON_NAME, ns = ...
local L, K = ns.L, ns.Kit

-- ==========================================
-- OPCIONES
-- ==========================================
-- Siete páginas. Cada opción es una placa: cómo se llama, qué hace y su casilla; marcada es que se ve o que lo hace, así
-- que a las que se guardan al revés (hideCompleted, trackerNever...) se les da la vuelta aquí. Se escriben una vez
-- (PAGES) y salen en dos sitios:
--   en la ventana, la sección Opciones: también en combate y con mando, cuando el juego no deja abrir las suyas;
--   en Opciones > AddOns del juego, colgadas de "Acerca de" (UI/About.lua), con la plantilla de los addons de Pirson.

local HEADER = "|cffC47FF3"
local floor, max, min = math.floor, math.max, math.min

local hosts = {}   -- los lienzos de las Opciones del juego
local category = {} -- y su subcategoría: [página]
local function Changed()
    ns.RefreshUI()
    for _, h in ipairs(hosts) do if h:IsVisible() then h:Paint() end end
end

-- Lo que hay que repintar al cambiar cada una
local AFTER = { scale = "ApplyScale", pinSize = "ApplyPinSize", mapEntrances = "RefreshMapPins", mapEntrancesContinent = "RefreshMapPins",
    entranceSize = "RefreshMapPins", worldMapPlan = "ApplyWorldMapPlan", mapQuests = "RefreshPlans", mapBossScale = "RefreshPlans",
    trackerNever = "RefreshRunTracker", trackerSolo = "RefreshRunTracker", trackerHideTime = "RefreshRunTracker",
    trackerHideXP = "RefreshRunTracker", trackerHideGold = "RefreshRunTracker", trackerHideBosses = "RefreshRunTracker",
    rareGlow = "RefreshRunTracker", threatPlates = "UpdateThreat", threatList = "UpdateThreat", threatListScale = "UpdateThreat",
    threatPlateAt = "UpdateThreat", threatListAt = "UpdateThreat" }
local function Put(key, value)
    ns.db[key] = value
    if AFTER[key] then ns[AFTER[key]]() end
    Changed()
end

-- ------------------------------------------
-- Tipos de fila
-- ------------------------------------------
-- { kind = "opt", key, title, text, on (casilla: nil si no lleva), radio, go (lleva a algo: flecha), run, off (depende de otra
-- que está apagada), lit (la que se buscó), sample = { textura, tamaño, atlas } }
-- control: lo que va debajo del texto = { h, new(f), set(f, r) }. dx: sangría de las que dependen de la de arriba
local function Option(control, dx)
    dx = dx or 0
    local function Left(r) return dx + (r.on ~= nil and 40 or 14) end
    local function Room(r, w) return w - Left(r) - (r.sample and 68 or r.pick and 200 or r.go and 36 or 12) end
    return { button = true, gap = K.GAP, h = function(r, w)
        local text = K.TextHeight(r.title, 13, Room(r, w)) + (r.text and 3 + K.TextHeight(r.text, 12, Room(r, w)) or 0) + 18
        return max(r.sample and 66 or 38, text) + (control and control.h + 6 or 0)
    end, new = function(f)
        K.RowSkin(f, dx)
        f.box, f.tick = K.Atlas(f, "checkbox-minimal", 24, 23), K.Atlas(f, "checkmark-minimal", 24, 23, "ARTWORK", 2)
        f.box:SetPoint("TOPLEFT", dx + 9, -7)
        f.tick:SetPoint("CENTER", f.box)
        f.title, f.text = K.Text(f, 13, "gold"), K.Text(f, 12, "soft")
        f.text:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
        f.go = K.Icon(f, "right", 20, 20)
        f.go:SetPoint("RIGHT", -9, 0)
        f.sample = f:CreateTexture(nil, "ARTWORK")
        f.sample:SetPoint("CENTER", f, "TOPRIGHT", -36, -33)
        if control then control.new(f, dx) end
        f:SetScript("OnClick", function(self) K.Click(); self.row.run() end)
    end, set = function(f, r)
        f:SetOn(r.lit)
        f:SetEnabled(r.run ~= nil and not r.off)
        -- Apagada porque depende de otra: se atenúa lo de dentro y no la placa, que sobre el papel claro dejaría de leerse
        for _, part in ipairs({ f.box, f.tick, f.sample, f:GetChildren() }) do part:SetAlpha(r.off and 0.4 or 1) end
        f.text:SetAlpha(r.off and 0.7 or 1)
        f.box:SetShown(r.on ~= nil)
        f.tick:SetShown(r.on or false)
        if r.on ~= nil then
            f.box:SetAtlas(r.radio and "common-radiobutton-circle" or "checkbox-minimal")
            f.tick:SetAtlas(r.radio and "common-radiobutton-dot" or "checkmark-minimal")
            local size = r.radio and 18 or 24
            f.box:SetSize(size, size - (r.radio and 0 or 1))
            f.tick:SetSize(r.radio and 10 or 24, r.radio and 10 or 23)
            f.box:SetPoint("TOPLEFT", dx + (r.radio and 12 or 9), r.radio and -9 or -6)
        end
        K.Ink(f.title, r.off and "Q0" or r.on == false and "soft" or "gold")
        f.title:SetPoint("TOPLEFT", Left(r), -9)
        f.title:SetWidth(Room(r, f:GetWidth()))
        f.title:SetText(r.title)
        f.text:SetWidth(Room(r, f:GetWidth()))
        f.text:SetText(r.text or "")
        f.go:SetShown(r.go or false)
        f.sample:SetShown(r.sample ~= nil)
        if r.sample then
            if r.sample[3] then f.sample:SetAtlas(r.sample[1]) else f.sample:SetTexture(r.sample[1]); f.sample:SetTexCoord(0, 1, 0, 1) end
            f.sample:SetSize(r.sample[2], r.sample[2])
        end
        if control then control.set(f, r) end
    end }
end

-- Deslizador con flechas: { value, min, max, step, format(valor), put(valor), late = se aplica al soltarlo }
local SLIDER = { h = 22, new = function(f, dx)
    local s = CreateFrame("Slider", nil, f, "MinimalSliderTemplate")
    s:SetPoint("BOTTOMLEFT", dx + 30, 9)
    s:SetSize(170, 19)
    s:SetObeyStepOnDrag(true)
    f.slider = s
    f.value = K.Line1(f, 13, "white")
    f.value:SetPoint("LEFT", s, "RIGHT", 26, 0)
    local function Snap(v) return floor(max(f.row.min, min(f.row.max, v)) / f.row.step + 0.5) * f.row.step end
    local function Apply(v) if math.abs(v - f.row.value) > 1e-6 then f.row.put(v) end end
    for i, dir in ipairs({ -1, 1 }) do
        local b = K.IconButton(f, i == 1 and "Minimal_SliderBar_Button_Left" or "Minimal_SliderBar_Button_Right", 11, 19, nil, function() Apply(Snap(f.row.value + dir * f.row.step)) end)
        b:SetPoint(i == 1 and "RIGHT" or "LEFT", s, i == 1 and "LEFT" or "RIGHT", 5 * dir, 0)
        b.padSkip = true -- con mando, izquierda y derecha mueven el deslizador
        f[i] = b
    end
    s:SetScript("OnValueChanged", function(self, v)
        if f.syncing then return end
        v = Snap(v)
        f.value:SetText(f.row.format(v))
        if f.row.late and IsMouseButtonDown("LeftButton") then self.wait = v else Apply(v) end
    end)
    s:HookScript("OnMouseUp", function(self)
        local v = self.wait
        self.wait = nil
        if v then Apply(v) end
    end)
end, set = function(f, r)
    f.syncing = true
    f.slider:SetMinMaxValues(r.min, r.max)
    f.slider:SetValueStep(r.step)
    f.slider:SetValue(r.value)
    f.syncing = false
    f.value:SetText(r.format(r.value))
    for _, part in ipairs({ f.slider, f[1], f[2] }) do part:SetEnabled(not r.off) end
end }

-- Desplegable: { value, list = { { valor, texto }, ... }, put(valor) }
local MENU = { h = 28, new = function(f, dx)
    f.menu = K.Dropdown(f, 220, function(_, root)
        for _, o in ipairs(f.row and f.row.list or {}) do
            root:CreateRadio(o[2], function() return f.row.value == o[1] end, function() f.row.put(o[1]) end)
        end
    end)
    f.menu:SetPoint("BOTTOMLEFT", dx + 14, 9)
end, set = function(f, r)
    for _, o in ipairs(r.list) do if o[1] == r.value then f.menu:SetLabel(o[2]) end end
end }

-- Varias casillas en la misma placa: { checks = { { texto, clave guardada al revés }, ... } }
local CHECKS = { h = 24, new = function(f) f.checks = {} end, set = function(f, r)
    local x = 12
    for i, c in ipairs(r.checks) do
        local b = f.checks[i]
        if not b then
            b = K.Toggle(f, "", function() return not ns.db[f.row.checks[i][2]] end, function(on) Put(f.row.checks[i][2], not on) end, "white")
            f.checks[i] = b
        end
        b:SetLabel(c[1])
        b:Sync()
        b:SetPoint("BOTTOMLEFT", x, 7)
        x = x + b:GetWidth() + 10
    end
end }

-- Dónde sale la amenaza: a la derecha, una muestra con un punto en cada esquina y lado (UI/Threat.lua)
local PICK = { h = 44, new = function(f) f.picks = {} end, set = function(f, r)
    for _, p in pairs(f.picks) do p:Hide() end
    local p = f.picks[r.pick]
    if not p then
        p = ns.CreateThreatPicker(f, r.pick, 140, r.pick == "plate" and 14 or 26)
        p:SetPoint("RIGHT", -36, 0)
        f.picks[r.pick] = p
    end
    p:Show()
    p:Refresh()
    p:SetActive(not r.off)
end }

-- Los dos huecos de un atajo: { binding }
local Capture
local KEYS = { h = 28, new = function(f)
    f.slots = {}
    for i = 1, 2 do
        local b = K.Button(f, nil, "", function(self, button)
            if InCombatLockdown() then return ns.Print(L.ROLL_MOVE_COMBAT) end
            if button ~= "RightButton" then return Capture(f.row.binding, i) end
            local key = select(i, GetBindingKey(f.row.binding))
            if key then SetBinding(key); SaveBindings(GetCurrentBindingSet()) end
            Changed()
        end)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b.padAlt = "KEY_REMOVE"
        K.Tip(b, L.KEY_SLOT_TOOLTIP)
        f.slots[i] = b
    end
end, set = function(f, r)
    local w = min(170, (f:GetWidth() - 34) / 2)
    for i, b in ipairs(f.slots) do
        local key = select(i, GetBindingKey(r.binding))
        b:SetLabel(key and GetBindingText(key) or K.X("Q0", NOT_BOUND or "-"))
        b:SetWidth(w)
        b:SetPoint("BOTTOMLEFT", 14 + (i - 1) * (w + 8), 9)
    end
end }

local function Num(v) return ("%g"):format(v) end

-- El título de un grupo: tinta sobre el papel y, en las Opciones del juego, el morado de los addons de Pirson
local KINDS = ns.NewKinds({ opt = Option(), sub = Option(nil, 24), slider = Option(SLIDER), subslider = Option(SLIDER, 24), menu = Option(MENU),
    checks = Option(CHECKS), subpick = Option(PICK, 24), keys = Option(KEYS),
    head = { h = 36, new = function(f)
        f.text = K.Line1(f, 16, "head")
        f.text:SetPoint("BOTTOMLEFT", 2, 8)
    end, set = function(f, r) f.text:SetText(r.dark and HEADER .. r.text .. "|r" or r.text) end },
    -- La cabecera de las páginas en las Opciones del juego: título, logo con la versión y para qué es la página
    cover = { h = 138, new = function(f)
        f.title = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        f.title:SetPoint("TOPLEFT", 2, -10)
        f.text = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        f.text:SetPoint("TOPLEFT", 2, -38)
        f.text:SetJustifyH("LEFT")
        f.text:SetSpacing(2)
        local logo = f:CreateTexture(nil, "ARTWORK")
        logo:SetSize(110, 110)
        logo:SetPoint("TOPRIGHT", -14, 0)
        logo:SetTexture(ns.LOGO)
        local version = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        version:SetPoint("TOP", logo, "BOTTOM", 0, -2)
        version:SetText("v" .. (C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "?"))
    end, set = function(f, r)
        f.title:SetText(r.title)
        f.text:SetWidth(f:GetWidth() - 150)
        f.text:SetText(r.text)
    end },
    -- Cuánto vale una estadística: { name, value, def (la de serie), put(valor o nada: la de serie) }
    stat = { h = 34, gap = 5, new = function(f)
        K.Plate(f)
        f.name = K.Line1(f, 13, "white")
        f.name:SetPoint("LEFT", 14, 0)
        f.undo = CreateFrame("Button", nil, f)
        f.undo:SetSize(16, 16)
        f.undo:SetPoint("RIGHT", -10, 0)
        f.undo:SetNormalTexture("Interface\\Buttons\\UI-RefreshButton")
        f.undo:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        f.undo:SetScript("OnClick", function() K.Click(); f.row.put() end)
        K.Tip(f.undo, function() return L.OPT_POINTS_DEFAULT:format(Num(f.row.def)) end)
        local function Step(dir) -- una décima parte de su orden: 14 va de uno en uno; 0,35, de centésima en centésima
            local one = 10 ^ (floor(math.log(f.row.def) / math.log(10) + 1e-9) - 1)
            f.row.put(max(0, floor(f.row.value / one + dir + 0.5) * one))
        end
        local more = K.IconButton(f, "Minimal_SliderBar_Button_Right", 11, 19, nil, function() Step(1) end)
        more:SetPoint("RIGHT", -38, 0)
        local box = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        box:SetSize(50, 18)
        box:SetPoint("RIGHT", more, "LEFT", -8, 0)
        box:SetJustifyH("CENTER")
        box:SetAutoFocus(false)
        box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end) -- sin número no cambia nada
        box:SetScript("OnEditFocusLost", function(self)
            local v = tonumber((self:GetText():gsub(",", ".")))
            if v and v >= 0 and v <= 100 then f.row.put(v) else self:SetText(Num(f.row.value)) end
        end)
        f.box = box
        local less = K.IconButton(f, "Minimal_SliderBar_Button_Left", 11, 19, nil, function() Step(-1) end)
        less:SetPoint("RIGHT", box, "LEFT", -12, 0)
        f.name:SetPoint("RIGHT", less, "LEFT", -8, 0)
    end, set = function(f, r)
        local changed = r.value ~= r.def
        K.Ink(f.name, changed and "gold" or "white")
        f.name:SetText(r.name)
        f.undo:SetShown(changed)
        if not f.box:HasFocus() then f.box:SetText(Num(r.value)); f.box:SetCursorPosition(0) end
    end },
})

-- ------------------------------------------
-- Atajos
-- ------------------------------------------
-- Los de Bindings.xml, con dos huecos cada uno como en Opciones > Atajos de teclado del juego: son atajos normales
-- (SetBinding) y también salen allí. Con mando vale cualquier botón y sus combinaciones (los que el juego usa como Mayús,
-- Ctrl y Alt: cvars GamePadEmulate*).
local KEY_MODIFIERS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, UNKNOWN = true }
local MOUSE_KEYS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
local function IsPadModifier(button)
    for _, cvar in ipairs({ "GamePadEmulateShift", "GamePadEmulateCtrl", "GamePadEmulateAlt" }) do
        if GetCVar(cvar) == button then return true end
    end
end

-- Orden de modificadores que espera el juego: ALT-CTRL-SHIFT-
function ns.KeyCombo(key)
    return (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
end

local capture
function Capture(binding, slot)
    if not capture then
        capture = CreateFrame("Frame", nil, UIParent, "TooltipBackdropTemplate")
        capture:SetSize(420, 84)
        capture:SetPoint("CENTER", 0, 150)
        capture:SetFrameStrata("FULLSCREEN_DIALOG")
        capture:EnableKeyboard(true)
        capture:SetPropagateKeyboardInput(false)
        capture:EnableMouse(true)
        capture:Hide()
        capture.text = capture:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        capture.text:SetPoint("TOPLEFT", 14, -12)
        capture.text:SetPoint("BOTTOMRIGHT", -14, 12)
        local function Bind(key)
            capture:Hide()
            if key == "ESCAPE" or InCombatLockdown() then return end
            local combo = ns.KeyCombo(key)
            local previous = GetBindingAction(combo)
            local old = select(capture.slot, GetBindingKey(capture.binding))
            if old then SetBinding(old) end
            SetBinding(combo, capture.binding)
            SaveBindings(GetCurrentBindingSet())
            if previous ~= "" and previous ~= capture.binding then
                ns.Print(L.KEY_REPLACED:format(GetBindingText(combo), _G["BINDING_NAME_" .. previous] or previous))
            end
            Changed()
        end
        capture:SetScript("OnKeyDown", function(_, key) if not KEY_MODIFIERS[key] then Bind(key) end end)
        capture:SetScript("OnMouseDown", function(_, button)
            if MOUSE_KEYS[button] then Bind(MOUSE_KEYS[button]) else capture:Hide() end
        end)
        if capture.EnableGamePadButton then
            capture:EnableGamePadButton(true)
            capture:SetScript("OnGamePadButtonDown", function(_, button)
                if button == "PAD2" then return capture:Hide() end -- B cancela, como en el juego
                if not IsPadModifier(button) then Bind(button) end
            end)
        end
    end
    capture.binding, capture.slot = binding, slot
    capture.text:SetText(L.KEY_CAPTURE:format(_G["BINDING_NAME_" .. binding] or binding))
    capture:Show()
end

-- ------------------------------------------
-- Puntos de mejora (Core/Upgrades.lua)
-- ------------------------------------------
-- Nombre de cada estadística: el del juego (las claves de GetItemStats son cadenas globales)
local STATS = { { "STAT_CATEGORY_ATTRIBUTES", { "str", "STRENGTH" }, { "agi", "AGILITY" }, { "sta", "STAMINA" }, { "int", "INTELLECT" }, { "spi", "SPIRIT" } },
    { "MELEE", { "ap", "ATTACK_POWER" }, { "rap", "RANGED_ATTACK_POWER" }, { "fap", "FERAL_ATTACK_POWER" }, { "crit", "CRIT_MELEE_RATING" },
        { "hit", "HIT_MELEE_RATING" }, { "dps", "DAMAGE_PER_SECOND" } },
    { "SPELLS", { "sp", "SPELL_DAMAGE_DONE" }, { "heal", "SPELL_HEALING_DONE" }, { "scrit", "CRIT_SPELL_RATING" }, { "shit", "HIT_SPELL_RATING" },
        { "mp5", "MANA_REGENERATION" } },
    { "DEFENSE", { "def", "DEFENSE_SKILL_RATING" }, { "dodge", "DODGE_RATING" }, { "parry", "PARRY_RATING" }, { "block", "BLOCK_RATING" },
        { "blockv", "BLOCK_VALUE" }, { "armor", "RESISTANCE0_NAME" }, { "hp5", "HEALTH_REGEN" } } }
local function StatLabel(stat)
    local text = _G["ITEM_MOD_" .. stat[2] .. "_SHORT"] or _G[stat[2]]
    text = type(text) == "string" and text ~= "" and not text:find("%%") and text or stat[1]
    return (text:gsub("^%l", string.upper))
end

-- Nombre e icono de cada rama: los de la ventana de talentos de Forever (los grupos del árbol de la clase, C_Traits, en su
-- orden). La API de especializaciones de Retail no los da aquí
local function TalentTrees()
    local trees = {}
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo and C_Traits.GetGroupDisplayInfoByTreeID) then return trees end
    local ok, configID = pcall(C_ClassTalents.GetActiveConfigID)
    local info = ok and configID and select(2, pcall(C_Traits.GetConfigInfo, configID))
    local treeID = type(info) == "table" and info.treeIDs and info.treeIDs[1]
    local groups = treeID and select(2, pcall(C_Traits.GetGroupDisplayInfoByTreeID, treeID))
    if type(groups) ~= "table" then return trees end
    for _, g in ipairs(groups) do trees[#trees + 1] = g end
    table.sort(trees, function(a, b) return (a.orderIndex or 0) < (b.orderIndex or 0) end)
    return trees
end

-- Las ramas de tu clase; el druida feral, gato y oso por separado
local chosen
local function Specs()
    local class = select(2, UnitClass("player"))
    local list, trees, mine = {}, TalentTrees(), ns.MyUpgradeInfo().profile.key
    for i, s in ipairs(ns.UPGRADE_SPECS[class] or {}) do
        local tree = trees[i]
        local name = tree and type(tree.displayName) == "string" and tree.displayName ~= "" and tree.displayName or s.name
        for _, p in ipairs({ s, s.tank }) do
            list[#list + 1] = { profile = p, name = name, icon = tree and tree.icon or "Interface\\Icons\\ClassIcon_" .. class, role = _G[p.role] or p.role }
            if p.key == (chosen or mine) then list.on = list[#list] end
        end
    end
    list.on = list.on or list[1]
    return list
end

local function PutPoint(profile, id, value)
    local all = ns.db.upgradePoints
    local over = all[profile.key] or {}
    over[id] = value ~= profile[id] and value or nil
    all[profile.key] = next(over) and over or nil
    ns.ForgetGains()
    Changed()
end

-- ------------------------------------------
-- Las páginas
-- ------------------------------------------
-- Una casilla: Check(filas, clave, título, texto, extra). not_: se guarda al revés
local function Add(rows, row, extra)
    for k, v in pairs(extra or {}) do row[k] = v end
    rows[#rows + 1] = row
    return row
end
local function Check(rows, key, title, text, extra)
    local flip = extra and extra.not_
    local on = ns.db[key] and true or false
    if flip then on = not on end
    return Add(rows, { kind = "opt", key = key, title = title, text = text, on = on, run = function()
        if flip then Put(key, on) else Put(key, not on) end
    end }, extra)
end
local function Slide(rows, key, title, text, lo, hi, step, format, extra)
    return Add(rows, { kind = "slider", key = key, title = title, text = text, value = ns.db[key], min = lo, max = hi, step = step, format = format,
        put = function(v) Put(key, v) end }, extra)
end
local function Percent(v) return ("%d%%"):format(floor(v * 100 + 0.5)) end
local function Whole(v) return tostring(floor(v + 0.5)) end

-- key, nombre, icono, para qué es, lo que devuelve "Valores por defecto" y rows(izquierda, derecha, Head)
local PAGES = {
    { key = "general", name = "GENERAL", icon = "Interface\\Icons\\Trade_Engineering", intro = "SET_GENERAL_INTRO",
        keys = { "scale", "autoFaction", "hideCompleted", "hideOtherClasses", "wowheadLang", "collect", "debug" },
        reset = function()
            ns.db.minimap.hide = false -- en su sitio: LibDBIcon guarda la referencia a db.minimap
            ns.UpdateMinimapButton()
            if ns.db.look ~= ns.DEFAULTS.look then ns.SetLook(ns.DEFAULTS.look) end
            if ns.db.language ~= "auto" then ns.SetLanguage("auto") end
        end,
        rows = function(a, b, Head)
            Head(a, L.HEADER_WINDOW)
            local dark = ns.IsDarkTheme()
            Add(a, { kind = "opt", key = "look", title = L.THEME_DARK, text = L.THEME_TOOLTIP, on = dark, run = function() ns.SetLook(dark and "parchment" or "dark"); Changed() end })
            local languages = { { "auto", L.LANG_AUTO } }
            for _, lang in ipairs(ns.LANGUAGES) do languages[#languages + 1] = lang end
            Add(a, { kind = "menu", key = "language", title = L.WINDOW_LANGUAGE, text = L.LANGUAGE_TOOLTIP, list = languages, value = ns.db.language or "auto",
                put = function(v) ns.SetLanguage(v); Changed() end })
            Slide(a, "scale", L.SCALE, L.RESIZE_HINT, ns.SCALE_MIN, ns.SCALE_MAX, 0.05, Percent, { late = true })
            local shown = not ns.db.minimap.hide
            Add(a, { kind = "opt", key = "minimap", title = L.SHOW_MINIMAP, text = L.SHOW_MINIMAP_TOOLTIP, on = shown, run = function()
                ns.db.minimap.hide = shown
                ns.UpdateMinimapButton()
                Changed()
            end })
            Head(b, L.SET_LISTS)
            Check(b, "autoFaction", L.AUTO_FACTION, L.AUTO_FACTION_TOOLTIP)
            Check(b, "hideCompleted", L.SET_DONE, L.SET_DONE_TEXT, { not_ = true })
            Check(b, "hideOtherClasses", L.SET_OTHERS, L.SET_OTHERS_TEXT, { not_ = true })
            Add(b, { kind = "menu", key = "wowheadLang", title = L.WOWHEAD_LANG, text = L.WOWHEAD_LANG_TOOLTIP, value = ns.db.wowheadLang,
                list = { { "auto", L.LANG_AUTO }, { "en", L.LANG_ENGLISH } }, put = function(v) Put("wowheadLang", v) end })
            Head(b, L.HEADER_COLLECTOR)
            Check(b, "collect", L.COLLECT, L.COLLECT_TOOLTIP)
            Check(b, "debug", L.DEBUG, L.DEBUG_TOOLTIP)
        end },
    { key = "map", name = "HEADER_MAP", icon = "Interface\\Icons\\INV_Misc_Map02", intro = "SET_MAP_INTRO",
        keys = { "waypointMode", "chainGuide", "pinSize", "mapEntrances", "mapEntrancesContinent", "entranceSize", "dungeonQuestMarks", "questAlert" },
        rows = function(a, b, Head)
            Head(a, L.GUIDE)
            local tomtom = C_AddOns.IsAddOnLoaded("TomTom") and true or false
            for _, m in ipairs({ { "own", L.GUIDE_OWN, L.SET_OWN_TEXT }, { "native", L.GUIDE_NATIVE, L.SET_NATIVE_TEXT },
                { "tomtom", L.GUIDE_TOMTOM, tomtom and L.SET_TOMTOM_TEXT or L.SET_TOMTOM_OFF, not tomtom } }) do
                Add(a, { kind = "opt", key = "guide_" .. m[1], title = m[2], text = m[3], radio = true, on = ns.db.waypointMode == m[1], off = m[4],
                    run = function() Put("waypointMode", m[1]) end })
            end
            Check(a, "chainGuide", L.CHAIN_GUIDE, L.CHAIN_GUIDE_TOOLTIP)
            Slide(a, "pinSize", L.PIN_SIZE, L.PIN_SIZE_TOOLTIP, 10, 32, 1, Whole, { sample = { ns.IMG .. "pin_dqa", ns.db.pinSize } })
            Head(b, L.SET_WORLDMAP)
            Check(b, "mapEntrances", L.MAP_ENTRANCES, L.MAP_ENTRANCES_TOOLTIP)
            Check(b, "mapEntrancesContinent", L.MAP_ENTRANCES_CONTINENT, L.MAP_ENTRANCES_CONTINENT_TOOLTIP)
            Slide(b, "entranceSize", L.ENTRANCE_SIZE, L.ENTRANCE_SIZE_TOOLTIP, 16, 56, 1, Whole,
                { sample = { "dungeon", ns.db.entranceSize, true }, off = not (ns.db.mapEntrances or ns.db.mapEntrancesContinent) })
            Head(b, L.SET_TALK)
            Check(b, "dungeonQuestMarks", L.DUNGEON_QUEST_MARKS, L.DUNGEON_QUEST_MARKS_TOOLTIP)
            Check(b, "questAlert", L.OPT_QUEST_ALERT, L.OPT_QUEST_ALERT_TOOLTIP)
        end },
    { key = "dungeon", name = "SET_DUNGEON", icon = "Interface\\Icons\\INV_Misc_Key_14", intro = "SET_DUNGEON_INTRO",
        keys = { "worldMapPlan", "mapLocate", "mapParty", "mapQuests", "mapBossScale", "trackerNever", "trackerSolo", "trackerHideTime", "trackerHideXP",
            "trackerHideGold", "trackerHideBosses", "rareToast", "rareChime", "rareGlow", "threatPlates", "threatPlateAt", "threatList", "threatListAt", "threatListScale" },
        rows = function(a, b, Head)
            Head(a, L.SET_PLAN)
            Check(a, "worldMapPlan", L.WORLD_MAP_PLAN, L.WORLD_MAP_PLAN_TOOLTIP)
            Check(a, "mapLocate", L.MAP_LOCATE, L.MAP_LOCATE_TOOLTIP)
            Check(a, "mapParty", L.MAP_PARTY, L.MAP_PARTY_TOOLTIP)
            Check(a, "mapQuests", L.MAP_QUESTS, L.MAP_QUESTS_TOOLTIP)
            Slide(a, "mapBossScale", L.SET_FACES, L.MAP_BOSS_ICONS_TOOLTIP, 0, 1.5, 0.1, Percent)
            Head(a, L.SET_RARES)
            Check(a, "rareToast", L.OPT_RARE_TOAST, L.OPT_RARE_TOAST_TOOLTIP)
            Add(a, { kind = "sub", key = "rareTry", title = L.SET_TRY, go = true, run = ns.TestRareAlert })
            Check(a, "rareChime", L.OPT_RARE_SOUND, L.OPT_RARE_SOUND_TOOLTIP)
            Check(a, "rareGlow", L.OPT_RARE_GLOW, L.OPT_RARE_GLOW_TOOLTIP)
            Head(b, L.OPT_TRACKER)
            Check(b, "trackerNever", L.SET_TRACKER, L.SET_TRACKER_TEXT, { not_ = true })
            Check(b, "trackerSolo", L.OPT_TRACKER_SOLO, L.OPT_TRACKER_SOLO_TOOLTIP, { kind = "sub", off = ns.db.trackerNever })
            Add(b, { kind = "checks", key = "shows", title = L.SET_SHOWS, checks = { { L.RUN_TIME, "trackerHideTime" }, { L.RUN_XP, "trackerHideXP" },
                { L.RUN_GOLD, "trackerHideGold" }, { L.TAB_BOSSES, "trackerHideBosses" } } })
            Head(b, L.THREAT_TITLE)
            Check(b, "threatPlates", L.OPT_THREAT_PLATES, L.OPT_THREAT_PLATES_TOOLTIP)
            Add(b, { kind = "subpick", key = "plateAt", title = L.THREAT_POS_PLATE, pick = "plate", off = not ns.db.threatPlates })
            Check(b, "threatList", L.OPT_THREAT_LIST, L.OPT_THREAT_LIST_TOOLTIP)
            Add(b, { kind = "subpick", key = "listAt", title = L.THREAT_POS_LIST, pick = "list", off = not ns.db.threatList })
            Slide(b, "threatListScale", L.THREAT_LIST_SIZE, nil, 0.7, 1.6, 0.05, Percent, { kind = "subslider", off = not ns.db.threatList })
        end },
    { key = "loot", name = "LOOT", icon = "Interface\\Icons\\INV_Box_02", intro = "SET_LOOT_INTRO", keys = { "itemSourceTip", "autoCompare", "rollAdvisor" },
        rows = function(a, b, Head)
            Head(a, L.SET_TIPS)
            Check(a, "itemSourceTip", L.ITEM_SOURCE_TIP, L.ITEM_SOURCE_TIP_TOOLTIP)
            Check(a, "autoCompare", L.AUTO_COMPARE, L.AUTO_COMPARE_TOOLTIP)
            Head(b, L.ROLL_MOVE_TITLE)
            Check(b, "rollAdvisor", L.OPT_ROLL_ADVISOR, L.OPT_ROLL_ADVISOR_TOOLTIP)
            Add(b, { kind = "opt", key = "rollMove", title = L.ROLL_MOVE, text = L.ROLL_MOVE_TOOLTIP, go = true, run = ns.ToggleLootRollMover })
        end },
    { key = "points", name = "OPT_POINTS", icon = "Stats", intro = "OPT_POINTS_HELP", keys = {},
        reset = function() ns.db.upgradePoints[Specs().on.profile.key] = nil; ns.ForgetGains() end,
        rows = function(a, b, Head)
            local specs = Specs()
            Head(a, (UnitClass("player")))
            for _, s in ipairs(specs) do
                a[#a + 1] = { kind = "thing", key = s.profile.key, icon = s.icon, title = s.name, sub = s.role, on = s == specs.on,
                    open = function() chosen = s.profile.key; Changed() end }
            end
            local profile = specs.on.profile
            local over = ns.db.upgradePoints[profile.key] or {}
            for _, group in ipairs(STATS) do
                local first = true
                for i = 2, #group do
                    local id = group[i][1]
                    if type(profile[id]) == "number" then
                        if first then Head(b, _G[group[1]] or group[1]) end
                        first = false
                        b[#b + 1] = { kind = "stat", key = id, name = StatLabel(group[i]), def = profile[id], value = over[id] or profile[id],
                            put = function(v) PutPoint(profile, id, v) end }
                    end
                end
            end
        end },
    { key = "adventure", name = "MODE_RPG", icon = "Interface\\Icons\\INV_Misc_Book_11", intro = "SET_MODE_INTRO", keys = { "rpgAccount", "rpgShowQuests", "legacyShield" },
        rows = function(a, b, Head)
            local rpg = ns.IsRPGMode()
            Head(a, L.MODE_TITLE)
            for mode, m in ipairs({ { L.MODE_FULL, L.MODE_FULL_DESC, "full" }, { L.MODE_RPG, L.MODE_RPG_DESC, "rpg" } }) do
                Add(a, { kind = "opt", key = "mode_" .. m[3], title = m[1], text = m[2], radio = true, on = rpg == (mode == 2),
                    run = function() ns.SetJournalMode(m[3]); Changed() end })
            end
            Check(a, "rpgAccount", L.RPG_ACCOUNT, L.RPG_ACCOUNT_TOOLTIP, { kind = "sub", off = not rpg })
            Check(a, "rpgShowQuests", L.RPG_SHOW_QUESTS, L.RPG_SHOW_QUESTS_TOOLTIP, { kind = "sub", off = not rpg })
            Head(b, L.SET_CARRY)
            Add(b, { kind = "opt", key = "export", title = L.RPG_EXPORT, text = L.RPG_EXPORT_TOOLTIP, go = true, run = ns.ShowExportProgress })
            Add(b, { kind = "opt", key = "import", title = L.RPG_IMPORT, text = L.RPG_IMPORT_TOOLTIP, go = true, run = ns.ShowImportProgress })
            Head(b, L.TAB_DUNGEONS)
            Check(b, "legacyShield", L.LEGACY_OPTION, L.LEGACY_OPTION_TOOLTIP)
        end },
    { key = "keys", name = "OPT_KEYS", icon = "Interface\\Icons\\INV_Misc_PunchCards_Blue", intro = "KEYS_HINT", clear = true,
        rows = function(a, b, Head)
            Head(a, L.OPT_KEYS)
            for _, binding in ipairs({ "TOGGLE", "ITEM", "ROLLS", "TRACKER" }) do
                Add(a, { kind = "keys", key = binding, title = _G["BINDING_NAME_DUNGEONQUESTATLAS_" .. binding] or binding, binding = "DUNGEONQUESTATLAS_" .. binding })
            end
            if not C_GamePad then return end
            Head(b, L.SET_PAD)
            local function Glyph(key) return GetBindingText and GetBindingText(key, "KEY_", true) or key end
            for _, p in ipairs({ { "PADDUP", L.PAD_MOVE }, { GAMEPAD_FACE_BOTTOM or "PAD1", L.PAD_SELECT }, { GAMEPAD_FACE_LEFT or "PAD3", L.SET_PAD_ALT },
                { GAMEPAD_FACE_RIGHT or "PAD2", L.PAD_BACK }, { "PADLSHOULDER", L.SET_PAD_TABS, "PADRSHOULDER" }, { "PADLTRIGGER", L.SET_PAD_PAGES, "PADRTRIGGER" },
                { "PADRSTICKUP", L.PAD_SCROLL } }) do
                b[#b + 1] = { kind = "pad", glyph = Glyph(p[1]) .. (p[3] and " " .. Glyph(p[3]) or ""), text = p[2] }
            end
        end },
}
KINDS.pad = { h = 31, new = function(f)
    f.glyph, f.text = K.Text(f, 15, "white"), K.Line1(f, 13)
    f.glyph:SetPoint("CENTER", f, "LEFT", 34, 0)
    f.text:SetPoint("LEFT", 76, 0)
    f.text:SetPoint("RIGHT")
end, set = function(f, r)
    f.glyph:SetText(r.glyph)
    K.Ink(f.text, r.dark and "white" or "text")
    f.text:SetText(r.text)
end }

function ns.ResetOptions(page)
    for _, def in ipairs(PAGES) do
        if def.key == page then
            for _, key in ipairs(def.keys or {}) do
                ns.db[key] = ns.DEFAULTS[key]
                if AFTER[key] then ns[AFTER[key]]() end
            end
            if def.reset then def.reset() end
        end
    end
    Changed()
end

local function ClearKeys()
    if InCombatLockdown() then return ns.Print(L.ROLL_MOVE_COMBAT) end
    for _, binding in ipairs({ "TOGGLE", "ITEM", "ROLLS", "TRACKER" }) do
        for _, key in ipairs({ GetBindingKey("DUNGEONQUESTATLAS_" .. binding) }) do SetBinding(key) end
    end
    SaveBindings(GetCurrentBindingSet())
    Changed()
end

-- Las filas de una página: las de la izquierda y las de la derecha. dark: van sobre el fondo oscuro del juego
local function Rows(def, dark)
    local a, b = {}, {}
    def.rows(a, b, function(rows, text) rows[#rows + 1] = { kind = "head", text = text } end)
    b[#b + 1] = { kind = "gap", height0 = 6 }
    b[#b + 1] = { kind = "buttons", list = { def.clear and { L.KEYS_CLEAR, ClearKeys, "red" } or { L.DEFAULTS, function() ns.ResetOptions(def.key) end, "red" } } }
    if dark then for _, rows in ipairs({ a, b }) do for _, r in ipairs(rows) do r.dark = true end end end
    return a, b
end
local function Page(key)
    for _, def in ipairs(PAGES) do if def.key == key then return def end end
    return PAGES[1]
end

-- Para el buscador: { título, para qué es, página, clave de la fila }
function ns.OptionList()
    local list = {}
    for _, def in ipairs(PAGES) do
        local a, b = {}, {}
        if def.key ~= "points" then a, b = Rows(def) end -- ahí no hay opciones: son las estadísticas de tu clase
        for _, rows in ipairs({ a, b }) do
            for _, r in ipairs(rows) do
                if r.title then list[#list + 1] = { r.title, r.text, def.key, r.key, L[def.name] } end
            end
        end
    end
    return list
end

-- En la ventana: el libro, con los marcapáginas de siempre
ns.Pages.options = { section = "options", marks = function(s)
    local list = {}
    for i, def in ipairs(PAGES) do list[i] = { def.key, L[def.name], def.icon } end
    return list, s.tab or "general"
end, pick = function(key) ns.Change({ tab = key, key = ns.NONE }) end, create = function(host)
    local page = { frame = CreateFrame("Frame", nil, host) }
    page.list, page.sheet = K.Split(page.frame, KINDS)
    function page:Set(s, fresh)
        local def = Page(s.tab)
        local a, b = Rows(def)
        for _, rows in ipairs({ a, b }) do for _, r in ipairs(rows) do r.lit = s.key ~= nil and r.key == s.key end end
        table.insert(a, 1, { kind = "text", text = L[def.name], size = 22, face = "title", color = "head", top = 8, bottom = 4 })
        table.insert(a, 2, { kind = "text", text = L[def.intro], color = "dim", bottom = 0 })
        self.list:SetRows(a, not fresh)
        self.sheet:SetRows(b, not fresh)
        if s.key and fresh then self.list:Reveal(s.key); self.sheet:Reveal(s.key) end
    end
    return page
end }

-- En las Opciones del juego: una detrás de otra, con la cabecera de la plantilla
local function Canvas(def)
    local panel = CreateFrame("Frame")
    panel.key = def.key
    panel:Hide() -- nace oculto: si no, el Show() al abrir la categoría no dispara OnShow
    function panel:Paint()
        if self.lang ~= ns.UILANG then -- la letra depende del idioma: otra lista
            if self.list then self.list:Hide() end
            self.list, self.lang = K.List(self, KINDS), ns.UILANG
            self.list:SetPoint("TOPLEFT", 12, -8)
            self.list:SetPoint("BOTTOMRIGHT", -4, 4)
        end
        local rows, more = Rows(def, true)
        table.insert(rows, 1, { kind = "cover", title = def.key == "general" and L.OPTIONS_TITLE or L[def.name], text = L[def.intro] })
        for _, r in ipairs(more) do rows[#rows + 1] = r end
        self.list:SetRows(rows, true)
    end
    panel:SetScript("OnShow", panel.Paint)
    hosts[#hosts + 1] = panel
    return panel
end
ns.On("UPDATE_BINDINGS", function() -- cambiadas en la ventana del juego. También salta al moverse con mando: solo si se ven
    local s = ns.State()
    if s and s.p == "options" and s.tab == "keys" then ns.RequestRefresh() end
    for _, h in ipairs(hosts) do if h.key == "keys" and h:IsVisible() then h:Paint() end end
end)

function ns.CreateOptions()
    local root = ns.CreateAbout({
        name = "Dungeon Quest Atlas Forever",
        listName = "Dungeon Quest", -- "Dungeon Quest Atlas" no cabe en la lista de Opciones: se partía en dos líneas
        logo = ns.LOGO,
        github = "https://github.com/Pirson-s-Addons/DungeonQuestAtlas",
        issues = ns.ISSUES_URL,
        credits = { { L.MAP_CREDIT_LINK, ns.MAP_CREDIT_URL } }, -- mapas de Santiago Reyes, con su permiso
        curseforge = "https://www.curseforge.com/wow/addons/dungeon-quest-atlas",
        commands = ns.CommandList(),
    })
    for _, def in ipairs(PAGES) do category[def.key] = Settings.RegisterCanvasLayoutSubcategory(root, Canvas(def), L[def.name]) end
end

-- inside: en la ventana. Desde fuera, en las Opciones del juego, salvo en combate o con la interfaz de mando: ahí un addon no
-- puede abrirlas
function ns.OpenOptions(page, inside, key)
    page = page or "general"
    if inside or not category[page] or InCombatLockdown() or ns.GamepadUI() then return ns.Go("options", { tab = page, key = key }) end
    Settings.OpenToCategory(category[page]:GetID())
end
