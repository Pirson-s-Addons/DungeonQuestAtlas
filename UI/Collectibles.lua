local _, ns = ...
local L = ns.L
local ENGINEERING = 3 -- subclase de receta del juego (Ingenieria)
-- La lista va agrupada por cómo se consigue cada uno: la familia de su primer paso (clave de L), en este orden
local FAMILY = { quest = "COL_SUB_QUEST", chain = "COL_SUB_QUEST", class = "COL_SUB_QUEST", drop = "COL_SUB_DROP", worlddrop = "COL_SUB_DROP",
    npc = "COL_SUB_NPC", event = "COL_SUB_EVENT", legacy = "COL_SUB_LEGACY", store = "COL_SUB_STORE",
    promo = "COL_SUB_PROMO", spots = "COL_SUB_SPOTS", dungeon = "COL_SUB_DROP", container = "COL_SUB_DROP", prof = "COL_SUB_CRAFT",
    raredrop = "COL_SUB_DROP", craft = "COL_SUB_CRAFT", rep = "COL_SUB_REP", raid = "COL_SUB_DROP", edition = "COL_SUB_STORE" }
local ORDER = { "COL_SUB_QUEST", "COL_SUB_DROP", "COL_SUB_NPC", "COL_SUB_REP", "COL_SUB_CRAFT", "COL_SUB_EVENT", "COL_SUB_LEGACY",
    "COL_SUB_SPOTS", "COL_SUB_PROMO", "COL_SUB_STORE", "LOOT_OTHER" }

-- ------------------------------------------
-- Datos
-- ------------------------------------------

-- Las del diario del juego sin objeto en la lista (Data/Collectibles.lua: ClientMounts, ClientPets)
local function MountInfo(id)
    local mj = C_MountJournal
    if not (mj and mj.GetMountInfoByID) then return end
    local ok, name, spellID, icon, _, _, _, _, factionOnly, faction, _, collected = pcall(mj.GetMountInfoByID, id)
    if not ok then return end
    return name, icon, collected, factionOnly and (faction == 0 and "Horde" or "Alliance") or nil, spellID
end

local function PetInfo(species)
    local pj = C_PetJournal
    if not (pj and pj.GetPetInfoBySpeciesID) then return end
    local ok, name, icon, _, _, source, description, _, _, _, _, _, display = pcall(pj.GetPetInfoBySpeciesID, species)
    if ok then return name, icon, source, description, display end
end

-- Clave de cada uno (seleccion): el itemID, o "m"/"p" y su ID del diario
function ns.CollectibleKey(c) return c.id or (c.mount and ("m" .. c.mount)) or ("p" .. tostring(c.pet)) end

function ns.CollectibleName(c)
    if c.id then return ns.ItemInfo(c.id).name end
    -- Solo texto: en algun cliente el diario devuelve otra cosa (LUA_WARNING al concatenar)
    local name
    if c.mount then name = MountInfo(c.mount) else name = PetInfo(c.pet) end
    return type(name) == "string" and name ~= "" and name or nil
end

function ns.CollectibleOwned(c)
    if c.mount then return select(3, MountInfo(c.mount)) and true or false end
    if c.pet then
        local pj = C_PetJournal
        local ok, n = pcall(pj and pj.GetNumCollectedInfo or error, c.pet)
        return ok and type(n) == "number" and n > 0
    end
    if c.cat == "toy" and PlayerHasToy then
        local ok, has = pcall(PlayerHasToy, c.id)
        if ok and has then return true end
    end
    -- Monturas y mascotas aprendidas: los diarios, si el cliente los tiene (si no, el objeto en la bolsa)
    local mj, pj = C_MountJournal, C_PetJournal
    if c.cat == "mount" and mj and mj.GetMountFromItem and mj.GetMountInfoByID then
        local ok, mountID = pcall(mj.GetMountFromItem, c.id)
        if ok and type(mountID) == "number" then return select(3, MountInfo(mountID)) and true or false end
    elseif c.cat == "pet" and pj and pj.GetPetInfoByItemID and pj.GetNumCollectedInfo then
        local ok, species = pcall(function() return select(13, pj.GetPetInfoByItemID(c.id)) end)
        if ok and type(species) == "number" then
            local okN, n = pcall(pj.GetNumCollectedInfo, species)
            return okN and type(n) == "number" and n > 0
        end
    end
    local count = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(c.id, true))
        or (GetItemCount and GetItemCount(c.id, true)) or 0
    return count > 0
end

