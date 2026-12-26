local _, ns = ...

local bySet, byItem -- setID -> conjunto; itemID -> conjunto
local function Index()
    if bySet then return end
    bySet, byItem = {}, {}
    for _, s in ipairs(ns.ItemSets) do
        bySet[s[1]] = s
        for i = 3, #s do byItem[s[i]] = s end
    end
end

function ns.ItemSetOf(itemID)
    Index()
    return itemID and byItem[itemID]
end

-- Nombre del conjunto: el del juego si lo da, si no el ingles de los datos
function ns.ItemSetName(set)
    local name = C_Item and C_Item.GetItemSetInfo and C_Item.GetItemSetInfo(set[1])
    return type(name) == "string" and name ~= "" and name or set[2]
end

-- Las piezas que el atlas sabe de donde salen (las demas no estan en Forever)
function ns.ItemSetPieces(set)
    local list = {}
    for i = 3, #set do
        if ns.ItemSources(set[i]) then list[#list + 1] = set[i] end
    end
    return list
end

-- Conjuntos con alguna pieza en esta mazmorra o banda (d: su tabla de Data/Dungeons.lua o Data/Raids.lua)
local cache = {}
function ns.ItemSetsIn(d)
    if cache[d] then return cache[d] end
    local list = {}
    for _, set in ipairs(ns.ItemSets) do
        local here = false
        for i = 3, #set do
            for _, e in ipairs(ns.ItemSources(set[i]) or {}) do
                if e.d == d and not e.quest then here = true break end
            end
            if here then break end
        end
        if here then list[#list + 1] = set end
    end
    cache[d] = list
    return list
end
