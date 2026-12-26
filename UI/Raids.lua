local _, ns = ...

-- "1 dia 6 h 12 min 30 s" en el idioma del cliente (SecondsToTime del juego)
function ns.FormatCountdown(left)
    left = math.max(0, math.floor(left))
    if SecondsToTime then
        local ok, text = pcall(SecondsToTime, left, false, false, 4)
        if ok and type(text) == "string" and text ~= "" then return text end
    end
    local f = math.floor
    return ("%d:%02d:%02d:%02d"):format(f(left / 86400), f(left % 86400 / 3600), f(left % 3600 / 60), left % 60)
end

-- Misiones del requisito de acceso de tu faccion (o nil si la banda o mazmorra no lo pide)
function ns.RaidAttunement(raid, faction)
    local a = raid and raid.attunement
    if not a then return end
    return a.Both or a[faction] or a[faction == "Horde" and "Horde" or "Alliance"]
end

-- ------------------------------------------
-- Progreso de la semana (el guardado de banda del juego)
-- ------------------------------------------
-- GetSavedInstanceInfo / GetSavedInstanceEncounterInfo (lo que ensena la ventana de Info de banda).
-- La banda se reconoce por su instanceID (valor 14) o su nombre; cada encuentro, por el nombre del
-- jefe (ingles, del juego o boss.encounter, el del encuentro si es otro) y, si no casa ninguno, por
-- su puesto en raid.encounterOrder. Se pide al abrir la ventana (RequestRaidInfo) y llega con
-- UPDATE_INSTANCE_INFO.
local function Norm(text)
    if type(text) ~= "string" then return "" end
    return (text:lower():gsub("\226\128\153", "'"):gsub("^the%s+", ""))
end

