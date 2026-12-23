local _, ns = ...
local L = ns.L

-- ==========================================
-- SECCION: MI CLASE
-- ==========================================
-- Contrato de seccion: SECTIONS en UI/MainFrame.lua. Un libro como el del Registro de viajero:
-- las misiones de la clase del personaje a la izquierda (las de Data/ClassQuests.lua y las de
-- mazmorra), por cadenas y con lo completado al final, y la hoja de la mision a la derecha.

-- Mision solo de una clase (las de varias, como los conjuntos, no cuentan)
function ns.IsClassQuest(q)
    return q ~= nil and q.classes ~= nil and #q.classes == 1
end

-- Misiones de tu clase que se ven: la faccion del selector, tu raza y el buscador. Cada cadena
-- seguida y en su orden, por el nivel de su primera mision; las completadas y las que ya no se
-- pueden hacer (previas opcionales que te has saltado), al final.
function ns.ClassQuestList(faction, search)
    search = search and search ~= "" and search:lower() or nil
    local list, key = {}, {}
    for id, q in pairs(ns.Quests) do
        if ns.IsClassQuest(q) and ns.IsForMe(q) and not q.unavailable and ns.MatchesFaction(q, faction)
            and (not search or ns.QuestTitle(id):lower():find(search, 1, true)) then
            local chain = type(q.chain) == "table" and q.chain or { id }
            local pos, level, first = 0, 99, true
            for i, step in ipairs(chain) do
                first = first and (ns.Quests[step] or {}).breadcrumb
                if step == id then pos = first and -99 or i - #chain end
                level = math.min(level, (ns.Quests[step] or {}).minLevel or 99)
            end
            -- Por la ultima de la cadena y contando desde ella: las que solo cambian en el principio
            -- (cada faccion, las previas opcionales de delante) van juntas y en orden
            local past = ns.QuestStatus(id) == ns.STATUS_COMPLETED or ns.IsQuestLost(id)
            key[id] = { past and 1 or 0, level, chain[#chain], pos, id }
            list[#list + 1] = id
        end
    end
    table.sort(list, function(a, b)
        for i, v in ipairs(key[a]) do
            if v ~= key[b][i] then return v < key[b][i] end
        end
        return false
    end)
    return list
end

function ns.CreateClassSection(parent)
    local section = { search = true }
    local state = { questID = nil }
    local book = CreateFrame("Frame", nil, parent)
    book:SetAllPoints()
    section.frame = book
    local bg = book:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    ns.SetSkin(bg, "book")
    local head = book:CreateTexture(nil, "BORDER")
    head:SetPoint("TOPLEFT", 0, -11)
    head:SetSize(386, 60)
    head:SetColorTexture(0.08, 0.05, 0.02, 0.85)
    local _, class = UnitClass("player")
    local icon = book:CreateTexture(nil, "ARTWORK")
    icon:SetSize(44, 44)
    icon:SetPoint("TOPLEFT", 12, -19)
    icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if coords then icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4]) end
    local title = book:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, -4)
    title:SetText((LOCALIZED_CLASS_NAMES_MALE or {})[class] or class)
    title:SetTextColor(ns.TITLE_LIGHT[1], ns.TITLE_LIGHT[2], ns.TITLE_LIGHT[3])
    local info = book:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    info:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    local factionToggle = ns.CreateFactionToggle(book, 20)
    factionToggle:SetPoint("TOPRIGHT", head, "TOPRIGHT", -10, -10)

    local left = CreateFrame("Frame", nil, book)
    left:SetPoint("TOPLEFT", 22, -76)
    left:SetPoint("BOTTOMRIGHT", book, "BOTTOMLEFT", 382, 16)
    local list = ns.CreateQuestList(left, function(id)
        state.questID = id
        ns.RefreshUI()
    end)
    local none = ns.PaperText(left, "QuestFont")
    none:SetPoint("TOP", 0, -30)
    none:SetText(L.EV_NONE)
    local right = CreateFrame("Frame", nil, book)
    right:SetPoint("TOPLEFT", (ns.BOOK and ns.BOOK.spine or 392) + 20, -24)
    right:SetPoint("BOTTOMRIGHT", -26, 18)
    local detail = ns.CreateQuestDetail(right)

    -- Desde Viajes y las cadenas: la hoja de una mision de tu clase
    function ns.ShowClassQuest(id)
        state.questID = id
        ns.ShowSection("class")
        ns.RefreshUI()
    end

    function section:Refresh()
        factionToggle:Sync()
        local ids, done, total = ns.ClassQuestList(ns.FactionFilter(), ns.GetSearch()), 0, 0
        for _, id in ipairs(ids) do
            -- Como en Mazmorras: ni las repetibles ni las que ya no se pueden hacer cuentan
            if not ns.Quests[id].repeatable and not ns.IsQuestLost(id) then
                total = total + 1
                if ns.QuestStatus(id) == ns.STATUS_COMPLETED then done = done + 1 end
            end
        end
        info:SetText(ns.StatusMarkup(ns.STATUS_AVAILABLE, 14) .. " " .. L.PROGRESS:format(done, total))
        state.questID = ns.PickQuest(ids, state.questID)
        list:Refresh(ids, state.questID)
        none:SetShown(#ids == 0)
        right:SetShown(state.questID ~= nil)
        detail.dungeon = state.questID and ns.DungeonOfQuest(state.questID)
        if state.questID then detail:Show(state.questID, list.chain) end
    end

    section.state, section.detail = state, detail
    return section
end
