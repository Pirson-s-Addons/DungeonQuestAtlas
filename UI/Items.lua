local _, ns = ...
local L = ns.L

-- ==========================================
-- OBJETOS: filas de botin del Diario de mazmorras
-- ==========================================
-- Para el botin de los jefes y las recompensas de mision, con el marco de las
-- filas de botin del Diario. Nombre, calidad, icono y tipo los da el cliente,
-- en su idioma; si aun no tiene el objeto, lo pide e ITEM_DATA_LOAD_RESULT
-- refresca la ventana (Core.lua).
-- Raton encima: tooltip (Shift compara con lo equipado). Mayus+clic: enlace al
-- chat. Ctrl+clic: probador.

local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

local function GetItemInfo(id)
    local get = (C_Item and C_Item.GetItemInfo) or _G.GetItemInfo
    return get(id)
end

-- { name, link, quality, icon, kind } o, sin cargar aun, lo que se sepa ya
function ns.ItemInfo(id)
    local name, link, quality, _, _, _, subType, _, equipLoc, icon = GetItemInfo(id)
    if not name then
        if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
        local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
        if instant then _, _, subType, equipLoc, icon = instant(id) end
    end
    -- "Dos manos, Hacha" / "Cuero" / "Pocion": ranura y tipo en el idioma del juego
    local slot = equipLoc and equipLoc ~= "" and _G[equipLoc]
    if slot == "" then slot = nil end -- recetas: hueco "INVTYPE_NON_EQUIP_IGNORE" vacio (", Peleteria")
    local kind = slot and subType and subType ~= "" and slot ~= subType and (slot .. ", " .. subType) or slot or subType
    return { name = name, link = link, quality = quality, icon = icon or QUESTION, kind = kind }
end

-- ------------------------------------------
-- Favoritos (por cuenta): clic derecho en un objeto
-- ------------------------------------------
function ns.IsFavorite(itemID)
    return itemID ~= nil and ns.db ~= nil and ns.db.favorites[itemID] == true
end

function ns.ToggleFavorite(itemID)
    ns.db.favorites[itemID] = not ns.IsFavorite(itemID) or nil
    if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) end
    if GameTooltip:IsShown() and GameTooltip:GetOwner() and GameTooltip:GetOwner().UpdateTooltip then
        GameTooltip:GetOwner():UpdateTooltip()
    end
    ns.RefreshUI()
end

function ns.QualityColor(quality)
    local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    return color and color.hex or "|cffffffff"
end

-- Objetos cuyo tooltip cierra el cliente de Forever (BC_ASSERT "format - mixing of
-- ordered and unordered argument specifications", datos rotos de Blizzard; pcall no
-- sirve): solo nombre y tipo. 273042: botas del Devorador de mana (Dalaran), beta 70291.
local BROKEN_TOOLTIP = { [273042] = true }
ns.BROKEN_TOOLTIP = BROKEN_TOOLTIP

local function ShowTooltip(self)
    if not self.itemID then return end
    if self.glow and ns.glowItem == self.itemID then -- ya lo has encontrado
        ns.glowItem = nil
        self.glow:Hide()
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if BROKEN_TOOLTIP[self.itemID] then
        local item = ns.ItemInfo(self.itemID)
        GameTooltip:AddLine(ns.QualityColor(item.quality) .. (item.name or ("#" .. self.itemID)) .. "|r")
        if item.kind then GameTooltip:AddLine(item.kind, 1, 1, 1) end
    else
        GameTooltip:SetItemByID(self.itemID)
    end
    if ((ns.db and ns.db.autoCompare) or (IsModifiedClick and IsModifiedClick("COMPAREITEMS")))
        and GameTooltip_ShowCompareItem then
        GameTooltip_ShowCompareItem(GameTooltip)
    end
    if self.tipLine then GameTooltip:AddLine(self.tipLine, 0.25, 1, 0.25, true) end
    GameTooltip:AddLine(L.LOOT_HINT, 0.5, 0.5, 0.5, true)
    if ns.IsFavorite then GameTooltip:AddLine(ns.IsFavorite(self.itemID) and L.FAV_REMOVE or L.FAV_ADD, 0.5, 0.5, 0.5, true) end
    GameTooltip:Show()
end

function ns.ShowItemTooltip(owner, itemID, tipLine)
    owner.itemID, owner.tipLine = itemID, tipLine
    ShowTooltip(owner)
end

-- Quien suelta un objeto (mazmorras y bandas): su sitio en el atlas y su nombre. Un jefe o, si no, los bichos de una mazmorra
function ns.BossDrop(itemID)
    local trash
    for _, e in ipairs(ns.ItemSources(itemID) or {}) do
        local boss = e.boss and ns.BossesOf(e.d)[e.boss]
        if boss and boss.kind ~= "trash" then return e, ns.BossName(boss, e.d) end
        trash = trash or boss and e
    end
    if trash then return trash, ns.L.TRASH .. ", " .. ns.DungeonName(trash.d) end
end
