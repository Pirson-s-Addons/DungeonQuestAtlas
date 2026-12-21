local _, ns = ...
local L = ns.L
local unpack = unpack or table.unpack

-- ==========================================
-- MISIONES
-- ==========================================
-- Pagina izquierda: las misiones de la mazmorra como botones del Diario, con
-- "(2/5)" si son de una cadena. Pagina derecha: la hoja de la mision como la
-- del juego, de un vistazo: titulo y estado, la cadena, los objetivos, las
-- donde empieza y termina, las recompensas (como la ventana de misiones del
-- juego) y la descripcion.

local UNVERIFIED = "Interface\\RaidFrame\\ReadyCheck-Waiting"
local FACTION_NAME = { Alliance = "FACTION_ALLIANCE", Horde = "FACTION_HORDE", Both = "FACTION_ALL" }
local SEP = "  ·  "
local HEX = ns.PAPER_HEX -- colores sobre papel, segun el tema (UI/Theme.lua)
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local LEGEND_H = 40 -- dos lineas de leyenda en las paginas estrechas

local function Icon(path, size)
    return ("|T%s:%d|t"):format(path, size or 14)
end

-- Paso de la mision en su cadena: 2, 5 (nil si no es de una cadena conocida)
-- Paso de una mision en su cadena y cuantos hay, sin contar las previas opcionales (breadcrumb)
local function ChainStep(q, id)
    local steps = ns.RequiredSteps(q.chain)
    for i, stepID in ipairs(steps) do
        if stepID == id and #steps > 1 then return i, #steps end
    end
end
local CRUMB = "|TInterface\\Icons\\INV_Misc_Food_11:14:14|t" -- pan: mision previa opcional

-- "Completada", "Bloqueada: requiere nivel 14"... en el color del estado
local function StatusText(status, reason, where)
    return ns.STATUS_COLOR[status][where] .. L["STATUS_" .. status] .. (reason and (": " .. reason) or "") .. "|r"
end

-- Tooltip de una fila: titulo, estado, nivel, faccion y que hace el clic
local function QuestTooltip(row)
    local id = row.questID
    local q = ns.Quests[id] or {}
    local status, reason = ns.QuestStatus(id)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(ns.QuestTitle(id), 1, 0.82, 0)
    GameTooltip:AddLine(ns.StatusMarkup(status, 16) .. " " .. StatusText(status, reason, "light"))
    local level = ns.QuestLevel(q, id)
    if level then GameTooltip:AddLine(L.LEVEL .. " " .. level, 1, 1, 1) end
    if q.minLevel then GameTooltip:AddLine(L.REQUIRES_LEVEL:format(q.minLevel), 1, 1, 1) end
    if ns.FACTION_ATLAS[q.faction or ""] then
        GameTooltip:AddLine(ns.FactionMarkup(q.faction) .. " " .. L[FACTION_NAME[q.faction]], 1, 1, 1)
    end
    if q.classes then GameTooltip:AddLine(L.CLASS_ONLY:format(ns.ClassNames(q, true)), 1, 1, 1) end
    local where, whereName = ns.QuestWhere(id, 14, row.context)
    if where then GameTooltip:AddLine(where .. " " .. whereName, 1, 1, 1) end
    -- En la lista de su mazmorra: donde se coge y si se entrega dentro
    if row.context then
        local kind, name = ns.QuestPickup(id, row.context)
        if kind then
            GameTooltip:AddLine((kind == "inside" and L.PICKUP_INSIDE or L.PICKUP_OUTSIDE):format(name), 1, 1, 1)
        end
        if ns.QuestEndsInside(id) then
            GameTooltip:AddLine(L.TURNIN_INSIDE:format(ns.DungeonName(row.context)), 1, 1, 1)
        end
    end
    local step, total = ChainStep(q, id)
    if step then GameTooltip:AddLine(L.CHAIN:format(step, total), 0.78, 0.72, 0.6) end
    if not ns.IsVerified(id) then GameTooltip:AddLine(Icon(UNVERIFIED, 12) .. " " .. L.UNVERIFIED, 0.6, 0.6, 0.6, true) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.CLICK_DETAILS, 0.5, 0.8, 1)
    GameTooltip:Show()
end

-- ------------------------------------------
-- Lista (pagina izquierda)
-- ------------------------------------------

-- Filas compactas de dos lineas sobre el papel: caja oscura con el icono de
-- estado del juego, el titulo y debajo "Requiere nivel 13 · Cadena 2/5"; a la
-- derecha la faccion, la clase y el nivel. Las de una cadena llevan una franja
-- azul a la izquierda. Las hechas, en verde suave (legibles, no transparentes).
local ROW_H = 44
local STEP_H, STEP_INDENT = 20, 26 -- pasos de cadena desplegados bajo la elegida
local CHAIN_COLOR = { 0.4, 0.72, 1 }
local CHAIN_HEX = "|cff66b8ff"
local TITLE_COLOR = {
    COMPLETED = { 0.55, 0.85, 0.55 },
    BLOCKED = { 0.85, 0.55, 0.5 },
}

