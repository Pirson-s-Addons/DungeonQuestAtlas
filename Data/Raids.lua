local _, ns = ...

-- ==========================================
-- BANDAS Y CONTENIDO ANUNCIADO DE WOW FOREVER
-- ==========================================
-- Lo que Blizzard ha anunciado (hoja de ruta de 2026-09). Lo usan la pestana
-- Bandas (UI/Raids.lua) y "Proximamente" de Viajes (UI/Journeys.lua).
-- Fechas en "AAAA-MM-DD" si se saben; si no, season = "spring2027" / "summer2027".
--
-- ns.Raids: una entrada por banda con nombre conocido.
--   key, name (ingles), size (jugadores), unlock (fecha) o season,
--   isForever (nueva de Forever), instanceID (si se sabe: nombre del juego con
--   GetRealZoneText), bosses = { { name = "..." }, ... } (de la demo de la
--   BlizzCon si no hay lista oficial), bossCount (anunciado)
--   entrance: { mapID, x, y } del portal, para el mapa del mundo (UI/MapPins.lua)
--   zone: "hyjal" (L.RAID_ZONE_HYJAL) o zoneMapID (nombre del juego, ns.ZoneName)
--   bossSource: "demo" (ventana de Legado de la demo de la BlizzCon) o "beta"
--   (datos de la beta recogidos por warcraft.wiki.gg); los dos pueden cambiar.
--   Jefes: npcID / display si se saben (retrato y modelo); loot = { { itemID, % }, ... }.
--   Botin de Forever (10-12-2026): objetos y jefe de la guia de method.gg, cada ID comprobado
--   en la API de tooltips de Wowhead Forever, que da tambien "Dropped by" y el % (cuando lo
--   tiene, manda). Sin %: Wowhead aun no lo ha visto caer; probable = true: una sola fuente.
--   display: el de la tabla de FDJ (STATIC_DISPLAY_IDS), comprobado en CreatureDisplayInfo y
--   CreatureModelData del cliente de Forever (wago.tools, wow_cn_beta): existen todos y su modelo
--   encaja (Onyxia, arana gigante en Khalith, yeti en Chillhowl, gigante de cristal en Amethrax...).
--   kind = "trash": lo que sueltan los bichos (y las recetas). lootSource = "classic": el de
--   WoW Classic, provisional (sale un aviso encima del botin); ya ninguna lo usa.
--   attunement: requisito de acceso. item = la llave; Alliance / Horde = misiones
--   en orden (las que no estan en Data/Quests.lua se anaden abajo, sin pisar).
--   names: nombre por idioma mientras el cliente de Forever no traiga la banda
--   (la build 1.60.1.70338 solo tiene Onyxia: Map y AreaTable de wago.tools).
--   Cumbre de Hyjal: el oficial de TBC (AreaTable 3606 de Retail). Barrow Deeps
--   no tiene nombre oficial en ningun idioma: traduccion nuestra, provisional.
--   Los 10 idiomas sin cliente oficial, en ingles (como los muestra el juego).
-- ns.Upcoming: anuncios sin nombre todavia (bandas y mazmorras por temporada).
--
-- Fuentes: blizzardwatch.com (2026-09-13 y 2026-09-14), icy-veins.com (hoja de
-- ruta), warcraft.wiki.gg (Barrow_Deeps_(instance), Hyjal_Summit_(instance)),
-- wowclassicforever.info/raids/barrow-deeps, Wowhead Forever (npc=10184).

