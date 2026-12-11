local _, ns = ...
local L = ns.L

-- ==========================================
-- PORTADA: cuadricula de mazmorras
-- ==========================================
-- Como la pestana Mazmorras de la Guia de aventuras: una tarjeta por mazmorra
-- con su arte (Core/Journal.lua, "card"), el marco del boton de instancia del
-- Diario y el nombre en dorado. Debajo del nombre, sus niveles en el color de
-- su dificultad, "Nueva" si es de Forever y las misiones hechas ("! 3/7"; la
-- marca verde si estan todas). Las filas de la lista llevan COLS tarjetas.

-- Columnas, tamano de tarjeta y titulo: ns.GridLayout al montar la cuadricula (2 a 5 por fila)
local COLS, CARD_W, CARD_H, GAP_X, TITLE, OFFSET_X, BANNER = 3, 236, 130, 14, 18, 0, false
local GAP_Y = 12
local GREEN = "|cff40c040"

local function CreateCard(row, onSelect)
    local card = CreateFrame("Button", nil, row)
    card:SetSize(CARD_W, CARD_H)
    -- El marco del boton de instancia debajo y la ilustracion encima, dentro de
    -- su borde: si el centro del marco no es transparente, no la tapa
    local frame = card:CreateTexture(nil, "BACKGROUND")
    frame:SetAllPoints()
    ns.SetEJTexture(frame, "InstanceButton")
    card.art = card:CreateTexture(nil, "BORDER")
    card.art:SetPoint("TOPLEFT", 6, -6)
    card.art:SetPoint("BOTTOMRIGHT", -6, 6)
    -- Oscura abajo, para leer los niveles y el progreso
    local shade = card:CreateTexture(nil, "ARTWORK")
    shade:SetAllPoints(card.art)
    if CreateColor and shade.SetGradient then
        shade:SetColorTexture(1, 1, 1, 1)
        shade:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.6), CreateColor(0, 0, 0, 0)) -- el arte, mas vivo
    else
        shade:SetColorTexture(0, 0, 0, 0.35)
    end
    local hl = card:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    ns.SetEJTexture(hl, "DungeonButtonHighlight")
    hl:SetBlendMode("ADD")
    -- Completada (todas sus misiones): el marco brilla en dorado
    card.doneGlow = card:CreateTexture(nil, "OVERLAY", nil, -1)
    card.doneGlow:SetAllPoints()
    ns.SetEJTexture(card.doneGlow, "DungeonButtonHighlight")
    card.doneGlow:SetBlendMode("ADD")
    card.doneGlow:SetVertexColor(1, 0.75, 0.2)
    card.doneGlow:SetAlpha(0.55)

    -- Nombre centrado y grande, en la fuente de los titulos de la Guia (Morpheus
    -- en los idiomas que la tienen)
    card.name = card:CreateFontString(nil, "OVERLAY", "QuestTitleFontBlackShadow")
    ns.SetTitleFont(card.name, TITLE)
    -- De 3 a 5 por fila: la experiencia abajo a la derecha y el progreso de misiones justo
    -- encima (UpdateCard). Con 2 (banner) lo coloca ns.MakeBannerCard.
    card.name:SetPoint("TOPLEFT", 8, -14)
    card.name:SetPoint("TOPRIGHT", -8, -14)
    card.name:SetJustifyH("CENTER")
    card.name:SetMaxLines(2)
    card.name:SetTextColor(1, 0.82, 0)
    card.info = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.info:SetPoint("BOTTOMLEFT", 12, 11)
    card.progress = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    card.progress:SetPoint("BOTTOMRIGHT", -12, 11)
    -- Nivel al que llegas con sus misiones (ns.PredictXP)
    -- Pildora oscura con borde: "[PE] +40.000 PE  ▲ Nivel 45" (con 5 por fila, "▲ 45" o "+12k")
    local chip = CreateFrame("Frame", nil, card, BackdropTemplateMixin and "BackdropTemplate" or nil)
    chip:SetHeight(20)
    chip:SetPoint("BOTTOMRIGHT", -8, 7)
    if chip.SetBackdrop then
        chip:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } })
        chip:SetBackdropColor(0, 0, 0, 0.8)
        chip:SetBackdropBorderColor(0.8, 0.65, 0.3, 0.9)
    end
    chip.text = chip:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    chip.text:SetPoint("CENTER", 0, 0)
    card.xp = chip
    -- Modo aventura: candado sobre la ilustracion apagada (UI/JournalMode.lua)
    card.lock = card:CreateTexture(nil, "OVERLAY")
    card.lock:SetSize(34, 34)
    card.lock:SetPoint("CENTER", 0, -8)
    card.lock:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-LOCK")
    -- Escudo de Legado (ns.LegacyAccount, UI/JournalMode.lua): la mazmorra cuenta para un desafio
    -- de Legado de la cuenta; encendido si algun personaje la completo, gris si no
    card.legacy = card:CreateTexture(nil, "OVERLAY", nil, 2)
    card.legacy:SetSize(22, 26)
    if not (card.legacy.SetAtlas and pcall(card.legacy.SetAtlas, card.legacy, "Legacy-Tree-Frame-Points-Icon")) then
        card.legacy:SetTexture("Interface\\Icons\\Achievement_General")
    end
    if BANNER then card.legacy:SetPoint("RIGHT", -10, 0) else card.legacy:SetPoint("TOPRIGHT", -7, -7) end
    card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    card.padAlt = "PAD_HIDE" -- con mando (UI/GamepadNav.lua): que hace el clic derecho
    card:SetScript("OnClick", function(self, button)
        if button == "RightButton" and IsShiftKeyDown() and ns.IsDungeonLocked(self.dungeon) then
            GameTooltip:Hide()
            return ns.MarkDungeonDone(self.dungeon) -- hecha antes de instalar el addon
        end
        if button == "RightButton" then -- ocultarla (o volver a mostrarla) en este personaje
            local hidden = ns.char.hiddenDungeons
            hidden[self.dungeon.key] = not hidden[self.dungeon.key] or nil
            GameTooltip:Hide()
            return ns.RefreshUI()
        end
        if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_SPELLBOOK_OPEN) end
        onSelect(self.dungeon)
    end)
    card:SetScript("OnEnter", function(self)
        local d = self.dungeon
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.DungeonName(d), 1, 0.82, 0)
        GameTooltip:AddLine(L.LEVEL .. " " .. d.minLevel .. "–" .. d.maxLevel, 1, 1, 1)
        local hideHint = ns.char.hiddenDungeons[d.key] and L.CARD_UNHIDE_HINT or L.CARD_HIDE_HINT
        if ns.IsDungeonLocked(d) then
            GameTooltip:AddLine(L.RPG_LOCKED, 1, 0.3, 0.3)
            GameTooltip:AddLine(ns.LockedHint(d), 1, 1, 1, true)
            if ns.db.rpgShowQuests then GameTooltip:AddLine(L.RPG_PEEK_HINT, 0.6, 0.85, 0.6, true) end
            GameTooltip:AddLine(L.RPG_MARK_DONE_HINT, 0.5, 0.5, 0.5, true)
            GameTooltip:AddLine(hideHint, 0.5, 0.5, 0.5)
            return GameTooltip:Show()
        end
        local done, total = ns.DungeonProgress(d, ns.FactionFilter())
        if total > 0 then GameTooltip:AddLine(L.PROGRESS:format(done, total), 1, 1, 1)
        elseif ns.char.unlocked[d.key] then GameTooltip:AddLine(L.LAST_BOSS_KILLED, 0.25, 1, 0.25) end
        local legacy = ns.LegacyAccount and ns.db.legacyShield and ns.LegacyAccount().ach[d.key]
        if legacy then
            local done = ns.LegacyAccount().done[d.key]
            GameTooltip:AddLine(done and L.LEGACY_DONE or L.LEGACY_TODO, done and 0.25 or 0.6, done and 1 or 0.6, done and 0.25 or 0.6)
            for _, a in ipairs(legacy) do
                if a.name ~= "" then GameTooltip:AddLine("  " .. L.LEGACY_ACH:format(a.name), 0.8, 0.8, 0.8, true) end
            end
        end
        local reals, realTotal = ns.RealCount(d)
        if realTotal > 0 then GameTooltip:AddLine(L.REAL_TODAY:format(ns.RealName(), reals, realTotal), 1, 0.82, 0) end
        local killed, bosses = ns.BossKillProgress(d)
        if killed > 0 then GameTooltip:AddLine(L.BOSSES_PROGRESS:format(killed, bosses), 1, 0.4, 0.4) end
        local p = ns.PredictXP(d, ns.FactionFilter())
        if p then
            local lvl, cur, max = UnitLevel("player"), UnitXP("player"), UnitXPMax("player")
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L.XP_NOW:format(lvl, ns.Num(cur), ns.Num(max),
                max > 0 and math.floor(cur / max * 100) or 0), 1, 1, 1)
            GameTooltip:AddLine(L.XP_QUESTS:format(p.count, ns.Num(p.gained)), 1, 0.82, 0)
            GameTooltip:AddLine(L.XP_AFTER:format((p.approx and "~" or "") .. ns.FormatPrediction(p)), 0.25, 1, 0.25)
            local avg = ns.RunXPAverage(d)
            local withMobs = avg and ns.PredictXP(d, ns.FactionFilter(), avg)
            if withMobs then
                GameTooltip:AddLine(L.XP_WITH_MOBS:format(ns.Num(avg), ns.FormatPrediction(withMobs)), 0.7, 0.7, 0.7, true)
            end
        end
        GameTooltip:AddLine(hideHint, 0.5, 0.5, 0.5)
        GameTooltip:Show()
    end)
    card:SetScript("OnLeave", GameTooltip_Hide)
    if BANNER then
        ns.MakeBannerCard(card, TITLE, card.progress, card.info, card.xp)
    end
    ns.AddCardHover(card) -- se ilumina y sube al pasar el raton
    return card
