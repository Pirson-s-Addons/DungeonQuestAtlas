local _, ns = ...

-- La tienes: puesta, en las bolsas o en el banco
function ns.HasTierPiece(id)
    local equipped = (C_Item and C_Item.IsEquippedItem) or _G.IsEquippedItem
    if equipped and equipped(id) then return true end
    local count = (C_Item and C_Item.GetItemCount) or _G.GetItemCount
    return count and (count(id, true) or 0) > 0 or false
end

-- Un conjunto de Data/TierSets.lua ({ id, id..., name, role }): el nombre que le da el juego (setID del objeto) o, si no, el ingles
function ns.TierSetName(set)
    local get = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
    local setID = get and select(16, get(set[1]))
    local name = setID and C_Item and C_Item.GetItemSetInfo and C_Item.GetItemSetInfo(setID)
    return type(name) == "string" and name ~= "" and name or set.name
end

-- Su clase y, si tiene varios, para que funcion es
local ROLE = { TANK = "roleicon-tiny-tank", HEALER = "roleicon-tiny-healer", MELEE = "roleicon-tiny-dps", CASTER = "roleicon-tiny-dps" }
function ns.TierSetLabel(class, set)
    return ns.ClassLabel(class) .. (set.role and " · " .. ("|A:%s:14:14|a "):format(ROLE[set.role]) .. ns.L["RAIDTIER_ROLE_" .. set.role] or "")
end
