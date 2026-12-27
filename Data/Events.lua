local _, ns = ...

-- Eventos de mundo (UI/Events.lua). Sus misiones están en Data/Quests.lua, con event = su clave. Las de un evento que aún
-- no ha pasado en WoW Forever las comprueba el addon en el juego cuando empieza (Core/QuestCheck.lua).
-- Jardin Noble no tiene misiones en Forever (vanilla tampoco las tenia).
--
-- ns.EventList: holidays = IDs del calendario del juego (C_Calendar); names por idioma
-- (en ingles en los que no tienen cliente oficial); fechas de respaldo, aproximadas:
-- dates = { { inicio, fin } }, yearly = { mes, dia, hora } + hours, monthly = primer domingo.

ns.EventList = {
    { key = "LUNAR", holidays = { 327 }, dates = { { "2026-02-16 10:00", "2026-03-02 10:00" }, { "2027-02-02 10:00", "2027-02-16 10:00" } },
        names = { enUS = "Lunar Festival", esES = "Festival Lunar", deDE = "Mondfest", frFR = "Fête lunaire", itIT = "Festa della Luna", ptBR = "Festival da Lua", ruRU = "Лунный фестиваль", koKR = "달의 축제", zhCN = "春节", zhTW = "新年慶典" },
        quests = { 8619, 8635, 8636, 8642, 8643, 8644, 8645, 8646, 8647, 8648, 8649, 8650, 8651, 8652, 8653, 8654, 8670, 8671, 8672, 8673, 8674, 8675, 8676, 8677, 8678, 8679, 8680, 8681, 8682, 8683, 8684, 8685, 8686, 8688, 8713, 8714, 8715, 8716, 8717, 8718, 8719, 8720, 8721, 8722, 8723, 8724, 8725, 8726, 8727, 8862, 8866, 8867, 8868, 8870, 8871, 8872, 8873, 8874, 8875, 8883, 98977, 98983 } },
    { key = "LOVE", holidays = { 335 }, yearly = { 2, 9, 10 }, hours = 120,
        names = { enUS = "Love is in the Air", esES = "Amor en el aire", deDE = "Liebe liegt in der Luft", frFR = "De l'amour dans l'air", itIT = "Amore nell'Aria", ptBR = "O Amor Está no Ar", ruRU = "Любовная лихорадка", koKR = "온누리에 사랑을", zhCN = "情人节", zhTW = "愛就在身邊" },
        quests = { 8897, 8898, 8899, 8900, 8901, 8902, 8903, 8904, 8979, 8980, 8981, 8982, 8983, 8984, 8993, 9024, 9025, 9026, 9027, 9028 } },
    { key = "CHILDREN", holidays = { 201 }, yearly = { 4, 28, 10 }, hours = 168,
        names = { enUS = "Children's Week", esES = "Semana de los Niños", deDE = "Kinderwoche", frFR = "Semaine des enfants", itIT = "Settimana dei Bambini", ptBR = "Semana das Crianças", ruRU = "Детская неделя", koKR = "어린이 주간", zhCN = "儿童周", zhTW = "兒童週" },
        quests = { 171, 172, 558, 910, 911, 915, 925, 1468, 1479, 1558, 1687, 1800, 4822, 5502 } },
    { key = "MIDSUMMER", holidays = { 341 }, yearly = { 6, 21, 10 }, hours = 336,
        names = { enUS = "Midsummer Fire Festival", esES = "Festival de Fuego del Solsticio de Verano", deDE = "Sonnenwendfest", frFR = "Fête du Feu du solstice d'été", itIT = "Festa del Fuoco di Mezza Estate", ptBR = "Festival do Fogo do Solstício", ruRU = "Огненный солнцеворот", koKR = "한여름 불꽃축제", zhCN = "仲夏火焰节", zhTW = "仲夏火焰節慶" },
        quests = { 9319, 9322, 9323, 9324, 9325, 9326, 9330, 9331, 9332, 9339, 9365, 9367, 9368, 9386, 9388, 9389 } },
    { key = "HARVEST", holidays = { 321 }, dates = { { "2026-09-21 10:00", "2026-09-28 10:00" }, { "2027-09-11 10:00", "2027-09-18 10:00" } },
        names = { enUS = "Harvest Festival", esES = "Festival de la Cosecha", deDE = "Erntedankfest", frFR = "Fête des moissons", itIT = "Festa del Raccolto", ptBR = "Festival da Colheita", ruRU = "Неделя урожая", koKR = "가을 축제", zhCN = "收获节", zhTW = "收穫節" },
        quests = { 8149, 8150 } },
    { key = "HALLOWS", holidays = { 324 }, yearly = { 10, 18, 10 }, hours = 360,
        names = { enUS = "Hallow's End", esES = "Halloween", deDE = "Schlotternächte", frFR = "Sanssaint", itIT = "Veglia delle Ombre", ptBR = "Noturnália", ruRU = "Тыквовин", koKR = "할로윈 축제", zhCN = "万圣节", zhTW = "萬鬼節" },
        quests = { 1657, 8311, 8312, 8322, 8353, 8354, 8355, 8356, 8357, 8358, 8359, 8360, 8373 } },
    { key = "WINTER", holidays = { 141 }, yearly = { 12, 15, 10 }, hours = 432,
        names = { enUS = "Feast of Winter Veil", esES = "Festival de Invierno", deDE = "Winterhauchfest", frFR = "Voile d'hiver", itIT = "Festa di Grande Inverno", ptBR = "Festa do Véu de Inverno", ruRU = "Зимний Покров", koKR = "겨울맞이 축제", zhCN = "冬幕节", zhTW = "冬幕節" },
        quests = { 6961, 6962, 6963, 6964, 6983, 6984, 7021, 7022, 7023, 7024, 7025, 7042, 7043, 7045, 7061, 7062, 7063, 8744, 8746, 8762, 8763, 8767, 8768, 8769, 8799, 8803, 8827, 8828 } },
    { key = "NEWYEAR", holidays = { 62 }, yearly = { 12, 31, 12 }, hours = 18,
        names = { enUS = "Fireworks Spectacular", esES = "Espectáculo de fuegos artificiales", deDE = "Feuerwerksspektakel", frFR = "Grand feu d'artifice", itIT = "Spettacolo Pirotecnico", ptBR = "Espetáculo Pirotécnico", ruRU = "Фейерверк", koKR = "불꽃놀이", zhCN = "烟火表演", zhTW = "煙火秀" },
        quests = { 8860, 8861 } },
    { key = "DARKMOON", holidays = { 263, 264 }, monthly = true, hours = 168,
        names = { enUS = "Darkmoon Faire", esES = "Feria de la Luna Negra", deDE = "Dunkelmond-Jahrmarkt", frFR = "Foire de Sombrelune", itIT = "Fiera di Lunacupa", ptBR = "Feira de Negraluna", ruRU = "Ярмарка Новолуния", koKR = "다크문 축제", zhCN = "暗月马戏团", zhTW = "暗月馬戲團" },
        quests = { 7881, 7882, 7883, 7884, 7885, 7889, 7890, 7891, 7892, 7893, 7894, 7895, 7896, 7897, 7898, 7899, 7900, 7901, 7902, 7903, 7907, 7927, 7928, 7929, 7937, 7938, 7939, 7941, 7942, 7943, 7944, 7945, 7946, 8222, 8223 } },
    -- Sin fechas: la cadena del Saco de dormir acogedor siempre esta. item: el nombre lo da el juego
    { key = "BEDROLL", item = 211527, names = { enUS = "Cozy Sleeping Bag", esES = "Saco de dormir acogedor" },
        quests = { 79007, 79008, 79192, 79980, 79974, 79975, 79976 } },
}

ns.EventByKey = {}
for _, ev in ipairs(ns.EventList) do ns.EventByKey[ev.key] = ev end

-- Ancestros del Festival Lunar que están dentro de una mazmorra: Wowhead no les da coordenadas, así que su sitio es la
-- entrada (puesto a mano). Los de La Masacre y Scholomance están fuera, antes del portal
ns.EventDungeon = { [8619] = "BRD", [8635] = "MARA", [8644] = "LBRS", [8676] = "ZF", [8713] = "ST", [8727] = "STRAT_LIVE" }
for id, key in pairs(ns.EventDungeon) do
    local d
    for _, dungeon in ipairs(ns.Dungeons) do if dungeon.key == key then d = dungeon end end
    local q = ns.Quests[id]
    local p = d and d.entrance and q and q.starts and ns.Places[q.starts[1]]
    if p and not p.mapID then
        p.mapID, p.x, p.y, p.inside, p.dungeon = d.entrance.mapID, d.entrance.x, d.entrance.y, true, key
    end
end