ns.Raids = {
    { key = "BARROW", name = "The Barrow Deeps", size = 10, unlock = "2026-12-09", unlockAt = 1796857200, isForever = true, bossCount = 8,
        names = { esES = "Las Profundidades de los Túmulos", deDE = "Die Grabhügeltiefen",
            frFR = "Les Profondeurs des Tumulus", itIT = "Profondità dei Tumuli", ptBR = "Profundezas dos Túmulos",
            ruRU = "Глубины Курганов", koKR = "무덤 심연", zhCN = "古冢深渊", zhTW = "古塚深淵" },
        -- Jefes del cliente (su logro), en ese orden: Chillhowl sustituye a "Deepscar Matriarch" de
        -- la demo de septiembre. El orden de muerte aun no se sabe.
        -- Tres entradas (guia de Wowhead, 11-12): Monte Hyjal (la misma que da ForeverDungeonJournal 3.0.6),
        -- Cuna del Invierno (junto al intendente de The Watchers) y por dentro de Bastion Fauce Negra (sin
        -- coordenadas). La puerta se abre con el Broche de los Guardianes.
        entrance = { mapID = 2482, x = 70.0, y = 62.0 }, -- Monte Hyjal
        extraEntrances = { { mapID = 1452, x = 52.8, y = 40.4 } }, -- Cuna del Invierno
        zone = "hyjal", bossSource = "beta",
        -- Los tres ultimos jefes, tras la puerta de la Prision de Vord'anaar: se abre con el Broche
        -- de los Guardianes (los cinco fragmentos de los primeros jefes + Intricate Filigree de la
        -- intendente de The Watchers, en Honorable). Guias de skycoach, gamingcy y method.gg (11-12) y
        -- ForeverDungeonJournal 3.0.7; los pasos pueden cambiar. Fragmentos comprobados en Wowhead Forever.
        gate = { faction = 2819, standing = 6, friendly = 5, bosses = { 4, 7, 8 },
            shards = { 277172, 277174, 277179, 277175, 277178 }, statuette = 275985, quest = 97267 },
        bosses = {
            { name = "Chillhowl", npcID = 259867, display = 141938, loot = {
                { 278657, 33.33 }, { 278666, 25 }, { 278611, 16.67 }, { 278616, 16.67 }, { 18204 },
                { 278656 }, { 279493 }, { 278555 }, { 278615 }, { 278607 },
                { 277172, 91.67 },
            } },
            { name = "Khalith the Dreadspinner", npcID = 259902, display = 144154, loot = {
                { 278934, 40 }, { 278938, 40 }, { 279496, 20 }, { 278664 }, { 278936 },
                { 278939 }, { 278942 }, { 278659 }, { 278935 }, { 278660 },
                { 277174, 100 },
            } },
            { name = "Amethrax", npcID = 259907, display = 144670, loot = {
                { 278662, 50 }, { 278921, 50 }, { 278914 }, { 278918 }, { 278920 },
                { 278658 }, { 278919 }, { 278614 }, { 277179, 100 },
            } },
            { name = "Ravus and Darlissa", display = 105317 },
            { name = "Elder Tangleclaw", npcID = 259904, display = 145087, loot = {
                { 278669, 22.22 }, { 278668, 16.67 }, { 278961, 11.11 }, { 278947, 11.11 }, { 278962, 11.11 },
                { 278963, 11.11 }, { 278958 }, { 278960 }, { 278959 }, { 279497 },
                { 277175, 100 },
            } },
            { name = "Well of Sorrow", npcID = 259866, display = 144287, loot = {
                { 278931, 100 }, { 278932 }, { 278928 }, { 278661 }, { 278933 },
                { 278929 }, { 278930 }, { 277178, 100 },
            } },
            { name = "Del'lynar Songwood", npcID = 259911, display = 142070 },
            { name = "Sonya Darkhallow", npcID = 278397, display = 142071 },
            { name = "Trash", kind = "trash", loot = {
                { 279311, 5 }, { 279319, 5 }, { 278992 }, { 279511 }, { 279512 },
                { 12717 }, { 279308 }, { 279322 }, { 279298 }, { 279310 },
                { 279301 }, { 17414 }, { 22393 }, { 17683 }, { 279304, 25 },
                { 275985 }, { 279302, probable = true }, { 279321, probable = true }, { 18291 },
            } },
        } },
    { key = "HYJAL", name = "Hyjal Summit", size = 20, unlock = "2026-12-09", unlockAt = 1796857200, isForever = true, bossCount = 13,
        names = { esES = "La Cima Hyjal", deDE = "Hyjalgipfel", frFR = "Sommet d’Hyjal", itIT = "Sommità di Hyjal",
            ptBR = "Pico Hyjal", ruRU = "Вершина Хиджала", koKR = "하이잘 정상", zhCN = "海加尔峰", zhTW = "海加爾山之巔" },
        -- Portal: guia de Wowhead (11-12), cerca de Nordrassil; ForeverDungeonJournal 3.0.6 lo ponia en 85, 33
        entrance = { mapID = 2482, x = 89.0, y = 32.0 }, -- Monte Hyjal
        zone = "hyjal", bossSource = "beta",
        bosses = {
            { name = "Bandalar", npcID = 249790, display = 136071, loot = {
                { 278208, 19.3 }, { 278206, 17.54 }, { 278207, 15.79 }, { 278214, 15.79 }, { 278213, 14.04 },
                { 278209, 12.28 }, { 278215, 12.28 }, { 278210, 12.28 }, { 278204, 12.28 }, { 278519, 10.53 },
                { 278509, 9.42 }, { 278513, 8.77 }, { 278211, 8.39 }, { 278202, 7.02 }, { 278205, 5.26 },
                { 278212, 5.26 }, { 278203, 5.26 }, { 18202 }, { 278496 },
            } },
            { name = "Time-Lost Battalion", display = 136165, loot = {
                { 278269, 100 }, { 278259, 100 }, { 278254 }, { 278266 }, { 278520 },
                { 278264 }, { 278267 }, { 278526 }, { 278256 }, { 278218 },
                { 278257 }, { 278260 }, { 278263 }, { 278268 }, { 278255 },
                { 278258 }, { 279489 }, { 278539, probable = true },
            } },
            { name = "Old Gloomlurker", npcID = 250070, display = 140148, loot = {
                { 278426, 20.83 }, { 278413, 20.83 }, { 278425, 20.83 }, { 278418, 20.83 }, { 278514, 18.42 },
                { 278416, 16.67 }, { 278419, 14.47 }, { 278424, 12.5 }, { 278420, 12.5 }, { 278227, 8.33 },
                { 278417, 8.33 }, { 278508, 8.33 }, { 278421, 8.33 }, { 278510, 8.33 }, { 278503, 4.17 },
                { 278414, 4.17 }, { 278226 }, { 278422 },
            } },
            { name = "Kathris the Haunted", npcID = 250077, display = 136184, loot = {
                { 279029, 66.67 }, { 279030, 33.33 }, { 279028, 33.33 }, { 278449, 33.33 }, { 278450 },
                { 278229 }, { 278463 }, { 278453 }, { 278445, probable = true },
            } },
            { name = "Elder Minderel", npcID = 253861, display = 138023, loot = {
                { 278313, 100 }, { 278541, 100 }, { 278480 }, { 278312 }, { 278319 },
                { 278317 }, { 278314 }, { 278315 }, { 278316 }, { 278318 },
                { 278542 }, { 278320 },
            } },
            { name = "Council of Thorns", loot = {
                { 278443 }, { 278456 }, { 278455 }, { 278407, probable = true }, -- 278407: solo ForeverDungeonJournal 3.0.7
            } },
            { name = "The Wild King", npcID = 256409, display = 139553, loot = {
                { 279026 }, { 279025 }, { 279024 }, { 280213 }, { 278477 },
            } },
            { name = "Ancient of Decay", npcID = 250076, display = 137771, loot = {
                { 278270, 33.33 }, { 279484, 33.33 }, { 278251, 16.67 }, { 279486, 16.67 }, { 278253, 16.67 },
                { 278247, 16.67 }, { 278511, 16.67 }, { 278248, 16.67 }, { 278236, 16.67 }, { 278238, 16.67 },
                { 278240, 10.34 }, { 279485 }, { 278271 }, { 272403 }, { 278237 },
                { 278250 }, { 278217 }, { 278239 }, { 278216, probable = true },
            } },
            { name = "Sylvestris Dusksong", npcID = 257638, display = 140306, loot = {
                { 278275, 50 }, { 278546, 50 }, { 278220, 50 }, { 18203 }, { 278219 },
                { 278280 }, { 278278 }, { 278277 }, { 278297 }, { 278272 },
                { 278294 }, { 278273 }, { 278274 }, { 278295 }, { 278296 },
            } },
            { name = "Gharalis the Abyssal", npcID = 250075, display = 138177, loot = {
                { 278435, 50 }, { 278428, 50 }, { 279491, 50 }, { 278442, 50 }, { 280206 },
                { 278228 }, { 278432 }, { 278436 }, { 278504 }, { 278430 },
                { 278431 }, { 278433 }, { 278434 }, { 278438 }, { 278439 },
                { 278440 }, { 278441 }, { 279492, probable = true }, { 278545 },
            } },
            { name = "Anara Chillwind", npcID = 249787, display = 136065, loot = {
                { 278221, 33.33 }, { 278304, 33.33 }, { 278303, 33.33 }, { 278305, 28.57 }, { 278524 },
                { 278311 }, { 278299 }, { 278500 }, { 278301 }, { 278302 },
                { 278306 }, { 278309 }, { 278300 }, { 278310 }, { 278307 },
                { 278308 }, { 278538, probable = true },
            } },
            { name = "Tracker Stillwind", npcID = 250074, display = 136167, loot = {
                { 278412, 50 }, { 278390, 50 }, { 279042, 50 }, { 279041 }, { 279040 },
                { 278224 }, { 278451 }, { 278389 }, { 16665, probable = true }, { 278410, probable = true },
            } },
            { name = "Nythus the Dreambound", npcID = 250078, display = 137726, loot = {
                { 278405 }, { 278429 }, { 278475 }, { 278473 }, { 278394 },
                { 278464 }, { 278395 }, { 278461 }, { 278474 },
            } },
            { name = "Trash", kind = "trash", loot = {
                { 279516, probable = true },
            } },
        } },
    { key = "ONYXIA", name = "Onyxia's Lair", size = 40, unlock = "2026-12-09", unlockAt = 1796857200, instanceID = 249, bossCount = 1,
        zoneMapID = 1445, -- Marjal Revolcafango
        -- Portal: AreaTrigger 2848 (wago.tools, wow_classic_era) pasado a la zona con UiMapAssignment
        entrance = { mapID = 1445, x = 52.9, y = 78.2 },
        bosses = { { name = "Onyxia", npcID = 10184, display = 8570, level = 63, loot = {
            { 279033, 65.22 }, { 279032, 56.52 }, { 279031, 52.17 }, { 18422, 50 }, { 18423, 43.48 },
            { 18705, 21.74 }, { 228162, 21.74 }, { 228165, 17.39 }, { 17067, 13.21 }, { 278550, 13.04 },
            { 17078, 7.55 }, { 17068, 5.66 }, { 279047, 4.35 }, { 278548, 4.35 }, { 278549, 4.35 },
            { 278552, 4.35 }, { 18813, 3.77 }, { 17075, 1.89 }, { 18205 }, { 21106 },
            { 17064 }, { 228166 }, { 278551 }, { 15410, 4.35 }, { 22891 },
            { 22890 }, { 17966, 65.96 }, { 278553, 3.77 } } } },
        -- Cadena de Classic (guia de Wowhead Classic); las 30 misiones existen en
        -- Wowhead Forever. Blizzard dijo en una entrevista que las bandas de Forever
        -- no pediran attunement al salir: puede no hacer falta.
        attunement = { item = 16309, itemName = "Drakefire Amulet", warning = "RAID_ATTUNE_WARNING",
            Alliance = { 4182, 4183, 4184, 4185, 4186, 4223, 4224, 4241, 4242, 4264, 4282, 4322, 6402, 6403, 6501, 6502 },
            Horde = { 98325, 4903, 4941, 4974, 6566, 6567, 6568, 6569, 6570, 6584, 6582, 6583, 6585, 6601, 6602 } } },
}

