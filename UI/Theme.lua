local _, ns = ...

-- ==========================================
-- TEMA: la Guia de aventuras de Retail
-- ==========================================
-- Como el Diario de mazmorras del juego: la hoja de texturas del Diario
-- (Interface\EncounterJournal, con las coordenadas de Blizzard_EncounterJournal,
-- rama forever de wow-ui-source), sus fuentes y sus plantillas. Las piezas que
-- tienen arte propio en Art/UI (encargo en _project/docs/DungeonQuestAtlas/
-- arte-retail.md) lo usan si el fichero esta; si no, la del juego (ns.SetSkin).

local unpack = unpack or table.unpack
local SHEET = "Interface\\EncounterJournal\\UI-EncounterJournalTextures"
-- nombre = { izquierda, derecha, arriba, abajo }
local REGION = {
    BossButtonUp = { 0.00195313, 0.63671875, 0.21386719, 0.26757813 },
    BossButtonDown = { 0.00195313, 0.63671875, 0.10253906, 0.15625000 },
    BossButtonHighlight = { 0.00195313, 0.63671875, 0.15820313, 0.21191406 },
    LootFrame = { 0.00195313, 0.62890625, 0.61816406, 0.66210938 },
    DungeonNameBg = { 0.34570313, 0.84570313, 0.42871094, 0.49121094 },
    InstanceButton = { 0.00195313, 0.34179688, 0.42871094, 0.52246094 },
    InstanceButtonPushed = { 0.00195313, 0.34179688, 0.33300781, 0.42675781 },
    DungeonButtonHighlight = { 0.34570313, 0.68554688, 0.33300781, 0.42675781 },
    BossModelButton = { 0.50585938, 0.63085938, 0.02246094, 0.08203125 },
    BossNameShadow = { 0.00195313, 0.77343750, 0.26953125, 0.33105469 },
    LeftPageHeader = { 0, 0.755859375, 0.9599609375, 1 },
    -- Pestanas del borde derecho del libro (EncounterTabTemplate, 63x57) y sus
    -- iconos (48x43): Up = sin elegir, Down = elegida
    TabUp = { 0.25585938, 0.37890625, 0.90332031, 0.95898438 },
    TabDown = { 0.12890625, 0.25195313, 0.90332031, 0.95898438 },
    TabHighlight = { 0.00195313, 0.12500000, 0.90332031, 0.95898438 },
    TabOverviewUp = { 0.85546875, 0.94921875, 0.52441406, 0.56640625 },
    TabOverviewDown = { 0.90234375, 0.99609375, 0.26953125, 0.31152344 },
    TabLootUp = { 0.73046875, 0.82421875, 0.61816406, 0.66015625 },
    TabLootDown = { 0.63281250, 0.72656250, 0.61816406, 0.66015625 },
    TabModelUp = { 0.90234375, 1, 0.662109375, 0.705078125 },
    TabModelDown = { 0.8046875, 0.900390625, 0.662109375, 0.705078125 },
}

function ns.SetEJTexture(texture, name)
    texture:SetTexture(SHEET)
    texture:SetTexCoord(unpack(REGION[name]))
end

-- Arte propio (Art/UI). Mientras no este, las piezas del juego.
ns.ART = "Interface\\AddOns\\DungeonQuestAtlas\\Art\\UI\\"
local SKIN = {
    -- Fondo de la portada (la cuadricula de mazmorras)
    home = { atlas = "UI-EJ-Classic", color = { 0.05, 0.04, 0.08 } },
    -- Libro de la pagina de una mazmorra: lista a la izquierda, detalle a la derecha
    book = { file = "Interface\\EncounterJournal\\UI-EJ-JournalBG", coords = { 0, 0.766601562, 0, 0.830078125 } },
}

-- Piezas de Art/UI que lleva el addon ("home", "card_THANES"...). Se apuntan
-- aqui al anadirlas: no consta que Forever devuelva false en SetTexture con un
-- fichero del addon que falta (con las tarjetas, no: salian en negro).
ns.ART_FILES = {}
-- Ilustraciones de las mazmorras nuevas de Forever (el Diario no las tiene): la tarjeta y la
-- del Resumen, con marco como las del Diario (_project/tools/dqa_art/lore_frames.py)
for _, key in ipairs({ "THANES", "LORDAERON", "EXCAVATION", "DALARAN", "DROWNED", "KROLDOK", "ALCAZ",
    "BLACKMAW", "SHAPERS" }) do
    ns.ART_FILES["card_" .. key] = true
    ns.ART_FILES["lore_" .. key] = true
