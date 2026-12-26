local _, ns = ...

-- ==========================================
-- PIEZAS DE LA VENTANA: el arte del propio juego
-- ==========================================
-- Todo sale del cliente de Forever: el libro y las tarjetas de la Guía de aventuras, los tablones de mando de cada
-- facción, los botones rojos, las placas de sus listas y sus letras (Morpheus en los títulos, Friz en lo demás).
-- Dos superficies, dos tintas:
--   papel (libro y pergaminos): tinta oscura, se LEE          -> text, dim, head, green, orange, red, yellow, link, q0-q5
--   placa oscura (filas, tarjetas y botones): claro, se PULSA -> white, soft, gold, good, warn, bad, Q0-Q5
-- Los colores se leen al crear cada pieza: cambiar de tema rehace la ventana (ns.SetLook).

local K = {}
ns.Kit = K
ns.Pages = {} -- las pantallas de la ventana (UI/Shell.lua)
K.root = UIParent -- la ventana, cuando existe
local DIR = "Interface\\AddOns\\DungeonQuestAtlas\\Art\\"
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

-- ------------------------------------------
-- Colores
-- ------------------------------------------
local PAPER = { text = "241303", dim = "3E260C", head = "450700", green = "103F09", orange = "622800", red = "7A0A04", yellow = "533300",
    link = "0B2B57", line = "6B4C26", q0 = "4A453E", q1 = "241303", q2 = "0C5207", q3 = "003C85", q4 = "5A1286", q5 = "843A00" }
local DARK_PAPER = { text = "EFDFC2", dim = "C3AB86", head = "F0B45A", green = "8FD87E", orange = "FFB067", red = "FF8B78", yellow = "FFD75E",
    link = "8CC4FF", line = "7A6242", q0 = "A9A197", q1 = "EFDFC2", q2 = "5FE05A", q3 = "62B2FF", q4 = "CB8CFF", q5 = "FFA04A" }
local PLATE = { white = "FFF6E3", soft = "C9B493", gold = "FFD100", good = "5FE65A", warn = "FFA64D", bad = "FF6A55", brand = "D597FF",
    Q0 = "9D9D9D", Q1 = "FFFFFF", Q2 = "1EFF00", Q3 = "3E9BFF", Q4 = "C06BFF", Q5 = "FF8000" }
for _, set in ipairs({ PAPER, DARK_PAPER, PLATE }) do
    for name, hex in pairs(set) do
        set[name] = { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, hex = hex }
    end
end

function ns.IsDarkTheme() return ns.db ~= nil and ns.db.look == "dark" end
local function Color(name) return PLATE[name] or (ns.IsDarkTheme() and DARK_PAPER or PAPER)[name] end

function K.C(name) local c = Color(name) return c[1], c[2], c[3] end                    -- r, g, b
function K.X(name, text) return "|cff" .. Color(name).hex .. (text and text .. "|r" or "") end -- para un texto
function K.Quality(q, plate) return (plate and "Q" or "q") .. max(0, min(5, q or 1)) end

function ns.SetLook(look)
    ns.db.look = look
    ns.RebuildMainFrame()
end
-- El papel del tema oscuro es el mismo, teñido
function K.TintPaper(t) if ns.IsDarkTheme() then t:SetVertexColor(0.3, 0.26, 0.24) else t:SetVertexColor(1, 1, 1) end end

-- ------------------------------------------
-- Letra
-- ------------------------------------------
-- A las del juego les faltan letras del polaco, el checo, el turco y el vietnamita: ahí, Fira Sans (OFL, Art/Fonts).
-- En coreano y chino, la que ponga el juego.
local FILES = { body = { "Fonts\\FRIZQT__.TTF", "Fonts\\FRIZQT___CYR.TTF" }, title = { "Fonts\\MORPHEUS.TTF", "Fonts\\MORPHEUS_CYR.TTF" } }
local OWN = { body = DIR .. "Fonts\\FiraSans-Regular.ttf", title = DIR .. "Fonts\\FiraSans-SemiBold.ttf" }
local OWN_LANGS = { plPL = true, csCZ = true, trTR = true, viVN = true }
local ALPHABETS = { "roman", "korean", "simplifiedchinese", "traditionalchinese", "russian" }
local fonts = {}

function K.Font(face, size)
    face = face == "title" and "title" or "body"
    local own = OWN_LANGS[ns.UILANG]
    local key = face .. size .. (own and "x" or "")
    if fonts[key] then return fonts[key] end
    local name = "DungeonQuestAtlasFont_" .. key:gsub("%W", "_")
    local roman = own and OWN[face] or FILES[face][1]
    local font
    if CreateFontFamily and GameFontNormal.GetFontObjectForAlphabet then
        local members = {}
        for i, alphabet in ipairs(ALPHABETS) do
            local game = alphabet ~= "roman" and alphabet ~= "russian" and GameFontNormal:GetFontObjectForAlphabet(alphabet)
            members[i] = { alphabet = alphabet, file = game and game:GetFont() or alphabet == "russian" and FILES[face][2] or roman, height = size, flags = "" }
        end
        font = CreateFontFamily(name, members)
    else
        font = CreateFont(name)
        font:SetFont(roman, size, "")
    end
    font:SetJustifyH("LEFT") -- cambiar la letra de un texto ya hecho le pone también la alineación de esta
    fonts[key] = font
    return font
end

function K.Lead(size) return floor(size * 0.2 + 0.5) end -- aire entre líneas

-- Color y sombra: sobre placa, negra; sobre papel, ninguna
function K.Ink(fs, color)
    fs:SetTextColor(K.C(color))
    fs:SetShadowOffset(PLATE[color] and 1 or 0, PLATE[color] and -1 or 0)
    fs:SetShadowColor(0, 0, 0, 1)
end

function K.Text(parent, size, color, face)
    local fs = parent:CreateFontString(nil, "ARTWORK", nil, 5)
    fs:SetFontObject(K.Font(face, size))
    K.Ink(fs, color or "text")
    fs:SetJustifyH("LEFT")
    fs:SetSpacing(K.Lead(size))
    return fs
end

-- Un texto de una sola línea que acaba en "..." si no cabe
function K.Line1(parent, size, color, face)
    local fs = K.Text(parent, size, color, face)
    fs:SetWordWrap(false)
    return fs
end

