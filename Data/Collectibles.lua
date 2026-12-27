local _, ns = ...

-- ==========================================
-- OBJETOS ESPECIALES (seccion "Coleccion", UI/Collectibles.lua)
-- ==========================================
-- Objetos utiles y juguetes de WoW Forever, con como se consiguen. Nombre, icono y texto los
-- da el juego (por itemID); aqui solo los hechos. Todos los ID (objetos, misiones y PNJ)
-- comprobados en la API de tooltips de Wowhead Forever el 2026-12-08; coordenadas de los PNJ, de
-- sus paginas de Wowhead Forever (g_mapperData) ese dia. Como se consiguen:
-- guias de conquestcapped.com, method.gg y lfcarry.com (08-12); ver
-- _project/docs/DungeonQuestAtlas/objetos-especiales.md.
--
--   id: itemID; cat: "useful" o "toy"; faction: "Alliance" / "Horde" (nil: las dos)
--   level: nivel minimo para usarlo o cogerlo
--   src: lineas de "como conseguirlo", en orden:
--     { "quest", questID }             recompensa de una mision (clic: su hoja si DQA la tiene)
--     { "chain", questID }             al final de una cadena (questID: el primer paso)
--     { "drop", npcID, "Name", mapID, { x, y }... } botin de un PNJ (nombre del juego por npcID);
--                                      mapID: su zona; { x, y }: donde sale (boton "Marcar")
--     { "npc", npcID, "Name", mapID, { x, y }... } lo vende o lo da ese PNJ
--     { "worlddrop", nivel }           botin de mundo de enemigos de ese nivel o mas
--     { "prof", skill, schematicID }   Ingenieria con esa habilidad; el esquema como objeto
--     { "event", "LUNAR" }             solo en ese evento (Data/Events.lua)
--     { "legacy", puntos }             recompensa del Legado
--     { "store" } / { "promo" }        tienda del juego / promocion del lanzamiento (ya no)
--     { "note", "COL_NOTE_X" }         texto propio (L); sin nombres de zona: esos los da el juego
--     { "zone", mapID }                 donde (nombre de la zona del juego)
--     { "dungeon", "KEY" }              en esa mazmorra (clic: su pagina)
--     { "raid", "KEY" }                 en esa banda (clic: su pagina)
--     { "spots", mapID, { x, y }, ... } sitios posibles en el mapa (boton "Marcar")

