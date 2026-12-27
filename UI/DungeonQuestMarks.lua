local _, ns = ...
local L = ns.L

-- ==========================================
-- Misiones de mazmorra en morado en los dialogos del PNJ (el icono de la lista y un aviso en la hoja
-- de la mision) y una linea en su tooltip. Sobre la cabeza no: la marca del juego es 3D y una propia
-- encima de la placa no quedaba bien (probado el 16-12). Solo se escriben marcos nuestros.
-- ==========================================
local PURPLE = { 0.84, 0.6, 1 } -- texto
local ICON = { 0.72, 0.3, 1 }   -- icono: el del juego desaturado sale claro, se oscurece mas
local PURPLE_HEX = "|cffd597ff"

local function On() return ns.db and ns.db.dungeonQuestMarks end

-- Mazmorra de una mision: la suya o, si es un paso previo de una cadena que acaba en una
-- mazmorra (El oasis de Los Baldios -> Cuevas de los Lamentos), la de esa cadena
local chainDungeon
function ns.QuestDungeonForMark(id)
    if not id then return end
    local d = ns.DungeonOfQuest(id)
    if d then return d end
    if not chainDungeon then
        chainDungeon = {}
        local function Add(list, qd)
            for _, step in ipairs(type(list) == "table" and list or {}) do chainDungeon[step] = chainDungeon[step] or qd end
        end
        -- Su cadena, las que son la misma (alt) y lo que piden antes
        for qid, q in pairs(ns.Quests) do
            local qd = ns.DungeonOfQuest(qid)
            if qd then
                Add(q.chain, qd)
                Add(q.alt, qd)
                for _, need in ipairs(q.needs or {}) do Add(type(need) == "table" and need or { need }, qd) end
            end
        end
        -- La llave para entrar (Skeleton Key de Scholomance, llave de las cloacas de Dalaran...)
        for _, d in ipairs(ns.Dungeons or {}) do
            local a = d.attunement
            if a then Add(a.Both, d) Add(a.Alliance, d) Add(a.Horde, d) end
        end
    end
    return chainDungeon[id]
end

-- npcID -> { { id, "start" | "end" }, ... } de las misiones de mazmorra
local byNpc
local function Index()
    if byNpc then return byNpc end
    byNpc = {}
    for id, q in pairs(ns.Quests) do
        if ns.QuestDungeonForMark(id) then
            for _, kind in ipairs({ "starts", "ends" }) do
                for _, key in ipairs(q[kind] or {}) do
                    -- "npc:ID" o "name:Nombre" con su npcID en Data/Places.lua
                    local npc = type(key) == "string" and tonumber(key:match("^npc:(%d+)$"))
                    local place = not npc and ns.Places and ns.Places[key]
                    local ids = (place and place.npcIDs) or { npc or (place and place.npcID) }
                    for _, n in ipairs(ids) do
                        byNpc[n] = byNpc[n] or {}
                        local dup = false
                        for _, e in ipairs(byNpc[n]) do dup = dup or (e[1] == id and e[2] == kind) end
                        if not dup then table.insert(byNpc[n], { id, kind }) end
                    end
                end
            end
        end
    end
    return byNpc
end