end
ns.ART_FILES.card_BEDROLL = true -- Saco de dormir acogedor (Registro de viajero)

-- Pone en la textura la pieza "name": la de Art/UI si la hay; si no, la del juego
function ns.SetSkin(texture, name)
    if ns.ART_FILES[name] then
        texture:SetTexture(ns.ART .. name)
        texture:SetTexCoord(0, 1, 0, 1)
        return
    end
    local s = SKIN[name]
    if s.atlas and texture.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(s.atlas) then
        texture:SetAtlas(s.atlas)
    elseif s.file then
        texture:SetTexture(s.file)
        texture:SetTexCoord(unpack(s.coords or { 0, 1, 0, 1 }))
    else
        texture:SetColorTexture(unpack(s.color))
    end
    ns.TintPaper(texture, name)
end

-- Ancho de un marco, o fallback si aun no lo tiene (recien creado, sin anclar)
function ns.Width(frame, fallback)
    local w = frame:GetWidth()
    return type(w) == "number" and w > 0 and w or fallback
end

-- Medidas del libro (las del Diario: 785x425) y de sus paginas
ns.BOOK = { width = 785, height = 425, spine = 392 }

-- Colores del Diario: texto sobre papel, botones de jefe y titulos claros
ns.INK = { 0.16, 0.09, 0.01 }          -- tinta casi negra: el papel del Diario es claro
ns.INK_LIGHT = { 0.33, 0.21, 0.08 }    -- notas: mas suave, pero legible sobre el papel
ns.INK_HEADER = { 0.42, 0.08, 0.02 }   -- cabeceras de seccion: granate oscuro
ns.TEXT_ON_DARK = { 0.86, 0.82, 0.74 } -- texto secundario sobre fondos oscuros
-- Regla de contraste: sobre el papel solo tinta oscura (INK, INK_HEADER, enlaces
-- granates). Lo que lleva color de estado o de dificultad (dorado, verde,
-- amarillo...) va siempre sobre fondo oscuro: placa, franja o fila.
ns.PARCHMENT_GOLD = { 0.827, 0.659, 0.463 } -- texto de los botones de jefe
ns.TITLE_LIGHT = { 0.902, 0.788, 0.671 }    -- titulo de la mazmorra
ns.PARCHMENT_SUB = { 0.78, 0.7, 0.6 }       -- segunda linea de los botones de jefe

-- ------------------------------------------
-- Tema claro u oscuro (ns.db.theme)
-- ------------------------------------------
-- Claro: el pergamino del Diario con tinta oscura. Oscuro: el mismo papel oscurecido (se ve su
-- textura) y la tinta clara; la regla de contraste se mantiene: tinta sobre el papel. Los colores
-- se cambian en las mismas tablas (ns.INK...), que muchos guardan por referencia; los textos y
-- fondos se ponen al crear la ventana, asi que cambiar de tema la rehace (ns.SetTheme).
-- ns.PAPER_HEX: los mismos colores para los |c de los textos (enlaces sobre papel...).
local PALETTES = {
    light = {
        INK = { 0.16, 0.09, 0.01 }, INK_LIGHT = { 0.33, 0.21, 0.08 }, INK_HEADER = { 0.42, 0.08, 0.02 },
        hex = { link = "|cff5c1d00", strong = "|cff000000", number = "|cff402608", done = "|cff1a6b1a", warn = "|cff8c1a0d" },
        paper = { 1, 1, 1 }, home = { 1, 1, 1 },
    },
    dark = {
        INK = { 0.93, 0.88, 0.79 }, INK_LIGHT = { 0.78, 0.72, 0.62 }, INK_HEADER = { 1, 0.78, 0.36 },
        hex = { link = "|cffffc870", strong = "|cffffffff", number = "|cffd8c8a8", done = "|cff70e070", warn = "|cffff8a6a" },
        paper = { 0.2, 0.18, 0.17 }, home = { 0.55, 0.55, 0.6 },
    },
}
ns.PAPER_HEX = {}

function ns.IsDarkTheme() return ns.db ~= nil and ns.db.theme == "dark" end

local function Palette() return PALETTES[ns.IsDarkTheme() and "dark" or "light"] end