-- Alto de un texto en un ancho dado (para las filas que crecen)
local ruler
function K.TextHeight(text, size, width, face, lines)
    if not ruler or ruler:GetParent() ~= K.root then ruler = K.Text(K.root, 12); ruler:Hide() end
    ruler:SetFontObject(K.Font(face, size))
    ruler:SetSpacing(K.Lead(size))
    ruler:SetMaxLines(lines or 0)
    ruler:SetWidth(width)
    ruler:SetText(text)
    return ruler:GetStringHeight()
end

function K.TextWidth(text, size, face)
    K.TextHeight(text, size, 2000, face)
    return ceil(ruler:GetUnboundedStringWidth())
end

-- ------------------------------------------
-- Dibujos del juego
-- ------------------------------------------
function K.Info(atlas) return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) or nil end

-- Un dibujo del juego a su tamaño (o a w x h). Si el cliente no lo tiene, el hueco se queda vacío, sin error
function K.Atlas(parent, atlas, w, h, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
    local info = K.Info(atlas)
    if info then t:SetAtlas(atlas) end
    t:SetSize(w or info and info.width or 16, h or w or info and info.height or 16)
    return t
end

-- Un dibujo del juego que llena w x h sin deformarse: se recorta lo que sobra (por los lados, por igual; por alto, de abajo)
function K.Crop(t, atlas, w, h)
    local i = K.Info(atlas)
    if not (i and w > 0 and h > 0) then return end
    local L, R, T, B = i.leftTexCoord, i.rightTexCoord, i.topTexCoord, i.bottomTexCoord
    local k = (w / h) / (i.width / i.height)
    if k < 1 then local cut = (R - L) * (1 - k) / 2; L, R = L + cut, R - cut else B = T + (B - T) / k end
    t:SetTexture(i.file)
    t:SetTexCoord(L, R, T, B)
end

-- El mismo estirado en 3 o 9 trozos: las esquinas (l, t, r, b, en sus unidades) no se deforman. scale: tamaño de las
-- esquinas. skip: cuánto de arriba no se usa; el borde de arriba es entonces el de abajo en espejo
function K.Slice(frame, atlas, l, t, r, b, layer, sub, scale, skip)
    local s, parts = {}, {}
    scale = scale or 1
    local cols, rows = { l > 0, true, r > 0 }, { t > 0, true, b > 0 }
    for y = 1, 3 do
        for x = 1, 3 do
            if rows[y] and cols[x] then
                local p = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
                p.x, p.y = x, y
                parts[#parts + 1] = p
            end
        end
    end
    function s:SetAtlas(name)
        local i = K.Info(name)
        if not i then return self:SetShown(false) end
        local L, R, T, B = i.leftTexCoord, i.rightTexCoord, i.topTexCoord, i.bottomTexCoord
        local w, h = (R - L) / i.width, (B - T) / i.height
        local xs, low = { L, L + l * w, R - r * w, R }, B - b * h
        local ys = { skip and { B, low } or { T, T + t * h }, { T + (skip or t) * h, low }, { low, B } }
        for _, p in ipairs(parts) do
            p:SetTexture(i.file)
            p:SetTexCoord(xs[p.x], xs[p.x + 1], ys[p.y][1], ys[p.y][2])
        end
    end
    function s:SetShown(on) for _, p in ipairs(parts) do p:SetShown(on and true or false) end end
    function s:SetAlpha(a) for _, p in ipairs(parts) do p:SetAlpha(a) end end
    function s:SetVertexColor(...) for _, p in ipairs(parts) do p:SetVertexColor(...) end end
    -- Cuánto sobresale del marco por cada lado
    function s:SetOutset(ol, ot, oright, ob)
        -- Dónde empieza y acaba cada columna y cada fila: { esquina del marco, desplazamiento }
        local xs = { { "LEFT", -ol }, { "LEFT", l * scale - ol }, { "RIGHT", oright - r * scale }, { "RIGHT", oright } }
        local ys = { { "TOP", ot }, { "TOP", ot - t * scale }, { "BOTTOM", b * scale - ob }, { "BOTTOM", -ob } }
        for _, p in ipairs(parts) do
            local x, y = p.x, p.y
            p:SetPoint("TOPLEFT", frame, ys[y][1] .. xs[x][1], xs[x][2], ys[y][2])
            p:SetPoint("BOTTOMRIGHT", frame, ys[y + 1][1] .. xs[x + 1][1], xs[x + 1][2], ys[y + 1][2])
        end
    end
    s:SetOutset(0, 0, 0, 0)
    s:SetAtlas(atlas)
    return s
end

function K.Fill(parent, r, g, b, a, layer, sub)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
    t:SetColorTexture(r, g, b, a or 1)
    return t
end

-- Línea fina de tinta que se pierde por los lados
function K.Rule(parent, alpha)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(1)
    local r, g, b = K.C("line")
    for i = 1, 2 do
        local t = K.Fill(f, 1, 1, 1, 1, "BORDER")
        t:SetPoint(i == 1 and "TOPLEFT" or "TOPRIGHT")
        t:SetPoint(i == 1 and "BOTTOMRIGHT" or "BOTTOMLEFT", f, "BOTTOM")
        local clear, full = CreateColor(r, g, b, 0), CreateColor(r, g, b, alpha or 0.75)
        t:SetGradient("HORIZONTAL", i == 1 and clear or full, i == 1 and full or clear)
    end
    return f
end

-- ------------------------------------------
-- Iconos con nombre: los símbolos que ya usa el juego
-- ------------------------------------------
local ICONS = { check = "ui-questtracker-tracker-check", tick = "common-icon-checkmark-yellow", lock = "QuestSharing-QuestLog-Padlock",
    star = "auctionhouse-icon-favorite-off", star_on = "auctionhouse-icon-favorite", close = "common-icon-redx", pick = "QuestNormal", give = "QuestTurnin",
    log = "SideInProgressquesticon", door = "dungeon", raid = "raid", skull = "DungeonSkull", pin = "Waypoint-MapPin-Tracked", coin = "coin-gold",
    right = "common-icon-forwardarrow", left = "common-icon-backarrow", search = "common-search-magnifyingglass", options = "questlog-icon-setting",
    legacy = "Legacy-Tree-Frame-Points-Icon", warn = "QuestPortraitIcon-SandboxQuest",
    chain = "questlog-storylineicon", chain_pick = "quest-campaign-available", chain_give = "quest-campaign-turnin" }
local FACTION = { Horde = "communities-create-button-wow-horde", Alliance = "communities-create-button-wow-alliance" }

function K.SetIcon(t, name, off)
    t:SetAtlas(ICONS[name] or FACTION[name] or name)
    t:SetDesaturated(off and true or false)
    t:SetAlpha(off and 0.55 or 1)
end
function K.Icon(parent, name, w, h, layer, sub)
    return K.Atlas(parent, ICONS[name] or FACTION[name] or name, w, h, layer, sub)
end
-- Dentro de un texto: K.Mark("check", 14)
function K.Mark(name, size, h) return ("|A:%s:%d:%d|a"):format(ICONS[name] or FACTION[name] or name, h or size, size) end

-- Los marcapáginas y las secciones: los iconos de las pestañas del cliente de Forever
function K.TabIcon(name) return "Interface\\Icons\\INV_SideTab_" .. name .. "_c60" end

-- ------------------------------------------
-- Ilustraciones originales: las pantallas de carga del propio juego
-- ------------------------------------------
-- Clásicas: del cliente, por su FileDataID (cuadradas, el juego las estira a 4:3; el dibujo sin el rótulo va del 25 al
-- 79,7 % del alto). Las nuevas van recortadas en Art/Load (2,64 de ancho por 1 de alto).
local LOAD = { RFC = 131862, DM = 131833, WC = 131882, SFK = 131869, BFD = 131823, STOCKS = 131870, GNOMER = 131841, RFK = 131865,
    SM_GY = 131852, SM_LIB = 131852, SM_ARM = 131852, SM_CATH = 131852, RFD = 131864, ULDA = 131876, ZF = 131885, MARA = 131850,
    ST = 131872, BRD = 131824, LBRS = 131825, UBRS = 131825, DM_E = 131835, DM_W = 131835, DM_N = 131835, SCHOLO = 131868,
    STRAT_LIVE = 131871, STRAT_UD = 131871, ONYXIA = 131863 }
local NEW = { BLACKMAW = true, LORDAERON = true, DALARAN = true, THANES = true, EXCAVATION = true, DROWNED = true, ALCAZ = true,
    SHAPERS = true, KROLDOK = true, HYJAL = true, BARROW = true }
-- Altura del centro del encuadre (0 arriba, 1 abajo)
local CENTER = { BLACKMAW = 0.45, HYJAL = 0.3, BARROW = 0.45, LORDAERON = 0.45, DALARAN = 0.4, THANES = 0.42, KROLDOK = 0.45, DROWNED = 0.4,
    LBRS = 0.4, UBRS = 0.4, MARA = 0.2, ST = 0.4, ZF = 0.6, SCHOLO = 0.3, DM_E = 0.6, ONYXIA = 0.2 }
local missing = {} -- las que este cliente no tiene

function K.SetArt(t, d, w, h)
    local own = NEW[d.key]
    local file = own and (DIR .. "Load\\" .. d.key) or LOAD[d.key]
    if file and not missing[d.key] and t:SetTexture(file) ~= false then
        local top, bottom, aspect = own and 0 or 0.25, own and 1 or 0.797, own and 2.64 or 2.437
        local ratio = w / h
        if ratio >= aspect then -- más apaisada: se recorta por arriba y por abajo
            local keep = (bottom - top) * aspect / ratio
            local y = top + (bottom - top - keep) * (CENTER[d.key] or 0.5)
            t:SetTexCoord(0.01, 0.99, y, y + keep)
        else
            local x = (1 - ratio / aspect) / 2
            t:SetTexCoord(max(0.01, x), min(0.99, 1 - x), top, bottom)
        end
        return
    end
    missing[d.key] = true
    ns.SetDungeonArt(t, d, "card")
end

-- ------------------------------------------
-- Escenarios
-- ------------------------------------------
-- El libro abierto de la Guía de aventuras. Devuelve la página izquierda y la derecha
function K.Book(parent)
    local bg = parent:CreateTexture(nil, "BACKGROUND", nil, -6)
    bg:SetTexture("Interface\\EncounterJournal\\UI-EJ-JournalBG")
    bg:SetTexCoord(0, 0.766601562, 0, 0.830078125)
    bg:SetAllPoints()
    K.TintPaper(bg)
    parent.paper = bg
    if not ns.IsDarkTheme() then -- el del juego es oscuro para leer letra pequeña: se aclara sumándole casi la mitad de sí mismo
        local light = parent:CreateTexture(nil, "BACKGROUND", nil, -5)
        light:SetTexture("Interface\\EncounterJournal\\UI-EJ-JournalBG")
        light:SetTexCoord(0, 0.766601562, 0, 0.830078125)
        light:SetAllPoints()
        light:SetBlendMode("ADD")
        light:SetAlpha(0.45)
    end
    local left, right = CreateFrame("Frame", nil, parent), CreateFrame("Frame", nil, parent)
    left:SetPoint("TOPLEFT", 24, -14)
    left:SetPoint("BOTTOMRIGHT", parent, "BOTTOM", -28, 12)
    right:SetPoint("TOPLEFT", parent, "TOP", 42, -14)
    right:SetPoint("BOTTOMRIGHT", -24, 12)
    return left, right
end

-- La galería: el fondo de roca de las listas de mazmorras de la Guía
function K.Gallery(parent)
    local bg = K.Atlas(parent, "UI-EJ-Classic", nil, nil, "BACKGROUND", -6)
    bg:SetAllPoints()
    return bg
end

-- El tablón de mando de tu facción: tablas de la Horda o sillares de la Alianza
function K.Side() return UnitFactionGroup("player") == "Alliance" and "Alliance" or "Horde" end
function K.Board(parent)
    local bg = parent:CreateTexture(nil, "BACKGROUND", nil, -7)
    bg:SetAtlas("UI-Frame-" .. K.Side() .. "-BackgroundTile")
    bg:SetHorizTile(true)
    bg:SetVertTile(true)
    bg:SetAllPoints()
    return bg
end

-- Los pergaminos del juego van oscuros por arriba, donde llevan un cuadro. Con text no: ahí la tinta no se leería
local DARK_TOP = 158 -- con esquinas de 88, los dos trozos casan sin costura
-- Pergamino clavado en el tablón, de cualquier tamaño: las esquinas quemadas no se deforman
function K.Parchment(parent, w, h, wide, text)
    local p = CreateFrame("Frame", nil, parent)
    p:SetSize(w, h)
    p.paper = K.Slice(p, "UI-Frame-" .. K.Side() .. (wide and "-CardParchmentWider" or "-CardParchment"), 60, 88, 60, 88, "BACKGROUND", -4, 0.8, text and DARK_TOP)
    if ns.IsDarkTheme() then p.paper:SetVertexColor(0.3, 0.26, 0.24) end
    p.nail = K.Atlas(p, "warboard-parchment-nail", 26, 25, "ARTWORK", 7)
    p.nail:SetPoint("CENTER", p, "TOP", 0, -10)
    return p
end

-- Marco de cuadro en los colores de tu facción. frame.art: la ilustración, por dentro
function K.Picture(parent, w, h, side)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, h)
    f.art = f:CreateTexture(nil, "BACKGROUND", nil, -2)
    f.art:SetPoint("TOPLEFT", 2, -2)
    f.art:SetPoint("BOTTOMRIGHT", -2, 2)
    f.edge = K.Slice(f, "UI-Frame-" .. (side or K.Side()) .. "-PortraitWider", 28, 28, 28, 28, "BORDER", 2, 0.75)
    f.edge:SetOutset(6, 6, 6, 6)
    function f:SetArt(d) K.SetArt(self.art, d, self:GetWidth() - 4, self:GetHeight() - 4) end
    return f
end

-- Cinta de pergamino con un texto
function K.Ribbon(parent, w, text)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w, 44)
    f.back = K.Slice(f, "UI-Frame-" .. K.Side() .. "-Ribbon", 60, 0, 60, 0, "ARTWORK", 1, 0.62)
    f.back:SetOutset(8, 5, 8, 5)
    f.text = K.Line1(f, 13, "text")
    f.text:SetDrawLayer("ARTWORK", 6)
    f.text:SetTextColor(0.17, 0.09, 0.02)
    f.text:SetPoint("CENTER", 0, 2)
    f.text:SetJustifyH("CENTER")
    function f:SetText(t)
        self.text:SetText(t)
        self:SetWidth(max(w, ceil(self.text:GetUnboundedStringWidth()) + 74))
    end
    if text then f:SetText(text) end
    return f