-- Lo que hay pendiente con ese PNJ: "?" si le entregas alguna, "!" si te da alguna; y la lista
function ns.DungeonQuestsOfNpc(npcID)
    local list, mark = {}, nil
    for _, e in ipairs(npcID and Index()[npcID] or {}) do
        local status = ns.QuestStatus(e[1])
        if e[2] == "ends" and status == ns.STATUS_READY then
            mark = "?"
            list[#list + 1] = e[1]
        elseif e[2] == "starts" and status == ns.STATUS_AVAILABLE then
            mark = mark or "!"
            list[#list + 1] = e[1]
        end
    end
    return mark, list
end

local function Describe(id)
    local d = ns.QuestDungeonForMark(id)
    return d and ns.DungeonName(d) or ""
end

-- Icono del juego (exclamacion o interrogacion) en morado
local function Paint(tex, mark)
    if not (tex.SetAtlas and pcall(tex.SetAtlas, tex, mark == "?" and "QuestTurnin" or "QuestNormal")) then
        tex:SetTexture(mark == "?" and "Interface\\GossipFrame\\ActiveQuestIcon" or "Interface\\GossipFrame\\AvailableQuestIcon")
    end
    tex:SetDesaturated(true)
    tex:SetVertexColor(ICON[1], ICON[2], ICON[3])
end

-- ------------------------------------------
-- Tooltip del PNJ
-- ------------------------------------------
if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip, data)
        if not On() or tooltip ~= GameTooltip then return end
        local npc = ns.NpcIDFromGUID(data and data.guid)
        local _, list = ns.DungeonQuestsOfNpc(npc)
        for _, id in ipairs(list) do
            tooltip:AddLine(L.DUNGEON_QUEST_TIP:format(ns.QuestTitle(id), Describe(id)), PURPLE[1], PURPLE[2], PURPLE[3], true)
        end
    end)
end

-- ------------------------------------------
-- Dialogos: lista de misiones del PNJ y hoja de una mision
-- ------------------------------------------
-- La ! del juego queda tapada por la misma en morado, del mismo tamano: el icono del juego no se
-- toca (escribir en sus marcos contamina la interfaz). La ? se deja la del juego: en morado no se
-- distinguia la gris (sin terminar) de la amarilla (para entregar) y parecia hecha (reporte de xNumb)
local tags = {}
local function Tag(button, questID, active)
    local t = tags[button]
    if not t then
        t = CreateFrame("Frame", nil, button)
        t.icon = t:CreateTexture(nil, "OVERLAY", nil, 7)
        tags[button] = t
    end
    local base = button.Icon
    if active or not (On() and base and questID and ns.QuestDungeonForMark(questID)) then t:Hide() return end
    t:SetFrameLevel(button:GetFrameLevel() + 5)
    t:SetAllPoints(base)
    t.icon:SetAllPoints(base)
    Paint(t.icon, "!")
    t:Show()
end

local function DecorateGossip()
    for _, t in pairs(tags) do t:Hide() end
    local box = GossipFrame and GossipFrame.GreetingPanel and GossipFrame.GreetingPanel.ScrollBox
    if box and box.ForEachFrame then
        box:ForEachFrame(function(button)
            local data = button.GetElementData and button:GetElementData()
            local info = data and data.info
            if info and info.questID then
                Tag(button, info.questID, data.buttonType == GOSSIP_BUTTON_TYPE_ACTIVE_QUEST)
            end
        end)
    end
    local pool = QuestFrameGreetingPanel and QuestFrameGreetingPanel.titleButtonPool
    if pool and pool.EnumerateActive then
        for button in pool:EnumerateActive() do
            local i, id = button:GetID(), nil
            if button.isActive == 1 then id = GetActiveQuestID and GetActiveQuestID(i)
            else id = GetAvailableQuestInfo and select(5, GetAvailableQuestInfo(i)) end
            Tag(button, id, button.isActive == 1)
        end
    end
end