function ns.ApplyThemeColors()
    local p = Palette()
    for _, key in ipairs({ "INK", "INK_LIGHT", "INK_HEADER" }) do
        for i = 1, 3 do ns[key][i] = p[key][i] end
    end
    for k, v in pairs(p.hex) do ns.PAPER_HEX[k] = v end
end
ns.ApplyThemeColors() -- tema claro hasta que cargue ns.db (Core la vuelve a llamar)

-- El papel (y el fondo de las portadas) en el tema: multiplicar el color de la textura
function ns.TintPaper(texture, name)
    if not texture.SetVertexColor then return end
    local c = Palette()[name == "home" and "home" or "paper"]
    texture:SetVertexColor(c[1], c[2], c[3])
end

-- Cambia el tema y rehace la ventana (y lo que este abierto que lleve papel)
function ns.SetTheme(theme)
    ns.db.theme = theme == "dark" and "dark" or "light"
    ns.ApplyThemeColors()
    if ns.RebuildMainFrame then ns.RebuildMainFrame() end
    if ns.OnThemeChanged then ns.OnThemeChanged() end
end

-- Texto sobre papel: fuente del juego con la tinta del Diario
function ns.PaperText(parent, font, color)
    local fs = parent:CreateFontString(nil, "ARTWORK", font or "QuestFont")
    fs:SetTextColor(unpack(color or ns.INK))
    fs:SetShadowOffset(0, 0)
    fs:SetJustifyH("LEFT")
    return fs
end

-- Titulos sobre papel: la fuente normal del juego (la de su idioma: tiene los
-- glifos de chino, coreano y ruso) mas grande y gruesa. La de titulos de mision
-- (QuestTitleFont) es de trazo fino y en Forever casi no se ve sobre el papel.
function ns.SetPaperTitleFont(fs, size)
    local font = GameFontNormal and GameFontNormal:GetFont()
    if font then fs:SetFont(font, size, "") end
end

-- Titulo de seccion sobre papel con una raya fina debajo
function ns.CreatePaperHeader(parent, text)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetHeight(24)
    frame.text = ns.PaperText(frame, "GameFontNormal", ns.INK_HEADER)
    ns.SetPaperTitleFont(frame.text, 15)
    frame.text:SetPoint("BOTTOMLEFT", 0, 5)
    frame.text:SetText(text)
    local line = frame:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(ns.INK_HEADER[1], ns.INK_HEADER[2], ns.INK_HEADER[3], 0.45)
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    return frame
end

-- Boton del Diario (el de los jefes): normal / seleccionado / resaltado.
-- El original mide 325x55; nuestras filas pueden ser mas anchas. Estirado
-- entero, el hueco redondo de la izquierda se deforma, asi que va en dos
-- trozos: la tapa con el hueco a su tamano y el resto estirado.
local BUTTON_W = 325
local CAP = 72 -- ancho de la tapa con el hueco (px del boton original)
-- Centro del hueco desde el borde izquierdo y tamano de lo que va dentro
ns.JOURNAL_HOLE_X, ns.JOURNAL_HOLE_SIZE = 37, 46

local function SetButtonPiece(texture, name, cap)
    local l, r, t, b = unpack(REGION[name])
    local split = l + (r - l) * CAP / BUTTON_W
    texture:SetTexture(SHEET)
    if cap then texture:SetTexCoord(l, split, t, b) else texture:SetTexCoord(split, r, t, b) end
end

local function ButtonPieces(button, layer)
    local cap = button:CreateTexture(nil, layer)
    cap:SetPoint("TOPLEFT")
    cap:SetPoint("BOTTOMLEFT")
    cap:SetWidth(CAP)
    local body = button:CreateTexture(nil, layer)
    body:SetPoint("TOPLEFT", cap, "TOPRIGHT")
    body:SetPoint("BOTTOMRIGHT")
    return cap, body
end

function ns.SetupJournalButton(button)
    button.cap, button.body = ButtonPieces(button, "BACKGROUND")
    ns.SetJournalButtonSelected(button, false)
    local hlCap, hlBody = ButtonPieces(button, "HIGHLIGHT")
    SetButtonPiece(hlCap, "BossButtonHighlight", true)
    SetButtonPiece(hlBody, "BossButtonHighlight", false)
    hlCap:SetBlendMode("ADD")
    hlBody:SetBlendMode("ADD")
end

