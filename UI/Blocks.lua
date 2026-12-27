local _, ns = ...
local L, K = ns.L, ns.Kit
local unpack = unpack or table.unpack

-- ==========================================
-- FILAS Y BLOQUES QUE COMPARTEN LAS PÁGINAS
-- ==========================================
-- Tipos de fila para K.List: { kind = "quest", ... }. Una hoja (la de una misión, la de un jefe) también es una
-- lista: así todas se desplazan igual y solo existe lo que se ve. Van sobre el papel del libro: la tinta se lee y las
-- placas oscuras se pulsan.
local Kinds = {}
ns.Kinds = Kinds

local function Merge(t, extra) for k, v in pairs(extra or {}) do t[k] = v end return t end
function ns.NewKinds(extra) return Merge(Merge({}, Kinds), extra) end

-- ------------------------------------------
-- Texto, separadores y cabeceras
-- ------------------------------------------
-- { kind = "text", text, size, color, face, top, bottom, x, right, lines, center }
Kinds.text = {
    h = function(r, w)
        return K.TextHeight(r.text, r.size or 12, w - (r.x or 0) - (r.right or 0), r.face, r.lines) + (r.top or 0) + (r.bottom or 7)
    end,
    new = function(f) f.text = K.Text(f, 12); f.text:SetPoint("TOPLEFT") end,
    set = function(f, r)
        local size = r.size or 12
        f.text:SetFontObject(K.Font(r.face or "body", size))
        f.text:SetSpacing(K.Lead(size))
        K.Ink(f.text, r.color or "text")
        f.text:SetJustifyH(r.center and "CENTER" or "LEFT")
        f.text:SetMaxLines(r.lines or 0)
        f.text:SetPoint("TOPLEFT", r.x or 0, -(r.top or 0))
        f.text:SetWidth(f:GetWidth() - (r.x or 0) - (r.right or 0))
        f.text:SetText(r.text)
    end,
}
Kinds.gap = { h = function(r) return r.height0 or 10 end, new = function() end, set = function() end }
Kinds.rule = { h = 21, new = function(f)
    local line = K.Rule(f)
    line:SetPoint("LEFT")
    line:SetPoint("RIGHT")
end, set = function() end }

