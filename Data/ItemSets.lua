local _, ns = ...

-- ==========================================
-- CONJUNTOS DE OBJETOS (pestana lateral Conjuntos y filtro de botin)
-- ==========================================
-- Los conjuntos con alguna pieza en el botin del atlas (Data/Bosses.lua y Data/Raids.lua),
-- con todas sus piezas: tabla ItemSet del cliente de Forever (wago.tools, build 1.60.1.70959).
-- { setID, nombre ingles (hasta que el juego de el suyo), piezas... }. Solo se ensenan las
-- piezas que el atlas sabe de donde salen (ns.ItemSources): de los de Onyxia (Tier 2 y otros),
-- una; el resto cae en bandas que Forever no tiene.

ns.ItemSets = {
    { 1, "The Gladiator", 11729, 11726, 11728, 11731, 11730, 277117 },
    { 41, "Dal'Rend's Arms", 12940, 12939 },
    { 65, "Spider's Kiss", 13218, 13183 },
    { 81, "The Postmaster", 13390, 13388, 13391, 13392, 13389 },
    { 121, "Cadaverous Garb", 14637, 14636, 14640, 14638, 14641 },
    { 122, "Necropile Raiment", 14631, 14629, 14632, 14633, 14626 },
    { 123, "Bloodmail Regalia", 14614, 14616, 14615, 14611, 14612 },
    { 124, "Deathbone Guardian", 14624, 14622, 14620, 14623, 14621 },
    { 161, "Defias Leather", 10399, 10403, 10402, 10401, 10400 },
    { 162, "Embrace of the Viper", 10412, 10411, 10413, 10410, 6473 },
    { 163, "Chain of the Scarlet Crusade", 10329, 10332, 10328, 10331, 10330, 10333 },
    { 181, "Magister's Regalia", 16685, 16683, 16686, 16684, 16687, 16689, 16688, 16682 },
    { 182, "Vestments of the Devout", 16696, 16691, 16697, 16693, 16692, 16695, 16694, 16690 },
    { 183, "Dreadmist Raiment", 16702, 16703, 16699, 16701, 16700, 16704, 16698, 16705 },
    { 184, "Shadowcraft Armor", 16713, 16711, 16710, 16721, 16708, 16709, 16712, 16707 },
    { 185, "Wildheart Raiment", 16716, 16715, 16714, 16720, 16706, 16718, 16719, 16717 },
    { 186, "Beaststalker Armor", 16680, 16675, 16681, 16677, 16674, 16678, 16679, 16676 },
    { 187, "The Elements", 16673, 16670, 16671, 16667, 16672, 16668, 16669, 16666 },
    { 188, "Lightforge Armor", 16723, 16725, 16722, 16726, 16724, 16728, 16729, 16727 },
    { 189, "Battlegear of Valor", 16736, 16734, 16735, 16730, 16737, 16731, 16732, 16733 },
    { 210, "Netherwind Regalia", 16818, 16918, 16912, 16914, 16917, 16913, 16915, 16916 },
    { 211, "Vestments of Transcendence", 16925, 16926, 16919, 16921, 16920, 16922, 16924, 16923 },
    { 212, "Nemesis Raiment", 16933, 16927, 16934, 16928, 16930, 16931, 16929, 16932 },
    { 213, "Bloodfang Armor", 16910, 16906, 16911, 16905, 16907, 16908, 16909, 16832 },
    { 214, "Stormrage Raiment", 16903, 16898, 16904, 16897, 16900, 16899, 16901, 16902 },
    { 215, "Dragonstalker Armor", 16936, 16935, 16942, 16940, 16941, 16939, 16938, 16937 },
    { 216, "The Ten Storms", 16944, 16943, 16950, 16945, 16948, 16949, 16947, 16946 },
    { 217, "Judgement Armor", 16952, 16951, 16958, 16955, 16956, 16954, 16957, 16953 },
    { 218, "Battlegear of Wrath", 16959, 16966, 16964, 16963, 16962, 16961, 16965, 16960 },
    { 241, "Scale of the Gods", 278476, 17064 },
    { 261, "Spirit of Eskhandar", 18203, 18202, 18204, 18205 },
    { 520, "Ironweave Battlesuit", 22306, 22311, 22313, 22302, 22304, 22305, 22303, 22301 },
    { 2131, "Partners in Crime", 284715, 284716 },
    { 2133, "Rotmender's Raiment", 286978, 286980, 271207, 271214, 286979 },
    { 2134, "Violet Sorcerer's Vestments", 273051, 286988, 286987, 286989, 273044 },
    { 2135, "Krol'dok Battlegear", 275006, 287014, 275005, 287013, 287012 },
    { 2136, "Defias Enforcer's Garb", 287019, 276741, 287020, 276746, 287021 },
}
