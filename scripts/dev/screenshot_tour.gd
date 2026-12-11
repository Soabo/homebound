class_name ScreenshotTour
extends Node
## Entwickler-Werkzeug: fährt feste Kamerapositionen ab und speichert Screenshots.
## Start: godot --path . -- --screenshot-tour=/pfad/zum/ordner
## Wird nur geladen, wenn das Argument gesetzt ist.

var out_dir: String = "user://screenshots"
## Optional nur bestimmte Bilder, z. B. --shots=01,05
var only: PackedStringArray = []
## Frames bis zum Foto (Nebel/Schatten brauchen ein paar Bilder zum Einschwingen).
var frames: int = 50

const SHOTS := [
	{"name": "01_ankunft_nachmittag", "hour": 16.5, "pos": Vector3(-3.0, 0.0, 12.0), "look": Vector3(-2.0, 2.0, 0.0)},
	{"name": "02_garten_abend", "hour": 18.2, "pos": Vector3(16.0, 0.0, 16.0), "look": Vector3(0.0, 2.0, 0.0)},
	{"name": "03_wohnzimmer_tag", "hour": 15.0, "pos": Vector3(1.2, 0.45, 3.9), "look": Vector3(-5.5, 1.2, 1.5)},
	{"name": "04_daemmerung_licht_an", "hour": 19.4, "pos": Vector3(-9.0, 0.0, 14.0), "look": Vector3(-1.0, 2.0, 0.0), "lights": true},
	{"name": "05_wohnzimmer_nacht_kamin", "hour": 23.0, "pos": Vector3(1.2, 0.45, 3.9), "look": Vector3(-5.5, 1.2, 1.5)},
	{"name": "06_wald_nacht_taschenlampe", "hour": 23.5, "pos": Vector3(-1.0, 0.0, 30.0), "look": Vector3(4.0, 1.5, 45.0), "flashlight": true},
	{"name": "07_nacht_blick_zur_huette", "hour": 0.5, "pos": Vector3(-3.5, 0.0, 26.0), "look": Vector3(-2.0, 1.5, 0.0), "lights": true},
	{"name": "08_schlafzimmer_nacht", "hour": 22.0, "pos": Vector3(-1.6, 0.45, -1.6), "look": Vector3(-5.0, 0.9, -3.8), "lights": true},
	{"name": "09_bach_nachmittag", "hour": 15.5, "pos": Vector3(33.0, 0.0, 2.0), "look": Vector3(38.5, -1.0, 9.0)},
	{"name": "10_kueche_abend_licht", "hour": 21.0, "pos": Vector3(-3.6, 0.45, 3.6), "look": Vector3(-0.8, 1.3, -0.9), "lights": true},
	{"name": "12_kreatur_waldrand", "hour": 22.5, "pos": Vector3(-3.0, 0.45, 5.6), "look": Vector3(-3.5, 1.6, 15.0), "flashlight": true, "creature_at": Vector3(-3.5, 0, 14.0), "lights": true},
	{"name": "13_monitor_veranda", "hour": 22.6, "pos": Vector3(0.9, 0.45, 3.6), "look": Vector3(1.4, 1.4, 3.6), "monitor": true, "creature_at": Vector3(-4.0, 0, 13.0)},
	{"name": "14_fenster_kaputt", "hour": 21.5, "pos": Vector3(0.0, 0.45, 2.6), "look": Vector3(0.0, 1.5, 4.5), "lights": true, "break_window": true, "creature_at": Vector3(0.2, 0, 5.4)},
	{"name": "15_autowrack", "hour": 15.0, "pos": Vector3(1.6, 0.0, 29.6), "look": Vector3(4.6, 0.6, 33.0)},
	{"name": "16_werkbank", "hour": 14.0, "pos": Vector3(4.2, 0.45, 1.7), "look": Vector3(5.6, 1.2, 1.7), "menu": "crafting"},
	{"name": "17_verteidigung_nacht", "hour": 22.5, "pos": Vector3(-3.0, 0.45, 6.0), "look": Vector3(-2.0, 0.6, 14.0), "lights": true, "flashlight": true,
		"build": [["fence_panel", Vector3(-6.5, 0, 12.5), 0.2], ["spike_barricade", Vector3(-1.0, 0, 12.0), 0.0], ["stone_wall", Vector3(2.5, 0, 13.0), -0.3],
			["can_alarm", Vector3(-3.0, 0, 15.5), 0.0], ["motion_light", Vector3(1.5, 0, 10.5), 2.6]], "creature_at": Vector3(-1.5, 0, 16.5)},
	{"name": "18_maisfeld", "hour": 16.0, "pos": Vector3(8.0, 0.0, 5.5), "look": Vector3(17.0, 1.0, 12.5)},
	{"name": "19_regentonne", "hour": 14.0, "pos": Vector3(8.7, 0.0, -0.9), "look": Vector3(6.9, 0.5, -2.6)},
	{"name": "20_kamera_hausfront", "hour": 15.0, "pos": Vector3(4.2, 0.0, 9.0), "look": Vector3(5.6, 2.6, 4.9)},
	{"name": "21_maisfeld_nacht_monitor", "hour": 23.0, "pos": Vector3(0.9, 0.45, 3.6), "look": Vector3(1.4, 1.4, 3.6), "monitor": true, "monitor_cam": 2, "creature_at": Vector3(18.0, 0, 14.0)},
	{"name": "22_vorrat_symbole", "hour": 21.0, "pos": Vector3(0.7, 0.45, -2.5), "look": Vector3(0.7, 1.35, -4.1), "lights": true},
	{"name": "23_technik_kanister", "hour": 21.0, "pos": Vector3(3.5, 0.45, -2.6), "look": Vector3(2.975, 0.62, -4.2), "lights": true},
	{"name": "24_schuppendach", "hour": 15.5, "pos": Vector3(8.6, 0.0, 1.6), "look": Vector3(14.0, 2.0, 6.5)},
	{"name": "25_bach_verlauf", "hour": 15.0, "pos": Vector3(30.0, 0.0, -14.0), "look": Vector3(36.0, -1.5, 6.0)},
	{"name": "26_kamera_schuppen", "hour": 15.0, "pos": Vector3(0.9, 0.45, 3.6), "look": Vector3(1.4, 1.4, 3.6), "monitor": true, "monitor_cam": 2},
	{"name": "27_kreatur_nah_tag", "hour": 13.0, "pos": Vector3(3.0, 0.0, 9.8), "look": Vector3(3.0, 1.6, 11.6), "creature_at": Vector3(3.0, 0, 11.6)},
	{"name": "28_kreatur_seite_tag", "hour": 13.0, "pos": Vector3(4.6, 0.0, 10.6), "look": Vector3(3.0, 1.3, 11.6), "creature_at": Vector3(3.0, 0, 11.6), "creature_face": Vector3(-3.0, 0, 13.0)},
	{"name": "29_kreatur_nacht_taschenlampe", "hour": 23.0, "pos": Vector3(3.0, 0.0, 9.6), "look": Vector3(3.0, 1.7, 11.6), "creature_at": Vector3(3.0, 0, 11.6), "flashlight": true},
	{"name": "30_absturzstelle", "hour": 16.0, "pos": Vector3(-36.0, 0.0, -24.5), "look": Vector3(-42.0, 0.2, -30.0)},
	{"name": "31_struktur", "hour": 15.5, "day": 7, "pos": Vector3(-64.0, 0.0, 30.0), "look": Vector3(-78.0, 3.5, 40.0)},
	{"name": "32_hochsitz", "hour": 15.0, "pos": Vector3(3.0, 0.0, -70.0), "look": Vector3(12.0, 3.0, -80.0)},
	{"name": "33_hoehle_eingang", "hour": 15.0, "day": 7, "pos": Vector3(40.5, 0.0, -77.5), "look": Vector3(46.0, 0.5, -72.0)},
	{"name": "34_hoehle_knoten", "hour": 15.0, "cave": true, "pos": Vector3(55.0, 0.0, -72.0), "look": Vector3(61.5, 0.7, -72.0), "flashlight": true},
	{"name": "35_drohne_nacht", "hour": 23.0, "pos": Vector3(-3.0, 0.0, 26.0), "look": Vector3(-2.0, 7.0, 15.0), "drone_at": Vector3(-2.0, 9.0, 15.0)},
	{"name": "36_generator", "hour": 21.0, "pos": Vector3(4.2, 0.45, -1.8), "look": Vector3(2.5, 0.45, -2.6), "lights": true},
	{"name": "37_werkzeugwand", "hour": 21.0, "pos": Vector3(2.8, 0.45, 2.7), "look": Vector3(2.8, 1.5, 4.4), "lights": true},
	{"name": "38_gartenbank", "hour": 14.0, "pos": Vector3(-0.4, 0.0, 8.6), "look": Vector3(-0.45, 0.8, 5.0)},
	{"name": "39_schaukelstuhl", "hour": 21.0, "pos": Vector3(-2.3, 0.45, 1.6), "look": Vector3(-4.3, 0.7, 3.45), "lights": true},
	{"name": "40_blick_ins_hirn", "hour": 22.5, "pos": Vector3(-3.0, 0.45, 5.6), "look": Vector3(-3.5, 1.6, 15.0), "flashlight": true, "creature_at": Vector3(-3.5, 0, 14.0), "lights": true, "mind": 0.8},
	{"name": "41_veraenderungen", "hour": 9.0, "pos": Vector3(-2.0, 0.45, 6.2), "look": Vector3(-6.0, 0.6, 13.0), "changes": true},
	{"name": "42_tablet", "hour": 21.5, "pos": Vector3(-3.0, 0.45, 0.4), "look": Vector3(-5.0, 0.8, 1.75), "lights": true, "couch": true},
	{"name": "43_mondnacht", "hour": 4.0, "pos": Vector3(-3.0, 0.0, 12.0), "look": Vector3(-3.0, 1.0, 30.0)},
	{"name": "44_erste_nachthaelfte", "hour": 23.0, "pos": Vector3(-3.0, 0.0, 12.0), "look": Vector3(-3.0, 1.0, 30.0)},
	{"name": "45_truhe", "hour": 21.0, "pos": Vector3(2.9, 0.45, 2.3), "look": Vector3(2.78, 0.6, 4.2), "lights": true},
	{"name": "46_truhe_menue", "hour": 21.0, "pos": Vector3(2.9, 0.45, 2.3), "look": Vector3(2.78, 0.6, 4.2), "lights": true, "chest_menu": true},
	{"name": "47_blechschere_hand", "hour": 14.0, "pos": Vector3(3.0, 0.45, 0.5), "look": Vector3(3.0, 1.0, -3.0), "lights": true, "equip": "tin_snips"},
	{"name": "48_bad", "hour": 14.0, "pos": Vector3(5.4, 0.45, -1.4), "look": Vector3(2.4, 0.9, -4.2), "lights": true},
	{"name": "49_kreatur_vierbeinig", "hour": 13.0, "pos": Vector3(5.2, 0.0, 10.4), "look": Vector3(3.0, 0.8, 11.8), "creature_at": Vector3(3.0, 0, 11.8), "creature_face": Vector3(-3.0, 0, 12.5), "crawl": true},
	{"name": "50_kamera_lauert", "hour": 23.0, "pos": Vector3(0.9, 0.45, 3.6), "look": Vector3(1.4, 1.4, 3.6), "monitor": true, "monitor_cam": 0, "lurk": true, "lurk_spot": 1},
	{"name": "51_funkecke_werkstatt", "hour": 14.0, "pos": Vector3(3.6, 0.45, 1.6), "look": Vector3(2.6, 1.1, -0.9), "lights": true},
	{"name": "52_bad_dusche", "hour": 14.0, "pos": Vector3(4.6, 0.45, -1.6), "look": Vector3(2.4, 1.0, -4.0), "lights": true},
	{"name": "53_pickup_heck", "hour": 14.0, "pos": Vector3(1.0, 0.0, 37.0), "look": Vector3(3.0, 0.6, 34.4)},
	{"name": "54_picknick", "hour": 14.0, "pos": Vector3(-8.6, 0.0, -0.6), "look": Vector3(-11.0, 0.4, -3.0)},
	{"name": "55_hochsitz", "hour": 13.0, "pos": Vector3(18.29, 0.0, -73.92), "look": Vector3(12.0, 3.5, -80.0)},
	{"name": "57_hochsitz_oben", "hour": 13.0, "pos": Vector3(12.26, 4.3, -79.03), "look": Vector3(11.64, 4.8, -81.35), "tower": true},
	{"name": "56_tankanzeige", "hour": 14.0, "pos": Vector3(3.3, 0.45, 0.9), "look": Vector3(2.8, 1.95, -0.92), "lights": true},
	{"name": "58_tablet_archiv", "hour": 14.0, "pos": Vector3(-2.0, 0.45, 2.0), "look": Vector3(-2.0, 1.0, 0.0), "lights": true, "tablet_tab": "archive"},
	{"name": "60_weite_welt", "hour": 12.0, "place": "funkmast", "off": Vector3(4.0, 0.0, 6.0), "look_off": Vector3(300.0, -40.0, 200.0)},
	{"name": "61_waldweg", "hour": 11.0, "place": "messstelle", "off": Vector3(-8.0, 0.0, 230.0), "look_off": Vector3(-6.0, 1.0, 180.0)},
	{"name": "62_see", "hour": 14.0, "place": "see", "off": Vector3(-7.0, 0.0, -4.0), "look_off": Vector3(0.0, -2.0, 60.0)},
	{"name": "63_kapelle", "hour": 15.0, "place": "kapelle", "off": Vector3(9.0, 0.0, 12.0), "look_off": Vector3(0.0, 1.0, 0.0)},
	{"name": "64_funkmast", "hour": 13.0, "place": "funkmast", "off": Vector3(-14.0, 0.0, 12.0), "look_off": Vector3(0.0, 8.0, 0.0)},
	{"name": "65_aussenstelle", "hour": 14.0, "place": "aussenstelle", "off": Vector3(4.0, 0.0, 40.0), "look_off": Vector3(-4.0, 2.0, 0.0)},
	{"name": "66_wal", "hour": 16.0, "place": "wal", "off": Vector3(48.0, 0.0, 22.0), "look_off": Vector3(0.0, 4.0, 0.0)},
	{"name": "67_dorf", "hour": 15.0, "place": "dorf", "off": Vector3(20.0, 0.0, 32.0), "look_off": Vector3(0.0, 6.0, -6.0)},
	{"name": "68_ferienlager", "hour": 11.0, "place": "ferienlager", "off": Vector3(6.0, 0.0, 22.0), "look_off": Vector3(0.0, 1.5, -4.0)},
	{"name": "69_imkerei", "hour": 12.0, "place": "imkerei", "off": Vector3(10.0, 0.0, 14.0), "look_off": Vector3(-2.0, 0.5, 0.0)},
	{"name": "70_sucher_am_lager", "hour": 21.2, "pos": Vector3(5.0, 0.0, 9.0), "look": Vector3(9.0, 1.9, 14.5),
		"build": [["tent", Vector3(10.5, 0.0, 11.0), -0.9], ["campfire", Vector3(7.5, 0.0, 12.0), 0.0]], "seeker_at": Vector3(9.3, 0.0, 15.0)},
	{"name": "E2_axt_nacht", "hour": 23.5, "pos": Vector3(-40.0, 0.0, 30.0), "look": Vector3(-46.0, 1.4, 22.0), "hold": "axe"},
	{"name": "E3_axt_tag", "hour": 13.0, "pos": Vector3(-40.0, 0.0, 30.0), "look": Vector3(-46.0, 1.4, 22.0), "hold": "axe"},
	{"name": "E0_zelt", "hour": 14.0, "pos": Vector3(-1.2, 0.0, 28.5), "look": Vector3(-3.0, 0.5, 24.0), "build": [["tent", Vector3(-3.0, 0.0, 24.0), 0.0]], "clean": true},
	{"name": "E1_huette_dach", "hour": 14.0, "pos": Vector3(-2.0, 0.0, 16.0), "look": Vector3(0.0, 4.0, 0.0), "clean": true},
	{"name": "73_zerfleischer_tag", "hour": 15.5, "pos": Vector3(4.0, 0.0, 16.5), "look": Vector3(4.0, 1.3, 11.5), "mauler_at": Vector3(4.0, 0.0, 12.0), "mauler_pose": "warn", "clean": true},
	{"name": "74_zerfleischer_seite", "hour": 15.5, "pos": Vector3(9.0, 0.0, 12.5), "look": Vector3(4.0, 1.1, 12.0), "mauler_at": Vector3(4.0, 0.0, 12.0), "mauler_face": Vector3(4.0, 0.0, 17.0), "mauler_pose": "charge", "clean": true},
	{"name": "G0_versteck_truhe", "hour": 13.0, "pos": Vector3(0.9, 3.5, 2.5), "look": Vector3(4, 3.5, 0), "hide": "Cabin/HideAtticChest", "lights": true},
	{"name": "G1_versteck_dusche", "hour": 13.0, "pos": Vector3(2.5, 0.5, -2.5), "look": Vector3(2.5, 1.5, -1), "hide": "Cabin/HideShower", "lights": true, "hide_yaw": 25.0},
	{"name": "G2_versteck_kinderecke", "hour": 13.0, "pos": Vector3(-7.6, 0.5, -2.2), "look": Vector3(-6.4, 0.6, -3.9), "lights": true},
	{"name": "G3_versteck_schaukelstuhl", "hour": 13.0, "pos": Vector3(-4.8, 0.5, 4.0), "look": Vector3(0, 1, 0), "hide": "Cabin/HideBehindChair", "lights": true},
	{"name": "G4_versteck_schreibtisch", "hour": 13.0, "pos": Vector3(2.0, 0.5, -7.4), "look": Vector3(2, 1, -5), "hide": "Cabin/HideUnderDesk", "lights": true},
	{"name": "G5_dachfenster", "hour": 13.0, "pos": Vector3(-14.0, 0.0, 3.0), "look": Vector3(-6.0, 4.6, 0.0)},
	{"name": "00_titelbild", "hour": 2.5, "pos": Vector3(-12.5, 0.0, 19.0), "look": Vector3(0.5, 2.6, 0.0), "lights": true, "clean": true, "no_retro": true},
	{"name": "71_labor_im_bad", "hour": 21.0, "pos": Vector3(2.75, 0.45, -1.5), "look": Vector3(5.8, 1.2, -3.0), "lights": true, "lab": true},
	{"name": "72_forschungsbaum", "hour": 14.0, "pos": Vector3(-3.0, 0.45, 2.0), "look": Vector3(-3.0, 1.0, 0.0), "lab": true, "tablet": "tree"},
	{"name": "80_anbau_nordwest", "hour": 15.0, "pos": Vector3(-15.5, 0.0, -9.5), "look": Vector3(-6.5, 1.8, -3.0)},
	{"name": "81_anbau_nord", "hour": 15.0, "pos": Vector3(5.5, 0.0, -15.0), "look": Vector3(0.0, 2.0, -7.0)},
	{"name": "82_buero", "hour": 14.0, "pos": Vector3(0.5, 0.45, -4.3), "look": Vector3(0.5, 1.0, -8.0), "lights": true},
	{"name": "83_kinderzimmer", "hour": 14.0, "pos": Vector3(-6.4, 0.45, 0.2), "look": Vector3(-8.8, 0.9, -3.0), "lights": true},
	{"name": "F1_uhr_aufgaben", "hour": 14.0, "pos": Vector3(4.3, 0.45, 2.4), "look": Vector3(2.2, 0.9, 3.2), "lights": true, "log": true},
	{"name": "H0_totenbretter", "hour": 15.0, "node": "StoryProps/Totenbretter", "node_off": Vector3(0.5, 0, 2.4), "clean": true},
	{"name": "H1_schnee_huette", "day": 5, "hour": 11.0, "weather": "snow", "snow": 0.9, "pos": Vector3(-6.5, 0.0, 27.0), "look": Vector3(0.0, 2.0, 2.0)},
	{"name": "H2_schnee_wald", "day": 5, "hour": 14.0, "weather": "cloudy", "snow": 0.7, "pos": Vector3(4.6, 0.0, -14.0), "look": Vector3(5.5, 1.0, -40.0)},
	{"name": "H3_raureif", "day": 4, "hour": 8.0, "weather": "clear", "frost": 0.9, "pos": Vector3(-12.0, 0.0, 14.0), "look": Vector3(-2.0, 0.6, 9.0)},
	{"name": "H4_spuren_morgen", "day": 6, "hour": 8.2, "weather": "clear", "snow": 0.85, "pos": Vector3(-9.0, 0.0, -6.5), "look": Vector3(-16.0, 0.0, -9.0),
		"tracks": [Vector3(-26.0, 0.0, -20.0), Vector3(-7.2, 0.0, 1.5)]},
	{"name": "H5_duenner_schnee", "day": 4, "hour": 15.0, "weather": "cloudy", "snow": 0.35, "pos": Vector3(-3.5, 0.0, 26.5), "look": Vector3(-30.0, 0.5, 30.0)},
	{"name": "H6_folientunnel", "day": 5, "hour": 11.0, "weather": "cloudy", "snow": 0.6, "pos": Vector3(-6.8, 0.0, 12.5), "look": Vector3(-12.0, 0.3, 7.5)},
	{"name": "H7_abend_1630", "day": 5, "hour": 16.6, "weather": "clear", "snow": 0.6, "pos": Vector3(-3.5, 0.0, 26.5), "look": Vector3(0.0, 2.0, 2.0)},
	{"name": "I0_filz_latschen", "look_rel": true, "day": 5, "hour": 13.0, "weather": "cloudy", "snow": 0.3, "pos": Vector3(-585.0, 0.0, -5.0), "look": Vector3(-640.0, 1.0, 45.0)},
	{"name": "I1_totholz", "day": 5, "hour": 13.0, "weather": "cloudy", "snow": 0.3, "place": "windwurf", "off": Vector3(-20.0, 0.0, -45.0), "look_off": Vector3(-60.0, 2.0, -120.0)},
	{"name": "I2_blockmeer", "look_rel": true, "day": 5, "hour": 13.0, "weather": "clear", "snow": 0.3, "pos": Vector3(-975.0, 0.0, -895.0), "look": Vector3(-1025.0, 1.0, -945.0)},
	{"name": "I3_hochschachten", "look_rel": true, "day": 5, "hour": 13.0, "weather": "clear", "snow": 0.3, "pos": Vector3(600.0, 0.0, -735.0), "look": Vector3(665.0, 3.0, -770.0)},
	{"name": "J0_grenze", "day": 5, "hour": 12.0, "weather": "cloudy", "snow": 0.5, "place": "grenze", "off": Vector3(7.0, 0.0, 7.0), "look_off": Vector3(-3.0, 0.5, -10.0)},
	{"name": "J1_radar", "day": 5, "hour": 12.0, "weather": "clear", "snow": 0.6, "place": "wetterstation", "off": Vector3(2.0, 0.0, 24.0), "look_off": Vector3(-4.0, 4.0, -4.0)},
	{"name": "J2_klause", "day": 5, "hour": 12.0, "weather": "cloudy", "snow": 0.4, "place": "klause", "off": Vector3(-13.0, 0.0, 9.0), "look_off": Vector3(0.0, 0.5, -3.0)},
	{"name": "J5_klausweiher", "day": 5, "hour": 12.0, "weather": "cloudy", "snow": 0.4, "place": "klause", "off": Vector3(-11.0, 0.0, -16.0), "look_off": Vector3(0.0, 0.5, 0.0)},
	{"name": "J3_stollen", "day": 5, "hour": 12.0, "weather": "cloudy", "snow": 0.3, "node": "Places/steinbruch/Stollen", "node_off": Vector3(-8.0, 0.0, 1.5)},
	{"name": "J4_glashuette", "day": 5, "hour": 12.0, "weather": "cloudy", "snow": 0.3, "node": "Places/dorf/Glashuette", "node_off": Vector3(1.5, 0.0, 7.5)},
	{"name": "K0_kachelofen", "hour": 15.0, "pos": Vector3(-3.0, 0.45, 2.6), "look": Vector3(-5.6, 1.2, 1.6), "lights": true},
	{"name": "K1_herrgottswinkel", "hour": 15.0, "pos": Vector3(0.2, 0.45, 2.6), "look": Vector3(1.8, 2.15, 4.25), "lights": true},
	{"name": "K2_gred", "hour": 15.0, "snow": 0.4, "pos": Vector3(-1.2, 0.0, 9.0), "look": Vector3(-3.0, 1.6, 4.6)},
	{"name": "F0_bretterlager", "hour": 14.0, "pos": Vector3(4.3, 0.45, 2.4), "look": Vector3(2.2, 0.9, 3.2), "lights": true},
	{"name": "84_werkstatt_leiter", "hour": 14.0, "pos": Vector3(3.2, 0.45, 3.8), "look": Vector3(4.15, 2.2, 0.6), "lights": true, "attic_down": true},
	{"name": "85_dachboden", "hour": 14.0, "pos": Vector3(3.3, 3.36, 0.1), "look": Vector3(-5.5, 3.9, 0.0), "lights": true, "attic_down": true},
	{"name": "86_keller", "hour": 14.0, "pos": Vector3(0.2, -2.1, -2.6), "look": Vector3(1.6, -1.3, -3.6), "lights": true, "cellar_open": true},
	{"name": "C0_knotenkammer", "hour": 14.0, "pos": Vector3(13.5 - 5.6, -35.95, -13.0 + 1.5), "abs_y": true, "look": Vector3(13.5, -34.4, -13.0), "shaft_open": true},
	{"name": "C1_fassung", "hour": 14.0, "pos": Vector3(13.5 - 4.0, -35.95, -13.0 - 0.6), "abs_y": true, "look": Vector3(13.5 - 2.3, -35.0, -13.0), "shaft_open": true},
	{"name": "C2_brunnen_offen", "day": 6, "hour": 18.2, "pos": Vector3(10.8, 0.0, -10.6), "look": Vector3(13.5, 0.6, -13.0), "shaft_open": true, "saat_days": 3},
	{"name": "C3_pickup", "hour": 11.0, "pos": Vector3(2.4, 0.0, 9.6), "look": Vector3(6.5, 0.9, 13.6)},
	{"name": "D0_dorf_kirche", "hour": 15.0, "place": "dorf", "off": Vector3(9.0, 0.0, 19.0), "look_off": Vector3(0.0, 3.0, -6.0)},
	{"name": "D1_dorf_innen", "hour": 15.0, "place": "dorf", "off": Vector3(0.6, 0.0, -2.0), "look_off": Vector3(0.0, 0.0, -12.5)},
	{"name": "8A_kellerleiter", "hour": 14.0, "pos": Vector3(0.9, -2.1, -3.1), "look": Vector3(0.9, -0.6, -5.8), "lights": true, "cellar_open": true},
	{"name": "8B_regal_speis", "hour": 14.0, "pos": Vector3(0.9, 0.45, -2.9), "look": Vector3(-0.8, 1.1, -2.9), "lights": true},
	{"name": "87_speis", "hour": 14.0, "pos": Vector3(1.3, 0.45, -1.3), "look": Vector3(0.3, 1.1, -6.0), "lights": true, "cellar_open": true},
	{"name": "88_nacht_waldrand", "hour": 23.5, "pos": Vector3(-7.4, 0.45, -2.0), "look": Vector3(-25.0, 1.5, -2.5), "omens": ["seeker_at", "wisps_at"]},
	{"name": "90_weg_nordtor", "hour": 15.0, "pos": Vector3(4.6, 0.0, -14.0), "look": Vector3(5.5, 1.0, -40.0)},
	{"name": "91_wandertafel", "hour": 15.0, "pos": Vector3(-3.5, 0.0, 26.5), "look": Vector3(-9.0, 1.3, 22.5)},
	{"name": "92_steg_ostweg", "hour": 15.0, "pos": Vector3(16.0, 0.0, 66.0), "look": Vector3(32.0, 3.5, 73.5)},
	{"name": "93_steg_nordweg", "hour": 15.0, "pos": Vector3(25.0, 0.0, -118.0), "look": Vector3(36.0, 3.0, -129.0)},
	{"name": "94_wanderbank", "hour": 15.0, "bench": true},
	{"name": "95_rundweg", "hour": 15.0, "pos": Vector3(-63.4, 0.0, 32.0), "look": Vector3(-63.5, 1.0, 5.0)},
	{"name": "96_spur_karte", "hour": 14.0, "pos": Vector3(-3.0, 0.45, 2.0), "look": Vector3(-3.0, 1.0, 0.0), "story_demo": true, "map": true},
	{"name": "97_spur_tablet", "hour": 14.0, "pos": Vector3(-3.0, 0.45, 0.4), "look": Vector3(-5.0, 0.8, 1.75), "story_demo": true, "tablet_tab": "tasks"},
	{"name": "98_meldekasten", "hour": 14.0, "wendt": 3},
	{"name": "99_kabeltrasse", "hour": 14.0, "pos": Vector3(-9.0, 0.0, -30.0), "look": Vector3(-3.0, 0.5, -41.0)},
	{"name": "L0_waldboden_nah", "look_rel": true, "hour": 12.0, "pos": Vector3(-25.0, 0.0, -45.0), "look": Vector3(-30.0, -0.6, -52.0)},
	{"name": "A0_wald_tal", "hour": 11.0, "pos": Vector3(-70.0, 0.0, -66.0), "look": Vector3(-92.0, 2.0, -84.0)},
	{"name": "A1_wald_weit", "hour": 11.0, "pos": Vector3(-168.0, 0.0, 125.0), "look": Vector3(-200.0, 3.0, 146.0)},
	{"name": "B0_mond", "hour": 3.8, "pos": Vector3(-12.0, 0.0, 14.0), "look_moon": true},
	{"name": "B1_mond_wolken", "hour": 4.3, "weather": "cloudy", "pos": Vector3(-12.0, 0.0, 14.0), "look_moon": true},
	{"name": "B2_morgennebel", "hour": 7.2, "pos": Vector3(4.6, 0.0, -14.0), "look": Vector3(5.5, 1.0, -40.0)},
	{"name": "B3_regen", "hour": 14.0, "weather": "rain", "wet": 1.0, "pos": Vector3(-3.5, 0.0, 26.5), "look": Vector3(-30.0, 0.5, 30.0)},
	{"name": "B4_abendsonne", "hour": 18.3, "pos": Vector3(-63.4, 0.0, 32.0), "look": Vector3(-63.5, 1.5, 5.0)},
	{"name": "89_hand_spalte", "hour": 14.0, "pos": Vector3(-2.0, 0.45, 3.4), "look": Vector3(-2.0, 0.6, 2.0), "lights": true, "omens": ["hand_at"]},
	{"name": "11_werkstatt_taschenlampe", "hour": 23.5, "pos": Vector3(2.6, 0.45, 3.4), "look": Vector3(5.5, 1.2, 0.8), "flashlight": true},
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot-tour="):
			out_dir = arg.get_slice("=", 1)
		elif arg.begins_with("--shots="):
			only = arg.get_slice("=", 1).split(",")
		elif arg.begins_with("--frames="):
			frames = int(arg.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	for i in 20:
		await get_tree().process_frame
	var player := get_tree().get_first_node_in_group("player") as Player
	TimeManager.running = false
	ThreatDirector.set_process(false)  # keine zufälligen Ereignisse während der Fotos
	get_tree().call_group("surveillance", "install_defaults")
	for shot: Dictionary in SHOTS:
		if not only.is_empty() and not (String(shot["name"]).left(2) in only):
			continue
		TimeManager.set_time(int(shot.get("day", 1)), shot["hour"])
		# Endspurt-Bilder: Schacht offen (Brunnen, Kammer, Himmel)
		Story.shaft_open_day = int(shot.get("day", 1)) - int(shot.get("saat_days", 0)) if shot.get("shaft_open", false) else -1
		WorldState.set_weather(String(shot.get("weather", "clear")), 10.0)
		WorldState.wetness = float(shot.get("wet", 0.0))
		# Spätherbst: Schneedecke/Reif direkt setzen, der erste Schnee soll die Bilder nicht überraschen
		WorldState.first_snow_done = true
		WorldState.snow = float(shot.get("snow", 0.0))
		WorldState.frost = float(shot.get("frost", 0.0))
		if shot.has("tracks") and SnowTracks.current:
			var tr: Array = shot["tracks"]
			var a0: Vector3 = tr[0]
			var b0: Vector3 = tr[1]
			var steps := int(a0.distance_to(b0) / 0.9)
			var yaw := atan2(-(b0.x - a0.x), -(b0.z - a0.z))
			for k in steps:
				var q := a0.lerp(b0, float(k) / steps) + Vector3(cos(yaw), 0, -sin(yaw)) * (0.2 if k % 2 == 0 else -0.2)
				SnowTracks.current.add_print(SnowTracks.current.claws(), q, yaw, 1.0)
			print("[Tour] Spuren: ", SnowTracks.current.visible_count(SnowTracks.current.claws()), " bei ", a0)
		var wfx := get_tree().current_scene.find_child("WeatherFx", true, false)
		if wfx:
			# Regen sofort in voller Stärke (sonst blendet er 20 s ein)
			var rain_now := 1.0 if String(shot.get("weather", "clear")) in ["rain", "storm"] else 0.0
			wfx.set("_rain_amount", rain_now)
			wfx.set("_snow_amount", 1.0 if String(shot.get("weather", "clear")) == "snow" else 0.0)
		var dn := DayNightEnvironment.current
		if dn:
			dn.call("_apply", TimeManager.hour, 0.0)   # Wetter sofort, ohne Überblenden
		WorldState._check_stage()
		var pos: Vector3 = shot.get("pos", Vector3.ZERO)
		var look: Vector3 = shot.get("look", Vector3.ZERO)
		if shot.get("tower", false):
			var th := Terrain.height_at(RangerTower.SITE.x, RangerTower.SITE.z)
			pos.y += th
			look.y += th
		elif shot.get("cave", false):
			var fh := StreamCave.floor_height()
			pos.y = fh + 0.05
			look.y += fh
		elif shot.get("bench", false):
			# nächste Wanderbank zur Hütte, von vorn schräg angeschaut
			var best: Node3D = null
			for n: Node in get_tree().root.find_children("TrailBench_*", "", true, false):
				if best == null or (n as Node3D).global_position.length() < best.global_position.length():
					best = n as Node3D
			if best:
				pos = best.global_transform * Vector3(1.6, 0, 3.4)
				pos.y = Terrain.height_at(pos.x, pos.z)
				look = best.global_position + Vector3(0, 0.5, 0)
		elif shot.has("node"):
			# beliebiger Knoten von vorn (+z lokal), z. B. die Totenbretter
			var nd := get_tree().current_scene.get_node_or_null(String(shot["node"])) as Node3D
			if nd:
				pos = nd.global_transform * (shot.get("node_off", Vector3(0.4, 0, 2.6)) as Vector3)
				pos.y = Terrain.height_at(pos.x, pos.z)
				look = nd.global_position + Vector3(0, 0.9, 0)
		elif shot.has("wendt"):
			var wb := get_tree().current_scene.find_child("WendtBox_%d" % int(shot["wendt"]), true, false) as Node3D
			if wb:
				pos = wb.global_transform * Vector3(0.9, 0, 2.6)
				pos.y = Terrain.height_at(pos.x, pos.z)
				look = wb.global_position + Vector3(0, 1.2, 0)
		elif shot.has("place"):
			var base := WorldMap.place_point(shot["place"])
			pos = base + shot.get("off", Vector3.ZERO)
			pos.y = Terrain.height_at(pos.x, pos.z)
			look = base + shot.get("look_off", Vector3(0, 1, -10))
			look.y = base.y + float(shot.get("look_off", Vector3(0, 1, -10)).y) + 1.6
		elif pos.y <= 0.0 and not shot.get("abs_y", false):
			pos.y = Terrain.height_at(pos.x, pos.z)
		if shot.get("look_rel", false):
			look.y += Terrain.height_at(look.x, look.z)   # Blickziel über dem Gelände (große Welt)
		# große Welt: Gelände und Wald um den Standpunkt sofort laden
		var terrain := get_tree().current_scene.get_node_or_null("Terrain") as Terrain
		if terrain:
			terrain.load_around(pos, 200.0)
		var wild := get_tree().current_scene.get_node_or_null("WildForest") as WildForest
		if wild:
			wild.update_around(pos, 0.0)
		player.global_position = pos
		player.velocity = Vector3.ZERO
		var eye := pos + Vector3(0, Player.STAND_HEIGHT - Player.EYE_OFFSET, 0)
		var d := (look - eye).normalized()
		if shot.has("look_dir"):
			d = (shot["look_dir"] as Vector3).normalized()
		if shot.get("look_moon", false) and DayNightEnvironment.current:
			# zum Mond schauen, etwas darunter, damit Wald und Mond im Bild sind
			var md := DayNightEnvironment.current.moon.global_transform.basis.z
			d = (md - Vector3(0, 0.18, 0)).normalized()
		player.rotation.y = atan2(-d.x, -d.z)
		player.head.rotation.x = asin(clampf(d.y, -1.0, 1.0))
		player.set_flashlight(shot.get("flashlight", false))
		if player.hidden_in is HideSpot:
			(player.hidden_in as HideSpot).exit(player, true)
		if shot.has("hide"):
			var hs := get_tree().current_scene.get_node(String(shot["hide"])) as HideSpot
			hs.enter(player, true)
			player.rotation.y += deg_to_rad(float(shot.get("hide_yaw", 0.0)))
			player.head.rotation.x = deg_to_rad(float(shot.get("hide_pitch", 0.0)))
		if shot.has("equip"):
			Inventory.add(shot["equip"], 1)
			Inventory.select(Inventory.slot_of(shot["equip"]))
		if shot.get("lights", false):
			PowerManager.add_fuel(30.0)
			PowerManager.start_generator()   # Generator läuft seit 11/2026 beim Start nicht mehr
		for sw in get_tree().get_nodes_in_group("light_switch"):
			sw.switch_to(shot.get("lights", false))
		if shot.has("omens"):
			var pl := get_tree().get_first_node_in_group("player") as Player
			var orng := RandomNumberGenerator.new()
			orng.seed = 3
			for k: String in shot["omens"]:
				match k:
					"seeker_at":
						var g := NightOmens.Glimpse.new()
						g.what = "seeker"
						get_tree().current_scene.add_child(g)
						g.global_position = Vector3(-24.0, Terrain.height_at(-24.0, -6.0), -6.0)
						g.look_at(Vector3(-7.0, g.global_position.y, -2.0), Vector3.UP)
						g._life = 999.0
					"wisps_at":
						for i in 4:
							var w := NightOmens.Wisp.new()
							w.life = 999.0
							get_tree().current_scene.add_child(w)
							w.global_position = Vector3(-28.0 + i * 1.7, Terrain.height_at(-28.0, 3.0) + 1.5 + i * 0.4, 3.0 - i * 2.0)
					"hand_at":
						var h := NightOmens.GapHand.new()
						h.inward = Vector3.UP
						get_tree().current_scene.add_child(h)
						h.global_position = Vector3(-2.0, 0.44, 2.0)
						h._out = 1.0
						h.set_process(false)
						h._arm.position = Vector3(0, -0.1, 0)
		if shot.get("attic_down", false):
			var ah := get_tree().get_first_node_in_group("attic_hatch") as AtticHatch
			if ah:
				ah.down = true
				ah._apply(false)
		if shot.get("cellar_open", false):
			var ch := get_tree().get_first_node_in_group("cellar_hatch") as CellarHatch
			if ch:
				ch.rug_moved = true
				ch.open = true
				ch._apply(false)
		if shot.get("lab", false):
			# Forschung 2.0: Labor voll ausgebaut, einiges erforscht, Probe im Terrarium
			PowerManager.add_fuel(100.0)
			PowerManager.start_generator()
			Research.tier = 1
			Research.lab_offered = true
			Research.lab_built = true
			Research.lab_stations = ["bench", "microscope", "terrarium", "shield", "screen"]
			Research.charger_built = true
			for id: String in ["an_metal", "an_cell", "an_tissue", "an_fungus", "an_glyph", "an_organism", "an_tissue_nerves", "an_claw", "an_shed", "an_saliva", "an_lens", "an_drone"]:
				if not Research.done.has(id):
					Research.done.append(id)
			for f: String in ["metal_fragment", "energy_cell", "alien_tissue", "glow_fungus", "glyph_plate", "organism_sample", "creature_shed", "drone_lens", "rz_drive"]:
				if not Research.seen.has(f):
					Research.seen.append(f)
			Research.sent = Research.unsent_results()
			Research.link("link_growing")
			Research.stations = {"device": "", "bench": "", "microscope": "an_metal_struct", "terrarium": "an_fungus_culture", "shield": "an_cell_drain", "screen": "an_rz_drive"}
			Research.progress["an_fungus_culture"] = 9.0
			Research.progress["an_rz_drive"] = 26.0
			Research.changed.emit()
		if shot.has("tablet"):
			var couch := get_tree().current_scene.get_node_or_null("Cabin/Couch")
			var tm := get_tree().get_first_node_in_group("tablet_menu")
			if couch and tm:
				tm.call("open", couch)
				tm.call("_set_tab", String(shot["tablet"]))
		var creature: Creature = null
		if shot.has("creature_at"):
			creature = Creature.new()
			get_tree().current_scene.add_child(creature)
			creature.global_position = Creature._ground(shot["creature_at"])
			creature.set_physics_process(false)
			var face: Vector3 = shot.get("creature_face", pos)
			face.y = creature.global_position.y
			creature.look_at(face, Vector3.UP)
			creature.rotate_y(PI)
			if shot.get("crawl", false):
				creature._crawl_blend = 1.0
				creature._walk_phase = 1.0
				for k in 60:
					creature._animate(0.05, true)
		var seeker: Seeker = null
		if shot.has("seeker_at"):
			seeker = Seeker.new()
			seeker.target = pos
			get_tree().current_scene.add_child(seeker)
			seeker.global_position = Creature._ground(shot["seeker_at"])
			seeker.set_process(false)
			var sf := pos - seeker.global_position
			seeker.rotation.y = atan2(sf.x, sf.z)
			seeker._eye_mat.emission_energy_multiplier = 3.0
		for old in get_tree().get_nodes_in_group("mauler"):
			old.queue_free()
		if shot.has("mauler_at"):
			var ml := Mauler.new()
			get_tree().current_scene.add_child(ml)
			ml.global_position = Creature._ground(shot["mauler_at"])
			ml.set_process(false)
			var mf: Vector3 = shot.get("mauler_face", pos) - ml.global_position
			ml.rotation.y = atan2(mf.x, mf.z)
			ml.state = Mauler.State.WARN if shot.get("mauler_pose", "") == "warn" else Mauler.State.CHARGE
			ml._speed_now = 0.0 if ml.state == Mauler.State.WARN else ml.cfg.charge_speed
			for k in 30:
				ml._animate(0.1)
		var drone: AlienDrone = null
		if shot.has("drone_at"):
			drone = AlienDrone.new()
			get_tree().current_scene.add_child(drone)
			drone.global_position = shot["drone_at"]
			drone.set_physics_process(false)
		if shot.get("changes", false):
			var nc := get_tree().current_scene.get_node("NightChanges") as NightChanges
			for c: Dictionary in [{"kind": "bench_moved", "until": 99, "x": -6.0, "z": 13.0, "yaw": 2.6},
					{"kind": "cairn", "until": 99, "x": -9.0, "z": 9.5, "n": 9, "seed": 7},
					{"kind": "log_circle", "until": 99, "x": -2.0, "z": 12.5},
					{"kind": "shoes", "until": 99}, {"kind": "stone_line", "until": 99, "x": -12.0, "z": 15.0}]:
				nc.active.append(c)
				nc._apply(c)
		var built: Array[Structure] = []
		for b in shot.get("build", []):
			built.append(Builder.place(b[0], Creature._ground(b[1]), b[2]))
		if shot.has("menu"):
			for id: String in ["wood", "scrap", "nails", "planks", "battery", "electronics"]:
				Inventory.add(id, 4)
			get_tree().call_group("game_menus", "open_crafting")
		if shot.get("story_demo", false):
			# Beispiel-Fortschritt: Phase 2, Kontrollrunde begonnen
			Tasks.flag("visit_crash")
			Tasks.got["w17"] = true
			for n: String in ["ranger_map", "wendt_runde", "wendt_kp1", "stef_spange"]:
				Research.read_note(n)
			Inventory.add("work_map", 1)
			for k in 3:
				Story.update(false)
		if shot.get("map", false):
			get_tree().call_group("map_screen", "open")
		if shot.has("tablet_tab"):
			# Beispiel-Forschungsstand: drei Analysen fertig und gesendet, zwei Funde offen
			for an: String in ["an_tissue", "an_crystal", "an_fungus"]:
				Research.done.append(an)
				Research.seen.append(String(Research.analysis(an)["find"]))
			for f: String in ["alien_blood", "metal_fragment"]:
				Research.seen.append(f)
			Research.sent = Research.unsent_results()
			var couch := get_tree().current_scene.get_node("Cabin/Couch") as Couch
			get_tree().call_group("tablet_menu", "open", couch)
			(get_tree().get_first_node_in_group("tablet_menu") as TabletMenu)._set_tab(shot["tablet_tab"])
		if shot.get("break_window", false):
			var w := get_tree().current_scene.get_node("Cabin/WindowLiving") as CabinWindow
			w.receive_hit(999.0)
		if shot.get("monitor", false):
			get_tree().call_group("hud", "open_monitor")
			if shot.has("monitor_cam"):
				get_tree().call_group("surveillance", "set_active", shot["monitor_cam"])
			if shot.get("lurk", false):
				get_tree().call_group("surveillance", "spawn_lurker", int(shot.get("lurk_spot", -1)))
		get_tree().call_group("retro_filter", "set_mind", float(shot.get("mind", 0.0)))
		var log_p := get_tree().get_first_node_in_group("player") as Player
		if log_p and log_p.hands:
			log_p.hands.force_log = bool(shot.get("log", false))   # Aufgaben auf der Uhr (J)
		if shot.has("hold"):
			Inventory.add(String(shot["hold"]), 1)
			Inventory.set_slot(0, String(shot["hold"]))
			Inventory.select(0)
		# Titelbild ohne Retro-Filter (Christian 15.11.)
		for rf in get_tree().get_nodes_in_group("retro_filter"):
			var want := not bool(shot.get("no_retro", false))
			if rf.get("enabled") != want:
				rf.set("enabled", want)
				(rf.get("_mat") as ShaderMaterial).set_shader_parameter("enabled", 1.0 if want else 0.0)
		if shot.get("clean", false):
			# Titelbild: ohne Anzeigen und Hände, Kamin brennt
			for h in get_tree().get_nodes_in_group("hud"):
				(h as CanvasLayer).visible = false
			for ph in get_tree().current_scene.find_children("*", "PlayerHands", true, false):
				(ph as Node3D).visible = false
			for fp in get_tree().get_nodes_in_group("heat_source"):
				if fp is Fireplace:
					(fp as Fireplace).burn_until = TimeManager.get_total_hours() + 12.0
		if shot.get("chest_menu", false):
			var ch := get_tree().current_scene.get_node("Cabin/StorageChest") as StorageChest
			for it in [["wood", 8], ["food", 3], ["water", 2], ["axe", 1], ["metal_fragment", 1]]:
				Inventory.add(it[0], it[1])
			ch.items = {"planks": 12, "nails": 40, "battery": 1, "glow_fungus": 2}
			ch.interact(null)
		if shot.get("couch", false):
			var couch := get_tree().current_scene.get_node("Cabin/Couch") as Couch
			couch.interact(get_tree().get_first_node_in_group("player"))
		for f in frames:
			await get_tree().process_frame
		if shot.get("lurk", false):
			var sv := get_tree().get_first_node_in_group("surveillance") as Surveillance
			print("Lauernde Gestalt: ", sv._lurker, " bei ", sv._lurker.global_position if sv._lurker else Vector3.ZERO)
			sv.viewport.get_texture().get_image().save_png(out_dir.path_join(String(shot["name"]) + "_kamera.png"))
		if shot.get("monitor", false):
			(get_tree().get_first_node_in_group("hud") as Hud).close_monitor.call_deferred()
		var img := get_viewport().get_texture().get_image()
		var path := out_dir.path_join(String(shot["name"]) + ".png")
		img.save_png(path)
		print("Screenshot: ", path)
		if creature:
			creature.queue_free()
		if drone:
			drone.queue_free()
		if seeker:
			seeker.queue_free()
		for b in built:
			if is_instance_valid(b):
				Builder.remove(b.uid)
				b.queue_free()
		if shot.has("menu"):
			get_tree().call_group("game_menus", "close")
		if shot.get("map", false):
			get_tree().call_group("map_screen", "close")
		if shot.has("tablet_tab"):
			get_tree().call_group("tablet_menu", "close")
	get_tree().quit()