function ns.SetJournalButtonSelected(button, on)
    local name = on and "BossButtonDown" or "BossButtonUp"
    SetButtonPiece(button.cap, name, true)
    SetButtonPiece(button.body, name, false)
end

-- Texto de una fila sobre el boton del Diario: dorado con sombra
function ns.RowText(fs)
    fs:SetTextColor(unpack(ns.PARCHMENT_GOLD))
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetShadowOffset(1, -1)
    return fs
end

-- Icono a la izquierda de un boton rojo (UIPanelButtonTemplate), con el texto
-- corrido a su derecha; gris cuando el boton esta apagado. Llamar tras SetText.
function ns.SetButtonIcon(button, icon)
    local size = button:GetHeight() - 8
    local tex = button:CreateTexture(nil, "ARTWORK")
    tex:SetSize(size, size)
    tex:SetPoint("LEFT", 6, 0)
    tex:SetTexture(icon)
    if icon:find("Icons") then tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) end -- sin el borde
    local text = button:GetFontString()
    text:ClearAllPoints()
    text:SetPoint("CENTER", size / 2 + 2, 0)
    button:HookScript("OnEnable", function() tex:SetDesaturated(false) end)
    button:HookScript("OnDisable", function() tex:SetDesaturated(true) end)
    button.icon = tex
end

-- Pone una textura en el centro del hueco redondo del boton
function ns.PlaceInHole(texture, button, size)
    texture:SetSize(size or ns.JOURNAL_HOLE_SIZE, size or ns.JOURNAL_HOLE_SIZE)
    texture:SetPoint("CENTER", button, "LEFT", ns.JOURNAL_HOLE_X, 0)
end

-- Caja oscura con borde fino (tarjetas de recompensa, placas): la del tooltip
local BORDER = "Interface\\Tooltips\\UI-Tooltip-Border"
function ns.CreateDarkBox(parent, edge)
    local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = BORDER, edgeSize = edge or 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    box:SetBackdropColor(0.04, 0.03, 0.02, 0.85)
    box:SetBackdropBorderColor(0.55, 0.45, 0.3)
    return box
end

-- Cambiar el tamano de una ventana manteniendo el clic derecho y arrastrando
-- (como MoveAny): a la derecha o arriba crece, a la izquierda o abajo mengua.
-- El centro no se mueve; va de 5 en 5 % y, mientras se arrastra, una placa
-- pequena arriba a la izquierda dice el tamano ("125%"). handles: los marcos donde se puede pulsar
-- (los que reciben el raton); onDone(escala) al soltar, para guardarla.
ns.SCALE_MIN, ns.SCALE_MAX = 0.5, 2

-- Placa del porcentaje: una para todas las ventanas, encima de todo y sin
-- escalar con la ventana (siempre del mismo tamano)
local percent
local function PercentPlaque()
    if percent then return percent end
    percent = ns.CreateDarkBox(UIParent)
    percent:SetParent(UIParent)
    percent:SetSize(84, 28)
    percent:SetFrameStrata("TOOLTIP")
    percent.text = percent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    percent.text:SetPoint("CENTER", 0, 1)
    percent:Hide()
    return percent
end

function ns.EnableRightDragScale(target, handles, onDone)
    local driver = CreateFrame("Frame")
    local x0, y0, s0, cx, cy
    local function Show(scale)
        local p = PercentPlaque()
        p.text:SetText(("%d%%"):format(math.floor(scale * 100 + 0.5)))
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", target, "TOPLEFT", 66, 2) -- junto al retrato, sobre el borde
        p:Show()
    end
    local function Stop()
        driver:SetScript("OnUpdate", nil)
        onDone(target:GetScale())
        -- La placa se queda un momento para leer el tamano final
        if C_Timer then C_Timer.After(0.8, function() if not driver:GetScript("OnUpdate") then PercentPlaque():Hide() end end) end
    end
    for _, handle in ipairs(handles) do
        handle:HookScript("OnMouseDown", function(_, button)
            if button ~= "RightButton" then return end
            x0, y0 = GetCursorPosition()
            s0 = target:GetScale()
            local es = target:GetEffectiveScale()
            cx, cy = target:GetCenter()
            cx, cy = cx * es, cy * es -- en pixeles de pantalla
            Show(s0)
            driver:SetScript("OnUpdate", function()
                if not IsMouseButtonDown("RightButton") then return Stop() end
                local x, y = GetCursorPosition()
                local s = s0 * (1 + ((x - x0) + (y - y0)) / 600)
                s = math.floor(s * 20 + 0.5) / 20 -- de 5 en 5 %
                s = math.max(ns.SCALE_MIN, math.min(ns.SCALE_MAX, s))
                target:SetScale(s)
                local e = target:GetEffectiveScale()
                target:ClearAllPoints()
                target:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx / e, cy / e)
                Show(s)
            end)
        end)
    end
