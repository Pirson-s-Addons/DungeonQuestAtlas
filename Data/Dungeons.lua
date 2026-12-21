local _, ns = ...

-- Mazmorras de WoW Forever, independientes del idioma.
-- name: nombre en ingles, solo de respaldo. El nombre que se ve lo da el juego
-- en el idioma del cliente con GetRealZoneText(instanceID).
-- instanceID: ID de instancia (el 8.o valor de GetInstanceInfo() dentro). Las
-- nuevas, de wowforevertalents.com; Alcaz y Blackmaw, de los datos de encuentros del
-- juego (sin confirmar dentro); sin el aun: Krol'dok, Ciudad Sumergida y Terraza del Modelador.
-- part: las que comparten instancia (Cumbre de Roca Negra, y las alas del
-- Monasterio Escarlata, La Masacre y Stratholme); se le anade "(<parte>)".
-- minLevel / maxLevel: de foreverchanges.pro; donde el cliente ya las trae, las del buscador de grupo
-- (GroupFinderActivity de la build 1.60.1.70450: MinLevel y MaxLevelSuggestion).
-- entrance: { mapID = uiMapID, x = 0-100, y = 0-100 }, donde entra el jugador.
-- Portal al aire libre: su AreaTrigger (wago.tools, wow_classic_era) cruzado con
-- areatrigger_teleport de AzerothCore y pasado a la zona con UiMapAssignment.
-- Portal bajo tierra (Minas, Cuevas, Gnomeregan, Uldaman, Maraudon, Templo,
-- Roca Negra, Stratholme, BFD): la boca de la cueva / el icono de mazmorra del
-- mapa. Nuevas de Forever: guias de Wowhead Forever.
-- Sin entrance: la del mapa del juego (GetDungeonEntrancesForMap) o /dqa entrance.
-- quests: IDs de mision (ver Data/Quests.lua), primero las del cliente de
-- Forever (foreverchanges) y luego las de fuentes anteriores.
-- names: nombre por idioma mientras el cliente no traiga la mazmorra (traduccion nuestra,
-- provisional; los idiomas sin cliente oficial, en ingles). Lo usa ns.DungeonName.
-- attunement: la llave para entrar, como el de las bandas (Data/Raids.lua):
-- item, itemName y las misiones en orden por faccion (Both si es la misma).

