local _, ns = ...
local L = ns.L

-- ==========================================
-- BOTON DEL MINIMAPA (LibDataBroker + LibDBIcon)
-- ==========================================
-- Clic izquierdo: ventana. Clic derecho: opciones. Mayus + clic derecho: seguimiento.
-- Si faltan las librerias no hay boton y el addon sigue funcionando con /dqa.

-- Imagenes del addon (img/*.tga, 32 bits con alfa, lado potencia de 2)
ns.IMG = "Interface\\AddOns\\DungeonQuestAtlas\\img\\"
ns.LOGO = ns.IMG .. "logo_dqa"
local NAME = "DungeonQuestAtlas"
local icon

function ns.CreateMinimapButton()
    local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
    icon = LibStub and LibStub("LibDBIcon-1.0", true)
    if not (LDB and icon) then return end

    local launcher = LDB:NewDataObject(NAME, {
        type = "launcher",
        icon = ns.LOGO, -- el logo del addon, como en la ventana
        OnClick = function(_, button)
            if button == "RightButton" and IsShiftKeyDown() then ns.ShowRunTracker()
            elseif button == "RightButton" then ns.OpenOptions() else ns.ToggleMainFrame() end
        end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine("|cffd597ffDungeon Quest Atlas|r |cff00ccffForever|r")
            tooltip:AddLine(L.MM_PENDING:format(ns.PendingInRange()), 1, 1, 1)
            tooltip:AddLine(" ")
            tooltip:AddLine(L.MM_LEFT, 0.8, 0.8, 0.8)
            tooltip:AddLine(L.MM_RIGHT, 0.8, 0.8, 0.8)
            tooltip:AddLine(L.MM_SHIFT_RIGHT, 0.8, 0.8, 0.8)
        end,
    })
    if not icon:IsRegistered(NAME) then icon:Register(NAME, launcher, ns.db.minimap) end
end

function ns.UpdateMinimapButton()
    if not icon then return end
    if ns.db.minimap.hide then icon:Hide(NAME) else icon:Show(NAME) end
end

-- ==========================================
-- MENU DE ADDONS DEL MINIMAPA Y TECLAS
-- ==========================================
-- La entrada del addon en el menu de addons del minimapa (registrada abajo):
-- los mismos clics y el mismo tooltip que el boton.
function DungeonQuestAtlas_OnAddonCompartmentClick(_, button)
    if button == "RightButton" and IsShiftKeyDown() then ns.ShowRunTracker()
    elseif button == "RightButton" then ns.OpenOptions() else ns.ToggleMainFrame() end
end

function DungeonQuestAtlas_OnAddonCompartmentEnter(_, frame)
    GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
    GameTooltip:AddLine("|cffd597ffDungeon Quest Atlas|r |cff00ccffForever|r")
    GameTooltip:AddLine(L.MM_PENDING:format(ns.PendingInRange()), 1, 1, 1)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.MM_LEFT, 0.8, 0.8, 0.8)
    GameTooltip:AddLine(L.MM_RIGHT, 0.8, 0.8, 0.8)
    GameTooltip:AddLine(L.MM_SHIFT_RIGHT, 0.8, 0.8, 0.8)
    GameTooltip:Show()
end

function DungeonQuestAtlas_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end

-- Se registra desde aqui y no con ## AddonCompartmentFunc: el menu usa el ## Title
-- entero, "Dungeon Quest Atlas Forever" no cabe en su ancho y el icono salia descolocado
if AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon then
    AddonCompartmentFrame:RegisterAddon({
        text = "|cffd597ffDungeon Quest Atlas|r",
        icon = "Interface\\AddOns\\DungeonQuestAtlas\\img\\logo_dqa",
        func = function(_, input) DungeonQuestAtlas_OnAddonCompartmentClick(nil, input and input.buttonName) end,
        funcOnEnter = function(button) DungeonQuestAtlas_OnAddonCompartmentEnter(nil, button) end,
        funcOnLeave = DungeonQuestAtlas_OnAddonCompartmentLeave,
    })
end

-- Nombres de Bindings.xml en Opciones > Atajos de teclado (en el idioma del juego)
BINDING_HEADER_DUNGEONQUESTATLAS = "Dungeon Quest Atlas"
BINDING_NAME_DUNGEONQUESTATLAS_TOGGLE = L.BINDING_TOGGLE
BINDING_NAME_DUNGEONQUESTATLAS_ITEM = L.BINDING_ITEM
BINDING_NAME_DUNGEONQUESTATLAS_ROLLS = L.ROLLS_TITLE
BINDING_NAME_DUNGEONQUESTATLAS_TRACKER = L.BINDING_TRACKER
