local _, ns = ...

-- ==========================================
-- PIEZAS SUELTAS DEL JUEGO
-- ==========================================
-- Lo que usan las ventanas de fuera (partida, planos, opciones, avisos). Las de la ventana, en UI/Kit.lua.

-- Icono a la izquierda de un boton rojo (UIPanelButtonTemplate), con el texto
-- corrido a su derecha; gris cuando el boton esta apagado. Llamar tras SetText.
function ns.SetButtonIcon(button, icon)
    local size = button:GetHeight() - 8
    local tex = button:CreateTexture(nil, "ARTWORK")
    tex:SetSize(size, size)
    tex:SetPoint("LEFT", 6, 0)
    tex:SetTexture(icon)
    if icon:find("Icons") then tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) end -- sin el borde
    local text = button:GetFontString()
    text:ClearAllPoints()
    text:SetPoint("CENTER", size / 2 + 2, 0)
    button:HookScript("OnEnable", function() tex:SetDesaturated(false) end)
    button:HookScript("OnDisable", function() tex:SetDesaturated(true) end)
    button.icon = tex
end

-- Caja oscura con borde fino (tarjetas de recompensa, placas): la del tooltip
local BORDER = "Interface\\Tooltips\\UI-Tooltip-Border"
function ns.CreateDarkBox(parent, edge)
    local box = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = BORDER, edgeSize = edge or 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    box:SetBackdropColor(0.04, 0.03, 0.02, 0.85)
    box:SetBackdropBorderColor(0.55, 0.45, 0.3)
    return box
end

-- Cambiar el tamano de una ventana manteniendo el clic derecho y arrastrando:
-- a la derecha o arriba crece, a la izquierda o abajo mengua.
-- El centro no se mueve; va de 5 en 5 % y, mientras se arrastra, una placa
-- pequena arriba a la izquierda dice el tamano ("125%"). handles: los marcos donde se puede pulsar
-- (los que reciben el raton); onDone(escala) al soltar, para guardarla.
ns.SCALE_MIN, ns.SCALE_MAX = 0.5, 2

-- Placa del porcentaje: una para todas las ventanas, encima de todo y sin
-- escalar con la ventana (siempre del mismo tamano)
local percent
local function PercentPlaque()
    if percent then return percent end
    percent = ns.CreateDarkBox(UIParent)
    percent:SetParent(UIParent)
    percent:SetSize(84, 28)
    percent:SetFrameStrata("TOOLTIP")
    percent.text = percent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    percent.text:SetPoint("CENTER", 0, 1)
    percent:Hide()
    return percent
end

function ns.EnableRightDragScale(target, handles, onDone)
    local driver = CreateFrame("Frame")
    local x0, y0, s0, cx, cy
    local function Show(scale)
        local p = PercentPlaque()
        p.text:SetText(("%d%%"):format(math.floor(scale * 100 + 0.5)))
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", target, "TOPLEFT", 66, 2) -- junto al retrato, sobre el borde
        p:Show()
    end
    local function Stop()
        driver:SetScript("OnUpdate", nil)
        onDone(target:GetScale())
        -- La placa se queda un momento para leer el tamano final
        if C_Timer then C_Timer.After(0.8, function() if not driver:GetScript("OnUpdate") then PercentPlaque():Hide() end end) end
    end
    for _, handle in ipairs(handles) do
        handle:HookScript("OnMouseDown", function(_, button)
            if button ~= "RightButton" then return end
            x0, y0 = GetCursorPosition()
            s0 = target:GetScale()
            local es = target:GetEffectiveScale()
            cx, cy = target:GetCenter()
            cx, cy = cx * es, cy * es -- en pixeles de pantalla
            Show(s0)
            driver:SetScript("OnUpdate", function()
                if not IsMouseButtonDown("RightButton") then return Stop() end
                local x, y = GetCursorPosition()
                local s = s0 * (1 + ((x - x0) + (y - y0)) / 600)
                s = math.floor(s * 20 + 0.5) / 20 -- de 5 en 5 %
                s = math.max(ns.SCALE_MIN, math.min(ns.SCALE_MAX, s))
                target:SetScale(s)
                local e = target:GetEffectiveScale()
                target:ClearAllPoints()
                target:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx / e, cy / e)
                Show(s)
            end)
        end)
    end
end

-- Color del estado de una mision en los tooltips
ns.STATUS_COLOR = { AVAILABLE = "|cffffd100", IN_LOG = "|cffe0d0b0", READY = "|cffffd100", COMPLETED = "|cff40c040", BLOCKED = "|cffff4040" }

-- Emblemas de faccion del juego: el pequeno del registro de misiones y el
-- redondo del boton de crear comunidad
ns.FACTION_ATLAS = { Alliance = "questlog-questtypeicon-alliance", Horde = "questlog-questtypeicon-horde" }
ns.FACTION_CREST = { Alliance = "communities-create-button-wow-alliance", Horde = "communities-create-button-wow-horde" }

function ns.FactionMarkup(faction, size)
    local atlas = ns.FACTION_ATLAS[faction]
    return atlas and ("|A:%s:%d:%d|a"):format(atlas, size or 16, size or 16) or ""
end

-- Portal de entrada: azul en las mazmorras, verde en las bandas (el mismo atlas en
-- gris y tenido). En el mapa del mundo (UI/MapPins.lua) y en los planos (UI/DungeonMap.lua).
function ns.TintPortal(texture, isRaid)
    texture:SetDesaturated(isRaid and true or false)
    if isRaid then texture:SetVertexColor(0.35, 1, 0.35) else texture:SetVertexColor(1, 1, 1) end
end

-- ScrollFrame con la barra fina del Diario (MinimalScrollBar) pegada a su
-- borde derecho; quien lo crea lo ancla dejando ~18 px a la derecha.
function ns.CreateScrollFrame(parent)
    if ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar then
        local scroll = CreateFrame("ScrollFrame", nil, parent)
        local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
        bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 6, 0)
        bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 6, 0)
        ScrollUtil.InitScrollFrameWithScrollBar(scroll, bar)
        return scroll
    end
    return CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
end
