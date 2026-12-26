local _, ns = ...
local L, K = ns.L, ns.Kit

-- ==========================================
-- EL RECORRIDO
-- ==========================================
-- La primera vez que se abre la ventana, y desde Ayuda: la bienvenida y, después, el líder de tu facción en persona.
-- Entra andando, va hasta cada sitio de la propia ventana, lo señala y lo cuenta. Se pasa con sus botones, con las
-- flechas, Intro o el espacio y con el mando; Esc lo cierra.

-- Los gestos del juego (AnimationData)
local STAND, WALK, RUN, TALK, SHOUT, ASK, WAVE, CHEER, POINT, SALUTE, YES = 0, 4, 5, 60, 64, 65, 67, 68, 84, 113, 185
local PACE = { [WALK] = 2.5, [RUN] = 6.94 } -- metros por segundo: lo que avanzan sus pies
-- time: segundos que dura cada gesto en su modelo. hello: su saludo
local LEADERS = {
    Horde = { npcID = 4949, name = "Thrall", hello = 7214,
        time = { [TALK] = 2, [SHOUT] = 2, [ASK] = 1.8, [WAVE] = 1.67, [CHEER] = 2.77, [POINT] = 2, [SALUTE] = 1.83, [YES] = 2 } },
    Alliance = { npcID = 1748, name = "Highlord Bolvar Fordragon", hello = 5971,
        time = { [TALK] = 2, [SHOUT] = 2, [ASK] = 1.8, [WAVE] = 2.67, [CHEER] = 2.5, [POINT] = 3, [SALUTE] = 1.53, [YES] = 2.67 } },
}

local W, H = 920, 575 -- la ventana
local FLOOR = 556     -- dónde pisa, desde arriba
local SCENE, FEET = 460, 46 -- lado de su marco y a cuánto del borde de abajo tiene los pies
local METER = 125     -- píxeles que ocupa un metro: Thrall mide unos 280 en pie

local tour

-- ------------------------------------------
-- El líder
-- ------------------------------------------
local function CreateLeader(parent)
    local who = LEADERS[K.Side()]
    local s = CreateFrame("ModelScene", nil, parent)
    s:SetSize(SCENE, SCENE)
    local actor = s:CreateActor()
    s:SetLightVisible(true) -- una escena nueva no trae luz
    s:SetLightDirection(1, 0, -0.6)
    s:SetLightAmbientColor(0.75, 0.75, 0.75)
    s:SetLightDiffuseColor(0.85, 0.85, 0.85)
    -- La cámara, de frente y un poco desde arriba. El juego mide su ángulo de esquina a esquina: de ahí la raíz de 2
    local pitch = 0.1
    local far = SCENE / math.sqrt(2) / math.tan(s:GetCameraFieldOfView() / 2) / METER
    s:SetCameraOrientationByYawPitchRoll(0, pitch, 0)
    s:SetCameraPosition(-math.cos(pitch) * far, 0, (SCENE / 2 - FEET) / METER + math.sin(pitch) * far)
    actor:SetModelByCreatureDisplayID(ns.NpcDisplays[who.npcID])
    -- La sombra de los personajes de la tienda del juego
    local ground = CreateFrame("Frame", nil, parent)
    ground:SetSize(270, 58)
    ground:SetPoint("CENTER", s, "BOTTOM", 0, FEET + 2)
    K.Atlas(ground, "perks-char-shadow", nil, nil, "BACKGROUND"):SetAllPoints()
    s.ground = ground
    s.x, s.turn, s.look, s.gestures, s.at, s.left, s.waited = 0, 0, 0, {}, 0, 0, 0

    local function Play(gesture)
        s.gesture = gesture
        actor:SetAnimation(gesture)
    end
    function s:Place(x)
        self.x = x
        self:SetPoint("BOTTOM", K.root, "TOPLEFT", x, -FLOOR - FEET)
    end
    -- Ir hasta x y, allí, mirar a un lado (-1 izquierda, 1 derecha, 0 de frente) y hacer unos gestos
    function s:Act(x, look, gestures)
        self.to, self.look, self.gestures, self.at, self.left = x, look, gestures, 0, 0
        self.pace = math.abs(x - self.x) > 400 and RUN or WALK
    end
    -- talking: aún se está escribiendo lo que dice
    function s:Tick(elapsed, talking)
        self.waited = self.waited + elapsed -- el modelo tarda en cargar: entra cuando está, o a los 4 segundos
        if not self.to or not actor:IsLoaded() and self.waited < 4 then return end
        local gap, face = self.to - self.x, nil
        if gap ~= 0 then
            local step = PACE[self.pace] * METER * elapsed
            if self.gesture ~= self.pace then Play(self.pace) end
            self:Place(math.abs(gap) <= step and self.to or self.x + (gap > 0 and step or -step))
            face = gap > 0 and 1.45 or -1.45
        else
            self.left = self.left - elapsed
            if self.left <= 0 then
                self.at = self.at + 1
                local gesture = self.gestures[self.at] or (talking and TALK) or STAND
                if gesture ~= STAND or self.gesture ~= STAND then Play(gesture) end
                self.left = who.time[gesture] or 0.2
                if gesture == WAVE and PlaySound then PlaySound(who.hello, "Dialog") end
            end
            face = self.look * (self.gesture == POINT and 1.2 or 0.35)
        end
        self.turn = self.turn + (face - self.turn) * math.min(1, elapsed * 9)
        actor:SetYaw(math.pi + self.turn) -- 0 mira hacia el fondo
    end
    return s
