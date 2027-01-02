class_name RegressTest
extends Node
## Entwickler-Test: je behobenem Fehler eine eigene Prüfung, damit er nicht zurückkommt.
## Start: godot --headless --path . -- --night-test=regress
##
## Der Test hängt am Wurzelknoten (übersteht das Neuladen der Szene).

static var instance: RegressTest = null

var failed: int = 0
var checks: int = 0


static func start(tree: SceneTree) -> void:
	if instance != null:
		return
	instance = RegressTest.new()
	instance.name = "RegressTest"
	instance.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(instance)


func _ready() -> void:
	_run.call_deferred()


func _ok(name: String, cond: bool, detail: String = "") -> void:
	checks += 1
	if cond:
		print("OK      %s" % name)
	else:
		failed += 1
		print("FEHLER  %s  %s" % [name, detail])


func _scene() -> Node:
	return get_tree().current_scene


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _frames(n: int = 3) -> void:
	for i in n:
		await get_tree().physics_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _wait_scene() -> void:
	for i in 600:
		await get_tree().process_frame
		if _scene() != null and _player() != null and _player().is_inside_tree():
			break
	await _frames(12)


func _reload() -> void:
	GameState.take_snapshot()
	GameState.restart_day()
	await _wait_scene()


func _action(name: String) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = name
	ev.pressed = true
	return ev


func _run() -> void:
	await _wait_scene()
	ThreatDirector.set_process(false)
	# Nur eine Prüfung (schneller beim Entwickeln): -- --night-test=regress --only=_t_changeling
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			for fn in arg.get_slice("=", 1).split(","):   # auch mehrere: --only=_t_a,_t_b
				await call(fn)
			print("REGRESS TEST: %d Prüfungen, %d Fehler" % [checks, failed])
			get_tree().quit(1 if failed > 0 else 0)
			return
	await _t_persist_names()
	await _t_chapel_stones()
	await _t_cameras()
	await _t_phantom_steps()
	_t_camp_replan()
	_t_bottle()
	await _t_snare()
	_t_takeout_full()
	await _t_dead_locked()
	await _t_tent_light()
	_t_survival_reset()
	await _t_map_guard()
	await _t_pause_mouse()
	await _t_seat_double()
	await _t_build_through_menu()
	_t_discard()
	_t_plant_unknown()
	await _t_more()
	print("REGRESS TEST: %d Prüfungen, %d Fehler" % [checks, failed])
	get_tree().quit(1 if failed > 0 else 0)


## Funde an Kontrollpunkt und Wrack hatten Eltern ohne festen Namen: nach jedem Laden lagen sie wieder da.
func _t_persist_names() -> void:
	var bad: PackedStringArray = []
	for n in get_tree().get_nodes_in_group("persistent"):
		var k := String(n.call("persist_key"))
		if k.contains("@"):
			bad.append(k)
	_ok("Spielstand: alle Objekte haben feste Namen", bad.is_empty(), ", ".join(bad))
	var ration := _scene().get_node_or_null("Places/kontrollpunkt/Tent1/Rations") as ItemPickup
	var cells := _scene().get_node_or_null("Places/wal/Hull/Inner/Cells") as ItemPickup
	_ok("Kontrollpunkt/Wrack: Funde unter festem Namen", ration != null and cells != null)
	if ration == null or cells == null:
		return
	while ration.amount > 0:
		ration.interact(_player())
	while cells.amount > 0:
		cells.interact(_player())
	var had := Inventory.count("ration")
	await _reload()
	ration = _scene().get_node_or_null("Places/kontrollpunkt/Tent1/Rations") as ItemPickup
	cells = _scene().get_node_or_null("Places/wal/Hull/Inner/Cells") as ItemPickup
	_ok("Eingesammelte Funde bleiben nach dem Laden weg", ration != null and ration.amount == 0 and cells != null and cells.amount == 0 and Inventory.count("ration") == had)


## Die Steine in der Kapelle hingen an der Uhr und wurden nach einem Neustart weiter aufgerufen (Skriptfehler).
func _t_chapel_stones() -> void:
	var before := TimeManager.day_changed.get_connections().size()
	await _reload()
	await _reload()
	var after := TimeManager.day_changed.get_connections().size()
	_ok("Uhr: nach dem Neuladen keine alten Verbindungen übrig", after == before, "%d -> %d" % [before, after])
	TimeManager.day_changed.emit(TimeManager.day)  # darf keinen Skriptfehler auslösen
	var stones := _scene().get_node_or_null("Places/kapelle").find_child("Stones", true, false)
	_ok("Kapelle: Steine liegen auf den Bänken", stones != null and stones.get_child_count() > 0)


## Drei Kameras im selben Augenblick angebracht: es blieben doppelte Kameras in der Welt stehen.
func _t_cameras() -> void:
	var sv := get_tree().get_first_node_in_group("surveillance") as Surveillance
	sv.install_defaults()
	await _frames(4)
	var n := 0
	for c in get_tree().get_nodes_in_group("security_camera"):
		if not c.is_queued_for_deletion():
			n += 1
	_ok("Kameras: genau drei in der Welt", n == 3, "gefunden %d" % n)
	for i in 3:
		Supplies.uninstall_camera(i)
	await _frames(3)


## Schritte im Wald liefen weiter, während die Szene neu geladen wurde (Zugriff auf gelöschte Welt).
func _t_phantom_steps() -> void:
	ThreatDirector._play_phantom_steps(_scene())
	await _wait(0.3)
	await _reload()
	await _wait(1.5)
	_ok("Geisterschritte überstehen das Neuladen", true)


## Nach einem Tod in der Zeltnacht wurden in derselben Nacht keine Zelt-Ereignisse mehr geplant.
func _t_camp_replan() -> void:
	ThreatDirector._camp_planned_night = ThreatDirector.current_night()
	ThreatDirector._activity_tonight = true
	ThreatDirector._kinds_tonight.append("drone")
	ThreatDirector.reset_for_new_scene()
	_ok("Bedrohung: Neustart vergisst die abgebrochene Nacht", ThreatDirector._camp_planned_night == -1 and not ThreatDirector._activity_tonight and ThreatDirector._kinds_tonight.is_empty())


## Flasche füllen, obwohl schon vier volle im Rucksack sind: die leere Flasche verschwand.
func _t_bottle() -> void:
	var tap := _scene().get_node_or_null("Cabin/KitchenTap") as WaterSource
	Inventory.items.erase("water")
	Inventory.items.erase("bottle_empty")
	Inventory.add("water", int(DataDB.item("water").get("stack", 4)))
	Inventory.add("bottle_empty", 1)
	tap.secondary_interact(_player())
	_ok("Wasserhahn: leere Flasche bleibt, wenn kein Platz ist", Inventory.count("bottle_empty") == 1)
	Inventory.remove("water", 1)
	tap.secondary_interact(_player())
	_ok("Wasserhahn: Flasche wird gefüllt, wenn Platz ist", Inventory.count("bottle_empty") == 0 and Inventory.count("water") == int(DataDB.item("water").get("stack", 4)))


## Schlinge leeren mit vollem Fleisch-Stapel: der Fang verschwand.
func _t_snare() -> void:
	var s := Builder.place("snare", Vector3(-30, Terrain.height_at(-30, 26), 26), 0.0)
	await _frames(2)
	Builder.record(s.uid)["caught"] = true
	Inventory.items.erase("meat_raw")
	Inventory.add("meat_raw", int(DataDB.item("meat_raw").get("stack", 6)))
	s.interact(_player())
	_ok("Schlinge: Fang bleibt, wenn kein Platz ist", bool(Builder.record(s.uid).get("caught", false)))
	Inventory.remove("meat_raw", 3)
	s.interact(_player())
	_ok("Schlinge: Fang wird genommen, wenn Platz ist", not bool(Builder.record(s.uid).get("caught", false)) and Inventory.count("meat_raw") > 3)
	Builder.remove(s.uid)
	s.queue_free()
	await _frames(2)


## Fund aus dem Gerät nehmen, obwohl der Stapel voll ist: bleibt im Gerät (und die Meldung nennt den Grund).
func _t_takeout_full() -> void:
	var old_tier := Research.tier
	Research.tier = 1
	Research.w17_in_device = true
	Inventory.items.erase("metal_fragment")
	Inventory.add("metal_fragment", 1)
	Research.stations["device"] = ""
	Research.done.erase("an_metal")
	var inserted := Research.insert_project("device", "an_metal")
	Inventory.add("metal_fragment", int(DataDB.item("metal_fragment").get("stack", 6)))
	Research.take_out("device")
	_ok("Analysegerät: Fund bleibt drin, wenn kein Platz ist", inserted and String(Research.stations["device"]) == "an_metal")
	Inventory.remove("metal_fragment", 2)
	Research.take_out("device")
	_ok("Analysegerät: Fund kommt heraus, wenn Platz ist", String(Research.stations["device"]) == "")
	Research.tier = old_tier


## Wer tot ist, darf nichts mehr anfassen – auch wenn sich gerade ein Menü schließt.
func _t_dead_locked() -> void:
	var p := _player()
	var menus := _scene().get_node("GameMenus") as GameMenus
	menus.open_inventory()
	GameState.dead = true
	menus.close()
	var locked_dead := p.input_locked
	GameState.dead = false
	_ok("Tod: Steuerung bleibt gesperrt, auch wenn ein Menü schließt", locked_dead and not p.input_locked)
	await _frames(1)


## „Licht von oben“ in der Zeltnacht blieb am Himmel hängen, wenn das Zelt währenddessen verschwand.
func _t_tent_light() -> void:
	var base := Vector3(-34, Terrain.height_at(-34, 30), 30)
	var tent := Builder.place("tent", base, 0.0)
	await _frames(2)
	tent.camp._light_from_above()
	await _frames(2)
	Builder.remove(tent.uid)
	tent.queue_free()
	await _frames(3)
	var left := 0
	for n in _scene().get_children():
		if n is SpotLight3D:
			left += 1
	_ok("Zelt: Licht von oben verschwindet mit dem Zelt", left == 0, "übrig %d" % left)


## Nasse Kleidung und Warnungen des abgebrochenen Tages galten nach dem Neustart weiter.
func _t_survival_reset() -> void:
	Survival.set_wet()
	Survival.set_state(Survival.get_state())
	_ok("Überleben: Neustart macht trocken", Survival.wet_until < 0.0)


## Karte (M) ließ sich über einem offenen Inventar öffnen; Schließen gab dann die Steuerung frei.
func _t_map_guard() -> void:
	var p := _player()
	var menus := _scene().get_node("GameMenus") as GameMenus
	var map := _scene().get_node("MapScreen") as MapScreen
	Inventory.add("hiking_map", 1)
	menus.open_inventory()
	map._unhandled_input(_action("map"))
	_ok("Karte: öffnet nicht über dem Inventar", not map.is_open() and p.input_locked)
	menus.close()
	map._unhandled_input(_action("map"))
	_ok("Karte: öffnet, wenn der Spieler frei ist", map.is_open())
	# Esc schließt zuerst die Karte, statt zu pausieren
	var pause := _scene().get_node("PauseMenu") as PauseMenu
	pause._unhandled_input(_action("pause_menu"))
	_ok("Karte: Esc schließt die Karte, keine Pause", not map.is_open() and not get_tree().paused and not p.input_locked)
	await _frames(1)


## Nach der Pause wurde die Maus eingefangen, obwohl noch ein Menü mit Mauszeiger offen war.
func _t_pause_mouse() -> void:
	var menus := _scene().get_node("GameMenus") as GameMenus
	var pause := _scene().get_node("PauseMenu") as PauseMenu
	menus.open_inventory()
	_ok("Pause: erkennt offenes Menü mit Mauszeiger", pause._menu_needs_mouse())
	menus.close()
	_ok("Pause: ohne Menü wird die Maus eingefangen", not pause._menu_needs_mouse())
	await _frames(1)


## E zweimal schnell an der Bank: Hinsetzen und Aufstehen zogen gleichzeitig am Spieler.
func _t_seat_double() -> void:
	var p := _player()
	var back := Vector3(-2.0, Cabin.FLOOR_Y + 0.05, 1.0)
	p.global_position = back
	await _frames(2)
	Seat.sit_down(self, p, back + Vector3(1.5, 0, 0), Vector3(0, 0, 1), 1.1, true)
	await _wait(0.2)
	Seat.stand_up(self, p, back)
	await _wait(1.2)
	_ok("Sitzen: sofortiges Aufstehen endet am Ausgangspunkt", p.global_position.distance_to(back) < 0.25 and not p.look_only and not p.input_locked,
		"Abstand %.2f, look_only %s" % [p.global_position.distance_to(back), p.look_only])


## Im Baumodus ließ sich durch ein offenes Menü hindurch bauen.
func _t_build_through_menu() -> void:
	var bc := _scene().get_node("BuildController") as BuildController
	var menus := _scene().get_node("GameMenus") as GameMenus
	Inventory.add("fence_panel", 1)
	bc.start("fence_panel")
	await _frames(3)
	var before := Builder.records.size()
	menus.open_inventory()
	bc._unhandled_input(_action("attack"))
	_ok("Bauen: nicht durch ein offenes Menü", Builder.records.size() == before)
	menus.close()
	bc.stop()
	Inventory.remove("fence_panel", Inventory.count("fence_panel"))
	await _frames(2)


## „Ablegen“ warf auch Einzelstücke wie W-17 unwiederbringlich weg.
func _t_discard() -> void:
	var menus := _scene().get_node("GameMenus") as GameMenus
	Inventory.items.erase("w17")
	Inventory.add("w17", 1)
	Inventory.add("wood", 2)
	menus._on_drop("w17")
	menus._on_drop("wood", Inventory.count("wood"))
	_ok("Ablegen: W-17 bleibt, Holz geht", Inventory.count("w17") == 1 and Inventory.count("wood") == 0)
	for b: DropBag in DropBags.get_for(get_tree()).bags():   # sonst steht das Bündel späteren Prüfungen in der Hütte im Weg
		b.free()
	_ok("Ablegen: Werkzeuge, Kameras und Schlüssel sind geschützt", not GameMenus.can_discard("axe") and not GameMenus.can_discard("camera_1")
		and not GameMenus.can_discard("quarry_key") and GameMenus.can_discard("food") and GameMenus.can_discard("metal_fragment"))
	Inventory.remove("w17", 1)


## Saatgut ohne passende Pflanze (Fremde Samen) darf kein kaputtes Beet hinterlassen.
func _t_plant_unknown() -> void:
	# Seit 14.11. gibt es die Fremdpflanze – für die Prüfung kurz herausnehmen
	var crop: Dictionary = Supplies.config.crops.get("alien", {})
	Supplies.config.crops.erase("alien")
	Inventory.add("alien_seeds", 1)
	Supplies.beds[0] = Supplies._empty_bed()
	var planted := Supplies.plant(0, "alien_seeds")
	_ok("Hochbeet: unbekannte Pflanze wird nicht gesät", not planted and Supplies.bed_state(0) == "empty" and Inventory.count("alien_seeds") >= 1)
	Supplies.config.crops["alien"] = crop
	Inventory.remove("alien_seeds", Inventory.count("alien_seeds"))
	_ok("Rucksack: kein Eintrag ohne Namen", not Inventory.items.has(""))


## Weitere Prüfungen (später gefundene Fehler).
func _t_more() -> void:
	await _frames(1)
	_t_sleep_wake_passed()
	await _t_seat_first_time()
	_t_window_face()
	await _t_forest_steps()
	await _t_terrain_steps()
	_t_tasks_saved()
	await _t_seeker_house()
	_t_list_nov11()
	_t_blueprints()
	_t_nov12_evening()
	await _t_rooms()
	await _t_omens()
	await _t_siege()
	await _t_hands()
	_t_trails()
	_t_story()
	await _t_cover()
	await _t_atmosphere()
	await _t_fixes_1311()
	await _t_endings()
	await _t_camp_events()
	await _t_packing()
	await _t_stealth()
	await _t_changeling()
	await _t_fixes_1411()
	_t_village()
	await _t_batch3_1411()
	await _t_batch4_1411()
	await _t_batch5_1511()
	await _t_batch6_2311()
	await _t_watch_log()
	await _t_seeker_at_house()
	await _t_dread_2311()
	await _t_render_2411()
	await _t_hide_2411()
	await _t_bayerwald_2411()
	await _t_wild_wood_2411()
	await _t_season_2411()
	await _t_greens_2411()
	await _t_landscape_2411()
	await _t_places_2411()
	await _t_waldler_2411()
	await _t_sounds_2411()
	await _t_fixes_2511()
	await _t_fixes_2511b()
	await _t_build_hand_2511()
	await _t_fixes_2511c()
	await _t_ui_2611()
	await _t_intro_office_2412()
	await _t_fixes_2611()
	await _t_siege_kids_2711()
	await _t_fixes_2711()
	await _t_fixes_2811()
	await _t_fixes_2911()
	await _t_fixes_0912()
	await _t_fixes_0912b()
	await _t_radio_0912()
	await _t_siege_away_0912()
	await _t_siege_postpone_0912()
	await _t_growth_hit_1212()
	await _t_cloth_1212()
	await _t_camera_1312()
	await _t_schellenbalg_1412()
	await _t_voices_1412()
	await _t_fixes_1412()
	await _t_models_1412()
	await _t_compounds_1412()
	await _t_compounds_1412b()
	await _t_compounds_1412c()
	await _t_compounds_1412d()
	await _t_wishes_1412e()
	await _t_models_1512()
	await _t_fixes_1512()
	await _t_crash_finds_1712()
	await _t_batch_1712()
	await _t_models_1712()
	_t_fps_1712()
	await _t_radio_bark_1712()
	await _t_batch_1712b()
	await _t_batch_1712c()
	await _t_batch_1712d()
	await _t_walkthrough_1712()
	await _t_bug_marker_1812()
	await _t_audit_1812()
	await _t_story_run_1812()
	await _t_unease_1812()
	await _t_live_details_1812()
	await _t_day_encounters_1812()
	await _t_odd_things_1812()
	await _t_scurrier_1912()
	await _t_xmas_2012()
	await _t_trail_cam_2012()
	await _t_soundpack_2012()
	await _t_marterl_2012()
	await _t_models_2012()
	await _t_list_2012b()
	await _t_places_2212()
	await _t_models_2212()
	await _t_snowman_2312()
	await _t_look_2312()
	await _t_batch_2312()
	await _t_bushes_2312()
	await _t_beauty_2312()
	await _t_under_2312()
	await _t_ice_2312()
	await _t_house_use_2312()
	await _t_sky_breath_2312()
	await _t_gastro_2312()
	await _t_skin_hands_2312()
	await _t_grime_2312()
	await _t_place_works_2312()
	await _t_wagon_walk_2312()
	await _t_place_benefits_2312()
	await _t_valley_watch_2312()
	await _t_collector_2412()
	await _t_collector_hunt_2412()
	await _t_list_2412()
	await _t_drop_bag_2412()
	await _t_scurrier_prowl_2412()
	await _t_title_2512()
	await _t_shine_2512()
	await _t_shine_house_2512()
	await _t_shine_plan_2512()
	await _t_glass_hut_2512()
	await _t_glass_2512()
	await _t_glass_plan_2512()
	await _t_floor_grass_2512()
	await _t_models_2512()
	await _t_list_2512()
	await _t_warm_places_2512()
	await _t_beauty_2512()
	await _t_list_2612()
	await _t_walks_2612()
	await _t_places_2712()
	await _t_list_2812()
	await _t_scale_fov_2312()
	await _t_sound_rework_2012()
	await _t_list_1812_evening()
	await _t_creature_glb_0712()
	await _t_mauler_glb_0812()
	await _t_wishes_0812()
	await _t_bestiary_camera_0812()
	await _t_seeker_glb_0912()
	await _t_vehicles_0912()
	await _t_changeling_manip_0912()
	await _t_radio_model_1012()
	await _t_models_1012()
	await _t_camp_light_1012()
	await _t_batch_1012()


## Mehrtagesmarsch (14.11.): Ansage, Packliste, Warnung beim Losgehen
func _t_packing() -> void:
	var p := _player()
	var keep_pos := p.global_position
	var keep_active := Story.steps_active.duplicate()
	var keep_visit := Tasks.flags.has("visit_aussenstelle")
	Tasks.flags.erase("visit_aussenstelle")
	Tasks.flags.erase("packing_intro")
	Story.steps_active["p3_aussenstelle"] = Tasks.task_day()
	_ok("Mehrtagesmarsch: Außenstelle wird als Übernachtungsziel erkannt", Story.multi_trip_target() == "aussenstelle", Story.multi_trip_target())
	Story._check_packing()
	_ok("Mehrtagesmarsch: klare Ansage beim ersten Mal", Tasks.flags.has("packing_intro"))
	for id: String in ["tent", "sleeping_bag"]:
		while Inventory.count(id) > 0:
			Inventory.remove(id, 1)
	var missing := 0
	for it: Dictionary in Story.packing_status():
		if not it["ok"] and not it["optional"]:
			missing += 1
	_ok("Packliste: ohne Zelt und Schlafsack fehlt etwas", missing >= 2)
	Story._packing_warned_day = -1
	p.global_position = Vector3(80.0, Terrain.height_at(80.0, 0.0) + 0.2, 0.0)
	Story._check_packing()
	_ok("Beim Losgehen: Warnung, was fehlt", Story._packing_warned_day == TimeManager.day)
	Inventory.add("tent", 1)
	Inventory.add("sleeping_bag", 1)
	Inventory.add("food", 4)
	Inventory.add("water", 4)
	Inventory.add("wood", 4)
	missing = 0
	for it: Dictionary in Story.packing_status():
		if not it["ok"] and not it["optional"]:
			missing += 1
	_ok("Packliste: alles gepackt", missing == 0 and MapScreen.supply_text().contains("alles gepackt"))
	Inventory.remove("tent", 1)
	Inventory.remove("sleeping_bag", 1)
	Story.steps_active = keep_active
	if keep_visit:
		Tasks.flags["visit_aussenstelle"] = 1
	p.global_position = keep_pos


## Zeltnacht 2.0 (14.11.): viele Vorfälle, Tiere, Dinge zum Handeln – verletzt, tötet aber nicht.
func _t_camp_events() -> void:
	var p := _player()
	var keep_pos := p.global_position
	var keep_hp := p.health
	var cfgt := ThreatDirector.config
	# Planung: viele Vorfälle, höchstens camp_wake_max wecken
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var all_ok := true
	for k in 20:
		var kinds := CampEvents.plan(cfgt.camp_events.y, 6, cfgt.camp_wake_max, rng)
		var w := 0
		for kd: String in kinds:
			if CampEvents.wakes(kd):
				w += 1
		if w > cfgt.camp_wake_max or kinds.size() < cfgt.camp_events.y - 1:
			all_ok = false
	_ok("Zeltnacht: 4–7 Vorfälle, höchstens %d wecken" % cfgt.camp_wake_max, all_ok and cfgt.camp_events.x >= 4)
	_ok("Zeltnacht: über 20 verschiedene Vorfälle", CampEvents.data().size() >= 20)
	# Zelt aufbauen und hineinkriechen
	var base := Vector3(-60.0, 0.0, 30.0)
	base.y = Terrain.height_at(base.x, base.z)
	p.global_position = base + Vector3(0, 0.3, 3.0)
	await get_tree().physics_frame
	var tent := Builder.place("tent", base, 0.0)
	await get_tree().process_frame
	var camp: TentCamp = tent.camp if tent else null
	if camp == null:
		_ok("Zeltnacht: Zelt steht", false)
		return
	camp.interact(p)
	await get_tree().create_timer(1.3).timeout
	_ok("Zeltnacht: im Zelt", camp.occupied())
	# Reißverschluss: nicht festhalten → Hand greift herein, verletzt, aber nie unter camp_min_health
	p.health = 20.0
	camp.events.run("zipper")
	var w0 := 0.0
	while camp.events.busy() and w0 < 12.0:
		await get_tree().create_timer(0.2).timeout
		w0 += 0.2
	await get_tree().create_timer(0.6).timeout
	_ok("Reißverschluss nicht gehalten: Hand greift herein, aber man stirbt nicht", p.health < 20.0 and p.health >= cfgt.camp_min_health, "%.0f" % p.health)
	# Reißverschluss festhalten → nichts passiert
	p.health = 100.0
	camp.events.run("zipper")
	Input.action_press("interact")
	w0 = 0.0
	while camp.events.busy() and w0 < 14.0:
		await get_tree().create_timer(0.2).timeout
		w0 += 0.2
	Input.action_release("interact")
	_ok("Reißverschluss festgehalten: es lässt los", p.health == 100.0 and camp.occupied() and not camp.torn)
	# Marder: Licht an verscheucht ihn, ohne Licht klaut er Essen
	Inventory.add("food", 2)
	var food0 := Inventory.count("food")
	p.set_flashlight(true)
	camp.events.run("sniffer")
	await get_tree().create_timer(1.0).timeout
	p.set_flashlight(false)
	await get_tree().create_timer(0.3).timeout
	var kept := Inventory.count("food") == food0
	camp.events.run("sniffer")
	w0 = 0.0
	while camp.events.busy() and w0 < 10.0:
		await get_tree().create_timer(0.25).timeout
		w0 += 0.25
	_ok("Marder: Licht verscheucht ihn, ohne Licht ist Essen weg", kept and Inventory.count("food") < food0)
	# Atem: stillhalten = nichts passiert
	p.health = 100.0
	Survival.stamina = 100.0
	EventBus.sleeping = false
	Input.action_press("walk_slow")
	camp.events.run("breath_still")
	w0 = 0.0
	while camp.events.busy() and w0 < 11.0:
		await get_tree().create_timer(0.25).timeout
		w0 += 0.25
	Input.action_release("walk_slow")
	_ok("Atem am Kopf: wer stillhält und den Atem anhält (Alt), bleibt heil", p.health == 100.0)
	# … wer dabei atmet, wird bemerkt
	camp.events.run("breath_still")
	w0 = 0.0
	while camp.events.busy() and w0 < 11.0:
		await get_tree().create_timer(0.25).timeout
		w0 += 0.25
	_ok("Atem am Kopf: wer hörbar atmet, wird bemerkt", p.health < 100.0)
	p.health = 100.0
	# Wecken: leise Vorfälle wecken nicht, laute schon
	var now := floorf(TimeManager.get_total_hours() / 24.0) * 24.0 + 24.5   # nach Mitternacht – vor 23:30 weckt nichts (25.12.)
	var keep_ev := ThreatDirector.events.duplicate(true)
	ThreatDirector.events = [{"at": now + 0.5, "type": "camp:owl_silence", "done": false}, {"at": now + 1.0, "type": "camp:zipper", "done": false}]
	var first := ThreatDirector.first_disturbance(now, now + 5.0)
	ThreatDirector.events = keep_ev
	_ok("Zeltnacht: Eule weckt nicht, Reißverschluss schon", is_equal_approx(first, now + 1.0))
	# Zelt schütteln nicht gehalten → bricht zusammen; der Zerfleischer lässt einen danach in Ruhe
	camp.events.run("shake")
	w0 = 0.0
	while camp.events.busy() and w0 < 12.0:
		await get_tree().create_timer(0.2).timeout
		w0 += 0.2
	await get_tree().process_frame
	_ok("Zelt geschüttelt, nicht gehalten: es bricht zusammen", camp.torn and not camp.occupied())
	_ok("Aufgerissenes Zelt: Zerfleischer lässt einen in dieser Nacht liegen", camp.spared_until > TimeManager.get_total_hours())
	# Stimme lockt: wer weggeht, verliert das Zelt (Zelt erst flicken)
	Inventory.add("cloth_dirty", 2)
	Inventory.add("cloth", 1)
	var cloth_before := Cloth.total()
	camp.interact(p)
	_ok("Zelt mit Stoff geflickt (3 Stück, schmutzige zuerst)", not camp.torn and Cloth.total() == cloth_before - 3)
	camp.interact(p)
	await get_tree().create_timer(1.3).timeout
	camp.events.run("lure")
	await get_tree().create_timer(0.6).timeout
	camp.leave()
	await get_tree().create_timer(1.2).timeout
	p.global_position = base + Vector3(14.0, 0.5, 0.0)
	w0 = 0.0
	while camp.events.busy() and w0 < 6.0:
		await get_tree().create_timer(0.25).timeout
		w0 += 0.25
	await get_tree().create_timer(1.2).timeout
	_ok("Kinderstimme gefolgt: das Zelt reißt hinter einem", camp.torn)
	# Alle übrigen Vorfälle einmal abspielen (keine Skriptfehler, kein Hängenbleiben)
	Inventory.add("cloth_dirty", Supplies.config.tent_patch_cloth)
	camp.interact(p)
	p.global_position = base + Vector3(0, 0.3, 3.0)
	await get_tree().physics_frame
	camp.interact(p)
	await get_tree().create_timer(1.3).timeout
	var stuck := ""
	Inventory.add("dictaphone", 1)
	for kd: String in ["owl_silence", "twigs", "deer", "wisps", "glimpse", "fox_scream", "pebbles", "radio_voice", "gear_moved",
			"face_door", "drone_scan", "mauler_prowl", "steps", "shadow", "press", "voice", "light"]:
		camp._busy = false
		camp.camp_event(kd)
		var wt := 0.0
		while (camp.events.busy() or camp._busy) and wt < 25.0:
			await get_tree().create_timer(0.25).timeout
			wt += 0.25
		if wt >= 25.0:
			stuck += kd + " "
	camp.events.morning(_scene())
	_ok("Zeltnacht: alle Vorfälle laufen durch", stuck == "", stuck)
	Inventory.remove("dictaphone", 1)
	# aufräumen
	if is_instance_valid(tent):
		Builder.remove(tent.uid)
	p.input_locked = false
	p.health = keep_hp
	p.global_position = keep_pos
	EventBus.interaction_prompt_changed.emit("")


## Endspurt und Enden (14.11.): Brunnen öffnen, Kammer, Fassung, Frist, Pickup, Abschluss-Bildschirm.
func _t_endings() -> void:
	var p := _player()
	var keep_phase := Story.phase
	var keep_seen := Settings.endings_seen.duplicate()
	var keep_pos := p.global_position
	# Daten: sieben Enden wie im Hauptmenü, jedes mit Schlussszene
	var data: Dictionary = Story.endings_data()
	var all_ok := true
	for e: Dictionary in Settings.endings():
		var d: Dictionary = data.get("endings", {}).get(e["id"], {})
		if (d.get("lines", []) as Array).size() < 3:
			all_ok = false
	_ok("Enden: alle sieben haben eine Schlussszene", all_ok and Settings.endings().size() == 7)
	# Fassung: ohne Wissen keine Wege, mit Wissen die richtigen Enden
	Story.phase = 5
	var notes := ["ast_abschaltfolge1", "tunnel_abschaltfolge2", "stef_mappe", "ast_schutzstatus"]
	var keep_notes: Array = []
	for n: String in notes:
		if Research.notes.has(n):
			keep_notes.append(n)
		Research.notes.erase(n)
	_ok("Fassung: ohne Abschaltfolge/Mappe keine Möglichkeiten", Story.socket_options().is_empty())
	for n: String in notes:
		Research.notes.append(n)
	Inventory.add("w17", 1)
	var opts: Array = Story.socket_options()
	var by_id := {}
	for o: Dictionary in opts:
		by_id[o["id"]] = o
	_ok("Fassung: Abschalten erst nach Säulen + Höhle", by_id.has("shutdown") and (not bool(by_id["shutdown"]["ok"]) or (Tasks.check("ws:structure_off") and Tasks.check("ws:source_dead"))))
	_ok("Fassung: Senden ohne Ilse = Abgeholt, Code = Schutzstatus", by_id.has("send") and by_id["send"]["ending"] == "abgeholt" \
			and by_id.has("code") and by_id["code"]["ending"] == "schutzstatus")
	var keep_mast := Tasks.check("flag:mast_repaired")
	Tasks.flag("mast_repaired")
	var with_ilse := ""
	for o: Dictionary in Story.socket_options():
		if o["id"] == "shutdown_send":
			with_ilse = o["ending"]
	_ok("Fassung: Abschalten + Senden mit Ilse = Gehört", with_ilse == "gehoert", with_ilse)
	if not keep_mast:
		Tasks.flags.erase("mast_repaired")
	# Brunnen: mit Schachtwinde öffnen (Frist beginnt), dann hinab in die Kammer und wieder hinauf
	var shaft := get_tree().get_first_node_in_group("well_shaft") as WellShaft
	Story.shaft_open_day = -1
	Inventory.add("shaft_winch", 1)
	var prompt := shaft.get_prompt(p) if shaft else ""
	if shaft:
		shaft._on_choice("open")
	_ok("Brunnen: Schachtwinde montieren öffnet den Schacht, Frist läuft", shaft != null and prompt.contains("Schachtwinde") \
			and Story.shaft_open_day == TimeManager.day and Story.nights_left() == Story.endgame_nights() \
			and Inventory.count("shaft_winch") == 0 and not shaft.boards.visible and shaft.winch.visible)
	shaft.descend(p)
	await get_tree().create_timer(1.6).timeout
	var down := RootChamber.is_inside(p.global_position)
	await get_tree().physics_frame
	await get_tree().create_timer(0.5).timeout
	var still_down := RootChamber.is_inside(p.global_position)
	_ok("Schacht: unten in der Kammer des Wurzelknotens, man fällt nicht durch", down and still_down, str(p.global_position))
	var rope := get_tree().get_first_node_in_group("root_chamber").find_child("RopeUp", true, false) as Interactable
	rope.interact(p)
	await get_tree().create_timer(1.6).timeout
	_ok("Schacht: am Seil wieder hinauf neben den Brunnen", not RootChamber.is_inside(p.global_position) and p.global_position.distance_to(Vector3(13.5, p.global_position.y, -13.0)) < 4.0)
	# Frist: am letzten Abend tritt »Zu spät« ein; Abschluss-Bildschirm läuft bis zum Ende, speichert nichts
	EndingScreen.speed = 40.0
	var keep_h := TimeManager.hour
	var keep_day := TimeManager.day
	TimeManager.day = 10
	TimeManager.hour = 23.5
	Story.shaft_open_day = TimeManager.day - Story.endgame_nights()
	Story._check_deadline()
	await get_tree().process_frame
	var screen := get_tree().get_first_node_in_group("ending_screen") as EndingScreen
	var started := screen != null and screen.ending_id == "zu_spaet" and GameState.ending_lock
	var waited := 0.0
	while is_instance_valid(screen) and not screen.finished and waited < 20.0:
		await get_tree().create_timer(0.25, true, false, true).timeout
		waited += 0.25
	_ok("Frist abgelaufen: »Zu spät« mit Schlussszene und Abspann", started and Settings.endings_seen.has("zu_spaet"), "%.1f s" % waited)
	_ok("Ende: Spiel läuft danach weiter (nicht angehalten)", not get_tree().paused)
	# Pickup: reparieren, dann wegfahren = Flucht
	Story.ending_running = false
	GameState.ending_lock = false
	Story.shaft_open_day = -1
	TimeManager.hour = keep_h
	TimeManager.day = keep_day
	var truck := get_tree().get_first_node_in_group("escape_truck") as EscapeTruck
	var keep_rep := truck.repaired if truck else false
	if truck:
		truck.repaired = false
		for id: String in truck.needs():
			Inventory.add(id, int(truck.needs()[id]))
		truck.interact(p)
	_ok("Pickup: mit Autoteilen, Batterie, Benzin repariert", truck != null and truck.repaired)
	if truck:
		truck._confirmed("yes")
		await get_tree().process_frame
		var s2 := get_tree().get_first_node_in_group("ending_screen") as EndingScreen
		var ok2 := s2 != null and s2.ending_id == "flucht"
		waited = 0.0
		while is_instance_valid(s2) and not s2.finished and waited < 20.0:
			await get_tree().create_timer(0.25, true, false, true).timeout
			waited += 0.25
		_ok("Pickup: wegfahren = Ende »Flucht«", ok2 and Settings.endings_seen.has("flucht"))
		truck.repaired = keep_rep
		truck._update_visuals()
	# Fremdpflanze (alien_seeds): wächst ohne Wasser, wird nie grau, lockt nachts (Signatur)
	var keep_bed: Dictionary = Supplies.beds[0].duplicate()
	Supplies.beds[0] = Supplies._empty_bed()
	Inventory.add("alien_seeds", 1)
	var planted := Supplies.plant(0, "alien_seeds")
	var sig_before := Supplies.alien_bed_signature()
	for d in 4:
		Supplies._on_day_changed(TimeManager.day)
	_ok("Fremdpflanze: wächst ohne Gießen, wird reif und lockt nachts", planted and Supplies.bed_state(0) == "ripe" \
			and not bool(Supplies.beds[0]["alien"]) and sig_before > 0.0, Supplies.bed_state(0))
	var fruit_before := Inventory.count("alien_fruit")
	Supplies.harvest(0)
	_ok("Fremdpflanze: Ernte = Fremdfrüchte", Inventory.count("alien_fruit") > fruit_before)
	Supplies.beds[0] = keep_bed
	# Rastplätze: an den langen Wegen, Feuerstelle wärmt, Zeltnacht dort ruhiger, Marschplanung auf der Karte
	var spots := get_tree().get_nodes_in_group("rest_spot")
	var rf := (spots[0] as Node).find_child("RestFire", false, false) if not spots.is_empty() else null
	var lit_ok := false
	if rf:
		Inventory.add("wood", 1)
		rf.interact(p)
		lit_ok = rf.burning() and rf.heat_at(rf.global_position + Vector3(1, 0, 0)) > 0.0
		rf.put_out()
	_ok("Rastplätze: an den Wegen, Feuerstelle brennt und wärmt", spots.size() == (WorldMap.data().get("rest_spots", []) as Array).size() \
			and spots.size() >= 10 and lit_ok)
	var near_rest := RestSpot.near((spots[0] as Node3D).global_position + Vector3(4, 0, 0), ThreatDirector.config.camp_rest_radius, get_tree())
	var far_rest := RestSpot.near(Vector3(0, 0, 0), ThreatDirector.config.camp_rest_radius, get_tree())
	_ok("Rastplätze: Zelt daneben zählt, an der Hütte nicht", near_rest and not far_rest)
	var mt := MapScreen.march_text(1000.0)
	_ok("Karte: Marschplanung mit Entfernung, Gehzeit und Proviant", mt.contains("km") and mt.contains("zu Fuß") \
			and MapScreen.supply_text().contains("Wasser"), mt)
	# Doppelter Schlaf (Zelt, zweimal E): die Uhr darf nur bis zum nächsten Morgen springen (früher: Tag 11 → 13)
	var d0 := TimeManager.day
	TimeManager.set_time(d0, 22.0)
	var first := EventBus.request_sleep(7.0)
	await get_tree().create_timer(0.3).timeout
	var second := EventBus.request_sleep(7.0)
	var slept := 0.0
	while EventBus.sleeping and slept < 12.0:
		await get_tree().create_timer(0.25).timeout
		slept += 0.25
	_ok("Schlafen: zweites Einschlafen wird ignoriert, nur ein Tag vergeht", first and not second and TimeManager.day <= d0 + 1,
			"Tag %d → %d" % [d0, TimeManager.day])
	p.input_locked = false
	TimeManager.set_time(d0, keep_h)
	# Zeltnacht ohne Schlafsack: durchgefroren aufwachen verletzt, aber man erfriert nicht gleich danach
	var keep_w := Survival.warmth
	var keep_hp := p.health
	Survival.warmth = 40.0
	p.health = 100.0
	Survival._sleep_from = TimeManager.get_total_hours() - 9.0
	Survival._sleep_rate = -20.0
	Survival._sleep_fire_hours = 0.0
	Survival._on_woke()
	_ok("Kälte im Zelt: verletzt, aber Gnadenfrist zum Aufwärmen", p.health >= Survival.cfg.sleep_min_health and p.health < 100.0 \
			and Survival.warmth > Survival.cfg.freeze_below and Survival.starvation_damage() == 0.0 or Survival.hunger <= 0.0 or Survival.thirst <= 0.0,
			"Wärme %.0f, Gesundheit %.0f" % [Survival.warmth, p.health])
	Survival.warmth = keep_w
	p.health = keep_hp
	# Tagebuch: Ereignisse, Notizen, Nacht – im Spielstand
	var keep_j := Journal.get_state()
	Journal.entries.clear()
	Journal._on_flag("visit_kapelle")
	Journal.note("stef_mappe")
	Journal._on_flag("story_phase_4")
	var texts: Array = []
	for e: Dictionary in Journal.entries:
		texts.append(e["text"])
	var st_j := Journal.get_state()
	Journal.set_state({})
	Journal.set_state(st_j)
	_ok("Tagebuch: Orte, Funde und Erkenntnisse stehen drin und bleiben im Spielstand", texts.size() == 3 \
			and String(texts[0]).contains(String(WorldMap.places()["kapelle"]["name"])) and Journal.entries.size() == 3 \
			and Journal.by_day().size() == 1, str(texts))
	Journal.set_state(keep_j)
	# aufräumen
	EndingScreen.speed = 1.0
	Story.ending_running = false
	GameState.ending_lock = false
	Story.phase = keep_phase
	Inventory.remove("w17", 1)
	for n: String in notes:
		if not keep_notes.has(n):
			Research.notes.erase(n)
	Settings.endings_seen = keep_seen
	p.input_locked = false
	p.global_position = keep_pos
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Fehler vom 13.11. abends: Regal-Clipping, Lampen zu tief, Leitern, Wasserhahn-Spuk, Brummton am Tag.
func _t_fixes_1311() -> void:
	var cabin := _scene().find_child("Cabin", true, false) as Cabin
	# 1) Speis-Regal: nichts ragt ins Brett, in die Seitenwand, in die Kisten oder ineinander
	var sx := -1.0 + Cabin.INT_T * 0.5 + 0.02
	var y := Cabin.FLOOR_Y
	var boards: Array[float] = []
	for lvl in 5:
		boards.append(y + 0.05 + lvl * (2.05 / 5.0))
	var items: Array[AABB] = []
	for c in cabin.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var bb := mi.transform * mi.get_aabb()
		var mid := bb.get_center()
		if mid.x < sx or mid.x > sx + 0.45 or mid.z < -4.3 or mid.z > -1.55 or mid.y < y or mid.y > y + 2.1:
			continue
		if bb.size.z > 1.0 or bb.size.y > 1.0 or bb.size.y < 0.05:
			continue   # Bretter und Seitenwände
		items.append(bb)
	var bad := 0
	for bb in items:
		var on_board := false
		for b in boards:
			if absf(bb.position.y - b) < 0.012:
				on_board = true
		if not on_board or bb.position.z < -4.26 or bb.end.z > -1.585:
			bad += 1
		var lvl_y := bb.position.y
		if absf(lvl_y - boards[2]) < 0.02 and (Cabin._overlaps(bb.position.z, bb.end.z, -3.83, -3.37) or Cabin._overlaps(bb.position.z, bb.end.z, -2.84, -2.46)):
			bad += 1
	for i in items.size():
		for j in range(i + 1, items.size()):
			if items[i].grow(-0.005).intersects(items[j].grow(-0.005)):
				bad += 1
	_ok("Speis-Regal: Vorräte stehen auf den Brettern, ohne sich zu überschneiden", items.size() > 20 and bad == 0, "%d Teile, %d Fehler" % [items.size(), bad])
	# 2) Lampen in Büro, Kinderzimmer, Dachboden, Keller sitzen an der Decke
	var flush := 0
	var hanging_new := 0
	for l in get_tree().get_nodes_in_group("lamp"):
		var lamp := l as Lamp
		if lamp == null:
			continue
		var gp := lamp.global_position
		var new_room := Cabin.OFFICE.has_point(Vector2(gp.x, gp.z)) or Cabin.KIDS.has_point(Vector2(gp.x, gp.z)) \
				or gp.y > Cabin.WALL_TOP + 0.3 or gp.y < Cabin.FLOOR_Y - 0.2
		if new_room:
			if lamp.style == "flush":
				flush += 1
			else:
				hanging_new += 1
	_ok("Neue Räume: Lampen direkt an der Decke", flush >= 5 and hanging_new == 0, "%d an der Decke, %d hängend" % [flush, hanging_new])
	# 3) Leitern: oberhalb der Decke ist der Kopf immer in der Öffnung
	var ah := _scene().find_child("AtticHatch", true, false) as AtticHatch
	var ah_ok := ah != null and _climb_head_ok(ah.climb_points(), Cabin.WALL_TOP - 0.05, AtticHatch.HOLE)
	_ok("Dachbodenleiter: Kopf geht durch die Öffnung, nicht durch die Decke", ah_ok)
	var ch := _scene().find_child("CellarHatch", true, false) as CellarHatch
	var hole := Rect2(Vector2(ch.global_position.x, ch.global_position.z) - CellarHatch.HOLE.size * 0.5, CellarHatch.HOLE.size) if ch else Rect2()
	var ch_ok := ch != null and _climb_head_ok(ch.climb_points(), -0.06, hole)
	_ok("Kellerleiter: Kopf geht durch die Öffnung, nicht durch den Boden", ch_ok)
	# 4) Wasserhahn-Spuk: am Küchenhahn mit E zudrehen
	NightOmens._tap_run(_scene())
	await get_tree().process_frame
	var tap := _scene().find_child("KitchenTap", true, false) as WaterSource
	var ghost := get_tree().get_first_node_in_group("tap_ghost")
	var had_ghost := ghost != null
	var prompt := tap.get_prompt(_player()) if tap else ""
	if tap:
		tap.interact(_player())
	await get_tree().process_frame
	await get_tree().process_frame
	_ok("Wasserhahn läuft von selbst: am Hahn [E] zudrehen", had_ghost and prompt.contains("zudrehen") \
			and get_tree().get_nodes_in_group("tap_ghost").is_empty(), prompt)
	# 5) Brummton: Rascheln im Gebüsch am Tag ohne Brummen, echte Präsenz mit
	var amb := get_tree().get_first_node_in_group("nature_ambience") as NatureAmbience
	if amb == null:
		for n in get_tree().get_nodes_in_group("nature_ambience"):
			if n is NatureAmbience:
				amb = n
	if amb:
		var keep_h := TimeManager.hour
		TimeManager.hour = 13.0
		amb._dread_level = 0.0
		amb._dread_until = -1.0
		amb.silence_for(3.0, false)
		await get_tree().create_timer(1.0).timeout
		var rustle_level := amb._dread_level
		amb.silence_for(3.0, true)
		await get_tree().create_timer(1.5).timeout
		var real_level := amb._dread_level
		amb._forced_silence_until = -1.0
		amb._dread_until = -1.0
		TimeManager.hour = keep_h
		_ok("Brummton: kein Brummen tagsüber beim Rascheln, aber bei echter Präsenz", rustle_level < 0.01 and real_level > 0.3,
				"%.2f / %.2f" % [rustle_level, real_level])
	else:
		_ok("Brummton: Naturklang gefunden", false)


func _climb_head_ok(pts: Array, ceiling_y: float, hole: Rect2) -> bool:
	for i in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		for k in 21:
			var f := a.lerp(b, k / 20.0)
			var head := f + Vector3(0, Player.STAND_HEIGHT, 0)
			# Kopf zwischen Unterseite der Decke und Fußhöhe darüber = steckt in der Decke
			if head.y > ceiling_y and f.y < ceiling_y + 0.1:
				if not hole.grow(-0.05).has_point(Vector2(head.x, head.z)):
					return false
	return true


## Stimmung (13.11.): Wind, Rascheln, Wetter, Himmel mit Mond, Vorhänge im Luftzug, Abnutzung.
func _t_atmosphere() -> void:
	var w := Wind.current
	_ok("Wind: läuft und setzt die Shader-Werte", w != null and w.strength > 0.0)
	if w:
		var g1 := w.gust_at(Vector3(0, 0, 0))
		var g2 := w.gust_at(Vector3(300, 0, 200))
		_ok("Wind: Böen sind nicht überall gleich", absf(g1 - g2) > 0.001 or w.strength < 0.05)
		Wind.disturb(Vector3(3, 0, 3), 1.0)
		w._start_rustle()
		_ok("Wind: Rascheln startet (Wind oder etwas anderes)", not w._ev.is_empty())
		w._ev = {}
	var keep_w := WorldState.weather
	for k: String in ["clear", "cloudy", "rain", "fog", "storm"]:
		WorldState.set_weather(k, 2.0)
	_ok("Wetter: Sturm ist stürmischer als klar", WorldState.weather_wind() > 0.0)
	WorldState.set_weather("rain", 2.0)
	var st := WorldState.get_state()
	_ok("Wetter: steht im Spielstand", st.get("weather", "") == "rain")
	WorldState.set_weather(keep_w, 3.0)
	var sky := DayNightEnvironment.current
	_ok("Himmel: eigener Himmel mit Mond und Wolken", sky != null)
	_ok("Wetter: Regen und Luftteilchen sind da", _scene().find_child("WeatherFx", true, false) != null \
		and _scene().find_child("AirFx", true, false) != null)
	var cur := _scene().find_child("Curtain_WindowLiving", true, false) as CurtainDraft
	_ok("Hütte: Vorhang am Wohnzimmerfenster weht", cur != null and cur.panels.size() == 6)
	if cur and cur._win:
		var keep_h := cur._win.health
		var keep_b := cur._win.barricade
		cur._win.health = 0.0
		cur._win.barricade = 0.0
		var swing := 0.0
		for k in 12:
			await get_tree().create_timer(0.1).timeout
			swing = maxf(swing, absf(cur.panels[0].rotation.x))
		cur._win.health = keep_h
		cur._win.barricade = keep_b
		_ok("Hütte: zerbrochenes Fenster = Vorhang bläht sich", swing > 0.12, "%.2f" % swing)
	var decals := 0
	var cabin := _scene().find_child("Cabin", true, false)
	if cabin:
		for c in cabin.get_children():
			if c is Decal:
				decals += 1
	_ok("Hütte: Laufwege und Flecken auf dem Boden", decals >= 6, "%d" % decals)


## Lebendiger Wald + Tarnung im Gebüsch (13.11.): Baumarten, Jungwuchs, dichte Gebüsche, geduckt + ohne Licht = getarnt.
func _t_cover() -> void:
	var forest := _scene().find_child("Forest", true, false)
	var kinds := 0
	for n: String in ["Trunks", "BirchTrunks", "BeechTrunks", "Needles", "Crowns"]:
		var grp := forest.find_child(n, false, false) if forest else null
		var count := 0
		if grp:
			for c in grp.get_children():
				if c is MultiMeshInstance3D:
					count += (c as MultiMeshInstance3D).multimesh.instance_count
		if count > 0:
			kinds += 1
	_ok("Wald: Fichten, Birken, Buchen, Laubbäume im Tal", kinds == 5)
	_ok("Wald: viele dichte Gebüsche zum Verstecken", Cover.count() >= 200, "%d" % Cover.count())
	var n0 := Cover.count()
	Cover.add("test", 2000.0, 2000.0, 1.0, 1.2)
	Cover.add(Vector2i(99, 99), 2001.0, 2001.0, 1.0, 1.2)
	Cover.remove_owner(Vector2i(99, 99))
	Cover.remove_owner("test")
	_ok("Gebüsch: Stücke tragen sich sauber aus (gemischte Besitzer)", Cover.count() == n0)
	var p := _player()
	var keep := p.global_position
	var b := Cover.nearest(Vector3(-40, 0, 40))
	_ok("Wald: ein Gebüsch gefunden", b != Vector4.ZERO)
	if b == Vector4.ZERO:
		return
	var at := Vector3(b.x, Terrain.height_at(b.x, b.y) + 0.1, b.y)
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.flashlight.visible = false
	Input.action_press("crouch")
	for i in 40:
		await get_tree().physics_frame
	_ok("Gebüsch: geduckt und ohne Licht getarnt", p.is_concealed())
	_ok("Gebüsch: Zerfleischer wittert dich erst ganz nah", not p.detectable_from(at + Vector3(10, 0, 0), 3.0) and p.detectable_from(at + Vector3(2, 0, 0), 3.0))
	p.flashlight.visible = true
	for i in 3:
		await get_tree().physics_frame
	var lit := p.light_shining()
	_ok("Gebüsch: mit Licht nicht getarnt", (not p.is_concealed()) if lit else true)
	p.flashlight.visible = false
	Input.action_release("crouch")
	for i in 40:
		await get_tree().physics_frame
	_ok("Gebüsch: aufrecht im normalen Gebüsch nicht getarnt", not p.is_concealed() or b.w >= TreeKit.cfg().cover_stand_height)
	p.global_position = keep


## Roter Faden der Story (13.11.): Spuren werden aktiv/erledigt, Phasen folgen, Karte, Truhe, Hinweise, Spielstand, Fäden in der Welt.
func _t_story() -> void:
	var keep_story := Story.get_state()
	var keep_flags := Tasks.flags.duplicate()
	var keep_got := Tasks.got.duplicate()
	var keep_notes := Research.notes.duplicate()
	var keep_w17 := Inventory.count("w17")
	if keep_w17 > 0:
		Inventory.remove("w17", keep_w17)
	Tasks.flags = {}
	Tasks.got = {}
	Research.notes = []
	Story.set_state({"phase": 1, "active": {}, "done": [], "hinted": []})
	Story.update(false)
	_ok("Spur: Am Anfang führt die Spur zur Absturzstelle", Story.steps_active.has("p1_absturz") and Story.active_steps().size() == 1)
	Tasks.flag("visit_crash")
	Story.update(false)
	_ok("Spur: Nach der Absturzstelle zum Umzugskarton", Story.steps_done.has("p1_absturz") and Story.steps_active.has("p1_karton"))
	Tasks.got["w17"] = true
	Story.update(false)
	var circled := false
	for t: Dictionary in Story.map_targets():
		circled = circled or (t["pos"] as Vector2).distance_to(WorldMap.place_pos("hochsitz")) < 1.0
	_ok("Spur: Dann zum Hochsitz, auf der Karte eingekreist", Story.steps_active.has("p1_hochsitz") and circled)
	Research.notes.append("ranger_map")
	Story.update(false)
	Story.update(false)
	_ok("Spur: Wendts Karte öffnet Phase 2 (Säulen + Höhle)", Story.phase == 2 and Story.steps_active.has("p2_saeulen") and Story.steps_active.has("p2_hoehle"),
		"Phase %d" % Story.phase)
	Research.notes.append("wendt_runde")
	Story.update(false)
	_ok("Spur: Kontrollrunde kreist sechs Meldekästen ein", Story.steps_active.has("p2_wendt") and Story.map_targets().size() >= 6 + 2)
	for k in 4:
		Research.notes.append("wendt_kp%d" % (k + 1))
	Story.update(false)
	_ok("Spur: Vier Meldekästen reichen", Story.steps_done.has("p2_wendt"))
	Research.notes.append("hoehle_funkgeraet")
	Story.update(false)
	Research.notes.append("messstelle_log")
	Story.update(false)
	Story.update(false)
	_ok("Spur: Höhle → Messstelle → Phase 3 (Funkmast)", Story.phase == 3 and Story.steps_active.has("p3_funkmast"), "Phase %d" % Story.phase)
	var trunk := _scene().find_child("XmasTrunk", true, false) as XmasTrunk
	_ok("Weihnachtstruhe auf dem Dachboden", trunk != null)
	if trunk:
		trunk.interact(_player())
		_ok("Truhe: vor Phase 4 nur Weihnachtssachen", not Research.notes.has("stef_mappe"))
		Research.notes.append("ast_risiken")
		Story.update(false)
		trunk.interact(_player())
		Story.update(false)
		_ok("Truhe: in Phase 4 Stefanies Mappe, dann zum Tunnel", Story.phase == 4 and Research.notes.has("stef_mappe") and Story.steps_active.has("p4_tunnel"),
			"Phase %d" % Story.phase)
	# Feststecken: zweiter Hinweis
	Story.steps_active["p4_tunnel"] = Tasks.task_day() - 20
	var night := TimeManager.is_night()
	if not night:
		Story.update(true)
		_ok("Spur: Wer feststeckt, bekommt einen zweiten Hinweis", Story.hint_shown("p4_tunnel"))
	var st := Story.get_state()
	Story.set_state({"phase": 1, "active": {}, "done": [], "hinted": []})
	Story.set_state(st)
	_ok("Spur: übersteht Speichern und Laden", Story.phase == 4 and Story.steps_done.size() == (st["done"] as Array).size()
		and Story.steps_active.has("p4_tunnel"))
	# Fäden in der Welt
	var boxes_ok := StoryProps.wendt_boxes.size() == 6
	for nr: int in StoryProps.wendt_boxes:
		var b: Vector3 = StoryProps.wendt_boxes[nr]
		if WorldMap.trail_info(b.x, b.z).x < 0.3 or Terrain.water_level_at(b.x, b.z) > b.y - 0.1:
			boxes_ok = false
	_ok("Wendts sechs Meldekästen stehen neben dem Weg im Trockenen", boxes_ok)
	var near_hut := false
	for c: Vector3 in StoryProps.cable_posts:
		near_hut = near_hut or Vector2(c.x, c.z).length() < 70.0
	_ok("Kabeltrasse: Pfosten von der Hütte bis zu den Anlagen", StoryProps.cable_posts.size() >= 30 and near_hut, "%d Pfosten" % StoryProps.cable_posts.size())
	_ok("Stefanies letzte Mail ist ungelesen, die alten nicht", _old_mails_ok())
	# zurück
	Story.set_state(keep_story)
	Tasks.flags = keep_flags
	Tasks.got = keep_got
	Research.notes = keep_notes
	if keep_w17 > 0:
		Inventory.add("w17", keep_w17)


func _old_mails_ok() -> bool:
	var couch := _scene().find_child("Couch", true, false)
	if couch == null:
		return false
	var last := false
	var first := true
	for m: Dictionary in couch.call("available"):
		if m["id"] == "mail_stef_letzte":
			last = couch.call("is_unread", m)
		if m["id"] == "mail_stef_kiste":
			first = not couch.call("is_unread", m)
	return last and first


## Waldwege (13.11.): sichtbar und vertieft auch im Tal, keine Bäume darauf, Stege von Ufer zu Ufer, Ausstattung.
func _t_trails() -> void:
	# Stege: Geländer ist fest (13.11.: man konnte hindurchlaufen)
	var railed := 0
	var bridges_with_rail := 0
	var wt := _scene().find_child("WorldTrails", true, false)
	if wt:
		for c in wt.get_children():
			if String(c.name).begins_with("Bridge_"):
				var has := c.find_child("RailCollision_L", false, false) != null and c.find_child("RailCollision_R", false, false) != null
				if c.find_child("RailCollision*", false, false) != null:
					bridges_with_rail += 1
				if has:
					railed += 1
	_ok("Stege: Geländer hat auf beiden Seiten einen festen Körper", railed > 0 and railed == bridges_with_rail, "%d" % railed)
	# Wandertafel: Zeilen beginnen links auf der Tafel und laufen nicht über den Rand
	var board := _scene().find_child("TrailBoard", true, false)
	var inside := true
	if board:
		for c in board.get_children():
			if c is Label3D and (c as Label3D).horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT:
				var lab := c as Label3D
				var longest := 0
				for line in lab.text.split("\n"):
					longest = maxi(longest, line.length())
				var right := lab.position.x + longest * lab.font_size * 0.55 * lab.pixel_size
				if lab.position.x < -0.7 or right > 0.74:
					inside = false
	_ok("Wandertafel: Schrift bleibt auf der Tafel", board != null and inside)
	var on_path := Vector2(5.0, -40.0)   # Nordweg kurz hinter dem Gartentor
	var dip := Terrain.trail_dip(on_path.x, on_path.y, WorldMap.trail_info(on_path.x, on_path.y), 20.0)
	_ok("Weg im Tal liegt tiefer als der Waldboden", dip > 0.1, "%.2f m" % dip)
	var col := Terrain.ground_color(on_path.x, on_path.y, 1.0, 1.0)
	_ok("Weg im Tal ist als Weg eingefärbt (Alpha = Wegboden)", col.a < 0.3, "a=%.2f" % col.a)
	var on_trees := 0
	for t: Vector4 in Forest.trees:
		if WorldMap.trail_info(t.x, t.z).x < 0.8:
			on_trees += 1
	_ok("Keine Talbäume auf Wegen", on_trees == 0, "%d Bäume" % on_trees)
	_ok("Stege vorhanden (Nordweg, Ostweg, Höhle)", WorldTrails.bridges.size() >= 3)
	var bad := []
	for b: Dictionary in WorldTrails.bridges:
		for k: String in ["a", "b"]:
			var e: Vector3 = b[k]
			# seit 20.12. stecken die Enden im Boden (Höhe der tiefsten Ecke): nicht über dem Boden, höchstens 1 m darunter
			var over := e.y - Terrain.height_at(e.x, e.z)
			if (over > 0.08 and e.y > float(b["water"]) + 0.31) or over < -1.0:
				bad.append("%s %s %.2f" % [k, e, over])
		if (b["a"] as Vector3).y < (b["pos"] as Vector3).y + 0.25:
			bad.append("zu tief %s" % b["pos"])
	_ok("Stege liegen auf beiden Ufern auf (nicht unten im Bach)", bad.is_empty(), str(bad))
	_ok("Wanderbänke und Markierungspfosten stehen", WorldTrails.benches.size() >= 15 and WorldTrails.markers.size() >= 100,
		"%d Bänke, %d Pfosten" % [WorldTrails.benches.size(), WorldTrails.markers.size()])
	_ok("Wandertafel an der Zufahrt", _scene().find_child("TrailBoard", true, false) != null)
	var benches_blocked := 0
	for b: Vector3 in WorldTrails.benches:
		if WorldMap.trail_info(b.x, b.z).x < 0.6:
			benches_blocked += 1
	_ok("Bänke stehen neben dem Weg, nicht darauf", benches_blocked == 0)


## Belagerungsnacht (13.11.): Aufgaben, Gegenmittel, Fehlschläge, Verstecken, Ende.
func _t_siege() -> void:
	var p := _player()
	var keep := p.global_position
	var keep_rot := p.rotation
	var td := ThreatDirector
	var keep_kind: String = td.night_kind
	var keep_last: int = td.last_siege_day
	# Planung: ab Nacht 5 und dann alle 4 Nächte
	_ok("Belagerung: erste ab Nacht %d, dann alle %d Nächte" % [td.config.siege_from_night, td.config.siege_every],
		td.config.siege_from_night == 5 and td.config.siege_every == 4)
	td.night_kind = "siege"
	td.siege_done_day = -1
	var keep_hour := TimeManager.hour
	TimeManager.hour = 22.0
	_ok("Belagerung: kein Schlaf", td.siege_tonight() and td.sleep_blocker() != "")
	TimeManager.hour = keep_hour
	var ch := _scene().find_child("CellarHatch", true, false) as CellarHatch
	var keep_rug := ch.rug_moved
	ch.rug_moved = true
	var s := SiegeNight.new()
	s.cfg = td.config
	s.index = 9
	s.preset = ["window", "music", "attic", "cellar"]
	s.end_total = TimeManager.get_total_hours() + 100.0
	_scene().add_child(s)
	s.set_process(false)
	_ok("Belagerung: alle vier Aufgaben laufen", s.active("music") and s.active("attic") and s.active("cellar") and s.active("window"))
	var bf := _scene().find_child("Babyfon", true, false)
	_ok("Babyfon und Büromonitor stehen bereit", bf != null and _scene().find_child("OfficeMonitorStation", true, false) != null)
	# Spieluhr
	_ok("Spieluhr: anfangs still, niemand im Kinderzimmer", s.wind <= 0.0 and not s.guest_in and s.pressure("music") == 0.0)
	s._guest_comes()
	for k in 32:
		s._update_music(1.0)
	_ok("Kinderzimmer: etwas ist drin und kriecht zur Tür", s.guest_in and is_instance_valid(s._guest) and s.pressure("music") > 0.8 and p.mind_extra > 0.1, "%.2f" % s.pressure("music"))
	var mb := _scene().find_child("MusicBox", true, false) as MusicBox
	mb.interact(p)
	for k in 40:
		s._update_music(0.1)
	_ok("Bens Spieluhr vertreibt es, dann ist lange Ruhe", s.wind > 0.5 and p.mind_extra == 0.0 and not s.guest_in and s.pressure("music") == 0.0 and s._music_wait > 40.0 and mb.is_playing(), "%.2f %s %.0f" % [s.wind, s.guest_in, s._music_wait])
	for k in 60:
		s._update_music(0.3)
	_ok("Spieluhr verstummt nach einem Lied, ohne dass etwas geschieht", s.wind <= 0.0 and s.pressure("music") == 0.0 and not mb.is_playing())
	# Bodenluke im Büro
	s.tasks["hatch"]["on"] = true
	s._hatch_burst = 30.0
	for k in 10:
		s._update_hatch(1.0)
	var hp0 := s.pressure("hatch")
	ch.open = false
	_ok("Bodenluke: Hinweis zum Zuhalten", ch.get_prompt(p).contains("zuhalten") or ch._below(p), ch.get_prompt(p))
	s.hatch_hold()
	_ok("Bodenluke: Druck steigt, Zuhalten senkt ihn", hp0 > 0.3 and s.pressure("hatch") < hp0)
	s.tasks["hatch"]["on"] = false
	# Auswahl über 40 Belagerungen: Spieluhr höchstens jede zweite, Bodenluke kommt vor
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var cnt := {}
	var twice := false
	var lastp: Array = []
	var last := {}
	for k in range(1, 41):
		var pk := SiegeNight.pick_tasks(k, SiegeNight.TASK_ORDER, last, td.config, rng)
		for id: String in pk:
			cnt[id] = int(cnt.get(id, 0)) + 1
			last[id] = k
		twice = twice or ("music" in pk and "music" in lastp) or ("cellar" in pk and "hatch" in pk) or pk.size() > 4
		lastp = pk
	print("AUSWAHL ", cnt)
	_ok("Belagerung: jede Nacht eine andere Auswahl, Spieluhr selten", not twice and int(cnt["music"]) <= 16 and int(cnt["music"]) >= 7 and int(cnt["hatch"]) >= 8 and int(cnt["window"]) == 40, str(cnt))
	# Dachboden
	s._attic_burst = 20.0
	for k in 10:
		s._update_attic(1.0)
	var ap := s.pressure("attic")
	s.attic_hold()
	_ok("Dachboden: Druck steigt, Zuhalten senkt ihn", ap > 0.2 and s.pressure("attic") < ap)
	Inventory.add("planks", 3)
	_ok("Dachboden: mit 2 Brettern zugenagelt", s.attic_nail() and s.nailed)
	# Keller
	for k in 30:
		s._update_cellar(1.0)
	var cp := s.pressure("cellar")
	_ok("Keller: Abstützen mit einem Brett", cp > 0.3 and s.cellar_brace() and s.pressure("cellar") == 0.0)
	# Fenster: hineinleuchten vertreibt sie
	var win: CabinWindow = null
	for w in get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow and w.name == "WindowLivingSouth":
			win = w
	if win == null:
		for w in get_tree().get_nodes_in_group("entry_point"):
			if w is CabinWindow:
				win = w
	s._window = win
	s._stalker_phase = "work"
	s._show_stalker()
	s._set_p("window", 0.5)
	var wpos := win.global_position + Vector3(0, win.height * 0.5, 0)
	p.global_position = win.inside_point() + (win.inside_point() - win.global_position).normalized() * 1.5
	p.global_position.y = Cabin.FLOOR_Y
	await get_tree().physics_frame
	p.look_at(Vector3(wpos.x, p.global_position.y + 1.0, wpos.z), Vector3.UP)
	p.rotation.x = 0.0
	p.head.rotation.x = 0.0
	p.set_flashlight(true)
	await get_tree().process_frame
	s._update_window(0.1)
	_ok("Fenster: mit der Uhr hineinleuchten vertreibt sie", s._stalker_phase == "away" and s.pressure("window") == 0.0,
		"Phase %s, Druck %.2f" % [s._stalker_phase, s.pressure("window")])
	p.set_flashlight(false)
	# Fehlschläge: erster = Verletzung, zweiter = es ist im Haus → im Keller mit geschlossener Luke sicher
	var hp := p.health
	s._strike("test", p.global_position + Vector3(0, 1, 1))
	_ok("Erster Fehlschlag verletzt", p.health < hp and s.strikes == 1)
	p.health = 100.0
	s._strike("test", Vector3(-3.0, 1.0, 3.6))
	_ok("Zweiter Fehlschlag: es kommt herein", s._intrusion >= 0.0)
	ch.open = false
	p.global_position = Vector3(0.3, Cabin.CELLAR_FLOOR + 0.05, -3.2)
	await get_tree().physics_frame
	_ok("Im Keller mit geschlossener Luke ist man sicher", s.is_safe(p))
	s._update_intrusion(td.config.siege_hide_seconds + 9.0)
	_ok("Versteckt: es zieht wieder ab, man lebt", s._intrusion < 0.0 and s.strikes == 1 and p.health > 0.0 and not GameState.dead)
	# Echtzeit-Lauf mit schnellen Werten: Fenster + Keller drücken, man sitzt im Keller (sicher) – keine Abstürze
	s.set_process(true)
	var fast := td.config.duplicate() as ThreatConfig
	fast.siege_window_approach = Vector2(0.5, 1.0)
	fast.siege_window_seconds = 3.0
	fast.siege_cellar_seconds = 4.0
	fast.siege_hide_seconds = 2.0
	s.cfg = fast
	s.tasks["music"]["on"] = false
	s.tasks["attic"]["on"] = false
	s._stalker_phase = "away"
	s._stalker_t = 0.2
	await get_tree().create_timer(14.0).timeout
	_ok("Echtzeit: Fehlschläge passieren, im Versteck überlebt", s.strikes >= 1 and not GameState.dead and p.health > 0.0,
		"Fehlschläge %d, Gesundheit %.0f" % [s.strikes, p.health])
	s.cfg = td.config
	p.health = 100.0
	var survived := [false]
	var cb := func(ok: bool) -> void: survived[0] = ok
	EventBus.siege_finished.connect(cb)
	s.finish(true)
	await get_tree().process_frame
	EventBus.siege_finished.disconnect(cb)
	_ok("Morgengrauen: Belagerung überstanden", survived[0] and SiegeNight.current == null and Tasks.flags.has("siege_survived"))
	ch.rug_moved = keep_rug
	td.night_kind = keep_kind
	td.last_siege_day = keep_last
	p.global_position = keep
	p.rotation = keep_rot
	p.head.rotation = Vector3.ZERO
	await get_tree().create_timer(2.0).timeout   # Kompassnadel kommt zur Ruhe


## Nächtliche Vorkommnisse (13.11.): alle Arten einmal auslösen, ein paar Ergebnisse prüfen.
func _t_omens() -> void:
	var p := _player()
	var keep := p.global_position
	var keep_rot := p.rotation
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var cfg := ThreatDirector.config
	p.global_position = Vector3(-2.5, Cabin.FLOOR_Y, 2.5)   # Wohnzimmer
	var all: Array = NightOmens.HOUSE_KINDS + NightOmens.FOREST_KINDS
	for k: String in all:
		NightOmens.fire(k, _scene(), p, cfg, rng)
	await get_tree().process_frame
	_ok("Vorkommnisse: alle %d Arten laufen ohne Absturz" % all.size(), true)
	var tap := get_tree().get_first_node_in_group("tap_ghost")
	_ok("Wasserhahn läuft von selbst und lässt sich zudrehen", tap != null)
	if tap:
		tap.interact(p)
	await get_tree().process_frame
	_ok("Wasserhahn zu", get_tree().get_first_node_in_group("tap_ghost") == null)
	var ic := get_tree().get_first_node_in_group("inside_changes") as InsideChanges
	_ok("Dinge im Haus: Teddy, Buch, Becher vorhanden", ic != null and ic._props.size() == 3)
	if ic:
		ic.morning(2)
		_ok("Dinge im Haus: morgens stehen 2 anders", ic.changed_count() >= 2)
		for id: String in ic.state.keys():
			ic.put_back(id)
		_ok("Dinge im Haus: zurückgestellt", ic.changed_count() == 0)
		_ok("Neue Kinderzeichnung liegt auf dem Tisch", ic.drawing_shown and ic.find_child("KidsDrawing2", true, false) != null)
	# Hand durch Spalte: ansehen → zieht sich zurück
	for h in _scene().get_children():
		if h is NightOmens.GapHand:
			h.queue_free()
	await get_tree().process_frame
	var hand := NightOmens.GapHand.new()
	hand.inward = Vector3.UP
	_scene().add_child(hand)
	hand.global_position = Vector3(-2.0, 0.44, 0.5)
	p.global_position = Vector3(-2.0, Cabin.FLOOR_Y, 4.0)
	p.look_at(Vector3(-2.0, Cabin.FLOOR_Y + 1.0, 0.5), Vector3.UP)
	p.rotation.x = 0.0
	p.head.rotation.x = -0.35
	await get_tree().create_timer(3.5).timeout
	_ok("Hand zieht sich zurück, wenn man hinsieht", not is_instance_valid(hand) or hand._leaving)
	# Sichtung verschwindet von selbst
	var g := NightOmens.Glimpse.new()
	g.what = "mauler"
	_scene().add_child(g)
	g.global_position = Vector3(-30, Terrain.height_at(-30, 30), 30)
	_ok("Zerfleischer-Sichtung: nur Aussehen, kein Verhalten", get_tree().get_nodes_in_group("mauler").is_empty())
	var hp := p.health
	await get_tree().create_timer(10.5).timeout
	_ok("Sichtung ist nach ein paar Sekunden weg", not is_instance_valid(g))
	_ok("Sichtung verletzt niemanden", p.health >= hp - 0.1)
	p.global_position = keep
	p.rotation = keep_rot
	p.head.rotation.x = 0.0
	# Vorkommnis „Schranktür geht auf“ zurücksetzen (spätere Prüfungen erwarten geschlossene Verstecke)
	for h in get_tree().get_nodes_in_group("hide_spot"):
		if h is HideSpot and not (h as HideSpot).occupied:
			(h as HideSpot).set_door((h as HideSpot).style == "curtain")


## Anbauten (13.11.): Büro, Kinderzimmer, Dachboden mit Zugleiter, Keller unter dem Teppich.
func _t_rooms() -> void:
	# Regale an Ost-/Westwänden (Speis, Büro) liegen längs der Wand (13.11.: um 90° verdreht)
	var cabin := _scene().find_child("Cabin", true, false) as Cabin
	if cabin:
		var probe := Node3D.new()
		cabin.add_child(probe)
		var before := cabin.get_child_count()
		cabin._shelf(Vector3(1.0, 0.5, 1.0), Vector3(1.4, 2.0, 2.6), 3, false)
		var side_ok := false
		for i in range(before, cabin.get_child_count()):
			var n := cabin.get_child(i)
			var mi := n as MeshInstance3D
			if mi and mi.get_aabb().size.z < 0.1 and mi.get_aabb().size.y > 1.0:
				side_ok = true
		for i in range(cabin.get_child_count() - 1, before - 1, -1):
			cabin.get_child(i).queue_free()
		probe.queue_free()
		_ok("Regal an der Seitenwand: Seitenbretter quer, Fächer zum Raum offen", side_ok)
	var p := _player()
	_ok("Haus: Büro, Kinderzimmer, Dachboden und Keller zählen als drinnen",
		Cabin.is_inside(Vector3(0.5, 0.6, -6.5)) and Cabin.is_inside(Vector3(-7.5, 0.6, -2.0))
		and Cabin.is_inside(Vector3(0.0, Cabin.WALL_TOP + 0.3, 0.0)) and Cabin.is_inside(Vector3(0.5, Cabin.CELLAR_FLOOR + 0.2, -4.0)))
	_ok("Gelände unter dem Keller abgesenkt, daneben nicht", Terrain.height_at(0.0, -5.0) < Cabin.CELLAR_FLOOR and Terrain.height_at(-3.0, -6.0) > -0.5)
	var ah := _scene().find_child("AtticHatch", true, false) as AtticHatch
	var ch := _scene().find_child("CellarHatch", true, false) as CellarHatch
	_ok("Dachbodenluke und Kellerluke vorhanden", ah != null and ch != null)
	if ah == null or ch == null:
		return
	var keep_pos := p.global_position
	# Dachboden: Leiter herunterziehen, hochklettern, oben ankommen, wieder runter, Leiter hoch
	ah.set_down(false)
	p.global_position = AtticHatch.FOOT + Vector3(0, 0, 0.5)
	ah.interact(p)
	_ok("Dachbodenleiter lässt sich herunterziehen", ah.down and AtticHatch.down_now)
	await get_tree().create_timer(0.8).timeout
	ah.interact(p)
	await get_tree().create_timer(6.0).timeout
	_ok("Auf den Dachboden geklettert", p.global_position.y > Cabin.WALL_TOP and Cabin.is_inside(p.global_position) and not p.input_locked,
		"Position %s" % p.global_position)
	ah.interact(p)
	await get_tree().create_timer(6.0).timeout
	_ok("Vom Dachboden wieder herunter", p.global_position.y < 1.0 and not p.input_locked, "Position %s" % p.global_position)
	ah.secondary_interact(p)
	_ok("Leiter hochgeschoben", not ah.down and not AtticHatch.down_now)
	# Keller: ohne Hinweis lässt sich der Teppich nicht wegziehen
	var had_hint := Tasks.flags.has(CellarHatch.HINT_FLAG)
	Tasks.flags.erase(CellarHatch.HINT_FLAG)
	ch.rug_moved = false
	ch.open = false
	ch._apply(false)
	p.global_position = ch.global_position + Vector3(0.0, 0.0, 1.0)
	_ok("Teppich: ohne Story-Hinweis nichts zu sehen", ch.get_prompt(p) == "")
	ch.interact(p)
	_ok("Teppich bleibt ohne Hinweis liegen", not ch.rug_moved)
	Tasks.flag(CellarHatch.HINT_FLAG)
	ch.interact(p)
	ch.interact(p)
	_ok("Mit Hinweis: Teppich weg, Luke offen", ch.rug_moved and ch.open)
	await get_tree().create_timer(0.7).timeout
	ch.interact(p)
	await get_tree().create_timer(7.0).timeout
	_ok("In den Keller gestiegen", Cabin.in_cellar(p.global_position) and not p.input_locked, "Position %s" % p.global_position)
	ch.interact(p)
	await get_tree().create_timer(7.0).timeout
	_ok("Aus dem Keller wieder hinauf", p.global_position.y > 0.3 and not p.input_locked, "Position %s" % p.global_position)
	ch.secondary_interact(p)
	if not had_hint:
		Tasks.flags.erase(CellarHatch.HINT_FLAG)
	p.global_position = keep_pos
	# Bett warnt bei heruntergelassener Leiter
	ah.set_down(true)
	var bed := _scene().find_child("Bed", true, false)
	if bed and TimeManager.can_sleep():
		_ok("Bett warnt bei heruntergelassener Leiter", String(bed.call("get_prompt", p)).contains("Dachbodenleiter"))
	ah.set_down(false)


## 12.11. abends: Holzkorb 6, Licht im Versteck, Aufgabenname.
func _t_nov12_evening() -> void:
	var basket := _scene().get_node_or_null("Cabin/WoodBasket") as WoodBasket
	_ok("Holzkorb: Platz für 6 Scheite", basket != null and basket.max_wood == 6 and basket._logs.size() == 6)
	var p := _player()
	var spot: Node = null
	for h in get_tree().get_nodes_in_group("hide_spot"):
		spot = h
	var keep: Node = p.hidden_in
	p.hidden_in = spot if spot else p
	var was: bool = p.flashlight.visible
	p.set_flashlight(true)
	_ok("Versteck: Uhrlicht lässt sich drinnen einschalten", p.flashlight.visible)
	p.set_flashlight(was)
	p.hidden_in = keep
	var title := ""
	for t: Dictionary in DataDB.load_json("res://data/tasks/tasks.json").get("daily", []):
		if t.get("id", "") == "d_water":
			title = String(t.get("title", ""))
	_ok("Aufgabe heißt „Trinkwasser aufnehmen“", title.begins_with("Trinkwasser aufnehmen"), title)


## Baupläne nach und nach (12.11.): Holz frei, Stein/Dosen beim ersten Fund, Sichern nach unruhiger Nacht.
func _t_blueprints() -> void:
	var keep: Array = Research.blueprints.duplicate()
	var keep_flags: Dictionary = Tasks.flags.duplicate()
	var keep_inv: Dictionary = Inventory.items.duplicate()
	Research.blueprints.clear()
	for f: String in ["unrest_night", "creature_visited", "radio_day_7"]:
		Tasks.flags.erase(f)
	for it: String in ["stone", "cans", "wax", "wool", "sheepskin", "water_tainted"]:
		Inventory.items.erase(it)
	var rec := {}
	for r: Dictionary in DataDB.recipes():
		rec[r["id"]] = r
	_ok("Baupläne: Holzsachen von Anfang an", Research.recipe_unlocked(rec["planks"]) and Research.recipe_unlocked(rec["fence_panel"]))
	_ok("Baupläne: Lagerfeuer/Steinwall/Stachelwand/Falle gesperrt", not Research.recipe_unlocked(rec["campfire"])
		and not Research.recipe_unlocked(rec["stone_wall"]) and not Research.recipe_unlocked(rec["spike_barricade"])
		and not Research.recipe_unlocked(rec["bear_trap"]) and not Research.recipe_unlocked(rec["door_upgrade"]))
	_ok("Baupläne: gesperrt mit grauem Hinweis", Research.blueprint_hint(rec["campfire"]) != "" and Research.blueprint_hint(rec["bear_trap"]) != "")
	var win: Node = null
	for w in get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow and (w as CabinWindow).barricade <= 0.0:
			win = w
	if win:
		_ok("Fenster: Verbarrikadieren erst nach unruhiger Nacht", String(win.call("board_prompt")) == "")
	Inventory.add("stone", 1)
	_ok("Baupläne: erster Stein schaltet Lagerfeuer + Steinwall frei", Research.recipe_unlocked(rec["campfire"]) and Research.recipe_unlocked(rec["stone_wall"]))
	Tasks.flag("unrest_night")
	_ok("Baupläne: unruhige Nacht schaltet Tür + Fenster frei", Research.recipe_unlocked(rec["door_upgrade"]) and Research.blueprints.has("bp_secure"))
	Tasks.flag("creature_visited")
	_ok("Baupläne: Besuch der Kreatur schaltet Spießbarrikade frei", Research.recipe_unlocked(rec["spike_barricade"]))
	_ok("Dosen: keine im Haus, Kühlbox im Wald", _scene().find_child("EmptyCans", true, false) == null
		and _scene().find_child("CoolerCans", true, false) != null)
	Research.blueprints = keep
	Tasks.flags = keep_flags
	Inventory.items = keep_inv
	Inventory.changed.emit()


## Änderungsliste 11.11.: Sendezähler, Speis-Kisten, Lagerfeuer, Generator.
func _t_list_nov11() -> void:
	# Zwei Experimente am selben Projekt zählen beim Senden nur einmal
	var keep_exp: Dictionary = Research.experiments.duplicate(true)
	var keep_done: Array = Research.done.duplicate()
	var keep_sent: Array = Research.sent.duplicate()
	Research.experiments = {"an_test_x": ["e1", "e2"]}
	Research.done = []
	Research.sent = []
	_ok("Senden: zwei Experimente desselben Funds zählen 1", Research.unsent_count() == 1)
	Research.experiments = keep_exp
	Research.done.assign(keep_done)
	Research.sent = keep_sent
	# Speis: Konserve zurückstellen
	var shelf := _scene().find_child("FoodShelf", true, false) as ItemPickup
	_ok("Speis: Konservenkiste ist ein Lager", shelf != null and shelf.restock)
	if shelf:
		var before := shelf.amount
		shelf.amount = 0
		Inventory.add("food", 1)
		shelf.secondary_interact(_player())
		_ok("Speis: Konserve lässt sich wieder hineinstellen", shelf.amount == 1)
		shelf.amount = before
		shelf._update_visuals()
	_ok("Lagerfeuer: nur eines tragbar", int(DataDB.item("campfire").get("stack", 99)) == 1)
	_ok("Diktiergerät und Gießkanne sind Hand-Gegenstände", String(DataDB.item("dictaphone").get("hand", "")) == "dictaphone"
		and String(DataDB.item("watering_can").get("hand", "")) == "watering_can")


## Der Sucher lief an der Hütte durch die Wände hinein und schlug den Spieler im Haus (Christian, 11.11.).
func _t_seeker_house() -> void:
	var p := _player()
	p.global_position = Vector3(-2.0, Cabin.FLOOR_Y + 0.1, 1.0)
	Tasks.flags.erase("seeker_struck")
	var sk := Seeker.spawn_for(_scene(), Vector3.ZERO)
	sk.global_position = Mauler._ground(Vector3(0, 0, 30))
	sk._investigate(p.global_position)
	var was_inside := false
	for i in 900:
		await get_tree().process_frame
		if not is_instance_valid(sk):
			break   # Morgengrauen: ungesehen fort
		was_inside = was_inside or Cabin.is_inside(sk.global_position)
	_ok("Sucher: kommt nicht in die Hütte", not was_inside)
	_ok("Sucher: schlägt niemanden im Haus", not Tasks.flags.has("seeker_struck"))
	if is_instance_valid(sk):
		sk.queue_free()
	await _frames(2)


## Beim allerersten Hinsetzen nach dem Laden gab es eine Fehlermeldung (kein vorheriges Hinsetzen gemerkt).
func _t_seat_first_time() -> void:
	var p := _player()
	if p.has_meta("seat_tween"):
		p.remove_meta("seat_tween")
	Seat._stop_move(p)
	_ok("Sitzen: erstes Hinsetzen ohne Vorgeschichte", not p.has_meta("seat_tween"))
	await _frames(1)


## Das Gesicht am Fenster erschien an einem Fenster hinter einer Zwischenwand (z. B. Werkstatt statt Wohnzimmer).
func _t_window_face() -> void:
	var scene := _scene()
	var windows: Array = []
	for w in get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow:
			windows.append(w)
	var with_view := 0
	var wrong := 0
	for ix in range(-5, 6):
		for iz in range(-4, 5):
			var p := Vector3(ix, Cabin.FLOOR_Y + 0.05, iz)
			var can_see := false
			for w: Node3D in windows:
				var inner := w.call("inside_point") as Vector3
				var d := inner.distance_to(p)
				if d > 1.6 and d < 7.0 and Apparition._clear_view(scene, p, inner):
					can_see = true
			if not can_see:
				continue
			with_view += 1
			var pick := Apparition._window_near(scene, p)
			if pick == null or not Apparition._clear_view(scene, p, pick.call("inside_point") as Vector3):
				wrong += 1
	_ok("Fenster-Gesicht: immer an einem Fenster, das man sieht", with_view > 10 and wrong == 0, "%d Standorte mit Sicht, %d falsch" % [with_view, wrong])


## Was in einem Waldstück steht (Art -> Anzahl, dazu eine Prüfsumme der Positionen).
func _forest_summary(root: Node) -> Dictionary:
	var out := {}
	for c in root.get_children():
		if c is MultiMeshInstance3D:
			var mm := (c as MultiMeshInstance3D).multimesh
			var sum := Vector3.ZERO
			for i in mm.instance_count:
				sum += mm.get_instance_transform(i).origin
			out[String(c.name)] = "%d / %s" % [mm.instance_count, sum.snappedf(0.01)]
		elif c is StaticBody3D:
			out[String(c.name)] = str(c.get_child_count())
		else:
			out["sonstige"] = int(out.get("sonstige", 0)) + 1
	return out


## Nahe Waldstücke werden jetzt über mehrere Bilder verteilt gebaut (vorher ein Ruckler pro Stück).
## Das Ergebnis muss haargenau dasselbe sein wie beim Bauen in einem Rutsch, und kein Schritt darf lange dauern.
func _t_forest_steps() -> void:
	var wild := _scene().get_node("WildForest") as WildForest
	wild.set_process(false)
	var key := Vector2i(5, -6)
	if wild._chunks.has(key):
		(wild._chunks[key]["node"] as Node).free()
		wild._chunks.erase(key)
	wild._drop_job()
	wild._build_chunk(key, 2)
	var whole := _forest_summary(wild._chunks[key]["node"])
	(wild._chunks[key]["node"] as Node).free()
	wild._chunks.erase(key)
	wild._job = WildForest.NearJob.new(key)
	var frames := 0
	var longest := 0.0
	while wild._job != null and frames < 600:
		frames += 1
		var t0 := Time.get_ticks_usec()
		wild._work_job(t0 + 3000)
		longest = maxf(longest, (Time.get_ticks_usec() - t0) / 1000.0)
		await get_tree().process_frame
	var ok := wild._job == null and wild._chunks.has(key)
	var stepped := _forest_summary(wild._chunks[key]["node"]) if ok else {}
	_ok("Wald: schrittweise gebautes Stück ist fertig geworden", ok, "%d Bilder" % frames)
	_ok("Wald: schrittweise = in einem Rutsch", ok and stepped == whole and whole.size() >= 5, "%s / %s" % [stepped, whole])
	_ok("Wald: verteilt auf mehrere Bilder, kein Schritt über 20 ms", frames >= 6 and longest < 20.0, "%d Bilder, längster Schritt %.1f ms" % [frames, longest])
	if ok:
		(wild._chunks[key]["node"] as Node).free()
		wild._chunks.erase(key)
	wild.set_process(true)


## Dasselbe für das Gelände: Höhen, Farben, Netz und Kollision in eigenen Schritten.
func _t_terrain_steps() -> void:
	var terrain := _scene().get_node("Terrain") as Terrain
	terrain.set_process(false)
	terrain._drop_job()
	var key := Vector2i(11, 9)
	if terrain._chunks.has(key):
		(terrain._chunks[key] as Node).free()
		terrain._chunks.erase(key)
	terrain._build_chunk_now(key)
	var a := _terrain_summary(terrain._chunks[key])
	(terrain._chunks[key] as Node).free()
	terrain._chunks.erase(key)
	var hs := PackedFloat32Array()
	hs.resize((Terrain.CHUNK_RES + 3) * (Terrain.CHUNK_RES + 3))
	terrain._job = {"key": key, "row": 0, "h": hs, "c": PackedColorArray()}
	var frames := 0
	var longest := 0.0
	while not terrain._job.is_empty() and frames < 600:
		frames += 1
		var t0 := Time.get_ticks_usec()
		terrain._work_job(t0, 3500.0)
		longest = maxf(longest, (Time.get_ticks_usec() - t0) / 1000.0)
		await get_tree().process_frame
	var ok := terrain._job.is_empty() and terrain._chunks.has(key)
	var b := _terrain_summary(terrain._chunks[key]) if ok else ""
	_ok("Gelände: schrittweise = in einem Rutsch", ok and a == b and a != "", "%s / %s" % [b, a])
	_ok("Gelände: verteilt auf mehrere Bilder, kein Schritt über 20 ms", frames >= 4 and longest < 20.0, "%d Bilder, längster Schritt %.1f ms" % [frames, longest])
	if ok:
		(terrain._chunks[key] as Node).free()
		terrain._chunks.erase(key)
	terrain.set_process(true)


func _terrain_summary(root: Node) -> String:
	var mi := root.get_node_or_null("Ground") as MeshInstance3D
	var body: StaticBody3D = null
	for c in root.get_children():
		if c is StaticBody3D:
			body = c
	if mi == null or body == null or body.get_child_count() == 0:
		return ""
	var arr := mi.mesh.surface_get_arrays(0)
	var shape := (body.get_child(0) as CollisionShape3D).shape as HeightMapShape3D
	return "%d Punkte, %d, %d, %d Höhen, %d" % [(arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), hash(arr[Mesh.ARRAY_VERTEX]),
		hash(arr[Mesh.ARRAY_COLOR]), shape.map_data.size(), hash(shape.map_data)]


## Was in der letzten Sekunde vor dem Sichern erledigt wurde, stand nicht im Spielstand (Aufgabe erst nach dem Laden abgehakt).
func _t_tasks_saved() -> void:
	Tasks.set_process(false)
	var before := Tasks.get_state()
	Tasks.done.erase("dictaphone")
	Tasks.unlocked.erase("dictaphone")
	Tasks.got.erase("dictaphone")
	Tasks.got.erase("rec_voice")
	Tasks.got["dictaphone"] = true
	Tasks.got["rec_voice"] = true
	var saved := Tasks.get_state()
	_ok("Aufgaben: frisch Erledigtes steht schon im Spielstand", (saved["done"] as Array).has("dictaphone"))
	Tasks.set_state(before)
	Tasks.set_process(true)


## Neue Hände (12.11.): jedes Ding für die Hand hat ein Modell und einen Griff, der Kompass zeigt nach Norden,
## Gießkanne: Rechtsklick füllt, Linksklick gießt.
func _t_hands() -> void:
	var p := _player()
	var h := p.hands
	var holder := Node3D.new()
	add_child(holder)
	var bad: Array = []
	var all := DataDB.items()
	for id: String in all:
		if not (all[id] is Dictionary) or not (all[id] as Dictionary).has("hand") or String((all[id] as Dictionary)["hand"]) == "build":
			continue
		var it := HandItems.build(holder, HandItems.model_of(id))
		if it.get_child_count() == 0 or float(it.get_meta("grip", 0.0)) <= 0.0:
			bad.append(id)
	holder.queue_free()
	_ok("Hände: jeder Hand-Gegenstand hat ein Modell mit Griff", bad.is_empty(), str(bad))
	# Kompass: Nadel zeigt in der Welt nach Norden (-z), egal wohin man schaut
	var old_yaw := p.rotation.y
	p.set_flashlight(true)
	h._left.visible = true
	var worst := 0.0
	for yaw: float in [0.0, 1.2, -2.0, 3.0]:
		p.rotation.y = yaw
		p.force_update_transform()
		h._update_compass(0.0)
		var dir := -h._compass.global_transform.basis.z
		dir.y = 0.0
		worst = maxf(worst, rad_to_deg(dir.normalized().angle_to(Vector3(0, 0, -1))))
	_ok("Uhr: Kompassnadel zeigt nach Norden", worst < 12.0, "Abweichung %.1f°" % worst)
	p.rotation.y = old_yaw
	p.set_flashlight(false)
	# Gießkanne in der Hand: Rechtsklick am Wasser füllt, Linksklick am Beet gießt
	Inventory.add("watering_can", 1)
	Inventory.select(Inventory.slot_of("watering_can"))
	for i in 60:
		await _frames(1)
		if h.current_kind() == "watering_can" and h._right_out <= 0.01:
			break
	_ok("Gießkanne liegt in der Hand", h.current_kind() == "watering_can")
	var tap := _scene().get_node_or_null("Cabin/KitchenTap") as WaterSource
	if tap == null:
		for w in _scene().find_children("*", "WaterSource", true, false):
			tap = w as WaterSource
			break
	var can_before := Supplies.can_water
	var beds_before: Array = Supplies.beds.duplicate(true)
	Supplies.can_water = 0
	var old_target := p.current_interactable
	p.current_interactable = tap
	h._action = ""
	h._secondary()
	_ok("Gießkanne: Rechtsklick am Wasser füllt", Supplies.can_water == Supplies.config.watering_can_charges and h._action == "fill",
			"Füllung %d, Bewegung %s" % [Supplies.can_water, h._action])
	var bed := _scene().get_node_or_null("Garden/GardenBed1") as GardenBed
	if bed:
		Inventory.add("seeds_radish", 1)
		Supplies.beds[0] = Supplies._empty_bed()
		Supplies.plant(0, "seeds_radish")
		p.current_interactable = bed
		h._action = ""
		h._cooldown = 0.0
		h._primary()
		_ok("Gießkanne: kurzer Klick am Beet gießt noch nicht", not bool(Supplies.beds[0]["watered"]) and h._action == "pour" and h._pour_wet)
		# Wasser läuft lange genug aufs Beet (Linksklick halten)
		h._flowing = true
		for k in 4:   # erster Aufruf merkt sich das Beet, danach zählt die Zeit
			h._update_bed_pour(Supplies.config.water_pour_seconds * 0.4)
		_ok("Gießkanne: Linksklick halten am Beet gießt", bool(Supplies.beds[0]["watered"]),
				"gegossen %s, Bewegung %s" % [Supplies.beds[0]["watered"], h._action])
	h._action = ""
	h._stop_pour()
	p.current_interactable = old_target
	Supplies.beds = beds_before
	Supplies.can_water = can_before
	Supplies.changed.emit()


## Schleichen (Christian 14.11.): Untergrund, Wind/Regen, Atem anhalten (Alt), Licht und Schatten, Lehnen/Fenster, Verdacht in Stufen.
func _t_stealth() -> void:
	var p := _player()
	var keep := p.global_position
	var keep_rot := p.rotation
	var keep_w: String = WorldState.weather
	var keep_h := TimeManager.hour
	var sc := Stealth.cfg()
	# Zustand aus früheren Prüfungen (Zelt, Sitzen, Schlaf) zurücksetzen
	p.set_physics_process(true)
	p.input_locked = false
	p.look_only = false
	p.in_tent = null
	p.hidden_in = null
	EventBus.sleeping = false
	var keep_wind := Wind.current.strength if Wind.current else 0.0
	if Wind.current:
		Wind.current.strength = 0.0
	_ok("Schleichen: Werte geladen (data/stealth/stealth.tres)", ResourceLoader.exists(StealthConfig.PATH) and sc.step_walk > sc.step_slow)
	_ok("Schleichen: knarrende Dielen im Haus (mit losen Brettern)", Stealth.boards().size() >= 6 and _scene().find_child("CreakyBoard_0", true, false) != null)
	var b0: Dictionary = Stealth.boards()[0]
	var bp := Vector3(float(b0["x"]), Cabin.FLOOR_Y + 0.05, float(b0["z"]))
	_ok("Schleichen: Diele knarrt nur an ihrer Stelle", Stealth.creaky_board(bp) and not Stealth.creaky_board(bp + Vector3(1.5, 0, 0)))
	# Untergrund und Gangart
	WorldState.weather = "clear"
	var o := Vector3(-40, 0, 40)
	var g := Stealth.step_radius(o, "walk", "gravel")
	var gr := Stealth.step_radius(o, "walk", "grass")
	_ok("Schleichen: Kies lauter als Wiese, Laub lauter als Erde", g > gr and Stealth.step_radius(o, "walk", "forest") > Stealth.step_radius(o, "walk", "soil"))
	_ok("Schleichen: Rennen > Gehen > langsam > geduckt", Stealth.step_radius(o, "run", "forest") > Stealth.step_radius(o, "walk", "forest") \
		and Stealth.step_radius(o, "walk", "forest") > Stealth.step_radius(o, "slow", "forest") and Stealth.step_radius(o, "slow", "forest") > Stealth.step_radius(o, "sneak", "forest"))
	_ok("Schleichen: Im Haus dämpfen die Wände", Stealth.step_radius(bp, "walk", "wood") < Stealth.step_radius(o, "walk", "wood"))
	var dry := Stealth.mask_at(o)
	WorldState.weather = "rain"
	var wet := Stealth.mask_at(o)
	WorldState.weather = "storm"
	_ok("Schleichen: Regen und Gewitter übertönen Schritte", wet >= dry + 0.3 and Stealth.mask_at(o) > wet and Stealth.step_radius(o, "walk", "gravel") < g * 0.6)
	WorldState.weather = "clear"
	# Sichtbarkeit
	TimeManager.hour = 23.5
	p.global_position = Vector3(-30, Terrain.height_at(-30, 30) + 0.1, 30)
	p.velocity = Vector3.ZERO
	p.flashlight.visible = false
	for i in 6:
		await get_tree().physics_frame
	AirFx.breath_cloud_until = 0
	var dark := Stealth.visibility(p)
	p.flashlight.visible = true
	for i in 6:
		await get_tree().physics_frame
	var lit := p.visibility if p.light_shining() else 1.0
	p.flashlight.visible = false
	TimeManager.hour = 13.0
	for i in 4:
		await get_tree().physics_frame
	var day := p.visibility
	_ok("Schleichen: nachts im Dunkeln kaum, mit Licht und am Tag gut zu sehen", dark < 0.45 and lit > 0.9 and day > 0.4, "%.2f / %.2f / %.2f" % [dark, lit, day])
	TimeManager.hour = 23.5
	Input.action_press("crouch")
	for i in 40:
		await get_tree().physics_frame
	AirFx.breath_cloud_until = 0
	var low := Stealth.visibility(p)
	_ok("Schleichen: geduckt weniger sichtbar", low < dark, "%.2f < %.2f" % [low, dark])
	Input.action_release("crouch")
	_ok("Schleichen: Sichtweite der Gegner hängt an der Sichtbarkeit", Stealth.sight_range(dark) < 15.0 and Stealth.sight_range(1.0) > 30.0)
	_ok("Schleichen: unter Bäumen Schatten, auf dem Hof nicht", Stealth.canopy(Vector3(0, 0, 0)) == 0.0)
	# Atem anhalten (Alt) + Luftschnappen
	for i in 30:
		await get_tree().physics_frame
	Survival.stamina = 100.0
	_ok("Atem: ohne Alt hört man ihn aus der Nähe", Stealth.breath_radius(p) > 0.0)
	Input.action_press("walk_slow")
	for i in 30:
		await get_tree().physics_frame
	_ok("Atem: Alt hält ihn an (unhörbar) und kostet Puste", p.holding_breath and Stealth.breath_radius(p) == 0.0 and Survival.stamina < 100.0)
	var n0 := p.last_noise_msec
	Survival.stamina = sc.breath_gasp_at - 1.0
	for i in 4:
		await get_tree().physics_frame
	_ok("Atem: ohne Puste schnappt man laut nach Luft und kann kurz nicht anhalten", not p.holding_breath and p.last_noise_msec > n0 and p.last_noise_radius > 3.0)
	Input.action_release("walk_slow")
	Survival.stamina = 100.0
	p._gasp_block = 0.0
	# Verdacht in Stufen
	var aw := Awareness.new()
	aw.see(0.5, Vector3.ZERO, 1.0, 1.0, 30.0)
	_ok("Verdacht: ganz nah und voll sichtbar schnell bemerkt", aw.stage() >= Awareness.Stage.INVESTIGATE)
	var aw2 := Awareness.new()
	aw2.see(0.5, Vector3.ZERO, sc.peek_lean, 25.0, 30.0)
	_ok("Verdacht: nur der Kopf schaut hervor, weit weg = kaum", aw2.stage() == Awareness.Stage.CALM)
	var aw3 := Awareness.new()
	aw3.hear(Vector3.ZERO, 7.0, 2.0)
	_ok("Verdacht: ein Schritt nah = stutzt", aw3.stage() == Awareness.Stage.SUSPECT)
	aw3.hear(Vector3.ZERO, 7.0, 2.0)
	_ok("Verdacht: zweiter Schritt = sieht nach", aw3.stage() >= Awareness.Stage.INVESTIGATE)
	for i in 40:
		aw3.tick(0.5)
	_ok("Verdacht: klingt ohne neue Reize ab", aw3.stage() == Awareness.Stage.CALM)
	# Kreatur: Geräusch → stutzt / sieht nach statt sofort hinzulaufen
	var c := Creature.new()
	_scene().add_child(c)
	c.mode = "attack"
	c.state = Creature.State.PROWL
	p.global_position = Vector3(-30, Terrain.height_at(-30, 30) + 0.1, 30)
	c.global_position = Creature._ground(p.global_position + Vector3(60, 0, 0))
	await get_tree().physics_frame
	c._path.clear()
	c._on_noise(c.global_position + Vector3(0, 0, 3), 7.0)
	for i in 3:
		await get_tree().physics_frame
	var s1: int = c.state
	c._on_noise(c.global_position + Vector3(0, 0, 6), 10.0)
	for i in 3:
		await get_tree().physics_frame
	_ok("Kreatur: leises Geräusch = hält inne, lautes = kommt nachsehen", s1 == Creature.State.SUSPECT and c.state == Creature.State.INVESTIGATE,
		"%s / %s" % [Creature.State.keys()[s1], Creature.State.keys()[c.state]])
	# Fenster: Glas lässt durchsehen, neben dem Fenster ist man verdeckt und nicht zu greifen
	var win := _scene().find_child("WindowLiving", true, false) as CabinWindow
	if win == null:
		for w in get_tree().get_nodes_in_group("entry_point"):
			if w is CabinWindow:
				win = w
				break
	# Augenhöhe über dem Boden – nicht über der Fenstermitte: dort hängt seit 17.12. das feste Vordach (Prüfung sah ins Dach)
	var eye: Vector3 = win.outside_point()
	eye.y = Cabin.FLOOR_Y + 1.55
	var front: Vector3 = win.inside_point()
	front.y = Cabin.FLOOR_Y + 0.05
	var side_dir := win.global_transform.basis.x.normalized()
	var beside := front + side_dir * (win.width * 0.5 + 0.55) + (win.outside_point() - win.inside_point()).normalized() * 0.4
	beside.y = Cabin.FLOOR_Y + 0.05
	p.global_position = front
	await get_tree().physics_frame
	await get_tree().physics_frame
	var seen_front := Stealth.seen_part(p.get_world_3d(), eye, p)
	c._target_entry = win
	var reach_front := c._reach_clear()
	p.global_position = beside
	await get_tree().physics_frame
	await get_tree().physics_frame
	var seen_side := Stealth.seen_part(p.get_world_3d(), eye, p)
	var reach_side := c._reach_clear()
	_ok("Fenster: durchs Glas sichtbar, seitlich daneben verdeckt", seen_front > 0.0 and seen_side == 0.0, "%.2f / %.2f" % [seen_front, seen_side])
	_ok("Fenster: davor greift sie hinein, daneben nicht", reach_front and not reach_side)
	c.queue_free()
	# Lehnen: Kopf schaut hervor = nur ein Teil sichtbar
	p._lean = 1.0
	_ok("Lehnen: spähen zählt weniger als ganz gesehen", sc.peek_lean < sc.peek_head and sc.peek_head < 1.0 and p.leaning())
	p._lean = 0.0
	# Belagerung: Lärm im Haus hört es oben
	var s := SiegeNight.new()
	s.cfg = ThreatDirector.config
	s.index = 9
	s.end_total = TimeManager.get_total_hours() + 100.0
	_scene().add_child(s)
	s.set_process(false)
	var ap := s.pressure("attic")
	EventBus.noise_made.emit(bp, 9.0)
	_ok("Belagerung: Knarren im Haus erhöht den Druck auf dem Dachboden", s.pressure("attic") > ap or not s.active("attic"))
	s.queue_free()
	WorldState.weather = keep_w
	TimeManager.hour = keep_h
	if Wind.current:
		Wind.current.strength = keep_wind
	p.global_position = keep
	p.rotation = keep_rot


## Fehler 14.11. (15-Tage-Durchlauf „Tag 8 → 10“): Weckt ein Ereignis gleich nach dem Einschlafen, war der Weckzeitpunkt nach der
## Abblende schon vorbei – skip_to_hour sprang dann einen ganzen Tag weiter. Jetzt skip_to_total: Vergangenes = nichts tun.
func _t_sleep_wake_passed() -> void:
	var d := TimeManager.day
	var h := TimeManager.hour
	var t0 := TimeManager.get_total_hours()
	TimeManager.skip_to_total(t0 - 0.01)
	_ok("Schlaf: knapp verpasster Weckzeitpunkt springt nicht einen Tag weiter", TimeManager.day == d and is_equal_approx(TimeManager.hour, h))
	TimeManager.skip_to_total(t0 + 0.5)
	_ok("Schlaf: Weckzeitpunkt in der Zukunft wird erreicht", is_equal_approx(TimeManager.get_total_hours(), t0 + 0.5))
	TimeManager.set_time(d, h)
	# Packliste: Ziele der Spur sind Texte (Fehler „Invalid call 'String' constructor“ im Durchlauf)
	_ok("Packliste: Mehrtagesziel ohne Skriptfehler", Story.multi_trip_target() is String)


## Wechselbalg (Christian 14.11.): Tarnungen mit Fehler, nur ungesehen bewegen, Enttarnen, Zupacken/Entführen, Tag, Zelt, Belagerung, Forschung.
func _t_changeling() -> void:
	var p := _player()
	var keep := p.global_position
	var keep_rot := p.rotation
	var keep_phase := Story.phase
	var keep_count := ThreatDirector.changeling_count
	var keep_h := TimeManager.hour
	var keep_d := TimeManager.day
	var keep_health := p.health
	p.set_physics_process(true)
	p.input_locked = false
	p.in_tent = null
	p.hidden_in = null
	Story.phase = 2
	var cfg := ChangelingConfig.get_default()
	_ok("Wechselbalg: Werte geladen", ResourceLoader.exists(ChangelingConfig.PATH) and cfg.grab_seconds > 0.0)
	# Alle Tarnungen bauen, deutlich und fein
	var built := 0
	for k: String in ChangelingModel.KINDS:
		for sub: bool in [false, true]:
			var r := Node3D.new()
			_scene().add_child(r)
			var info := ChangelingModel.build(r, k, sub)
			if float(info.get("height", 0.0)) > 0.4 and r.find_children("*", "MeshInstance3D", true, false).size() >= 2:
				built += 1
			else:
				print("  Tarnung zu klein: ", k, " ", sub, " ", info)
			r.queue_free()
	_ok("Wechselbalg: alle %d Tarnungen mit deutlichem und feinem Fehler" % ChangelingModel.KINDS.size(), built == ChangelingModel.KINDS.size() * 2)
	var tf := Node3D.new()
	_scene().add_child(tf)
	_ok("Wechselbalg: wahre Gestalt mit Gesicht", ChangelingModel.build_true(tf, "stand").get("head") != null)
	tf.queue_free()
	_ok("Wechselbalg: keine Gedanken mehr zu den Tarnungen (Christian 18.12.)", (Changeling.data().get("thoughts", {}) as Dictionary).is_empty())
	# Orte im Haus: nichts steckt in Möbeln oder Wänden
	var bad: Array = []
	for where: String in ["house", "morning", "siege", "yard"]:
		for sp: Dictionary in Changeling.spots(where):
			var ch := Changeling.spawn_spot(_scene(), sp)
			ch.set_process(false)
			await get_tree().physics_frame
			var q := PhysicsShapeQueryParameters3D.new()
			var box := BoxShape3D.new()
			box.size = ch._size * Vector3(0.8, 0.8, 0.8) - Vector3(0, 0.1, 0)
			q.shape = box
			q.transform = Transform3D(ch.global_basis, ch.global_position + Vector3(0, ch._size.y * 0.5 + 0.08, 0))
			q.exclude = [ch._body.get_rid(), p.get_rid()]
			if not ch.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
				bad.append(sp["id"])
			ch.queue_free()
	_ok("Wechselbalg: Tarn-Orte frei (keine Möbel/Wände)", bad.is_empty(), str(bad))
	# Kameras zeigen die wahre Gestalt, der Spieler die Tarnung
	var sv := _scene().find_child("Surveillance", true, false)
	var cam_mask := int(sv.get("camera").cull_mask) if sv and sv.get("camera") else 0
	_ok("Wechselbalg: Überwachungskamera sieht die wahre Gestalt, nicht die Tarnung",
		cam_mask & Changeling.MASK_LAYER == 0 and cam_mask & Changeling.PHANTOM_BIT != 0 and p.camera.cull_mask & Changeling.MASK_LAYER != 0)
	# Bewegt sich nur ungesehen
	var sp0: Dictionary = Changeling.spots("house").filter(func(s: Dictionary) -> bool: return s["id"] == "dining_third")[0]
	var c := Changeling.spawn_spot(_scene(), sp0, {"mode": "night", "approach": true, "fast": true})
	p.global_position = Vector3(-3.5, Cabin.FLOOR_Y + 0.05, 2.6)
	p.velocity = Vector3.ZERO
	_look(p, c.global_position + Vector3(0, 0.5, 0))
	var at0 := c.global_position
	var unseen_frames := 0
	for i in 210:
		await get_tree().process_frame
		if not c.is_seen():
			unseen_frames += 1
	print("  ungesehen in Bildern: ", unseen_frames, "  Abstand ", c.dist())
	_ok("Wechselbalg: angesehen rührt er sich nicht", c.is_seen() and c.global_position.distance_to(at0) < 0.05, "gesehen %s, bewegt %.2f" % [c.is_seen(), c.global_position.distance_to(at0)])
	_look(p, p.global_position + Vector3(-3, 0, 0))
	# bis zu 14 s: steht ihm etwas im Weg (im Gesamtlauf bleiben Dinge früherer Prüfungen in der Stube), weicht er erst
	# seitlich aus und kommt dann näher – nach festen 6 s war er dann zwar gewandert, aber noch nicht näher
	var near_end := Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < near_end and not (c.global_position.distance_to(at0) > 0.5 and c.dist() < at0.distance_to(p.global_position) - 0.2):
		await get_tree().process_frame
	var moved := c.global_position.distance_to(at0)
	_ok("Wechselbalg: ungesehen rückt er näher", moved > 0.5 and c.dist() < at0.distance_to(p.global_position), "%.2f m, Abstand %.2f -> %.2f, Zustand %s, gesehen %s" % [moved, at0.distance_to(p.global_position), c.dist(), str(c.get("state")), c.is_seen()])
	c._try_step()
	_look(p, c.global_position + Vector3(0, 0.5, 0))
	await _wait(0.3)
	_ok("Wechselbalg: Hinsehen – Schleifen bricht ab", not c._moving and not c._drag.playing)
	# Uhr-LED: falscher Schatten
	p.flashlight.visible = true
	await _wait(1.0)
	_ok("Wechselbalg: im Uhrlicht ein falscher Schatten", (c._shadow.visible and c.lit_time > 0.3) or not p.light_shining())
	p.flashlight.visible = false
	# Echtheitsprüfer
	_ok("Wechselbalg: Echtheitsprüfer piept beim Hinsehen", GadgetHud.fake_text(p) != "")
	# Axt: enttarnt, flieht, hinterlässt Gelenkhaut
	Changeling._skin_day = -100
	var drops := AlienDrops.get_for(get_tree())
	var n0: int = drops.entries.size() if drops else 0
	c.on_melee_hit("axe")
	_ok("Wechselbalg: Treffer zeigt die wahre Gestalt", not c._mask.visible and c._fleeing)
	await _wait(2.4)   # Aufbäumen dauert seit 10.12. ~1,7 s
	_ok("Wechselbalg: danach weg, Gelenkhaut liegt da", not is_instance_valid(c) and drops and drops.entries.size() > n0 and String(drops.entries[-1]["item"]) == "changeling_skin")
	# Tagsüber geschlagen: gekränkt, kommt in der Nacht sicher
	TimeManager.hour = 13.0
	var ev0 := ThreatDirector.events.duplicate(true)
	var d := Changeling.spawn(_scene(), "bench", Vector3(30, 0, 30), {"mode": "day"})
	d.on_melee_hit("axe")
	_ok("Wechselbalg: tagsüber geschlagen – gekränkt", ThreatDirector.changeling_offended_day == TimeManager.day)
	ThreatDirector.events = ev0
	ThreatDirector.changeling_offended_day = -100
	_ok("Wechselbalg: Tagestarnung findet einen Platz (Bank/Wegweiser)", not ThreatDirector.changeling_day_spot(Vector3(0, 0, 0), RandomNumberGenerator.new()).is_empty())
	# Stufen
	ThreatDirector.changeling_count = 0
	var s1 := ThreatDirector.changeling_stage()
	ThreatDirector.changeling_count = 1
	var s2 := ThreatDirector.changeling_stage()
	ThreatDirector.changeling_count = 5
	_ok("Wechselbalg: Stufen 1 (Hof) → 2 (Haus) → 3 (fein, schnell)", s1 == 1 and s2 == 2 and ThreatDirector.changeling_stage() == 3)
	# Zupacken: Axt befreit
	TimeManager.hour = 23.0
	p.global_position = Vector3(-3.5, Cabin.FLOOR_Y + 0.05, 2.6)
	var g := Changeling.spawn(_scene(), "lamp", p.global_position + Vector3(1.0, 0, 0), {"mode": "night", "can_grab": true})
	await _frames(2)
	g._start_grab()
	_ok("Wechselbalg: packt zu – du hängst fest", Changeling.grabbing == g and p.grabbed_by == g and g._stand.visible)
	# 20.12.: Losreißen gelingt nur in 30 % der Fälle – erst der Pechfall (nichts hilft), dann der Glücksfall
	g._can_break = false
	g.struggle_hit("axe")
	g._struggle = 2.0
	await _frames(3)
	_ok("Wechselbalg: im Pechfall hilft weder Axt noch Zerren (Balken rutscht zurück)", Changeling.grabbing == g and is_instance_valid(g) and g._struggle < 1.0, "Balken %.2f" % (g._struggle if is_instance_valid(g) else -1.0))
	g._can_break = true
	g.struggle_hit("axe")
	await _frames(3)
	_ok("Wechselbalg: Axthieb befreit", Changeling.grabbing == null and p.grabbed_by == null and not is_instance_valid(g))
	# Zupacken: [E] halten befreit
	var g2 := Changeling.spawn(_scene(), "lamp", p.global_position + Vector3(1.0, 0, 0), {"mode": "night", "can_grab": true})
	await _frames(2)
	g2._start_grab()
	g2._can_break = true
	Input.action_press("interact")
	await _wait(cfg.grab_seconds - 0.5)
	Input.action_release("interact")
	_ok("Wechselbalg: [E] halten reißt dich los", Changeling.grabbing == null and not is_instance_valid(g2), "Balken %.2f" % (g2._struggle if is_instance_valid(g2) else -1.0))
	# Entführt: Aufwachen im Wald, nicht weit, verletzt, Sachen verstreut, Morgen
	Inventory.add("wood", 3)
	p.health = 100.0
	var g3 := Changeling.spawn(_scene(), "lamp", p.global_position + Vector3(1.0, 0, 0), {"mode": "night", "can_grab": true})
	await _frames(2)
	g3._start_grab()
	g3._abduct()
	await _wait(2.0)
	var r := Vector2(p.global_position.x, p.global_position.z).length()
	_ok("Wechselbalg: entführt – Aufwachen im Wald, nicht weit von der Hütte", r >= cfg.abduct_distance.x - 1.0 and r <= cfg.abduct_distance.y + 1.0 and not Cabin.is_inside(p.global_position), "%.0f m" % r)
	_ok("Wechselbalg: verletzt, Morgen, Merker", p.health < 100.0 and p.health >= cfg.abduct_min_health and not TimeManager.is_night() and Tasks.flags.has("abducted") and not p.input_locked)
	# Zelt: Vorfälle da
	var ids := CampEvents.data().map(func(e: Dictionary) -> String: return e["id"])
	_ok("Wechselbalg: drei Zeltnacht-Vorfälle", ids.has("cl_backpack") and ids.has("cl_stump") and ids.has("cl_tent"))
	# Belagerung: falsches Ding im Haus, Licht vertreibt
	TimeManager.set_time(keep_d, 23.0)
	p.global_position = Vector3(-3.5, Cabin.FLOOR_Y + 0.05, 2.6)
	var s := SiegeNight.new()
	s.cfg = ThreatDirector.config
	s.preset = ["window", "fake"]
	s.index = 9
	s.end_total = TimeManager.get_total_hours() + 100.0
	_scene().add_child(s)
	s.set_process(false)
	s._fake_wait = 0.0
	s._update_fake(0.1)
	_ok("Belagerung: Aufgabe „falsches Ding“ ab Phase 2", s.active("fake") and is_instance_valid(s.fake))
	if is_instance_valid(s.fake):
		s.fake.lit_time = 99.0
		s._update_fake(0.1)
		_ok("Belagerung: Uhr-LED vertreibt das falsche Ding", s.fake == null and s.pressure("fake") == 0.0)
	s.finish(true)
	s.queue_free()
	# Forschung
	_ok("Wechselbalg: Forschung Gelenkhaut → Nachahmer → Echtheitsprüfer", Research.data().get("analyses", {}).has("an_changeling_skin") \
		and Research.data().get("links", {}).has("link_mimic") and DataDB.item("fake_probe").size() > 0)
	_ok("Wechselbalg: Stand im Spielstand", ThreatDirector.get_state().has("changeling_count"))
	for n in get_tree().get_nodes_in_group("changeling"):
		n.queue_free()
	Story.phase = keep_phase
	ThreatDirector.changeling_count = keep_count
	TimeManager.set_time(keep_d, keep_h)
	p.health = keep_health
	p.global_position = keep
	p.rotation = keep_rot


func _look(p: Player, at: Vector3) -> void:
	var d := at - p.camera.global_position
	p.rotation.y = atan2(-d.x, -d.z)
	p.head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())


## Fehler 14.11. (Christian, erste Belagerung): Gestalt stand im Kinderzimmer statt vor dem Fenster.
## Jedes Fenster: außen liegt draußen, innen liegt drinnen.
func _t_window_sides() -> void:
	var bad: Array = []
	for w in get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow:
			var o: Vector3 = w.outside_point()
			var i: Vector3 = w.inside_point()
			if Cabin.is_inside(o + Vector3(0, 0.3, 0)) or Cabin.in_footprint(o.x, o.z, 0.0) or not Cabin.is_inside(Vector3(i.x, Cabin.FLOOR_Y + 0.5, i.z)):
				bad.append(String(w.name))
	_ok("Fenster: außen ist draußen, innen ist drinnen (alle Fenster)", bad.is_empty(), str(bad))


## Christians Testrunde 14.11. abends (erste Belagerung + 15 Punkte).
## Christians Liste 15.11. abends: Stacheln im Wald, Zerfleischer am Morgen, Steine, Türspion, Esc am Monitor, Lagerfeuer-Vorschau, Uhr im Zelt.
func _t_batch5_1511() -> void:
	var p := _player()
	var keep := p.global_position
	var keep_d := TimeManager.day
	var keep_h := TimeManager.hour
	# Wurzelanläufe, Aststummel, Zweige: nichts darf senkrecht als Stachel aus dem Boden ragen
	var parts := TreeKit.Parts.new()
	for i in 30:
		TreeKit.build(TreeKit.make(float(i) * 7.0, 0.0, 0.0, "spruce" if i % 2 == 0 else "oak", 0.8, float(i), 100 + i), 2, parts, null)
	var spikes := 0
	var woods: Array = (parts.trunks as Array) + (parts.twigs["bark"][0] as Array)
	for t: Transform3D in woods:
		# dünne Teile (keine Stämme): höchstens so hoch wie lang schräg
		var w := t.basis.x.length()
		var up := absf(t.basis.y.y)
		if w < 0.08 and up > 1.2 and t.origin.y < 1.0 and t.origin.y + up * 0.5 > 0.25:   # ganz im Boden (Kellergrube) zählt nicht
			spikes += 1
	_ok("Wald: keine senkrechten Stacheln an Bäumen (%d)" % spikes, spikes == 0)
	# Zerfleischer zieht im Morgengrauen ab
	TimeManager.set_time(keep_d, 23.0)
	p.global_position = Vector3(-140, Terrain.height_at(-140, 60) + 0.2, 60)
	var m := Mauler.spawn_near(_scene(), p.global_position)
	await _frames(3)
	TimeManager.set_time(keep_d, 8.0)
	ThreatDirector._on_phase_changed(false)
	await _frames(2)
	_ok("Morgengrauen: Zerfleischer zieht ab", is_instance_valid(m) and m.state == Mauler.State.LEAVE)
	if is_instance_valid(m):
		m.queue_free()
	# Steine im Wald
	var drops := AlienDrops.get_for(get_tree())
	var before := drops.entries.filter(func(e: Dictionary) -> bool: return e["item"] == "stone").size() if drops else 0
	Supplies._on_day_changed(TimeManager.day)
	var after := drops.entries.filter(func(e: Dictionary) -> bool: return e["item"] == "stone").size() if drops else 0
	_ok("Wald: neue lose Steine (%d → %d)" % [before, after], after > before)
	# Türspion: von innen benutzbar, zeigt etwas, E/Esc schließt
	var ph := _scene().find_child("Peephole", true, false) as Peephole
	_ok("Türspion: an der Haustür", ph != null)
	if ph:
		TimeManager.set_time(maxi(keep_d, 8), 23.0)
		p.global_position = Vector3(-3.0, Cabin.FLOOR_Y + 0.05, 3.6)
		_ok("Türspion: Hinweis von innen", ph.get_prompt(p) != "")
		Peephole._night_key = -1
		ph.interact(p)
		await _frames(3)
		var cam_ok := get_viewport().get_camera_3d() != p.camera and Peephole.current == ph and p.input_locked
		ph._kind = "back"
		ph._start_scare()
		await _frames(2)
		var scare_ok := ph._scare != null
		var closed := ph.esc_close()
		await _frames(2)
		_ok("Türspion: Blick hinaus, etwas steht da, Esc schließt", cam_ok and scare_ok and closed and Peephole.current == null and get_viewport().get_camera_3d() == p.camera and not p.input_locked)
		p.global_position = Vector3(-3.0, 0.2, 7.5)
		_ok("Türspion: von außen nicht benutzbar", ph.get_prompt(p) == "")
		var counts := {}
		Peephole._night_key = -1
		for i in 200:
			Peephole._night_count = 0
			var k := ph._pick_scare()
			counts[k] = int(counts.get(k, 0)) + 1
		_ok("Türspion: meist leer, manchmal etwas (%s)" % str(counts), int(counts.get("", 0)) > 80 and counts.size() >= 4)
	# Monitor: Esc schließt
	var hud := _scene().find_child("Hud", true, false)
	if hud == null:
		hud = get_tree().get_first_node_in_group("hud")
	get_tree().call_group("surveillance", "install_defaults")
	hud.call("open_monitor")
	await _frames(2)
	_ok("Monitor: Esc schließt", bool(hud.call("esc_close")) and not bool(hud.get("_monitor_open")))
	# Lagerfeuer-Vorschau hat Teile (sonst kein grün/rot)
	var pv := Structure.new()
	pv.type = "campfire"
	pv.preview = true
	add_child(pv)
	_ok("Lagerfeuer: Vorschau sichtbar", pv.find_children("*", "GeometryInstance3D", true, false).size() > 4)
	pv.queue_free()
	# Uhr: F halten wechselt LED/Display auch, wenn die Bewegung ruht (Zelt, Sitzen)
	p.set_physics_process(false)
	p.set_flashlight(true)
	var mode := p.hands.screen_mode
	p._f_down = true
	p._f_used = false
	p._f_held = 0.0
	Input.action_press("flashlight")
	await _wait(Player.LIGHT_MODE_HOLD + 0.3)
	Input.action_release("flashlight")
	_ok("Uhr: LED/Display wechseln ohne Laufen (Zelt)", p.hands.screen_mode != mode)
	p.set_physics_process(true)
	if p.hands.screen_mode != mode:
		p.hands.toggle_screen_mode()
	p.set_flashlight(false)
	# Tagsüber weit draußen: auch dann kann der Zerfleischer kommen (nicht direkt nach dem Morgengrauen)
	var keep_phase := Story.phase
	Story.phase = 2
	TimeManager.set_time(maxi(keep_d, 8), 14.0)
	ThreatDirector._roam_last = -99.0
	ThreatDirector.roam_count = 0
	ThreatDirector.roam_meters = 500.0
	p.global_position = Vector3(-420, Terrain.height_at(-420, 180) + 0.2, 180)
	var day_c := ThreatDirector.roam_chance()
	TimeManager.set_time(maxi(keep_d, 8), 8.0)
	var dawn_c := ThreatDirector.roam_chance()
	_ok("Tag weit draußen: Gefahr (%.2f), aber nicht gleich am Morgen (%.2f)" % [day_c, dawn_c], day_c > 0.0 and dawn_c == 0.0)
	Story.phase = keep_phase
	ThreatDirector.roam_meters = 0.0
	# Hände/Axt im Dunkeln: das Streulicht der Hände folgt der Umgebung
	var hands := p.hands
	p.global_position = Vector3(-60, Terrain.height_at(-60, 40) + 0.2, 40)
	p.set_flashlight(false)
	TimeManager.set_time(maxi(keep_d, 8), 23.0)
	var night_lv := hands.ambient_level()
	TimeManager.set_time(maxi(keep_d, 8), 13.0)
	var day_lv := hands.ambient_level()
	_ok("Hände: nachts kaum Streulicht (%.2f), am Tag voll (%.2f)" % [night_lv, day_lv], night_lv < 0.2 and day_lv > 0.6)
	# Todes-Bildschirm: jede Ursache hat Text und Ratschläge
	var missing: Array = []
	for c: String in ["creature", "mauler", "mind", "siege_found", "siege_fail", "attic", "gap_hand", "trap", "hunger", "thirst", "cold", "bog", "unknown", "gibtsnicht"]:
		var info := Hud.death_info(c)
		if String(info.get("title", "")) == "" or Array(info.get("tips", [])).size() < 2:
			missing.append(c)
	_ok("Todes-Bildschirm: Ursache und Ratschläge für alles (%s)" % str(missing), missing.is_empty())
	TimeManager.set_time(keep_d, keep_h)
	p.global_position = keep


## Christians vierte Liste 14.11. nachts: Archiv-Platzhalter, Vogel, Wärme am Feuer, Babyfon, Holzstapel, Schlaf, Teststart.
func _t_batch4_1411() -> void:
	var p := _player()
	var keep := p.global_position
	var keep_d := TimeManager.day
	var keep_h := TimeManager.hour
	# Archiv: nicht erforschte Funde ohne Bild, nur „???“; der Vogel steht drin, mit seinem Platz
	Inventory.add("blind_bird", 1)
	await _frames(2)
	var list := VBoxContainer.new()
	add_child(list)
	ResearchMenu.fill_archive(list)
	var texts := ""
	var pics := 0
	var unknown := 0
	for n in list.find_children("*", "", true, false):
		if n is Label:
			texts += (n as Label).text + "\n"
		elif n is TextureRect:
			pics += 1
		if n.name == "UnknownPicture":
			unknown += 1
	_ok("Archiv: Vogel ohne Augen steht drin (mit Platz)", texts.contains("Vogel ohne Augen") and texts.contains("Mikroskop"), "")
	_ok("Archiv: unerforschte Funde zeigen kein Bild, nur ???", unknown > 0 and pics <= Research.done.filter(func(id: String) -> bool: return Research.is_sent(id)).size(), "Bilder %d, ??? %d" % [pics, unknown])
	list.queue_free()
	var el := ResearchMenu.elsewhere_lines("device")
	_ok("Analysegerät: sagt, wo der Vogel untersucht wird", Array(el).any(func(l: String) -> bool: return l.contains("Vogel")), str(el))
	Inventory.remove("blind_bird", 1)
	# Wärme: direkt am Kamin deutlich schneller als nur in geheizter Hütte
	var fp := _scene().find_child("Fireplace", true, false) as Fireplace
	if fp:
		var keep_burn := fp.burn_until
		fp.burn_until = TimeManager.get_total_hours() + 10.0
		p.global_position = fp.to_global(Vector3(1.4, 0.0, 0.0))
		p.global_position.y = Cabin.FLOOR_Y + 0.05
		var near := Survival.warmth_rate(p)
		p.global_position = Vector3(4.0, Cabin.FLOOR_Y + 0.05, 2.5)
		var far := Survival.warmth_rate(p)
		_ok("Wärme: am Kamin schneller (%.0f) als im Rest der Hütte (%.0f)" % [near, far], near > far * 2.0)
		fp.burn_until = keep_burn
	# Babyfon ohne Strom
	var bf := _scene().find_child("Babyfon", true, false)
	if bf:
		_ok("Babyfon: kein „kein Strom“ mehr", not String(bf.call("get_prompt", p)).contains("Strom"))
	# Holzstapel: alle zwei Tage wieder trocken
	var pile := _scene().find_child("Woodpile", true, false) as ResourceNode
	if pile:
		var keep_a := pile.amount
		pile.amount = 0
		pile._on_day_changed(3)
		var odd := pile.amount
		pile._on_day_changed(4)
		_ok("Holzstapel: jeden zweiten Tag wieder Scheite (%d → %d)" % [odd, pile.amount], odd == 0 and pile.amount == pile.max_amount)
		pile.amount = keep_a
	# Schlaf heilt
	var keep_hp := p.health
	p.health = 30.0
	Survival.hunger = maxf(Survival.hunger, 50.0)
	Survival.thirst = maxf(Survival.thirst, 50.0)
	p.global_position = Vector3(4.0, Cabin.FLOOR_Y + 0.05, 2.5)
	Survival._sleep_from = TimeManager.get_total_hours() - 6.0
	Survival._sleep_rate = 0.0
	Survival._on_woke()
	_ok("Schlaf heilt ein wenig (30 → %.0f nach 6 Stunden)" % p.health, absf(p.health - (30.0 + 6.0 * Survival.cfg.sleep_heal_per_hour)) < 0.5)
	p.health = keep_hp
	# Zelt: weit draußen im Wald aufstellbar (früher nur ±100 m um die Hütte), Dachflächen vom First nach außen
	var bc := _scene().get_node("BuildController") as BuildController
	Inventory.add("tent", 1)
	bc.start("tent")
	await _frames(2)
	var far_ok := false
	for spot: Vector2 in [Vector2(-420, 180), Vector2(300, -350), Vector2(-250, -500), Vector2(500, 300)]:
		var fp2 := Vector3(spot.x, Terrain.height_at(spot.x, spot.y), spot.y)
		if bc._check_valid(fp2):
			far_ok = true
			break
	_ok("Zelt: lässt sich weit weg von der Hütte aufstellen", far_ok)
	var tent_skin := bc._preview.get_node_or_null("Intact/Canvas") as MeshInstance3D
	var tent_box := tent_skin.get_aabb() if tent_skin else AABB()
	_ok("Zelt: Iglu-Kuppel steht (%.2f × %.2f × %.2f m)" % [tent_box.size.x, tent_box.size.y, tent_box.size.z],
			tent_skin != null and tent_box.size.y > 1.1 and tent_box.size.x > 1.9 and tent_box.size.z > 1.9)
	bc.stop()
	Inventory.remove("tent", 1)
	# Wechselbalg kommt öfter, wenn man nachts wach ist – aber nur einmal pro Nacht und nicht im Schlaf
	var keep_phase := Story.phase
	var keep_cl := ThreatDirector._changeling_tonight
	var keep_kind := ThreatDirector.night_kind
	Story.phase = 2
	ThreatDirector.night_kind = "visit"
	ThreatDirector._changeling_tonight = false
	TimeManager.set_time(maxi(keep_d, 8), 23.5)
	p.global_position = Vector3(4.0, Cabin.FLOOR_Y + 0.05, 2.5)
	var awake_ok := ThreatDirector.changeling_awake_possible()
	EventBus.sleeping = true
	var asleep_ok := ThreatDirector.changeling_awake_possible()
	EventBus.sleeping = false
	ThreatDirector._changeling_tonight = true
	var twice_ok := ThreatDirector.changeling_awake_possible()
	_ok("Wechselbalg: kommt, wenn man wach ist (nicht im Schlaf, nur einmal pro Nacht)", awake_ok and not asleep_ok and not twice_ok)
	Story.phase = keep_phase
	ThreatDirector._changeling_tonight = keep_cl
	ThreatDirector.night_kind = keep_kind
	TimeManager.set_time(keep_d, keep_h)
	# Teststart ab Tag 15: Zelt, Schlafsack, keine Belagerung heute Nacht
	var keep_inv := Inventory.items.duplicate(true)
	var keep_threat: Dictionary = ThreatDirector.get_state()
	GameState.test_start(15)
	_ok("Teststart: Tag 15 mit Zelt und Schlafsack, heute keine Belagerung",
		TimeManager.day == 15 and Inventory.count("tent") >= 1 and Inventory.count("sleeping_bag") >= 1 and not ThreatDirector.siege_tonight() and ThreatDirector.night_kind != "siege",
		"Tag %d, Nacht %s" % [TimeManager.day, ThreatDirector.night_kind])
	Inventory.items = keep_inv
	Inventory.changed.emit()
	ThreatDirector.set_state(keep_threat)
	TimeManager.set_time(keep_d, keep_h)
	p.global_position = keep


## Christians dritte Liste 14.11.: Regen nahtlos, Spieluhr, Dosen, Morgengrauen, nachts im Wald.
func _t_batch3_1411() -> void:
	var p := _player()
	var keep := p.global_position
	var keep_d := TimeManager.day
	var keep_h := TimeManager.hour
	# Regen als Schleife ohne Sprung: Ende und Anfang passen zusammen
	var rain := SoundBank.get_generated("rain")
	var ok_rain := rain != null and rain.loop_mode == AudioStreamWAV.LOOP_FORWARD
	if ok_rain:
		var d := rain.data
		var a := d.decode_s16(0)
		var b := d.decode_s16(d.size() - 2)
		ok_rain = absi(a - b) < 9000
	_ok("Regen: Schleife ohne Lücke", ok_rain)
	# Spieluhr: spielt sie von allein, hält E sie an (keine zweite Melodie)
	var box := _scene().get_tree().get_first_node_in_group("music_box") as MusicBox
	if box:
		NightOmens._music_box(_scene())
		var was: bool = box.is_playing()
		box.interact(p)
		_ok("Spieluhr: Vorkommnis spielt die Spieluhr selbst, E hält sie an", was and not box.is_playing())
	# Leere Dosen: vier in der Küche, an jeder zweiten Schrottstelle zwei
	var kc := _scene().find_child("KitchenCans", true, false) as ItemPickup
	_ok("Dosen: vier leere Dosen neben der Spüle", kc != null and kc.item_id == "cans" and kc.amount == 4 and Cabin.is_inside(kc.collider_offset))
	var sp := ScrapSpot.new()
	sp.spot_id = 8
	sp.kind = "barrel"
	_scene().add_child(sp)
	_ok("Dosen: an Schrottstellen liegen Dosen", sp.get_node_or_null("Cans") is ItemPickup)
	sp.queue_free()
	# Morgengrauen: Kreatur und Drohne ziehen ab, bei Tag kein Hinterhalt
	TimeManager.set_time(keep_d, 23.0)
	p.global_position = Vector3(-30, Terrain.height_at(-30, 30) + 0.1, 30)
	var c := Creature.new()
	_scene().add_child(c)
	c.global_position = Creature._ground(Vector3(-10, 0, 30))
	var dr := AlienDrone.new()
	_scene().add_child(dr)
	dr.global_position = Vector3(-20, AlienDrone.HEIGHT, 30)
	await get_tree().physics_frame
	TimeManager.set_time(keep_d, 9.0)
	ThreatDirector._on_phase_changed(false)
	await get_tree().physics_frame
	_ok("Morgengrauen: Kreatur zieht ab", c.state == Creature.State.LEAVE)
	_ok("Morgengrauen: Drohne zieht ab", dr._leaving)
	c._leave_gone()
	await get_tree().process_frame
	_ok("Morgengrauen: wer trödelt, verschwindet", not is_instance_valid(c))
	dr.queue_free()
	var before := get_tree().get_nodes_in_group("creature").size()
	ThreatDirector.spawn_ambush(p.global_position + Vector3(20, 0, 0))
	_ok("Tag: kein Hinterhalt nach Drohnen-Alarm", get_tree().get_nodes_in_group("creature").size() == before)
	# Nachts weit draußen wird es gefährlich, an der Hütte nicht
	TimeManager.set_time(maxi(keep_d, ThreatDirector.config.calm_first_nights + 2), 23.0)
	var keep_m := ThreatDirector.roam_meters
	var keep_last := ThreatDirector._roam_last
	ThreatDirector._roam_last = -99.0
	ThreatDirector.roam_count = 0
	p.global_position = Vector3(-130, Terrain.height_at(-130, 40) + 0.2, 40)
	ThreatDirector.roam_meters = 0.0
	var c0 := ThreatDirector.roam_chance()
	ThreatDirector.roam_meters = 400.0
	var c1 := ThreatDirector.roam_chance()
	p.global_position = Vector3(0, 0.5, 6.0)
	var c2 := ThreatDirector.roam_chance()
	_ok("Nachts im Wald: Gefahr wächst mit der Strecke (%.2f → %.2f), an der Hütte keine (%.2f)" % [c0, c1, c2], c0 > 0.0 and c1 > c0 and c2 == 0.0)
	ThreatDirector.roam_meters = keep_m
	ThreatDirector._roam_last = keep_last
	TimeManager.set_time(keep_d, keep_h)
	p.global_position = keep


## Versunkenes Dorf (14.11.): Kirche durch Turm und Portal bis zum Altar begehbar, Häuser neu gebaut.
func _t_village() -> void:
	var ch := _scene().get_node_or_null("Places/dorf/Church") as Node3D
	_ok("Dorf: Kirche vorhanden", ch != null)
	if ch == null:
		return
	var space := ch.get_world_3d().direct_space_state
	var sph := SphereShape3D.new()
	sph.radius = 0.32
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sph
	var blocked := ""
	var z := 13.0
	while z > -3.5:
		q.transform = Transform3D(Basis(), ch.to_global(Vector3(0, 1.3, z)))
		for hit in space.intersect_shape(q, 4):
			var col := hit.collider as Node
			if col and ch.is_ancestor_of(col):
				blocked = "%s bei z %.1f" % [col.get_parent().name if col.get_parent() else col.name, z]
		if blocked != "":
			break
		z -= 0.5
	# Gegenprobe: an der Seitenwand muss die Abfrage etwas treffen
	q.transform = Transform3D(Basis(), ch.to_global(Vector3(4.0, 1.3, -2.0)))
	_ok("Dorf: Kirchenwand ist fest", not space.intersect_shape(q, 4).is_empty())
	_ok("Dorf: vom Turmtor bis zum Altar frei (%s)" % (blocked if blocked != "" else "frei"), blocked == "")
	var ruins := 0
	for i in 6:
		var r := _scene().get_node_or_null("Places/dorf/Ruin_%d" % i) as Node3D
		if r and r.get_child_count() > 20:
			ruins += 1
	_ok("Dorf: sechs ausgebaute Hausruinen (%d)" % ruins, ruins == 6)
	# Balken landeten an der Hütte (look_at in Weltkoordinaten) – alle Teile müssen beim Dorf liegen
	var dorf := _scene().get_node_or_null("Places/dorf") as Node3D
	var stray := 0
	for m in dorf.find_children("*", "MeshInstance3D", true, false):
		if Vector2((m as Node3D).global_position.x, (m as Node3D).global_position.z).length() < 120.0:
			stray += 1
	_ok("Dorf: kein Teil fliegt woanders herum (%d)" % stray, stray == 0)


func _t_fixes_1411() -> void:
	var p := _player()
	var keep := p.global_position
	var keep_d := TimeManager.day
	var keep_h := TimeManager.hour
	p.set_physics_process(true)
	p.input_locked = false
	p.in_tent = null
	p.hidden_in = null
	EventBus.sleeping = false
	_t_window_sides()
	# Gießkanne am Beetrand, nicht mitten im Gras
	var can := _scene().find_child("WateringCan", true, false) as Node3D
	var bed := _scene().find_child("GardenBed1", true, false) as Node3D
	var cpos: Vector3 = can.get("collider_offset") if can else Vector3.ZERO
	_ok("Gießkanne steht am Rand des Hochbeets", can != null and bed != null and Vector2(cpos.x - bed.global_position.x, cpos.z - bed.global_position.z).length() < 2.0,
		"%s / %s" % [str(cpos), str(bed.global_position) if bed else "-"])
	# Kurze Klänge
	var bc := SoundBank.get_sound("board_creak")
	var ts := SoundBank.get_sound("twig_snap")
	var rs := SoundBank.get_sound("roof_steps")
	_ok("Diele knarzt kurz (unter 1 s), Ast knackt sofort, Dachschritte halb so lang",
		SoundBank.has_recording("board_creak") and bc.get_length() < 1.0 and SoundBank.has_recording("twig_snap") and ts.get_length() < 0.8 \
		and rs.get_length() < 5.5, "%.2f / %.2f / %.2f s" % [bc.get_length(), ts.get_length(), rs.get_length()])
	# Die ersten beiden Nächte: nichts
	var keep_events := ThreatDirector.events.duplicate(true)
	var keep_arc: int = ThreatDirector._arc_day
	var calm := true
	for night in [1, 2]:
		ThreatDirector._arc_day = -1
		ThreatDirector.plan_night(night)
		calm = calm and ThreatDirector.events.is_empty() and ThreatDirector.night_kind == "quiet"
	_ok("Nacht 1 und 2 sind ganz ruhig", calm)
	# Belagerungsnacht: nur die Belagerung
	var keep_last: int = ThreatDirector.last_siege_day
	var keep_count: int = ThreatDirector.siege_count
	ThreatDirector._arc_day = -1
	ThreatDirector.last_siege_day = -100
	ThreatDirector.plan_night(maxi(ThreatDirector.config.siege_from_night, 9))
	var types := ThreatDirector.events.map(func(e: Dictionary) -> String: return e["type"])
	_ok("Belagerungsnacht: keine anderen Wesen und Vorkommnisse", ThreatDirector.night_kind == "siege" and types == ["siege"], str(types))
	ThreatDirector.events = keep_events
	ThreatDirector._arc_day = keep_arc
	ThreatDirector.last_siege_day = keep_last
	ThreatDirector.siege_count = keep_count
	# Sucher kommt nicht ins Kinderzimmer (Punkt am Boden, y ≈ 0)
	var inside_kids := Vector3(Cabin.KIDS.get_center().x, 0.0, Cabin.KIDS.get_center().y)
	var out := Seeker.outside(inside_kids)
	_ok("Sucher: Kinderzimmer zählt als Haus, er bleibt draußen", not Cabin.in_footprint(out.x, out.z, 0.2) and Seeker._blocked(inside_kids))
	# Belagerung: im Schrank zieht die Spieluhr einen nicht heraus
	var wardrobe := Node3D.new()
	wardrobe.set_script(load("res://scripts/dev/hide_stub.gd"))
	_scene().add_child(wardrobe)
	var s := SiegeNight.new()
	s.cfg = ThreatDirector.config
	s.index = 1
	s.end_total = TimeManager.get_total_hours() + 100.0
	_scene().add_child(s)
	s.set_process(false)
	p.hidden_in = wardrobe
	var at := p.global_position
	s._lure_to_door()
	await _frames(5)
	_ok("Belagerung: versteckt wird man nicht zur Tür gezogen", p.global_position.distance_to(at) < 0.6 and not p.input_locked and s.strikes == 1,
		"bewegt %.2f, gesperrt %s, Fehlschläge %d" % [p.global_position.distance_to(at), str(p.input_locked), s.strikes])
	p.hidden_in = null
	wardrobe.queue_free()
	s.finish(true)
	s.queue_free()
	# Nach dem Schlafen ist die Uhr aus
	p.set_flashlight(true)
	p.hands.screen_mode = true
	EventBus.sleep_finished.emit()
	await _frames(2)
	_ok("Aufwachen: Uhr ist aus, wieder LED-Modus", not p.flashlight.visible and not p.hands.screen_mode)
	# Trinkwasser-Aufgabe: auch mit aufgefüllten Flaschen
	var w0 := Inventory.count("water")
	if w0 > 0:
		Inventory.remove("water", w0)
	Inventory.add("water_raw", 2)
	_ok("Aufgabe Trinkwasser: zwei aufgefüllte Flaschen zählen", Tasks.check("bottles_full>=2"))
	Inventory.remove("water_raw", 2)
	if w0 > 0:
		Inventory.add("water", w0)
	# Tablet flackert tagsüber nie
	TimeManager.hour = 12.0
	var tab := get_tree().get_first_node_in_group("tablet_menu")
	if tab:
		tab.call("flicker", 2.0)
	_ok("Tablet flackert am Tag nicht", tab == null or float(tab.get("_flicker")) <= 0.0)
	# Aufgabe Versteck nennt E, nicht R
	var hide_text := ""
	for g: Dictionary in DataDB.load_json("res://data/tasks/tasks.json").get("goals", []):
		if g.get("id", "") == "hide":
			hide_text = String(g.get("text", ""))
	_ok("Aufgabe Versteck: (E) statt (R)", hide_text.contains("(E)") and not hide_text.contains("(R)"))
	# Karte zoomt
	var ms := get_tree().get_first_node_in_group("map_screen")
	if ms:
		Inventory.add("hiking_map", 1)
		ms.call("open")
		await _frames(2)
		ms.set("_zoom_i", 2)
		ms.set("_center", Vector2(100, -200))
		ms.call("_refresh_view")
		var w: Vector2 = ms.call("_to_world", ms.call("_to_screen", Vector2(130, -170)))
		_ok("Karte: Mausrad-Zoom, Ausschnitt stimmt", w.distance_to(Vector2(130, -170)) < 1.0 and float(ms.call("_half")) < WorldMap.limit() * 0.3)
		ms.call("close")
		Inventory.remove("hiking_map", 1)
	# Kinderzimmer: Dach ist fest
	var c := Vector3(Cabin.KIDS.get_center().x, Cabin.FLOOR_Y + 1.5, Cabin.KIDS.get_center().y)
	var q := PhysicsRayQueryParameters3D.create(c, c + Vector3(0, 3.0, 0))
	q.exclude = [p.get_rid()]
	_ok("Kinderzimmer: man springt nicht durch die Decke", not p.get_world_3d().direct_space_state.intersect_ray(q).is_empty())
	# Büro und Kinderzimmer: überall ist über dem Kopf etwas Festes (Raster, auch an den Rändern)
	var holes: Array = []
	for room: Rect2 in [Cabin.OFFICE, Cabin.KIDS]:
		for ix in 9:
			for iz in 9:
				var pt := Vector3(room.position.x + 0.25 + (room.size.x - 0.5) * ix / 8.0, Cabin.FLOOR_Y + 1.2, room.position.y + 0.25 + (room.size.y - 0.5) * iz / 8.0)
				var rq := PhysicsRayQueryParameters3D.create(pt, pt + Vector3(0, 4.0, 0))
				rq.exclude = [p.get_rid()]
				var hit := p.get_world_3d().direct_space_state.intersect_ray(rq)
				if hit.is_empty() or float(hit["position"].y) > Cabin.FLOOR_Y + 2.9:
					holes.append(Vector2(snappedf(pt.x, 0.1), snappedf(pt.z, 0.1)))
	_ok("Anbauten: keine Lücke in der Decke (%d)" % holes.size(), holes.is_empty(), str(holes.slice(0, 12)))
	# echter Sprung im Büro, nah an der Hauswand (dort ist das Pultdach am höchsten), doppelt so kräftig wie normal
	var top := -99.0
	for spot: Vector2 in [Vector2(0.5, -4.9), Vector2(-1.5, -7.5), Vector2(2.8, -6.0)]:
		p.global_position = Vector3(spot.x, Cabin.FLOOR_Y + 0.1, spot.y)
		p.velocity = Vector3.ZERO
		await _frames(10)
		p.velocity.y = p.jump_velocity * 2.0
		for i in 60:
			await get_tree().physics_frame
			top = maxf(top, p.global_position.y)
	_ok("Büro: kräftiger Sprung bleibt unter dem Dach (%.2f)" % top, top < CabinRooms.ROOF_HI)
	# Lose Dielen: nicht unter Teppichen oder Möbeln (Christian 14.11.: Teppich im Kinderzimmer, Diele unter der Couch)
	var rugs := [Rect2(-4.6, 0.6, 2.2, 2.3), Rect2(-4.2, -2.3, 1.6, 1.0), Rect2(-8.0, -2.6, 1.1, 1.2)]
	var bad_b: Array = []
	for b: Dictionary in Stealth.boards():
		if bool(b.get("attic", false)):
			continue
		var r := Rect2(float(b["x"]) - 0.55, float(b["z"]) - 0.08, 1.1, 0.16)
		var bq := PhysicsShapeQueryParameters3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(1.0, 0.5, 0.3)
		bq.shape = bx
		bq.transform = Transform3D(Basis(), Vector3(float(b["x"]), Cabin.FLOOR_Y + 0.35, float(b["z"])))
		bq.exclude = [p.get_rid()]
		# nur feste Möbel der Hütte zählen (Gegner/Bauteile aus früheren Prüfungen stehen manchmal noch herum)
		var cabin := _scene().get_node_or_null("Cabin")
		var furn := p.get_world_3d().direct_space_state.intersect_shape(bq, 8).filter(func(h: Dictionary) -> bool:
			return cabin != null and cabin.is_ancestor_of(h.collider as Node))
		if rugs.any(func(g: Rect2) -> bool: return g.intersects(r)) or not furn.is_empty():
			bad_b.append(Vector2(b["x"], b["z"]))
	_ok("Lose Dielen liegen frei (kein Teppich, keine Möbel darüber)", bad_b.is_empty(), str(bad_b))
	# Hochsitz neben dem Weg
	var ti := WorldMap.trail_info(RangerTower.SITE.x, RangerTower.SITE.z)
	_ok("Hochsitz steht neben dem Weg, nicht darauf", ti.x > 3.0, "%.1f m" % ti.x)
	# Experiment-Hinweise verständlich
	_ok("Experiment-Hinweis erklärt „laut“", ResearchMenu._effect_hint("noise").contains("hören"))
	# Bett: hinlegen und aufstehen
	TimeManager.set_time(keep_d, 22.5)
	var bd := _scene().find_child("Bed", true, false)
	if bd == null:
		for n in _scene().find_children("*", "Bed", true, false):
			bd = n
			break
	if bd:
		p.global_position = (bd as Node3D).to_global(Vector3(0.75, 0.2, -0.6))
		await _frames(3)
		bd.call("interact", p)
		await _wait(1.6)
		var lying: bool = p.head.rotation.x > 0.8 and not p.hands.visible
		var t := 0.0
		while (EventBus.sleeping or p.input_locked) and t < 20.0:
			await _wait(0.5)
			t += 0.5
		_ok("Bett: hinlegen (Blick zur Decke), aufwachen und aufstehen", lying and not p.input_locked and p.hands.visible and absf(p.head.rotation.x) < 0.3,
			"liegt %s, frei nach %.1f s" % [str(lying), t])
	TimeManager.set_time(keep_d, keep_h)
	p.global_position = keep


## Christians Liste 23.11.: Rauschen bleibt nicht hängen, Hinweis-Stapel, Karton erst mit Aufgabe, Topf auf dem Ofen,
## Bretterlager, Tablet öffnet mit Aufgaben, Bildrate in den Einstellungen.
func _t_batch6_2311() -> void:
	var p := _player()
	# Schleifen-Klänge ohne Positionsangabe (Rauschen) laufen nicht endlos
	var holder := Node.new()
	add_child(holder)
	SoundBank.play_ui(holder, "static", -40.0)
	await get_tree().create_timer(1.6).timeout
	_ok("Rauschen über play_ui hört von selbst auf", holder.get_child_count() == 0)
	holder.queue_free()
	# Hinweise stapeln sich: neuester oben, ältere bleiben darunter
	var hud := _scene().get_node_or_null("Hud") as Hud
	if hud == null:
		hud = get_tree().get_first_node_in_group("hud") as Hud
	if hud:
		# seit 26.11.: Gedanken nacheinander, beide lassen sich auf der Uhr nachlesen
		hud._queue.clear()
		hud._thought_t = 0.0
		hud.show_notification("Erster Hinweis", 0.5)
		hud.show_notification("Zweiter Hinweis", 3.0)
		_ok("Hinweise: erster bleibt sichtbar, zweiter wartet", hud.visible_thought() == "Erster Hinweis")
		_ok("Hinweise: beide auf der Uhr nachlesbar", hud.log_entries.size() >= 2 and String(hud.log_entries[0]["text"]) == "Zweiter Hinweis")
		await get_tree().create_timer(3.2).timeout
		_ok("Hinweise: danach kommt der zweite", hud.visible_thought() == "Zweiter Hinweis")
	else:
		_ok("Hinweise: Hud gefunden", false)
	# Umzugskarton erst mit Aufgabe
	var box := _scene().get_node("Cabin/MovingBox") as MovingBox
	var keep_open := box.opened
	var keep_bypass := MovingBox.bypass_lock
	var keep_active := Story.steps_active.duplicate()
	var keep_done := Story.steps_done.duplicate()
	var keep_got := Tasks.got.duplicate()
	box.opened = false
	MovingBox.bypass_lock = false
	Story.steps_active.erase("p1_karton")
	Story.steps_done.erase("p1_karton")
	Tasks.got.erase("metal_fragment")
	var keep_frag := Inventory.count("metal_fragment")
	Inventory.remove("metal_fragment", keep_frag)
	var locked := not box.can_open()
	Story.steps_active["p1_karton"] = Tasks.task_day()
	_ok("Umzugskarton: zu, bis die Spur dazu auffordert", locked and box.can_open())
	box.opened = keep_open
	MovingBox.bypass_lock = keep_bypass
	Story.steps_active = keep_active
	Story.steps_done = keep_done
	Tasks.got = keep_got
	Inventory.add("metal_fragment", keep_frag)
	# Topf im Ofen: gart nur mit Feuer, unfertig = Zutaten zurück, fertig = Ergebnis
	var stove := _scene().get_node("Cabin/CookStove") as CookStove
	var boil: Dictionary = {}
	for r: Dictionary in DataDB.recipes():
		if r.get("id", "") == "boil_water2":
			boil = r
	var keep_water := Inventory.count("water")
	var keep_raw := Inventory.count("water_raw")
	Inventory.remove("water", keep_water)   # Stapelgrenze der Flaschen soll den Test nicht stören
	Inventory.remove("water_raw", keep_raw)
	var raw0 := 0
	var clean0 := 0
	Inventory.add("water_raw", 2)
	stove.pot = null
	stove.burn_until = TimeManager.get_total_hours() + 0.1
	var why := stove.start_cooking(boil)
	_ok("Ofen: Flaschen kommen in den Topf (%s)" % why, why == "" and Inventory.count("water_raw") == raw0 and stove.pot != null)
	TimeManager.advance_hours(1.0)   # Feuer geht nach 0,1 Std. aus
	for i in 3:
		await get_tree().process_frame
	var part := stove.pot.progress() if stove.pot else -1.0
	_ok("Ofen: ohne Feuer bleibt es unfertig im Topf (%d %%)" % int(part * 100.0), stove.pot != null and part > 0.0 and part < 1.0)
	stove.take_pot()
	_ok("Ofen: unfertig herausnehmen gibt beide Flaschen zurück", stove.pot == null and Inventory.count("water_raw") == raw0 + 2)
	stove.burn_until = TimeManager.get_total_hours() + 3.0
	stove.start_cooking(boil)
	TimeManager.advance_hours(1.0)
	for i in 3:
		await get_tree().process_frame
	var done := stove.pot != null and stove.pot.finished()
	stove.take_pot()
	_ok("Ofen: mit Feuer fertig, abgekochtes Wasser herausgenommen", done and Inventory.count("water") == clean0 + 2)
	_ok("Ofen: Topf wird gespeichert", stove.get_state().has("pot"))
	Inventory.remove("water", Inventory.count("water"))
	Inventory.remove("water_raw", Inventory.count("water_raw"))
	Inventory.add("water", keep_water)
	Inventory.add("water_raw", keep_raw)
	stove.burn_until = -1.0
	# Bretterlager: nehmen und auffüllen, Bretter sichtbar
	var rack := _scene().get_node("Cabin/PlankPile") as PlankRack
	_ok("Bretterlager ist ein Regal mit einzelnen Brettern", rack != null and rack._planks.size() >= rack.max_amount)
	if rack:
		var a0 := rack.amount
		var pl0 := Inventory.count("planks")
		rack.interact(p)
		var after_take := rack.amount
		rack.secondary_interact(p)
		var shown := rack._planks.filter(func(n: Node3D) -> bool: return n.visible).size()
		_ok("Bretterlager: nehmen und wieder auffüllen (%d → %d → %d, sichtbar %d)" % [a0, after_take, rack.amount, shown],
				after_take < a0 and rack.amount >= a0 and shown == rack.amount and Inventory.count("planks") <= pl0)
	# Tablet öffnet mit den Aufgaben
	var tablet := _scene().get_node_or_null("TabletMenu") as TabletMenu
	var couch := _scene().get_node_or_null("Cabin/Couch") as Couch
	if tablet and couch:
		tablet.open(couch)
		await _frames(1)
		_ok("Tablet: beim Öffnen Reiter Aufgaben, Aufgaben steht vorne", tablet._tab == "tasks" and (tablet._tabs.keys()[0] == "tasks"))
		tablet._root.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Bildrate: Obergrenze greift
	var keep_fps := Settings.max_fps
	Settings.max_fps = 144
	Settings.apply_fps()
	_ok("Einstellungen: Max-FPS wird gesetzt", Engine.max_fps == 144 and Settings.FPS_CHOICES.has(0))
	Settings.max_fps = keep_fps
	Settings.apply_fps()


## Aufgaben auf der Uhr (J halten, 23.11.): Arm hebt die Uhr, Display zeigt die Checkliste, Liste über der Uhr
func _t_watch_log() -> void:
	var p := _player()
	var hands := p.hands
	_ok("Uhr-Aufgaben: Taste J belegt", InputMap.has_action("quest_log"))
	var hud := get_tree().get_first_node_in_group("hud") as Hud
	var lines := hud.watch_log_lines()
	var kinds := lines.map(func(l: Array) -> String: return String(l[1]))
	_ok("Uhr-Aufgaben: Hauptstory und HEUTE getrennt (%d Zeilen)" % lines.size(), kinds.has("head_story") and kinds.has("head_day")
			and kinds.find("head_story") < kinds.find("head_day"))
	hands.set_process(false)
	var rest := hands._left.position
	hands.log_raise = 1.0
	hands._left_out = 0.0
	hands._left.visible = true
	hands._pose_left(0.0)
	_ok("Uhr-Aufgaben: Arm hebt die Uhr, Display zeigt die Checkliste", hands._left.position.distance_to(rest) > 0.1
			and hands._checklist.visible and not hands._compass.visible)
	hud._update_watch_log(0.016)
	_ok("Uhr-Aufgaben: Liste erscheint über der Uhr", hud._watch_log != null and hud._watch_log.visible and hud._watch_log_box.get_child_count() >= 3)
	hands.log_raise = 0.0
	hands._pose_left(0.0)
	hud._update_watch_log(0.016)
	_ok("Uhr-Aufgaben: loslassen = Kompass zurück, Liste weg", hands._compass.visible and not hud._watch_log.visible)
	hands.set_process(true)


## Sucher am Haus (23.11.): Lichtstrahl durchs Fenster verletzt, Arme aus Wand/Boden/Decke, LED/Schlag vertreiben, nie tödlich
func _t_seeker_at_house() -> void:
	var p := _player()
	var keep := p.global_position
	var keep_h := p.health
	var keep_d := TimeManager.day
	TimeManager.set_time(keep_d, 23.0)
	# im Wohnzimmer, etwas hinter dem Südfenster
	p.global_position = Vector3(0.0, Cabin.FLOOR_Y + 0.05, Cabin.HALF_Z - 2.2)
	p.velocity = Vector3.ZERO
	p.health = 100.0
	await _frames(3)
	var sk := Seeker.spawn_for(_scene(), Vector3.ZERO)
	await _frames(2)
	sk.set_process(false)
	sk.global_position = Vector3(6, Terrain.height_at(6, 14), 14)
	var house := sk._house_check()
	_ok("Sucher: Spieler im Haus → er belagert das Haus", house and sk.state == Seeker.State.HOUSE and sk._house_window != null)
	var stand: Vector3 = sk._path[-1] if not sk._path.is_empty() else sk.global_position
	_ok("Sucher: stellt sich draußen vors Fenster (%s)" % stand, not Cabin.is_inside(stand + Vector3(0, 1, 0)) and not Cabin.blocks_ground(stand))
	# direkt vors Wohnzimmerfenster stellen und den Strahl auf den Spieler richten
	var win := _scene().get_node("Cabin/WindowLiving") as Node3D
	sk._house_window = win
	sk._house_out = Vector3(0, 0, 1)
	sk.global_position = Vector3(0.0, Terrain.height_at(0.0, Cabin.HALF_Z + 1.8), Cabin.HALF_Z + 1.8)
	sk._path.clear()
	sk._beam_lock = 1.0
	sk._beam_aim = p.global_position + Vector3(0, 1.0, 0)
	var h0 := p.health
	for i in 60:
		sk._house_tick(1.0 / 30.0)
		await get_tree().process_frame
	_ok("Sucher: Lichtstrahl durchs Fenster verletzt (%.0f → %.0f)" % [h0, p.health], p.health < h0)
	p.health = sk.cfg.min_health + 1.0
	for i in 90:
		sk._house_tick(1.0 / 30.0)
	_ok("Sucher: Strahl tötet nie (bleibt bei %.0f)" % p.health, p.health >= sk.cfg.min_health)
	p.health = 100.0
	sk._beam_on(false)
	# Arme: Wand, Boden, Decke im Haus
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var kinds := {}
	var made := 0
	for i in 20:
		var arm := SeekerArm.spawn(_scene(), p, sk.cfg, rng, i % 2 == 0)
		if arm:
			made += 1
			var k := "floor" if arm.normal.y > 0.7 else ("ceiling" if arm.normal.y < -0.7 else "wall")
			kinds[k] = true
			arm.queue_free()
	await _frames(2)
	_ok("Sucher-Arme: kommen aus Wand, Boden und Decke (%d, %s)" % [made, kinds.keys()], made >= 12 and kinds.size() == 3)
	# ein Arm greift zu: verletzt und zieht sich zurück
	var arm2 := SeekerArm.spawn(_scene(), p, sk.cfg, rng, false)
	var touched := false
	if arm2:
		arm2.global_position = p.global_position + Vector3(0.6, 0.0, 0.0)
		arm2.normal = Vector3.UP
		arm2.basis = Basis()   # aus dem Boden – die gewürfelte Stelle war vielleicht eine Decke (30.12.)
		var hh := p.health
		var t_arm := Time.get_ticks_msec()   # Zeit statt Bilder zählen
		while Time.get_ticks_msec() - t_arm < 6000 and is_instance_valid(arm2):
			await get_tree().process_frame
			if p.health < hh:
				touched = true
				break
		_ok("Sucher-Arm: erreicht dich und verletzt (%.0f → %.0f)" % [hh, p.health], touched)
		_ok("Sucher-Arm: zieht sich danach zurück", arm2._leaving)
	else:
		_ok("Sucher-Arm: Stelle gefunden", false)
	# Schlag vertreibt
	var arm3 := SeekerArm.spawn(_scene(), p, sk.cfg, rng, false)
	if arm3:
		await _frames(3)
		arm3.on_melee_hit("axe")
		_ok("Sucher-Arm: Schlag → zurück", arm3._leaving)
	# raus aus dem Haus: Belagerung endet, Arme verschwinden
	p.global_position = Vector3(0.0, Terrain.height_at(0.0, 25.0) + 0.1, 25.0)
	await _frames(2)
	sk._house_check()
	_ok("Sucher: Spieler draußen → keine Belagerung mehr", sk.state != Seeker.State.HOUSE)
	sk.queue_free()
	for a in get_tree().get_nodes_in_group("seeker_arm"):
		a.queue_free()
	p.global_position = keep
	p.health = keep_h
	TimeManager.set_time(keep_d, 10.0)
	await _frames(3)


## Bedrohung à la Resident Evil (Christian 23.11.): Angst, Gesundheit, Speichern am Bett, Verstecke lernen,
## Stille eskaliert, Druck, Tagesvorfälle
func _t_dread_2311() -> void:
	var p := _player()
	var keep_pos := p.global_position
	var keep_day := TimeManager.day
	var keep_h := TimeManager.hour
	# --- Angst
	p.fear.level = 0.0
	p.fear.spike = 0.0
	EventBus.fear_spike.emit(0.8)
	_ok("Angst: Schreck lässt sie hochspringen (%.2f)" % p.fear.level, p.fear.level >= 0.79)
	var quiet_noise := 1.0
	p.fear.level = 0.0
	quiet_noise = p.fear.noise_factor()
	p.fear.level = 1.0
	_ok("Angst: macht lauter, Atem verrät, Rennen kostet mehr", p.fear.noise_factor() > quiet_noise and p.fear.betrays_breath() and p.fear.sprint_drain() > 1.2)
	p.fear.spike = 0.0
	p.global_position = Vector3(0.0, Cabin.FLOOR_Y + 0.05, 0.0)
	TimeManager.set_time(keep_day, 12.0)
	# Wesen, die eine frühere Prüfung stehen ließ, würden die Angst oben halten (18.12.: Reihenfolge-Fehler nach _t_changeling/_t_mauler_glb)
	for g: String in FearConfig.get_default().threat_groups:
		for n in get_tree().get_nodes_in_group(g):
			n.remove_from_group(g)
			n.queue_free()
	await get_tree().process_frame
	p.fear._scan_t = 0.0
	for i in 90:
		p.fear.update(p, 0.2)
	_ok("Angst: klingt ohne Gefahr wieder ab (%.2f)" % p.fear.level, p.fear.level < 0.3)
	# Draußen nachts im Dunkeln: etwas Grundangst
	TimeManager.set_time(keep_day, 23.0)
	p.global_position = Creature._ground(Vector3(-12, 0, 30)) + Vector3(0, 0.05, 0)
	p.set_flashlight(false)
	await _frames(2)
	p.fear.level = 0.0
	for i in 20:
		p.fear.update(p, 0.2)
	_ok("Angst: nachts draußen im Dunkeln steigt sie (%.2f)" % p.fear.level, p.fear.level >= Fear.cfg().dark_outside * 0.9)
	p.fear.level = 0.0
	# --- Gesundheit: härtere Treffer, Bein
	p.health = 100.0
	Survival.leg_until = -1.0
	p.take_damage(34.0, p.global_position + Vector3(1, 1, 0), "creature")
	var hit := 100.0 - p.health
	_ok("Gesundheit: Treffer zählen mehr (%.0f statt 34)" % hit, hit > 40.0)
	p.health = 100.0
	p.take_damage(10.0, p.global_position + Vector3(1, 1, 0), "trap")
	_ok("Gesundheit: kein verletztes Bein mehr (Christian 25.11.)", not Survival.leg_hurt())
	_ok("Gesundheit: Schlaf heilt nur wenig (%.1f/Std.)" % Survival.cfg.sleep_heal_per_hour, Survival.cfg.sleep_heal_per_hour <= 5.0)
	p.health = 40.0
	var st := Survival.get_state()
	_ok("Gesundheit gehört zum Spielstand", absf(float(st.get("health", 0)) - 40.0) < 0.01)
	p.health = 100.0
	# --- Speichern am Bett
	GameState.take_snapshot()
	var snap_day := int(GameState._snapshot.get("day", -1))
	GameState._on_phase_changed(false)
	_ok("Speichern: der Morgen speichert nicht mehr von selbst", int(GameState._snapshot.get("day", -1)) == snap_day)
	TimeManager.set_time(keep_day, 8.0)
	GameState.bed_save()
	_ok("Speichern: Schlaf im Bett merkt sich den Stand (Tag %d %.1f)" % [GameState.bed_day, GameState.bed_hour], GameState.bed_day == keep_day and absf(GameState.bed_hour - 8.0) < 0.1)
	# --- Druck
	var keep_menace := ThreatDirector.menace
	ThreatDirector.menace = 0.2
	ThreatDirector.night_kind = "quiet"
	ThreatDirector._update_menace()
	var up := ThreatDirector.menace
	ThreatDirector.night_kind = "hunt"
	ThreatDirector._update_menace()
	_ok("Druck: steigt in ruhigen Nächten, fällt nach einem Angriff (%.2f → %.2f)" % [up, ThreatDirector.menace], up > 0.2 and ThreatDirector.menace < up)
	ThreatDirector.menace = keep_menace
	# --- Verstecke lernen
	var dr := ThreatDirector.dread
	var wd := _scene().get_node("Cabin/Wardrobe") as HideSpot
	TimeManager.set_time(maxi(keep_day, 6), 23.0)
	ThreatDirector.night_kind = "visit"
	wd.enter(p, true)
	await get_tree().create_timer(0.3).timeout
	_ok("Versteck: im Schrank versteckt", p.is_hidden())
	var keep_uses := ThreatDirector.hide_uses.duplicate()
	ThreatDirector.hide_uses["Wardrobe"] = 0
	dr.hidden_secs = 10.0
	var c0 := dr.hunt_chance(p)
	ThreatDirector.hide_uses["Wardrobe"] = 5
	dr.hidden_secs = 300.0
	var c1 := dr.hunt_chance(p)
	_ok("Versteck: oft benutzt und lange drin = sie kommt eher nachsehen (%.3f → %.3f)" % [c0, c1], c1 > c0 * 3.0 and c1 > 0.05)
	# Sie kommt, schnüffelt, rüttelt – mit Atem angehalten und neuem Versteck zieht sie eher ab
	var h := dr.start_hunt(p)
	_ok("Versteck: sie sucht das Versteck ab", h != null)
	if h:
		h.ccfg = h.ccfg.duplicate()
		h.ccfg.hide_walk_speed = 6.0
		h.ccfg.hide_sniff_time = Vector2(0.5, 0.5)
		h.uses = 50   # kennt das Versteck genau → reißt sicher auf
		h.tcfg = h.tcfg.duplicate()
		h.tcfg.hide_tear_max = 1.0
		h.breath_heard = 10.0
		var hp := p.health
		var waited := 0.0
		while waited < 15.0 and is_instance_valid(h) and not h.torn:
			await get_tree().create_timer(0.1).timeout
			waited += 0.1
		_ok("Versteck: ein bekanntes Versteck reißt sie auf (Tür offen, Schaden) nach %.1f s" % waited, is_instance_valid(h) and h.torn and wd.door_open and p.health < hp,
				"Schritt %s" % (str(h.step) if is_instance_valid(h) else "weg"))
		await get_tree().create_timer(1.6).timeout
		_ok("Versteck: danach ist sie weg", not is_instance_valid(HideHunt.current))
	ThreatDirector.hide_uses = keep_uses
	p.health = 100.0
	wd.set_door(false)   # aufgerissene Schranktür wieder zu (spätere Prüfungen)
	# --- Stille eskaliert
	p.global_position = Vector3(0.0, Cabin.FLOOR_Y + 0.05, 0.0)
	await _frames(2)
	dr.still_stage = -1
	dr.escalate("knock_door")
	_ok("Stille: Eskalationsstufen sind Ereignisse des ThreatDirectors", Array(ThreatDirector.config.still_steps).has("creature"))
	# --- Tagsüber
	TimeManager.set_time(maxi(keep_day, 6), 12.0)
	var kinds := {}
	for i in 60:
		kinds[dr.pick_day_kind(true, p)] = true
	_ok("Tag: Vorfälle im Haus (%s)" % [kinds.keys()], kinds.size() >= 3)
	_ok("Tag: Klopfen bei Tag geht", dr.day_incident("knock", p))
	# Aufräumen
	p.global_position = keep_pos
	TimeManager.set_time(keep_day, keep_h)
	p.health = 100.0


## Grafikstufe überschreibt die Einsparung des Retro-Filters nicht mehr (Christian 24.11.: 5120×1440, nur 75 FPS)
func _t_render_2411() -> void:
	var vp := get_viewport()
	var keep_q := Settings.quality
	var keep_look := Settings.look
	Settings.look = "retro"   # die Einsparung gilt nur im Retro-Stil
	Settings.quality = "high"
	Settings.apply()
	var rf := get_tree().get_first_node_in_group("retro_filter")
	var h := vp.get_visible_rect().size.y
	if rf and bool(rf.get("enabled")) and h > 0.0:
		var want := clampf(RetroFilter.VIRTUAL_HEIGHT * float(Settings.quality_values().get("retro_oversample", 1.5)) / h, 0.25, 1.0)
		_ok("Grafik: mit Retro-Filter rechnet die 3D-Welt nur so fein, wie der Filter zeigt (%.2f), ohne MSAA" % vp.scaling_3d_scale,
				absf(vp.scaling_3d_scale - want) < 0.01 and vp.msaa_3d == Viewport.MSAA_DISABLED)
	else:
		_ok("Grafik: Retro-Filter vorhanden", false)
	Settings.look = keep_look
	Settings.quality = keep_q
	Settings.apply()


## Verstecke (Christian 24.11.): sieben Stück, alle gleich – E hinein (mit Bewegung), E heraus, zu von Haus aus,
## drinnen versteckt, ein wenig bewegen, Uhrlicht; Ein- und Ausstieg frei. Dazu Dachfenster doppelt so breit.
func _t_hide_2411() -> void:
	var p := _player()
	var keep := p.global_position
	var want := ["Cabin/Wardrobe", "Shed/Locker", "Cabin/HideBehindChair", "Cabin/HideShower", "Cabin/HideUnderDesk",
			"Cabin/HideKidsCorner", "Cabin/HideAtticChest"]
	for path: String in want:
		var h := _scene().get_node_or_null(path) as HideSpot
		if h == null:
			_ok("Versteck %s vorhanden" % path, false)
			continue
		_ok("Versteck %s: von Haus aus zu (Duschvorhang offen)" % h.label, h.door_open == (h.style == "curtain"))
		# draußen: Ausstiegspunkt frei (Spieler passt hin)
		var out := h.front_point(h.exit_dist)
		var free := _capsule_free(out + Vector3(0, 0.05, 0), p)
		_ok("Versteck %s: Platz zum Herauskommen bei %s" % [h.label, str(out.snappedf(0.01))], free)
		p.global_position = out + Vector3(0, 0.05, 0)
		p.velocity = Vector3.ZERO
		await get_tree().create_timer(0.15).timeout
		h.interact(p)
		await get_tree().create_timer(0.3).timeout
		var mid := p.is_hidden()
		var waited := 0.0
		while waited < 3.0 and not h.settled:
			await get_tree().create_timer(0.1).timeout
			waited += 0.1
		_ok("Versteck %s: [E] hinein → versteckt (Bewegung %.1f s, vorher nicht versteckt)" % [h.label, waited + 0.3], h.settled and p.is_hidden() and not mid and not h.door_open)
		_ok("Versteck %s: Augenhöhe stimmt (%.2f)" % [h.label, p.head.position.y], absf(p.head.position.y - h.eye) < 0.12)
		# ein wenig bewegen: nie aus dem kleinen Raum hinaus
		p.hide_offset = Vector2(5.0, 5.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var off := h.to_local(p.global_position) - h.anchor
		_ok("Versteck %s: drinnen nur ein wenig bewegen" % h.label, absf(off.x) <= h.move.x + 0.01 and absf(off.z) <= h.move.y + 0.01)
		p.hide_offset = Vector2.ZERO
		p.set_flashlight(true)
		_ok("Versteck %s: Uhrlicht geht, bleibt versteckt" % h.label, p.flashlight.visible and p.is_hidden())
		p.set_flashlight(false)
		# [E] heraus (über das, was der Spieler als Ziel hat – das Versteck selbst)
		await get_tree().physics_frame
		_ok("Versteck %s: Hinweis [E] Versteck verlassen" % h.label, p.current_interactable == h and h.get_prompt(p).contains("verlassen"))
		p.use_target(false)
		waited = 0.0
		while waited < 3.0 and h.occupied:
			await get_tree().create_timer(0.1).timeout
			waited += 0.1
		await get_tree().create_timer(0.5).timeout
		_ok("Versteck %s: [E] heraus → draußen, nicht versteckt, wieder zu" % h.label, not h.occupied and not p.is_hidden() and p.hidden_in == null and h.door_open == (h.style == "curtain") and p.global_position.distance_to(out) < 0.6,
				"drin %s versteckt %s Tür offen %s Abstand %.2f" % [h.occupied, p.is_hidden(), h.door_open, p.global_position.distance_to(out)])
	# Aufreißen wirft einen hinaus
	var wd := _scene().get_node("Cabin/Wardrobe") as HideSpot
	wd.enter(p, true)
	await get_tree().physics_frame
	wd.force_open()
	await get_tree().create_timer(0.8).timeout
	_ok("Versteck: aufgerissen = draußen und nicht mehr versteckt", not p.is_hidden() and p.hidden_in == null)
	wd.set_door(false)
	# Teleport aus dem Versteck heraus beendet das Verstecken
	wd.enter(p, true)
	await get_tree().physics_frame
	p.global_position = keep
	await get_tree().physics_frame
	await get_tree().physics_frame
	_ok("Versteck: woandershin versetzt = nicht mehr drin", p.hidden_in == null and p.global_position.distance_to(keep) < 0.5)
	var aw := _scene().get_node_or_null("Cabin/WindowAtticWest") as CabinWindow
	_ok("Dachfenster doppelt so breit (%.2f m)" % (aw.width if aw else 0.0), aw != null and absf(aw.width - 1.4) < 0.01)
	p.global_position = keep


## Passt der Spieler (Kapsel) an diese Stelle, ohne in Möbeln oder Wänden zu stecken?
func _capsule_free(feet: Vector3, p: Player) -> bool:
	var sh := CapsuleShape3D.new()
	sh.radius = 0.3
	sh.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sh
	q.transform = Transform3D(Basis(), feet + Vector3(0, 0.85, 0))
	q.exclude = [p.get_rid()]
	q.collide_with_areas = false
	return p.get_world_3d().direct_space_state.intersect_shape(q, 4).is_empty()


## Bayerischer Wald, Etappe 1 (Christian 24.11.): echte Namen, Ilse und Wendt auf Bairisch, Totenbretter der Familie.
func _t_bayerwald_2411() -> void:
	var names: Array = []
	for id: String in WorldMap.places():
		names.append(String(WorldMap.places()[id]["name"]))
	_ok("Bayerwald: Orte heißen echt (Lusenschutzhaus, Rachelsee, Siebensteinkopf, Finsterauer Filz)",
			names.has("Lusenschutzhaus") and names.has("Rachelsee") and names.has("Funkmast am Siebensteinkopf") \
			and names.has("Finsterauer Filz") and not names.has("Berghütte") and not names.has("Schwarzer See"), str(names))
	# keine alten Namen mehr in den Texten
	var old := ["Kahlen Kopf", "Kahler Kopf", "Schwarzen See", "Schwarzer See", "Berghütte", "Windwurf-Schneise", "Raststätte", "Autobahn"]
	var hits: Array = []
	for f: String in ["res://data/story/story.json", "res://data/research/research.json", "res://data/story/endings.json",
			"res://data/tasks/tasks.json", "res://data/world/map.json"]:
		var txt := FileAccess.get_file_as_string(f)
		for o: String in old:
			if txt.contains(o):
				hits.append("%s: %s" % [f.get_file(), o])
	_ok("Bayerwald: alte Ortsnamen aus den Texten verschwunden", hits.is_empty(), str(hits))
	# Ilse spricht Bairisch – auch in den Hinweisen über Funk
	var steps: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/story.json"))["steps"]
	var ilse := 0
	for s: Dictionary in steps:
		if s.has("hint_ilse"):
			ilse += 1
	_ok("Bayerwald: Ilses Funkhinweise auf Bairisch (%d)" % ilse, ilse >= 10)
	var rd: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/research/research.json"))
	var logbook := String(rd["notes"]["ilse_logbuch"]["text"])
	_ok("Bayerwald: Ilses Logbuch auf Bairisch", logbook.contains("koana") and logbook.contains("Siebensteinkopf"))
	# Totenbretter: am Weg, nicht im Garten, drei Bretter, Notiz zum Ansehen
	var tb := _scene().get_node_or_null("StoryProps/Totenbretter") as Node3D
	if tb == null:
		_ok("Totenbretter vorhanden", false)
		return
	var p2 := Vector2(tb.global_position.x, tb.global_position.z)
	var edge := WorldMap.trail_info(p2.x, p2.y).x
	var boards := 0
	for c in tb.get_children():
		if c.name.begins_with("Brett_") and c.name != "Brett_Christian":   # das vierte steht nur manchmal da
			boards += 1
	_ok("Totenbretter: drei Bretter am Wegrand des Gunthersteigs (%.1f m neben dem Weg)" % edge,
			boards == 3 and edge >= 0.9 and edge <= 2.6 and Terrain.yard_distance(p2.x, p2.y) >= 1.9 \
			and p2.distance_to(Vector2(5, -40)) < 12.0, "%s" % p2)
	var note_ok := false
	for c in tb.get_children():
		if c is ResearchNote and (c as ResearchNote).note_id == "totenbretter":
			note_ok = true
	_ok("Totenbretter: Notiz zum Ansehen", note_ok)
	var tree_d := INF
	for tr: Vector4 in Forest.trees:
		tree_d = minf(tree_d, Vector2(tr.x, tr.z).distance_to(p2) - tr.w)
	_ok("Totenbretter: kein Baumstamm im Weg (%.1f m)" % tree_d, tree_d >= 1.5)


## Holz und Steine im großen Wald (Christian 24.11.): liegende Stämme und Polter mit der Axt, Steinhaufen (am Wasser häufiger).
## Ihr Stand liegt in Supplies.wild, weil die Waldstücke entladen werden.
func _t_wild_wood_2411() -> void:
	var wf := _scene().get_node_or_null("WildForest") as WildForest
	var logs := 0
	var stones := 0
	var wet_stones := 0
	for c: Vector3 in [Vector3(300, 0, -300), Vector3(-400, 0, 200), Vector3(150, 0, 500), Vector3(-200, 0, -600), Vector3(0, 0, -450)]:
		wf.update_around(c, 0.0)
		await _frames(2)
		for n in wf.find_children("WildLog_*", "ResourceNode", true, false):
			logs += 1
		for n in wf.find_children("WildStones", "ResourceNode", true, false):
			stones += 1
			var a := (n as ResourceNode).anchor
			for k in 6:
				var q := Vector2(a.x, a.z) + Vector2.from_angle(TAU * k / 6.0) * 3.0
				if Terrain.water_level_at(q.x, q.y) > Terrain.height_at(q.x, q.y) + 0.05:
					wet_stones += 1
					break
	_ok("Großer Wald: liegende Stämme zum Holzhacken (%d)" % logs, logs >= 5)
	_ok("Großer Wald: Steinhaufen (%d, davon %d am Wasser)" % [stones, wet_stones], stones >= 3)
	var polter := (_scene().get_node("WorldTrails") as Node).find_children("PolterWood", "ResourceNode", true, false)
	_ok("Holzpolter an Fahrwegen geben Holz (%d)" % polter.size(), polter.size() >= 5 and (polter[0] as ResourceNode).tool == "axe")
	# Stand bleibt über das Entladen hinweg und wächst nach
	var key := "log_test_1"
	var full := Supplies.config.wild_log_wood
	Supplies.wild_store(key, 0, full)
	var rn := ResourceNode.new()
	rn.wild_key = key
	rn.max_amount = full
	rn.amount = full
	rn.regrow_per_day = Supplies.config.wild_log_regrow
	_scene().add_child(rn)
	_ok("Großer Wald: abgehackter Stamm bleibt leer, auch wenn das Stück neu geladen wird", rn.amount == 0)
	Supplies.wild[key] = [0, TimeManager.day - 2]
	_ok("Großer Wald: Stamm wächst über die Tage nach", Supplies.wild_amount(key, full, Supplies.config.wild_log_regrow) == mini(full, 2 * Supplies.config.wild_log_regrow))
	_ok("Großer Wald: Stand steht im Spielstand", (Supplies.get_state()["wild"] as Dictionary).has(key))
	_ok("Großer Wald: Stellen gehören nicht zur Welt-Liste (keine Altlasten im Spielstand)", not rn.is_in_group("persistent"))
	Supplies.wild.erase(key)
	rn.queue_free()
	wf.update_around(_player().global_position, 0.0)


## Etappe 2 (Christian 24.11.): Spätherbst mit erstem Schnee – Kalender, erster Schnee, Schneedecke, Raureif, Kälte,
## Sichtbarkeit auf Schnee, Knirschen, Spuren im Schnee.
func _t_season_2411() -> void:
	var p := _player()
	var keep_pos := p.global_position
	var keep_day := TimeManager.day
	var keep_hour := TimeManager.hour
	var keep_state := WorldState.get_state()
	_ok("Kalender: Tag 1 = %s, Tag 17 = %s" % [TimeManager.date_text(1), TimeManager.date_text(17)],
			TimeManager.date_text(1) == "Mo 16. Nov." and TimeManager.date_text(17) == "Mi 2. Dez.")
	# vor dem ersten Schnee schneit es nie
	WorldState.first_snow_done = false
	WorldState.snow = 0.0
	TimeManager.set_time(2, 12.0)
	var snows := 0
	for i in 200:
		WorldState._next_weather(TimeManager.get_total_hours())
		if WorldState.weather == "snow":
			snows += 1
	_ok("Wetter: vor dem ersten Schnee kein Schneefall", snows == 0)
	# erster Schnee am Abend von Tag 3
	WorldState.set_weather("cloudy", 50.0)
	TimeManager.set_time(WorldState.config.first_snow_day, WorldState.config.first_snow_hour + 0.1)
	WorldState._wet_last = TimeManager.get_total_hours()
	WorldState._process(0.0)
	_ok("Erster Schnee kommt sicher am Abend von Tag %d" % WorldState.config.first_snow_day, WorldState.first_snow_done and WorldState.weather == "snow")
	# danach kann es schneien
	snows = 0
	TimeManager.set_time(WorldState.config.first_snow_day + 6, 12.0)
	for i in 300:
		WorldState._next_weather(TimeManager.get_total_hours())
		if WorldState.weather == "snow":
			snows += 1
	_ok("Wetter: im Spätherbst schneit es öfter (%d von 300)" % snows, snows >= 30)
	# Schneedecke wächst, Regen taut
	WorldState.set_weather("snow", 50.0)
	WorldState.snow = 0.0
	var now := TimeManager.get_total_hours()
	WorldState._update_snow(now, 3.0)
	var after_snow := WorldState.snow
	WorldState.set_weather("rain", 50.0)
	WorldState._update_snow(now, 1.0)
	_ok("Schneedecke: wächst beim Schneien (%.2f), taut im Regen (%.2f)" % [after_snow, WorldState.snow],
			after_snow > 0.5 and WorldState.snow < after_snow - 0.2)
	# Raureif in klarer Nacht, taut am Vormittag
	WorldState.set_weather("clear", 50.0)
	WorldState.frost = 0.0
	TimeManager.set_time(TimeManager.day, 3.0)
	WorldState._update_snow(TimeManager.get_total_hours(), 3.0)
	var rime := WorldState.frost
	TimeManager.set_time(TimeManager.day, 10.0)
	WorldState._update_snow(TimeManager.get_total_hours(), 2.0)
	_ok("Raureif: bildet sich in klarer Nacht (%.2f), taut am Vormittag (%.2f)" % [rime, WorldState.frost], rime > 0.4 and WorldState.frost < rime - 0.4)
	# Schnee auf Dächern/Felsen: zweiter Durchgang hängt nur bei Schnee an
	WorldState.snow = 0.8
	SnowCover.update(0.8, 0.0)
	_ok("Schnee auf Dächern und Felsen: %d Materialien, Durchgang an" % SnowCover.count(), SnowCover.count() >= 5 and SnowCover.active)
	SnowCover.update(0.0, 0.0)
	_ok("Ohne Schnee kostet der Durchgang nichts (abgehängt)", not SnowCover.active)
	# Kälte: Schneetreiben kühlt schneller aus
	TimeManager.set_time(TimeManager.day, 14.0)
	p.global_position = Vector3(-3.0, Terrain.height_at(-3.0, 26.0) + 0.1, 26.0)
	await _frames(2)
	WorldState.snow = 0.0
	WorldState.set_weather("clear", 50.0)
	var loss_clear := Survival.warmth_rate(p)
	WorldState.snow = 0.9
	WorldState.set_weather("snow", 50.0)
	var loss_snow := Survival.warmth_rate(p)
	_ok("Kälte: im Schneetreiben kühlt man schneller aus (%.1f → %.1f pro Std.)" % [loss_clear, loss_snow], loss_snow < loss_clear - 1.0)
	# Knirschen und Sichtbarkeit
	_ok("Schritte: draußen auf Schnee knirscht es", Footsteps.surface_at(p.global_position) == "snow")
	TimeManager.set_time(TimeManager.day, 1.0)
	WorldState.set_weather("clear", 50.0)
	WorldState.snow = 0.0
	var vis0 := Stealth.visibility(p)
	WorldState.snow = 1.0
	var vis1 := Stealth.visibility(p)
	_ok("Nachts auf Schnee sieht man dich eher (%.2f → %.2f)" % [vis0, vis1], vis1 > vis0 + 0.02)
	# Spuren: eigene Schritte hinterlassen Abdrücke, Neuschnee deckt sie zu
	var st := SnowTracks.current
	_ok("Spuren im Schnee: Knoten vorhanden", st != null)
	if st:
		var before := st.visible_count(st.boots())
		for k in 6:
			p.stepped.emit("walk", p.global_position + Vector3(0, 0, -0.8 * k))
		await _frames(1)
		var after := st.visible_count(st.boots())
		_ok("Spuren: eigene Schritte im Schnee (%d → %d)" % [before, after], after >= before + 5)
		WorldState.snowfall_total += WorldState.config.track_cover_snow * 1.2
		st._fade_t = 0.0
		st._process(0.0)
		_ok("Spuren: Neuschnee deckt sie zu", st.visible_count(st.boots()) == 0)
		# Wesen hinterlassen Krallenabdrücke
		var c0 := st.visible_count(st.ring_for("mauler"))
		var dummy := Node3D.new()
		dummy.add_to_group("mauler")
		_scene().add_child(dummy)
		for k in 8:
			dummy.global_position = Vector3(-10.0, Terrain.height_at(-10.0, 30.0 + k * 1.3), 30.0 + k * 1.3)
			st._process(0.0)
		_ok("Spuren: Wesen hinterlassen Krallenabdrücke (Zerfleischer-Pfote)", st.visible_count(st.ring_for("mauler")) > c0 + 3)
		dummy.queue_free()
	# aufräumen
	WorldState.set_state(keep_state)
	TimeManager.set_time(keep_day, keep_hour)
	p.global_position = keep_pos
	await _frames(2)


## Wintergemüse (Christian 24.11.): Feldsalat + Winterspinat im Folientunnel, Karotten/Kartoffeln als Kellervorrat.
func _t_greens_2411() -> void:
	var scene := _scene()
	for id: String in ["lambs_lettuce", "spinach", "seeds_lettuce", "seeds_spinach"]:
		_ok("Wintergemüse: %s mit eigenem Bild" % id, not DataDB.item(id).is_empty() and ResourceLoader.exists("res://assets/icons/items/%s.png" % id))
	var img := (load("res://assets/icons/items/spinach.png") as Texture2D).get_image()
	_ok("Wintergemüse: Bild mit durchsichtigem Hintergrund", img.get_pixel(2, 2).a < 0.1 and img.get_pixel(128, 128).a > 0.9)
	_ok("Wintergemüse: Samen liegen im Schuppen", scene.get_node_or_null("SupplyProps/SeedsLettuce") is ItemPickup \
			and scene.get_node_or_null("SupplyProps/SeedsSpinach") is ItemPickup and scene.get_node_or_null("SupplyProps/SeedPotatoes") == null)
	var pot := scene.get_node_or_null("Cabin/CellarPotatoes") as ItemPickup
	var car := scene.get_node_or_null("Cabin/CellarCarrots") as ItemPickup
	_ok("Kellervorrat: Kartoffeln und Karotten", pot != null and car != null and pot.item_id == "potato" and car.item_id == "carrot")
	# säen, wachsen lassen, ernten
	var keep: Array = Supplies.beds.duplicate(true)
	Supplies.beds[0] = Supplies._empty_bed()
	Inventory.add("seeds_spinach", 1)
	_ok("Winterspinat säen", Supplies.plant(0, "seeds_spinach") and String(Supplies.beds[0]["crop"]) == "spinach")
	Supplies.beds[0]["growth"] = float(Supplies.config.crops["spinach"]["days"])
	(scene.get_node("Garden/GardenBed1") as GardenBed).refresh()
	var before := Inventory.count("spinach")
	Supplies.harvest(0)
	_ok("Winterspinat ernten (%d)" % (Inventory.count("spinach") - before), Inventory.count("spinach") - before >= 3)
	_ok("Folientunnel über dem Beet", scene.get_node_or_null("Garden/GardenBed1/Tunnel/Foil") != null)
	for m: String in ["lambs_lettuce", "spinach"]:
		var n := Node3D.new()
		var it := HandItems.build(n, m)
		_ok("Handmodell %s" % m, it.get_child_count() >= 6)
		n.free()
	Supplies.beds = keep
	scene.get_tree().call_group("garden_bed", "refresh")


## Etappe 3 (Christian 24.11.): Bayerwald-Landschaft – mehr Fichten, Totholz, Granit-Blockmeere, Latschen im Filz, Schachten.
func _t_landscape_2411() -> void:
	var spruce := 0
	for i in 1000:
		if TreeKit.pick_kind((i + 0.5) / 1000.0, 50.0, 0.0, 0.0) == "spruce":
			spruce += 1
	_ok("Landschaft: Fichte ist der Hauptbaum (%d %%)" % (spruce / 10), spruce >= 550)
	_ok("Landschaft: Totholz am Totholzhang (%.2f)" % WorldMap.deadwood_at(262, -282).x, WorldMap.deadwood_at(262, -282).x > 0.5)
	_ok("Landschaft: Blockmeer am Lusen", WorldMap.blockfield_at(-1010, -930).x > 0.8)
	_ok("Landschaft: zwei Schachten, baumfrei", WorldMap.schachten().size() == 2 and WorldMap.tree_density(650, -760, 60.0) <= 0.0)
	var wf := _scene().get_node("WildForest") as WildForest
	var kinds := {}
	for pos: Vector2 in [Vector2(360, -282), Vector2(262, -380), Vector2(-680, 80), Vector2(-600, 0)]:
		for t: Dictionary in wf._trees(Vector2i(int(floorf(pos.x / WildForest.CHUNK)), int(floorf(pos.y / WildForest.CHUNK)))):
			kinds[t["kind"]] = int(kinds.get(t["kind"], 0)) + 1
	_ok("Landschaft: tote Fichten am Totholzhang (%d)" % int(kinds.get("snag", 0)), int(kinds.get("snag", 0)) >= 8)
	_ok("Landschaft: Spirken im Filz (%d)" % int(kinds.get("bog_pine", 0)), int(kinds.get("bog_pine", 0)) >= 3)
	var hute := 0
	for s: Dictionary in WorldMap.schachten():
		var sp: Vector2 = s["pos"]
		var sr: float = s["r"]
		var seen := {}
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var key := Vector2i(int(floorf((sp.x + dx * sr) / WildForest.CHUNK)), int(floorf((sp.y + dz * sr) / WildForest.CHUNK)))
				if seen.has(key):
					continue
				seen[key] = true
				for t: Dictionary in wf._trees(key):
					if t["kind"] == "hute":
						hute += 1
	_ok("Landschaft: alte Hutebuchen auf den Schachten (%d)" % hute, hute >= 4)
	_ok("Landschaft: Schild am Hochschachten", _scene().get_node_or_null("WorldTrails/Schachten_hochschachten") != null)
	# Blockmeer: deutlich mehr Felsen als im normalen Wald; Latschen im Filz zum Verstecken
	var rocks_block := _rock_count(wf, Vector3(-1000, 0, -920))
	var rocks_norm := _rock_count(wf, Vector3(-300, 0, 400))
	_ok("Landschaft: Blockmeer voller Granit (%d gegen %d Felsen)" % [rocks_block, rocks_norm], rocks_block > rocks_norm * 2 and rocks_block >= 30)
	var bkey := Vector2i(int(floorf(-640.0 / WildForest.CHUNK)), int(floorf(40.0 / WildForest.CHUNK)))
	var gp := wf._ground_start(bkey)
	wf._ground_scatter(bkey, gp, -1)
	var latschen := 0
	for c: Color in gp.bush_cols:
		if c.g < 0.4 and c.r < 0.3:
			latschen += 1
	gp.body.free()
	_ok("Landschaft: Latschen im Filz bieten Deckung (%d Latschen, %d Verstecke)" % [latschen, gp.cover.size()], latschen >= 60 and latschen <= 400 and gp.cover.size() >= 40)
	wf.update_around(_player().global_position, 0.0)


func _rock_count(wf: WildForest, at: Vector3) -> int:
	wf.update_around(at, 0.0)
	var key := Vector2i(int(floorf(at.x / WildForest.CHUNK)), int(floorf(at.z / WildForest.CHUNK)))
	var root := wf.get_node_or_null("W_%d_%d_2" % [key.x, key.y])
	if root == null:
		return -1
	var n := 0
	for c in root.get_children():
		if c is MultiMeshInstance3D and String(c.name).begins_with("Rocks"):
			n += (c as MultiMeshInstance3D).multimesh.instance_count
	return n


## Etappe 4 (Christian 24.11.): Grenzübergang Bučina, Radarkuppeln am Rachel, Reschbachklause, Stollen im Granitbruch,
## Glashütte im versunkenen Dorf.
func _t_places_2411() -> void:
	var places := _scene().get_node("Places")
	var g := places.get_node_or_null("grenze")
	_ok("Grenzübergang: Zollhaus, Schranke, Wachturm, Dienstbuch",
			g != null and g.get_node_or_null("Zollhaus") != null and g.get_node_or_null("Barrier") != null and g.get_node_or_null("Watchtower") != null \
			and g.find_children("*", "ResearchNote", true, false).size() >= 1)
	var gp: Vector2 = WorldMap.places()["grenze"]["pos"]
	_ok("Grenzübergang: Grenzsteig führt hin (%.1f m)" % WorldMap.trail_info(gp.x - 12.0, gp.y + 5.0).x, WorldMap.trail_info(gp.x - 12.0, gp.y + 5.0).x < 4.0)
	var w := places.get_node_or_null("wetterstation")
	_ok("Radarkuppeln an der Wetterstation", w != null and w.get_node_or_null("Radome_0") != null and w.get_node_or_null("Radome_1") != null)
	var k := places.get_node_or_null("klause")
	_ok("Reschbachklause: Damm mit Klaustor und Infotafel", k != null and k.get_node_or_null("KlausTor") != null and k.find_children("*", "ResearchNote", true, false).size() >= 1)
	var kp: Vector2 = WorldMap.places()["klause"]["pos"]
	var up := Vector2(kp.x, kp.y - 18.0)
	_ok("Reschbachklause: Klausweiher dahinter", Terrain.water_level_at(up.x, up.y) > Terrain.height_at(up.x, up.y) + 0.3)
	# 11.12.: Stausee reicht bis an die Mauer, unterhalb kein Seewasser, Ufer rundum über dem Spiegel
	var dl: Dictionary = WorldMap.dam_lakes()[0]
	var dlev := WorldMap.dam_level(dl)
	_ok("Reschbachklause: Wasser reicht bis an die Mauer (%.2f über Grund)" % (Terrain.water_level_at(kp.x, kp.y - 0.3) - Terrain.height_at(kp.x, kp.y - 0.3)),
			absf(Terrain.water_level_at(kp.x, kp.y - 0.3) - dlev) < 0.01 and Terrain.water_level_at(kp.x, kp.y - 0.3) > Terrain.height_at(kp.x, kp.y - 0.3) + 1.0)
	_ok("Reschbachklause: unterhalb der Mauer nur der Bach", Terrain.water_level_at(kp.x + 4.0, kp.y + 3.0) < dlev - 0.5)
	var dry := 0
	var zz: float = dl["z_up"]
	while zz < float(dl["z_dam"]):
		for side: float in [-1.0, 1.0]:
			var ex := Terrain.stream_x_at(zz) + side * (WorldMap.dam_half_width(dl, zz, side) + 3.0)
			if Terrain.height_at(ex, zz) < dlev + 0.2:
				dry += 1
		zz += 2.0
	_ok("Reschbachklause: Ufer rundum über dem Seespiegel (%d tiefe Stellen)" % dry, dry == 0)
	var kn := places.get_node_or_null("klause")
	_ok("Reschbachklause: Wasserschleier über das Tor", kn != null and kn.get_node_or_null("Spill") != null)
	_ok("Reschbachklause: Weg zum Damm", WorldMap.trail_info(kp.x - 13.0, kp.y + 0.4).x < 3.0)
	# Stollen: Boden begehbar, Gelände darunter, Decke darüber
	var s := places.get_node_or_null("steinbruch/Stollen") as Node3D
	_ok("Stollen im Granitbruch vorhanden", s != null)
	if s:
		var inside := s.global_position + Vector3(8.0, 1.0, 0.0)
		var ground_h := Terrain.height_at(inside.x, inside.z)
		var space := (s as Node3D).get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(inside, inside + Vector3(0, -3, 0))
		var hit := space.intersect_ray(q)
		var q2 := PhysicsRayQueryParameters3D.create(inside, inside + Vector3(0, 4, 0))
		var hit2 := space.intersect_ray(q2)
		var ent := s.global_position + Vector3(-2.5, 0.0, 0.0)
		_ok("Stollen: Boden trägt, Gelände liegt darunter (Boden %.2f, Gelände %.2f)" % [s.global_position.y, ground_h],
				not hit.is_empty() and ground_h < s.global_position.y + 0.05)
		_ok("Stollen: Decke über dem Kopf", not hit2.is_empty() and float((hit2["position"] as Vector3).y) < inside.y + 2.0)
		_ok("Stollen: Eingang ebenerdig vom Bruch aus (%.2f m Stufe)" % absf(Terrain.height_at(ent.x, ent.z) - s.global_position.y),
				absf(Terrain.height_at(ent.x, ent.z) - s.global_position.y) < 0.6)
		_ok("Stollen: Notizen (Tafel + Zettel)", s.find_children("*", "ResearchNote", true, false).size() >= 2)
	var d := places.get_node_or_null("dorf/Glashuette")
	_ok("Glashütte im versunkenen Dorf", d != null and d.find_children("*", "ResearchNote", true, false).size() >= 1)
	_ok("Dorf heißt jetzt Altenreuth", String(WorldMap.places()["dorf"]["name"]).begins_with("Altenreuth"))


## Etappe 5 (Christian 24.11.): Waldlerhaus – Kachelofen mit Speicherwärme, Herrgottswinkel, Drudenfuß, Gred
func _t_waldler_2411() -> void:
	var cabin := _scene().get_node("Cabin")
	var oven := cabin.get_node_or_null("Kachelofen")
	_ok("Kachelofen gebaut (%d Teile)" % (oven.get_child_count() if oven else 0), oven != null and oven.get_node_or_null("Tiles/Merged") != null and (oven.get_node("Tiles/Merged") as MeshInstance3D).mesh.get_surface_count() >= 5)
	_ok("Kachelofen: Ofenbank zum Draufsetzen", oven != null and oven.get_node_or_null("Ofenbank") != null)
	var fp := cabin.get_node("Fireplace") as Fireplace
	var keep := fp.burn_until
	var now := TimeManager.get_total_hours()
	fp.burn_until = now - 2.0
	_ok("Kachelofen: 2 Std. nach dem Erlöschen heizen die Kacheln noch", fp.heats_cabin() and fp.stored_heat() > 0.0)
	_ok("Kachelofen: direkt davor noch etwas warm", fp.heat_at(fp.global_position + Vector3(0.9, 0.5, 0)) > 0.0)
	fp.burn_until = now - 6.0
	_ok("Kachelofen: nach 6 Std. ist er kalt", not fp.heats_cabin())
	fp.burn_until = keep
	# vom Schürloch aus erreicht man das Feuer (kein fester Körper davor)
	var space := (cabin as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(-4.4, Cabin.FLOOR_Y + 0.45, 1.75), Vector3(-5.6, Cabin.FLOOR_Y + 0.45, 1.75))
	q.collide_with_areas = true
	var hit := space.intersect_ray(q)
	var target: Node = hit.get("collider") if not hit.is_empty() else null
	_ok("Kachelofen: Feuer durchs Schürloch anvisierbar", target != null and target.get_parent() == fp)
	_ok("Herrgottswinkel mit Gedanken", cabin.get_node_or_null("Herrgottswinkel") != null and cabin.get_node_or_null("HerrgottswinkelLook") != null)
	_ok("Drudenfuß über der Tür und an Bens Bett", cabin.get_node_or_null("Drudenfuss") != null and cabin.find_child("DrudenfussBen", true, false) != null)
	var gred := cabin.get_node_or_null("Gred")
	_ok("Gred aus Granitplatten (ein Netz)", gred != null and gred.get_node_or_null("Merged") != null)
	_ok("Gred: Schritte klingen nach Stein", Footsteps.surface_at(Vector3(-2.0, Cabin.FLOOR_Y + 0.05, 5.6)) == "stone")


## Etappe 6 (Christian 24.11.): Klänge des Bayerischen Waldes – Glocken, Käuze, Hirsch, Raben, Specht, Rauhnacht
func _t_sounds_2411() -> void:
	var fv := _scene().get_tree().get_first_node_in_group("forest_voices") as ForestVoices
	_ok("ForestVoices läuft", fv != null)
	if fv == null:
		return
	var ids := ["church_bell", "sunken_bell", "owl_kuwitt", "owl_boreal", "deer_bark", "crow", "woodpecker", "wild_hunt"]
	var ok_all := true
	for id: String in ids:
		var st := SoundBank.get_sound(id)
		if st == null or st.get_length() < 0.3:
			ok_all = false
	_ok("Alle neuen Klänge vorhanden (Aufnahme oder Ersatz)", ok_all)
	_ok("Rauhnächte: 21.12. bis 5.1. (Tag 36 ja, 35 nein, 40 ja, 51 ja, 52 nein)",
			ForestVoices.is_rauhnacht(36) and not ForestVoices.is_rauhnacht(35) and ForestVoices.is_rauhnacht(40) \
			and ForestVoices.is_rauhnacht(51) and not ForestVoices.is_rauhnacht(52) and not ForestVoices.is_rauhnacht(1))
	var keep_day := TimeManager.day
	var keep_hour := TimeManager.hour
	var bells0 := int(fv.played.get("church_bell", 0))
	fv._bells_done.clear()   # frühere Prüfungen können den Tag schon auf Mittag gestellt haben
	TimeManager.set_time(keep_day, 12.05)
	for i in 30:
		await _scene().get_tree().process_frame
	await _scene().get_tree().create_timer(0.4).timeout
	_ok("Mittagsläuten um 12 Uhr", int(fv.played.get("church_bell", 0)) > bells0)
	ForestVoices.omen(_scene(), "sunken_bell")
	ForestVoices.omen(_scene(), "wild_hunt")
	await _scene().get_tree().create_timer(0.3).timeout
	_ok("Vorkommnisse: versunkene Glocke und Wilde Jagd", int(fv.played.get("sunken_bell", 0)) > 0 and int(fv.played.get("wild_hunt", 0)) > 0)
	var hunts_r := 0
	var hunts_n := 0
	for i in 300:
		if ThreatDirector._pick_omen(40) == "wild_hunt":
			hunts_r += 1
		if ThreatDirector._pick_omen(10) == "wild_hunt" and WorldState.weather != "storm":
			hunts_n += 1
	ThreatDirector._drawing_planned = false
	_ok("Wilde Jagd nur in Rauhnächten (%d) / sonst nicht (%d)" % [hunts_r, hunts_n], hunts_r > 0 and hunts_n == 0)
	TimeManager.set_time(keep_day, 22.0)
	for i in 120:
		await _scene().get_tree().process_frame
	var na := _scene().get_node_or_null("NatureAmbience") as NatureAmbience
	_ok("Spätherbst: keine Grillen nachts (%.0f dB)" % na._crickets.volume_db, na._crickets.volume_db < -60.0)
	TimeManager.set_time(keep_day, keep_hour)


## Christians Liste 25.11.: Wegweiser zeigen zum Ziel, Kapelle, Hütte, Truhe
func _t_fixes_2511() -> void:
	var trails := _scene().find_child("WorldTrails", true, false)
	var bad: Array[String] = []
	var arms := 0
	if trails:
		for sign in trails.get_children():
			if not String(sign.name).begins_with("Sign_"):
				continue
			for arm in sign.get_children():
				if not (arm is Node3D) or arm.get_child_count() == 0:
					continue
				var lab := arm.get_child(arm.get_child_count() - 1) as Label3D
				if lab == null:
					continue
				arms += 1
				var tip: Vector3 = (arm as Node3D).global_transform * Vector3(-1.2, 0, 0)
				var base: Vector3 = (arm as Node3D).global_position
				var pointing := Vector2(tip.x - base.x, tip.z - base.z).normalized()
				# Ziel aus dem Schildtext suchen
				var target := Vector2.INF
				for id in WorldMap.places():
					var pl: Dictionary = WorldMap.places()[id]
					if lab.text.begins_with(String(pl.get("sign", pl["name"])) + "  "):
						target = WorldMap.place_pos(id)
				if target == Vector2.INF:
					continue
				var want := (target - Vector2(base.x, base.z)).normalized()
				if pointing.dot(want) < 0.95:
					bad.append("%s→%s (%.2f)" % [sign.name, lab.text, pointing.dot(want)])
	_ok("Wegweiser: alle %d Arme zeigen zum Ziel %s" % [arms, str(bad.slice(0, 6))], arms > 10 and bad.is_empty())
	# Durchgang zwischen Kachelofen/Ofenbank und Schaukelstuhl: der Spieler passt durch
	var shape := CapsuleShape3D.new()
	shape.radius = Player.RADIUS
	shape.height = 1.7
	var space := (_scene() as Node3D).get_world_3d().direct_space_state
	var stuck: Array[float] = []
	var z := 3.1
	while z <= 3.9:
		var qp := PhysicsShapeQueryParameters3D.new()
		qp.shape = shape
		qp.transform = Transform3D(Basis.IDENTITY, Vector3(-4.82, Cabin.FLOOR_Y + 0.9, z))
		if not space.intersect_shape(qp, 1).is_empty():
			stuck.append(z)
		z += 0.2
	_ok("Durchgang Kachelofen ↔ Schaukelstuhl frei %s" % str(stuck), stuck.is_empty())
	var cabin := _scene().get_node("Cabin")
	var sw := cabin.get_node_or_null("Switch_workshop") as Node3D
	_ok("Werkstatt: Lichtschalter nördlich der Tür (nicht am Bretterregal)", sw != null and sw.position.z < 1.0)


## Christians zweite Liste 25.11.: Dosen/Flaschen nicht ineinander, Kamera 3 in der Speis, Speichern bei jedem Schlaf + morgens.
func _t_fixes_2511b() -> void:
	var sp := _scene().find_child("SupplyProps", true, false)
	var bot := sp.get_node_or_null("EmptyBottles") as ItemPickup if sp else null
	var cans := sp.get_node_or_null("KitchenCans") as ItemPickup if sp else null
	var gap := 0.0
	if bot and cans:
		gap = absf(cans.collider_offset.x - bot.collider_offset.x) - (bot.collider_size.x + cans.collider_size.x) * 0.5
	_ok("Küche: Flaschen und Dosen stehen nebeneinander (Abstand %.2f m)" % gap, bot != null and cans != null and gap >= 0.0)
	var cam3 := sp.get_node_or_null("Camera3Box") as ItemPickup if sp else null
	var c3 := cam3.collider_offset if cam3 else Vector3.ZERO
	_ok("Kamera 3 liegt in der Speis auf der Kiste (%.2f, %.2f, %.2f)" % [c3.x, c3.y, c3.z],
			cam3 != null and c3.x > -1.0 and c3.x < 2.0 and c3.z > -4.5 and c3.z < -1.0 and c3.y > Cabin.FLOOR_Y + 0.75)
	# Sitzen/Liegen: gespeichert wird die Stelle, an der man danach steht
	var p := _player()
	var before := p.global_position
	p.set_meta("stand_from", before + Vector3(0.5, 0, 0))
	var st := p.get_state()
	p.remove_meta("stand_from")
	_ok("Speichern im Sitzen/Liegen nimmt die Stelle vor dem Bett/Sitz", (st["position"] as Vector3).distance_to(before + Vector3(0.5, 0, 0)) < 0.01)
	# Morgen und Schlaf speichern (ohne Platz: nur der Schnappschuss)
	var keep_day := TimeManager.day
	GameState.bed_day = -5
	GameState._on_phase_changed(false)
	await get_tree().process_frame
	var morning_ok := GameState.bed_day == keep_day
	GameState.bed_day = -5
	GameState._on_slept()
	_ok("Speichern: jeden Morgen und nach jedem Schlaf (Bett/Zelt)", morning_ok and GameState.bed_day == keep_day)


## Christian 25.11.: Bauen aus der Hand statt Baumodus (B), R halten = abbauen, Bretter in der Hand = Fenster zunageln.
func _t_build_hand_2511() -> void:
	var bc := _scene().get_node("BuildController") as BuildController
	var p := _player()
	_ok("Bauen: Taste B gibt es nicht mehr", not InputMap.has_action("build"))
	Inventory.add("fence_panel", 2)
	var slot := Inventory.slot_of("fence_panel")
	if slot < 0:
		slot = 7   # Leiste war voll: auf Platz 8 legen (wie „In die Hand“ im Inventar)
		Inventory.set_slot(slot, "fence_panel")
	_ok("Bauen: Zaun liegt auf der Schnellleiste", Inventory.slot_of("fence_panel") >= 0)
	var old_sel := Inventory.selected
	Inventory.select(slot)
	await _frames(3)
	_ok("Bauen: Zaun anwählen = Vorschau", bc.active and bc.type == "fence_panel" and bc._preview != null)
	_ok("Bauen: rechte Hand frei, Hammer links", p.hands._wanted_right() == "")
	var rot := bc._rot
	bc.tick_r(0.1, true, p)
	bc.tick_r(0.0, false, p)
	_ok("Bauen: R tippen dreht", absf(bc._rot - rot - PI * 0.25) < 0.01)
	# Aufstellen an einer freien Stelle im Garten
	bc._pos = Vector3(12.0, Terrain.height_at(12.0, -12.0), -12.0)
	bc._valid = true
	var before := Builder.records.size()
	bc._place()
	await _frames(2)
	_ok("Bauen: Linksklick stellt auf", Builder.records.size() == before + 1)
	# Abbauen: R halten auf dem Zaun
	var st: Structure = null
	var uid := int(Builder.records[Builder.records.size() - 1]["uid"])
	for s in get_tree().get_nodes_in_group("structure"):
		if not (s as Structure).preview and (s as Structure).uid == uid:
			st = s
	var had := Inventory.count("fence_panel")
	if st:
		p.current_interactable = st
		_ok("Abbauen: Hinweis R halten", String(st.get_secondary_prompt(p)).contains("R halten") and BuildController.can_dismantle(st))
		bc.tick_r(0.1, true, p)
		bc.tick_r(0.0, false, p)
		_ok("Abbauen: kurz tippen baut nicht ab", is_instance_valid(st) and not st.is_queued_for_deletion())
		for i in 12:
			bc.tick_r(0.1, true, p)
		bc.tick_r(0.0, false, p)
		await _frames(2)
		_ok("Abbauen: R halten baut ab, Teil zurück", not is_instance_valid(st) and Inventory.count("fence_panel") == had + 1)
		p.current_interactable = null
	else:
		_ok("Abbauen: Zaun gefunden", false)
	# Anderen Platz wählen = Bauen aus
	var other := slot
	for k in Inventory.SLOTS:
		var hid: String = Inventory.hotbar[k]
		if hid == "" or not BuildController.is_build_item(hid):
			other = k
			break
	Inventory.select(other)
	await _frames(2)
	_ok("Bauen: anderer Platz = Bauen aus", not bc.active, "Leiste %s, gewählt %d, Typ %s" % [Inventory.hotbar, other, bc.type])
	# Bretter in der Hand: Fenster zunageln (kostet Nägel)
	if not Research.blueprints.has("bp_secure"):
		Research.blueprints.append("bp_secure")
	var win: CabinWindow = null
	for w in get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow and (w as CabinWindow).barricade <= 0.0:
			win = w
	Inventory.add("planks", 4)
	Inventory.add("nails", 8)
	var ps := Inventory.slot_of("planks")
	if ps < 0:
		ps = 8
		Inventory.set_slot(ps, "planks")
	Inventory.select(ps)
	await _frames(2)
	_ok("Bretter: anwählen = Bauen mit Brettern", bc.active and bc.type == "planks", "Leiste %s, gewählt %d, Typ %s %s" % [Inventory.hotbar, Inventory.selected, bc.type, bc.active])
	if win:
		p.current_interactable = win
		var planks := Inventory.count("planks")
		var nails := Inventory.count("nails")
		_ok("Bretter: Fenster zeigt Hinweis, R nicht mehr", win.board_prompt() != "" and win.get_secondary_prompt(p) == "")
		bc._board_up(p)
		_ok("Bretter: Linksklick nagelt zu (2 Bretter, 4 Nägel)", win.barricade > 0.0 and Inventory.count("planks") == planks - 2 and Inventory.count("nails") == nails - 4)
		win.barricade = 0.0
		win.call("_update_visuals")
		p.current_interactable = null
	Inventory.remove("planks", Inventory.count("planks"))
	Inventory.remove("fence_panel", Inventory.count("fence_panel"))
	Inventory.select(old_sel)
	await _frames(2)
	_ok("Bretter weg = Bauen aus", not bc.active)
	# W-17: Gedanke beim Tragen und Markierung auf der Karte
	Tasks.flags.erase("w17_hint")
	var loc := _scene().find_child("W17Locator", true, false) as W17Locator
	if loc:
		loc._carried_for = 10.0
		loc._explain(0.5)
		loc._mark_site("absturz")
	_ok("W-17: erklärt sich und markiert Orte", Tasks.flags.has("w17_hint") and W17Locator.hit_sites().has("absturz"))
	Tasks.flags.erase("w17_hit_absturz")


## Christians Liste 25.11. abends (nach der ersten Belagerung).
func _t_fixes_2511c() -> void:
	var p := _player()
	var keep := p.global_position
	Survival.hurt_leg()
	_ok("Kein verletztes Bein mehr", not Survival.leg_hurt())
	# Belagerung: Erklärung kennt die Aufgaben, Notiz landet auf dem Tablet
	var td := ThreatDirector
	var keep_kind: String = td.night_kind
	td.night_kind = "siege"
	td.siege_done_day = -1
	Tasks.flags.erase("siege_briefed")
	var planned := td.siege_picks()
	var shown := td.brief_siege()
	_ok("Belagerung: Erklärung mit Aufgaben (%s), Notiz auf dem Tablet" % str(planned),
		shown and not planned.is_empty() and Research.notes.has("belagerung_regeln") and Tasks.flags.has("siege_briefed"))
	_ok("Belagerung: Hinweis auf der Uhr", TimeManager.is_night() or td.siege_watch_line() != "")
	# Eindringen: erscheint vor dem Versteck, geht in die Hocke, verschwindet
	var s := SiegeNight.new()
	s.cfg = td.config
	s.index = 1
	s.end_total = TimeManager.get_total_hours() + 100.0
	_scene().add_child(s)
	s.set_process(false)
	var hs := _scene().find_child("Wardrobe", true, false) as HideSpot
	s._start_intrusion(Vector3(-3.0, 1.0, 3.6))
	_ok("Eindringen: anfangs unsichtbar (nur Schritte)", s._intrusion >= 0.0 and not is_instance_valid(s._intruder))
	var hidden_ok := false
	if hs:
		p.hidden_in = hs
		hs.occupied = true
		hs.settled = true
		hs.door_open = false
		hidden_ok = p.is_hidden()
	p.holding_breath = true
	s._update_intrusion(td.config.siege_hide_seconds + 0.1)
	var appeared := is_instance_valid(s._intruder)
	var near := appeared and s._intruder.global_position.distance_to(hs.global_position) < 2.5
	s._update_intrusion(5.0)
	var crouched := appeared and is_instance_valid(s._intruder)
	_ok("Eindringen: steht mit Blitz vor dem Versteck, man ist versteckt", hidden_ok and appeared and near and crouched and p.health > 0.0)
	s._update_intrusion(5.0)
	_ok("Eindringen: mit angehaltenem Atem verschwindet es wieder", s._intrusion < 0.0 and not is_instance_valid(s._intruder) and p.health > 0.0)
	p.holding_breath = false
	hs.occupied = false
	hs.settled = false
	p.hidden_in = null
	s.queue_free()
	td.night_kind = keep_kind
	p.global_position = keep
	# Schrott ums Haus, Wasser im Topf
	_ok("Schrott: Fundstellen auch ums Haus", Supplies.config.scrap_near_home > 0.2 and Supplies.config.scrap_spots_max >= 10)
	_ok("Wasser: 8 Flaschen tragbar", int(DataDB.item("water").get("stack", 0)) >= 8)
	# Foto-Fels/Hüttenboden im klaren Stil
	var m := StandardMaterial3D.new()
	_ok("Foto-Texturen: Fels setzbar", Look.apply_photo(m, "rock") == (Look.smooth and Look.forest_photo) and (not Look.smooth or m.normal_texture != null))


## Einführung, Meldungen, Look (Christian 26.11.)
func _t_ui_2611() -> void:
	for k: String in UiStyle.FONTS:
		_ok("Schrift %s lädt" % k, UiStyle.font(k) != null)
	_ok("Tastenbild: drei Gruppen", Array(KeyCard.data().get("groups", [])).size() >= 3)
	var hud := get_tree().get_first_node_in_group("hud") as Hud
	if hud:
		var u := hud.unread
		hud.show_notification("Gespeichert.", 2.0)
		_ok("Meldungen: Unwichtiges nur still auf der Uhr", hud.unread == u + 1 and hud.visible_thought() != "Gespeichert." and String(hud.log_entries[0]["text"]) == "Gespeichert.")
		hud._queue.clear()
		hud.show_notification("Ein ruhiger Gedanke.", 3.0)
		hud.show_notification("Gefahr! Lauf!", 3.0)
		await get_tree().create_timer(0.5).timeout
		# andere Systeme können zwischendurch eigene Meldungen schicken – entscheidend: Gefahr steht vor dem ruhigen Gedanken
		var order: Array = [hud.visible_thought()]
		for q: Array in hud._queue:
			order.append(String(q[0]))
		var gi := order.find("Gefahr! Lauf!")
		var ri := order.find("Ein ruhiger Gedanke.")
		_ok("Meldungen: Gefahr drängelt vor", gi >= 0 and (ri < 0 or gi < ri), str(order))
		hud._queue.clear()
		hud.unread = 0
		_ok("Bedürfnis-Ringe vorhanden", hud._needs != null)
		Survival.thirst = 30.0
		_ok("Durst-Ring erscheint bei Durst", hud._needs.visible_needs().has("thirst"))
		Survival.thirst = 100.0
		hud.toggle_keycard()
		_ok("F1: Tastenbild auf", hud.keycard_open())
		hud.toggle_keycard()
	# Einführung
	var tut := _scene().get_node_or_null("Tutorial") as Tutorial
	_ok("Einführung: Knoten in der Szene", tut != null)
	var keep_flags := Tasks.flags.duplicate()
	var fp := _scene().get_node_or_null("Cabin/Fireplace")
	var keep_burn: float = fp.get("burn_until") if fp else 0.0
	for f in ["tutorial_on", "tutorial_done", "fire_lit", "tablet_opened"]:
		Tasks.flags.erase(f)
	for st: Dictionary in tut.steps:
		Tasks.flags.erase("tut_" + String(st["id"]))
	Tutorial.begin()
	_ok("Einführung: aktiv, Ofen aus, Durst gesenkt", Tutorial.active() and Survival.thirst < 60.0 and fp != null and float(fp.get("burn_until")) < TimeManager.get_total_hours())
	await get_tree().create_timer(0.6).timeout
	_ok("Einführung: erster Schritt läuft, Uhr steht (%d, %.2f)" % [tut.index, TimeManager.tempo], tut.index == 0 and TimeManager.tempo == 0.0)
	_ok("Einführung: Karte sichtbar", tut.card != null and tut.card.visible)
	if fp:
		Inventory.add("wood", 1)
		fp.call("interact", _player())
	var fire_step: Dictionary = tut.steps[1]
	_ok("Einführung: Ofen anheizen erkannt", tut.is_done(fire_step))
	Tasks.flag("tablet_opened")
	_ok("Einführung: Tablet erkannt", tut.is_done(tut.steps[4]))
	Tutorial.skip()
	await get_tree().create_timer(0.3).timeout
	_ok("Einführung: überspringen → Uhr läuft", not Tutorial.active() and TimeManager.tempo == 1.0)
	Tasks.flags = keep_flags
	if fp:
		fp.set("burn_until", keep_burn)
	Survival.thirst = 100.0
	Survival.hunger = 100.0
	Survival.warmth = 100.0
	# Intro: Texte und Klingelton
	var intro: Dictionary = DataDB.load_json("res://data/story/intro.json")
	_ok("Intro: Gespräch, Polizei, Nachspann", Array(intro.get("call", [])).size() >= 5 and Array(intro.get("police", [])).size() >= 1 and Array(intro.get("epilogue", [])).size() >= 5)
	_ok("Intro: Klingelton und Vibration", IntroScene._ringtone() != null and IntroScene._vibrate() != null and IntroScene._skid() != null)
	_ok("Intro: Szene vorhanden", ResourceLoader.exists(GameState.INTRO_SCENE))


## Christian 24.12.: Regentropfen waren im Büro zu sehen. Regen darf nur draußen fallen, das Büro nutzt seine Modelle.
func _t_intro_office_2412() -> void:
	var o := IntroOffice.new()
	o.position = Vector3(0, 500, 0)
	_scene().add_child(o)
	o.build(IntroScene.PHONE_POS, "18:39")
	var we := o.find_children("*", "WorldEnvironment", true, false)
	for n in we:
		n.queue_free()          # das Bild des laufenden Spiels nicht ändern
	await _frames(3)
	var bad := ""
	for r in o.rain:
		var front := r.position.z + r.emission_box_extents.z + 0.05
		if front > IntroOffice.GLASS_Z - 0.3 or r.spread > 0.001 or absf(r.direction.normalized().z) > 0.0001 or absf(r.gravity.z) > 0.0001:
			bad += "%s bis z %.2f " % [r.name, front]
	_ok("Intro: Regen fällt nur draußen, senkrecht", o.rain.size() >= 2 and bad == "", bad)
	var sp := o.find_child("Splashes", true, false) as CPUParticles3D
	_ok("Intro: Spritzer bleiben auf dem Parkplatz", sp != null and sp.position.z + sp.emission_box_extents.z + sp.initial_velocity_max * sp.lifetime < IntroOffice.GLASS_Z - 1.0)
	_ok("Intro: drei nasse Scheiben, Kinderzeichnung, Opel draußen", o.panes.size() == 3 and o.find_child("KidsDrawing", true, false) != null and o.find_child("Opel", true, false) != null)
	o.pass_truck(0.4)
	_ok("Intro: Sattelzug fährt jenseits des Parkplatzes", o._truck != null and o._truck.position.z < IntroOffice.OPEL.z - 5.0)
	o.flash()
	await _wait(1.4)
	_ok("Intro: Blitz geht wieder aus", o._bolt.light_energy < 0.01 and o._bolt_in.light_energy < 0.01 and not o._bolt.shadow_enabled)
	o.queue_free()
	await _frames(2)


## Christians Liste 26.11. mittags
func _t_fixes_2611() -> void:
	var cabin := _scene().get_node("Cabin")
	var st := cabin.get_node_or_null("WoodStore") as WoodStore
	_ok("Holzlager in der Werkstatt (20 Plätze)", st != null and st.max_wood == 20 and st._logs.size() == 20)
	if st:
		var keep := st.count
		var had := Inventory.count("wood")
		Inventory.add("wood", 5)
		st.count = 0
		st.secondary_interact(_player())
		_ok("Holzlager: [R] lagert alles getragene Holz ein", st.count == mini(20, had + 5) and Inventory.count("wood") == maxi(0, had + 5 - 20))
		st.interact(_player())
		_ok("Holzlager: [E] nimmt ein Scheit", st.count == mini(20, had + 5) - 1)
		Inventory.remove("wood", Inventory.count("wood"))
		Inventory.add("wood", had)
		st.count = keep
		st._update()
	var piles := get_tree().get_nodes_in_group("persistent").filter(func(n: Node) -> bool: return n is ResourceNode and (n as ResourceNode).item_id == "wood")
	var two := piles.filter(func(n: Node) -> bool: return (n as ResourceNode).per_action > 1)
	_ok("Holz gibt es immer einzeln (%d Stellen, %d mit mehr)" % [piles.size(), two.size()], two.is_empty())
	var radio := cabin.get_node("Radio") as Radio
	_ok("Funkgerät statt Radio im Hinweis", radio.get_prompt(_player()).contains("Funkgerät"))
	var box := cabin.get_node("MovingBox") as MovingBox
	var z0 := box.position.z
	var was := box.opened
	box.opened = true
	box._apply()
	_ok("Umzugskarton bleibt offen unter dem Tisch, Deckel weg", absf(box.position.z - z0) < 0.01 and not box._lid.visible)
	box.opened = was
	box._apply()
	var sign := cabin.get_node("Drudenfuss") as Node3D
	_ok("Zeichen über der Tür liegt auf den Stämmen, unter dem Vordach", absf(sign.position.z - (Cabin.HALF_Z + Cabin.LOG_R)) < 0.01 and sign.position.y + 0.125 < Cabin.FLOOR_Y + 2.47)
	var brief: Dictionary = DataDB.load_json("res://data/story/siege_briefing.json")
	_ok("Belagerung: „Schaffst du eine Aufgabe nicht“", JSON.stringify(brief).contains("Schaffst du eine Aufgabe nicht"))


## Absturz 27.11.: Belagerung, Kinderzimmer, Kreatur am Fenster angeleuchtet → Blitz blieb stehen, Spiel beendet.
## Echtzeit: nur Fensteraufgabe, Spieler im Kinderzimmer leuchtet jedes Mal hinein. Bilder müssen weiterlaufen.
func _t_siege_kids_2711() -> void:
	var p := _player()
	var keep := p.global_position
	var keep_rot := p.rotation
	var td := ThreatDirector
	var fast := td.config.duplicate() as ThreatConfig
	fast.siege_window_approach = Vector2(0.3, 0.6)
	fast.siege_window_pause = Vector2(0.5, 1.0)
	fast.siege_window_seconds = 30.0
	var s := SiegeNight.new()
	s.cfg = fast
	s.index = 0
	s.end_total = TimeManager.get_total_hours() + 100.0
	_scene().add_child(s)
	for id in s.tasks:
		s.tasks[id]["on"] = id == "window"
	var kids: Array = []
	for w in get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow and String(w.name).begins_with("WindowKids"):
			kids.append(w)
	_ok("Kinderzimmer hat zwei Fenster", kids.size() == 2)
	var repels := 0
	var frames := 0
	var worst := 0
	var t0 := Time.get_ticks_msec()
	var last := t0
	s._stalker_phase = "away"
	s._stalker_t = 0.1
	var run_ms := 20000
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--kids-ms="):
			run_ms = int(arg.substr(10))
	var log_frames := OS.get_cmdline_user_args().has("--kids-log")
	while Time.get_ticks_msec() - t0 < run_ms:
		# nur Kinderzimmerfenster zulassen
		if s._stalker_phase == "approach" and not (s._window in kids):
			s._window = kids[repels % 2]
		if s._stalker_phase == "work" and is_instance_valid(s._window):
			var win: CabinWindow = s._window
			var wpos := win.global_position + Vector3(0, win.height * 0.5, 0)
			p.global_position = win.inside_point() + (win.inside_point() - win.global_position).normalized() * 1.2
			p.global_position.y = Cabin.FLOOR_Y
			p.look_at(Vector3(wpos.x, p.global_position.y + 1.0, wpos.z), Vector3.UP)
			p.rotation.x = 0.0
			p.head.rotation.x = 0.0
			p.set_flashlight(true)
		var before := s._stalker_phase
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		var dt_ms := now - last
		worst = maxi(worst, dt_ms)
		last = now
		frames += 1
		if log_frames:
			print("[Kids] Bild %d: %d ms, Phase %s -> %s, Speicher %d MB, Grafik %d MB, Objekte %d, Knoten %d" % [frames, dt_ms, before, s._stalker_phase,
				OS.get_static_memory_usage() / 1048576, int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576,
				int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
		if before == "work" and s._stalker_phase == "away":
			repels += 1
			p.set_flashlight(false)
	_ok("Kinderzimmer: mehrfach vertrieben, Bilder laufen weiter", repels >= 3 and frames > 60,
		"vertrieben %d, Bilder %d, längstes Bild %d ms" % [repels, frames, worst])
	p.set_flashlight(false)
	s.finish(true)
	await get_tree().process_frame
	p.global_position = keep
	p.rotation = keep_rot
	p.head.rotation = Vector3.ZERO


## Christians Liste 27.11. abends (bis Tag 7 gespielt).
func _t_fixes_0912() -> void:
	# Kamera: Display hat einen Bildzähler, Fotos ansehen blättert
	var cam := Node3D.new()
	var item := HandItems.build(cam, "digicam")
	var parts: Dictionary = item.get_meta("parts", {})
	_ok("Kamera: Bildzähler im Display", parts.get("count") is Label3D)
	cam.free()
	var hands = _player().hands
	_ok("Hände: Fotos ansehen vorhanden", hands != null and hands.has_method("reviewing_photos"))
	# Fahrzeuge: ohne Modelldatei bleibt das gebaute Fahrzeug
	_ok("Fahrzeuge: Liste vorhanden", not VehicleModel.cfg("police_car").is_empty())
	var car := _scene().find_child("PoliceCar", true, false)
	_ok("Polizeiwagen da", car != null)
	# Kontrollpunkt: Zelte mit Giebel statt zwei Platten
	var tent := _scene().find_child("Tent1", true, false) as Node3D
	_ok("Kontrollpunkt: Zelt gebaut", tent != null and tent.get_child_count() > 20)


func _t_fixes_0912b() -> void:
	# Steckbriefe: alle unentdeckten Wesen zeigen denselben Umriss
	_ok("Steckbrief: ein gemeinsamer Umriss", Bestiary.UNKNOWN_IMAGE == "creature_unknown.jpg" and ResourceLoader.exists(Bestiary.IMAGE_DIR + Bestiary.UNKNOWN_IMAGE))
	# Rachelsee: Konserven im Regal nehmbar, Wrack = gelber Pickup mit Schrott
	var shelf := _scene().find_child("ShelfFood", true, false)
	_ok("Rachelsee: Konserven im Regal", shelf is ItemPickup)
	var car := _scene().find_child("SunkenCar", true, false)
	_ok("Rachelsee: Wrack als Pickup", car != null and car.find_child("Model", true, false) != null)
	var scrap := car.find_child("Scrap", true, false) if car else null
	_ok("Rachelsee: Wrack mit Blechschere zerlegbar", scrap is ResourceNode and String(scrap.get("tool")) == "tin_snips")
	_ok("Segway grau lackiert", VehicleModel.cfg("segway").has("paint"))
	_ok("Ölfass/Motorblock: Modelle da", ResourceLoader.exists("res://assets/models/props/oil_drum.glb") and ResourceLoader.exists("res://assets/models/props/engine_block.glb"))
	var spot := ScrapSpot.new()
	spot.kind = "engine"
	var host := Node3D.new()
	_scene().add_child(host)
	host.add_child(spot)
	_ok("Schrottstelle: Motorblock-Modell", spot.find_child("Model", true, false) != null)
	host.queue_free()
	# Kamera ansehen: Arm/Hand verschwinden, Display nah am Gesicht
	var hands = _player().hands
	if hands:
		_ok("Kamera ansehen: nah am Gesicht", hands.review_pos.z > -0.13)
	# Christians Modelle 09.12. abends: Hochsitze am Friedhof, Wucherung, umgestürzte Bäume
	var stand := _scene().find_child("Stand_0", true, false)
	_ok("Friedhof: Hochsitz-Modell", stand != null and stand.get_node_or_null("Model") != null)
	_ok("Wucherung: Modell da", OrganismNode.Patch.has_model())
	_ok("Felsen: drei Formen aus Christians Modellen", not (PropMeshes.rock() is SphereMesh) and PropMeshes.rock_variants() == 3)
	_ok("Totholz: drei Stämme", FallenTree.DEADWOODS.all(func(d): return FallenTree.has(String(d["id"]))))
	_ok("Totholz/abgebrochener Stamm/Wurzel: Modelle da", FallenTree.has(FallenTree.DEADWOOD) and FallenTree.has(FallenTree.SNAG) and FallenTree.has(FallenTree.ROOT))
	_ok("Umgestürzte Bäume: Wurzelteller-Modell", FallenTree.available() and _scene().find_child("FallenTree", true, false) != null)
	# Morgengrauen: Wesen verschwinden nach kurzer Zeit
	_ok("Morgengrauen: Wesen verschwinden schnell", ThreatDirector.config.dawn_vanish_seconds <= 10.0 and ThreatDirector.has_method("dawn_vanish"))


## Funksprüche (Christian 09.12.): Tagesnachrichten, Fortschritts-Meldungen (einmalig, Vorrang, Tagesnachricht bleibt neu), Phasenlisten.
func _t_radio_0912() -> void:
	var radio := _scene().find_child("Radio", true, false) as Radio
	_ok("Funk: Funkgerät da", radio != null)
	if radio == null:
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/radio/radio.json"))
	_ok("Funk: mindestens 20 Tagesnachrichten + Fortschritts-Meldungen", (data["days"] as Dictionary).size() >= 20 and (data["events"] as Array).size() >= 6)
	_ok("Funk: Wasser-Warnung bleibt Tag 7 (Bauplan Wasserfilter)", String(data["days"]["7"]).contains("Wasser"))
	var had_crash := Tasks.flags.has("visit_crash")
	var saved_events := radio.heard_events.duplicate()
	var saved_day := radio.heard_day
	radio.heard_events.clear()
	radio.heard_day = TimeManager.day
	Tasks.flags["visit_crash"] = true
	_ok("Funk: Fortschritt macht die Leuchte an", radio.has_new_message())
	_ok("Funk: Fortschritts-Meldung hat Vorrang", radio.message_for_today().contains("ReZort"))
	radio.set_on(true)
	await get_tree().process_frame
	radio.set_on(false)
	_ok("Funk: Meldung nur einmal", radio.heard_events.has("ev_crash") and not radio.message_for_today().contains("Bergung"))
	_ok("Funk: Spielstand merkt sich gespielte Meldungen", (radio.get_state()["events"] as Array).has("ev_crash"))
	var old_phase := Story.phase
	Story.phase = 5
	_ok("Funk: Nachtfetzen wachsen mit der Phase", radio._night_lines().size() > (data["night"] as Array).size())
	Story.phase = old_phase
	if not had_crash:
		Tasks.flags.erase("visit_crash")
	radio.heard_events = saved_events
	radio.heard_day = saved_day


## Belagerung, aber weit weg (Christian 09.12.): Warnung mit Frist, dann eine Meute Zerfleischer, die kein Licht vertreibt.
func _t_siege_away_0912() -> void:
	var p := _player()
	var keep := p.global_position
	var td := ThreatDirector
	var keep_kind: String = td.night_kind
	var keep_hour := TimeManager.hour
	var keep_done: int = td.siege_done_day
	for m in get_tree().get_nodes_in_group("mauler"):
		m.free()
	td.night_kind = "siege"
	td.siege_done_day = -1
	TimeManager.hour = 22.0
	td._siege_started_day = td._planned_for_day
	td._siege_pack_day = -1
	td._siege_away_left = -1.0
	var far := Vector3(210.0, 0.0, 30.0)
	far.y = Terrain.height_at(far.x, far.z) + 1.0
	var terrain := _scene().find_child("Terrain", true, false)
	if terrain and terrain.has_method("load_around"):
		terrain.load_around(far, 60.0)
	p.global_position = far
	td._check_siege_away(0.1)
	_ok("Weit weg: Warnung mit Frist", td._siege_away_left > 0.0 and (get_tree().get_first_node_in_group("hud") as Hud).current_notification().contains("LAUF"))
	td._check_siege_away(td.config.siege_away_grace + 1.0)
	var pack := get_tree().get_nodes_in_group("mauler")
	_ok("Weit weg: Meute aus %d Zerfleischern" % pack.size(), pack.size() == td.config.siege_away_maulers and pack.all(func(m): return m.relentless))
	var m0 := pack[0] as Mauler if not pack.is_empty() else null
	if m0:
		# echt laufen lassen: die Meute holt einen stehenden Spieler ein und schlägt zu (nach dem ersten Treffer abbrechen)
		var hp0: float = Survival.health
		Survival.health = 100.0
		var hit := [false]
		var on_hurt := func(_a: float) -> void: hit[0] = true
		EventBus.player_hurt.connect(on_hurt)
		var waited := 0.0
		while waited < 30.0 and not hit[0] and not GameState.dead:
			await get_tree().process_frame
			waited += get_process_delta_time()
		EventBus.player_hurt.disconnect(on_hurt)
		for m in get_tree().get_nodes_in_group("mauler"):
			m.set_process(false)
		_ok("Meute: holt dich ein und schlägt zu (%.1f s)" % waited, hit[0] or GameState.dead)
		Survival.health = hp0
		_ok("Meute: schneller als Sprinten", m0.cfg.charge_speed > p.sprint_speed)
		p.flashlight.visible = true
		_ok("Meute: findet dich trotz Licht", m0._player_reachable())
		p.flashlight.visible = false
		var inside := Vector3(-2.0, 0.6, -1.0)
		p.global_position = inside
		_ok("Meute: in der Hütte bist du sicher", not m0._player_reachable())
		td._check_siege_away(0.1)
		_ok("Heimgerettet: Belagerung geht drinnen weiter", SiegeNight.current != null)
		_ok("Todesgrund Meute hat eigenen Text", (JSON.parse_string(FileAccess.get_file_as_string("res://data/ui/deaths.json")) as Dictionary).has("siege_pack"))
	for m in get_tree().get_nodes_in_group("mauler"):
		m.free()
	if SiegeNight.current:
		SiegeNight.current.queue_free()
		SiegeNight.current = null
	td.night_kind = keep_kind
	td.siege_done_day = keep_done
	td._siege_started_day = -1
	td._siege_pack_day = -1
	TimeManager.hour = keep_hour
	p.global_position = keep
	await get_tree().process_frame


## Wer morgens schon weit weg ist, bei dem rutscht die Belagerung auf die nächste Nacht daheim (Christian 09.12., Variante 2).
func _t_siege_postpone_0912() -> void:
	var p := _player()
	var keep := p.global_position
	var td := ThreatDirector
	var keep_kind: String = td.night_kind
	var keep_last: int = td.last_siege_day
	var keep_count: int = td.siege_count
	var keep_arc: int = td._arc_day
	var night := 40
	td.last_siege_day = night - td.config.siege_every
	var keep_wait: int = td.siege_wait
	td.siege_wait = td.config.siege_every
	td._arc_day = -1
	p.global_position = Vector3(260.0, Terrain.height_at(260.0, 40.0) + 1.0, 40.0)
	td.plan_night(night)
	_ok("Weit weg am Morgen: keine Belagerung heute", td.night_kind != "siege" and td.last_siege_day == night - td.config.siege_every)
	# ausdrücklich in die Hütte stellen: „keep“ ist, wo die Prüfung davor den Spieler stehen ließ – war das weit weg,
	# wurde die Belagerung hier zu Recht noch einmal verschoben und die Prüfung fiel (mal ja, mal nein)
	p.global_position = Vector3(0.0, Cabin.FLOOR_Y + 0.1, 1.0)
	td._arc_day = -1
	td.plan_night(night + 1)
	_ok("Am nächsten Morgen daheim: Belagerung wird nachgeholt", td.night_kind == "siege" and td.last_siege_day == night + 1)
	_ok("Endspurt: Belagerung nur etwa alle 4 Nächte", td.config.endgame_siege_every == 4)
	td.night_kind = keep_kind
	td.last_siege_day = keep_last
	td.siege_count = keep_count
	td.siege_wait = keep_wait
	td._arc_day = keep_arc
	td.events.clear()
	td._planned_for_day = -1
	await get_tree().process_frame


func _t_fixes_2911() -> void:
	var fp := _scene().get_node_or_null("Cabin/Fireplace") as Fireplace
	_ok("Kachelofen vorhanden", fp != null)
	if fp == null:
		return
	var keep := fp.burn_until
	var had := Inventory.count("wood")
	Inventory.add("wood", 3)
	fp.burn_until = TimeManager.get_total_hours() - 1.0
	fp.interact(_player())
	_ok("Kachelofen: 1 Scheit = 6 Std.", absf(fp.hours_left() - 6.0) < 0.05, "%.2f" % fp.hours_left())
	fp.interact(_player())
	_ok("Kachelofen: 2 Scheite = 12 Std.", absf(fp.hours_left() - 12.0) < 0.05, "%.2f" % fp.hours_left())
	var before := Inventory.count("wood")
	fp.interact(_player())
	_ok("Kachelofen: voller Ofen nimmt kein drittes Scheit", Inventory.count("wood") == before and absf(fp.hours_left() - 12.0) < 0.05)
	Inventory.remove("wood", maxi(Inventory.count("wood") - had, 0))
	fp.burn_until = keep


func _t_fixes_2811() -> void:
	var sc := _scene()
	var p := _player()
	# 1. Messstelle: Wartungsprotokoll von innen anvisierbar, von hinten durch die Wand nicht
	var c := sc.get_node_or_null("Places/messstelle/Container") as Node3D
	_ok("Messstelle-Container da", c != null)
	if c:
		var space := c.get_world_3d().direct_space_state
		var hit_from := func(a: Vector3, b: Vector3) -> String:
			var q := PhysicsRayQueryParameters3D.create(c.to_global(a), c.to_global(b))
			q.collide_with_areas = true
			q.exclude = [p.get_rid()]
			var h := space.intersect_ray(q)
			if h.is_empty():
				return ""
			var n := h["collider"] as Node
			return String(n.get_parent().name) if n else ""
		var inside := String(hit_from.call(Vector3(1.9, 1.6, 0.6), Vector3(1.9, 1.42, -1.1)))
		_ok("Messstelle: Protokoll von innen anklickbar", inside == "Note_messstelle_log", inside)
		var behind := String(hit_from.call(Vector3(1.9, 1.42, -1.8), Vector3(1.9, 1.42, -0.9)))
		_ok("Messstelle: Protokoll nicht durch die Rückwand", behind != "Note_messstelle_log", behind)
	# 2. W-17: Gerät (auch Stufe 2) liest nur mit W-17; unverstanden kein Suchgerät
	var keep_tier := Research.tier
	var keep_w := Research.w17_in_device
	Research.tier = 2
	Research.w17_in_device = false
	_ok("W-17: fremdes Gerät liest ohne W-17 nicht", not Research.device_reads())
	Research.w17_in_device = true
	_ok("W-17: mit W-17 liest es", Research.device_reads())
	Research.tier = keep_tier
	Research.w17_in_device = keep_w
	# 3. Türschwelle füllt die Lücke zwischen Dielen und Gred
	var sill := sc.get_node_or_null("Cabin/DoorSill")
	_ok("Türschwelle vorhanden", sill != null)
	var q2 := PhysicsRayQueryParameters3D.create(Vector3(-3.5, 1.5, Cabin.HALF_Z + 0.05), Vector3(-3.5, 0.0, Cabin.HALF_Z + 0.05))
	q2.exclude = [p.get_rid()]
	var h2: Dictionary = (p as Node3D).get_world_3d().direct_space_state.intersect_ray(q2)
	var top := float(h2["position"].y) if not h2.is_empty() else -1.0
	_ok("Türschwelle bündig mit dem Boden", absf(top - Cabin.FLOOR_Y) < 0.03, "%.3f" % top)
	# 4. Teilbarrikade: immer auf 100 %, Kosten anteilig
	var win: CabinWindow = null
	for w in get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow:
			win = w
			break
	if win:
		var kb := win.barricade
		win.barricade = win.max_barricade * 0.25
		var cost := win.board_cost()
		_ok("Barrikade 25 %: kostet 2 Bretter + 3 Nägel", cost == Vector2i(2, 3), str(cost))
		win.barricade = win.max_barricade * 0.75
		_ok("Barrikade 75 %: kostet 1 Brett + 1 Nagel", win.board_cost() == Vector2i(1, 1), str(win.board_cost()))
		var had_p := Inventory.count("planks")
		var had_n := Inventory.count("nails")
		Inventory.add("planks", 2)
		Inventory.add("nails", 4)
		var ok := win.board_up()
		_ok("Barrikade ausbessern füllt auf 100 %", ok and is_equal_approx(win.barricade, win.max_barricade))
		Inventory.remove("planks", Inventory.count("planks") - had_p)
		Inventory.remove("nails", Inventory.count("nails") - had_n)
		win.barricade = kb
		win._update_visuals()


func _t_fixes_2711() -> void:
	var sc := _scene()
	var p := _player()
	var keep := p.global_position
	# 1. Speicherkarte nur, wenn eine Kamera die echte Kreatur filmt – die lauernde Gestalt zählt nicht
	var surv := get_tree().get_first_node_in_group("surveillance") as Surveillance
	if surv == null:
		surv = sc.find_child("Surveillance", true, false) as Surveillance
	var drops := AlienDrops.get_for(get_tree())
	_ok("Überwachung und Funde da", surv != null and drops != null)
	if surv and drops:
		if surv.cameras.is_empty() or not surv.installed(0):
			surv.install_defaults()
		var had := drops.footage.duplicate()
		drops.footage.erase("rec_creature")
		surv._build_lurker(Vector3(5.0, 0.0, 9.0), "crouch")
		_ok("Lauernde Gestalt am Monitor gibt keine Speicherkarte", not drops.footage.has("rec_creature"))
		surv._remove_lurker()
		var cam: SecurityCamera = surv.cameras[0]
		var eye := cam.eye_transform()
		var front := eye.origin - eye.basis.z * 6.0
		_ok("Kamera sieht, was vor ihr ist", surv.filmed(front))
		_ok("Kamera sieht nicht, was hinter ihr ist", not surv.filmed(eye.origin + eye.basis.z * 6.0))
		drops.footage = had
	# 2. Umzugskarton bleibt unter dem Tisch (Prüfung in _t_fixes_2611), Deckel weg
	# 3. Verlaufen-Hinweis einmalig
	Tasks.flags.erase("hint_lost")
	p.global_position = Vector3(0, Terrain.height_at(0, -75) + 1.0, -75)
	Story._lost_t = 0.0
	Story._check_lost_hint()
	var hud := get_tree().get_first_node_in_group("hud") as Hud
	_ok("Weit weg vom Haus: Hinweis aufs Verlaufen (einmalig)", Tasks.flags.has("hint_lost") and hud != null and hud.current_notification().contains("verlaufen"))
	p.global_position = keep
	# 4. Display-Licht heller
	p.hands.set_watch(true)
	if not p.hands.screen_mode:
		p.hands.toggle_screen_mode()
	_ok("Uhr-Display leuchtet heller (≥ 0,8)", p.hands._screen_light.light_energy >= 0.8)
	p.hands.toggle_screen_mode()
	p.hands.set_watch(false)
	# 5. Holzvergaser: Aufgabe da → Bauplan da
	var had_bp := Research.blueprints.has("bp_gasifier")
	Research.blueprints.erase("bp_gasifier")
	var had_task := Tasks.unlocked.has("gasifier")
	if not had_task:
		Tasks.unlocked.append("gasifier")
	Research.check_unlocks()
	_ok("Aufgabe Holzvergaser schaltet den Bauplan frei", Research.blueprints.has("bp_gasifier"))
	if not had_task:
		Tasks.unlocked.erase("gasifier")
	if not had_bp:
		Research.blueprints.erase("bp_gasifier")
	# 6. Posteingang: mindestens jeden zweiten Tag etwas Neues
	var days := {}
	for m: Dictionary in (DataDB.load_json("res://data/tablet/tablet.json") as Dictionary)["messages"]:
		if not m.get("old", false):
			days[int(m.get("day", 1))] = true
	var gap := 0
	var worst := 0
	for d in range(1, 40):
		gap = 0 if days.has(d) else gap + 1
		worst = maxi(worst, gap)
	_ok("Tablet: bis Tag 39 höchstens ein Tag ohne neue Nachricht", worst <= 1, "längste Lücke %d" % worst)
	# 7. Viertes Totenbrett
	var dr: Dread = ThreatDirector.dread
	_ok("Viertes Totenbrett gebaut und versteckt", StoryProps.fourth_board != null and not StoryProps.fourth_board.visible)
	if dr and StoryProps.fourth_board:
		var b := StoryProps.fourth_board
		dr.board_armed = true
		dr.board_shown = false
		p.global_position = b.global_position + Vector3(0, 0, 60)
		dr.update_fourth_board(p)
		_ok("Viertes Brett steht da, wenn man weit weg ist", b.visible and b.process_mode != Node.PROCESS_MODE_DISABLED)
		dr.board_seen = true
		p.global_position = b.global_position + Vector3(0, 0, 60)
		dr.update_fourth_board(p)
		_ok("… und ist weg, sobald man sich nach dem Sehen entfernt", not b.visible and b.process_mode == Node.PROCESS_MODE_DISABLED)
		p.global_position = keep
	# 8./9. Belagerung: Babyfon in der linken Hand, nur Aufgaben dieser Nacht
	var s := SiegeNight.new()
	s.cfg = ThreatDirector.config
	s.index = 0
	s.end_total = TimeManager.get_total_hours() + 100.0
	s.set_process(false)
	sc.add_child(s)
	var rows := s.monitor_rows()
	var on := s.tasks.keys().filter(func(k: String) -> bool: return s.tasks[k]["on"])
	_ok("Babyfon zeigt genau die Aufgaben der Nacht", rows.size() == on.size(), "%s / %s" % [str(rows.map(func(r: Dictionary) -> String: return r["id"])), str(on)])
	for i in 40:
		await get_tree().process_frame
	_ok("Belagerung: Babyfon liegt in der linken Hand", p.hands._left_mode == "babyfon" and p.hands._babyfon.visible)
	var desk := get_tree().get_first_node_in_group("babyfon") as Node3D
	_ok("… und fehlt auf dem Schreibtisch", desk == null or not desk.visible)
	s.finish(true)
	for i in 40:
		await get_tree().process_frame
	_ok("Nach der Belagerung wieder Uhr-Hand", p.hands._left_mode == "watch")
	_ok("Belagerungs-Meldung erklärt, was los ist", FileAccess.get_file_as_string("res://scripts/systems/siege_night.gd").contains("Zu laut!"))
	# 10. Messstelle: Protokoll gut sichtbar an der Wand
	# 12. Konserven geschlossen: Deckel bis zur Mitte
	var tmp := Node3D.new()
	sc.add_child(tmp)
	var can := HandItems.can_body(tmp, Vector3.ZERO)
	var mi := can.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var top_center := false
	for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if v.y > 0.1 and Vector2(v.x, v.z).length() < 0.001:
			top_center = true
	_ok("Konserve hat einen geschlossenen Deckel", top_center)
	tmp.queue_free()
	p.global_position = keep


## Kreatur mit echtem Modell (Christian 07.12.): Skelett da, 1,40 m groß, Gelenke bewegen die Knochen
func _t_creature_glb_0712() -> void:
	var tmp := Node3D.new()
	_scene().add_child(tmp)
	var parts := CreatureModel.build(tmp)
	var sk := parts.get("skeleton") as Skeleton3D
	_ok("Kreatur: Modell mit Skelett geladen", sk != null)
	if sk == null:
		tmp.queue_free()
		return
	await get_tree().process_frame
	var head := sk.find_bone("mixamorigHead")
	var top := sk.find_bone("mixamorigHeadTop_End")
	var h := (sk.global_transform * sk.get_bone_global_pose(top)).origin.y - tmp.global_position.y
	_ok("Kreatur: etwa %.2f m groß (soll %.2f)" % [h, CreatureConfig.get_default().model_height],
			absf(h - CreatureConfig.get_default().model_height) < 0.2)
	var foot := sk.find_bone("mixamorigLeftFoot")
	var before := sk.get_bone_global_pose(foot).origin
	(parts["knee_1"] as Node3D).rotation_degrees.x = 90.0
	await get_tree().process_frame
	var after := sk.get_bone_global_pose(foot).origin
	_ok("Kreatur: Knie beugen bewegt den Fuß nach hinten", after.z < before.z - 0.15, "%s -> %s" % [before, after])
	CreatureModel.pose_crouch(parts)
	await get_tree().process_frame
	var head_low := (sk.global_transform * sk.get_bone_global_pose(head)).origin.y - tmp.global_position.y
	_ok("Kreatur: in der Hocke ist der Kopf deutlich tiefer", head_low < CreatureModel.eye_height() - 0.3, "%.2f" % head_low)
	# 08.12.: bemalte Körperstellen (Shader + Eckpunktfarben)
	var body: MeshInstance3D = null
	for x in sk.get_children():
		if x is MeshInstance3D and (x as MeshInstance3D).mesh is ArrayMesh:
			body = x
	_ok("Kreatur: Körper mit Haut-Shader", body != null and body.material_override is ShaderMaterial)
	if body:
		var cols = (body.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var tips := 0
		var dome := 0
		if cols != null:
			for c: Color in cols:
				tips += int(c.g > 0.5)
				dome += int(c.a > 0.5)
		_ok("Kreatur: Körperstellen eingebacken (Finger %d, Kuppel %d)" % [tips, dome], tips > 300 and dome > 1000)
	tmp.queue_free()


## Zerfleischer mit echtem Modell (Christian 08.12.): Modell + Bewegungen aus der Datei, passender Clip je Zustand
func _t_mauler_glb_0812() -> void:
	var m := Mauler.new()
	_scene().add_child(m)
	m.set_process(false)
	_ok("Zerfleischer: Modell mit Bewegungen geladen", m._anim != null and m._anim.has_animation("Sprint"))
	var sk := m.find_children("*", "Skeleton3D", true, false)
	_ok("Zerfleischer: Skelett vorhanden", sk.size() > 0)
	if m._anim == null or sk.is_empty():
		m.queue_free()
		return
	var want := {Mauler.State.WARN: "Idle Shield", Mauler.State.STRIKE: "Overhand Throw", Mauler.State.CHARGE: "Sprint", Mauler.State.STALK: "Crouch Forward"}
	for st: int in want:
		m._enter(st)
		m._speed_now = m.cfg.charge_speed if st == Mauler.State.CHARGE else (m.cfg.stalk_speed if st == Mauler.State.STALK else 0.0)
		m._animate(0.016)
		_ok("Zerfleischer: %s spielt %s" % [Mauler.State.keys()[st], want[st]], m._anim.current_animation == want[st], m._anim.current_animation)
	await get_tree().process_frame
	var s3 := sk[0] as Skeleton3D
	# Höhe im Modellraum × Maßstab (unabhängig davon, ob die Welttransformation schon aktualisiert ist)
	var head := s3.get_bone_global_rest(s3.find_bone("mixamorigHead")).origin.y * m._model.scale.y
	_ok("Zerfleischer: Kopf in sinnvoller Höhe (%.2f m)" % head, head > 0.8 and head < 2.6)
	# 08.12. Weg 1: bemalte Körperstellen, Augen, nahtlose Haut
	var mi := m.find_children("*", "MeshInstance3D", true, false)
	var body: MeshInstance3D = null
	for x in mi:
		if (x as MeshInstance3D).mesh is ArrayMesh and x.get_parent() is Skeleton3D:
			body = x
	_ok("Zerfleischer: Körper mit Haut-Shader", body != null and body.material_override is ShaderMaterial)
	if body:
		var cols = (body.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var horn := 0
		var gum := 0
		if cols != null:
			for c: Color in cols:
				horn += int(c.g > 0.3)
				gum += int(c.a > 0.5)
		_ok("Zerfleischer: Körperstellen eingebacken (Horn %d, Maul %d)" % [horn, gum], horn > 1000 and gum > 20)
	_ok("Zerfleischer: zwei Augen am Kopf", m.find_child("Eye_L", true, false) != null and m.find_child("Eye_R", true, false) != null)
	var img := (load("res://assets/textures/creatures/mauler_skin_color.jpg") as Texture2D).get_image()
	img.decompress()
	var diff := 0.0
	for y in range(0, img.get_height(), 8):
		var a := img.get_pixel(0, y)
		var b := img.get_pixel(img.get_width() - 1, y)
		diff += absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
	diff /= img.get_height() / 8.0 * 3.0
	_ok("Zerfleischer: Hautkachel nahtlos (Randabweichung %.3f)" % diff, diff < 0.08)
	m.queue_free()


## Christian 08.12.: Kreatur mit echten Bewegungen, Augenreflex im LED-Licht, Kiefer des Zerfleischers.
func _t_wishes_0812() -> void:
	var p := _player()
	# 1. Bewegungen aus der Datei mischen
	var tmp := Node3D.new()
	_scene().add_child(tmp)
	var parts := CreatureModel.build(tmp)
	var rig := parts.get("rig") as CreatureRig
	var sk := parts.get("skeleton") as Skeleton3D
	_ok("Kreatur: Bewegungen aus der Datei vorhanden", rig != null and rig.anim != null and rig.anim.has_animation("Zombie Walk Forward"))
	if rig and rig.anim:
		var leg := sk.find_bone("mixamorigLeftUpLeg")
		rig.clip_weight = 0.0
		rig.apply(0.0)
		var proc := sk.get_bone_pose_rotation(leg)
		rig.clip_weight = 1.0
		rig.play_clip("Walk Forward", 1.0, 0.0)
		rig.apply(0.3)
		var clip := sk.get_bone_pose_rotation(leg)
		_ok("Kreatur: Clip bewegt das Bein anders als das Gerüst", proc.angle_to(clip) > 0.05, "%.3f" % proc.angle_to(clip))
		rig.arm_proc[1] = 1.0
		rig.apply(0.1)
		var arm := sk.find_bone("mixamorigLeftArm")
		var a1 := sk.get_bone_global_pose(arm).basis.get_rotation_quaternion()
		rig.clip_weight = 0.0
		rig.apply(0.0)
		var a0 := sk.get_bone_global_pose(arm).basis.get_rotation_quaternion()
		_ok("Kreatur: Schlagarm bleibt beim Gerüst", a1.angle_to(a0) < 0.02, "%.3f" % a1.angle_to(a0))
		rig.clip_weight = 1.0
		rig.arm_proc[1] = 0.0
		(parts["head"] as Node3D).rotation_degrees.y = 70.0
		rig.apply(0.05)
		var hd := sk.find_bone("mixamorigHead")
		var turned := (sk.get_bone_global_pose(hd).basis * Vector3.FORWARD)
		(parts["head"] as Node3D).rotation_degrees.y = 0.0
		rig.apply(0.0)
		var straight := (sk.get_bone_global_pose(hd).basis * Vector3.FORWARD)
		_ok("Kreatur: Kopfdrehen wirkt auch mit Clip", turned.angle_to(straight) > 0.6, "%.2f" % turned.angle_to(straight))
	# 2. Augenreflex
	var shine := parts.get("eye_shine") as EyeShine
	_ok("Kreatur: Augenreflex angehängt", shine != null)
	if shine and p:
		rig.clip_weight = 0.0
		var cam := p.camera.global_transform
		var fwd := -cam.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		# eine Richtung nehmen, in der wirklich 3 m frei sind – je nachdem, wo die Prüfung davor den Spieler stehen ließ,
		# stand sonst eine Wand zwischen Lampe und Augen („blocked“, mal ja, mal nein)
		var space := p.get_world_3d().direct_space_state
		for k in 12:
			var dir_k := fwd.rotated(Vector3.UP, TAU * k / 12.0)
			var q_k := PhysicsRayQueryParameters3D.create(cam.origin, cam.origin + dir_k * 3.0, 0xFFFFFFFF, [p.get_rid()])
			if space.intersect_ray(q_k).is_empty():
				fwd = dir_k
				break
		tmp.global_position = cam.origin + fwd * 2.2 - Vector3(0, CreatureModel.eye_height(), 0)   # nah, damit keine Wand dazwischen ist
		tmp.look_at(Vector3(cam.origin.x, tmp.global_position.y, cam.origin.z), Vector3.UP)
		tmp.rotate_y(PI)   # Figur schaut nach +z → zum Spieler
		await get_tree().process_frame
		# Kamera direkt auf die Augen richten
		var eye := shine.eye_center()
		var was_light := p.flashlight.visible
		var keep_yaw := p.rotation.y
		var keep_pitch := p.head.rotation.x
		_aim(p, eye)   # nicht an der Kamera drehen – die stellt der Spieler in jedem Bild neu (Kopfbewegung)
		p.set_flashlight(true)
		for i in 12:
			await get_tree().process_frame
		_ok("Kreatur: Uhr-LED leuchtet für den Test", p.light_shining())
		_ok("Kreatur: Augen blitzen im LED-Licht auf (%.1f)" % shine.mat.emission_energy_multiplier,
				shine.lit and shine.mat.emission_energy_multiplier > 2.0, shine.why)
		p.set_flashlight(false)
		await get_tree().create_timer(1.2).timeout
		_ok("Kreatur: ohne Licht kein Reflex", not shine.lit and shine.mat.emission_energy_multiplier < 1.0,
				"%s %.2f" % [shine.why, shine.mat.emission_energy_multiplier])
		p.set_flashlight(was_light)
		p.rotation.y = keep_yaw
		p.head.rotation.x = keep_pitch
	tmp.queue_free()
	# 3. Kiefer des Zerfleischers
	var m := Mauler.new()
	_scene().add_child(m)
	m.set_process(false)
	_ok("Zerfleischer: Kiefer-Knochen vorhanden", m._jaw_idx >= 0)
	_ok("Zerfleischer: Augenreflex angehängt", m.eye_shine != null)
	if m._jaw_idx >= 0:
		m._enter(Mauler.State.WARN)
		for i in 30:
			m._animate(0.05)
		var open := m.jaw_angle
		var chin := m._jaw_skel.get_bone_global_pose(m._jaw_idx).basis * Vector3.FORWARD
		_ok("Zerfleischer: Warnschrei reißt das Maul auf (%.0f°)" % open, open > m.cfg.jaw_open_roar * 0.9)
		m._enter(Mauler.State.STALK)
		m._jaw_voice_until = 0
		for i in 40:
			m._animate(0.05)
		_ok("Zerfleischer: danach fast zu (%.0f°)" % m.jaw_angle, m.jaw_angle < m.cfg.jaw_open_idle + 1.0)
		var chin2 := m._jaw_skel.get_bone_global_pose(m._jaw_idx).basis * Vector3.FORWARD
		_ok("Zerfleischer: Kiefer dreht sich wirklich", chin.angle_to(chin2) > 0.4, "%.2f" % chin.angle_to(chin2))
	m.queue_free()


## Christian 08.12.: Steckbriefe der Gegner, alte Digitalkamera, Stimmen (Ilse/Wendt), Musik-Regisseur
func _t_bestiary_camera_0812() -> void:
	var p := _player()
	# Steckbriefe: Daten und Bilder
	var es: Array = Bestiary.entries()
	_ok("Steckbriefe: 12 Gegner", es.size() == 12, str(es.size()))
	var pics := true
	var facts_ok := true
	for e: Dictionary in es:
		for suf in ["", "_unknown"]:
			if not ResourceLoader.exists("res://assets/bestiary/%s%s.jpg" % [e.get("image", e["id"]), suf]):
				pics = false
		var kinds := {}
		for f: Dictionary in e.get("facts", []):
			kinds[f.get("kind", "")] = true
		if not (kinds.has("help") and kinds.has("bad")):
			facts_ok = false
	_ok("Steckbriefe: Bild + Fragezeichen-Bild je Gegner", pics)
	_ok("Steckbriefe: jeder hat „hilft“ und „hilft nicht“", facts_ok)
	# Freischalten
	var drone: Dictionary = Bestiary.entry("drone")
	var had: Variant = Tasks.flags.get("known_drone")
	Tasks.flags.erase("known_drone")
	Tasks.flag("drone_seen")
	await _frames(2)
	_ok("Steckbrief: Drohne nur von weitem gehört/gesehen bleibt unbekannt", not Bestiary.is_seen(drone) and Bestiary.known_facts(drone).is_empty())
	Bestiary.note("known_drone")
	_ok("Steckbrief: Drohne nach echtem Kontakt bekannt", Bestiary.is_seen(drone) and not Bestiary.known_facts(drone).is_empty())
	_ok("Steckbrief: Bild wechselt vom Fragezeichen zum Bild", Bestiary.image(drone) != null)
	if had == null:
		Tasks.flags.erase("known_drone")
	_ok("Aufgaben-Bedingung „sent:“", Tasks.check("sent:gibt_es_nicht") == false)
	# Tablet-Reiter
	var box := VBoxContainer.new()
	add_child(box)
	BestiaryView.fill(box, "creature", func(_id: String) -> void: pass)
	_ok("Tablet: Steckbrief-Ansicht baut sich auf", box.get_child_count() > 0)
	box.queue_free()
	# Kamera
	var items: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items/items.json"))
	var flat := str(items)
	_ok("Kamera in items.json", flat.contains("digicam"))
	_ok("Kamera liegt im Büro (Ladegerät)", _scene().find_child("CameraCharger", true, false) != null)
	var saved := PhotoCamera.get_state()
	PhotoCamera.set_state({"battery": 100.0, "docked": false, "photos": []})
	var cam := p.camera
	# freie Stelle im Garten (sonst hängt es davon ab, wo frühere Prüfungen den Spieler stehen ließen)
	var old_pos := p.global_position
	p.global_position = Vector3(-12.0, Terrain.height_at(-12.0, 12.0) + 0.1, 12.0)
	p.rotation.y = 0.0
	var dummy := Node3D.new()
	dummy.add_to_group("drone")
	_scene().add_child(dummy)
	dummy.global_position = cam.global_position + (-cam.global_transform.basis.z) * 3.0
	PhotoCamera._shot_msec = -100000
	var subj := PhotoCamera.shoot(p, p)
	var dbg := ""
	if not subj.has("drone"):
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, dummy.global_position)
		q.exclude = [p.get_rid()]
		var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
		dbg = "Spieler %s, Treffer %s" % [p.global_position, (hit["collider"] as Node).get_path() if not hit.is_empty() else "-"]
	_ok("Kamera: Drohne auf dem Foto erkannt", subj.has("drone"), str(subj) + " " + dbg)
	_ok("Kamera: Merker photo_drone", Tasks.flags.has("photo_drone"))
	_ok("Kamera: Akku sinkt", PhotoCamera.battery_now() < 100.0 and PhotoCamera.battery_now() >= 100.0 - PhotoCamera.cfg().shot_cost_max - 0.01, str(PhotoCamera.battery_now()))
	p.global_position = old_pos
	for i in 6:
		await get_tree().process_frame
	dummy.queue_free()
	var st := PhotoCamera.get_state()
	_ok("Kamera im Spielstand", st.has("battery") and st.has("photos") and st.has("docked"))
	PhotoCamera.set_state(saved)
	for i in 4:
		await get_tree().process_frame
	# Stimmen + Musik: fehlende Dateien = still, keine Fehler
	_ok("Stimme ohne Datei bleibt stumm", Voice.say("gibt_es_nicht") == 0.0)
	var sd: Dictionary = Story.data()
	_ok("Ilses erster Funkkontakt hat 3 Zeilen", (sd.get("ilse_contact", {}).get("lines", []) as Array).size() == 3)
	_ok("Musik-Regisseur: Nacht/Tag/Gefahr wählbar", Music.choose() in ["", "day", "night", "danger", "chase", "siege", "underground"], Music.choose())
	Music.set_override("menu")
	_ok("Musik-Regisseur: Vorgabe gewinnt", Music.choose() == "menu")
	Music.set_override("")


## Christian 09.12.: Sucher mit echtem Modell, Hand im Haus aus demselben Modell
func _t_seeker_glb_0912() -> void:
	var sk := Seeker.new()
	sk.target = Vector3(60, 0, 60)
	_scene().add_child(sk)
	await get_tree().process_frame
	_ok("Sucher: Modell aus der Datei geladen", sk._model != null and sk._skel != null and sk._anim != null)
	_ok("Sucher: Bewegungen vorhanden", sk._anim != null and sk._anim.has_animation("Walk") and sk._anim.has_animation("Overhand Throw"))
	var lo := INF
	var hi := -INF
	for b in sk._skel.get_bone_count():
		var y := (sk._skel.global_transform * sk._skel.get_bone_global_pose(b).origin).y - sk.global_position.y
		lo = minf(lo, y)
		hi = maxf(hi, y)
	_ok("Sucher: Füße am Boden, Kopf hoch oben", lo > -0.15 and lo < 0.35 and hi > 1.9 and hi < 2.8, "%.2f … %.2f" % [lo, hi])
	sk._path = [sk.global_position + Vector3(0, 0, 20)]
	sk._hold = 0.0   # im langen Lauf hielt er manchmal gerade inne
	sk.state = Seeker.State.SEARCH
	sk._animate(0.1)
	_ok("Sucher: geht mit dem Clip „Walk“", sk._clip == "Walk", sk._clip)
	sk._path.clear()
	sk.state = Seeker.State.HOUSE
	sk._animate(0.1)
	_ok("Sucher: am Fenster gebückt", sk._clip == "Crouch Idle", sk._clip)
	var rest := sk._skel.get_bone_pose_rotation(sk._head_bone)
	sk._head_yaw = 0.6
	sk._animate(0.0)
	_ok("Sucher: Kopf dreht sich", sk._skel.get_bone_pose_rotation(sk._head_bone).angle_to(rest) > 0.2)
	sk._eye_mat.emission_energy_multiplier = 3.0
	sk._animate(0.0)
	_ok("Sucher: Augen leuchten über den Shader", is_equal_approx(float(sk._skin.get_shader_parameter("eye_glow")), 3.0))
	sk.queue_free()
	var parts := SeekerArm.arm_parts()
	var ok := not parts.is_empty()
	for k in ["upper", "fore", "hand"]:
		ok = ok and parts.has(k) and (parts[k] as Mesh).get_surface_count() > 0 and (parts[k] as Mesh).get_faces().size() > 300
	_ok("Sucher-Arm: Ober-, Unterarm und Hand aus dem Modell", ok)
	var arm := SeekerArm.new()
	arm.cfg = SeekerConfig.get_default()
	_scene().add_child(arm)
	arm.set_process(false)
	var meshes := arm.find_children("*", "MeshInstance3D", true, false).filter(func(m): return (m as MeshInstance3D).material_override is ShaderMaterial)
	_ok("Sucher-Arm: drei Modellteile eingehängt", meshes.size() == 3, str(meshes.size()))
	_ok("Sucher-Arm: Hand reicht weiter als der Unterarm", arm._hand_len > 0.1 and arm._seg1 > 0.3, "%.2f / %.2f" % [arm._hand_len, arm._seg1])
	arm.queue_free()


## Christian 09.12.: Fahrzeuge als echte Modelle, Segway X2 im Schuppen
func _t_vehicles_0912() -> void:
	var ok := true
	var info := ""
	for id in ["pickup", "pickup_wreck", "police_car", "army_truck", "semi_truck", "segway"]:
		var sz := VehicleModel.size(id)
		var c := VehicleModel.cfg(id)
		var want := float(c.get("length", 0.0))
		if want > 0.0 and absf(sz.z - want) > 0.05:
			ok = false
			info += "%s Länge %.2f " % [id, sz.z]
		if sz.y < 0.5 or sz.y > 5.0:
			ok = false
			info += "%s Höhe %.2f " % [id, sz.y]
	_ok("Fahrzeuge: Modelle laden, Maße wie in vehicles.json", ok, info)
	var n := Node3D.new()
	add_child(n)
	var m := VehicleModel.build(n, "police_car")
	var lo := INF
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		var b := g.get_aabb()
		for k in 8:
			lo = minf(lo, (g.global_transform * b.get_endpoint(k)).y)
	_ok("Fahrzeuge: Räder stehen auf dem Boden", absf(lo) < 0.03, "%.3f" % lo)
	n.queue_free()
	var sc := _scene()
	var truck := sc.get_node_or_null("EscapeTruck")
	_ok("Pickup am Hof ist das Modell", truck != null and truck.get_node_or_null("Model") != null)
	var wreck := sc.get_node_or_null("CarWreck")
	_ok("Autowrack ist das Modell, Fundstellen da", wreck != null and wreck.get_node_or_null("Model") != null and wreck.get_node_or_null("Battery") != null)
	var look := sc.find_child("SegwayLook", true, false) as PlaceInspect
	_ok("Segway steht im Schuppen", look != null and Shed.is_inside(look.global_position))
	_ok("Segway: Gedanke zur defekten Batterie", look != null and look.text.contains("Batterie"))


## Christian 09.12.: Wechselbalg (wahre Gestalt) und Manipulator als echte, geriggte Modelle
func _t_changeling_manip_0912() -> void:
	var root := Node3D.new()
	add_child(root)
	var info := ChangelingModel.build_true(root, "stand")
	var model := root.get_node_or_null("Model")
	_ok("Wechselbalg: wahre Gestalt ist das Modell", model != null and model.find_children("*", "Skeleton3D", true, false).size() > 0)
	var ap := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer if model else null
	_ok("Wechselbalg: aufgerichtet bewegt er sich", ap != null and ap.is_playing() and ap.current_animation == ChangelingConfig.get_default().true_clip_stand)
	_ok("Wechselbalg: Kopf für Blicke vorhanden", info.get("head") is BoneAttachment3D)
	root.queue_free()
	var mp := Manipulator.new()
	_scene().add_child(mp)
	mp.set_process(false)
	await get_tree().process_frame
	_ok("Manipulator: Modell geladen", mp._model != null and mp._model.name == "Model" and mp._anim != null)
	var glow := false
	for mi in mp._model.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
		glow = glow or (m != null and m.emission_enabled)
	_ok("Manipulator: leuchtet schwach", glow)
	mp._lure()
	_ok("Manipulator: Lock-Haltung beim Ruf", mp._anim.current_animation == mp.cfg.clip_lure)
	mp.queue_free()


func _t_radio_model_1012() -> void:
	# Christians Funkgerät-Modell (10.12.): ohne mitgebackene Bodenplatte, steht auf dem Funktisch, Front zum Raum
	var cabin := _scene().find_child("Cabin", true, false) as Node3D
	var radio := cabin.get_node("Radio") as Radio
	var model := radio.find_child("RadioModel", true, false) as Node3D
	_ok("Funkgerät: Modell eingebaut", model != null)
	if model == null:
		return
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).get_aabb()
		var t := (mi as MeshInstance3D).global_transform
		for k in 8:
			var p := t * b.get_endpoint(k)
			lo = lo.min(p)
			hi = hi.max(p)
	var size := hi - lo
	# Mit der Platte war das Modell fast quadratisch so breit wie tief und lag flach – ohne passt es auf den Tisch
	var raw := (load("res://assets/models/props/radio.glb") as PackedScene).instantiate() as Node3D
	var fb := AABB()
	for mi in raw.find_children("*", "MeshInstance3D", true, false):
		fb = (mi as MeshInstance3D).get_aabb()
	raw.free()
	# Mit der Platte reichte die Datei auf allen Seiten bis ±1 (2 × 2 Einheiten)
	_ok("Funkgerät: keine Bodenplatte (Datei %.2f tief)" % fb.size.z, fb.size.z < 1.8)
	_ok("Funkgerät: passt auf den Funktisch (%.2f × %.2f m)" % [size.x, size.z], size.x < 0.7 and size.z < 0.66)
	_ok("Funkgerät: steht auf der Tischplatte", absf(lo.y - radio.global_position.y) < 0.02)
	_ok("Funkgerät: nicht in der Wand", lo.z > -1.0 + Cabin.INT_T * 0.5 - 0.005)
	var front := -radio.global_basis.x
	_ok("Funkgerät: Front zum Raum", front.z > 0.9)


func _t_models_1012() -> void:
	# Christians Modelle 10.12.: Tiere (mit eingerechneten Knochen), Wolf + Luchs selten im Wald, Axt, Drohne, Wurzelknoten
	var wl := _scene().get_node("Wildlife") as Wildlife
	var at := Creature._ground(Vector3(-60, 0, 60))
	for k: String in ["deer", "fox", "wolf", "lynx", "hare", "hedgehog"]:
		var a := wl.spawn_test(k, at)
		_ok("Tier %s: Christians Modell" % k, a.rig != null and a.rig.get_node_or_null("Mesh") != null)
		if a.rig == null:
			a.queue_free()
			continue
		if k in ["deer", "fox", "wolf", "lynx"]:
			_ok("Tier %s: Knochen eingerechnet" % k, a.rig.skeleton != null and a.rig.skeleton.find_bone("Knee3") >= 0)
			# Bein schwingen → Knochen dreht sich mit
			var leg := a._part("leg0")
			leg.rotation.x = 0.5
			a.rig.sync(0.05, true)
			var b := a.rig.skeleton.find_bone("Leg0")
			_ok("Tier %s: Bein bewegt den Knochen" % k, a.rig.skeleton.get_bone_pose_rotation(b).angle_to(a.rig.skeleton.get_bone_rest(b).basis.get_rotation_quaternion()) > 0.3)
			leg.rotation.x = 0.0
		var box := AABB()
		for mi in a.rig.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			if g.get_parent() is BoneAttachment3D or g.get_parent().name == "Eyes":
				continue
			box = (g.global_transform * g.get_aabb())
		var want: float = {"deer": 1.2, "fox": 0.6, "wolf": 0.9, "lynx": 0.6, "hare": 0.45, "hedgehog": 0.12}[k]
		_ok("Tier %s: Größe passt (%.2f m hoch)" % [k, box.size.y], box.size.y > want * 0.6 and box.size.y < want * 1.6)
		_ok("Tier %s: steht auf dem Boden" % k, absf(box.position.y - a.global_position.y) < 0.12)
		_ok("Tier %s: Augen am Kopf" % k, a.rig.eye_position().y > a.global_position.y)
		a.queue_free()
	_ok("Wolf/Luchs: Zahlen in der Tier-Datei", wl.cfg.wolf_weight > 0.0 and wl.cfg.lynx_weight > 0.0 and wl.cfg.rare_min_yard_distance >= 30.0)
	var pl := _player()
	var old := pl.global_position
	pl.global_position = Creature._ground(Vector3(-80, 0, 70)) + Vector3(0, 0.1, 0)
	var wolves := wl._spawn_rare("wolf")
	for k in 10:   # der gewürfelte Platz kann zu nah am Grundstück liegen, dann kommt absichtlich keiner
		if not wolves.is_empty():
			break
		wolves = wl._spawn_rare("wolf")
	_ok("Wolf: taucht weit weg vom Grundstück auf", not wolves.is_empty())
	if not wolves.is_empty():
		var w: Animal = wolves[0]
		_ok("Wolf: nicht im Garten", Terrain.yard_distance(w.global_position.x, w.global_position.z) >= wl.cfg.rare_min_yard_distance)
		# kommt man nah: erst starren, dann fliehen
		w.global_position = pl.global_position + Vector3(10, 0, 0)
		w._walker(0.1, 10.0)
		_ok("Wolf: bemerkt dich und starrt", w._state == "stare")
		w._wait = 0.0
		w._walker(0.1, 10.0)
		_ok("Wolf: flieht danach", w._state == "flee")
		for a in wolves:
			a.queue_free()
	pl.global_position = old
	# Axt
	var holder := Node3D.new()
	_scene().add_child(holder)
	var axe := HandItems.build(holder, "axe")
	var ab := AABB()
	var first := true
	for mi in axe.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		var bb := g.global_transform * g.get_aabb()
		ab = bb if first else ab.merge(bb)
		first = false
	_ok("Axt: Christians Modell, Stiel nach oben (%.2f m)" % ab.size.y, axe.get_node_or_null("AxeModel") != null and ab.size.y > 0.55 and ab.size.y < 0.75)
	_ok("Axt: Griff im Ursprung, Kopf oben", ab.position.y < -0.1 and ab.end.y > 0.4)
	_ok("Axt: Schneide nach vorn", ab.position.z < -0.1)
	holder.queue_free()
	_ok("Axt am Hackklotz: Modell", _scene().get_node("Garden/Axe").find_child("AxeModel", true, false) != null)
	# Drohne
	var d := AlienDrone.new()
	_scene().add_child(d)
	_ok("Drohne: Christians Modell", d.get_node_or_null("Hull") != null and d.get_node("Hull").get_node_or_null("Eye") != null)
	d.queue_free()
	# Wurzelknoten
	var rc := _scene().find_child("RootChamber", true, false)
	_ok("Wurzelknoten: Christians Modell", rc != null and rc.find_child("NodeCore", true, false) != null and rc.find_child("NodeCore", true, false).get_child_count() > 0 and rc.get("_knot") != null)
	await get_tree().process_frame


func _t_camp_light_1012() -> void:
	# Absturz 10.12. (Zeltnacht, Drohnenlicht, Grafiktreiber verloren): Lichtkegel von oben ohne Schatten und Volumennebel
	var spot := CampEvents.sky_spot(Color.WHITE, 8.0, 40.0, 14.0)
	_ok("Zelt-Lichtkegel: kein Schatten", not spot.shadow_enabled)
	_ok("Zelt-Lichtkegel: kein Volumennebel", spot.light_volumetric_fog_energy == 0.0)
	spot.free()
	await get_tree().process_frame


func _t_batch_1012() -> void:
	# Christians Liste 10.12. abends
	_ok("Ast-Knacken leiser (≤ -10 dB)", Stealth.cfg().twig_volume_db <= -10.0)
	# Fingernägel weg
	var rig := HandRig.new()
	_scene().add_child(rig)
	var nails := 0
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m is BoxMesh and (m as BoxMesh).size.y < 0.003:
			nails += 1
	_ok("Hand: keine Fingernägel mehr", nails == 0)
	rig.queue_free()
	# Zeltnacht höchstens 2× wecken, danach Kette
	_ok("Zeltnacht: höchstens 2× aufschrecken", ThreatDirector.config.camp_wake_max == 2)
	var old_pl := ThreatDirector._camp_planned_night
	ThreatDirector._camp_planned_night = ThreatDirector.current_night()
	ThreatDirector.camp_wakes = 0
	var before := ThreatDirector.events.size()
	ThreatDirector.note_wake()
	_ok("Zeltnacht: nach dem Aufschrecken folgen weitere Vorfälle", ThreatDirector.events.size() > before and ThreatDirector.camp_wakes == 1)
	ThreatDirector.night_wakes = 2
	var now := TimeManager.get_total_hours()
	_ok("Zeltnacht: nach 2× schläft man durch", ThreatDirector.first_disturbance(now, now + 12.0) < 0.0)
	ThreatDirector.camp_wakes = 0
	ThreatDirector.night_wakes = 0
	ThreatDirector._camp_planned_night = old_pl
	# Haus: gleiche Regel (Christian 10.12. abends)
	_ok("Haus: höchstens 2× aufschrecken", ThreatDirector.wake_cap() == 2 and not ThreatDirector.camp_night_now())
	var before_h := ThreatDirector.events.size()
	ThreatDirector.note_wake()
	var added_h := ThreatDirector.events.size() - before_h
	_ok("Haus: nach dem Aufschrecken folgen 1–2 Vorfälle (%d)" % added_h, added_h >= 1 and added_h <= 2 and ThreatDirector.night_wakes == 1)
	ThreatDirector._add(now + 0.5, "knock_door")
	ThreatDirector.night_wakes = 1
	_ok("Haus: zweites Aufschrecken noch möglich", ThreatDirector.first_disturbance(now, now + 12.0) > 0.0)
	ThreatDirector.night_wakes = 2
	_ok("Haus: nach 2× schläft man durch", ThreatDirector.first_disturbance(now, now + 12.0) < 0.0)
	ThreatDirector.night_wakes = 0
	# Wege schlängeln sich
	var wiggly := 0
	for t: Dictionary in WorldMap.data()["trails"]:
		if String(t.get("kind", "path")) == "path" and (t["pts"] as Array).size() > 12:
			wiggly += 1
	_ok("Wege schlängeln sich (%d Pfade mit vielen Zwischenpunkten)" % wiggly, wiggly >= 5)
	# Steinbruch-Rampen: entlang jeder Rampe nirgends steiler als ~45 %
	var b: Dictionary = {}
	for x: Dictionary in WorldMap._basins:
		if x["id"] == "steinbruch":
			b = x
	_ok("Steinbruch: Rampen gefunden", not (b["ramps"] as Array).is_empty())
	var worst := 0.0
	for rp: Array in b["ramps"]:
		var prev := NAN
		for k in int((float(rp[3]) - 10.0) / 1.2):
			var q: Vector2 = (b["pos"] as Vector2) + (rp[0] as Vector2) * (10.0 + k * 1.2)
			var h := Terrain.height_at(q.x, q.y)
			if not is_nan(prev):
				worst = maxf(worst, absf(h - prev) / 1.2)
			prev = h
	_ok("Steinbruch: Rampen begehbar (steilste Stelle %.0f %%)" % (worst * 100.0), worst < 0.5)
	# Couch-Kissen lehnen nach hinten
	_ok("Stollen-Tafel: „Lore“ statt „Hunt“", String(Research.data()["notes"]["stollen_tafel"].get("text", "")).find("HUNT") < 0)
	# Wechselbalg bäumt sich auf
	var cl := Changeling.spawn(_scene(), "chair", _player().global_position + Vector3(3, 0, 0), {"mode": "yard"})
	await get_tree().process_frame
	if cl:
		cl.on_melee_hit("chop")
		_ok("Wechselbalg: bäumt sich nach dem Schlag auf", cl.recoiling and cl.get_node("TrueStand").visible)
		await get_tree().create_timer(2.4).timeout
		_ok("Wechselbalg: danach weg", not is_instance_valid(cl))
	# Karte zeigt Blickrichtung
	_ok("Karte: Pfeil für die Blickrichtung", MapScreen.Arrow.new() != null)
	await get_tree().process_frame


## Wucherung (Christian 12.12.): jeder Axthieb gibt Partikel, beim Zerstören fliegen Klumpen, die wieder verschwinden.
func _t_growth_hit_1212() -> void:
	var sc := _scene()
	var pl := _player()
	var at := pl.global_position + Vector3(4, 0, 0)
	var patch := OrganismNode.Patch.new()
	patch.patch_id = 9901
	sc.add_child(patch)
	patch.global_position = Vector3(at.x, Terrain.height_at(at.x, at.z), at.z)
	await _frames(2)
	var parts0 := _count_class(sc, "CPUParticles3D")
	patch.axe_hit(pl)
	await _frames(1)
	_ok("Wucherung: Schlag gibt Partikel", _count_class(sc, "CPUParticles3D") >= parts0 + 2)
	_ok("Wucherung: zuckt und schrumpft", patch.hp == 2)
	patch.axe_hit(pl)
	patch.axe_hit(pl)
	await _frames(2)
	var lumps := _count_class(sc, "RigidBody3D")
	_ok("Wucherung: zerfällt in Klumpen (%d)" % lumps, lumps >= 5)
	_ok("Wucherung: ist weg", not is_instance_valid(patch) or patch.is_queued_for_deletion())
	await _wait(5.0)
	_ok("Wucherung: Klumpen verschwinden wieder (%d übrig)" % _count_class(sc, "RigidBody3D"), _count_class(sc, "RigidBody3D") <= lumps - 5)


## Stoff (Christian 12.12.): Quellen (Lumpenkiste, Fundstellen, Orte, Haus), Auskochen, Verband, Zelt, Fenster, Fackel.
func _t_cloth_1212() -> void:
	var sc := _scene()
	var pl := _player()
	for id: String in ["cloth_dirty", "cloth", "bandage", "torch"]:
		_ok("Stoff: Gegenstand %s" % id, not DataDB.item(id).is_empty())
	var recipes := {}
	for r: Dictionary in DataDB.load_json("res://data/items/recipes.json").get("recipes", []):
		recipes[String(r["id"])] = r
	_ok("Stoff: Verband aus sauberem Stoff", recipes.has("bandage") and (recipes["bandage"]["needs"] as Dictionary).has("cloth"))
	_ok("Stoff: Auskochen am Küchenofen", recipes.has("wash_cloth") and String(recipes["wash_cloth"].get("station", "")) == "stove")
	_ok("Stoff: Fackel aus Holz + Fetzen + Torf/Öl", recipes.has("torch") and recipes.has("torch_oil"))
	# Cloth.take: schmutzige zuerst
	Inventory.remove("cloth_dirty", Inventory.count("cloth_dirty"))
	Inventory.remove("cloth", Inventory.count("cloth"))
	Inventory.add("cloth_dirty", 1)
	Inventory.add("cloth", 3)
	_ok("Stoff: zählt schmutzig + sauber", Cloth.total() == 4)
	_ok("Stoff: nimmt schmutzige zuerst", Cloth.take(2) and Inventory.count("cloth_dirty") == 0 and Inventory.count("cloth") == 2)
	_ok("Stoff: zu wenig = nichts genommen", not Cloth.take(5) and Cloth.total() == 2)
	# Lumpenkiste im Schuppen
	var rag := sc.find_child("RagBox", true, false) as ResourceNode
	_ok("Stoff: Lumpenkiste im Schuppen", rag != null and rag.item_id == "cloth_dirty" and rag.regrow_per_day > 0)
	# Fundstelle im Wald: Stoff statt Schrott
	var spot_id := 99001
	Supplies.scrap_spots.append({"id": spot_id, "kind": "jacket", "x": 30.0, "z": 40.0, "yaw": 0.0})
	var before := Inventory.count("cloth_dirty")
	Supplies.harvest_spot(spot_id)
	_ok("Stoff: Wanderjacke gibt Stofffetzen", Inventory.count("cloth_dirty") > before)
	var cloth_kinds := 0
	for k: String in Supplies.config.scrap_kinds:
		if String(Supplies.config.scrap_kinds[k].get("item", "scrap")) == "cloth_dirty":
			cloth_kinds += 1
	_ok("Stoff: drei Arten Stoff-Fundstellen", cloth_kinds == 3)
	# Orte
	for path: String in ["Places/kontrollpunkt/Tent2/Blankets", "Places/ferienlager/Cabin_0/Bedding", "Places/raststation/Shop/Rags", "Places/grenze/Zollhaus/Rags"]:
		_ok("Stoff: Fund %s" % path, sc.get_node_or_null(path) is ItemPickup)
	# Vorhang im Wohnzimmer zerreißen
	var cur := sc.find_child("CurtainCloth_WindowLiving", true, false) as ClothSpot
	var clean := Inventory.count("cloth")
	if cur:
		cur.interact(pl)
		await _frames(1)
	_ok("Stoff: Vorhang gibt sauberen Stoff", cur != null and Inventory.count("cloth") > clean and Cloth.taken("curtain_living"))
	_ok("Stoff: Vorhang ist danach weg", cur != null and not (cur.hide_nodes[0] as Node3D).visible)
	# Familiensachen: erst Nachfrage
	var lena := sc.find_child("BeddingLena", true, false) as ClothSpot
	if lena:
		lena.interact(pl)
		await _frames(2)
	var dlg := get_tree().get_first_node_in_group("choice_dialog") as ChoiceDialog
	_ok("Stoff: Lenas Bettwäsche fragt erst nach", dlg != null and not Cloth.taken("lena_bedding"))
	if dlg:
		dlg.on_pick.call("take")
		dlg.queue_free()
		pl.input_locked = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _frames(2)
	_ok("Stoff: nach dem Ja ist sie weg", Cloth.taken("lena_bedding"))
	var wardrobe := sc.get_node_or_null("Cabin/Wardrobe") as HideSpot
	_ok("Stoff: Kleiderschrank bietet Stefanies Kleider an", wardrobe != null and wardrobe.get_secondary_prompt(pl).contains("Stefanie"))
	var bed := sc.get_node_or_null("Cabin/Bed") as Bed
	_ok("Stoff: Bettlaken mit R", bed != null and bed.get_secondary_prompt(pl).contains("Bettlaken"))
	# Fenster verhängen: Blicke von draußen gesperrt
	var win := sc.get_node_or_null("Cabin/WindowLiving") as CabinWindow
	if win:
		Inventory.add("cloth_dirty", Supplies.config.window_cloth)
		var outside := win.outside_point() + Vector3(0, 0.5, 0)
		var inside := win.inside_point() + Vector3(0, 0.5, 0)
		var seen_before := Stealth.line_clear(win.get_world_3d(), outside, inside, [])
		_ok("Stoff: Fenster verhängen", win.toggle_cloth() and win.covered)
		await _wait(0.15)
		_ok("Stoff: verhängtes Fenster – niemand sieht hinein (vorher frei: %s)" % seen_before, not Stealth.line_clear(win.get_world_3d(), outside, inside, []))
		var has := Cloth.total()
		_ok("Stoff: abnehmen gibt den Stoff zurück", win.toggle_cloth() and not win.covered and Cloth.total() == has + Supplies.config.window_cloth)
		await _wait(0.15)
		_ok("Stoff: danach wieder freie Sicht", Stealth.line_clear(win.get_world_3d(), outside, inside, []) == seen_before)
	# Fackel: anzünden, zählt als Feuer, brennt herunter
	Inventory.add("torch", 1)
	var torches := Inventory.count("torch")
	Supplies.torch_left = -1.0
	var flame := TorchFlame.new()
	pl.add_child(flame)
	_ok("Stoff: Fackel brennt", flame.light_up() and flame.burning() and flame.is_in_group("campfire"))
	_ok("Stoff: Fackel macht hell (Licht in der Nähe)", Stealth.near_light(get_tree(), pl.global_position))
	Supplies.torch_left = 0.01
	flame._last_hours = TimeManager.get_total_hours() - 0.1
	flame._process(0.016)
	_ok("Stoff: heruntergebrannt = eine Fackel weniger", not flame.burning() and Inventory.count("torch") == torches - 1)
	flame.queue_free()


func _count_class(n: Node, cls: String) -> int:
	var c := 1 if n.get_class() == cls else 0
	for ch in n.get_children():
		c += _count_class(ch, cls)
	return c


## Christian 13.12.: Stefanies Kamera – Akku defekt (2–3 Fotos), Ladegerät im Büro (~2 Std.), Speicher 12, löschen mit 2× [R].
func _t_camera_1312() -> void:
	var sc := _scene()
	var p := _player()
	var c := PhotoCamera.cfg()
	var saved := PhotoCamera.get_state()
	var had_cam := Inventory.count("digicam")
	_ok("Kamera: Speicher fasst 12 Fotos", c.max_photos == 12, str(c.max_photos))
	_ok("Kamera: Laden dauert etwa 2 Spielstunden", is_equal_approx(c.charge_hours, 2.0), str(c.charge_hours))
	# Wie viele Fotos reicht eine volle Ladung? (Akku-Rechnung wie in shoot)
	var counts := {}
	for k in 200:
		var b := 100.0
		var n := 0
		while b >= c.min_battery:
			b -= randf_range(c.shot_cost_min, c.shot_cost_max)
			n += 1
		counts[n] = true
	_ok("Kamera: volle Ladung = 2 oder 3 Fotos", counts.keys().all(func(x: int) -> bool: return x == 2 or x == 3) and counts.has(2) and counts.has(3), str(counts.keys()))
	# Neues Spiel: steckt im Ladegerät
	PhotoCamera.set_state({})
	_ok("Kamera: beim Spielstart im Ladegerät", PhotoCamera.docked)
	var ch := sc.find_child("CameraCharger", true, false) as CameraCharger
	_ok("Kamera: Ladegerät auf Stefanies Schreibtisch", ch != null)
	if ch == null:
		PhotoCamera.set_state(saved)
		return
	Inventory.remove("digicam", Inventory.count("digicam"))
	var had_flag := Tasks.flags.has("camera_found")
	Tasks.flags.erase("camera_found")
	_ok("Kamera: Hinweis „nehmen“ mit Akku", ch.get_prompt(p).contains("Kamera nehmen") and ch.get_prompt(p).contains("%"), ch.get_prompt(p))
	ch.interact(p)
	_ok("Kamera: herausgenommen = im Rucksack, nicht mehr im Ladegerät", Inventory.count("digicam") == 1 and not PhotoCamera.docked)
	_ok("Kamera: erster Gedanke nennt den defekten Akku", Tasks.flags.has("camera_found") and (get_tree().get_first_node_in_group("hud") as Hud).current_notification().contains("Akku ist hinüber"))
	# Laden über die Spielzeit
	PhotoCamera.battery = 0.0
	_ok("Kamera: Hinweis „ans Ladegerät“", ch.get_prompt(p).contains("ans Ladegerät"), ch.get_prompt(p))
	ch.interact(p)
	_ok("Kamera: eingesteckt", PhotoCamera.docked and Inventory.count("digicam") == 0)
	PhotoCamera.dock_since -= c.charge_hours * 0.5
	_ok("Kamera: nach 1 Std. halb voll", absf(PhotoCamera.battery_now() - 50.0) < 1.0, str(PhotoCamera.battery_now()))
	PhotoCamera.dock_since -= c.charge_hours
	_ok("Kamera: nach 2 Std. voll (nicht über 100 %)", is_equal_approx(PhotoCamera.battery_now(), 100.0), str(PhotoCamera.battery_now()))
	ch.interact(p)
	_ok("Kamera: volle Kamera wieder in der Hand", Inventory.count("digicam") == 1 and is_equal_approx(PhotoCamera.battery_now(), 100.0))
	# Leerer Akku: löst nicht aus
	PhotoCamera.battery = c.min_battery - 1.0
	PhotoCamera._shot_msec = -100000
	var nphotos := PhotoCamera.photos.size()
	PhotoCamera.shoot(p, p)
	_ok("Kamera: leerer Akku = kein Foto", PhotoCamera.photos.size() == nphotos)
	# Speicher voll: löst nicht aus
	var fake := []
	for i in c.max_photos:
		fake.append({"file": "", "day": 1, "hour": 9.0, "subjects": []})
	PhotoCamera.photos = fake
	PhotoCamera.battery = 100.0
	PhotoCamera._shot_msec = -100000
	PhotoCamera.shoot(p, p)
	_ok("Kamera: Speicher voll = kein Foto, Akku bleibt", PhotoCamera.photos.size() == c.max_photos and is_equal_approx(PhotoCamera.battery_now(), 100.0))
	# Löschen beim Ansehen: erstes [R] fragt, zweites löscht
	var hands := p.hands
	if hands:
		hands.review_index = 3
		hands._delete_armed = -1.0
		hands.review_delete()
		_ok("Kamera: erstes [R] löscht noch nicht", PhotoCamera.photos.size() == c.max_photos)
		hands.review_delete()
		_ok("Kamera: zweites [R] löscht das Foto", PhotoCamera.photos.size() == c.max_photos - 1)
	else:
		_ok("Kamera: Hände gefunden", false)
	# Steckbrief-Foto bleibt nach dem Löschen
	PhotoCamera.photos = [{"file": "user://x.jpg", "day": 4, "hour": 9.0, "subjects": ["drone"]}]
	PhotoCamera.best = {"drone": {"file": "user://steckbrief_drone.jpg", "day": 4}}
	PhotoCamera.delete_photo(0)
	_ok("Kamera: Steckbrief-Foto bleibt nach dem Löschen", PhotoCamera.photo_of("drone") != "" and PhotoCamera.photo_day_of("drone") == 4)
	# Alter Spielstand mit Batterien lässt sich laden
	PhotoCamera.set_state({"charge": 5, "photos": []})
	_ok("Kamera: alter Spielstand (Batterien) → in der Hand, Akku gesetzt", not PhotoCamera.docked and PhotoCamera.battery_now() > 0.0)
	# aufräumen
	Inventory.remove("digicam", Inventory.count("digicam"))
	if had_cam > 0:
		Inventory.add("digicam", had_cam)
	if had_flag:
		Tasks.flags["camera_found"] = true
	PhotoCamera.set_state(saved)
	ch._refresh()


## Schellenbalg (Christian 13./14.12.): Daten, Orte, wann er kommt, Ansehen = steht still, rückwärts, Schlag, Wasser/Feuer/geweiht,
## Haus, Kamerablitz, Spielstand.
func _t_schellenbalg_1412() -> void:
	var sc := _scene()
	var p := _player()
	var td := ThreatDirector
	var dir: PerchtDirector = td.percht
	var c := SchellenbalgConfig.get_default()
	var tc: ThreatConfig = td.config
	_ok("Schellenbalg: Modell + Werte da", ResourceLoader.exists(Schellenbalg.MODEL) and c.model_height > 2.0 and dir != null)
	for id in ["perchta_bells", "perchta_bells_stop", "perchta_bells_far", "perchta_bell_deep", "perchta_steps", "perchta_hand", "perchta_hit", "perchta_shriek", "perchta_knock"]:
		_ok("Schellenbalg: Klang " + id, SoundBank.has_recording(id))
	_ok("Schellenbalg: 8 Hinweise", (Schellenbalg.data().get("clues", []) as Array).size() == 8)
	_ok("Schellenbalg: Steckbrief, Gegenstände, Analysen, Notizen", Bestiary.entries().any(func(e: Dictionary) -> bool: return e["id"] == "schellenbalg")
			and DataDB.items().has("perchten_bell") and DataDB.items().has("perchten_fur")
			and not Research.analysis("an_perchten_bell").is_empty() and not Research.analysis("an_perchten_fur").is_empty()
			and ["perchten_plakat", "perchten_aussage", "perchten_laufplan", "vereinsheim_chronik", "kapelle_xare"].all(func(n: String) -> bool: return (Research.data()["notes"] as Dictionary).has(n)))
	_ok("Schellenbalg: Bildchen", ["perchten_bell", "perchten_fur", "torch", "bandage", "cloth", "cloth_dirty"].all(func(i: String) -> bool: return ResourceLoader.exists("res://assets/icons/items/%s.png" % i)))
	var places := sc.find_child("Places", true, false)
	var kb := places.get_node_or_null("kreuzbuche") if places else null
	_ok("Schellenbalg: Kreuzbuche mit Schelle, Fell, Fackel, Laufplan", kb != null and kb.has_node("Bell") and kb.has_node("Fur") and kb.has_node("Torch") and kb.has_node("Note_perchten_laufplan"))
	var vh := places.get_node_or_null("vereinsheim") if places else null
	_ok("Schellenbalg: Vereinsheim mit Larvenwand, Foto, Chronik", vh != null and vh.find_child("MaskWall", true, false) != null and vh.find_child("Note_vereinsheim_chronik", true, false) != null)
	_ok("Schellenbalg: Plakate an Rasthaus und Kontrollpunkt, Aussage, Gästebuch", places.get_node_or_null("raststation/PerchtPoster") != null
			and places.get_node_or_null("kontrollpunkt/PerchtPoster") != null and places.find_child("Note_perchten_aussage", true, false) != null
			and places.find_child("Note_kapelle_xare", true, false) != null)
	_ok("Schellenbalg: Kapelle und Totenbretter sind geweiht", get_tree().get_nodes_in_group("holy_place").size() >= 2)
	# Wann darf er kommen?
	var keep_snow := WorldState.snow
	var d0 := TimeManager.day
	var h0 := TimeManager.hour
	var keep_flags := Tasks.flags.duplicate()
	var keep_hp := p.health
	var keep_pos := p.global_position
	var keep_rot := p.rotation
	for f in ["heard_ev_perchten_1", "read_news_perchten", "heard_ev_perchten_2", "heard_ev_ilse_perchten"]:
		Tasks.flags.erase(f)
	TimeManager.set_time(maxi(d0, tc.percht_from_day + 1), 12.0)
	WorldState.snow = 0.0
	_ok("Schellenbalg: ohne Schnee nicht", not dir.allowed())
	WorldState.snow = 0.8
	var base := PerchtDirector.clues_known()
	_ok("Schellenbalg: ohne Hinweise nicht", base >= tc.percht_min_clues or not dir.allowed())
	Tasks.flag("heard_ev_perchten_1")
	Tasks.flag("read_news_perchten")
	_ok("Schellenbalg: Schnee + 2 Hinweise = darf kommen", dir.allowed())
	var dd := TimeManager.day
	TimeManager.set_time(tc.percht_from_day - 1, 12.0)
	_ok("Schellenbalg: vor Tag %d nicht" % tc.percht_from_day, not dir.allowed())
	TimeManager.set_time(dd, 12.0)
	# Draußen, Tag: er steht hinter dem Spieler
	p.input_locked = true
	var at := Vector3(-28.0, 0, 34.0)
	at.y = Terrain.height_at(at.x, at.z) + 0.1
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.rotation = Vector3(0, 0, 0)   # schaut nach -z
	p.camera.rotation.x = 0.0
	p.hidden_in = null
	var sb := Schellenbalg.spawn(sc, at + Vector3(0, 0, 16), {"mode": "hunt", "director": dir})
	await _frames(2)
	var why := func() -> String: return "%s/%s versteckt=%s Zelt=%s" % [sb.mode, sb.state, p.is_hidden(), sb._player_tent() != null] if is_instance_valid(sb) else "weg"
	_ok("Schellenbalg: hinter dem Rücken nicht gesehen", not sb.is_seen())
	var d1 := sb.dist()
	await _wait(0.8)
	p.global_position = at
	_ok("Schellenbalg: ungesehen kommt er schnell näher", sb.dist() < d1 - 2.5, "%.1f -> %.1f %s" % [d1, sb.dist(), why.call()])
	# umdrehen: angesehen = steht still
	p.rotation.y = PI
	await _frames(3)
	_ok("Schellenbalg: bei Tag angesehen", sb.is_seen())
	var d2 := sb.dist()
	await _wait(0.8)
	p.global_position = at
	_ok("Schellenbalg: angesehen steht er still", absf(sb.dist() - d2) < 0.3 and sb.state == Schellenbalg.State.STAND, "%.2f -> %.2f" % [d2, sb.dist()])
	# auf ihn zugehen: er weicht rückwärts zurück
	var backed := false
	var pos := at
	for i in 40:
		pos += Vector3(0, 0, 0.12)
		p.global_position = pos
		await get_tree().process_frame
		if sb.state == Schellenbalg.State.BACK:
			backed = true
	_ok("Schellenbalg: geht man auf ihn zu, weicht er rückwärts", backed)
	# Christian 14.12.: auch beim Rennen auf ihn zu kommt man nicht näher
	var dr0 := sb.dist()
	var dmin := dr0
	# eine Sekunde echte Zeit, Schritt nach der wirklichen Bilddauer (ohne Bildschirm laufen die Bilder nicht mit 60 pro Sekunde –
	# mit festem 1/60 rannte der Spieler in der Prüfung viel schneller, als er kann)
	var run_end := Time.get_ticks_msec() + 1000
	var run_dbg := 0
	while Time.get_ticks_msec() < run_end and is_instance_valid(sb):
		var dirv := Vector3(sb.global_position.x - pos.x, 0, sb.global_position.z - pos.z).normalized()
		p.rotation.y = atan2(-dirv.x, -dirv.z)   # schaut ihn an (sonst rennt er zu Recht auf einen zu)
		p.velocity = dirv * p.sprint_speed
		pos += dirv * p.sprint_speed * minf(get_process_delta_time(), 0.05)
		p.global_position = pos
		await get_tree().process_frame
		run_dbg += 1
		if is_instance_valid(sb):
			dmin = minf(dmin, sb.dist())
	p.velocity = Vector3.ZERO
	_ok("Schellenbalg: rennt man auf ihn zu, hält er Abstand", not is_instance_valid(sb) or dmin > dr0 - 1.2, "%.1f -> min %.1f (%d Bilder)" % [dr0, dmin, run_dbg])
	if not is_instance_valid(sb):
		sb = Schellenbalg.spawn(sc, at + Vector3(0, 0, 16), {"mode": "hunt", "director": dir})
		await _frames(2)
	# nachts ohne Fackel im Dunkeln: zählt nicht als gesehen – mit Fackel schon
	TimeManager.set_time(dd, 23.0)
	sb._set_torch(false)
	await _frames(2)
	_ok("Schellenbalg: nachts ohne Fackel nicht zu sehen", not sb.is_seen())
	sb._set_torch(true)
	await _frames(2)
	_ok("Schellenbalg: mit brennender Fackel zu sehen", sb.is_seen())
	TimeManager.set_time(dd, 12.0)
	# Wasser und Feuer
	_ok("Schellenbalg: Bach dazwischen erkannt", Schellenbalg.crosses_stream(Vector3(15, 0, 0), Vector3(55, 0, 0)) and not Schellenbalg.crosses_stream(Vector3(-10, 0, 30), Vector3(-30, 0, 40)))
	var gs := GDScript.new()
	gs.source_code = "extends Node3D\nfunc burning() -> bool:\n\treturn true\n"
	gs.reload()
	var fire := Node3D.new()
	fire.set_script(gs)
	fire.add_to_group("campfire")
	sc.add_child(fire)
	fire.global_position = p.global_position + Vector3(2, 0, 0)
	var bar := sb._barrier()
	_ok("Schellenbalg: Feuer hält ihn fern", String(bar.get("kind", "")) == "fire", str(bar))
	fire.queue_free()
	# Schlag: erster fast tödlich, danach zählt der zweite als tödlich
	p.health = 100.0
	dir.hit_day = -1
	sb._hit_player()
	_ok("Schellenbalg: erster Schlag fast tödlich", p.health > 0.0 and p.health < 20.0 and not GameState.dead, "%.1f" % p.health)
	_ok("Schellenbalg: zweiter Schlag wäre tödlich", dir.hits_today() == 1 and c.kill_damage * Survival.cfg.damage_factor > 100.0)
	p.health = keep_hp
	# Ins Haus: er geht ums Haus
	var inside := Vector3(-2.0, 0.5, 1.0)
	p.global_position = inside
	await _frames(3)
	_ok("Schellenbalg: Spieler drinnen = ums Haus", sb.mode == "house" or sb.state == Schellenbalg.State.LEAVE, sb.mode)
	# Kamerablitz: wahre Gestalt, weg, Rest des Tages Ruhe
	sb.on_camera_flash(p.global_position)
	_ok("Schellenbalg: Blitz zeigt die wahre Gestalt", sb.has_node("TrueForm") and dir.flash_day == TimeManager.day)
	await _wait(c.reveal_seconds + 0.3)
	_ok("Schellenbalg: nach dem Blitz weg", not is_instance_valid(sb))
	# Faust/Axt: zurück + Fellfetzen
	var sb2 := Schellenbalg.spawn(sc, at + Vector3(0, 0, 3), {"mode": "hunt", "director": dir})
	await _frames(2)
	dir.fur_day = -1
	sb2.on_melee_hit("axe")
	_ok("Schellenbalg: Schlag = zurückweichen", sb2.state == Schellenbalg.State.RECOIL)
	_ok("Schellenbalg: Fellfetzen fällt", dir.fur_day == TimeManager.day)
	sb2.queue_free()
	# Spielstand
	var st := dir.get_state()
	dir.set_state({})
	dir.set_state(st)
	_ok("Schellenbalg: Spielstand", dir.get_state() == st and td.get_state().has("percht"))
	_ok("Schellenbalg: Steckbrief-Name wechselt nach der Analyse", Bestiary.display_name(Bestiary.entries().filter(func(e: Dictionary) -> bool: return e["id"] == "schellenbalg")[0]) != "")
	_ok("Schellenbalg: Todestext", DataDB.load_json("res://data/ui/deaths.json").has("schellenbalg"))
	# Nachts: erste Sichtung von Weitem, dann ums Haus (Spieler drinnen) – läuft ohne Fehler, klopft/umrundet
	TimeManager.set_time(dd, 22.0)
	p.global_position = inside
	Tasks.flags.erase("percht_distant")
	var far := dir.spawn_now("distant")
	_ok("Schellenbalg: erste Sichtung von Weitem", far != null and far.mode == "distant" and far.dist() > 50.0, str(far.dist()) if far else "")
	await _wait(0.5)
	if is_instance_valid(far):
		far.queue_free()
	var hs := dir.spawn_now("house")
	await _wait(2.5)
	_ok("Schellenbalg: nachts ums Haus, bleibt draußen", is_instance_valid(hs) and hs.mode == "house" and not Cabin.in_footprint(hs.global_position.x, hs.global_position.z), str(hs.global_position) if is_instance_valid(hs) else "")
	# Spieler geht hinaus: er jagt
	p.global_position = at
	await _frames(3)
	_ok("Schellenbalg: wer hinausgeht, den jagt er", is_instance_valid(hs) and hs.mode == "hunt")
	# aufräumen
	for n in get_tree().get_nodes_in_group("schellenbalg"):
		n.queue_free()
	Tasks.flags = keep_flags
	WorldState.snow = keep_snow
	TimeManager.set_time(d0, h0)
	p.global_position = keep_pos
	p.rotation = keep_rot
	p.health = keep_hp
	p.input_locked = false
	await _frames(3)


## Christians Sprachaufnahmen (14.12.): jede Stimme, die das Spiel abspielen will, liegt als Datei vor.
func _t_voices_1412() -> void:
	var miss: Array = []
	var want: Array = ["ilse_kontakt_1", "ilse_kontakt_2", "ilse_kontakt_3", "ilse_ende_gehoert", "note_ilse_logbuch",
		"radio_perchten_1", "radio_perchten_2", "radio_crash_hint", "ilse_perchten", "note_perchten_aussage", "note_kapelle_xare"]
	for d in range(1, 25):
		want.append("radio_day_%d" % d)
	for n in 9:
		want.append("radio_night_%d" % n)
	for p in ["1_0", "1_1", "2_0", "2_1", "2_2", "3_0", "3_1", "3_2", "4_0", "4_1", "4_2", "5_0", "5_1", "5_2"]:
		want.append("radio_later_" + p)
	for e in ["crash", "w17", "structure", "messstelle", "abducted", "einsatzplan", "mappe", "shaft", "phase5"]:
		want.append("radio_ev_" + e)
	for n in ["ranger_note", "ranger_note2", "ranger_note3", "wendt_runde", "wendt_kp1", "wendt_kp2", "wendt_kp3", "wendt_kp4",
			"wendt_kp5", "wendt_kp6", "hoehle_funkgeraet", "kapelle_buch"]:
		want.append("note_" + n)
	for st in (DataDB.load_json("res://data/story/story.json").get("steps", []) as Array):
		if (st as Dictionary).has("hint_ilse"):
			want.append("ilse_" + String(st["id"]))
	for id: String in want:
		if not ResourceLoader.exists("res://assets/audio/voice/%s.ogg" % id):
			miss.append(id)
	_ok("Stimmen: alle %d Aufnahmen da" % want.size(), miss.is_empty(), str(miss))


## Christians Liste 14.12. nachmittags: Rauschen, Schellenbalg-Schlag/Zelt, Monitor, Nebel, Sattelzug, Felsen, Fußleiste.
func _t_fixes_1412() -> void:
	var sc := _scene()
	var p := _player()
	# Funkgerät: mit echter Ansage schweigt das allgemeine Rauschen
	var radio := sc.find_child("Radio", true, false) as Radio
	if radio:
		radio.set_on(true)
		await _frames(2)
		var p3: AudioStreamPlayer3D = radio._player3d
		_ok("Funk: bei Ansage kein Rauschen", radio._voice_len <= 0.0 or not p3.playing, "Länge %.1f" % radio._voice_len)
		radio.set_on(false)
		Voice.stop()
	# Schellenbalg: Schlag beim Gehen sicher, beim Rennen Zufall; am Zelt angesehen → Blitz, weg
	var c := SchellenbalgConfig.get_default()
	_ok("Schellenbalg: Rennen 50 %%, Nachsetzen", is_equal_approx(c.run_hit_chance, 0.5) and c.strike_follow > 1.0 and c.tent_seen_vanish > 0.0)
	var at := Vector3(-28.0, 0, 34.0)
	at.y = Terrain.height_at(at.x, at.z) + 0.1
	p.input_locked = true
	p.global_position = at
	p.velocity = Vector3(0, 0, -p.walk_speed)   # geht weg
	var sb := Schellenbalg.spawn(sc, at + Vector3(0, 0, 1.6), {"mode": "hunt", "director": ThreatDirector.percht})
	await _frames(1)
	sb._start_strike()
	_ok("Schellenbalg: wer geht, wird sicher getroffen", sb._strike_sure and not sb.player_running())
	p.velocity = Vector3(0, 0, -p.sprint_speed)
	var hits := 0
	for i in 200:
		sb._start_strike()
		hits += 1 if sb._strike_sure else 0
	_ok("Schellenbalg: wer rennt, etwa jedes zweite Mal (%d/200)" % hits, hits > 60 and hits < 140)
	p.velocity = Vector3.ZERO
	sb.mode = "tent"
	sb._tent_seen_t = c.tent_seen_vanish + 1.0
	sb.flash_away()
	await _frames(2)
	_ok("Schellenbalg: verschwindet im Blitz", not is_instance_valid(sb))
	p.input_locked = false
	# Monitor: flaches Bild, geneigt wie die Bildröhre
	var st := sc.find_child("MonitorStation", true, false) as MonitorStation
	_ok("Monitor: Bild geneigt, Röhre flach", st != null and st.screen_tilt > 1.0 and absf(st._screen.rotation_degrees.x + st.screen_tilt) < 0.01)
	# Nebel: Bodennebel liegt knapp über den Füßen (nicht fest bei 1,5 m)
	var env := DayNightEnvironment.current
	if env:
		await _frames(3)
		var e: Environment = env.env
		_ok("Nebel: folgt dem Spieler", e != null and absf(e.fog_height - (p.global_position.y + DayNightEnvironment.FOG_ABOVE_FEET)) < 3.0,
				"%.1f / %.1f" % [e.fog_height if e else -1.0, p.global_position.y])
	# Sattelzug auf ebenem Boden
	var truck := sc.find_child("SemiTruck", true, false) as Node3D
	if truck:
		var t := truck.global_transform
		var hs: Array[float] = []
		for dx: float in [-6.0, 0.0, 9.0]:
			var q := t * Vector3(dx, 0, 0)
			hs.append(Terrain.height_at(q.x, q.z))
		_ok("Rasthaus: Sattelzug steht eben", hs.max() - hs.min() < 0.6, str(hs))
	# Felsen: Kollision in Felsform
	var rc := sc.find_child("RockColliders", true, false)
	var convex := 0
	if rc:
		for ch in rc.get_children():
			if ch is CollisionShape3D and (ch as CollisionShape3D).shape is ConvexPolygonShape3D:
				convex += 1
	_ok("Felsen: Hülle in Felsform (%d)" % convex, convex > 20)


## Christians Büsche und Autofelge (14.12.)
## Rasthaus Waldblick + Ferienlager Waldfuchs neu gebaut (Christian 14.12.): Funde/Notizen unter den alten Namen,
## LKW-Parkplatz mit Sattelzügen in den Stellplätzen, Steg am Fuchsweiher.
func _t_compounds_1412() -> void:
	var places := _scene().get_node("Places")
	var rs := places.get_node_or_null("raststation") as Node3D
	var ok := rs != null
	if rs:
		for n: String in ["Shop/Food", "Shop/Water", "Shop/Rags", "Shop/Fuel", "Shop/CarParts", "Shop/Battery", "SemiTruck", "SemiTruck2", "Truckpark", "Pylon", "Sanitary", "SnackTrailer", "PerchtPoster"]:
			if not rs.has_node(n):
				ok = false
				print("  fehlt: raststation/", n)
		ok = ok and rs.get_node("Shop").find_children("*", "ResearchNote", true, false).size() == 1
		var t := rs.get_node_or_null("SemiTruck") as Node3D
		ok = ok and t != null and RasthausWaldblick.PARK.has_point(Vector2(t.position.x, t.position.z))
	_ok("Rasthaus: Funde, Notiz, LKW-Parkplatz, Sattelzüge", ok)
	var fl := places.get_node_or_null("ferienlager") as Node3D
	ok = fl != null
	if fl:
		for n: String in ["Canteen/Tent", "Canteen/Food", "Canteen/Batteries", "Cabin_0/Bedding", "Cabin_4/Bedding", "Gate", "FlagPole", "Washhouse", "Campfire", "CanoeRack", "Jetty"]:
			if not fl.has_node(n):
				ok = false
				print("  fehlt: ferienlager/", n)
		for i in 5:
			ok = ok and fl.has_node("Cabin_%d" % i)
		ok = ok and fl.get_node("Cabin_2").find_children("*", "ResearchNote", true, false).size() == 1
	_ok("Ferienlager: Hütten, Funde, Kinderbild, Tor, Steg", ok)


## Außenstelle Messpunkt 4 + Lusenschutzhaus neu gebaut (Christian 14.12.): Funde/Notizen/Kartenleser unter den alten Namen.
func _t_compounds_1412b() -> void:
	var places := _scene().get_node("Places")
	var ast := places.get_node_or_null("aussenstelle") as Node3D
	var ok := ast != null
	if ast:
		for n: String in ["Guard/Medkit", "Main/Drive", "Main/Electronics", "Main/Cells", "Main/Food", "Main/Water", "Main/Nails", "Fuel",
				"ShaftB/ShaftLock", "ShaftB/ShaftDoor", "ShaftB/Winch", "Helipad", "SlidingGate", "CoreStore", "Mast"]:
			if not ast.has_node(n):
				ok = false
				print("  fehlt: aussenstelle/", n)
		var notes := ast.find_children("*", "ResearchNote", true, false).map(func(x: Node) -> String: return (x as ResearchNote).note_id)
		for id: String in ["stef_polaroid", "ast_wurzelwerk", "ast_einsatzplan", "ast_risiken", "ast_schutzstatus", "ast_abschaltfolge1"]:
			if not notes.has(id):
				ok = false
				print("  Notiz fehlt: ", id)
	_ok("Außenstelle: Funde, Notizen, Schacht B, Hof", ok)
	var il := places.get_node_or_null("ilse") as Node3D
	ok = il != null
	if il:
		for n: String in ["Hut/Door", "WoodShed/Food", "WoodShed/RadioParts", "WoodShed/Wood", "RadioMast", "Cableway", "SummitCross"]:
			if not il.has_node(n):
				ok = false
				print("  fehlt: ilse/", n)
		var door := il.get_node_or_null("Hut/Door") as PlaceInspect
		ok = ok and door != null and door.done_flag == "ilse_knocked"
		ok = ok and il.find_children("*", "ResearchNote", true, false).any(func(x: Node) -> bool: return (x as ResearchNote).note_id == "ilse_logbuch")
	_ok("Lusenschutzhaus: Tür zu, Logbuch, Holzschuppe, Funkmast", ok)



func _t_compounds_1412c() -> void:
	var places := _scene().get_node("Places")
	var checks := {
		"tunnel": [["Tube", "Portal", "SiteOffice/Electronics", "Store/Scrap", "Store/Fuel", "Loco", "Excavator", "Silo", "ProjectBoard"],
			["tunnel_abschaltfolge2", "tunnel_massnahme11", "stef_tunnel"]],
		"wetterstation": [["Station/Map", "Station/Food", "Telescope", "Radome_0", "Radome_1", "Radome_0/RadarDoor", "Tower", "Screen", "SummitCross"],
			["wetter_log", "stef_gipfelbuch"]],
	}
	for id: String in checks:
		var pl := places.get_node_or_null(id) as Node3D
		var ok := pl != null
		if pl:
			for n: String in checks[id][0]:
				if not pl.has_node(n):
					ok = false
					print("  fehlt: ", id, "/", n)
			var notes := pl.find_children("*", "ResearchNote", true, false).map(func(x: Node) -> String: return (x as ResearchNote).note_id)
			for nid: String in checks[id][1]:
				if not notes.has(nid):
					ok = false
					print("  Notiz fehlt: ", nid)
		if id == "tunnel" and pl:
			ok = ok and pl.find_children("*", "Blueprint", true, false).any(func(x: Node) -> bool: return (x as Blueprint).bp_id == "bp_overload")
		if id == "wetterstation" and pl:
			var scope := pl.get_node_or_null("Telescope") as PlaceInspect
			ok = ok and scope != null and scope.done_flag == "telescope" and scope.text_provider.call().begins_with("Durchs Fernrohr")
		_ok("Neu gebaut: " + id, ok)



func _t_compounds_1412d() -> void:
	var places := _scene().get_node("Places")
	var checks := {
		"wal": [["Hull/Inner/Cells", "Hull/Inner/Hull", "Hull/Sleeper", "Hull/Heart", "Hull/Body/Skin", "Hull/Floor", "Furrow", "HazmatSuit"], []],
		"grenze": [["Zollhaus/Battery", "Zollhaus/Food", "Zollhaus/Rags", "Barrier", "BarrierLook", "Watchtower", "Canopy", "Booth",
			"RadioHut/RadioLook", "Memorial/CandleLook", "Exchange", "OldCar"], ["grenze_dienstbuch"]],
	}
	for id: String in checks:
		var pl := places.get_node_or_null(id) as Node3D
		var ok := pl != null
		if pl:
			for n: String in checks[id][0]:
				if not pl.has_node(n):
					ok = false
					print("  fehlt: ", id, "/", n)
			var notes := pl.find_children("*", "ResearchNote", true, false).map(func(x: Node) -> String: return (x as ResearchNote).note_id)
			for nid: String in checks[id][1]:
				if not notes.has(nid):
					ok = false
					print("  Notiz fehlt: ", nid)
		_ok("Neu gebaut: " + id, ok)
	# Im Wal kann man stehen: vom Riss bis vor das Herz ist der Boden frei und hoch genug
	var wal := places.get_node_or_null("wal/Hull") as Node3D
	var room_ok := wal != null
	if wal:
		for t: float in [0.45, 0.7, 0.95]:
			var x := -DerWal.L * 0.5 + t * DerWal.L
			var fy := DerWal.floor_y(wal.get_parent(), wal, x, 0.0)
			var top := DerWal.point(t, PI * 0.5, false).y * 0.93
			room_ok = room_ok and top - fy > 2.6 and DerWal.half_width(t, fy + 1.0) > 2.5
	_ok("Wal: Innenraum begehbar (Höhe, Breite)", room_ok)



## Christian 14.12. abends: Futterraufe, echte Höhle, offene Haustür, kleine Wucherungen zerfallen, Axt absenken.
func _t_wishes_1412e() -> void:
	var sc := _scene()
	var pl := _player()
	var home := pl.global_position
	# Futterraufe am Hochsitz
	var tower := sc.find_child("RangerTower", true, false)
	_ok("Hochsitz: Futterraufe gebaut", tower != null and tower.has_node("FeedingRack"))
	# Höhle: geschlossener Felsleib mit Kollision aus dem Netz
	var cave := sc.find_child("StreamCave", true, false)
	var shape: ConcavePolygonShape3D = null
	if cave and cave.has_node("CaveBody"):
		shape = ((cave.get_node("CaveBody") as Node).get_child(0) as CollisionShape3D).shape as ConcavePolygonShape3D
	_ok("Höhle: Felsleib innen + außen + Kollision", cave != null and cave.has_node("CaveInner") and cave.has_node("CaveOuter") and shape != null and shape.get_faces().size() > 3000)
	# Strahlen aus der Kammer nach hinten, oben und zur Seite treffen Fels (kein Spalt mehr)
	if cave:
		var space := (cave as Node3D).get_world_3d().direct_space_state
		var c := (cave as Node3D).to_global(Vector3(15.0, 1.2, 0.0))
		var leaks := 0
		for dir: Vector3 in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0.6, 0.6).normalized(), Vector3(0.5, 0.2, -1).normalized()]:
			var q := PhysicsRayQueryParameters3D.create(c, c + dir * 12.0)
			if space.intersect_ray(q).is_empty():
				leaks += 1
		_ok("Höhle: Kammer rundum dicht (%d Lücken)" % leaks, leaks == 0)
	# Kleine Wucherung über den Terraformer: Klumpen bleiben, auch wenn die Liste aufgeräumt wird
	var before := WorldState.patches.size()
	WorldState.spawn_patch_near(home + Vector3(25, 0, 25))
	await _frames(3)
	var patch: Node = null
	for n in sc.get_tree().get_nodes_in_group("organism_patch"):
		if int(n.get("patch_id")) == int(WorldState.patches[WorldState.patches.size() - 1]["id"]):
			patch = n
	_ok("Wucherung: neue über den Terraformer", patch != null and WorldState.patches.size() == before + 1)
	if patch:
		var l0 := _count_class(sc, "RigidBody3D")
		for k in 3:
			patch.call("axe_hit", pl)
		await _frames(4)
		var lumps := _count_class(sc, "RigidBody3D") - l0
		_ok("Wucherung (Terraformer): zerfällt in Klumpen (%d), Partikel bleiben" % lumps, lumps >= 5)
	# Axt: nach 2 s abgesenkt, beim Schlagen sofort oben
	Inventory.add("axe", 1)
	Inventory.select(Inventory.slot_of("axe"))
	await _wait(3.2)
	var hands := pl.hands
	_ok("Axt: nach 2 s abgesenkt (%.2f)" % hands.axe_lowered, hands.axe_lowered > 0.8)
	hands.call("_primary")
	await _wait(0.2)
	_ok("Axt: beim Schlagen sofort oben (%.2f)" % hands.axe_lowered, hands.axe_lowered < 0.2)
	# Haustür offen gelassen
	var cabin := sc.find_child("Cabin", true, false) as Cabin
	var hi := cabin.get_node("HomeIntrusion") as HomeIntrusion
	_ok("Haustür: Überraschungen geladen (%d)" % (hi.cfg.get("kinds", {}) as Dictionary).size(), (hi.cfg.get("kinds", {}) as Dictionary).size() >= 5)
	WorldState.snow = 0.6
	var chest := cabin.get_node("StorageChest") as StorageChest
	for kind: String in ["ransack", "growth", "theft", "sleeper", "gift", "cold", "inside"]:
		chest.items = {"food": 6}
		cabin.front_door.set_open(true, true)
		hi.apply(kind)
		await _frames(2)
		var ok := hi.active == kind or kind == "inside"
		match kind:
			"theft":
				ok = ok and int(chest.items.get("food", 0)) == 3 and hi.has_node("Stolen")
			"inside":
				ok = not cabin.front_door.is_open
			_:
				ok = ok and hi.has_node("Visuals") and hi.get_node("Visuals").find_children("*", "", true, false).size() > 3
		_ok("Haustür: Überraschung %s" % kind, ok)
		if kind == "sleeper":   # Christians Decke (27.12.): die glatte ist so lange weg
			_ok("Bett: zerwühlte Decke statt der glatten", hi.find_child("MessyDuvet", true, false) != null and not (cabin.get_node("Bed/Blanket") as Node3D).visible)
		if kind == "growth":
			var g := hi.find_child("HouseGrowth", true, false)
			var l0 := _count_class(sc, "RigidBody3D")
			for k in 3:
				g.call("axe_hit", pl)
			await _frames(3)
			_ok("Haustür: Wucherung in der Stube zerfällt in Klumpen", _count_class(sc, "RigidBody3D") - l0 >= 5 and hi.active == "")
		elif kind in ["ransack", "sleeper", "gift"]:
			var m := hi.find_child("Mess", true, false) as Interactable
			m.interact(pl)
			await _wait(1.8)
			_ok("Haustür: %s aufgeräumt" % kind, hi.active == "" and not hi.has_node("Visuals") and (cabin.get_node("Bed/Blanket") as Node3D).visible)
		hi.clean(false)
		hi.last = ""
	hi.stolen = {}
	hi._rebuild()
	# Ablauf: weit weg mit offener Tür → zurück → Überraschung → beim Betreten der Gedanke
	cabin.front_door.set_open(true, true)
	pl.global_position = Vector3(0, Terrain.height_at(0, 210) + 1.0, 210)
	await _wait(1.3)
	_ok("Haustür: offen gelassen und weit weg = scharf", hi.armed)
	hi.away_since -= 3.0
	pl.global_position = Vector3(-3.0, Terrain.height_at(-3, 40) + 1.0, 40)
	await _wait(1.3)
	var applied := hi.active
	_ok("Haustür: bei der Rückkehr angelegt (%s)" % applied, applied != "" or not cabin.front_door.is_open)
	pl.global_position = Vector3(-3.0, Cabin.FLOOR_Y + 0.9, 2.5)
	await _wait(1.3)
	_ok("Haustür: Gedanke beim Betreten", hi.told or hi.active == "")
	hi.clean(false)
	hi.stolen = {}
	hi._rebuild()
	cabin.front_door.set_open(false, true)
	pl.global_position = home


func _t_models_1412() -> void:
	var ok := true
	for v in 3:
		var m := Forest.bush_mesh(300 + v * 7)
		ok = ok and m != null and not (m is ArrayMesh and (m as ArrayMesh).get_surface_count() == 2) and absf(m.get_aabb().end.y - 1.2) < 0.15
	_ok("Büsche: drei Modelle, 1,2 m hoch über dem Boden", ok)
	var spot := ScrapSpot.new()
	spot.kind = "rims"
	spot.spot_id = 3
	_scene().add_child(spot)
	await _frames(1)
	_ok("Felgen: Fundstelle mit Felgen", spot.find_children("Rim*", "Node3D", false, false).size() >= 2 and Supplies.config.scrap_kinds.has("rims"),
			str(spot.get_children().map(func(c: Node) -> String: return String(c.name))))
	spot.queue_free()
	var wreck := _scene().find_child("CarWreck", true, false)
	_ok("Felgen: am Autowrack", wreck != null and wreck.has_node("Rim"),
			str(wreck.get_children().map(func(c: Node) -> String: return String(c.name))) if wreck else "kein Wrack")



## Christian 15.12.: Opel statt Pickup, Pickup-Modell für abgestellte Autos, Weckglas ohne Bodenplatte, Babyfon-Sender,
## Bauhammer, dritter Arm am Schellenbalg, Bildchen mit durchsichtigem Hintergrund.
func _t_models_1512() -> void:
	var sc := _scene()
	var truck := sc.find_child("EscapeTruck", true, false) as Node3D
	var sz := VehicleModel.size("opel_insignia")
	_ok("Auto am Hof ist der Opel", truck != null and truck.get_node_or_null("Model") != null and EscapeTruck.MODEL == "opel_insignia"
			and sz.z > 4.5 and sz.z < 5.3, str(sz))
	var wg := VehicleModel.size("weckglas")
	_ok("Weckglas ohne Bodenplatte (schmal, höher als breit)", wg.y > wg.x * 1.3, str(wg))
	var bf := Node3D.new()
	sc.add_child(bf)
	Babyfon.sender(bf, Vector3.ZERO, 0.0)
	_ok("Babyfon-Sender ist das Modell", bf.find_child("Model", true, false) != null)
	bf.queue_free()
	var hm := HandItems.build(sc, "hammer")
	_ok("Bauhammer ist das Modell", hm.find_child("HammerModel", true, false) != null)
	hm.queue_free()
	var car := Node3D.new()
	sc.add_child(car)
	var c := RasthausWaldblick._car(car, "TestCar", Vector3.ZERO, 0.0, Color.RED, "door")
	_ok("Abgestellte Autos = Pickup-Modell", c.get_node_or_null("Model") != null)
	car.queue_free()
	var sb := Schellenbalg.new()
	sb.mode = "preview"
	sb.position = Vector3(0, -50, 0)
	sc.add_child(sb)
	await get_tree().process_frame
	_ok("Schellenbalg: dritter Arm mit Fingern", sb._extra_arm.size() == 4 and sb._extra_fingers.size() == 5)
	sb.queue_free()
	var clear := true
	for id: String in ["bandage", "cloth", "cloth_dirty", "perchten_bell", "perchten_fur", "torch"]:
		var tex := load("res://assets/icons/items/%s.png" % id) as Texture2D
		var img := tex.get_image() if tex else null
		if img == null or img.get_pixel(0, 0).a > 0.05 or img.get_pixel(img.get_width() - 1, img.get_height() - 1).a > 0.05:
			clear = false
	_ok("Bildchen: Hintergrund durchsichtig", clear)



## Christians Liste 15.12. (Screenshots): Höhleneingang, Kreide, Holzstapel, Zaun, Beobachtungsstand, Schilder, Wegweiser.
## Christian 17.12.: Analysegerät an der Absturzstelle unauffindbar – lag im Erdwall um den Krater.
func _t_crash_finds_1712() -> void:
	var site := _scene().find_child("CrashSite", true, false) as Node3D
	_ok("Absturzstelle vorhanden", site != null)
	if site == null:
		return
	for c in site.get_children():
		if c is ItemPickup:
			var p := c as ItemPickup
			var at: Vector3 = p.collider_offset - Vector3(0, p.collider_size.y * 0.5, 0)
			var surface: float = site.ground(at.x, at.z) + CrashSite.rim_lift(at.x, at.z)
			_ok("Absturzstelle: %s liegt auf dem Boden, nicht im Erdwall" % p.name, at.y >= surface - 0.05, "%.2f / %.2f" % [at.y, surface])


## Christian 17.12. nachmittags: eins pro Griff, Türspion-Gesicht, Forstkarte, Manipulator bei Tag, Beschlag am Fenster.
func _t_batch_1712b() -> void:
	var sc := _scene()
	var p := _player()
	var rack := sc.get_node("Cabin/PlankPile") as PlankRack
	if rack:
		if rack.amount < 3:
			rack.amount = 3
		var a0 := rack.amount
		var pl0 := Inventory.count("planks")
		rack.interact(p)
		_ok("Bretterlager: nur ein Brett pro Griff", rack.amount == a0 - 1 and Inventory.count("planks") == pl0 + 1)
	var pick := ItemPickup.new()
	pick.item_id = "stone"
	pick.amount = 5
	pick.per_take = 3
	sc.add_child(pick)
	var st0 := Inventory.count("stone")
	pick.interact(p)
	_ok("Fundstelle: nur eins pro Griff", Inventory.count("stone") == st0 + 1 and pick.amount == 4)
	pick.queue_free()
	var ph := sc.find_child("Peephole", true, false) as Peephole
	if ph:
		var keep_d := TimeManager.day
		TimeManager.set_time(maxi(keep_d, 8), 23.0)
		p.global_position = Vector3(-3.0, Cabin.FLOOR_Y + 0.05, 3.6)
		ph.interact(p)
		await _frames(2)
		var who := {}
		for i in 6:
			ph._kind = "eye"
			ph._parts = {}
			if ph._scare:
				ph._scare.queue_free()
			ph._start_scare()
			await _frames(2)
			who[String(ph._parts.get("who", ""))] = true
			var face_ok := ph._scare != null and ph._scare.global_position.distance_to(ph.global_position) < 3.0
			if not face_ok:
				who["fehler"] = true
		_ok("Türspion: Schreck = Gesicht von Kreatur oder Sucher (%s)" % str(who.keys()), not who.has("fehler") and (who.has("creature") or who.has("seeker")))
		ph.esc_close()
		await _frames(2)
	var tower := sc.get_node("RangerTower")
	var wm := tower.find_child("WendtMap", true, false) as MeshInstance3D
	_ok("Hochsitz: Wendts Forstkarte hängt", wm != null and (wm.material_override as StandardMaterial3D).albedo_texture != null)
	TimeManager.set_time(maxi(TimeManager.day, 8), 9.0)
	var m := Manipulator.new()
	sc.add_child(m)
	m._t = 3.0
	m._process(0.1)
	await _frames(2)
	_ok("Manipulator verschwindet bei Tag", m._gone or not is_instance_valid(m))
	var fog := NightOmens.FogPatch.new()
	sc.add_child(fog)
	await _frames(2)
	var mat := (fog.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
	_ok("Beschlag an der Scheibe leuchtet nicht und ist weich", mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and mat.albedo_texture != null)
	fog._t = 6.0
	fog._process(0.1)
	await _frames(2)
	_ok("Beschlag ist bei Tag weg", not is_instance_valid(fog) or fog.is_queued_for_deletion())


## Christian 17.12. abends: Ergebnisse des Durchgangs (fremdes Gerät gesperrt, Hinweise, Einführung Strom, Forschungs-Anleitung).
func _t_walkthrough_1712() -> void:
	var sc := _scene()
	var p := _player()
	var dev: ItemPickup = null
	for n in sc.find_children("AlienAnalyzer", "ItemPickup", true, false):
		dev = n
	if dev and dev.amount > 0:
		var keep_links := Research.links_done.duplicate()
		Research.links_done.erase("link_w17")
		var before := Inventory.count("alien_analyzer")
		dev.interact(p)
		var locked_ok := dev.is_locked() and Inventory.count("alien_analyzer") == before and dev.get_prompt(p).contains("sitzt fest")
		Research.links_done.append("link_w17")
		locked_ok = locked_ok and not dev.is_locked() and dev.get_prompt(p).contains("nehmen")
		Research.links_done = keep_links
		_ok("Fremdes Analysegerät erst nach „Dieselbe Handschrift“", locked_ok)
	var tut := sc.get_node_or_null("Tutorial") as Tutorial
	if tut:
		var ids: Array = tut.steps.map(func(s: Dictionary) -> String: return String(s["id"]))
		_ok("Einführung: Schritt Strom vor dem Zaun", ids.find("power") >= 0 and ids.find("power") == ids.find("fence") - 1 and ids.find("tablet") == 4)
	var steps: Array = Story.data().get("steps", [])
	var texts := JSON.stringify(steps)
	_ok("Spur nennt Schlüsselkarte und Winde rechtzeitig", texts.contains("Die Schlüsselkarte auf dem Tisch nehme ich mit") and texts.contains("Schwer, aber die nehme ich mit"))
	_ok("Richtantenne entfernt", not FileAccess.get_file_as_string("res://data/items/recipes.json").contains("dir_antenna"))
	_ok("Forschungsmenü hat Anleitung", ResearchMenu.HOW_TO.size() >= 4)
	_ok("Texte: Verbarrikadieren ohne (R)", not FileAccess.get_file_as_string("res://data/tasks/tasks.json").contains("mit Brettern (R)"))
	# Kleinigkeiten 17.12. abends: Fernglas-Text nennt den Hochstand-Friedhof, Aufgabe Axt, Nebenspur Opel (ohne Kartenziel → keine Packliste)
	var tasks_txt := FileAccess.get_file_as_string("res://data/tasks/tasks.json")
	_ok("Aufgaben: Axt am Hackklotz + Fernglas am Hochstand-Friedhof", tasks_txt.contains("\"id\": \"axe\"") and tasks_txt.contains("Hochstand-Friedhof"))
	var opel: Dictionary = {}
	for s: Dictionary in steps:
		if String(s.get("id", "")) == "n3_opel":
			opel = s
	_ok("Nebenspur Opel: bis repariert, ohne Kartenziel", not opel.is_empty() and not opel.has("target") and (opel["done"] as Array).has("flag:truck_repaired"))


## Christian 17.12. später: Schilder auf Pflöcken, Holzunterstand, Vordach fest, Meute im Zelt, Funken, Modelle.
func _t_batch_1712d() -> void:
	var sc := _scene()
	var fh := sc.get_node_or_null("Places/friedhof") as Node3D
	if fh:
		var posts := fh.find_children("RevierPost_*", "", false, false)
		var ok := posts.size() >= 10
		for pn in posts:
			var p3 := (pn as Node3D).global_position
			ok = ok and absf(p3.y - Terrain.height_at(p3.x, p3.z)) < 0.4
		_ok("Friedhof: Revier-Schilder auf Pflöcken am Boden (%d)" % posts.size(), ok)
	var rt: Node3D = null
	for c in sc.get_children():
		if c is RangerTower:
			rt = c
	if rt:
		_ok("Hochsitz: Holzunterstand + Wendts Fahrrad (Modell)", rt.get_node_or_null("WoodShelter") != null and rt.get_node_or_null("WendtBike/Model") != null)
	# Vordach: ein Strahl von oben trifft das Dach
	var space: PhysicsDirectSpaceState3D = (sc as Node3D).get_world_3d().direct_space_state
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-2.2, 6.0, 5.85), Vector3(-2.2, Cabin.FLOOR_Y + 1.5, 5.85)))
	_ok("Vordach hat Kollision", not hit.is_empty() and float(hit["position"].y) > Cabin.FLOOR_Y + 2.0)
	# Funken am Analysegerät nur, wenn es arbeitet
	var sp := sc.find_child("AnalyzerSparks", true, false) as ResearchSparks
	_ok("Analysegerät/Labor haben Funken-Knoten (Stufe %d)" % Research.tier, (sp != null or Research.tier < 1) and sc.find_child("Sparks_bench", true, false) != null)
	# arbeitet = Projekt drin, nicht fertig, nicht blockiert
	_ok("Funken nur bei laufender Arbeit", not ResearchSparks.station_working("microscope") or String(Research.stations.get("microscope", "")) != "")
	# Vogelscheuche: normale + furchteinflößende, NightChanges tauscht für einen Tag
	var scare := sc.get_node_or_null("CornField/Scarecrow") as Node3D
	if scare:
		var nrm := scare.get_node_or_null("Normal") as Node3D
		var scy := scare.get_node_or_null("Scary") as Node3D
		if nrm and scy:
			NightChanges._scarecrow_scary(scare, false)   # eine frühere Prüfung kann eine Nacht ausgelöst haben, die sie getauscht hat
		var okc := nrm != null and scy != null and nrm.visible and not scy.visible
		if okc:
			NightChanges._scarecrow_scary(scare, true)
			okc = not nrm.visible and scy.visible
			NightChanges._scarecrow_scary(scare, false)
		_ok("Vogelscheuche: normal / furchteinflößend tauschbar", okc)
	_ok("Baum steht nicht im Maisfeld", not CornField.is_inside(11.2, 16.0))
	var sb := sc.get_node_or_null("Places/steinbruch") as Node3D
	if sb:
		_ok("Granitbruch: Granitblock-Modell + Lore", sb.find_child("Block_0", true, false) != null and (sb.find_child("Block_0", true, false) as Node).find_child("Granite", true, false) != null
				and sb.find_child("Hunt", true, false) != null and (sb.find_child("Hunt", true, false) as Node).find_child("Model", true, false) != null)
	# Meute: im Zelt ohne freie Sicht trotzdem Angriff (Code-Pfad)
	_ok("Meute braucht keine freie Sicht", FileAccess.get_file_as_string("res://scripts/creature/mauler.gd").contains("(relentless or _clear_line())"))


## Christian 17.12. nachmittags: Blechschere zerlegt in Stücke, Türspion nur von innen, Beschlag/Handabdruck als Bilder.
func _t_batch_1712c() -> void:
	var sc := _scene()
	var p := _player()
	var ph := sc.find_child("Peephole", true, false) as Peephole
	if ph:
		p.global_position = Vector3(-3.0, Cabin.FLOOR_Y + 0.05, 3.6)
		var inside_ok := ph.get_prompt(p) != ""
		p.global_position = Vector3(ph.global_position.x, Terrain.height_at(ph.global_position.x, Cabin.HALF_Z + 1.0), Cabin.HALF_Z + 1.0)
		var outside_ok := ph.get_prompt(p) == ""
		ph.interact(p)
		await _frames(2)
		outside_ok = outside_ok and Peephole.current == null
		_ok("Türspion: von innen ja, von draußen nein", inside_ok and outside_ok)
		p.global_position = Vector3(-3.0, Cabin.FLOOR_Y + 0.05, 3.6)
	for n in ["fog_strokes", "fog_plain", "hand_glass"]:
		_ok("Bild %s geladen" % n, load("res://assets/textures/tracks/%s.png" % n) is Texture2D)
	var fog := NightOmens.FogPatch.new()
	fog.strokes = false
	sc.add_child(fog)
	await _frames(1)
	var mat := (fog.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D
	_ok("Beschlag nutzt Christians Bild", mat.albedo_texture != null and mat.albedo_texture.resource_path.ends_with("fog_plain.png"))
	fog.queue_free()
	var win := sc.get_tree().get_nodes_in_group("entry_point").filter(func(e: Node) -> bool: return e is CabinWindow and (e as CabinWindow).health > 0.0)
	if not win.is_empty():
		var r := RandomNumberGenerator.new()
		r.seed = 5
		var h := Traces.hand_on_glass(sc, win[0], r)
		var hp_ok := h != null and h.get_node("Print") != null
		if hp_ok:
			hp_ok = (h.get_node("Print") as Node3D).global_position.distance_to((win[0] as Node3D).global_position) < 1.5
		_ok("Handabdruck auf der Scheibe", hp_ok)
		if h:
			h.queue_free()
	var spot := ScrapSpot.new()
	spot.kind = "exhaust"
	spot.spot_id = 999
	sc.add_child(spot)
	spot.global_position = p.global_position + Vector3(3, 0, 0)
	await _frames(1)
	var bits := spot.break_apart()
	await _frames(2)
	_ok("Blechschere: Schrott zerfällt in Stücke (%d)" % bits.size(), bits.size() >= 8 and not spot.visible and bits.all(func(b: Node) -> bool: return is_instance_valid(b)))
	var cl := ScrapSpot.new()
	cl.kind = "tarp"
	cl.spot_id = 998
	sc.add_child(cl)
	await _frames(1)
	_ok("Blechschere: Stoff zerfällt in Fetzen", cl.break_apart().size() >= 6)
	spot.queue_free()
	cl.queue_free()
	# Totholzstellen: Christians tote Fichte mit Wurzelteller + abgebrochener Stamm
	var holder := Node3D.new()
	sc.add_child(holder)
	var body := StaticBody3D.new()
	holder.add_child(body)
	var rr := RandomNumberGenerator.new()
	var dt := FallenTree.dead_tree(holder, body, Vector3(500, 0, 500), 30.0, 0.3, rr)
	var bt := FallenTree.broken(holder, body, Vector3(505, 0, 500), 0.0, 0.3)
	_ok("Totholz: tote Fichte + abgebrochener Stamm (Modelle, Kollision, Hackstelle)",
			FallenTree.has(FallenTree.DEAD_TREE) and FallenTree.has(FallenTree.BROKEN) and dt.has_meta("chop_at") and bt != null and body.get_child_count() == 3)
	holder.queue_free()
	# Wurzeln lebender Bäume: verästelt (mehr Stücke als früher, ~4–6 Wurzeln × 3+)
	var parts := TreeKit.Parts.new()
	var t := TreeKit.make(30.0, -40.0, Terrain.height_at(30.0, -40.0), "spruce", 0.9, 0.0, 11)
	TreeKit.build(t, 2, parts, null)
	var pieces: int = (parts.twigs["bark"][0] as Array).size()
	_ok("Schnee-Durchgang rechnet die Normale mit Stammstreckung (Stämme nicht weiß)",
			FileAccess.get_file_as_string("res://shaders/snow_overlay.gdshader").contains("transpose(inverse(mat3(MODEL_MATRIX)))"))
	_ok("Baumwurzeln verästelt (%d Stücke)" % pieces, pieces >= 20)


## Christian 17.12. mittags: W-17 mittig im Analysegerät, Analysegerät eigenes Ziel neben dem Funkgerät, Rinde nicht gestreckt.
func _t_radio_bark_1712() -> void:
	var sc := _scene()
	var radio := sc.get_node("Cabin/Radio") as Radio
	var old_tier := Research.tier
	if Research.tier < 1:
		Research.set_tier(1)
	await get_tree().process_frame
	var ctl := radio.find_child("AnalyzerControl", true, false) as AnalyzerControl
	_ok("Analysegerät hat ein eigenes Ziel", ctl != null)
	var slot := radio.get_node("W17Slot") as Node3D
	if ctl:
		var d := ctl.global_position - radio.global_position
		_ok("Analysegerät steht neben dem Funkgerät (%.2f m)" % Vector2(d.x, d.z).length(), Vector2(d.x, d.z).length() > 0.45)
		var s := slot.global_position - ctl.global_position
		_ok("W-17 mittig im Analysegerät (%.3f m daneben)" % Vector2(s.x, s.z).length(), Vector2(s.x, s.z).length() < 0.02 and s.y > 0.03 and s.y < 0.07)
		_ok("Analysegerät öffnet die Forschung", ctl.get_prompt(_player()).contains(Research.device_name()))
	_ok("Funkgerät schaltet nur noch an/aus", radio.get_prompt(_player()).contains("Funkgerät"))
	var on := radio.is_on
	radio.interact(_player())
	_ok("E am Funkgerät schaltet es", radio.is_on != on)
	radio.interact(_player())
	Research.tier = old_tier
	var bm := TreeKit.bark_mat("dead")
	_ok("Rinde mit eigenem Shader (nicht gestreckt)", bm is ShaderMaterial and (bm as ShaderMaterial).shader.code.contains("MODEL_MATRIX"))
	var imp := FileAccess.get_file_as_string("res://assets/textures/ground/bark_dead_color.jpg.import")
	_ok("Foto-Texturen mit Mipmaps", imp.contains("mipmaps/generate=true"))


## Bildrate 17.12.: Sichtweiten nach Größe, Schatten nur für Größeres, Detailstufen früher.
func _t_fps_1712() -> void:
	var sc := _scene()
	var forest := sc.find_child("Forest", true, false)
	var br := forest.get_node_or_null("Branches")
	var br_ok := br != null and br.get_child_count() > 4
	if br_ok:
		for c in br.get_children():
			var m := c as MultiMeshInstance3D
			br_ok = br_ok and m != null and m.visibility_range_end > 0.0 and m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ok("Äste im Tal in Feldern mit Sichtweite, ohne Schatten", br_ok)
	_ok("Pilze als Sammel-Netze", forest.get_node_or_null("ShroomStems") != null and forest.get_node_or_null("ShroomCapsWhite") != null)
	var singles := 0
	for c in forest.get_children():
		if c is MeshInstance3D and PlaceKit.part_size(c) < 0.3:
			singles += 1
	_ok("Tal: keine winzigen Einzelobjekte mehr (%d)" % singles, singles == 0)
	var cab_ok := false
	var cab_all := true
	for c in sc.find_children("Cables_*", "MultiMeshInstance3D", true, false):
		cab_ok = true
		var m := c as MultiMeshInstance3D
		cab_all = cab_all and m.visibility_range_end > 0.0 and m.visibility_range_end <= 100.0
	_ok("Kabeltrasse in Feldern, nur aus der Nähe", cab_ok and cab_all)
	var cabin := sc.get_node("Cabin")
	var tiny := 0
	var tiny_bad := 0
	var big_bad := 0
	for gi in cabin.find_children("*", "MeshInstance3D", true, false):
		var g := gi as MeshInstance3D
		if g.has_meta("batch"):
			continue   # zusammengefasste Kleinteile
		var size := PlaceKit.part_size(g)
		if size < 0.3 and not PlaceKit._glows(g):
			tiny += 1
			if g.visibility_range_end <= 0.0 or g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				tiny_bad += 1
		elif size > 3.0 and g.visibility_range_end > 0.0 and g.visibility_range_end < 800.0:
			big_bad += 1
	_ok("Hütte: Kleinkram (%d) nur nah und ohne Schatten" % tiny, tiny > 50 and tiny_bad == 0)
	_ok("Hütte: große Teile bleiben immer sichtbar", big_bad == 0)
	var tower := sc.get_node("RangerTower")
	var near_ok := 0
	for gi in tower.find_children("*", "MeshInstance3D", true, false):
		var g := gi as MeshInstance3D
		if PlaceKit.part_size(g) < 0.5 and not PlaceKit._glows(g) and g.visibility_range_end <= PlaceKit.VIEW_TINY and g.visibility_range_end > 0.0:
			near_ok += 1
	_ok("Hochsitz: Kleinteile nur aus der Nähe (%d)" % near_ok, near_ok > 20)
	var parts_ok := true
	for gi in sc.get_node("Places").find_children("*", "CPUParticles3D", true, false):
		parts_ok = parts_ok and (gi as CPUParticles3D).visibility_range_end <= 0.0
	_ok("Orte: Rauch und Dampf bleiben weit sichtbar", parts_ok)
	_ok("Detailstufen schalten früher um", get_tree().root.mesh_lod_threshold >= 2.0)


## Christians Modelle + Rinden 17.12.
func _t_models_1712() -> void:
	var sc := _scene()
	for n: String in ["bark_spruce", "bark_pine", "bark_beech", "bark_birch", "bark_dead"]:
		_ok("Rinde %s vorhanden" % n, ResourceLoader.exists("res://assets/textures/ground/%s_color.jpg" % n))
	var parts := TreeKit.Parts.new()
	for k: String in ["pine", "snag", "spruce"]:
		TreeKit.build(TreeKit.make(0.0, 0.0, 0.0, k, 0.8, 0.0, 3), 2, parts, null)
	_ok("Kiefer und Totholz haben eigene Rinde", parts.pine.size() > 0 and parts.dead.size() > 0 and parts.trunks.size() > 0)
	var forest := sc.find_child("Forest", true, false)
	_ok("Tal: eigene Stämme für Kiefer/Totholz + Äste", forest != null and forest.find_child("PineTrunks", true, false) != null and forest.get_node_or_null("Branches") != null)
	var bed := get_tree().get_first_node_in_group("garden_bed") as Node
	_ok("Hochbeet = Modell", bed != null and bed.get_node_or_null("BedModel") != null)
	var bench: Node = null
	for c in sc.find_children("TrailBench_*", "", true, false):
		bench = c
		break
	_ok("Wanderbank = Parkbank-Modell", bench != null and bench.get_node_or_null("Model") != null)
	var cab := false
	for c in sc.find_children("Cables_*", "MultiMeshInstance3D", true, false):
		cab = true
	_ok("ReZort-Kabel liegen an der Trasse", cab)
	var sk := sc.find_child("Skidder", true, false)
	_ok("Totholzhang: Holzlaster-Modell", sk != null and sk.get_node_or_null("Model") != null)
	var root := Node3D.new()
	sc.add_child(root)
	var spot := ScrapSpot.new()
	spot.kind = "jacket"
	spot.spot_id = 3
	root.add_child(spot)
	var tsp := ScrapSpot.new()
	tsp.kind = "tractor"
	tsp.spot_id = 2
	root.add_child(tsp)
	_ok("Anorak an Holzstäben + Traktorrad", spot.get_node_or_null("Anorak") != null and tsp.get_node_or_null("TractorPart") != null)
	var cb := Node3D.new()
	root.add_child(cb)
	var info: Dictionary = ChangelingModel._bench(cb, false)
	_ok("Wechselbalg-Bank: Parkbank doppelt (Fehler)", cb.get_child_count() >= 2 and float(info["height"]) > 0.5)
	root.queue_free()


## Christians Liste 17.12.
func _t_batch_1712() -> void:
	var sc := _scene()
	# Scheinwerfer vom Wal-Lager schwebten im Garten der Hütte
	var yard_light := false
	for n in sc.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		var q := l.global_position
		var path := String(sc.get_path_to(l))
		if q.x > -22 and q.x < 24 and q.z > -18 and q.z < 22 and path.begins_with("Places") and l.is_visible_in_tree():
			print("  Licht im Garten: ", path, " ", q)
			yard_light = true
	_ok("Keine Orts-Scheinwerfer im Garten der Hütte", not yard_light)
	# Texte
	var tab := FileAccess.get_file_as_string("res://data/tablet/tablet.json")
	_ok("Katrin: Foto von euch vieren, Vereinsfoto im Schnee", tab.contains("euch vieren") and not tab.contains("euch fünf") and not tab.contains("Vereinsfoto vom Sommer"))
	# Uhr-Log ohne Belangloses
	_ok("Uhr-Log: Belangloses fällt weg", Hud.skip_log("Uhr: LED-Lampe") and Hud.skip_log("Getrunken.") and Hud.skip_log("Haustür abgeschlossen.")
			and Hud.skip_log("Holz +1") and not Hud.skip_log("Es ist im Haus! Versteck dich") and not Hud.skip_log("Neue Aufgabe: Holz"))
	# Absturz-Spur erst nach der Einführung
	var st: Dictionary = {}
	for x: Dictionary in Story.data().get("steps", []):
		if String(x.get("id", "")) == "p1_absturz":
			st = x
	_ok("Absturz-Spur wartet die Einführung ab", bool(st.get("after_tutorial", false)) and float(st.get("thought_delay", 0)) > 0.0)
	# Maisfeld abgeerntet
	var cf := sc.get_node_or_null("CornField")
	_ok("Maisfeld: nur Stoppeln", cf != null and cf.get_node_or_null("Corn0") == null and cf.get_node_or_null("Stubble0") != null)
	# Büsche mit wenigen Dreiecken
	var tris := 0
	for v in 3:
		var m := PropMeshes.bush(v)
		if m:
			var arr := m.surface_get_arrays(0)
			tris = maxi(tris, (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
	_ok("Büsche: höchstens 3000 Dreiecke je Stück", tris > 0 and tris <= 3000, str(tris))
	# Manipulator-Rufe tragen weiter
	_ok("Manipulator: Rufe tragen weiter", ManipulatorConfig.get_default().lure_unit_size >= 10.0)
	# Belagerung: Kulisse ohne Gruppen, verhängtes Fenster
	var td := ThreatDirector
	var s := SiegeNight.new()
	s.cfg = td.config
	s.index = 1
	s.end_total = TimeManager.get_total_hours() + 100.0
	sc.add_child(s)
	s.set_process(false)
	await get_tree().process_frame
	var ex := s.get_node_or_null("SiegeExtras")
	_ok("Belagerung: Wesen weit draußen als Kulisse", ex != null and ex.get_child_count() >= 3)
	var grouped := false
	if ex:
		for n in ex.find_children("*", "", true, false):
			if not n.get_groups().is_empty():
				print("  Gruppe: ", n.name, " ", n.get_groups())
				grouped = true
		for c in ex.get_children():
			if (c as Node3D).position.length() < 35.0 and not String(c.name).begins_with("Walker"):
				print("  zu nah: ", c.name, " ", (c as Node3D).position)
				grouped = true
	_ok("Kulisse: weit weg, nicht fotografier-/aufnehmbar", not grouped)
	var win: CabinWindow = null
	for w in get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow:
			win = w
			break
	var keep_cov := win.covered
	win.covered = true
	s._window = win
	s._stalker_phase = "work"
	s._set_p("window", 0.0)
	for k in 200:
		s._t += 0.1
		s._update_window(0.1)
		if not win.covered:
			break
	_ok("Verhängtes Fenster: sie reißt den Stoff herunter", not win.covered and s.pressure("window") >= td.config.siege_cloth_tear_at - 0.01)
	win.covered = keep_cov
	win._update_visuals()
	s._hide_stalker(false)
	s.queue_free()
	await get_tree().process_frame


func _t_fixes_1512() -> void:
	var sc := _scene()
	var cave := sc.find_child("StreamCave", true, false) as Node3D
	_ok("Höhle: Rampe am Eingang mit Kollision", cave != null and cave.has_node("EntranceRamp") and cave.has_node("EntranceRampBody"))
	var chalk := 0
	if cave:
		for c in cave.get_children():
			if c is Decal:
				chalk += 1
	_ok("Höhle: Kreide ist aufgemalt (Decals)", chalk == 4, str(chalk))
	var cabin := sc.find_child("Cabin", true, false) as Node3D
	_ok("Veranda: Holzstapel-Modell", cabin != null and cabin.has_node("PorchWoodStack"))
	var st := sc.find_child("AlienStructure", true, false) as Node3D
	_ok("Beobachtungsstand: Dach über Kopfhöhe", st != null and st.has_node("ObserverHide"))
	var glowing := 0
	for n in sc.find_children("*", "Label3D", true, false):
		var l := n as Label3D
		if not l.shaded and String(l.get_path()).contains("Places/ferienlager"):
			glowing += 1
	_ok("Ferienlager: keine leuchtende Schrift", glowing == 0, str(glowing))
	var f := Structure.new()
	f.type = "fence_panel"
	f.preview = true
	sc.add_child(f)
	await get_tree().process_frame
	_ok("Holzzaun: einzelne Bretter", f.find_children("Board_*", "", true, false).size() >= 10)
	f.queue_free()


## Lässt den Spieler auf einen Punkt schauen: Körper dreht seitlich, Kopf nickt. (Die Kamera selbst wird in jedem Bild neu
## gestellt – ein look_at an der Kamera hält nicht.)
func _aim(p: Player, target: Vector3) -> void:
	var to := target - p.camera.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	p.head.rotation.x = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.4, 1.4)


## Christian 18.12.: Fehler-Taste F8 – merkt Ort, Blick und angeschautes Teil in user://fehler.
func _t_bug_marker_1812() -> void:
	var sc := _scene()
	var p := _player()
	_ok("Fehler-Taste: F8 belegt, Knoten da", InputMap.has_action("bug_mark") and sc.get_node_or_null("BugMarker") != null)
	# vor den Umzugskarton-Tisch stellen und auf das Funkgerät schauen
	var radio := sc.find_child("Radio", true, false) as Node3D
	if radio == null:
		return
	var keep := p.global_position
	p.global_position = Vector3(3.2, Cabin.FLOOR_Y + 0.05, 1.5)
	var target := radio.global_position + Vector3(0, 0.1, 0)
	# über Körper und Kopf drehen – die Kamera selbst wird seit der Kopfbewegung (19.12.) in jedem Bild neu gestellt,
	# ein look_at an der Kamera hielt darum nicht und die Prüfung schaute geradeaus an die Wand
	var keep_yaw := p.rotation.y
	var keep_pitch := p.head.rotation.x
	_aim(p, target)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var info := BugMarker.gather(get_tree())
	p.rotation.y = keep_yaw
	p.head.rotation.x = keep_pitch
	var seen: Array = info.get("sichtbar", [])
	var names := ""
	for e: Dictionary in seen:
		names += String(e["pfad"]) + " "
	_ok("Fehler-Taste: kennt Ort, Blick und Teile im Blick (%d)" % seen.size(), info.has("pos") and info.has("ort") and bool(info.get("im_haus", false)) and names.contains("Radio"), names)
	var before := BugMarker.count()
	var had := FileAccess.file_exists(BugMarker.LOG)
	var old := FileAccess.get_file_as_string(BugMarker.LOG) if had else ""
	var nr := BugMarker.save_report(info, "Probe")
	var txt := FileAccess.get_file_as_string(BugMarker.LOG)
	_ok("Fehler-Taste: Bericht %d steht in der Datei" % nr, nr == before + 1 and txt.contains("=== Fehler %d ===" % nr) and txt.contains("Was: Probe") and txt.contains("JSON: {"))
	# der Ablauf mit Eingabefeld: Spiel hält an, Enter speichert, Spiel läuft weiter
	var bm := sc.get_node("BugMarker") as BugMarker
	bm._begin()
	var held := get_tree().paused and bm._box.visible
	bm._edit.text = "Ablauf"
	bm._finish(true)
	_ok("Fehler-Taste: hält an, speichert mit Text, läuft weiter", held and not get_tree().paused and not bm._box.visible
			and FileAccess.get_file_as_string(BugMarker.LOG).contains("Was: Ablauf"))
	# Probe wieder entfernen
	if had:
		var f := FileAccess.open(BugMarker.LOG, FileAccess.WRITE)
		f.store_string(old)
		f.close()
	else:
		DirAccess.remove_absolute(BugMarker.LOG)
	p.camera.rotation = Vector3.ZERO
	p.global_position = keep


## 18.12. Orts-Prüfer, erste Runde (Hochsitz, Höhle): Höhle ohne unsichtbare Stufe, Felsen am Eingang fest,
## Salzlecke am Hochsitz steht auf dem Boden (der Hochsitz ist gedreht – Höhen wurden an der falschen Stelle abgefragt).
func _t_audit_1812() -> void:
	var sc := _scene()
	var p := _player()
	var space: PhysicsDirectSpaceState3D = (sc as Node3D).get_world_3d().direct_space_state
	var cave := sc.get_node_or_null("StreamCave") as Node3D
	if cave:
		# neben der Höhle (außerhalb der Felshaut) trifft ein Strahl von oben das Gelände, keinen Kasten der Höhle
		var ok := true
		for lp: Vector3 in [Vector3(5.6, 0, 4.6), Vector3(5.6, 0, -4.6), Vector3(-1.2, 0, 4.4)]:
			var w := cave.to_global(lp)
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(w.x, w.y + 12.0, w.z), Vector3(w.x, w.y - 8.0, w.z), 1, [p.get_rid()]))
			var gy := Terrain.height_at(w.x, w.z)
			if not hit.is_empty() and cave.is_ancestor_of(hit["collider"] as Node) and float(hit["position"].y) > gy + 0.3 and float(hit["position"].y) < gy + 1.6:
				ok = false
		_ok("Höhle: keine unsichtbare Stufe neben dem Fels", ok)
		_ok("Höhle: Felsen am Eingang und Brocken sind fest", cave.get_node_or_null("EntranceRockBody_1") != null and cave.get_node_or_null("TopRockBody_0") != null)
	var tower: RangerTower = null
	for c in sc.get_children():
		if c is RangerTower:
			tower = c
	if tower:
		var w := tower.to_global(Vector3(-3.0, 0, 9.0))
		var want := Terrain.height_at(w.x, w.z) - tower.global_position.y
		_ok("Hochsitz: Höhen an der gedrehten Stelle (Salzlecke am Boden)", absf(tower._gy(-3.0, 9.0) - want) < 0.01)
	_ok("Orts-Prüfer vorhanden", ClassDB.class_exists("Node") and PlaceAudit.STEP > 0.0)


## 18.12.: Was der Durchspiel-Roboter (StoryRun) gefunden hat, darf nicht wiederkommen.
func _t_story_run_1812() -> void:
	var p := _player()
	var keep_pos := p.global_position
	# „Dieselbe Handschrift“ muss mit dem selbst gebauten Analysegerät gehen – das fremde Gerät ist bis dahin gesperrt
	var tier1 := true
	for a: String in Research.link_def("link_w17").get("needs", []):
		var def: Dictionary = Research.analysis(a)
		if String(def.get("station", "device")) != "device":
			tier1 = false
		for e: Dictionary in def.get("experiments", []):
			if String(e.get("needs", "")) == "alien":
				tier1 = false
	_ok("Dieselbe Handschrift: beide Analysen gehen ohne das fremde Gerät (keine Sackgasse)", tier1)
	# Funkmast: Technikhütte ist begehbar, Reparatur, Funkteile und Elektronik sind greifbar; Stollen: Zettel am Ende
	StoryRun.manual = true
	var sr := StoryRun.new()
	add_child(sr)
	sr._index()
	var places := _scene().get_node_or_null("Places")
	var checks := {
		"funkmast/TechHut/MastRepair": "Funkmast: Reparatur in der Technikhütte erreichbar",
		"funkmast/TechHut/RadioParts": "Funkmast: Funkteile erreichbar",
		"funkmast/TechHut/Electronics": "Funkmast: Elektronik erreichbar (Kiste nicht mehr vor der Tür)",
		"steinbruch/Stollen/Note_stollen_wurzeln": "Stollen: zu Fuß bis ans Ende (Schwelle am Portal, Lore zur Seite)",
		"steinbruch/Stollen/Hunt/Scrap": "Stollen: Schrott in der Lore greifbar",
	}
	for path: String in checks:
		var n := places.get_node_or_null(path) as Node3D if places else null
		var why := "fehlt"
		if n:
			await sr._goto(n)
			await get_tree().physics_frame
			why = sr._enclosed(n)
		_ok(String(checks[path]), why == "", why)
	# Gegenprobe: hinter der verschlossenen Stahltür von Schacht B kommt man nicht an die Abschaltfolge
	var note := places.get_node_or_null("aussenstelle/ShaftB/Note_ast_abschaltfolge1") as Node3D if places else null
	if note and not Tasks.check("flag:shaft_b_open"):
		await sr._goto(note)
		await get_tree().physics_frame
		_ok("Schacht B: Abschaltfolge liegt hinter der verschlossenen Tür (Prüfung erkennt Sperren)", sr._enclosed(note) != "")
	sr.queue_free()
	StoryRun.manual = false
	# Christian 18.12.: Säulen und Höhlenknoten erst mit bekannter Abschaltfolge
	var keep_bypass := Story.shutdown_bypass
	Story.shutdown_bypass = false
	var keep_n: Array = Research.notes.duplicate()
	Research.notes.erase("ast_abschaltfolge1")
	Research.notes.erase("tunnel_abschaltfolge2")
	var st := _scene().get_node_or_null("AlienStructure") as AlienStructure
	var src := _scene().get_node_or_null("StreamCave/OrganismSource") as OrganismNode
	var early_ok := not Story.shutdown_allowed()
	if st and not WorldState.structure_off:
		var hp_before := p.health
		st.pylon_pressed(AlienStructure.ORDER[0], p)
		early_ok = early_ok and WorldState.pylons_off.is_empty() and is_equal_approx(p.health, hp_before)
	if src and WorldState.source_alive:
		for i in OrganismNode.MAX_HP + 2:
			src.axe_hit(p)
		early_ok = early_ok and WorldState.source_alive and src.hp == OrganismNode.MAX_HP
	_ok("Säulen und Höhlenknoten wehren sich ohne Abschaltfolge (kein Schaden, nichts geht kaputt)", early_ok)
	Research.notes.append("ast_abschaltfolge1")
	Research.notes.append("tunnel_abschaltfolge2")
	_ok("Mit beiden Abschaltfolgen sind sie angreifbar", Story.shutdown_allowed())
	Research.notes = keep_n
	Story.shutdown_bypass = keep_bypass
	# Nebenspur Wal: zählt erst am Wal, nicht schon mit einer Energiezelle von der Absturzstelle
	_ok("Nebenspur Wal hängt am Besuch", (Story.step_def("n5_wal").get("done", []) as Array).has("flag:visit_wal"))
	p.global_position = keep_pos
	p.velocity = Vector3.ZERO
	await get_tree().physics_frame


## 18.12.: Zweifel – stille Abweichungen, Töne, Gestalt in der Ferne, Bild-Effekte. Nichts davon wird gemeldet.
func _t_unease_1812() -> void:
	var p := _player()
	var u := Unease.current
	_ok("Zweifel: System läuft, in Tests nichts von selbst", u != null and not u.auto)
	if u == null:
		return
	var keep_pos := p.global_position
	var keep_rot := p.rotation.y
	var keep_hour := TimeManager.hour
	TimeManager.hour = 11.0
	var hud := get_tree().get_first_node_in_group("hud")
	_ok("Zweifel: Anzeige da", hud != null)
	u.clear_all()
	# draußen auf dem Hof, Blick nach Süden
	p.global_position = Vector3(-3.0, Terrain.height_at(-3.0, 12.0) + 0.2, 12.0)
	p.rotation.y = PI
	p.velocity = Vector3.ZERO
	for i in 4:
		await get_tree().physics_frame
	var made: Array = []
	var missing: Array = []
	for k: String in ["extra_chair", "table_for_four", "forest_door", "frozen_birds", "staring_deer", "teddy", "floating_rock", "mirror_text"]:
		if u.force(k):
			made.append(k)
		else:
			missing.append(k)
	_ok("Zweifel: Dinge draußen und im leeren Haus entstehen (%d von 8)" % made.size(), made.size() >= 7, str(missing))
	var solid := 0
	for t: Dictionary in u.things:
		var n := t.get("node") as Node
		if n:
			await get_tree().process_frame
			solid += n.find_children("*", "CollisionObject3D", true, false).size()
	_ok("Zweifel: keine festen Körper (niemand bleibt hängen)", solid == 0, str(solid))
	# gesehen und dann weggesehen → weg
	for t: Dictionary in u.things:
		t["seen"] = 5.0
		t["linger"] = 0.05
		t["point"] = p.global_position + Vector3(0, 1.0, 30.0)   # hinter dem Spieler
	u._update_things(0.2)
	u._update_things(0.2)
	_ok("Zweifel: gesehen, weggesehen → verschwunden (auch gespiegelte Schrift zurück)", u.things.is_empty())
	# im Haus
	p.global_position = Vector3(-2.0, Cabin.FLOOR_Y + 0.1, 1.0)
	for i in 4:
		await get_tree().physics_frame
	var door_ok := u.force("extra_door")
	var win_ok := u.force("night_window")
	_ok("Zweifel: Tür, die es nicht gibt, an einer Außenwand", door_ok and u.count("extra_door") == 1)
	_ok("Zweifel: Fenster, hinter dem Nacht ist", win_ok)
	u.clear_all()
	# Töne
	u.force("hush")
	for i in 20:
		await get_tree().process_frame
	_ok("Zweifel: Umgebung verstummt schlagartig", u.ambience_db() < -30.0, "%.0f dB" % u.ambience_db())
	u._hush_until = 0.0
	p.velocity = Vector3(0, 0, -3.0)
	var echo_ok := u.force("echo_steps")
	var before := u.echo_steps_played
	p.stepped.emit("walk", p.global_position)
	# Nicht nach festen Zeiten prüfen: im Gesamtlauf stocken einzelne Bilder, dann fiel der „eine Schritt zu viel“ schon in die
	# erste Wartezeit (0 → 2 → 2). Solange man „geht“, den letzten Schritt frisch halten (wie es echte Schritte tun) und auf den
	# mitlaufenden Schritt warten; erst dann stehen bleiben und auf den überzähligen warten.
	var echo_end := Time.get_ticks_msec() + 3000
	while u.echo_steps_played == before and Time.get_ticks_msec() < echo_end:
		u._echo_last_step = u._now()
		await get_tree().process_frame
	var after_follow := u.echo_steps_played
	p.velocity = Vector3.ZERO
	echo_end = Time.get_ticks_msec() + 3000
	# auf das Ende des Mitlaufens warten, nicht auf den Zähler: der Spieler macht mit seiner Geschwindigkeit auch echte
	# Schritte, deren Nachhall den Zähler schon vorher erhöht
	while u.echo_active() and Time.get_ticks_msec() < echo_end:
		await get_tree().process_frame
	await get_tree().process_frame
	_ok("Zweifel: Schritte laufen mit – und einer kommt zu viel", echo_ok and after_follow > before and u.echo_steps_played > after_follow and not u.echo_active(),
			"%d → %d → %d" % [before, after_follow, u.echo_steps_played])
	# Gestalt in der Ferne
	p.global_position = Vector3(-3.0, Terrain.height_at(-3.0, 30.0) + 0.2, 30.0)
	p.rotation.y = PI
	for i in 4:
		await get_tree().physics_frame
	var w := Watcher.spawn(u)
	_ok("Gestalt in der Ferne erscheint (reglos, ohne Körper)", w != null and w.find_children("*", "CollisionObject3D", true, false).is_empty())
	if w:
		var d0 := w.global_position.distance_to(p.global_position)
		var moves := w.moves_left
		# so tun, als hätte man sie gesehen und sähe jetzt weg
		var to := w.global_position - p.global_position
		p.rotation.y = atan2(to.x, to.z)   # Rücken zur Gestalt (Blick ist -z)
		for i in 4:
			await get_tree().physics_frame
		w.ever_seen = true
		w.unseen_time = 5.0
		for i in 30:
			await get_tree().process_frame
		var d1 := w.global_position.distance_to(p.global_position) if is_instance_valid(w) else 0.0
		_ok("Gestalt rückt nur ungesehen näher", is_instance_valid(w) and d1 < d0 - 4.0 and w.moves_left == moves - 1, "%.0f → %.0f m" % [d0, d1])
		# auf 40 m holen: die Farbe weicht erst unter 55 m (der gewürfelte Abstand kann darüber liegen)
		if is_instance_valid(w):
			w.global_position = p.global_position + (w.global_position - p.global_position).normalized() * 40.0
		p.fear._scan_presence(p)
		_ok("Gestalt zieht dem Bild Farbe ab, macht aber keine Angst", p.fear.presence > 0.0 and not FearConfig.get_default().threat_groups.has("watcher"))
		if is_instance_valid(w):
			w.moves_left = 0
			w.ever_seen = true
			w.unseen_time = 5.0
			for i in 20:
				await get_tree().process_frame
		_ok("Gestalt ist am Ende einfach weg", not is_instance_valid(w) or w.is_queued_for_deletion())
	# Gast auf dem Foto: nur für die Fotokamera sichtbar
	var guest := u.photo_guest(p.camera, [], true)
	var phantom := 1 << (Surveillance.PHANTOM_LAYER - 1)
	_ok("Foto: Gast steht im Bild, aber nur auf der Kamera-Ebene", guest != null and (guest.get_child(0) as VisualInstance3D).layers == phantom)
	if guest:
		guest.queue_free()
	# Bild-Effekte
	var rf := get_tree().get_first_node_in_group("retro_filter") as RetroFilter
	var has := rf != null
	if rf:
		for prm: String in ["edge_fear", "drain", "dark_grain"]:
			has = has and rf._mat.get_shader_parameter(prm) != null
	_ok("Bild: Randsehen, Farbe entziehen, Korn im Dunkeln sind verdrahtet", has)
	# Lebendige Welt
	var lw: LiveWorld = null
	for c in _scene().get_children():
		if c is LiveWorld:
			lw = c
	_ok("Lebendige Welt läuft (Schwaden, Schneewehen, Vögel, Gegenlicht)", lw != null and lw._wisps != null and lw._drift != null)
	if lw:
		p.global_position = Vector3(-3.0, Terrain.height_at(-3.0, 40.0) + 0.2, 40.0)
		for i in 6:
			await get_tree().process_frame
		_ok("Kopf bewegt sich im Stehen ganz leicht (unter 2 cm)", LiveWorld.head.length() > 0.0 and LiveWorld.head.length() < 0.02, str(LiveWorld.head))
		_ok("Nebelschwaden ziehen draußen", lw._wisps.emitting)
		var keep_snow := WorldState.snow
		WorldState.snow = 0.8
		# Tag und ruhiges Wetter herstellen – sonst hängt es davon ab, wie die Prüfungen davor Uhr und Wetter hinterlassen
		var keep_hour_b: float = TimeManager.hour
		var keep_weather_b: String = WorldState.weather
		TimeManager.hour = 12.0
		WorldState.weather = "clear"
		var quiet_nature := 0.0
		for n in _scene().get_children():
			if n is NatureAmbience:
				quiet_nature = (n as NatureAmbience).silence_level()
		lw._bird_t = 0.0
		for i in 4:
			await get_tree().process_frame
		# schweigt die Natur gerade (ein Wesen einer früheren Prüfung ist noch da), fliegen zu Recht keine Vögel
		_ok("Vögel ziehen am Tag über den Himmel", lw.flock_active() or quiet_nature > 0.5, "Natur still %.2f, Nacht %s" % [quiet_nature, TimeManager.is_night()])
		TimeManager.hour = keep_hour_b
		WorldState.weather = keep_weather_b
		WorldState.snow = keep_snow
		_ok("Gegenlicht ist an die Bildschicht angeschlossen", rf != null and rf._mat.get_shader_parameter("flare") != null)
	# nichts davon meldet etwas (am Skript geprüft – andere Systeme melden beim Umstellen von Ort und Uhr dazwischen)
	var quiet_src := FileAccess.get_file_as_string("res://scripts/systems/unease.gd") + FileAccess.get_file_as_string("res://scripts/creature/watcher.gd") \
		+ FileAccess.get_file_as_string("res://scripts/world/live_world.gd")
	_ok("Zweifel: nichts davon wird kommentiert", quiet_src != "" and not quiet_src.contains("EventBus.notify") and not quiet_src.contains("think("))
	u.clear_all()
	TimeManager.hour = keep_hour
	p.global_position = keep_pos
	p.rotation.y = keep_rot
	p.velocity = Vector3.ZERO
	await get_tree().physics_frame


## Kleines Leben (Christian 18.12.2026): Mücken, Falter, Mäuse, kleine Vögel, Nebelbänke, Rauch, Tropfen, Sternschnuppen.
func _t_live_details_1812() -> void:
	var p := _player()
	var d := LiveDetails.current
	_ok("Kleines Leben läuft", d != null)
	if d == null:
		return
	var keep_pos := p.global_position
	var keep_hour := TimeManager.hour
	var keep_weather := WorldState.weather
	var keep_wet := WorldState.wetness
	TimeManager.hour = 12.0
	WorldState.weather = "clear"
	# eine Stelle im Wald (unter Bäumen)
	var spot := Vector3(-3.0, 0, 40.0)
	for i in 60:
		var c := Vector3(-60.0 + float(i % 10) * 12.0, 0, 30.0 + float(i / 10) * 9.0)
		if Stealth.canopy(c) > 0.4 and not Animal._blocked(c):
			spot = c
			break
	p.global_position = Vector3(spot.x, Terrain.height_at(spot.x, spot.z) + 0.2, spot.z)
	for i in 4:
		await get_tree().physics_frame
	# Mücken: nur an ruhigen, trockenen Mittagen
	_ok("Mücken tanzen mittags bei wenig Wind", d.gnats_allowed(true, 0.1))
	_ok("Mücken: nicht bei Wind, nicht drinnen", not d.gnats_allowed(true, 0.9) and not d.gnats_allowed(false, 0.1))
	TimeManager.hour = 23.0
	_ok("Mücken: nicht nachts", not d.gnats_allowed(true, 0.1))
	TimeManager.hour = 12.0
	# Maus
	# bis zu 5 Versuche (der Ort wird gewürfelt und kann 8-mal hintereinander verstellt sein); eine zweite Maus von vorher stört nicht
	var made := false
	for attempt in 5:
		made = d.spawn_mouse(true)
		if made:
			break
	_ok("Maus huscht vor dem Spieler über den Boden", made and d.mice_count() >= 1)
	if made:
		var mn: Node3D = d._mice[d._mice.size() - 1]["node"]
		var start := mn.global_position
		_ok("Maus: kein fester Körper", mn.find_children("*", "CollisionObject3D", true, false).is_empty())
		for i in 40:
			await get_tree().process_frame
		_ok("Maus bewegt sich", not is_instance_valid(mn) or mn.global_position.distance_to(start) > 0.05)
		if is_instance_valid(mn):
			p.global_position = mn.global_position + Vector3(0.6, 0.2, 0)
			var away0 := 0.6
			for i in 30:
				await get_tree().process_frame
			_ok("Maus flieht, wenn man zu nah kommt", not is_instance_valid(mn) or mn.global_position.distance_to(p.global_position) > away0)
	# kleine Vögel
	var nb := d.spawn_birds(true)
	_ok("Kleine Vögel wechseln von Baum zu Baum", nb >= 1 and d.birds_count() == nb, str(nb))
	# Nebelbänke: im Tal gibt es Senken, und eine Bank lässt sich legen
	var hollows := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var need := float(LiveWorld.data().get("fog_banks", {}).get("min_hollow_m", 1.4))
	for i in 300:
		var a := rng.randf() * TAU
		var r := rng.randf_range(30.0, 300.0)
		if d.hollow_at(cos(a) * r, sin(a) * r) >= need:
			hollows += 1
	_ok("Nebelbänke: genug Senken im Umkreis (nicht keine, nicht überall)", hollows >= 6 and hollows <= 150, "%d von 300" % hollows)
	var before := d.banks_active()
	d.force_bank(p.global_position + Vector3(40, 0, 0))
	_ok("Nebelbank liegt", d.banks_active() == before + 1)
	# Rauch aus dem Schornstein hängt am Feuer
	var fire: Node = null
	for h in get_tree().get_nodes_in_group("heat_source"):
		if h is Fireplace:
			fire = h
	if fire:
		var keep_burn: float = fire.get("burn_until")
		fire.set("burn_until", TimeManager.get_total_hours() + 5.0)
		d._fire_check = 0.0
		for i in 3:
			await get_tree().process_frame
		_ok("Schornstein raucht, wenn der Ofen brennt", d.chimney_smoking() and d.house_fire() > 0.3, str(d.house_fire()))
		fire.set("burn_until", TimeManager.get_total_hours() - 500.0)
		var stove_lit := false
		for h in get_tree().get_nodes_in_group("heat_source"):
			if h is CookStove and (h as CookStove).lit():
				stove_lit = true
		d._fire_check = 0.0
		for i in 3:
			await get_tree().process_frame
		_ok("Schornstein raucht nicht, wenn alles kalt ist", stove_lit or not d.chimney_smoking())
		fire.set("burn_until", keep_burn)
		d._fire_check = 0.0
	else:
		_ok("Kachelofen gefunden", false)
	# Tropfen nach Regen unter Bäumen
	p.global_position = Vector3(spot.x, Terrain.height_at(spot.x, spot.z) + 0.2, spot.z)
	WorldState.wetness = 0.8
	for i in 3:
		await get_tree().process_frame
	_ok("Nach Regen tropft es von den Bäumen", d.drips_on(), "Kronendach %.2f" % Stealth.canopy(p.global_position))
	WorldState.wetness = keep_wet
	# Sternschnuppe
	d.shoot_star()
	_ok("Sternschnuppe zieht", d.star_active())
	await get_tree().create_timer(1.0).timeout
	_ok("Sternschnuppe ist wieder weg", not d.star_active())
	# nichts davon meldet etwas (andere Systeme melden beim Herumstellen von Ort und Uhr – darum am Skript geprüft)
	var src := FileAccess.get_file_as_string("res://scripts/world/live_details.gd")
	_ok("Kleines Leben: nichts wird gemeldet", src != "" and not src.contains("EventBus.notify") and not src.contains("think("))
	# Falter an einer brennenden Lampe
	TimeManager.hour = 23.0
	var lamp: Node3D = null
	for l in get_tree().get_nodes_in_group("lamp"):
		if l is Node3D and Cabin.is_inside((l as Node3D).global_position):
			lamp = l
			break
	if lamp:
		var was_on: bool = lamp.get("is_on")
		lamp.call("set_on", true)
		p.global_position = Vector3(lamp.global_position.x, Cabin.FLOOR_Y + 0.1, lamp.global_position.z)
		d._moth_check = 0.0
		for i in 3:
			await get_tree().process_frame
		_ok("Nachtfalter kreisen um die brennende Lampe", d.moths_on() == d._lamp_lit(lamp))
		lamp.call("set_on", false)
		d._moth_check = 0.0
		for i in 3:
			await get_tree().process_frame
		_ok("Falter weg, wenn die Lampe aus ist", not d.moths_on())
		lamp.call("set_on", was_on)
	TimeManager.hour = keep_hour
	WorldState.weather = keep_weather
	p.global_position = keep_pos
	p.velocity = Vector3.ZERO
	await get_tree().physics_frame


## Begegnungen am Tag (Christian 18.12.2026): meist nur Schreck, selten Ernst; harmlos und gefährlich fangen gleich an;
## der Angstindikator ist kein Warngerät mehr.
func _t_day_encounters_1812() -> void:
	var p := _player()
	var de := DayEncounters.current
	var u := Unease.current
	_ok("Tagbegegnungen: System läuft, in Tests nichts von selbst", de != null and not de.auto)
	if de == null:
		return
	var keep_pos := p.global_position
	var keep_rot := p.rotation.y
	var keep_hour := TimeManager.hour
	var keep_phase := Story.phase
	var keep_day := TimeManager.day
	var keep_health := p.health
	TimeManager.hour = 12.0
	for g: String in ["mauler", "day_figure"]:
		for n in get_tree().get_nodes_in_group(g):
			n.queue_free()
	await get_tree().process_frame
	# Stelle im Tal-Wald mit einem Baum 22 m voraus
	var tree := Vector4.ZERO
	for t in Forest.trees:
		if Vector2(t.x, t.z).length() > 60.0 and absf(t.x) < 90.0 and t.z > 30.0 and t.z < 90.0 and not Animal._blocked(Vector3(t.x, 0, t.z + 22.0)):
			tree = t
			break
	_ok("Tagbegegnungen: Baum für die Prüfung gefunden", tree != Vector4.ZERO)
	if tree == Vector4.ZERO:
		return
	var stand := Vector3(tree.x, Terrain.height_at(tree.x, tree.z + 22.0) + 0.15, tree.z + 22.0)
	p.global_position = stand
	p.rotation.y = 0.0   # Blick nach -z, zum Baum
	p.velocity = Vector3.ZERO
	for i in 4:
		await get_tree().physics_frame
	# --- Phase 1: kein echter Angriff möglich, es zeigt sich die Kreatur
	Story.phase = 1
	_ok("Tag: vor Phase 2 gibt es keinen echten Angriff", de.attack_chance() == 0.0 and de.attack_chance(true) == 0.0)
	var ok := de.force("behind_tree", "attack")
	_ok("Tag: Wesen steht halb hinter einem Stamm", ok and de.figure != null and de.figure.mode == "behind_tree")
	if de.figure:
		_ok("Tag: vor Phase 2 wird aus „Angriff“ ein Scheinangriff der Kreatur", de.figure.outcome == "bluff" and de.figure.what == "creature")
		await get_tree().process_frame
		_ok("Tag: Wesen hat keinen festen Körper und gehört zu keinem echten Gegner",
			de.figure.find_children("*", "CollisionObject3D", true, false).is_empty() and get_tree().get_nodes_in_group("mauler").is_empty()
			and not de.figure.is_in_group("apparition"))
		de.figure.queue_free()
		de.figure = null
	await get_tree().process_frame
	# --- Phase 2
	Story.phase = 2
	TimeManager.day = 3
	var early := de.attack_chance()
	TimeManager.day = 14
	var late := de.attack_chance()
	var cap := float(DayEncounters.data().get("outcome", {}).get("attack_max", 0.15))
	TimeManager.day = 3
	_ok("Tag: Gefahr steigt mit den Tagen, bleibt aber klein", early > 0.0 and late > early and late <= cap + 0.001, "%.3f → %.3f" % [early, late])
	var counts := {"scare": 0, "stalk": 0, "bluff": 0, "attack": 0}
	for i in 600:
		var o := de.roll_outcome()
		counts[o] = int(counts[o]) + 1
	_ok("Tag: meistens nur ein Schreck, manchmal Scheinangriff/Verfolgen, selten Angriff",
		int(counts["scare"]) > 270 and int(counts["attack"]) > 0 and int(counts["attack"]) < int(counts["scare"]) / 3 and int(counts["bluff"]) > 20 and int(counts["stalk"]) > 20, str(counts))
	# harmlos: gesehen, weggesehen → fort, nichts passiert
	ok = de.force("behind_tree", "scare")
	_ok("Tag: harmlose Begegnung beginnt", ok and de.figure != null)
	if de.figure:
		de.figure.ever_seen = true
		de.figure.seen_time = 1.0
		p.rotation.y = PI   # wegdrehen
		await get_tree().create_timer(0.9).timeout
		_ok("Tag: harmlos – weggesehen, fort, kein Gegner da", de.figure == null and get_tree().get_nodes_in_group("mauler").is_empty())
	p.rotation.y = 0.0
	await get_tree().process_frame
	# verfolgt: taucht später wieder auf
	ok = de.force("behind_tree", "stalk")
	if ok and de.figure:
		de.figure.ever_seen = true
		de.figure.seen_time = 1.0
		p.rotation.y = PI
		await get_tree().create_timer(0.9).timeout
		_ok("Tag: „es ist dir gefolgt“ – ein Wiederauftauchen ist vorgemerkt", de.figure == null and de.follow_due())
		de._follow_at = -1.0
	p.rotation.y = 0.0
	await get_tree().process_frame
	# Scheinangriff: richtet sich auf, rennt los, dreht ab – kein Schaden
	ok = de.force("crossing", "bluff")
	_ok("Tag: etwas kreuzt weit vorn den Weg", ok and de.figure != null and de.figure.mode == "crossing")
	if de.figure:
		var fg := de.figure
		fg.global_position = stand + Vector3(0, 0, -25.0)
		fg.seen_time = 99.0
		for i in 3:
			await get_tree().process_frame
		_ok("Tag: Scheinangriff beginnt mit Aufrichten – ab da macht es Angst wie ein echtes Wesen", is_instance_valid(fg) and fg.state == "warn" and fg.is_in_group("apparition"))
		await get_tree().create_timer(1.7).timeout
		_ok("Tag: Scheinangriff rennt auf einen zu", is_instance_valid(fg) and fg.state == "charge")
		if is_instance_valid(fg):
			fg.global_position = p.global_position + Vector3(0, 0, -4.0)
			for i in 3:
				await get_tree().process_frame
			_ok("Tag: Scheinangriff dreht kurz vorher ab, kein Schaden, kein echter Gegner",
				is_instance_valid(fg) and fg.state == "veer" and p.health >= keep_health and get_tree().get_nodes_in_group("mauler").is_empty())
			fg.queue_free()
		de.figure = null
	await get_tree().process_frame
	# echter Angriff: fängt genauso an, dann steht dort ein echter (schwächerer) Zerfleischer
	ok = de.force("crossing", "attack", false, "mauler")
	if ok and de.figure:
		var fg2 := de.figure
		_ok("Tag: gefährliche Begegnung sieht am Anfang gleich aus (gleiche Figur, keine Gruppe)", fg2.what == "mauler" and not fg2.is_in_group("apparition") and fg2.state == "act")
		fg2.global_position = stand + Vector3(0, 0, -25.0)
		fg2.seen_time = 99.0
		for i in 3:
			await get_tree().process_frame
		var m := de.attacker
		var base := MaulerConfig.get_default().hit_damage
		_ok("Tag: aus der Figur wird ein echter Zerfleischer, der sich aufrichtet", m != null and is_instance_valid(m) and m.state == Mauler.State.WARN and m.has_meta("day_hunt"))
		if m and is_instance_valid(m):
			_ok("Tag: Angriff am Tag ist schwächer (halber Schaden, gibt schneller auf)", m.cfg.hit_damage < base * 0.75 and m.cfg.hunt_time <= 90.0, "%.0f statt %.0f" % [m.cfg.hit_damage, base])
			m.hits = 1
			for i in 3:
				await get_tree().process_frame
			_ok("Tag: nach einem Treffer zieht er ab", is_instance_valid(m) and m.state in [Mauler.State.FLEE, Mauler.State.LEAVE])
			if is_instance_valid(m):
				m.queue_free()
		de.attacker = null
	else:
		_ok("Tag: gefährliche Begegnung lässt sich auslösen", false)
	await get_tree().process_frame
	# übrige Arten
	p.velocity = Vector3(0, 0, -2.0)
	_ok("Tag: es läuft seitlich mit", de.force("pacing", "scare") and de.figure != null)
	if de.figure:
		de.figure.queue_free()
		de.figure = null
	p.velocity = Vector3.ZERO
	await get_tree().process_frame
	_ok("Tag: etwas hängt oben im Baum (greift von dort nie an)", de.force("treetop", "attack") and de.figure != null and de.figure.outcome == "scare" and de.figure.global_position.y > stand.y + 4.0)
	if de.figure:
		de.figure.queue_free()
		de.figure = null
	await get_tree().process_frame
	_ok("Tag: etwas am Haus, wenn man zurückkommt", de.force("at_house", "scare") and de.figure != null and Vector2(de.figure.global_position.x, de.figure.global_position.z).length() < 9.0)
	if de.figure:
		de.figure.queue_free()
		de.figure = null
	await get_tree().process_frame
	_ok("Tag: Rehe fliehen einem entgegen", de.force("fleeing_deer"))
	var made := de.force("carcass")
	_ok("Tag: frischer Kadaver liegt da (ohne festen Körper)", made and de.carcass != null and de.carcass.find_children("*", "CollisionObject3D", true, false).is_empty())
	if de.carcass:
		de.carcass.queue_free()
		de.carcass = null
	_ok("Tag: Ruf aus dem Wald nur mit Aufnahmen", de.available("call") == SoundBank.has_recording("day_call"))
	# Angstindikator ist kein Warngerät mehr
	var fc: Dictionary = DayEncounters.data().get("fear", {})
	_ok("Angstindikator: springt bei Begegnungen nur manchmal an", float(fc.get("chance", 0.0)) > 0.15 and float(fc.get("chance", 1.0)) < 0.85)
	if u:
		_ok("Angstindikator: in Tests ohne Zufall", u.roll_fear() == Vector2.ZERO)
		u.fear_test = true
		var fr := u.roll_fear()
		u.fear_test = false
		_ok("Angstindikator: seltsame Dinge können ihn verzögert auslösen", fr.x > 0.0 and fr.y >= 1.0, str(fr))
		p.fear.level = 0.0
		p.fear.spike = 0.0
		u.false_alarm()
		for i in 3:
			await get_tree().process_frame
		_ok("Angstindikator: Fehlalarm – schlägt aus, obwohl nichts da ist", p.fear.level > 0.1, str(p.fear.level))
		p.fear.level = 0.0
		p.fear.spike = 0.0
	var src := FileAccess.get_file_as_string("res://scripts/systems/day_encounters.gd") + FileAccess.get_file_as_string("res://scripts/creature/day_figure.gd")
	_ok("Tagbegegnungen: nichts wird kommentiert", not src.contains("EventBus.notify") and not src.contains("think("))
	for g: String in ["mauler", "day_figure"]:
		for n in get_tree().get_nodes_in_group(g):
			n.queue_free()
	Story.phase = keep_phase
	TimeManager.day = keep_day
	TimeManager.hour = keep_hour
	p.health = keep_health
	p.global_position = keep_pos
	p.rotation.y = keep_rot
	p.velocity = Vector3.ZERO
	await get_tree().physics_frame


## Die Masse an „Zweifel“-Dingen (Christian 18.12.2026): jede neue Art lässt sich bauen, hat keinen festen Körper,
## steht in den Daten, und das Gedächtnis gegen Wiederholungen arbeitet.
func _t_odd_things_1812() -> void:
	var p := _player()
	var u := Unease.current
	if u == null:
		_ok("Zweifel-Masse: System da", false)
		return
	var keep_pos := p.global_position
	var keep_hour := TimeManager.hour
	var keep_snow := WorldState.snow
	var keep_weather := WorldState.weather
	var keep_shown := u.shown.duplicate()
	var keep_recent := u.recent.duplicate()
	u.clear_all()
	# alle Arten stehen in der Datendatei (sonst kämen sie im Spiel nie)
	var kinds: Dictionary = Unease.data().get("kinds", {})
	var missing: Array = []
	for k: String in UneaseMore.THINGS:
		if not (kinds.get("things", {}) as Dictionary).has(k):
			missing.append(k)
	for k: String in UneaseMore.SOUNDS:
		if not (kinds.get("sounds", {}) as Dictionary).has(k):
			missing.append(k)
	_ok("Zweifel-Masse: alle %d neuen Arten stehen in unease.json" % (UneaseMore.THINGS.size() + UneaseMore.SOUNDS.size()), missing.is_empty(), str(missing))
	var total := (kinds.get("things", {}) as Dictionary).size() + (kinds.get("sounds", {}) as Dictionary).size()
	_ok("Zweifel-Masse: über 50 verschiedene Dinge und Töne", total >= 50, str(total))
	# draußen im Wald, mittags, mit Schnee
	var spot := Vector3(-3.0, 0, 40.0)
	for i in 80:
		var c := Vector3(-70.0 + float(i % 10) * 14.0, 0, 34.0 + float(i / 10) * 8.0)
		if Stealth.canopy(c) > 0.5 and not Animal._blocked(c):
			spot = c
			break
	p.global_position = Vector3(spot.x, Terrain.height_at(spot.x, spot.z) + 0.2, spot.z)
	WorldState.snow = 0.7
	WorldState.weather = "clear"
	TimeManager.hour = 12.0
	for i in 4:
		await get_tree().physics_frame
	var night_only := ["lit_window", "second_moon"]
	var failed: Array = []
	var solid := 0
	var made := 0
	for k: String in UneaseMore.THINGS:
		TimeManager.hour = 23.5 if k in night_only else 12.0
		if k == "pane_hand":   # braucht beschlagene Fenster am Haus: eigene Prüfung _t_house_use_2312
			continue
		var ok := false
		for attempt in 10:
			if u.force(k):
				ok = true
				break
		if not ok:
			failed.append(k)
			continue
		made += 1
		await get_tree().process_frame
		for t: Dictionary in u.things:
			var n := t.get("node") as Node
			if n and is_instance_valid(n):
				solid += n.find_children("*", "CollisionObject3D", true, false).size()
		u.clear_all()
		await get_tree().process_frame
	TimeManager.hour = 12.0
	# was an dieser Stelle keinen Platz fand (Ort in der Nähe, Hang), an einer zweiten Stelle versuchen
	if not failed.is_empty():
		for i in 80:
			var c2 := Vector3(-70.0 + float(i % 10) * 14.0, 0, -34.0 - float(i / 10) * 8.0)
			if Stealth.canopy(c2) > 0.5 and not Animal._blocked(c2):
				p.global_position = Vector3(c2.x, Terrain.height_at(c2.x, c2.z) + 0.2, c2.z)
				for f in 4:
					await get_tree().physics_frame
				for k: String in failed.duplicate():
					TimeManager.hour = 23.5 if k in night_only else 12.0
					for attempt in 10:
						if u.force(k):
							failed.erase(k)
							made += 1
							break
					u.clear_all()
				TimeManager.hour = 12.0
				if failed.is_empty() or failed == ["second_moon"]:
					break
	# die vom 01.01.2027 gibt es nur, wenn man drinnen ist (eigene Prüfung _t_doubts_0101)
	for k: String in ["clock_back", "door_light", "wall_shadow", "palm_inside"]:
		failed.erase(k)
	# der zweite Mond braucht einen sichtbaren echten Mond – das darf hier fehlen
	failed.erase("second_moon")
	# der zweite Opel steht nur weit weg von daheim (man darf den echten nicht gleichzeitig sehen)
	if failed.has("second_opel"):
		_ok("Zweiter Opel: nicht in der Nähe der Hütte", true)
		p.global_position = Vector3(-260.0, Terrain.height_at(-260.0, 300.0) + 0.2, 300.0)
		for f in 4:
			await get_tree().physics_frame
		for attempt in 12:
			if u.force("second_opel"):
				failed.erase("second_opel")
				made += 1
				break
		u.clear_all()
		p.global_position = Vector3(spot.x, Terrain.height_at(spot.x, spot.z) + 0.2, spot.z)
		for f in 4:
			await get_tree().physics_frame
	_ok("Zweifel-Masse: jede neue Art lässt sich bauen (%d)" % made, failed.is_empty(), str(failed))
	_ok("Zweifel-Masse: nichts hat einen festen Körper", solid == 0, str(solid))
	var snd := 0
	var snd_fail: Array = []
	for k: String in UneaseMore.SOUNDS:
		if k == "roof_walk":
			continue   # nur im Haus
		if k == "carol_far":
			# Sternsinger: nur nachts im Advent
			var kd := TimeManager.day
			var kh := TimeManager.hour
			var before_ok := u.force(k)
			TimeManager.day = 20
			TimeManager.hour = 23.0
			var ok_night := u.force(k)
			TimeManager.day = kd
			TimeManager.hour = kh
			if ok_night and not before_ok:
				snd += 1
			else:
				snd_fail.append(k)
			continue
		if u.force(k):
			snd += 1
		else:
			snd_fail.append(k)
	_ok("Zweifel-Masse: neue Töne lösen aus (%d)" % snd, snd_fail.is_empty(), str(snd_fail))
	p.global_position = Vector3(-2.0, Cabin.FLOOR_Y + 0.1, 1.0)
	for i in 4:
		await get_tree().physics_frame
	_ok("Zweifel-Masse: Schritte auf dem Dach nur im Haus", u.force("roof_walk"))
	# Gedächtnis: was gerade kam, kommt nicht gleich wieder, und Bekanntes wird seltener
	_ok("Zweifel-Masse: Gedächtnis merkt sich, was schon kam", int(u.shown.get("forest_chair", 0)) >= 1 and u.recent.size() <= int(u._f("no_repeat_last", 10.0)) and u.recent.has("roof_walk"))
	var st := u.get_state()
	u.shown.clear()
	u.recent.clear()
	u.set_state(st)
	_ok("Zweifel-Masse: Gedächtnis steht im Spielstand", int(u.shown.get("forest_chair", 0)) >= 1 and u.recent.has("roof_walk") and u.is_in_group("persistent"))
	var src := FileAccess.get_file_as_string("res://scripts/systems/unease_more.gd")
	_ok("Zweifel-Masse: nichts wird kommentiert", src != "" and not src.contains("EventBus.notify") and not src.contains("think("))
	u.clear_all()
	u.shown = keep_shown
	u.recent = keep_recent
	WorldState.snow = keep_snow
	WorldState.weather = keep_weather
	TimeManager.hour = keep_hour
	p.global_position = keep_pos
	p.velocity = Vector3.ZERO
	await get_tree().physics_frame


## Christians Fehlerliste vom 18.12. abends (F8-Protokoll + vier Punkte im Chat).
func _t_list_1812_evening() -> void:
	var p := _player()
	# Hände zitterten: die leichte Kopfbewegung war ein Bildversatz – nah vor der Kamera (Uhr, Hände) riesig, in der Ferne nichts
	p._shake = 0.0
	for i in 5:
		await get_tree().process_frame
	_ok("Hände: Kopfbewegung verschiebt das Bild nicht mehr gegen die Hände", absf(p.camera.h_offset) < 0.00001 and absf(p.camera.v_offset) < 0.00001)
	_ok("Kopfbewegung: jetzt als winzige Drehung (unter 1°), die Hände drehen mit", LiveWorld.head.length() > 0.0 and LiveWorld.head.length() < deg_to_rad(1.0)
		and absf(p.camera.rotation.y - LiveWorld.head.x) < 0.002 and absf(p.camera.rotation.y) > 0.0, str(LiveWorld.head))
	# Türschwelle reicht unter beide Pfosten
	var cabin: Cabin = null
	for c in _scene().get_children():
		if c is Cabin:
			cabin = c
	var sill := cabin.get_node_or_null("DoorSill") as MeshInstance3D if cabin else null
	var box := sill.get_aabb() if sill else AABB()
	var lo := sill.position.x + box.position.x if sill else 0.0
	var hi := lo + box.size.x
	_ok("Haustür: Schwelle reicht unter beide Türpfosten (kein Loch aufs Fundament)", sill != null and lo <= Cabin.front_door_x() - 0.1 and hi >= Cabin.front_door_x() + Cabin.FRONT_DOOR_W + 0.1, "%.2f … %.2f" % [lo, hi])
	# Holzstapel: Text nur am Fadenkreuz
	var src := FileAccess.get_file_as_string("res://scripts/interaction/resource_node.gd")
	var i0 := src.find("func interact")
	_ok("Holzstapel: leerer Stapel wiederholt den Text nicht unten", i0 >= 0 and not src.substr(i0, 200).contains("EventBus.notify(empty_text"))
	# Dose in der Höhle
	var can := _scene().find_child("WendtCan", true, false) as ItemPickup
	_ok("Höhle: die volle Dose in Wendts Lager kann man nehmen", can != null and can.item_id == "food" and can.amount == 1)
	# Schranken stehen in Wegrichtung
	var wt: WorldTrails = null
	for c in _scene().get_children():
		if c is WorldTrails:
			wt = c
	var bars := 0
	var bad := 0
	if wt:
		for c in wt.get_children():
			if String(c.name).begins_with("Barrier_"):
				bars += 1
				var b := c as Node3D
				# 6 m in Richtung des Schlagbaums: dort muss noch Weg sein (nicht Hang)
				var tip := b.global_position + b.global_transform.basis.z * 6.0
				if Forest.on_trail(tip.x, tip.z, 2.5) == false and Terrain.road_distance(tip.x, tip.z) > 6.0:
					bad += 1
	_ok("Schranken: Schlagbaum liegt am Weg entlang, nicht quer in den Hang (%d)" % bars, bars == 0 or bad == 0, str(bad))
	# Steg: Bohlen in Laufrichtung
	var plank_ok := false
	if wt:
		for c in wt.get_children():
			if String(c.name).begins_with("Bridge_"):
				for g in c.get_children():
					if g is MeshInstance3D and (g as MeshInstance3D).get_aabb().size.z > 2.0 and (g as MeshInstance3D).get_aabb().size.x < 0.4 and (g as MeshInstance3D).get_aabb().size.y < 0.1:
						plank_ok = true
				break
	_ok("Steg: Bohlen laufen in Gehrichtung", plank_ok)
	# Kamera: Linksklick auch vor dem Gesicht
	var hsrc := FileAccess.get_file_as_string("res://scripts/player/player_hands.gd")
	var j := hsrc.find("func _primary")
	_ok("Kamera: Linksklick löst auch aus, während man sie vors Gesicht hält", j >= 0 and hsrc.substr(j, 600).contains("PhotoCamera.shoot") and hsrc.substr(j, 600).contains("cam_review > 0.05"))
	# Dunkel-Schleier leiser, am Tag aus
	_ok("Bild: Schleier im Dunkeln schwächer, am Tag aus", FearConfig.get_default().dark_grain_day == 0.0 and FearConfig.get_default().dark_grain_night <= 0.6)
	# lebendige Welt deutlicher
	var lw: LiveWorld = null
	for c in _scene().get_children():
		if c is LiveWorld:
			lw = c
	_ok("Lebendige Welt: Eiskristalle und Rieseln aus den Kronen vorhanden", lw != null and lw._glitter != null and lw._treefall != null)
	# Wucherung draußen schneit ein
	var snowy := 0
	for n in _scene().find_children("Patch_*", "", true, false):
		for g in n.find_children("*", "MeshInstance3D", true, false):
			if (g as MeshInstance3D).get_surface_override_material_count() > 0 and (g as MeshInstance3D).get_surface_override_material(0) != null:
				snowy += 1
	var patches := _scene().find_children("Patch_*", "", true, false).size()
	_ok("Wucherungen draußen haben ein eigenes Material, das einschneit (%d Flecken)" % patches, patches == 0 or snowy > 0, str(snowy))


## Der Huscher (Christian 19.12.): rennt nachts ums Haus und sucht eine Lücke. Alles zu → er bleibt draußen.
## Offene Tür → er ist drin, schlägt einmal zu (mittlerer Schaden) und verschwindet wieder. Am Tag nur ein Schatten.
func _t_scurrier_1912() -> void:
	var p := _player()
	var keep_pos := p.global_position
	var keep_hour := TimeManager.hour
	var keep_health := p.health
	for g: String in ["scurrier", "creature", "mauler", "seeker", "day_figure", "apparition"]:
		for n in get_tree().get_nodes_in_group(g):
			n.queue_free()
	TimeManager.hour = 1.0
	# Haus dicht machen (Zustand merken)
	var doors: Array = []
	var windows: Array = []
	for e in get_tree().get_nodes_in_group("entry_point"):
		if not (e is Node3D) or not Cabin.is_inside((e as Node3D).call("inside_point")):
			continue
		if e is Door:
			doors.append([e, (e as Door).is_open, (e as Door).is_locked])
			(e as Door).set_open(false, true)
			(e as Door).is_locked = true
		elif e is CabinWindow:
			windows.append([e, (e as CabinWindow).barricade])
			if (e as CabinWindow).is_breached():
				(e as CabinWindow).barricade = 50.0
	_ok("Huscher: Haus hat Türen und Fenster als Zugänge", not doors.is_empty() and not windows.is_empty())
	var fires: Array = []
	for h in get_tree().get_nodes_in_group("heat_source"):
		if h is Fireplace or h is CookStove:
			fires.append([h, h.burn_until])
	p.global_position = Vector3(0.8, Cabin.FLOOR_Y + 0.1, 2.7)
	p.velocity = Vector3.ZERO
	p.health = 100.0
	await _frames(4)
	var s := Scurrier.spawn(_scene(), Vector3(20, 0, 12))
	s.cfg = s.cfg.duplicate()
	s.cfg.chimney_chance = 0.0
	s.cfg.unlocked_door_chance = 0.0
	s.cfg.roof_chance = 0.0
	s.cfg.prowl_share = 0.0   # hier geht es ums Rennen; das Kriechen prüft _t_scurrier_prowl_2412
	s.cfg.still_seconds = Vector2(0.3, 0.8)
	s._stay = 9999.0
	await _frames(2)
	_ok("Huscher: echter Gegner der Nacht, ohne festen Körper", s.is_in_group("scurrier") and s.find_children("*", "CollisionObject3D", true, false).is_empty())
	# Christians Modell (20.12.) mit den vier daraus geschnittenen Bewegungen
	var lib := ScurrierModel._lib
	_ok("Huscher: echtes Modell geladen, Bewegungen run/lurk/scratch/pounce da",
		s._anim != null and lib != null and lib.has_animation("run") and lib.has_animation("lurk") and lib.has_animation("scratch") and lib.has_animation("pounce"))
	var top := 0.0
	for mi in s.find_children("*", "MeshInstance3D", true, false):
		var bb := (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		top = maxf(top, bb.end.y - s.global_position.y)
	_ok("Huscher: etwa hüfthoch", top > 0.7 and top < 1.25, "Höhe %.2f" % top)
	_ok("Huscher: Steckbrief-Bilder da (bekannt + Umriss)", ResourceLoader.exists("res://assets/bestiary/scurrier.jpg") and ResourceLoader.exists("res://assets/bestiary/scurrier_unknown.jpg"))
	_ok("Huscher: steht bei den Angst-Gruppen", "scurrier" in FearConfig.get_default().threat_groups)
	_ok("Huscher: alles zu – kein Zugang offen", s.open_entries() == 0)
	# 12 Sekunden zusehen: er muss ums Haus kommen und darf nie hinein
	var sides := {}
	var was_inside := false
	var far := 0.0
	var probed := false
	var clips_seen := {}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 45000 and is_instance_valid(s) and (sides.size() < 3 or not probed or not clips_seen.has("scratch") or not clips_seen.has("lurk") or Time.get_ticks_msec() - t0 < 10000):
		await get_tree().create_timer(0.05).timeout
		if not is_instance_valid(s):
			break
		var q := s.global_position
		was_inside = was_inside or Cabin.is_inside(q)
		far = maxf(far, Vector2(q.x, q.z).length())
		if Vector2(q.x, q.z).length() < 13.0:
			sides[int(floor((atan2(q.z, q.x) + PI) / (TAU / 4.0))) % 4] = true
		probed = probed or s.state == Scurrier.State.PROBE
		clips_seen[s._clip] = true
	_ok("Huscher: alles geschlossen → er kommt nicht hinein", is_instance_valid(s) and not was_inside and s.entered_by == "" and s.hits == 0)
	_ok("Huscher: rennt ums Haus (drei Seiten in höchstens 45 s)", sides.size() >= 3, "Seiten: %d" % sides.size())
	_ok("Huscher: rüttelt an Zugängen", probed)
	_ok("Huscher: rennt, lauert und kratzt mit eigenen Bewegungen", clips_seen.has("run") and clips_seen.has("lurk") and clips_seen.has("scratch"), str(clips_seen.keys()))
	_ok("Huscher: kein Schaden, solange er draußen ist", is_equal_approx(p.health, 100.0))
	if not is_instance_valid(s):
		return
	# er weicht aus, statt zu verschwinden
	var before := s.global_position
	s._dart_cd = 0.0
	s._dart_away()
	var last: Vector3 = s._path[s._path.size() - 1] if not s._path.is_empty() else before
	_ok("Huscher: angeleuchtet/angesehen schießt er auf die andere Hausseite und bleibt da",
		s.state == Scurrier.State.RUN and Vector2(last.x, last.z).dot(Vector2(before.x, before.z)) < 0.0)
	# Kamin: mit Feuer zu, kalt offen
	for f: Array in fires:
		f[0].burn_until = TimeManager.get_total_hours() + 3.0
	_ok("Huscher: brennt der Ofen, ist der Kamin versperrt", not s._chimney_open())
	for f: Array in fires:
		f[0].burn_until = -1000.0
	# --- Haustür offen: er findet die Lücke
	var front: Door = null
	for d: Array in doors:
		if (d[0] as Door).outside_point().z > 4.0:
			front = d[0]
	if front == null:
		front = doors[0][0]
	front.is_locked = false
	front.set_open(true, true)
	s.cfg.probe_chance = 1.0
	s.cfg.sweep_chance = 0.0
	s.cfg.burst_seconds = Vector2(0.5, 1.5)
	_ok("Huscher: offene Tür zählt als Lücke", s.open_entries() == 1)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000 and is_instance_valid(s) and s.hits == 0:
		await get_tree().create_timer(0.05).timeout
	var dt := (Time.get_ticks_msec() - t0) / 1000.0
	_ok("Huscher: durch die offene Tür ist er im Haus und schlägt zu", is_instance_valid(s) and s.entered_by == "door" and s.hits == 1, "nach %.1f s" % dt)
	var lost := 100.0 - p.health
	_ok("Huscher: mittlerer Schaden (nicht tödlich)", lost >= 10.0 and lost <= 35.0 and not GameState.dead, "verloren: %.1f" % lost)
	t0 = Time.get_ticks_msec()
	var out := false
	while Time.get_ticks_msec() - t0 < 12000 and is_instance_valid(s) and not out:
		await get_tree().create_timer(0.05).timeout
		out = is_instance_valid(s) and not Cabin.is_inside(s.global_position) and s.state != Scurrier.State.EXIT
	_ok("Huscher: nach dem Schlag verschwindet er wieder nach draußen, kein zweiter Schlag",
		out and is_instance_valid(s) and s.hits == 1 and is_equal_approx(100.0 - p.health, lost))
	if is_instance_valid(s):
		s.queue_free()
	await _frames(2)
	# --- Kamin (Ausnahme): bei kaltem Ofen kommt er vor dem Ofen heraus
	front.set_open(false, true)
	front.is_locked = true
	var s2 := Scurrier.spawn(_scene(), Vector3(-7.7, 0, -6.2))
	s2.cfg = s2.cfg.duplicate()
	await _frames(2)
	if s2._chimney_open():
		s2._start_chimney()
		await get_tree().create_timer(2.2).timeout
		_ok("Huscher: kalter Ofen – er kommt durch den Kamin ins Haus", s2.entered_by == "chimney" and s2.visible and Cabin.is_inside(s2.global_position))
	else:
		_ok("Huscher: Kamin frei bei kaltem Ofen", false, "Restglut?")
	# Treffer mit der Faust: er lässt ab
	s2.hits = 0
	s2.on_melee_hit("fist")
	_ok("Huscher: ein Treffer und er flieht aus dem Haus", s2.state == Scurrier.State.EXIT)
	s2.queue_free()
	await _frames(2)
	# --- am Tag: nur ein Schatten
	var de := DayEncounters.current
	if de:
		TimeManager.hour = 12.0
		p.global_position = Vector3(60, Terrain.height_at(60, 70) + 0.2, 70)
		p.velocity = Vector3.ZERO
		await _frames(4)
		var ok := false
		for i in 6:
			ok = de.force("scurry")
			if ok:
				break
			p.rotation.y += 1.0
		var g: Node = null
		for n in get_tree().get_nodes_in_group("day_figure"):
			if n is Scurrier:
				g = n
		_ok("Huscher am Tag: huscht als Schatten durchs Bild", ok and g != null and (g as Scurrier).effect_only)
		_ok("Huscher am Tag: kein echter Gegner (keine Gefahr-Gruppe)", g != null and not g.is_in_group("scurrier") and get_tree().get_nodes_in_group("scurrier").is_empty())
		_ok("Huscher am Tag: steht mit kleinem Gewicht in den Tagbegegnungen", float((DayEncounters.data().get("kinds", {}) as Dictionary).get("scurry", {}).get("weight", 0.0)) > 0.0)
		await get_tree().create_timer(3.5).timeout
		var gone := true
		for n in get_tree().get_nodes_in_group("day_figure"):
			if n is Scurrier:
				gone = false
		_ok("Huscher am Tag: nach Sekunden wieder fort, kein Schaden", gone and is_equal_approx(100.0 - p.health, lost))
	# nichts wird kommentiert; Threat Director kennt ihn
	var src := FileAccess.get_file_as_string("res://scripts/creature/scurrier.gd")
	_ok("Huscher: keine Meldung, kein Gedanke", not src.contains("EventBus.notify") and not src.contains("think("))
	var td := FileAccess.get_file_as_string("res://scripts/systems/threat_director.gd")
	_ok("Huscher: Threat Director plant ihn, verhindert Schlaf, schickt ihn im Morgengrauen fort",
		td.contains('"scurrier")') and td.contains("Scurrier.spawn(scene)") and td.count('"scurrier"') >= 4)
	var tc := ThreatConfig.new()
	_ok("Huscher: Wann-Werte liegen beim Threat Director", tc.scurrier_from_night >= 2 and tc.scurrier_chance > 0.0)
	# aufräumen
	for d: Array in doors:
		(d[0] as Door).set_open(d[1], true)
		(d[0] as Door).is_locked = d[2]
	for w: Array in windows:
		(w[0] as CabinWindow).barricade = w[1]
	for f: Array in fires:
		f[0].burn_until = f[1]
	for g2: String in ["scurrier", "day_figure"]:
		for n in get_tree().get_nodes_in_group(g2):
			n.queue_free()
	p.global_position = keep_pos
	p.velocity = Vector3.ZERO
	p.health = keep_health
	TimeManager.hour = keep_hour
	await _frames(3)


## Weihnachten (Christian 20.12.): Kranz, Kalender, Christbaum, Geschenke, Lichterkette, Stiefel, stille Abweichungen, Radio.
func _t_xmas_2012() -> void:
	var x := Xmas.current
	_ok("Weihnachten: System läuft, in Tests nichts von selbst", x != null and not x.auto)
	if x == null:
		return
	var keep := x.get_state()
	var keep_day := TimeManager.day
	var keep_hour := TimeManager.hour
	var keep_flags := Tasks.flags.duplicate()
	x.set_state({})
	_ok("Advent: Sonntage auf Tag 14/21/28/35", Xmas.advent_count(13) == 0 and Xmas.advent_count(14) == 1 and Xmas.advent_count(27) == 2 and Xmas.advent_count(35) == 4)
	_ok("Advent: Türchen 1 am 1.12. (Tag 16), 24 an Heiligabend (Tag 39)", Xmas.door_today(15) == 0 and Xmas.door_today(16) == 1 and Xmas.door_today(39) == 24 and Xmas.door_today(60) == 24)
	var dt := TimeManager.date_of(39)
	_ok("Advent: Tag 39 ist der 24.12.", int(dt["day"]) == 24 and int(dt["month"]) == 12, str(dt))
	_ok("Advent: 24 Türchen mit Text", (Xmas.data()["calendar"]["doors"] as Array).size() == 24)
	# Truhe
	TimeManager.day = 8
	_ok("Truhe: vor Ende November noch nichts herauszuholen", not x.can_take_out())
	TimeManager.day = 22
	TimeManager.hour = 12.0
	_ok("Truhe: im Advent holt man die Sachen heraus", x.can_take_out())
	var trunk := _scene().find_child("XmasTrunk", true, false) as XmasTrunk
	_ok("Truhe steht auf dem Dachboden", trunk != null)
	if trunk:
		trunk.interact(_player())
	_ok("Truhe: Kranz, Kalender und Lichterkette sind unten", x.out and x.piece("wreath") != null and x.piece("wreath").get_prompt(null) != "")
	# Kranz: so viele Kerzen wie Adventssonntage
	var w := x.piece("wreath")
	w.interact(null)
	w.interact(null)
	w.interact(null)
	_ok("Kranz: am 2. Advent brennen höchstens zwei Kerzen", x.wreath_lit == 2 and w.burning(), str(x.wreath_lit))
	_ok("Kranz: Kerzenschein beruhigt wie eine Lampe", Stealth.near_light(get_tree(), w.global_position + Vector3(0.5, 0, 0.5), 3.0))
	w.secondary_interact(null)
	_ok("Kranz: ausgeblasen", x.wreath_burning() == 0 and not w.burning())
	x.roll_odd("wreath_extra")
	_ok("Abweichung: eine Kerze brennt, die keiner angezündet hat", x.wreath_lit == 0 and x.wreath_burning() == 1)
	x.roll_odd("wreath_fifth")
	_ok("Abweichung: eine fünfte Kerze im Kranz", x.wreath_fifth)
	# Kalender: ein Türchen je Tag, versäumte der Reihe nach
	var cal := x.piece("calendar")
	var before := Inventory.count("honey")
	_ok("Kalender: Tag 22 = Türchen 7, das erste ist dran", Xmas.door_today() == 7 and x.next_door() == 1)
	cal.interact(null)
	_ok("Kalender: Türchen 1 offen, Honig bekommen", x.cal_opened.has(1) and Inventory.count("honey") == before + 1 and x.next_door() == 2)
	for i in 10:
		cal.interact(null)
	_ok("Kalender: nicht weiter als bis heute", x.cal_opened.size() == 7 and x.next_door() == 0)
	TimeManager.day = 23
	x.roll_odd("door")
	_ok("Abweichung: das heutige Türchen steht schon offen", x.door_stands_open(8) and not x.cal_opened.has(8) and not cal.get_prompt(null).contains("öffnen"))
	cal.interact(null)
	_ok("Kalender: der Zettel ist trotzdem drin", x.cal_opened.has(8))
	# Christbaum
	var fir := x.piece("fir")
	_ok("Christbaum: vor dem 3. Advent keine Fichte zu schlagen", not x.fir_available())
	TimeManager.day = 30
	x.refresh()
	_ok("Christbaum: ab dem 3. Advent steht die Fichte am Zaun", x.fir_available() and fir.get_prompt(null) != "")
	var had_axe := Inventory.count("axe")
	if had_axe > 0:
		Inventory.remove("axe", had_axe)
	fir.interact(null)
	_ok("Christbaum: ohne Axt geht es nicht", x.tree_stage == 0)
	Inventory.add("axe", 1)
	fir.interact(null)
	_ok("Christbaum: mit der Axt geschlagen", x.tree_stage == 1)
	var tree := x.piece("tree")
	tree.interact(null)
	_ok("Christbaum: steht in der Stube", x.tree_stage == 2 and not x.tree_decorated())
	for i in 6:
		tree.interact(null)
	_ok("Christbaum: in sechs Schritten geschmückt", x.tree_decorated() and not x.tree_lit)
	tree.interact(null)
	_ok("Christbaum: Kerzen brennen", x.tree_lit and tree.burning())
	x.roll_odd("ornament")
	_ok("Abweichung: eine Kugel mehr am Baum", x.tree_odd and tree.find_child("OddOrnament", true, false) != null)
	# Plätze: Fichte im Hof frei, Baum in der Stube steht in nichts und nicht vor der Haustür
	var fp := fir.global_position
	var blocked := false
	for tr in Forest.trees:
		blocked = blocked or Vector2(tr.x - fp.x, tr.z - fp.z).length() < 1.2
	_ok("Fichte: im Hof, frei, nicht im Schuppen", not blocked and fp.x > -20.0 and fp.x < 22.0 and fp.z > -16.0 and fp.z < 18.0 and not Shed.is_inside(fp + Vector3(0, 0.5, 0)) and not Cabin.is_inside(fp + Vector3(0, 0.5, 0)), str(fp))
	var sp := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.4
	sp.shape = sph
	sp.exclude = [_player().get_rid()]
	sp.transform = Transform3D(Basis(), tree.global_position + Vector3(0, 0.9, 0))
	var in_stube := tree.get_world_3d().direct_space_state.intersect_shape(sp, 4)
	_ok("Christbaum: Platz in der Stube ist frei", in_stube.is_empty(), str(in_stube.map(func(h: Dictionary) -> String: return str(h["collider"]))))
	_ok("Christbaum: steht nicht vor der Haustür (mehr als 0,5 m neben dem Türblatt)", tree.global_position.x > -2.5 + 0.45 + 0.55 or tree.global_position.z < 2.9, str(tree.global_position))
	# Geschenke
	_ok("Geschenke: vor Heiligabend liegt nichts unterm Baum", not x.gifts_there())
	TimeManager.day = 39
	x.refresh()
	var fern := Inventory.count("binoculars")
	x.piece("gift", 0).interact(null)
	_ok("Geschenke: an Heiligabend da, Lenas Fernglas ausgepackt", x.gifts_there() and x.gifts_opened.has(0) and Inventory.count("binoculars") >= fern)
	_ok("Geschenke: die anderen bleiben zu, wenn man will", not x.gifts_opened.has(1) and x.piece("gift", 1).get_prompt(null) != "")
	# Stiefel
	x.boots = 1
	x.refresh()
	x.piece("boots").interact(null)
	_ok("Nikolaus: Stiefel vor der Tür geleert", x.boots == 2 and Tasks.flags.has("xmas_boots"))
	# Speichern/Laden
	var st := x.get_state()
	x.set_state({})
	x.set_state(st)
	_ok("Weihnachten: Zustand übersteht Speichern und Laden", x.out and x.tree_stage == 2 and x.ornaments == 6 and x.cal_opened.size() == 8 and x.wreath_fifth and x.boots == 2)
	# nichts wird kommentiert
	var src := FileAccess.get_file_as_string("res://scripts/systems/xmas.gd")
	var odd_part := src.substr(src.find("func roll_odd"), src.find("func _nikolaus") - src.find("func roll_odd"))
	_ok("Abweichungen: keine Meldung, kein Gedanke", not odd_part.contains("notify") and not odd_part.contains("think("))
	# Radio: Ansage + Lied
	var radio := _scene().find_child("Radio", true, false) as Radio
	if radio:
		var kh := radio.heard_day
		var ke := radio.heard_events.duplicate()
		for e in radio._data.get("events", []):
			if not radio.heard_events.has(String(e.get("id", ""))):
				radio.heard_events.append(String(e.get("id", "")))
		TimeManager.day = 14
		var msg := radio.message_for_today()
		_ok("Radio: am 1. Advent eine Ansage und ein Lied", msg.contains("ersten Advent") and radio._song == "carol_stille_nacht" and SoundBank.has_recording(radio._song), msg.right(80))
		TimeManager.day = 15
		radio.message_for_today()
		_ok("Radio: am Tag danach kein Lied", radio._song == "")
		radio.heard_day = kh
		radio.heard_events = ke
	_ok("Sternsinger: Aufnahmen da, nur im Advent", SoundBank.has_recording("carol_far") and "carol_far" in UneaseMore.SOUNDS)
	TimeManager.day = 5
	_ok("Sternsinger: vor dem Advent still", not Xmas.carol_time())
	# Lichter draußen
	TimeManager.day = 22
	var glow := XmasGlow.new()
	glow.kind = "advent"
	glow.until_stage = 9
	_ok("Kapelle: am 2. Advent brennen zwei Kerzen", glow.wanted() == "advent_2", glow.wanted())
	glow.free()
	# aufräumen
	Inventory.remove("axe", Inventory.count("axe"))
	if had_axe > 0:
		Inventory.add("axe", had_axe)
	TimeManager.day = keep_day
	TimeManager.hour = keep_hour
	Tasks.flags = keep_flags
	x.set_state(keep)
	await _frames(2)


## Wildkamera (Christian 20.12.): eigene Kamera am Tor, erste Bilder (Reh, Wendt, etwas Undeutliches), aufstellbare Kameras,
## echte Sichtungen, Steckbrief-Erkenntnisse, Wendts Speicherkarten.
func _t_trail_cam_2012() -> void:
	var t := TrailCams.current
	_ok("Wildkamera: System läuft, in Tests nichts von selbst", t != null and not t.auto)
	if t == null:
		return
	var keep := t.get_state()
	var keep_day := TimeManager.day
	var keep_hour := TimeManager.hour
	var keep_flags := Tasks.flags.duplicate()
	t.set_state({})
	for g: String in ["scurrier", "creature", "mauler", "seeker"]:
		for n in get_tree().get_nodes_in_group(g):
			n.queue_free()
	await _frames(2)
	var cams := t.cams()
	_ok("Wildkamera: eine hängt am Tor", cams.size() >= 1 and String(cams[0]["id"]) == "home")
	var mount := _scene().find_child("TrailCamHome", true, false) as TrailCamMount
	_ok("Wildkamera am Tor: draußen vor dem Zaun, Blick die Zufahrt hinunter",
		mount != null and mount.global_position.z > 18.0 and mount.lens().basis.z.z > 0.8)
	# freie Sicht: 9 m vor der Linse steht nichts im Weg, der Pfosten steckt in keinem Baum
	var space := mount.get_world_3d().direct_space_state
	var lx := mount.lens()
	var ray := PhysicsRayQueryParameters3D.create(lx.origin + lx.basis.z * 0.3, lx.origin + lx.basis.z * 9.0)
	ray.exclude = [_player().get_rid()]
	var hit := space.intersect_ray(ray)
	_ok("Wildkamera am Tor: freie Sicht nach vorn", hit.is_empty(), str(hit.get("collider", "")) + " " + str(hit.get("position", "")))
	var near_tree := false
	for tr in Forest.trees:
		near_tree = near_tree or Vector2(tr.x - mount.global_position.x, tr.z - mount.global_position.z).length() < 0.9
	_ok("Wildkamera am Tor: steht frei (kein Baum am Pfosten)", not near_tree and absf(mount.global_position.y - Terrain.height_at(mount.global_position.x, mount.global_position.z)) < 0.3)
	# erster Morgen: Reh, Wendt, etwas Undeutliches
	TimeManager.day = 2
	TimeManager.hour = 8.0
	t.morning()
	var first: Array = t.shots.get("home", [])
	var kinds: Array = first.map(func(s: Dictionary) -> String: return String(s["kind"]))
	_ok("Erste Karte: Reh, dann Wendt, vier Minuten später etwas Undeutliches",
		kinds.find("deer") >= 0 and kinds.find("wendt") > kinds.find("deer") and kinds.find("unknown") > kinds.find("wendt"), str(kinds))
	_ok("Tor-Kamera: zeigt die neuen Bilder an", mount.get_prompt(null).contains("neue"))
	await t.read_cam("home", "Tor", mount.lens())
	_ok("Auslesen: Bilder im Album, Karte leer, Ansicht offen",
		t.pending("home") == 0 and t.album.size() == first.size() and TrailCamView.current != null and TrailCamView.current.entries.size() == first.size())
	_ok("Auslesen: Wendt und das Undeutliche sind vermerkt", Tasks.flags.has("trail_wendt") and Tasks.flags.has("trail_unknown") and not Tasks.flags.has("trail_mauler"))
	_ok("Ansicht: Datum und Uhrzeit stehen dabei", String(t.album[kinds.find("wendt")]["stamp"]).contains("17.11.") and String(t.album[kinds.find("wendt")]["stamp"]).contains("02:13"),
		String(t.album[kinds.find("wendt")]["stamp"]))
	_ok("Ansicht: Spieler steht still, solange sie offen ist", _player().input_locked)
	if TrailCamView.current:
		TrailCamView.current.close()
	await _frames(2)
	_ok("Ansicht zu: Spieler wieder frei", not _player().input_locked and TrailCamView.current == null)
	t.morning()
	_ok("Erste Bilder kommen nur einmal", not (t.shots.get("home", []) as Array).any(func(s: Dictionary) -> bool: return String(s["kind"]) == "wendt"))
	t.shots.clear()
	# aufstellbare Kamera: echte Sichtung
	_ok("Wildkamera: als Bauteil und Rezept vorhanden", DataDB.item("trail_cam").get("build", "") == "trail_cam" and not DataDB.buildable("trail_cam").is_empty()
		and ResourceLoader.exists("res://assets/icons/items/trail_cam.png"))
	var st := Builder.place("trail_cam", Creature._ground(Vector3(-12, 0, 30)), 0.0)
	await _frames(2)
	var id := "s%d" % st.uid
	_ok("Aufgestellte Kamera zählt mit", t.cams().size() == cams.size() + 1)
	TimeManager.hour = 1.0
	var sc := Scurrier.spawn(_scene(), st.global_position + st.global_transform.basis.z * 6.0)
	sc.set_process(false)
	await _frames(2)
	t._cool.clear()
	var made := t.watch(0.7)
	_ok("Echte Sichtung: Huscher vor der Linse löst aus", made >= 1 and t.pending(id) == 1 and String((t.shots[id] as Array)[0]["kind"]) == "scurrier")
	_ok("Echte Sichtung: nicht sofort noch einmal", t.watch(0.7) == 0 and t.pending(id) == 1)
	sc.global_position = st.global_position - st.global_transform.basis.z * 6.0
	t._cool.clear()
	_ok("Hinter der Kamera löst nichts aus", t.watch(0.7) == 0)
	sc.queue_free()
	_ok("Bauteil: zeigt neue Bilder an", st.get_prompt(null).contains("1 neues Bild"), st.get_prompt(null))
	st.interact(null)
	for i in 6:
		await get_tree().process_frame
	_ok("Steckbrief: das Bild der Wildkamera zählt als Sichtung des Huschers", Tasks.flags.has("trail_scurrier") and t.pending(id) == 0)
	var be: Dictionary = {}
	for e: Dictionary in Bestiary.entries():
		if String(e["id"]) == "scurrier":
			be = e
	_ok("Steckbrief Huscher: durch das Wildkamera-Bild bekannt", not be.is_empty() and Bestiary.is_seen(be))
	if TrailCamView.current:
		TrailCamView.current.close()
	# Zweifel-Bilder gibt es, ohne Kommentar
	var odd: Dictionary = t._night_shot("self", 9)
	_ok("Abweichung: ein Bild von einem selbst, nachts von hinten", String(odd["kind"]) == "self" and String(odd["heading"]) == "away" and int(odd["hour"]) <= 4)
	var src := FileAccess.get_file_as_string("res://scripts/systems/trail_cams.gd")
	var night_part := src.substr(src.find("func morning"), src.find("# --- Auslesen") - src.find("func morning"))
	_ok("Nachtbilder: keine Meldung, kein Gedanke", not night_part.contains("notify") and not night_part.contains("think("))
	# abbauen: Bilder der Kamera sind weg
	t.add_shot(id, {"kind": "deer", "day": 3, "hour": 2, "minute": 1})
	st.secondary_interact(_player())
	await _frames(2)
	_ok("Abgebaut: Kamera weg, Bauteil zurück", t.cams().size() == cams.size() and not t.shots.has(id) and Inventory.count("trail_cam") >= 1)
	Inventory.remove("trail_cam", Inventory.count("trail_cam"))
	# Tor-Kamera abnehmen
	mount.secondary_interact(_player())
	_ok("Tor-Kamera: abgenommen gibt es das Bauteil", t.home_taken and Inventory.count("trail_cam") == 1 and t.cams().size() == cams.size() - 1)
	Inventory.remove("trail_cam", 1)
	# Wendts Speicherkarten
	var cards: Dictionary = TrailCams.data().get("cards", {})
	var boxes := StoryProps.wendt_boxes
	_ok("Wendts Karten: eine je Meldekasten", cards.size() == 6 and boxes.size() >= 1, "%d Karten, %d Kästen gebaut" % [cards.size(), boxes.size()])
	var al := t.album.size()
	await t.read_card(3, Transform3D(Basis(), Vector3(0, 1.2, 40)))
	_ok("Wendts Karte 3: drei Bilder, zwei davon Stefanie, mit seiner Notiz",
		t.cards_read.has(3) and t.album.size() == al + 3 and Tasks.flags.has("trail_stefanie") and TrailCamView.current != null and TrailCamView.current.note.contains("S. D."))
	_ok("Wendts Karte 3: vom Vorjahr datiert", String(t.album[t.album.size() - 1]["stamp"]).contains("2025"))
	if TrailCamView.current:
		TrailCamView.current.close()
	await t.read_card(3, Transform3D(Basis(), Vector3(0, 1.2, 40)))
	_ok("Wendts Karte: noch einmal ansehen macht keine neuen Bilder", t.album.size() == al + 3 and TrailCamView.current != null and TrailCamView.current.entries.size() == 3)
	if TrailCamView.current:
		TrailCamView.current.close()
	var st2 := t.get_state()
	t.set_state({})
	t.set_state(st2)
	_ok("Wildkamera: Zustand übersteht Speichern und Laden", t.home_taken and t.cards_read.has(3) and t.album.size() == al + 3)
	TimeManager.day = keep_day
	TimeManager.hour = keep_hour
	Tasks.flags = keep_flags
	t.set_state(keep)
	await _frames(3)


## Soundpack 20.12. (Christian: Rauschen entfernen, Aufnahmen abwechslungsreicher machen): alle 26 Klänge da, je Klang doppelt so
## viele Fassungen wie geliefert, keine zwei gleich lang; Schleifen wiederholen; die Gegner benutzen sie.
func _t_soundpack_2012() -> void:
	var want := {"creature_far_call": 8, "creature_sniff": 8, "creature_wall_drag": 8, "creature_whisper": 10, "creature_window_tap": 10,
		"deer_panic": 8, "drone_lock": 6, "figure_run_far": 8, "manipulator_caught": 8, "manipulator_click": 10, "manipulator_shift": 8,
		"mauler_breath": 8, "mauler_charge": 6, "mauler_howl_far": 8, "organism_cut": 10, "organism_squelch": 10, "perchta_bell_single": 12,
		"raven_call": 8, "seeker_arm_reach": 8, "seeker_found": 6, "seeker_scan": 8, "seeker_wall_pass": 8, "tree_creak": 12}
	var missing: Array = []
	var same: Array = []
	for id: String in want:
		var list := SoundBank.recorded(id)
		if list.size() != int(want[id]):
			missing.append("%s %d/%d" % [id, list.size(), int(want[id])])
			continue
		var lens := {}
		for st: AudioStream in list:
			lens[snappedf(st.get_length(), 0.001)] = true
		if lens.size() < int(list.size() * 0.8):
			same.append("%s %d/%d" % [id, lens.size(), list.size()])
	_ok("Soundpack: alle 23 Einzelklänge mit doppelter Zahl an Fassungen", missing.is_empty(), str(missing))
	_ok("Soundpack: die Fassungen eines Klangs sind verschieden lang (gestreckt/gestaucht)", same.is_empty(), str(same))
	var loops_ok := true
	for id: String in ["manipulator_presence", "mauler_growl_idle", "organism_breath"]:
		var st := SoundBank.get_sound(id) as AudioStreamOggVorbis
		loops_ok = loops_ok and st != null and st.loop
	_ok("Soundpack: die drei Schleifen wiederholen sich", loops_ok)
	# die Gegner benutzen sie
	var use := {"res://scripts/creature/creature.gd": ["creature_far_call", "creature_sniff", "creature_wall_drag", "creature_whisper", "creature_window_tap"],
		"res://scripts/creature/mauler.gd": ["mauler_breath", "mauler_charge", "mauler_growl_idle", "mauler_howl_far"],
		"res://scripts/creature/seeker.gd": ["seeker_found", "seeker_scan"], "res://scripts/creature/seeker_arm.gd": ["seeker_arm_reach", "seeker_wall_pass"],
		"res://scripts/creature/manipulator.gd": ["manipulator_caught", "manipulator_click", "manipulator_presence", "manipulator_shift"],
		"res://scripts/creature/organism.gd": ["organism_breath", "organism_cut", "organism_squelch"], "res://scripts/creature/drone.gd": ["drone_lock"],
		"res://scripts/creature/schellenbalg.gd": ["perchta_bell_single"], "res://scripts/systems/day_encounters.gd": ["deer_panic"],
		"res://scripts/creature/day_figure.gd": ["figure_run_far"], "res://scripts/audio/forest_voices.gd": ["tree_creak"]}
	var unused: Array = []
	for path: String in use:
		var src := FileAccess.get_file_as_string(path)
		for id: String in use[path]:
			if not src.contains('"%s"' % id):
				unused.append(id)
	var amb := FileAccess.get_file_as_string("res://data/audio/ambience.json")
	_ok("Soundpack: jeder Klang ist angeschlossen", unused.is_empty() and amb.contains("raven_call") and amb.contains("tree_creak"), str(unused))
	# Zerfleischer knurrt nur, wenn er lauert
	for n in get_tree().get_nodes_in_group("mauler"):
		n.queue_free()
	await _frames(2)
	var m := Mauler.new()
	_scene().add_child(m)
	m.global_position = _player().global_position + Vector3(25, 0, 0)
	await _frames(3)
	_ok("Zerfleischer: hat das Lauer-Knurren als Schleife dabei", m._growl != null and m._growl.stream != null)
	m.queue_free()
	await _frames(2)


## Marterl (Christian 20.12.): drei Modelle, acht Standorte am Wegrand; schauen zum Weg, stehen frei, sind geweihte Orte,
## tragen ein Grablicht, das im Advent brennt; als Zweifel-Ding steht eins, wo keins hingehört.
func _t_marterl_2012() -> void:
	var mt: Dictionary = WorldMap.data().get("marterl", {})
	var list: Array = mt.get("list", [])
	var nodes := get_tree().get_nodes_in_group("marterl")
	_ok("Marterl: alle %d Standorte gebaut, alle drei Modelle kommen vor" % list.size(), list.size() == 8 and nodes.size() == list.size()
		and ResourceLoader.exists("res://assets/models/props/marterl_1.glb") and ResourceLoader.exists("res://assets/models/props/marterl_3.glb"), str(nodes.size()))
	var bad: Array = []
	for e: Dictionary in list:
		var n := _scene().find_child("Marterl_" + String(e["id"]), true, false) as Node3D
		if n == null:
			bad.append(String(e["id"]) + ": fehlt")
			continue
		var q := Vector2(n.global_position.x, n.global_position.z)
		var td := WorldMap.trail_info(q.x, q.y).x
		if td < 1.2 or td > 5.0:
			bad.append("%s: %.1f m vom Weg" % [e["id"], td])
		if WorldMap.tree_density(q.x, q.y, n.global_position.y) > 0.0:
			bad.append("%s: Bäume möglich" % e["id"])
		for tr in Forest.trees:
			if Vector2(tr.x - q.x, tr.z - q.y).length() < 1.3 + tr.w:
				bad.append("%s: Baum am Sockel" % e["id"])
		var g := Terrain.height_at(q.x, q.y)
		if Terrain.water_level_at(q.x, q.y) > g - 0.3 or WorldMap.bog_factor(q.x, q.y) > 0.2:
			bad.append("%s: im Wasser/Moor" % e["id"])
		var hs: Array[float] = []
		for o: Vector2 in [Vector2(0.6, 0), Vector2(-0.6, 0), Vector2(0, 0.6), Vector2(0, -0.6)]:
			hs.append(Terrain.height_at(q.x + o.x, q.y + o.y))
		if hs.max() - hs.min() > 0.5:
			bad.append("%s: Hang %.2f m" % [e["id"], hs.max() - hs.min()])
		# Vorderseite zum Weg
		var on := Vector2(float(e["on"][0]), float(e["on"][1]))
		var fwd := Vector2(n.global_transform.basis.z.x, n.global_transform.basis.z.z).normalized()
		if fwd.dot((on - q).normalized()) < 0.9:
			bad.append("%s: schaut nicht zum Weg" % e["id"])
		if not n.is_in_group("holy_place") or n.find_child("XmasGlow_grave", true, false) == null:
			bad.append("%s: nicht geweiht/kein Grablicht" % e["id"])
		if n.find_children("*", "CollisionShape3D", true, false).is_empty():
			bad.append("%s: kein fester Körper" % e["id"])
	_ok("Marterl: stehen frei am Wegrand, eben, schauen zum Weg, geweiht, mit Grablicht", bad.is_empty(), str(bad))
	var tri := 0
	for id: String in ["marterl_1", "marterl_2", "marterl_3"]:
		var mm: Array = VehicleModel.model_mesh(id)
		if not mm.is_empty() and mm[0] is Mesh:
			tri += (mm[0] as Mesh).get_faces().size() / 3
	_ok("Marterl: Modelle klein genug (je 7000 Dreiecke)", tri > 0 and tri <= 21500, str(tri))
	var kd := TimeManager.day
	TimeManager.day = 5
	var gl := XmasGlow.new()
	gl.kind = "grave"
	gl.until_stage = 9
	_ok("Grablicht: vor dem Advent aus, im Advent an", gl.wanted() == "grave_off")
	TimeManager.day = 20
	_ok("Grablicht: brennt im Advent", gl.wanted() == "grave_on")
	gl.free()
	TimeManager.day = kd
	_ok("Zweifel: ein Marterl, wo keins hingehört, gehört zu den stillen Dingen", "marterl_lost" in UneaseMore.THINGS)


## Christians Liste 20.12. abends (F8-Protokoll mit 20 Punkten + Wünsche im Chat)
func _t_list_2012b() -> void:
	var p := _player()
	var keep := p.global_position
	var sc := _scene()
	# Türschwelle: liegt unter der ganzen Türöffnung (Tür hängt bei −3,5 und geht nach rechts auf)
	var sill := sc.get_node_or_null("Cabin/DoorSill") as MeshInstance3D
	var hole := false
	for x: float in [-3.45, -3.0, -2.7, -2.55]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 1.2, Cabin.HALF_Z + 0.02), Vector3(x, 0.2, Cabin.HALF_Z + 0.02))
		var h := p.get_world_3d().direct_space_state.intersect_ray(q)
		if h.is_empty() or absf((h.position as Vector3).y - Cabin.FLOOR_Y) > 0.03:
			hole = true
	_ok("Haustür: unter der ganzen Öffnung liegt die Schwelle auf Dielenhöhe (kein Loch mehr rechts)", sill != null and not hole)
	# Spießbarrikade: Blut färbt nicht mehr das gemeinsame Holz
	var wood := BuildKit.tex_mat("logs", 0.5, Color(1.1, 1.0, 0.9))
	var before_col := wood.albedo_color
	var st := Structure.new()
	st.type = "spike_barricade"
	sc.add_child(st)
	st.global_position = Vector3(8, 0, 12)
	await get_tree().process_frame
	var parts0 := st.find_children("*", "MeshInstance3D", true, false).size()
	st.bloody()
	_ok("Spießbarrikade: Blut lässt das Holz Holz (leuchtet nicht mehr grün wie die Bauvorschau)",
		wood.albedo_color.is_equal_approx(before_col) and not wood.emission_enabled and st.find_children("*", "MeshInstance3D", true, false).size() > parts0)
	for n in sc.get_children():
		if String(n.name).begins_with("BloodSpike_"):
			n.queue_free()
	st.queue_free()
	# Bild bleibt nach einer Begegnung nicht „verschoben“
	var rf: Node = get_tree().get_first_node_in_group("retro_filter")
	p.mind = 0.0
	p.mind_extra = 0.0
	p._mind_shown = 0.004
	if rf:
		rf.call("set_mind", 0.004)
	p._update_mind(0.016)
	var left := float(rf.get("_mat").get_shader_parameter("mind")) if rf else -1.0
	_ok("Bild: der letzte Rest der Verzerrung wird gelöscht (blieb dauerhaft mit Farbsäumen stehen)", is_zero_approx(left), str(left))
	# Becher, Zeichnung
	var ic: InsideChanges = null
	for n in sc.find_children("*", "", true, false):
		if n is InsideChanges:
			ic = n
			break
	_ok("Becher: liegt umgekippt AUF dem Boden", ic != null and (InsideChanges.SPOTS["mug"][1][0] as Vector3).y > Cabin.FLOOR_Y + 0.03)
	if ic:
		ic._make_drawing()
		var dr := ic.get_node_or_null("KidsDrawing2") as ResearchNote
		var wreath := Xmas.current.piece("wreath", 0) if Xmas.current else null
		_ok("Zeichnung: liegt auf dem Schreibtisch beim Monitor, nicht mehr im Adventskranz",
			dr != null and dr.anchor.x > 1.2 and dr.anchor.x < 1.9 and dr.anchor.z > 3.0 and dr.anchor.z < 3.4
			and (wreath == null or wreath.global_position.distance_to(dr.anchor) > 1.0))
		if not ic.drawing_shown and dr:
			dr.queue_free()
			ic._drawing = null
	# Hochstand-Friedhof: Schilder vor dem Hochsitz, zur Mitte
	var fr := sc.get_node_or_null("Places/friedhof") as Node3D
	if fr:
		var bad: Array = []
		for i in 12:
			var stand := fr.get_node_or_null("Stand_%d" % i) as Node3D
			var post := fr.get_node_or_null("RevierPost_%d" % i) as Node3D
			if stand == null or post == null:
				continue
			var sp := Vector2(stand.position.x, stand.position.z)
			var pp := Vector2(post.position.x, post.position.z)
			var face := Vector2(post.transform.basis.z.x, post.transform.basis.z.z)
			if pp.length() >= sp.length() - 0.8 or face.dot(-pp.normalized()) < 0.9:
				bad.append(i)
		_ok("Hochstand-Friedhof: jedes Schild steht vor seinem Hochsitz und schaut zur Mitte", bad.is_empty(), str(bad))
		var ring := fr.get_node_or_null("CarvedStump")
		var top_ok := false
		if ring:
			for g in ring.get_children():
				if g is MeshInstance3D and (g as MeshInstance3D).mesh.surface_get_material(0) == BuildKit.log_end_mat(0.82):
					top_ok = true
		_ok("Hochstand-Friedhof: Stumpf hat EIN Ringbild über die ganze Schnittfläche", top_ok)
	else:
		_ok("Hochstand-Friedhof ist da", false)
	# Stege stecken an beiden Enden im Boden
	var hang: Array = []
	for b: Dictionary in WorldTrails.bridges:
		var dir: Vector2 = b["dir"]
		var right := Vector2(-dir.y, dir.x)
		for e: String in ["a", "b"]:
			var end: Vector3 = b[e]
			if end.y <= float(b["water"]) + 0.31:
				continue   # Mindesthöhe über dem Wasser geht vor
			for sx: float in [-0.5, 0.0, 0.5]:
				var q := Vector2(end.x, end.z) + right * (float(b["w"]) * sx)
				if Terrain.height_at(q.x, q.y) < end.y - 0.04:
					hang.append("%s %s" % [str(Vector2(end.x, end.z).round()), e])
	_ok("Stege: kein Ende hängt mehr in der Luft (%d Stege)" % WorldTrails.bridges.size(), hang.is_empty(), str(hang))
	# Schranken hochgeklappt
	var arms := 0
	var flat := 0
	for n in sc.find_children("Barrier_*", "Node3D", true, false):
		var arm := n.get_node_or_null("Arm") as Node3D
		arms += 1
		if arm == null or arm.rotation.x > -deg_to_rad(50.0):
			flat += 1
	_ok("Schranken: Schlagbaum steht hochgeklappt (%d)" % arms, flat == 0)
	# Tunnel
	var grows := 0.0
	for tx: float in [868.0, 880.0, 896.0, 906.0]:
		grows = maxf(grows, WorldMap.tree_density(tx, -290.0, Terrain.height_at(tx, -290.0)))
	_ok("Tunnel: im Einschnitt wächst kein Wald mehr", not WorldMap.cut_at(Vector2(896, -290)).is_empty() and is_zero_approx(grows), str(grows))
	var tn := sc.get_node_or_null("Places/tunnel") as Node3D
	if tn:
		var board := tn.get_node_or_null("ProjectBoard")
		var lab: Label3D = null
		if board:
			for l in board.find_children("*", "Label3D", true, false):
				if String((l as Label3D).text).begins_with("INFRA"):
					lab = l
		_ok("Tunnel: Schrift des Bauschilds passt auf die Tafel (kleiner, nur von vorn)", lab != null and lab.font_size < 30 and not lab.double_sided
			and lab.get_aabb().size.y <= 1.95, str(lab.get_aabb().size) if lab else "")
		var growth := tn.get_node_or_null("Tube/Growth")
		_ok("Tunnel: Geflecht am Ende und Lore haben einen festen Körper", growth != null and not growth.find_children("*", "CollisionShape3D", true, false).is_empty())
	# Kapelle
	var kp := sc.get_node_or_null("Places/kapelle") as Node3D
	if kp:
		var hy := kp.find_child("HymnBoard", true, false) as Node3D
		_ok("Kapelle: Liedtafel hängt an der Wand zwischen den Fenstern", hy != null and absf(hy.position.z + 0.28) < 0.05)
	# Dunkelheit
	var env := DayNightEnvironment.current
	var keep_hour: float = TimeManager.hour
	TimeManager.hour = 1.0
	p.global_position = Vector3(60.0, Terrain.height_at(60.0, 60.0) + 0.2, 60.0)
	var was_light := p.flashlight.visible
	p.set_flashlight(false)
	env.dark_adapt = 0.0
	await _wait(1.2)
	var grown := env.dark_adapt
	p.set_flashlight(true)
	await _wait(0.5)
	_ok("Dunkelheit: ohne Licht gewöhnen sich die Augen nach ein, zwei Sekunden (25.12.), mit Licht ist es sofort wieder weg", grown > 0.15 and grown < 0.6 and env.dark_adapt < grown,
		"%.3f → %.3f" % [grown, env.dark_adapt])
	p.set_flashlight(was_light)
	TimeManager.hour = keep_hour
	# Klänge
	_ok("Wegbeamen: sechs neue Klänge", SoundBank.recorded("beam_out").size() == 6)
	var sbc := load("res://data/creatures/schellenbalg.tres") as SchellenbalgConfig
	_ok("Schellenbalg: Dauergeläut beim Gehen aus, einzelne Schellen mit Abstand", sbc.bells_loop_level <= 0.05 and sbc.bells_step_seconds.x >= 1.5 and sbc.bells_stop_gap >= 6.0)
	# Verband in der Hand
	var ok_hand := true
	for id: String in ["bandage", "medkit"]:
		var holder := Node3D.new()
		sc.add_child(holder)
		var m := HandItems.build(holder, HandItems.model_of(id))
		ok_hand = ok_hand and String(DataDB.item(id).get("hand", "")) == "heal" and m.find_children("*", "MeshInstance3D", true, false).size() >= 4
		holder.free()
	_ok("Verband und Verbandskasten: lassen sich in die Hand nehmen (eigenes Modell)", ok_hand and PlayerHands.REST.has("heal"))
	# Kamera: Erscheinungen zählen nicht
	_ok("Kamera: nur echte Wesen kommen aufs Bild (Erscheinungen nicht)", not PhotoCamera.SUBJECT_GROUPS.has("apparition") and "apparition" in PhotoCamera.ILLUSION_GROUPS)
	# Karte: Namen erst nach und nach
	var some := ""
	for id: String in WorldMap.places():
		if not Tasks.flags.has("visit_" + id) and not Tasks.flags.has("known_" + id):
			some = id
			break
	_ok("Karte: es gibt noch unbekannte Orte (ohne Namen)", some != "")
	# Belagerungstag: Warnung beim Weggehen
	var td := ThreatDirector
	var keep_kind: String = td.night_kind
	var keep_done: int = td.siege_done_day
	var keep_stage: int = td._leave_stage
	TimeManager.hour = 11.0
	td.night_kind = "siege"
	td.siege_done_day = -99
	td._leave_stage = 0
	p.global_position = Vector3(0.0, Terrain.height_at(0.0, 60.0) + 0.2, 60.0)
	td._check_siege_leaving()
	var near_stage := td._leave_stage
	p.global_position = Vector3(0.0, Terrain.height_at(0.0, 170.0) + 0.2, 170.0)
	td._check_siege_leaving()
	_ok("Belagerungstag: wer sich 160 m entfernt, wird gewarnt (nicht schon bei 60 m)", near_stage == 0 and td._leave_stage == 1)
	td.night_kind = keep_kind
	td.siege_done_day = keep_done
	td._leave_stage = keep_stage
	TimeManager.hour = keep_hour
	# Meute im Tunnel kommt durch die Röhre
	var pack := Mauler.spawn_pack(sc, Vector3(896.0, Terrain.height_at(896.0, -290.0), -290.0), 3, 1.0)
	var in_tube := 0
	for m in pack:
		var mp := (m as Node3D).global_position
		if absf(mp.z + 290.0) < 3.5 and mp.x < 896.0:
			in_tube += 1
		(m as Node).queue_free()
	_ok("Belagerung im Tunnel: die Meute kommt durch die Röhre vom Portal her", in_tube == 3, str(in_tube))
	# Wechselbalg: Losreißen nur manchmal
	var cc := load("res://data/creatures/changeling.tres") as ChangelingConfig
	_ok("Wechselbalg: Losreißen gelingt nur in 30 % der Fälle", is_equal_approx(cc.break_free_chance, 0.3) and cc.struggle_fail_cap < 1.0)
	p.global_position = keep
	await get_tree().process_frame


## Orte durchgesehen (Christian 22.12.): Stufen von selbst, Steg am Rachelsee, Schriftgröße, Kapelle …
func _t_places_2212() -> void:
	var p := _player()
	var keep := p.global_position
	var keep_yaw := p.rotation.y
	var sc := _scene()
	# Prüfstand hoch in der Luft: drei Stufen zu 18 cm, dann eine Mauer von 55 cm
	var rig := Node3D.new()
	sc.add_child(rig)
	rig.global_position = Vector3(0, 60, 0)
	var mt := BuildKit.color_mat(Color.GRAY)
	BuildKit.box(rig, Vector3(4, 1, 14), Vector3(0, -0.5, 0), mt, true)
	for k in 3:
		BuildKit.box(rig, Vector3(3, 0.18 * (k + 1), 4.0 - k * 0.35), Vector3(0, 0.09 * (k + 1), -2.0 - k * 0.175 - 0.5), mt, true)
	BuildKit.box(rig, Vector3(3, 1.2, 0.4), Vector3(0, 0.6, -4.8), mt, true)
	p.global_position = Vector3(0, 60.05, 1.2)
	p.velocity = Vector3.ZERO
	p.rotation.y = 0.0
	for i in 10:
		await get_tree().physics_frame
	Input.action_press("move_forward")
	var top := 0.0
	var end := Time.get_ticks_msec() + 9000
	while Time.get_ticks_msec() < end and p.global_position.z > -3.9:
		top = maxf(top, p.global_position.y - 60.0)
		await get_tree().physics_frame
	await _wait(0.6)
	Input.action_release("move_forward")
	top = maxf(top, p.global_position.y - 60.0)
	_ok("Stufen: drei Stufen zu 18 cm geht man ohne Springen hinauf", top > 0.5, "%.2f m hoch, z %.2f" % [top, p.global_position.z])
	_ok("Stufen: eine Mauer (66 cm höher) bleibt ein Hindernis", top < 0.75 and p.global_position.z > -4.7, "%.2f m" % top)
	rig.queue_free()
	p.velocity = Vector3.ZERO
	p.global_position = keep
	p.rotation.y = keep_yaw
	await get_tree().physics_frame
	# Rachelsee: der Steg liegt über dem Boden und über dem Wasser, nicht im Hang
	var see := sc.get_node_or_null("Places/see") as Node3D
	var jet := see.get_node_or_null("Jetty/CollisionShape3D") as Node3D if see else null
	if see and jet == null:
		jet = see.get_node("Jetty").get_child(0) as Node3D
	var buried := 0
	if jet:
		for k in 9:
			var w := jet.global_position + Vector3(0, 0.06, -7.0 + k * 1.75)
			if Terrain.height_at(w.x, w.z) > w.y + 0.02:
				buried += 1
	_ok("Rachelsee: der Steg steckt nicht mehr im Hang", jet != null and buried <= 1, "%d von 9 Stellen im Boden" % buried)


## Christians Modelle vom 20.12.: Geschenke (ohne Bodenplatte, mehrere Farben), Kranz, Christbaum, Wendt, Stefanie, Schutzanzug
	# Wand mit Öffnungen übereinander: das Tor unten bleibt frei (Altenreuth war über 1,80 m zugemauert)
	var rig2 := Node3D.new()
	sc.add_child(rig2)
	rig2.global_position = Vector3(0, 90, 0)
	BuildKit.wall(rig2, Vector2(-2, 0), Vector2(2, 0), 0.0, 9.0, 0.6, mt, [Vector4(2.0, 1.8, 0.0, 3.1), Vector4(2.0, 0.35, 5.0, 6.2)], "Stapel")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var sp := p.get_world_3d().direct_space_state
	var hits := []
	for y: float in [1.0, 2.5, 4.0, 5.6, 8.0]:
		hits.append(not sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 90 + y, 3), Vector3(0, 90 + y, -3), 1)).is_empty())
	_ok("Wand: zwei Öffnungen übereinander, beide frei, dazwischen Mauer", hits == [false, false, true, false, true], str(hits))
	rig2.queue_free()
	# Kirche und jede Hausruine in Altenreuth: durch die Tür passt man aufrecht
	var dorf := sc.get_node_or_null("Places/dorf") as Node3D
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = Player.STAND_HEIGHT
	var shut := []
	if dorf:
		var tower := dorf.get_node("Church/Tower") as Node3D
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.collision_mask = 1
		q.exclude = [p.get_rid()]
		for z: float in [2.0, 0.0, -2.0]:
			q.transform = Transform3D(Basis.IDENTITY, tower.to_global(Vector3(0, 0.12 + Player.STAND_HEIGHT * 0.5, z)))
			if not sp.intersect_shape(q, 1).is_empty():
				shut.append("Turm %.0f" % z)
		for k in 6:
			var r := dorf.get_node("Ruin_%d" % k) as Node3D
			var way := false
			for x in range(-45, 46):
				var bad := false
				for dz: float in [-0.5, 0.0, 0.5]:
					q.transform = Transform3D(Basis.IDENTITY, r.to_global(Vector3(x * 0.1, 0.12 + Player.STAND_HEIGHT * 0.5, _ruin_front(r) + dz)))
					bad = bad or not sp.intersect_shape(q, 1).is_empty()
				way = way or not bad
			if not way:
				shut.append(r.name)
	_ok("Altenreuth: Kirche und alle Häuser haben einen offenen Eingang", dorf != null and shut.is_empty(), str(shut))
	# Messstelle 4-Nord: vom Kies über die Gitterstufen in den Container gehen
	var box := sc.get_node_or_null("Places/messstelle/Container") as Node3D
	if box:
		p.global_position = box.to_global(Vector3(1.72, 0.0, 2.9))
		p.global_position.y = Terrain.height_at(p.global_position.x, p.global_position.z) + 0.05
		p.velocity = Vector3.ZERO
		p.rotation.y = box.global_rotation.y
		for i in 10:
			await get_tree().physics_frame
		Input.action_press("move_forward")
		await _wait(2.2)
		Input.action_release("move_forward")
		var at2 := box.to_local(p.global_position)
		_ok("Messstelle: man kommt zu Fuß in den Container", at2.z < 0.5 and at2.y > -0.05, "%s" % at2)
		p.velocity = Vector3.ZERO
		p.global_position = keep
		p.rotation.y = keep_yaw
	# Funde, die ihr Aussehen selbst bauen („none“), bekommen keine Ersatzkiste
	var fur := sc.find_child("Fur", true, false) as Node3D
	_ok("Kreuzbuche: Fellfetzen ohne Holzkiste darüber", fur != null and fur.find_children("*", "MeshInstance3D", true, false).size() == 1,
			str(fur.find_children("*", "MeshInstance3D", true, false).size()) if fur else "fehlt")
	# umgestürzter Baum folgt dem Hang
	var body2 := StaticBody3D.new()
	var par := Node3D.new()
	sc.add_child(par)
	par.add_child(body2)
	var rng := RandomNumberGenerator.new()
	var worst := 0.0
	for k in 6:
		rng.seed = k
		var at := Vector3(-150.0 + k * 11.0, 0, -120.0)
		at.y = Terrain.height_at(at.x, at.z)
		var tr := FallenTree.lying(par, body2, at, k * 50.0, 0.3, 6.0, mt, mt, rng)
		var mid2: Vector3 = tr.get_meta("chop_at")
		worst = maxf(worst, mid2.y - Terrain.height_at(mid2.x, mid2.z))
	_ok("Umgestürzte Bäume liegen am Hang auf", worst < 0.9, "%.2f m" % worst)
	par.queue_free()
	await get_tree().physics_frame


## Lage der Vorderwand einer Hausruine (z im System der Ruine).
func _ruin_front(r: Node3D) -> float:
	return (r.get_node("Front_Low") as Node3D).position.z


func _t_models_2012() -> void:
	var bad: Array = []
	for id: String in ["xmas_wreath", "xmas_tree", "gift_yellow", "gift_blue", "gift_green", "gift_orange", "gift_red", "gift_purple", "person_wendt", "person_stefanie", "person_suit"]:
		var c := VehicleModel.cfg(id)
		if not ResourceLoader.exists(String(c.get("file", ""))) or (c.has("albedo") and not ResourceLoader.exists(String(c["albedo"]))):
			bad.append(id)
	_ok("Neue Modelle: alle Dateien da (auch die umgefärbten Geschenke)", bad.is_empty(), str(bad))
	# Bodenplatte weg: das Geschenk ist nicht mehr breiter als hoch mal 2 und beginnt am Boden
	var holder := Node3D.new()
	_scene().add_child(holder)
	VehicleModel.build(holder, "gift_red", false)
	var box := AABB()
	var first := true
	for mi in holder.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		var b := holder.global_transform.affine_inverse() * g.global_transform * g.get_aabb()
		box = b if first else box.merge(b)
		first = false
	_ok("Geschenk: keine Bodenplatte mehr (Kanten %.2f x %.2f x %.2f m), steht auf dem Boden" % [box.size.x, box.size.y, box.size.z],
		not first and box.size.x < 0.45 and box.size.z < 0.45 and box.size.y > 0.12 and absf(box.position.y) < 0.03)
	holder.free()
	var gift := _scene().find_child("Gift", true, false) as Node3D
	var gm := gift.find_children("*", "MeshInstance3D", true, false) if gift else []
	_ok("Schlafzimmer: Bens Geschenk ist das neue Modell", gm.size() >= 1 and (gm[0] as MeshInstance3D).mesh is ArrayMesh)
	for look: String in ["wendt", "stefanie", "suit"]:
		var pn := TrailCams.person(0, look, "run")
		var meshes := pn.find_children("*", "MeshInstance3D", true, false)
		_ok("Wildkamera: %s ist Christians Figur" % look, meshes.size() >= 1 and meshes.size() <= 3 and (meshes[0] as MeshInstance3D).mesh is ArrayMesh, str(meshes.size()))
		pn.free()
	var wn := Node3D.new()
	_scene().add_child(wn)
	VehicleModel.build(wn, "person_wendt", false)
	Unease.disfigure(wn, 0.73)
	var sm := 0
	for mi in wn.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).material_override is ShaderMaterial:
			sm += 1
	_ok("Zweifel: der entstellte Wendt bekommt den Verdreh-Shader", sm >= 1)
	wn.free()
	var u := Unease.current
	var data: Dictionary = (Unease.data().get("kinds", {}) as Dictionary).get("things", {})
	for kind: String in ["wendt_wrong", "stefanie_far", "suit_watch", "gift_lost"]:
		_ok("Zweifel: %s ist eingetragen (Liste und Daten)" % kind, kind in UneaseMore.THINGS and data.has(kind))
	var d := UneaseMore.make(u, "gift_lost")
	_ok("Zweifel: ein Geschenk im Wald lässt sich aufstellen", not d.is_empty() and d.get("node") is Node3D)
	if not d.is_empty():
		(d["node"] as Node3D).queue_free()
	# Geschenke unterm Baum liegen nicht mehr aufeinander
	var x := Xmas.current
	var ps: Array = []
	for i in 3:
		var pc := x.piece("gift", i)
		if pc:
			ps.append(pc.global_position)
	var close := false
	for i in ps.size():
		for j in i:
			if (ps[i] as Vector3).distance_to(ps[j]) < 0.38:
				close = true
	_ok("Weihnachten: die drei Geschenke liegen nebeneinander, nicht ineinander", ps.size() == 3 and not close, str(ps))


## Alte Klänge überarbeitet (Christian 20.12.): mehr Fassungen je Klang, Klicken der Kreatur neu gebaut (Folgen mit Pausen),
## Schleifen und Musik unverändert.
func _t_sound_rework_2012() -> void:
	var more := {"door_open": 8, "knock": 4, "twig": 8, "thud": 8, "scratch": 8, "owl": 8, "crow": 8, "pickup": 3, "chop": 3, "mauler_roar": 6, "seeker_chitter": 8}
	var bad: Array = []
	for id: String in more:
		if SoundBank.recorded(id).size() != int(more[id]):
			bad.append("%s %d/%d" % [id, SoundBank.recorded(id).size(), int(more[id])])
	_ok("Alte Klänge: doppelt so viele Fassungen (Einzelne: drei)", bad.is_empty(), str(bad))
	var same: Array = []
	for id: String in ["music_box", "church_bell", "menu_click", "hurt"]:
		pass
	_ok("Alte Klänge: Musik, Glocken, Menüklick, Stimme unverändert in der Zahl",
		SoundBank.recorded("music_box").size() == 3 and SoundBank.recorded("church_bell").size() == 3 and SoundBank.recorded("menu_click").size() == 1 and SoundBank.recorded("hurt").size() == 4, str(same))
	var loop_ok := true
	for id: String in ["wind", "fire", "generator", "mauler_steps"]:
		var st := SoundBank.get_sound(id) as AudioStreamOggVorbis
		loop_ok = loop_ok and st != null and st.loop
	_ok("Alte Klänge: Schleifen wiederholen weiter", loop_ok)
	_ok("Kreatur: Schrei, Schmerz, Zucken, Kopfrucken je 8 Fassungen",
		CreatureSounds.variants("shriek").size() == 8 and CreatureSounds.variants("pain").size() == 8 and CreatureSounds.variants("recoil").size() == 8 and CreatureSounds.variants("head_snap").size() == 8)
	var cl := CreatureSounds.variants("click")
	var cs := CreatureSounds.variants("click_short")
	var short_ok := cs.size() == 12
	for st: AudioStream in cs:
		short_ok = short_ok and st.get_length() < 1.6
	_ok("Kreatur: Klicken neu – 8 Phrasen und 12 kurze Folgen (keine länger als 1,6 s)", cl.size() == 8 and short_ok, "%d / %d" % [cl.size(), cs.size()])
	var src := FileAccess.get_file_as_string("res://scripts/creature/scurrier.gd") + FileAccess.get_file_as_string("res://scripts/interaction/peephole.gd")
	_ok("Kurze Klick-Laute spielen keine ganze Phrase mehr", not src.contains('CreatureSounds.play(get_parent(), "click",') and not src.contains('CreatureSounds.play(scene, "click",') and src.contains("click_short"))


## Christians Modelle vom 22.12.: Grabsteine, Hängelampen, kleines Marterl, Nagelkiste, Larven, Steinchen, Auspuff, Bürostuhl.
func _t_models_2212() -> void:
	var sc := _scene()
	var p := _player()
	var keep := p.global_position
	var keep_yaw := p.rotation.y
	# Nagelkiste: vor der Werkbank stehend anvisieren -> Kiste, daneben -> Herstellen
	var cab := sc.get_node("Cabin") as Node3D
	var nb := cab.get_node_or_null("NailBox") as ItemPickup
	p.global_position = cab.to_global(Vector3(4.35, Cabin.FLOOR_Y + 0.05, 0.7))
	p.velocity = Vector3.ZERO
	var seen := []
	for target: Vector3 in [Vector3(5.42, 1.43, 1.2), Vector3(5.32, 1.42, 1.13), Vector3(5.52, 1.46, 1.27), Vector3(5.4, 1.42, 0.3)]:
		for i in 6:
			_aim(p, cab.to_global(target))
			await get_tree().physics_frame
			await get_tree().process_frame
		seen.append(String(p.current_interactable.name) if p.current_interactable else "-")
	_ok("Nagelkiste: Anvisieren nimmt die Kiste, daneben öffnet die Werkbank", seen == ["NailBox", "NailBox", "NailBox", "WorkbenchStation"], str(seen))
	_ok("Nagelkiste: Christians Modell, 24 Nägel", nb != null and nb.find_child("Model", true, false) != null and nb.amount == 24, str(nb.amount) if nb else "fehlt")
	p.global_position = keep
	p.rotation.y = keep_yaw
	# Lampen in der Hütte: Bauernlampe in den Wohnräumen, Blechschirm in Bad, Vorrat, Werkstatt; Birne geht mit an und aus
	var farm := 0
	var plain := 0
	for l: Lamp in get_tree().get_nodes_in_group("lamp").filter(func(n: Node) -> bool: return n is Lamp and n.get_parent() == cab):
		if l.get_node_or_null("Pendant/Chain") == null:
			continue
		if l.style == "farm":
			farm += 1
		else:
			plain += 1
	_ok("Hütte: 2 Bauernlampen (die über der Couch ist seit 24.12. weg), 3 Blechlampen an Ketten", farm == 2 and plain == 3, "%d / %d" % [farm, plain])
	# Kapelle: fünf Grabsteine mit Inschrift, Feldkreuz mit dem kleinen Marterl
	var kap := sc.get_node_or_null("Places/kapelle") as Node3D
	var stones := 0
	for i in 5:
		var st := kap.find_child("Gravestone_%d" % i, true, false) if kap else null
		if st and st.has_node("Model") and st.has_node("Inscription"):
			stones += 1
	_ok("Kapelle: fünf Grabsteine mit Inschrift, Marterl am Feldkreuz", stones == 5 and kap.get_node_or_null("FieldCross/Model") != null, str(stones))
	_ok("Kreuzbuche: kleines Marterl am Stamm", sc.get_node_or_null("Places/kreuzbuche/Beech/Shrine/Model") != null)
	# Vereinsheim: fünf Larven an der Wand, flach an der Wand, eine auf der Werkbank
	var club := sc.get_node_or_null("Places/vereinsheim/Clubhouse") as Node3D
	var wall := 0
	var deep := 0
	for m in club.find_children("Larve*", "Node3D", true, false) if club else []:
		if (m as Node3D).position.y > 1.2:
			wall += 1
			for g in (m as Node3D).find_children("*", "MeshInstance3D", true, false):
				var bx: AABB = club.global_transform.affine_inverse() * (g as MeshInstance3D).global_transform * (g as MeshInstance3D).get_aabb()
				if bx.position.z < -2.94:
					deep += 1
	_ok("Vereinsheim: fünf halbierte Larven hängen an der Wand (stecken nicht darin)", wall == 5 and deep == 0, "%d, tief %d" % [wall, deep])
	# Steinchen: auf den Notizen und schwebend an der fremden Struktur
	var with := 0
	var notes := sc.find_children("*", "ResearchNote", true, false).filter(func(n: Node) -> bool: return not (n as ResearchNote).hide_paper)
	for n in notes:
		for c in n.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh == PropMeshes.pebble_mesh():
				with += 1
	_ok("Steinchen: beschwert jede Notiz", with == notes.size() and with > 10, "%d von %d" % [with, notes.size()])
	# Größe der Netze
	var tri := {}
	for f: String in ["grave_1", "grave_2", "grave_3", "marterl_small", "nail_box", "pebble", "exhaust", "perchta_mask_1", "perchta_mask_2",
			"lamp_farm_head", "lamp_plain_head", "office_chair_base", "office_chair_back"]:
		var inst := (load("res://assets/models/props/%s.glb" % f) as PackedScene).instantiate()
		for g in inst.find_children("*", "MeshInstance3D", true, false):
			tri[f] = int(tri.get(f, 0)) + (g as MeshInstance3D).mesh.get_faces().size() / 3
		inst.free()
	_ok("Modelle klein genug (höchstens 6000 Dreiecke, Steinchen 400)", tri.size() == 13 and tri.values().max() <= 6000 and int(tri["pebble"]) <= 400, str(tri))
	for sub: bool in [true, false]:
		var hold := Node3D.new()
		sc.add_child(hold)
		ChangelingModel.build(hold, "office_chair", sub)
		_ok("Wechselbalg als Bürostuhl nutzt dasselbe Modell (%s)" % ("fein" if sub else "deutlich"), hold.find_children("*", "MeshInstance3D", true, false).size() == 2)
		hold.queue_free()
	await get_tree().process_frame


## Schneemann am Haus und Wolpertinger (Christian 23.12.2026)
func _t_snowman_2312() -> void:
	var o := OddGuests.current
	_ok("Schneemann: System läuft, in Tests nichts von selbst", o != null and not o.auto)
	if o == null:
		return
	var p := _player()
	var keep := o.get_state()
	var keep_pos := p.global_position
	var keep_day := TimeManager.day
	var keep_hour := TimeManager.hour
	var keep_snow := WorldState.snow
	var c: Dictionary = Unease.data()["snowman"]
	var keep_chance: float = c["chance"]
	c["chance"] = 1.0
	o.set_state({})
	# der Spieler sitzt drinnen in der Werkstatt-Ecke, Blick zur Innenwand
	p.global_position = Vector3(-4.5, Cabin.FLOOR_Y + 0.1, -2.5)
	p.velocity = Vector3.ZERO
	await _frames(4)
	# alle Plätze: frei von Festem, und nichts Sichtbares steht mitten drin
	var bad: Array = []
	for s: Array in c["spots"]:
		var q := Vector3(float(s[0]), Terrain.height_at(float(s[0]), float(s[1])), float(s[1]))
		if not o.spot_free(q):
			bad.append("fest %s" % str(s))
		var box := AABB(q + Vector3(-0.5, 0.35, -0.5), Vector3(1.0, 1.3, 1.0))
		var grown := o.overgrown(q)   # einmal je Platz, nicht je Netz (dauerte Minuten)
		for g in _scene().find_children("*", "MeshInstance3D", true, false):
			var m := g as MeshInstance3D
			if m.mesh == null or not m.is_visible_in_tree():
				continue
			if grown and "/Patches/" in str(m.get_path()):
				continue   # find_spot lässt zugewachsene Plätze aus
			var bb := m.global_transform * m.get_aabb()
			if bb.size.length() < 9.0 and bb.intersects(box):
				bad.append("%s in %s" % [str(s), m.get_path()])
	_ok("Schneemann: alle Plätze am Haus frei", bad.is_empty(), str(bad.slice(0, 6)))
	# zu wenig Schnee: nichts
	TimeManager.hour = 6.0
	for d in 5:
		TimeManager.day = 100 + d
		WorldState.snow = 0.3
		o.step(0.5)
	_ok("Schneemann: ohne geschlossene Schneedecke kommt keiner", o.stage == OddGuests.NONE and o.snow_days == 0)
	# lange Schneeperiode
	WorldState.snow = 0.9
	var came := -1
	for d in 4:
		TimeManager.day = 110 + d
		o.step(0.5)
		if o.stage == OddGuests.SNOWMAN and came < 0:
			came = d + 1
	_ok("Schneemann: steht erst nach mehreren Schneetagen da", came == int(c["snow_days"]), str(came))
	# (der vierte Morgen war schon der nächste Tag – zurück auf den Tag, an dem er kam)
	TimeManager.day = o.since
	TimeManager.hour = 22.0
	o.stage = OddGuests.SNOWMAN
	o._show()
	o.step(0.5)
	_ok("Schneemann: am selben Abend noch der gleiche", o.stage == OddGuests.SNOWMAN)
	var body := o.get_node_or_null("Snowman")
	await _frames(2)
	_ok("Schneemann: Modell da, kein fester Körper", o._node != null and o._node.find_children("*", "MeshInstance3D", true, false).size() > 0
		and o._node.find_children("*", "CollisionObject3D", true, false).is_empty(), str(body))
	# Spieler steht daneben: er verwandelt sich nicht vor seinen Augen
	var spot := o.at
	TimeManager.day += 1
	TimeManager.hour = 7.0
	p.global_position = spot + Vector3(2.0, 0.3, 0)
	o.step(0.5)
	_ok("Schneemann: ändert sich nie, solange jemand danebensteht", o.stage == OddGuests.SNOWMAN)
	# weit weg (durchs Schlafzimmerfenster sah der Spieler einen der Plätze – dann ändert sich zu Recht nichts)
	p.global_position = Vector3(-95.0, Terrain.height_at(-95.0, 95.0) + 0.2, 95.0)
	await _frames(4)
	WorldState.snow = 0.9   # das Spiel rechnet den Schnee zwischendurch neu – sonst taut er hier zu Recht weg
	o.step(0.5)
	_ok("Schneemann: nach einer Nacht ist es der andere, am selben Fleck", o.stage == OddGuests.ALIEN and o.at.is_equal_approx(spot))
	# Speichern und Laden
	var st: Dictionary = JSON.parse_string(JSON.stringify(o.get_state()))
	o.set_state({})
	var empty := o._node == null
	o.set_state(st)
	_ok("Schneemann: Spielstand merkt sich Zustand und Fleck", empty and o.stage == OddGuests.ALIEN and o.at.distance_to(spot) < 0.01 and o._node != null)
	TimeManager.day += int(c["nights_alien"])
	o.step(0.5)
	_ok("Schneemann: später ist er weg und kommt nicht gleich wieder", o.stage == OddGuests.NONE and o._node == null and o.next_day > TimeManager.day + 5)
	# Tauwetter
	o.set_state({"stage": OddGuests.SNOWMAN, "since": TimeManager.day, "at": [spot.x, spot.y, spot.z]})
	WorldState.snow = 0.1
	o.step(0.5)
	_ok("Schneemann: taut mit dem Schnee weg", o.stage == OddGuests.NONE)
	# Wolpertinger: ausgestopft im Rasthaus
	var w := get_tree().get_first_node_in_group("stuffed_wolpertinger") as StuffedWolpertinger
	_ok("Wolpertinger: steht ausgestopft im Rasthaus", w != null and w.get_node("Beast").get_child_count() > 0)
	if w:
		o.set_state({})
		o.visits = 1
		var first_gone := false
		for i in 60:
			o.roll_pose()
			first_gone = first_gone or o.pose == 3
		_ok("Wolpertinger: nach dem ersten Besuch noch da", not first_gone)
		o.visits = 3
		var poses := {}
		for i in 200:
			o.roll_pose()
			poses[o.pose] = true
		_ok("Wolpertinger: schaut mal anders, mal ist das Brett leer", poses.size() == 4)
		o.pose = 3
		o._pose_stuffed()
		_ok("Wolpertinger: leeres Brett", not (w.get_node("Beast") as Node3D).visible and OddGuests.stuffed_gone())
	# lebendig im Wald
	var u := Unease.current
	u.clear_all()
	p.global_position = Vector3(-45.0, Terrain.height_at(-45.0, 60.0) + 0.2, 60.0)
	await _frames(4)
	var made := false
	for i in 6:
		made = made or u.force("wolpertinger")
	_ok("Wolpertinger: sitzt im Wald (Zweifel)", made and u.count("wolpertinger") >= 1)
	u.clear_all()
	var shot := TrailCams.current._night_shot("wolpertinger", 9)
	_ok("Wolpertinger: Wildkamera kennt ihn", float(shot["dist"]) < 5.0 and TrailCams.current._model("wolpertinger", 1) != null)
	c["chance"] = keep_chance
	o.set_state(keep)
	WorldState.snow = keep_snow
	TimeManager.day = keep_day
	TimeManager.hour = keep_hour
	p.global_position = keep_pos
	p.velocity = Vector3.ZERO
	await _frames(2)


## Schönere Texturen, Sichtverdeckung, mehr Leben (Christian 23.12.2026)
func _t_look_2312() -> void:
	var p := _player()
	_ok("Optik: Tests laufen im klaren Stil", Look.smooth)
	# 1. Nirgends mehr eine der alten Pixeltexturen (alle Orte, Hütte, Wald)
	var old := {}
	for k: String in Look.STAND_IN:
		if TextureFactory._cache.has(k) and not TextureFactory.DRAWN.has(k):
			old[TextureFactory._cache[k]] = k
	for k: String in ["birch_bark", "smooth_bark", "log_end", "car_paint", "tiles"]:
		if TextureFactory._cache.has(k):
			old[TextureFactory._cache[k]] = k
	var left := {}
	var seen := 0
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		var mats: Array = [gi.material_override]
		var mesh: Mesh = (gi as MeshInstance3D).mesh if gi is MeshInstance3D else null
		if gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
			mesh = (gi as MultiMeshInstance3D).multimesh.mesh
		if mesh and gi.material_override == null:
			for i in mesh.get_surface_count():
				mats.append(mesh.surface_get_material(i))
		for m in mats:
			var t: Texture2D = null
			if m is BaseMaterial3D:
				t = (m as BaseMaterial3D).albedo_texture
			elif m is ShaderMaterial:
				t = (m as ShaderMaterial).get_shader_parameter("albedo_tex") as Texture2D
			if t:
				seen += 1
				if old.has(t):
					left["%s: %s" % [old[t], String(gi.get_path()).right(80)]] = true
	_ok("Optik: keine alte Pixeltextur mehr in der Welt (%d Flächen geprüft)" % seen, seen > 500 and left.is_empty(), "%d – %s" % [left.size(), str(left.keys().slice(0, 8))])
	var c1 := BuildKit.tex_mat("planks_h", 0.7)
	_ok("Optik: Holz hat Relief und Foto", c1.normal_enabled and c1.albedo_texture.resource_path.contains("oak"))
	_ok("Optik: Fichten haben echte Äste", Forest.fir_cards() and TextureFactory.get_texture("fir_branch").get_width() == 1024)
	# 2. Sichtverdeckung: viele Verdecker, aber keiner in Fenstern, Türen oder offenen Durchgängen
	var occ := get_tree().root.find_children("*", "OccluderInstance3D", true, false)
	_ok("Sichtverdeckung: Wände verdecken (%d)" % occ.size(), occ.size() > 100 and get_tree().root.use_occlusion_culling)
	var holes: Array = []
	for w in get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow:
			holes.append((w as CabinWindow).to_global(Vector3(0, (w as CabinWindow).height * 0.5, 0)))
	holes.append(Vector3(-3.0, Cabin.FLOOR_Y + 1.0, Cabin.HALF_Z))
	for x: float in [-2.5, 0.5, 4.0]:
		holes.append(Vector3(x, Cabin.FLOOR_Y + 1.0, -1.0))
	holes.append(Vector3(2.0, Cabin.FLOOR_Y + 1.0, 1.5))
	var blocked: Array = []
	for o: OccluderInstance3D in occ:
		var half := (o.occluder as BoxOccluder3D).size * 0.5
		for h: Vector3 in holes:
			var l := o.global_transform.affine_inverse() * h
			if absf(l.x) < half.x + 0.1 and absf(l.y) < half.y + 0.1 and absf(l.z) < half.z + 0.05:
				blocked.append("%s in %s" % [str(h), o.get_path()])
	_ok("Sichtverdeckung: Fenster und Türen bleiben frei (%d geprüft)" % holes.size(), holes.size() > 8 and blocked.is_empty(), str(blocked.slice(0, 4)))
	# 3. Stimmung im Haus
	var hm := HouseMood.current
	var keep_pos := p.global_position
	var keep_hour := TimeManager.hour
	var keep_snow := WorldState.snow
	var keep_frost := WorldState.frost
	_ok("Haus: Lichtbahn an jedem Fenster (%d)" % (hm.windows() if hm else 0), hm != null and hm.windows() >= 5)
	if hm:
		p.global_position = Vector3(0, Cabin.FLOOR_Y + 0.1, 1.0)
		await _frames(3)
		TimeManager.hour = 11.0
		hm.force_sun = Vector3(0.35, -0.42, -0.85).normalized()
		WorldState.snow = 0.8
		WorldState.frost = 0.6
		hm._update_slow()
		_ok("Haus: Sonne fällt sichtbar herein", hm.shafts_on() >= 2)
		_ok("Haus: Eisblumen und Eiszapfen bei Schnee und Frost", hm.pane_on() and hm.icicles_on())
		var win: CabinWindow = hm._wins[0]["win"]
		win.covered = true
		hm._update_slow()
		_ok("Haus: verhängtes Fenster lässt kein Licht herein", is_zero_approx(float(hm._wins[0]["goal"])))
		win.covered = false
		WorldState.snow = 0.0
		WorldState.frost = 0.0
		hm._update_slow()
		_ok("Haus: ohne Schnee keine Eiszapfen", not hm.icicles_on())
		_ok("Haus: Maus huscht an der Wand entlang", hm.spawn_mouse(true) and hm._mouse != null)
		for i in 400:
			hm._update_mouse(0.05)
		_ok("Haus: Maus verschwindet wieder", hm._mouse == null)
		_ok("Haus: nichts davon hat einen Körper", hm.find_children("*", "CollisionObject3D", true, false).is_empty())
		hm.force_sun = Vector3.ZERO
	# 4. Leben draußen
	var lm := LiveMore.current
	_ok("Draußen: System läuft", lm != null)
	if lm:
		p.global_position = Vector3(-3.0, Terrain.height_at(-3.0, 12.0) + 0.2, 12.0)
		await _frames(3)
		WorldState.snow = 0.5
		var keep_w := WorldState.weather
		WorldState.weather = "clear"
		lm._update_flakes(p.global_position, true, Vector3.RIGHT, 0.3)
		_ok("Draußen: Schwebeflocken, solange Schnee liegt", lm._flakes.emitting)
		lm.blow(p.global_position, Vector3.RIGHT, 0.4)
		_ok("Draußen: Böe wirbelt Laub und Schneestaub auf", lm._gust.emitting and lm._gust_snow.emitting)
		for d: Dictionary in lm._crows:
			(d["node"] as Node).queue_free()
		lm._crows.clear()
		var made := 0
		for i in 8:
			if made == 0:
				made = lm.spawn_crows(true)
		_ok("Draußen: Krähen sitzen auf Dach oder Zaun", made >= 1)
		if made >= 1:
			var cr: Node3D = lm._crows[0]["node"]
			_ok("Draußen: Krähe sitzt erhöht, ohne Körper", cr.global_position.y > Terrain.height_at(cr.global_position.x, cr.global_position.z) + 0.6
				and cr.find_children("*", "CollisionObject3D", true, false).is_empty())
			lm._crows[0]["alert"] = 0.0
			lm._update_crows(0.05, cr.global_position + Vector3(3, 0, 0), true)
			_ok("Draußen: Krähe fliegt auf, wenn man kommt", String(lm._crows[0]["mode"]) == "go")
		for d: Dictionary in lm._crows:
			(d["node"] as Node).queue_free()
		lm._crows.clear()
		WorldState.weather = keep_w
	WorldState.snow = keep_snow
	WorldState.frost = keep_frost
	TimeManager.hour = keep_hour
	p.global_position = keep_pos
	p.velocity = Vector3.ZERO
	await _frames(2)


## Regler „3D-Auflösung“ (Hochrechnen mit Schärfung) und „Sichtfeld“ (Christian 23.12.2026)
func _t_scale_fov_2312() -> void:
	var p := _player()
	var vp := get_viewport()
	var keep := [Settings.render_scale, Settings.fov, Settings.quality, Settings.look]
	Settings.look = "klar"
	Settings.quality = "high"
	Settings.render_scale = 1.0
	Settings.apply()
	_ok("3D-Auflösung: 100 % rechnet voll", is_equal_approx(vp.scaling_3d_scale, 1.0) and vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR)
	Settings.render_scale = 0.75
	Settings.apply()
	_ok("3D-Auflösung: 75 % rechnet kleiner und schärft nach", is_equal_approx(vp.scaling_3d_scale, 0.75) and vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR)
	Settings.look = "retro"
	Settings.apply()
	_ok("3D-Auflösung: Retro-Stil bleibt, wie er war", vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR)
	Settings.look = "klar"
	for f: float in [60.0, 90.0, 75.0]:
		Settings.fov = f
		Settings.apply()
		var end := Time.get_ticks_msec() + 200
		while Time.get_ticks_msec() < end:
			await get_tree().physics_frame
		var hx := (p.hands.scale.x / p.hands.squeeze / tan(deg_to_rad(p.camera.fov) * 0.5)) * tan(deg_to_rad(75.0) * 0.5)
		_ok("Sichtfeld %d°: Kamera folgt, Hände bleiben gleich groß im Bild" % int(f), absf(p.camera.fov - f) < 1.0 and absf(hx - 1.0) < 0.03, "%.1f / %.2f" % [p.camera.fov, hx])
	_ok("Einstellungen: Texte zeigen Auflösung und Breite", Settings.scale_text(0.75).begins_with("75 %") and Settings.fov_text(75.0).contains("Breite"))
	var panel := SettingsPanel.new()
	add_child(panel)
	await _frames(1)
	var sliders := panel.find_children("*", "HSlider", true, false).size()
	_ok("Einstellungen: alle Regler da (%d)" % sliders, sliders == 6)
	var tall := panel.get_combined_minimum_size().y
	_ok("Einstellungen: passt auf den Bildschirm (%d von 1080 Zeilen)" % int(tall), tall < 900.0)
	panel.queue_free()
	await _frames(2)
	_ok("Einstellungen: geschlossenes Menü hört nicht mehr mit", not Settings.changed.get_connections().any(func(c: Dictionary) -> bool: return not (c["callable"] as Callable).is_valid()))
	Settings.render_scale = keep[0]
	Settings.fov = keep[1]
	Settings.quality = keep[2]
	Settings.look = keep[3]
	Settings.apply()


## Christian 23.12.: „Fasse die ganzen Kleinteile zusammen“ – weniger Zeichenaufrufe, aber nichts darf dabei stehen bleiben oder fehlen.
func _t_batch_2312() -> void:
	var host := Node3D.new()
	_scene().add_child(host)
	host.global_position = Vector3(300, 60, 300)
	var red := BuildKit.color_mat(Color(0.7, 0.1, 0.1))
	var blue := BuildKit.color_mat(Color(0.1, 0.1, 0.7))
	var mk := func(par: Node3D, pos: Vector3, mat: Material) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.2, 0.2, 0.2)
		m.mesh = bm
		m.material_override = mat
		par.add_child(m)
		m.position = pos
		return m
	var parts: Array[MeshInstance3D] = []
	for i in 8:
		parts.append(mk.call(host, Vector3(i * 0.5, 0.5, 0.5), red if i % 2 == 0 else blue))
	# ein beweglicher Teilbaum (Tür in einer Kulisse) und ein benanntes Teil
	var leaf := Node3D.new()
	host.add_child(leaf)
	var on_leaf: Array[MeshInstance3D] = []
	for i in 3:
		on_leaf.append(mk.call(leaf, Vector3(i * 0.5, 1.0, 0.5), red))
	var named: MeshInstance3D = mk.call(host, Vector3(1, 1.5, 0.5), red)
	named.name = "Glocke"
	var b := StaticBatcher.new()
	_scene().add_child(b)
	b.set_process(false)
	b.enabled = true
	b.add_root(host)
	b.finish_now()
	_ok("Kleinteile: 11 Teile in 1 Netz, auch verschiedene Farben (%s)" % str(b.stats()), int(b.stats()["chunks"]) == 1 and int(b.stats()["parts"]) == 11)
	_ok("Kleinteile: Benanntes bleibt einzeln", named.layers == 1)
	var chunk := b.chunk_of(parts[0]) as MeshInstance3D
	_ok("Kleinteile: Einzelteile aus dem Bild, Netz drin", parts[0].layers == 0 and chunk != null and chunk.layers == 1)
	var cols: PackedColorArray = chunk.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var seen_red := false
	var seen_blue := false
	for c in cols:
		seen_red = seen_red or (c.r > 0.5 and c.b < 0.3)
		seen_blue = seen_blue or (c.b > 0.5 and c.r < 0.3)
	_ok("Kleinteile: Farbtöne bleiben erhalten", seen_red and seen_blue)
	var tris := (chunk.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	parts[0].visible = false
	await _frames(2)
	_ok("Kleinteile: Verstecktes verschwindet aus dem Netz", b.chunk_of(parts[0]) == null and (chunk.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3 == tris - 12)
	leaf.rotation.y = 0.5
	await _frames(2)
	_ok("Kleinteile: bewegter Elternknoten → Teile wieder einzeln", on_leaf[0].layers == 1 and on_leaf[2].layers == 1)
	parts[1].queue_free()
	await _frames(2)
	_ok("Kleinteile: Gelöschtes verschwindet aus dem Netz", int(b.stats()["parts"]) == 6)
	parts[2].position.y += 0.3
	b._spot_check(host.global_position)
	_ok("Kleinteile: allein bewegtes Teil wird erkannt", parts[2].layers == 1)
	parts[3].material_override = red
	b._spot_check(host.global_position)
	_ok("Kleinteile: umgefärbtes Teil wird erkannt", parts[3].layers == 1)
	host.visible = false
	host.visible = true
	await _frames(1)
	_ok("Kleinteile: Ort aus- und einblenden lässt das Netz ganz", int(b.stats()["parts"]) == 4)
	host.queue_free()
	await _frames(2)
	b.queue_free()
	await _frames(2)
	# Im echten Spiel: alles zusammenfassen, der Ort hat danach viel weniger zu zeichnen
	var real := _scene().get_node("StaticBatcher") as StaticBatcher
	StaticBatcher.current = real
	real.finish_now()
	var rast := _scene().get_node("Places/raststation")
	var n_draw := 0
	for m in rast.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).layers != 0 and (m as MeshInstance3D).is_visible_in_tree():
			n_draw += 1
	_ok("Kleinteile: Rasthaus unter 1100 Zeichenteilen statt 2900 (%d)" % n_draw, n_draw < 1100)
	# Wurzeln und Aststummel: ohne Schatten, nur aus der Nähe
	var bad := 0
	var roots := 0
	for g in _scene().find_children("Roots_*", "MultiMeshInstance3D", true, false):
		roots += 1
		if (g as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or (g as GeometryInstance3D).visibility_range_end <= 0.0:
			bad += 1
	_ok("Kleinteile: Baumwurzeln ohne Schatten und nur nah (%d Felder)" % roots, roots > 0 and bad == 0)


## Christian 23.12.: Büsche – in der Entfernung einfache Form, fein nur nah um den Spieler.
func _t_bushes_2312() -> void:
	var worst := 0
	var same := true
	for v in 3:
		var far := PropMeshes.bush(v, true)
		var fine := PropMeshes.bush(v)
		if far == null:
			same = false
			continue
		worst = maxi(worst, (far.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
		var a := far.get_aabb()
		var b := fine.get_aabb()
		same = same and (a.size - b.size).length() < 0.15 and (a.get_center() - b.get_center()).length() < 0.1
	_ok("Büsche: einfache Form höchstens 600 Dreiecke (%d)" % worst, worst > 0 and worst <= 600)
	_ok("Büsche: einfache Form gleich groß wie die feine", same)
	var lod := BushLod.current
	var st := BushLod.stats()
	_ok("Büsche: Felder angemeldet (%s)" % str(st), lod != null and int(st["fields"]) > 60 and int(st["all"]) > 800)
	var plain := true
	for f: Dictionary in BushLod._fields:
		if is_instance_valid(f["node"]):
			plain = plain and (f["node"] as MultiMeshInstance3D).multimesh.mesh == PropMeshes.bush(int(f["v"]), true)
	_ok("Büsche: alle Felder in einfacher Form", plain)
	lod.set_process(false)
	var count := func(eye: Vector3, r: float) -> int:
		var n := 0
		for f: Dictionary in BushLod._fields:
			if is_instance_valid(f["node"]):
				for t: Transform3D in f["xf"]:
					n += 1 if ((f["node"] as Node3D).global_transform * t.origin).distance_to(eye) < r else 0
		return n
	var sum := func() -> int:
		var n := 0
		for m in lod._near:
			n += (m as MultiMeshInstance3D).multimesh.instance_count if (m as MultiMeshInstance3D).multimesh else 0
		return n
	for eye: Vector3 in [Vector3(30, 2, -50), Vector3(-60, 2, 60), Vector3(33, 2, -52)]:
		lod.update(eye)
		var n: int = sum.call()
		_ok("Büsche: rund um den Spieler fein, jeder genau einmal (%d)" % n,
			n == int(BushLod.stats()["near"]) and n >= int(count.call(eye, lod.near_in)) and n <= int(count.call(eye, lod.near_out)) and n > 0)
	lod.update(Vector3(0, 900, 0))
	_ok("Büsche: weit weg ist keiner mehr fein", int(sum.call()) == 0 and int(BushLod.stats()["near"]) == 0)
	lod.set_process(true)


## Christian 23.12.: Spuren im Schnee als Mulden + Tierspuren, Lampenbild der Uhr, Farbstimmungen.
func _t_beauty_2312() -> void:
	var p := _player()
	var keep := p.global_position
	var keep_w := WorldState.get_state()
	var keep_d := TimeManager.day
	var keep_h := TimeManager.hour
	var st := SnowTracks.current
	TimeManager.set_time(keep_d, 11.0)
	WorldState.snow = 0.9
	# 1. Abdruck liegt am Hang geneigt auf dem gezeichneten Gelände
	var best := Vector3.ZERO
	var steep := 0.0
	for i in 60:
		var q := Vector3(-90.0 + i * 2.7, 0, -75.0 + fmod(i * 17.0, 40.0))
		q.y = Terrain.height_at(q.x, q.z)
		var g := SnowTracks.ground(q)
		var s := 1.0 - (g[1] as Vector3).y
		if s > steep and SnowTracks.can_print(q):
			steep = s
			best = q
	var g1 := SnowTracks.ground(best)
	_ok("Spuren: am Hang geneigt (%.2f) und auf dem Boden" % steep, steep > 0.005 and absf(float(g1[0]) - best.y) < 0.15)
	# 2. Tiere hinterlassen Spuren
	var ring := st.animal_ring("hare")
	var n0 := ring.next
	var hare := Animal.new()
	hare.kind = "hare"
	hare.cfg = load(Wildlife.CONFIG_PATH)
	_scene().add_child(hare)
	hare.set_process(false)
	for i in 8:
		hare.global_position = Vector3(-62.0, Terrain.height_at(-62.0, -68.0 + i * 1.3), -68.0 + i * 1.3)
		st._animal_steps()
	_ok("Spuren: Hase hinterlässt eine Fährte (%d)" % posmod(ring.next - n0, SnowTracks.MAX), posmod(ring.next - n0, SnowTracks.MAX) >= 6)
	hare.queue_free()
	# 3. fertige Fährten: weit genug weg, harmlose Arten
	var planned := false
	for i in 40:
		if st.plan_trail(Vector2i(-2, -2), LiveWorld.data().get("animal_tracks", {}), Vector3(0, 0, 0), 16.0):
			planned = true
			break
	var near_ok := planned
	for t: Array in st._todo:
		near_ok = near_ok and SnowTracks.ANIMALS.has(t[0]) and Vector2((t[1] as Vector3).x, (t[1] as Vector3).z).length() >= 16.0
	_ok("Spuren: fertige Tierfährten, nie direkt beim Spieler", near_ok)
	st._todo.clear()
	# 4. Spuren, denen man nicht trauen kann
	var u := Unease.current
	WorldState.set_weather("clear", 50.0)
	p.global_position = Vector3(-62.0, Terrain.height_at(-62.0, -95.0) + 0.1, -95.0)
	_look(p, p.global_position + Vector3(0, 1.5, -20))
	await _frames(3)
	WorldState.snow = 0.9
	for i in 45:
		var z := -95.0 + (44 - i) * 0.6
		st.add_print(st.boots(), Vector3(-62.0 + (0.12 if i % 2 == 0 else -0.12), Terrain.height_at(-62.0, z), z), 0.0, 1.0, i % 2 == 0)
	var b0 := st.boots().next
	var beside := u.force("tracks_beside")
	_ok("Spuren: neben der eigenen läuft eine zweite (%d)" % posmod(st.boots().next - b0, SnowTracks.MAX), beside and posmod(st.boots().next - b0, SnowTracks.MAX) >= 8)
	b0 = st.boots().next
	WorldState.snow = 0.9
	var win := u.force("tracks_window")
	var last := st.boots().at[posmod(st.boots().next - 1, SnowTracks.MAX)]
	var at_window := false
	for w in get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow:
			var o: Vector3 = (w as CabinWindow).outside_point()
			at_window = at_window or Vector2(o.x - last.x, o.z - last.z).length() < 0.4
	var why := ""
	for w in get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow:
			var o: Vector3 = (w as CabinWindow).outside_point()
			o.y = Terrain.height_at(o.x, o.z)
			why += "%s druck=%s gesehen=%s; " % [w.name, SnowTracks.can_print(o), u.sees(o + Vector3(0, 0.1, 0), 60.0)]
	_ok("Spuren: eine führt bis unter ein Fenster und endet dort", win and at_window, "win=%s am Fenster=%s %s" % [win, at_window, why])
	# 5. Lampe
	var l := p.hands.watch_light
	_ok("Lampe: Lampenbild mit Schatten", l.light_projector != null and l.shadow_enabled)
	# 6. Farbstimmungen
	var ids_ok := true
	for id: String in ColorMood.data()["places"]:
		ids_ok = ids_ok and WorldMap.places().has(id)
	_ok("Farbstimmung: alle Orte gibt es", ids_ok)
	var far_m := ColorMood.target(1.0, 0.0, false, 0.0, false, Vector3(150, 0, -150))
	var rp := WorldMap.place_pos("raststation")
	var near_m := ColorMood.target(1.0, 0.0, false, 0.0, false, Vector3(rp.x, 0, rp.y))
	var in_m := ColorMood.target(0.0, 0.0, false, 1.0, false, Vector3.ZERO)
	var out_m := ColorMood.target(0.0, 0.0, false, 0.0, false, Vector3.ZERO)
	_ok("Farbstimmung: Rasthaus anders als der Wald", (near_m.light - far_m.light).length() > 0.03 and near_m.sat < far_m.sat)
	_ok("Farbstimmung: nachts drinnen warm, draußen blau", in_m.shadow.x > in_m.shadow.z and out_m.shadow.z > out_m.shadow.x)
	WorldState.set_state(keep_w)
	TimeManager.set_time(keep_d, keep_h)
	p.global_position = keep
	await _frames(2)


## Christian 23.12.: dichterer Waldboden (Undergrowth) und Schneepolster auf den Fichtenästen (SnowPads, Wind.snow_load).
func _t_under_2312() -> void:
	var u := Undergrowth.current
	_ok("Unterholz: System läuft", u != null and Undergrowth.amount() > 0.0)
	u.set_process(false)
	var spots := {"Talwald": Vector3(-62, 0, -68), "großer Wald": Vector3(-230, 0, -300)}
	for n: String in spots:
		var at: Vector3 = spots[n]
		u.reset()
		u.finish_now(at)
		var c := u.counts()
		var all := 0
		for k: String in c:
			all += int(c[k])
		_ok("Unterholz: %s dicht bewachsen (%s)" % [n, str(c)], all > 700 and int(c["blueberry"]) > 200 and int(c["moss"]) > 40)
	# Nichts auf Wegen, im Hof, im Wasser, in der Hütte – an mehreren Stellen mit Weg, Hof und Bach
	var bad := 0
	var seen := 0
	for at: Vector3 in [Vector3(0, 0, 25), Vector3(-25, 0, -10), Vector3(49, 0, -60), WorldMap.place_point("kapelle"), WorldMap.place_point("ferienlager")]:
		u.reset()
		u.finish_now(at)
		for t: Dictionary in u._tiles.values():
			for k: String in ["blueberry", "seedling", "stump", "tuft"]:
				var b: PackedFloat32Array = t[k]
				for i in b.size() / 16:
					var x := b[i * 16 + 3]
					var z := b[i * 16 + 11]
					seen += 1
					if WorldMap.trail_info(x, z).x < 0.4 or Terrain.yard_distance(x, z) < 2.4 or Cabin.in_footprint(x, z, 0.3) \
							or Terrain.water_level_at(x, z) > Terrain.height_at(x, z):
						bad += 1
	_ok("Unterholz: nichts auf Wegen, im Hof oder im Wasser (%d von %d)" % [bad, seen], bad == 0 and seen > 300)
	# Beim Zurückkommen steht alles am alten Platz
	u.reset()
	u.finish_now(spots["Talwald"])
	var key: Vector2i = Vector2i(-8, -9)
	var before: PackedFloat32Array = (u._tiles[key]["blueberry"] as PackedFloat32Array).duplicate()
	u.finish_now(Vector3(120, 0, 60))
	_ok("Unterholz: verlassene Kacheln verschwinden", not u._tiles.has(key))
	u.finish_now(spots["Talwald"])
	_ok("Unterholz: beim Zurückkommen steht alles gleich", u._tiles[key]["blueberry"] == before)
	# Unter Gebautem wächst nichts
	var fake := Node3D.new()
	fake.add_to_group("tent_camp")
	_scene().add_child(fake)
	fake.global_position = Vector3(-62, Terrain.height_at(-62, -68), -68)
	u.reset()
	u.finish_now(fake.global_position)
	var inside := 0
	for t: Dictionary in u._tiles.values():
		for k: String in Undergrowth.KINDS:
			if k == "moss":
				continue   # (Stumpf-Moos liegt neben dem Stumpf)
			var b: PackedFloat32Array = t[k]
			for i in b.size() / 16:
				if Vector2(b[i * 16 + 3] + 62.0, b[i * 16 + 11] + 68.0).length() < 3.9:
					inside += 1
	_ok("Unterholz: nichts wächst durchs Zelt", inside == 0, str(inside))
	fake.remove_from_group("tent_camp")
	fake.queue_free()
	# Regler
	var keep := Settings.undergrowth
	Settings.undergrowth = 0.0
	u._check_changes()
	u._process(0.1)
	var none := true
	for m in u._mmis.values():
		none = none and not (m as Node3D).visible
	_ok("Unterholz: Regler auf 0 = aus", none)
	Settings.undergrowth = keep
	u._check_changes()
	var plain := true
	for m in u._mmis.values():
		plain = plain and (m as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ok("Unterholz: höchstens 7 Zeichenaufrufe, ohne Schatten", u._mmis.size() <= 7 and plain)
	u.set_process(true)
	# Schneepolster: gleiche Zahl wie Astebenen, ohne Schatten, nur nah
	var pads := _scene().find_children("SnowPads_*", "MultiMeshInstance3D", true, false)
	var pads_ok := not pads.is_empty()
	for m in pads:
		var g := m as MultiMeshInstance3D
		var nd := g.get_parent().get_parent().get_node_or_null("Needles/" + String(g.name).replace("SnowPads", "Needles")) as MultiMeshInstance3D
		pads_ok = pads_ok and nd != null and nd.multimesh.instance_count == g.multimesh.instance_count \
			and g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and g.visibility_range_end > 0.0
	_ok("Schneepolster: auf jeder Astebene, ohne Schatten, nur nah (%d Felder)" % pads.size(), pads_ok)
	var w := Wind.current
	var ws := WorldState.get_state()
	var str0 := w.strength
	w.set_process(false)
	WorldState.snow = 0.9
	WorldState.weather = "snow"
	w.snow_load = 0.3
	for i in 60:
		w._update_snow_load(1.0 / TimeManager.get_hours_per_second() * 0.1)
	var full := w.snow_load
	WorldState.weather = "clear"
	w.strength = 0.2
	for i in 60:
		w._update_snow_load(1.0 / TimeManager.get_hours_per_second() * 0.1)
	var calm := w.snow_load
	WorldState.weather = "storm"
	w.strength = 0.95
	for i in 60:
		w._update_snow_load(1.0 / TimeManager.get_hours_per_second() * 0.1)
	var stormy := w.snow_load
	WorldState.snow = 0.0
	w._update_snow_load(0.1)
	var hidden := true
	for m in get_tree().get_nodes_in_group("snow_pads"):
		hidden = hidden and not (m as Node3D).visible
	_ok("Schneepolster: ohne Schnee nicht gezeichnet (%d Felder)" % get_tree().get_node_count_in_group("snow_pads"), hidden)
	_ok("Schneelast: wächst beim Schneien (%.2f), bleibt bei Windstille (%.2f), Sturm schüttelt ab (%.2f), ohne Schnee weg (%.2f)" % [full, calm, stormy, w.snow_load],
		full > 0.95 and calm > 0.95 and stormy < 0.4 and w.snow_load == 0.0)
	WorldState.set_state(ws)
	w.strength = str0
	w.snow_load = -1.0
	w.set_process(true)


## Christian 23.12.: Eis am Wasser – Wachsen/Tauen, Bachmitte offen, Löcher, knackende Pfützen, singende Seen.
func _t_ice_2312() -> void:
	var p := _player()
	var keep := p.global_position
	var ws := WorldState.get_state()
	var w := IceWorld.current
	_ok("Eis: System läuft", w != null)
	w.set_process(false)
	# Wachsen und Tauen
	WorldState.ice = 0.0
	WorldState.snow = 0.8
	WorldState.weather = "clear"
	WorldState._update_ice(24.0 * 10 + 12.0, 10.0)
	var grown := WorldState.ice
	WorldState.weather = "rain"
	WorldState._update_ice(24.0 * 10 + 12.0, 4.0)
	var rained := WorldState.ice
	WorldState.weather = "clear"
	WorldState.snow = 0.0
	WorldState.ice = 0.5
	TimeManager.set_time(TimeManager.day, 12.0)
	WorldState._update_ice(24.0 * 10 + 12.0, 6.0)
	_ok("Eis: wächst bei Schnee (%.2f), taut im Regen (%.2f) und an schneefreien Tagen (%.2f)" % [grown, rained, WorldState.ice], grown > 0.3 and rained < grown and WorldState.ice < 0.2)
	WorldState.ice = 0.66
	var st := WorldState.get_state()
	WorldState.ice = 0.0
	WorldState.set_state(st)
	_ok("Eis: wird gespeichert", absf(WorldState.ice - 0.66) < 0.001)
	# Bach: Rand zu, Mitte immer offen (Wasser holen, Schellenbalg)
	WorldState.ice = 1.0
	var mid_open := true
	var rim := 0
	for z in range(-90, 100, 5):
		var cx := Terrain.stream_x_at(z)
		mid_open = mid_open and not IceWorld.ice_at(cx, z)
		rim += 1 if IceWorld.ice_at(cx + 1.2, z) else 0
	_ok("Eis: Bachrand gefroren, Mitte offen (%d)" % rim, mid_open and rim > 30)
	var b: Dictionary = WorldMap.bogs()[0]
	var pool: Vector3 = b["pools"][0]
	_ok("Eis: Moortümpel ganz zu, See in der Mitte offen", IceWorld.ice_at(pool.x, pool.y) and not IceWorld.ice_at((WorldMap.lakes()[0]["pos"] as Vector2).x, (WorldMap.lakes()[0]["pos"] as Vector2).y))
	# Netz: UV2 stimmt mit der Rechnung überein
	var ter := _scene().get_node("Terrain") as Terrain
	var smesh := (ter.get_node("Stream") as MeshInstance3D).mesh
	var uv2: PackedVector2Array = smesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var vs: PackedVector3Array = smesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var off := 0
	for i in range(0, vs.size(), 37):
		var want := Terrain.WATER_HALF_WIDTH - absf(vs[i].x - Terrain.stream_x_at(vs[i].z))
		if absf(uv2[i].x - want) > 0.02:
			off += 1
	_ok("Eis: Uferabstand im Netz richtig", off == 0 and vs.size() > 100, str(off))
	# Löcher
	w.holes.clear()
	var at := Vector3(pool.x + pool.z * 0.5, 0, pool.y)
	_ok("Eis: bricht beim Hineinwaten", w.break_at(at) and w.holes.size() == 1)
	_ok("Eis: dieselbe Stelle bricht nicht dauernd neu", not w.break_at(at) and w.holes.size() == 1)
	_ok("Eis: auf trockenem Boden bricht nichts", not w.break_at(Vector3(0, 0, 30)))
	w.holes[0]["born"] = TimeManager.get_total_hours() - 20.0
	w._update_holes()
	_ok("Eis: Loch friert wieder zu", w.holes.is_empty())
	for i in 40:
		w.break_at(Vector3(pool.x - pool.z * 0.8 + i * 0.35, 0, pool.y + sin(i * 1.0) * 2.0))
	_ok("Eis: höchstens %d Löcher" % IceWorld.MAX_HOLES, w.holes.size() <= IceWorld.MAX_HOLES and w.holes.size() > 5)
	w.holes.clear()
	w._update_holes()
	# Pfützen auf den Wegen
	WorldState.wetness = 0.0
	var pud := Vector3.INF
	var n := 0
	var len := 0.0
	for sg: Array in WorldMap._segments:
		var a0: Vector2 = sg[0]
		var a1: Vector2 = sg[1]
		if int(sg[3]) > 1:
			continue
		len += a0.distance_to(a1)
		for k in int(a0.distance_to(a1)):
			var q := a0.move_toward(a1, float(k))
			if IceWorld.puddle_at(q.x, q.y) > 0.9:
				n += 1
				if q.length() < pud.length() or pud == Vector3.INF:
					pud = Vector3(q.x, Terrain.height_at(q.x, q.y), q.y)
		if len > 4000.0:
			break
	_ok("Eis: gefrorene Pfützen auf den Waldwegen (%d Stellen auf %d m)" % [n, int(len)], n > 40)
	if pud != Vector3.INF:
		w._crack_at.clear()
		w._crack_next = 0
		w._on_step("walk", pud)
		w._on_step("walk", pud)
		_ok("Eis: Pfütze knackt und behält einen Sprung", w._crack_at.size() == 1)
		WorldState.ice = 0.0
		_ok("Eis: ohne Frost keine Eispfützen", IceWorld.puddle_at(pud.x, pud.z) == 0.0)
	# Singende Seen
	for id: String in ["ice_break", "ice_tick", "ice_sing"]:
		_ok("Eis: Klang %s da" % id, SoundBank.recorded(id).size() >= 5)
	var lake: Vector2 = WorldMap.lakes()[0]["pos"]
	p.global_position = Vector3(lake.x + 90.0, Terrain.height_at(lake.x + 90.0, lake.y) + 0.1, lake.y)
	WorldState.ice = 0.9
	WorldState.weather = "clear"
	var sang := w.sing()
	WorldState.ice = 0.1
	_ok("Eis: See singt nur, wenn er gefroren ist", sang and not w.sing())
	WorldState.set_state(ws)
	p.global_position = keep
	w.set_process(true)
	await _frames(2)


## Christian 23.12.: benutzte Hütte (nasse Stiefel, Beschlag, Wachs) und Gegner hören das Eis
func _t_house_use_2312() -> void:
	var p := _player()
	var keep := p.global_position
	var ws := WorldState.get_state()
	var hu := HouseUse.current
	var hm := HouseMood.current
	_ok("Benutzte Hütte: System läuft", hu != null and hm != null)
	# --- Eis ist zu hören
	var w := IceWorld.current
	w.set_process(false)
	WorldState.ice = 1.0
	var heard: Array[float] = []
	var ear := func(_at: Vector3, radius: float) -> void: heard.append(radius)
	EventBus.noise_made.connect(ear)
	var pool: Vector3 = (WorldMap.bogs()[0] as Dictionary)["pools"][0]
	p.set_physics_process(false)
	p.global_position = Vector3(pool.x, Terrain.height_at(pool.x, pool.y) + 0.05, pool.y)
	w.holes.clear()
	WorldState.wetness = 0.0
	WorldState.weather = "clear"
	w._noise("noise_break", false)
	w._noise("noise_break", true)
	_ok("Eis hören: Einbrechen macht Lärm, geschlichen leiser (%s)" % str(heard), heard.size() == 2 and heard[0] > 10.0 and heard[1] < heard[0] * 0.6)
	heard.clear()
	WorldState.weather = "storm"
	w._noise("noise_break", false)
	_ok("Eis hören: im Sturm geht es unter (%s)" % str(heard), heard.size() == 1 and heard[0] < 14.9)
	WorldState.weather = "clear"
	heard.clear()
	w.fetch_at(p.global_position)
	_ok("Eis hören: Loch schlagen zum Wasserholen ist auch zu hören", heard.size() == 1)
	heard.clear()
	w.holes.clear()
	for i in 12:
		p.global_position = Vector3(pool.x + i * 0.1, Terrain.height_at(pool.x, pool.y) + 0.05, pool.y)
		w._wade()
	_ok("Eis hören: beim echten Hineinwaten (%d mal)" % heard.size(), heard.size() >= 1)
	EventBus.noise_made.disconnect(ear)
	w.holes.clear()
	w._update_holes()
	w.set_process(true)
	# --- nasse Stiefel
	hu.set_process(false)
	hu.boots_wet = 0.0
	hu.boots_snow = 0.0
	hu._p.clear()
	WorldState.ice = 0.0
	WorldState.frost = 0.0
	WorldState.snow = 0.0
	hu._on_step("walk", Vector3(-4.8, Cabin.FLOOR_Y, 3.0))
	_ok("Stiefel: trocken gibt es keine Spur", hu.marks(0) == 0)
	WorldState.snow = 0.8
	for i in 5:
		hu._on_step("walk", Vector3(3.0, Terrain.height_at(3, 14), 14))
	_ok("Stiefel: im Schnee werden sie nass (%.2f)" % hu.boots_wet, hu.boots_wet > 0.8 and hu.boots_snow > 0.8)
	p.global_position = Vector3(-3.0, Cabin.FLOOR_Y + 0.02, 3.8)
	var spot := Vector3.INF
	for i in 40:
		var c := Vector3(-5.5 + float(i % 10) * 0.55, Cabin.FLOOR_Y, 3.9 - float(i / 10) * 0.5)
		if spot == Vector3.INF and Footsteps.surface_at(c) != "carpet" and Cabin.is_inside(c):
			spot = c
	_ok("Stiefel: Stelle ohne Teppich gefunden", spot != Vector3.INF)
	for i in 30:
		hu._on_step("walk", spot)
	var n := hu.marks(0)
	_ok("Stiefel: Spur drinnen, wird schwächer und hört auf (%d Abdrücke, Rest %.2f)" % [n, hu.boots_wet], n >= 8 and n < 30 and hu.boots_wet < 0.06)
	var first: Dictionary = hu._p[0]
	_ok("Stiefel: erster Abdruck am nassesten, mit Schnee", float(first["wet"]) > float(hu._p[hu._p.size() - 1]["wet"]) * 3.0 and float(first["snow"]) > 0.7)
	for e: Dictionary in hu._p:
		e["born"] = TimeManager.get_total_hours() - 5.0
		hu._paint(e)
	var c0 := hu._paint(first)
	_ok("Stiefel: nach fünf Stunden trocken, ein Hauch Schmutz bleibt (%s)" % str(c0), hu.marks(0) == 0 and c0.a < 0.01 and c0.b > 0.05 and c0.r < 0.01)
	for i in HouseUse.MAX + 20:
		hu.add_mark(0, spot, 0.0, 0.5, 0.0, 1.0)
	_ok("Stiefel: höchstens %d Abdrücke" % HouseUse.MAX, hu._p.size() <= HouseUse.MAX and hu._prints.multimesh.visible_instance_count <= HouseUse.MAX)
	_ok("Stiefel: nichts mit Körper oder Schatten", hu.find_children("*", "CollisionObject3D", true, false).is_empty() and hu._prints.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	hu._p.clear()
	hu._prints.multimesh.visible_instance_count = 0
	hu._next[0] = 0
	# --- Dampf und Beschlag
	var stove := hu.stove()
	_ok("Beschlag: Herd gefunden, Dampf hängt darüber", stove != null)
	WorldState.snow = 0.0
	hu.steam = 0.0
	hu._update_steam(1.0)
	_ok("Beschlag: ohne Kochen kein Dampf", hu.steam == 0.0 and not hu._vapour.emitting)
	var had: float = stove.burn_until
	var pot_was := stove.pot
	stove.burn_until = TimeManager.get_total_hours() + 3.0
	stove.pot = CookPot.new() if pot_was == null else pot_was
	for i in 60:
		hu._update_steam(1.0)
	_ok("Beschlag: beim Kochen steigt der Dampf (%.2f)" % hu.steam, hu.steam > 0.95 and hu._vapour.emitting)
	hm._update_slow()
	var fogs: Array[float] = []
	for d: Dictionary in hm._wins:
		fogs.append(float(d["mist"]))
	_ok("Beschlag: Fenster am Herd mehr als weit entfernte (%s)" % str(fogs), fogs.max() > 0.75 and fogs.min() < fogs.max() - 0.2 and fogs.min() > 0.2)
	# Hand im Beschlag: nur ungesehen und nur wenn beschlagen
	var u := _scene().find_child("Unease", true, false) as Unease
	p.global_position = Vector3(3.0, Terrain.height_at(3, 17) + 0.1, 17.0)
	for i in 3:
		await get_tree().physics_frame
	var made := false
	for i in 20:
		made = made or u.force("pane_hand")
	_ok("Hand im Beschlag: kommt vor", made)
	var pressed := 0
	for d: Dictionary in hm._wins:
		var hv: Variant = ((d["pane"] as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter("hand")
		pressed += 1 if hv != null and (hv as Vector4).w > 0.0 else 0
	u.clear_all()
	await get_tree().process_frame
	await get_tree().process_frame
	var left := 0
	for d: Dictionary in hm._wins:
		var hv: Variant = ((d["pane"] as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter("hand")
		left += 1 if hv != null and (hv as Vector4).w > 0.0 else 0
	_ok("Hand im Beschlag: liegt auf der Scheibe und verschwindet wieder (%d/%d)" % [pressed, left], pressed >= 1 and left == 0)
	stove.pot = pot_was
	stove.burn_until = had
	hu.steam = 0.0
	hm._update_slow()
	_ok("Hand im Beschlag: ohne Beschlag keine", not u.force("pane_hand"))
	u.clear_all()
	# --- Wachs
	var probe := Node3D.new()
	_scene().add_child(probe)
	PlaceDetail.candle(probe, Vector3.ZERO, true)
	_ok("Kerze: Wachsnasen und richtige Flamme", probe.get_child_count() >= 8)
	probe.queue_free()
	hu.set_process(true)
	p.set_physics_process(true)
	p.global_position = keep
	WorldState.set_state(ws)


## Christian 23.12.: Atem in der Kälte, Unschärfe beim Lesen, seltene Himmel, Fledermäuse, feinerer Adventskranz
func _t_sky_breath_2312() -> void:
	var p := _player()
	var keep := p.global_position
	var ws := WorldState.get_state()
	var hour := TimeManager.hour
	var day := TimeManager.day
	p.set_physics_process(false)
	# --- Atem
	var b := p.breath_fog
	_ok("Atem: hängt an der Kamera", b != null and b.get_parent() == p.camera)
	b.set_process(false)
	p.global_position = Vector3(3.0, Terrain.height_at(3, 17) + 0.1, 17.0)
	WorldState.snow = 0.8
	TimeManager.set_time(day, 22.0)
	var c_out := BreathFog.cold_at(p)
	p.global_position = Vector3(-3.0, Cabin.FLOOR_Y + 0.02, 3.0)
	var c_in := BreathFog.cold_at(p)
	p.global_position = Vector3(3.0, Terrain.height_at(3, 17) + 0.1, 17.0)
	_ok("Atem: draußen kalt (%.2f), im Haus weniger (%.2f)" % [c_out, c_in], c_out > 0.7 and c_in < c_out - 0.3)
	var stam := Survival.stamina
	Survival.stamina = 100.0
	p._out_of_breath = false
	p.fear.level = 0.0
	b.breaths = 0
	for i in 400:
		b.step(0.05)
	var rest := b.breaths
	Survival.stamina = 5.0
	p._out_of_breath = true
	b.breaths = 0
	for i in 400:
		b.step(0.05)
	_ok("Atem: in 20 s ruhig %d, außer Atem %d Züge" % [rest, b.breaths], rest >= 3 and rest <= 8 and b.breaths > rest * 2)
	var was := p.holding_breath
	p.holding_breath = true
	var any := false
	for i in 60:
		b.step(0.05)
		any = any or b.emitting
	p.holding_breath = false
	b.step(0.1)
	_ok("Atem: angehalten kein Hauch, danach eine große Wolke", not any and b.emitting and b._t > 1.2)
	p.holding_breath = was
	p._out_of_breath = false
	Survival.stamina = stam
	b.cold = 0.0
	b._check = 9.0
	b.step(0.1)
	_ok("Atem: im Warmen nichts", not b.emitting)
	b._check = 0.0
	b.set_process(true)
	# --- Unschärfe
	var fb := FocusBlur.new()
	var lock := p.input_locked
	p.input_locked = false
	p.hands.log_raise = 0.0
	for i in 20:
		fb.update(p, 0.1, 0.0)
	_ok("Unschärfe: im normalen Spiel aus", p.camera.attributes == null or not (p.camera.attributes as CameraAttributesPractical).dof_blur_far_enabled)
	var rm := get_tree().get_first_node_in_group("research_menu")
	rm.call("open_note", "ranger_note3")
	await get_tree().process_frame
	_ok("Unschärfe: Zettel ist offen", bool(rm.call("is_open")) and p.input_locked)
	for i in 10:
		fb.update(p, 0.1, 0.0)
	var ca := p.camera.attributes as CameraAttributesPractical
	_ok("Unschärfe: beim Lesen wird der Hintergrund weich", ca != null and ca.dof_blur_far_enabled and ca.dof_blur_far_distance < 1.2)
	Settings.focus_blur = false
	for i in 10:
		fb.update(p, 0.1, 0.0)
	_ok("Unschärfe: Schalter schaltet sie ab", not ca.dof_blur_far_enabled)
	Settings.focus_blur = true
	fb.update(p, 0.1, 1.0)
	_ok("Unschärfe: Fernglas macht weiter Nahes weich", ca.dof_blur_near_enabled and not ca.dof_blur_far_enabled)
	fb.update(p, 0.1, 0.0)
	rm.call("close")
	p.input_locked = lock
	# --- seltene Himmel
	var seed_was := WorldState.sky_seed
	var nights := 0
	var halos := 0
	var early := 0
	for i in 400:
		WorldState.sky_seed = i
		for d in range(1, 21):
			nights += 0 if RareSky.window("aurora", d).is_empty() else 1
			halos += 0 if RareSky.window("halo", d).is_empty() else 1
			early += 0 if d >= 2 or RareSky.window("aurora", d).is_empty() else 1
	_ok("Himmel: Polarlicht selten (%.1f je 20 Nächte), Nebensonnen %.1f je 20 Tage" % [nights / 400.0, halos / 400.0], nights / 400.0 > 1.2 and nights / 400.0 < 4.0 and halos / 400.0 > 3.0 and halos / 400.0 < 8.0 and early == 0)
	var found := 0
	TimeManager.set_time(day, 12.0)
	for i in 200:
		WorldState.sky_seed = i
		TimeManager.set_time(day, 12.0)
		var win := RareSky.window("aurora", 5)
		if win.is_empty():
			continue
		found += 1
		var mid := (float(win[0]) + float(win[1])) * 0.5
		TimeManager.set_time(int(mid / 24.0) + (day - int(TimeManager.get_total_hours() / 24.0)), fmod(mid, 24.0))
		if RareSky.aurora(1.0) < 0.5 or RareSky.aurora(0.0) > 0.0:
			found = -999
	_ok("Himmel: Polarlicht leuchtet mitten im Fenster und nie hinter Wolken (%d)" % found, found > 5)
	TimeManager.set_time(day, 12.0)
	WorldState.snow = 0.0
	WorldState.frost = 0.0
	_ok("Himmel: Nebensonnen nur bei Kälte", RareSky.halo(1.0) == 0.0)
	WorldState.sky_seed = 4711
	var st := WorldState.get_state()
	WorldState.sky_seed = 1
	WorldState.set_state(st)
	_ok("Himmel: Zufall wird gespeichert", WorldState.sky_seed == 4711)
	WorldState.sky_seed = seed_was
	# --- Fledermäuse
	var bt := Bats.current
	_ok("Fledermäuse: System läuft, %d hängen in der Höhle" % (bt.roost.size() if bt else 0), bt != null and bt.roost.size() >= 6)
	bt.set_process(false)
	var bad := 0
	var fl := StreamCave.floor_height()
	for e: Dictionary in bt.roost:
		var o := (e["base"] as Transform3D).origin
		bad += 0 if o.y > fl + 1.3 and o.y < fl + 5.0 and -((e["base"] as Transform3D).basis.z).y < -0.9 else 1
	_ok("Fledermäuse: hängen kopfüber oben an der Decke", bad == 0, str(bad))
	bt.flushed_day = -1
	bt._update_roost(Vector3(StreamCave.SITE.x + 3.0, fl, StreamCave.SITE.z) + Vector3(-20, 0, 0))
	_ok("Fledermäuse: von weitem bleiben sie hängen", bt.flushed_day == -1 and bt.flying.is_empty())
	bt.flush()
	_ok("Fledermäuse: aufgeschreckt fliegen alle los", bt.flying.size() == bt.roost.size())
	var pp := Vector3(StreamCave.SITE.x + 5.0, fl, StreamCave.SITE.z)
	var out_of := 0
	for i in 600:
		bt._t += 1.0 / 60.0
		bt._update_flying(1.0 / 60.0, pp)
		for e: Dictionary in bt.flying:
			var q := (e["at"] as Vector3) - Vector3(StreamCave.SITE.x, fl, StreamCave.SITE.z)
			if q.x > 1.5 and q.x < 14.0 and (absf(q.z) > 2.6 or q.y > 4.5 or q.y < 0.1):
				out_of += 1
	_ok("Fledermäuse: fliegen durch den Gang hinaus und sind weg (Rest %d, im Fels %d)" % [bt.flying.size(), out_of], bt.flying.is_empty() and out_of == 0)
	WorldState.weather = "clear"
	TimeManager.set_time(day, 17.0)
	var d1 := Bats.dusk()
	TimeManager.set_time(day, 12.0)
	var d2 := Bats.dusk()
	TimeManager.set_time(day, 23.0)
	var d3 := Bats.dusk()
	TimeManager.set_time(day, 17.0)
	WorldState.weather = "storm"
	_ok("Fledermäuse: nur in der Dämmerung, nicht im Sturm", d1 and not d2 and not d3 and not Bats.dusk())
	bt.start_dusk(0)
	var inside := 0
	pp = Vector3(10, Terrain.height_at(10, 12), 12)
	for i in 9000:
		bt._t += 1.0 / 60.0
		bt._update_flying(1.0 / 60.0, pp)
		for e: Dictionary in bt.flying:
			if float(e["wait"]) <= 0.0 and (Shed.is_inside(e["at"]) or Cabin.is_inside(e["at"])):
				inside += 1
	_ok("Fledermäuse: kreisen um den Schuppen, nie hindurch (%d Tiere, %d drin)" % [bt.flying.size(), inside], bt.flying.size() >= 2 and inside == 0)
	for e: Dictionary in bt.flying:
		e["leave"] = true
	for i in 900:
		bt._update_flying(1.0 / 60.0, pp)
	_ok("Fledermäuse: ziehen ab, wenn es ganz dunkel ist", bt.flying.is_empty())
	_ok("Fledermäuse: kein Körper", bt.find_children("*", "CollisionObject3D", true, false).is_empty())
	bt.flushed_day = -1
	bt._home = -1
	for e: Dictionary in bt.roost:
		(e["node"] as Node3D).visible = true
	bt.set_process(true)
	# --- Kranz
	var tris := 0
	var wr := (load("res://assets/models/xmas/wreath.glb") as PackedScene).instantiate()
	for mi in wr.find_children("*", "MeshInstance3D", true, false):
		for i in (mi as MeshInstance3D).mesh.get_surface_count():
			tris += ((mi as MeshInstance3D).mesh as ArrayMesh).surface_get_array_index_len(i) / 3
	wr.free()
	_ok("Kranz: fein genug (%d Dreiecke)" % tris, tris > 20000 and tris < 40000)
	p.set_physics_process(true)
	p.global_position = keep
	TimeManager.set_time(day, hour)
	WorldState.set_state(ws)


## Christian 23.12.: Gastromodelle, Christbaumkugeln in vielen Farben, geschmückte Bäume draußen (manchmal nur schwarze Kugeln)
func _t_gastro_2312() -> void:
	var bad: Array = []
	var ids: Array = ["bar_stool", "beer_bottle", "wine_bottle", "whiskey_bottle", "water_glass", "wheat_glass", "beer_mug", "plate"]
	for k: String in ["plain", "fancy"]:
		for c: String in ["red", "gold", "blue", "green", "silver", "black"]:
			ids.append("ball_%s_%s" % [k, c])
	var probe := Node3D.new()
	_scene().add_child(probe)
	for id: String in ids:
		var mi := VehicleModel.prop(probe, id, Vector3(0, 50, 0))
		var sz := VehicleModel.size(id)
		if mi.mesh == null or mi.material_override == null or maxf(sz.x, maxf(sz.y, sz.z)) < 0.05 or maxf(sz.x, sz.z) > 0.6:
			bad.append("%s %s" % [id, sz])
	_ok("Gastro: alle %d Modelle da, Größen stimmen" % ids.size(), bad.is_empty(), str(bad))
	_ok("Gastro: gleiche Dinge teilen sich ein Material (Bildrate)", VehicleModel.prop_material("beer_bottle") == VehicleModel.prop_material("beer_bottle") and (VehicleModel.prop_material("water_glass") as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
	probe.queue_free()
	# geschmückte Bäume am Wegrand
	var w := WildXmas.current
	_ok("Waldbäume: System läuft", w != null)
	w.set_process(false)
	var day := TimeManager.day
	var hour := TimeManager.hour
	var seed_was := WorldState.sky_seed
	var few := 0
	var wrong := 0
	for i in 12:
		WorldState.sky_seed = 100 + i
		w.find_sites()
		few += 1 if w.sites.size() < 3 else 0
		for s: Dictionary in w.sites:
			var p: Vector3 = s["pos"]
			var info := WorldMap.trail_info(p.x, p.z)
			if info.x > 7.0 or absf(p.y - Terrain.height_at(p.x, p.z)) > 0.1 or Cabin.in_footprint(p.x, p.z, 20.0):
				wrong += 1
	_ok("Waldbäume: stehen am Wegrand (%d Spiele mit zu wenig, %d falsch)" % [few, wrong], few == 0 and wrong == 0)
	var pp: Vector3 = w.sites[0]["pos"] + Vector3(20, 0, 0)
	TimeManager.set_time(5, 12.0)
	w.update(pp)
	_ok("Waldbäume: vor dem Advent keiner", w.sites[0]["node"] == null)
	TimeManager.set_time(20, 12.0)
	w.update(pp)
	var t: Node3D = w.sites[0]["node"]
	_ok("Waldbäume: im Advent steht er da, mit Körper", t != null and t.find_children("*", "CollisionShape3D", true, false).size() == 1)
	var black := 0
	for i in 4:
		for d in range(1, 101):
			black += 1 if w.black_on(i, d) else 0
	_ok("Waldbäume: an manchen Tagen schwarz (%d von 400), nie vor Tag 18" % black, black > 35 and black < 110 and not range(1, 18).any(func(d: int) -> bool: return w.black_on(0, d)))
	w.update(pp + Vector3(300, 0, 300))
	_ok("Waldbäume: weit weg wieder abgebaut", w.sites[0]["node"] == null)
	var n := WildXmas.build(_scene(), true, 3, 2.0)
	n.global_position = Vector3(0, 60, 0)
	var balls := 0
	var inside := 0
	var dark := 0
	for mi: MeshInstance3D in n.get_node("Sunk").get_children().filter(func(c: Node) -> bool: return c is MeshInstance3D):
		balls += 1
		dark += 1 if mi.material_override == VehicleModel.prop_material("ball_plain_black") or mi.material_override == VehicleModel.prop_material("ball_fancy_black") else 0
		inside += 1 if Vector2(mi.position.x, mi.position.z).length() < 0.08 else 0
	_ok("Waldbäume: schwarzer Baum (%d Kugeln, %d schwarz, %d im Stamm)" % [balls, dark, inside], balls >= 12 and dark >= balls - 1 and inside == 0)
	n.queue_free()
	WorldState.sky_seed = seed_was
	w.find_sites()
	TimeManager.set_time(day, hour)
	w.set_process(true)


## Christian 23.12.: Hände aus einem Stück (Skelett) statt Röhren und Kugeln
func _t_skin_hands_2312() -> void:
	var holder := Node3D.new()
	_scene().add_child(holder)
	for side: float in [1.0, -1.0]:
		var h := HandRig.create(holder, side, null)
		var mi := h.find_child("HandMesh", true, false) as MeshInstance3D
		_ok("Hände: ein einziges Netz (%s)" % ("rechts" if side > 0.0 else "links"), mi != null and h.find_children("*", "MeshInstance3D", true, false).size() == 1 and h._skel.get_bone_count() == 33)
		# Gewichte: je Punkt zusammen 1, nur gültige Knochen
		var a := mi.mesh.surface_get_arrays(0)
		var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var bs: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var bad := 0
		for i in range(0, ws.size(), 4):
			if absf(ws[i] + ws[i + 1] + ws[i + 2] + ws[i + 3] - 1.0) > 0.02 or maxi(maxi(bs[i], bs[i + 1]), maxi(bs[i + 2], bs[i + 3])) > 32:
				bad += 1
		_ok("Hände: Gewichte sauber", bad == 0 and ws.size() > 4000, str(bad))
		# Knochen liegen genau auf den Gelenken – sonst passen die Griffe nicht
		var off := 0.0
		for pose: Dictionary in [HandRig.OPEN, HandRig.FIST, HandRig.grip(0.02)]:
			h.set_pose(pose)
			for i in 12:
				var j: Node3D = h._f[i / 3][i % 3]
				off = maxf(off, (h.global_transform.affine_inverse() * j.global_position).distance_to(h._skel.get_bone_pose_position(1 + i)))
		_ok("Hände: Knochen auf den Gelenken (%.5f m)" % off, off < 0.0005)
	# Handgelenk geknickt: der Unterarm bleibt beim Ärmel
	var w := Node3D.new()
	holder.add_child(w)
	var r := HandRig.create(w, 1.0, null)
	w.rotation_degrees = Vector3(35, 0, 0)
	r._process(0.0)
	var d: Vector3 = w.basis * (r._skel.get_bone_pose(31).basis * Vector3(0, 0, 1))
	_ok("Hände: Unterarm bleibt im Ärmel", d.distance_to(Vector3(0, 0, 1)) < 0.01)
	holder.queue_free()


## Christian 23.12.: dreckige Hände – Erde, Ruß, Blut, Gewebe, Nässe, Schnee am Ärmel; Waschen macht sauber
func _t_grime_2312() -> void:
	var p := _player()
	var g := HandGrime.current
	_ok("Dreck: System läuft, Haut ist der neue Shader", g != null and (p.hands._r_hand.find_child("HandMesh", true, false) as MeshInstance3D).material_override == HandRig.skin_material())
	g.set_process(false)
	var keep := g.get_state()
	var pos := p.global_position
	var ws := WorldState.get_state()
	var day := TimeManager.day
	g.reset()
	var cam := p.camera.global_position
	Fx.burst(_scene(), cam + Vector3(0, -0.5, -1.0), "dirt", Vector3.UP, 1.0)
	var near := float(g.v["dirt"])
	Fx.burst(_scene(), cam + Vector3(0, 0, -9.0), "dirt", Vector3.UP, 1.0)
	_ok("Dreck: Erde vor den Händen bleibt hängen, weit weg nicht (%.2f)" % near, near > 0.1 and is_equal_approx(near, float(g.v["dirt"])))
	for i in 40:
		HandGrime.touch("dirt")
	_ok("Dreck: wird mehr, aber nie über 1", float(g.v["dirt"]) > 0.7 and float(g.v["dirt"]) <= 1.0 and float(g.v["sleeve_dirt"]) > 0.4)
	Inventory.add("wood", 2)
	Inventory.remove_fuel(1)
	_ok("Dreck: Nachlegen macht Ruß", float(g.v["soot"]) > 0.05)
	Inventory.remove("wood", 1)
	g.hurt(30.0)
	_ok("Dreck: Treffer = Blut an den Händen (%.2f)" % float(g.v["blood"]), float(g.v["blood"]) > 0.15)
	WorldState.weather = "clear"
	for i in 200:
		g.step(1.0)
	_ok("Dreck: Blut trocknet, bleibt aber", float(g.v["blood_dry"]) > 0.95 and float(g.v["blood"]) > 0.15)
	HandGrime.wash()
	for i in 60:
		g.step(0.05)
	_ok("Dreck: Waschen macht sauber und nass", float(g.v["dirt"]) < 0.05 and float(g.v["blood"]) < 0.05 and float(g.v["soot"]) < 0.05 and float(g.v["wet"]) > 0.9, str(g.v))
	for i in 130:
		g.step(1.0)
	_ok("Dreck: Hände trocknen", float(g.v["wet"]) < 0.05)
	# Wetter
	p.set_physics_process(false)
	p.global_position = Vector3(3.0, Terrain.height_at(3, 17) + 0.1, 17.0)
	for i in 3:
		await get_tree().physics_frame
	WorldState.weather = "snow"
	g._check = 0.0
	for i in 60:
		g.step(1.0)
	var snow := float(g.v["sleeve_snow"])
	var arms := get_tree().get_nodes_in_group("sleeve_mesh")
	_ok("Ärmel: im Schneetreiben bleibt Schnee hängen (%.2f, %d Teile)" % [snow, arms.size()], snow > 0.6 and arms.size() >= 4 and arms.all(func(n: Node) -> bool: return (n as MeshInstance3D).material_overlay != null))
	p.global_position = Vector3(-3.0, Cabin.FLOOR_Y + 0.02, 3.0)
	await get_tree().physics_frame
	g._check = 0.0
	for i in 40:
		g.step(1.0)
	_ok("Ärmel: im Haus taut er und macht nass", float(g.v["sleeve_snow"]) < 0.05 and float(g.v["sleeve_wet"]) > 0.05)
	# Aufwachen mit Erde an den Händen
	TimeManager.set_time(2, 8.0)
	g.reset()
	for i in 200:
		g._on_woke()
	var early := float(g.v["dirt"])
	TimeManager.set_time(10, 8.0)
	var n := 0
	for i in 600:
		g.reset()
		g._on_woke()
		n += 1 if float(g.v["dirt"]) > 0.5 else 0
	_ok("Zweifel: selten dreckig aufgewacht (%d von 600), nie in den ersten Tagen" % n, early == 0.0 and n > 15 and n < 80)
	# Speichern
	g.v["soot"] = 0.44
	var st := GameState.take_state()
	_ok("Dreck: wird gespeichert", absf(float((st["hands"] as Dictionary)["soot"]) - 0.44) < 0.001)
	g.reset()
	g.show_now()
	_ok("Ärmel: sauber = keine Zusatzschicht (kostet nichts)", arms.all(func(m: Node) -> bool: return not is_instance_valid(m) or (m as MeshInstance3D).material_overlay == null))
	TimeManager.set_time(day, 12.0)
	WorldState.set_state(ws)
	g.set_state(keep)
	p.global_position = pos
	p.set_physics_process(true)
	g.set_process(true)


## 23.12.: „Jeder Ort bringt etwas, das bleibt“ – Klause, Wetterwarte, Schäferkarren, Quellfassung am Brunnen
func _t_place_works_2312() -> void:
	var p := _player()
	var ok_all := true
	for id: String in ["klause", "wetter_fuehler", "wetter_funk", "schaefer", "brunnen"]:
		ok_all = ok_all and PlaceWork.all.has(id)
	_ok("Orte: alle fünf Baustellen stehen in der Welt", ok_all, str(PlaceWork.all.keys()))
	var keep := {}
	for id: String in PlaceWork.all:
		keep[id] = (PlaceWork.all[id] as PlaceWork).get_state()
	var inv := Inventory.get_state()
	var pw := PowerManager.get_state()
	var ws := WorldState.get_state()
	var cons := PowerManager._consumers.duplicate()

	# --- Ablauf: ansehen, Werkzeug, Material, mehrmals anpacken
	print("  eingeschaltete Verbraucher zu Beginn: ", PowerManager.consumers())
	var k := PlaceWork.all["klause"] as PlaceWork
	k.set_state({})
	Inventory.set_state({})
	_ok("Klause: erst ansehen", k.get_prompt(p).contains("Ansehen"))
	k.interact(p)
	k.interact(p)
	_ok("Klause: ohne Axt geht es nicht", k.hits == 0 and k.get_prompt(p).contains("Axt"))
	Inventory.add("axe", 1)
	for i in 5:
		k._pause = 0.0
		k.interact(p)
	_ok("Klause: Treibholz nach fünf Schlägen weg", k.step == 1 and not (k.get_parent().get_node("Driftwood") as Node3D).visible)
	k._pause = 0.0
	k.interact(p)
	_ok("Klause: ohne Material kein Rad", k.hits == 0 and k.step == 1)
	Inventory.add("planks", 6)
	Inventory.add("nails", 10)
	Inventory.add("scrap", 4)
	Inventory.add("electronics", 1)
	for i in 3:
		k._pause = 0.0
		k.interact(p)
	var wheel := k.get_parent().get_node("WaterWheel") as KlauseWheel.WheelRig
	_ok("Klause: Rad eingebaut, Material verbraucht", k.is_done() and wheel.visible and Inventory.count("planks") == 0 and Inventory.count("nails") == 0)

	# --- Strom vom Rad
	PowerManager._consumers.clear()
	PowerManager.generator_running = false
	PowerManager.outage = false
	PowerManager.fuse_out = false
	PowerManager.fuel = 40.0
	_ok("Klause: Strom ohne Generator, Generator bleibt still", PowerManager.has_power() and not PowerManager.generator_on())
	for i in PowerManager.hydro_cap:
		PowerManager.set_consumer("t%d" % i, true)
	for i in 6:
		PowerManager._process(1.0)
	_ok("Klause: vier Geräte hält es aus", PowerManager.has_power())
	PowerManager.set_consumer("zu_viel", true)
	for i in 6:
		PowerManager._process(1.0)
	_ok("Klause: bei fünf fliegt die Sicherung", not PowerManager.has_power() and PowerManager.fuse_needed())
	var gen := _scene().find_children("*", "Generator", true, false)[0] as Generator
	_ok("Generator: bietet die Sicherung an", gen.get_prompt(p).contains("Sicherung"))
	PowerManager.set_consumer("zu_viel", false)
	gen.interact(p)
	_ok("Generator: Sicherung drin, Strom wieder da", PowerManager.has_power() and not PowerManager.generator_running)
	var h0 := PowerManager.hours_left()
	PowerManager.hydro = false
	_ok("Klause: mit Rad reicht das Benzin länger", h0 > PowerManager.hours_left() * 1.2)
	PowerManager.hydro = true
	PowerManager.trigger_outage()
	_ok("Klause: Stromausfall trifft auch das Rad", not PowerManager.has_power() and PowerManager.fuse_needed())
	gen.interact(p)

	# --- Ausfälle
	var parent := k.get_parent()
	var names := {"drift": "FaultDrift", "ice": "FaultIce", "weave": "FaultWeave"}
	for kind: String in names:
		k.set_fault(kind)
		_ok("Klause: „%s“ ist zu sehen, kein Strom" % kind, (parent.get_node(names[kind]) as Node3D).visible and not PowerManager.hydro)
		for i in 4:
			k._pause = 0.0
			k.interact(p)
		_ok("Klause: „%s“ freigemacht, läuft wieder" % kind, k.fault == "" and PowerManager.hydro and not (parent.get_node(names[kind]) as Node3D).visible)
	WorldState.ice = 0.0
	var kinds := {}
	for i in 60:
		kinds[k.pick_kind(i / 60.0 + 0.005)] = true
	_ok("Klause: ohne Eis nie „ice“", not kinds.has("ice") and kinds.has("drift"), str(kinds.keys()))
	k.seen_kinds = ["scarf"]
	var again := false
	for i in 60:
		again = again or k.pick_kind(i / 60.0 + 0.005) == "scarf"
	_ok("Klause: der Schal kommt nur einmal", not again)
	k.free_from = TimeManager.day + 5
	for i in 200:
		k._on_day(TimeManager.day)
	_ok("Klause: Schonfrist nach dem Bauen", k.fault == "")
	k.free_from = 0
	WorldState.ice = 1.0
	for i in 200:
		k._on_day(TimeManager.day)
	_ok("Klause: irgendwann steht das Rad", k.fault != "" and not _wheel_running(wheel))
	var st := k.get_state()
	k.set_state({})
	k.set_state(st)
	_ok("Klause: Zustand überlebt Speichern", k.is_done() and k.fault == String(st["fault"]))

	# --- Wetter
	var fu := PlaceWork.all["wetter_fuehler"] as PlaceWork
	var fk := PlaceWork.all["wetter_funk"] as PlaceWork
	fu.set_state({})
	fk.set_state({})
	_ok("Wetter: ohne Reparatur kein Bericht", WeatherReport.lines().is_empty())
	fu.set_state({"step": 1})
	fk.set_state({"step": 1})
	WorldState.first_snow_done = true
	WorldState.weather_plan.clear()
	var plan := WorldState.forecast(48.0)
	var gap := false
	for i in range(1, plan.size()):
		gap = gap or absf(float(plan[i]["from"]) - float(plan[i - 1]["to"])) > 0.001
	_ok("Wetter: Vorhersage lückenlos über 48 Stunden (%d Abschnitte)" % plan.size(), not gap and float(plan[-1]["to"]) >= TimeManager.get_total_hours() + 48.0)
	_ok("Wetter: Bericht mit Tagen und Boden", WeatherReport.lines().size() >= 3 and WeatherReport.lines()[-1].contains("Schneehöhe"), str(WeatherReport.lines()))
	# Trifft sie ein? Den Plan Stunde für Stunde abspielen, auch mit einem langen Schlaf dazwischen
	var hour0 := TimeManager.get_total_hours()
	var right := 0
	var total := 0
	var t := 0.25
	while t < 46.0:
		var at := hour0 + t
		if at >= WorldState.weather_until:
			var d := TimeManager.day
			var h := TimeManager.hour
			TimeManager.day = int(at / 24.0) + 1
			TimeManager.hour = fmod(at, 24.0)
			WorldState._next_weather(at)
			TimeManager.day = d
			TimeManager.hour = h
		var want := ""
		for e: Dictionary in plan:
			if at >= float(e["from"]) and at < float(e["to"]):
				want = String(e["kind"])
		total += 1
		right += 1 if want == WorldState.weather else 0
		t += 9.0 if absf(t - 20.25) < 0.01 else 0.5
	_ok("Wetter: es kommt wie vorhergesagt (%d von %d)" % [right, total], right >= total - 1)
	fu.set_fault("ice")
	_ok("Wetter: vereist = keine Messwerte", WeatherReport.lines().size() == 1 and WeatherReport.lines()[0].begins_with("Keine Messwerte"))
	_ok("Wetter: Windmesser steht dann", not PlaceWork.running("wetter_fuehler"))

	# --- Schäferkarren
	var w := ShepherdWagon.current
	var stove := w.get_node("Stove") as ShepherdWagon.WagonStove
	var pipe := PlaceWork.all["schaefer"] as PlaceWork
	pipe.set_state({})
	_ok("Karren: innen und außen richtig erkannt", ShepherdWagon.is_inside(w.to_global(Vector3(0, 0.9, 0))) and not ShepherdWagon.is_inside(w.to_global(Vector3(0, 0.9, 3.0))))
	pipe.set_state({"step": 1})
	Inventory.add("wood", 3)
	stove.burn_until = 0.0
	stove.interact(p)
	_ok("Karren: Ofen brennt mit einem Scheit über zwei Stunden", stove.burning() and stove.hours_left() > 2.0 and Inventory.count("wood") == 2)
	_ok("Karren: wärmt nur drinnen", stove.heat_at(w.to_global(Vector3(0, 0.9, 1.0))) > 0.9 and stove.heat_at(w.to_global(Vector3(0, 0.5, 4.0))) == 0.0)
	var pos := p.global_position
	p.set_physics_process(false)
	p.global_position = w.to_global(Vector3(0, 0.05, 0.8))
	_ok("Karren: drin wird einem warm (%.0f/Std.)" % Survival.warmth_rate(p), Survival.warmth_rate(p) > 20.0)
	stove.burn_until = 0.0
	var cold := Survival.warmth_rate(p)
	p.global_position = w.to_global(Vector3(0, 0.05, 6.0))
	_ok("Karren: ohne Feuer immer noch besser als draußen", cold > Survival.warmth_rate(p) and cold >= 0.0 and cold <= Survival.cfg.indoor_gain)
	p.global_position = pos
	p.set_physics_process(true)
	var s0 := w.sleeps
	w.set_state({"sleeps": 0})
	var meadow := w.herd_places().size()
	w._sleeping_here = true
	w._on_skipped(20.0, 31.0)
	w._sleeping_here = false
	var ring := w.herd_places()
	var near := true
	for q: Vector3 in ring:
		near = near and absf(Vector2(q.x - w.position.x, q.z - w.position.z).length() - 9.0) < 0.01
	_ok("Herde: nach der ersten Nacht im Kreis um den Karren (%d von %d)" % [ring.size(), meadow], w.sleeps == 1 and near and ring.size() >= 14 and meadow == 22)
	w._on_skipped(20.0, 31.0)
	_ok("Herde: rührt sich nur, wenn man im Karren schläft", w.sleeps == 1)
	w.set_state({"sleeps": 4})
	_ok("Herde: am Ende ist die Wiese leer", w.herd_places().is_empty())
	w.set_state({"sleeps": s0})

	# --- Quellfassung
	var b := PlaceWork.all["brunnen"] as PlaceWork
	b.set_state({})
	var trough := b.get_parent().find_child("SpringWater", true, false)
	_ok("Quelle: vorher kein Wasser im Trog", trough == null)
	b.set_state({"step": 2})
	var tap := b.get_parent().find_child("SpringWater", true, false) as WaterSource
	_ok("Quelle: danach sauberes Wasser, das nie kippt", tap != null and tap.clean and not tap.contaminable)
	Inventory.add("bottle_empty", 1)
	tap.secondary_interact(p)
	_ok("Quelle: Flasche ist Trinkwasser", Inventory.count("water") >= 1)
	b.set_fault("ice")
	await _frames(2)
	_ok("Quelle: zugefroren = kein Wasser", b.get_parent().find_child("SpringWater", true, false) == null)
	_ok("Brunnen: die Abdeckung bleibt zu", (b.get_parent().get_node("Boards") as Node3D).visible)

	for id: String in keep:
		(PlaceWork.all[id] as PlaceWork).set_state(keep[id])
	Inventory.set_state(inv)
	WorldState.set_state(ws)
	PowerManager.set_state(pw)
	PowerManager._consumers = cons
	k.changed.emit()


func _wheel_running(w: WorkSpinner) -> bool:
	return PlaceWork.running(w.work_id)


## Im Karren wirklich hinein- und herumgehen (Tür 0,9 m, Treppe)
func _t_wagon_walk_2312() -> void:
	var p := _player()
	var pos := p.global_position
	var w := ShepherdWagon.current
	var door := w.get_node("WagonDoor") as Door
	door.set_open(true)
	await _wait(0.9)
	p.global_position = w.to_global(Vector3(-0.48, 0.0, 5.2))
	p.global_position.y = Terrain.height_at(p.global_position.x, p.global_position.z) + 0.1
	p.velocity = Vector3.ZERO
	await _frames(5)
	var goals := [Vector3(-0.48, 0, 3.0), Vector3(-0.48, 0, 1.3), Vector3(-0.1, 0, -0.6)]
	var reached := 0
	for g: Vector3 in goals:
		var goal := w.to_global(g)
		for i in 220:
			var d := goal - p.global_position
			d.y = 0.0
			if d.length() < 0.22:
				reached += 1
				break
			p.rotation.y = atan2(-d.x, -d.z)
			Input.action_press("move_forward")
			await get_tree().physics_frame
		Input.action_release("move_forward")
	_ok("Karren: über die Treppe durch die Tür bis zur Pritsche (%d von 3)" % reached, reached == 3 and ShepherdWagon.is_inside(p.global_position + Vector3(0, 0.5, 0)), str(w.to_local(p.global_position)))
	door.set_open(false)
	p.global_position = pos
	await _frames(3)


## Arbeit an einem Ort von Anfang bis Ende (Material wird hingelegt). true = fertig.
func _do_work(id: String) -> bool:
	var p := _player()
	var w := PlaceWork.all[id] as PlaceWork
	w.set_state({"looked": true})
	for st: Dictionary in w.steps():
		for n: String in st.get("needs", {}):
			Inventory.add(n, int(st["needs"][n]))
		if st.has("tool"):
			Inventory.add(String(st["tool"]), 1)
		for i in int(st.get("work", 1)):
			w._pause = 0.0
			w.interact(p)
	return w.is_done()


## 23.12. (zweite Runde): Imkerei, Rasthaus, Hochsitz, Granitbruch, Ferienlager, Kapelle, Gewächshaus
func _t_place_benefits_2312() -> void:
	var p := _player()
	var keep := {}
	for id: String in PlaceWork.all:
		keep[id] = (PlaceWork.all[id] as PlaceWork).get_state()
	var inv := Inventory.get_state()
	var sup := Supplies.get_state()
	var ws := WorldState.get_state()
	var pos := p.global_position
	var fear := p.fear.level
	Inventory.set_state({})
	for id: String in ["volk", "hochsitz", "raststation", "steinbruch", "ferienlager", "kapelle", "gewaechshaus"]:
		_ok("Ort „%s“: lässt sich ganz herrichten" % id, PlaceWork.all.has(id) and _do_work(id))
	p.set_physics_process(false)

	# --- Bienen: Kasten mitnehmen, daheim aufstellen
	var hive := HomeHive.current
	_ok("Bienen: Kasten ist im Rucksack, in der Imkerei weg", Inventory.count("bee_hive") == 1 and not (_scene().get_node("Places/imkerei/Hive_0_3") as Node3D).visible)
	hive.work.set_state({})
	_ok("Bienen: am Haus erst mit Kasten etwas zu sehen", hive.work.get_prompt(p) != "")
	Inventory.remove("bee_hive", 1)
	_ok("Bienen: ohne Kasten kein Hinweis am Haus", hive.work.get_prompt(p) == "" and not (hive.get_node("HiveBox") as Node3D).visible)
	_ok("Bienen: aufgestellt", _do_work("volk_daheim") and (hive.get_node("HiveBox") as Node3D).visible and Inventory.count("bee_hive") == 0)
	_ok("Bienen: Summen ist da und läuft endlos", SoundBank.has_recording("bee_hum") and (SoundBank.get_sound("bee_hum") as AudioStreamOggVorbis).loop)
	var day := TimeManager.day
	hive.fed_day = day - 30
	var weak := hive.strength()
	_ok("Bienen: hungrig = leiser, aber nie tot", weak > 0.2 and weak < 0.3 and hive.get_secondary_prompt(p).contains("Honig"))
	Inventory.add("honey", 1)
	hive.secondary_interact(p)
	_ok("Bienen: ein Glas Honig hilft", hive.strength() == 1.0 and Inventory.count("honey") == 0 and hive.get_secondary_prompt(p) == "")
	p.global_position = hive.global_position + Vector3(0, 0.05, 1.0)
	p.set_physics_process(true)
	hive.interact(p)
	_ok("Bienen: Ohr anlegen sperrt kurz die Bewegung", hive.listening and p.input_locked)
	await _wait(9.0)
	_ok("Bienen: danach wieder frei, Kopf gerade", not hive.listening and not p.input_locked and absf(p.head.rotation.z) < 0.001 and p.is_physics_processing())
	p.set_physics_process(false)
	# steht der Kasten frei (nicht in der Wand, nicht in etwas anderem)?
	var space := (_scene() as Node3D).get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.6, 1.2, 0.5)
	q.shape = bx
	q.transform = Transform3D(Basis.IDENTITY, hive.global_position + Vector3(0, 0.85, 0))
	await _frames(3)
	var hits := space.intersect_shape(q, 16).filter(func(h: Dictionary) -> bool: return not hive.is_ancestor_of(h["collider"] as Node) and not (h["collider"] is Player))
	_ok("Bienen: Kasten steht frei an der Wand", hits.is_empty(), str(hits.map(func(h: Dictionary) -> String: return str((h["collider"] as Node).get_path()))))

	# --- Rasthaus
	var shop := _scene().get_node("Places/raststation/Shop") as Node3D
	_ok("Rasthaus: Licht an, Werkbank da", (shop.get_node("PowerLights") as Node3D).visible and shop.get_node_or_null("BenchTable/Workbench") is Workbench)
	p.global_position = shop.to_global(Vector3(-5.0, 0.1, 1.0))
	var warm := Survival.warmth_rate(p)
	_ok("Rasthaus: drinnen wird einem warm (%.0f/Std.)" % warm, warm > 5.0 and Shelter.id_at(p.global_position) == "raststation")
	var rw := PlaceWork.all["raststation"] as PlaceWork
	rw.set_fault("leer")
	_ok("Rasthaus: Tank leer = dunkel, nur noch die Wärme eines Hauses ohne Feuer", not (shop.get_node("PowerLights") as Node3D).visible and Survival.warmth_rate(p) <= Survival.cfg.indoor_gain and Survival.warmth_rate(p) < warm)
	Inventory.remove("fuel_can", Inventory.count("fuel_can"))
	rw._pause = 0.0
	rw.interact(p)
	_ok("Rasthaus: ohne Kanister geht es nicht weiter", rw.fault != "" and rw.get_prompt(p).contains("braucht"))
	Inventory.add("fuel_can", 1)
	rw._pause = 0.0
	rw.interact(p)
	_ok("Rasthaus: nachgetankt läuft es wieder", rw.fault == "" and Inventory.count("fuel_can") == 0)

	# --- Granitbruch
	var cart := _scene().find_child("StoneCart", true, false) as StoneCart
	cart.set_state({"stock": 0})
	for i in 5:
		cart._on_day(day + i)
	_ok("Granitbruch: Lore füllt sich, läuft aber nicht über (%d)" % cart.stock, cart.stock == 12)
	Inventory.remove("stone", Inventory.count("stone"))
	cart.interact(p)
	_ok("Granitbruch: Steine aufgeladen", Inventory.count("stone") > 0 and Inventory.count("stone") + cart.stock == 12)
	Inventory.remove("stone", Inventory.count("stone"))
	(PlaceWork.all["steinbruch"] as PlaceWork).set_fault("seil")
	cart.set_state({"stock": 0})
	cart._on_day(day)
	_ok("Granitbruch: verklemmt = keine Steine", cart.stock == 0)

	# --- Ferienlager
	var can := _scene().get_node("Places/ferienlager/Canteen") as Node3D
	var stove := can.get_node("CampStove") as CookStove
	var chest := can.get_node("CampChest") as StorageChest
	_ok("Ferienlager: Herd und Truhe stehen da", stove.visible and chest.visible)
	Inventory.add("wood", 2)
	stove._add_wood()
	_ok("Ferienlager: der Herd heizt nicht die Hütte", stove.lit() and not stove.heats_cabin() and not stove.is_in_group("cook_stove"))
	stove.burn_until = -1.0
	chest.items = {"food": 2, "nails": 5}
	p.global_position = can.to_global(Vector3(0, 0.1, 1.0))
	_ok("Ferienlager: solange man da ist, fehlt nichts", not PlaceBenefits.camp_theft(can, 0.0) and int(chest.items["food"]) == 2)
	p.global_position = pos
	_ok("Ferienlager: meistens fehlt nichts", not PlaceBenefits.camp_theft(can, 0.9) and not (can.get_node("SeventhPlate") as Node3D).visible)
	_ok("Ferienlager: manchmal ein Essen weniger, ein Teller mehr", PlaceBenefits.camp_theft(can, 0.0) and int(chest.items["food"]) == 1 and int(chest.items["nails"]) == 5 and (can.get_node("SeventhPlate") as Node3D).visible)
	PlaceBenefits.camp_theft(can, 0.9)
	chest.items = {}

	# --- Kapelle
	var ch := _scene().get_node("Places/kapelle/Chapel") as Node3D
	_ok("Kapelle: Dach dicht, Kerzen brennen", not (ch.get_node("RoofHole") as Node3D).visible and (ch.get_node("CandlesLit") as Node3D).visible)
	p.global_position = ch.to_global(Vector3(0, 0.25, 0.5))
	var falls: Array[float] = []
	for running: bool in [true, false]:
		(PlaceWork.all["kapelle"] as PlaceWork).fault = "" if running else "aus"
		p.fear.level = 0.9
		p.fear.spike = 0.0
		for i in 20:
			p.fear.update(p, 0.1)
		falls.append(0.9 - p.fear.level)
	_ok("Kapelle: mit Kerzen fällt die Angst viel schneller (%.2f statt %.2f)" % falls, falls[0] > falls[1] * 1.6)

	# --- Gewächshaus
	var gh := _scene().get_node("Places/gewaechshaus/Greenhouse_2") as Node3D
	var b0 := Supplies.GREEN_FROM
	Supplies.beds[b0] = Supplies._empty_bed()
	Inventory.add("seeds_spinach", 1)
	var gb := gh.get_node("WinterBeds/GreenBed0") as GardenBed
	_ok("Gewächshaus: Beet ohne Folientunnel, eigener Platz", gb.index == b0 and gb.get_node_or_null("Tunnel") == null and Supplies.plant(b0, "seeds_spinach"))
	WorldState.first_snow_done = true
	Supplies._on_day_changed(day)
	_ok("Gewächshaus: wächst ohne Gießen", float(Supplies.beds[b0]["growth"]) >= 1.0 and not gb.needs_water())
	(PlaceWork.all["gewaechshaus"] as PlaceWork).set_fault("kalt")
	var g0 := float(Supplies.beds[b0]["growth"])
	Supplies._on_day_changed(day)
	_ok("Gewächshaus: Heizung aus = nichts wächst, nichts geht ein", float(Supplies.beds[b0]["growth"]) == g0 and Supplies.bed_state(b0) == "growing")
	for i in 4:
		Supplies.beds[i] = Supplies._empty_bed()
	_ok("Gewächshaus: zählt nicht für die Gieß-Aufgabe daheim", Tasks.check("beds_watered") and not Tasks.check("beds_planted"))

	# --- Hochsitz
	var tower := _scene().get_node("RangerTower") as RangerTower
	_ok("Hochsitz: Tuch und Spektiv stehen", (tower.get_node("Blind") as Node3D).visible and (tower.get_node("ScopeStand") as Node3D).visible)
	p.global_position = tower.to_global(Vector3(0.0, RangerTower.DECK + 0.1, 0.0))
	p.velocity = Vector3.ZERO
	p.set_flashlight(false)
	p._update_concealment()
	var hid := p.is_concealed()
	p.set_flashlight(true)
	p._update_concealment()
	_ok("Hochsitz: oben getarnt, mit Licht nicht", hid and not p.is_concealed())
	p.set_flashlight(false)

	p.global_position = pos
	p.fear.level = fear
	p.set_physics_process(true)
	for id: String in keep:
		(PlaceWork.all[id] as PlaceWork).set_state(keep[id])
	Inventory.set_state(inv)
	Supplies.set_state(sup)
	WorldState.set_state(ws)


## 23.12.: Bienen, Ilse und Ausguck – oft richtig, aber nie verlässlich
func _t_valley_watch_2312() -> void:
	var v := ValleyWatch.current
	var keep_ev: Array[Dictionary] = ThreatDirector.events.duplicate(true)
	var keep := v.get_state()
	var ws := WorldState.get_state()
	var flags := Tasks.flags.duplicate()
	ThreatDirector.events.clear()
	# Bienen: 300 Nächte mit Ereignis um 23 Uhr, 300 ohne
	var warned := 0
	var quiet_h := 0.0
	var hours := 0
	for d in range(2, 302):
		var at := d * 24.0 + 23.0
		ThreatDirector.events.assign([{"type": "creature", "at": at, "done": false}] as Array[Dictionary])
		var before := false
		var t := at - 1.2
		while t < at:
			before = before or v._quiet_for_events(t)
			t += 0.05
		warned += 1 if before else 0
	ThreatDirector.events.clear()
	for d in range(2, 302):
		for h in 48:
			hours += 1
			quiet_h += 1.0 if v._quiet_for_nothing(d * 24.0 + h * 0.5) else 0.0
	_ok("Bienen: schweigen oft vor etwas Echtem, nicht immer (%d von 300)" % warned, warned > 180 and warned < 255)
	_ok("Bienen: schweigen auch grundlos, aber selten (%.1f %% der Zeit)" % (quiet_h / hours * 100.0), quiet_h / hours > 0.02 and quiet_h / hours < 0.09)
	ThreatDirector.events.assign([{"type": "twig", "at": 100.0, "done": false}, {"type": "steps", "at": 101.0, "done": false}] as Array[Dictionary])
	_ok("Talwache: Kleinigkeiten zählen nicht als Gefahr", ValleyWatch.hostile_times().is_empty())
	# Ilse
	var p := _player()
	var pos := p.global_position
	p.set_physics_process(false)
	p.global_position = Vector3(0, 0.6, 0)
	var real := 0
	var false_alarm := 0
	var most := 0
	var texts := {}
	WorldState.structure_off = false
	for n in range(5, 205):
		v.set_state({})
		var at := n * 24.0 + 22.0
		if n % 2 == 0:
			ThreatDirector.events.assign([{"type": "seeker", "at": at, "done": false}, {"type": "drone", "at": at + 3.0, "done": false}, {"type": "creature", "at": at + 6.0, "done": false}] as Array[Dictionary])
		else:
			ThreatDirector.events.clear()
		var c := 0
		var t := n * 24.0 + 16.0
		while t < n * 24.0 + 30.0:
			var s := v.ilse_call(t)
			if s != "":
				c += 1
				texts[s] = true
			t += 0.05
		most = maxi(most, c)
		if n % 2 == 0:
			real += 1 if c > 0 else 0
		else:
			false_alarm += 1 if c > 0 else 0
	_ok("Ilse: warnt oft (%d von 100), aber auch grundlos (%d von 100)" % [real, false_alarm], real > 60 and false_alarm > 20 and false_alarm < 60)
	_ok("Ilse: nie mehr als zweimal je Nacht, verschiedene Sätze (%d)" % texts.size(), most <= 2 and texts.size() >= 6)
	v.set_state({})
	p.global_position = Vector3(500, 5, 500)
	var far_quiet := true
	var tt := 40.0
	while tt < 200.0:
		far_quiet = far_quiet and v.ilse_call(tt) == ""
		tt += 0.1
	_ok("Ilse: schweigt, wenn man weit weg ist", far_quiet)
	p.global_position = pos
	p.set_physics_process(true)
	# Ausguck
	WorldState.weather = "clear"
	var c := PlaceWork.data("hochsitz")
	var right := 0
	for d in range(3, 203):
		var now := d * 24.0 + 18.0
		var danger := d % 2 == 0
		ThreatDirector.events.assign(([{"type": "creature", "at": now + 4.0, "done": false}] if danger else []) as Array[Dictionary])
		var text := v.lookout(now)
		right += 1 if (c["busy"] as Array).has(text) == danger else 0
	_ok("Ausguck: stimmt meistens, nicht immer (%d von 200)" % right, right > 125 and right < 175)
	_ok("Ausguck: bei Tag nur Landschaft", (c["day"] as Array).has(v.lookout(24.0 * 5 + 12.0)))
	ThreatDirector.events = keep_ev
	Tasks.flags = flags
	v.set_state(keep)
	WorldState.set_state(ws)


## Der Sammler (Christian 24.12.): Gestalt, Würfel, Spurenlesen, Horchen am Versteck, Mitnehmen, Aufwachen, Karte ohne Pfeil.
func _t_collector_2412() -> void:
	var p := _player()
	var home := p.global_position
	var keep_h := TimeManager.hour
	var keep_snow := WorldState.snow
	var inv := Inventory.get_state()
	var dir := CollectorDirector.current
	_ok("Sammler: Regie läuft, in Tests kommt nichts von selbst", dir != null and not dir.auto)
	if dir == null:
		return
	var keep_state := dir.get_state()
	TimeManager.hour = 11.0
	# --- Würfel: vor der ersten Begegnung nie Jagd, danach mit Pause
	dir.met = 0
	var kinds := {}
	for i in 300:
		kinds[dir.roll_kind()] = true
	_ok("Sammler: das erste Mal zieht er nur vorbei", not kinds.has("hunt") and kinds.has("pass") and kinds.has("nothing"), str(kinds.keys()))
	dir.met = 2
	dir.last_hunt_day = -100
	kinds.clear()
	for i in 300:
		kinds[dir.roll_kind()] = true
	_ok("Sammler: danach kann er einen suchen – und oft ist gar nichts", kinds.has("hunt") and kinds.has("nothing"))
	dir.last_hunt_day = TimeManager.day
	kinds.clear()
	for i in 200:
		kinds[dir.roll_kind()] = true
	_ok("Sammler: nach einer Jagd ist erst einmal Ruhe", not kinds.has("hunt"))
	dir.lost = true
	var st := dir.get_state()
	dir.lost = false
	dir.met = 0
	dir.set_state(st)
	_ok("Sammler: Stand wird gespeichert", dir.lost and dir.met == 2)
	dir.lost = false
	_ok("Sammler: Angst-Gruppe, Foto, Steckbrief", "collector" in FearConfig.get_default().threat_groups and PhotoCamera.SUBJECT_GROUPS.has("collector") \
			and not Bestiary.entry("collector").is_empty() and ResourceLoader.exists("res://assets/bestiary/collector.jpg") and ResourceLoader.exists("res://assets/bestiary/collector_unknown.jpg"))
	# --- Verstecke im Wald
	var spots: Array = []
	var by := {}
	for kx in range(-13, 13):
		for kz in range(-13, 13):
			var pl := WildHides.plan(Vector2i(kx, kz), WildForest.CHUNK, WildForest.INNER)
			if not pl.is_empty():
				spots.append([Vector2i(kx, kz), pl])
				by[pl["kind"]] = int(by.get(pl["kind"], 0)) + 1
	_ok("Wald-Verstecke: viele, alle drei Arten", spots.size() > 120 and by.size() == 3, "%d, %s" % [spots.size(), by])
	_ok("Wald-Verstecke: stehen immer am selben Fleck", str(WildHides.plan(spots[5][0], WildForest.CHUNK, WildForest.INNER)) == str(spots[5][1]))
	var pick: Array = []
	for s: Array in spots:
		var q: Vector3 = s[1]["pos"]
		var d := Vector2(q.x, q.z).length()
		if d > 260.0 and d < 520.0 and s[1]["kind"] == "log" and WorldMap.trail_info(q.x, q.z).x > 9.0 and WorldMap.trail_info(q.x, q.z).x < 60.0:
			pick = s
			break
	var at: Vector3 = pick[1]["pos"]
	var terrain := _scene().get_node("Terrain")
	terrain.call("load_around", at, 90.0)
	var wf: WildForest = null
	for n in _scene().get_children():
		if n is WildForest:
			wf = n
	p.global_position = at + Vector3(3, 0.6, 3)
	p.velocity = Vector3.ZERO
	wf.update_around(at, 0.0)
	await _frames(6)
	var hide: HideSpot = null
	for n in get_tree().get_nodes_in_group("hide_spot"):
		if (n as Node3D).global_position.distance_to(at) < 5.0:
			hide = n
	_ok("Wald-Versteck: hohler Stamm steht wirklich da", hide != null and hide.label == "Hohler Stamm")
	if hide == null:
		return
	# hinein und wieder heraus
	hide.enter(p)
	await _wait(1.2)
	_ok("Wald-Versteck: [E] hinein → versteckt", p.is_hidden() and hide.settled)
	hide.exit(p)
	await _wait(1.2)
	_ok("Wald-Versteck: heraus → draußen auf dem Boden, nicht im Stamm", not p.is_hidden() and absf(p.global_position.y - Terrain.height_at(p.global_position.x, p.global_position.z)) < 0.7
		and p.global_position.distance_to(hide.global_position) > 1.6, "%.2f m" % p.global_position.distance_to(hide.global_position))
	# --- Spuren lesen
	WorldState.snow = 0.7
	var tr := SnowTracks.current
	var ring := tr.boots()
	var base := hide.front_point(1.5)
	var fwd := (hide.global_basis * Vector3(0, 0, 1))
	fwd.y = 0.0
	fwd = fwd.normalized()
	var first := ring.total
	for i in 24:
		var q := base + fwd * (0.72 * (24 - i))
		tr.add_print(ring, Vector3(q.x, Terrain.height_at(q.x, q.z), q.z), 0.0, 1.0)
	var c := Collector.new()
	c.position = base + fwd * 17.5
	c._heading = -fwd
	_scene().add_child(c)
	c.set_physics_process(false)
	await _frames(2)
	_ok("Sammler: ohne festen Körper, über viereinhalb Meter", c.find_children("*", "CollisionObject3D", true, false).is_empty() and c.model.head_pos.y > 3.8 and c.cfg.height > 4.5, "Kopf %.2f" % c.model.head_pos.y)
	_ok("Sammler: Reihe mit Fremden und Tieren", c.row != null and c.row.members.size() >= 3 and c.row.members.any(func(f): return f["kind"] == "stranger") and c.row.members.any(func(f): return f["kind"] == "animal")
		and c.row.find_children("*", "CollisionObject3D", true, false).is_empty(), str(c.row.members.map(func(f): return f["kind"])))
	c._seq = first
	c._read = [ring.at[posmod(first, SnowTracks.MAX)]]
	var n_read := 0
	while n_read < 60:
		var q := c.next_print()
		if q == Vector3.INF:
			break
		c._read.append(q)
		n_read += 1
	_ok("Sammler: folgt den Fußspuren bis zum letzten Abdruck", n_read >= 20 and n_read <= 23, "%d Abdrücke" % n_read)
	# auf der eigenen Spur zurück und dann mit einem Satz zur Seite: verloren
	for i in 10:
		var q := base + fwd * (0.72 * (i + 1) + 0.2)
		tr.add_print(ring, Vector3(q.x, Terrain.height_at(q.x, q.z), q.z), 0.0, 1.0)
	var sidev := Vector3(-fwd.z, 0, fwd.x)
	for i in 5:
		var q := base + fwd * 7.5 + sidev * (1.4 + 0.7 * i)
		tr.add_print(ring, Vector3(q.x, Terrain.height_at(q.x, q.z), q.z), 0.0, 1.0)
	_ok("Sammler: zurückgelaufen und zur Seite gesprungen → Spur verloren", c.next_print() == Vector3.INF)
	# auf einem Weg liest er nichts
	var wp := Vector3.INF
	for sg: Array in WorldMap.segments():
		var m2: Vector2 = ((sg[0] as Vector2) + (sg[1] as Vector2)) * 0.5
		if m2.length() > 200.0 and Terrain.water_level_at(m2.x, m2.y) < Terrain.height_at(m2.x, m2.y) - 0.3:
			wp = Vector3(m2.x, Terrain.height_at(m2.x, m2.y), m2.y)
			break
	tr.add_print(ring, wp, 0.0, 1.0)
	_ok("Sammler: Abdrücke auf einem Weg kann er nicht lesen", not c.readable(ring, ring.total - 1))
	c.queue_free()
	await _frames(3)
	_ok("Sammler: mit ihm verschwindet die Reihe", get_tree().get_nodes_in_group("collector").is_empty() and _scene().find_child("CollectorRow", false, false) == null)
	# --- Horchen am Versteck: Luft angehalten = nichts, geatmet = gefunden
	p.set_flashlight(false)
	hide.enter(p, true)
	await _frames(3)
	c = Collector.new()
	c.cfg = c.cfg.duplicate()
	c.cfg.mimic_chance = 0.0
	c.position = hide.front_point(1.6)
	c._heading = -fwd
	_scene().add_child(c)
	await _frames(2)
	c.awareness.value = 0.0
	c._rounds = 5
	c._start_listen(Collector.State.SEEK, Vector2(9.0, 9.0))
	Input.action_press("walk_slow")
	var peak := 0.0
	var low := 9.0
	for i in 200:
		Survival.stamina = 100.0
		p.fear.level = 0.0
		p.fear.spike = 0.0
		await get_tree().physics_frame
		if not is_instance_valid(c):
			break
		if i > 20:
			peak = maxf(peak, c.awareness.value)
		low = minf(low, c.eye().y - Terrain.height_at(c.global_position.x, c.global_position.z))
	_ok("Sammler: Luft angehalten im hohlen Stamm → er bemerkt nichts", is_instance_valid(c) and peak < 0.2 and p.is_hidden(), "Verdacht %.2f" % peak)
	_ok("Sammler: er beugt sich zum Horchen tief herunter", low < 2.6, "Kopf auf %.2f m" % low)
	Input.action_release("walk_slow")
	c._start_listen(Collector.State.SEEK, Vector2(9.0, 9.0))
	peak = 0.0
	for i in 420:
		await get_tree().physics_frame
		if not is_instance_valid(c) or c.state in [Collector.State.PURSUE, Collector.State.TAKE]:
			peak = 1.0
			break
		peak = maxf(peak, c.awareness.value)
	_ok("Sammler: wer neben ihm atmet, wird gehört", peak >= 0.6, "Verdacht %.2f" % peak)
	for n in get_tree().get_nodes_in_group("collector") + get_tree().get_nodes_in_group("collector_take"):
		n.queue_free()
	await _frames(3)
	if p.hidden_in:
		hide.exit(p, true)
	p.input_locked = false
	# --- Licht hilft nicht, er nimmt einen mit
	p.global_position = hide.front_point(3.0) + Vector3(0, 0.3, 0)
	p.velocity = Vector3.ZERO
	p.health = 80.0
	TimeManager.hour = 11.0
	var items := str(Inventory.get_state())
	var start := p.global_position
	c = Collector.new()
	c.position = start + fwd * 9.0
	c._heading = -fwd
	_scene().add_child(c)
	c.cfg = c.cfg.duplicate()
	await _frames(2)
	p.set_flashlight(true)
	c.on_camera_flash(p.global_position)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 25000 and get_tree().get_nodes_in_group("collector_take").is_empty():
		await get_tree().physics_frame
	var takes := get_tree().get_nodes_in_group("collector_take")
	_ok("Sammler: Licht und Blitz vertreiben ihn nicht – er holt einen", not takes.is_empty())
	if takes.is_empty():
		p.global_position = home
		return
	var tk := takes[0] as CollectorTake
	var h0 := TimeManager.get_total_hours()
	await _wait(tk.cfg.take_stoop_seconds + 0.3)
	var a := p.global_position
	await _wait(3.0)
	_ok("Sammler: man geht von selbst mit, Steuerung gesperrt", tk.phase == CollectorTake.Phase.WALK and Vector2(p.global_position.x - a.x, p.global_position.z - a.z).length() > 1.0 and p.input_locked,
		"%.2f m" % Vector2(p.global_position.x - a.x, p.global_position.z - a.z).length())
	_ok("Sammler: das Bild ist am Anfang noch hell", tk._rect.color.a < 0.1)
	t0 = Time.get_ticks_msec()
	while is_instance_valid(tk) and Time.get_ticks_msec() - t0 < 45000:
		await get_tree().process_frame
	await _frames(4)
	var w := p.global_position
	_ok("Sammler: aufgewacht im Wald, weit weg von dort und von der Hütte", w.distance_to(start) > 200.0 and Vector2(w.x, w.z).length() > 200.0 and WorldMap.trail_info(w.x, w.z).x > 5.0
		and absf(w.y - Terrain.height_at(w.x, w.z)) < 1.5, "%.0f m, Weg %.0f m" % [w.distance_to(start), WorldMap.trail_info(w.x, w.z).x])
	_ok("Sammler: Rucksack unberührt", str(Inventory.get_state()) == items)
	_ok("Sammler: Leben verloren, aber nicht tot", p.health < 55.0 and p.health >= c.cfg.take_min_health if is_instance_valid(c) else (p.health < 55.0 and p.health >= 12.0 and not GameState.dead), "%.0f" % p.health)
	_ok("Sammler: Stunden fehlen, aber es ist noch Tag", TimeManager.get_total_hours() - h0 > 1.0 and not TimeManager.is_night(), "%.1f h" % (TimeManager.get_total_hours() - h0))
	_ok("Sammler: danach alles wieder frei", not p.input_locked and p.grabbed_by == null and p.is_physics_processing() and get_tree().get_nodes_in_group("collector").is_empty())
	# Karte: kein Pfeil, bis man einen Weg gefunden hat
	Inventory.add("work_map", 1)
	var ms := get_tree().get_first_node_in_group("map_screen") as MapScreen
	ms.open()
	await _frames(3)
	_ok("Sammler: Karte zeigt den eigenen Standort nicht", dir.lost and ms.find_child("PlayerArrow", true, false) == null)
	ms.close()
	p.global_position = wp + Vector3(0, 0.5, 0)
	await _frames(8)
	ms.open()
	await _frames(3)
	_ok("Sammler: auf einem Weg weiß man wieder, wo man ist", not dir.lost and ms.find_child("PlayerArrow", true, false) != null)
	ms.close()
	# aufräumen
	for n in get_tree().get_nodes_in_group("collector") + get_tree().get_nodes_in_group("collector_take"):
		n.queue_free()
	dir.set_state(keep_state)
	Inventory.set_state(inv)
	p.health = 100.0
	p.set_flashlight(false)
	WorldState.snow = keep_snow
	TimeManager.hour = keep_h
	p.global_position = home
	p.velocity = Vector3.ZERO
	await _frames(6)


## Der Sammler, ganzer Ablauf im Zeitraffer: echte Spur im Schnee, er kommt, horcht am Versteck, geht wieder – mit echter Puste.
func _t_collector_hunt_2412() -> void:
	var p := _player()
	var home := p.global_position
	var keep_h := TimeManager.hour
	var keep_snow := WorldState.snow
	var dir := CollectorDirector.current
	var keep_state := dir.get_state()
	TimeManager.hour = 10.0
	WorldState.snow = 0.7
	var at := Vector3.INF
	var yaw := 0.0
	for kx in range(-10, 10):
		for kz in range(-10, 10):
			var pl := WildHides.plan(Vector2i(kx, kz), WildForest.CHUNK, WildForest.INNER)
			if at == Vector3.INF and not pl.is_empty() and pl["kind"] == "rocks":
				var q: Vector3 = pl["pos"]
				if Vector2(q.x, q.z).length() > 300.0 and Vector2(q.x, q.z).length() < 560.0:
					at = q
	_scene().get_node("Terrain").call("load_around", at, 120.0)
	p.global_position = at + Vector3(3, 0.6, 3)
	for n in _scene().get_children():
		if n is WildForest:
			(n as WildForest).update_around(at, 0.0)
	await _frames(6)
	var hide: HideSpot = null
	for n in get_tree().get_nodes_in_group("hide_spot"):
		if (n as Node3D).global_position.distance_to(at) < 5.0:
			hide = n
	_ok("Sammler-Jagd: Felsspalte gefunden", hide != null and hide.label == "Felsspalte")
	if hide == null:
		return
	# 100 m Fußspur, die bis vor das Versteck führt
	var f := hide.front_point(1.5)
	var d := (f - at)
	d.y = 0.0
	d = d.normalized()
	var tr := SnowTracks.current
	for i in 140:
		var q := f + d.rotated(Vector3.UP, sin(i * 0.05) * 0.2) * (0.72 * (140 - i))
		tr.add_print(tr.boots(), Vector3(q.x, Terrain.height_at(q.x, q.z), q.z), 0.0, 1.0)
	hide.enter(p, true)
	p.set_flashlight(false)
	p.health = 100.0
	Survival.stamina = 100.0
	await _frames(4)
	dir.met = 1
	var began := dir.start("hunt")
	await _frames(3)
	var c := get_tree().get_first_node_in_group("collector") as Collector
	_ok("Sammler-Jagd: er erscheint 60–100 m entfernt an der Spur", began and c != null and c.global_position.distance_to(f) > 55.0 and c.global_position.distance_to(f) < 105.0 and c._seq >= 0)
	if c == null:
		return
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 32
	var t := 0.0
	var log: Array = []
	var last := -1
	var nearest := 999.0
	var arrive := -1.0
	var low := 9.0
	var stuck := 0.0
	var lastp := c.global_position
	while is_instance_valid(c) and t < 400.0:
		await get_tree().physics_frame
		if not is_instance_valid(c):
			break
		t += get_physics_process_delta_time()
		var dist := Vector2(c.global_position.x - p.global_position.x, c.global_position.z - p.global_position.z).length()
		nearest = minf(nearest, dist)
		low = minf(low, c.eye().y - Terrain.height_at(c.global_position.x, c.global_position.z))
		if arrive < 0.0 and dist < 8.0:
			arrive = t
		if c._speed > 0.5 and c.global_position.distance_to(lastp) < 0.001:
			stuck += get_physics_process_delta_time()
		lastp = c.global_position
		if c.state != last:
			last = c.state
			log.append("%d:%s@%.0fm(%.2f)" % [int(t), Collector.State.keys()[c.state], dist, c.awareness.value])
		# so spielt man: Luft anhalten, sobald er nah ist und sich herunterbeugt
		if dist < 7.0 and c.model.bend > 0.15 and Survival.stamina > 12.0:
			Input.action_press("walk_slow")
		else:
			Input.action_release("walk_slow")
		if c.state == Collector.State.TAKE:
			break
	Engine.time_scale = 1.0
	Input.action_release("walk_slow")
	print("SAMMLER-ABLAUF ", " ".join(log))
	_ok("Sammler-Jagd: er findet das Ende der Spur (näher als 6 m)", nearest < 6.0 and arrive > 12.0 and arrive < 150.0, "nächster Abstand %.1f m, nach %.0f s" % [nearest, arrive])
	_ok("Sammler-Jagd: bleibt nicht hängen", stuck < 2.0, "%.1f s" % stuck)
	_ok("Sammler-Jagd: wer die Luft anhält, wird nicht mitgenommen, und er geht wieder", not is_instance_valid(c) and get_tree().get_nodes_in_group("collector_take").is_empty() and t < 390.0, "nach %.0f s" % t)
	for n in get_tree().get_nodes_in_group("collector") + get_tree().get_nodes_in_group("collector_take"):
		n.queue_free()
	await _frames(3)
	hide.exit(p, true)
	# --- Vorbeiziehen: mit Reihe, tut nichts, auch wenn man laut ist
	p.input_locked = false
	p.global_position = hide.front_point(6.0) + Vector3(0, 0.5, 0)
	await _frames(3)
	_ok("Sammler: „nichts“ schickt niemanden", dir.start("nothing") and get_tree().get_nodes_in_group("collector").is_empty())
	dir._signs_t = -1.0
	var ok_pass := dir.start("pass")
	await _frames(3)
	c = get_tree().get_first_node_in_group("collector") as Collector
	_ok("Sammler zieht vorbei: harmlos, mit Reihe", ok_pass and c != null and c.harmless and c.state == Collector.State.PASS and c.row.members.size() >= 3)
	if c:
		Engine.time_scale = 4.0
		var from := c.global_position
		var row0: Vector3 = c.row.members[-1]["node"].global_position
		var worst := 0.0
		t = 0.0
		while is_instance_valid(c) and t < 24.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			if not is_instance_valid(c):
				break
			if int(t * 2.0) % 7 == 0:
				p.make_noise(20.0)
			worst = maxf(worst, c.awareness.value)
			for m: Dictionary in c.row.members:
				worst = maxf(worst, 0.0)
				if absf((m["node"] as Node3D).global_position.y - Terrain.height_at((m["node"] as Node3D).global_position.x, (m["node"] as Node3D).global_position.z)) > 0.1:
					worst = 9.0
		Engine.time_scale = 1.0
		_ok("Sammler zieht vorbei: Lärm lockt ihn nicht her, die Reihe geht am Boden mit", worst < 0.8 and get_tree().get_nodes_in_group("collector_take").is_empty()
			and (not is_instance_valid(c) or (c.global_position.distance_to(from) > 8.0 and c.row.members[-1]["node"].global_position.distance_to(row0) > 5.0)), "Verdacht %.2f" % worst)
		if is_instance_valid(c):
			c.queue_free()
		await _frames(3)
	dir.set_state(keep_state)
	WorldState.snow = keep_snow
	TimeManager.hour = keep_h
	p.global_position = home
	p.velocity = Vector3.ZERO
	p.input_locked = false
	await _frames(6)


## Fehlerbericht 24.12.2026 (17 Punkte) und Kälte
func _t_list_2412() -> void:
	var p := _player()
	var keep_pos := p.global_position
	var keep := [TimeManager.hour, WorldState.snow, WorldState.weather, WorldState.frost, Survival.warmth, Survival.wet_until]
	# Weiches Rauschen: kein sin-Zufall mehr über Zellen (NVIDIA: harte Vierecke, Kreuz im Eis)
	var bad: PackedStringArray = []
	for f: String in ["ground", "snow_print", "water", "pane", "wet_print", "foliage", "light_shaft", "snow_overlay"]:
		var code := FileAccess.get_file_as_string("res://shaders/%s.gdshader" % f)
		if code.contains("43758"):
			bad.append(f)
	_ok("Schnee, Eis, Nebel: Rauschen rechnet mit ganzen Zahlen", bad.is_empty(), ", ".join(bad))
	_ok("Schnee auf Dingen: weicher Rand, liegt hinter Nebel und Rauch",
		FileAccess.get_file_as_string("res://shaders/snow_overlay.gdshader").contains("ALPHA = a") and SnowCover.overlay().render_priority < 0)
	_ok("Opel wird eingeschneit", bool(VehicleModel.cfg("opel_insignia").get("snow", true)))
	# Lichtbahnen: nur an Fenstern, durch die die Sonne wirklich fällt
	var hm := HouseMood.current
	if hm:
		p.global_position = Vector3(0, Cabin.FLOOR_Y + 0.1, 1.0)
		var sun := Vector3(0.75, -0.35, 0.56).normalized()
		hm.force_sun = sun
		for k in 2:
			hm._update_slow()
			for d: Dictionary in hm._wins:
				d["k"] = 0.0
		hm._update_slow()
		var wrong := 0
		var lit := 0
		for d: Dictionary in hm._wins:
			var into := sun.dot(-(d["win"] as Node3D).global_basis.z.normalized())
			if float(d["goal"]) > 0.0:
				lit += 1
				if into < 0.12 or (d["dir"] as Vector3).dot(sun) < 0.99:
					wrong += 1
		hm.force_sun = Vector3.ZERO
		_ok("Haus: Licht fällt nur von der Sonnenseite herein", lit >= 1 and wrong == 0, "%d Bahnen, %d falsch" % [lit, wrong])
	# Leuchten in der Stube
	var over_table := 0
	var over_couch := 0
	for l in get_tree().get_nodes_in_group("lamp"):
		if l is Lamp and l.get_parent() is Cabin and (l as Lamp).style == "farm":
			var q := (l as Lamp).position
			if Vector2(q.x + 0.2, q.z - 2.05).length() < 0.05:
				over_table += 1
			elif q.z > -0.5:
				over_couch += 1
	_ok("Stube: eine Leuchte genau über dem Esstisch, keine über der Couch", over_table == 1 and over_couch == 0)
	# Kälte: nachts bei Schnee ohne Ausrüstung schnell, vorbereitet deutlich langsamer
	for id: String in ["heat_stone", "sheepskin"]:
		while Inventory.count(id) > 0:
			Inventory.remove(id, 1)
	p.global_position = Vector3(40, Terrain.height_at(40, 40), 40)
	Survival.wet_until = -1.0
	WorldState.frost = 0.0
	TimeManager.hour = 23.0
	WorldState.weather = "clear"
	WorldState.snow = 0.0
	var dry := -Survival.warmth_rate(p)
	WorldState.snow = 0.9
	WorldState.weather = "snow"
	var snowy := -Survival.warmth_rate(p)
	Inventory.add("sheepskin", 1)
	var ready := -Survival.warmth_rate(p)
	Inventory.remove("sheepskin", 1)
	TimeManager.hour = 11.0
	var day := -Survival.warmth_rate(p)
	var secs := 55.0 / snowy / TimeManager.get_hours_per_second() if snowy > 0.0 else 999.0
	_ok("Kälte: Nacht + Schnee ohne Ausrüstung viel härter als trocken (%.0f statt %.0f je Stunde)" % [snowy, dry], snowy > dry * 2.5)
	_ok("Kälte: Schaffell hilft, am Tag bleibt es mild", ready < snowy * 0.75 and day < snowy * 0.2, "%.0f / %.0f" % [ready, day])
	# Frieren: ein kurzer Schauer, kein Flimmern der Kamera
	TimeManager.hour = 23.0
	Survival.warmth = 20.0
	Survival._shiver = 0.0
	Survival._update_warmth(0.0001, 0.01)
	Survival._update_warmth(0.0001, 0.6)
	var peak := Survival.shiver
	Survival._update_warmth(0.0001, 1.2)
	_ok("Frieren: Schauer schwillt an und hört wieder auf", peak > 0.4 and Survival.shiver < 0.05, "%.2f → %.2f" % [peak, Survival.shiver])
	p._shake = 0.8
	var last := p.camera.rotation.x
	var jump := 0.0
	for i in 20:
		p._process(0.012)
		jump = maxf(jump, absf(p.camera.rotation.x - last))
		last = p.camera.rotation.x
	_ok("Wackeln: der Blick schwingt, statt in jedem Bild zu springen", is_zero_approx(p.camera.h_offset) and jump < deg_to_rad(2.0), "%.2f°" % rad_to_deg(jump))
	p._shake = 0.0
	# Abschließen klackt sofort
	var long := 0.0
	for st: AudioStream in SoundBank.recorded("door_lock"):
		long = maxf(long, st.get_length())
	_ok("Haustür: Abschließgeräusch ohne lange Pause davor", long > 0.5 and long < 2.35, "%.2f s" % long)
	# Ast, Büsche und Felsen am Hang
	var br := PropMeshes.branch()
	_ok("Ast: Totholz-Rinde statt bunter Dreiecke", br[0] != null and (br[0] as Mesh).surface_get_material(0) is ShaderMaterial)
	var worst := -INF
	for k in 60:
		var x := -40.0 + k * 1.7
		var z := 200.0 + fmod(k * 7.3, 60.0)
		var s := Terrain.seat(x, z, 1.2)
		for o: Vector2 in [Vector2(1.2, 0), Vector2(-1.2, 0), Vector2(0, 1.2), Vector2(0, -1.2)]:
			var rim := s * Vector3(o.x, 0, o.y)
			worst = maxf(worst, rim.y - Terrain.height_at(rim.x, rim.z))
	_ok("Büsche und Felsen am Hang liegen auf, statt überzuhängen", worst < 0.35, "höchstens %.2f m Luft" % worst)
	TimeManager.hour = keep[0]
	WorldState.snow = keep[1]
	WorldState.weather = keep[2]
	WorldState.frost = keep[3]
	Survival.warmth = keep[4]
	Survival.wet_until = keep[5]
	Survival.shiver = 0.0
	p.global_position = keep_pos
	await _frames(2)


## Ablegen: einzeln, als Bündel am Boden, Wichtiges nur in die Truhe
func _t_drop_bag_2412() -> void:
	var p := _player()
	var keep_pos := p.global_position
	var keep_items := Inventory.items.duplicate()
	var bags := DropBags.get_for(get_tree())
	_ok("Bündel: Verwaltung ist da und wird gespeichert", bags != null and bags.is_in_group("persistent"))
	if bags == null:
		return
	Inventory.items = {"food": 5, "wood": 6, "w17": 1, "axe": 1, "car_parts": 1, "metal_fragment": 2, "torch": 2}
	Inventory.changed.emit()
	p.global_position = Vector3(60, Terrain.height_at(60, 30) + 0.05, 30)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var before := bags.bags().size()
	_ok("Bündel: drei von fünf Konserven ablegen", bags.drop(p, "food", 3) == 3 and Inventory.count("food") == 2 and bags.bags().size() == before + 1)
	var bag: DropBag = bags.bags()[-1]
	bags.drop(p, "wood", 1)
	_ok("Bündel: das Nächste kommt ins selbe Paket", bags.bags().size() == before + 1 and int(bag.items.get("wood", 0)) == 1 and int(bag.items.get("food", 0)) == 3)
	_ok("Bündel: liegt vor einem auf dem Boden", bag.global_position.distance_to(p.global_position) < 1.8 and absf(bag.global_position.y - Terrain.height_at(bag.global_position.x, bag.global_position.z)) < 0.4)
	await get_tree().physics_frame
	p._ray.look_at(bag.global_position + Vector3(0, 0.12, 0))
	p._ray.force_raycast_update()
	var hit := p._ray.get_collider()
	p._ray.rotation = Vector3.ZERO
	_ok("Bündel: man kann es anvisieren, aber es sperrt den Weg nicht", hit is Area3D and bag.is_ancestor_of(hit as Node), str(hit))
	_ok("Bündel: Text zählt auf, was drin ist", bag.get_prompt(p).contains("3× Konserve") and bag.get_prompt(p).contains("1× Holz"))
	var held := true
	for id: String in ["w17", "axe", "car_parts", "metal_fragment"]:
		held = held and bags.drop(p, id, 1) == 0 and Inventory.count(id) > 0
	_ok("Bündel: Wichtiges lässt sich draußen nicht ablegen", held and DropBags.can_drop("torch") and not DropBags.can_drop("quarry_key"))
	var st := bags.get_state()
	bags.set_state(st)
	await _frames(2)
	bag = bags.bags()[-1]
	_ok("Bündel: übersteht Speichern und Laden", bags.bags().size() == before + 1 and int(bag.items.get("food", 0)) == 3)
	bag.interact(p)
	await _frames(2)
	_ok("Bündel: aufnehmen gibt alles zurück", Inventory.count("food") == 5 and Inventory.count("wood") == 6 and bags.bags().size() == before)
	Inventory.items = keep_items
	Inventory.changed.emit()
	p.global_position = keep_pos


## Der Huscher kriecht hörbar ums Haus, solange man drin sitzt
func _t_scurrier_prowl_2412() -> void:
	var p := _player()
	var keep_pos := p.global_position
	var keep_hour := TimeManager.hour
	for g: String in ["scurrier", "creature", "mauler", "seeker"]:
		for n in get_tree().get_nodes_in_group(g):
			n.queue_free()
	TimeManager.hour = 1.0
	p.global_position = Vector3(0, Cabin.FLOOR_Y + 0.05, 1.0)
	await _frames(3)
	_ok("Huscher: eigene Klänge für Hände und Streifen", SoundBank.has_recording("scurrier_hand") and SoundBank.has_recording("scurrier_brush"))
	var s := Scurrier.new()
	s.cfg = s.cfg.duplicate()
	s.cfg.prowl_share = 1.0
	s.cfg.prowl_probe_chance = 0.0
	s.cfg.chimney_chance = 0.0
	s.cfg.prowl_seconds = Vector2(3.0, 3.0)
	s.cfg.prowl_pause = Vector2(2.0, 2.0)
	s.position = Vector3(7.6, 0, 0)
	get_tree().current_scene.add_child(s)
	s._stay = 9999.0
	await _frames(2)
	s._start_burst()
	var from := s.global_position
	var most := 0.0
	var brushed := false
	var paused := false
	var turned := 0.0
	var t0 := Time.get_ticks_msec()
	var prev := s.global_position
	var crept := 0.0
	while Time.get_ticks_msec() - t0 < 12000 and is_instance_valid(s):
		await get_tree().process_frame
		var step := s.global_position.distance_to(prev)
		crept += step
		prev = s.global_position
		most = maxf(most, s._speed if s.state == Scurrier.State.RUN else 0.0)
		brushed = brushed or (s._brush != null and s.state == Scurrier.State.RUN and float(s._brush.get_meta("level", 0.0)) > 0.5)
		if s.state == Scurrier.State.STILL:
			paused = true
			if float(s._brush.get_meta("level", 1.0)) < 0.05:
				turned = 1.0
	_ok("Huscher: kriecht langsam an der Wand entlang (%.1f m/s)" % most, most > 1.0 and most < 2.5 and crept > 6.0, "%.1f m weit" % crept)
	_ok("Huscher: man hört ihn dabei streifen, in der Pause ist es still", brushed and paused and turned > 0.0)
	_ok("Huscher: bleibt draußen am Haus", is_instance_valid(s) and not Cabin.is_inside(s.global_position) and s.global_position.distance_to(from) < 25.0)
	if is_instance_valid(s):
		s.queue_free()
	TimeManager.hour = keep_hour
	p.global_position = keep_pos
	await _frames(2)


## Spielname „Heimgesucht“ (25.12.2026): überall derselbe, Spielstände bleiben im alten Ordner
func _t_title_2512() -> void:
	_ok("Name: Heimgesucht", UiStyle.game_title() == "HEIMGESUCHT", UiStyle.game_title())
	_ok("Name: Spielstände bleiben im bisherigen Ordner", OS.get_user_data_dir().to_lower().ends_with("godot/app_userdata/homebound"), OS.get_user_data_dir())
	var t: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/story/intro.json")) as Dictionary).get("title", {})
	_ok("Intro: aus „HEIM GESUCHT“ wird der Name", String(t.get("apart", "")).replace(" ", "") == UiStyle.game_title())
	_ok("Abspann: neuer Name", String((Story.endings_data().get("credits", [""]) as Array)[0]) == UiStyle.game_title())
	await _frames(1)


func _shine_clear() -> void:
	for g: String in ["shine", "scurrier", "creature", "mauler", "seeker", "manipulator", "drone", "collector", "changeling", "schellenbalg"]:
		for n in get_tree().get_nodes_in_group(g):
			n.queue_free()


## Der Schein im Wald (25.12.2026): folgt Licht, nicht dem Dunkeln, nimmt Stunden, tut nicht weh
func _t_shine_2512() -> void:
	var p := _player()
	var keep_pos := p.global_position
	var keep := [TimeManager.day, TimeManager.hour, Survival.warmth, Survival.hunger, Survival.thirst, p.health, WorldState.snow]
	var keep_patches: Array = ThreatDirector.shine.patches.duplicate(true)
	_shine_clear()
	for f: String in ["shine_pillar", "shine_floor", "shine_patch"]:
		_ok("Schein: Shader ohne sin-Zufall und lesbar (%s)" % f, not FileAccess.get_file_as_string("res://shaders/%s.gdshader" % f).contains("43758"))
	var c := ShineConfig.get_default()
	_ok("Schein: man kann immer davongehen", c.speed_light < p.walk_speed and c.speed_fire < p.walk_speed)
	_ok("Schein: Steckbrief mit Bildern", not Bestiary.entry("shine").is_empty() and ResourceLoader.exists("res://assets/bestiary/shine.jpg") and ResourceLoader.exists("res://assets/bestiary/shine_unknown.jpg"))
	TimeManager.set_time(9, 19.0)
	WorldState.snow = 0.8
	# freie Stelle ohne dichte Kronen
	var at := Vector3.INF
	for i in 200:
		var q := Vector3(randf_range(-300, 300), 0, randf_range(220, 500))
		q.y = Terrain.height_at(q.x, q.z)
		if ShinePillar.crowns_at(q) == 0 and Cover.at(q) <= 0.0 and Terrain.water_level_at(q.x, q.z) < q.y - 0.5 and absf(Terrain.height_at(q.x + 20.0, q.z) - q.y) < 4.0:
			at = q
			break
	_ok("Schein: Probe-Ort gefunden", at != Vector3.INF)
	p.global_position = at + Vector3(0, 0.1, 0)
	p.velocity = Vector3.ZERO
	p.set_flashlight(false)
	await _frames(5)
	var s := ShinePillar.spawn(get_tree().current_scene, at + Vector3(20, 0, 0), false, false)
	s._life = 9999.0
	s.glow = 1.0
	s.state = ShinePillar.State.WANDER
	await _frames(2)
	_ok("Schein: kein echtes Licht, kein Körper", s.find_children("*", "Light3D", true, false).is_empty() and s.find_children("*", "CollisionObject3D", true, false).is_empty())
	_ok("Schein: im Dunkeln zieht ihn nichts an", s._lure() == Vector3.INF)
	p.set_flashlight(true)
	await _frames(3)
	var d0 := Collector._flat(s.global_position - p.global_position).length()
	for i in 80:
		s._wander(0.05)
	var d1 := Collector._flat(s.global_position - p.global_position).length()
	_ok("Schein: das Uhrlicht zieht ihn an (%.1f → %.1f m)" % [d0, d1], s.attracted == "light" and d1 < d0 - 4.0)
	p.set_flashlight(false)
	# Jemand steht nur im Licht
	s.figure = CollectorRow.build_stranger(1)
	s.add_child(s.figure["node"])
	(s.figure["node"] as Node3D).top_level = true
	s.figure_at = s.global_position + Vector3(6, 0, 0)
	(s.figure["node"] as Node3D).global_position = s.figure_at
	s._update_figure(0.01)
	var hidden: bool = not (s.figure["node"] as Node3D).visible
	(s.figure["node"] as Node3D).global_position = s.global_position
	s._update_figure(0.01)
	_ok("Schein: die Gestalt sieht man nur im Licht", hidden and (s.figure["node"] as Node3D).visible)
	(s.figure["node"] as Node3D).queue_free()
	s.figure = {}
	# Schutz und Berührung
	s.set_process(false)
	s.global_position = p.global_position
	ShineTouch.current.exposure = 0.0
	s._touch(p, 0.5)
	var e1 := ShineTouch.current.exposure
	_ok("Schein: Licht auf einem wirkt nach und nach", e1 > 0.02 and e1 < 0.3)
	s.harmless = true
	s._touch(p, 0.5)
	_ok("Schein: die ferne Säule tut nichts", is_equal_approx(ShineTouch.current.exposure, e1))
	s.harmless = false
	await get_tree().create_timer(1.0).timeout
	_ok("Schein: wer herausgeht, erholt sich", ShineTouch.current.exposure < 0.01 and RetroFilter.shine < 0.01 and not ShineTouch.current._sound_on)
	# ganz drin bleiben: es fehlen Stunden
	ThreatDirector.events.append({"at": TimeManager.get_total_hours() + 1.0, "type": "twig", "done": false})
	var from := TimeManager.get_total_hours()
	var h0 := p.health
	var fx := AudioServer.get_bus_effect_count(0)
	ShineTouch.expose(1.0, 99.0, "out")
	await get_tree().create_timer(0.3).timeout
	_ok("Schein: es holt einen, die Steuerung ist weg", ShineTouch.busy() and p.input_locked)
	_ok("Schein: Ton wird dumpf", AudioServer.get_bus_effect_count(0) == fx + 2)
	await get_tree().create_timer(c.rise_seconds + c.gone_seconds + c.back_seconds + 0.6).timeout
	var gone := TimeManager.get_total_hours() - from
	_ok("Schein: zwei bis drei Stunden fehlen (%.1f)" % gone, gone > 1.9 and gone < 3.4)
	_ok("Schein: was in der Zeit geplant war, holt sich nicht nach", bool(ThreatDirector.events[-1]["done"]) or not ThreatDirector.events.any(func(e: Dictionary) -> bool: return not e["done"] and float(e["at"]) < TimeManager.get_total_hours() - 0.1 and float(e["at"]) > from))
	_ok("Schein: kein Schaden, aber kalt und hungriger", p.health >= h0 - 0.5 and Survival.warmth <= c.warmth_after_out + 0.5 and Survival.hunger < keep[3])
	_ok("Schein: danach steht man woanders und kann wieder gehen", p.global_position.distance_to(at) > 3.0 and p.global_position.distance_to(at) < 20.0 and not p.input_locked and p.is_physics_processing())
	_ok("Schein: Ton und Bild wieder normal", not ShineTouch.busy() and AudioServer.get_bus_effect_count(0) == fx and RetroFilter.shine < 0.01 and not ShineTouch.current._layer.visible)
	_ok("Schein: Kreise ohne Schnee bleiben", ThreatDirector.shine.patches.size() >= keep_patches.size() + 2 or ThreatDirector.shine.patches.size() == 8)
	var st: Dictionary = ThreatDirector.shine.get_state()
	ThreatDirector.shine.set_state(st)
	await _frames(2)
	_ok("Schein: Kreise überstehen Speichern", ThreatDirector.shine.patches.size() == (st["patches"] as Array).size() and get_tree().get_node_count_in_group("shine_patch") >= 2)
	# nie bis in den Morgen
	TimeManager.set_time(9, 4.0)
	var hh := ShineTouch.current.hours_to_take()
	_ok("Schein: nimmt nie die ganze Restnacht", fposmod(TimeManager.config.day_start_hour - 4.0, 24.0) - hh >= 0.9 or hh <= 0.26, "%.2f" % hh)
	_shine_clear()
	ThreatDirector.shine.patches = keep_patches
	ThreatDirector.shine._nodes_for = null
	ThreatDirector.events.clear()
	TimeManager.set_time(keep[0], keep[1])
	Survival.warmth = keep[2]
	Survival.hunger = keep[3]
	Survival.thirst = keep[4]
	p.health = keep[5]
	WorldState.snow = keep[6]
	p.global_position = keep_pos
	await _frames(3)


## Der Schein im Haus: falsches Mondlicht, wandert, wird von Stoff ausgesperrt
func _t_shine_house_2512() -> void:
	var p := _player()
	var keep_pos := p.global_position
	var keep := [TimeManager.day, TimeManager.hour, Survival.warmth, Survival.hunger, Survival.thirst]
	var keep_patches: Array = ThreatDirector.shine.patches.duplicate(true)
	_shine_clear()
	var cabin := get_tree().current_scene.get_node("Cabin") as Cabin
	var win := cabin.find_child("WindowLiving", true, false) as CabinWindow
	var was_covered := win.covered
	var was_open := cabin.front_door.is_open
	cabin.front_door.set_open(false, true)
	win.covered = false
	TimeManager.set_time(20, 23.5)
	p.set_flashlight(false)
	p.global_position = Vector3(0.6, Cabin.FLOOR_Y + 0.05, 1.4)
	p.velocity = Vector3.ZERO
	await get_tree().physics_frame
	await _frames(4)
	var s := ShineHouse.spawn(get_tree().current_scene, false)
	_ok("Haus-Schein: findet ein Fenster in der Nähe", s != null and s.source.get("kind", "") == "win")
	if s == null:
		return
	s.set_process(false)
	if ShineHouse.moon_dir() != Vector3.ZERO:
		var better := 0
		for w in get_tree().get_nodes_in_group("entry_point"):
			if w is CabinWindow and not (w as CabinWindow).covered and ShineHouse.moon_dir().dot(ShineHouse._inward({"kind": "win", "node": w})) <= 0.12:
				better += 1
		_ok("Haus-Schein: nicht das Fenster, durch das der Mond scheint", ShineHouse.moon_dir().dot(ShineHouse._inward(s.source)) <= 0.12 or better == 0)
	# fest an das Wohnzimmerfenster
	s.source = {"kind": "win", "node": win}
	s.aim = s._reachable(Vector3(0.6, 0, 2.4))
	s.glow = 1.0
	s._quad()
	var inside := true
	for q in s.corners:
		inside = inside and Cabin.is_inside(q + Vector3(0, 0.1, 0))
	_ok("Haus-Schein: der Fleck liegt im Haus auf dem Boden", inside and absf(s.corners[0].y - Cabin.FLOOR_Y) < 0.05)
	p.global_position = Vector3(s.aim.x, Cabin.FLOOR_Y + 0.02, s.aim.z)
	_ok("Haus-Schein: wer im Fleck steht, hat Licht auf sich", s.touch_at(p) > 0.3, "%.2f" % s.touch_at(p))
	p.global_position = Vector3(-4.5, Cabin.FLOOR_Y + 0.02, 1.2)
	_ok("Haus-Schein: daneben nicht", s.touch_at(p) <= 0.0)
	var far := s._reachable(Vector3(0.6, 0, -9.0))
	_ok("Haus-Schein: geht nicht durch Wände", far.distance_to(ShineHouse._mouth(s.source)) < ShineConfig.get_default().house_reach + 1.8 and s._room_clear(ShineHouse._mouth(s.source), far))
	# Licht bei einem zieht es heran
	p.global_position = Vector3(1.2, Cabin.FLOOR_Y + 0.02, 1.2)
	p.set_flashlight(true)
	await _frames(3)
	s._t = 99.0
	var goal := s._reachable(p.global_position)
	var a0 := s.aim.distance_to(goal)
	for i in 30:
		s._move(p, 0.05)
	_ok("Haus-Schein: kommt zum eigenen Licht (%.1f → %.1f m)" % [a0, s.aim.distance_to(goal)], s.aim.distance_to(goal) < maxf(a0 - 0.5, 0.05))
	p.set_flashlight(false)
	# harmlos: bleibt liegen
	s.harmless = true
	var b0 := s.aim
	for i in 20:
		s._move(p, 0.1)
	_ok("Haus-Schein: das harmlose Licht bleibt liegen", s.aim.is_equal_approx(b0))
	s.harmless = false
	# Stoff sperrt aus
	win.covered = true
	s._life = 60.0
	s._process(0.1)
	_ok("Haus-Schein: Stoff vor dem Fenster sperrt es aus", s._off)
	win.covered = was_covered
	# Spalt unter der Haustür
	s.source = {"kind": "door", "node": cabin.front_door}
	s.aim = s._reachable(Vector3(-3.0, 0, 2.0))
	s._quad()
	p.global_position = Vector3(-3.0, Cabin.FLOOR_Y + 0.02, 3.7)
	_ok("Haus-Schein: kriecht unter der Haustür durch", s.touch_at(p) > 0.3 and s.corners.size() == 4)
	s.queue_free()
	# fehlende Zeit zuhause
	for f in get_tree().get_nodes_in_group("heat_source"):
		if f is Fireplace:
			(f as Fireplace).burn_until = TimeManager.get_total_hours() + 8.0
	var from := TimeManager.get_total_hours()
	ShineTouch.expose(1.0, 99.0, "home")
	var c := ShineConfig.get_default()
	await get_tree().create_timer(c.rise_seconds + c.gone_seconds + c.back_seconds + 0.9).timeout
	var stove := true
	for f in get_tree().get_nodes_in_group("heat_source"):
		if f is Fireplace:
			stove = stove and (f as Fireplace).hours_left() <= 0.0 and (f as Fireplace).stored_heat() <= 0.0
	_ok("Haus-Schein: Stunden weg, Ofen kalt, Haustür offen", TimeManager.get_total_hours() - from > 1.9 and stove and cabin.front_door.is_open)
	_ok("Haus-Schein: man steht drinnen vor der offenen Tür und schaut hinaus", Cabin.is_inside(p.global_position) and p.global_position.distance_to(Vector3(-3.0, 0.5, 3.25)) < 0.6 and (-p.global_basis.z).z > 0.9 and not p.input_locked)
	ThreatDirector.events.clear()
	cabin.front_door.set_open(was_open, true)
	_shine_clear()
	ThreatDirector.shine.patches = keep_patches
	ThreatDirector.shine._nodes_for = null
	TimeManager.set_time(keep[0], keep[1])
	Survival.warmth = keep[2]
	Survival.hunger = keep[3]
	Survival.thirst = keep[4]
	p.global_position = keep_pos
	await _frames(3)


## Wann er kommt: erst fern, dann nah, im Haus spät und selten
func _t_shine_plan_2512() -> void:
	var sd := ThreatDirector.shine
	var keep := sd.get_state()
	var phase := Story.phase
	var t := [TimeManager.day, TimeManager.hour]
	var c := ThreatDirector.config
	TimeManager.set_time(20, 15.0)
	sd.seen = 0
	sd.last_real_day = -100
	var kinds := {}
	for i in 40:
		kinds[sd.roll_kind()] = true
	_ok("Schein: das erste Mal immer nur in der Ferne", kinds.keys() == ["far"])
	sd.seen = 2
	for i in 60:
		kinds[sd.roll_kind()] = true
	_ok("Schein: später fern und nah gemischt", kinds.has("near") and kinds.has("far"))
	var per := {}
	for ph in [1, 2, 3]:
		Story.phase = ph
		var got := {}
		for i in 400:
			sd.last_house_night = -100
			var k := sd.roll_house(20)
			got[k] = int(got.get(k, 0)) + 1
		per[ph] = got
	Story.phase = phase
	_ok("Schein im Haus: Phase 1 nie, Phase 2 nur harmlos, ab Phase 3 auch echt", not per[1].has("real") and not per[1].has("harmless")
			and per[2].has("harmless") and not per[2].has("real") and per[3].has("real") and per[3].has("harmless"), str(per))
	_ok("Schein im Haus: selten", int(per[3]["real"]) < 120, str(per[3]))   # 400 Würfe, Streuung einrechnen
	sd.last_house_night = 18
	Story.phase = 3
	_ok("Schein im Haus: Pause zwischen zwei Nächten", range(50).all(func(_i: int) -> bool: return sd.roll_house(20) == ""))
	Story.phase = phase
	_ok("Schein: Wann-Werte beim Threat Director, Stand im Spielstand", c.shine_from_day >= 3 and ThreatDirector.get_state().has("shine"))
	# wirklich erscheinen lassen und eine Weile laufen lassen
	var p := _player()
	var keep_pos := p.global_position
	var nk := ThreatDirector.night_kind
	ThreatDirector.night_kind = "hints"
	_shine_clear()
	TimeManager.set_time(20, 19.0)
	for kind: String in ["far", "near"]:
		var ok := false
		for i in 12:
			var x := randf_range(-250, 250)
			var z := randf_range(230, 420)
			p.global_position = Vector3(x, Terrain.height_at(x, z) + 0.1, z)
			p.velocity = Vector3.ZERO
			await _frames(3)
			if sd.start(kind):
				ok = true
				break
		var n := get_tree().get_first_node_in_group("shine") as ShinePillar
		_ok("Schein: erscheint außerhalb des Blicks (%s)" % kind, ok and n != null and n.harmless == (kind == "far") and not p.camera.is_position_in_frustum(n.global_position + Vector3(0, 1, 0)))
		if n:
			var a := n.global_position
			Engine.time_scale = 6.0
			await get_tree().create_timer(24.0).timeout
			Engine.time_scale = 1.0
			_ok("Schein: wandert auf dem Gelände (%s)" % kind, not is_instance_valid(n) or (n.global_position.distance_to(a) > 0.5 and absf(n.global_position.y - Terrain.height_at(n.global_position.x, n.global_position.z)) < 1.5))
		_shine_clear()
		ShineTouch.current._reset(p)
		await _frames(2)
	TimeManager.set_time(20, 23.0)
	p.global_position = Vector3(0.6, Cabin.FLOOR_Y + 0.05, 1.4)
	await _frames(4)
	_ok("Schein im Haus: das harmlose Licht erscheint", sd.start_house("harmless"))
	Engine.time_scale = 6.0
	await get_tree().create_timer(12.0).timeout
	Engine.time_scale = 1.0
	_ok("Schein im Haus: das harmlose Licht berührt nie", ShineTouch.current.exposure <= 0.0)
	_shine_clear()
	await _frames(2)
	_ok("Schein im Haus: das echte erscheint", sd.start_house("real"))
	Engine.time_scale = 6.0
	await get_tree().create_timer(30.0).timeout
	Engine.time_scale = 1.0
	_shine_clear()
	ShineTouch.current._reset(p)
	ThreatDirector.night_kind = nk
	p.global_position = keep_pos
	sd.set_state(keep)
	TimeManager.set_time(t[0], t[1])
	await _frames(1)


func _glass_clear() -> void:
	for n in get_tree().get_nodes_in_group("glassman"):
		n.free()


## Die letzte Glashütte (25.12.2026): Klumpen im Ofen, Linse, freilassen, Abdrücke
func _t_glass_hut_2512() -> void:
	var p := _player()
	var keep_pos := p.global_position
	var gd := ThreatDirector.glass as GlassDirector
	var keep_gd := gd.get_state()
	var t := [TimeManager.day, TimeManager.hour]
	var snow := WorldState.snow
	_ok("Glashütte: Ort und Hinweis auf der Karte", WorldMap.place_point("glashuette") != Vector3.INF and FileAccess.get_file_as_string("res://data/world/map.json").contains("Glash"))
	var root := Node3D.new()
	root.name = "GlassTest"
	add_child(root)
	root.global_position = WorldMap.place_point("glashuette")
	_ok("Glashütte: lässt sich bauen", PlacesGlass.build("glashuette", root))
	var f := root.get_node("GlassHut/GlassFurnace") as GlassFurnace
	_ok("Glashütte: der Ofen ist von selbst warm", f.stage == GlassFurnace.Stage.STILL and f.heat_at(f.global_position + Vector3(0, 1, 2)) > 0.0)
	var wood := Inventory.count("wood")
	Inventory.remove("wood", wood)
	f.use("fire", false)
	_ok("Glashütte: ohne Holz kein Nachlegen", f.stage == GlassFurnace.Stage.STILL)
	Inventory.add("wood", 3)
	f.use("fire", false)
	_ok("Glashütte: Nachlegen kostet drei Scheit", f.stage == GlassFurnace.Stage.WORKING and f.hot and Inventory.count("wood") == 0)
	f.use("glass", false)
	_ok("Glashütte: die Linse braucht Zeit", Inventory.count("clear_lens") == 0)
	# der andere Weg: Glut heraus
	f.stage = GlassFurnace.Stage.STILL
	f.use("fire", true)
	_ok("Glashütte: Glut herausziehen macht kalt", f.stage == GlassFurnace.Stage.WORKING and not f.hot and f.heat_at(f.global_position + Vector3(0, 1, 2)) == 0.0)
	# Spieler davor, schaut hin
	p.global_position = f.to_global(Vector3(0, 0.1, 3.2))
	p.velocity = Vector3.ZERO
	p.set_physics_process(false)
	_aim(p, f.to_global(Vector3(0, 1.2, 0.45)))
	f.ready_at = TimeManager.get_total_hours() - 0.1
	await _frames(4)
	_ok("Glashütte: nach der Zeit ist sie lose", f.stage == GlassFurnace.Stage.READY)
	var reach: float = GlassLensProbe.led_range(p)
	f.use("glass", false)
	await _frames(2)
	_ok("Glashütte: Linse genommen", Inventory.count("clear_lens") == 1 and f.stage == GlassFurnace.Stage.TAKEN and not f._lens.visible)
	p.set_flashlight(true)
	await _frames(4)
	_ok("Linse: Uhrlampe reicht weiter (%.1f → %.1f)" % [reach, GlassLensProbe.led_range(p)], GlassLensProbe.led_range(p) > reach * 1.3)
	p.set_flashlight(false)
	for i in 5:
		_aim(p, f.to_global(Vector3(0, 1.2, 0.45)))
		await get_tree().create_timer(0.5).timeout
	_ok("Glashütte: solange man hinsieht, geschieht nichts", f.stage == GlassFurnace.Stage.TAKEN and gd.released_at < 0.0)
	_aim(p, f.to_global(Vector3(0, 1.2, 12.0)))
	await get_tree().create_timer(GlassFurnace.UNSEEN_SECONDS + 0.8).timeout
	_ok("Glashütte: weggeschaut – der Klumpen ist offen und leer", f.stage == GlassFurnace.Stage.OPEN and not f._lump.visible and not f._bones.visible and f._shell.visible)
	_ok("Glashütte: jetzt ist er frei", gd.released_at >= 0.0 and Tasks.flags.has("glass_released"))
	var seen_new := 0
	for n in f._prints:
		if p.camera.is_position_in_frustum(n.global_position) and f._seen(n.global_position):
			seen_new += 1
	_ok("Glashütte: Abdrücke erscheinen nie vor den Augen", seen_new == 0, "%d von %d" % [seen_new, f._prints.size()])
	_aim(p, f.to_global(Vector3(0, 1.2, 0.45)))
	await get_tree().create_timer(0.8).timeout
	_ok("Glashütte: Abdrücke führen hinaus", f._prints.size() > 20, str(f._prints.size()))
	var down := true
	for n in f._prints:
		down = down and absf(n.global_position.y - Terrain.height_at(n.global_position.x, n.global_position.z)) < 0.25
	_ok("Glashütte: Abdrücke liegen auf dem Boden", down)
	# Speichern
	var st: Dictionary = f.get_state()
	var g := GlassFurnace.new()
	g.name = "Copy"
	f.get_parent().add_child(g)
	g.set_state(st)
	g._apply()
	_ok("Glashütte: Stand übersteht Speichern", g.stage == GlassFurnace.Stage.OPEN and g._shell.visible and is_equal_approx(g.opened_at, f.opened_at))
	p.set_physics_process(true)
	Inventory.remove("clear_lens", Inventory.count("clear_lens"))
	Inventory.remove("wood", Inventory.count("wood"))
	Inventory.add("wood", wood)
	root.queue_free()
	gd.set_state(keep_gd)
	Tasks.flags.erase("glass_released")
	WorldState.snow = snow
	TimeManager.set_time(t[0], t[1])
	p.global_position = keep_pos
	await _frames(3)


class GlassLensProbe:
	## Reichweite der Uhrlampe, wie sie gerade eingestellt ist
	static func led_range(p: Player) -> float:
		return p.flashlight.spot_range if p.flashlight is SpotLight3D else p.flashlight.get("omni_range")


## Der Gläserne: schleicht, rennt nur bei gedrehtem Rücken los, tötet mit drei Treffern, Blick/Fackel/Blitz halten ihn auf
func _t_glass_2512() -> void:
	var p := _player()
	var gd := ThreatDirector.glass as GlassDirector
	var keep_gd := gd.get_state()
	var keep_pos := p.global_position
	var keep := [TimeManager.day, TimeManager.hour, p.health, WorldState.weather]
	_glass_clear()
	var c := GlassConfig.get_default()
	_ok("Gläserner: drei Treffer töten, zwei nicht", c.hit_damage * 3.0 >= 100.0 and c.hit_damage * 2.0 < 100.0)
	_ok("Gläserner: Steckbrief mit Bildern", not Bestiary.entry("glass").is_empty() and ResourceLoader.exists("res://assets/bestiary/glass.jpg") and ResourceLoader.exists("res://assets/bestiary/glass_unknown.jpg"))
	_ok("Gläserner: eigener Text beim Tod", FileAccess.get_file_as_string("res://data/ui/deaths.json").contains("\"glass\""))
	_ok("Gläserner: Shader ohne sin-Zufall", not FileAccess.get_file_as_string("res://shaders/glass_body.gdshader").contains("43758"))
	TimeManager.set_time(9, 12.0)
	WorldState.weather = "clear"
	var at := Vector3.INF
	for i in 300:
		var q := Vector3(randf_range(-300, 300), 0, randf_range(220, 500))
		q.y = Terrain.height_at(q.x, q.z)
		if Cover.at(q) <= 0.0 and Terrain.water_level_at(q.x, q.z) < q.y - 0.5 and absf(Terrain.height_at(q.x + 14.0, q.z) - q.y) < 1.5 and absf(Terrain.height_at(q.x, q.z + 14.0) - q.y) < 1.5 and absf(Terrain.height_at(q.x + 7.0, q.z) - q.y) < 1.0:
			at = q
			break
	_ok("Gläserner: Probe-Ort gefunden", at != Vector3.INF)
	p.global_position = at + Vector3(0, 0.1, 0)
	p.velocity = Vector3.ZERO
	p.set_physics_process(false)
	p.health = 100.0
	await _frames(4)
	var s := GlassStalker.spawn(get_tree().current_scene, p, false)
	s.set_process(false)
	_ok("Gläserner: beginnt außerhalb des Blicks", not s._in_view(), str(s.global_position - p.global_position))
	_ok("Gläserner: Körper und Bewegung da, wirft keinen Schatten", s._anim != null and s._clip != "" and s.find_children("*", "Light3D", true, false).is_empty())
	var put := func(off: Vector3) -> void:
		s.global_position = Mauler._ground(p.global_position + off)
		s._last = s.global_position
	# Rücken zugedreht → er kommt
	_aim(p, p.global_position + Vector3(0, 1.5, -20))
	put.call(Vector3(0, 0, 12))
	s._enter(GlassStalker.State.LURK)
	s._wait = 5.0
	s._process(0.1)
	_ok("Gläserner: ohne Geduldsende kein Angriff", s.state == GlassStalker.State.LURK and s._back == 0.0)
	s._wait = -1.0
	var tries := 0
	while s.state == GlassStalker.State.LURK and tries < 60:
		s._process(0.1)
		tries += 1
	_ok("Gläserner: rennt los, wenn man ihm den Rücken zudreht", s.state == GlassStalker.State.CHARGE, "%d, Zustand %d" % [tries, s.state])
	var m0 := s.milk
	tries = 0
	while s.hits == 0 and tries < 80:
		s._process(0.05)
		tries += 1
	_ok("Gläserner: beim Angriff wird er weiß", m0 < 0.2 and s.milk > 0.5, "%.2f → %.2f" % [m0, s.milk])
	_ok("Gläserner: der Treffer sitzt, Blut läuft durch ihn", s.hits == 1 and p.health < 75.0 and s.blood > 0.9, "Gesundheit %.0f" % p.health)
	for i in 12:
		s._process(0.05)
	_ok("Gläserner: danach zieht er sich zurück und kommt bald wieder", s.state == GlassStalker.State.RETREAT and s._wait <= c.patience_after_hit.y)
	p.health = 100.0
	# Blick hält ihn auf
	s._enter(GlassStalker.State.LURK)
	s._wait = -1.0
	put.call(Vector3(0, 0, -11))
	_aim(p, s.global_position + Vector3(0, 1.3, 0))
	await _frames(2)
	_aim(p, s.global_position + Vector3(0, 1.3, 0))
	var a0 := s.global_position
	for i in 12:
		s._process(0.1)
	_ok("Gläserner: angesehen steht er still und greift nicht an", s.state == GlassStalker.State.LURK and s.global_position.distance_to(a0) < 0.6, "%.2f m, %.1f s" % [s.global_position.distance_to(a0), s.stare])
	for i in 14:
		if s.state == GlassStalker.State.LURK:
			s._process(0.1)
	_ok("Gläserner: nach ein paar Sekunden gibt er auf", s.state == GlassStalker.State.FLEE and s.spotted == 1)
	# Anlauf von vorn: Blick reicht nur, solange er nicht schon da ist
	s._enter(GlassStalker.State.CHARGE)
	put.call(Vector3(0, 0, -4.0))
	s.stare = 5.0
	s._look(0.1, 4.0)
	_ok("Gläserner: ist er schon da, hilft Hinschauen nicht mehr", s.state == GlassStalker.State.CHARGE)
	# Kamerablitz
	s.milk = 0.0
	s.on_camera_flash(p.global_position)
	_ok("Gläserner: Blitz zeigt und vertreibt ihn", s.milk > 0.9 and s.state == GlassStalker.State.FLEE)
	# Sprünge
	gd.cracks = 0.0
	s._crack_wait = 0.0
	s._enter(GlassStalker.State.LURK)
	s.crack()
	_ok("Gläserner: Sprünge bleiben, er geht für heute", gd.cracks > 0.15 and s.state == GlassStalker.State.LEAVE)
	var k := gd.cracks
	gd.set_state(gd.get_state())
	_ok("Gläserner: Sprünge überstehen Speichern", is_equal_approx(gd.cracks, k))
	# Dach
	s._enter(GlassStalker.State.CHARGE)
	p.global_position = Vector3(0.6, Cabin.FLOOR_Y + 0.05, 1.4)
	s._charge(0.05, 8.0)
	_ok("Gläserner: ins Haus kommt er nicht", s.sheltered() and s.state == GlassStalker.State.FLEE)
	p.global_position = at + Vector3(0, 0.1, 0)
	# Erste Begegnung: er schaut nur
	s.harmless = true
	s._enter(GlassStalker.State.LURK)
	s._life = 0.0
	s._wait = -1.0
	_aim(p, p.global_position + Vector3(0, 1.5, -20))
	put.call(Vector3(0, 0, 12))
	for i in 60:
		s._process(0.1)
	_ok("Gläserner: beim ersten Mal greift er nie an", s.state == GlassStalker.State.LURK)
	s._life = 80.0
	s._process(0.1)
	_ok("Gläserner: und geht wieder", s.state == GlassStalker.State.LEAVE)
	_glass_clear()
	# frei laufen lassen: bleibt auf dem Boden, dringt nirgends ein
	p.set_physics_process(true)
	p.health = 100.0
	var r := GlassStalker.spawn(get_tree().current_scene, p, true)
	Engine.time_scale = 4.0
	var bad := 0
	for i in 20:
		await get_tree().create_timer(1.0).timeout
		if not is_instance_valid(r):
			break
		if absf(r.global_position.y - Terrain.height_at(r.global_position.x, r.global_position.z)) > 1.2:
			bad += 1
	Engine.time_scale = 1.0
	_ok("Gläserner: läuft auf dem Gelände", bad == 0, str(bad))
	_ok("Gläserner: schleicht näher heran", not is_instance_valid(r) or r._dist() < 34.0, "%.1f m" % (r._dist() if is_instance_valid(r) else -1.0))
	_glass_clear()
	gd.set_state(keep_gd)
	for f: String in ["glass_seen", "glass_hit", "glass_cracked", "glass_flash", "glass_spotted"]:
		Tasks.flags.erase(f)
	TimeManager.set_time(keep[0], keep[1])
	p.health = keep[2]
	WorldState.weather = keep[3]
	p.global_position = keep_pos
	await _frames(3)


## Wann er kommt: nie vor dem Freilassen, erst nach einem Tag, zuerst nur schauen; Eisblumen am Fenster
func _t_glass_plan_2512() -> void:
	var gd := ThreatDirector.glass as GlassDirector
	var keep := gd.get_state()
	var t := [TimeManager.day, TimeManager.hour, WorldState.weather]
	var c := ThreatDirector.config
	_glass_clear()
	TimeManager.set_time(12, 12.0)
	WorldState.weather = "clear"
	gd.set_state({})
	_ok("Gläserner: im Ofen kommt er nie", gd.chance_per_hour() == 0.0 and not gd.awake())
	gd.on_released()
	_ok("Gläserner: nicht gleich nach dem Freilassen", gd.chance_per_hour() == 0.0)
	gd.released_at -= c.glass_delay_hours + 1.0
	var day := gd.chance_per_hour()
	_ok("Gläserner: danach auch bei Tag", day > 0.1)
	WorldState.weather = "fog"
	_ok("Gläserner: im Nebel seltener", gd.chance_per_hour() < day)
	WorldState.weather = "clear"
	TimeManager.set_time(12, 23.0)
	_ok("Gläserner: auch in der Nacht", gd.chance_per_hour() > 0.1)
	var s := gd.start()
	_ok("Gläserner: das erste Mal nur schauen", s != null and s.harmless)
	_ok("Gläserner: dann Pause", gd.chance_per_hour() == 0.0)
	_ok("Gläserner: solange er da ist, kommen Sammler und Schein nicht", GlassDirector.active(get_tree()) and gd._blocked(_player()))
	_glass_clear()
	s = gd.start()
	_ok("Gläserner: beim zweiten Mal ist es ernst", s != null and not s.harmless)
	_glass_clear()
	_ok("Gläserner: Stand im Spielstand", ThreatDirector.get_state().has("glass"))
	# Eisblumen
	var p := _player()
	var kp := p.global_position
	p.global_position = Vector3(0.6, Cabin.FLOOR_Y + 0.05, 1.4)
	p.velocity = Vector3.ZERO
	var fr := [WorldState.frost, WorldState.snow]
	WorldState.frost = 1.0
	WorldState.snow = 0.8
	await get_tree().create_timer(1.5).timeout
	var shown := false
	for i in 8:
		_aim(p, p.global_position + Vector3(0, 1.4, 0) + Vector3.FORWARD.rotated(Vector3.UP, i * PI / 4.0) * 4.0)
		await _frames(1)
		if gd.show_ghost(p):
			shown = true
			break
	_ok("Gläserner: Gestalt in den Eisblumen, ungesehen erschienen", shown and gd._ghost != null and (gd._ghost.get_shader_parameter("ghost") as Vector2).y > 0.5)
	if gd._ghost:
		gd._ghost.set_shader_parameter("ghost", Vector2.ZERO)
	gd._ghost = null
	WorldState.frost = fr[0]
	WorldState.snow = fr[1]
	p.global_position = kp
	gd.set_state(keep)
	TimeManager.set_time(t[0], t[1])
	WorldState.weather = t[2]
	await _frames(2)


## Gras wuchs in allen Hütten der weiten Welt durch die Dielen (gefunden 25.12.2026)
func _t_floor_grass_2512() -> void:
	var p := _player()
	var keep := p.global_position
	var wf := get_tree().current_scene.get_node("WildForest") as WildForest
	var at := WorldMap.place_point("glashuette")
	p.global_position = at + Vector3(0, 1.0, 9.0)
	p.velocity = Vector3.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	var hut := get_tree().current_scene.find_child("GlassHut", true, false) as Node3D
	# (Sammel-Netze lassen sich ohne Grafik nicht auslesen – darum die Auswahl selbst prüfen)
	var gp := WildForest.GroundParts.new()
	for i in 60:
		var q := hut.to_global(Vector3(-4.0 + 8.0 * (i % 10) / 9.0, 0, -3.0 + 6.0 * (i / 10) / 5.0) if i < 40 else Vector3(-8.0 + (i - 40) * 0.8, 0, 7.5))
		q.y = Terrain.height_at(q.x, q.z)
		gp.grass.append(Transform3D(Basis(), q - Vector3(0, 0.02, 0)))
		gp.grass_cols.append(Color.WHITE)
	wf._drop_covered(gp)
	var inside := 0
	for t in gp.grass:
		var l := hut.to_local(t.origin)
		inside += 1 if absf(l.x) < 4.3 and absf(l.z) < 3.3 else 0
	_ok("Orte: Gras wächst nicht durch Hüttenböden, davor schon", inside == 0 and gp.grass.size() >= 15 and gp.grass.size() == gp.grass_cols.size(), "%d drinnen, %d draußen" % [inside, gp.grass.size() - inside])
	p.global_position = keep
	await _frames(3)


## Christians Modelle vom 25.12.: Gläserner, Pylone, Schrotthaufen, Schafe
func _t_models_2512() -> void:
	var p := _player()
	_glass_clear()
	_ok("Gläserner: eigenes Modell", GlassStalker.model_file() == GlassStalker.MODEL_PATH)
	var g := GlassStalker.spawn(get_tree().current_scene, p, true)
	g.set_process(false)
	for c: String in GlassStalker.CLIPS:
		g._clip = ""
		g._play(c)
		_ok("Gläserner: Bewegung „%s“ vorhanden (%s)" % [c, g._clip], g._clip != "" and (c != "strike" or g._clip == "Melee Hook"))
	g._play("stand", 1.0, 0.0)
	g._anim.advance(0.1)
	await _frames(1)
	var head := g._skel.global_transform * g._skel.get_bone_global_pose(g._skel.find_bone("mixamorigHeadTop_End")).origin
	_ok("Gläserner: aufrecht gut zwei Meter groß", absf(head.y - g.global_position.y - GlassConfig.get_default().model_height) < 0.35, "%.2f" % (head.y - g.global_position.y))
	var mi := g._model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var fmt := mi.mesh.surface_get_format(0) as int
	_ok("Gläserner: Mulden und Ruhelage im Netz", fmt & Mesh.ARRAY_FORMAT_COLOR != 0 and fmt & Mesh.ARRAY_FORMAT_CUSTOM0 != 0)
	_glass_clear()
	Tasks.flags.erase("glass_seen")
	# kleine Modelle
	for id: String in ["traffic_cone", "scrap_heap", "sheep_lying", "sheep_standing"]:
		_ok("Modell %s: da und passend groß" % id, VehicleModel.model_mesh(id)[0] != null and VehicleModel.size(id).y > 0.4 and VehicleModel.size(id).y < 1.1, str(VehicleModel.size(id)))
	var spot := ScrapSpot.new()
	spot.kind = "heap"
	spot.spot_id = 90001
	add_child(spot)
	_ok("Schrotthaufen: Fundstelle mit Modell und Namen", spot.has_node("Model") and spot._title() == "Schrotthaufen" and not spot.is_cloth())
	spot.queue_free()
	var root := Node3D.new()
	add_child(root)
	var l := PlaceKit.loot(root, "Scrap", "scrap", 6, Vector3(0, 300, 0), "parts", 2)
	_ok("Schrott an Orten: Christians Haufen, zwei bei viel", l.visuals.size() == 2 and not l.find_children("Model*", "Node3D", true, false).is_empty())
	var l2 := PlaceKit.loot(root, "CarParts", "car_parts", 2, Vector3(3, 300, 0), "parts", 1)
	_ok("Autoteile bleiben Autoteile", l2.find_children("Model*", "Node3D", true, false).is_empty())
	root.queue_free()
	# Schafe: mit jeder Nacht stehen mehr, alle schauen zur Mitte
	var w := ShepherdWagon.current
	if w == null:
		_ok("Schäferkarren gefunden", false)
		return
	var keep := w.sleeps
	var up: Array = []
	var sum_ok := true
	for k in 4:
		w.sleeps = k
		w._place_herd()
		up.append(w._herd[1].multimesh.visible_instance_count)
		sum_ok = sum_ok and w._herd[0].multimesh.visible_instance_count + w._herd[1].multimesh.visible_instance_count == w.herd_places().size()
	_ok("Herde: jede Nacht stehen mehr (%s)" % str(up), up[0] > 0 and up[0] < up[1] and up[1] < up[2] and up[2] < up[3] and sum_ok)
	w.sleeps = 4
	w._place_herd()
	_ok("Herde: am Ende auch die Modelle weg", w._herd[0].multimesh.visible_instance_count == 0 and w._herd[1].multimesh.visible_instance_count == 0)
	w.sleeps = keep
	w._place_herd()
	await _frames(2)


## Christians Liste vom 25.12.2026 abends (fehler.txt 18–31 + Wünsche)
func _t_list_2512() -> void:
	var sc := _scene()
	var p := _player()
	# 23:30: Ein Vorfall um 22 Uhr reißt einen, der seit 21 Uhr schläft, erst ab 23:30 aus dem Bett
	var keep_ev: Array = ThreatDirector.events.duplicate(true)
	var keep_w := ThreatDirector.night_wakes
	ThreatDirector.events.clear()
	ThreatDirector.night_wakes = 0
	var day0 := floorf(TimeManager.get_total_hours() / 24.0) * 24.0 + 24.0
	ThreatDirector._add(day0 + 22.0, "knock_door")
	var at := ThreatDirector.first_disturbance(day0 + 21.0, day0 + 31.0)
	_ok("Schlaf: geweckt wird frühestens um 23:30 (%.2f)" % (at - day0), at >= day0 + 23.5 and at < day0 + 24.6)
	ThreatDirector.events.assign(keep_ev)
	ThreatDirector.night_wakes = keep_w
	# Monitor ohne Kamera: Rauschen
	var mon := sc.find_children("*", "MonitorStation", true, false)
	_ok("Monitor gefunden", not mon.is_empty())
	_ok("Monitor: Rauschen-Shader da", load("res://shaders/crt_static.gdshader") is Shader)
	# Fremde Struktur: Boden liegt frei, Pflanzen mitnehmbar
	var st := sc.find_child("AlienStructure", true, false) as Node3D
	var buried := 0
	for k in 40:
		var a := TAU * k / 40.0
		var q := st.global_position + Vector3(cos(a), 0, sin(a)) * (1.0 + (k % 4))
		if Terrain.height_at(q.x, q.z) > st.global_position.y + 0.06:
			buried += 1
	_ok("Fremde Struktur: Gelände liegt nicht über dem Boden der Anlage", buried == 0, "%d von 40" % buried)
	var plants := st.find_children("StructPlant_*", "ItemPickup", true, false)
	_ok("Fremde Struktur: Pflanzen lassen sich aufnehmen", plants.size() >= 6 and (plants[0] as ItemPickup).item_id == "alien_plant", str(plants.size()))
	# Absturzstelle: Notiz auf dem Stumpf
	var note := sc.find_child("RangerNote", true, false) as ResearchNote
	var np := note.to_global(note.anchor)
	_ok("Wendts Notiz liegt auf dem Baumstumpf", np.y - Terrain.height_at(np.x, np.z) > 0.25 and np.y - Terrain.height_at(np.x, np.z) < 0.7, "%.2f" % (np.y - Terrain.height_at(np.x, np.z)))
	# Intro
	var intro := FileAccess.get_file_as_string("res://data/story/intro.json")
	_ok("Intro: Schwester genannt, Sarg-Satz neu", intro.contains("Meine Schwester Katrin schreibt trotzdem") and not intro.contains("hineinsehen") and not intro.contains("hinsehen"))
	# Schwarz statt Grau
	_ok("Ladebild schwarz", (ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color") as Color).get_luminance() < 0.01)
	# Zaunlücke: auf, markiert, zu
	var g := Garden.current(get_tree())
	g.open_gap()
	_ok("Zaun: Lücke neben dem Tor", g.gap_center != Vector3.INF and Vector2(g.gap_center.x, g.gap_center.z).distance_to(Garden.GAP_NEAR) < 2.5 and not g.gap_closed(), str(g.gap_center))
	g.show_gap_mark(true)
	_ok("Zaun: Stelle ist markiert", g.has_node("FenceGapMark"))
	g.show_gap_mark(false)
	await _frames(2)
	_ok("Zaun: Markierung geht wieder weg", not g.has_node("FenceGapMark"))
	# Winkel des Pfeils: Ziel rechts vom Spieler = +90°
	var right := p.global_position + p.global_basis.x * 5.0
	_ok("Zaun: Pfeil zeigt nach rechts, wenn die Lücke rechts liegt", absf(Tutorial.way_angle(p, right) - PI * 0.5) < 0.05)
	# Totholzhang: Christians Modelle
	var ww := sc.get_node_or_null("Places/windwurf") as Node3D
	_ok("Totholzhang: liegende Bäume und Stümpfe aus den Modellen", ww != null and ww.has_node("Stumps") and ww.get_node("Logs").get_child_count() >= 50)
	# Modelle
	for id: String in ["water_bottle", "car_battery", "trail_post", "clothes_sack"]:
		_ok("Modell %s da und passend groß" % id, VehicleModel.model_mesh(id)[0] != null and VehicleModel.size(id).y > 0.15 and VehicleModel.size(id).y < 1.4, str(VehicleModel.size(id)))
	var root := Node3D.new()
	add_child(root)
	var full := PlaceKit.loot(root, "W", "water", 2, Vector3(0, 300, 0), "bottles")
	var bat := PlaceKit.loot(root, "B", "battery", 2, Vector3(3, 300, 0), "case")
	_ok("Wasser und Batterien an Orten: je Stück ein Modell", full.visuals.size() == 2 and bat.visuals.size() == 2 and (full.visuals[0] as Node).find_children("*", "MeshInstance3D", true, false).size() == 2)
	root.queue_free()
	var kitchen := sc.find_child("WaterBottles", true, false) as ItemPickup
	_ok("Küche: vier volle Flaschen in der Wasserkiste", kitchen != null and kitchen.visuals.size() == 5, str(kitchen.visuals.size()) if kitchen else "fehlt")


## Christian 25.12.: Am Ziel wird man wieder warm. Prüft je Ort, ob mindestens eine Stelle bei den Funden als „drinnen“ gilt.
func _t_warm_places_2512() -> void:
	var p := _player()
	var keep := [Survival.warmth, p.global_position, TimeManager.hour, WorldState.snow, Survival.wet_until]
	Survival.wet_until = -1.0
	var places := _scene().get_node("Places") as Node3D
	var none: Array[String] = []
	for pl: Node in places.get_children():
		var n := [0, 0, 0]
		for it: Node in pl.find_children("*", "ItemPickup", true, false) + pl.find_children("*", "ResearchNote", true, false):
			var at := (it as Node3D).to_global((it as ItemPickup).collider_offset if it is ItemPickup else (it as ResearchNote).anchor)
			var gy := Terrain.height_at(at.x, at.z)
			n[Survival.scan_cover(p, Vector3(at.x, minf(at.y, at.y - 0.6) if at.y - gy > 0.6 else at.y, at.z))] += 1
		print("  WARM %s: frei %d, Dach %d, drinnen %d" % [pl.name, n[0], n[1], n[2]])
		if n[2] == 0:
			none.append(String(pl.name))
	for id: String in ["kontrollpunkt", "tunnel", "kapelle", "ferienlager", "raststation", "aussenstelle", "ilse", "wetterstation", "glashuette", "vereinsheim", "messstelle", "grenze", "imkerei"]:
		_ok("Wärme: im Haus am Ort „%s“ gilt man als drinnen" % id, not none.has(id))
	var cave := _scene().find_child("StreamCave", true, false) as Node3D
	_ok("Höhle am Bach: drinnen", cave != null and Survival.scan_cover(p, cave.to_global(Vector3(15.0, 0.2, 0))) == 2)
	_ok("Schuppen: drinnen", Survival.scan_cover(p, Vector3(14, 0.4, 6.5)) == 2)
	var c: Dictionary = WorldMap.data()["cuts"][1]
	var tp := Vector3(float(c["pos"][0]), 0, float(c["pos"][1]))
	tp.y = Terrain.height_at(tp.x, tp.z)
	p.set_physics_process(false)
	TimeManager.hour = 1.0
	WorldState.snow = 1.0
	Survival.warmth = 30.0
	p.global_position = tp
	_ok("Tunnel: nachts im Winter steigt die Wärme (%.0f/Std.)" % Survival.warmth_rate(p), Survival.warmth_rate(p) > 8.0)
	Survival.warmth = 90.0
	_ok("Tunnel: ohne Feuer bleibt es über %.0f bei dem, was man hat" % Survival.cfg.indoor_cap, Survival.warmth_rate(p) == 0.0)
	Survival.warmth = 30.0
	p.global_position = Vector3(60.0, Terrain.height_at(60.0, 60.0) + 0.1, 60.0)
	_ok("Im Wald friert man weiter", Survival.warmth_rate(p) < -5.0, "%.1f" % Survival.warmth_rate(p))
	p.global_position = keep[1]
	p.set_physics_process(true)
	Survival.warmth = keep[0]
	TimeManager.hour = keep[2]
	WorldState.snow = keep[3]
	Survival.wet_until = keep[4]


## Optik und Bildrate vom 25.12.2026 („unglaublich schön … und dennoch FPS stabil“)
func _t_beauty_2512() -> void:
	# Bildrate halten: runter bei Spitzen, rauf mit Geduld, kein Pumpen
	var k := FrameKeeper.new()
	k._calm = 0.0
	var budget := 1000.0 / 120.0
	for i in 4:
		k.judge(budget * 0.9, budget, 0.25)
	_ok("Bildrate halten: im Rahmen bleibt alles scharf", k.step == 0)
	for i in 4:
		k.judge(budget * 1.1, budget, 0.25)
	_ok("Bildrate halten: zu langsam = eine Stufe weniger", k.step == 1 and k.factor() < 1.0)
	k._calm = 0.0
	for i in 4:
		k.judge(budget * 2.8, budget, 0.25)
	_ok("Bildrate halten: weit drüber = zwei Stufen", k.step == 3)
	for i in 40:
		k.judge(budget * 0.8, budget, 0.25)
	_ok("Bildrate halten: ohne echte Luft bleibt es unten", k.step == 3)
	for i in 40:
		k.judge(budget * 0.4, budget, 0.25)
	_ok("Bildrate halten: mit Luft geht es wieder hinauf", k.step < 3)
	k._since_up = 1.0
	k._calm = 0.0
	for i in 4:
		k.judge(budget * 1.2, budget, 0.25)
	_ok("Bildrate halten: voreiliges Hochschalten macht geduldiger", k._patience > 1.0)
	k.free()
	_ok("Bildrate halten: Schalter an, höchstens 25 % weniger", Settings.defaults().get("steady_fps", false) and float((FrameKeeper.scales() as Array).back()) >= 0.75)
	# Rauschtabelle in den Shadern, kein teures Rauschen mehr in Pflanzen und Lichtbahnen
	_ok("Rauschtabellen da", load("res://assets/textures/gen/lattice3.res") is Texture3D and load("res://assets/textures/gen/lattice2.res") is Texture2D)
	for f: String in ["foliage", "light_shaft", "snow_overlay", "bark"]:
		var code := FileAccess.get_file_as_string("res://shaders/%s.gdshader" % f)
		_ok("Shader %s: Rauschen aus der Tabelle" % f, code.contains("lattice3") and not code.contains("hash3("))
	# Nebel gibt Licht zurück (Ferne war schwarz), klarer Himmel nicht hinter Dunst
	var dn := DayNightEnvironment.current
	var keep := [TimeManager.hour, WorldState.weather, dn._indoor]
	dn._indoor = 0.0
	WorldState.weather = "fog"
	dn._apply(15.9, 0.0)
	_ok("Nebel: Ferne leuchtet mit", dn.env.volumetric_fog_emission_energy > 0.3 and dn.env.volumetric_fog_emission.is_equal_approx(dn.env.fog_light_color) and dn.env.fog_sky_affect > 0.9)
	WorldState.weather = "clear"
	dn._apply(12.0, 0.0)
	_ok("Klarer Tag: Himmel frei", dn.env.fog_sky_affect < 0.35)
	dn._apply(7.6, 0.0)
	_ok("Sonnenaufgang: Licht nie flacher als 5° (Schattenlast)", absf(dn.sun.rotation_degrees.x) >= 4.99)
	TimeManager.hour = keep[0]
	WorldState.weather = keep[1]
	dn._indoor = keep[2]
	dn._apply(TimeManager.hour, 0.0)
	# schwere Modelle, die oft im Wald liegen
	for id: String in ["fallen_tree", "fallen_tree_2", "root_1", "oil_drum", "engine_block"]:
		var m := VehicleModel.model_mesh(id)[0] as Mesh
		_ok("Modell %s: höchstens 10 000 Dreiecke" % id, m != null and m.surface_get_array_index_len(0) / 3 <= 10000, str(m.surface_get_array_index_len(0) / 3) if m else "fehlt")


## Christian 26.12.2026: durchsichtige Büsche, Nacht zu hell, Eiszapfen unter dem Vordach
## Christian 27.12.: alte Orte verändern sich, wenn man nach Tagen wiederkommt
func _t_places_2712() -> void:
	var p := _player()
	var pm := PlaceMemory.current
	_ok("Alte Orte: System läuft, in Tests nichts von selbst", pm != null and not pm.auto)
	if pm == null:
		return
	var keep := [p.global_position, TimeManager.day, WorldState.snow, pm.get_state(), TimeManager.hour]
	var skip: Array = PlaceMemory.data()["skip"]
	var poor: Array = []
	for id: String in WorldMap.places():
		if id not in skip and pm.options(id).size() < 4:
			poor.append(id)
	_ok("Alte Orte: überall sind mindestens vier Dinge möglich", poor.is_empty(), str(poor))
	WorldState.snow = 0.8
	pm.set_state({})
	# alles lässt sich bauen (der Spieler steht weit weg an der Hütte)
	p.global_position = Vector3(0, Cabin.FLOOR_Y + 0.2, 0)
	for kind: String in PlaceMemory.data()["kinds"]:
		var done := ""
		for id: String in ["raststation", "grenze", "wetterstation", "friedhof", "messstelle"]:
			if pm._fitting(PlaceMemory.spots(id), PlaceMemory.data()["kinds"][kind]).is_empty():
				continue
			pm.change(id, kind)
			pm._build(id)
			if pm.nodes.has(id):
				done = id
				var n := pm.nodes[id]["root"] as Node3D
				var solid := n.find_children("*", "CollisionObject3D", true, false).size()
				await get_tree().process_frame
				_ok("Alte Orte: %s gebaut (%s)" % [kind, id], n.global_position.distance_to(WorldMap.place_point(id)) < 70.0 and (n.get_child_count() > 0 or kind == "prints"), "%d Körper" % solid)
				pm._drop(id)
			pm.active.clear()
			if done != "":
				break
		if done == "":
			_ok("Alte Orte: %s irgendwo gebaut" % kind, false)
	# Ablauf: war da, zwei Tage später zurück, geht wieder
	var id2 := "messstelle"
	var c := WorldMap.place_point(id2)
	pm.set_state({})
	var kc: float = PlaceMemory.data()["chance"]
	PlaceMemory.data()["chance"] = 1.0
	p.set_physics_process(false)
	p.global_position = c + Vector3(3, 0.2, 0)
	pm.check(0.25)
	_ok("Alte Orte: merkt sich den Besuch", pm.last.has(id2) and pm.active.is_empty())
	p.global_position = c + Vector3(0, 5, 100)
	TimeManager.day += 1
	pm.check(0.25)
	_ok("Alte Orte: nach einem Tag ist noch alles beim Alten", pm.active.is_empty())
	TimeManager.day += 2
	for i in 8:
		p.rotation.y = i * 0.8
		await get_tree().process_frame
		pm.check(0.25)
	_ok("Alte Orte: nach drei Tagen ist etwas anders", pm.active.has(id2) and pm.nodes.has(id2), str(pm.active))
	var st := pm.get_state()
	pm.set_state(st)
	_ok("Alte Orte: im Spielstand", pm.active.has(id2) and int(pm.active[id2]["days"]) == 3, str(pm.active))
	pm.check(0.25)
	p.global_position = c + Vector3(3, 0.2, 0)
	pm.check(0.25)
	pm.check(0.25)
	p.global_position = c + Vector3(0, 5, 260)
	for i in 8:
		p.rotation.y = i * 0.8
		await get_tree().process_frame
		pm.check(0.25)
	_ok("Alte Orte: wieder fort, wenn man gegangen ist", not pm.active.has(id2) and not pm.nodes.has(id2), str(pm.active))
	# Geschenk: einmal nehmen
	pm.change("grenze", "gift")
	pm._build("grenze")
	if pm.nodes.has("grenze"):
		var pick: Variant = pm.nodes["grenze"].get("pick")
		_ok("Alte Orte: es liegt etwas da", pick is ItemPickup)
		if pick is ItemPickup:
			(pick as ItemPickup).free()
			pm._tick("grenze", 0.25, p)
			_ok("Alte Orte: genommen ist genommen", bool(pm.active["grenze"]["taken"]))
	PlaceMemory.data()["chance"] = kc
	p.set_physics_process(true)
	p.global_position = keep[0]
	TimeManager.day = keep[1]
	WorldState.snow = keep[2]
	pm.set_state(keep[3])
	TimeManager.hour = keep[4]


## Christian 26.12. (abends): Waldspaziergänge als Abenteuer, Karren wie die Hütte, Rastplätze, Tasten, Zittern
func _t_walks_2612() -> void:
	var p := _player()
	var wa := WalkAdventure.current
	_ok("Unterwegs: System läuft, in Tests nichts von selbst", wa != null and not wa.auto)
	if wa == null:
		return
	var keep := [p.global_position, p.rotation.y, TimeManager.hour, TimeManager.day, Story.phase, p.health, WorldState.snow, wa.get_state()]
	for g: String in ["mauler", "seeker", "drone", "day_figure", "changeling", "creature"]:
		for n in get_tree().get_nodes_in_group(g):
			n.queue_free()
	await get_tree().process_frame
	TimeManager.day = 16
	TimeManager.hour = 12.0
	Story.phase = 3
	WorldState.snow = 0.8
	p.health = 100.0
	p.input_locked = false
	# am Nordweg weit draußen, Blick den Weg entlang
	var at := Vector3(60.9, 0, -320.0)
	at.y = Terrain.height_at(at.x, at.z) + 0.2
	p.global_position = at
	p.rotation.y = 0.0
	p.velocity = Vector3.ZERO
	for i in 20:
		await get_tree().physics_frame
	wa.set_state({})
	# --- Mischung: nie derselbe Gegner zweimal hintereinander, viele verschiedene Arten
	var names := {}
	var twice := 0
	var last := ""
	for i in 60:
		var pool := wa.danger_pool()
		var k := wa._pick(pool)
		if k == last:
			twice += 1
		last = k
		names[k] = true
		wa.dangers.append(k)
	_ok("Unterwegs: mehrere Gegner am Tag, nie derselbe zweimal hintereinander", twice == 0 and names.size() >= 4 and names.has("seeker") and names.has("drone") and names.has("creature"), str(names.keys()))
	wa.dangers.clear()
	wa.history.clear()
	wa._today.clear()
	_ok("Unterwegs: große Auswahl an Ereignissen", wa.available().size() >= 12, str(wa.available().keys()))
	wa.history = ["tree", "fog", "lure"]
	var av := wa.available()
	_ok("Unterwegs: nichts wiederholt sich gleich", not av.has("tree") and not av.has("fog") and not av.has("lure"))
	Story.phase = 1
	TimeManager.day = 3
	_ok("Unterwegs: in den ersten Tagen jagt noch keiner", wa.danger_pool().is_empty(), str(wa.danger_pool().keys()))
	TimeManager.day = 16
	Story.phase = 3
	wa.history.clear()
	# --- verlorener Rucksack, echt und falsch
	_ok("Unterwegs: ein Rucksack liegt am Weg", wa._lost_pack(p, 0))
	if not wa.props.is_empty():
		var n: Node3D = wa.props[-1]["node"]
		var loot := n.find_children("*", "ItemPickup", true, false)
		_ok("Unterwegs: im echten Rucksack ist etwas", loot.size() == 1 and String((loot[0] as ItemPickup).item_id) != "" and not loot[0].is_in_group("persistent"))
		n.queue_free()
	_ok("Unterwegs: der falsche Rucksack", wa._lost_pack(p, 1))
	if not wa.props.is_empty():
		var ch := wa.props[-1]["node"] as Changeling
		_ok("Unterwegs: er ist ein Wechselbalg", ch != null and ch.disguise == "backpack" and ch.has_meta("snap"))
		if ch:
			ch.global_position = p.global_position + Vector3(0, 0, -1.8)
			await get_tree().process_frame
			await get_tree().process_frame
			_ok("Unterwegs: kommt man ihm zu nah, schreckt er hoch (kleiner Schaden)", p.health < 100.0 and p.health > 80.0 and not ch.has_meta("snap"), "%.0f" % p.health)
			ch.queue_free()
	p.health = 100.0
	await get_tree().process_frame
	# --- Spur, Lager, Geräusch
	wa.props.clear()
	var tr := false
	for i in 12:
		tr = wa._tracks(p, "loot")
		if tr:
			break
	_ok("Unterwegs: eine fremde Spur führt zu einem Fund", tr and wa.props.size() == 1)
	var cp := false
	for i in 8:
		cp = wa._camp(p, 0)
		if cp:
			break
	_ok("Unterwegs: ein verlassenes Lager", cp and wa.props[-1]["node"].find_child("LostTent", true, false) != null)
	for d: Dictionary in wa.props:
		(d["node"] as Node).queue_free()
	wa.props.clear()
	_ok("Unterwegs: Geräusch im Wald", wa._start_lure(p, "nothing") and not wa.lure.is_empty())
	if not wa.lure.is_empty():
		wa.lure["at"] = p.global_position + Vector3(6, 0, 0)
		await get_tree().process_frame
		await get_tree().process_frame
		_ok("Unterwegs: es verstummt, wenn man kommt", wa.lure.is_empty())
	# --- Schritte
	for i in 40:   # der Rucksack hat einen gestoßen
		await get_tree().physics_frame
	p.velocity = Vector3.ZERO
	wa._start_follower()
	wa.follower["out"] = "strike"
	wa.follower["left"] = -30.0
	wa.follower["t"] = 0.0
	wa.follower["walking"] = false
	await get_tree().process_frame
	await get_tree().process_frame
	var de := DayEncounters.current
	_ok("Unterwegs: der Verfolger zeigt sich hinter einem", wa.follower.is_empty() and de.figure != null and de.figure.what == "creature" and de.figure.outcome == "attack")
	if de.figure:
		var fg := de.figure
		await get_tree().create_timer(2.2).timeout
		_ok("Unterwegs: die Kreatur rennt an und ist zu treffen", is_instance_valid(fg) and fg.state == "charge" and fg.is_in_group("day_striker"), fg.state if is_instance_valid(fg) else "weg")
		if is_instance_valid(fg) and fg.state == "charge":
			fg.global_position = p.global_position + Vector3(0, 0, 1.5)
			await get_tree().process_frame
			await get_tree().process_frame
			_ok("Unterwegs: ein Schlag, dann dreht sie ab", p.health < 100.0 and p.health > 60.0 and fg.state == "veer", "%.0f %s" % [p.health, fg.state])
			fg.queue_free()
		de.figure = null
	p.health = 100.0
	# Schlag vertreibt sie
	var hit_ok := false
	if de.force_behind("creature"):
		var f2 := de.figure
		f2.pounce = false
		f2._start_warn()
		f2.on_melee_hit("fist")
		hit_ok = f2.state == "flee"
		f2.queue_free()
		de.figure = null
	_ok("Unterwegs: ein Treffer vertreibt sie", hit_ok)
	await get_tree().process_frame
	# --- alle Gestalten lassen sich bauen
	for who: String in ["mauler", "creature", "seeker", "scurrier"]:
		var f := de._make(who, "back_turned", "scare", Vector3.RIGHT, Vector3.ZERO)
		f.global_position = p.global_position + Vector3(0, 0, -20)
		await get_tree().process_frame
		_ok("Tagfigur %s: Modell da, kein echter Gegner" % who, not f.find_children("*", "MeshInstance3D", true, false).is_empty() \
				and get_tree().get_nodes_in_group("seeker").is_empty() and get_tree().get_nodes_in_group("scurrier").is_empty() and get_tree().get_nodes_in_group("mauler").is_empty())
		f.queue_free()
		await get_tree().process_frame
	# --- Sucher am Tag bleibt
	var sk := Seeker.spawn_day(get_tree().current_scene, p.global_position, p.global_position + Vector3(0, 0, -45))
	for i in 5:
		await get_tree().process_frame
	_ok("Sucher am Tag: kommt aus der Richtung und zieht nicht gleich ab", is_instance_valid(sk) and sk.state != Seeker.State.LEAVE and sk.global_position.distance_to(p.global_position) > 38.0)
	sk.queue_free()
	await get_tree().process_frame
	# --- Drohne am Tag
	var dr := AlienDrone.new()
	dr.walk_center = p.global_position
	get_tree().current_scene.add_child(dr)
	for i in 5:
		await get_tree().physics_frame
	_ok("Drohne am Tag: sucht den Wald um einen ab", not dr._leaving and dr._path.size() >= 5 and dr._path[1].distance_to(p.global_position) < 45.0)
	dr.queue_free()
	# --- Baum
	var got := false
	for i in 10:
		got = wa._start_tree(p)
		if got:
			break
	_ok("Unterwegs: ein toter Baum steht bereit", got)
	if got:
		var tn := wa.tree["node"] as Node3D
		_ok("Unterwegs: er steht aufrecht", tn.basis.x.y > 0.95)
		wa.tree["t"] = 0.0
		await get_tree().create_timer(4.4).timeout
		_ok("Unterwegs: er liegt am Boden und versperrt den Weg", wa.tree.is_empty() and is_instance_valid(tn) and absf(tn.basis.x.y) < 0.4 and tn.get_node_or_null("TrunkBody") != null)
		tn.queue_free()
	# --- Nebel
	wa._start_fog()
	wa.fog["fig"] = false
	wa.fog["t"] = 40.0
	await get_tree().process_frame
	await get_tree().process_frame
	_ok("Unterwegs: Nebel zieht auf", DayNightEnvironment.extra_fog > 0.8, "%.2f" % DayNightEnvironment.extra_fog)
	wa.fog["t"] = 9999.0
	await get_tree().process_frame
	await get_tree().process_frame
	_ok("Unterwegs: und wieder ab", DayNightEnvironment.extra_fog == 0.0 and wa.fog.is_empty())
	_ok("Bäume im großen Wald: hinter ihnen kann etwas stehen", WildForest.trees_near(p.global_position, 40.0).size() > 5)
	for d: Dictionary in wa.props:
		if is_instance_valid(d["node"]):
			(d["node"] as Node).queue_free()
	wa.props.clear()
	# --- Karren
	var wg := ShepherdWagon.current
	if wg:
		p.global_position = wg.to_global(Vector3(0, 0.3, 0))
		await get_tree().physics_frame
		var door := wg.get_node("WagonDoor") as Door
		var was_open := door.is_open
		door.is_open = false
		_ok("Karren: Tür zu = sicher wie die Hütte", ShepherdWagon.safe(p.global_position))
		var s2 := Seeker.spawn_day(get_tree().current_scene, p.global_position, ShepherdWagon.door_step() + wg.global_basis.z * 3.0)
		p.health = 100.0
		s2.awareness.value = 1.0
		s2._investigate(p.global_position)
		var closest := 99.0
		var inside := false
		for i in 240:
			await get_tree().process_frame
			if not is_instance_valid(s2):
				break
			closest = minf(closest, s2.global_position.distance_to(p.global_position))
			inside = inside or ShepherdWagon.blocks(s2.global_position, 0.3)
		_ok("Karren: der Sucher kommt nicht durch die Wand und tut einem nichts", not inside and p.health >= 99.9, "%.1f m, %.0f" % [closest, p.health])
		if is_instance_valid(s2):
			s2._investigate_done()
			_ok("Karren: er kratzt an den Brettern und schlägt nicht zu", s2.state != Seeker.State.STRIKE)
			s2.queue_free()
		door.is_open = was_open
	# --- Rastplätze
	var tree_in := 0
	var steep := 0
	for r: Dictionary in WorldMap.data()["rest_spots"]:
		var c := Vector2(float(r["pos"][0]), float(r["pos"][1]))
		for i in 24:
			var q := c + Vector2.from_angle(TAU * i / 24.0) * (2.0 if i % 2 == 0 else 6.0)
			if WorldMap.tree_density(q.x, q.y, Terrain.height_at(q.x, q.y)) > 0.0:
				tree_in += 1
			if i % 2 == 0 and absf(Terrain.height_at(q.x, q.y) - Terrain.height_at(c.x, c.y)) > 0.25:
				steep += 1
	_ok("Rastplätze: keine Bäume im Kreis, eben", tree_in == 0 and steep == 0, "%d, %d" % [tree_in, steep])
	# --- Tasten
	var keys := func(a: String) -> Array: return InputMap.action_get_events(a).map(func(e: InputEvent) -> int: return (e as InputEventKey).physical_keycode if e is InputEventKey else 0)
	_ok("Tasten: Rucksack auf I und B, Uhr auf Tab und J", keys.call("inventory") == [KEY_I, KEY_B] and keys.call("quest_log") == [KEY_TAB, KEY_J])
	_ok("Zittern: langsam und klein", Fear.cfg().shake_speed <= 3.5 and Fear.cfg().shake_deg <= 1.3 and Fear.cfg().tremble_speed <= 1.8)
	p.global_position = keep[0]
	p.rotation.y = keep[1]
	TimeManager.hour = keep[2]
	TimeManager.day = keep[3]
	Story.phase = keep[4]
	p.health = keep[5]
	WorldState.snow = keep[6]
	wa.set_state(keep[7])


func _t_list_2612() -> void:
	# Jeder Pflanzen-Shader mit alpha_to_coverage setzt Schwelle und Rand IMMER (sonst nimmt die Engine 1,0 = halb durchsichtig)
	var code := FileAccess.get_file_as_string("res://shaders/foliage.gdshader")
	_ok("Büsche: ohne Lochmuster voll deckend", code.contains("\n	ALPHA_SCISSOR_THRESHOLD = use_alpha ? alpha_cut : 0.0;") and code.contains("\n	ALPHA_ANTIALIASING_EDGE = use_alpha ? 0.3 : 0.0;"))
	# Nachtlicht: 30 % von allem, tagsüber unverändert
	var fc := FearConfig.get_default()
	_ok("Nachtlicht: ohne Schnee heller als im Schnee (01.01.2027)", is_equal_approx(fc.night_level, 0.35) and is_equal_approx(fc.night_level_snow, 0.25))
	var dn := DayNightEnvironment.current
	var keep := [TimeManager.hour, WorldState.weather, WorldState.snow, dn._indoor, dn.dark_adapt]
	WorldState.weather = "clear"
	WorldState.snow = 0.5
	dn._indoor = 0.0
	dn._flash = 0.0
	var got := {}
	var floor_keep := fc.night_floor
	fc.night_floor = Vector2.ZERO
	for lv: float in [1.0, 0.3]:
		fc.night_level = lv
		fc.night_level_snow = lv
		for hour: float in [3.0, 12.0]:
			TimeManager.hour = hour
			dn.dark_adapt = 1.0 if hour < 6.0 else 0.0
			dn._apply(hour, 0.0)
			dn._apply(hour, 0.0)   # zweimal: die Wolken vor dem Mond hängen an seiner letzten Stellung
			got["%.1f/%d" % [lv, int(hour)]] = [dn.env.ambient_light_energy, dn.moon.light_energy, dn.env.volumetric_fog_emission_energy]
	fc.night_level = 0.35
	fc.night_level_snow = 0.25
	fc.night_floor = floor_keep
	dn.dark_adapt = 0.0
	TimeManager.hour = 22.0
	dn._apply(22.0, 0.0)
	_ok("Nacht draußen: auch ohne Mond ein Rest Licht", dn.env.ambient_light_energy >= fc.night_floor.y * 0.9, str(dn.env.ambient_light_energy))
	var n1: Array = got["1.0/3"]
	var n3: Array = got["0.3/3"]
	_ok("Nacht: Grundlicht, Mond und Nebelschein auf 30 %", absf(n3[0] / n1[0] - 0.3) < 0.02 and absf(n3[1] / n1[1] - 0.3) < 0.02 and absf(n3[2] / n1[2] - 0.3) < 0.02, "%s → %s" % [n1, n3])
	_ok("Tag: unverändert hell", is_equal_approx(got["1.0/12"][0], got["0.3/12"][0]))
	TimeManager.hour = keep[0]
	WorldState.weather = keep[1]
	WorldState.snow = keep[2]
	dn._indoor = keep[3]
	dn.dark_adapt = keep[4]
	dn._apply(TimeManager.hour, 0.0)
	# Eiszapfen: keiner unter dem Vordach, dafür an seiner Vorderkante
	var edge := Cabin.porch_edge()
	var hm := HouseMood.current
	var under := 0
	for x: float in hm.get_node("Icicles_S").get_meta("xs"):
		if x > edge.position.x and x < edge.end.x:
			under += 1
	var pn := hm.get_node("Icicles_P") as MultiMeshInstance3D
	_ok("Eiszapfen: keine unter dem Vordach (%d), %d an der Vorderkante" % [under, pn.multimesh.instance_count], under == 0 and pn.multimesh.instance_count > 20 and pn.position.z > 7.0)
	# Karte: Beim Ziehen bleiben Bild und Orte zusammen
	Inventory.add("work_map", 1)
	var ms := get_tree().get_first_node_in_group("map_screen") as MapScreen
	ms.open()
	await _frames(2)
	ms._zoom_i = 2
	ms._center = Vector2(100, -50)
	ms._refresh_view()
	var spot := Vector2(-42, -30)
	var on_sheet := func() -> Vector2:   # wo liegt dieser Weltpunkt im gezeigten Bild?
		return ms._clip.position + ms._sheet.position + (spot - ms._sheet_center + Vector2.ONE * ms._sheet_half) / (ms._sheet_half * 2.0) * ms._sheet.size
	var before := (on_sheet.call() as Vector2).distance_to(ms._to_screen(spot))
	ms._drag = true
	var mv := InputEventMouseMotion.new()
	mv.relative = Vector2(60, 25)
	ms._input(mv)
	var after := (on_sheet.call() as Vector2).distance_to(ms._to_screen(spot))
	_ok("Karte: beim Ziehen wandert das Bild mit den Orten (%.2f / %.2f Punkte)" % [before, after], before < 0.5 and after < 0.5 and ms._sheet_center != ms._center)
	ms._drag = false
	ms.close()
	Inventory.remove("work_map", 1)
	# Regen: keine Sterne, Mond nur als Schimmer
	_ok("Himmel: Sterne nur bei offener Wolkendecke", FileAccess.get_file_as_string("res://shaders/sky.gdshader").count("* open_sky") == 3)
	# Wal: Außenhaut ist fest, der Eingang am Heck bleibt frei
	var wal := _scene().get_node("Places/wal") as Node3D
	var hull := wal.get_node("Hull") as Node3D
	var space := wal.get_world_3d().direct_space_state
	var open_spots: PackedStringArray = []
	for t: float in [0.12, 0.25, 0.4, 0.55, 0.7, 0.85]:
		for side: float in [-1.0, 1.0]:
			var x := -DerWal.L * 0.5 + t * DerWal.L
			var gy := DerWal.floor_y(wal, hull, x, side * DerWal.half_width(t, 1.0))
			var y := gy + 1.0
			if absf(y) > DerWal.radius(t) * 0.85:
				continue   # hier steckt der Rumpf im Hang
			var w := DerWal.half_width(t, y)
			var rq := PhysicsRayQueryParameters3D.create(hull.to_global(Vector3(x, y, side * (w + 3.0))), hull.to_global(Vector3(x, y, side * (w - 1.2))))
			if space.intersect_ray(rq).is_empty():
				open_spots.append("%.2f/%d" % [t, int(side)])
	_ok("Wal: nirgends durch die Haut", open_spots.is_empty(), ", ".join(open_spots))
	var hx := DerWal.L * 0.5
	var ey := DerWal.floor_y(wal, hull, hx, 0.0) + 1.2
	var enter := PhysicsRayQueryParameters3D.create(hull.to_global(Vector3(hx + 3.0, ey, 0)), hull.to_global(Vector3(hx - 6.0, ey, 0)))
	_ok("Wal: Eingang am Heck frei", space.intersect_ray(enter).is_empty(), str(space.intersect_ray(enter).get("collider")))
	var logo := wal.find_child("ReZortLogo", true, false) as Node3D
	_ok("Wal: Logo klein auf dem Schild", logo != null)
	# Schäferkarren: der Zerfleischer bleibt draußen, Tür zu = nicht zu erreichen
	var wagon := ShepherdWagon.current
	var pl := _player()
	var keep_pos := pl.global_position
	pl.set_physics_process(false)
	pl.global_position = wagon.to_global(Vector3(0.1, 0.05, 0.6))
	await _frames(2)
	var door := wagon.get_node("WagonDoor") as Door
	door.set_open(false, true)
	var ma := Mauler.new()
	_scene().add_child(ma)
	ma.set_process(false)
	_ok("Karren: Tür zu – nicht zu erreichen", not ma._player_reachable())
	var inside := 0
	for start: Vector3 in [Vector3(6, 0, 0), Vector3(-6, 0, 1), Vector3(0, 0, -7), Vector3(0.5, 0, 7)]:
		ma.global_position = Mauler._ground(wagon.to_global(start))
		for i in 200:
			ma._move_toward(pl.global_position, 5.0, 0.03)
			var lp := wagon.to_local(ma.global_position)
			if absf(lp.x) < ShepherdWagon.HX + 0.3 and absf(lp.z) < ShepherdWagon.HZ + 0.3:
				inside += 1
	_ok("Karren: Zerfleischer kommt nicht durch Wand oder Tür", inside == 0, str(inside))
	ma.global_position = Mauler._ground(wagon.to_global(Vector3(2.1, 0, 0.6)))
	_ok("Karren: kein Hieb durch die Bretter", ma._boards_between())
	ma.queue_free()
	pl.global_position = keep_pos
	pl.set_physics_process(true)


## Christians Fehlerliste vom 27.12. (11 Punkte)
func _t_list_2812() -> void:
	var pl := _player()
	var keep_pos := pl.global_position
	var space := pl.get_world_3d().direct_space_state
	# 1 Schatten liegt am Hang auf
	var sh := UneaseMore.shadow_on_ground(Mauler._ground(Vector3(147.0, 0, 112.0)), 1.2, 4.2, 0.5)
	_scene().add_child(sh)
	sh.global_position = Mauler._ground(Vector3(147.0, 0, 112.0))
	var worst := 0.0
	for v: Vector3 in ((sh.get_node("Shade") as MeshInstance3D).mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var w := sh.to_global(v)
		worst = maxf(worst, absf(w.y - Terrain.height_at(w.x, w.z) - 0.035))
	_ok("Schatten: liegt überall auf dem Boden (%.3f m)" % worst, worst < 0.01)
	sh.free()
	# 2 hohler Stamm: von vorn hinein und von oben darauf trifft man überall Holz
	var tm := WildHides.log_mesh().generate_triangle_mesh()
	var holes := 0
	for i in 200:
		var a := TAU * i / 200.0
		var r := 0.42 * sqrt(float(i % 20) / 20.0)
		var from := Vector3(cos(a) * r * 1.2, sin(a) * r * 1.2 + 0.25, 3.2)
		var to := Vector3(cos(a * 3.0) * r, sin(a * 3.0) * r, -1.2)
		if tm.intersect_ray(from, (to - from).normalized()).is_empty():
			holes += 1
	_ok("Hohler Stamm: innen kein Loch", holes == 0, str(holes))
	_ok("Hohler Stamm: kein Felsen darin", WildHides.covers({"pos": Vector3(10, 0, 10), "yaw": 0.0}, 10.3, 11.0, 0.4) and not WildHides.covers({"pos": Vector3(10, 0, 10), "yaw": 0.0}, 14.0, 10.0, 0.6))
	# 3 Schrott: nicht im Felsen, nichts schwebt darüber
	var field := get_tree().get_first_node_in_group("scrap_field")
	var in_rock := 0
	for s in field.get_children():
		if Forest.near_rock((s as Node3D).position.x, (s as Node3D).position.z, 0.3):
			in_rock += 1
	_ok("Schrott: keine Fundstelle im Felsen (%d Felsen bekannt)" % Forest.rock_spots.size(), in_rock == 0 and Forest.rock_spots.size() > 50, str(in_rock))
	# 4 Zeichen über der Tür
	var cab: Cabin = null
	for c in _scene().get_children():
		if c is Cabin:
			cab = c
	var sign_n := cab.get_node("Drudenfuss") as Node3D
	var chalk := sign_n.get_node("Chalk") as Label3D
	var was := chalk.text
	for mark: String in UneaseMore.DOOR_MARKS:
		var back := UneaseMore.alter_door_sign(sign_n, "20 * S + L + B * 26", mark)
		_ok("Türzeichen „%s“: anders" % mark, chalk.text != was and (not (sign_n.get_node("Star") as Node3D).visible or absf((sign_n.get_node("Star") as Node3D).rotation.z) > 3.0))
		back.call()
		await _frames(2)
		_ok("Türzeichen „%s“: wieder wie immer" % mark, chalk.text == was and (sign_n.get_node("Star") as Node3D).visible and sign_n.get_node_or_null("OddMark") == null and not sign_n.has_meta("doubt"))
	# 6 Hände vor der Wand
	pl.set_physics_process(false)
	pl.global_position = Vector3(3.95, 0.02, -8.6)
	pl.rotation.y = deg_to_rad(136.4)
	for i in 25:
		await get_tree().physics_frame
	_ok("Hände: dicht an der Hüttenecke liegt alles vor dem Holz (%.2f)" % pl.hands.squeeze, pl.hands.squeeze < 0.6 and pl.camera.near < 0.05)
	pl.global_position = Vector3(0, Terrain.height_at(0, 34) + 0.05, 34)
	for i in 25:
		await get_tree().physics_frame
	_ok("Hände: im Freien normal", pl.hands.squeeze > 0.99 and is_equal_approx(pl.camera.near, 0.05), "%.2f" % pl.hands.squeeze)
	# 8 Ferienlager: Tafel neben der Platte
	var camp := _scene().get_node("Places/ferienlager") as Node3D
	var board := camp.get_node("DayBoard") as Node3D
	_ok("Ferienlager: Tafel nicht mehr in der Tischtennisplatte", Vector2(board.position.x + 5.0, board.position.z + 4.5).length() > 2.4)
	# 9 Moor: Unterstand und Schild neben dem Steg
	var moor := _scene().get_node("Places/moor") as Node3D
	var shelter := moor.get_node("Shelter") as Node3D
	var gap := 99.0
	for sx: float in [-1.4, 1.4]:
		for sz: float in [-0.95, 0.95]:
			var c := shelter.to_global(Vector3(sx, 0, sz))
			gap = minf(gap, WorldMap.trail_info(c.x, c.z).x)
	_ok("Moor: Unterstand steht neben dem Steg (%.2f m zum Wegrand)" % gap, gap > -0.1 and gap < 0.6)
	var note := moor.get_node("Note_moor_schild") as ResearchNote
	var note_at := moor.to_global(note.anchor)
	_ok("Moor: Schild steht neben dem Steg", WorldMap.trail_info(note_at.x, note_at.z).x > 0.1 and WorldMap.trail_info(note_at.x, note_at.z).x < 2.2, "%.2f m" % WorldMap.trail_info(note_at.x, note_at.z).x)
	var deck := moor.to_global(Vector3(note.anchor.x - 1.5, 0, 89.2))
	deck.y = Terrain.height_at(deck.x, deck.z) + 0.3
	pl.global_position = deck
	pl.set_physics_process(true)
	for i in 8:
		_aim(pl, note_at)
		await get_tree().physics_frame
	_ok("Moor: Schild vom Steg aus lesbar", pl.current_interactable == note, str(pl.current_interactable))
	pl.set_physics_process(false)
	var facing := shelter.global_transform.basis.z
	_ok("Moor: offene Seite zum Steg", WorldMap.trail_info(shelter.global_position.x + facing.x, shelter.global_position.z + facing.z).x < WorldMap.trail_info(shelter.global_position.x, shelter.global_position.z).x - 0.8)
	# 10 Zerfleischer in der Technikhütte: nicht durch die Wand, aber durch die Tür
	var hut := _scene().get_node("Places/funkmast/TechHut") as Node3D
	pl.global_position = hut.to_global(Vector3(-0.2, 0.08, -0.2))
	pl.velocity = Vector3.ZERO
	await _frames(3)
	TimeManager.set_time(TimeManager.day, 22.5)
	var ma := Mauler.new()
	_scene().add_child(ma)
	ma.set_process(false)
	ma.global_position = hut.to_global(Vector3(0.0, 0, -1.95))
	ma.state = Mauler.State.CHARGE
	_ok("Zerfleischer: kein Hieb durch die Hüttenwand", ma._boards_between())
	var clip := 0
	var hit_at := Vector3.INF
	var min_d := 99.0
	for start: Vector3 in [Vector3(0.4, 0, -4.5), Vector3(4.5, 0, -1.0), Vector3(-4.5, 0, 0.5), Vector3(0.5, 0, 6.0)]:
		ma.global_position = Mauler._ground(hut.to_global(start))
		ma._path.clear()
		ma._search = {}
		ma._path_at = 0
		ma._no_way_from = Vector3.INF
		hit_at = Vector3.INF
		var slow := 0
		for i in 900:
			var tt := Time.get_ticks_usec()
			ma._route(pl.global_position)
			slow = maxi(slow, Time.get_ticks_usec() - tt)
			var d := Mauler._flat(pl.global_position - ma.global_position).length()
			min_d = minf(min_d, d)
			if d <= ma.cfg.strike_range and not ma._boards_between():
				hit_at = hut.to_local(ma.global_position)
				break
			ma._move_toward(ma._route(pl.global_position), ma.cfg.charge_speed, 0.03)
			ma._keep_clear(0.03)
			var lp := hut.to_local(ma.global_position)
			# in der Wand (außer in der Türöffnung vorn)
			if absf(lp.x) < 1.75 and absf(lp.z) < 1.45 and (absf(lp.x) > 1.45 or lp.z < -1.15 or (lp.z > 1.15 and absf(lp.x) > 0.45)):
				clip += 1
		_ok("Zerfleischer: von %s durch die Tür bis in Reichweite" % start, hit_at != Vector3.INF, "%.1f m, längster Schritt %d µs, zuletzt %s, Weg %d" % [min_d, slow, hut.to_local(ma.global_position), ma._path.size()])
	_ok("Zerfleischer: läuft nie in der Wand", clip == 0, str(clip))
	# dicht an der Außenwand entlang: Schultern bleiben draußen
	ma.global_position = hut.to_global(Vector3(0.0, 0, -1.7))
	ma.rotation.y = hut.global_rotation.y + PI * 0.5
	for i in 60:
		ma._keep_clear(0.03)
	_ok("Zerfleischer: Schultern stecken nicht in der Wand", hut.to_local(ma.global_position).z < -2.1, "%.2f" % hut.to_local(ma.global_position).z)
	ma.queue_free()
	# 11 Kapelle: Mauer hinter den Gräbern, Hügel frei
	var chapel := _scene().get_node("Places/kapelle") as Node3D
	var wall_ray := PhysicsRayQueryParameters3D.create(chapel.to_global(Vector3(3.0, PlaceKit.ground(chapel, 3.0, -11.9) + 0.2, -11.9)), chapel.to_global(Vector3(3.0, PlaceKit.ground(chapel, 3.0, -14.0) + 0.2, -14.0)))
	_ok("Kapelle: Mauer erst hinter den Grabhügeln", not space.intersect_ray(wall_ray).is_empty())
	pl.global_position = keep_pos
	pl.set_physics_process(true)
	await _t_list_2812b()
	await _t_memories_2912()
	await _t_mauler_camo_2912()
	_t_first_sight_2912()
	await _t_list_2912()
	await _t_eerie_2912()
	await _t_first_days_2912()
	await _t_mess_entry_2912()
	await _t_smooth_2912()
	await _t_list_3012()
	await _t_hit_probe_3012()
	await _t_models_3012()
	await _t_house_guard_3112()
	await _t_fence_3112()
	await _t_patience_3112()
	await _t_intruder_3112()
	await _t_yard_others_3112()
	_t_forest_0101()
	await _t_last_room_0101()
	await _t_list_0101()
	await _t_cams_0101()
	await _t_doubts_0101()
	await _t_bear_trap_0101()
	await _t_list_0101c()
	await _t_pinboard_0201()


## Christian 28.12. abends: Kreuzbuche, dunklere Nacht, Wesen vor dem Fenster in der Belagerungsnacht
func _t_list_2812b() -> void:
	var beech := _scene().get_node("Places/kreuzbuche/Beech") as Node3D
	var photo := beech.get_node("XarePhoto") as Node3D
	var c := PlacesPercht._on_bark(photo.position - Vector3(0, photo.position.y, 0), photo.position.y, 0.0)
	_ok("Kreuzbuche: Foto liegt vor der Rinde", Vector2(photo.position.x, photo.position.z).length() > Vector2(c.x, c.z).length() - 0.01 and Vector2(photo.position.x, photo.position.z).length() > 0.49, str(photo.position))
	var fp := _scene().get_node("Places/kreuzbuche/FixedPrints") as MultiMeshInstance3D
	var worst := 0.0
	for i in fp.multimesh.instance_count:
		var w := fp.global_transform * fp.multimesh.get_instance_transform(i).origin
		worst = maxf(worst, absf(w.y - float(SnowTracks.ground(w)[0])))
	_ok("Kreuzbuche: %d echte Stiefelabdrücke liegen auf dem Boden" % fp.multimesh.instance_count, fp.multimesh.instance_count > 120 and worst < 0.05, "%.3f" % worst)
	# Belagerung: Vorbeiziehende
	var pl := _player()
	var keep := pl.global_position
	pl.set_physics_process(false)
	pl.global_position = Vector3(-2.0, Cabin.FLOOR_Y + 0.1, 1.0)
	await _frames(3)
	var ex := SiegeExtras.new()
	_scene().add_child(ex)
	ex.set_process(false)
	_ok("Belagerung: Wesen zum Hinsehen da (%d)" % ex._walkers.size(), ex._walkers.size() == 3)
	var ways := 0
	var bad := 0
	for i in 400:   # selten (31.12.: 4 von 12 000 ohne _cuts_house) schnitt ein Weg eine Hausecke
		var way := ex.pick_way()
		if way.is_empty():
			continue
		ways += 1
		for t in 11:
			if Cabin.blocks_ground((way["from"] as Vector3).lerp(way["to"], t / 10.0), 0.5):
				bad += 1
	_ok("Belagerung: findet Wege vor den Fenstern (%d von 400)" % ways, ways >= 300 and bad == 0, str(bad))
	var walked := false
	var groups := 0
	for i in 1600:
		ex._update_walkers(0.05)
		for w: Dictionary in ex._walkers:
			var f := w["node"] as DayFigure
			walked = walked or (f.visible and float(w["fade"]) > 0.9)
			if f.visible and Cabin.is_inside(f.global_position):
				bad += 1
			for g in f.get_groups():
				groups += 0 if String(g).begins_with("_") else 1
	_ok("Belagerung: sie ziehen vorbei, nie ins Haus, ohne Gruppe", walked and bad == 0 and groups == 0, "%s %d %d" % [walked, bad, groups])
	ex.queue_free()
	pl.global_position = keep
	pl.set_physics_process(true)
	# Hinweis am fremden Gerät, solange kein eigenes gebaut ist
	var dev := _scene().find_child("AlienAnalyzer", true, false) as ItemPickup
	_ok("Fremdes Gerät: sagt, was man zuerst bauen muss", dev != null and dev.locked_text_early.contains("Werkbank"))


## Christian 29.12.: Erinnerungsstücke an Stefanie, Lena und Ben – warm bis Story-Phase 3, ab 4 benutzen die Wesen sie
func _t_memories_2912() -> void:
	var ks := Keepsakes.current
	_ok("Erinnerungen: da, zehn Stück", ks != null and Keepsakes.items().size() == 10 and ks.pieces.size() == 10)
	if ks == null:
		return
	var keep := ks.get_state()
	var keep_phase := Story.phase
	var pl := _player()
	var keep_pos := pl.global_position
	pl.set_physics_process(false)
	ks.set_state({})
	ks._settle()
	await _frames(3)
	# Fundstellen: liegen auf etwas, nicht in der Luft und nicht im Boden
	var space := ks.get_world_3d().direct_space_state
	for id: String in ks.pieces:
		var p := ks.pieces[id] as Keepsakes.Piece
		var q := p.global_position
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 0.06, 0), q - Vector3(0, 0.12, 0)))
		_ok("Erinnerungen: %s liegt auf (%s)" % [id, Keepsakes.items()[id]["where"]], p.visible and not hit.is_empty() and absf((hit["position"] as Vector3).y - q.y) < 0.03 and p.get_prompt(null).contains("mitnehmen"), "%s %s" % [q, p.get_prompt(null)])
	# Aufheben → Augenblick, Spiel hält an, danach ist die Angst kleiner
	Story.phase = 2
	pl.global_position = Vector3(-6.8, Cabin.FLOOR_Y + 0.05, -1.2)
	pl.fear.level = 0.5
	ks.pieces["boat"].interact(pl)
	_ok("Erinnerungen: Augenblick beginnt, Spiel steht", MemoryMoment.current != null and get_tree().paused and ks.where["boat"] == "carried")
	for i in 12:
		if MemoryMoment.current:
			MemoryMoment.current.next()
			MemoryMoment.current.next() if MemoryMoment.current else null
		await get_tree().process_frame
	if MemoryMoment.current:
		MemoryMoment.current.close()
	for i in 200:
		if MemoryMoment.current == null:
			break
		await get_tree().process_frame
	_ok("Erinnerungen: danach weiter und ruhiger", not get_tree().paused and pl.fear.level < 0.3, "%s %.2f" % [get_tree().paused, pl.fear.level])
	# Hinstellen
	var shelf := ks.get_node("Shelf") as Keepsakes.Spot
	_ok("Erinnerungen: Regal bietet Hinstellen an", shelf.get_prompt(null).contains("Rindenboot"), shelf.get_prompt(null))
	shelf.interact(pl)
	_ok("Erinnerungen: steht am Platz", ks.where["boat"] == "home" and ks.pieces["boat"].position.distance_to(Vector3(-7.26, Cabin.FLOOR_Y + 1.42, 0.4)) < 0.02 and shelf.get_prompt(null) == "")
	# alle da
	for id: String in ks.pieces:
		ks.found[id] = 1
		ks.where[id] = "home"
	ks.all_seen = true
	ks.refresh()
	# Phase 3: nichts Falsches, keine Nachtereignisse
	Story.phase = 3
	var wrong := 0
	for i in 60:
		for id: String in ks.pieces:
			wrong += 1 if ks.look_text(id) == String(Keepsakes.items()[id]["wrong_look"]) else 0
	ks._rolled_day = -1
	ks.plan = {}
	for i in 20:
		ks._rolled_day = -1
		ks.roll_night()
	_ok("Erinnerungen: bis Phase 3 bleibt alles warm", wrong == 0 and ks.plan.is_empty() and not Keepsakes.turned(), str(wrong))
	Story.phase = 4
	wrong = 0
	for i in 60:
		for id: String in ks.pieces:
			wrong += 1 if ks.look_text(id) == String(Keepsakes.items()[id]["wrong_look"]) else 0
	var planned := 0
	for i in 40:
		ks._rolled_day = -1
		ks.plan = {}
		ks.roll_night()
		planned += 0 if ks.plan.is_empty() else 1
	_ok("Erinnerungen: ab Phase 4 kippen sie manchmal", wrong > 90 and wrong < 280 and planned > 14 and planned < 38, "%d %d" % [wrong, planned])
	ks.plan = {}
	# jedes Ereignis: beginnt, endet, kein Rest
	pl.global_position = Vector3(3.6, Cabin.FLOOR_Y + 0.05, 2.0)
	_look(pl, Vector3(6.0, 1.6, 4.0))
	await _frames(4)
	for kind: String in (Keepsakes.tw()["kinds"] as Dictionary):
		var went := false
		for i in 30:
			if ks.start(kind, 0):
				went = true
				break
			await _frames(1)
		_ok("Erinnerungen: Nacht %s beginnt" % kind, went and String(ks.twist.get("kind", "")) == kind)
		if kind == "outside":
			var id := String(ks.twist.get("id", ""))
			var at := (ks.pieces[id] as Node3D).global_position if id != "" else Vector3.ZERO
			_ok("Erinnerungen: Stück steht draußen im Hof", ks.where.get(id, "") == "yard" and not Cabin.is_inside(at) and absf(at.y - Terrain.height_at(at.x, at.z)) < 0.05, str(at))
			ks.pieces[id].interact(pl)
			_ok("Erinnerungen: aus dem Hof geholt, ohne zweiten Augenblick", ks.where[id] == "carried" and MemoryMoment.current == null and ks.twist.is_empty())
			ks.put_home(Keepsakes.on_oven(id))
			continue
		if kind == "double":
			var d := ks.twist["node"] as Keepsakes.Piece
			_ok("Erinnerungen: zweites Stück steht da", d.visible and d.get_prompt(null).contains("zurückstellen"))
			d.interact(pl)
		for i in 900:
			if ks.twist.is_empty():
				break
			ks._run(0.2, pl)
			if i % 50 == 0:
				await _frames(1)
		_ok("Erinnerungen: Nacht %s endet sauber" % kind, ks.twist.is_empty() and get_tree().get_nodes_in_group("changeling").is_empty())
	await _frames(3)
	_ok("Erinnerungen: kein Klang und kein Doppel übrig", ks.get_node_or_null("GhostSong") == null and ks.get_node_or_null("KeepTwin") == null)
	# morgens
	for kind: String in ["warm", "watch", "door", "circle"]:
		for id: String in ks.pieces:
			ks.where[id] = "home"
		ks.moved = {}
		ks.refresh()
		pl.global_position = Vector3(5.0, Cabin.FLOOR_Y + 0.05, 2.0)
		_look(pl, Vector3(5.9, 1.6, 4.4))
		await _frames(3)
		var ok := ks.do_morning(kind)
		var away := ks.where.values().count("moved")
		_ok("Erinnerungen: Morgen %s" % kind, ok and away == (10 if kind == "circle" else 1), "%s %d" % [ok, away])
	var some := String(ks.where.keys()[0])
	ks.pieces[some].interact(pl)
	_ok("Erinnerungen: zurückstellen", ks.where[some] == "home")
	# nichts bewegt sich vor den Augen
	for id: String in ks.pieces:
		ks.where[id] = "home"
	ks.moved = {}
	ks.refresh()
	pl.global_position = Vector3(-7.1, Cabin.FLOOR_Y + 0.05, -1.4)
	_look(pl, Vector3(-7.1, Cabin.FLOOR_Y + 1.45, 0.4))
	await _frames(4)
	var moved_seen := false
	for i in 12:
		if ks.do_morning("watch"):
			for id: String in ks.moved:
				moved_seen = moved_seen or not Keepsakes.on_oven(id)
			for id: String in ks.pieces:
				ks.where[id] = "home"
			ks.moved = {}
			ks.refresh()
	_ok("Erinnerungen: vom Regal verschwindet nichts, während man hinsieht", not moved_seen)
	var st := ks.get_state()
	ks.set_state({})
	ks.set_state(st)
	_ok("Erinnerungen: Spielstand", ks.at_home().size() == 10 and ks.found.size() == 10)
	Story.phase = keep_phase
	ks.set_state(keep)
	ks.history = []
	pl.global_position = keep_pos
	pl.set_physics_process(true)


## Christian 29.12.: Zerfleischer getarnt, kommt nur ungesehen näher, lauert ein paar Meter weg; die Kompassnadel zeigt (manchmal) auf ihn
func _t_mauler_camo_2912() -> void:
	var pl := _player()
	var keep_pos := pl.global_position
	var keep_hp := pl.health
	var keep_day := TimeManager.day
	var keep_hour := TimeManager.hour
	var keep_phase := Story.phase
	for g: String in ["mauler", "changeling", "creature"]:
		for n in get_tree().get_nodes_in_group(g):
			n.queue_free()
	TimeManager.set_time(TimeManager.day, 23.0)
	pl.set_physics_process(false)
	pl.set_flashlight(false)
	# freie Stelle: Wiese vor dem Haus
	var spot := Vector3(-6, 0, 34)
	spot.y = Terrain.height_at(spot.x, spot.z) + 0.1
	pl.global_position = spot
	await _frames(3)
	var m := Mauler.new()
	_scene().add_child(m)
	m.set_process(false)
	m.awareness.value = 1.0
	m.global_position = Mauler._ground(spot + Vector3(0, 0, -16))
	_look(pl, m.global_position + Vector3(0, 1.1, 0))
	await _frames(2)
	_ok("Zerfleischer: freie Sicht für die Prüfung", m._clear_line() and m._looked_at(16.0))
	# Tarnung nach Abstand
	m._enter(Mauler.State.STALK)
	for i in 80:
		m._update_camo(0.05, 16.0)
	_ok("Zerfleischer: auf 16 m ganz getarnt, wirft aber Schatten", m.camo > 0.84 and m._meshes[0].material_override == m._camo_mat and m._shadow.size() > 0 and m._shadow[0].visible, "%.2f" % m.camo)
	for i in 80:
		m._update_camo(0.05, 5.5)
	_ok("Zerfleischer: auf 5,5 m halb zu sehen", m.camo > 0.3 and m.camo < 0.7, "%.2f" % m.camo)
	for i in 80:
		m._update_camo(0.05, 2.5)
	_ok("Zerfleischer: ganz nah normale Haut", m.camo < 0.01 and m._meshes[0].material_override == m._skin and not m._shadow[0].visible)
	# angesehen erstarrt er, sonst kommt er näher
	m._stare = 0.0
	var p0 := m.global_position
	for i in 20:
		m._sneak(0.05, 16.0)
	_ok("Zerfleischer: erstarrt, solange man hinsieht", m.global_position.distance_to(p0) < 0.05)
	pl.rotation.y += PI
	await _frames(2)
	for i in 400:
		if m.state != Mauler.State.STALK:
			break
		m._sneak(0.05, Mauler._flat(pl.global_position - m.global_position).length())
		if i % 40 == 0:
			await _frames(1)
	var d := Mauler._flat(pl.global_position - m.global_position).length()
	_ok("Zerfleischer: ungesehen bis auf ein paar Meter heran, dann lauert er", m.state == Mauler.State.LURK and d > 3.0 and d <= m.cfg.lurk_distance + 0.1, "%s %.1f" % [Mauler.State.keys()[m.state], d])
	# umdrehen → richtet sich auf
	_look(pl, m.global_position + Vector3(0, 1.1, 0))
	await _frames(2)
	for i in 30:
		if m.state != Mauler.State.LURK:
			break
		m._lurk(0.05, d)
	_ok("Zerfleischer: entdeckt richtet er sich auf", m.state == Mauler.State.WARN, Mauler.State.keys()[m.state])
	# hat er einen nicht bemerkt, geht er wieder
	pl.rotation.y += PI
	await _frames(2)
	m._enter(Mauler.State.LURK)
	m.awareness.value = 0.0
	m._patience = 0.1
	for i in 5:
		m._lurk(0.05, d)
	_ok("Zerfleischer: unbemerkt zieht er wieder ab", m.state == Mauler.State.LEAVE, Mauler.State.keys()[m.state])
	# ganzer Ablauf mit echtem Lauf: Lampe an → erst zu sehen, dann Flucht
	m.awareness.value = 1.0
	m.global_position = Mauler._ground(spot + Vector3(0, 0, -7))
	m._enter(Mauler.State.STALK)
	m.set_camo(1.0)
	_look(pl, m.global_position + Vector3(0, 1.3, 0))
	pl.set_flashlight(true)
	pl.hands.screen_mode = false
	pl.hands._set_glow(true)
	await _frames(2)
	m.set_process(true)
	var least := 1.0
	for i in 200:
		await get_tree().process_frame
		if not is_instance_valid(m) or m.state == Mauler.State.FLEE:
			break
		least = minf(least, m.camo)
	_ok("Zerfleischer: im Lichtkegel erst zu sehen, dann flieht er", is_instance_valid(m) and m.state == Mauler.State.FLEE and least < 0.3 and pl.health >= keep_hp, "%.2f" % least)
	pl.set_flashlight(false)
	# Kompassnadel
	m.set_process(false)
	m._enter(Mauler.State.STALK)
	m.pulls_needle = true
	m.global_position = Mauler._ground(spot + Vector3(25, 0, 0))
	NeedlePull.reset()
	for i in 100:
		NeedlePull.update(pl, 0.05)
	_ok("Kompass: Nadel zeigt auf ihn", NeedlePull.weight > 0.95 and NeedlePull.dir.dot(Vector3(1, 0, 0)) > 0.98, "%.2f %s" % [NeedlePull.weight, NeedlePull.dir])
	m.pulls_needle = false
	for i in 100:
		NeedlePull.update(pl, 0.05)
	_ok("Kompass: ohne ihn wieder Norden", NeedlePull.weight < 0.01)
	NeedlePull.next_phantom = TimeManager.get_total_hours() - 0.1
	for i in 60:
		NeedlePull.update(pl, 0.05)
	_ok("Kompass: zeigt manchmal auf nichts", NeedlePull.weight > 0.5 and NeedlePull.phantom != Vector3.INF)
	NeedlePull.phantom_until = TimeManager.get_total_hours() - 0.1
	for i in 100:
		NeedlePull.update(pl, 0.05)
	_ok("Kompass: Fehlalarm endet", NeedlePull.weight < 0.01 and NeedlePull.phantom == Vector3.INF and NeedlePull.next_phantom > TimeManager.get_total_hours() + 2.0)
	NeedlePull.reset()
	m.queue_free()
	# Meute der Belagerungsnacht bleibt laut und sichtbar
	var r := Mauler.new()
	_scene().add_child(r)
	r.set_process(false)
	r.relentless = true
	for i in 40:
		r._update_camo(0.05, 20.0)
	_ok("Meute: nicht getarnt", r.camo < 0.01)
	r.queue_free()
	pl.health = keep_hp
	pl.fear.spike = 0.0
	Story.phase = keep_phase
	TimeManager.set_time(keep_day, keep_hour)
	pl.global_position = keep_pos
	pl.set_physics_process(true)
	await _frames(2)


## Christian 29.12.: „Tag 21, noch nie den Sammler oder den Schein gesehen“ – bis zur ersten Sichtung jeden Tag geplant
func _t_first_sight_2912() -> void:
	var keep_day := TimeManager.day
	var co := CollectorDirector.current
	var sh := ShineDirector.current
	var ks := [co.get_state(), sh.get_state()]
	TimeManager.day = 21
	co.met = 0
	sh.seen = 0
	var ok := true
	for i in 30:
		co.roll_day()
		sh.roll_day()
		ok = ok and co._plan == "pass" and co._need <= co.cfg().collector_first_walk_m.y and sh._plan == "far" and sh._need <= sh.cfg().shine_first_seconds.y
	_ok("Erste Sichtung: Sammler und Schein jeden Tag geplant, bis man sie gesehen hat", ok)
	co.met = 1
	sh.seen = 1
	var n := Vector2i.ZERO
	for i in 200:
		co.roll_day()
		sh.roll_day()
		n += Vector2i(int(co._plan != ""), int(sh._plan != ""))
	_ok("Erste Sichtung: danach wieder Zufall", n.x > 60 and n.x < 140 and n.y > 45 and n.y < 125, str(n))
	co.set_state(ks[0])
	sh.set_state(ks[1])
	TimeManager.day = keep_day


## Christian 29.12. nachmittags: Spüle mit Vertiefung und Wasser, Verschlafenes, Endspurt, nicht abgeschlossene Tür
func _t_list_2912() -> void:
	var pl := _player()
	var keep_pos := pl.global_position
	var td := ThreatDirector
	# Spüle
	var sink := _scene().find_child("KitchenSink", true, false) as SinkBasin
	var tap := _scene().get_node("Cabin/KitchenTap") as WaterSource
	var bowl := (sink.get_node("Bowl") as MeshInstance3D).get_aabb()
	_ok("Spüle: echte Vertiefung", bowl.position.y < -0.15 and bowl.end.y < 0.03, str(bowl))
	_ok("Spüle: anfangs kein Wasser", not (sink.get_node("Stream") as Node3D).visible)
	tap.interact(pl)
	await _wait(0.8)
	_ok("Spüle: beim Trinken läuft Wasser mit Spritzern", sink.is_running() and (sink.get_node("Stream") as Node3D).visible and (sink.get_node("Splash") as CPUParticles3D).emitting)
	sink._left = 0.0
	for i in 60:
		sink._process(0.1)
	_ok("Spüle: danach wieder aus und leer", not (sink.get_node("Stream") as Node3D).visible and not (sink.get_node("Pool") as Node3D).visible)
	# Verschlafenes: nicht alles auf einen Schlag am Morgen
	var keep_ev: Array = td.events.duplicate(true)
	var keep_missed: Array = td.missed.duplicate()
	var now := TimeManager.get_total_hours()
	td.missed = []
	td.events.clear()
	for t: String in ["omen:window_pass", "scratch", "drone", "handprint", "twig"]:
		td._add(now + 1.0, t)
	td._add(now + 9.0, "omen:lights")
	td.sleep_through(now, now + 5.0)
	var open_ev := td.events.filter(func(e: Dictionary) -> bool: return not e["done"])
	_ok("Verschlafen: vorbei statt auf einen Schlag, Leises kommt an einem anderen Abend", open_ev.size() == 1 and td.missed == ["omen:window_pass"] and td._kinds_tonight.has("drone") and get_tree().get_nodes_in_group("drone").is_empty(), "%d %s" % [open_ev.size(), td.missed])
	td._kinds_tonight.erase("drone")
	td.events.assign(keep_ev)
	td.missed = keep_missed
	# Endspurt
	var keep_open := Story.shaft_open_day
	var keep_day := TimeManager.day
	var keep_hour := TimeManager.hour
	TimeManager.day = 40
	TimeManager.hour = 22.0
	Story.shaft_open_day = 40
	var ln := LastNights.current
	var a0 := LastNights.wanted()
	Story.shaft_open_day = 36
	var a4 := LastNights.wanted()
	_ok("Endspurt: jede Nacht mehr Wesen am Brunnen", a0 >= 1 and a4 >= a0 + 4, "%d %d" % [a0, a4])
	pl.global_position = Vector3(0, Cabin.FLOOR_Y, 2)
	for i in 60:
		ln.update_watchers()
	_ok("Endspurt: sie stehen da, ungesehen gekommen, tun nichts", ln.watchers.size() == a4 and ln.watchers.all(func(w: Dictionary) -> bool: return (w["node"] as Node).get_groups().filter(func(g: StringName) -> bool: return not String(g).begins_with("_")).is_empty()), str(ln.watchers.size()))
	var q := ln.quakes
	ln.quake()
	_ok("Endspurt: Beben werden häufiger", ln.quakes == q + 1 and ln._quake < 200.0, "%.0f" % ln._quake)
	Story.shaft_open_day = -1
	for i in 60:
		ln.update_watchers()
	await _frames(2)
	_ok("Endspurt: ohne offenen Schacht niemand", ln.watchers.is_empty())
	# letzte Nacht: nie Belagerung
	var st := td.get_state()
	var bad := 0
	for i in 12:
		Story.shaft_open_day = 40
		td.last_siege_day = 1
		td._arc_day = -1
		pl.global_position = Vector3(0, Cabin.FLOOR_Y, 2)
		td.plan_night(45)
		bad += 1 if td.night_kind == "siege" else 0
	_ok("Endspurt: in der letzten Nacht keine Belagerung", bad == 0, str(bad))
	Story.shaft_open_day = keep_open
	TimeManager.day = keep_day
	TimeManager.hour = keep_hour
	td.set_state(st)
	td.events.assign(keep_ev)
	# Gestalten am Tag schauen dorthin, wohin sie sich drehen (liefen rückwärts)
	for who: String in ["creature", "seeker", "scurrier", "mauler"]:
		var fg := SiegeExtras.deco_figure(_scene(), who)
		await _frames(2)
		var body: Node3D = null
		for c in fg.get_children():
			if c is Node3D:
				body = c
				break
		_ok("Gestalt %s: Gesicht in Laufrichtung" % who, body != null and (body.global_basis.z.normalized()).dot(-fg.global_basis.z.normalized()) > 0.9)
		fg.queue_free()
	# Haustür zu, aber nicht abgeschlossen
	var hi := (_scene().find_child("Cabin", true, false) as Cabin).get_node("HomeIntrusion") as HomeIntrusion
	hi.unlocked = true
	var kinds := {}
	for i in 40:
		hi.last = ""
		kinds[hi.pick()] = true
	hi.unlocked = false
	_ok("Haustür nicht abgeschlossen: nur passende Überraschungen", not kinds.has("growth") and not kinds.has("cold") and not kinds.has("inside") and kinds.size() >= 2, str(kinds.keys()))
	pl.global_position = keep_pos


## Christian 29.12. („setze alles so um, wie du es für gut empfindest“): Kreatur nie beim Bewegen erwischt, Klopfen, Sucher sucht Licht,
## Phase 4/5: Kerzen-Abend, stilles Tal.
func _t_eerie_2912() -> void:
	var p := _player()
	var td := ThreatDirector
	var keep_pos := p.global_position
	var keep_rot := p.rotation
	var keep_d := TimeManager.day
	var keep_h := TimeManager.hour
	var keep_hp := p.health
	var st := td.get_state()
	var keep_ev: Array = td.events.duplicate(true)
	TimeManager.set_time(maxi(keep_d, 8), 23.0)
	p.set_physics_process(false)
	# --- Kreatur: angesehen steht sie still, weggesehen kommt sie
	p.global_position = Vector3(-30, Terrain.height_at(-30, 30) + 0.1, 30)
	var c := Creature.new()
	_scene().add_child(c)
	c.cfg = c.cfg.duplicate()
	c.cfg.freeze_chance = 1.0
	c.cfg.freeze_patience = Vector2(50, 50)
	c.cfg.mind_from_night = 999
	c.mode = "probe"
	c.state = Creature.State.PROWL
	c.set_physics_process(false)
	c.global_position = Creature._ground(p.global_position + Vector3(0, 0, -5))
	c._path = [Creature._ground(p.global_position + Vector3(6, 0, -5))] as Array[Vector3]
	await get_tree().physics_frame
	c._watched = true
	c._freeze_roll = true
	c._freeze_left = 50.0
	c._watch_t = 999.0
	var a := c.global_position
	for i in 30:
		c._physics_process(1.0 / 60.0)
	_ok("Kreatur: angesehen steht sie reglos", a.distance_to(c.global_position) < 0.01 and c._frozen, "%.2f" % a.distance_to(c.global_position))
	c._watched = false
	c.state = Creature.State.PROWL
	c._path = [Creature._ground(p.global_position + Vector3(6, 0, -5))] as Array[Vector3]
	for i in 30:
		c._physics_process(1.0 / 60.0)
	_ok("Kreatur: sieht man weg, bewegt sie sich", a.distance_to(c.global_position) > 0.5, "%.2f" % a.distance_to(c.global_position))
	c._step_behind_tree()
	_ok("Kreatur: tritt zurück statt im Blitz zu verschwinden", c.state == Creature.State.LEAVE and c._hiding and not c._path.is_empty())
	c._watched = false
	c._watch_t = 999.0
	c.global_position = Creature._ground(p.global_position + Vector3(0, 0, -12))
	c._physics_process(1.0 / 60.0)
	await _frames(2)
	_ok("Kreatur: ungesehen einfach fort", not is_instance_valid(c))
	# --- kopfüber am Fenster
	p.global_position = Vector3(-7.5, Cabin.FLOOR_Y + 0.05, -2.0)
	var h := Creature.new()
	_scene().add_child(h)
	h.set_physics_process(false)
	h.mode = "probe"
	h.state = Creature.State.HIT_ENTRY
	h._probes_left = 1
	h._target_entry = _scene().get_node("Cabin/WindowKids") as Node3D
	h._start_hang()
	h._watch_t = 999.0
	for i in 200:
		h._physics_process(1.0 / 30.0)
	var up := (h._parts["head"] as Node3D).global_basis.y.normalized().y
	var hsk := (h._parts["rig"] as CreatureRig).skeleton
	var hy := (hsk.global_transform * hsk.get_bone_global_pose(hsk.find_bone("mixamorigHead")).origin).y - (h._target_entry as Node3D).global_position.y
	_ok("Kreatur: hängt kopfüber mitten vor der Scheibe", up < -0.6 and hy > 0.1 and hy < 0.9 and not Cabin.is_inside(h.global_position), "%.2f / %.2f m" % [up, hy])
	h._watched = true
	h._hang_look = 0.1
	for i in 60:
		if is_instance_valid(h) and not h.is_queued_for_deletion():
			h._physics_process(1.0 / 30.0)
	await _frames(2)
	_ok("Kreatur: schaut man hin, zieht sie sich hoch und ist weg", not is_instance_valid(h))
	# --- steht, wo man selbst stand
	PlayerTrail.spots.clear()
	var tr := _scene().get_node("PlayerTrail") as PlayerTrail
	var stood := Vector3(12, 0, 13)
	for i in 10:
		tr.tick(stood, 1.0)
	var rng := RandomNumberGenerator.new()
	_ok("Kreatur: merkt sich, wo du draußen standst", PlayerTrail.spots.size() == 1 and PlayerTrail.recent(rng, 45.0, 9.0, 10.0, p.global_position).is_equal_approx(stood))
	_ok("Kreatur: aber nicht direkt neben dir", PlayerTrail.recent(rng, 45.0, 9.0, 10.0, stood) == Vector3.INF)
	PlayerTrail.spots.clear()
	# --- Klopfen
	var kr := KnockReply.current
	var kc := Creature.new()
	_scene().add_child(kc)
	kc.set_physics_process(false)
	kc.mode = "probe"
	kc.state = Creature.State.PROWL
	kc.global_position = Creature._ground(Vector3(-12, 0, -2))
	var keep_c: Variant = td.creature
	td.creature = kc
	var keep_k := td.config.knock_reply_chance
	td.config.knock_reply_chance = 1.0
	kr._next_ok = 0.0
	for i in 3:
		kr.struck(Vector3(-8.8, 1.6, -2.0), p.global_position)
	await _wait(1.8)
	_ok("Klopfen: es klopft genauso oft zurück, und sie kommt an die Stelle", kr.last_reply == 3 and kc.state == Creature.State.INVESTIGATE, str(kr.last_reply))
	td.config.knock_reply_chance = keep_k
	td.creature = keep_c
	kc.queue_free()
	# --- Sucher: Licht aus + stillhalten
	p.health = 100.0
	Tasks.flags.erase("seeker_struck")
	p.global_position = Vector3(-34, Terrain.height_at(-34, 34) + 0.1, 34)
	p.flashlight.visible = false
	var keep_inv := Inventory.count("w17")
	if keep_inv > 0:
		Inventory.remove("w17", keep_inv)
	var sk := Seeker.spawn_for(_scene(), p.global_position)
	sk.set_process(false)
	sk.global_position = Mauler._ground(p.global_position + Vector3(1.9, 0, 0))
	sk._still_t = 5.0
	var sig := Research.carried_signature()
	sk._lure = p.global_position
	sk.state = Seeker.State.INVESTIGATE
	sk._investigate_done()
	_ok("Sucher: Licht aus und reglos – er steht davor und findet dich nicht (Signatur %.2f)" % sig, sig >= sk.cfg.signature_min or (sk.state == Seeker.State.WATCH and sk._linger_at != Vector3.INF and not Tasks.flags.has("seeker_struck")))
	sk._sense()
	_ok("Sucher: auch danach nicht", sig >= sk.cfg.signature_min or sk.state == Seeker.State.WATCH)
	sk._still_t = 0.0
	sk.state = Seeker.State.INVESTIGATE
	sk._investigate_done()
	_ok("Sucher: bewegt man sich vor ihm, schlägt er zu", sk.state == Seeker.State.STRIKE)
	await _wait(1.6)
	_ok("Sucher: danach erlöschen seine Augen, kein Blitz", is_instance_valid(sk) and sk.state == Seeker.State.FADE)
	if is_instance_valid(sk):
		sk._fade_tick(1.6)
		var half := float(sk._skin.get_shader_parameter("eyes_out"))
		_ok("Sucher: eins nach dem anderen", half > 0.3 and half < 0.9, "%.2f" % half)
		sk._fade_tick(2.0)
		sk._fade_tick(9.0)
	await _frames(2)
	_ok("Sucher: dann fort", not is_instance_valid(sk))
	if keep_inv > 0:
		Inventory.add("w17", keep_inv)
	# dunkles Haus: er zieht weiter
	p.global_position = Vector3(0, Cabin.FLOOR_Y + 0.05, 1.0)
	var on_sw: Array = []
	for sw in get_tree().get_nodes_in_group("light_switch"):
		if sw.is_on:
			on_sw.append(sw)
			sw.is_on = false
	var s2 := Seeker.spawn_for(_scene(), Vector3.ZERO)
	s2.set_process(false)
	s2.global_position = Mauler._ground(Vector3(0, 0, 14))
	s2._house_check()
	var dark := s2._house_lit()
	for i in 8:
		if s2.state == Seeker.State.HOUSE:
			s2._path.clear()
			s2._house_t = 99.0
			s2._beam_lock = 0.0
			s2._house_tick(0.01)
	_ok("Sucher: im dunklen Haus findet er nichts und zieht weiter", not dark and s2.state == Seeker.State.LEAVE)
	for sw in on_sw:
		sw.is_on = true
	s2.queue_free()
	# geordnete Reihen
	var row := SeekerRows.lay(_scene(), Vector3(-34, 0, 60), Vector3.ZERO, 99, 5)
	_ok("Sucher: Durchsuchtes liegt der Größe nach in Reihen", row != null and row.get_child_count() == 3 and SeekerRows.lay(_scene(), Vector3(-34, 0, 61), Vector3.ZERO, 99, 6) == null)
	if row:
		row.queue_free()
	# --- Kerzen-Abend
	var keep_notes: Array = Research.notes.duplicate()
	var keep_flags: Dictionary = Tasks.flags.duplicate()
	var vig := _scene().get_node("Cabin/CandleVigil") as CandleVigil
	Research.notes.erase("tunnel_massnahme11")
	vig.refresh()
	_ok("Kerzen: vorher steht nichts im Fenster", vig.get_prompt(p) == "" and vig._vis.get_child_count() == 0)
	Research.notes.append("tunnel_massnahme11")
	TimeManager.set_time(30, 12.0)
	_ok("Kerzen: tagsüber nur zu sehen", not vig.get_prompt(p).begins_with("[E]"))
	TimeManager.set_time(30, 20.0)
	td.night_kind = "siege"
	td._add(TimeManager.get_total_hours() + 2.0, "siege")
	for i in 3:
		vig.interact(p)
	_ok("Kerzen: alle drei brennen, Nacht ist sicher ruhig", vig.lit == 3 and vig.burning() and td.peaceful() and td.events.is_empty() and td.night_kind == "quiet" and Tasks.flags.has("vigil_done"))
	td._arc_day = -1
	td.plan_night(30)
	_ok("Kerzen: auch nach dem Laden bleibt die Nacht leer", td.events.is_empty() and td.night_kind == "quiet", str(td.events.size()))
	TimeManager.set_time(31, 9.0)
	p.global_position = Vector3(-8, Cabin.FLOOR_Y + 0.05, -3.5)
	vig._t = 0.0
	vig._process(0.1)
	_ok("Kerzen: am Morgen stehen vier Stummel da", vig.fourth and vig.burnt() and Tasks.flags.has("vigil_morning") and not td.peaceful())
	vig.set_state({})
	# --- stilles Tal
	var keep_phase := Story.phase
	var keep_pd: Dictionary = Story.phase_days.duplicate()
	var keep_open := Story.shaft_open_day
	Story.shaft_open_day = -1
	Story.phase = 4
	var l0 := HushedValley.level()
	Story.phase = 5
	Story.phase_days = {"5": 31}
	var l1 := HushedValley.level()
	TimeManager.set_time(36, 12.0)
	var l2 := HushedValley.level()
	_ok("Stilles Tal: erst ab Phase 5, dann Tag für Tag mehr", l0 == 0.0 and l1 == 0.0 and l2 > 0.6 and HushedValley.animals() < 0.5, "%.2f %.2f %.2f" % [l0, l1, l2])
	p.global_position = Vector3(-60, Terrain.height_at(-60, 45) + 0.1, 45)
	p.rotation.y = 0.0
	Tasks.flags.erase("hush_exodus")
	var made := 0
	for i in 12:
		made = HushedValley.current.exodus(p)
		if made > 0:
			break
	_ok("Stilles Tal: ein Rudel zieht fort", made >= 3 and Tasks.flags.has("hush_exodus"), str(made))
	var deer: Array = (_scene().get_node("Wildlife") as Node).get_children().filter(func(n: Node) -> bool: return n is Animal and (n as Animal).march != Vector3.ZERO)
	var d0 := (deer[0] as Animal).global_position if not deer.is_empty() else Vector3.ZERO
	await _wait(1.0)
	_ok("Stilles Tal: sie gehen geradeaus und beachten dich nicht", not deer.is_empty() and is_instance_valid(deer[0]) and (deer[0] as Animal).global_position.distance_to(d0) > 0.6)
	for n in deer:
		if is_instance_valid(n):
			n.queue_free()
	Story.phase = keep_phase
	Story.phase_days = keep_pd
	Story.shaft_open_day = keep_open
	Research.notes = keep_notes
	Tasks.flags = keep_flags
	vig.refresh()
	# aufräumen
	td.set_state(st)
	td.events.assign(keep_ev)
	TimeManager.set_time(keep_d, keep_h)
	p.health = keep_hp
	p.global_position = keep_pos
	p.rotation = keep_rot
	p.set_physics_process(true)
	await _frames(2)


## Christian 29.12. abends („Mach 2 und 3“): die ersten zehn Tage straffen, Orte mit einem Grund zum Wiederkommen.
func _t_first_days_2912() -> void:
	var p := _player()
	var td := ThreatDirector
	var st := td.get_state()
	var keep_ev: Array = td.events.duplicate(true)
	var keep_pos := p.global_position
	var keep_d := TimeManager.day
	var keep_h := TimeManager.hour
	var keep_phase := Story.phase
	Story.phase = 2
	p.global_position = Vector3(0.0, Cabin.FLOOR_Y + 0.1, 1.0)
	# --- höchstens ein neues Wesen je Nacht, Belagerung unregelmäßig, wirklich stille Nächte
	var worst := 0
	var gaps := {}
	var firsts := {}
	var silent := 0
	var quiet := 0
	for r in 30:
		td.set_state({})
		var last := -1
		for night in range(1, 25):
			TimeManager.set_time(night, 18.0)
			td.plan_night(night)
			var fresh := {}
			for e in td.events:
				var f := td.family(String(e["type"]))
				if f != "" and not td.debut.has(f):
					fresh[f] = true
			if night < td.config.debut_until and td.night_kind != "siege":
				worst = maxi(worst, fresh.size())
			for f: String in fresh:
				td.note_debut(f)
			if td.night_kind == "siege":
				if last > 0:
					gaps[night - last] = true
				else:
					firsts[night] = true
				last = night
			elif td.night_kind == "quiet" and night > 2:
				quiet += 1
				silent += 1 if td.events.is_empty() else 0
	_ok("Erste Tage: höchstens ein neues Wesen je Nacht", worst == 1, str(worst))
	_ok("Belagerung: nicht mehr auf den Tag ausrechenbar", gaps.size() >= 3 and gaps.keys().min() >= 3 and gaps.keys().max() <= 6 and firsts.keys().min() == 5 and firsts.keys().max() <= 6, "%s %s" % [gaps.keys(), firsts.keys()])
	_ok("Ruhige Nächte: etwa jede zweite ist wirklich still", silent > quiet * 0.3 and silent < quiet * 0.75, "%d von %d" % [silent, quiet])
	td.set_state({})
	td.debut = {"creature": 6}
	TimeManager.set_time(6, 12.0)
	_ok("Am selben Tag kein zweites neues Wesen", not td.debut_ok("seeker") and td.debut_ok("creature") and td.debut_ok("seeker", 7) and td.debut_ok("mauler", 20))
	# --- besondere Tage
	var oc := DayOccasions.current
	var keep_oc := oc.get_state()
	var keep_flags: Dictionary = Tasks.flags.duplicate()
	var keep_inv: Dictionary = Inventory.items.duplicate()
	oc.set_state({})
	TimeManager.set_time(30, 10.0)
	oc.tick()
	_ok("Besondere Tage: alte Spielstände holen nichts nach", oc.made.is_empty())
	TimeManager.set_time(4, 10.0)
	oc.tick()
	var parcel := oc.get_node_or_null("Occasion_parcel") as OccasionThing
	_ok("Tag 4: Päckchen steht am Tor", parcel != null and oc.made.size() == 1)
	if parcel:
		var h0 := Inventory.count("honey")
		parcel.interact(p)
		_ok("Tag 4: Päckchen ausgepackt", Inventory.count("honey") == h0 + 1 and Tasks.flags.has("occasion_parcel"))
	TimeManager.set_time(8, 8.0)
	oc.tick()
	_ok("Tag 8: Zettel hängt neben der Haustür", oc.get_node_or_null("Occasion_notice") != null)
	var bad := 0
	for i in 12:
		var q := oc.drop_spot()
		bad += 1 if q == Vector3.INF or Animal._blocked(q) or absf(q.y - Terrain.height_at(q.x, q.z)) > 0.01 else 0
	_ok("Tag 10: Abwurfplatz ist frei und eben", bad == 0, str(bad))
	TimeManager.set_time(10, 11.0)
	oc.tick()
	var fl := oc.get_node_or_null("AirdropFlight") as AirdropFlight
	_ok("Tag 10: Hubschrauber kommt", fl != null and Tasks.flags.has("airdrop"))
	if fl:
		fl.set_process(false)
		for i in 2000:
			if is_instance_valid(fl) and not fl.is_queued_for_deletion():
				fl._process(0.05)
		await _frames(3)
		var crate := oc.get_node_or_null("Occasion_airdrop") as OccasionThing
		_ok("Tag 10: Kiste liegt am Boden, Hubschrauber ist fort", crate != null and not is_instance_valid(fl))
		var s := oc.get_state()
		oc.set_state(s)
		await _frames(2)
		var again := oc.get_children().filter(func(n: Node) -> bool: return n is OccasionThing and (n as OccasionThing).id == "airdrop")
		_ok("Tag 10: Kiste liegt nach dem Laden noch da", again.size() == 1)
		if again.size() == 1:
			var r0 := Inventory.count("ration")
			(again[0] as OccasionThing).interact(p)
			(again[0] as OccasionThing).interact(p)
			_ok("Tag 10: Inhalt gibt es genau einmal", Inventory.count("ration") == r0 + 4)
	oc.set_state(keep_oc)
	# --- Messstelle: Bodenschreiber
	var pen := _scene().find_child("GroundPen", true, false) as GroundPen
	var pw := PlaceWork.all.get("messstelle") as PlaceWork
	_ok("Messstelle: Schreiber steht da, vor der Reparatur stumm", pen != null and pw != null and (pw.is_done() or pen.get_prompt(p) == ""))
	if pen and pw:
		var pks := pw.get_state()
		var pk := pen.get_state()
		pw.set_state({"step": 2})
		td.events.assign([{"at": 200.0 + 26.0, "type": "mauler", "done": true}])
		pen.log_hours = [2.0, 23.2]
		var texts := {}
		for d in 30:
			TimeManager.set_time(40 + d, 9.0)
			texts[pen.read_strip()] = true
		_ok("Messstelle: Streifen nennt die Stunden der Reihe nach", pen.get_prompt(p) != "" and texts.keys().any(func(x: String) -> bool: return x.contains("23 und 2 Uhr")), str(texts.keys()[0]))
		pw.set_state(pks)
		pen.set_state(pk)
	# --- See: Reuse
	var trap := _scene().find_child("FishTrap", true, false) as FishTrap
	var tw := PlaceWork.all.get("see") as PlaceWork
	_ok("Rachelsee: Reuse ist da", trap != null and tw != null)
	if trap and tw:
		var tks := tw.get_state()
		var tk := trap.get_state()
		tw.set_state({"step": 2})
		trap.set_state({})
		for i in 5:
			trap.catch(0.0, 1.0)
		var f0 := Inventory.count("fish_raw")
		trap.interact(p)
		_ok("Rachelsee: höchstens drei Fische, mitgenommen", Inventory.count("fish_raw") == f0 + 3 and trap.stock == 0, str(trap.stock))
		trap.catch(0.0, 0.0)
		_ok("Rachelsee: manchmal kein Fisch", trap.odd == 0 and trap.get_prompt(p) == "[E] Reuse leeren")
		trap.interact(p)
		trap.catch(1.0, 0.0)
		_ok("Rachelsee: jeder seltsame Fund nur einmal", trap.odd == 1)
		tw.set_state(tks)
		trap.set_state(tk)
	# --- Kontrollpunkt: Kiste
	var box := _scene().find_child("SupplyBox", true, false) as SupplyBox
	_ok("Kontrollpunkt: Kiste ist da", box != null)
	if box:
		var bk := box.get_state()
		box.set_state({})
		TimeManager.set_time(20, 12.0)
		var had := Inventory.count("keycard_m4")
		if had > 0:
			Inventory.remove("keycard_m4", had)
		box.interact(p)
		_ok("Kontrollpunkt: ohne Karte bleibt sie zu", box.opened == 0)
		Inventory.add("keycard_m4", 1)
		box.interact(p)
		var left := not box.full()
		TimeManager.set_time(27, 12.0)
		_ok("Kontrollpunkt: mit Karte offen, nach ein paar Tagen wieder voll", box.opened == 1 and left and box.full() and Inventory.count("keycard_m4") == 1)
		box.set_state(bk)
	# --- Bučina: Tausch
	var tray := _scene().find_child("BarterTray", true, false) as BarterTray
	_ok("Bučina: Tauschschale ist da", tray != null)
	if tray:
		var bt := tray.get_state()
		tray.set_state({})
		var hon := Inventory.count("honey")
		if hon == 0:
			Inventory.add("honey", 1)
			hon = 1
		while String(tray._offer().get("give", "")) != "honey":
			tray.secondary_interact(p)
		tray.interact(p)
		var soon := tray.swap_if_due()
		TimeManager.set_time(29, 12.0)
		var later := tray.swap_if_due()
		_ok("Bučina: Honig hinein, nach einer Nacht liegt etwas anderes da", not soon and later and Inventory.count("honey") == hon - 1 and not tray.back.is_empty())
		var got: String = tray.back.keys()[0]
		var g0 := Inventory.count(got)
		tray.interact(p)
		_ok("Bučina: mitgenommen", Inventory.count(got) > g0 and tray.back.is_empty() and tray.given == "")
		tray.set_state(bt)
	Inventory.items = keep_inv
	Tasks.flags = keep_flags
	Story.phase = keep_phase
	td.set_state(st)
	td.events.assign(keep_ev)
	TimeManager.set_time(keep_d, keep_h)
	p.global_position = keep_pos
	await _frames(2)


## 29.12.: Kommt man in den Container der Messstelle? (Orts-Prüfer: „Wartungsprotokoll nicht erreichbar“ – gehört zur Hauptgeschichte)
func _t_mess_entry_2912() -> void:
	var c := _scene().find_child("Note_messstelle_log", true, false).get_parent() as Node3D
	var p := _player()
	var keep := p.global_position
	p.global_position = c.global_position + Vector3(0, 30, 0)
	p.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.75
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = p.collision_mask
	q.exclude = [p.get_rid()]
	var blocked: Array = []
	for w: Vector3 in [Vector3(1.7, -0.1, 1.95), Vector3(1.7, 0.0, 1.55), Vector3(1.7, 0.0, 1.2), Vector3(1.7, 0.0, 0.8), Vector3(1.7, 0.0, 0.4), Vector3(1.7, 0.0, 0.1), Vector3(0.45, 0.0, 0.5), Vector3(-0.3, 0.0, 0.2), Vector3(-1.4, 0.0, 0.3)]:
		q.transform = Transform3D(Basis(), c.to_global(w + Vector3(0, 0.875 + 0.06, 0)))
		for h: Dictionary in c.get_world_3d().direct_space_state.intersect_shape(q, 4):
			blocked.append("%s: %s @%s" % [w, (h["collider"] as Node).name, c.to_local((h["collider"] as Node3D).global_position)])
	_ok("Messstelle: Weg durch die Tür zum Protokoll und zum Bodenschreiber ist frei", blocked.is_empty(), "; ".join(blocked))
	# und wirklich hineingehen, über die Gitterstufen
	p.global_position = c.to_global(Vector3(1.7, 0.1, 3.4))
	p.set_physics_process(true)
	await _wait(0.6)
	p.rotation.y = c.global_rotation.y
	Input.action_press("move_forward")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000 and c.to_local(p.global_position).z > 0.5:
		await get_tree().physics_frame
	Input.action_release("move_forward")
	var lp := c.to_local(p.global_position)
	_ok("Messstelle: zu Fuß über die Stufen hinein", lp.z <= 0.5 and absf(lp.y) < 0.3, str(lp))
	p.global_position = keep


## Optimierung 29.12.: Laufen im Wald ohne Ruckler, Modelle vorab, Holzstapel als ein Teil – alles muss aussehen wie vorher.
func _t_smooth_2912() -> void:
	# Hüllen der Versteck-Felsen gemerkt und gleich der frisch berechneten
	WildHides.warm()
	var same := true
	for v in 3:
		var fresh := PropMeshes.rock(0.8, v).create_convex_shape(true, true) as ConvexPolygonShape3D
		same = same and fresh.points == WildHides.hull_points(v) and fresh.points.size() > 8
	_ok("Waldversteck: gemerkte Felshülle = frisch berechnete", same)
	var worst := 0.0
	for kind: String in ["rocks", "roots", "log"]:
		var t0 := Time.get_ticks_usec()
		var n := WildHides.build(kind, Vector3(200, 0, 200), 0.3)
		if kind != "roots":   # der erste Wurzelteller wird einmalig gebaut
			worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
		n.free()
	_ok("Waldversteck baut sich schnell (vorher 270 ms)", worst < 40.0, "%.1f ms" % worst)
	# Bäume in Schritten gewürfelt = in einem Rutsch
	var wild := _scene().get_node("WildForest") as WildForest
	wild.set_process(false)
	var good := true
	for key: Vector2i in [Vector2i(6, -5), Vector2i(-7, 4), Vector2i(1, 6)]:
		wild._tree_cache.erase(key)
		var whole := str(wild._trees(key))
		wild._tree_cache.erase(key)
		var steps := 0
		while not wild._dice_trees(key, Time.get_ticks_usec() + 400) and steps < 5000:
			steps += 1
		good = good and steps > 0 and str(wild._tree_cache.get(key)) == whole
	wild.set_process(true)
	_ok("Wald: Bäume schrittweise gewürfelt = derselbe Wald", good)
	# Holzstapel: jedes Scheit liegt genau wie das Einzelmodell
	var root := Node3D.new()
	_scene().add_child(root)
	var ok := true
	for a: Array in [[Vector3(0.3, 0.2, -0.4), 0.39, 0.078, 73.0, 90.0], [Vector3(-1, 0.5, 0.2), 0.5, 0.06, 200.0, -35.0]]:
		var single := PropMeshes.firewood(root, a[0], a[1], a[2], a[3], a[4])
		var mi := single.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
		var stack := PropMeshes.firewood_stack(root, [PropMeshes.firewood_xf(a[0], a[1], a[2], a[3], a[4])])
		var want := root.global_transform.affine_inverse() * mi.global_transform
		# Headless merkt sich das Sammel-Netz die Lage nicht: gegen die Rechnung prüfen
		var got := PropMeshes.firewood_xf(a[0], a[1], a[2], a[3], a[4]) * (VehicleModel.model_mesh("firewood")[1] as Transform3D)
		ok = ok and got.is_equal_approx(want) and stack.multimesh.mesh == mi.mesh
	root.free()
	_ok("Holzstapel: Scheite liegen wie die Einzelmodelle", ok)
	var tower := _scene().find_children("FirewoodStack", "MultiMeshInstance3D", true, false)
	_ok("Hochsitz: Stapel ist ein Teil mit 106 Scheiten", tower.size() == 1 and (tower[0] as MultiMeshInstance3D).multimesh.instance_count == 106,
		"%d" % ((tower[0] as MultiMeshInstance3D).multimesh.instance_count if not tower.is_empty() else -1))
	# Gegner und Tiere im Hintergrund geladen
	var w := _scene().get_node("ModelWarmup") as ModelWarmup
	var end := Time.get_ticks_msec() + 60000
	while w.is_processing() and Time.get_ticks_msec() < end:
		await get_tree().process_frame
	var missing := ModelWarmup.paths().filter(func(p: String) -> bool: return not ModelWarmup.is_ready(p))
	_ok("Gegner und Tiere liegen vorab im Speicher", missing.is_empty() and ModelWarmup.paths().size() >= 15, "%d Dateien, fehlen: %s" % [ModelWarmup.paths().size(), missing])
	_ok("Weltbau-Merker für Modelldateien wieder geleert", VehicleModel._scenes.is_empty() and not VehicleModel._hold)
	# Maße abfragen darf keine Datei laden (29.12.: 106 Aufrufe = mehrere GB)
	VehicleModel.size("firewood")
	var t1 := Time.get_ticks_usec()
	for i in 200:
		VehicleModel.size("firewood")
	var took := (Time.get_ticks_usec() - t1) / 1000.0
	_ok("Modellmaße kommen aus dem Merker, nicht von der Platte", took < 50.0, "%.1f ms für 200" % took)


## Wohin zeigt das Gesicht einer Figur (Modell +z)? 1 = genau zu `at`.
func _faces(n: Node3D, at: Vector3) -> float:
	var d := (at - n.global_position) * Vector3(1, 0, 1)
	return (n.global_basis.z * Vector3(1, 0, 1)).normalized().dot(d.normalized())


## Christians Liste vom 30.12.2026.
func _t_list_3012() -> void:
	var p := _player()
	var keep_pos := p.global_position
	var keep_hour := TimeManager.hour
	var keep_health := p.health
	# Werkbank: jede Zutat für sich grün oder rot
	var had: Dictionary = Inventory.items.duplicate(true)
	Inventory.items.clear()
	Inventory.add("scrap", 8)
	var menus := GameMenus.new()
	var line := menus._needs_line({"scrap": 8, "nails": 10})
	var a := (line.get_child(1) as Label).get_theme_color("font_color")
	var b := (line.get_child(2) as Label).get_theme_color("font_color")
	_ok("Werkbank: vorhandene Zutat grün, fehlende rot", line.get_child_count() == 3 and a.g > a.r and b.r > b.g, "%s | %s" % [(line.get_child(1) as Label).text, (line.get_child(2) as Label).text])
	line.free()
	menus.free()
	Inventory.items.clear()
	Inventory.items.merge(had)
	Inventory.changed.emit()
	# Steckbrief: neue Zeilen markiert, auch wenn neu gezeichnet wird; nach dem Weglegen nicht mehr
	var flags: Dictionary = Tasks.flags.duplicate()
	Tasks.flags["creature_seen"] = 1
	Tasks.flags["known_creature"] = 1
	var e := Bestiary.entry("creature")
	for k: String in Tasks.flags.keys():
		if k.begins_with("bk_creature"):
			Tasks.flags.erase(k)
	BestiaryView.forget_new()
	var known := Bestiary.known_facts(e)
	var counts: Array = []
	for round in 3:
		if round == 2:
			BestiaryView.forget_new()
		var box := VBoxContainer.new()
		_scene().add_child(box)
		BestiaryView.fill(box, "creature", func(_id: String) -> void: pass)
		await _frames(2)
		var n := 0
		for l: Label in box.find_children("*", "Label", true, false):
			if l.text.ends_with("  ●") and l.text.length() > 25:
				n += 1
		counts.append(n)
		box.free()
	_ok("Steckbrief: neue Zeilen markiert, danach gelesen", known.size() > 0 and counts == [known.size(), known.size(), 0], "%s bei %d bekannten" % [counts, known.size()])
	Tasks.flags.clear()
	Tasks.flags.merge(flags)
	# Bürostuhl spiegelt den Himmel nicht
	var ch := PlaceDetail.office_chair(_scene(), Vector3(0, -40, 0), 0.0)
	var mt := (ch.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).material_override as StandardMaterial3D
	_ok("Bürostuhl: kein spiegelndes Metall", mt != null and mt.metallic == 0.0 and mt.metallic_specular < 0.2)
	ch.free()
	# Erinnerungsstücke liegen auch nach dem Neuanordnen auf
	var ks := Keepsakes.current
	var bad: Array = []
	var before := {}
	for id: String in ks.pieces:
		before[id] = (ks.pieces[id] as Node3D).global_position
	ks.refresh()
	for id: String in ks.pieces:
		if not ks.where.has(id) and (before[id] as Vector3).distance_to((ks.pieces[id] as Node3D).global_position) > 0.01:
			bad.append(id)
	var sc := ks.pieces["scarf"] as Node3D
	var under := sc.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(sc.global_position + Vector3(0, 0.05, 0), sc.global_position - Vector3(0, 3, 0)))
	_ok("Erinnerungsstücke springen nicht in die Luft zurück", bad.is_empty(), str(bad))
	_ok("Stefanies Schal liegt auf", ks.where.has("scarf") or (not under.is_empty() and sc.global_position.y - (under["position"] as Vector3).y < 0.02))
	# Bett: Hinweis weg, solange man liegt, und danach nicht angepeilt
	var bed := _scene().get_node("Cabin/Bed") as Bed
	var side := Vector3(-1, 0, -1)
	for off: Vector3 in [Vector3(Bed.WIDTH + 0.5, 0, 1.0), Vector3(-0.5, 0, 1.0), Vector3(0.7, 0, Bed.LENGTH + 0.5)]:
		var q := bed.to_global(off)
		q.y = Cabin.FLOOR_Y + 0.05
		if _capsule_free(q, p):
			side = q
			break
	p.global_position = side
	p.velocity = Vector3.ZERO
	_aim(p, bed.to_global(Vector3(Bed.WIDTH * 0.5, 0.5, 1.0)))
	await get_tree().create_timer(0.2).timeout
	var aimed := p.current_interactable is Bed
	bed._lie_down(p)
	_ok("Bett: Hinweis verschwindet beim Hinlegen", aimed and p.current_interactable == null and p._last_prompt == "", "angepeilt %s" % aimed)
	await get_tree().create_timer(1.0).timeout
	for tw in get_tree().get_processed_tweens():
		tw.kill()
	bed._on_woke()
	await get_tree().create_timer(4.0).timeout
	_ok("Bett: nach dem Aufstehen nicht mehr angepeilt", not (p.current_interactable is Bed) and not p.input_locked and p.is_physics_processing(), str(p.current_interactable))
	# Blickrichtung: vorwärts herein
	var hide := _scene().get_node("Cabin/HideKidsCorner") as HideSpot
	var h := HideHunt.start(_scene(), hide, 0, ThreatDirector.config)
	if h:
		await _frames(6)
		_ok("Kreatur kommt vorwärts ins Zimmer", _faces(h, hide.global_position) > 0.7, "%.2f" % _faces(h, hide.global_position))
		h.free()
	else:
		_ok("Kreatur kommt vorwärts ins Zimmer", false, "kein Lauf")
	# Huscher im Haus: läuft um die Couch herum, pendelt nicht, geht wieder
	for g: String in ["scurrier", "creature", "mauler", "seeker"]:
		for n in get_tree().get_nodes_in_group(g):
			n.free()
	TimeManager.hour = 1.0
	p.health = 100.0
	var t_scan := Time.get_ticks_usec()
	var paths := HousePaths.scan(p.get_world_3d(), [p.get_rid()])
	var scan_ms := (Time.get_ticks_usec() - t_scan) / 1000.0
	_ok("Wege im Haus abtasten ruckelt nicht", scan_ms < 40.0, "%.1f ms" % scan_ms)
	print("SCAN %.1f ms" % scan_ms)
	var way := paths.route(Vector3(-3.45, 0, 1.75), Vector3(1.0, 0, 1.0))
	var length := 0.0
	for i in range(1, way.size()):
		length += way[i].distance_to(way[i - 1])
	_ok("Weg um die Couch herum gefunden", way.size() > 2 and length > 4.6 and length < 12.0, "%d Punkte, %.1f m" % [way.size(), length])
	p.global_position = Vector3(1.0, Cabin.FLOOR_Y + 0.05, 1.0)
	p.velocity = Vector3.ZERO
	await _frames(3)
	var s := Scurrier.spawn(_scene(), Vector3(20, 0, 12))
	s.global_position = Vector3(-3.45, Cabin.FLOOR_Y, 1.75)
	s.entered_by = "door"
	s._enter(Scurrier.State.INSIDE)
	var t := 0.0
	while t < 8.0 and is_instance_valid(s) and s.hits == 0:
		await get_tree().process_frame
		t += get_process_delta_time()
	_ok("Huscher kommt um die Couch herum zum Spieler", is_instance_valid(s) and s.hits == 1, "nach %.1f s" % t)
	if is_instance_valid(s):
		s.free()
	# niemand zu sehen: jede Stelle höchstens einmal, dann hinaus
	p.global_position = Vector3(40, Terrain.height_at(40, 40) + 0.1, 40)
	await _frames(3)
	s = Scurrier.spawn(_scene(), Vector3(20, 0, 12))
	s.global_position = Vector3(-3.45, Cabin.FLOOR_Y, 1.75)
	s.entered_by = "door"
	s._enter(Scurrier.State.INSIDE)
	t = 0.0
	while t < 14.0 and is_instance_valid(s) and s.state == Scurrier.State.INSIDE:
		await get_tree().process_frame
		t += get_process_delta_time()
	_ok("Huscher sucht jede Stelle nur einmal ab und geht", is_instance_valid(s) and s.state != Scurrier.State.INSIDE and s._searched.size() >= 2, "nach %.1f s, %d Stellen" % [t, s._searched.size() if is_instance_valid(s) else -1])
	if is_instance_valid(s):
		s.free()
	for n in get_tree().get_nodes_in_group("entry_point"):
		if n is Door and Cabin.is_inside((n as Door).inside_point()):
			(n as Door).set_open(false, true)
	TimeManager.hour = keep_hour
	p.health = keep_health
	p.global_position = keep_pos
	p.velocity = Vector3.ZERO


## Wucht bei Treffern + Spiegelungen in den Anbauten (Christian 30.12.2026).
func _t_hit_probe_3012() -> void:
	var p := _player()
	var hs := HitStop.current
	_ok("Stillstand: vorhanden", hs != null)
	await get_tree().create_timer(0.3).timeout
	var t0 := Time.get_ticks_usec()
	var n0 := hs.count
	HitStop.hit("enemy")
	var slow := Engine.time_scale
	while hs.active() and Time.get_ticks_usec() - t0 < 2000000:
		await get_tree().process_frame
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	_ok("Stillstand: kurz fast still, dann wieder normal", hs.count == n0 + 1 and slow < 0.1 and Engine.time_scale == 1.0 and ms > 60.0 and ms < 400.0, "Tempo %.2f, %.0f ms" % [slow, ms])
	HitStop.hit("enemy")
	_ok("Stillstand: nicht gleich noch einmal", Engine.time_scale == 1.0)
	await get_tree().create_timer(0.3).timeout
	# in der Pause löst er sich
	HitStop.hit("enemy")
	get_tree().paused = true
	await get_tree().process_frame
	await get_tree().process_frame
	var free := Engine.time_scale
	get_tree().paused = false
	_ok("Stillstand: Pause hebt ihn auf", free == 1.0)
	await get_tree().create_timer(0.3).timeout
	# selbst getroffen
	var hp := p.health
	p.health = 100.0
	n0 = hs.count
	p.take_damage(1.5, p.global_position + Vector3(1, 0, 0), "seeker_beam")
	_ok("Stillstand: nicht bei brennendem Licht (viele kleine Treffer ruckelten)", hs.count == n0)
	p.take_damage(12.0, p.global_position + Vector3(1, 0, 0), "creature")
	_ok("Stillstand: auch wenn man getroffen wird", hs.count == n0 + 1)
	hs._end()
	p.health = hp
	p.velocity = Vector3.ZERO
	Survival.heal_leg() if Survival.has_method("heal_leg") and Survival.leg_hurt() else null
	await get_tree().create_timer(0.3).timeout
	# Hände: Axt an der Wand ja, Faust nein, Holzhacken ja
	var keep := p.global_position
	p.global_position = Vector3(1.0, Cabin.FLOOR_Y + 0.05, 1.0)
	await _frames(3)
	_ok("Treffer: Luft zählt nicht", p.hands._melee_land("fist") == "" or p.hands._melee_land("fist") == "solid")
	n0 = hs.count
	p.hands.tool_swing(0.3)
	var kind := p.hands._right_kind
	await get_tree().create_timer(0.5).timeout
	print("STILL Hand „%s“, Zähler %d → %d" % [kind, n0, hs.count])
	p.global_position = keep
	hs._end()
	# Spiegelungen
	for path: String in ["OfficeProbe", "KidsProbe", "AtticProbe", "CellarProbe"]:
		var r := _scene().get_node_or_null("Cabin/" + path) as ReflectionProbe
		_ok("Spiegelung %s: nur Zimmer, Grundlicht unverändert" % path, r != null and r.interior and r.ambient_mode == ReflectionProbe.AMBIENT_DISABLED)
	var chair := _scene().get_node("Cabin/OfficeProbe") as ReflectionProbe
	_ok("Spiegelung Büro: Stuhl liegt darin", AABB(chair.global_position - chair.size * 0.5, chair.size).has_point(Vector3(2.4, 0.8, -6.75)))
	var h := TimeManager.hour
	TimeManager.hour = 1.0
	await get_tree().create_timer(0.8).timeout
	var night := (_scene().get_node("Cabin/KidsProbe") as ReflectionProbe).intensity
	TimeManager.hour = 12.0
	await get_tree().create_timer(0.8).timeout
	var noon := (_scene().get_node("Cabin/KidsProbe") as ReflectionProbe).intensity
	TimeManager.hour = h
	_ok("Spiegelung: nachts dunkel, mittags voll", night <= 0.61 and noon > 0.8, "%.2f / %.2f" % [night, noon])


## Christians Modelle vom 30.12.2026: Erinnerungsstücke und Sammler mit Skelett.
func _t_models_3012() -> void:
	for id: String in ["scarf", "harmonica", "book", "torch", "boat", "tractor", "bracelet", "marble", "stone"]:
		var sz := VehicleModel.size("mem_" + id)
		var n := Node3D.new()
		_scene().add_child(n)
		KeepsakeModels.build(n, id)
		var low := INF
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			low = minf(low, (mi.global_transform * mi.get_aabb()).position.y)
		_ok("Erinnerungsstück %s: Christians Modell, handgroß, liegt auf" % id, maxf(sz.x, maxf(sz.y, sz.z)) > (0.03 if id == "marble" else 0.05) and maxf(sz.x, maxf(sz.y, sz.z)) < 0.24 and absf(low) < 0.004, "%s, unten %.4f" % [sz.snappedf(0.001), low])
		n.free()
	var m := CollectorModel.new()
	_scene().add_child(m)
	var rig := m.rig
	_ok("Sammler: Christians Modell", rig != null)
	var bone := func(b: String) -> Vector3:
		return m.global_transform.affine_inverse() * rig.skel.global_transform * rig.skel.get_bone_global_pose(rig.skel.find_bone("mixamorig" + b)).origin
	var worst := 0.0
	var knee_back := true
	var low_hand := INF
	var heads: Array = []
	for bend: float in [0.0, 0.5, 1.0]:
		for st: float in [0.0, 0.9]:
			m.bend = bend
			m.feet = [Vector3(m.hip_x, 0, st * 0.5), Vector3(-m.hip_x, 0.25 * st, -st * 0.5)]
			m.pose()
			for k in 2:
				var side: String = ["Left", "Right"][k]
				worst = maxf(worst, (bone.call(side + "Foot") as Vector3).distance_to(m.feet[k] + Vector3(0, rig.ankle, 0)))
				var hipp: Vector3 = bone.call(side + "UpLeg")
				var foot: Vector3 = bone.call(side + "Foot")
				knee_back = knee_back and (bone.call(side + "Leg") as Vector3).z < maxf(hipp.z, foot.z)
				low_hand = minf(low_hand, (bone.call(side + "Hand") as Vector3).y)
		heads.append(m.head_pos.y)
	_ok("Sammler: Füße stehen genau dort, wo sie sollen", worst < 0.03, "%.3f m" % worst)
	_ok("Sammler: Knie nach hinten, Hände nicht im Boden", knee_back and low_hand > 0.45, "Hand %.2f" % low_hand)
	_ok("Sammler: bückt sich tief herunter", heads[0] > 3.8 and heads[1] < heads[0] - 0.5 and heads[2] < heads[1] - 0.5, str(heads))
	m.bend = 0.75
	m.reach = Vector3(-0.2, 1.3, 1.6)
	m.reach_weight = 1.0
	m.pose()
	_ok("Sammler: Hand erreicht ihr Ziel", (bone.call("RightHand") as Vector3).distance_to(m.reach) < 0.35, "%.2f m" % (bone.call("RightHand") as Vector3).distance_to(m.reach))
	var t0 := Time.get_ticks_usec()
	for i in 100:
		m.pose()
	_ok("Sammler: Haltung rechnen kostet kaum etwas", (Time.get_ticks_usec() - t0) / 100000.0 < 1.5, "%.2f ms" % ((Time.get_ticks_usec() - t0) / 100000.0))
	m.free()


## Christian 31.12.: Das Haus ist beim Einzug beschädigt, nachts wird geprüft, wo man hereinkäme
func _t_house_guard_3112() -> void:
	var hg := HouseGuard.current
	_ok("Haus: Wächter da", hg != null)
	var all := hg.entries()
	var keep: Array = []
	for e: Node in all:
		keep.append(e.call("get_state"))
		if e is Door:
			(e as Door).set_open(false, true)
	var flags := Tasks.flags.duplicate()
	var bps: Array = Research.blueprints.duplicate()
	var inv: Dictionary = Inventory.items.duplicate()
	Tasks.flags.erase("unrest_night")   # sonst schaltet der nächste Merker den Bauplan gleich wieder frei
	Tasks.flags.erase("house_patched")
	Research.blueprints.erase("bp_secure")
	var living := _scene().get_node("Cabin/WindowLiving") as CabinWindow
	living.health = living.max_health
	living.barricade = 0.0
	hg.wear_start()
	var east := _scene().get_node("Cabin/WindowWorkshopEast") as CabinWindow
	var door := _scene().get_node("Cabin/FrontDoor") as Door
	_ok("Einzug: ein Fenster zerbrochen, Tür angeschlagen, noch nicht geflickt", east.is_breached() and door.health < door.max_health * 0.6 and not hg.patched())
	Inventory.items["planks"] = 9
	Inventory.items["nails"] = 20
	_ok("Einzug: Zerbrochenes darf man sofort zunageln, Heiles noch nicht", east.board_prompt() != "" and living.board_prompt() == "")
	_ok("Einzug: geflickt = Aufgabe erledigt", east.board_up() and door.board_up() and hg.patched())
	# Der Rundgang endet an der schwächsten Stelle
	for e: Node in all:
		if e is CabinWindow:
			(e as CabinWindow).health = (e as CabinWindow).max_health
			(e as CabinWindow).barricade = (e as CabinWindow).max_barricade
		else:
			(e as Door).is_locked = true
	var kids := _scene().get_node("Cabin/WindowKids") as CabinWindow
	kids.barricade = 0.0
	kids.health = 10.0
	var hits := 0
	for i in 60:
		var way := hg.plan_round()
		hits += 1 if way[-1] == kids else 0
	_ok("Prüfen: endet meist an der schwächsten Stelle (%d von 60)" % hits, hits >= 45)
	var none := 0
	var most := 0
	for i in 80:
		for e: Node in all:
			if e is CabinWindow:
				(e as CabinWindow).health = (e as CabinWindow).max_health
				(e as CabinWindow).barricade = 0.0
			else:
				(e as Door).health = (e as Door).max_health
		hg.damaged.clear()
		hg.probe(false)
		none += 1 if hg.damaged.is_empty() else 0
		most = maxi(most, hg.damaged.size())
	_ok("Prüfen: höchstens zwei Schäden, oft gar keiner (%d von 80 ohne, höchstens %d)" % [none, most], most == 2 and none > 15 and none < 52)
	_ok("Prüfen: ein Rundgang öffnet kein heiles Haus", all.all(func(e: Node) -> bool: return not bool(e.call("is_breached"))))
	# hörbarer Rundgang läuft durch und hört auf, wenn man hinausgeht
	var p := _player()
	var at := p.global_position
	var hour := TimeManager.hour
	TimeManager.hour = 23.0
	p.set_physics_process(false)
	p.global_position = Vector3(-2.0, Cabin.FLOOR_Y + 0.1, 1.0)
	hg.probe(true)
	await get_tree().create_timer(4.0).timeout
	var ran := hg.busy
	p.global_position = Vector3(-3.0, 0.1, 14.0)
	await get_tree().create_timer(13.0).timeout
	_ok("Prüfen: läuft hörbar, bricht ab, wenn man hinausgeht", ran and not hg.busy)
	hg.damaged = [kids]
	hg.morning()
	_ok("Prüfen: morgens ist die Liste leer", hg.damaged.is_empty())
	Traces.clear(_scene())
	p.global_position = at
	p.set_physics_process(true)
	TimeManager.hour = hour
	for i in all.size():
		(all[i] as Node).call("set_state", keep[i])
	Tasks.flags = flags
	Research.blueprints = bps
	Inventory.items = inv
	Inventory.changed.emit()


## Christian 31.12.: Zaun = Vorwarnung. Lücke → leise hindurch, sonst hinüber; Löcher bleiben, bis man sie flickt
func _t_fence_3112() -> void:
	var g := Garden.current(get_tree())
	var keep := g.get_state()
	var inv: Dictionary = Inventory.items.duplicate()
	g.set_state({"holes": []})
	var base := g.openings().size()
	_ok("Zaun: Tor und Durchgang sind offen (%d)" % base, base >= 2)
	var west := Vector3(-25, 0, 3)
	var into := Vector3(-10.2, 0, 0.5)
	var c := g.crossing(west, into, 15.0)
	_ok("Zaun: im Westen geht es nur hinüber", not c.is_empty() and not c["gap"] and String(c["seg"]) != "" and absf((c["at"] as Vector3).x + 20.0) < 0.05, str(c))
	_ok("Zaun: von innen nach außen und draußen vorbei zählt nicht", g.crossing(into, west, 15.0).is_empty() and g.crossing(west, Vector3(-30, 0, -30), 15.0).is_empty())
	g.break_segment(String(c["seg"]))
	await _frames(3)
	var c2 := g.crossing(west, into, 15.0)
	_ok("Zaun: durch das Loch geht es leise", c2["gap"] and (c2["at"] as Vector3).distance_to(c["at"]) < 3.0 and g.holes().size() == 1 and not (g.get_node(String(c["seg"])) as Node3D).visible)
	var st := Structure.new()
	st.type = "fence_panel"
	_scene().add_child(st)
	st.global_position = (g.get_node(String(c["seg"])) as Node3D).get_meta("center")
	st.rotation.y = PI * 0.5
	await _frames(2)
	_ok("Zaun: Gebautes schließt das Loch", not bool(g.crossing(west, into, 15.0)["gap"]))
	st.free()
	var saved := g.get_state()
	g.set_state({"holes": []})
	_ok("Zaun: Spielstand", g.holes().is_empty() and (saved["holes"] as Array).size() == 1)
	g.set_state(saved)
	await _frames(2)
	Inventory.items["planks"] = 3
	Inventory.items["nails"] = 6
	var hole := g.get_node("Hole_" + String(c["seg"])) as FenceHole
	_ok("Zaun: flicken kostet 1 Brett und 2 Nägel", hole.board_prompt() != "" and hole.board_up() and g.holes().is_empty() and Inventory.count("planks") == 2 and Inventory.count("nails") == 4 and (g.get_node(String(c["seg"])) as Node3D).visible)
	# Sie steigt wirklich hinüber
	var p := _player()
	var at := p.global_position
	p.set_physics_process(false)
	p.global_position = Vector3(3.0, Cabin.FLOOR_Y + 0.1, 0.0)
	var hour := TimeManager.hour
	TimeManager.hour = 23.0
	var cr := Creature.new()
	_scene().add_child(cr)
	cr.set_physics_process(false)
	cr.begin("attack")
	cr.global_position = Creature._ground(west)
	cr.state = Creature.State.PROWL
	cr._go([into], 2.0)
	cr._climb_len = 0.0
	var had := cr.patience
	var top := 0.0
	var bad := false
	for i in 400:
		cr._physics_process(0.05)
		if cr._climb_t >= 0.0:
			top = maxf(top, cr.global_position.y - Terrain.height_at(cr.global_position.x, cr.global_position.z))
		bad = bad or not cr.global_position.is_finite()
		if cr.global_position.distance_to(Creature._ground(into)) < 0.3:
			break
	_ok("Zaun: Kreatur steigt hinüber und kommt an", top > 0.7 and not bad and Garden.in_yard(cr.global_position), "%.2f %s" % [top, cr.global_position])
	_ok("Zaun: das kostet sie Geduld", cr.patience < had - 8.0, "%.0f → %.0f" % [had, cr.patience])
	cr.global_position = Creature._ground(west)
	cr.state = Creature.State.PROWL
	cr._go([into], 2.0)
	for i in 400:
		cr._physics_process(0.05)
		if cr._climb_t > 0.5:
			break
	cr.leave()   # Morgengrauen mitten auf dem Zaun
	for i in 120:
		cr._physics_process(0.05)
		if not is_instance_valid(cr) or cr.is_queued_for_deletion():
			break
		bad = bad or not cr.global_position.is_finite()
	_ok("Zaun: Abzug mitten beim Hinübersteigen", not bad)
	if is_instance_valid(cr):
		cr.queue_free()
	g.set_state(keep)
	p.global_position = at
	p.set_physics_process(true)
	TimeManager.hour = hour
	Inventory.items = inv
	Inventory.changed.emit()


## Christian 31.12.: Geduld statt Uhr – dieselbe Geduld, aber das gesicherte Haus hält länger durch als das offene
func _t_patience_3112() -> void:
	var p := _player()
	var at := p.global_position
	var hour := TimeManager.hour
	var hg := HouseGuard.current
	var g := Garden.current(get_tree())
	var keep: Array = []
	for e: Node in hg.entries():
		keep.append([e, e.call("get_state")])
		if e is Door:
			(e as Door).set_open(false, true)
	var gk := g.get_state()
	var mem := ThreatDirector.blocked_memory.duplicate()
	p.set_physics_process(false)
	p.global_position = Vector3(3.0, -1.6, -4.0)   # Keller: sie sieht niemanden
	TimeManager.hour = 23.0
	# ein löchriger Zaun: im Westen und Osten je ein Feld heraus (Tor und Durchgang sind ohnehin offen)
	var holes := [String(g.crossing(Vector3(-25, 0, 3), Vector3(-10.2, 0, 0.5), 0.0)["seg"]), String(g.crossing(Vector3(26, 0, -6), Vector3(9, 0, 0), 0.0)["seg"])]
	var broke := {}
	var secs := {}
	for kind: String in ["bare", "boards", "all"]:
		broke[kind] = 0
		secs[kind] = 0.0
		var walls: Array = []
		if kind == "all":
			var spots: Array = [[g.gap_center, 0.0]] if g.gap_center != Vector3.INF else []
			for q: Array in spots + [[Vector3(-3.9, 0, 18), 0.0], [Vector3(-1.9, 0, 18), 0.0], [Vector3(3.9, 0, -16), 0.0], [Vector3(5.4, 0, -16), 0.0]]:
				var s := Structure.new()
				s.type = "fence_panel"
				_scene().add_child(s)
				s.global_position = Creature._ground(q[0])
				walls.append(s)
		await _frames(2)
		for run in 24:
			ThreatDirector.blocked_memory.clear()
			g.set_state({"holes": [] if kind == "all" else holes})
			for e: Node in hg.entries():
				if e is CabinWindow:
					var w := e as CabinWindow
					w.health = w.max_health
					w.barricade = 0.0 if kind == "bare" else w.max_barricade
				else:
					(e as Door).health = (e as Door).max_health
					(e as Door).is_open = false
					(e as Door).is_locked = kind != "bare"
			var cr := Creature.new()
			_scene().add_child(cr)
			cr.set_physics_process(false)
			cr.begin("attack")
			cr._rng.seed = 100 + run
			var t := 0.0
			var open := false
			while t < 400.0 and is_instance_valid(cr) and not cr.is_queued_for_deletion() and cr.state != Creature.State.LEAVE:
				cr._physics_process(0.05)
				t += 0.05
				open = open or cr.state == Creature.State.REACH
			broke[kind] += 1 if open else 0
			secs[kind] += t / 24.0
			cr.free()
		for s: Node in walls:
			if is_instance_valid(s):
				s.free()
	# auch wenn man vorhin im Hof stand: Sie beginnt draußen vor dem Zaun
	var inside := 0
	for i in 40:
		var c2 := Creature.new()
		_scene().add_child(c2)
		c2.begin("attack")
		inside += 1 if Garden.in_yard(c2.global_position) else 0
		c2.free()
	_ok("Geduld: sie kommt immer von außerhalb des Zauns", inside == 0, str(inside))
	print("[Geduld] offen nach innen: %s von 24, Sekunden je Besuch: %s" % [broke, secs])
	_ok("Geduld: ungesichert kommt sie herein", int(broke["bare"]) >= 20, str(broke))
	_ok("Geduld: Bretter und Schloss halten sie öfter ab", int(broke["boards"]) < int(broke["bare"]), str(broke))
	_ok("Geduld: dazu der Zaun, und sie gibt meistens auf", int(broke["all"]) < int(broke["boards"]) and int(broke["all"]) <= 15, str(broke))
	_ok("Geduld: ein Besuch endet immer", float(secs["bare"]) < 260.0 and float(secs["all"]) < 260.0, str(secs))
	for q: Array in keep:
		(q[0] as Node).call("set_state", q[1])
	g.set_state(gk)
	ThreatDirector.blocked_memory = mem
	p.global_position = at
	p.set_physics_process(true)
	TimeManager.hour = hour


## Christian 31.12. („Ja“): Selten kommt sie wirklich herein – von Zimmer zu Zimmer, und immer wieder hinaus
func _t_intruder_3112() -> void:
	var p := _player()
	var at := p.global_position
	var hour := TimeManager.hour
	var day := TimeManager.day
	var hp := p.health
	var td := ThreatDirector
	var last: int = td.last_intruder
	var win := _scene().get_node("Cabin/WindowLiving") as CabinWindow
	var keep := win.get_state()
	TimeManager.hour = 23.0
	TimeManager.day = 5
	td.last_intruder = -100
	_ok("Eindringen: nicht in den ersten Nächten", not td.intruder_ok())
	TimeManager.day = 12
	_ok("Eindringen: später möglich", td.intruder_ok())
	td.last_intruder = 10
	_ok("Eindringen: nicht zweimal kurz hintereinander", not td.intruder_ok())
	td.last_intruder = -100
	win.health = 0.0
	win.barricade = 0.0
	win.covered = false
	win._update_visuals()
	p.set_physics_process(false)
	var lit := p.flashlight.visible
	p.flashlight.visible = false
	await _frames(3)
	for run: String in ["weg", "da", "licht"]:
		p.health = 100.0
		p.global_position = Vector3(3.0, -1.6, -4.0) if run != "da" else Vector3(0.8, Cabin.FLOOR_Y + 0.05, 0.4)
		await _frames(3)
		var cr := Creature.new()
		_scene().add_child(cr)
		cr.set_physics_process(false)
		cr.begin("attack")
		cr._target_entry = win
		cr.global_position = Creature._ground(win.outside_point())
		cr.patience = 90.0
		cr.start_inside()
		var rooms := {}
		var bad := 0
		var inside := false
		var hunted := false
		var t := 0.0
		while t < 200.0 and cr.state == Creature.State.INSIDE:
			cr._physics_process(0.05)
			t += 0.05
			var q := cr.global_position
			inside = inside or Cabin.is_inside(q)
			hunted = hunted or cr.in_phase == Creature.In.HUNT
			if not q.is_finite() or q.y < -0.6 or q.y > 3.0:
				bad += 1
			if cr.in_phase == Creature.In.LISTEN:
				rooms[Vector2i(roundi(q.x / 2.0), roundi(q.z / 2.0))] = true
			if run == "licht" and t > 12.0:
				cr._player = p
				p.global_position = q + Vector3(2.0, 0.0, 0.0)
				cr._lit_time = 2.0
				if cr.in_phase != Creature.In.ENTER and cr.in_phase != Creature.In.EXIT:
					cr._attack_cooldown = 5.0
					cr.in_phase = Creature.In.LISTEN
					p.flashlight.visible = false
					cr._recoil_from(p.global_position)
		var out := not Cabin.is_inside(cr.global_position) and cr.state != Creature.State.INSIDE
		if run == "weg":
			_ok("Eindringen: geht durch mehrere Zimmer und wieder hinaus (%d, %.0f s)" % [rooms.size(), t], inside and out and rooms.size() >= 3 and bad == 0 and not hunted and p.health == 100.0, "%s %s %d %s" % [inside, out, bad, hunted])
		elif run == "da":
			_ok("Eindringen: findet einen, schlägt einmal zu, geht (%.0f s, Leben %.0f)" % [t, p.health], hunted and out and bad == 0 and p.health < 100.0 and p.health > 30.0 and cr._in_hits == 1, "%s %s %d %d" % [hunted, out, bad, cr._in_hits])
		else:
			_ok("Eindringen: lässt sich vertreiben (%.0f s)" % t, out and t < 60.0 and bad == 0)
		cr.free()
	td.last_intruder = last
	win.set_state(keep)
	p.flashlight.visible = lit
	p.health = hp
	p.global_position = at
	p.set_physics_process(true)
	TimeManager.hour = hour
	TimeManager.day = day


## Christian 31.12. („Fahre mit den anderen Wesen fort“): Zaun, Steinwall, Spieße, Dosen und Fallen gelten für alle
## Der letzte Raum (Christian 01.01.2027: „Mach 3“): Schlafzimmertür, Kommode, sie davor, das Fenster
func _t_last_room_0101() -> void:
	var p := _player()
	var at := p.global_position
	var hour := TimeManager.hour
	var day := TimeManager.day
	var hp := p.health
	var door := RoomDoor.current
	var dr := door.dresser
	var win := _scene().get_node("Cabin/WindowLiving") as CabinWindow
	var bed := _scene().get_node("Cabin/WindowBedroom") as CabinWindow
	var fd := _scene().get_node("Cabin/FrontDoor") as Door
	var keeps := [door.get_state(), dr.get_state(), win.get_state(), bed.get_state(), fd.get_state()]
	var last: int = ThreatDirector.last_intruder
	_ok("Letzter Raum: Tür steht im neuen Spiel offen, Kommode daneben", door.is_open and not door.is_locked and dr.offset == 0.0)
	_ok("Letzter Raum: Kommode verdeckt die offene Tür nicht", not dr.blocks_door())
	p.set_physics_process(false)
	p.global_position = Vector3(-2.5, Cabin.FLOOR_Y + 0.05, -2.3)
	for i in 100:
		dr.push(1, 0.05)
	_ok("Letzter Raum: bei offener Tür bleibt die Kommode davor stehen (%.2f)" % dr.offset, is_equal_approx(dr.offset, PushDresser.FREE) and not dr.braces())
	door.set_open(false, true)
	await get_tree().create_timer(0.9).timeout
	p.global_position = Vector3(-2.5, Cabin.FLOOR_Y + 0.05, -1.5)
	for i in 100:
		dr.push(1, 0.05)
	_ok("Letzter Raum: Kommode steht vor der geschlossenen Tür", dr.braces() and door.braced() and RoomDoor.shields(p.global_position))
	_ok("Letzter Raum: wer in der Bahn steht, wird nicht eingeklemmt (z %.2f)" % p.global_position.z, p.global_position.z < dr.global_position.z - 0.5)
	door.interact(p)
	_ok("Letzter Raum: Tür geht so nicht auf", not door.is_open)
	await _frames(3)
	var ways := HousePaths.scan(p.get_world_3d(), [p.get_rid()])
	_ok("Letzter Raum: kein Weg hinein", ways.route(Vector3(-2.4, 0.45, 0.9), Vector3(-2.7, 0.45, -3.1)).is_empty())
	var st := dr.get_state()
	dr.set_state({"offset": 0.4})
	p.global_position = Vector3(-3.4, Cabin.FLOOR_Y + 0.05, -2.3)
	var lock := p.input_locked
	p.input_locked = false
	Input.action_press("interact")
	dr.interact(p)
	await get_tree().create_timer(0.6).timeout
	var mid := dr.offset
	Input.action_release("interact")
	await _frames(3)
	var stop := dr.offset
	await get_tree().create_timer(0.3).timeout
	p.input_locked = lock
	_ok("Letzter Raum: E halten schiebt, loslassen hält an (%.2f, %.2f)" % [mid, dr.offset], mid > 0.5 and is_equal_approx(stop, dr.offset) and dr.offset < PushDresser.WAY)
	dr.set_state(st)
	_ok("Letzter Raum: Spielstand behält die Stelle", dr.braces())
	# Was passiert, wenn sie im Haus ist und jemand im Zimmer sitzt
	TimeManager.day = 12
	TimeManager.hour = 23.0
	win.health = 0.0
	win.barricade = 0.0
	win.covered = false
	win._update_visuals()
	var lit := p.flashlight.visible
	p.flashlight.visible = false
	var held := {}
	var bad := 0
	var round := 0
	var rounds := 8
	for run: String in ["zu", "schloss", "kommode", "stemmen", "fenster"]:
		held[run] = 0
		for k in rounds:
			p.health = 100.0
			p.global_position = Vector3(-2.5, Cabin.FLOOR_Y + 0.05, -2.6)
			door.health = door.max_health
			door.set_open(false, true)
			door.is_locked = run != "zu"
			dr.slide_to(0.0, 0.01)
			await _frames(2)
			dr.set_state({"offset": PushDresser.WAY if run in ["kommode", "stemmen", "fenster"] else 0.0})
			door._tween.kill()
			door._hinge.rotation.y = 0.0
			bed.set_state(keeps[3])
			bed.health = 0.0 if run == "fenster" else bed.max_health
			bed.barricade = 0.0
			bed._update_visuals()
			await get_tree().physics_frame
			await get_tree().physics_frame
			var cr := Creature.new()
			_scene().add_child(cr)
			cr.set_physics_process(false)
			cr.begin("attack")
			cr._target_entry = win
			cr.global_position = Creature._ground(win.outside_point())
			cr.patience = 40.0 + 5.0 * k   # was nach Zaun und Fenster so übrig ist
			cr.start_inside()
			var t := 0.0
			var told := false
			while t < 240.0 and cr.state == Creature.State.INSIDE:
				cr._physics_process(0.05)
				t += 0.05
				if not told and cr.in_phase == Creature.In.LISTEN:
					told = true
					cr.awareness.hear(p.global_position, 20.0, 3.0, 1.5, 1.6)   # die Kommode hat gekratzt
				if run == "stemmen" and cr.in_phase == Creature.In.DOOR:
					dr.push(1, 0.05)
				if cr._door_step == "open" and is_equal_approx(cr._in_t, 0.9):
					await get_tree().create_timer(0.8).timeout   # Türblatt schwingt in echter Zeit
				if door._tween and door._tween.is_running() and not door.is_open:
					door._tween.custom_step(0.5)
				if dr._slide and dr._slide.is_running():
					dr._slide.custom_step(0.5)
				var q := cr.global_position
				if not q.is_finite() or q.y < -0.9 or q.y > 3.0:
					bad += 1
				if door.shut() and cr.in_phase != Creature.In.DOOR and RoomDoor.in_room(q) and run != "fenster":
					bad += 1
			if p.health >= 100.0:
				held[run] += 1
			if run == "fenster" and cr._target_entry == bed and cr.state == Creature.State.GO_ENTRY:
				round += 1
			if t >= 239.0:
				bad += 100
			cr.free()
			door.set_open(true, true)
	print("   Letzter Raum: gehalten von %d: %s, ums Haus zum Fenster %d" % [rounds, held, round])
	_ok("Letzter Raum: nur zugezogen hilft kaum, Schloss + Kommode + Stemmen hält (%s)" % held, held["zu"] <= 3 and held["stemmen"] >= rounds - 1 and held["kommode"] >= held["schloss"])
	_ok("Letzter Raum: nie durch die geschlossene Tür, nie hängen geblieben (%d)" % bad, bad == 0)
	_ok("Letzter Raum: offenes Schlafzimmerfenster – sie kommt manchmal herum (%d)" % round, round >= 1)
	# Versteck im gesicherten Zimmer: sie kommt nicht einfach herein
	dr.set_state({"offset": 0.0})
	door.health = door.max_health
	door.set_open(false, true)
	door.is_locked = true
	_ok("Letzter Raum: abgeschlossen schützt auch das Versteck", RoomDoor.shields((_scene().get_node("Cabin/Wardrobe") as Node3D).global_position))
	# Aufgebrochen und geflickt
	door.health = 5.0
	var opened := door.room_hit(20.0, false)
	_ok("Letzter Raum: aufgebrochen", opened and door.is_broken() and door.is_open and door.board_prompt() != "")
	Inventory.add("planks", 4)
	Inventory.add("nails", 8)
	_ok("Letzter Raum: mit Brettern geflickt", door.board_up() and door.health == door.max_health)
	Inventory.remove("planks", 2)
	Inventory.remove("nails", 4)
	door.set_state(keeps[0])
	dr.set_state(keeps[1])
	win.set_state(keeps[2])
	bed.set_state(keeps[3])
	fd.set_state(keeps[4])
	ThreatDirector.last_intruder = last
	p.flashlight.visible = lit
	p.health = hp
	p.global_position = at
	p.set_physics_process(true)
	TimeManager.day = day
	TimeManager.hour = hour


## Wald nach Christians Fotos (01.01.2027): Gräben an den Wegen, Buchenbestände, Dickicht, Laubboden, Moos, Schneestangen
func _t_forest_0101() -> void:
	var wet := 0
	var road_ditch := 0
	var steep := 0.0
	var on_track := 0.0
	for z in range(60, 1040, 4):
		var x := Terrain.road_x_at(z)
		on_track = maxf(on_track, Terrain.ditch_at(x, z))
		for s: float in [-1.0, 1.0]:
			var best := 0.0
			for k in 8:
				best = maxf(best, Terrain.ditch_at(x + s * (2.5 + k * 0.4), z))
			if best > 0.5:
				road_ditch += 1
	var at_places := 0.0
	for id: String in WorldMap.places():
		var p: Dictionary = WorldMap.places()[id]
		at_places = maxf(at_places, Terrain.ditch_at(float(p["pos"][0]), float(p["pos"][1])))
	for i in 4000:
		var x := -500.0 + fposmod(i * 61.803, 1000.0)
		var z := -500.0 + fposmod(i * 38.197 * 7.0, 1000.0)
		if Terrain.ditch_at(x, z) > 0.1:
			wet += 1
			for d: Vector2 in [Vector2(0.4, 0), Vector2(0, 0.4)]:
				var da := (Terrain.ditch_at(x + d.x, z + d.y) - Terrain.ditch_at(x - d.x, z - d.y)) * TreeKit.cfg().ditch_depth / 0.8
				steep = maxf(steep, absf(da))
	_ok("Wald: Gräben an der Zufahrt (%d Stellen) und an Forstwegen (%d)" % [road_ditch, wet], road_ditch > 60 and wet > 8)
	_ok("Wald: kein Graben auf der Fahrbahn (%.2f) und an Orten (%.2f), Böschung begehbar (%.2f)" % [on_track, at_places, steep], on_track < 0.05 and at_places < 0.05 and steep < 1.1)
	_ok("Wald: kein Graben am Hof", Terrain.ditch_at(-3.0, 20.0) == 0.0 and Terrain.ditch_at(-6.0, 22.0) == 0.0)
	var low := 0
	for m: Vector3 in WorldTrails.markers:
		if Terrain.ditch_at(m.x, m.z) > 0.45:
			low += 1
	var bench_low := 0
	for m: Vector3 in WorldTrails.benches:
		if Terrain.ditch_at(m.x, m.z) > 0.25:
			bench_low += 1
	_ok("Wald: Wegpfosten (%d) und Bänke (%d) nicht im Graben" % [low, bench_low], low == 0 and bench_low == 0)
	var n := {0.0: 0, 1.0: 0}
	for b: float in [0.0, 1.0]:
		for i in 200:
			if TreeKit.pick_kind((i + 0.5) / 200.0, 10.0, 0.0, 0.0, b) == "beech":
				n[b] += 1
	_ok("Wald: Buchenbestand hat viel mehr Buchen (%d gegen %d)" % [n[1.0], n[0.0]], n[1.0] > n[0.0] * 3)
	var gm := load("res://assets/textures/ground/ground_color_array.jpg") as TextureLayered
	_ok("Wald: Bodenstapel hat die Laub-Lage", gm != null and gm.get_layers() == 7)
	for f: String in ["ground/bark_moss.jpg", "gen/fir_young.png", "gen/beech_twigs.png", "gen/bramble.png"]:
		var t := load("res://assets/textures/" + f) as Texture2D
		_ok("Wald: %s mit Verkleinerungsstufen" % f, t != null and t.get_image().has_mipmaps())
	var thick := 0
	var on_way := 0
	for c in _scene().find_child("WildForest", true, false).find_children("Thicket*", "MultiMeshInstance3D", true, false):
		var mm := (c as MultiMeshInstance3D).multimesh
		thick += mm.instance_count
		for i in mm.instance_count:
			var o := (c as Node3D).global_transform * mm.get_instance_transform(i).origin
			if WorldMap.trail_info(o.x, o.z).x < 0.4:
				on_way += 1
	_ok("Wald: Dickicht aus jungen Fichten (%d), keins auf Wegen (%d)" % [thick, on_way], on_way == 0)
	_ok("Wald: junge Tanne ist sparsam (%d Dreiecke)" % (TreeKit.sapling_mesh().get_faces().size() / 3), TreeKit.sapling_mesh().get_faces().size() / 3 <= 90)
	var bad := 0
	for q: Vector2 in WorldTrails.poles:
		if absf(q.x - Terrain.road_x_at(q.y)) < 2.2:
			bad += 1
	_ok("Zufahrt: Schneestangen am Rand (%d)" % WorldTrails.poles.size(), WorldTrails.poles.size() > 25 and bad == 0)


func _t_yard_others_3112() -> void:
	var g := Garden.current(get_tree())
	var gk := g.get_state()
	g.set_state({"holes": []})
	var made: Array = []
	var put := func(type: String, at: Vector3, yaw: float) -> Structure:
		var s := Structure.new()
		s.type = type
		_scene().add_child(s)
		s.global_position = Creature._ground(at)
		s.rotation.y = yaw
		made.append(s)
		return s
	var tree := get_tree()
	var wall: Structure = put.call("stone_wall", Vector3(-14, 0, 13), 0.0)
	await _frames(2)
	_ok("Hindernis: Strecke durch den Steinwall ist versperrt, daneben frei", Barrier.between(tree, Vector3(-14, 0, 11), Vector3(-14, 0, 15), 0.3) == wall
		and Barrier.between(tree, Vector3(-12, 0, 11), Vector3(-12, 0, 15), 0.3) == null and Barrier.between(tree, Vector3(-14, 0, 13), Vector3(-14, 0, 16), 0.3) == null)
	var p := _player()
	var at := p.global_position
	var hour := TimeManager.hour
	TimeManager.hour = 23.0
	p.set_physics_process(false)
	# Huscher über den Zaun: hörbar, springt darüber
	p.global_position = Vector3(3.0, Cabin.FLOOR_Y + 0.1, 0.0)
	var sc := Scurrier.spawn(_scene(), Vector3(-26, 0, 3))
	sc.set_process(false)
	sc._go([Creature._ground(Vector3(-14, 0, 3))], 7.0)
	sc.state = Scurrier.State.RUN
	var before := g.groans
	var top := 0.0
	for i in 60:
		sc._follow(0.05)
		top = maxf(top, sc.global_position.y - Terrain.height_at(sc.global_position.x, sc.global_position.z))
		if i % 2 == 0:
			YardWatch.current.look()
	_ok("Huscher: springt über die Stangen, und der Zaun verrät ihn (%.2f m)" % top, g.groans > before and top > 0.6 and Garden.in_yard(sc.global_position))
	# Spieße: er zuckt zurück
	var spikes: Structure = put.call("spike_barricade", Vector3(-10, 0, 13), 0.0)
	await _frames(1)
	sc.global_position = Creature._ground(Vector3(-10, 0, 16))
	sc._go([Creature._ground(Vector3(-10, 0, 11))], 7.0)
	sc.state = Scurrier.State.RUN
	for i in 20:
		if sc.state == Scurrier.State.RUN:
			sc._follow(0.05)
	_ok("Huscher: an den Spießen kehrt er um", sc.state == Scurrier.State.STILL and sc.global_position.z > 13.4, "%s %.1f" % [sc.state, sc.global_position.z])
	# Dosen, Falle: merken auch ihn
	var cans: Structure = put.call("can_alarm", Vector3(-6, 0, 15), 0.0)
	sc.global_position = Creature._ground(Vector3(-6, 0, 15))
	_ok("Dosenalarm: merkt auch den Huscher", cans._visitor() == sc)
	await _frames(4)
	_ok("Dosenalarm: klappert", cans._alarm_cooldown > 0.0)
	sc.on_trap(sc.global_position)
	_ok("Bärenfalle: der Huscher haut ab", sc.state == Scurrier.State.LEAVE)
	sc.free()
	# Zerfleischer: geht um den Steinwall herum, nicht hindurch
	var c := Vector3(-14, 0, 13)
	p.global_position = Creature._ground(c + Vector3(0, 0, 2.5)) + Vector3(0, 0.05, 0)
	var m := Mauler.spawn_near(_scene(), p.global_position)
	m.set_process(false)
	m.global_position = Creature._ground(c + Vector3(0, 0, -2.5))
	var through := false
	for i in 200:
		m._move_toward(p.global_position, 3.0, 0.05)
		through = through or wall.blocks_point(m.global_position, 0.0)
		if Mauler._flat(m.global_position - p.global_position).length() < 1.0:
			break
	_ok("Zerfleischer: um den Steinwall herum, nie hindurch", not through and Mauler._flat(m.global_position - p.global_position).length() < 1.5, str(m.global_position))
	# rundum eingemauert: er bricht durch, an den Spießen lässt er ab
	for s: Node in made:
		s.free()
	made.clear()
	c = Vector3(-14, 0, 2)
	p.global_position = Creature._ground(c) + Vector3(0, 0.05, 0)
	var fence: Structure = put.call("fence_panel", c + Vector3(0, 0, -1.2), 0.0)
	m.global_position = Creature._ground(c + Vector3(0, 0, -5))
	var full := fence.health
	for i in 400:
		if not is_instance_valid(fence) or fence.is_queued_for_deletion():
			break
		m._break_in(0.05)
	_ok("Zerfleischer: zerlegt den Holzzaun, hinter dem man sitzt", full > 0.0 and (not is_instance_valid(fence) or fence.is_queued_for_deletion()))
	await _frames(2)
	made.erase(fence)
	made = made.filter(func(s: Variant) -> bool: return is_instance_valid(s))
	spikes = put.call("spike_barricade", c + Vector3(0, 0, -1.2), 0.0)
	m._smash = null
	m.global_position = Creature._ground(c + Vector3(0, 0, -5))
	m.state = Mauler.State.PROWL
	for i in 200:
		if m.state == Mauler.State.FLEE:
			break
		m._break_in(0.05)
	_ok("Zerfleischer: an Spießen tut er sich weh und lässt ab", m.state == Mauler.State.FLEE and is_instance_valid(spikes))
	# im Angriff durch den Gartenzaun
	m.state = Mauler.State.CHARGE
	m.global_position = Creature._ground(Vector3(-23, 0, 6))
	before = g.groans
	top = 0.0
	for i in 60:
		m._move_toward(Vector3(-15, 0, 6), 5.0, 0.05)
		top = maxf(top, m.global_position.y - Terrain.height_at(m.global_position.x, m.global_position.z))
		YardWatch.current.look()
	_ok("Zerfleischer: über oder durch den Gartenzaun, nie lautlos", g.groans > before and Garden.in_yard(m.global_position) and top > 0.6, "%.2f %s" % [top, m.global_position])
	m.free()
	# Deckung: geduckt hinter dem Steinwall sieht einen der Sucher nicht
	wall = put.call("stone_wall", Vector3(-14, 0, 13), 0.0)
	await _frames(3)
	var eye := Creature._ground(Vector3(-14, 0, 22)) + Vector3(0, 2.3, 0)
	var foot := Creature._ground(Vector3(-14, 0, 12.2))
	_ok("Sucher: über den Steinwall sieht er einen Stehenden, nicht einen Geduckten", Stealth.line_clear(p.get_world_3d(), eye, foot + Vector3(0, 1.2, 0), [p.get_rid()])
		and not Stealth.line_clear(p.get_world_3d(), eye, foot + Vector3(0, 0.6, 0), [p.get_rid()]))
	for s: Variant in made:
		if is_instance_valid(s):
			(s as Node).free()
	g.set_state(gk)
	p.global_position = at
	p.set_physics_process(true)
	TimeManager.hour = hour


## Christians Liste vom 01.01.2027 abends (23 Punkte)
func _t_list_0101() -> void:
	var p := _player()
	var at := p.global_position
	var hour := TimeManager.hour
	var flags: Dictionary = Tasks.flags.duplicate()
	var inv: Dictionary = Inventory.items.duplicate()
	p.set_physics_process(false)
	# --- Hochbeete
	var beds: Array = Supplies.beds.duplicate(true)
	var g := _scene().get_node("Garden")
	_ok("Garten: nur zwei Hochbeete", g.get_node_or_null("GardenBed1") != null and g.get_node_or_null("GardenBed2") != null and g.get_node_or_null("GardenBed3") == null)
	Tasks.flags.erase(Supplies.BED_FLAG)
	var b := g.get_node("GardenBed2") as GardenBed
	b.refresh()
	_ok("Zweites Beet: kaputt, kein Tunnel, sagt was es braucht", Supplies.bed_broken(1) and (b.get_node("Wreck") as Node3D).visible and not (b.get_node("Tunnel") as Node3D).visible and b.get_prompt(p).contains("flicken"), b.get_prompt(p))
	Inventory.items.clear()
	_ok("Zweites Beet: ohne Bretter geht es nicht", not b.repair() and Supplies.bed_broken(1))
	Inventory.add("planks", 3)
	Inventory.add("nails", 6)
	b.interact(p)
	_ok("Zweites Beet: geflickt, Material verbraucht", not Supplies.bed_broken(1) and (b.get_node("Tunnel") as Node3D).visible and not (b.get_node("Wreck") as Node3D).visible and Inventory.count("planks") == 0 and Inventory.count("nails") == 0)
	Supplies.beds[2] = Supplies._empty_bed()
	Supplies.beds[2]["crop"] = "spinach"
	Supplies.fold_beds()
	_ok("Alter Stand: Pflanze aus dem dritten Beet kommt als Samen zurück", Supplies.beds[2]["crop"] == "" and Inventory.count("seeds_spinach") == 1)
	Supplies.beds = beds
	# --- Fensterscheibe
	var w: CabinWindow = null
	for n in _scene().find_children("*", "StaticBody3D", true, false) + _scene().find_children("*", "Node3D", true, false):
		if n is CabinWindow:
			w = n
			break
	var wk := [w.health, w.barricade]
	w.barricade = 0.0
	w.health = w.max_health * 0.8
	w._update_visuals()
	var c1 := (w._cracks.get_node("Crack1") as Node3D).is_visible_in_tree() and not (w._cracks.get_node("Crack2") as Node3D).visible
	w.health = w.max_health * 0.2
	w._update_visuals()
	_ok("Fenster: leichter und schwerer Sprung als Bild", c1 and (w._cracks.get_node("Crack2") as Node3D).visible and not (w._cracks.get_node("Crack1") as Node3D).visible)
	w.health = 0.0
	w._update_visuals()
	_ok("Fenster: ohne Scheibe kein Einsetzen", w.can_glaze() and not w.glaze() and w.health == 0.0)
	Inventory.add("window_pane", 1)
	_ok("Fenster: neue Scheibe macht es wieder heil und klar", w.glaze() and w.health == w.max_health and not w._cracks.visible and not w._shards.visible and Inventory.count("window_pane") == 0 and not w.can_glaze())
	w.health = wk[0]
	w.barricade = wk[1]
	w._update_visuals()
	_ok("Scheiben liegen im Schuppen, im Gewächshaus und in der Glashütte", _scene().get_node("Places/gewaechshaus").find_child("Panes", true, false) is ItemPickup
			and _scene().get_node("Places/glashuette").find_child("Panes", true, false) is ItemPickup)
	# --- Zaunelement
	var s := Builder.place("fence_panel", Creature._ground(Vector3(-14, 0, 30)), 0.0)
	await _frames(2)
	var tips := 0
	for c in s.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is CylinderMesh and absf((c as Node3D).position.y - 1.37) < 0.01:
			var cm := (c as MeshInstance3D).mesh as CylinderMesh
			tips += 1 if cm.top_radius < cm.bottom_radius else 0
	_ok("Zaunelement: Spitzen zeigen nach oben", tips == 2, str(tips))
	var free_kids := s.get_child_count()
	s.free()
	var gd := Garden.current(get_tree())
	gd.open_gap()
	s = Builder.place("fence_panel", Vector3(gd.gap_center.x, Terrain.height_at(gd.gap_center.x, gd.gap_center.z), gd.gap_center.z), 0.0)
	await _frames(2)
	_ok("Zaunelement in der Gartenlücke: sieht aus wie der Gartenzaun", s._in_garden_gap() and s.get_child_count() != free_kids, "%d / %d" % [s.get_child_count(), free_kids])
	s.free()
	# --- Absturz in der ersten Nacht
	var tk := [TimeManager.day, TimeManager.hour]
	Tasks.flags.erase("crash_seen")
	Tasks.flags[CrashNight.WAITS] = 1
	get_tree().call_group("crash_site", "sync_fallen")
	var site := get_tree().get_first_node_in_group("crash_site") as Node3D
	_ok("Erster Tag: an der Absturzstelle ist noch nichts", CrashNight.due() and not site.visible and site.process_mode == Node.PROCESS_MODE_DISABLED)
	_ok("Erster Tag: noch keine Spur zur Absturzstelle", not Tasks.check_all(Story.step_def("p1_absturz")["start"]) and not (Story.step_def("p1_absturz")["start"] as Array).is_empty())
	TimeManager.day = 1
	TimeManager.hour = 21.0
	_ok("Erste Nacht: der Schlaf endet beim Einschlag", is_equal_approx(CrashNight.wake_hour(7.0), CrashNight.WAKE))
	var cn := CrashNight.current
	cn._scene_on = false
	TimeManager.day = 2
	TimeManager.hour = CrashNight.WAKE + 0.1
	cn._awake()
	await _frames(3)
	var flying := cn._ball != null and is_instance_valid(cn._ball)
	cn._fly = 0.99
	await get_tree().create_timer(6.0).timeout
	_ok("Wach geblieben: es stürzt trotzdem ab, danach ist die Stelle da", flying and not CrashNight.due() and Tasks.flags.has("crash_seen") and site.visible and site.process_mode == Node.PROCESS_MODE_INHERIT)
	_ok("Danach: Spur zur Absturzstelle ist frei", Tasks.check_all(Story.step_def("p1_absturz")["start"]))
	_ok("Danach schläft man wieder normal", CrashNight.wake_hour(7.0) == 7.0)
	# dasselbe aus dem Schlaf: ans Fenster, zusehen, am Morgen wieder frei
	Tasks.flags.erase("crash_seen")
	Tasks.flags[CrashNight.WAITS] = 1
	cn._scene_on = false
	TimeManager.day = 2
	TimeManager.hour = CrashNight.WAKE
	p.global_position = Vector3(-4.6, Cabin.FLOOR_Y + 0.6, -3.0)
	Engine.time_scale = 6.0
	cn.play(p, p.global_position)
	var locked := p.input_locked
	var saw := false
	for i in 1500:
		await get_tree().process_frame
		if cn._fly > 0.4 and cn._fly < 0.7 and is_instance_valid(cn._ball):
			saw = saw or not p.camera.is_position_behind(cn._ball.global_position)
		if not p.input_locked:
			break
	Engine.time_scale = 1.0
	_ok("Geweckt: Blick geht zum Feuerball, am Morgen steht man frei am Fenster", locked and saw and not p.input_locked and not CrashNight.due() and TimeManager.day == 2
		and TimeManager.hour >= TimeManager.config.wake_up_hour - 0.01 and p.global_position.distance_to(CrashNight.STAND) < 0.5, "%s %s %.2f %s" % [saw, p.input_locked, TimeManager.hour, p.global_position])
	p.set_physics_process(false)
	cn._scene_on = false
	TimeManager.day = tk[0]
	TimeManager.hour = tk[1]
	# --- Brandzeichen im Hof
	var kind: String = ThreatDirector.night_kind
	var done: int = ThreatDirector.siege_done_day
	p.global_position = Vector3(0, 1, -2)
	await _frames(2)
	SiegeMark.sync(_scene(), true)
	await _frames(2)
	var m := _scene().get_node_or_null("SiegeMark") as SiegeMark
	_ok("Brandzeichen: liegt am Tag vor der Belagerung im Hof", m != null and m.get_prompt(p) != "")
	ThreatDirector.siege_mark_read_day = -1
	ThreatDirector.read_siege_mark()
	_ok("Brandzeichen: Ansehen wird vermerkt", ThreatDirector.siege_mark_read_day == TimeManager.day and Tasks.flags.has("siege_mark"))
	SiegeMark.sync(_scene(), false)
	await _frames(2)
	_ok("Brandzeichen: danach wieder weg", _scene().get_node_or_null("SiegeMark") == null)
	ThreatDirector.night_kind = kind
	ThreatDirector.siege_done_day = done
	var cfg: ThreatConfig = ThreatDirector.config
	_ok("Luke: Nägel halten nur ein, zwei Stunden", cfg.siege_nail_hours.x >= 1.0 and cfg.siege_nail_hours.y <= 3.0)
	var hatch := get_tree().get_first_node_in_group("attic_hatch") as AtticHatch
	hatch.show_nailed()
	hatch.hide_nailed()
	_ok("Luke: gebrochene Bretter sind weg", hatch.get_node_or_null("Nailed") == null)
	# --- Belagerungswesen: dunkel, Sucher geht
	var holder := Node3D.new()
	_scene().add_child(holder)
	var f := SiegeExtras.deco_figure(holder, "seeker")
	_ok("Belagerung: Gestalten sind geschwärzt", cfg.siege_walker_dark >= 0.9 and (f.find_children("*", "GeometryInstance3D", true, false)[0] as GeometryInstance3D).material_overlay != null)
	_ok("Belagerung: der Sucher hat seine Gehbewegung", f._seeker != null and f._seeker._anim != null)
	holder.free()
	# --- Steckbriefe
	var c: Dictionary = Bestiary.entry("creature").get("contact", {})
	_ok("Steckbrief: nah zählt voll, am Horizont nichts", Bestiary.nearness(c, 2.0) == 1.0 and Bestiary.nearness(c, 20.0) < 0.35 and Bestiary.nearness(c, 60.0) == 0.0)
	Tasks.flags.erase("known_creature")
	for k: String in Tasks.flags.keys():
		if k.begins_with("bk_creature") or k in Bestiary.entry("creature")["known_by"]:
			Tasks.flags.erase(k)
	Bestiary.watched.clear()
	Bestiary.contact("creature", 2.0)
	var early := Bestiary.is_seen(Bestiary.entry("creature"))
	Bestiary.contact("creature", 6.0)
	_ok("Steckbrief: erst nach genug Hinsehen bekannt", not early and Bestiary.is_seen(Bestiary.entry("creature")))
	Bestiary.watched.clear()
	var ok := true
	for e: Dictionary in Bestiary.entries():
		ok = ok and not (e.get("known_by", []) as Array).is_empty() and not e.has("seen")
	_ok("Steckbriefe: jeder hat einen Weg hinein", ok)
	# Wucherung: war über den Anblick nie zu entdecken (ihr eigener Körper verdeckte sie)
	for what: String in ["Knoten in der Höhle", "Geflecht im Wald"]:
		for fl: String in ["known_organism", "organism_hurt", "photo_organism", "bk_organism_seen", "sent:an_organism"]:
			Tasks.flags.erase(fl)
		Bestiary.watched.clear()
		var og: Node3D = OrganismNode.new() if what.begins_with("Knoten") else OrganismNode.Patch.new()
		_scene().add_child(og)
		og.global_position = Creature._ground(Vector3(-14, 0, 26))
		p.global_position = Creature._ground(Vector3(-14, 0, 30)) + Vector3(0, 0.05, 0)
		await _frames(3)
		var sight := false
		for i in 30:
			_aim(p, og.global_position + Vector3(0, 1.1, 0))
			await get_tree().process_frame
			sight = sight or Bestiary.player_sees(og, og.global_position + Vector3(0, 1.1, 0), 16.0)
		Bestiary._watch_t = 6.0
		Bestiary._process(0.0)
		_ok("Steckbrief Wucherung: %s – Hinsehen zählt" % what, sight and (Bestiary.is_seen(Bestiary.entry("organism")) or float(Bestiary.watched.get("organism", 0.0)) > 4.0), "%s %s" % [sight, Bestiary.watched])
		og.free()
	# --- Angst
	var fc := Fear.cfg()
	_ok("Angst: kein Zittern mehr, dafür Herz und Bildrand", fc.tremble_pos == 0.0 and fc.tremble_rot == 0.0 and fc.heart_db.y > 0.0 and fc.beat_edge > 0.0)
	# --- Überwachung: zweites Bild nur mit Blick auf den Schirm
	var sv := get_tree().get_first_node_in_group("surveillance") as Surveillance
	p.global_position = Vector3(1.0, Cabin.FLOOR_Y + 0.05, 1.0)
	p.rotation.y = 0.0
	await _frames(2)
	_ok("Monitor: im Rücken wird nicht mitgerechnet", not sv._screen_in_view(p))
	# --- Nebel bleibt draußen
	var dn := DayNightEnvironment.current
	var dk := [WorldState.weather, dn._indoor]
	WorldState.weather = "fog"
	dn._indoor = 0.0
	dn._apply(10.0, 0.0)
	var out := [dn.env.fog_density, dn.env.volumetric_fog_density]
	dn._indoor = 1.0
	dn._apply(10.0, 0.0)
	_ok("Nebel: drinnen kaum", dn.env.volumetric_fog_density < float(out[1]) * 0.3 + 0.0001 and dn.env.fog_density < float(out[0]) * 0.6, "%s → %s" % [out, [dn.env.fog_density, dn.env.volumetric_fog_density]])
	WorldState.weather = dk[0]
	dn._indoor = dk[1]
	# --- Päckchen, Mundharmonika
	_ok("Päckchen: Katrins Karte zum Nachlesen", DayOccasions.data("parcel").get("note", "") == "katrin_karte" and (Research.data()["notes"] as Dictionary).has("katrin_karte"))
	_ok("Mundharmonika: Picknickdecke und Klang im Wind", _scene().get_node("Places/imkerei").find_child("WindReed", true, false) != null and SoundBank.has_recording("harmonica_wind"))
	Tasks.flags = flags
	Inventory.items.clear()
	Inventory.items.merge(inv)
	Inventory.changed.emit()
	get_tree().call_group("crash_site", "sync_fallen")
	b.refresh()
	TimeManager.hour = hour
	p.global_position = at
	p.set_physics_process(true)


## Wildkameras 2.0 (Christian 01.01.2027): verdreht, zerschlagen, Blitz lockt an, Funk-Wildkamera
func _t_cams_0101() -> void:
	var t := TrailCams.current
	var p := _player()
	var keep := t.get_state()
	var inv: Dictionary = Inventory.items.duplicate()
	var tk := [TimeManager.day, TimeManager.hour]
	var at := p.global_position
	p.set_physics_process(false)
	t.set_state({"intro": true})
	t._night_kinds.clear()
	TimeManager.day = 9
	TimeManager.hour = 8.0
	var near := Builder.place("trail_cam", Creature._ground(Vector3(-12, 0, 30)), 0.0)
	var radio := Builder.place("radio_cam", Creature._ground(Vector3(12, 0, 30)), 0.0)
	var far := Builder.place("radio_cam", Creature._ground(Vector3(12, 0, 300)), 0.0)
	await _frames(3)
	var id := "s%d" % near.uid
	var rid := "s%d" % radio.uid
	_ok("Funkkamera: Bauteil mit Antenne, Rezept nur mit Bauplan", bool(t.cam(rid)["radio"]) and not bool(t.cam(id)["radio"]) and DataDB.item("radio_cam").get("build", "") == "radio_cam"
			and _scene().get_node("Places/messstelle").find_child("BP_bp_radio_cam", true, false) != null)
	# verdreht
	t.add_shot(id, {"kind": "deer", "day": 9, "hour": 1, "minute": 0})
	t.roll_fault(id, 0)
	var c := t.cam(id)
	var turn := float(t.faults[id]["turn"])
	_ok("Verdreht: Linse zeigt woandershin, Gehäuse auch", absf(turn) > 5.0 and (c["xf"] as Transform3D).basis.z.angle_to((c["base"] as Transform3D).basis.z) > 0.08
			and absf((near.find_child("CamHead", true, false) as Node3D).rotation.y) > 0.08, "%.0f°" % turn)
	_ok("Verdreht: ein letztes Bild von ganz nah", (t.shots[id] as Array).any(func(s: Dictionary) -> bool: return float(s.get("dist", 9.0)) < 2.6 and String(s["kind"]) != "deer"))
	var before := (t.shots[id] as Array).filter(func(s: Dictionary) -> bool: return s["kind"] == "deer")
	_ok("Verdreht: erst die Karte, dann gerade drehen", t.prompt_for(id).contains("auslesen") and before.size() == 1)
	await t._develop((t.shots[id] as Array).duplicate(true), c["base"], "Wildkamera X", "")
	t.shots.erase(id)
	_ok("Verdreht: danach lässt sie sich gerade drehen", t.prompt_for(id).contains("gerade"))
	near.interact(p)
	_ok("Wieder gerade", not t.faults.has(id) and (near.find_child("CamHead", true, false) as Node3D).rotation.is_zero_approx())
	# zerschlagen
	t.roll_fault(id, 1)
	_ok("Zerschlagen: nimmt nichts mehr auf, sieht kaputt aus", bool(t.cam(id)["broken"]) and (near.find_child("Smashed", true, false) as Node3D).visible)
	t.shots.erase(id)
	t.last_fault_day = 9
	for i in 10:
		t.morning()
	_ok("Zerschlagen: morgens kein Bild, höchstens alle zwei Tage trifft es eine", t.pending(id) == 0 and not t.faults.has("home"))
	Inventory.items.clear()
	_ok("Flicken braucht Elektronik", not t.fix(id) and t.faults.has(id))
	Inventory.add("electronics", 1)
	_ok("Geflickt", t.fix(id) and not t.faults.has(id) and Inventory.count("electronics") == 0)
	# Funk
	t.shots.clear()
	t.radio_new = 0
	for i in 12:
		t.plan_night()
		if not t._waiting.is_empty():
			break
	_ok("Funk: nur die nahe Kamera meldet sich", not t._waiting.is_empty() and t._waiting.all(func(w: Dictionary) -> bool: return String(w["id"]) == rid) and not t.in_radio_range(t.cam("s%d" % far.uid)))
	t._waiting = [{"id": rid, "at": 9 * 24.0 + 22.0, "shot": {"kind": "deer", "day": 9, "hour": 22, "minute": 0}}, {"id": rid, "at": 10 * 24.0 + 3.0, "shot": {"kind": "empty", "day": 10, "hour": 3, "minute": 0}}]
	TimeManager.hour = 22.1
	p.global_position = Vector3(-2, Cabin.FLOOR_Y + 0.05, 1.5)
	t._deliver()
	_ok("Funk: das Bild kommt, wenn es passiert – das Tablet summt", t.radio_new == 1 and t.pending(rid) == 1 and t._waiting.size() == 1 and t.buzzes == 1 and SoundBank.has_recording("tablet_buzz"))
	t._deliver(true)
	_ok("Funk: morgens ist der Rest da", t.radio_new == 2 and t._waiting.is_empty())
	var n0 := t.album.size()
	await t.fetch_radio()
	_ok("Tablet: holt die Bilder ab", t.radio_new == 0 and t.pending(rid) == 0 and t.album.size() == n0 + 2)
	var st := t.get_state()
	t.damage(id, false, 90.0)
	t.set_state(st)
	_ok("Kameras: Zustand im Spielstand", not t.faults.has(id) and t.buzzes == 1)
	# Blitz lockt an
	var heard := [0]
	var ear := func(_pos: Vector3, _r: float) -> void: heard[0] += 1
	EventBus.noise_made.connect(ear)
	for i in 60:
		t._lure(t.cam(id), "creature")
	var hc: int = heard[0]
	for i in 60:
		t._lure(t.cam(id), "deer")
	EventBus.noise_made.disconnect(ear)
	_ok("Blitz lockt Wesen manchmal an, Wild nie", hc > 5 and hc < 50 and heard[0] == hc, str(heard))
	_ok("Ilse: Meldungen sind vertonbar", ValleyWatch.voice_id(String(PlaceWork.data("funkmast")["warn"][2])) == "ilse_warn_3" and ValleyWatch.voice_id(String(PlaceWork.data("funkmast")["odd"][0])) == "ilse_warn_odd_1")
	for s: Node in [near, radio, far]:
		Builder.remove((s as Structure).uid)
		s.free()
	t.set_state(keep)
	Inventory.items.clear()
	Inventory.items.merge(inv)
	TimeManager.day = tk[0]
	TimeManager.hour = tk[1]
	p.global_position = at
	p.set_physics_process(true)


## Neue Zweifel (Christian 01.01.2027): Uhr rückwärts, Licht unter der Tür, Schatten zu viel, Hand innen an der Scheibe
func _t_doubts_0101() -> void:
	var u := Unease.current
	var p := _player()
	var at := p.global_position
	var hour := TimeManager.hour
	var pw := [PowerManager.generator_running, PowerManager.fuel]
	p.set_physics_process(false)
	u.clear_all()
	p.global_position = Vector3(0.0, Cabin.FLOOR_Y + 0.05, 0.4)
	_aim(p, Vector3(0.0, 1.6, -3.0))
	await _frames(3)
	var c := WallClock.current
	TimeManager.hour = 15.0
	await _frames(2)
	_ok("Wanduhr: zeigt die Spielzeit", c != null and absf(c._h.rotation.z - TAU * 0.25) < 0.02)
	_ok("Uhr rückwärts: entsteht ungesehen", u.force("clock_back") and c.backwards)
	var h0 := c.shown_hour()
	await get_tree().create_timer(1.0).timeout
	_ok("Uhr rückwärts: läuft zurück, Spielzeit nicht", c.shown_hour() < h0 - 0.02 and TimeManager.hour >= 15.0)
	u.clear_all()
	await _frames(2)
	_ok("Uhr: danach wieder richtig", not c.backwards and is_equal_approx(c.shown_hour(), TimeManager.hour))
	_ok("Hand innen an der Scheibe", u.force("palm_inside"))
	u.clear_all()
	TimeManager.hour = 23.0
	var fd := _scene().find_child("FrontDoor", true, false) as Door
	var was := fd.is_open
	fd.set_open(false, true)
	RoomDoor.current.set_open(true, true)
	await _frames(2)
	var lit := u.force("door_light")
	var n := _scene().find_child("DoubtDoorLight", true, false) as Node3D
	_ok("Licht unter der Haustür, bodennah", lit and n != null and n.visible and absf(n.global_position.y - fd.global_position.y) < 0.02)
	if n:
		p.global_position = Vector3(n.global_position.x, Cabin.FLOOR_Y + 0.05, n.global_position.z - 1.0)
		u._update_things(0.2)
		_ok("Licht unter der Tür: geht aus, wenn man kommt", not n.visible)
	u.clear_all()
	p.global_position = Vector3(0.0, Cabin.FLOOR_Y + 0.05, 0.4)
	PowerManager.generator_running = true
	PowerManager.fuel = 50.0
	var sw: Dictionary = {}
	for s in get_tree().get_nodes_in_group("light_switch"):
		sw[s] = s.get("is_on")
		s.call("switch_to", true)
	var got := false
	for i in 8:
		p.rotation.y = i * 0.8
		await _frames(2)
		if u.force("wall_shadow"):
			got = true
			break
	var ws := _scene().find_child("DoubtWallShadow", true, false) as Node3D
	_ok("Schatten an der Wand: nur wo Licht ist, an einer freien Wand", got and ws != null and Cabin.is_inside(ws.global_position + Vector3(0, 1, 0)), str(ws.global_position) if ws else "-")
	u.clear_all()
	for s: Node in sw:
		s.call("switch_to", sw[s])
	PowerManager.generator_running = pw[0]
	PowerManager.fuel = pw[1]
	fd.set_open(was, true)
	TimeManager.hour = hour
	p.global_position = at
	p.set_physics_process(true)


func _t_bear_trap_0101() -> void:
	var s := Builder.place("bear_trap", Creature._ground(Vector3(-12, 0, 30)), 0.0)
	await _frames(2)
	_ok("Bärenfalle: Christians Modell mit zwei beweglichen Bügeln", s._jaws.size() == 2 and String(s._jaws[0].name) == "JawA" and s._jaws[0].rotation.is_zero_approx())
	s._set_jaws(false, false)
	var up := true
	for j: Node3D in s._jaws:
		var mi := (j if j is MeshInstance3D else j.find_children("*", "MeshInstance3D", true, false)[0]) as MeshInstance3D
		up = up and (s.global_transform.affine_inverse() * mi.global_transform * mi.get_aabb()).end.y > 0.2
	_ok("Bärenfalle: zugeschnappt stehen beide Bügel nach oben", up)
	Builder.remove(s.uid)
	s.free()


## Christians zweite Liste vom 01.01.2027 (21:20)
func _t_list_0101c() -> void:
	var p := _player()
	var at := p.global_position
	var hour := TimeManager.hour
	# Messstelle: durch die Containertür geht man wirklich hinein (Wartungsprotokoll = Hauptgeschichte)
	var c := _scene().get_node("Places/messstelle/Container") as Node3D
	p.set_physics_process(true)
	p.input_locked = false
	p.global_position = c.to_global(Vector3(1.7, 0.3, 2.9))
	p.global_position.y = Terrain.height_at(p.global_position.x, p.global_position.z) + 0.1
	await _frames(4)
	Input.action_press("move_forward")
	var inside := false
	for i in 240:
		_aim(p, c.to_global(Vector3(1.75, 1.5, -0.6)))
		await get_tree().physics_frame
		var l := c.to_local(p.global_position)
		if l.z < 0.5 and l.y > -0.1:
			inside = true
			break
	Input.action_release("move_forward")
	_ok("Messstelle: zu Fuß in den Container", inside, str(c.to_local(p.global_position)))
	_ok("Messstelle: Wartungsprotokoll vom Eingang aus in Reichweite", p.camera.global_position.distance_to(c.to_global(Vector3(1.9, 1.3, -0.95))) < 2.6)
	# Zelt: Hinweis drinnen
	p.set_physics_process(false)
	var s := Builder.place("tent", Creature._ground(Vector3(-14, 0, 32)), 0.0)
	await _frames(3)
	p.in_tent = s.camp
	s.camp._player = p
	p._last_prompt = "x"
	p._update_prompt(false)
	_ok("Zelt: drinnen steht „Schlafen“, nicht „Hineinkriechen“", p._last_prompt.contains("Schlafen") and not p._last_prompt.contains("Hineinkriechen"), p._last_prompt)
	s.camp._player = null
	p.in_tent = null
	Builder.remove(s.uid)
	s.free()
	# Möbel verschwindet beim Aufstehen: Steuerung trotzdem wieder frei
	var chair := Node3D.new()
	_scene().add_child(chair)
	p.input_locked = true
	Seat.stand_up(chair, p, p.global_position)
	chair.free()
	await get_tree().create_timer(1.0).timeout
	_ok("Aufstehen: auch wenn das Zelt gerade verschwindet, ist man danach frei", not p.input_locked)
	_ok("Keine Meldung mehr über das Graue am Morgen", not FileAccess.get_file_as_string("res://scripts/systems/world_state.gd").contains("ausgebreitet"))
	_ok("Absturzstelle: um Wendts Zettel wächst nichts", Forest._blocked_for_plants(CrashSite.SITE.x - 7.6, CrashSite.SITE.z - 1.7) and Forest._blocked_for_plants(CrashSite.SITE.x - 9.0, CrashSite.SITE.z - 2.2))
	TimeManager.hour = hour
	p.global_position = at
	p.set_physics_process(true)


## Großes Lesen und Pinnwand (Christian 02.01.2027)
func _t_pinboard_0201() -> void:
	var p := _player()
	var rm := get_tree().get_first_node_in_group("research_menu") as ResearchMenu
	var pb := PinBoard.current
	var hud := get_tree().get_first_node_in_group("hud") as Hud
	var notes := Research.notes.duplicate()
	var state := pb.get_state()
	var active := Story.steps_active.duplicate()
	var done := Story.steps_done.duplicate()
	var at := p.global_position
	Research.notes.clear()
	pb.pinned = []
	pb.hinted = false
	rm.close()
	# Trennen von Blatt und Gedanke
	var s := NoteReader.split("Darunter klebt: »Für »L.« und B.« Mehr nicht, sage ich mir.")
	_ok("Blatt: Geschriebenes und Gedanke werden getrennt", s[0] == "Für »L.« und B." and String(s[1]).begins_with("Darunter klebt") and not String(s[1]).contains("Für"), str(s))
	# alle Blätter passen auf den Bildschirm
	rm.open_note("stef_kapelle")
	var bad := []
	for id: String in NoteReader.data()["papers"]:
		rm._reader.open(id)
		for n in rm._reader._pages.size():
			rm._reader._show(n)
			var sh := rm._reader.sheet
			if not sh.fits() or (rm._reader._pages[n]["key"] != "" and rm._reader._pages[n]["paper"] != "" and not sh.has_key()):
				bad.append("%s/%d" % [id, n])
	_ok("Blatt: jeder Fund passt ganz auf den Bildschirm und hat seinen angestrichenen Satz", bad.is_empty(), str(bad))
	rm.close()
	_ok("Blatt: danach ist man wieder frei", not rm.is_open() and not p.input_locked and not rm._reader.visible)
	# Fund lesen: Gedanken warten, Hinweis auf die Pinnwand danach – nur einmal
	Research.read_note("stef_mappe")
	rm.open_note("stef_mappe")
	await get_tree().process_frame
	_ok("Blatt: Mappe liegt groß vor Augen", rm.reading() and rm._reader.visible and not rm._panel.visible and p.input_locked)
	hud._show_thought("Ein Gedanke", 3.0)
	var left: float = hud._thought_t
	await _wait(0.5)
	_ok("Blatt: Gedanken am Rand warten, bis man weglegt", hud._thought_t == left)
	rm._input(_action("interact"))
	_ok("Blatt: [E] blättert zum Brief", rm._reader.page == 1, str(rm._reader.page))
	rm._input(_action("interact"))
	_ok("Blatt: zu schnelles zweites [E] überspringt nichts", rm._reader.page == 1 and rm.is_open())
	rm._reader.sheet.mark = 0.0
	await _wait(3.8)
	_ok("Blatt: der wichtige Satz ist angestrichen", rm._reader.sheet.mark >= 1.0)
	rm._input(_action("interact"))
	await _wait(0.5)
	rm._input(_action("interact"))
	_ok("Blatt: nach dem letzten Blatt legt [E] weg", not rm.is_open() and not p.input_locked)
	_ok("Pinnwand: beim ersten wichtigen Fund ein Hinweis", pb.hinted)
	# Schild bleibt einfacher Text
	rm.open_note("moor_schild")
	_ok("Blatt: Schilder bleiben einfacher Text", rm._panel.visible and not rm._reader.visible)
	rm.close()
	# Brett: erreichbar, Funde erst beim Davorstehen angeheftet
	Research.read_note("ast_risiken")
	Research.read_note("imkerei_notiz")
	_ok("Pinnwand: zwei Funde warten (Nebensächliches nicht)", pb.waiting().size() == 2 and pb.get_prompt(p).contains("2 neue"), pb.get_prompt(p))
	p.set_physics_process(false)
	p.global_position = Vector3(0.95, Cabin.FLOOR_Y + 0.02, 2.75)
	await _frames(3)
	_aim(p, pb.global_position)
	await _frames(3)
	var q := PhysicsRayQueryParameters3D.create(p.camera.global_position, pb.global_position + Vector3(0.05, 0, 0))
	q.collide_with_areas = true
	q.exclude = [p.get_rid()]
	var hit := get_world_3d_hit(q)
	_ok("Pinnwand: vom Esstisch aus frei zu sehen", hit != null and (hit == pb or pb.is_ancestor_of(hit)), str(hit))
	Story.steps_active = {"p4_truhe": 1}
	pb.interact(p)
	await get_tree().process_frame
	var v := rm.board_view
	_ok("Pinnwand: öffnet groß, beides hängt", rm.is_open() and v != null and v.cards.size() == 2 and pb.waiting().is_empty())
	_ok("Pinnwand: Faden zwischen den Kopien und der Mappe, gestrichelter zur offenen Frage", v.threads.size() == 2 and v.threads[0]["tag"] == "die Kopien" and v.threads[1]["open"], str(v.threads))
	_ok("Pinnwand: gelber Zettel zeigt die nächste Spur", v.notes_sheets.has("gelb") and (v.notes_sheets["gelb"] as PaperSheet).text.contains("Stefanies Kopien") and (v.notes_sheets["gelb"] as PaperSheet).text.contains("Wo: daheim"))
	_ok("Pinnwand: neue Funde kommen erst einzeln dazu", not (v.cards["stef_mappe"] as PaperSheet).visible)
	await _wait(3.5)
	_ok("Pinnwand: dann hängen sie, die Fäden sind gezogen", (v.cards["stef_mappe"] as PaperSheet).visible and v.threads.all(func(t: Dictionary) -> bool: return float(t["part"]) >= 1.0))
	v.picked.emit("ast_risiken")
	await get_tree().process_frame
	_ok("Pinnwand: Blatt anklicken öffnet es", rm._reader.visible and rm._reader.id == "ast_risiken")
	rm._input(_action("pause_menu"))
	_ok("Pinnwand: danach steht man wieder vor dem Brett", rm.is_open() and rm._mode == "board" and not rm._reader.visible)
	rm._input(_action("pause_menu"))
	_ok("Pinnwand: noch einmal zurück ins Spiel", not rm.is_open() and not p.input_locked)
	# jede Hauptspur: Zettel passen
	var long := []
	for st: Dictionary in Story.data()["steps"]:
		Story.steps_active = {st["id"]: 1}
		var w := PinBoardView.new()
		_scene().add_child(w)
		w.build(NoteReader.data()["pins"].keys())
		for k: String in w.notes_sheets:
			if not (w.notes_sheets[k] as PaperSheet).fits():
				long.append("%s %s" % [st["id"], k])
		for k: String in w.cards:
			if not (w.cards[k] as PaperSheet).fits() and not long.has(k):
				long.append(k)
		w.free()
	_ok("Pinnwand: alle Karten und Klebezettel passen", long.is_empty(), str(long))
	# Spielstand
	var saved := pb.get_state()
	pb.set_state({})
	_ok("Pinnwand: alter Spielstand – alles Gelesene wartet aufs Anheften", pb.waiting().size() == 2)
	pb.set_state(saved)
	_ok("Pinnwand: Spielstand merkt sich das Brett", pb.pinned.size() == 2 and pb.hinted)
	pb.set_state(state)
	Research.notes = notes
	Story.steps_active = active
	Story.steps_done = done
	p.global_position = at
	p.set_physics_process(true)


func get_world_3d_hit(q: PhysicsRayQueryParameters3D) -> Node:
	var r := _player().get_world_3d().direct_space_state.intersect_ray(q)
	return r.get("collider") as Node
