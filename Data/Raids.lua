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
--   Repasado entero el 13-12-2026 (objetos 278195-280259): % y jefe de Wowhead. The Wild King sale alli
--   como "Valdrus Blackthorne" (su placa), Time-Lost Battalion como "Vaelorian" y Council of Thorns
--   como "Mave Whisperwind" y "Lady Starsong". Blizzard rehace casi todo el botin de bandas el 14-12. Sus % aun son de pocas muertes.
--   display: el de la tabla de FDJ (STATIC_DISPLAY_IDS), comprobado en CreatureDisplayInfo y
--   CreatureModelData del cliente de Forever (wago.tools, wow_cn_beta): existen todos y su modelo
--   encaja (Onyxia, arana gigante en Khalith, yeti en Chillhowl, gigante de cristal en Amethrax...).
--   kind = "trash": lo que sueltan los bichos (y las recetas). lootSource = "classic": el de
--   WoW Classic, provisional (sale un aviso encima del botin); ya ninguna lo usa.
--   attunement: requisito de acceso. item = la llave; Alliance / Horde = misiones
--   en orden (las que no estan en Data/Quests.lua se anaden abajo, sin pisar).
--   names: el nombre oficial en cada idioma (tabla Map del cliente, wago.tools, build
--   1.60.1.71346), de respaldo del que da el juego con instanceID. En italiano lo deja en ingles.
--   quests: misiones de la banda (pestana Misiones); las de Tier 1 piden una ficha de sus jefes.
-- ns.Upcoming: anuncios sin nombre todavia (bandas y mazmorras por temporada).
--
-- Fuentes: blizzardwatch.com (2026-09-13 y 2026-09-14), icy-veins.com (hoja de
-- ruta), warcraft.wiki.gg (Barrow_Deeps_(instance), Hyjal_Summit_(instance)),
-- wowclassicforever.info/raids/barrow-deeps, Wowhead Forever (npc=10184).