-- Monturas y mascotas del cliente que no estan en ns.Collectibles (las que tienen objeto se casan por el
-- diario: GetMountFromItem / GetPetInfoByItemID). Se arma una vez.
local journal, journalFor
local function Journal()
    if journal and journalFor == C_MountJournal then return journal end
    journal, journalFor = {}, C_MountJournal
    local mj, pj, have = C_MountJournal, C_PetJournal, {}
    for _, c in ipairs(ns.Collectibles) do
        if c.cat == "mount" and mj and mj.GetMountFromItem then
            local ok, id = pcall(mj.GetMountFromItem, c.id)
            if ok and type(id) == "number" then have["m" .. id] = true end
        elseif c.cat == "pet" and pj and pj.GetPetInfoByItemID then
            local ok, species = pcall(function() return select(13, pj.GetPetInfoByItemID(c.id)) end)
            if ok and type(species) == "number" then have["p" .. species] = true end
        end
    end
    for id, hidden in pairs(ns.ClientMounts or {}) do
        if not have["m" .. id] and ns.CollectibleName({ mount = id }) then
            local class = ns.ClassMounts and ns.ClassMounts[id]
            local _, _, _, faction = MountInfo(id)
            journal[#journal + 1] = { mount = id, cat = "mount", hidden = hidden, faction = faction,
                src = (ns.JournalSources or {})["m" .. id] or { class and { "class", class } or { "journal" } } }
        end
    end
    for species, v in pairs(ns.ClientPets or {}) do
        if not have["p" .. species] and ns.CollectibleName({ pet = species }) then
            local vis, faction = v, nil
            if type(v) == "table" then vis, faction = v[1], v[2] end
            journal[#journal + 1] = { pet = species, cat = "pet", hidden = vis < 2, faction = faction,
                src = (ns.JournalSources or {})["p" .. species] or { { "journal" } } }
        end
    end
    table.sort(journal, function(a, b) return (a.mount or a.pet) < (b.mount or b.pet) end)
    return journal
end

-- "m"/"p" y su ID del diario para un objeto de montura o mascota (nil si el juego no lo sabe)
local keyCache = {}
local function JournalKey(c)
    if c.mount then return "m" .. c.mount end
    if c.pet then return "p" .. c.pet end
    if keyCache[c.id] ~= nil then return keyCache[c.id] or nil end
    local mj, pj, key = C_MountJournal, C_PetJournal, false
    if c.cat == "mount" and mj and mj.GetMountFromItem then
        local ok, id = pcall(mj.GetMountFromItem, c.id)
        if ok and type(id) == "number" then key = "m" .. id end
    elseif c.cat == "pet" and pj and pj.GetPetInfoByItemID then
        local ok, species = pcall(function() return select(13, pj.GetPetInfoByItemID(c.id)) end)
        if ok and type(species) == "number" then key = "p" .. species end
    end
    keyCache[c.id] = key
    return key or nil
end

-- Las de Wowhead (auto): solo si el cliente la tiene y no esta oculta, o ya es tuya
local function AutoShown(c)
    if ns.CollectibleOwned(c) then return true end
    local mj, pj = C_MountJournal, C_PetJournal
    if c.cat == "mount" and mj and mj.GetMountFromItem then
        local ok, id = pcall(mj.GetMountFromItem, c.id)
        local hidden = ok and type(id) == "number" and (ns.ClientMounts or {})[id]
        return hidden == false
    elseif c.cat == "pet" and pj and pj.GetPetInfoByItemID then
        local ok, species = pcall(function() return select(13, pj.GetPetInfoByItemID(c.id)) end)
        local v = ok and type(species) == "number" and (ns.ClientPets or {})[species]
        if type(v) == "table" then v = v[1] end
        return v == 2
    end
    return true
end