end

-- ------------------------------------------
-- Las paradas
-- ------------------------------------------
-- El recuadro que abarca unos marcos: x, y (desde la esquina de arriba a la izquierda de la ventana), ancho y alto
local function Box(pad, ...)
    local l, t, r, b
    for i = 1, select("#", ...) do
        local f = select(i, ...)
        if f and f:IsVisible() and f:GetLeft() then
            l, r = math.min(l or f:GetLeft(), f:GetLeft()), math.max(r or f:GetRight(), f:GetRight())
            t, b = math.max(t or f:GetTop(), f:GetTop()), math.min(b or f:GetBottom(), f:GetBottom())
        end
    end
    if l then return l - K.root:GetLeft() - pad, K.root:GetTop() - t - pad, r - l + 2 * pad, t - b + 2 * pad end
end
local function Marks(ui) return Box(5, unpack(ui.marks, 1, ui.markCount)) end
-- En modo aventura puede estar bloqueada: vale cualquiera abierta y, si no hay, se cuenta sin señalar nada
local function Open(tab)
    return function(ui)
        local d = ui.pages.home.d
        if ns.IsPageClosed(d) then
            for _, other in ipairs(ns.Dungeons) do if not ns.IsPageClosed(other) then d = other break end end
        end
        if not ns.IsPageClosed(d) then ns.OpenDungeon(d, tab) end
    end
end
local function Pane(tab)
    return function(ui)
        local pane = ui.pages.dungeon and ui.pages.dungeon.panes[tab]
        return Box(4, pane and pane.list)
    end
end
local function Go(p) return function() ns.Go(p) end end