local weekCache
local function ReadWeek()
    weekCache = {}
    if not (GetNumSavedInstances and GetSavedInstanceInfo) then return end
    local okN, count = pcall(GetNumSavedInstances)
    for i = 1, okN and tonumber(count) or 0 do
        local info = { pcall(GetSavedInstanceInfo, i) }
        local name, reset, locked, encounters, instanceID = info[2], tonumber(info[4]), info[6], tonumber(info[12]) or 0, info[15]
        if info[1] and locked and (not reset or reset > 0) then
            for _, raid in ipairs(ns.Raids or {}) do
                if (raid.instanceID and instanceID == raid.instanceID) or Norm(name) == Norm(raid.name)
                        or Norm(name) == Norm(ns.DungeonName(raid)) then
                    local byName = {}
                    for b, boss in ipairs(raid.bosses or {}) do
                        if not boss.kind then
                            for _, n in ipairs({ boss.name, ns.BossName and ns.BossName(boss), boss.encounter }) do
                                if Norm(n) ~= "" then byName[Norm(n)] = b end
                            end
                        end
                    end
                    local order = raid.encounterOrder
                    local week = { killed = {}, count = 0, total = encounters }
                    for j = 1, encounters do
                        local ok, bossName, _, isKilled = pcall(GetSavedInstanceEncounterInfo, i, j)
                        if ok and isKilled then
                            week.count = week.count + 1
                            local b = byName[Norm(bossName)]
                            -- bossCount: sin el opcional del final (Umbrinoth)
                            if not b and order and (#order == encounters or raid.bossCount == encounters) then b = byName[Norm(order[j])] end
                            if b then week.killed[b] = true end
                        end
                    end
                    weekCache[raid.key] = week
                end
            end
        end
    end
end

-- { killed = { [indice del jefe] = true }, count, total } de esta semana
-- Sin guardado y con la banda abierta: 0 de sus jefes (el juego solo da guardado tras el primer jefe)
function ns.RaidWeek(raid)
    if not weekCache then ReadWeek() end
    if not raid then return end
    local week = weekCache[raid.key]
    if week then return week end
    if raid.bossCount and raid.unlockAt and time() >= raid.unlockAt then
        return { killed = {}, count = 0, total = raid.bossCount }
    end
end

local weekEvents = CreateFrame("Frame")
weekEvents:RegisterEvent("UPDATE_INSTANCE_INFO")
weekEvents:SetScript("OnEvent", function()
    weekCache = nil
    if ns.RefreshUI then ns.RefreshUI() end
end)

-- Misiones de la banda. De las de Tier 1, solo las de tu clase (las otras no puedes cogerlas)
function ns.RaidQuests(raid)
    local ids = {}
    for _, id in ipairs(raid.quests and ns.DungeonQuests(raid, ns.FactionFilter()) or {}) do
        if ns.IsForMe(ns.Quests[id]) then ids[#ids + 1] = id end
    end
    return ids
end

-- Visor del modelo. ModelScene (el del Diario de Retail): la camara se coloca a mano.
-- Con PlayerModel la pone el propio modelo y en los enormes (Onyxia) mira desde abajo;
-- ni SetPitch ni SetPosition lo arreglan. Aqui mira al centro del modelo desde un poco
-- por encima (PITCH) y a la distancia que hace caber su caja entera. Los dos visores
-- tienen Load(display), Reset() y Rotate(dx); el PlayerModel queda de respaldo.
local PITCH, YAW = 0.32, 0.6 -- radianes: camara inclinada hacia abajo; jefe de tres cuartos
local FRAME_MARGIN = 1.1 -- aire alrededor del modelo

-- Caja del modelo como seis numeros (la API actual da dos vectores), o nil si aun carga
local function BoundingBox(actor)
    local x1, y1, z1, x2, y2, z2 = actor:GetActiveBoundingBox()
    if type(x1) == "table" and type(y1) == "table" then
        x1, y1, z1, x2, y2, z2 = x1.x, x1.y, x1.z, y1.x, y1.y, y1.z
    end
    if type(x1) == "number" and type(z2) == "number" and z2 > z1 then return x1, y1, z1, x2, y2, z2 end
end

local function CreateSceneModel(panel)
    local model = CreateFrame("ModelScene", nil, panel)
    local actor = model:CreateActor()
    -- Girar alrededor del centro del modelo, no de sus patas: si no, se sale del recuadro al girar
    local centered = actor.SetUseCenterForOrigin ~= nil
    if centered then actor:SetUseCenterForOrigin(true, true, true) end
    -- Una escena nueva no trae luz: de frente y por arriba
    if model.SetLightVisible then
        model:SetLightVisible(true)
        if model.SetLightDirection then model:SetLightDirection(1, 0, -0.6) end
        if model.SetLightAmbientColor then model:SetLightAmbientColor(0.75, 0.75, 0.75) end
        if model.SetLightDiffuseColor then model:SetLightDiffuseColor(0.85, 0.85, 0.85) end
    end
    model.zoom, model.yaw = 1, YAW
    -- true si ya pudo encuadrar (el modelo tarda en cargar: se reintenta en OnUpdate)
    function model:ApplyView()
        local x1, y1, z1, x2, y2, z2 = BoundingBox(actor)
        if not x1 then return false end
        -- La esfera que envuelve la caja: cabe entera gire como gire (alas incluidas)
        local radius = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2 + (z2 - z1) ^ 2) / 2
        -- El campo de vision es el vertical; si el recuadro es mas alto que ancho, manda el horizontal
        local fov = (self.GetCameraFieldOfView and self:GetCameraFieldOfView()) or 0.8
        local w, h = self:GetSize()
        if w and h and h > 0 and w < h then fov = 2 * math.atan(math.tan(fov / 2) * w / h) end
        local distance = radius / math.sin(fov / 2) * FRAME_MARGIN * self.zoom
        -- Con el modelo centrado en su origen, la camara mira a (0, 0, 0); si no, al centro de la caja
        local cz = centered and 0 or (z1 + z2) / 2
        -- Como OrbitCameraMixin: la camara, detras del objetivo segun su orientacion
        self:SetCameraOrientationByYawPitchRoll(0, PITCH, 0)
        -- shift: { izquierda, arriba } en radios del modelo, para los que no tienen el origen en medio
        local shift = self.shift or {}
        self:SetCameraPosition(-math.cos(PITCH) * distance, (shift[1] or 0) * radius,
            cz + math.sin(PITCH) * distance + (shift[2] or 0) * radius)
        actor:SetYaw(math.pi + self.yaw) -- yaw 0 mira hacia +x, lejos de la camara
        return true
    end
    function model:Load(display, zoom, shift)
        self.zoom, self.yaw, self.shift = zoom or 1, YAW, shift
        actor:SetModelByCreatureDisplayID(display)
        self.pending = not self:ApplyView()
    end
    function model:Zoom(delta)
        self.zoom = math.max(0.15, math.min(1.8, self.zoom - delta * 0.1))
        self:ApplyView()
    end
    function model:Rotate(dx)
        self.yaw = self.yaw + dx
        actor:SetYaw(math.pi + self.yaw)
    end
    function model:Tick()
        if self.pending then self.pending = not self:ApplyView() end
    end
    return model
end

local function CreatePlayerModel(panel)
    local model = CreateFrame("PlayerModel", nil, panel)
    model:SetScript("OnModelLoaded", function(self)
        self:SetPortraitZoom(0)
        self:SetCamDistanceScale(self.distance)
    end)
    function model:Load(display)
        self.distance, self.facing = 2, YAW
        self:ClearModel()
        self:SetDisplayInfo(display)
        self:SetPortraitZoom(0)
        self:SetCamDistanceScale(self.distance)
        self:SetFacing(self.facing)
    end
    function model:Zoom(delta)
        self.distance = math.max(0.5, math.min(6, self.distance - delta * 0.3))
        self:SetCamDistanceScale(self.distance)
    end
    function model:Rotate(dx)
        self.facing = self.facing + dx
        self:SetFacing(self.facing)
    end
    function model:Tick() end
    return model
end

ns.CreateSceneModel, ns.CreatePlayerModel = CreateSceneModel, CreatePlayerModel