ns.Collectibles = {
    -- Objetos utiles ----------------------------------------------------------
    { id = 211527, cat = "useful", level = 14, src = {
        { "chain", 79192 }, { "note", "COL_NOTE_BEDROLL" } } },
    { id = 280612, cat = "useful", src = {
        { "quest", 98372 }, { "note", "COL_NOTE_TORCH" },
        -- Cadaveres de la Guardia Nocturna en Bosque del Ocaso (lfcarry.com, una sola fuente)
        { "spots", 1431, { 18.1, 55.2 }, { 20.9, 34.4 }, { 23.7, 33.4 }, { 21.8, 72.6 }, { 30.0, 67.4 }, { 47.8, 59.4 } } } },

    -- Juguetes -----------------------------------------------------------------
    { id = 279471, cat = "toy", level = 48, src = { { "dungeon", "ALCAZ" }, { "note", "COL_NOTE_ALCAZ" }, { "zone", 1436 } } },
    { id = 221315, cat = "toy", level = 48, src = { { "quest", 82062 } } },
    { id = 276242, cat = "toy", faction = "Alliance", level = 18, src = { { "chain", 1046 } } },
    { id = 276896, cat = "toy", level = 44, src = { { "quest", 96609 }, { "note", "COL_NOTE_SHIMMERWINE" }, { "zone", 1447 } } },
    { id = 270868, cat = "toy", faction = "Alliance", src = { { "quest", 95818 }, { "note", "COL_NOTE_SIGNPOST" } } },
    { id = 270870, cat = "toy", faction = "Horde", src = { { "quest", 95821 }, { "note", "COL_NOTE_SIGNPOST" } } },
    { id = 284164, cat = "toy", src = { { "drop", 243893, "High General Abbendis", 1423, { 80.0, 74.0 } } } },
    { id = 286573, cat = "toy", level = 60, src = { { "drop", 14473, "Lapress", 1451, { 41.2, 82.2 }, { 44.6, 54.8 }, { 50.2, 82.0 }, { 50.4, 76.2 } } } },
    { id = 13379, cat = "toy", level = 53, src = { { "drop", 10558, "Hearthsinger Forresten" }, { "dungeon", "STRAT_LIVE" } } },
    { id = 1973, cat = "toy", level = 54, src = { { "worlddrop", 50 }, { "drop", 11498, "Skarr the Unbreakable", 1444, { 62.4, 30.2 } } } },
    { id = 18660, cat = "toy", src = { { "prof", 250, 18661 }, { "note", "COL_NOTE_GNOMISH" },
        { "drop", 8920, "Weapon Technician" }, { "dungeon", "BRD" } } },
    { id = 22728, cat = "toy", src = { { "prof", 275, 22729 }, { "event", "DARKMOON" } } },
    { id = 17716, cat = "toy", src = { { "prof", 190, 17720 }, { "event", "WINTER" } } },
    { id = 269900, cat = "toy", src = { { "prof", 190, 269901 }, { "note", "COL_NOTE_CENTAUR" },
        { "npc", 253139, "Gorhak", 1443, { 66.2, 79.4 } }, { "npc", 253140, "Molkar", 1443, { 35.6, 92.0 } } } },
    { id = 21540, cat = "toy", level = 40, src = { { "quest", 8868 }, { "event", "LUNAR" } } },
    { id = 276236, cat = "toy", src = { { "legacy", 15 } } },
    { id = 280740, cat = "toy", src = { { "store" } } },
    { id = 289439, cat = "toy", src = { { "promo" } } },

    -- Monturas (Wowhead Forever, 2026-12-09) -------------------------------------------
    { id = 13086, cat = "mount", display = 10426, faction = "Alliance", level = 60, src = { { "npc", 10618, "Rivern Frostwind", 1452, { 49.8, 9.8 } } } },
    { id = 13335, cat = "mount", display = 10718, level = 60, src = { { "drop", 10440, "Baron Rivendare" }, { "dungeon", "STRAT_UD" } } },
    { id = 2411, cat = "mount", display = 2402, faction = "Alliance", level = 40, src = { { "quest", 97171 }, { "npc", 1460, "Unger Statforth", 1437, { 8.4, 54.4 } } } },
    { id = 277960, cat = "mount", display = 12246, faction = "Horde", level = 40, src = { { "quest", 97446 }, { "npc", 269152, "Tylana Clawhoof", 1442, { 46, 59.8 } } } },
    { id = 269681, cat = "mount", display = 12246, level = 40, src = { { "quest", 96996 }, { "npc", 265756, "Genn Fairweather", 2521, { 53.8, 81.2 } } } },
    { id = 274706, cat = "mount", display = 6448, faction = "Alliance", level = 40, src = { { "quest", 95511 }, { "npc", 4730, "Lelanai", 1457, { 38.2, 15.4 } } } },
    { id = 276063, cat = "mount", display = 10671, faction = "Horde", level = 40, src = { { "quest", 96997 }, { "npc", 4731, "Zachariah Post", 1420, { 59.8, 52.6 } } } },
    { id = 18242, cat = "mount", display = 14330, faction = "Alliance", level = 40, src = { { "npc", 12783, "Lieutenant Karter", 1453, { 74.4, 67.4 } } } },
    { id = 8629, cat = "mount", display = 6448, faction = "Alliance", level = 40, src = { { "quest", 95511 }, { "npc", 4730, "Lelanai", 1457, { 38.2, 15.4 } } } },
    { id = 269683, cat = "mount", display = 12246, level = 40, src = { { "quest", 96996 }, { "npc", 265756, "Genn Fairweather", 2521, { 53.8, 81.2 } } } },
    { id = 274799, cat = "mount", display = 10720, faction = "Horde", level = 60, src = { { "quest", 99211 }, { "npc", 4731, "Zachariah Post", 1420, { 59.8, 52.6 } } } },
    { id = 23720, cat = "mount", display = 17158, level = 20, src = { { "raredrop" } } },
    { id = 8632, cat = "mount", display = 6444, faction = "Alliance", level = 40, src = { { "quest", 95511 }, { "npc", 4730, "Lelanai", 1457, { 38.2, 15.4 } } } },
    { id = 274930, cat = "mount", display = 12246, level = 40, src = { { "quest", 96996 }, { "npc", 265756, "Genn Fairweather", 2521, { 53.8, 81.2 } } } },
    { id = 269671, cat = "mount", display = 12245, level = 60, src = { { "quest", 99216 }, { "npc", 265756, "Genn Fairweather", 2521, { 53.8, 81.2 } } } },
    { id = 8631, cat = "mount", display = 6080, faction = "Alliance", level = 40, src = { { "quest", 95511 }, { "npc", 4730, "Lelanai", 1457, { 38.2, 15.4 } } } },
    { id = 18766, cat = "mount", display = 14331, faction = "Alliance", level = 60, src = { { "npc", 4730, "Lelanai", 1457, { 38.2, 15.4 } } } },
    { id = 1041, cat = "mount", display = 207, faction = "Horde", level = 40, src = { { "quest", 96994 }, { "npc", 3362, "Ogunaro Wolfrunner", 1454, { 69.2, 12.6 } } } },
    { id = 18902, cat = "mount", display = 14632, faction = "Alliance", level = 60, src = { { "npc", 4730, "Lelanai", 1457, { 38.2, 15.4 } } } },
    { id = 18767, cat = "mount", display = 14332, faction = "Alliance", level = 60, src = { { "npc", 4730, "Lelanai", 1457, { 38.2, 15.4 } } } },
    { id = 18246, cat = "mount", display = 14388, faction = "Horde", level = 40, src = { { "npc", 12796, "Raider Bork", 1454, { 37.4, 64.6 } } } },
    { id = 5864, cat = "mount", display = 2736, faction = "Alliance", level = 40, src = { { "quest", 97017 }, { "npc", 1261, "Veron Amberstill", 1426, { 63.4, 50.4 } } } },
    { id = 13331, cat = "mount", display = 10670, faction = "Horde", level = 40, src = { { "quest", 96997 }, { "npc", 4731, "Zachariah Post", 1420, { 59.8, 52.6 } } } },
    { id = 274933, cat = "mount", display = 12245, level = 60, src = { { "quest", 99216 }, { "npc", 265756, "Genn Fairweather", 2521, { 53.8, 81.2 } } } },
    { id = 18241, cat = "mount", display = 14337, faction = "Alliance", level = 40, src = { { "npc", 12783, "Lieutenant Karter", 1453, { 74.4, 67.4 } } } },
    { id = 13332, cat = "mount", display = 10671, faction = "Horde", level = 40, src = { { "quest", 96997 }, { "npc", 4731, "Zachariah Post", 1420, { 59.8, 52.6 } } } },
    { id = 18791, cat = "mount", display = 10721, faction = "Horde", level = 60, src = { { "quest", 99211 }, { "npc", 4731, "Zachariah Post", 1420, { 59.8, 52.6 } } } },
    { id = 269678, cat = "mount", display = 12245, level = 60, src = { { "quest", 99216 }, { "npc", 265756, "Genn Fairweather", 2521, { 53.8, 81.2 } } } },
    { id = 18245, cat = "mount", display = 14334, faction = "Horde", level = 40, src = { { "npc", 12796, "Raider Bork", 1454, { 37.4, 64.6 } } } },
    { id = 8588, cat = "mount", display = 4806, faction = "Horde", level = 40, src = { { "quest", 96989 }, { "npc", 7952, "Zjolnir", 1411, { 55.2, 75.4 } } } },
    { id = 5665, cat = "mount", display = 2327, faction = "Horde", level = 40, src = { { "quest", 96994 }, { "npc", 3362, "Ogunaro Wolfrunner", 1454, { 69.2, 12.6 } } } },
    { id = 18248, cat = "mount", display = 10719, faction = "Horde", level = 40, src = { { "npc", 12796, "Raider Bork", 1454, { 37.4, 64.6 } } } },
    { id = 5873, cat = "mount", display = 2786, faction = "Alliance", level = 40, src = { { "quest", 97017 }, { "npc", 1261, "Veron Amberstill", 1426, { 63.4, 50.4 } } } },
    { id = 1132, cat = "mount", display = 247, faction = "Horde", level = 40, src = { { "quest", 96994 }, { "npc", 3362, "Ogunaro Wolfrunner", 1454, { 69.2, 12.6 } } } },
    { id = 18244, cat = "mount", display = 14577, faction = "Alliance", level = 40, src = { { "npc", 12783, "Lieutenant Karter", 1453, { 74.4, 67.4 } } } },
    { id = 18797, cat = "mount", display = 14575, faction = "Horde", level = 60, src = { { "npc", 3362, "Ogunaro Wolfrunner", 1454, { 69.2, 12.6 } } } },
    { id = 5668, cat = "mount", display = 2328, faction = "Horde", level = 40, src = { { "quest", 96994 }, { "npc", 3362, "Ogunaro Wolfrunner", 1454, { 69.2, 12.6 } } } },
    { id = 13333, cat = "mount", display = 10672, faction = "Horde", level = 40, src = { { "quest", 96997 }, { "npc", 4731, "Zachariah Post", 1420, { 59.8, 52.6 } } } },
    { id = 13334, cat = "mount", display = 10720, faction = "Horde", level = 60, src = { { "quest", 99211 }, { "npc", 4731, "Zachariah Post", 1420, { 59.8, 52.6 } } } },
    { id = 13322, cat = "mount", display = 9476, faction = "Alliance", level = 40, src = { { "quest", 97046 }, { "npc", 7955, "Milli Featherwhistle", 1426, { 49.2, 48 } } } },
    { id = 18247, cat = "mount", display = 14348, faction = "Horde", level = 40, src = { { "npc", 12796, "Raider Bork", 1454, { 37.4, 64.6 } } } },
    { id = 8592, cat = "mount", display = 6473, faction = "Horde", level = 40, src = { { "quest", 96989 }, { "npc", 7952, "Zjolnir", 1411, { 55.2, 75.4 } } } },
    { id = 5872, cat = "mount", display = 2785, faction = "Alliance", level = 40, src = { { "quest", 97017 }, { "npc", 1261, "Veron Amberstill", 1426, { 63.4, 50.4 } } } },
    { id = 8591, cat = "mount", display = 6472, faction = "Horde", level = 40, src = { { "quest", 96989 }, { "npc", 7952, "Zjolnir", 1411, { 55.2, 75.4 } } } },
    { id = 18787, cat = "mount", display = 14576, faction = "Alliance", level = 60, src = { { "npc", 1261, "Veron Amberstill", 1426, { 63.4, 50.4 } } } },
    { id = 18790, cat = "mount", display = 14342, faction = "Horde", level = 60, src = { { "npc", 7952, "Zjolnir", 1411, { 55.2, 75.4 } } } },
    { id = 18796, cat = "mount", display = 14573, faction = "Horde", level = 60, src = { { "npc", 3362, "Ogunaro Wolfrunner", 1454, { 69.2, 12.6 } } } },
    { id = 18243, cat = "mount", display = 14372, faction = "Alliance", level = 40, src = { { "npc", 12783, "Lieutenant Karter", 1453, { 74.4, 67.4 } } } },
    { id = 18798, cat = "mount", display = 14574, faction = "Horde", level = 60, src = { { "npc", 3362, "Ogunaro Wolfrunner", 1454, { 69.2, 12.6 } } } },
    { id = 18789, cat = "mount", display = 14344, faction = "Horde", level = 60, src = { { "npc", 7952, "Zjolnir", 1411, { 55.2, 75.4 } } } },
    { id = 18785, cat = "mount", display = 14346, faction = "Alliance", level = 60, src = { { "npc", 1261, "Veron Amberstill", 1426, { 63.4, 50.4 } } } },
    { id = 18788, cat = "mount", display = 14339, faction = "Horde", level = 60, src = { { "npc", 7952, "Zjolnir", 1411, { 55.2, 75.4 } } } },
    { id = 18793, cat = "mount", display = 14349, faction = "Horde", level = 60, src = { { "npc", 3685, "Harb Clawhoof", 1412, { 46.6, 62 } } } },
    { id = 8563, cat = "mount", display = 9473, faction = "Alliance", level = 40, src = { { "quest", 97046 }, { "npc", 7955, "Milli Featherwhistle", 1426, { 49.2, 48 } } } },
    { id = 18786, cat = "mount", display = 14347, faction = "Alliance", level = 60, src = { { "npc", 1261, "Veron Amberstill", 1426, { 63.4, 50.4 } } } },
    { id = 18772, cat = "mount", display = 14374, faction = "Alliance", level = 60, src = { { "npc", 7955, "Milli Featherwhistle", 1426, { 49.2, 48 } } } },
    { id = 18773, cat = "mount", display = 14376, faction = "Alliance", level = 60, src = { { "npc", 7955, "Milli Featherwhistle", 1426, { 49.2, 48 } } } },
    { id = 8595, cat = "mount", display = 6569, faction = "Alliance", level = 40, src = { { "quest", 97046 }, { "npc", 7955, "Milli Featherwhistle", 1426, { 49.2, 48 } } } },
    { id = 18774, cat = "mount", display = 14377, faction = "Alliance", level = 60, src = { { "npc", 7955, "Milli Featherwhistle", 1426, { 49.2, 48 } } } },
    { id = 18795, cat = "mount", display = 14579, faction = "Horde", level = 60, src = { { "npc", 3685, "Harb Clawhoof", 1412, { 46.6, 62 } } } },
    { id = 13321, cat = "mount", display = 10661, faction = "Alliance", level = 40, src = { { "quest", 97046 }, { "npc", 7955, "Milli Featherwhistle", 1426, { 49.2, 48 } } } },
    { id = 18794, cat = "mount", display = 14578, faction = "Horde", level = 60, src = { { "npc", 3685, "Harb Clawhoof", 1412, { 46.6, 62 } } } },
    { id = 211498, cat = "mount", display = 9991, faction = "Alliance", level = 25, src = { { "npc", 14753, "Illiyana Moonblaze", 1440, { 61.4, 83.8 } } } },
    { id = 211499, cat = "mount", display = 2326, faction = "Horde", level = 25, src = { { "npc", 14754, "Kelm Hargunth", 1413, { 46.6, 8.4 } } } },
    { id = 19872, cat = "mount", display = 15289, level = 60, src = { { "drop", 11382, "Bloodlord Mandokir" } } },
    { id = 216492, cat = "mount", display = 6469, level = 40, src = { { "zone", 1434 } } },
    -- Cima Hyjal: The Wild King (Wowhead Forever, 0,78 %); display de MountXDisplay del cliente (wago.tools, 1.60.1.71346)
    { id = 280603, cat = "mount", display = 146836, level = 60, src = { { "drop", 256409, "The Wild King" }, { "raid", "HYJAL" } } },

    -- Mascotas (Wowhead Forever, 2026-12-09) -------------------------------------------
    { id = 11903, cat = "pet", display = 9209, src = { { "drop", 260422, "Ashen Acolyte", 2482, { 42.2, 72.4 } } } },
    { id = 11474, cat = "pet", display = 6294, level = 37, src = { { "raredrop" }, { "zone", 1444 }, { "quest", 4298 } } },
    { id = 275682, cat = "pet", display = 144879, level = 1, src = { { "quest", 97583 } } },
    { id = 8499, cat = "pet", display = 6290, src = { { "raredrop" }, { "zone", 1437 } } },
    { id = 268503, cat = "pet", display = 6293, src = { { "raredrop" }, { "zone", 1452 } } },
    { id = 10822, cat = "pet", display = 6288, src = { { "raredrop" } } },
    { id = 277508, cat = "pet", display = 145568, src = { { "npc", 268745, "Mayhoa Skyhoof", 1454, { 62.4, 39.4 } } } },
    { id = 8498, cat = "pet", display = 6291, src = { { "drop", 741, "Dreaming Whelp", 1435, { 11.4, 65.4 } } } },
    { id = 280347, cat = "pet", display = 146639, src = { { "rep", 2758, 7 }, { "npc", 254151, "Vayn Moongaze", 2521, { 63.3, 38.1 } } } },
    { id = 11826, cat = "pet", display = 8910, src = { { "craft" } } },
    { id = 280456, cat = "pet", display = 117132, level = 25, src = { { "quest", 93176 } } },
    { id = 249895, cat = "pet", display = 132023, src = { { "container", 249900 } } },
    { id = 282047, cat = "pet", display = 147381, src = { { "drop", 3581, "Sewer Beast", 1453, { 47.1, 59.5 } } } },
    { id = 276275, cat = "pet", display = 145177, src = { { "npc", 15078, "Jang", 1434, { 27.4, 76.8 } } } },
    { id = 268502, cat = "pet", display = 6292, src = { { "raredrop" } } },
    { id = 8491, cat = "pet", display = 5448, src = { { "raredrop" } } },
    { id = 13343, cat = "pet", display = 112666, src = { { "raredrop" } } },
    { id = 8490, cat = "pet", display = 5585, src = { { "drop", 645, "Cookie" }, { "dungeon", "DM" } } },
    { id = 284214, cat = "pet", display = 147738, src = { { "drop", 7137, "Immolatus", 1448, { 34.6, 52 } } } },
    { id = 282637, cat = "pet", display = 3248, src = { { "drop", 14268, "Lord Condar", 1432, { 62, 77.4 } } } },
    { id = 20769, cat = "pet", display = 15436, src = { { "container", 20768 } } },
    { id = 249898, cat = "pet", display = 132025, src = { { "container", 249900 } } },
    { id = 8494, cat = "pet", display = 6192, src = { { "raredrop" }, { "zone", 1434 } } },
    { id = 274956, cat = "pet", display = 6193, src = { { "raredrop" }, { "zone", 2482 } } },
    { id = 284176, cat = "pet", display = 147717, src = { { "drop", 2172, "Strider Clutchmother", 1439, { 34.5, 86.9 } } } },
    { id = 277714, cat = "pet", display = 145638, src = { { "legacy", 25 }, { "quest", 96383 } } },
    { id = 21277, cat = "pet", display = 10269, src = { { "craft" } } },
    { id = 8492, cat = "pet", display = 5207, src = { { "drop", 657, "Defias Pirate" }, { "dungeon", "DM" } } },
    { id = 8485, cat = "pet", display = 5556, src = { { "npc", 6367, "Donni Anthania", 1429, { 44.2, 53.2 } } } },
    { id = 10398, cat = "pet", display = 7920, level = 40, src = { { "quest", 3721 } } },
    { id = 280803, cat = "pet", display = 6300, src = { { "npc", 8665, "Shylenai", 1457, { 69.4, 45.4 } } } },
    { id = 277493, cat = "pet", display = 11709, level = 25, src = { { "container", 277651 } } },
    { id = 11027, cat = "pet", display = 901, src = { { "npc", 14860, "Flik", 1429, { 40.4, 69.4 } } } },
    { id = 13342, cat = "pet", src = { { "raredrop" } } },
    { id = 8487, cat = "pet", display = 5554, src = { { "npc", 6367, "Donni Anthania", 1429, { 44.2, 53.2 } } } },
    { id = 280797, cat = "pet", display = 328, src = { { "npc", 1263, "Yarlyn Amberstill", 1426, { 63.2, 50.2 } } } },
    { id = 11023, cat = "pet", display = 147417, src = { { "npc", 6548, "Magus Tirth", 1441, { 78.2, 75.8 } } } },
    { id = 280794, cat = "pet", display = 146884, src = { { "npc", 8401, "Halpa", 1456, { 62.2, 58.4 } } } },
    { id = 11825, cat = "pet", display = 8909, src = { { "craft" } } },
    { id = 8488, cat = "pet", display = 5555, src = { { "npc", 6367, "Donni Anthania", 1429, { 44.2, 53.2 } } } },
    { id = 280795, cat = "pet", display = 146882, src = { { "npc", 8401, "Halpa", 1456, { 62.2, 58.4 } } } },
    { id = 11026, cat = "pet", display = 6295, src = { { "npc", 14860, "Flik", 1429, { 40.4, 69.4 } } } },
    { id = 280703, cat = "pet", display = 2958, src = { { "npc", 8404, "Xan'tish", 1454, { 19, 59.8 } } } },
    { id = 8486, cat = "pet", display = 5586, src = { { "npc", 6367, "Donni Anthania", 1429, { 44.2, 53.2 } } } },
    { id = 15996, cat = "pet", display = 901, src = { { "craft" } } },
    { id = 8497, cat = "pet", display = 6302, level = 1, src = { { "npc", 1263, "Yarlyn Amberstill", 1426, { 63.2, 50.2 } } } },
    { id = 8500, cat = "pet", display = 4615, src = { { "npc", 8665, "Shylenai", 1457, { 69.4, 45.4 } } } },
    { id = 249897, cat = "pet", display = 11634, src = { { "raredrop" } } },
    { id = 280697, cat = "pet", display = 146859, src = { { "npc", 8403, "Jeremiah Payson", 1458, { 67.4, 43.4 } } } },
    { id = 10394, cat = "pet", display = 1072, src = { { "npc", 8401, "Halpa", 1456, { 62.2, 58.4 } } } },
    { id = 280801, cat = "pet", display = 4626, src = { { "npc", 1263, "Yarlyn Amberstill", 1426, { 63.2, 50.2 } } } },
    { id = 8501, cat = "pet", display = 6299, src = { { "npc", 8665, "Shylenai", 1457, { 69.4, 45.4 } } } },
    { id = 8496, cat = "pet", display = 6191, src = { { "npc", 2663, "Narkk", 1434, { 28.2, 74.4 } } } },
    { id = 280699, cat = "pet", display = 146860, src = { { "npc", 8403, "Jeremiah Payson", 1458, { 67.4, 43.4 } } } },
    { id = 8495, cat = "pet", display = 6190, src = { { "npc", 2663, "Narkk", 1434, { 28.2, 74.4 } } } },
    { id = 275069, cat = "pet", display = 148790, level = 5, src = { { "container", 277651 } } },
    { id = 10393, cat = "pet", display = 2177, src = { { "npc", 8403, "Jeremiah Payson", 1458, { 67.4, 43.4 } } } },
    { id = 4401, cat = "pet", display = 7937, src = { { "craft" } } },
    { id = 286604, cat = "pet", display = 12336, level = 50, src = { { "drop", 14477, "Grubthor", 1451, { 24.2, 78.6 } } } },
    { id = 11110, cat = "pet", display = 304, src = { { "raredrop" } } },
    { id = 277483, cat = "pet", display = 148792, level = 16, src = { { "container", 277651 } } },
    { id = 249896, cat = "pet", display = 132024, src = { { "raredrop" } } },
    { id = 10360, cat = "pet", display = 1206, src = { { "npc", 8404, "Xan'tish", 1454, { 19, 59.8 } } } },
    { id = 23083, cat = "pet", display = 122023, level = 50, src = { { "quest", 9319 } } },
    { id = 21308, cat = "pet", display = 15904, src = { { "drop", 11870, "Archibald", 1458, { 56.4, 33.2 } } } },
    { id = 10392, cat = "pet", display = 6303, src = { { "npc", 8404, "Xan'tish", 1454, { 19, 59.8 } } } },
    { id = 10361, cat = "pet", display = 2957, src = { { "npc", 8404, "Xan'tish", 1454, { 19, 59.8 } } } },

    -- Monturas y mascotas de Wowhead Forever (listas de objetos, origen y quien lo suelta o vende; 20-12-2026).
    -- auto: como las del diario, solo si el cliente la tiene y no esta oculta (o ya la tienes)
    { id = 280579, cat = "mount", auto = true, level = 60, src = { { "npc", 266861, "Nelanna Keeneye" } } },
    { id = 19029, cat = "mount", auto = true, faction = "Horde", level = 60, src = { { "npc", 13219, "Jekyll Flandring" } } },
    { id = 19030, cat = "mount", auto = true, faction = "Alliance", level = 60, src = { { "npc", 13217, "Thanthaldis Snowgleam" } } },
    { id = 22781, cat = "pet", auto = true, src = { { "quest", 9273 } } },
}