-- Objetos legendarios de Forever (pagina "Objetos legendarios" de Bandas, UI/RaidExtras.lua).
-- Taldramir: anunciado por Blizzard el 04-11-2026 (bastón de sanador; el tooltip de Wowhead Forever da
-- sacerdote, chaman y druida). Como se consigue no esta publicado: las pistas son de los ficheros del
-- juego (icy-veins, warcrafttavern, ForeverDungeonJournal 3.0.7), sin confirmar.
-- clues: { clave de L, accion } (raid: abre la banda; boss: el jefe de esa banda; zone: su uiMap).
ns.Legendaries = {
    { id = 266153, name = "Taldramir, the Whispering Wood", raid = "HYJAL", text = "LEGEND_TALDRAMIR",
        classes = { "PRIEST", "SHAMAN", "DRUID" },
        clues = {
            { "LEGEND_CLUE_RAID", raid = "HYJAL" },
            { "LEGEND_CLUE_BRANCH", raid = "HYJAL", boss = "Sylvestris Dusksong" },
            { "LEGEND_CLUE_CENARION", zone = 1450 }, -- Claro de la Luna
            { "LEGEND_CLUE_UNGORO", zone = 1449 }, -- Crater de Un'Goro
            { "LEGEND_CLUE_CRAFT" },
        } },
}

