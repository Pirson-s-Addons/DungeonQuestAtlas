local ADDON_NAME, ns = ...

-- ==========================================
-- NAVEGACION CON MANDO
-- ==========================================
-- Fichero comun a los addons de Pirson con ventanas: el mismo en todos (se copia tal cual).
-- Cada ventana se apunta con ns.GamepadNavFor(frame).
-- Necesita en ns.L las claves PAD_MOVE, PAD_SELECT, PAD_TOGGLE, PAD_CLOSE, PAD_BACK,
-- PAD_CLOSE_MENU y PAD_SCROLL (y PAD_TABS y PAD_PAGES si alguna ventana tiene pestañas o páginas).
-- En clientes sin mando, ns.GamepadNavFor no hace nada.
-- Mientras haya una ventana del addon abierta, los botones del mando son de la ventana y no del
-- juego: atajos prioritarios propios (SetOverrideBindingClick, como hace el modo mando del
-- juego sobre UIParent, pero con nuestro marco de dueno). La navegacion del juego
-- (SmartNavigation) no vale: solo recorre ventanas que registra su codigo seguro, y
-- registrarlas desde un addon acaba en SetPreferredGamepadInteractTarget bloqueado.
--   Cruceta / stick izquierdo: al boton mas cercano en esa direccion
--   A / X de PlayStation: clic   X / cuadrado: clic derecho
--   Deslizador elegido: izquierda / derecha cambian su valor
--   Boton seguro elegido (lanzar un hechizo...): A va directo a el, como un atajo
--   B / circulo: atras (padGoBack de la ventana: sus migas) y, en su primera pagina, cerrar
--   Stick derecho: desplazar la lista que hay bajo la selección; a los lados, girar el modelo 3D
--   LB/RB: la pestaña anterior o la siguiente, como en las ventanas del juego (sin pestañas, también desplazan)
--   LT/RT: la página anterior o la siguiente de esa pestaña
-- Lo que una ventana puede traer, todo opcional: padStart (marco por el que se empieza), padTabs(delta),
-- padPages(delta), padCanGoBack() y padGoBack(), padScope() (el marco al que limitarse mientras está abierto: la
-- lista de un buscador) y padActive(si se está usando el mando). Y un marco suelto, padTurn(marco, cuánto).
-- Debajo de la ventana (y de sus pestanas), una barra dice que hay elegido y que hace cada
-- boton ahi: solo los que sirven. Los elementos con clic derecho lo dicen con
-- `padAlt` (clave de L); `padMain` cambia el texto del clic.
-- En combate el juego no deja cambiar atajos: se sueltan al entrar y vuelven al salir.

if not ns then return end -- clientes < 3.0: no pasan la tabla del addon (ni tienen mando)
ns.GamepadNavFor = function() end -- (devuelve nil: sin mando no vigila nada)
if not (C_GamePad and C_Timer and C_Timer.After and SetOverrideBindingClick) then return end

local L = ns.L

-- Nombres genericos del juego, iguales en Xbox, PlayStation y los demas: PAD1 es A o la X de
-- PlayStation, PAD2 es B o el circulo, PAD3 es X o el cuadrado (GamepadConstants.lua).
local CONFIRM = GAMEPAD_FACE_BOTTOM or "PAD1"
local CANCEL = GAMEPAD_FACE_RIGHT or "PAD2"
local ALT = GAMEPAD_FACE_LEFT or "PAD3"
local KEYS = {
    PADDUP = "UP", PADDDOWN = "DOWN", PADDLEFT = "LEFT", PADDRIGHT = "RIGHT",
    [CONFIRM] = "CLICK", [ALT] = "RCLICK", [CANCEL] = "BACK",
    PADLSHOULDER = "TABPREV", PADRSHOULDER = "TABNEXT",
    PADLTRIGGER = "PAGEPREV", PADRTRIGGER = "PAGENEXT",
}
-- Los sticks no van como botones (PADRSTICKUP solo salta una vez al pasar el umbral): se leen
-- enteros con OnGamePadStick, como el cursor del juego (SoftCursor.lua). "Movement" es el
-- izquierdo y "Camera" el derecho.
local STICK_DEAD = 0.35
local DIRS = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }

local windows = {}   -- ventanas de DQA abiertas, la ultima arriba
local current        -- elemento elegido
local bound = false
-- Mando en uso (el jugador lo ultimo que pulso): solo entonces hay atajos y barra. Lo avisa
-- GAME_PAD_ACTIVE_CHANGED; sin mando, la ventana se usa como cualquier otra.
local active = false
-- Con ConsolePort el mando ya lleva su propio cursor por todas las ventanas: no se le quita
local function OtherPadAddon()
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("ConsolePort") and true or false
end

local owner = CreateFrame("Frame")
local nav = CreateFrame("Button", (ADDON_NAME:gsub("%W", "")) .. "PadNav", UIParent)
nav:Hide()

-- Sobre lo elegido, lo que pone el juego con mando: el borde de luz y la punta de flecha dorada que se mece a su
-- izquierda. En los clientes sin ese arte, cuatro líneas de 2 px por fuera
local mark = CreateFrame("Frame", nil, UIParent)
mark:SetFrameStrata("TOOLTIP")
mark:Hide()
local function HasAtlas(name) return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil end
if HasAtlas("gamepad-largecursor") and HasAtlas("common-button-tertiary-depressed-normal-glow") then
    local glow = mark:CreateTexture(nil, "OVERLAY")
    glow:SetAtlas("common-button-tertiary-depressed-normal-glow")
    glow:SetPoint("TOPLEFT", -7, 7)
    glow:SetPoint("BOTTOMRIGHT", 7, -7)
    local tip = mark:CreateTexture(nil, "OVERLAY", nil, 1)
    tip:SetAtlas("gamepad-largecursor")
    tip:SetSize(21, 35)
    tip:SetPoint("RIGHT", mark, "LEFT", 3, 0)
    local sway = tip:CreateAnimationGroup()
    sway:SetLooping("REPEAT")
    for i, x in ipairs({ -5, 5 }) do
        local a = sway:CreateAnimation("Translation")
        a:SetOffset(x, 0)
        a:SetDuration(0.6)
        a:SetOrder(i)
        a:SetSmoothing("IN_OUT")
    end
    mark:SetScript("OnShow", function() sway:Play() end)
    mark:SetScript("OnHide", function() sway:Stop() end)
else
    local function Edge(p1, r1, x1, y1, p2, r2, x2, y2)
        local t = mark:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(1, 0.82, 0, 0.95)
        t:SetPoint(p1, mark, r1, x1, y1)
        t:SetPoint(p2, mark, r2, x2, y2)
    end
    Edge("TOPLEFT", "TOPLEFT", -3, 3, "BOTTOMRIGHT", "TOPRIGHT", 3, 1)            -- arriba
    Edge("TOPLEFT", "BOTTOMLEFT", -3, -1, "BOTTOMRIGHT", "BOTTOMRIGHT", 3, -3)    -- abajo
    Edge("TOPLEFT", "TOPLEFT", -3, 3, "BOTTOMRIGHT", "BOTTOMLEFT", -1, -3)        -- izquierda
    Edge("TOPLEFT", "TOPRIGHT", 1, 3, "BOTTOMRIGHT", "BOTTOMRIGHT", 3, -3)        -- derecha
end

-- ------------------------------------------
-- Ventana, menu y que se puede elegir
-- ------------------------------------------

local function Window()
    for i = #windows, 1, -1 do
        if windows[i]:IsVisible() then return windows[i] end
        table.remove(windows, i)
    end
end

-- El menu desplegable del juego abierto (filtros, desplegables), si lo hay: el nuevo (Menu) o
-- el clasico (UIDropDownMenu, su nivel mas alto abierto)
local function OpenMenu()
    local manager = Menu and Menu.GetManager and Menu.GetManager()
    local menu = manager and manager.GetOpenMenu and manager:GetOpenMenu()
    if menu and menu:IsVisible() then return menu end
    for level = (UIDROPDOWNMENU_MAXLEVELS or 3), 1, -1 do
        local list = _G["DropDownList" .. level]
        if list and list:IsVisible() then return list end
    end
end

local function Scope()
    local win = Window()
    return OpenMenu() or win and win.padScope and win.padScope() or win
end