-- Hoja de una mision (te la ofrecen, la entregas): bajo el titulo de la ventana
local sheet
local LOGO = "Interface\\AddOns\\DungeonQuestAtlas\\img\\logo_dqa"
local SHEET_LEFT, SHEET_RIGHT, SHEET_TOP = 78, 16, -31 -- el retrato del PNJ ocupa la izquierda de la franja
local PAD, ICON_SIZE = 6, 16
local function DecorateSheet()
    if not QuestFrame then return end
    if not sheet then
        -- Placa con nuestro logo y la mazmorra, en la franja bajo el titulo (como las etiquetas del juego)
        sheet = CreateFrame("Button", nil, QuestFrame, "BackdropTemplate")
        sheet:SetHeight(22)
        sheet:SetPoint("TOPRIGHT", QuestFrame, "TOPRIGHT", -SHEET_RIGHT, SHEET_TOP)
        sheet:SetFrameLevel(QuestFrame:GetFrameLevel() + 30)
        sheet:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
        sheet:SetBackdropColor(0.07, 0.03, 0.11, 0.85)
        sheet:SetBackdropBorderColor(ICON[1], ICON[2], ICON[3], 0.9)
        sheet.logo = sheet:CreateTexture(nil, "OVERLAY")
        sheet.logo:SetSize(ICON_SIZE, ICON_SIZE)
        sheet.logo:SetPoint("LEFT", PAD, 0)
        sheet.logo:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask") -- redondo, como en el atlas
        sheet.text = sheet:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        sheet.text:SetPoint("LEFT", sheet.logo, "RIGHT", 5, 0)
        sheet.text:SetJustifyH("LEFT")
        sheet.text:SetWordWrap(false) -- si no cabe, acaba en "..."
        sheet.glow = sheet:CreateTexture(nil, "HIGHLIGHT")
        sheet.glow:SetPoint("TOPLEFT", 1, -1)
        sheet.glow:SetPoint("BOTTOMRIGHT", -1, 1)
        sheet.glow:SetColorTexture(ICON[1], ICON[2], ICON[3], 0.18)
        sheet:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
            GameTooltip:AddLine("|T" .. LOGO .. ":16:16|t  " .. PURPLE_HEX .. "Dungeon Quest Atlas|r")
            GameTooltip:AddLine(L.DUNGEON_QUEST_TIP:format(ns.QuestTitle(self.questID), Describe(self.questID)),
                PURPLE[1], PURPLE[2], PURPLE[3], true)
            GameTooltip:AddLine(L.DUNGEON_QUEST_OPEN, 0, 1, 0)
            GameTooltip:Show()
        end)
        sheet:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- Clic: la mision en la ventana de Dungeon Quest Atlas
        sheet:SetScript("OnClick", function(self) if self.questID and ns.ShowQuest then ns.ShowQuest(self.questID) end end)
    end
    local id = GetQuestID and GetQuestID()
    local d = On() and id and ns.QuestDungeonForMark(id)
    if not d then sheet:Hide() return end
    sheet.questID = id
    ns.SetDungeonArt(sheet.logo, d, "icon") -- el icono de la mazmorra, el de la cabecera del atlas
    sheet.text:SetText(PURPLE_HEX .. ns.DungeonName(d) .. "|r")
    -- Ancho del texto, sin pasar del retrato
    local extra = PAD + ICON_SIZE + 5 + PAD
    local room = (QuestFrame:GetWidth() or 340) - SHEET_LEFT - SHEET_RIGHT - extra
    local fs = sheet.text
    local w = math.min(fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth(), room)
    sheet.text:SetWidth(w)
    sheet:SetWidth(w + extra)
    sheet:Show()
end

-- ------------------------------------------
local frame = CreateFrame("Frame")
for _, e in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE",
    "QUEST_FINISHED" }) do
    pcall(frame.RegisterEvent, frame, e)
end
frame:SetScript("OnEvent", function(_, event)
    if event == "GOSSIP_SHOW" or event == "QUEST_GREETING" then
        C_Timer.After(0, function() pcall(DecorateGossip) end) -- el juego monta la lista en este cuadro
    elseif event == "QUEST_FINISHED" then
        if sheet then sheet:Hide() end
    else
        pcall(DecorateSheet)
    end
end)

-- /dqa marks: que misiones de mazmorra ve el addon en el objetivo
function ns.DebugDungeonQuestMarks()
    local guid = UnitGUID("target")
    local secret = guid and issecretvalue and issecretvalue(guid)
    local npc = ns.NpcIDFromGUID(guid)
    local mark, list = ns.DungeonQuestsOfNpc(npc)
    for _, e in ipairs(npc and Index()[npc] or {}) do
        ns.Print(("  %d %s: %s"):format(e[1], e[2], tostring(ns.QuestStatus(e[1]))))
    end
end
