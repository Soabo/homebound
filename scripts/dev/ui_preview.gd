extends Node
## Schnelle Vorschau der Bildschirmanzeige (Sekunden statt Minuten) über dem Titelbild:
## xvfb-run -a godot --path . --rendering-driver vulkan --resolution 1920x1080 res://scenes/dev/ui_preview.tscn -- --out=BILD.png --what=hud|keys|tutorial|intro
## (Test-Schalter: Hauptmenü wird übersprungen, gilt hier nicht – die Szene startet direkt.)


func _ready() -> void:
	var out := "/tmp/ui.png"
	var what := "hud"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.get_slice("=", 1)
		if a.begins_with("--what="): what = a.get_slice("=", 1)
	var bg := TextureRect.new()
	bg.texture = load("res://assets/ui/title.jpg")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(bg)
	if what.begins_with("intro"):
		layer.queue_free()
		var intro := IntroScene.new()
		IntroScene.preview_step = IntroScene.Step.EPILOGUE if what == "intro_epi" else IntroScene.Step.CALL
		add_child(intro)
		# --view=yaw,pitch (Grad), --truck = Sattelzug in Bildmitte, --bolt = Blitz, --clean = ohne Texte
		var frames := 260 if what == "intro_epi" else 40
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--view="):
				intro._yaw = deg_to_rad(float(a.get_slice("=", 1).get_slice(",", 0)))
				intro._pitch = deg_to_rad(float(a.get_slice("=", 1).get_slice(",", 1)))
			if a == "--truck":
				intro.office.pass_truck(1000.0)
				intro.office._truck.position.x = -5.0
			if a == "--clean":
				intro._ui.visible = false
			if a == "--ring":
				intro._set_step(IntroScene.Step.RING)
		for i in frames:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
		return
	var beast := "mauler"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--beast="): beast = a.get_slice("=", 1)
	if what == "note" or what == "board":
		# --note=ID [--page=n] bzw. --found=a,b,c | all, --step=ID (Spur), --day
		var rm := ResearchMenu.new()
		add_child(rm)
		await get_tree().process_frame
		var found: Array = []
		for a in OS.get_cmdline_user_args():
			if a == "--found=all": found = NoteReader.data()["pins"].keys()
			elif a.begins_with("--found="): found = Array(a.get_slice("=", 1).split(","))
			if a.begins_with("--step="): Story.steps_active[a.get_slice("=", 1)] = 1
		if what == "note":
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--note="): rm.open_note(a.get_slice("=", 1))
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--page="): rm._reader._show(int(a.get_slice("=", 1)))
			rm._reader._mark_t = 1.0
			rm._reader._t = 5.0
		else:
			var pb := PinBoard.new()
			pb.pinned = found
			pb.visible = false
			add_child(pb)
			Tasks.unlocked = ["patch_house"]
			TimeManager.day = 3
			rm.open_board()
		for i in 90:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
		return
	if what == "bestiary":
		# Tablet-Reiter „Steckbriefe“ mit ein paar Erkenntnissen
		for fl in ["creature_seen", "creature_repelled", "hidden", "mauler_seen", "mauler_repelled", "mauler_hit", "photo_mauler", "seeker_seen",
				"scurrier_seen", "scurrier_inside", "scurrier_struck", "scurrier_lit", "shine_seen", "shine_touched", "shine_lit", "shine_taken"]:
			Tasks.flags[fl] = 1
		var tm := TabletMenu.new()
		add_child(tm)
		await get_tree().process_frame
		tm._root.visible = true
		tm._tab = "bestiary"
		tm._beast = beast
		tm._refresh()
		for i in 30:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
		return
	if what in ["craft", "chest", "research"]:
		# Menüs: Werkbank, Truhe, Analysegerät (Christian 17.12.: Bildchen + Knöpfe nicht ganz rechts)
		for it: Array in [["planks", 6], ["nails", 12], ["scrap", 3], ["wood", 4], ["metal_fragment", 1], ["alien_tissue", 1], ["stone", 3]]:
			Inventory.add(it[0], it[1])
		if what == "research":
			Research.set_tier(1)
			Research.w17_in_device = true
			if not Research.seen.has("glow_fungus"):
				Research.seen.append("glow_fungus")
			var rm := ResearchMenu.new()
			add_child(rm)
			await get_tree().process_frame
			rm.open_station("device")
		else:
			var gm := GameMenus.new()
			add_child(gm)
			await get_tree().process_frame
			if what == "craft":
				gm.open_crafting("workbench")
			else:
				var ch := StorageChest.new()
				add_child(ch)
				await get_tree().process_frame
				ch.items = {"wood": 8, "bottle_water": 3, "food_can": 5}
				gm.open_chest(ch)
		for i in 20:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
		return
	var hud := Hud.new()
	add_child(hud)
	Survival.thirst = 38.0
	Survival.hunger = 47.0
	Survival.warmth = 22.0
	Survival.stamina = 64.0
	await get_tree().process_frame
	hud._fade.color.a = 0.0
	hud._title.modulate.a = 0.0
	hud.show_notification("Getrunken.", 2.0)
	hud.show_notification("Neue Aufgabe: Holz bereitlegen  (Tablet)", 3.0)
	hud.show_notification("Hier drin ist es eiskalt. Erst mal den Kachelofen anheizen.", 6.0)
	hud._on_prompt("[E] Holz nehmen   ·   [R] Holz hineinlegen")
	if what == "keys":
		hud.toggle_keycard()
	if what == "tutorial":
		var card := TutorialCard.new()
		hud.add_child(card)
		card.show_step({"title": "Ankommen", "thought": "Hier drin ist es eiskalt. Erst mal den Kachelofen anheizen.",
			"keys": [["E", "Holz aus dem Korb nehmen"], ["E", "Am Ofen: Holz nachlegen und anzünden"]],
			"text": "Wärme sinkt draußen und nachts schnell. Feuer, Hütte und Schlafsack halten dich warm."}, 2, 9)
	for i in 50:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