local function CreateQuestList(parent, onSelect)
    local selected
    local context -- la mazmorra que se esta viendo: en su lista no se marca la mazmorra

    local function Setup(row)
        row.bg = row:CreateTexture(nil, "BACKGROUND")
        row.bg:SetPoint("TOPLEFT", 0, -1)
        row.bg:SetPoint("BOTTOMRIGHT", 0, 1)
        row.glow = row:CreateTexture(nil, "BORDER") -- la elegida: brillo dorado
        row.glow:SetAllPoints(row.bg)
        row.glow:SetTexture("Interface\\QuestFrame\\UI-QuestLogTitleHighlight")
        row.glow:SetBlendMode("ADD")
        row.glow:SetVertexColor(1, 0.75, 0.2, 0.55)
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints(row.bg)
        hl:SetColorTexture(1, 1, 1, 0.08)
        row.chainBar = row:CreateTexture(nil, "ARTWORK")
        row.chainBar:SetPoint("TOPLEFT", row.bg)
        row.chainBar:SetPoint("BOTTOMLEFT", row.bg)
        row.chainBar:SetWidth(4)
        row.chainBar:SetColorTexture(CHAIN_COLOR[1], CHAIN_COLOR[2], CHAIN_COLOR[3], 1)
        row.status = row:CreateTexture(nil, "ARTWORK")
        row.status:SetSize(24, 24)
        row.status:SetPoint("LEFT", 10, 0)
        row.level = row:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
        row.level:SetPoint("RIGHT", -10, 0)
        row.faction = row:CreateTexture(nil, "ARTWORK")
        row.faction:SetSize(18, 18)
        row.faction:SetPoint("RIGHT", row.level, "LEFT", -6, 0)
        -- Donde se coge (solo en la lista de su mazmorra): dentro, en una capital o fuera.
        -- Todos redondos y del mismo tamano: los iconos, recortados en circulo sobre un aro
        -- bronce (row.pickup, que tambien sirve de ancla); el portal de mazmorra (atlas, ya
        -- redondo y con margen), mas grande y sin aro.
        row.pickup = row:CreateTexture(nil, "ARTWORK")
        row.pickup:SetSize(20, 20)
        row.pickup:SetPoint("RIGHT", row.faction, "LEFT", -4, 0)
        row.pickup:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        row.pickup:SetVertexColor(0.62, 0.48, 0.26)
        row.pickupIcon = row:CreateTexture(nil, "ARTWORK", nil, 1)
        row.pickupIcon:SetSize(16, 16)
        row.pickupIcon:SetPoint("CENTER", row.pickup)
        local mask = row:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(row.pickupIcon)
        row.pickupIcon:AddMaskTexture(mask)
        row.pickupAtlas = row:CreateTexture(nil, "ARTWORK", nil, 1)
        row.pickupAtlas:SetSize(28, 28)
        row.pickupAtlas:SetPoint("CENTER", row.pickup)
        -- Mision de clase: el circulo de su clase (el del marco de objetivo)
        row.class = row:CreateTexture(nil, "ARTWORK")
        row.class:SetSize(18, 18)
        row.class:SetPoint("RIGHT", row.pickup, "LEFT", -2, 0)
        row.class:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
        row.label = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
        row.label:SetPoint("TOPLEFT", 42, -7)
        row.label:SetPoint("RIGHT", row.class, "LEFT", -4, 0)
        row.label:SetJustifyH("LEFT")
        row.label:SetWordWrap(false)
        row.info = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.info:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -4)
        row.info:SetPoint("RIGHT", row.label, "RIGHT")
        row.info:SetJustifyH("LEFT")
        row.info:SetWordWrap(false)
        row.info:SetTextColor(0.78, 0.74, 0.66)
        -- Paso anterior de la cadena (desplegado bajo la elegida): mas bajo y sangrado,
        -- en una caja oscura con la franja azul; "1. <icono> Titulo" en claro
        row.stepBg = row:CreateTexture(nil, "BACKGROUND")
        row.stepBg:SetPoint("TOPLEFT", STEP_INDENT, 0)
        row.stepBg:SetPoint("BOTTOMRIGHT", -6, 0)
        row.stepBar = row:CreateTexture(nil, "ARTWORK")
        row.stepBar:SetPoint("TOPLEFT", row.stepBg)
        row.stepBar:SetPoint("BOTTOMLEFT", row.stepBg)
        row.stepBar:SetWidth(2)
        row.stepBar:SetColorTexture(CHAIN_COLOR[1], CHAIN_COLOR[2], CHAIN_COLOR[3], 0.8)
        row.step = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        row.step:SetPoint("LEFT", row.stepBg, "LEFT", 10, 0)
        row.step:SetPoint("RIGHT", row.stepBg, "RIGHT", -6, 0)
        row.step:SetJustifyH("LEFT")
        row.step:SetWordWrap(false)
        row:SetScript("OnClick", function(self)
            if ns.LinkQuestOnModifiedClick(self.questID) then return end
            if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_QUEST_LIST_SELECT) end
            onSelect(self.questID)
        end)
        row:SetScript("OnEnter", QuestTooltip)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end

    -- Las regiones de una fila de mision o de un paso (las filas se reutilizan)
    local QUEST_REGIONS = { "bg", "glow", "chainBar", "status", "level", "faction", "pickup", "pickupIcon", "pickupAtlas", "class", "label", "info" }
    local function ShowAs(row, isStep)
        for _, key in ipairs(QUEST_REGIONS) do row[key]:SetShown(not isStep) end
        row.stepBg:SetShown(isStep)
        row.stepBar:SetShown(isStep)
        row.step:SetShown(isStep)
    end

    local function Update(row, item)
        local id = item.id
        local q = ns.Quests[id] or {}
        local status = ns.QuestStatus(id)
        local isSelected = id == selected
        row.questID = id
        row.context = not item.step and context or false
        ShowAs(row, item.step ~= nil)
        -- Mazmorra o capital donde se hace (los pasos de una cadena, aunque sean de esta mazmorra)
        local where = ns.QuestWhere(id, item.step and 12 or 16, row.context)
        where = where and (where .. " ") or ""
        if item.step then
            row.stepBg:SetColorTexture(0.06, 0.04, 0.02, isSelected and 0.95 or 0.82)
            local color = isSelected and "|cffffffff" or (status == ns.STATUS_COMPLETED and "|cff8cd98c" or "|cffd9c9a8")
            local mark = item.crumb and (CRUMB .. " ") or ("|cff9a8a70%d.|r "):format(item.step)
            local opt = item.crumb and (" |cff9a8a70(" .. L.BREADCRUMB_TAG .. ")|r") or ""
            row.step:SetText(("%s%s %s%s%s|r%s"):format(mark, ns.StatusMarkup(status, 12), where,
                color, ns.QuestTitle(id), opt))
            return
        end
        row.bg:SetColorTexture(0.1, 0.07, 0.04, isSelected and 0.95 or 0.78)
        row.glow:SetShown(isSelected)
        ns.SetStatusIcon(row.status, status, q.repeatable)
        local faction = ns.FACTION_ATLAS[q.faction or ""]
        if faction then row.faction:SetAtlas(faction) end
        row.faction:SetShown(faction ~= nil)
        local kind, _, cityIcon = nil, nil, nil
        if row.context then kind, _, cityIcon = ns.QuestPickup(id, row.context) end
        local atlas = kind == "inside" and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("dungeon")
        if atlas then
            row.pickupAtlas:SetAtlas("dungeon")
        elseif kind then
            row.pickupIcon:SetTexture(cityIcon or (kind == "inside" and "Interface\\Icons\\Spell_Nature_AstralRecal")
                or "Interface\\Icons\\INV_Misc_Map_01")
            row.pickupIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- sin el borde del icono
        end
        row.pickupAtlas:SetShown(atlas and true or false)
        row.pickup:SetShown(kind ~= nil and not atlas)
        row.pickupIcon:SetShown(kind ~= nil and not atlas)
        local coords = q.classes and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[q.classes[1]]
        if coords then row.class:SetTexCoord(unpack(coords)) end
        row.class:SetShown(coords ~= nil)
        row.label:SetText(where .. ns.QuestTitle(id))
        local color = TITLE_COLOR[status]
        if color then row.label:SetTextColor(unpack(color)) else row.label:SetTextColor(1, 0.82, 0) end
        -- Segunda linea: nivel minimo y, si es de una cadena, su paso en azul
        local info = {}
        if q.minLevel then info[#info + 1] = L.REQUIRES_LEVEL:format(q.minLevel) end
        local step, total = ChainStep(q, id)
        if step then
            info[#info + 1] = CHAIN_HEX .. L.CHAIN_SHORT:format(step, total) .. "|r"
        elseif q.chain == true then
            info[#info + 1] = CHAIN_HEX .. L.CHAIN_PART .. "|r"
        end
        -- Cadena hecha hasta aqui y la mision sin coger: brilla en dorado y dice "Recogela"
        local ready = ns.db.pickupGlow and status == ns.STATUS_AVAILABLE and step and step > 1
        local required = ns.RequiredSteps(q.chain)
        for i = 1, ready and step - 1 or 0 do
            if not ns.IsQuestDone(required[i]) then ready = false break end
        end
        if ready then info[#info + 1] = "|cffffd100" .. L.PICK_IT_UP .. "|r" end
        row.glow:SetShown(isSelected or ready)
        row.info:SetText(table.concat(info, SEP))
        row.chainBar:SetShown(step ~= nil or q.chain == true)
        local level = ns.QuestLevel(q, id)
        row.level:SetText(level and ("|c%s%d|r"):format(ns.LevelColor(level, level, UnitLevel("player")), level) or "?")
    end

    -- La mision desplegada: la elegida o, si se eligio uno de sus pasos, la de antes
    local expanded
    -- Todos los pasos de la cadena de esa mision, en orden (vacio si no es de una cadena)
    local function ChainOf(id)
        local q = ns.Quests[id] or {}
        return type(q.chain) == "table" and #q.chain > 1 and q.chain or {}
    end

    local list = ns.CreateScrollList(parent, ROW_H, Setup, Update)
    return {
        -- El ScrollBox guarda tablas, no numeros sueltos. Bajo cualquier mision de cadena
        -- elegida, su cadena entera numerada, con su estado; clic en un paso, su hoja y la
        -- lista sigue desplegada
        Refresh = function(_, ids, questID, dungeon)
            selected = questID
            context = dungeon
            if tContains(ids, questID) and #ChainOf(questID) > 0 then
                expanded = questID
            elseif not (expanded and tContains(ChainOf(expanded), questID)) then
                expanded = nil
            end
            local items = {}
            for _, id in ipairs(ids) do
                items[#items + 1] = { id = id }
                -- Si la lista ya trae todos los pasos, no se despliega (seria repetirlos)
                local missing = false
                if id == expanded then
                    for _, stepID in ipairs(ChainOf(id)) do
                        if not tContains(ids, stepID) then missing = true break end
                    end
                end
                if missing then
                    -- Las previas opcionales, sin numero (se pueden saltar)
                    local n = 0
                    for _, stepID in ipairs(ChainOf(id)) do
                        local crumb = ns.IsBreadcrumb(stepID)
                        if not crumb then n = n + 1 end
                        items[#items + 1] = { id = stepID, step = n, crumb = crumb, height = STEP_H }
                    end
                end
            end
            list:SetItems(items)
            return items
        end,
    }
end

-- ------------------------------------------
-- Detalle (pagina derecha)
-- ------------------------------------------
-- Bloques uno debajo de otro; los ocultos no ocupan sitio. Los de una seccion
-- llevan block.section y se ocultan con su cabecera.

local function CreateDetail(parent)
    local scroll = ns.CreateScrollFrame(parent)
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", -18, 0)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)

    local blocks = {}
    local function Add(block, gap)
        block.gap = gap or 6
        blocks[#blocks + 1] = block
        return block
    end
    local function Text(font, gap, color)
        local fs = ns.PaperText(content, font, color)
        fs:SetSpacing(2)
        return Add(fs, gap)
    end
    local function Section(text)
        return Add(ns.CreatePaperHeader(content, text), 14)
    end

    local detail = { questID = nil }
    local title = Text("GameFontNormal", 0)
    ns.SetPaperTitleFont(title, 18)
    local meta = Text("GameFontBlack", 6)
    -- El estado en una placa oscura con su color claro (dorado, verde, rojo): sobre
    -- el papel ningun color de estado se lee bien
    local statusRow = Add(CreateFrame("Frame", nil, content), 6)
    statusRow:SetHeight(26)
    local statusBadge = ns.CreateDarkBox(statusRow, 10)
    statusBadge:SetPoint("TOPLEFT")
    statusBadge:SetHeight(26)
    local statusLine = statusBadge:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    statusLine:SetPoint("LEFT", 6, 0)
    local unverified = Text("GameFontBlack", 4, ns.INK_LIGHT)
    local shareInfo = Text("GameFontBlack", 4, ns.INK_LIGHT) -- se puede compartir o no, aunque no la lleves
    local requires = Text("GameFontNormal", 6) -- "Antes: <paso anterior>", si aun no esta hecho
    local questWarn = Text("GameFontNormal", 6) -- q.warn: un aviso propio de esa mision
    local repLine = Text("GameFontNormal", 6) -- q.rep: reputacion que pide para cogerla

    -- Cadena: un boton por paso, reutilizados. Cada paso abre su hoja.
    local chainHeader = Section(L.CHAIN)
    local chain = Add(CreateFrame("Frame", nil, content))
    local chainBg = chain:CreateTexture(nil, "BACKGROUND")
    chainBg:SetPoint("TOPLEFT", -4, 2)
    chainBg:SetPoint("BOTTOMRIGHT", 4, -2)
    chainBg:SetColorTexture(0.2, 0.35, 0.55, 0.14)
    local links = {}
    local function Link(i)
        if not links[i] then
            local b = CreateFrame("Button", nil, chain)
            b:SetHeight(20)
            b:SetPoint("TOPLEFT", 0, -20 * (i - 1))
            b:SetPoint("RIGHT")
            b:SetNormalFontObject("QuestFont")
            b:SetText(" ") -- crea el FontString para alinearlo a la izquierda
            b:GetFontString():ClearAllPoints()
            b:GetFontString():SetPoint("LEFT", 2, 0)
            b:GetFontString():SetShadowOffset(0, 0)
            local hl = b:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(ns.INK[1], ns.INK[2], ns.INK[3], 0.12)
            -- El paso en el que vas late en dorado unos segundos al abrir la hoja
            b.pulse = b:CreateTexture(nil, "BACKGROUND")
            b.pulse:SetAllPoints()
            b.pulse:SetColorTexture(1, 0.8, 0.2, 0.35)
            b.pulse:SetBlendMode("ADD")
            b.pulse:Hide()
            b.pulseAnim = b.pulse:CreateAnimationGroup()
            b.pulseAnim:SetLooping("BOUNCE")
            local fade = b.pulseAnim:CreateAnimation("Alpha")
            fade:SetFromAlpha(1)
            fade:SetToAlpha(0.2)
            fade:SetDuration(0.5)
            -- Cualquier paso abre su hoja, tambien los de fuera de la mazmorra
            -- (Data/Quests.lua los trae con su inicio y final para marcarlos)
            b:SetScript("OnClick", function(self)
                -- detail.onStep: quien monta la hoja decide (el requisito de acceso la abre ahi mismo)
                if not ns.LinkQuestOnModifiedClick(self.questID) then (detail.onStep or ns.ShowQuest)(self.questID) end
            end)
            links[i] = b
        end
        return links[i]
    end
    local chainNote = Text("GameFontBlack", 4)

    local objHeader = Section(L.OBJECTIVES)
    local obj = Text("QuestFont")
    obj.section = objHeader

    -- Objetos que pide (q.need), en tarjetas: los que tienen sitio conocido
    -- (ns.ItemPlaces) llevan un marcador del mapa y, con un clic, se marcan
    local needHeader = Section(L.NEEDS)
    local needBlock = Add(CreateFrame("Frame", nil, content))
    needBlock.section = needHeader
    local needCards = {}
    local function FillNeed(q)
        local list = {}
        for _, n in ipairs(q.need or {}) do list[#list + 1] = n end
        for _, start in ipairs(q.starts or {}) do
            local item = tonumber(tostring(start):match("^item:(%d+)"))
            if item and ns.BossDrop(item) then list[#list + 1] = { item, 1 } end
        end
        local half = (ns.Width(needBlock, 330) - 6) / 2
        for i, n in ipairs(list) do
            local card = needCards[i]
            if not card then
                card = ns.CreatePlaceCard(needBlock)
                needCards[i] = card
            end
            card:ClearAllPoints()
            card:SetWidth(half)
            card:SetPoint("TOPLEFT", ((i - 1) % 2) * (half + 6), -math.floor((i - 1) / 2) * (ns.REWARD_CARD_HEIGHT + 6))
            ns.SetPlaceCard(card, n[1], n[2])
            card:Show()
        end
        for i = #list + 1, #needCards do needCards[i]:Hide() end
        needBlock:SetHeight(math.max(1, math.ceil(#list / 2) * (ns.REWARD_CARD_HEIGHT + 6)))
        needBlock:SetShown(#list > 0)
        needHeader:SetShown(#list > 0)
    end

    -- Objeto proporcionado (q.provided): lo que da la mision al cogerla (la llave
    -- de las cloacas de Dalaran), en la tarjeta de las recompensas
    local providedHeader = Section(L.PROVIDED)
    local provided = Add(CreateFrame("Frame", nil, content))
    provided.section = providedHeader
    local providedCards = {}
    local function FillProvided(q)
        local list = q.provided or {}
        local half = (ns.Width(provided, 330) - 6) / 2
        for i, itemID in ipairs(list) do
            local card = providedCards[i] or ns.CreateRewardCard(provided)
            providedCards[i] = card
            card:ClearAllPoints()
            card:SetWidth(half)
            card:SetPoint("TOPLEFT", ((i - 1) % 2) * (half + 6), -math.floor((i - 1) / 2) * (ns.REWARD_CARD_HEIGHT + 6))
            ns.SetRewardCard(card, itemID)
            card:Show()
        end
        for i = #list + 1, #providedCards do providedCards[i]:Hide() end
        provided:SetHeight(math.max(1, math.ceil(#list / 2) * (ns.REWARD_CARD_HEIGHT + 6)))
        provided:SetShown(#list > 0)
        providedHeader:SetShown(#list > 0)
    end

    -- Donde ---------------------------------------------------------------
    Section(L.WHERE)
    local starts = Text("QuestFont")
    local ends = Text("QuestFont", 4)
    -- Botones en filas de dos (cuatro en una no caben: "Marcar inicio" se salia)
    local PER_ROW, BUTTON_H, GAP = 2, 24, 4
    local buttons = Add(CreateFrame("Frame", nil, content), 10)
    buttons:SetHeight(BUTTON_H)
    local row = {}
    local function Button(text, tooltip, icon, onClick)
        local b = CreateFrame("Button", nil, buttons, "UIPanelButtonTemplate")
        b:SetHeight(24)
        b:SetText(text)
        ns.SetButtonIcon(b, icon)
        b:SetScript("OnClick", onClick)
        ns.AddTooltip(b, tooltip)
        row[#row + 1] = b
        return b
    end
    -- Los pasos de cadena de fuera no estan en la lista de la mazmorra: su PNJ
    -- sin coordenadas no esta dentro, asi que no se marca la entrada
    local function Dungeon()
        local d = detail.dungeon
        return d and tContains(d.quests, detail.questID) and d or nil
    end
    -- El primero con coordenadas; sin ninguno, MarkPlace marca la entrada
    local function Mark(which)
        local list = ns.QuestPlaces(detail.questID, which)
        local place = list[1]
        for _, p in ipairs(list) do
            if p.mapID then place = p break end
        end
        local kind = which == "starts" and "start" or "end"
        -- Dentro de la mazmorra y con su sitio en el plano: el plano, no la entrada
        if Dungeon() and (not place or not place.mapID or place.inside)
            and ns.ShowQuestOnDungeonMap(Dungeon(), detail.questID, kind) then return end
        local mode, point = ns.MarkPlace(place, place and ns.PlaceName(place) or ns.QuestTitle(detail.questID),
            Dungeon(), kind, detail.questID)
        -- Y el mapa abierto donde esta el pin
        if mode and point then ns.OpenMapAt(point.mapID) end
    end
    local markStart = Button(L.MARK_START, L.MARK_START_TOOLTIP, "Interface\\GossipFrame\\AvailableQuestIcon", function() Mark("starts") end)
    local markEnd = Button(L.MARK_END, L.MARK_END_TOOLTIP, "Interface\\GossipFrame\\ActiveQuestIcon", function() Mark("ends") end)
    Button(L.WOWHEAD, L.WOWHEAD_TOOLTIP, "Interface\\Icons\\INV_Misc_Note_01", function()
        ns.ShowCopyDialog(ns.QuestTitle(detail.questID), ns.WowheadURL(detail.questID))
    end)
    -- Compartir con el grupo, como el boton del registro de misiones del juego:
    -- hace falta llevarla, que se pueda compartir y estar en grupo
    local share = Button(L.SHARE, L.SHARE_TOOLTIP, "Interface\\Icons\\INV_Letter_15", function()
        local index = C_QuestLog.GetLogIndexForQuestID(detail.questID)
        if index and QuestLogPushQuest then
            QuestLogPushQuest(index)
            if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_QUEST_LOG_OPEN) end
        end
    end)
    share:SetMotionScriptsWhileDisabled(true) -- el tooltip explica por que esta apagado

    -- Recompensas: como la ventana de misiones del juego, una seccion mas del
    -- papel; tarjetas en dos columnas (objetos, XP y dinero)
    local rewardHeader = Section(L.REWARDS)
    local rewards = Add(CreateFrame("Frame", nil, content))
    rewards.section = rewardHeader
    local PAD, ROW = 0, ns.REWARD_CARD_HEIGHT + 6
    local labels, cards = {}, {}
    local function Label(i)
        if not labels[i] then
            labels[i] = ns.PaperText(rewards, "GameFontBlack")
        end
        return labels[i]
    end
    local function Card(i)
        cards[i] = cards[i] or ns.CreateRewardCard(rewards)
        return cards[i]
    end

    local function FillRewards(q, id)
        local y, nLabel, nCard, col = -2, 0, 0, 0
        local function EndRow()
            if col == 1 then y = y - ROW end
            col = 0
        end
        local function Line(text)
            EndRow()
            nLabel = nLabel + 1
            local fs = Label(nLabel)
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", PAD, y)
            fs:SetText(text)
            fs:Show()
            y = y - 18
        end
        -- Dos por fila: la de la izquierda hasta el centro, la de la derecha desde el
        local function Put(itemID, count, icon, text)
            nCard = nCard + 1
            local card = Card(nCard)
            local half = (ns.Width(rewards, 330) - 6) / 2
            card:ClearAllPoints()
            card:SetWidth(half)
            card:SetPoint("TOPLEFT", PAD + col * (half + 6), y)
            ns.SetRewardCard(card, itemID, count, icon, text)
            card:Show()
            col = col + 1
            if col == 2 then y = y - ROW; col = 0 end
        end
        local mine = DungeonQuestAtlasCollectorDB.quests[id]
        local choice = q.choice or (mine and mine.rewards) or {}
        if #choice > 1 then Line(L.CHOOSE_ONE) end
        for _, itemID in ipairs(choice) do Put(itemID, q.counts and q.counts[itemID]) end
        local xp, money = ns.QuestXP(q, id), ns.QuestMoney(q, id)
        local given = q.rewards or {}
        local extras = #given + (q.repGain and 1 or 0) + (q.rewardSpell and 1 or 0) + ((xp and xp > 0) and 1 or 0) + ((money and money > 0 and GetCoinTextureString) and 1 or 0)
        if extras > 0 and #choice > 0 then Line(L.ALSO_RECEIVE) end
        for _, itemID in ipairs(given) do Put(itemID, q.counts and q.counts[itemID]) end
        -- q.rewardSpell: hechizo que ensena (la montura de clase); nombre e icono, los del juego
        local spell = q.rewardSpell and C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(q.rewardSpell)
        if spell then Put(nil, nil, C_Spell.GetSpellTexture(q.rewardSpell), spell) end
        if xp and xp > 0 then
            Put(nil, nil, "Interface\\Icons\\XP_Icon", L.XP:format(BreakUpLargeNumbers and BreakUpLargeNumbers(xp) or xp))
        end
        if money and money > 0 and GetCoinTextureString then
            Put(nil, nil, "Interface\\Icons\\INV_Misc_Coin_01", GetCoinTextureString(money))
        end
        -- q.repGain = { factionID, puntos }: reputacion (nombre de la faccion, el del juego)
        local gain = q.repGain
        if gain then
            local data = C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(gain[1])
            local name = data and data.name or ns.FactionName and ns.FactionName(gain[1]) or "?"
            Put(nil, nil, "Interface\\Icons\\Achievement_Reputation_01", L.REP_GAIN:format(
                BreakUpLargeNumbers and BreakUpLargeNumbers(gain[2]) or gain[2], name))
        end
        EndRow()
        for i = nLabel + 1, #labels do labels[i]:Hide() end
        for i = nCard + 1, #cards do cards[i]:Hide() end
        rewards:SetHeight(math.max(1, -y))
        return nCard > 0
    end

    local descHeader = Section(L.DESCRIPTION)
    local desc = Text("QuestFont")
    desc.section = descHeader

    -- El juego parte el texto en lineas al pintar: justo despues de SetWidth,
    -- GetStringHeight puede dar aun una sola linea y el final no se alcanza con
    -- la rueda. Por eso se vuelve a medir en el siguiente frame, ya pintado.
    local Layout
    local function Relayout() Layout(true) end
    function Layout(again)
        local width = math.max(100, ns.Width(scroll, 110) - 10)
        content:SetWidth(width)
        rewards:SetWidth(width)
        if detail.questID and rewards:IsShown() then FillRewards(ns.Quests[detail.questID] or {}, detail.questID) end
        provided:SetWidth(width)
        if detail.questID and provided:IsShown() then FillProvided(ns.Quests[detail.questID] or {}) end
        -- Los cuatro botones caben siempre en la pagina
        local bw = math.floor((width - GAP * (PER_ROW - 1)) / PER_ROW)
        for i, b in ipairs(row) do
            local col, line = (i - 1) % PER_ROW, math.floor((i - 1) / PER_ROW)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", col * (bw + GAP), -line * (BUTTON_H + GAP))
            b:SetWidth(bw)
        end
        buttons:SetHeight(math.ceil(#row / PER_ROW) * (BUTTON_H + GAP) - GAP)
        local previous, height = nil, 6
        for _, block in ipairs(blocks) do
            block:ClearAllPoints()
            if block:IsShown() then
                if block.SetWidth then block:SetWidth(width) end
                local gap = previous and block.gap or 0
                if previous then
                    block:SetPoint("TOPLEFT", previous, "BOTTOMLEFT", 0, -gap)
                else
                    block:SetPoint("TOPLEFT", 4, -6)
                end
                height = height + gap + (block.GetStringHeight and block:GetStringHeight() or block:GetHeight())
                previous = block
            end
        end
        content:SetHeight(height + 24) -- aire al final: el borde de la pagina no tapa la ultima linea
        if again ~= true and C_Timer then C_Timer.After(0, Relayout) end
    end
    scroll:SetScript("OnSizeChanged", Layout)

    -- "Empieza: Rahauro (Cima del Trueno 70.4, 29.6)" / "... (dentro de Sima Ignea)"
    local function Describe(label, list)
        local parts = {}
        for _, p in ipairs(list) do
            local where = ""
            if p.itemID then
                where = " " .. Icon(ns.ItemInfo(p.itemID).icon)
            elseif p.mapID then
                where = " (" .. ns.ZoneName(p.mapID) .. " " .. ns.FormatCoords(p)
                    .. (p.under and (", " .. L.UNDERGROUND) or "") .. ")"
            elseif p.inside and detail.dungeon then
                where = " (" .. L.INSIDE:format(ns.DungeonName(detail.dungeon)) .. ")"
            end
            parts[#parts + 1] = HEX.link .. ns.PlaceName(p) .. "|r" .. where
        end
        return label .. " " .. (#parts > 0 and table.concat(parts, ", ") or L.UNKNOWN)
    end

    -- Muestra u oculta un bloque y, con el, su cabecera de seccion
    local function Set(block, text)
        if text ~= nil and block.SetText then block:SetText(text) end
        local shown = text ~= nil and text ~= ""
        block:SetShown(shown)
        if block.section then block.section:SetShown(shown) end
    end

    function detail:Show(id)
        local changed = id ~= self.questID
        self.questID = id
        scroll:SetShown(id ~= nil)
        if not id then return end
        local q = ns.Quests[id] or {}
        local text = ns.QuestText(id)
        local status, reason = ns.QuestStatus(id)

        title:SetText(ns.QuestTitle(id))
        local level = ns.QuestLevel(q, id)
        -- "Nivel: 15 · Requiere nivel 9 · (A) Alianza"
        local parts = { ("%s %s"):format(L.LEVEL, level or "?") }
        if q.minLevel then parts[#parts + 1] = L.REQUIRES_LEVEL:format(q.minLevel) end
        if q.faction then
            local mark = ns.FactionMarkup(q.faction)
            parts[#parts + 1] = (mark ~= "" and (mark .. " ") or "") .. L[FACTION_NAME[q.faction]]
        end
        if q.classes then parts[#parts + 1] = L.CLASS_ONLY:format(ns.ClassNames(q, true)) end
        meta:SetText(table.concat(parts, SEP))
        statusLine:SetText(ns.StatusMarkup(status, 18, q.repeatable) .. " " .. StatusText(status, reason, "light"))
        statusBadge:SetWidth(statusLine:GetStringWidth() + 14)
        Set(unverified, not ns.IsVerified(id) and (Icon(UNVERIFIED, 12) .. " " .. L.UNVERIFIED) or nil)
        local shareable = ns.QuestShareable(id)
        Set(shareInfo, shareable ~= nil and ("|TInterface\\Icons\\INV_Letter_15:12|t "
            .. (shareable and L.SHAREABLE or L.NOT_SHAREABLE)) or nil)

        local startList, endList = ns.QuestPlaces(id, "starts"), ns.QuestPlaces(id, "ends")
        starts:SetText(Describe(L.STARTS, startList))
        ends:SetText(Describe(L.ENDS, endList))
        local d = Dungeon()
        local entrance = d and ns.Entrance(d)
        markStart:SetEnabled(#startList > 0 and (startList[1].mapID or entrance) and true or false)
        markEnd:SetEnabled(#endList > 0 and (endList[1].mapID or entrance) and true or false)
        share:SetEnabled(C_QuestLog.GetLogIndexForQuestID(id) ~= nil and C_QuestLog.IsPushableQuest
            and C_QuestLog.IsPushableQuest(id) and IsInGroup() and true or false)

        local steps = type(q.chain) == "table" and q.chain or {}
        local required = ns.RequiredSteps(q.chain)
        local current = ChainStep(q, id) or 0
        chainHeader.text:SetText(current > 0 and L.CHAIN:format(current, #required) or L.CHAIN_PART)
        chainHeader:SetShown(#steps > 1 or q.chain == true)
        chain:SetHeight(20 * #steps)
        chain:SetShown(#steps > 1)
        for i, link in ipairs(links) do link:SetShown(i <= #steps) end
        local number = 0
        for i, stepID in ipairs(steps) do
            local link = Link(i)
            link.questID = stepID
            local crumb = ns.IsBreadcrumb(stepID)
            if not crumb then number = number + 1 end
            local label = ns.QuestTitle(stepID)
            -- Paso que vale con una de varias (q.alt): todas, separadas por " / "
            for _, other in ipairs(ns.Quests[stepID] and ns.Quests[stepID].alt or {}) do
                label = label .. " / " .. ns.QuestTitle(other)
            end
            label = stepID == id and (HEX.strong .. label .. "|r") or (HEX.link .. label .. "|r")
            -- Previa opcional: sin numero, con el pan y "(opcional)"; las demas, numeradas
            local mark = crumb and (CRUMB .. " ") or (HEX.number .. number .. ".|r ")
            if crumb then label = label .. " " .. HEX.number .. "(" .. L.BREADCRUMB_TAG .. ")|r" end
            -- Mazmorra o capital donde se hace cada paso
            local where = ns.QuestWhere(stepID, 14)
            link:SetText(mark .. ns.StatusMarkup((ns.QuestStatus(stepID))) .. " " .. (where and (where .. " ") or "") .. label)
            link:Show()
        end
        Set(chainNote, q.chain == true and L.CHAIN_UNKNOWN or nil)
        if changed then
            local pulsing
            for i, stepID in ipairs(steps) do
                local link = links[i]
                link.pulseAnim:Stop()
                link.pulse:Hide()
                if not pulsing and #steps > 1 and not ns.IsBreadcrumb(stepID)
                    and ns.QuestStatus(stepID) ~= ns.STATUS_COMPLETED then
                    pulsing = link
                    link.pulse:Show()
                    link.pulseAnim:Play()
                end
            end
            if pulsing then
                local token = {}
                pulsing.pulseToken = token
                C_Timer.After(3, function()
                    if pulsing.pulseToken ~= token then return end -- otra hoja lo volvio a encender
                    pulsing.pulseAnim:Stop()
                    pulsing.pulse:Hide()
                end)
            end
        end
        -- El paso anterior sin hacer: lo primero que hay que saber (salvo si es opcional:
        -- `breadcrumb`, una que solo te manda al PNJ de la siguiente)
        local previous = current > 1 and required[current - 1]
        Set(requires, previous and ns.QuestStatus(previous) ~= ns.STATUS_COMPLETED
            and (HEX.warn .. L.CHAIN_REQUIRES:format(ns.QuestTitle(previous)) .. "|r") or nil)
        -- Avisos: la previa opcional lo dice, y el aviso propio de la mision (q.warn)
        local warns = {}
        if q.breadcrumb then warns[#warns + 1] = CRUMB .. " " .. L.BREADCRUMB_NOTE end
        if q.warn then
            -- warnArgs: nombres que da el juego ("quest:ID", titulo; "item:ID", objeto) en los %s del aviso
            local args = {}
            for _, a in ipairs(q.warnArgs or {}) do
                local kind, id = a:match("^(%a+):(%d+)$")
                id = tonumber(id)
                local name = kind == "quest" and ns.QuestTitle(id)
                    or kind == "item" and C_Item and C_Item.GetItemNameByID and ns.PlainText(C_Item.GetItemNameByID(id))
                args[#args + 1] = type(name) == "string" and name ~= "" and name or ("#" .. tostring(id))
            end
            warns[#warns + 1] = #args > 0 and L[q.warn]:format(unpack(args)) or L[q.warn]
        end
        Set(questWarn, #warns > 0 and (HEX.warn .. table.concat(warns, "\n") .. "|r") or nil)
        Set(repLine, ns.RepRequirement(q))

        local objective = ns.QuestObjective(id)
        -- La llevas: el progreso de cada objetivo ("Cabeza de Arugal: 0/1"), del juego
        local progress = {}
        if C_QuestLog.GetLogIndexForQuestID(id) and C_QuestLog.GetQuestObjectives then
            for _, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
                local line = ns.PlainText(o.text)
                if line and line ~= "" then
                    progress[#progress + 1] = (o.finished and HEX.done or HEX.link) .. "- " .. line .. "|r"
                end
            end
        end
        if #progress > 0 then
            objective = L.OBJ_PROGRESS .. "\n" .. table.concat(progress, "\n") .. (objective and ("\n\n" .. objective) or "")
        end
        if not objective and q.need then
            -- El juego aun no tiene la mision: lo que hay que conseguir, con sus nombres del juego
            local need = {}
            for _, n in ipairs(q.need) do
                need[#need + 1] = "- " .. (ns.ItemInfo(n[1]).name or ("#" .. n[1])) .. (n[2] > 1 and (" x" .. n[2]) or "")
            end
            objective = table.concat(need, "\n")
        end
        Set(obj, objective)
        FillNeed(q)
        FillProvided(q)

        local hasRewards = FillRewards(q, id)
        rewards:SetShown(hasRewards)
        rewardHeader:SetShown(hasRewards)

        Set(desc, text.desc or L.NO_TEXT)

        Layout()
        -- Se refresca con cada QUEST_LOG_UPDATE o dato de objeto que llega:
        -- volver arriba solo al cambiar de mision, no mientras la lees
        if changed then scroll:SetVerticalScroll(0) end
    end

    return detail
end

-- ------------------------------------------
-- Panel: left = pagina izquierda (bajo la cabecera), right = pagina derecha
-- ------------------------------------------

-- La hoja de una mision, para otras paginas (requisito de acceso de las bandas):
-- detail:Show(id); detail.dungeon, la mazmorra para "dentro de" y la entrada
ns.CreateQuestDetail = CreateDetail
ns.CreateQuestList = CreateQuestList -- list:Refresh(ids, questID) (Registro de viajero)

function ns.CreateQuestPanel(left, right)
    local panel = { dungeon = nil, questID = nil }

    local listArea = CreateFrame("Frame", nil, left)
    listArea:SetPoint("TOPLEFT")
    listArea:SetPoint("BOTTOMRIGHT", 0, LEGEND_H)

    -- Leyenda: que significa cada icono, siempre a la vista bajo la lista
    local line = left:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(ns.INK[1], ns.INK[2], ns.INK[3], 0.3)
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", 0, LEGEND_H - 4)
    line:SetPoint("BOTTOMRIGHT", -18, LEGEND_H - 4)
    local legend = ns.PaperText(left, "GameFontBlackSmall")
    legend:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -3)
    legend:SetPoint("RIGHT", line, "RIGHT")
    legend:SetJustifyH("CENTER")
    legend:SetSpacing(1)
    local keys = {}
    for _, status in ipairs(ns.STATUS_ORDER) do
        keys[#keys + 1] = ns.StatusMarkup(status, 14) .. " " .. L["STATUS_" .. status]
    end
    keys[#keys + 1] = "|TInterface\\Buttons\\WHITE8X8:12:4:0:0:8:8:0:8:0:8:102:184:255|t " .. L.CHAIN_PART
    legend:SetText(table.concat(keys, "   "))

    local empty = ns.PaperText(left, "QuestFont")
    empty:SetPoint("TOP", 0, -30)
    empty:SetText(L.NO_QUESTS)

    local detail = CreateDetail(right)
    local list = CreateQuestList(listArea, function(id) panel:SelectQuest(id) end)

    -- Compartir todas: las de la mazmorra que llevas y se pueden compartir, una cada poco
    -- (el juego no deja enviar varias seguidas). Va en la franja de arriba, a la izquierda.
    local function Shareable(ids)
        local out = {}
        if not (IsInGroup() and QuestLogPushQuest and C_QuestLog.IsPushableQuest) then return out end
        for _, id in ipairs(ids) do
            if C_QuestLog.GetLogIndexForQuestID(id) and C_QuestLog.IsPushableQuest(id) then out[#out + 1] = id end
        end
        return out
    end
    local shareAll = CreateFrame("Button", nil, right, "UIPanelButtonTemplate")
    shareAll:SetSize(150, 22)
    shareAll:SetPoint("BOTTOMLEFT", right, "TOPLEFT", 0, 8)
    ns.SetButtonIcon(shareAll, "Interface\\Icons\\INV_Letter_15")
    ns.AddTooltip(shareAll, L.SHARE_ALL_TOOLTIP)
    shareAll:SetMotionScriptsWhileDisabled(true) -- el tooltip explica por que esta apagado
    local sending = false
    shareAll:SetScript("OnClick", function()
        local ids = Shareable(ns.DungeonQuests(panel.dungeon, ns.FactionFilter(), false))
        sending = true
        panel:Refresh()
        for i, id in ipairs(ids) do
            C_Timer.After((i - 1) * 1.2, function()
                local index = C_QuestLog.GetLogIndexForQuestID(id)
                if index and IsInGroup() then QuestLogPushQuest(index) end
            end)
        end
        C_Timer.After(#ids * 1.2, function() sending = false; panel:Refresh() end)
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_QUEST_LOG_OPEN) end
    end)

    function panel:SetShown(shown)
        left:SetShown(shown)
        right:SetShown(shown)
    end

    function panel:Refresh()
        local ids = {}
        if self.dungeon then
            ids = ns.CollapseChains(ns.DungeonQuests(self.dungeon, ns.FactionFilter(), ns.db.hideCompleted))
        end
        -- Sin mision elegida: la primera que te queda por hacer (o la primera).
        -- Una elegida que los filtros ocultan (un paso ya completado de su
        -- cadena) se sigue viendo.
        if not self.questID then
            for _, id in ipairs(ids) do
                if ns.QuestStatus(id) ~= ns.STATUS_COMPLETED then self.questID = id break end
            end
            self.questID = self.questID or ids[1]
        end
        empty:SetShown(#ids == 0)
        local n = #Shareable(ids)
        shareAll:SetText(L.SHARE_ALL:format(n))
        shareAll:SetEnabled(n > 0 and not sending)
        list:Refresh(ids, self.questID, self.dungeon)
        detail.dungeon = self.dungeon
        detail:Show(self.questID)
    end

    function panel:SetDungeon(d)
        if d ~= self.dungeon then self.questID = nil end
        self.dungeon = d
        self:Refresh()
    end

    function panel:SelectQuest(id)
        self.questID = id
        self:Refresh()
    end

    return panel
end