end

-- Titulos con la fuente de los titulos de la Guia (Morpheus) en los idiomas que
-- la tienen entera; en los demas (cirilico, asiaticos, letras como la l o la r
-- con trazo) se queda la fuente que traia.
local MORPHEUS_LANGS = { enUS = true, esES = true, deDE = true, frFR = true, itIT = true, ptBR = true,
    svSE = true, noNO = true }
function ns.SetTitleFont(fs, size)
    if MORPHEUS_LANGS[ns.UILANG or ""] then fs:SetFont("Fonts\\MORPHEUS.TTF", size, "") end
end

-- ------------------------------------------
-- Iconos de estado de mision: los del propio juego
-- ------------------------------------------
-- Los mismos que pone el cliente en los PNJ, el registro y el rastreador
-- (QuestUtil.GetQuestIconOffer/Active y POIButton, rama forever):
-- ! amarilla para coger, bocadillo "..." en curso, ? amarilla para entregar,
-- la marca del rastreador si esta hecha y el candado si aun no se puede.
ns.STATUS_ICON = {
    AVAILABLE = { file = "Interface\\GossipFrame\\AvailableQuestIcon" },
    IN_LOG = { atlas = "SideInProgressquesticon" },
    READY = { file = "Interface\\GossipFrame\\ActiveQuestIcon" },
    COMPLETED = { atlas = "ui-questtracker-tracker-check" },
    BLOCKED = { atlas = "QuestSharing-QuestLog-Padlock" },
}
-- Color del estado, legible sobre papel y sobre los botones oscuros
ns.STATUS_COLOR = {
    AVAILABLE = { paper = "|cff6e3500", light = "|cffffd100" },
    IN_LOG = { paper = "|cff3a2a12", light = "|cffe0d0b0" },
    READY = { paper = "|cff6e3500", light = "|cffffd100" },
    COMPLETED = { paper = "|cff0d5208", light = "|cff40c040" },
    BLOCKED = { paper = "|cff801408", light = "|cffff4040" },
}

-- Repetibles (q.repeatable): la ? azul del juego mientras esta por coger o por entregar
local REPEATABLE = { atlas = "QuestRepeatableTurnin" }
local function Icon(status, repeatable)
    if repeatable and (status == "AVAILABLE" or status == "READY")
        and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(REPEATABLE.atlas) then
        return REPEATABLE
    end
    return ns.STATUS_ICON[status]
end

function ns.SetStatusIcon(texture, status, repeatable)
    local icon = Icon(status, repeatable)
    if icon.atlas then
        texture:SetAtlas(icon.atlas)
    else
        texture:SetTexture(icon.file)
        texture:SetTexCoord(0, 1, 0, 1)
    end
end

-- Para meterlo en un texto: "|A:atlas:14:14|a" o "|Tfichero:14|t"
function ns.StatusMarkup(status, size, repeatable)
    local icon = Icon(status, repeatable)
    size = size or 14
    if icon.atlas then return ("|A:%s:%d:%d|a"):format(icon.atlas, size, size) end
    return ("|T%s:%d|t"):format(icon.file, size)
end

-- Emblemas de faccion del juego: el pequeno del registro de misiones y el
-- redondo del boton de crear comunidad
ns.FACTION_ATLAS = { Alliance = "questlog-questtypeicon-alliance", Horde = "questlog-questtypeicon-horde" }
ns.FACTION_CREST = { Alliance = "communities-create-button-wow-alliance", Horde = "communities-create-button-wow-horde" }

function ns.FactionMarkup(faction, size)
    local atlas = ns.FACTION_ATLAS[faction]
    return atlas and ("|A:%s:%d:%d|a"):format(atlas, size or 16, size or 16) or ""
end