end

local function UpdateCard(card, d)
    card.dungeon = d
    ns.SetDungeonArt(card.art, d, "card")
    ns.CropBannerArt(card.art, card)
    card.name:SetText(ns.DungeonName(d))
    local info = ("|c%s%d–%d|r"):format(ns.LevelColor(d.minLevel, d.maxLevel, UnitLevel("player")), d.minLevel, d.maxLevel)
    if d.isForever then info = info .. "  |cffd597ff" .. L.NEW_TAG .. "|r" end
    local reals, realTotal = ns.RealCount(d)
    if realTotal > 0 then
        info = info .. "  " .. "|T" .. ns.REAL_ICON .. ":14:14:0:0:64:64:5:59:5:59|t" .. (reals == realTotal and "|cff40ff40" or "|cffffffff") .. reals .. "/" .. realTotal .. "|r"
    end
    card.info:SetText(info)
    local done, total = ns.DungeonProgress(d, ns.FactionFilter())
    local progress = ""
    if total > 0 then
        local icon = done == total and ns.StatusMarkup(ns.STATUS_COMPLETED, 14) or ns.StatusMarkup(ns.STATUS_AVAILABLE, 14)
        -- Con el emblema de la faccion de las misiones contadas, delante
        local faction = ns.FactionFilter() or UnitFactionGroup("player")
        progress = icon .. " " .. ns.FactionMarkup(faction, 15) .. " " .. (done == total and GREEN or "|cffffffff") .. done .. "/" .. total .. "|r"
    elseif ns.char.unlocked[d.key] then
        -- Sin misiones para este personaje: la marca de hecha al matar a su jefe final
        progress = ns.StatusMarkup(ns.STATUS_COMPLETED, 14) .. " " .. GREEN .. L.LAST_BOSS_KILLED .. "|r"
    end
    card.progress:SetText(progress)
    card.doneGlow:SetShown(total > 0 and done == total and not ns.IsDungeonLocked(d))
    local p = ns.PredictXP(d, ns.FactionFilter())
    local chip = card.xp
    local locked = ns.IsDungeonLocked(d)
    chip:SetShown(p ~= nil and not locked)
    if not BANNER then -- el progreso encima de la pildora, o abajo del todo si no hay
        card.progress:ClearAllPoints()
        card.progress:SetPoint("BOTTOMRIGHT", -12, chip:IsShown() and 32 or 11)
    end
    if p then
        local icon, up = "|TInterface\\Icons\\XP_Icon:14:14:0:0:64:64:6:58:6:58|t ", p.level > UnitLevel("player")
        local arrow = "|TInterface\\Buttons\\Arrow-Up-Up:14:14|t|cff40ff40"
        local short = p.gained >= 1000 and math.floor(p.gained / 1000 + 0.5) .. "k" or tostring(p.gained)
        -- De mas a menos completo; la primera que quepa al lado de los niveles (abajo a la izquierda)
        local options = {
            icon .. "|cffffffff" .. L.XP_CHIP:format(ns.Num(p.gained)) .. "|r"
                .. (up and ("   " .. arrow .. L.XP_CHIP_UP:format(p.level) .. "|r") or ""),
            icon .. "|cffffffff+" .. short .. "|r" .. (up and ("  " .. arrow .. p.level .. "|r") or ""),
            up and (icon .. arrow .. p.level .. "|r") or (icon .. "|cffffffff+" .. short .. "|r"),
        }
        local room = CARD_W - 12 - (card.info:GetStringWidth() or 0) - 8 - 10 -- margen izq., niveles, hueco, margen der.
        for i, text in ipairs(options) do
            chip.text:SetText(text)
            if chip.text:GetStringWidth() + 16 <= room or i == #options then break end
        end
        chip:SetWidth(chip.text:GetStringWidth() + 16)
    end
    card.art:SetDesaturated(locked)
    card.art:SetVertexColor(locked and 0.4 or 1, locked and 0.4 or 1, locked and 0.4 or 1)
    card.lock:SetShown(locked)
    local account = ns.LegacyAccount and ns.db.legacyShield and ns.LegacyAccount()
    local counts = account and account.ach[d.key] ~= nil or false
    local lit = counts and account.done[d.key] or false
    card.legacy:SetShown(counts)
    card.legacy:SetDesaturated(not lit)
    card.legacy:SetAlpha(lit and 1 or 0.55)
    if not BANNER then -- el nombre, centrado, deja sitio al escudo por los dos lados
        local inset = counts and 30 or 8
        card.name:SetPoint("TOPLEFT", inset, -14)
        card.name:SetPoint("TOPRIGHT", -inset, -14)
    end
    -- Bloqueada: el candado y, con "Ver misiones de las bloqueadas", sus misiones
    if locked and not ns.db.rpgShowQuests then card.progress:SetText("|cffff6060" .. L.RPG_LOCKED .. "|r") end
    card:SetAlpha(ns.IsDungeonHidden(d) and 0.45 or 1) -- oculta, vista con "Mostrar ocultas"