local function Clickable(o)
    if not (o.IsVisible and o:IsVisible()) or o == mark or o.padSkip then return false end
    if o:IsObjectType("EditBox") then return not o.IsEnabled or o:IsEnabled() end
    if o:IsObjectType("Button") then return o:IsEnabled() end
    if o:IsObjectType("Slider") then return not o.IsEnabled or o:IsEnabled() end
    return o:IsMouseEnabled() and (o:GetScript("OnMouseDown") or o:GetScript("OnMouseUp")) and true or false
end

-- Posicion en pantalla: GetRect va en la escala de cada marco, y una ventana puede llevar dentro
-- piezas a otra
local function Rect(o)
    local l, b, w, h = o:GetRect()
    if not l then return end
    local s = o:GetEffectiveScale()
    return l * s, b * s, w * s, h * s
end

-- En pantalla y sin cortar por una lista (ScrollBox, scroll frames). Lo que cuelga fuera de la
-- ventana, como las pestanas de abajo, tambien vale.
local function OnScreen(o, scope)
    local l, b, w, h = Rect(o)
    if not l or w < 4 or h < 4 then return false end
    local cx, cy = l + w / 2, b + h / 2
    local p = o:GetParent()
    while p and p ~= UIParent and p ~= scope do
        if p.DoesClipChildren and p:DoesClipChildren() then
            local pl, pb, pw, ph = Rect(p)
            if pl and (cx < pl or cx > pl + pw or cy < pb or cy > pb + ph) then return false end
        end
        p = p:GetParent()
    end
    return true
end

local function Collect(frame, scope, list)
    for _, child in ipairs({ frame:GetChildren() }) do
        if child:IsVisible() then
            if Clickable(child) and OnScreen(child, scope) then list[#list + 1] = child end
            Collect(child, scope, list)
        end
    end
    return list
end

local function Center(o)
    local l, b, w, h = Rect(o)
    return l + w / 2, b + h / 2
end

local function Valid(o)
    local scope = Scope()
    return o and scope and Clickable(o) and OnScreen(o, scope)
end

-- La lista con rueda que hay debajo de algo (o de la ventana)
local function WheelOwner(from)
    local p = from
    while p and p ~= UIParent do
        if p.GetScript and p:GetScript("OnMouseWheel") then return p end
        p = p:GetParent()
    end
end

-- La lista mas grande con rueda dentro de la ventana (sin nada elegido, o fuera de una lista)
local function BiggestWheel(frame, best, area)
    for _, child in ipairs({ frame:GetChildren() }) do
        if child:IsVisible() then
            if child:GetScript("OnMouseWheel") then
                local w, h = child:GetSize()
                if w * h > (area or 0) then best, area = child, w * h end
            end
            best, area = BiggestWheel(child, best, area)
        end
    end
    return best, area
end

-- ------------------------------------------
-- Barra de ayuda: que hay elegido y que hace cada boton ahi
-- ------------------------------------------

local bar = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
bar:SetFrameStrata("TOOLTIP")
bar:SetHeight(32)
bar:SetClampedToScreen(true)
bar:Hide()
bar:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
})
bar:SetBackdropColor(0.05, 0.04, 0.03, 0.92)
bar:SetBackdropBorderColor(0.85, 0.68, 0.25, 1)
local focus = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal") -- lo elegido, en dorado
focus:SetPoint("LEFT", 12, 0)
focus:SetJustifyH("LEFT")
focus:SetWordWrap(false)
local divider = bar:CreateTexture(nil, "OVERLAY")
divider:SetColorTexture(0.85, 0.68, 0.25, 0.6)
divider:SetSize(1, 18)
local hints = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")

local function Glyph(key) return GetBindingText and GetBindingText(key, "KEY_", true) or key end