-- ------------------------------------------
-- Botones de icono que se eligen de uno en uno (como un interruptor)
-- ------------------------------------------
-- options = { { value, tooltip, crests = { atlas, ... } }, ... }. El elegido,
-- a todo color con el brillo de boton marcado; los demas, apagados.
-- Devuelve el grupo con :SetValue(v) (sin llamar a onChange).
function ns.CreateIconToggleGroup(parent, size, options, onChange)
    local group = CreateFrame("Frame", nil, parent)
    group:SetSize(#options * (size + 4) - 4, size)
    group.buttons = {}
    for i, o in ipairs(options) do
        local b = CreateFrame("Button", nil, group)
        b:SetSize(size, size)
        b:SetPoint("LEFT", (i - 1) * (size + 4), 0)
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetAllPoints()
        b.bg:SetColorTexture(0, 0, 0, 0.55)
        b.border = CreateFrame("Frame", nil, b, "BackdropTemplate")
        b.border:SetPoint("TOPLEFT", -3, 3)
        b.border:SetPoint("BOTTOMRIGHT", 3, -3)
        b.border:SetBackdrop({ edgeFile = BORDER, edgeSize = 12 })
        b.icons = {}
        local n = #o.crests
        for j, atlas in ipairs(o.crests) do
            local icon = b:CreateTexture(nil, "ARTWORK")
            local s = n > 1 and size * 0.62 or size - 4
            icon:SetSize(s, s)
            -- Dos emblemas: en diagonal, uno delante del otro
            if n > 1 then
                icon:SetPoint(j == 1 and "TOPLEFT" or "BOTTOMRIGHT", j == 1 and 2 or -2, j == 1 and -2 or 2)
            else
                icon:SetPoint("CENTER")
            end
            icon:SetAtlas(atlas)
            b.icons[j] = icon
        end
        b.glow = b:CreateTexture(nil, "OVERLAY", nil, 2)
        b.glow:SetAllPoints()
        b.glow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        b.glow:SetBlendMode("ADD")
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
        hl:SetBlendMode("ADD")
        b:SetScript("OnClick", function()
            group:SetValue(o.value)
            if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
            onChange(o.value)
        end)
        ns.AddTooltip(b, o.tooltip)
        b.value = o.value
        group.buttons[i] = b
    end
    function group:SetValue(value)
        for _, b in ipairs(self.buttons) do
            local on = b.value == value
            b.glow:SetShown(on)
            b.border:SetBackdropBorderColor(on and 1 or 0.55, on and 0.82 or 0.5, on and 0 or 0.45)
            for _, icon in ipairs(b.icons) do
                icon:SetDesaturated(not on)
                icon:SetAlpha(on and 1 or 0.6)
            end
        end
    end
    return group
end

-- Portal de entrada: azul en las mazmorras, verde en las bandas (el mismo atlas en
-- gris y tenido). En el mapa del mundo (UI/MapPins.lua) y en los planos (UI/DungeonMap.lua).
function ns.TintPortal(texture, isRaid)
    texture:SetDesaturated(isRaid and true or false)
    if isRaid then texture:SetVertexColor(0.35, 1, 0.35) else texture:SetVertexColor(1, 1, 1) end
end

-- Selector de faccion (Ambas / Alianza / Horda): el mismo filtro en todas las
-- secciones (ns.FactionFilter / ns.SetFilter "faction"). Quien lo crea lo coloca
-- y, en su Refresh, llama a :Sync() para seguir el valor compartido.
function ns.CreateFactionToggle(parent, size)
    local L = ns.L
    local A, H = ns.FACTION_CREST.Alliance, ns.FACTION_CREST.Horde
    local group = ns.CreateIconToggleGroup(parent, size or 24, {
        { value = "Both", tooltip = L.FACTION_ALL, crests = { A, H } },
        { value = "Alliance", tooltip = L.FACTION_ALLIANCE, crests = { A } },
        { value = "Horde", tooltip = L.FACTION_HORDE, crests = { H } },
    }, function(value) ns.SetFilter("faction", value ~= "Both" and value or nil) end)
    function group:Sync() self:SetValue(ns.FactionFilter and ns.FactionFilter() or "Both") end
    group:Sync()
    return group
end

-- Pestanas laterales del libro (Mazmorras y Bandas): las que se ven, una debajo de otra, sin
-- el hueco de las escondidas (Requisito de acceso, Conjuntos). order: sus claves en orden.
function ns.StackSideTabs(tabs, order, book)
    local previous
    for _, key in ipairs(order) do
        local tab = tabs[key]
        if tab and tab:IsShown() then
            tab:ClearAllPoints()
            if previous then
                tab:SetPoint("TOP", previous, "BOTTOM", 0, 2)
            else
                tab:SetPoint("TOPLEFT", book, "TOPRIGHT", -12, -35)
            end
            previous = tab
        end
    end
end

-- ScrollFrame con la barra fina del Diario (MinimalScrollBar) pegada a su
-- borde derecho; quien lo crea lo ancla dejando ~18 px a la derecha.
function ns.CreateScrollFrame(parent)
    if ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar then
        local scroll = CreateFrame("ScrollFrame", nil, parent)
        local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
        bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 6, 0)
        bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 6, 0)
        ScrollUtil.InitScrollFrameWithScrollBar(scroll, bar)
        return scroll
    end
    return CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
