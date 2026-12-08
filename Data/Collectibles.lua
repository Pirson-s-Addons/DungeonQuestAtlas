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
}

-- Las categorias, en el orden del desplegable
ns.COLLECT_CATS = { "useful", "toy", "mount", "pet" } -- monturas y mascotas: sin datos aun (segunda fase)
