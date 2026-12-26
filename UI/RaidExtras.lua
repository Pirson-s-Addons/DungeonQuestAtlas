local _, ns = ...
local L = ns.L
local unpack = unpack or table.unpack

local function ClassName(c) return (LOCALIZED_CLASS_NAMES_MALE or {})[c] or c end
local function ClassHex(c)
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[c]
    return color and color.colorStr and ("|c" .. color.colorStr) or "|cffffffff"
end
local function ItemName(id)
    local get = C_Item and C_Item.GetItemNameByID
    local name = get and get(id)
    return type(name) == "string" and name ~= "" and name or ("#" .. id)
end
local RaidByKey = ns.RaidByKey
local function BossIndex(raid, name)
    for i, b in ipairs(raid and raid.bosses or {}) do if b.name == name then return i end end
end

-- Nombre de una faccion: el del juego o, si aun no la conoce, el ingles de Data/Reputations.lua
function ns.FactionName(id)
    local data = C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(id)
    if data and data.name and data.name ~= "" then return data.name end
    for _, f in ipairs(ns.Reputations or {}) do if f.id == id then return f.name end end
    return "?"
end

-- Reputacion con una faccion: nivel (1-8), valor dentro del nivel y su tope
local function Standing(id)
    local data = C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(id)
    if not data then return 0, 0, 1 end
    local low, high = data.currentReactionThreshold or 0, data.nextReactionThreshold or 1
    return data.reaction or 0, (data.currentStanding or 0) - low, math.max(1, high - low)
end

-- La puerta esta abierta: reputacion suficiente (no se puede saber si ya tienes el broche)
function ns.GateOpen(raid)
    local gate = raid and raid.gate
    return gate == nil or Standing(gate.faction) >= gate.standing
end

-- ------------------------------------------
-- Tooltips de objetos (UI/ItemSource.lua)
-- ------------------------------------------

local function SourceOf(id)
    return ns.ItemSourceLine and ns.ItemSourceLine(id)
end

-- Objetos de banda que se mejoran con una mision (la guja de Sonya, otra guía): itemID -> questID
ns.RaidUpgradeQuests = { [269027] = 97273 }

-- Ficha de Tier 1 u objeto que se mejora, con mision conocida: la funcion que abre su hoja (clic en el botin), o nil
function ns.OpenTokenQuest(itemID)
    local quest = ns.RaidTierQuest(itemID) or ns.RaidUpgradeQuests[itemID]
    return quest and function() ns.ShowQuest(quest) end or nil
end

-- { { texto, r, g, b }, ... } que se anaden al tooltip de cualquier objeto
function ns.RaidItemLines(id)
    local lines = {}
    local token = ns.RaidTierToken and ns.RaidTierToken(id)
    if token then
        lines[#lines + 1] = { L.RAIDTIER_TOKEN:format(ItemName(token)), 0.4, 0.8, 1 }
        local from = SourceOf(token)
        lines[#lines + 1] = from and { from, 1, 1, 1 } or { L.RAIDTIER_TOKEN_UNSEEN, 0.6, 0.6, 0.6 }
    end
    local classes = ns.RaidTierTokenClasses and ns.RaidTierTokenClasses(id)
    if classes then
        local names = {}
        for i, c in ipairs(classes) do names[i] = ClassHex(c) .. ClassName(c) .. "|r" end
        lines[#lines + 1] = { L.RAIDTIER_TOKEN_FOR:format(table.concat(names, ", ")), 0.4, 0.8, 1 }
        local quest = ns.RaidTierQuest(id)
        if quest then lines[#lines + 1] = { L.RAIDTIER_QUEST:format(ns.QuestTitle(quest)), 1, 0.82, 0 } end
    end
    local upgrade = ns.RaidUpgradeQuests[id]
    if upgrade then lines[#lines + 1] = { L.RAID_UPGRADE_QUEST:format(ns.QuestTitle(upgrade)), 1, 0.82, 0 } end
    for _, raid in ipairs(ns.Raids or {}) do
        local gate = raid.gate
        if gate and id == gate.statuette then
            lines[#lines + 1] = { L.OWL_REP_ONCE:format(ns.FactionName(gate.faction)), 0.4, 0.8, 1 }
        end
    end
    return lines
end

-- ------------------------------------------
-- Modo aventura en las bandas (UI/JournalMode.lua)
-- ------------------------------------------
-- Core/BossKills.lua avisa con cada ENCOUNTER_END ganado: si es el jefe final de una banda
-- (por su nombre ingles o el del juego), la banda se desbloquea como una mazmorra.
local function Norm(s) return type(s) == "string" and s:lower() or "" end
function ns.OnRaidEncounter(name)
    name = Norm(name)
    if name == "" then return end
    for _, raid in ipairs(ns.Raids or {}) do
        local final = ns.FinalBoss(raid)
        if final and (Norm(final.name) == name or Norm(ns.BossName(final)) == name) then
            ns.OnBossKilled(raid, final)
        end
    end
end

-- ------------------------------------------
-- Objetos legendarios
-- ------------------------------------------

-- Pasos de ns.Legendaries: el texto lleva, en este orden, el objeto, el jefe o la banda, o la zona
local function StepText(step)
    local args = {}
    if step.item then args[#args + 1] = ItemName(step.item) end
    if step.boss then
        local raid = RaidByKey(step.raid)
        local i = BossIndex(raid, step.boss)
        args[#args + 1] = i and ns.BossName(raid.bosses[i]) or step.boss
    elseif step.raid then
        args[#args + 1] = ns.DungeonName(RaidByKey(step.raid))
    end
    if step.zoneName then args[#args + 1] = ns.ZoneName(step.zone) end
    return L[step[1]]:format(unpack(args))
end

local function StepAction(step)
    if step.raid then
        local raid = RaidByKey(step.raid)
        if raid then ns.OpenRaid(raid, step.boss and BossIndex(raid, step.boss)) end
    elseif step.place then
        local mode, point = ns.MarkPlace(step.place, ItemName(step.item), nil, "item")
        if mode and point then ns.OpenMapAt(point.mapID) end
    elseif step.zone then
        ns.OpenMapAt(step.zone)
    end
end

-- Un legendario para la lista de Bandas (UI/Pages.lua)
function ns.LegendRows(leg)
    local K, names = ns.Kit, {}
    for i, c in ipairs(leg.classes or {}) do names[i] = ns.ClassLabel(c) end
    local name = ns.ItemInfo(leg.id).name or leg.name
    local rows = {
        { kind = "set", title = name, sub = L.LEGEND_CLASSES:format(table.concat(names, ", ")), items = { leg.id }, lead = true },
        { kind = "text", text = L[leg.text], top = 16, bottom = 14, right = 60 },
        { kind = "text", size = 13, color = "dim", text = L.LEGEND_HOWTO .. ". " .. L.LEGEND_KNOWN },
    }
    for i, step in ipairs(leg.steps or {}) do
        local run = (step.raid or step.zone or step.place) and function() StepAction(step) end or nil
        rows[#rows + 1] = { kind = "todo", n = i, text = StepText(step), run = run }
    end
    rows[#rows + 1] = { kind = "text", size = 13, color = "dim", top = 6, bottom = 20, text = L.LEGEND_MORE }
    return rows
end