-- Las categorias, en el orden del desplegable
ns.COLLECT_CATS = { "useful", "toy", "mount", "pet" }

-- ==========================================
-- TODAS LAS MONTURAS Y MASCOTAS DEL CLIENTE
-- ==========================================
-- Tablas Mount y BattlePetSpecies del cliente de WoW Forever (wago.tools, build 1.60.1.71346, 20-12-2026).
-- Las que no estan arriba (sin como conseguirlas) salen igual en Coleccion, con nombre, icono y
-- modelo del juego. Como el diario del juego: las "ocultas hasta aprenderlas" solo si las tienes.
-- Fuera: las [PH] (sin terminar) y los tanques de Ahn'Qiraj (tipo 241; Forever no tiene AQ).
--   ClientMounts[mountID] = true si solo sale aprendida (Mount.Flags 0x40)
--   ClientPets[speciesID] = 2 siempre, 1 solo aprendida (0x4000), 0 nunca (0x20, fuera del diario);
--                           { n, "Horde" / "Alliance" } si es de una faccion (0x100 / 0x200)
-- Monturas de clase: PlayerCondition del cliente (ClassMask 2 paladin, 256 brujo)
ns.ClassMounts = { [17] = "WARLOCK", [83] = "WARLOCK", [41] = "PALADIN", [84] = "PALADIN", [2923] = "PALADIN", [3001] = "PALADIN" }
ns.ClientMounts = {
    [6] = false, -- Brown Horse
    [7] = true, -- Gray Wolf
    [8] = true, -- White Stallion
    [9] = false, -- Black Stallion
    [11] = false, -- Pinto Horse
    [12] = true, -- Black Wolf
    [13] = true, -- Red Wolf
    [14] = false, -- Large Timber Wolf
    [15] = true, -- Winter Wolf
    [17] = false, -- Summon Felsteed
    [18] = false, -- Chestnut Mare
    [19] = false, -- Dire Wolf
    [20] = false, -- Brown Wolf
    [21] = false, -- Gray Ram
    [22] = true, -- Black Ram
    [24] = false, -- White Ram
    [25] = false, -- Brown Ram
    [26] = false, -- Striped Frostsaber
    [27] = false, -- Emerald Raptor
    [28] = true, -- Skeletal Horse
    [31] = false, -- Spotted Frostsaber
    [32] = true, -- Tiger
    [34] = false, -- Striped Nightsaber
    [35] = true, -- Ivory Raptor
    [36] = false, -- Turquoise Raptor
    [38] = false, -- Violet Raptor
    [39] = false, -- Red Mechanostrider
    [40] = false, -- Blue Mechanostrider
    [41] = false, -- Summon Warhorse
    [42] = true, -- White Mechanostrider
    [43] = true, -- Green Mechanostrider
    [45] = true, -- Nightsaber
    [46] = true, -- Frostsaber
    [50] = true, -- Red Wolf
    [51] = true, -- Arctic Wolf
    [52] = true, -- Palomino Stallion
    [53] = true, -- White Stallion
    [54] = true, -- Mottled Red Raptor
    [55] = false, -- Winterspring Frostsaber
    [56] = true, -- Ivory Raptor
    [57] = false, -- Green Mechanostrider
    [58] = false, -- Unpainted Mechanostrider
    [62] = true, -- Icy Blue Mechanostrider
    [63] = true, -- Frost Ram
    [64] = true, -- Black Ram
    [65] = false, -- Red Skeletal Horse
    [66] = false, -- Blue Skeletal Horse
    [67] = false, -- Brown Skeletal Horse
    [68] = false, -- Green Skeletal Warhorse
    [69] = false, -- Rivendare's Deathcharger
    [70] = true, -- Riding Kodo
    [71] = false, -- Gray Kodo
    [72] = false, -- Brown Kodo
    [73] = true, -- Green Kodo
    [74] = true, -- Teal Kodo
    [75] = false, -- Black War Steed
    [76] = false, -- Black War Kodo
    [77] = false, -- Black Battlestrider
    [78] = false, -- Black War Ram
    [79] = false, -- Black War Raptor
    [80] = false, -- Red Skeletal Warhorse
    [81] = false, -- Black War Tiger
    [82] = false, -- Black War Wolf
    [83] = false, -- Summon Dreadsteed
    [84] = false, -- Summon Charger
    [85] = false, -- Swift Mistsaber
    [87] = false, -- Swift Frostsaber
    [88] = false, -- Swift Yellow Mechanostrider
    [89] = false, -- Swift White Mechanostrider
    [90] = false, -- Swift Green Mechanostrider
    [91] = false, -- Swift Palomino
    [92] = false, -- Swift White Steed
    [93] = false, -- Swift Brown Steed
    [94] = false, -- Swift Brown Ram
    [95] = false, -- Swift Gray Ram
    [96] = false, -- Swift White Ram
    [97] = false, -- Swift Blue Raptor
    [98] = false, -- Swift Olive Raptor
    [99] = false, -- Swift Orange Raptor
    [100] = false, -- Purple Skeletal Warhorse
    [101] = false, -- Great White Kodo
    [102] = false, -- Great Gray Kodo
    [103] = false, -- Great Brown Kodo
    [104] = false, -- Swift Brown Wolf
    [105] = false, -- Swift Timber Wolf
    [106] = false, -- Swift Gray Wolf
    [107] = false, -- Swift Stormsaber
    [108] = false, -- Frostwolf Howler
    [109] = false, -- Stormpike Battle Charger
    [110] = true, -- Swift Razzashi Raptor
    [111] = true, -- Swift Zulian Tiger
    [116] = true, -- Summon Black Qiraji Battle Tank
    [121] = true, -- Summon Black Qiraji Battle Tank
    [125] = true, -- Riding Turtle
    [311] = false, -- Venomhide Ravasaur
    [2864] = false, -- Golden Sabercat
    [2918] = false, -- Green Skeletal Horse
    [2919] = false, -- Dark Skeletal Horse
    [2920] = false, -- Purple Skeletal Horse
    [2923] = false, -- Summon Warhorse
    [2952] = false, -- Swift Empyrean Galestrider
    [2953] = false, -- Swift Regal Galestrider
    [2954] = false, -- Swift Stormy Galestrider
    [2955] = false, -- Empyrean Galestrider
    [2957] = false, -- Regal Galestrider
    [2958] = false, -- Stormy Galestrider
    [2971] = false, -- Translocation
    [2978] = false, -- Swift Hyjal Stag
    [2995] = false, -- Striped Dawnsaber
    [2996] = false, -- Ochre Skeletal Warhorse
    [2997] = false, -- Umber Galestrider
    [2998] = false, -- Swift Umber Galestrider
    [3001] = false, -- Summon Forsaken Charger
    [3037] = false, -- White Kodo
    [3038] = false, -- Black Skeletal Horse
    [3067] = false, -- Pack Kodo
    [3085] = false, -- Spectral Bear
    [3089] = false, -- Lavender Kodo
    [3090] = false, -- Caravan Kodo
    [3111] = true, -- Cerulean Prideclaw
    [3115] = true, -- Black Warden Saber Mount
    [3116] = true, -- Brown Warden Saber Mount
    [3117] = true, -- Gray Warden Saber Mount
    [3118] = true, -- White Warden Saber Mount
    [3120] = true, -- Black Devilsaur Mount
    [3121] = true, -- Blue Devilsaur Mount
    [3122] = true, -- Green Devilsaur Mount
    [3123] = true, -- Purple Devilsaur Mount
    [3124] = true, -- White Devilsaur Mount
    [3126] = true, -- Black Druid Moose Mount
    [3127] = true, -- White Druid Moose Mount
    [3128] = true, -- Green Druid Moose Mount
    [3129] = true, -- Gray Druid Moose Mount
    [3130] = true, -- Veteran Adventurer's Loyal Companion
    [3169] = true, -- Spectral Wolf Pack
    [3167] = true, -- Verdant Sea Turtle
    [3168] = true, -- Crimson Rooster
}
ns.ClientPets = {
    [39] = 2,
    [40] = 2,
    [41] = 2,
    [42] = 2,
    [43] = 2,
    [44] = 2,
    [45] = 2,
    [46] = 2,
    [47] = 2,
    [49] = 2,
    [50] = 2,
    [51] = 2,
    [52] = 2,
    [55] = 2,
    [56] = 2,
    [57] = 2,
    [58] = 2,
    [59] = 2,
    [64] = 2,
    [65] = 2,
    [67] = 2,
    [68] = 2,
    [69] = 0,
    [70] = 2,
    [72] = 2,
    [74] = 2,
    [75] = 2,
    [77] = 2,
    [78] = 2,
    [83] = 2,
    [85] = 2,
    [86] = 1,
    [87] = 2,
    [89] = 2,
    [90] = 2,
    [92] = 1,
    [93] = 1,
    [94] = 1,
    [95] = 2,
    [106] = 2,
    [107] = 1,
    [111] = 1,
    [114] = 2,
    [116] = 2,
    [117] = 2,
    [118] = 2,
    [119] = 2,
    [120] = 2,
    [121] = 1,
    [122] = 2,
    [124] = 1,
    [125] = 2,
    [126] = 2,
    [127] = 2,
    [128] = 2,
    [130] = 1,
    [162] = 2,
    [341] = { 2, "Alliance" },
    [342] = { 2, "Horde" },
    [757] = 1,
    [758] = 1,
    [1073] = 0,
    [1168] = 1,
    [1563] = 2,
    [1927] = 1,
    [4172] = 0,
    [4180] = 2,
    [4182] = 0,
    [4183] = 0,
    [4184] = 0,
    [4185] = 0,
    [5004] = 2,
    [5005] = 2,
    [5006] = 2,
    [5008] = 1,
    [5018] = 2,
    [5047] = 1,
    [5069] = 2,
    [5075] = 2,
    [5094] = 2,
    [5121] = 2,
    [5122] = 1,
    [5135] = 2,
    [5136] = 2,
    [5138] = 1,
    [5139] = 2,
    [5140] = 1,
    [5141] = 1,
    [5142] = 1,
    [5143] = 1,
    [5144] = 1,
    [5145] = 1,
    [5146] = 1,
    [5147] = 1,
    [5148] = 1,
    [5149] = 1,
    [5150] = 1,
    [5151] = 2,
    [5152] = 2,
    [5153] = 2,
    [5154] = 2,
    [5155] = 2,
    [5157] = 2,
    [5158] = 2,
    [5159] = 1,
    [5160] = 1,
    [5161] = 1,
    [5162] = 2,
    [5167] = 2,
    [5172] = 2,
    [5174] = 2,
    [5176] = 2,
    [5183] = 2,
    [5200] = 2,
    [5201] = 2,
    [5202] = 2,
    [5203] = 2,
    [5163] = 2,
    [5080] = 1,
    [1248] = 2,
    [4630] = 1,
    [5179] = 1,
}

-- Como se consiguen las del diario sin objeto en la lista (clave: "m" mountID / "p" speciesID).
-- Ediciones: guia de Wowhead (forever/guide/pre-order-packs-rewards) y tienda de Battle.net, 20-12-2026
ns.JournalSources = {
    m84 = { { "class", "PALADIN" }, { "quest", 7647 } },    -- Summon Charger
    m3001 = { { "class", "PALADIN" }, { "quest", 97185 } }, -- Summon Forsaken Charger
    m3111 = { { "edition", "COL_SRC_HEROIC" } }, -- Cerulean Prideclaw
    m3130 = { { "edition", "COL_SRC_EPIC" } },   -- Veteran Adventurer's Loyal Companion
    p5160 = { { "edition", "COL_SRC_EPIC" } },   -- Zergling
    p5159 = { { "edition", "COL_SRC_EPIC" } },   -- Panda Cub
    p5161 = { { "edition", "COL_SRC_EPIC" } },   -- Mini Diablo
    p5138 = { { "edition", "COL_SRC_EPIC" } },   -- Pachimari
}