ns.Upcoming = {
    { season = "spring2027", raids = { 10, 20 }, dungeons = 2 },
    { season = "summer2027", raids = { "revamp", "new" }, dungeons = 2 },
}

-- Novedades de Viajes: lo destacado en la aplicacion de Battle.net (07-11-2026).
-- title / text: claves de L; article: noticia de news.blizzard.com (clic: su direccion
-- para copiarla); ends: dia en que deja de salir (y %s de text, si lo lleva).
ns.News = {
    { title = "NEWS_DROP", text = "NEWS_DROP_TEXT", article = 24317678, ends = "2026-11-13" },
    { title = "NEWS_GUIDE", text = "NEWS_GUIDE_TEXT", article = 24315821 },
    { title = "NEWS_ARMORY", text = "NEWS_ARMORY_TEXT" },
}

-- Misiones de la cadena de Onyxia y sus PNJ de inicio: Wowhead Forever (12-10-2026,
-- /forever/quest= y g_mapperData); 4903 empieza con Warlord Goretooth (guia de
-- Wowhead Classic). Se anaden sin pisar lo que ya hay en Data/Quests.lua y Data/Places.lua.
local attuneQuests = {
    [4182] = { name = "Dragonkin Menace", level = 54, minLevel = 48, faction = "Alliance", starts = { "npc:9562" } },
    [4183] = { name = "The True Masters", level = 54, minLevel = 48, faction = "Alliance", starts = { "npc:9562" } },
    [4184] = { name = "The True Masters", level = 54, minLevel = 48, faction = "Alliance", starts = { "npc:344" } },
    [4185] = { name = "The True Masters", level = 54, minLevel = 48, faction = "Alliance", starts = { "npc:1748" } },
    [4186] = { name = "The True Masters", level = 54, minLevel = 48, faction = "Alliance", starts = { "npc:1748" } },
    [4223] = { name = "The True Masters", level = 54, minLevel = 48, faction = "Alliance", starts = { "npc:344" } },
    [4224] = { name = "The True Masters", level = 54, minLevel = 48, faction = "Alliance", starts = { "npc:9560" } },
    [4241] = { name = "Marshal Windsor", level = 54, minLevel = 48, faction = "Alliance", starts = { "npc:9560" } },
    [4242] = { name = "Abandoned Hope", level = 54, minLevel = 48, faction = "Alliance", starts = { "npc:9023" } },
    [4264] = { name = "A Crumpled Up Note", level = 58, minLevel = 50, faction = "Alliance" },
    [4282] = { name = "A Shred of Hope", level = 58, minLevel = 50, faction = "Alliance", starts = { "npc:9023" } },
    [4322] = { name = "Jail Break!", level = 58, minLevel = 50, faction = "Alliance", starts = { "npc:9023" } },
    [6402] = { name = "Stormwind Rendezvous", level = 60, minLevel = 50, faction = "Alliance", starts = { "npc:9560" } },
    [6403] = { name = "The Great Masquerade", level = 60, minLevel = 50, faction = "Alliance", starts = { "npc:12580" } },
    [6501] = { name = "The Dragon's Eye", level = 60, minLevel = 50, faction = "Alliance", starts = { "npc:1748" } },
    [6502] = { name = "Drakefire Amulet", level = 60, minLevel = 50, faction = "Alliance", starts = { "npc:10929" } },
    [4903] = { name = "Warlord's Command", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:9077" } },
    [4941] = { name = "Eitrigg's Wisdom", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:9077" } },
    [4974] = { name = "For The Horde!", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:4949" } },
    [6566] = { name = "What the Wind Carries", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:4949" } },
    [6567] = { name = "The Champion of the Horde", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:4949" } },
    [6568] = { name = "The Testament of Rexxar", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:10182" } },
    [6569] = { name = "Oculus Illusions", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:11872" } },
    [6570] = { name = "Emberstrife", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:11872" } },
    [6584] = { name = "The Test of Skulls, Chronalis", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:10321" } },
    [6582] = { name = "The Test of Skulls, Scryer", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:10321" } },
    [6583] = { name = "The Test of Skulls, Somnus", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:10321" } },
    [6585] = { name = "The Test of Skulls, Axtroz", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:10321" } },
    [6601] = { name = "Ascension...", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:10321" } },
    [6602] = { name = "Blood of the Black Dragon Champion", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:10182" } },
    -- Barrow Deeps: la estatuilla que sueltan sus bichos (Wowhead Forever: empieza la mision; entrega,
    -- ForeverDungeonJournal 3.0.7). +1500 con The Watchers, una vez.
    [97267] = { name = "Unsullied Owl Statuette", level = 60, minLevel = 60, faction = "Both", starts = { "item:275985" },
        ends = { "name:Thera Duskwhisper" }, repGain = { 2819, 1500 } },
    -- Llave de Scholomance (Data/Dungeons.lua): niveles, PNJ y orden de AzerothCore
    -- (quest_template, creature_queststarter/ender, PrevQuestID); nombres de Wowhead Forever
    [5092] = { name = "Clear the Way", level = 52, minLevel = 50, faction = "Alliance", starts = { "npc:10838" }, ends = { "npc:10838" } },
    [5097] = { name = "All Along the Watchtowers", level = 56, minLevel = 50, faction = "Alliance", starts = { "npc:10838" }, ends = { "npc:10838" } },
    [5533] = { name = "Scholomance", level = 55, minLevel = 55, faction = "Alliance", starts = { "npc:10838" }, ends = { "npc:11056" } },
    [5537] = { name = "Skeletal Fragments", level = 57, minLevel = 55, faction = "Alliance", starts = { "npc:11056" }, ends = { "npc:11056" } },
    [5538] = { name = "Mold Rhymes With...", level = 57, minLevel = 55, faction = "Alliance", starts = { "npc:11056" }, ends = { "npc:5411" } },
    [5801] = { name = "Fire Plume Forged", level = 57, minLevel = 55, faction = "Alliance", starts = { "npc:5411" }, ends = { "npc:11056" } },
    [5803] = { name = "Araj's Scarab", level = 60, minLevel = 55, faction = "Alliance", starts = { "npc:11056" }, ends = { "npc:11056" } },
    [5505] = { name = "The Key to Scholomance", level = 60, minLevel = 55, faction = "Alliance", rewards = { 13704 }, starts = { "npc:11056" }, ends = { "npc:11056" } },
    [5096] = { name = "Scarlet Diversions", level = 53, minLevel = 50, faction = "Horde", starts = { "npc:10837" }, ends = { "npc:10837" } },
    [5098] = { name = "All Along the Watchtowers", level = 56, minLevel = 50, faction = "Horde", starts = { "npc:10837" }, ends = { "npc:10837" } },
    [838] = { name = "Scholomance", level = 55, minLevel = 55, faction = "Horde", starts = { "npc:10837" }, ends = { "npc:11057" } },
    [964] = { name = "Skeletal Fragments", level = 57, minLevel = 55, faction = "Horde", starts = { "npc:11057" }, ends = { "npc:11057" } },
    [5514] = { name = "Mold Rhymes With...", level = 57, minLevel = 55, faction = "Horde", starts = { "npc:11057" }, ends = { "npc:5411" } },
    [5802] = { name = "Fire Plume Forged", level = 57, minLevel = 55, faction = "Horde", starts = { "npc:5411" }, ends = { "npc:11057" } },
    [5804] = { name = "Araj's Scarab", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:11057" }, ends = { "npc:11057" } },
    [5511] = { name = "The Key to Scholomance", level = 60, minLevel = 55, faction = "Horde", rewards = { 13704 }, starts = { "npc:11057" }, ends = { "npc:11057" } },
}
local attunePlaces = {
    ["item:275985"] = { itemID = 275985 },
    ["name:Thera Duskwhisper"] = { name = "Thera Duskwhisper", mapID = 1452, x = 52.9, y = 40.4 },
    -- Scholomance: aparicion de AzerothCore (creature.sql) pasada a la zona con UiMapAssignment
    ["npc:10837"] = { npcID = 10837, name = "High Executor Derrington", mapID = 1422, x = 26.5, y = 56.0 },
    ["npc:11056"] = { npcID = 11056, name = "Alchemist Arbington", mapID = 1422, x = 42.7, y = 83.8 },
    ["npc:11057"] = { npcID = 11057, name = "Apothecary Dithers", mapID = 1422, x = 26.7, y = 56.3 },
    ["npc:5411"] = { npcID = 5411, name = "Krinkle Goodsteel", mapID = 1446, x = 51.5, y = 28.8 },
    ["npc:10182"] = { npcID = 10182, name = "Rexxar", mapID = 1443, x = 49.2, y = 50.2 },
    ["npc:10321"] = { npcID = 10321, name = "Emberstrife", mapID = 1445, x = 56.6, y = 87.6 },
    ["npc:10929"] = { npcID = 10929, name = "Haleh", mapID = 1452, x = 54.4, y = 51.2 },
    ["npc:11872"] = { npcID = 11872, name = "Myranda the Hag", mapID = 1422, x = 50.8, y = 77.8 },
    ["npc:12580"] = { npcID = 12580, name = "Reginald Windsor", mapID = 1453, x = 73.6, y = 91.1 },
    ["npc:1748"] = { npcID = 1748, name = "Highlord Bolvar Fordragon", mapID = 1453, x = 80.2, y = 38.3 },
    ["npc:344"] = { npcID = 344, name = "Magistrate Solomon", mapID = 1433, x = 24.9, y = 44.4 },
    ["npc:4949"] = { npcID = 4949, name = "Thrall", mapID = 1454, x = 32, y = 37.8 },
    ["npc:9023"] = { npcID = 9023, name = "Marshal Windsor", inside = true },
    ["npc:9077"] = { npcID = 9077, name = "Warlord Goretooth", mapID = 1418, x = 5.8, y = 47.6 },
    ["npc:9560"] = { npcID = 9560, name = "Marshal Maxwell", mapID = 1428, x = 84.6, y = 68.8 },
    ["npc:9562"] = { npcID = 9562, name = "Helendis Riverhorn", mapID = 1428, x = 85.6, y = 69 },
}
for key, place in pairs(attunePlaces) do
    if not ns.Places[key] then ns.Places[key] = place end
end
-- Si la mision ya esta en Data/Quests.lua (sin nombre), se le pone el ingles de aqui:
-- es el respaldo de ns.QuestTitle mientras el juego no la tenga (salia "Quest #4903").
for id, q in pairs(attuneQuests) do
    local have = ns.Quests[id]
    if not have then ns.Quests[id] = q
    elseif not have.name then have.name = q.name end
end