end

function ns.CreateDungeonGrid(parent, onSelect)
    COLS, CARD_W, CARD_H, GAP_X, TITLE, OFFSET_X, BANNER = ns.GridLayout("gridDungeons", 72) -- gridArea de UI/MainFrame.lua
    local list = ns.CreateScrollList(parent, CARD_H + GAP_Y, function(row)
        row.cards = {}
        for i = 1, COLS do
            local card = CreateCard(row, onSelect)
            card:SetPoint("TOPLEFT", OFFSET_X + (i - 1) * (CARD_W + GAP_X), 0)
            row.cards[i] = card
        end
    end, function(row, item)
        for i, card in ipairs(row.cards) do
            card:SetShown(item[i] ~= nil)
            if item[i] then UpdateCard(card, item[i]) end
        end
    end)
    return {
        Refresh = function(_, dungeons)
            local rows = {}
            for i, d in ipairs(dungeons) do
                local r = math.floor((i - 1) / COLS) + 1
                rows[r] = rows[r] or {}
                rows[r][#rows[r] + 1] = d
            end
            list:SetItems(rows)
        end,
    }
end

-- Ancho de la cuadricula (para centrarla)
ns.GRID_WIDTH = 3 * 236 + 2 * 14 -- igual con 2 a 5 tarjetas (ns.GridLayout)