-- El botón de más y menos del registro de misiones
local function Fold(t, shut) t:SetTexture(shut and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up") end

-- Título de sección en una hoja, plegable si lleva toggle: { kind = "shead", text, count, closed, toggle, action = { texto, función } }
Kinds.shead = { h = 38, button = true, new = function(f)
    f.fold = f:CreateTexture(nil, "ARTWORK")
    f.fold:SetSize(16, 16)
    f.fold:SetPoint("BOTTOMLEFT", 0, 9)
    f.text = K.Line1(f, 17, "head")
    f.count = K.Line1(f, 12, "dim")
    f.count:SetPoint("BOTTOMLEFT", f.text, "BOTTOMRIGHT", 8, 1)
    f.go = K.Button(f, nil, "", function() f.row.action[2]() end)
    f.go:SetPoint("BOTTOMRIGHT", 0, 8)
    local line = K.Rule(f)
    line:SetPoint("BOTTOMLEFT", 0, 4)
    line:SetPoint("BOTTOMRIGHT", 0, 4)
    f:SetScript("OnClick", function(self) K.Click(); self.row.toggle() end)
end, set = function(f, r)
    f.text:SetPoint("BOTTOMLEFT", r.toggle and 21 or 0, 8)
    f.text:SetText(r.text)
    f.count:SetText(r.count or "")
    f:SetEnabled(r.toggle ~= nil)
    f.fold:SetShown(r.toggle ~= nil)
    Fold(f.fold, r.closed)
    f.go:SetShown(r.action ~= nil)
    if r.action then f.go:SetLabel(r.action[1]) end
end }

-- Lo mismo sobre la roca de la galería: { kind = "banner", text, count, closed, toggle }
Kinds.banner = { h = 42, button = true, new = function(f)
    f.fold = f:CreateTexture(nil, "ARTWORK")
    f.fold:SetSize(16, 16)
    f.fold:SetPoint("LEFT", 4, -2)
    f.text = K.Line1(f, 18, "gold", "title")
    f.text:SetPoint("LEFT", 27, -1)
    f.count = K.Line1(f, 13, "soft")
    f.count:SetPoint("BOTTOMLEFT", f.text, "BOTTOMRIGHT", 8, 1)
    local line = K.Atlas(f, "ui-journeys-renown-divider", nil, 16, "BORDER")
    line:SetPoint("BOTTOMLEFT", 0, 0)
    line:SetPoint("BOTTOMRIGHT", 0, 0)
    f:SetScript("OnClick", function(self) K.Click(); self.row.toggle() end)
    f:SetScript("OnEnter", function(self) K.Ink(self.text, "white") end)
    f:SetScript("OnLeave", function(self) K.Ink(self.text, "gold") end)
end, set = function(f, r)
    Fold(f.fold, r.closed)
    f.text:SetText(r.text)
    f.count:SetText(r.count or "")
end }

-- Grupo dentro de una lista: "Por recoger 4"
Kinds.group = { h = 29, new = function(f)
    f.text = K.Line1(f, 15, "head")
    f.text:SetPoint("BOTTOMLEFT", 2, 5)
    f.count = K.Line1(f, 12, "dim")
    f.count:SetPoint("BOTTOMLEFT", f.text, "BOTTOMRIGHT", 7, 1)
end, set = function(f, r)
    f.text:SetText(r.text)
    f.count:SetText(r.count or "")
end }

-- Grupo que se abre y se cierra: { kind = "fold", text, count, sub, closed, toggle, icon }
Kinds.fold = { h = 42, gap = K.GAP, button = true, new = function(f)
    K.RowSkin(f)
    f.fold = f:CreateTexture(nil, "ARTWORK")
    f.fold:SetSize(16, 16)
    f.fold:SetPoint("LEFT", 11, 0)
    f.count = K.Line1(f, 12, "white")
    f.count:SetPoint("RIGHT", -12, 0)
    f.text = K.Line1(f, 13, "gold")
    f.sub = K.Line1(f, 11, "soft")
    f:SetScript("OnClick", function(self) K.Click(); self.row.toggle() end)
end, set = function(f, r)
    Fold(f.fold, r.closed)
    f.count:SetText(r.count or "")
    local sub = r.sub and r.sub ~= ""
    local w = f:GetWidth() - 36 - 20 - f.count:GetUnboundedStringWidth()
    f.text:ClearAllPoints()
    if sub then f.text:SetPoint("TOPLEFT", 36, -7) else f.text:SetPoint("LEFT", 36, 0) end
    f.text:SetWidth(w)
    f.text:SetText(r.text)
    f.sub:SetPoint("TOPLEFT", 36, -24)
    f.sub:SetWidth(w)
    f.sub:SetText(r.sub or "")
    K.Ink(f.sub, r.urgent and "good" or "soft")
end }

-- Un aviso: la exclamación amarilla del juego y el texto
Kinds.warn = {
    h = function(r, w) return math.max(30, K.TextHeight(r.text, 12, w - 32) + 8) end,
    new = function(f)
        f.icon = K.Icon(f, "warn", 15, 25)
        f.icon:SetPoint("TOPLEFT", 4, 1)
        f.text = K.Text(f, 12, "orange")
        f.text:SetPoint("TOPLEFT", 30, 0)
    end,
    set = function(f, r)
        f.text:SetWidth(f:GetWidth() - 32)
        f.text:SetText(r.text)
    end,
}

-- Botones en fila: { kind = "buttons", list = { { texto, función, tipo, ayuda }, ... } }. Los que no caben, en otra
local function Flow(f, r, place)
    local x, y, w = r.x or 0, 0, f:GetWidth()
    for i, def in ipairs(r.list) do
        local key = i .. (def[3] or "")
        local b = f.made[key]
        if not b then
            b = K.Button(f, def[3], nil, function(self) self.run() end)
            f.made[key] = b
        end
        b:SetLabel(def[1])
        if x > (r.x or 0) and x + b:GetWidth() > w then x, y = r.x or 0, y + 32 end
        if place then place(b, def, x, y) end
        x = x + b:GetWidth() + 8
    end
    return y
end
Kinds.buttons = { h = function(r, w)
    local room, x, lines = w, r.x or 0, 1
    for _, def in ipairs(r.list) do
        local width = K.TextWidth(def[1], 12) + 26
        if x > (r.x or 0) and x + width > room then x, lines = r.x or 0, lines + 1 end
        x = x + width + 8
    end
    return lines * 32 - 4 + (r.bottom or 8)
end, new = function(f) f.made = {} end, set = function(f, r)
    for _, b in pairs(f.made) do b:Hide() end
    Flow(f, r, function(b, def, x, y)
        b.run = def[2]
        K.Tip(b, def[4])
        b:SetEnabled(def.off ~= true)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", x, -y)
        b:Show()
    end)
end }

-- ------------------------------------------
-- Misiones
-- ------------------------------------------
-- La marca de una misión, como sobre la cabeza de los PNJ: ! se coge, ? se entrega (en gris si aún no), visto si está
-- hecha, candado si no puedes y ! en gris si no se sabe. Las de una cadena, en el escudo rojo de las campañas del juego
function ns.QuestMark(parent, size)
    local m = K.Icon(parent, "pick", size, size)
    function m:Set(status, chain)
        local done, blocked = status == ns.STATUS_COMPLETED, status == ns.STATUS_BLOCKED
        K.SetIcon(self, done and "check" or blocked and "lock" or (chain and "chain_" or "") .. ((not status or status == ns.STATUS_AVAILABLE) and "pick" or "give"), not status or status == ns.STATUS_IN_LOG)
        local s = (size or 26) * (chain and not (done or blocked) and 1.2 or 1)
        self:SetSize(done and s * 0.72 or blocked and s * 0.72 or s, done and s * 0.68 or blocked and s * 0.87 or s)
        if not status or status == ns.STATUS_IN_LOG then self:SetAlpha(0.85) end
    end
    return m
end

-- { kind = "quest", id, status, title, sub, on, open, chain = { paso, cuántos, el que toca } }
-- Una cadena es una fila con más debajo: asoman dos placas, lleva el escudo de las campañas y dice por qué paso va
function ns.SetChain(row, chain)
    if chain and chain.step then
        row.chain, row.gap = { chain.step, chain.total, chain.step + (row.status == ns.STATUS_COMPLETED and 1 or 0) }, K.GAP + 7
    end
    return row
end
Kinds.quest = { h = 42, gap = K.GAP, button = true, new = function(f)
    f.under = {}
    for i = 1, 2 do
        f.under[i] = K.Slice(f, "common-dropdown-textholder", 16, 16, 16, 19, "BACKGROUND", -3 * i)
        f.under[i]:SetOutset(8 - 5 * i, -20, 8 - 5 * i, 10 + 4 * i)
        f.under[i]:SetVertexColor(1 - 0.2 * i, 1 - 0.2 * i, 1 - 0.2 * i)
    end
    K.RowSkin(f)
    f.chain = K.Line1(f, 11, "gold")
    f.chain:SetPoint("TOPRIGHT", -11, -9)
    f.steps = K.Steps(f, 62, 8)
    f.steps:SetPoint("TOPRIGHT", -11, -25)
    f.mark = ns.QuestMark(f, 26)
    f.mark:SetPoint("CENTER", f, "LEFT", 19, 0)
    f.title = K.Line1(f, 13, "gold")
    f.title:SetPoint("TOPLEFT", 37, -7)
    f.sub = K.Line1(f, 11, "soft")
    f.sub:SetPoint("TOPLEFT", 37, -24)
    f:SetScript("OnClick", function(self)
        if ns.LinkQuestOnModifiedClick(self.row.id) then return end
        K.Click()
        self.row.open(self.row.id)
    end)
    K.Hook(f, "OnEnter", function(self) if self.row.tip then ns.QuestTooltip(self, self.row) end end)
    K.Hook(f, "OnLeave", function() GameTooltip:Hide() end)
end, set = function(f, r)
    local c = r.chain
    f:SetOn(r.on)
    f.mark:Set(r.status, c)
    for _, s in ipairs(f.under) do s:SetShown(c ~= nil) end
    f.steps:SetShown(c ~= nil)
    f.chain:SetText(c and L.CHAIN_SHORT:format(c[1], c[2]) or "")
    if c then f.steps:SetWidth(math.max(62, math.ceil(f.chain:GetUnboundedStringWidth()))); f.steps:Set(c[3], c[2]) end
    local room = f:GetWidth() - 37 - (c and f.steps:GetWidth() + 21 or 10)
    f.title:SetWidth(room)
    f.sub:SetWidth(room)
    f.title:SetText(r.title)
    local off = r.status == ns.STATUS_COMPLETED or r.status == ns.STATUS_BLOCKED
    K.Ink(f.title, r.on and "white" or off and "Q0" or "gold")
    f.sub:SetText(r.sub)
end }

-- El displayID de un PNJ: el de los datos o el que ya haya dicho el juego. Si no se sabe, nil: se le pregunta con un modelo
-- escondido (la mayoría de los nuevos de Forever no están en ninguna lista) y, en cuanto contesta, se repinta la ventana
local INVISIBLE = 11686 -- modelo sin nada: mientras siga puesto, el PNJ aún no ha llegado
local probe, ticker
local queue, step = {}, 0
local function Look()
    if step > 0 then
        local display = probe:GetDisplayInfo()
        local found = display and display > 0 and display ~= INVISIBLE
        if found or step == 60 then -- a los 6 s, el siguiente; este se volverá a pedir cuando haga falta
            ns.db.npcDisplays[table.remove(queue)] = found and display or nil
            step = 0
            if found then ns.RefreshUI() end
        end
    end
    if #queue == 0 then
        ticker:Cancel()
        ticker = nil
        probe:Hide()
        return
    end
    if step % 20 == 0 then -- si el servidor tarda, se vuelve a pedir
        probe:SetDisplayInfo(INVISIBLE)
        probe:SetCreature(queue[#queue])
    end
    step = step + 1
end
function ns.DisplayOf(npcID)
    if not npcID then return end
    local display = ns.NpcDisplays[npcID] or ns.db.npcDisplays[npcID]
    if display or tContains(queue, npcID) then return display end
    queue[#queue + 1], step = npcID, 0 -- el último, primero: es el que está a la vista
    if not probe then
        probe = CreateFrame("PlayerModel", nil, UIParent)
        probe:SetSize(1, 1)
        probe:SetPoint("CENTER")
        probe:SetAlpha(0)
    end
    probe:Show()
    ticker = ticker or C_Timer.NewTicker(0.1, Look)
end

-- La cara de un PNJ en un aro de bronce: face:Set(displayID, icono si no la hay)
function ns.RoundFace(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f.face = f:CreateTexture(nil, "ARTWORK")
    f.face:SetPoint("TOPLEFT", 2, -2)
    f.face:SetPoint("BOTTOMRIGHT", -2, 2)
    if f.face.SetMask then f.face:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask") end
    f.ring = f:CreateTexture(nil, "OVERLAY")
    f.ring:SetTexture("Interface\\Common\\GoldRing")
    f.ring:SetPoint("CENTER")
    f.ring:SetSize(size * 1.32, size * 1.32)
    f.ring:SetVertexColor(0.86, 0.74, 0.52) -- bronce, no el amarillo vivo de la textura
    function f:Set(display, icon)
        self.face:SetTexture(nil)
        if display and SetPortraitTextureFromCreatureDisplayID then pcall(SetPortraitTextureFromCreatureDisplayID, self.face, display) end
        if not self.face:GetTexture() then self.face:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark") end
    end
    function f:SetBoss(boss) ns.SetBossPortrait(self.face, boss) end
    return f
end

-- La da / Se entrega a: { kind = "pair", a = { etiqueta, nombre, sitio, función, displayID, icono, coordenadas }, b = igual (o nada) }
local function Stacked(r, w) -- alguno no cabe en media hoja
    local col = (w - 8) / 2
    for _, def in ipairs(r.b and { r.a, r.b } or {}) do
        if K.TextWidth(def[2], 13) > col - 55 or K.TextWidth(def[3], 11) > col - 55
            or K.TextWidth(def[1], 11) + K.TextWidth(def[7] or "", 11) > col - 16 then return true end
    end
end
Kinds.pair = { h = function(r, w) return Stacked(r, w) and 132 or 68 end, new = function(f)
    f.cols = {}
    for i = 1, 2 do
        local c = CreateFrame("Button", nil, f)
        c:SetHeight(44)
        K.RowSkin(c)
        c.label = K.Line1(c, 11, "text")
        c.label:SetPoint("BOTTOMLEFT", c, "TOPLEFT", 4, 3)
        c.at = K.Line1(c, 11, "dim")
        c.at:SetPoint("BOTTOMRIGHT", c, "TOPRIGHT", -4, 3)
        c.face = ns.RoundFace(c, 32)
        c.face:SetPoint("LEFT", 8, 0)
        c.name = K.Line1(c, 13, "gold")
        c.name:SetPoint("TOPLEFT", 47, -8)
        c.name:SetPoint("TOPRIGHT", -8, -8)
        c.place = K.Line1(c, 11, "soft")
        c.place:SetPoint("TOPLEFT", 47, -25)
        c.place:SetPoint("TOPRIGHT", -8, -25)
        c:SetScript("OnClick", function(self) if self.run then K.Click(); self.run() end end)
        f.cols[i] = c
    end
end, set = function(f, r)
    local stacked = Stacked(r, f:GetWidth())
    local col = r.b and not stacked and (f:GetWidth() - 8) / 2 or f:GetWidth()
    f.cols[2]:SetShown(r.b ~= nil)
    for i, def in ipairs({ r.a, r.b }) do
        local c = f.cols[i]
        c:SetWidth(col)
        c:SetPoint("TOPLEFT", stacked and 0 or (i - 1) * (col + 8), stacked and -17 - (i - 1) * 64 or -17)
        c.label:SetText(def[1])
        c.at:SetText(def[7] or "")
        c.name:SetText(def[2])
        c.place:SetText(def[3])
        c.face:Set(def[5], def[6])
        c.run = def[4]
        c:EnableMouse(true)
        K.Tip(c, def[2] .. (def[3] ~= "" and "\n" .. def[3] or "") .. (def[4] and "\n" .. K.X("good", L.CLICK_TAKE_ME) or ""))
    end
end }

-- Por dónde vas en la cadena, bajo el título de la misión: { kind = "saga", text, step = el que toca, total }
Kinds.saga = { h = 44, new = function(f)
    f.book = K.Icon(f, "chain", 30, 30)
    f.book:SetPoint("TOPLEFT", 0, -3)
    f.text = K.Line1(f, 13, "head")
    f.text:SetPoint("TOPLEFT", 36, -3)
    f.text:SetPoint("TOPRIGHT", -4, -3)
    f.steps = K.Steps(f, 100, 10)
    f.steps:SetPoint("TOPLEFT", 36, -22)
end, set = function(f, r)
    f.text:SetText(r.text)
    f.steps:SetWidth(f:GetWidth() - 40)
    f.steps:Set(r.step, r.total)
end }

-- Paso de una cadena: una moneda con su número, el hilo que las une y, al lado, su placa
-- { kind = "step", id, n, status, sub, on, open, tip, optional, first, last, past = el anterior está hecho }
local COIN = "ui-hud-unitframe-target-portraiton-boss-iconring"
Kinds.step = { h = function(r) return r.sub and 42 or 32 end, gap = 5, button = true, new = function(f)
    f.up, f.down = K.Fill(f, 1, 1, 1, 1, "BACKGROUND", -2), K.Fill(f, 1, 1, 1, 1, "BACKGROUND", -2)
    f.up:SetPoint("TOPLEFT", 14, 5)
    f.up:SetPoint("BOTTOMRIGHT", f, "LEFT", 17, 0)
    f.down:SetPoint("TOPLEFT", f, "LEFT", 14, 0)
    f.down:SetPoint("BOTTOMRIGHT", f, "BOTTOMLEFT", 17, 0)
    K.RowSkin(f, 38)
    K.Atlas(f, COIN, 30, 30, "ARTWORK", 1):SetPoint("CENTER", f, "LEFT", 15.5, 0)
    f.n = K.Text(f, 12, "white")
    f.n:SetDrawLayer("OVERLAY", 1)
    f.n:SetPoint("CENTER", f, "LEFT", 16, 0)
    f.check = K.Icon(f, "check", 17, 16, "OVERLAY", 1)
    f.check:SetPoint("CENTER", f, "LEFT", 16, 0)
    f.mark = ns.QuestMark(f, 21)
    f.mark:SetPoint("CENTER", f, "RIGHT", -17, 0)
    f.title = K.Line1(f, 12, "gold")
    f.sub = K.Line1(f, 11, "soft")
    f.sub:SetPoint("TOPLEFT", 50, -24)
    f:SetScript("OnClick", function(self)
        if ns.LinkQuestOnModifiedClick(self.row.id) then return end
        K.Click()
        self.row.open(self.row.id)
    end)
    K.Hook(f, "OnEnter", function(self) if self.row.tip then ns.QuestTooltip(self, self.row) end end)
    K.Hook(f, "OnLeave", function() GameTooltip:Hide() end)
end, set = function(f, r)
    local done, blocked = r.status == ns.STATUS_COMPLETED, r.status == ns.STATUS_BLOCKED
    f:SetOn(r.on)
    f.up:SetShown(not r.first)
    f.down:SetShown(not r.last)
    for t, lit in pairs({ [f.up] = r.past or false, [f.down] = done }) do
        if lit then t:SetVertexColor(0.86, 0.6, 0.08) else t:SetVertexColor(0.36, 0.28, 0.18) end
    end
    f.check:SetShown(done)
    f.title:ClearAllPoints()
    if r.sub then f.title:SetPoint("TOPLEFT", 50, -7) else f.title:SetPoint("LEFT", 50, 0) end
    f.title:SetWidth(f:GetWidth() - 82)
    f.sub:SetWidth(f:GetWidth() - 82)
    f.sub:SetText(r.sub or "")
    f.n:SetText(done and "" or r.n or "·")
    K.Ink(f.n, blocked and "soft" or "gold")
    f.title:SetText((r.title or ns.QuestTitle(r.id)) .. (r.optional and "  " .. K.X("soft", "(" .. L.BREADCRUMB_TAG .. ")") or ""))
    K.Ink(f.title, r.on and "white" or done and "Q0" or blocked and "soft" or "gold")
    f.mark:SetShown(not done)
    if not done then f.mark:Set(r.status) end
end }

-- Las filas de los pasos, con su hilo. steps: ids; Row(id, i): lo demás de cada una
function ns.StepRows(rows, steps, Row)
    local past
    for i, id in ipairs(steps) do
        local row = Row(id, i)
        row.kind, row.id, row.first, row.last, row.past = "step", id, i == 1, i == #steps, past
        past = row.status == ns.STATUS_COMPLETED
        rows[#rows + 1] = row
    end
end

-- ------------------------------------------
-- Objetos
-- ------------------------------------------
-- "+19 fuerza, +8 intelecto": las tres primeras del objeto, con el nombre que les da el juego
local STATS = { "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_INTELLECT_SHORT", "ITEM_MOD_STAMINA_SHORT", "ITEM_MOD_SPIRIT_SHORT" }
function ns.StatLine(id)
    local link = select(2, C_Item.GetItemInfo(id))
    local stats = link and C_Item.GetItemStats and C_Item.GetItemStats(link)
    local out = {}
    for _, key in ipairs(stats and STATS or {}) do
        if stats[key] and _G[key] and #out < 3 then out[#out + 1] = ("+%d %s"):format(stats[key], _G[key]:lower()) end
    end
    return table.concat(out, ", ")
end

-- Cuánto te mejora, en %; false si nada y nil si el juego aún no tiene el objeto. Se olvida al cambiar de equipo
local gains, me = {}, nil
function ns.UpgradeGain(id)
    if gains[id] ~= nil then return gains[id] end
    local link = select(2, C_Item.GetItemInfo(id))
    if not link then return nil end
    me = me or ns.MyUpgradeInfo()
    local r = ns.EvaluateItem(link, me)
    gains[id] = ns.IsUpgrade(r) and r.pct or false
    return gains[id]
end
local function Forget() gains, me = {}, nil end
ns.ForgetGains = Forget -- al cambiar los puntos de mejora
ns.On("PLAYER_EQUIPMENT_CHANGED", Forget)
ns.On("PLAYER_LEVEL_UP", Forget)

function ns.GainText(gain)
    if not gain then return "" end
    return L.UP_FOR_YOU:format(math.floor(gain + 0.5))
end

-- Estrella de favorito
function ns.FavoriteButton(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(24, 24)
    b.icon = K.Icon(b, "star", 17, 15)
    b.icon:SetPoint("CENTER")
    function b:Set(id)
        self.id = id
        K.SetIcon(self.icon, ns.IsFavorite(id) and "star_on" or "star")
    end
    b:SetScript("OnClick", function(self) ns.ToggleFavorite(self.id) end)
    b:SetScript("OnEnter", function(self) K.SetIcon(self.icon, "star_on") end)
    b:SetScript("OnLeave", function(self) self:Set(self.id) end)
    K.Tip(b, function(self) return ns.IsFavorite(self.id) and L.FAV_OFF or L.FAV_ON end)
    return b
end

-- Clics de un objeto: Mayús lo enlaza, Ctrl lo prueba, derecho lo guarda en favoritos y el normal hace click(fila)
local function ItemClicks(f, click)
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f.padAlt = "PAD_FAVORITE" -- con mando (UI/GamepadNav.lua)
    f:SetScript("OnClick", function(self, button)
        if not self.itemID then return end
        if button == "RightButton" then return ns.ToggleFavorite(self.itemID) end
        if IsModifiedClick() then return ns.ItemModifiedClick(select(2, C_Item.GetItemInfo(self.itemID))) end
        if click then K.Click(); click(self) end
    end)
    K.Hook(f, "OnEnter", function(self) if self.itemID then ns.ShowItemTooltip(self, self.itemID, self.tipLine) end end)
    K.Hook(f, "OnLeave", function() GameTooltip:Hide() end)
    f.UpdateTooltip = function(self) ns.ShowItemTooltip(self, self.itemID, self.tipLine) end -- Mayús compara al momento
end
ns.ItemClicks = ItemClicks

-- Recompensas de dos en dos: { kind = "rewards", items = { { id, cuántos }, { id } } }
Kinds.rewards = { h = 42, gap = 8, new = function(f)
    f.cards = {}
    for i = 1, 2 do
        local c = CreateFrame("Button", nil, f)
        c:SetHeight(42)
        K.RowSkin(c)
        c.icon = K.ItemIcon(c, 34)
        c.icon:SetPoint("LEFT", 4, 0)
        c.count = K.Text(c.icon, 12, "white")
        c.count:SetDrawLayer("OVERLAY", 7)
        c.count:SetPoint("BOTTOMRIGHT", -2, 2)
        c.name = K.Text(c, 12, "white")
        c.name:SetPoint("TOPLEFT", 43, -6)
        c.name:SetMaxLines(1)
        c.kind = K.Line1(c, 11, "soft")
        c.kind:SetPoint("TOPLEFT", 43, -23)
        ItemClicks(c)
        f.cards[i] = c
    end
end, set = function(f, r)
    local col = (f:GetWidth() - 8) / 2
    for i = 1, 2 do
        local c, item = f.cards[i], r.items[i]
        c:SetShown(item ~= nil)
        if item then
            local info = ns.ItemInfo(item[1])
            c.itemID = item[1]
            c:SetWidth(col)
            c:SetPoint("TOPLEFT", (i - 1) * (col + 8), 0)
            c.icon:Set(info.icon, info.quality)
            c.count:SetText(item[2] and item[2] > 1 and item[2] or "")
            c.name:SetWidth(col - 50)
            c.name:SetText(info.name or L.LOADING)
            c.name:SetTextColor(K.C(K.Quality(info.quality, true)))
            c.kind:SetWidth(col - 50)
            local gain = ns.GainText(ns.UpgradeGain(item[1]))
            c.kind:SetText(gain ~= "" and K.X("good", gain) or info.kind or "")
        end
    end
end }

-- Objeto que pide una misión y quién lo suelta: { kind = "need", id, count, from, open, place }
Kinds.need = {
    h = function(r, w) return math.max(32, K.TextHeight(r.plain, 12, w - 38) + 8) end,
    new = function(f)
        f.hit = CreateFrame("Button", nil, f)
        f.hit:SetAllPoints()
        f.icon = K.ItemIcon(f, 27)
        f.icon:SetPoint("TOPLEFT", 2, 0)
        f.text = K.Text(f, 12)
        f.text:SetPoint("TOPLEFT", 38, -7)
        ItemClicks(f.hit, function() if f.row.open then f.row.open() end end)
    end,
    set = function(f, r)
        local info = ns.ItemInfo(r.id)
        f.hit.itemID = r.id
        f.icon:Set(info.icon, info.quality)
        f.text:SetWidth(f:GetWidth() - 38)
        f.text:SetText(r.text)
    end,
}

-- Botín: { kind = "loot", id, chance, gain, extra, tip, source = función, glow }
Kinds.loot = { h = 46, gap = K.GAP, button = true, new = function(f)
    K.RowSkin(f)
    f.icon = K.ItemIcon(f, 36)
    f.icon:SetPoint("LEFT", 6, 0)
    f.star = ns.FavoriteButton(f)
    f.star:SetPoint("RIGHT", -5, 0)
    f.chance = K.Line1(f, 12, "white")
    f.chance:SetPoint("TOPRIGHT", -31, -8)
    f.gain = K.Line1(f, 11, "good")
    f.gain:SetPoint("BOTTOMRIGHT", -31, 9)
    f.name = K.Line1(f, 13, "white")
    f.name:SetPoint("TOPLEFT", 50, -8)
    f.name:SetPoint("RIGHT", f.chance, "LEFT", -8, 0)
    f.sub = K.Line1(f, 11, "soft")
    f.sub:SetPoint("BOTTOMLEFT", 50, 9)
    f.sub:SetPoint("RIGHT", f.gain, "LEFT", -8, 0)
    ItemClicks(f, function(self) if self.row.source then self.row.source() end end)
end, set = function(f, r)
    local info, stats = ns.ItemInfo(r.id), ns.StatLine(r.id)
    f.itemID, f.tipLine = r.id, r.tip
    f:SetOn(r.glow)
    f.icon:Set(info.icon, info.quality)
    f.name:SetText(info.name or L.LOADING)
    f.name:SetTextColor(K.C(K.Quality(info.quality, true)))
    f.sub:SetText(r.extra and K.X("white", r.extra) .. " · " .. (info.kind or "") or (info.kind or "") .. (stats ~= "" and " · " .. stats or ""))
    f.star:Set(r.id)
    f.chance:SetText(r.chance or "")
    f.gain:SetText(ns.GainText(r.gain))
end }

-- ------------------------------------------
-- Jefes: los botones de la Guía de aventuras
-- ------------------------------------------
-- La cara asoma por el hueco redondo; el dragón de plata rodea a los raros, la moneda lleva el nivel, la llama es de
-- los que se invocan y la X roja de los muertos.
local EJ = "Interface\\EncounterJournal\\UI-EncounterJournalTextures"
local HOLE_X, HOLE = 37, 46 -- centro y tamaño de la cara en el botón de 55 de alto
local DRAGON = "ui-hud-unitframe-target-portraiton-boss-rare-silver"
local BUTTON = { up = { 0.21386719, 0.26757813 }, down = { 0.10253906, 0.15625 }, over = { 0.15820313, 0.21191406 } } -- filas de la hoja del Diario (325x55)

-- El hueco (72 de ancho) no se deforma; el resto se estira
local function BossSkin(f, layer)
    local cap, body = f:CreateTexture(nil, layer), f:CreateTexture(nil, layer)
    cap:SetTexture(EJ)
    body:SetTexture(EJ)
    cap:SetPoint("TOPLEFT")
    cap:SetPoint("BOTTOMLEFT", 0, 2) -- aire entre botones
    cap:SetWidth(72)
    body:SetPoint("TOPLEFT", cap, "TOPRIGHT")
    body:SetPoint("BOTTOMRIGHT", 0, 2)
    local l, r = 0.00195313, 0.63671875
    local cut = l + (r - l) * 72 / 325
    return function(name)
        local t, b = BUTTON[name][1], BUTTON[name][2]
        cap:SetTexCoord(l, cut, t, b)
        body:SetTexCoord(cut, r, t, b)
        local v = name == "up" and 0.66 or 1 -- los no elegidos, más apagados
        body:SetVertexColor(v, v, v)
    end, { cap, body }
end

-- Cara de jefe con todo lo suyo; k: 1 en su botón
function ns.BossFace(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(size, size)
    f.face = f:CreateTexture(nil, "ARTWORK")
    f.face:SetAllPoints()
    if f.face.SetMask then f.face:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask") end
    f.cross = f:CreateTexture(nil, "OVERLAY", nil, 3)
    f.cross:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
    f.cross:SetPoint("CENTER")
    f.cross:SetSize(size * 0.9, size * 0.9)
    function f:Set(boss, killed)
        ns.SetBossPortrait(self.face, boss)
        self.face:SetDesaturated(killed and true or false)
        self.cross:SetShown(killed and true or false)
    end
    return f
end

-- { kind = "boss", d, boss, index, killed, sub, on, open, title, real = "yes" (suelta un Real) o "done" (hoy ya) }
Kinds.boss = { h = 57, gap = 4, button = true, new = function(f)
    f.paint = BossSkin(f, "BACKGROUND")
    local lit, sel = BossSkin(f, "BORDER") -- el elegido, encendido
    lit("over")
    for _, t in ipairs(sel) do t:SetBlendMode("ADD"); t:SetVertexColor(1, 0.8, 0.35) end
    f.sel = sel
    f.arrow = K.Icon(f, "right", 13, 15, "OVERLAY")
    f.arrow:SetPoint("LEFT", f, "RIGHT", 0, 1)
    local over, light = BossSkin(f, "HIGHLIGHT")
    over("over")
    for _, t in ipairs(light) do t:SetBlendMode("ADD") end
    f.face = ns.BossFace(f, HOLE)
    f.face:SetPoint("CENTER", f, "LEFT", HOLE_X, 1)
    -- Encima de las filas de al lado: el dragón y la moneda sobresalen
    local top = CreateFrame("Frame", nil, f)
    top:SetAllPoints()
    top:SetFrameLevel(f:GetFrameLevel() + 8)
    f.dragon = top:CreateTexture(nil, "ARTWORK")
    local info = K.Info(DRAGON)
    if info then
        f.dragon:SetTexture(info.file)
        f.dragon:SetTexCoord(info.rightTexCoord, info.leftTexCoord, info.topTexCoord, info.bottomTexCoord) -- reflejado: abraza la cara por la izquierda
    end
    f.dragon:SetSize(80, 79)
    f.dragon:SetPoint("TOPLEFT", -7, 12)
    f.coin = K.Atlas(top, COIN, 22, 22, "OVERLAY", 1)
    f.coin:SetPoint("CENTER", f, "LEFT", HOLE_X + 16, -14)
    f.level = K.Text(top, 10, "white")
    f.level:SetDrawLayer("OVERLAY", 3)
    f.level:SetPoint("CENTER", f.coin, 0, 0)
    f.flame = ns.CreateSummonFlame(top, 16)
    f.flame:SetPoint("CENTER", f, "LEFT", HOLE_X + 17, 17)
    f.title = K.Line1(f, 14, "gold")
    f.title:SetPoint("TOPLEFT", 72, -13)
    f.sub = K.Line1(f, 11, "soft")
    f.sub:SetPoint("TOPLEFT", 72, -31)
    f.real = f:CreateTexture(nil, "OVERLAY")
    f.real:SetSize(17, 17)
    f.real:SetPoint("RIGHT", -13, 1)
    f.real:SetTexture(ns.REAL_ICON)
    f.real:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f.padAlt = "PAD_KILLED"
    f:SetScript("OnClick", function(self, button)
        local r = self.row
        if button == "RightButton" then
            if not r.d.size and r.boss.kind ~= "trash" and r.boss.kind ~= "recipes" and r.index > 0 then ns.ToggleBossKill(r.d, r.boss); ns.RefreshUI() end
            return
        end
        K.Page()
        r.open(r.index)
    end)
    K.Tip(f, function(self)
        local r = self.row
        if r.d.size or r.index == 0 or r.boss.kind and r.boss.kind ~= "rare" then return end
        return (r.real and (r.real == "done" and L.REAL_BOSS_DONE or L.REAL_BOSS_OPEN):format(ns.RealName(r.boss)) .. "\n" or "") .. L.BOSS_KILL_HINT
    end)
end, set = function(f, r)
    local boss = r.boss
    f.paint(r.on and "down" or "up")
    for _, t in ipairs(f.sel) do t:SetShown(r.on and true or false) end
    f.arrow:SetShown(r.on and true or false)
    f.face:Set(boss, r.killed)
    f.dragon:SetShown(boss.kind == "rare")
    local level = type(boss.level) == "table" and boss.level[1] or boss.level
    local fighter = (boss.kind == nil or boss.kind == "rare") and r.index > 0
    f.coin:SetShown(fighter)
    f.level:SetText(fighter and (level and level ~= 0 and level or "??") or "")
    f.flame:SetShown(boss.summon ~= nil)
    f.real:SetShown(r.real ~= nil)
    f.real:SetDesaturated(r.real == "done")
    f.real:SetAlpha(r.real == "done" and 0.4 or 1)
    local w = f:GetWidth() - 72 - (r.real and 36 or 12)
    f.title:SetWidth(w)
    f.sub:SetWidth(w)
    f.title:SetText(r.title or ns.BossName(boss, r.d))
    K.Ink(f.title, r.on and "white" or r.killed and "Q0" or "gold")
    f.sub:SetText(r.killed and K.X("bad", L.BOSS_KILLED) or r.sub)
end }

-- Nota al pie de una lista con su botón: { kind = "more", text, action = { texto, función } }
Kinds.more = {
    h = function(r, w) r.th = K.TextHeight(r.text, 12, w); return r.th + 50 end,
    new = function(f)
        f.text = K.Text(f, 12, "dim")
        f.text:SetPoint("TOPLEFT", 0, -10)
        f.go = K.Button(f, nil, "", function() f.row.action[2]() end)
    end,
    set = function(f, r)
        f.text:SetWidth(f:GetWidth())
        f.text:SetText(r.text)
        f.go:SetLabel(r.action[1])
        f.go:SetPoint("TOPLEFT", 0, -10 - r.th - 6)
    end,
}

-- Paso de una lista de cosas por hacer: { kind = "todo", n, done, text, run = función al pulsarlo }
Kinds.todo = {
    button = true,
    h = function(r, w) return math.max(28, K.TextHeight(r.text, 12, w - 34) + 13) end,
    new = function(f)
        f.n = K.Text(f, 16, "head")
        f.n:SetPoint("TOPLEFT", 4, 0)
        f.check = K.Icon(f, "check", 19, 18)
        f.check:SetPoint("TOPLEFT", 2, 0)
        f.text = K.Text(f, 12)
        f.text:SetPoint("TOPLEFT", 30, -4)
        f:SetScript("OnEnter", function(self) if self.row.run then self.text:SetTextColor(K.C("link")) end end)
        f:SetScript("OnLeave", function(self) self.text:SetTextColor(K.C(self.row.done and "dim" or "text")) end)
        f:SetScript("OnClick", function(self) if self.row.run then K.Click(); self.row.run() end end)
    end,
    set = function(f, r)
        f.n:SetText(r.done and "" or r.n)
        f.check:SetShown(r.done or false)
        f.text:SetWidth(f:GetWidth() - 34)
        f.text:SetText(r.text)
        f.text:SetTextColor(K.C(r.done and "dim" or "text"))
    end,
}

-- Barra con su texto encima: { kind = "bar", value = 0..1, text, color }
Kinds.bar = { h = 27, new = function(f)
    f.bar = K.Progress(f, 18)
    f.bar:SetPoint("TOPLEFT", 5, -2)
    f.bar:SetPoint("TOPRIGHT", -5, -2)
end, set = function(f, r) f.bar:Set(r.value, r.color, r.text) end }

-- Iconos de objetos en filas; con la marca verde los que tienes: { kind = "icons", items, tips, x, click(id), plain (sin
-- apagar los que no tienes) }
local function IconButton(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.icon = K.ItemIcon(b, size)
    b.icon:SetAllPoints()
    b.check = K.Icon(b.icon, "check", size * 0.6, size * 0.56, "OVERLAY", 3)
    b.check:SetPoint("BOTTOMRIGHT", 3, -2)
    local light = b:CreateTexture(nil, "HIGHLIGHT")
    light:SetAllPoints()
    light:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    light:SetBlendMode("ADD")
    ItemClicks(b, function(self) if self.click then self.click(self.itemID) end end)
    function b:Set(id, owned, tip, click)
        local info = ns.ItemInfo(id)
        self.itemID, self.tipLine, self.click = id, tip, click
        self.icon:Set(info.icon, info.quality)
        self.icon.tex:SetDesaturated(owned == false)
        self.icon.tex:SetAlpha(owned == false and 0.8 or 1)
        self.check:SetShown(owned or false)
    end
    return b
end
ns.IconButton = IconButton
local function IconRow(w, x) return math.max(1, math.floor((w - (x or 0) + 6) / 40)) end
Kinds.icons = { h = function(r, w) return 40 * math.ceil(#r.items / IconRow(w, r.x)) + 2 end, new = function(f) f.made = {} end, set = function(f, r)
    local per = IconRow(f:GetWidth(), r.x)
    for i = 1, math.max(#r.items, #f.made) do
        local b = f.made[i]
        if not b then b = IconButton(f, 34); f.made[i] = b end
        b:SetShown(r.items[i] ~= nil)
        if r.items[i] then
            b:SetPoint("TOPLEFT", (r.x or 0) + (i - 1) % per * 40, -40 * math.floor((i - 1) / per))
            local mine = ns.HasTierPiece(r.items[i])
            b:Set(r.items[i], mine or (not r.plain and false or nil), r.tips and r.tips[i], r.click)
        end
    end
end }

-- Un conjunto: nombre, cuántas piezas tienes, sus piezas (con la ficha que da cada una) y "Probar"
-- { kind = "set", title, sub, items = { id }, tokens = { id }, tips = { texto }, click(id), owned(id), action = { texto, función } }
-- En una hoja estrecha, las piezas van debajo del nombre. Con lead es un solo objeto: su icono delante y el nombre en grande
local function Stacked(w) return w < 600 end
Kinds.set = {
    h = function(r, w) return (Stacked(w) and 92 or 58) + (r.tokens and 26 or 0) end, gap = K.GAP,
    new = function(f)
        K.Plate(f)
        f.made, f.tokens = {}, {}
        f.title = K.Text(f, 13, "gold")
        f.sub = K.Line1(f, 11, "soft")
        f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
        f.try = K.Button(f, nil, "", function()
            if f.row.action then return f.row.action[2]() end
            ns.TryOnItems(f.row.items, f.row.title)
        end)
        K.Hook(f.try, "OnEnter", function(self) ns.ShowTryOnPreview(self, f.row.items, f.row.title) end)
        K.Hook(f.try, "OnLeave", function() ns.HideTryOnPreview() end)
    end,
    set = function(f, r)
        local owned, stacked = 0, Stacked(f:GetWidth())
        local x, y = (stacked or r.lead) and 10 or 262, stacked and -48 or -11
        for i = 1, math.max(#r.items, #f.made) do
            local b, id = f.made[i], r.items[i]
            if not b then b = IconButton(f, 36); f.made[i] = b end
            b:SetShown(id ~= nil)
            if id then
                local mine = (r.owned or ns.HasTierPiece)(id)
                if mine then owned = owned + 1 end
                b:SetPoint("TOPLEFT", x + (i - 1) * 42, y)
                b:Set(id, mine, r.tips and r.tips[i] or ns.ItemSourceLine(id), r.click or function(item) if not ns.OpenItemSource(item) then ns.Print(L.TIER_NO_SOURCE) end end)
            end
            local token, t = r.tokens and r.tokens[i], f.tokens[i]
            if token and not t then t = IconButton(f, 22); f.tokens[i] = t end
            if t then t:SetShown(token ~= nil) end
            if token then
                t:SetPoint("TOP", b, "BOTTOM", 0, -5)
                t:Set(token, ns.HasTierPiece(token), nil, ns.OpenTokenQuest(token) or function(item) if not ns.OpenItemSource(item) then ns.Print(L.RAIDTIER_TOKEN_UNSEEN) end end)
            end
        end
        f.try:SetLabel(r.action and r.action[1] or L.TRYON)
        f.try:SetPoint("TOPRIGHT", -10, stacked and -9 or -15)
        local width = (stacked or r.lead) and f:GetWidth() - f.try:GetWidth() - 78 or 244
        f.title:SetFontObject(K.Font("body", r.lead and 17 or 13))
        f.title:SetJustifyH("LEFT")
        f.title:SetTextColor(K.C(r.lead and K.Quality(5, true) or "gold"))
        f.title:SetPoint("TOPLEFT", r.lead and 56 or 12, -10)
        f.title:SetWidth(width)
        f.title:SetMaxLines(1)
        f.sub:SetWidth(width)
        f.title:SetText(r.title)
        -- Cuántas tienes va delante: si no cabe todo, que se corte el sitio
        f.sub:SetText((r.lead and "" or L.N_OF_M:format(owned, #r.items) .. (r.sub and " · " or "")) .. (r.sub or ""))
        f.sub:SetTextColor(K.C(owned == #r.items and not r.lead and "good" or "soft"))
    end,
}

-- Objeto, montura, facción, partida...: icono, nombre, una línea debajo y, a la derecha, un visto o una estrella
-- { kind = "thing", icon (o atlas, o art = mazmorra), coords, quality, title, sub (texto o función), done, star, off, on, open }
Kinds.thing = { h = 42, gap = K.GAP, button = true, new = function(f)
    K.RowSkin(f)
    f.icon = K.ItemIcon(f, 32)
    f.icon:SetPoint("LEFT", 6, 0)
    f.title = K.Line1(f, 13, "gold")
    f.title:SetPoint("TOPLEFT", 46, -7)
    f.sub = K.Line1(f, 11, "soft")
    f.sub:SetPoint("TOPLEFT", 46, -24)
    f.mark = K.Icon(f, "check", 19, 18)
    f.mark:SetPoint("RIGHT", -10, 0)
    f:SetScript("OnClick", function(self)
        if self.row.itemID and IsModifiedClick() then return ns.ItemModifiedClick(select(2, C_Item.GetItemInfo(self.row.itemID))) end
        K.Click()
        self.row.open()
    end)
end, set = function(f, r)
    f:SetOn(r.on)
    local w = f:GetWidth() - 46 - ((r.done or r.star) and 34 or 10)
    f.title:SetWidth(w)
    f.sub:SetWidth(w)
    f.icon:Set(r.icon, r.quality)
    if r.atlas then f.icon.tex:SetAtlas(r.atlas) end
    if r.art then K.SetArt(f.icon.tex, r.art, 32, 32) end
    if r.coords then f.icon.tex:SetTexCoord(unpack(r.coords)) end
    f.icon.tex:SetDesaturated(r.off or false)
    f.title:SetText(r.title)
    if r.quality and r.quality > 1 and not r.on then f.title:SetTextColor(K.C(K.Quality(r.quality, true))) else K.Ink(f.title, r.on and "white" or "gold") end
    f.sub:SetText(type(r.sub) == "function" and r.sub() or r.sub or "")
    f.mark:SetShown(r.done or r.star or false)
    K.SetIcon(f.mark, r.done and "check" or "star_on")
end }

-- El libro con una lista a la izquierda y su hoja a la derecha
function K.Split(f, kinds)
    local left, right = K.Book(f)
    local list, sheet = K.List(left, kinds), K.List(right, kinds)
    list:SetPoint("TOPLEFT", 4, -4)
    list:SetPoint("BOTTOMRIGHT", 0, 4)
    sheet:SetPoint("TOPLEFT", 0, -4)
    sheet:SetPoint("BOTTOMRIGHT", -2, 4)
    return list, sheet, left, right
end
