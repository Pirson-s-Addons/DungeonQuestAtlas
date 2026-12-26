local _, ns = ...

-- La tienes: puesta, en las bolsas o en el banco
function ns.HasTierPiece(id)
    local equipped = (C_Item and C_Item.IsEquippedItem) or _G.IsEquippedItem
    if equipped and equipped(id) then return true end
    local count = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
    return count and (count(id, true) or 0) > 0 or false
end

-- Nombre del conjunto: el del juego si lo da (setID del objeto), si no el ingles
local function SetName(set, class)
    local list = set[class]
    local get = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
    local setID = list and select(16, get(list[1]))
    local info = setID and C_Item and C_Item.GetItemSetInfo and C_Item.GetItemSetInfo(setID)
    if type(info) == "string" and info ~= "" then return info end
    return list and list.name or ""
end
-- set: { id, id..., name = "ingles" }
function ns.TierSetName(set) return SetName({ set }, 1) end