-- Dónde se pone él y dónde lo que dice: { x de sus pies, hacia dónde mira, esquina del pergamino, su x, su y }
local SPOTS = {
    middle = { 215, 0, "LEFT", 345, -340 }, top = { 215, 1, "LEFT", 345, -340 }, marks = { 770, 1, "RIGHT", 655, -340 },
    right = { 770, -1, "BOTTOM", 676, -252 }, left = { 300, 1, "BOTTOM", 262, -252 },
}
-- { clave, sitio, qué ilumina, a dónde va antes, sus gestos: si no dice nada, señala; luego habla hasta que acaba el texto }
local STOPS = {
    { "HELLO", "middle", nil, Go("home"), { WAVE } },
    { "SECTIONS", "middle", function(ui) return Box(4, ui.nav.home, ui.nav.character) end },
    { "HOME", "right", function(ui) return Box(6, ui.pages.home.route, ui.pages.home.main) end, nil, { ASK, POINT } },
    { "NEXT", "left", function(ui) return Box(-6, ui.pages.home.right) end },
    { "GROUPS", "marks", Marks, Go("dungeons") },
    { "CARD", "right", function(ui)
        local list = ui.pages.dungeons.list
        for _, row in ipairs(list.rows) do
            local f = row.kind ~= "group" and list:FrameOf(row.key)
            if f then return Box(6, f.cards and f.cards[1] or f) end
        end
    end },
    { "BOOK", "marks", Marks, Open("overview") },
    { "BOSSES", "right", Pane("bosses"), Open("bosses"), { POINT, SHOUT } },
    { "MAP", "left", Pane("map"), Open("map") },
    { "RAIDS", "marks", Marks, Go("raids") },
    { "QUESTS", "right", function(ui) return Box(4, ui.pages.quests.view.list) end, Go("quests") },
    { "LOOT", "right", function(ui) return Box(6, unpack(ui.pages.loot.parts.search.slots)) end, Go("loot"), { ASK, POINT } },
    { "FITTING", "marks", Marks, nil, { POINT, YES } },
    { "COLLECTION", "marks", Marks, Go("collection") },
    { "CHARACTER", "marks", Marks, Go("character") },
    { "SEARCH", "top", function(ui) return Box(7, ui.searchBox) end, Go("home"), { ASK, POINT } },
    { "FACTION", "top", function(ui) return Box(6, ui.faction) end, nil, { POINT, SALUTE } },
    { "BAR", "top", function(ui) return Box(5, ui.theme, ui.options) end },
    { "BYE", "middle", nil, nil, { CHEER, SALUTE } },
}

-- ------------------------------------------
-- La bienvenida: el cuadro de WoW Forever de tu facción, con el texto y el botón donde él los lleva
-- ------------------------------------------
local function CreateWelcome(parent)
    local side = K.Side()
    local w = CreateFrame("Frame", nil, parent)
    w:SetSize(800, 480)
    w:SetPoint("CENTER", K.root, "CENTER", 0, -6)
    w.art = K.Atlas(w, "interstitial-newplayerexperience-subscribe-" .. side:lower(), nil, nil, "BACKGROUND")
    w.art:SetAllPoints()
    local edge = K.Atlas(w, "heavybronze-frame-basic", nil, nil, "OVERLAY")
    edge:SetPoint("TOPLEFT", -9, 9)
    edge:SetPoint("BOTTOMRIGHT", 9, -9)
    local x = side == "Horde" and 183 or -167 -- el centro del recuadro oscuro del cuadro
    w.title = K.Text(w, 24, "gold", "title")
    w.title:SetWidth(330)
    w.title:SetJustifyH("CENTER")
    w.title:SetPoint("TOP", x, -84)
    w.title:SetText(L.WELCOME_TITLE)
    w.text = K.Text(w, 15, "white")
    w.text:SetWidth(320)
    w.text:SetJustifyH("CENTER")
    w.text:SetPoint("TOP", w.title, "BOTTOM", 0, -14)
    w.text:SetText(L.WELCOME_TEXT)
    w.start = K.Button(w, "main", L.WELCOME_START, function() tour:Step(1) end)
    w.start:SetHeight(62) -- tapa el botón dibujado en el cuadro
    w.start:SetWidth(math.max(250, w.start:GetWidth()))
    w.start:SetPoint("CENTER", w, "TOP", x, -372)
    w.later = K.Button(w, nil, L.TOUR_SKIP, function() tour:Hide() end)
    w.later:SetPoint("TOP", w.start, "BOTTOM", 0, -8)
    return w
end