ns.Dungeons = {
    { key = "ALCAZ", name = "Alcaz Prison", instanceID = 2994, minLevel = 48, maxLevel = 53, isForever = true, faction = "Both", entrance = { mapID = 1445, x = 75.3, y = 14.1 },
        names = { esES = "Prisión de Alcaz", deDE = "Gefängnis von Alcaz", frFR = "Prison d'Alcaz", itIT = "Prigione di Alcaz", ptBR = "Prisão de Alcaz",
            ruRU = "Тюрьма Алказ", koKR = "알카즈 감옥", zhCN = "奥卡兹监狱", zhTW = "奧卡茲監獄" },
        quests = { 96772, 95309, 95454, 96369, 95483, 96334, 96332, 95262, 95263, 96381, 96335, 96337 } },
    { key = "BFD", name = "Blackfathom Deeps", instanceID = 48, minLevel = 24, maxLevel = 32, isForever = false, faction = "Both",
        entrance = { mapID = 1440, x = 14.5, y = 14.2 },
        quests = { 971, 6564, 6563, 6565, 1275, 1200, 6561, 1199, 6921, 1198, 1740, 6922, 95140 } },
    { key = "BLACKMAW", name = "Blackmaw Hold", instanceID = 2974, minLevel = 55, maxLevel = 60, isForever = true, faction = "Both", entrance = { mapID = 1447, x = 38.6, y = 33.2 },
        names = { esES = "Bastión Fauce Negra", deDE = "Schwarzmaulfeste", frFR = "Fort Gueule-Noire", itIT = "Fortezza Fauce Nera", ptBR = "Fortaleza Bocanegra",
            ruRU = "Оплот Черной Пасти", koKR = "검은아귀 요새", zhCN = "黑口要塞", zhTW = "黑口要塞" },
        quests = { 92343, 92344, 97173, 97198, 92069, 92070, 92066, 92067, 92065, 97327, 99187 } },
    { key = "BRD", name = "Blackrock Depths", instanceID = 230, minLevel = 52, maxLevel = 60, isForever = false, faction = "Both",
        entrance = { mapID = 1428, x = 29.4, y = 38.3 },
        quests = { 4083, 3802, 4081, 4136, 4242, 7201, 3907, 4263, 4003, 4004, 4082, 4201, 4126, 4134, 4123, 4286, 4264, 4282, 4322, 4362, 4363, 4024, 4132, 4121, 4063, 9015, 7604, 3906, 3981, 4241, 4262, 4341, 7848, 4295, 97197, 82062, 81790 },
        -- Llave Sombraforja: abre la puerta del fondo (basta con que la lleve uno)
        attunement = { item = 11000, itemName = "Shadowforge Key", Both = { 3801, 3802 } } },
    { key = "DALARAN", name = "City of Dalaran", instanceID = 2959, minLevel = 28, maxLevel = 35, isForever = true, faction = "Both",
        entrance = { mapID = 1416, x = 8.0, y = 61.2 },
        quests = { 96986, 96988, 96984, 96987, 92489, 92458, 92456, 92457 },
        -- Llave de las cloacas: la da Heart of Disruption (wowhead.com/forever/quest=96984); la Horda
        -- llega a Modera por la cadena de Tarren Mill. 92432 es opcional (wowf.io, foreverwisp.com)
        attunement = { item = 277507, itemName = "Dalaran Sewer Key", Alliance = { 92432, 92458 },
            Horde = { 544, 93680, 545, 92434, 96984 } } },
    { key = "DM_E", name = "Dire Maul (East)", instanceID = 429, minLevel = 54, maxLevel = 60, isForever = false, faction = "Both", part = "EAST",
        entrance = { mapID = 1444, x = 64.8, y = 30.2 },
        quests = { 7488, 7489, 7441, 7499, 7505, 7498, 7502, 7504, 7500, 7506, 7503, 7501, 7462, 7877, 1318, 5528, 8948, 8949, 8950, 8967, 8990, 7463, 7507, 7508, 1193, 5526, 7481, 7482, 7483, 7484, 7485, 7581, 7631, 7703, 5247 } },
    { key = "DM_N", name = "Dire Maul (North)", instanceID = 429, minLevel = 56, maxLevel = 60, isForever = false, faction = "Both", part = "NORTH",
        entrance = { mapID = 1444, x = 62.9, y = 24.9 },
        quests = { 7499, 7505, 7498, 7502, 7504, 7500, 7506, 7503, 7501, 5518, 7462, 7877, 1318, 5525, 5528, 8948, 8949, 8950, 8967, 8990, 7507, 7508, 5247 } },
    { key = "DM_W", name = "Dire Maul (West)", instanceID = 429, minLevel = 56, maxLevel = 60, isForever = false, faction = "Both", part = "WEST",
        entrance = { mapID = 1444, x = 60.3, y = 30.2 },
        quests = { 7499, 7505, 7498, 7502, 7504, 7500, 7506, 7503, 7501, 7461, 7462, 7877, 1318, 5528, 8948, 8949, 8950, 8967, 8990, 7507, 7508, 5247 } },
    { key = "EXCAVATION", name = "Excavation Site", instanceID = 2998, minLevel = 26, maxLevel = 33, isForever = true, faction = "Both",
        entrance = { mapID = 1437, x = 47.8, y = 56.3 },
        quests = { 95697, 95682, 95664, 98823, 95646, 95647, 95809, 95772, 95795, 95810, 98824, 98815 } },
    { key = "GNOMER", name = "Gnomeregan", instanceID = 90, minLevel = 29, maxLevel = 38, isForever = false, faction = "Both",
        entrance = { mapID = 1426, x = 24.3, y = 39.8 },
        quests = { 2922, 2926, 2928, 2962, 2843, 2904, 2924, 2930, 2951, 2952, 2841, 2929, 2945, 2947, 2949 } },
    { key = "THANES", name = "Hall of Thanes", instanceID = 3065, minLevel = 13, maxLevel = 20, isForever = true, faction = "Both",
        entrance = { mapID = 1455, x = 43.5, y = 52.0 },
        quests = { 96393, 96394, 96395, 96403, 98423 } },
    { key = "KROLDOK", name = "Krol'dok Stronghold", instanceID = 3039, minLevel = 40, maxLevel = 45, isForever = true, faction = "Both", entrance = { mapID = 2548, x = 37.5, y = 37.3 },
        names = { esES = "Bastión Krol'dok", deDE = "Festung Krol'dok", frFR = "Bastion de Krol'dok", itIT = "Roccaforte di Krol'dok", ptBR = "Fortaleza Krol'dok",
            ruRU = "Крепость Крол'док", koKR = "크롤도크 요새", zhCN = "克罗多克要塞", zhTW = "克羅多克要塞" },
        quests = { 94968, 94972, 94975, 94982, 94983, 94984, 96771, 94981, 94974, 94998 } },
    { key = "LBRS", name = "Lower Blackrock Spire", instanceID = 229, minLevel = 55, maxLevel = 60, isForever = false, faction = "Both", part = "LOWER",
        entrance = { mapID = 1428, x = 29.4, y = 38.3 },
        quests = { 4788, 4982, 5001, 4983, 4862, 4729, 5002, 4701, 4724, 5047, 5089, 5081, 4866, 6569, 5127, 4867, 4903, 4765, 4764, 4735, 4734, 4742, 4743, 5160, 8995, 8966, 8989, 4981, 5103, 5306 } },
    { key = "MARA", name = "Maraudon", instanceID = 349, minLevel = 46, maxLevel = 55, isForever = false, faction = "Both",
        entrance = { mapID = 1443, x = 29.1, y = 62.5 },
        quests = { 7068, 7070, 7067, 7028, 7029, 7041, 7044, 7046, 7064, 7065, 7066, 93404, 96776, 81790 } },
    { key = "RFC", name = "Ragefire Chasm", instanceID = 389, minLevel = 13, maxLevel = 18, isForever = false, faction = "Horde",
        entrance = { mapID = 1454, x = 53.2, y = 48.7 },
        quests = { 5723, 5728, 5724, 5761, 5725, 5722 } },
    { key = "RFD", name = "Razorfen Downs", instanceID = 129, minLevel = 37, maxLevel = 46, isForever = false, faction = "Both",
        entrance = { mapID = 1413, x = 50.9, y = 92.9 },
        quests = { 6626, 6521, 3525, 3523, 3341, 3636, 97196, 96773 } },
    { key = "RFK", name = "Razorfen Kraul", instanceID = 47, minLevel = 29, maxLevel = 38, isForever = false, faction = "Both",
        entrance = { mapID = 1413, x = 42.2, y = 89.8 },
        quests = { 1221, 6522, 1144, 1142, 1102, 1101, 1109, 1701, 1838, 96016, 79442 } },
    { key = "LORDAERON", name = "Ruins of Lordaeron", instanceID = 2999, minLevel = 15, maxLevel = 22, isForever = true, faction = "Both",
        entrance = { mapID = 1420, x = 64.4, y = 67.5 },
        quests = { 92422, 92421, 92401, 95216, 97288, 95204, 95250, 95195, 92415, 95189 } },
    { key = "SM_ARM", name = "Scarlet Monastery (Armory)", instanceID = 189, minLevel = 36, maxLevel = 44, isForever = false, faction = "Both", part = "ARMORY",
        entrance = { mapID = 1420, x = 85.7, y = 31.9 },
        quests = { 1051, 1160, 1049, 1050, 1113, 1048, 1053, 1951 } },
    { key = "SM_CATH", name = "Scarlet Monastery (Cathedral)", instanceID = 189, minLevel = 38, maxLevel = 46, isForever = false, faction = "Both", part = "CATHEDRAL",
        entrance = { mapID = 1420, x = 85.3, y = 30.3 },
        quests = { 1051, 1160, 1049, 1050, 1113, 1048, 1053, 79946, 79963, 79970 } },
    { key = "SM_GY", name = "Scarlet Monastery (Graveyard)", instanceID = 189, minLevel = 30, maxLevel = 38, isForever = false, faction = "Both", part = "GRAVEYARD",
        entrance = { mapID = 1420, x = 84.8, y = 30.3 },
        quests = { 1051, 1160, 1049, 1050, 1113, 78699 } },
    { key = "SM_LIB", name = "Scarlet Monastery (Library)", instanceID = 189, minLevel = 33, maxLevel = 41, isForever = false, faction = "Both", part = "LIBRARY",
        entrance = { mapID = 1420, x = 85.4, y = 32.5 },
        quests = { 1051, 1160, 1049, 1050, 1113, 1048, 1053, 78699, 96800 } },
    { key = "SCHOLO", name = "Scholomance", instanceID = 289, minLevel = 58, maxLevel = 60, isForever = false, faction = "Both",
        entrance = { mapID = 1422, x = 69.0, y = 72.7 },
        quests = { 5341, 5343, 5529, 5382, 5384, 5515, 5531, 4771, 5466, 8969, 8992, 5582, 7629, 7647, 97185, 8258, 97169, 7668 },
        -- Llave esqueleto: cadena de Classic (AzerothCore, quest_template_addon PrevQuestID)
        attunement = { item = 13704, itemName = "Skeleton Key",
            Alliance = { 5092, 5097, 5533, 5537, 5538, 5801, 5803, 5505 },
            Horde = { 5096, 5098, 838, 964, 5514, 5802, 5804, 5511 } } },
    { key = "SFK", name = "Shadowfang Keep", instanceID = 33, minLevel = 20, maxLevel = 30, isForever = false, faction = "Both",
        entrance = { mapID = 1421, x = 44.6, y = 67.7 },
        quests = { 1013, 1098, 1014, 1654, 1740, 78307, 95140 } },
    { key = "SHAPERS", name = "Shaper's Terrace", instanceID = 3001, minLevel = 58, maxLevel = 60, isForever = true, faction = "Both", entrance = { mapID = 1449, x = 48.1, y = 6.1 },
        names = { esES = "Terraza del Modelador", deDE = "Terrasse des Formers", frFR = "Terrasse du Façonneur", itIT = "Terrazza del Plasmatore", ptBR = "Terraço do Moldador",
            ruRU = "Терраса Ваятеля", koKR = "조형자의 테라스", zhCN = "塑造者平台", zhTW = "塑造者平臺" },
        quests = { 95928, 97049, 95926, 95924, 95925, 95790 } },
    { key = "STRAT_LIVE", name = "Stratholme (Main Gate)", instanceID = 329, minLevel = 58, maxLevel = 60, isForever = false, faction = "Both", part = "MAIN_GATE",
        entrance = { mapID = 1423, x = 27.8, y = 11.6 },
        quests = { 5848, 5125, 5213, 5251, 5214, 5282, 5262, 5463, 8945, 8968, 8991, 5305, 5307, 7622, 9257, 5122 } },
    { key = "STRAT_UD", name = "Stratholme (Service Gate)", instanceID = 329, minLevel = 58, maxLevel = 60, isForever = false, faction = "Both", part = "SERVICE_GATE",
        entrance = { mapID = 1423, x = 43.6, y = 19.5 },
        quests = { 5848, 5263, 5125, 5243, 5213, 5212, 5214, 6163, 5463, 8945, 8968, 8991, 5122, 5961, 84330 } },
    { key = "ST", name = "Sunken Temple", instanceID = 109, minLevel = 50, maxLevel = 60, isForever = false, faction = "Both",
        entrance = { mapID = 1435, x = 69.9, y = 53.6 },
        quests = { 1445, 1446, 3528, 1475, 3446, 3447, 4146, 3373, 3380, 3445, 4143, 8232, 8236, 8253, 8257, 8413, 8418, 8422, 8425, 9053 } },
    { key = "DM", name = "The Deadmines", instanceID = 36, minLevel = 17, maxLevel = 26, isForever = false, faction = "Both",
        entrance = { mapID = 1436, x = 42.5, y = 71.7 },
        quests = { 214, 168, 166, 167, 2040, 373, 1654, 92753, 95140 } },
    { key = "DROWNED", name = "The Drowned City", instanceID = 2970, minLevel = 35, maxLevel = 40, isForever = true, faction = "Both",
        names = { esES = "La Ciudad Sumergida", deDE = "Die versunkene Stadt", frFR = "La Cité engloutie", itIT = "La Città Sommersa", ptBR = "A Cidade Submersa",
            ruRU = "Затонувший город", koKR = "수몰된 도시", zhCN = "沉没之城", zhTW = "沉沒之城" },
        entrance = { mapID = 1434, x = 21.4, y = 27.9 }, -- bajo el agua, en Sunken Hollow
        quests = { 95775, 95776, 96774, 95787, 95788, 97130, 95789, 95791 } },
    { key = "STOCKS", name = "The Stockade", instanceID = 34, minLevel = 24, maxLevel = 32, isForever = false, faction = "Alliance",
        entrance = { mapID = 1453, x = 50.3, y = 66.1 },
        quests = { 391, 386, 377, 387, 388, 378 } },
    { key = "ULDA", name = "Uldaman", instanceID = 70, minLevel = 41, maxLevel = 51, isForever = false, faction = "Both",
        entrance = { mapID = 1418, x = 44.6, y = 12.1 },
        quests = { 2418, 704, 709, 1360, 2342, 722, 2240, 1139, 17, 2202, 2199, 2283, 2198, 2338, 2340, 2339, 2204, 2361, 2201, 2341, 2279, 2280, 721, 1192, 1956, 2200, 2278, 2284, 2318, 2398 } },
    { key = "UBRS", name = "Upper Blackrock Spire", instanceID = 229, minLevel = 59, maxLevel = 60, isForever = false, faction = "Both", part = "UPPER",
        entrance = { mapID = 1428, x = 29.4, y = 38.3 },
        quests = { 4788, 6502, 4982, 5001, 4983, 4862, 4729, 5002, 6602, 5047, 4974, 5102, 4866, 5127, 4765, 4764, 4735, 4734, 4743, 4768, 5160, 8995, 8966, 8989, 6569, 6821, 7761, 8994 },
        attunement = { item = 12344, itemName = "Seal of Ascension", Both = { 4742, 4743 } } },
    { key = "WC", name = "Wailing Caverns", instanceID = 43, minLevel = 15, maxLevel = 24, isForever = false, faction = "Both",
        entrance = { mapID = 1413, x = 46.0, y = 36.4 },
        quests = { 914, 1486, 1491, 962, 959, 1487, 6981 } },
    { key = "ZF", name = "Zul'Farrak", instanceID = 209, minLevel = 44, maxLevel = 54, isForever = false, faction = "Both",
        entrance = { mapID = 1446, x = 38.7, y = 19.5 },
        quests = { 2865, 3042, 2846, 2768, 2991, 3527, 2770, 2936, 96770, 96775, 82084, 80411 } },
}