end

-- Tarjetas por fila de las cuadriculas (Mazmorras, Bandas, Registro de viajero): ns.db.gridDungeons,
-- gridRaids y gridEvents, de 2 a 5 (Opciones > Modo aventura > Portada). Siempre el mismo ancho
-- total que las 3 de serie (el boton de instancia del Diario a escala, 236x130); el alto y el
-- titulo siguen al ancho de la tarjeta.
ns.GRID_COLS_MIN, ns.GRID_COLS_MAX = 2, 5
local GRID_TOTAL = 3 * 236 + 2 * 14
-- top: donde empieza la cuadricula dentro de la pagina. Siempre caben dos filas enteras (con 2
-- por fila, 4 tarjetas a la vista): si no, la tarjeta se encoge en su proporcion y la cuadricula
-- se centra (offsetX, el margen de la izquierda).
local GRID_GAP_Y = 12
function ns.GridLayout(key, top)
    local cols = math.floor(tonumber(ns.db and ns.db[key]) or 3)
    cols = math.max(ns.GRID_COLS_MIN, math.min(ns.GRID_COLS_MAX, cols))
    local gap = cols >= 5 and 8 or cols == 4 and 10 or 14
    local w = math.floor((GRID_TOTAL - (cols - 1) * gap) / cols)
    local h = math.floor(w * 130 / 236 + 0.5)
    local avail = ns.BOOK and ns.BOOK.height and top and (ns.BOOK.height - top - 6)
    -- 2 por fila: banners anchos y bajos (ns.MakeBannerCard), tres filas a la vista
    if cols == 2 and avail then
        h = math.floor((avail - 2 * GRID_GAP_Y) / 3)
        return cols, w, h, gap, 16, 0, true
    end
    if avail and 2 * h + GRID_GAP_Y > avail then
        h = math.floor((avail - GRID_GAP_Y) / 2)
        w = math.floor(h * 236 / 130)
    end
    local offsetX = math.floor((GRID_TOTAL - (cols * w + (cols - 1) * gap)) / 2)
    local title = math.max(11, math.min(24, math.floor(18 * w / 236 + 0.5)))
    return cols, w, h, gap, title, offsetX, false
end

-- Estilo banner (2 por fila): franja oscura arriba con el nombre a la izquierda y lo que va a la
-- derecha (progreso), y abajo lo de cada esquina. Las regiones que no vienen se quedan donde estan.
local bannerCards = setmetatable({}, { __mode = "k" })
function ns.MakeBannerCard(card, title, topRight, bottomLeft, bottomRight)
    bannerCards[card] = true
    local band = card:CreateTexture(nil, "ARTWORK", nil, 2)
    band:SetPoint("TOPLEFT", card.art, "TOPLEFT")
    band:SetPoint("TOPRIGHT", card.art, "TOPRIGHT")
    band:SetHeight(34)
    band:SetColorTexture(1, 1, 1, 1)
    if CreateColor and band.SetGradient then
        band:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0.7))
    else
        band:SetColorTexture(0, 0, 0, 0.6)
    end
    ns.SetTitleFont(card.name, title)
    card.name:ClearAllPoints()
    card.name:SetPoint("TOPLEFT", 14, -12)
    card.name:SetPoint("TOPRIGHT", -110, -12)
    card.name:SetJustifyH("LEFT")
    card.name:SetJustifyV("TOP")
    card.name:SetMaxLines(1)
    if card.name.SetHeight then card.name:SetHeight(title + 4) end
    for _, spot in ipairs({ { topRight, "TOPRIGHT", -12, -13 }, { bottomLeft, "BOTTOMLEFT", 14, 10 },
        { bottomRight, "BOTTOMRIGHT", -12, 10 } }) do
        local region = spot[1]
        if region then
            region:ClearAllPoints()
            region:SetPoint(spot[2], spot[3], spot[4])
        end
    end