ns.Raids = {
    { key = "BARROW", name = "The Barrow Deeps", size = 10, unlock = "2026-12-09", unlockAt = 1796857200, isForever = true, bossCount = 8,
        instanceID = 3052,
        names = { esES = "Cavernas del Túmulo", deDE = "Die Tiefengrabhügel", frFR = "Les profondeurs des Saisons",
            ptBR = "Profundezas Tumulares", ruRU = "Обитель", koKR = "지하굴", zhCN = "深穴", zhTW = "地深獸穴" },
        quests = { 97235, 97267 },
        -- Jefes del cliente (su logro), en ese orden: Chillhowl sustituye a "Deepscar Matriarch" de
        -- la demo de septiembre. El orden de muerte aun no se sabe.
        -- Tres entradas (guia de Wowhead, 11-12): Monte Hyjal (la misma que da ForeverDungeonJournal 3.0.6),
        -- Cuna del Invierno (Ruinas de Kel'Theril, al sur del lago: Icy Veins y los comentarios de la guia de Wowhead; 52.8, 40.4 es la intendente) y por dentro de Bastion Fauce Negra (sin
        -- coordenadas). La puerta se abre con el Broche de los Guardianes.
        entrance = { mapID = 2482, x = 70.0, y = 62.0 }, -- Monte Hyjal
        extraEntrances = { { mapID = 1452, x = 49.8, y = 47.2 } }, -- Cuna del Invierno
        zone = "hyjal", bossSource = "beta",
        -- Los tres ultimos jefes, tras la puerta de la Prision de Vord'anaar: se abre con el Broche
        -- de los Guardianes (los cinco fragmentos de los primeros jefes + Intricate Filigree de la
        -- intendente de The Watchers, en Honorable). Guias de skycoach, gamingcy y method.gg (11-12) y
        -- ForeverDungeonJournal 3.0.7; los pasos pueden cambiar. Fragmentos comprobados en Wowhead Forever.
        gate = { faction = 2819, standing = 6, friendly = 5, bosses = { 4, 7, 8 },
            shards = { 277172, 277174, 277179, 277175, 277178 }, statuette = 275985, quest = 97267 },
        bosses = {
            { name = "Chillhowl", npcID = 259867, display = 141938, loot = {
                { 277172, 90.32 }, { 278666, 13.06 }, { 278611, 13.06 }, { 278657, 11.98 }, { 278616, 11.67 },
                { 278555, 11.21 }, { 278656, 10.75 }, { 278615, 9.68 }, { 278607, 5.68 }, { 279493, 2.3 },
                { 18204 },
            } },
            { name = "Khalith the Dreadspinner", npcID = 259902, display = 144154, loot = {
                { 277174, 90.06 }, { 278942, 14.16 }, { 278939, 12.65 }, { 278936, 12.65 }, { 278660, 12.35 },
                { 278659, 10.84 }, { 278664, 9.04 }, { 278934, 8.73 }, { 278938, 7.53 }, { 278935, 7.23 },
                { 279496, 2.71 },
            } },
            { name = "Amethrax", npcID = 259907, display = 144670, loot = {
                { 277179, 92.09 }, { 278614, 14.56 }, { 278918, 13.61 }, { 278662, 13.29 }, { 278919, 12.03 },
                { 278658, 11.39 }, { 278663, 9.49 }, { 278920, 9.18 }, { 278921, 7.91 }, { 278914, 5.7 },
                { 279494, 1.9 },
            } },
            { name = "Ravus and Darlissa", display = 105317 },
            { name = "Elder Tangleclaw", npcID = 259904, display = 145087, loot = {
                { 277175, 91.57 }, { 278668, 14.46 }, { 278669, 13.86 }, { 278958, 12.95 }, { 278960, 11.45 },
                { 278961, 11.45 }, { 278963, 10.84 }, { 278962, 9.34 }, { 278947, 6.33 }, { 278959, 5.12 },
                { 279497, 3.61 },
            } },
            { name = "Well of Sorrow", npcID = 259866, display = 144287, loot = {
                { 277178, 76.68 }, { 278661, 16.06 }, { 278933, 15.03 }, { 278929, 12.95 }, { 278930, 12.44 },
                { 278928, 10.88 }, { 278927, 9.84 }, { 278931, 9.33 }, { 278932, 5.18 }, { 278667, 4.66 },
                { 279495, 1.55 },
            } },
            { name = "Del'lynar Songwood", npcID = 259911, display = 142070 },
            { name = "Sonya Darkhallow", npcID = 278397, display = 142071 },
            { name = "Trash", kind = "trash", loot = {
                { 279311 }, { 279319 }, { 278992 }, { 279511 }, { 279512 },
                { 12717 }, { 279308 }, { 279322 }, { 279298 }, { 279310 },
                { 279301 }, { 17414 }, { 22393 }, { 17683 }, { 279304 },
                { 275985 }, { 18291 }, { 279302, probable = true }, { 279321, probable = true }, { 279314, probable = true },
                { 278991, 13.16, mobs = "Enslaved Felhunter" },
                { 279295, probable = true }, { 279307, probable = true }, { 279309, probable = true },
                { 279300, probable = true }, { 279297, probable = true }, { 279317, probable = true },
                { 279305, probable = true }, { 279303, probable = true }, { 279316, probable = true },
                { 279318, probable = true },
            } },
        } },
    { key = "HYJAL", name = "Hyjal Summit", size = 20, unlock = "2026-12-09", unlockAt = 1796857200, isForever = true, bossCount = 13,
        instanceID = 2981,
        names = { esES = "Cima Hyjal", deDE = "Hyjalgipfel", frFR = "Sommet d’Hyjal",
            ptBR = "Pico Hyjal", ruRU = "Вершина Хиджала", koKR = "하이잘 정상", zhCN = "海加尔峰", zhTW = "海加爾山之巔" },
        quests = { 93314, 99600, 99602, 98979, 98981, 99004, 99020, 99025, 99036, 99039, 99042 },
        -- Portal: guia de Wowhead (11-12), cerca de Nordrassil; ForeverDungeonJournal 3.0.6 lo ponia en 85, 33
        entrance = { mapID = 2482, x = 89.0, y = 32.0 }, -- Monte Hyjal
        zone = "hyjal", bossSource = "beta",
        bosses = {
            { name = "Bandalar", npcID = 249790, display = 136071, loot = {
                { 278214, 13.41 }, { 278204, 13.1 }, { 278207, 12.79 }, { 278208, 12.79 }, { 278206, 12.63 },
                { 278212, 12.02 }, { 278202, 12.02 }, { 278215, 11.86 }, { 278509, 11.86 }, { 278213, 11.71 },
                { 278203, 11.25 }, { 278513, 10.63 }, { 278519, 10.32 }, { 278210, 10.32 }, { 278209, 9.09 },
                { 278211, 6.01 }, { 278205, 5.7 }, { 278496, 2.62 }, { 18202 },
            } },
            { name = "Time-Lost Battalion", display = 136165, loot = {
                { 278498, probable = true },
                { 278264, 18.18 }, { 278267, 12.5 }, { 278269, 12.5 }, { 278260, 12.5 }, { 278258, 12.5 },
                { 278526, 11.36 }, { 279489, 10.23 }, { 278218, 10.23 }, { 278256, 9.09 }, { 278257, 9.09 },
                { 278255, 9.09 }, { 278539, 7.95 }, { 278263, 6.82 }, { 278259, 5.68 }, { 278268, 2.27 },
                { 278254 }, { 278266 }, { 278520 },
            } },
            { name = "Old Gloomlurker", npcID = 250070, display = 140148, loot = {
                { 278425, 16.5 }, { 278421, 15 }, { 278419, 14.25 }, { 278510, 14 }, { 278227, 14 },
                { 278418, 13.25 }, { 278514, 12.25 }, { 278420, 11.5 }, { 278417, 11.25 }, { 278413, 11 },
                { 278508, 10.5 }, { 278226, 10.25 }, { 278424, 9.75 }, { 278426, 9.25 }, { 278416, 8.75 },
                { 278422, 6.25 }, { 278414, 4.75 }, { 278503, 4 },
            } },
            { name = "Kathris the Haunted", npcID = 250077, display = 136184, loot = {
                { 279030, 62.22 }, { 279029, 51.11 }, { 279028, 46.67 }, { 278449, 24.44 }, { 278229, 20 },
                { 278474, 17.78 }, { 278453, 17.78 }, { 278450, 8.89 }, { 278445, 4.44 }, { 278505, 2.22 },
                { 278463 },
            } },
            { name = "Elder Minderel", npcID = 253861, display = 138023, loot = {
                { 278542, 27.78 }, { 278317, 22.22 }, { 278318, 16.67 }, { 278320, 16.67 }, { 278321, 16.67 },
                { 278322, 11.11 }, { 278541, 11.11 }, { 278312, 11.11 }, { 278319, 11.11 }, { 278480, 11.11 },
                { 278222, 5.56 }, { 278501, 5.56 }, { 278313, 5.56 }, { 278314, 5.56 }, { 278315, 5.56 },
                { 278544, 5.56 }, { 278316 }, { 278323, probable = true },
            } },
            { name = "Council of Thorns", loot = {
                { 278506, probable = true }, { 279490, probable = true },
                { 278407, 50 }, { 279488, 40 }, { 278454, 20 }, { 278457, 20 }, { 278409, 16.67 },
                { 278447, 16.67 }, { 278443 }, { 278456 }, { 278455 }, { 278408, probable = true },
            } },
            { name = "The Wild King", npcID = 256409, display = 139553, loot = {
                { 278488, probable = true },
                { 291869, 100 }, { 278427, 50 }, { 278481, 50 }, { 279482, 50 }, { 280207, 50 },
                { 279026 }, { 279025 }, { 279024 }, { 280213 }, { 278477 }, { 278487, probable = true },
            } },
            { name = "Ancient of Decay", npcID = 250076, display = 137771, loot = {
                { 279486, 15.08 }, { 278216, 13.89 }, { 278240, 13.89 }, { 278511, 12.7 }, { 278253, 11.51 },
                { 278236, 11.51 }, { 279484, 11.11 }, { 278237, 10.71 }, { 278238, 9.92 }, { 278247, 9.92 },
                { 278250, 9.52 }, { 278217, 9.52 }, { 278270, 9.52 }, { 278271, 9.13 }, { 279485, 9.13 },
                { 278239, 7.54 }, { 278248, 6.75 }, { 278251, 6.75 }, { 278497, 5.16 }, { 272403 },
            } },
            { name = "Sylvestris Dusksong", npcID = 257638, display = 140306, loot = {
                { 278499, probable = true },
                { 278546, 18 }, { 278274, 14 }, { 278547, 14 }, { 278278, 14 }, { 278296, 14 },
                { 278275, 12 }, { 278280, 12 }, { 278298, 12 }, { 278272, 10 }, { 278277, 8 },
                { 278294, 8 }, { 278537, 8 }, { 278295, 8 }, { 278220, 8 }, { 278297, 8 },
                { 278273, 8 }, { 278219, 6 }, { 18203 },
            } },
            { name = "Gharalis the Abyssal", npcID = 250075, display = 138177, loot = {
                { 279492, 22.22 }, { 278435, 22.22 }, { 280206, 18.52 }, { 278438, 14.81 }, { 278442, 14.81 },
                { 278433, 11.11 }, { 278430, 11.11 }, { 278439, 11.11 }, { 278440, 9.26 }, { 278228, 9.26 },
                { 278434, 9.26 }, { 278428, 9.26 }, { 278545, 7.41 }, { 279491, 7.41 }, { 278432, 5.56 },
                { 278431, 5.56 }, { 278436, 1.85 }, { 278504, 1.85 }, { 278441 },
            } },
            { name = "Anara Chillwind", npcID = 249787, display = 136065, loot = {
                { 278304, 18.75 }, { 278303, 18.75 }, { 278221, 15.62 }, { 278309, 15.62 }, { 278305, 12.5 },
                { 278300, 12.5 }, { 278310, 12.5 }, { 278306, 12.5 }, { 278299, 12.5 }, { 278311, 12.5 },
                { 278538, 9.38 }, { 278307, 9.38 }, { 278302, 9.38 }, { 279487, 9.38 }, { 278524, 6.25 },
                { 278301, 3.12 }, { 278500 }, { 278308 },
            } },
            { name = "Tracker Stillwind", npcID = 250074, display = 136167, loot = {
                { 278502, probable = true }, { 278411, probable = true },
                { 279042, 62.5 }, { 278412, 50 }, { 279041, 37.5 }, { 279040, 37.5 }, { 278390, 25 },
                { 278389, 12.5 }, { 278410, 12.5 }, { 278224 }, { 278451 }, { 16665, probable = true },
            } },
            { name = "Nythus the Dreambound", npcID = 250078, display = 137726, loot = {
                { 278507, probable = true },
                { 278405 }, { 278429 }, { 278475 }, { 278473 }, { 278394 },
                { 278464 }, { 278395 }, { 278461 }, { 266151, probable = true }, -- la rama de Taldramir
            } },
            { name = "Trash", kind = "trash", loot = {
                { 279516, probable = true }, { 279514, probable = true }, { 266436, probable = true },
                { 279513, probable = true }, { 279515, probable = true }, { 279517, probable = true },
                { 279518, probable = true }, { 279315, probable = true }, { 279306, probable = true },
                { 279300, probable = true }, { 279297, probable = true }, { 279317, probable = true },
                { 279305, probable = true }, { 279316, probable = true }, { 279318, probable = true },
                { 279302, probable = true },
            } },
        } },
    { key = "ONYXIA", name = "Onyxia's Lair", size = 40, unlock = "2026-12-09", unlockAt = 1796857200, instanceID = 249, bossCount = 1,
        zoneMapID = 1445, -- Marjal Revolcafango
        quests = { 98969, 98970, 98974, 7495, 7490 },
        -- Portal: AreaTrigger 2848 (wago.tools, wow_classic_era) pasado a la zona con UiMapAssignment
        entrance = { mapID = 1445, x = 52.9, y = 78.2 },
        bosses = { { name = "Onyxia", npcID = 10184, display = 8570, level = 63, loot = {
                { 17966, 70.51 }, { 279032, 61.29 }, { 279033, 58.06 }, { 279031, 54.38 }, { 18422, 38.71 },
                { 18423, 38.71 }, { 18705, 23.04 }, { 228165, 11.98 }, { 278549, 11.98 }, { 278551, 11.52 },
                { 278550, 11.06 }, { 228162, 11.06 }, { 18205, 10.14 }, { 17067, 9.68 }, { 278548, 9.22 },
                { 228166, 8.76 }, { 278552, 7.83 }, { 17064, 7.37 }, { 278553, 6.91 }, { 17078, 6.45 },
                { 18813, 5.53 }, { 17068, 5.07 }, { 279047, 3.69 }, { 17075, 1.38 }, { 15410, 0.46 },
                { 21106 }, { 22891 }, { 22890 }, { 21108 },
            } } },
        -- Cadena de Classic (guia de Wowhead Classic); las 30 misiones existen en
        -- Wowhead Forever. Blizzard dijo en una entrevista que las bandas de Forever
        -- no pediran attunement al salir: puede no hacer falta.
        attunement = { item = 16309, itemName = "Drakefire Amulet", warning = "RAID_ATTUNE_WARNING",
            Alliance = { 4182, 4183, 4184, 4185, 4186, 4223, 4224, 4241, 4242, 4264, 4282, 4322, 6402, 6403, 6501, 6502 },
            Horde = { 98325, 4903, 4941, 4974, 6566, 6567, 6568, 6569, 6570, 6584, 6582, 6583, 6585, 6601, 6602 } } },
}