end

-- Placa pequeña y oscura para un dato suelto encima de una ilustración
function K.Chip(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(20)
    K.Atlas(f, "common-currencybox-a", nil, nil, "BACKGROUND"):SetAllPoints()
    f.text = K.Line1(f, 11, "white")
    f.text:SetPoint("CENTER", 0, 0.5)
    function f:SetText(t) self.text:SetText(t); self:SetWidth(ceil(self.text:GetUnboundedStringWidth()) + 16) end
    return f
end

-- Una calavera por jefe: apagada mientras vive. skulls:Set(muertos, total, ancho máximo)
function K.Skulls(parent, size)
    local g = CreateFrame("Frame", nil, parent)
    g:SetHeight(size)
    g.list = {}
    function g:Set(killed, total, room)
        local step = min(size + 3, room and room / total or size + 3)
        for i = 1, max(total, #self.list) do
            local t = self.list[i]
            if not t then t = K.Icon(self, "skull", size, size); self.list[i] = t end
            t:SetShown(i <= total)
            t:SetPoint("LEFT", (i - 1) * step, 0)
            t:SetDesaturated(i > killed)
            t:SetAlpha(i > killed and 0.45 or 1)
        end
        self:SetWidth(max(1, (total - 1) * step + size))
    end
    return g
end

-- Cuero oscuro con marco de bronce: donde va un modelo o una imagen dentro del libro
function K.Well(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.back = K.Atlas(f, "legacy-challenge-bg", nil, nil, "BACKGROUND", -3)
    f.back:SetAllPoints()
    f.edge = CreateFrame("Frame", nil, f)
    f.edge:SetAllPoints()
    f.edge:SetFrameLevel(f:GetFrameLevel() + 6)
    local t = K.Atlas(f.edge, "heavybronze-frame-basic", nil, nil, "OVERLAY")
    t:SetPoint("TOPLEFT", -9, 9)
    t:SetPoint("BOTTOMRIGHT", 9, -9)
    return f
end

-- ------------------------------------------
-- Botones
-- ------------------------------------------
function ns.Nothing() end
function K.Click() if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end end
function K.Page() if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_ABILITY_PAGE_TURN) end end

-- Añade una función a un script sin quitar la que hubiera. Como HookScript, pero GetScript las da todas: es lo que
-- ejecuta el mando al señalar (UI/GamepadNav.lua)
function K.Hook(f, script, fn)
    local old = f:GetScript(script)
    f:SetScript(script, old and function(...) old(...) fn(...) end or fn)
end

function K.Tip(widget, text)
    widget.tip = text
    if widget.hasTip then return end
    widget.hasTip = true
    K.Hook(widget, "OnEnter", function(self)
        local t = self.tip
        if type(t) == "function" then t = t(self) end
        if not t or t == "" then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(t, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    K.Hook(widget, "OnLeave", function() GameTooltip:Hide() end)
end

-- El botón rojo grande del juego en tres trozos, a cualquier alto
local function RedSkin(b, kit)
    local parts = {}
    for i, side in ipairs({ "Left", "Right", "Center" }) do
        parts[i] = b:CreateTexture(nil, "BACKGROUND", nil, i == 3 and 0 or 1)
        parts[i].side = side
    end
    local L, R, C = parts[1], parts[2], parts[3]
    L:SetPoint("TOPLEFT")
    L:SetPoint("BOTTOMLEFT")
    R:SetPoint("TOPRIGHT")
    R:SetPoint("BOTTOMRIGHT")
    C:SetPoint("TOPLEFT", L, "TOPRIGHT", -0.5, 0)
    C:SetPoint("BOTTOMRIGHT", R, "BOTTOMLEFT", 0.5, 0)
    local glow = K.Atlas(b, "128-RedButton-Highlight", nil, nil, "HIGHLIGHT")
    glow:SetBlendMode("ADD")
    glow:SetAllPoints()
    function b:Paint(state)
        for _, t in ipairs(parts) do
            local i = K.Info(t.side == "Center" and "_" .. kit .. "-Center" .. state or kit .. "-" .. t.side .. state)
            if i then
                -- Del trozo derecho, solo la esquina: el resto lo pone el centro
                local keep = t.side == "Right" and 114 / i.width or 1
                t:SetTexture(i.file)
                t:SetTexCoord(i.rightTexCoord - (i.rightTexCoord - i.leftTexCoord) * keep, i.rightTexCoord, i.topTexCoord, i.bottomTexCoord)
            end
        end
    end
    function b:FitSkin()
        local w = min(114 * self:GetHeight() / 128, self:GetWidth() / 2)
        L:SetWidth(w)
        R:SetWidth(w)
    end
    b:HookScript("OnSizeChanged", b.FitSkin)
end

-- El botón oscuro de bronce (el de los menús de Forever)
local function DarkSkin(b)
    local t = b:CreateTexture(nil, "BACKGROUND")
    t:SetPoint("TOPLEFT", -4, 4)
    t:SetPoint("BOTTOMRIGHT", 4, -4)
    local STATE = { [""] = "normal", ["-Pressed"] = "pressed", ["-Disabled"] = "disabled", over = "hover" }
    function b:Paint(state) t:SetAtlas("common-button-tertiary-" .. STATE[state]) end
    function b:FitSkin() end
    K.Hook(b, "OnEnter", function(self) if self:IsEnabled() then self:Paint("over") end end)
    K.Hook(b, "OnLeave", function(self) if self:IsEnabled() then self:Paint("") end end)
end

-- kind: "main" (el siguiente paso, con borde de oro: uno por pantalla), "red" (acción de una hoja) o nada (lo demás).
-- opts: icon (nombre de K.Icon) delante del texto
function K.Button(parent, kind, label, onClick, template, name)
    local b = CreateFrame("Button", name, parent, template)
    local red = kind == "main" or kind == "red"
    b:SetHeight(kind == "main" and 36 or red and 28 or 26)
    b.pad = kind == "main" and 26 or red and 18 or 13
    if red then RedSkin(b, kind == "main" and "128-GoldRedButton" or "128-RedButton") else DarkSkin(b) end
    b.label = K.Line1(b, kind == "main" and 15 or red and 13 or 12, "gold")
    b.label:SetJustifyH("CENTER")
    local shift = 0
    local function Place(dy) b.label:SetPoint("CENTER", shift, (dy or 0) + 0.5) end
    Place()
    function b:SetIcon(icon, size)
        size = size or 16
        if not self.icon then
            self.icon = K.Icon(self, icon, size)
            self.icon:SetPoint("RIGHT", self.label, "LEFT", -5, 0)
        end
        K.SetIcon(self.icon, icon)
        self.icon:SetSize(size, size)
        shift = size / 2 + 2
        Place()
    end
    function b:SetLabel(text)
        self.label:SetText(text)
        self:SetWidth(ceil(self.label:GetUnboundedStringWidth()) + 2 * self.pad + 2 * shift)
    end
    b:Paint("")
    K.Hook(b, "OnEnter", function(self) if self:IsEnabled() then K.Ink(self.label, "white") end end)
    K.Hook(b, "OnLeave", function(self) if self:IsEnabled() then K.Ink(self.label, "gold") end end)
    b:SetScript("OnMouseDown", function(self) if self:IsEnabled() then self:Paint("-Pressed"); Place(-1) end end)
    b:SetScript("OnMouseUp", function(self) if self:IsEnabled() then self:Paint(""); Place() end end)
    b:SetScript("OnEnable", function(self) self:Paint(""); K.Ink(self.label, "gold") end)
    b:SetScript("OnDisable", function(self) self:Paint("-Disabled"); self.label:SetTextColor(0.5, 0.5, 0.5); Place() end)
    b:SetScript("OnHide", function(self) if self:IsEnabled() then self:Paint(""); K.Ink(self.label, "gold") end Place() end)
    if onClick then b:SetScript("OnClick", function(self, button) K.Click(); onClick(self, button) end) end
    if label then b:SetLabel(label) end
    return b
end

-- Botón redondo o cuadrado de un solo dibujo (cerrar, girar, ajustes): el atlas y sus variantes
function K.IconButton(parent, atlas, w, h, tip, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h or w)
    b.icon = K.Icon(b, atlas, w, h or w)
    b.icon:SetPoint("CENTER")
    local over = K.Icon(b, atlas, w, h or w, "HIGHLIGHT")
    over:SetPoint("CENTER")
    over:SetBlendMode("ADD")
    over:SetAlpha(0.5)
    b.over = over
    b:SetScript("OnMouseDown", function(self) if self:IsEnabled() then self.icon:SetPoint("CENTER", 1, -1) end end)
    b:SetScript("OnMouseUp", function(self) self.icon:SetPoint("CENTER", 0, 0) end)
    b:SetScript("OnEnable", function(self) self.icon:SetDesaturated(false); self:SetAlpha(1) end)
    b:SetScript("OnDisable", function(self) self.icon:SetDesaturated(true); self:SetAlpha(0.5) end)
    if onClick then b:SetScript("OnClick", function(self, button) K.Click(); onClick(self, button) end) end
    if tip then K.Tip(b, tip) end
    return b
end

-- Casilla con su texto, que también se pulsa. color: la tinta del texto (papel si no se dice)
function K.Toggle(parent, label, get, set, color)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(24)
    b.box = K.Atlas(b, "checkbox-minimal", 24, 23)
    b.box:SetPoint("LEFT", -2, 0)
    b.tick = K.Atlas(b, "checkmark-minimal", 24, 23, "ARTWORK", 2)
    b.tick:SetPoint("CENTER", b.box)
    b.label = K.Line1(b, 12, color or "text")
    b.label:SetPoint("LEFT", 25, 0)
    function b:SetLabel(text) self.label:SetText(text); self:SetWidth(30 + ceil(self.label:GetUnboundedStringWidth())) end
    function b:Sync() self.on = get() and true or false; self.tick:SetShown(self.on) end
    b:SetScript("OnEnter", function(self) self.box:SetVertexColor(1.4, 1.3, 1) end)
    b:SetScript("OnLeave", function(self) self.box:SetVertexColor(1, 1, 1) end)
    b:SetScript("OnClick", function(self) K.Click(); set(not get()); self:Sync() end)
    b:SetLabel(label)
    b:Sync()
    return b
end

-- Uno de varios, todos a la vista: { { valor, texto, emblema o icono }, ... }. El elegido, con el borde encendido
function K.Segment(parent, options, get, set)
    local s = CreateFrame("Frame", nil, parent)
    s:SetHeight(26)
    s.buttons = {}
    local x = 0
    for i, o in ipairs(options) do
        local b = CreateFrame("Button", nil, s)
        b.back = b:CreateTexture(nil, "BACKGROUND")
        b.back:SetPoint("TOPLEFT", -4, 4)
        b.back:SetPoint("BOTTOMRIGHT", 4, -4)
        b.glow = b:CreateTexture(nil, "BORDER", nil, 1)
        b.glow:SetAtlas("common-button-tertiary-depressed-normal-glow")
        b.glow:SetPoint("TOPLEFT", -6, 6)
        b.glow:SetPoint("BOTTOMRIGHT", 6, -6)
        b.label = K.Line1(b, 12, "soft")
        local left = 10
        b.icons = {}
        for n, icon in ipairs(type(o[3]) == "table" and o[3] or { o[3] }) do
            b.icons[n] = K.Icon(b, icon, 17, 20)
            b.icons[n]:SetPoint("LEFT", left - 2, 0)
            left = left + 18
        end
        b.label:SetPoint("LEFT", left, 0.5)
        b.label:SetText(o[2])
        local w = left + ceil(b.label:GetUnboundedStringWidth()) + 11
        b:SetSize(w, 26)
        b:SetPoint("LEFT", x, 0)
        x = x + w + 3
        b:SetScript("OnEnter", function() b.back:SetAtlas("common-button-tertiary-hover"); K.Ink(b.label, "white") end)
        b:SetScript("OnLeave", function() s:Sync() end)
        b:SetScript("OnClick", function() K.Click(); set(o[1]); s:Sync() end)
        b.value = o[1]
        s.buttons[i] = b
    end
    s:SetWidth(x - 3)
    function s:Sync()
        local value = get()
        for _, b in ipairs(self.buttons) do
            local on = b.value == value
            b.back:SetAtlas("common-button-tertiary-normal")
            b.glow:SetShown(on)
            K.Ink(b.label, on and "gold" or "soft")
            for _, icon in ipairs(b.icons) do icon:SetDesaturated(not on); icon:SetAlpha(on and 1 or 0.65) end
        end
    end
    s:Sync()
    return s
end

-- Desplegable del juego. generator(dropdown, root), como en Blizzard_Menu
function K.Dropdown(parent, width, generator)
    local d = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    d:SetWidth(width)
    function d:SetLabel(text)
        if self.OverrideText then self:OverrideText(text) elseif self.Text then self.Text:SetText(text) end
    end
    d:SetupMenu(generator)
    return d
end

-- La placa oscura de filas y tarjetas: lo que separa una cosa de otra. x: dónde empieza, desde la izquierda
function K.Plate(f, x)
    K.Slice(f, "common-dropdown-textholder", 16, 16, 16, 19, "BACKGROUND", 0):SetOutset(8 - (x or 0), 7, 8, 10) -- fuera queda su sombra
end

-- ------------------------------------------
-- Placas de lista: lo que se pulsa
-- ------------------------------------------
-- Cada una con su marco de bronce y aire alrededor (gap, en su tipo). Al señalarla, con el ratón o con el mando, se
-- enciende el marco; la elegida, además, se dora entera y apunta a su hoja: row:SetOn(true)
-- x: donde empieza la placa, si a su izquierda va otra cosa
K.GAP = 6
function K.RowSkin(f, x)
    x = x or 0
    K.Plate(f, x)
    local over, on
    local function Glow(sub, alpha)
        local s = K.Slice(f, "common-button-tertiary-depressed-normal-glow", 14, 14, 14, 14, "BACKGROUND", sub)
        s:SetOutset(6 - x, 6, 6, 6)
        s:SetAlpha(alpha)
        return s
    end
    local function Over(show)
        if show and not over then over = Glow(2, 0.6) end
        if over then over:SetShown(show) end
    end
    K.Hook(f, "OnEnter", function() Over(true) end)
    K.Hook(f, "OnLeave", function() Over(false) end)
    f:HookScript("OnHide", function() Over(false) end)
    function f:SetOn(show)
        if show and not on then
            local h = self:GetHeight()
            local gold = self:CreateTexture(nil, "BACKGROUND", nil, 1)
            gold:SetAtlas("common-button-list-" .. (h < 34 and "small" or h < 42 and "mid" or h < 54 and "mid2" or "large") .. "-selected")
            gold:SetPoint("TOPLEFT", x - 1, 1)
            gold:SetPoint("BOTTOMRIGHT", 1, -1)
            local arrow = K.Icon(self, "right", 13, 15, "OVERLAY")
            arrow:SetPoint("LEFT", self, "RIGHT", 0, 0)
            on = { Glow(3, 1), gold, arrow }
        end
        for _, t in ipairs(on or {}) do t:SetShown(show and true or false) end
    end
end

-- ------------------------------------------
-- Lista de filas de alto variable
-- ------------------------------------------
-- kinds[tipo] = { h = alto o function(fila, ancho), gap = aire debajo, new = function(marco), set = function(marco, fila), button = true }
-- list:SetRows(filas, true) conserva la posición. fila.key: su marco se reutiliza aunque cambie de sitio.
-- Solo existen las filas que se ven; el resto son datos. La barra queda a la derecha, fuera de las filas.
K.BAR = 21 -- lo que ocupa la barra y, delante, la flecha de la elegida
local PAD = 3 -- aire por arriba y por la izquierda: ahí asoma el marco encendido
function K.List(parent, kinds)
    local list = CreateFrame("ScrollFrame", nil, parent)
    local view = CreateFrame("Frame", nil, list)
    view:SetSize(1, 1)
    list:SetScrollChild(view)
    list:SetClipsChildren(true) -- ya recorta; así el mando sabe qué filas se ven
    list:EnableMouseWheel(true)
    list.view = view
    local rows, pools, used, offset, total, width = {}, {}, {}, 0, 0, 0

    -- La barra fina del juego: carril y taco de madera
    local bar = CreateFrame("Frame", nil, list)
    bar:SetPoint("TOPRIGHT", -1, -2)
    bar:SetPoint("BOTTOMRIGHT", -1, 2)
    bar:SetWidth(8)
    bar:SetFrameLevel(list:GetFrameLevel() + 20)
    local function Bar(parentFrame, kit, middle)
        local a, b = K.Atlas(parentFrame, kit .. "-top"), K.Atlas(parentFrame, kit .. "-bottom")
        a:SetPoint("TOP")
        b:SetPoint("BOTTOM")
        local m = K.Atlas(parentFrame, middle)
        m:SetPoint("TOPLEFT", a, "BOTTOMLEFT")
        m:SetPoint("BOTTOMRIGHT", b, "TOPRIGHT")
        return { a, m, b }
    end
    Bar(bar, "minimal-scrollbar-track", "!minimal-scrollbar-track-middle")
    local thumb = CreateFrame("Button", nil, bar)
    thumb:SetWidth(8)
    thumb.padSkip = true
    thumb:SetHitRectInsets(-4, -4, 0, 0)
    local skin = Bar(thumb, "minimal-scrollbar-small-thumb", "minimal-scrollbar-small-thumb-middle")
    for _, t in ipairs(skin) do t:SetDrawLayer("OVERLAY") end
    local function Light(v) for _, t in ipairs(skin) do t:SetVertexColor(v, v, v) end end
    list.bar, list.thumb = bar, thumb

    local function Range() return max(0, total - list:GetHeight()) end

    local function Paint()
        local top, bottom = offset - 40, offset + list:GetHeight() + 40
        local seen = {}
        for i, row in ipairs(rows) do
            if row.y + row.height >= top and row.y <= bottom then
                local key = row.key or i
                local f = used[key]
                if f and f.kind ~= row.kind then
                    f:Hide()
                    table.insert(pools[f.kind], f)
                    f = nil
                end
                if not f then
                    pools[row.kind] = pools[row.kind] or {}
                    f = table.remove(pools[row.kind])
                    if not f then
                        local kind = kinds[row.kind]
                        f = CreateFrame(kind.button and "Button" or "Frame", nil, view)
                        f.kind, f.list = row.kind, list
                        f:SetSize(width, row.height)
                        kind.new(f)
                    end
                end
                used[key], seen[key] = f, true
                f:ClearAllPoints()
                f:SetPoint("TOPLEFT", PAD, -row.y)
                f:SetSize(width, row.height)
                f.row = row
                kinds[row.kind].set(f, row)
                f:Show()
            end
        end
        for key, f in pairs(used) do
            if not seen[key] then
                f:Hide()
                table.insert(pools[f.kind], f)
                used[key] = nil
            end
        end
    end

    local function PaintBar()
        local range, h = Range(), bar:GetHeight()
        bar:SetShown(range > 1)
        if range <= 1 then return end
        local size = max(30, h * list:GetHeight() / total)
        thumb:SetHeight(size)
        thumb:ClearAllPoints()
        thumb:SetPoint("TOP", 0, -(h - size) * offset / range)
        thumb.travel = h - size
    end

    function list:ScrollTo(y)
        offset = max(0, min(Range(), y))
        self:SetVerticalScroll(offset)
        Paint()
        PaintBar()
    end
    function list:Offset() return offset end

    local function Measure()
        width, total = floor(list:GetWidth() + 0.5) - K.BAR - PAD, PAD
        for _, row in ipairs(rows) do
            local kind = kinds[row.kind]
            row.height = type(kind.h) == "function" and floor(kind.h(row, width) + 0.5) or kind.h
            row.y = total
            total = total + row.height + (row.gap or kind.gap or 0)
        end
        view:SetSize(max(1, width + PAD), max(1, total))
    end

    function list:SetRows(new, keep)
        rows = new
        self.rows = new
        if self:GetWidth() < 2 then return end -- sin sitio aún: OnSizeChanged lo repite
        Measure()
        self:ScrollTo(keep and offset or 0)
    end
    function list:Refresh() Paint() end
    -- Que se vea la fila con esa clave, sin mover nada si ya se ve
    function list:Reveal(key)
        for _, row in ipairs(rows) do
            if row.key == key and row.y then -- sin medir aún (sin sitio): nada que hacer
                if row.y < offset then self:ScrollTo(row.y - 34)
                elseif row.y + row.height > offset + self:GetHeight() then self:ScrollTo(row.y + row.height - self:GetHeight() + 10) end
                return
            end
        end
    end
    function list:FrameOf(key) return used[key] end

    list:SetScript("OnMouseWheel", function(self, delta) self:ScrollTo(offset - delta * 64) end)
    list:SetScript("OnSizeChanged", function(self) if self:GetWidth() >= 2 then Measure(); self:ScrollTo(offset) end end)
    thumb:SetScript("OnEnter", function() Light(1.5) end)
    thumb:SetScript("OnLeave", function(self) if not self.y0 then Light(1) end end)
    thumb:SetScript("OnMouseDown", function(self)
        self.y0, self.o0 = select(2, GetCursorPosition()) / self:GetEffectiveScale(), offset
        self:SetScript("OnUpdate", function()
            if not IsMouseButtonDown("LeftButton") then
                self.y0 = nil
                self:SetScript("OnUpdate", nil)
                Light(1)
                return
            end
            local y = select(2, GetCursorPosition()) / self:GetEffectiveScale()
            if self.travel and self.travel > 0 then list:ScrollTo(self.o0 + (self.y0 - y) * Range() / self.travel) end
        end)
    end)
    return list
end

-- ------------------------------------------
-- Barras e iconos de objeto
-- ------------------------------------------
local BAR_COLOR = { good = { 0.16, 0.62, 0.1 }, gold = { 0.86, 0.6, 0.08 }, blue = { 0.16, 0.42, 0.85 }, purple = { 0.55, 0.25, 0.8 } }

-- Barra con su marco de bronce y el texto encima: bar:Set(0..1, color, texto)
function K.Progress(parent, height)
    local b = CreateFrame("Frame", nil, parent)
    b:SetHeight(height or 14)
    local back = K.Fill(b, 0, 0, 0, 0.75)
    back:SetPoint("TOPLEFT", 1, -1)
    back:SetPoint("BOTTOMRIGHT", -1, 1)
    b.fill = b:CreateTexture(nil, "BORDER")
    b.fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
    b.fill:SetPoint("TOPLEFT", 2, -2)
    b.fill:SetPoint("BOTTOMLEFT", 2, 2)
    local edge = K.Atlas(b, "legacy-progressbar-frame", nil, nil, "ARTWORK")
    edge:SetPoint("TOPLEFT", -6, 6)
    edge:SetPoint("BOTTOMRIGHT", 6, -7)
    b.text = K.Line1(b, 11, "white")
    b.text:SetPoint("CENTER", 0, 0.5)
    -- Al recolocarse el texto de al lado cambia su ancho, a veces un cuadro después
    local function Fit(self)
        local w = (self:GetWidth() - 4) * (self.value or 0)
        self.fill:SetShown(w >= 1)
        self.fill:SetWidth(max(1, w))
    end
    b:SetScript("OnSizeChanged", Fit)
    function b:Set(v, color, text)
        self.value = max(0, min(1, v))
        local c = BAR_COLOR[color or "gold"]
        self.fill:SetVertexColor(c[1], c[2], c[3])
        self.text:SetText(text or "")
        Fit(self)
    end
    return b
end

-- Por qué paso va una cadena: un tramo por paso, dorado el hecho y encendido el que toca; toda verde si ya está.
-- bar:Set(el que toca, cuántos)
function K.Steps(parent, w, h)
    local b = CreateFrame("Frame", nil, parent)
    b:SetSize(w, h)
    local edge, back = K.Fill(b, 0.38, 0.3, 0.2, 1, "ARTWORK", 0), K.Fill(b, 0.05, 0.03, 0.02, 1, "ARTWORK", 1)
    edge:SetAllPoints()
    back:SetPoint("TOPLEFT", 1, -1)
    back:SetPoint("BOTTOMRIGHT", -1, 1)
    b.parts = {}
    function b:Set(step, total)
        local room, done = self:GetWidth() - 2, step > total
        local n = min(total, floor(room / 4)) -- con más pasos de los que caben, cada tramo son varios
        local at = n == total and step or ceil(step * n / total)
        for i = 1, max(n, #self.parts) do
            local t = self.parts[i] or self:CreateTexture(nil, "ARTWORK", nil, 2)
            self.parts[i] = t
            t:SetShown(i <= n)
            if i <= n then
                t:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
                if done then t:SetVertexColor(0.3, 0.75, 0.2) elseif i < at then t:SetVertexColor(0.86, 0.6, 0.08) elseif i == at then t:SetVertexColor(1, 0.95, 0.6) else t:SetVertexColor(0.27, 0.21, 0.14) end
                t:SetPoint("TOPLEFT", 1 + (i - 1) * room / n + (i > 1 and 1 or 0), -1)
                t:SetPoint("BOTTOMRIGHT", self, "BOTTOMLEFT", 1 + i * room / n, 1)
            end
        end
    end
    return b
end

-- Icono cuadrado de objeto con el borde de su calidad
function K.ItemIcon(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetAllPoints()
    f.edge = f:CreateTexture(nil, "OVERLAY")
    f.edge:SetTexture("Interface\\Common\\WhiteIconFrame")
    f.edge:SetAllPoints()
    function f:Set(icon, quality)
        self.tex:SetTexture(icon)
        self.tex:SetTexCoord(0.05, 0.95, 0.05, 0.95)
        if quality and quality > 1 then self.edge:SetVertexColor(K.C(K.Quality(quality, true)))
        else self.edge:SetVertexColor(0.45, 0.38, 0.28) end
    end
    return f
end

-- ------------------------------------------
-- Ventanas: el marco de metal del juego con el logo de retrato
-- ------------------------------------------
local LOGO = "Interface\\AddOns\\DungeonQuestAtlas\\img\\logo_dqa"
function K.Panel(name, w, h, title, strata)
    local win = CreateFrame("Frame", name, UIParent, "PortraitFrameTemplate")
    win:Hide()
    win:SetSize(w, h)
    win:SetFrameStrata(strata or "DIALOG") -- con HIGH, una ventana DIALOG de otro addon la tapaba
    win:SetToplevel(true) -- la última pulsada queda encima
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    local portrait = win.GetPortrait and win:GetPortrait() or win.PortraitContainer and win.PortraitContainer.portrait
    if portrait then portrait:SetTexture(LOGO) end
    function win:SetTitleText(text)
        if self.SetTitle then self:SetTitle(text) elseif self.TitleText then self.TitleText:SetText(text) end
    end
    win:SetTitleText(K.X("brand", title or "Dungeon Quest Atlas"))
    if win.CloseButton then win.CloseButton:SetScript("OnClick", function() win:Hide() end) end
    tinsert(UISpecialFrames, name) -- respaldo en combate (ns.HookEscape)
    ns.HookEscape(win)
    ns.GamepadNavFor(win)
    return win
end

-- Suelta: probador, tiradas, elegir modo y copiar. Se mueve arrastrándola y se cierra con la X o con Esc.
-- win.body: lo de dentro del marco. stale: hecha con otro idioma o tema (ns.RebuildMainFrame); quien la usa crea otra
K.windows = {}
function K.Window(name, w, h, title, strata)
    local win = K.Panel(name, w, h, title, strata)
    win:SetPoint("CENTER")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:HookScript("OnShow", win.Raise) -- encima de la principal, que está en la misma capa
    K.windows[#K.windows + 1] = win
    local body = CreateFrame("Frame", nil, win)
    body:SetPoint("TOPLEFT", 8, -28)
    body:SetPoint("BOTTOMRIGHT", -8, 8)
    win.body = body
    return win, body
end

-- Una sola hoja grande de pergamino (páginas que no son un libro): el pergamino ancho de los tablones sobre la roca
function K.Scroll(parent)
    K.Gallery(parent)
    local p = K.Slice(parent, "UI-Frame-Neutral-CardParchmentWider", 60, 88, 60, 88, "BACKGROUND", -4, 0.8, DARK_TOP)
    p:SetOutset(-6, -4, -6, -2)
    if ns.IsDarkTheme() then p:SetVertexColor(0.3, 0.26, 0.24) end
    return p
end

-- Hoja de pergamino que rellena un marco (ventanas sueltas)
function K.Sheet(parent, inset)
    local t = K.Atlas(parent, "QuestBG-Parchment", nil, nil, "BACKGROUND", -5)
    t:SetPoint("TOPLEFT", inset or 0, -(inset or 0))
    t:SetPoint("BOTTOMRIGHT", -(inset or 0), inset or 0)
    K.TintPaper(t)
    return t
end