-- ------------------------------------------
-- El pergamino de tu facción, con lo que dice
-- ------------------------------------------
local CARD_W, TEXT_W = 476, 346
local function CreateCard(t)
    local card = CreateFrame("Button", nil, t)
    card.padSkip = true
    card:SetSize(CARD_W, 172)
    K.Slice(card, "talkingheads-" .. K.Side():lower() .. "-textbackground", 60, 45, 130, 45, "BACKGROUND", 0)
    card.who = K.Line1(card, 12, "dim")
    card.who:SetPoint("TOPLEFT", 34, -28)
    card.title = K.Text(card, 22, "head", "title")
    card.title:SetPoint("TOPLEFT", 34, -43)
    card.title:SetWidth(TEXT_W)
    card.title:SetMaxLines(2)
    card.text = K.Text(card, 13)
    card.text:SetPoint("TOPLEFT", card.title, "BOTTOMLEFT", 0, -7)
    card.text:SetWidth(TEXT_W)
    card.next = K.Button(card, "red", nil, function() t:Step(t.at + 1) end)
    card.next:SetPoint("BOTTOMLEFT", 30, 22)
    card.back = K.Button(card, nil, L.PAD_BACK, function() t:Step(t.at - 1) end)
    card.back:SetPoint("LEFT", card.next, "RIGHT", 8, 0)
    card.skip = K.Button(card, nil, L.TOUR_SKIP, function() t:Hide() end)
    card.skip:SetPoint("BOTTOMRIGHT", -30, 22)
    -- Una bola de bronce por parada: las hechas, doradas; un clic lleva a ella
    card.beads = {}
    for i in ipairs(STOPS) do
        local b = CreateFrame("Button", nil, card)
        b.padSkip = true
        b:SetSize(16, 18)
        b:SetPoint("BOTTOMLEFT", 32 + (i - 1) * 16, 56)
        b.ball = K.Atlas(b, "ui-questtracker-objective-nub", 12, 12, "ARTWORK")
        b.ball:SetPoint("CENTER")
        b:SetScript("OnClick", function() t:Step(i) end)
        card.beads[i] = b
    end
    card.count = K.Line1(card, 12, "dim")
    card.count:SetPoint("LEFT", card.beads[#STOPS], "RIGHT", 6, 0)
    -- El papel de tu facción es claro también con el tema oscuro
    for _, fs in ipairs({ card.who, card.title, card.text, card.count }) do fs:SetTextColor(0.14, 0.07, 0.01); fs:SetShadowOffset(0, 0) end
    card:SetScript("OnClick", function() t:EndText() end) -- un clic en el pergamino: el texto, entero
    return card
end

-- ------------------------------------------
-- La escena
-- ------------------------------------------
local function CreateTour(root)
    local t = CreateFrame("Frame", nil, root)
    t:SetPoint("TOPLEFT")
    t:SetPoint("BOTTOMRIGHT", 160, -40) -- también las pestañas y los marcapáginas: aquí no se pulsa nada de debajo
    t:SetFrameLevel(root:GetFrameLevel() + 600)
    t:EnableMouse(true)
    t.veil = {}
    for i = 1, 4 do t.veil[i] = K.Fill(t, 0, 0, 0, 0.72) end
    t.hole = CreateFrame("Frame", nil, t)
    t.hole:Hide()
    local glow = K.Atlas(t.hole, "common-button-tertiary-depressed-normal-glow", nil, nil, "OVERLAY")
    glow:SetPoint("TOPLEFT", -3, 3)
    glow:SetPoint("BOTTOMRIGHT", 3, -3)
    local beat = glow:CreateAnimationGroup()
    beat:SetLooping("BOUNCE")
    local fade = beat:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.35)
    fade:SetDuration(0.8)
    fade:SetSmoothing("IN_OUT")
    t.hole:SetScript("OnShow", function() beat:Play() end)
    local ok, leader = pcall(CreateLeader, t)
    if not ok then leader = nil end -- sin escenas 3D, lo cuenta solo el pergamino
    if leader then
        leader.ground:SetFrameLevel(t:GetFrameLevel() + 10)
        leader:SetFrameLevel(t:GetFrameLevel() + 12)
    end
    t.leader = leader
    t.card, t.welcome = CreateCard(t), CreateWelcome(t)
    t.card:SetFrameLevel(t:GetFrameLevel() + 30)
    t.welcome:SetFrameLevel(t:GetFrameLevel() + 40)
    ns.GamepadNavFor(t)
    t.padStart = t.card
    function t.padTabs(delta) if t.at > 0 then t:Step(math.max(1, t.at + delta)) end return true end
    function t.padCanGoBack() return t.at > 1 end
    function t.padGoBack() if t.at > 1 then t:Step(t.at - 1) return true end end

    -- El velo rodea el hueco: arriba, abajo, izquierda y derecha. Las pestañas y los marcapáginas, que cuelgan por
    -- fuera de la ventana, se apagan ellos
    local function Cut(x, y, w, h)
        t.hole:SetPoint("TOPLEFT", root, "TOPLEFT", x, -y)
        t.hole:SetSize(w, h)
        local x1, y1 = math.max(0, math.min(W, x)), math.max(0, math.min(H, y))
        local x2, y2 = math.max(x1, math.min(W, x + w)), math.max(y1, math.min(H, y + h))
        for i, v in ipairs({ { 0, 0, W, y1 }, { 0, y2, W, H }, { 0, y1, x1, y2 }, { x2, y1, W, y2 } }) do
            local tex = t.veil[i]
            tex:SetShown(v[3] - v[1] > 0.5 and v[4] - v[2] > 0.5)
            tex:SetPoint("TOPLEFT", root, "TOPLEFT", v[1], -v[2])
            tex:SetPoint("BOTTOMRIGHT", root, "TOPLEFT", v[3], -v[4])
        end
    end
    local from, to, slide
    function t:Light(x, y, w, h)
        local ui = ns.WindowParts()
        for _, b in pairs(ui.nav) do b:SetAlpha(y and y > H - 10 and 1 or 0.35) end
        for _, b in ipairs(ui.marks) do b:SetAlpha(x and x > W - 10 and 1 or 0.35) end
        self.hole:SetShown(x ~= nil)
        if not x then
            to, slide = nil, nil
            return Cut(0, 0, 0, 0)
        end
        -- Desde el de antes o, si no había, cerrándose desde fuera
        from, to, slide = to or { x - 70, y - 70, w + 140, h + 140 }, { x, y, w, h }, 0
        Cut(unpack(from))
    end
    function t:EndText()
        if self.typed then self.card.text:SetAlphaGradient(10000, 30) end
        self.typed = nil
    end

    -- 0: la bienvenida
    function t:Step(i)
        local s = STOPS[i]
        if i > #STOPS then return self:Hide() end
        self.at = i
        self.welcome:SetShown(i == 0)
        self.card:SetShown(i > 0)
        if leader then
            leader:SetShown(i > 0) -- en la bienvenida, solo el cuadro
            leader.ground:SetShown(i > 0)
        end
        if i == 0 then
            if leader then leader.to = nil end
            return self:Light()
        end
        K.Page()
        -- La pantalla de esta parada es la última que se abrió: volviendo atrás hay que buscarla
        for n = i, 1, -1 do
            if STOPS[n][4] then
                if self.screen ~= n then self.screen = n; STOPS[n][4](ns.WindowParts()) end
                break
            end
        end
        self:Light((s[3] or ns.Nothing)(ns.WindowParts()))
        local spot, c, side = SPOTS[s[2]], self.card, (s[1] == "HELLO" or s[1] == "BYE") and "_" .. K.Side():upper() or ""
        c.who:SetText(ns.PlaceName(LEADERS[K.Side()])) -- el juego puede tardar en dar su nombre
        c.title:SetText(L["TOUR_" .. s[1] .. side]:format(UnitName("player") or ""))
        c.text:SetText(L["TOUR_" .. s[1] .. "_TEXT"]:format(c.who:GetText()))
        c.count:SetText(L.N_OF_M:format(i, #STOPS))
        c.next:SetLabel(i == #STOPS and L.TOUR_START or L.TOUR_NEXT_STOP)
        c.back:SetShown(i > 1)
        c.skip:SetShown(i < #STOPS)
        for n, b in ipairs(c.beads) do
            b.ball:SetDesaturated(n > i)
            b.ball:SetSize(n == i and 17 or 12, n == i and 17 or 12)
            b.ball:SetVertexColor(n > i and 0.6 or 1, n > i and 0.55 or 1, n > i and 0.5 or 1)
        end
        c:SetHeight(43 + c.title:GetStringHeight() + 7 + c.text:GetStringHeight() + 12 + 78)
        self.spot, self.fade = spot, 0
        self.typed = c.text.SetAlphaGradient and 0 or nil
        if self.typed then c.text:SetAlphaGradient(0, 30) end
        if leader then
            if not leader.to then leader:Place(-70); leader.waited = 0 end -- entra por la izquierda
            leader:Act(spot[1], spot[2], s[5] or (s[3] and spot[2] ~= 0 and { POINT }) or {})
        end
        self:Tick(0)
    end

    function t:Tick(elapsed)
        if slide then
            slide = math.min(1, slide + elapsed / 0.4)
            local k, r = 1 - (1 - slide) ^ 3, {}
            for n = 1, 4 do r[n] = from[n] + (to[n] - from[n]) * k end
            Cut(unpack(r))
            if slide == 1 then slide = nil end
        end
        if self.fade then -- el pergamino llega un poco desde abajo
            self.fade = math.min(1, self.fade + elapsed / 0.3)
            local spot = self.spot
            self.card:ClearAllPoints()
            self.card:SetPoint(spot[3], root, "TOPLEFT", spot[4], spot[5] - 12 * (1 - self.fade))
            self.card:SetAlpha(self.fade)
            if self.fade == 1 then self.fade = nil end
        end
        if self.typed then -- se escribe como los textos de misión
            self.typed = self.typed + elapsed * 50
            if not self.card.text:SetAlphaGradient(self.typed, 30) then self.typed = nil end
        end
        if leader then leader:Tick(elapsed, self.typed ~= nil) end
    end
    t:SetScript("OnUpdate", t.Tick)
    t:SetScript("OnHide", function(self)
        self:Hide() -- también si se cierra la ventana: al volver a abrirla, sin recorrido
        local ui = ns.WindowParts()
        for _, b in pairs(ui.nav) do b:SetAlpha(1) end
        for _, b in ipairs(ui.marks) do b:SetAlpha(1) end
        self.screen = nil
        if root:IsShown() and ns.State().p ~= "home" then ns.Go("home") end
        ns.touring = nil
        root.padActive(ui.padOn)
    end)
    return t
end

function ns.StartTour()
    ns.Go("home")
    local root = ns.WindowParts().root
    if not tour or tour:GetParent() ~= root then tour = CreateTour(root) end
    ns.touring = true -- sus pantallas no quedan en "Atrás" (UI/Shell.lua)
    root.padActive(ns.WindowParts().padOn)
    tour:Show()
    tour:Step(0)
end

-- Esc y el teclado, desde la ventana (ns.HookEscape). true: era para el recorrido
function ns.TourKey(key)
    if not (tour and tour:IsVisible()) then return false end
    if key == "ESCAPE" then tour:Hide()
    elseif key == "RIGHT" or key == "ENTER" or key == "SPACE" then tour:Step(tour.at + 1)
    elseif key == "LEFT" or key == "BACKSPACE" then if tour.at > 1 then tour:Step(tour.at - 1) end
    else return false end
    return true
end
