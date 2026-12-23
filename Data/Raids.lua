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
        quests = { 97235, 97267, 97252, 97273, 92545, 99008, 99010, 99015, 99033, 99030, 99027 },
        -- Orden de los encuentros en el cliente (tabla DungeonEncounter de wago.tools, 21-12-2026)
        encounterOrder = { "Chillhowl", "Well of Sorrow", "Amethrax", "Khalith the Dreadspinner", "Elder Tangleclaw",
            "Ravus and Darlissa", "Del'lynar Songwood", "Sonya Darkhallow", "Umbrinoth" },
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
        gate = { faction = 2819, standing = 6, friendly = 5, bosses = { 4, 7, 8, 9 },
            shards = { 277172, 277174, 277179, 277175, 277178 }, statuette = 275985, quest = 97267,
            brooch = 277136, broochQuest = 97252 }, -- el Broche y su mision (Wowhead Forever; FDJ 3.0.12)
        bosses = {
            { name = "Chillhowl", npcID = 259867, display = 141938, loot = {
                { 277172, 90.3 }, { 278666, 11.82 }, { 278611, 12.56 }, { 278657, 11.4 }, { 278616, 11.4 },
                { 278555, 12.88 }, { 278656, 10.62 }, { 278615, 12.65 }, { 278607, 5.31 }, { 279493, 2.95 },
                { 18204 },
            } },
            { name = "Khalith the Dreadspinner", npcID = 259902, display = 144154, loot = {
                { 277174, 89.86 }, { 278942, 11.97 }, { 278939, 11.91 }, { 278936, 11.38 }, { 278660, 11.08 },
                { 278659, 10.43 }, { 278664, 11.86 }, { 278934, 10.49 }, { 278938, 10.85 }, { 278935, 6.34 },
                { 279496, 2.49 },
            } },
            { name = "Amethrax", npcID = 259907, display = 144670, loot = {
                { 277179, 90.82 }, { 278614, 12.54 }, { 278918, 12.47 }, { 278662, 12.83 }, { 278919, 11.9 },
                { 278658, 12.83 }, { 278663, 10.32 }, { 278920, 12.11 }, { 278921, 5.3 }, { 278914, 6.31 },
                { 279494, 2.65 },
            } },
            { name = "Ravus and Darlissa", display = 105317, encounter = "Torment of the Sayaad", loot = {
                { 279034, 31.9 }, { 279035, 33.19 }, { 279036, 34.91 }, { 278916, 14.69 }, { 278966, 15.51 },
                { 278965, 14.29 }, { 278556, 12.65 }, { 278969, 10.2 }, { 278964, 9.39 }, { 278967, 8.16 },
                { 278670, 7.35 }, { 278968, 4.49 }, { 279498, 3.27 },
            } },
            { name = "Elder Tangleclaw", npcID = 259904, display = 145087, loot = {
                { 277175, 90.61 }, { 278668, 13.31 }, { 278669, 12.36 }, { 278958, 11.11 }, { 278960, 11.05 },
                { 278961, 12.24 }, { 278963, 12.36 }, { 278962, 12.06 }, { 278947, 6.42 }, { 278959, 5.35 },
                { 279497, 2.55 },
            } },
            { name = "Well of Sorrow", npcID = 259866, display = 144287, loot = {
                { 277178, 80.62 }, { 278661, 13.47 }, { 278933, 11.28 }, { 278929, 13.01 }, { 278930, 10.83 },
                { 278928, 12.1 }, { 278927, 11.28 }, { 278931, 11.46 }, { 278932, 6.73 }, { 278667, 5.55 },
                { 279495, 1.91 },
            } },
            { name = "Del'lynar Songwood", npcID = 259911, display = 142070, loot = { -- solo ForeverDungeonJournal 3.0.13
                { 278943, probable = true }, { 278937, probable = true }, { 278975, probable = true }, { 278941, probable = true }, { 278671, probable = true },
                { 278940, probable = true }, { 278945, probable = true }, { 278665, probable = true }, { 279499, probable = true },
                { 278971, probable = true },
            } },
            { name = "Sonya Darkhallow", npcID = 278397, display = 142071, loot = { -- solo ForeverDungeonJournal 3.0.13
                { 279037, probable = true }, { 279038, probable = true }, { 279039, probable = true }, { 269027, probable = true }, { 278957, probable = true },
                { 278977, probable = true }, { 278981, probable = true }, { 278976, probable = true }, { 278944, probable = true }, { 278979, probable = true },
                { 278980, probable = true }, { 278978, probable = true }, { 279503, probable = true }, -- los dos ultimos, 21-12-2026
            } },
            -- Opcional, tras Sonya: muerta, se la resucita con un hechizo normal y abre el paso (ForeverDungeonJournal
            -- 3.0.12; PNJ 259913 en Wowhead Forever, demonio). No cuenta para el modo aventura ni para acabar la partida
            { name = "Umbrinoth", npcID = 259913, display = 144614, optional = true, loot = {
                { 278988, 33.33 }, { 278951, 33.33 }, { 278926, 33.33 }, { 278913, probable = true }, { 278985, probable = true },
                { 278946, probable = true }, { 278924, probable = true }, { 278923, probable = true }, { 278608, probable = true },
                -- 21-12-2026: % de Wowhead Forever; los probables, sin atribuir alli aun
                { 278970, 66.67 }, { 278973, 66.67 }, { 278986, 33.33 },
                -- 23-12-2026 (% de Wowhead Forever)
                { 278685, 22.22 }, { 278915, 11.11 }, { 278989, probable = true },
                { 278922, probable = true }, { 278613, probable = true }, { 278925, probable = true }, { 278917, probable = true },
                { 278956, probable = true }, { 278655, probable = true }, { 278990, probable = true }, { 280573, probable = true }, { 278678, probable = true },
            } },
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
                { 279306, probable = true }, { 279315, probable = true }, { 279296, probable = true },
                { 279299, probable = true }, { 279312, probable = true }, { 279313, probable = true },
                { 279320, probable = true },
            } },
        } },
    { key = "HYJAL", name = "Hyjal Summit", size = 20, unlock = "2026-12-09", unlockAt = 1796857200, isForever = true, bossCount = 13,
        instanceID = 2981,
        names = { esES = "Cima Hyjal", deDE = "Hyjalgipfel", frFR = "Sommet d’Hyjal",
            ptBR = "Pico Hyjal", ruRU = "Вершина Хиджала", koKR = "하이잘 정상", zhCN = "海加尔峰", zhTW = "海加爾山之巔" },
        quests = { 93314, 99600, 99602, 98979, 98981, 99004, 99020, 99025, 99019, 99036, 99039, 99042 },
        -- Orden de los encuentros en el guardado de banda del juego (para el progreso de la semana, si un
        -- nombre no casa) y los encuentros con otro nombre (boss.encounter): ForeverDungeonJournal 3.0.13
        encounterOrder = { "Bandalar", "Old Gloomlurker", "Time-Lost Battalion", "Sylvestris Dusksong", "Anara Chillwind",
            "Elder Minderel", "Tracker Stillwind", "Ancient of Decay", "Gharalis the Abyssal", "Kathris the Haunted",
            "Council of Thorns", "Nythus the Dreambound", "The Wild King" },
        -- Portal: guia de Wowhead (11-12), cerca de Nordrassil; ForeverDungeonJournal 3.0.6 lo ponia en 85, 33
        entrance = { mapID = 2482, x = 89.0, y = 32.0 }, -- Monte Hyjal
        zone = "hyjal", bossSource = "beta",
        bosses = {
            { name = "Bandalar", npcID = 249790, display = 136071, loot = {
                { 278214, 12.13 }, { 278204, 12.04 }, { 278207, 11.85 }, { 278208, 11.94 }, { 278206, 12.18 },
                { 278212, 10.74 }, { 278202, 12.31 }, { 278215, 11.02 }, { 278509, 13.01 }, { 278213, 11.67 },
                { 278203, 12.27 }, { 278513, 10.32 }, { 278519, 10.74 }, { 278210, 10.79 }, { 278209, 10.65 },
                { 278211, 6.76 }, { 278205, 6.67 }, { 278496, 2.64 }, { 18202 },
            } },
            { name = "Time-Lost Battalion", display = 136165, loot = {
                { 278498, 2.26 },
                { 278264, 12.39 }, { 278267, 11.31 }, { 278269, 9.7 }, { 278260, 10.88 }, { 278258, 11.1 },
                { 278526, 9.7 }, { 279489, 10.78 }, { 278218, 12.28 }, { 278256, 11.21 }, { 278257, 10.34 },
                { 278255, 12.82 }, { 278539, 9.59 }, { 278263, 12.07 }, { 278259, 5.5 }, { 278268, 6.03 },
                { 278254 }, { 278266 }, { 278520 },
            } },
            { name = "Old Gloomlurker", npcID = 250070, display = 140148, loot = {
                { 278425, 13.82 }, { 278421, 13.7 }, { 278419, 13.01 }, { 278510, 11.46 }, { 278227, 12.14 },
                { 278418, 11.89 }, { 278514, 13.14 }, { 278420, 12.14 }, { 278417, 11.58 }, { 278413, 11.83 },
                { 278508, 11.46 }, { 278226, 11.21 }, { 278424, 11.77 }, { 278426, 12.02 }, { 278416, 10.27 },
                { 278422, 7.04 }, { 278414, 5.6 }, { 278503, 2.86 },
            } },
            { name = "Kathris the Haunted", npcID = 250077, display = 136184, loot = {
                { 279030, 55.12 }, { 279029, 56.16 }, { 279028, 53.96 }, { 278449, 15.18 }, { 278229, 12.19 },
                { 278474, 14.27 }, { 278453, 15.56 }, { 278450, 14.92 }, { 278445, 15.18 }, { 278505, 3.37 },
                { 278463, 5.97 },
            } },
            { name = "Elder Minderel", npcID = 253861, display = 138023, encounter = "The Restoration of Ala'ro", loot = {
                { 278542, 12.54 }, { 278317, 11.62 }, { 278318, 14.07 }, { 278320, 8.87 }, { 278321, 14.98 },
                { 278322, 9.48 }, { 278541, 10.4 }, { 278312, 15.29 }, { 278319, 10.09 }, { 278480, 10.4 },
                { 278222, 10.09 }, { 278501, 5.2 }, { 278313, 8.56 }, { 278314, 7.03 }, { 278315, 11.01 },
                { 278544, 11.01 }, { 278316, 11.01 }, { 278323, 4.89 },
                { 278223, 9.79 },
            } },
            { name = "Council of Thorns", display = 136170, loot = { -- display: Mave Whisperwind (250085), Wowhead Forever
                { 278506, 2.15 }, { 279490, 7.53 },
                { 278407, 13.98 }, { 279488, 20.22 }, { 278454, 16.85 }, { 278457, 7.87 }, { 278409, 18.28 },
                { 278447, 11.83 }, { 278443 }, { 278456 }, { 278455, 15.73 }, { 278408, probable = true },
                { 278411, 11.83 }, { 278458, 13.48 }, { 278460, 10.11 }, { 278522, 10.75 }, { 278392, 9.68 },
                { 278446, 7.53 }, { 278459, 5.62 },
            } },
            { name = "The Wild King", npcID = 256409, display = 139553, loot = {
                { 278488, 3.12 },
                { 291869, 43.75 }, { 278427, 14.06 }, { 278481, 19.53 }, { 279482, 14.06 }, { 280207, 8.59 },
                { 279026 }, { 279025 }, { 279024 }, { 280213 }, { 278477 }, { 278487, 46.88 },
                { 278478, 18.75 }, { 280210, 16.41 }, { 280208, 14.84 }, { 280211, 10.94 }, { 280209, 9.38 },
                { 278486, 9.38 }, { 280205, 5.47 }, { 278495, 3.91 }, { 280212, 3.91 }, { 280603, 0.78 },
            } },
            { name = "Ancient of Decay", npcID = 250076, display = 137771, loot = {
                { 279486, 12.91 }, { 278216, 11.49 }, { 278240, 11.29 }, { 278511, 11.16 }, { 278253, 11.1 },
                { 278236, 11.68 }, { 279484, 10.25 }, { 278237, 12.52 }, { 278238, 10.71 }, { 278247, 10.45 },
                { 278250, 9.99 }, { 278217, 10.58 }, { 278270, 10.77 }, { 278271, 10.64 }, { 279485, 11.23 },
                { 278239, 6.94 }, { 278248, 5.84 }, { 278251, 11.62 }, { 278497, 2.99 }, { 272403 },
            } },
            { name = "Sylvestris Dusksong", npcID = 257638, display = 140306, encounter = "Sylvestris and Stormwraith", loot = {
                { 278499, 3.69 },
                { 278546, 12.79 }, { 278274, 11.29 }, { 278547, 11.41 }, { 278278, 14.86 }, { 278296, 10.71 },
                { 278275, 12.56 }, { 278280, 13.02 }, { 278298, 9.45 }, { 278272, 13.02 }, { 278277, 10.48 },
                { 278294, 10.48 }, { 278537, 10.48 }, { 278295, 11.75 }, { 278220, 10.83 }, { 278297, 4.95 },
                { 278273, 6.45 }, { 278219, 12.21 }, { 18203 },
            } },
            { name = "Gharalis the Abyssal", npcID = 250075, display = 138177, loot = {
                { 279492, 12.46 }, { 278435, 14.95 }, { 280206, 17.08 }, { 278438, 11.39 }, { 278442, 12.1 },
                { 278433, 8.19 }, { 278430, 8.9 }, { 278439, 9.61 }, { 278440, 9.25 }, { 278228, 8.54 },
                { 278434, 9.25 }, { 278428, 9.25 }, { 278545, 11.74 }, { 279491, 12.1 }, { 278432, 11.74 },
                { 278431, 16.73 }, { 278436, 5.69 }, { 278504, 3.2 }, { 278441 },
            } },
            { name = "Anara Chillwind", npcID = 249787, display = 136065, encounter = "Priestess of the Eclipse", loot = {
                { 278304, 15.35 }, { 278303, 12.39 }, { 278221, 10.42 }, { 278309, 11.27 }, { 278305, 11.13 },
                { 278300, 12.68 }, { 278310, 12.11 }, { 278306, 10.85 }, { 278299, 11.27 }, { 278311, 11.97 },
                { 278538, 11.13 }, { 278307, 9.58 }, { 278302, 10.99 }, { 279487, 9.86 }, { 278524, 12.82 },
                { 278301, 5.63 }, { 278500, 2.54 }, { 278308, 5.92 },
                { 278540, 6.34 },
            } },
            { name = "Tracker Stillwind", npcID = 250074, display = 136167, loot = {
                { 278502, 2.96 },
                { 279042, 53.7 }, { 278412, 14.44 }, { 279041, 49.63 }, { 279040, 55.56 }, { 278390, 11.85 },
                { 278389, 18.89 }, { 278410, 14.44 }, { 278224, 10.37 }, { 278451, 12.22 }, { 16665, probable = true },
                { 278393, 8.52 },
            } },
            -- modelZoom: el cliente lo escala x8,5 y su caja deja el encuadre pequeno
            { name = "Nythus the Dreambound", npcID = 250078, display = 137726, modelZoom = 0.6, modelShift = { 0.35, 0.3 }, loot = {
                { 278507, probable = true },
                { 278405 }, { 278429 }, { 278475 }, { 278473 }, { 278394 },
                { 278464 }, { 278395 }, { 278461 }, { 266151, probable = true }, -- la rama de Taldramir
                { 278444, probable = true }, { 278476, probable = true }, { 278448, probable = true },
            } },
            { name = "Trash", kind = "trash", loot = {
                { 279516, probable = true }, { 279514, probable = true }, { 266436, probable = true },
                { 279513, probable = true }, { 279515, probable = true }, { 279517, probable = true },
                { 279518, probable = true }, { 279315, probable = true }, { 279306, probable = true },
                { 279300, probable = true }, { 279297, probable = true }, { 279317, probable = true },
                { 279305, probable = true }, { 279316, probable = true }, { 279318, probable = true },
                { 279302, probable = true },
                { 279519, probable = true }, { 279295, probable = true }, { 279298, probable = true }, { 279301, probable = true }, { 279304, probable = true },
                { 279307, probable = true }, { 279308, probable = true }, { 279309, probable = true }, { 279319, probable = true }, { 279321, probable = true },
                { 279322, probable = true }, { 279296, probable = true }, { 279299, probable = true }, { 279312, probable = true }, { 279313, probable = true },
                { 279320, probable = true },
            } },
        } },
    { key = "ONYXIA", name = "Onyxia's Lair", size = 40, unlock = "2026-12-09", unlockAt = 1796857200, instanceID = 249, bossCount = 1,
        zoneMapID = 1445, -- Marjal Revolcafango
        quests = { 98969, 98970, 98974, 7495, 7490, 7509 },
        -- Portal: AreaTrigger 2848 (wago.tools, wow_classic_era) pasado a la zona con UiMapAssignment
        entrance = { mapID = 1445, x = 52.9, y = 78.2 },
        bosses = { { name = "Onyxia", npcID = 10184, display = 8570, level = 63, loot = {
                { 17966, 72.57 }, { 279032, 61.97 }, { 279033, 57.16 }, { 279031, 57.81 }, { 18422, 42.84 },
                { 18423, 38.8 }, { 18705, 23.5 }, { 228165, 9.4 }, { 278549, 10.82 }, { 278551, 9.73 },
                { 278550, 9.29 }, { 228162, 8.63 }, { 18205, 9.51 }, { 17067, 9.62 }, { 278548, 7.98 },
                { 228166, 10.16 }, { 278552, 9.4 }, { 17064, 11.15 }, { 278553, 8.52 }, { 17078, 7.65 },
                { 18813, 8.52 }, { 17068, 4.15 }, { 279047, 2.84 }, { 17075, 5.36 }, { 15410, 0.44 },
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
        starts = { "name:Jereman" }, rewards = { 294110 }, repGain = { 2765, 200 } }, -- Big Bauble Bag (FDJ 3.0.12; Wowhead Forever)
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
    -- Wowhead Forever (20-12) da una sola mision por grupo de clases: las otras ID de ForeverDungeonJournal
    -- 3.0.12 (una por clase) dan 404 alli y no se ponen.
    [99019] = { name = "Heart of Flesh, Heart of Stone", level = 60, minLevel = 60, faction = "Both", classes = { "WARRIOR", "SHAMAN", "WARLOCK" },
        need = { { 279026, 1 }, { 285951, 1 }, { 285952, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [99008] = { name = "Blood Pact", level = 60, minLevel = 60, faction = "Both", classes = { "HUNTER", "MAGE", "DRUID" },
        need = { { 279034, 1 }, { 285949, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [99010] = { name = "Blood Pact", level = 60, minLevel = 60, faction = "Both", classes = { "PALADIN", "ROGUE", "PRIEST" },
        need = { { 279035, 1 }, { 285949, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [99015] = { name = "Blood Pact", level = 60, minLevel = 60, faction = "Both", classes = { "WARRIOR", "SHAMAN", "WARLOCK" },
        need = { { 279036, 1 }, { 285949, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [99033] = { name = "A Kingly Tribute", level = 60, minLevel = 60, faction = "Both", classes = { "HUNTER", "MAGE", "DRUID" },
        need = { { 279037, 1 }, { 285953, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [99030] = { name = "A Kingly Tribute", level = 60, minLevel = 60, faction = "Both", classes = { "PALADIN", "ROGUE", "PRIEST" },
        need = { { 279038, 1 }, { 285953, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    [99027] = { name = "A Kingly Tribute", level = 60, minLevel = 60, faction = "Both", classes = { "WARRIOR", "SHAMAN", "WARLOCK" },
        need = { { 279039, 1 }, { 285953, 1 } }, starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    -- Barrow Deeps: el Broche de los Guardianes (abre la puerta de Vord'anaar) y la guja de Sonya mejorada
    -- (Wowhead Forever; quien las da y la recompensa, ForeverDungeonJournal 3.0.12; la entrega de la guja aun no se sabe)
    [97252] = { name = "Secret of the Barrow Deeps", level = 60, minLevel = 60, faction = "Both", rewards = { 277136 },
        starts = { "name:Thera Duskwhisper" }, ends = { "name:Thera Duskwhisper" } },
    [97273] = { name = "The Darkened Glaive", level = 60, minLevel = 60, faction = "Both", need = { { 269027, 1 } },
        rewards = { 276786 }, warn = "QUEST_WARN_GLAIVE", warnArgs = { "item:269027" }, starts = { "name:Maerion Thaelemaches" } },
    -- El cuerno invoca a Loren contra Umbrinoth (Wowhead Forever); PNJ, recompensa y Tier 1 entero, sin confirmar
    [92545] = { name = "Ravenlock's Quest", level = 60, minLevel = 60, faction = "Both", rewards = { 286014 },
        warn = "QUEST_WARN_FULL_TIER1", starts = { "name:Loren Ravenlock" }, ends = { "name:Loren Ravenlock" } },
    -- Onyxia: Quel'Serrar (guerrero y paladin; la cadena empieza con el Compendio de Lydros, en La Masacre)
    [7508] = { classes = { "WARRIOR", "PALADIN" } },
    [7509] = { name = "The Forging of Quel'Serrar", classes = { "WARRIOR", "PALADIN" }, rewards = { 18348 },
        warn = "QUEST_WARN_QUELSERRAR", repGain = { 809, 200 } },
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
    ["name:Maerion Thaelemaches"] = { name = "Maerion Thaelemaches", mapID = 2482, x = 63.3, y = 25.9 }, -- Dae'gun (FDJ 3.0.12)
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