-- Texto de lo elegido: el del boton o el de su etiqueta
local function Label(o)
    local text = o.GetText and o:GetText()
    for _, field in ipairs({ "Text", "Name", "label", "title", "name" }) do
        if text and text ~= "" then break end
        local fs = type(o[field]) == "table" and o[field].GetText and o[field]
        text = fs and fs:GetText()
    end
    if not text or text == "" then return nil end
    return (text:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n.*", ""))
end

-- Lo mas bajo de la ventana con lo que cuelga de ella (las pestanas de abajo)
local function Bottom(win)
    local bottom = win:GetBottom() or 0
    for _, child in ipairs({ win:GetChildren() }) do
        local b = child:IsShown() and child:GetBottom()
        if b and b < bottom then bottom = b end
    end
    return bottom
end

local function UpdateBar()
    local win = Window()
    if not (bound and win) then bar:Hide() return end
    local parts = { Glyph("PADLSTICKUP") .. " " .. L.PAD_MOVE }
    local o = Valid(current) and current
    if o then
        if o:IsObjectType("Slider") then
            parts[#parts + 1] = Glyph("PADDLEFT") .. Glyph("PADDRIGHT") .. " " .. (o:GetValue() or "")
        else
            local main = o.padMain and L[o.padMain] or (o:IsObjectType("CheckButton") and L.PAD_TOGGLE) or L.PAD_SELECT
            parts[#parts + 1] = Glyph(CONFIRM) .. " " .. main
        end
        if o.padAlt and L[o.padAlt] then parts[#parts + 1] = Glyph(ALT) .. " " .. L[o.padAlt] end
    end
    if (o and WheelOwner(o)) or BiggestWheel(win) then parts[#parts + 1] = Glyph("PADRSTICKUP") .. " " .. L.PAD_SCROLL end
    if not OpenMenu() then
        if win.padTabs then parts[#parts + 1] = Glyph("PADLSHOULDER") .. Glyph("PADRSHOULDER") .. " " .. L.PAD_TABS end
        if win.padPages and win.padPages(0) then parts[#parts + 1] = Glyph("PADLTRIGGER") .. Glyph("PADRTRIGGER") .. " " .. L.PAD_PAGES end
    end
    local back = win.padCanGoBack and win.padCanGoBack()
    parts[#parts + 1] = Glyph(CANCEL) .. " " .. (OpenMenu() and L.PAD_CLOSE_MENU or back and L.PAD_BACK or L.PAD_CLOSE)
    hints:SetText(table.concat(parts, "     "))
    local label = o and Label(o)
    focus:SetText(label or "")
    focus:SetWidth(label and math.min((focus.GetUnboundedStringWidth or focus.GetStringWidth)(focus), 240) or 0)
    divider:ClearAllPoints()
    hints:ClearAllPoints()
    if label then
        divider:SetPoint("LEFT", focus, "RIGHT", 12, 0)
        divider:Show()
        hints:SetPoint("LEFT", divider, "RIGHT", 12, 0)
    else
        divider:Hide()
        hints:SetPoint("LEFT", 12, 0)
    end
    bar:SetWidth((label and focus:GetWidth() + 25 or 0) + hints:GetStringWidth() + 24)
    bar:ClearAllPoints()
    bar:SetPoint("TOP", win, "BOTTOM", 0, -((win:GetBottom() or 0) - Bottom(win)) - 6)
    bar:Show()
end

-- ------------------------------------------
-- Moverse y pulsar
-- ------------------------------------------

local function Leave(o)
    local f = o and o.GetScript and o:GetScript("OnLeave")
    if f then pcall(f, o) end
    -- Algunos elementos no esconden su tooltip al salir (con raton lo hace el juego al moverse)
    if o and GameTooltip and GameTooltip.IsOwned and GameTooltip:IsOwned(o) then GameTooltip:Hide() end
end

-- A / X de PlayStation: a nuestro boton o, sobre un boton seguro (lanzar un hechizo, usar un
-- objeto), directo a el. Pulsarlo desde nuestro codigo lo bloquearia el juego.
local function BindConfirm(o)
    if not bound or InCombatLockdown() then return end
    -- boton de accion seguro (tambien el Insecure..., que lanza una macro): pulsarlo desde aqui lo bloquea
    local secure = o and ((o.IsProtected and o:IsProtected()) or (o.GetAttribute and o:GetAttribute("type"))) and o:GetName()
    if secure then SetOverrideBindingClick(owner, true, CONFIRM, secure, "LeftButton")
    else SetOverrideBindingClick(owner, true, CONFIRM, nav:GetName(), "CLICK") end
end

local function Select(o)
    if current and current ~= o then Leave(current) end
    current = o
    BindConfirm(o)
    if o then
        mark:ClearAllPoints()
        mark:SetPoint("TOPLEFT", o, "TOPLEFT")
        mark:SetPoint("BOTTOMRIGHT", o, "BOTTOMRIGHT")
        mark:Show()
        local f = o:GetScript("OnEnter")
        if f then pcall(f, o) end
    else
        mark:Hide()
    end
    UpdateBar()
end

-- El mas cercano en esa direccion: distancia en la direccion + el doble de la de lado
function ns.PadBest(fromX, fromY, dir, list, except)
    local dx, dy = dir[1], dir[2]
    local best, bestScore
    for _, o in ipairs(list) do
        if o ~= except then
            local x, y = Center(o)
            local along = (x - fromX) * dx + (y - fromY) * dy
            local side = math.abs((x - fromX) * dy - (y - fromY) * dx)
            if along > 2 then
                local score = along + 2 * side
                if not bestScore or score < bestScore then best, bestScore = o, score end
            end
        end
    end
    return best
end

-- Para empezar (al abrir o al cambiar de pagina): arriba a la izquierda, pero sin la barra del
-- titulo y las migas (rueda de opciones, X, idioma...) si hay algo mas abajo
local TITLE_STRIP = 90
local function First(list, scope)
    local scale = scope and scope:GetEffectiveScale() or 1
    local top = scope and scope:GetTop() and scope:GetTop() * scale - TITLE_STRIP * scale
    local best, bx, by
    for pass = 1, 2 do
        for _, o in ipairs(list) do
            local x, y = Center(o)
            if pass == 2 or not top or y < top then
                if not best or y > by + 4 or (math.abs(y - by) <= 4 and x < bx) then best, bx, by = o, x, y end
            end
        end
        if best then return best end
    end
end

local function Wheel(delta)
    local scope = Scope()
    local p = (current and WheelOwner(current)) or (scope and BiggestWheel(scope))
    if not p then return false end
    pcall(p:GetScript("OnMouseWheel"), p, delta)
    -- Lo elegido puede quedar fuera de la vista: pasar a lo primero que se vea de esa lista
    C_Timer.After(0.05, function()
        if current and not Valid(current) then
            local inList = First(Collect(p, scope, {}))
            if inList then Select(inList) else Select(nil) end
        else
            UpdateBar()
        end
    end)
    return true
end

local function Move(dirName)
    local scope = Scope()
    if not scope then return end
    local list = Collect(scope, scope, {})
    if not Valid(current) then -- padStart: por donde se empieza (el contenido, no la barra lateral)
        return Select(scope.padStart and First(Collect(scope.padStart, scope, {}), scope) or First(list, scope))
    end
    if current:IsObjectType("Slider") and (dirName == "LEFT" or dirName == "RIGHT") then
        local lo, hi = current:GetMinMaxValues()
        local step = current.GetValueStep and current:GetValueStep() or 0
        if step <= 0 then step = (hi - lo) / 20 end
        local v = current:GetValue() + (dirName == "RIGHT" and step or -step)
        current:SetValue(math.max(lo, math.min(hi, v)))
        return UpdateBar()
    end
    local x, y = Center(current)
    local nextOne = ns.PadBest(x, y, DIRS[dirName], list, current)
    if nextOne then return Select(nextOne) end
    -- Al borde de una lista: bajarla o subirla y probar otra vez
    if (dirName == "DOWN" or dirName == "UP") and Wheel(dirName == "DOWN" and -1 or 1) then
        C_Timer.After(0.05, function()
            local found = ns.PadBest(x, y, DIRS[dirName], Collect(scope, scope, {}), current)
            if found then Select(found) end
        end)
    end
end

local function Press(button)
    if not Valid(current) then return Move("DOWN") end
    local o = current
    if o:IsObjectType("EditBox") then
        o:SetFocus()
    elseif o.SetMenuOpen and o.IsMenuOpen then -- los desplegables del juego se abren al bajar el botón, no al soltarlo
        o:SetMenuOpen(not o:IsMenuOpen())
    elseif o:IsObjectType("Button") then
        o:Click(button)
    else
        local down, up = o:GetScript("OnMouseDown"), o:GetScript("OnMouseUp")
        if down then down(o, button) end
        if up then up(o, button) end
    end
    -- Lo pulsado puede cambiar la ventana (o abrir un menu): seguir en algo que se vea
    C_Timer.After(0.05, function()
        if Valid(current) then UpdateBar() else Select(nil); Move("DOWN") end
    end)
end

-- Otra pestaña u otra página: se empieza por arriba
local function Turn(turn, delta)
    if OpenMenu() or not turn or not turn(delta) then return false end
    Select(nil)
    C_Timer.After(0.05, function() Move("DOWN") end)
    return true
end

local moveDir, moveWait, scrollWait = nil, 0, 0 -- mantenido, repite: 0,35 s y luego cada 0,12 s
nav.mark = mark -- para las pruebas
nav:RegisterForClicks("AnyDown", "AnyUp")
nav:SetScript("OnClick", function(_, action, down)
    if DIRS[action] then -- la cruceta, al bajarla; lo demás, al soltarlo
        if down == false then moveDir = nil return end
        moveDir, moveWait = down and action or nil, 0.35
        return Move(action)
    elseif down then return end
    local win = Window()
    if action == "CLICK" then Press("LeftButton")
    elseif action == "RCLICK" then Press("RightButton")
    elseif action == "BACK" then
        local menu = OpenMenu()
        if menu then
            if menu.Close then menu:Close() elseif CloseDropDownMenus then CloseDropDownMenus() else menu:Hide() end
            C_Timer.After(0.05, UpdateBar)
            return
        end
        -- Atras por las paginas de la ventana (sus migas) y, ya en la primera, cerrar
        if win and win.padGoBack and win.padGoBack() then
            Select(nil)
            C_Timer.After(0.05, function() Move("DOWN") end)
        elseif win then
            win:Hide()
        end
    elseif action == "TABPREV" or action == "TABNEXT" then
        local delta = action == "TABNEXT" and 1 or -1
        if not Turn(win and win.padTabs, delta) then Wheel(-delta) end
    elseif action == "PAGEPREV" or action == "PAGENEXT" then
        Turn(win and win.padPages, action == "PAGENEXT" and 1 or -1)
    end
end)

-- ------------------------------------------
-- Tomar y soltar el mando
-- ------------------------------------------

-- Stick izquierdo: un paso al inclinarlo y, mantenido, repite.
-- Stick derecho: desplaza sin parar, mas rapido cuanto mas inclinado; a los lados, gira el modelo que se vea.
local sticks = { Movement = { 0, 0 }, Camera = { 0, 0 } }
local function Turnable(frame)
    for _, child in ipairs({ frame:GetChildren() }) do
        if child:IsVisible() then
            local found = child.padTurn and child or Turnable(child)
            if found then return found end
        end
    end
end
local stickFrame = CreateFrame("Frame")
stickFrame:Hide()
if stickFrame.EnableGamePadStick then stickFrame:SetScript("OnGamePadStick", function(_, stick, x, y)
    if stick ~= "Movement" and stick ~= "Camera" then return true end
    sticks[stick][1], sticks[stick][2] = x or 0, y or 0
    if stick == "Movement" then
        local dir
        if math.max(math.abs(x), math.abs(y)) >= STICK_DEAD then
            if math.abs(x) > math.abs(y) then dir = x > 0 and "RIGHT" or "LEFT" else dir = y > 0 and "UP" or "DOWN" end
        end
        if dir ~= moveDir then
            moveDir, moveWait = dir, 0.35
            if dir then Move(dir) end
        end
    end
    return false -- es nuestro: ni el personaje ni la camara se mueven
end) end
local checkWait = 0
stickFrame:SetScript("OnUpdate", function(_, elapsed)
    -- Lo elegido puede desaparecer sin pulsar nada (llegan datos, un clic del ratón): se pasa a lo primero que se vea
    checkWait = checkWait - elapsed
    if checkWait <= 0 then
        checkWait = 0.25
        if current and not Valid(current) then Select(nil); Move("DOWN") end
    end
    if moveDir then
        moveWait = moveWait - elapsed
        if moveWait <= 0 then moveWait = 0.12; Move(moveDir) end
    end
    local x, y = sticks.Camera[1], sticks.Camera[2]
    if math.abs(x) >= STICK_DEAD and math.abs(x) > math.abs(y) then
        local model = Scope() and Turnable(Scope())
        if model then model:padTurn(x * elapsed * 3) end
    elseif math.abs(y) >= STICK_DEAD then
        scrollWait = scrollWait - elapsed
        if scrollWait <= 0 then
            scrollWait = 0.25 - 0.17 * math.min((math.abs(y) - STICK_DEAD) / (1 - STICK_DEAD), 1)
            Wheel(y > 0 and 1 or -1)
        end
    else
        scrollWait = 0
    end
end)

-- Marcos del juego que, abiertos, no dejan poner nuestros atajos (abajo, junto a Watch)
local pausers = {}
local function Paused()
    for _, f in ipairs(pausers) do
        if f:IsShown() and (not f.HasFocus or f:HasFocus()) then return true end
    end
end

local function Tell(on) for _, win in ipairs(windows) do if win.padActive then win.padActive(on) end end end

local function Bind()
    if bound or InCombatLockdown() or not active or Paused() then return end
    for key, action in pairs(KEYS) do SetOverrideBindingClick(owner, true, key, nav:GetName(), action) end
    bound = true
    BindConfirm(current)
    Tell(true)
    if stickFrame.EnableGamePadStick then stickFrame:EnableGamePadStick(true) end
    stickFrame:Show()
end

local function Release()
    Select(nil)
    bar:Hide()
    if not bound or InCombatLockdown() then return end
    ClearOverrideBindings(owner)
    bound = false
    Tell(false)
    if stickFrame.EnableGamePadStick then stickFrame:EnableGamePadStick(false) end
    stickFrame:Hide()
    moveDir = nil
    sticks.Movement[1], sticks.Movement[2], sticks.Camera[1], sticks.Camera[2] = 0, 0, 0, 0
end

owner:RegisterEvent("PLAYER_REGEN_DISABLED") -- aun se puede: se sueltan antes del bloqueo
owner:RegisterEvent("PLAYER_REGEN_ENABLED")
owner:RegisterEvent("GAME_PAD_ACTIVE_CHANGED")
owner:SetScript("OnEvent", function(_, event, isActive)
    if event == "GAME_PAD_ACTIVE_CHANGED" then
        active = isActive == true and not OtherPadAddon()
        if not active then Release() elseif Window() then Bind() UpdateBar() end
    elseif event == "PLAYER_REGEN_DISABLED" then Release()
    elseif Window() then Bind() UpdateBar() end
end)

-- Con el menu de Esc, el chat o una ventana emergente del juego abiertos, la navegacion del
-- juego recorre los atajos de mando: los nuestros contaminan su destino de interaccion y da
-- ADDON_ACTION_FORBIDDEN en SetPreferredGamepadInteractTarget. Se sueltan mientras haya uno
-- abierto y vuelven al cerrarse el ultimo.
local function Pause() if bound and not InCombatLockdown() then Release() end end
local function Resume() if Window() and active and not bound and not Paused() then Bind() UpdateBar() end end
local function Watch(f, open, close)
    if not (f and f.HookScript) then return end
    pausers[#pausers + 1] = f
    f:HookScript(open, Pause)
    -- al soltar el foco aun lo tiene: se mira en el siguiente fotograma
    f:HookScript(close, function() C_Timer.After(0, Resume) end)
end
Watch(GameMenuFrame, "OnShow", "OnHide")
for i = 1, (STATICPOPUP_NUMDIALOGS or 4) do Watch(_G["StaticPopup" .. i], "OnShow", "OnHide") end
for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local box = _G["ChatFrame" .. i .. "EditBox"]
    Watch(box, "OnShow", "OnHide")
    Watch(box, "OnEditFocusGained", "OnEditFocusLost")
end

-- Vigila la ventana con un hijo invisible: recibe OnShow/OnHide con ella y ningun SetScript
-- posterior de la ventana lo pisa (un HookScript si). Devuelve ese hijo.
function ns.GamepadNavFor(frame)
    local watch = CreateFrame("Frame", nil, frame)
    watch:SetScript("OnShow", function()
        for i = #windows, 1, -1 do if windows[i] == frame then table.remove(windows, i) end end
        windows[#windows + 1] = frame
        if bound and frame.padActive then frame.padActive(true) end
        Bind()
        Select(nil)
    end)
    watch:SetScript("OnHide", function()
        if not Window() then Release() elseif not Valid(current) then Select(nil) else UpdateBar() end
    end)
    -- Ventana creada ya visible (se crea al abrirla la primera vez): su OnShow no llega nunca.
    -- Se toma el mando ya y la barra se recoloca cuando esten sus pestanas.
    if frame:IsVisible() == true then
        watch:GetScript("OnShow")()
        C_Timer.After(0, UpdateBar)
    end
    return watch
end