-- Los de la categoria que se ven: la faccion del selector y el buscador
function ns.CollectibleList(cat, search)
    local faction = ns.FactionFilter and ns.FactionFilter()
    if faction == "Both" then faction = nil end
    search = search and search ~= "" and search:lower() or nil
    local out = {}
    for _, c in ipairs(ns.Collectibles) do
        local okFaction = not (faction and c.faction and c.faction ~= faction)
        local name = search and (ns.CollectibleName(c) or "")
        if (cat == nil or c.cat == cat) and okFaction and (not search or name:lower():find(search, 1, true))
                and (not c.auto or AutoShown(c)) then
            out[#out + 1] = c
        end
    end
    local seen, unique = {}, {}
    for _, c in ipairs(out) do
        local key = (c.cat == "mount" or c.cat == "pet") and JournalKey(c) or nil
        if not key or not seen[key] then
            if key then seen[key] = true end
            unique[#unique + 1] = c
        end
    end
    out = unique
    if cat == "mount" or cat == "pet" or cat == nil then
        for _, c in ipairs(Journal()) do
            local okFaction = not (faction and c.faction and c.faction ~= faction)
            local name = search and (ns.CollectibleName(c) or "")
            if (cat == nil or c.cat == cat) and okFaction and (not c.hidden or ns.CollectibleOwned(c))
                    and (not search or name:lower():find(search, 1, true)) then
                out[#out + 1] = c
            end
        end
    end
    return out
end

local function QuestTitle(id) return ns.QuestTitle and ns.QuestTitle(id) or ("#" .. id) end

-- Abre la hoja de una mision si DQA la tiene; si no, nada
local function OpenQuest(id)
    local q = ns.Quests and ns.Quests[id]
    if not q then return false end
    ns.ShowQuest(id)
    return true
end

local function ProfName()
    local f = C_Item and C_Item.GetItemSubClassInfo or GetItemSubClassInfo
    return f and f(9, ENGINEERING) or "Engineering"
end

-- Marca los sitios src[first..] de ese mapa (el primero con la guia elegida, los demas como
-- marcadores propios) y abre el mapa alli
local function MarkSpots(mapID, src, first, title)
    for i = first, #src do
        local p = { mapID = mapID, x = src[i][1], y = src[i][2] }
        if i == first then ns.SetWaypoint(p, title, "start") else ns.AddMarker(p, title, "start") end
    end
    if ns.OpenMapAt then ns.OpenMapAt(mapID) end
end

-- Un paso de "como conseguirlo": texto, accion (o nil), texto de su boton, objeto del tooltip
function ns.CollectibleLine(src)
    local kind = src[1]
    if kind == "quest" or kind == "chain" then
        local text = (kind == "quest" and L.COL_SRC_QUEST or L.COL_SRC_CHAIN):format(QuestTitle(src[2]))
        if ns.Quests and ns.Quests[src[2]] then
            return text, function() OpenQuest(src[2]) end, L.COL_ACT_QUEST
        end
        return text
    elseif kind == "drop" or kind == "npc" then
        local name = ns.PlaceName({ npcID = src[2], name = src[3] })
        local text = (kind == "drop" and L.COL_SRC_DROP or L.COL_SRC_NPC):format(name)
        if src[4] and ns.ZoneName then text = text .. " (" .. ns.ZoneName(src[4]) .. ")" end
        if src[4] and src[5] then
            return text, function() MarkSpots(src[4], src, 5, name) end, L.COL_ACT_MARK
        end
        return text
    elseif kind == "worlddrop" then
        return L.COL_SRC_WORLD:format(src[2])
    elseif kind == "prof" then
        local schematic = ns.ItemInfo(src[3]).name or ("#" .. src[3])
        return L.COL_SRC_PROF:format(ProfName(), src[2], schematic), nil, nil, src[3]
    elseif kind == "event" then
        return L.COL_SRC_EVENT:format(ns.EventName(ns.EventByKey[src[2]])),
            function() ns.Go("quests", { tab = "events", qid = ns.EventQuests(src[2])[1] }) end, L.COL_ACT_EVENT
    elseif kind == "legacy" then
        return L.COL_SRC_LEGACY:format(src[2])
    elseif kind == "store" then
        return L.COL_SRC_STORE
    elseif kind == "promo" then
        return L.COL_SRC_PROMO
    elseif kind == "zone" then
        return L.COL_SRC_ZONE:format(ns.ZoneName and ns.ZoneName(src[2]) or "")
    elseif kind == "dungeon" then
        local d = ns.DungeonByKey and ns.DungeonByKey[src[2]]
        if not d then return "" end
        return L.COL_SRC_DUNGEON:format(ns.DungeonName(d)), function() ns.OpenDungeon(d) end, L.COL_ACT_DUNGEON
    elseif kind == "raid" then
        for _, raid in ipairs(ns.Raids or {}) do
            if raid.key == src[2] then
                return L.COL_SRC_RAID:format(ns.DungeonName(raid)), function() ns.OpenRaid(raid) end, L.COL_ACT_RAID
            end
        end
        return ""
    elseif kind == "note" then
        return L[src[2]] or ""
    elseif kind == "container" then
        return L.COL_SRC_CONTAINER:format(ns.ItemInfo(src[2]).name or ("#" .. src[2])), nil, nil, src[2]
    elseif kind == "craft" then
        return L.COL_SRC_CRAFT
    elseif kind == "raredrop" then
        return L.COL_SRC_RAREDROP
    elseif kind == "rep" then
        local text = L.COL_SRC_REP:format(ns.FactionName(src[2]), _G["FACTION_STANDING_LABEL" .. src[3]] or src[3])
        return text, function() ns.Go("character", { tab = "rep", faction = src[2] }) end, L.COL_ACT_REP
    elseif kind == "class" then
        local names = LOCALIZED_CLASS_NAMES_MALE or {}
        return L.COL_SRC_CLASS:format(names[src[2]] or src[2])
    elseif kind == "edition" then
        return L[src[2]]
    elseif kind == "journal" then
        return L.COL_SRC_UNKNOWN
    elseif kind == "spots" then
        local mapID = src[2]
        local text = L.COL_SRC_SPOTS:format(#src - 2, ns.ZoneName and ns.ZoneName(mapID) or "")
        return text, function() MarkSpots(mapID, src, 3, L.COL_SPOT_TITLE) end, L.COL_ACT_MARK
    end
    return ""
end

-- El primer paso que no es una nota: da la familia y la línea bajo el nombre
local function FirstStep(c)
    for _, src in ipairs(c.src) do if src[1] ~= "note" then return src end end
end
function ns.CollectibleSummary(c)
    local src = FirstStep(c)
    return src and (ns.CollectibleLine(src)) or ""
end

-- { { título, cuántos tienes, los suyos }, ... }: en cada familia, primero los que te faltan
function ns.CollectibleGroups(list)
    local groups, out = {}, {}
    for _, have in ipairs({ false, true }) do
        for _, c in ipairs(list) do
            if ns.CollectibleOwned(c) == have then
                local src = FirstStep(c)
                local key = src and FAMILY[src[1]] or "LOOT_OTHER"
                groups[key] = groups[key] or { L[key], 0, {} }
                groups[key][2] = groups[key][2] + (have and 1 or 0)
                table.insert(groups[key][3], c)
            end
        end
    end
    for _, key in ipairs(ORDER) do out[#out + 1] = groups[key] end
    return out
end

-- "Que hace": las lineas de Uso / Equipar de su tooltip (del juego, en su idioma)
local function UseText(id)
    if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return nil end
    local ok, info = pcall(C_TooltipInfo.GetItemByID, id)
    if not (ok and type(info) == "table" and type(info.lines) == "table") then return nil end
    local out = {}
    for _, line in ipairs(info.lines) do
        local t = line.leftText
        if type(t) == "string" and ((ITEM_SPELL_TRIGGER_ONUSE and t:find(ITEM_SPELL_TRIGGER_ONUSE, 1, true) == 1)
            or (ITEM_SPELL_TRIGGER_ONEQUIP and t:find(ITEM_SPELL_TRIGGER_ONEQUIP, 1, true) == 1)) then
            out[#out + 1] = t
        end
    end
    return #out > 0 and table.concat(out, "\n") or nil
end

-- Lo de la ficha: nombre, icono, calidad, objeto o hechizo, modelo y que hace
function ns.CollectibleInfo(c)
    local out = { name = ns.CollectibleName(c), display = c.display, itemID = c.id }
    if c.id then
        local info = ns.ItemInfo(c.id)
        out.icon, out.quality, out.use = info.icon, info.quality, UseText(c.id)
    elseif c.mount then
        local _, icon, _, _, spellID = MountInfo(c.mount)
        out.icon, out.spellID = icon, spellID
        local mj = C_MountJournal
        if mj and mj.GetMountInfoExtraByID then
            local ok, d, description = pcall(mj.GetMountInfoExtraByID, c.mount)
            if ok then out.display, out.use = out.display or (type(d) == "number" and d > 0 and d or nil), description end
        end
    else
        local _, icon, _, description, d = PetInfo(c.pet)
        out.icon, out.display, out.use = icon, out.display or (type(d) == "number" and d > 0 and d or nil), description
    end
    if type(out.use) ~= "string" or out.use == "" then out.use = nil end
    return out
end
function ns.CollectibleProgress(cat)
    local list, have = ns.CollectibleList(cat), 0
    for _, c in ipairs(list) do if ns.CollectibleOwned(c) then have = have + 1 end end
    return have, #list
end