end

-- Tarjetas de las cuadriculas al pasar el raton: borde dorado (no azul) y luz dorada suave. Sin mover la tarjeta: al moverse, el raton salia de ella y volvia a
-- entrar sin parar. Se llama al final de cada CreateCard (HookScript no pisa sus OnEnter)
function ns.AddCardHover(card)
    if not card.HookScript then return end
    for _, region in ipairs({ card:GetRegions() }) do -- el resaltado del Diario (azul), en oro
        if region.GetDrawLayer and region:GetDrawLayer() == "HIGHLIGHT" and region.SetVertexColor then
            region:SetDesaturated(true)
            region:SetVertexColor(1, 0.86, 0.55)
            region:SetAlpha(0.45) -- sutil: un borde calido, no un bloque dorado
        end
    end
    -- Luz dorada suave sobre la ilustracion, solo con el raton encima (sin animaciones: con
    -- SetToFinalAlpha al reves se quedaba encendida en todas y en blanco en algunas)
    local light = card:CreateTexture(nil, "ARTWORK", nil, 7)
    light:SetAllPoints(card.art or card)
    light:SetColorTexture(1, 0.8, 0.45, 0.05)
    light:SetBlendMode("ADD")
    light:Hide()
    card:HookScript("OnEnter", function() light:Show() end)
    card:HookScript("OnLeave", function() light:Hide() end)
    card:HookScript("OnHide", function() light:Hide() end)
end

-- ns.IsBannerCard: para los tests
function ns.IsBannerCard(card) return bannerCards[card] or false end

-- El arte de una tarjeta banner: el de siempre (hecho para ~1,9:1) recortado por arriba y por
-- abajo hasta la proporcion del banner, en vez de estirarlo. Si quien pone el arte no ha vuelto
-- a poner sus coordenadas (siguen las del ultimo recorte), no se recorta otra vez.
local CARD_ART_ASPECT = (236 - 12) / (130 - 12)
function ns.CropBannerArt(texture, card)
    if not bannerCards[card] then return end
    local ulx, uly, llx, lly, urx = texture:GetTexCoord()
    if type(uly) ~= "number" or type(lly) ~= "number" then return end
    local last = rawget(texture, "dqaCrop")
    if last and math.abs(last[1] - uly) < 1e-4 and math.abs(last[2] - lly) < 1e-4 then return end
    local w, h = card:GetWidth(), card:GetHeight()
    if type(w) ~= "number" or type(h) ~= "number" or h <= 12 then return end
    w, h = w - 12, h - 12
    local to = w / h
    if to <= CARD_ART_ASPECT then return end
    local span = lly - uly
    local keep = span * CARD_ART_ASPECT / to
    local top = uly + (span - keep) * 0.4
    texture:SetTexCoord(ulx, urx, top, top + keep)
    texture.dqaCrop = { top, top + keep }
end

-- Desplegable "Tarjetas: 3" en la cabecera de cada cuadricula, con las mismas columnas que
-- Opciones > Modo aventura > Portada. Elegir rehace la ventana (al soltar el menu: el boton
-- tambien se rehace).
function ns.CreateGridColumnsButton(parent, key)
    local button = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    button:SetWidth(112)
    local function Set(cols)
        if ns.db[key] == cols then return end
        ns.db[key] = cols
        C_Timer.After(0, ns.RebuildMainFrame)
    end
    if button.SetupMenu then
        button:SetupMenu(function(_, root)
            root:CreateTitle(ns.L.GRID_MENU_TITLE)
            for cols = ns.GRID_COLS_MIN, ns.GRID_COLS_MAX do
                root:CreateRadio(ns.L.GRID_MENU_ITEM:format(cols), function() return ns.db[key] == cols end,
                    function() Set(cols) end)
            end
        end)
    end
    if button.OverrideText then button:OverrideText(ns.L.GRID_MENU:format(select(1, ns.GridLayout(key)))) end
    button:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(ns.L.GRID_COLS_TOOLTIP, nil, nil, nil, nil, true)
        GameTooltip:Show()
    end)
    button:HookScript("OnLeave", GameTooltip_Hide)
    return button
end
