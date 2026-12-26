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
--   como "Mave Whisperwind" y "Lady Starsong". Repasado otra vez el 26-12-2026, tras los cambios de Blizzard del
--   14-12: ningun objeto ha cambiado de jefe (cambiaron sus estadisticas); % al dia.
--   display: comprobado en CreatureDisplayInfo y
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
        -- Tres entradas (guia de Wowhead, 11-12): Monte Hyjal (la misma que da otra guía),
        -- Cuna del Invierno (Ruinas de Kel'Theril, al sur del lago: Icy Veins y los comentarios de la guia de Wowhead; 52.8, 40.4 es la intendente) y por dentro de Bastion Fauce Negra (sin
        -- coordenadas). La puerta se abre con el Broche de los Guardianes.
        entrance = { mapID = 2482, x = 70.0, y = 62.0 }, -- Monte Hyjal
        extraEntrances = { { mapID = 1452, x = 49.8, y = 47.2 } }, -- Cuna del Invierno
        zone = "hyjal", bossSource = "beta",
        -- Los tres ultimos jefes, tras la puerta de la Prision de Vord'anaar: se abre con el Broche
        -- de los Guardianes (los cinco fragmentos de los primeros jefes + Intricate Filigree de la
        -- intendente de The Watchers, en Honorable). Guias de skycoach, gamingcy y method.gg (11-12) y
        -- otra guía; los pasos pueden cambiar. Fragmentos comprobados en Wowhead Forever.
        gate = { faction = 2819, standing = 6, friendly = 5, bosses = { 4, 7, 8, 9 },
            shards = { 277172, 277174, 277179, 277175, 277178 }, statuette = 275985, quest = 97267,
            brooch = 277136, broochQuest = 97252 }, -- el Broche y su mision (Wowhead Forever; otra guía)
        bosses = {
            { name = "Chillhowl", npcID = 259867, display = 141938, loot = {
                { 277172, 91.11 }, { 278666, 11.94 }, { 278611, 12.49 }, { 278657, 11.63 }, { 278616, 11.54 },
                { 278555, 12.27 }, { 278656, 11.08 }, { 278615, 12.43 }, { 278607, 5.53 }, { 279493, 2.81 },
                { 18204 },
            } },
            { name = "Khalith the Dreadspinner", npcID = 259902, display = 144154, loot = {
                { 277174, 90.38 }, { 278942, 11.46 }, { 278939, 11.99 }, { 278936, 10.47 }, { 278660, 11.11 },
                { 278659, 10.86 }, { 278664, 11.67 }, { 278934, 11 }, { 278938, 11.04 }, { 278935, 6.71 },
                { 279496, 2.56 },
            } },
            { name = "Amethrax", npcID = 259907, display = 144670, loot = {
                { 277179, 90.63 }, { 278614, 12.71 }, { 278918, 12.36 }, { 278662, 12.22 }, { 278919, 11.37 },
                { 278658, 12.44 }, { 278663, 11.33 }, { 278920, 12.49 }, { 278921, 5.17 }, { 278914, 5.98 },
                { 279494, 2.72 },
            } },
            { name = "Ravus and Darlissa", display = 105317, encounter = "Torment of the Sayaad", loot = {
                { 279034, 30.98 }, { 279035, 32.78 }, { 279036, 36.24 }, { 278916, 12 }, { 278966, 14.22 },
                { 278965, 12.35 }, { 278556, 12.59 }, { 278969, 9.21 }, { 278964, 12.12 }, { 278967, 9.79 },
                { 278670, 9.79 }, { 278968, 5.36 }, { 279498, 2.56 },
            } },
            { name = "Elder Tangleclaw", npcID = 259904, display = 145087, loot = {
                { 277175, 90.62 }, { 278668, 13.47 }, { 278669, 13.12 }, { 278958, 10.52 }, { 278960, 11.87 },
                { 278961, 12.12 }, { 278963, 12.26 }, { 278962, 11.09 }, { 278947, 6.29 }, { 278959, 5.3 },
                { 279497, 2.74 },
            } },
            { name = "Well of Sorrow", npcID = 259866, display = 144287, loot = {
                { 277178, 79.18 }, { 278661, 13.32 }, { 278933, 12.11 }, { 278929, 11.96 }, { 278930, 12.32 },
                { 278928, 11.85 }, { 278927, 10.54 }, { 278931, 11.48 }, { 278932, 6.03 }, { 278667, 5.56 },
                { 279495, 2.57 },
            } },
            { name = "Del'lynar Songwood", npcID = 259911, display = 142070, loot = { -- solo otra guía
                { 278943, probable = true }, { 278937, probable = true }, { 278975, probable = true }, { 278941, probable = true }, { 278671, probable = true },
                { 278940, probable = true }, { 278945, probable = true }, { 278665, probable = true }, { 279499, probable = true },
                { 278971, probable = true },
            } },
            { name = "Sonya Darkhallow", npcID = 278397, display = 142071, loot = { -- solo otra guía
                { 279037, probable = true }, { 279038, probable = true }, { 279039, probable = true }, { 269027, probable = true }, { 278957, probable = true },
                { 278977, probable = true }, { 278981, probable = true }, { 278976, probable = true }, { 278944, probable = true }, { 278979, probable = true },
                { 278980, probable = true }, { 278978, probable = true }, { 279503, probable = true }, -- los dos ultimos, 21-12-2026
                { 278987, probable = true }, -- 26-12-2026 (4.0.2)
            } },
            -- Opcional, tras Sonya: muerta, se la resucita con un hechizo normal y abre el paso (otra guía
            -- 3.0.12; PNJ 259913 en Wowhead Forever, demonio). No cuenta para el modo aventura ni para acabar la partida
            { name = "Umbrinoth", npcID = 259913, display = 144614, optional = true, loot = {
                { 278988, 23.08 }, { 278951, 15.38 }, { 278926, 15.38 }, { 278913, 15.38 }, { 278985, 7.69 },
                { 278946, 7.69 }, { 278924, 23.08 }, { 278923, 15.38 }, { 278608, 7.69 },
                -- 21-12-2026: % de Wowhead Forever; los probables, sin atribuir alli aun
                { 278970, 23.08 }, { 278973, 30.77 }, { 278986, 15.38 },
                -- 23-12-2026 (% de Wowhead Forever)
                { 278685, 15.38 }, { 278915, 7.69 }, { 278989, 7.69 },
                { 278922, 15.38 }, { 278613, 15.38 }, { 278925, 15.38 }, { 278917, probable = true },
                { 278956, probable = true }, { 278655, probable = true }, { 278990, probable = true }, { 280573, probable = true }, { 278678, 7.69 },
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
        -- nombre no casa) y los encuentros con otro nombre (boss.encounter): otra guía
        encounterOrder = { "Bandalar", "Old Gloomlurker", "Time-Lost Battalion", "Sylvestris Dusksong", "Anara Chillwind",
            "Elder Minderel", "Tracker Stillwind", "Ancient of Decay", "Gharalis the Abyssal", "Kathris the Haunted",
            "Council of Thorns", "Nythus the Dreambound", "The Wild King" },
        -- Portal: guia de Wowhead (11-12), cerca de Nordrassil; otra guía lo ponia en 85, 33
        entrance = { mapID = 2482, x = 89.0, y = 32.0 }, -- Monte Hyjal
        zone = "hyjal", bossSource = "beta",
        bosses = {
            { name = "Bandalar", npcID = 249790, display = 136071, loot = {
                { 278214, 11.98 }, { 278204, 11.88 }, { 278207, 11.98 }, { 278208, 12.14 }, { 278206, 12.01 },
                { 278212, 10.56 }, { 278202, 12.66 }, { 278215, 11.2 }, { 278509, 12.95 }, { 278213, 11.98 },
                { 278203, 12.01 }, { 278513, 10.98 }, { 278519, 10.43 }, { 278210, 10.95 }, { 278209, 10.46 },
                { 278211, 6.35 }, { 278205, 6.7 }, { 278496, 2.72 }, { 18202 },
            } },
            { name = "Time-Lost Battalion", display = 136165, loot = {
                { 278498, 2.56 },
                { 278264, 10.31 }, { 278267, 11.07 }, { 278269, 10.08 }, { 278260, 12 }, { 278258, 10.6 },
                { 278526, 10.19 }, { 279489, 11.18 }, { 278218, 12.23 }, { 278256, 11.94 }, { 278257, 10.08 },
                { 278255, 11.36 }, { 278539, 11.24 }, { 278263, 10.95 }, { 278259, 5.65 }, { 278268, 5.94 },
                { 278254 }, { 278266 }, { 278520 },
            } },
            { name = "Old Gloomlurker", npcID = 250070, display = 140148, loot = {
                { 278425, 14.15 }, { 278421, 13.38 }, { 278419, 12.33 }, { 278510, 12.13 }, { 278227, 12.01 },
                { 278418, 11.89 }, { 278514, 13.14 }, { 278420, 12.78 }, { 278417, 10.92 }, { 278413, 12.17 },
                { 278508, 11.29 }, { 278226, 11.49 }, { 278424, 11.53 }, { 278426, 11.89 }, { 278416, 10.72 },
                { 278422, 6.81 }, { 278414, 5.76 }, { 278503, 3.02 },
            } },
            { name = "Kathris the Haunted", npcID = 250077, display = 136184, loot = {
                { 279030, 54.62 }, { 279029, 54.08 }, { 279028, 55.03 }, { 278449, 15.25 }, { 278229, 12.39 },
                { 278474, 15.49 }, { 278453, 15.6 }, { 278450, 13.76 }, { 278445, 14.89 }, { 278505, 3.1 },
                { 278463, 6.19 },
            } },
            { name = "Elder Minderel", npcID = 253861, display = 138023, encounter = "The Restoration of Ala'ro", loot = {
                { 278542, 12.75 }, { 278317, 11.43 }, { 278318, 12.58 }, { 278320, 10.2 }, { 278321, 13.28 },
                { 278322, 9.76 }, { 278541, 9.59 }, { 278312, 13.81 }, { 278319, 10.11 }, { 278480, 11.87 },
                { 278222, 10.29 }, { 278501, 3.25 }, { 278313, 10.11 }, { 278314, 5.54 }, { 278315, 10.64 },
                { 278544, 11.43 }, { 278316, 11.87 }, { 278323, 5.89 },
                { 278223, 11.43 },
            } },
            { name = "Council of Thorns", display = 136170, loot = { -- display: Mave Whisperwind (250085), Wowhead Forever
                { 278506, 2.83 }, { 279490, 10.2 },
                { 278407, 9.92 }, { 279488, 18.29 }, { 278454, 15.24 }, { 278457, 10.98 }, { 278409, 14.45 },
                { 278447, 10.48 }, { 278443 }, { 278456 }, { 278455, 16.46 },
                { 278411, 11.61 }, { 278458, 12.5 }, { 278460, 10.37 }, { 278522, 13.31 }, { 278392, 10.2 },
                { 278446, 6.8 }, { 278459, 5.18 },
            } },
            { name = "The Wild King", npcID = 256409, display = 139553, loot = {
                { 278488, 3.31 },
                { 291869, 47.41 }, { 278427, 13.25 }, { 278481, 15.11 }, { 279482, 17.39 }, { 280207, 13.25 },
                { 279026 }, { 279025 }, { 279024 }, { 280213 }, { 278477 }, { 278487, 46.38 },
                { 278478, 16.56 }, { 280210, 13.46 }, { 280208, 12.84 }, { 280211, 11.18 }, { 280209, 10.14 },
                { 278486, 10.35 }, { 280205, 12.01 }, { 278495, 5.59 }, { 280212, 4.35 }, { 280603, 0.62 },
            } },
            { name = "Ancient of Decay", npcID = 250076, display = 137771, loot = {
                { 279486, 12.03 }, { 278216, 12.27 }, { 278240, 11.21 }, { 278511, 11.17 }, { 278253, 10.76 },
                { 278236, 12.11 }, { 279484, 9.58 }, { 278237, 12.19 }, { 278238, 10.8 }, { 278247, 10.93 },
                { 278250, 10.76 }, { 278217, 11.09 }, { 278270, 10.76 }, { 278271, 11.09 }, { 279485, 12.07 },
                { 278239, 6.32 }, { 278248, 5.58 }, { 278251, 11.5 }, { 278497, 2.73 },
            } },
            { name = "Sylvestris Dusksong", npcID = 257638, display = 140306, encounter = "Sylvestris and Stormwraith", loot = {
                { 278499, 3.11 },
                { 278546, 12.08 }, { 278274, 10.7 }, { 278547, 11.27 }, { 278278, 13.92 }, { 278296, 9.72 },
                { 278275, 12.19 }, { 278280, 13.8 }, { 278298, 9.37 }, { 278272, 13.74 }, { 278277, 10.93 },
                { 278294, 11.39 }, { 278537, 10.06 }, { 278295, 11.96 }, { 278220, 11.16 }, { 278297, 5.58 },
                { 278273, 6.73 }, { 278219, 12.13 }, { 18203 },
            } },
            { name = "Gharalis the Abyssal", npcID = 250075, display = 138177, loot = {
                { 279492, 11.86 }, { 278435, 12.71 }, { 280206, 14.62 }, { 278438, 12.08 }, { 278442, 13.77 },
                { 278433, 6.99 }, { 278430, 10.59 }, { 278439, 9.75 }, { 278440, 7.63 }, { 278228, 8.05 },
                { 278434, 11.65 }, { 278428, 10.17 }, { 278545, 12.5 }, { 279491, 13.35 }, { 278432, 14.41 },
                { 278431, 15.04 }, { 278436, 4.87 }, { 278504, 3.6 },
            } },
            { name = "Anara Chillwind", npcID = 249787, display = 136065, encounter = "Priestess of the Eclipse", loot = {
                { 278304, 13.9 }, { 278303, 11.6 }, { 278221, 11.27 }, { 278309, 11.08 }, { 278305, 11.08 },
                { 278300, 11.34 }, { 278310, 11.6 }, { 278306, 11.85 }, { 278299, 12.56 }, { 278311, 11.72 },
                { 278538, 11.27 }, { 278307, 10.19 }, { 278302, 11.85 }, { 279487, 9.8 }, { 278524, 13.26 },
                { 278301, 5.7 }, { 278500, 2.63 }, { 278308, 6.02 },
                { 278540, 5.57 },
            } },
            { name = "Tracker Stillwind", npcID = 250074, display = 136167, loot = {
                { 278502, 2.13 },
                { 279042, 54.44 }, { 278412, 14.79 }, { 279041, 52.4 }, { 279040, 52.59 }, { 278390, 13.96 },
                { 278389, 16.45 }, { 278410, 15.34 }, { 278224, 11.83 }, { 278451, 13.86 }, { 16665, probable = true },
                { 278393, 6.01 },
            } },
            -- modelZoom: el cliente lo escala x8,5 y su caja deja el encuadre pequeno
            { name = "Nythus the Dreambound", npcID = 250078, display = 137726, modelZoom = 0.6, modelShift = { 0.35, 0.3 }, loot = {
                { 278507, probable = true },
                { 278405 }, { 278429 }, { 278475 }, { 278473 }, { 278394 },
                { 278464 }, { 278395 }, { 278461 }, { 266151, probable = true }, -- la rama de Taldramir
                { 278444, probable = true }, { 278476, probable = true }, { 278448, probable = true },
                -- 26-12-2026. Los dos ultimos estaban en el Consejo y en Gharalis: con
                -- cientos de muertes suyas en Wowhead Forever, si los soltaran ya tendrian %
                { 278452, probable = true }, { 278408, probable = true }, { 278441, probable = true },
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
                { 17966, 74.68 }, { 279032, 61.1 }, { 279033, 58.32 }, { 279031, 58.39 }, { 18422, 44.17 },
                { 18423, 38.26 }, { 18705, 23.5 }, { 228165, 9.82 }, { 278549, 10.38 }, { 278551, 9.46 },
                { 278550, 9.17 }, { 228162, 9.25 }, { 18205, 9.39 }, { 17067, 10.03 }, { 278548, 9.17 },
                { 228166, 10.31 }, { 278552, 10.03 }, { 17064, 10.03 }, { 278553, 8.25 }, { 17078, 8.32 },
                { 18813, 8.82 }, { 17068, 4.27 }, { 279047, 3.06 }, { 17075, 4.69 }, { 15410, 0.71 },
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
    -- otra guía). +1500 con The Watchers, una vez.
    [97267] = { name = "Unsullied Owl Statuette", level = 60, minLevel = 60, faction = "Both", starts = { "item:275985" },
        ends = { "name:Thera Duskwhisper" }, repGain = { 2819, 1500 } },
    [97235] = { name = "A Ring of Gems", level = 60, minLevel = 60, faction = "Both", rep = { 2819, 5 }, need = { { 12655, 8 } },
        choice = { 275968, 275969, 275970, 275971 }, starts = { "name:Nelanna Keeneye" }, ends = { "name:Nelanna Keeneye" } },
    -- Cima Hyjal: Jereman, dentro (tras Bandalar; la ultima, junto a Nythus)
    [93314] = { name = "The Gods of the Summit", level = 60, minLevel = 60, faction = "Both", chain = { 93314, 99600, 99602 },
        starts = { "name:Jereman" }, ends = { "name:Jereman" }, repGain = { 2765, 200 } },
    [99600] = { name = "The Darkness Below", level = 60, minLevel = 60, faction = "Both", chain = { 93314, 99600, 99602 },
        starts = { "name:Jereman" }, ends = { "name:Jereman" } },
    [99602] = { name = "The Wild King Must Die", level = 60, minLevel = 60, faction = "Both", chain = { 93314, 99600, 99602 },
        starts = { "name:Jereman" }, ends = { "name:Jereman" }, rewards = { 294110 }, repGain = { 2765, 200 } }, -- Big Bauble Bag (Wowhead Forever)
    -- Cabeza de Onyxia (Wowhead Forever; recompensas de otra guía)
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
    -- Wowhead Forever (20-12) da una sola mision por grupo de clases: las otras ID de otra guía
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
    -- (Wowhead Forever; quien las da y la recompensa, otra guía; la entrega de la guja aun no se sabe)
    [97252] = { name = "Secret of the Barrow Deeps", level = 60, minLevel = 60, faction = "Both", rewards = { 277136 },
        starts = { "name:Thera Duskwhisper" }, ends = { "name:Thera Duskwhisper" } },
    [97273] = { name = "The Darkened Glaive", level = 60, minLevel = 60, faction = "Both", need = { { 269027, 1 } },
        rewards = { 276786 }, warn = "QUEST_WARN_GLAIVE", warnArgs = { "item:269027" }, starts = { "name:Maerion Thaelemaches" }, ends = { "name:Maerion Thaelemaches" } },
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
    ["item:275985"] = { itemID = 275985, inside = true, dungeon = "BARROW" },
    ["item:18423"] = { itemID = 18423, inside = true, dungeon = "ONYXIA" },
    ["item:18422"] = { itemID = 18422, inside = true, dungeon = "ONYXIA" },
    ["name:Nelanna Keeneye"] = { npcID = 266861, name = "Nelanna Keeneye", mapID = 1452, x = 52.8, y = 40.4 },
    ["name:Loren Ravenlock"] = { npcID = 268044, name = "Loren Ravenlock", mapID = 2482, x = 68.6, y = 47.6 },
    ["name:Jereman"] = { name = "Jereman", inside = true, dungeon = "HYJAL" },
    ["name:Maerion Thaelemaches"] = { name = "Maerion Thaelemaches", mapID = 2482, x = 63.3, y = 25.9 }, -- Dae'gun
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