-- Objetos legendarios de Forever (pagina "Objetos legendarios" de Bandas, UI/RaidExtras.lua).
-- Taldramir: anunciado por Blizzard el 04-11-2026 (bastón de sanador; el tooltip de Wowhead Forever da
-- sacerdote, chaman y druida). steps: lo que han descubierto los jugadores hasta el 13-12-2026, en orden;
-- los objetos, comprobados en Wowhead Forever. { clave de L, ... }: item (su icono y su nombre, primer %s),
-- raid + boss (abre a ese jefe; su nombre, en el texto), place (sitio del mapa), zone (su uiMap), icon.
ns.Legendaries = {
    { id = 266153, name = "Taldramir, the Whispering Wood", raid = "HYJAL", text = "LEGEND_TALDRAMIR",
        classes = { "PRIEST", "SHAMAN", "DRUID" },
        steps = {
            { "LEGEND_STEP_STAFF", item = 266151, raid = "HYJAL", boss = "Nythus the Dreambound" },
            { "LEGEND_STEP_NORUU", zone = 2482, icon = "Interface\\GossipFrame\\AvailableQuestIcon" },
            { "LEGEND_STEP_SEED", item = 266217, place = { mapID = 2482, x = 74.4, y = 36.4 } },
            { "LEGEND_STEP_DRUIDS", zone = 1450, zoneName = true, icon = "Interface\\Icons\\Spell_Nature_Sleep" }, -- Claro de la Luna
            { "LEGEND_STEP_BOOK", icon = "Interface\\Icons\\INV_Misc_Book_09" },
            { "LEGEND_STEP_VESSELS", icon = "Interface\\Icons\\Trade_Alchemy" },
            { "LEGEND_STEP_LEAVES", item = 266436, raid = "HYJAL" },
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
    [6584] = { name = "The Test of Skulls, Chronalis", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:10321" }, ends = { "npc:10321" } },
    [6582] = { name = "The Test of Skulls, Scryer", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:10321" }, ends = { "npc:10321" } },
    [6583] = { name = "The Test of Skulls, Somnus", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:10321" }, ends = { "npc:10321" } },
    [6585] = { name = "The Test of Skulls, Axtroz", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:10321" } },
    [6601] = { name = "Ascension...", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:10321" } },
    [6602] = { name = "Blood of the Black Dragon Champion", level = 60, minLevel = 55, faction = "Horde", starts = { "npc:10182" } },
    -- Barrow Deeps: la estatuilla que sueltan sus bichos (Wowhead Forever: empieza la mision; entrega,
    -- ForeverDungeonJournal 3.0.7). +1500 con The Watchers, una vez.
    [97267] = { name = "Unsullied Owl Statuette", level = 60, minLevel = 60, faction = "Both", starts = { "item:275985" },
        ends = { "name:Thera Duskwhisper" }, repGain = { 2819, 1500 } },
    [97235] = { name = "A Ring of Gems", level = 60, minLevel = 60, faction = "Both", rep = { 2819, 5 }, need = { { 12655, 8 } },
        choice = { 275968, 275969, 275970, 275971 }, starts = { "name:Nelanna Keeneye" }, ends = { "name:Nelanna Keeneye" } },
    -- Cima Hyjal: Jereman, dentro (tras Bandalar; la ultima, junto a Nythus)
    [93314] = { name = "The Gods of the Summit", level = 60, minLevel = 60, faction = "Both", chain = { 93314, 99600, 99602 },
        starts = { "name:Jereman" }, repGain = { 2765, 200 } },
    [99600] = { name = "The Darkness Below", level = 60, minLevel = 60, faction = "Both", chain = { 93314, 99600, 99602 },
        starts = { "name:Jereman" } },
    [99602] = { name = "The Wild King Must Die", level = 60, minLevel = 60, faction = "Both", chain = { 93314, 99600, 99602 },
        starts = { "name:Jereman" }, repGain = { 2765, 200 } },
    -- Cabeza de Onyxia (Wowhead Forever; recompensas de ForeverDungeonJournal 3.0.10)
    [7495] = { name = "Victory for the Alliance", level = 60, minLevel = 60, faction = "Alliance", starts = { "item:18423" },
        ends = { "npc:1748" }, choice = { 18406, 18403, 18404 }, repGain = { 72, 200 } },
    [7490] = { name = "Victory for the Horde", level = 60, minLevel = 60, faction = "Horde", starts = { "item:18422" },
        ends = { "npc:4949" }, choice = { 18406, 18403, 18404 }, repGain = { 76, 200 } },
    -- Fichas de Tier 1: cada mision cambia una ficha corrupta por la pieza de tu clase. La ficha y los
    -- objetos que pide cada una, de la API de tooltips de Wowhead Forever (14-12). Aun no hay mision
    -- conocida para el pecho de Harbinger, los guantes ni las piernas. La recompensa, en Data/TierSets.lua.
    [98970] = { name = "The Eyes of the Spire", level = 60, minLevel = 60, faction = "Both", classes = { "HUNTER", "MAGE", "DRUID" },
        need = { { 279031, 1 }, { 285808, 1 }, { 285868, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [98974] = { name = "The Eyes of the Spire", level = 60, minLevel = 60, faction = "Both", classes = { "PALADIN", "ROGUE", "PRIEST" },
        need = { { 279032, 1 }, { 285808, 1 }, { 285868, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [98969] = { name = "The Eyes of the Spire", level = 60, minLevel = 60, faction = "Both", classes = { "WARRIOR", "SHAMAN", "WARLOCK" },
        need = { { 279033, 1 }, { 285808, 1 }, { 285868, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [99004] = { name = "The Weight of the World", level = 60, minLevel = 60, faction = "Both", classes = { "HUNTER", "MAGE", "DRUID" },
        need = { { 279028, 1 }, { 285872, 1 }, { 285873, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [98979] = { name = "The Weight of the World", level = 60, minLevel = 60, faction = "Both", classes = { "PALADIN", "ROGUE", "PRIEST" },
        need = { { 279029, 1 }, { 285872, 1 }, { 285873, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [98981] = { name = "The Weight of the World", level = 60, minLevel = 60, faction = "Both", classes = { "WARRIOR", "SHAMAN", "WARLOCK" },
        need = { { 279030, 1 }, { 285872, 1 }, { 285873, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [99020] = { name = "Heart of Flesh, Heart of Stone", level = 60, minLevel = 60, faction = "Both", classes = { "HUNTER", "MAGE", "DRUID" },
        need = { { 279024, 1 }, { 285951, 1 }, { 285952, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [99025] = { name = "Heart of Flesh, Heart of Stone", level = 60, minLevel = 60, faction = "Both", classes = { "PALADIN", "ROGUE", "PRIEST" },
        need = { { 279025, 1 }, { 285951, 1 }, { 285952, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [99042] = { name = "The Path of Frost", level = 60, minLevel = 60, faction = "Both", classes = { "HUNTER", "MAGE", "DRUID" },
        need = { { 279040, 1 }, { 285960, 1 }, { 285962, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [99039] = { name = "The Path of Frost", level = 60, minLevel = 60, faction = "Both", classes = { "PALADIN", "ROGUE", "PRIEST" },
        need = { { 279041, 1 }, { 285960, 1 }, { 285962, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [99036] = { name = "The Path of Frost", level = 60, minLevel = 60, faction = "Both", classes = { "WARRIOR", "SHAMAN", "WARLOCK" },
        need = { { 279042, 1 }, { 285960, 1 }, { 285962, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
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
    ["item:18423"] = { itemID = 18423 },
    ["item:18422"] = { itemID = 18422 },
    ["name:Nelanna Keeneye"] = { npcID = 266861, name = "Nelanna Keeneye", mapID = 1452, x = 52.8, y = 40.4 },
    ["name:Loren Ravenlock"] = { npcID = 268044, name = "Loren Ravenlock", mapID = 2482, x = 68.6, y = 47.6 },
    ["name:Jereman"] = { name = "Jereman", inside = true },
    ["name:Thera Duskwhisper"] = { npcID = 268606, name = "Thera Duskwhisper", mapID = 1452, x = 52.9, y = 40.4 },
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
-- Si la mision ya esta en Data/Quests.lua, se le pone lo que le falte de aqui (el nombre ingles:
-- es el respaldo de ns.QuestTitle mientras el juego no la tenga (salia "Quest #4903").
for id, q in pairs(attuneQuests) do
    local have = ns.Quests[id]
    if not have then ns.Quests[id] = q
    else
        for k, v in pairs(q) do if have[k] == nil then have[k] = v end end -- solo lo que falte
    end
end
