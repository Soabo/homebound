extends Node3D
## Schnelle Ansicht der Hütte ohne Welt (Sekunden statt Minuten, wenig Speicher):
## xvfb-run -a godot --path . --rendering-driver vulkan --resolution 1280x720 res://scenes/dev/cabin_preview.tscn --
##   --out=BILD.png --cam=x,y,z --look=x,y,z [--fov=70] [--open=MovingBox] [--tier=2] [--intrusion=ransack]


class DoubtUnease extends Unease:
	var eye := Vector3.ZERO
	func _ready() -> void:
		_rng.seed = 4
	func _process(_d: float) -> void:
		pass
	func sees(_p: Vector3, _m: float = 110.0) -> bool:
		return false
	func player_pos() -> Vector3:
		return eye


func _ready() -> void:
	var out := "/tmp/cabin.png"
	var cam_p := Vector3(3.0, 1.6, 2.0)
	var look := Vector3(5.5, 1.0, 3.0)
	var fov := 70.0
	var open := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.get_slice("=", 1)
		if a.begins_with("--cam="): cam_p = _v(a.get_slice("=", 1))
		if a.begins_with("--look="): look = _v(a.get_slice("=", 1))
		if a.begins_with("--fov="): fov = float(a.get_slice("=", 1))
		if a.begins_with("--open="): open = a.get_slice("=", 1)
		if a.begins_with("--tier="): Research.set_tier(int(a.get_slice("=", 1)))   # Analysegerät Stufe 1/2 zeigen
		if a == "--w17": Research.w17_in_device = true   # W-17 steckt in der Fassung
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.5, 0.6, 0.7)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.9, 0.85, 0.8)
	e.ambient_light_energy = 0.9
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 1.2
	add_child(sun)
	var lamp := OmniLight3D.new()
	lamp.position = cam_p + Vector3(0, 0.3, 0)
	lamp.omni_range = 8.0
	lamp.light_energy = 1.5
	add_child(lamp)
	Look.set_style("klar")   # Vorschau immer im klaren Stil mit Foto-Texturen
	Look.patch_shaders()
	var cabin := Cabin.new()
	cabin.name = "Cabin"
	add_child(cabin)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pins="):   # Pinnwand mit Funden: all oder Namen mit Komma
			var l := a.get_slice("=", 1)
			PinBoard.current.pinned = NoteReader.data()["pins"].keys() if l == "all" else Array(l.split(","))
			Story.steps_active["p2_messstelle"] = 1
	# Schuppen dazu (wie in der Welt bei 14 | 6,5)
	var shed := Shed.new()
	shed.name = "Shed"
	shed.position = Vector3(14.0, 0.0, 6.5)
	add_child(shed)
	if "--braced" in OS.get_cmdline_user_args():   # Kommode vor der geschlossenen Schlafzimmertür
		RoomDoor.current.set_open(false, true)
		(cabin.get_node("Dresser") as PushDresser).set_state({"offset": PushDresser.WAY})
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--crack="):   # alle Scheiben auf diesen Zustand 0..1
			for n in cabin.find_children("*", "Node3D", true, false):
				if n is CabinWindow:
					(n as CabinWindow).health = (n as CabinWindow).max_health * float(a.get_slice("=", 1))
					(n as CabinWindow)._update_visuals()
	if "--hive" in OS.get_cmdline_user_args():   # Bienenstock am Haus (Christian 23.12.)
		var hv := HomeHive.new()
		add_child(hv)
		hv.position.y = 0.0
		hv.work.set_state({"step": 1})
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--intrusion="):   # Haustür-Überraschung zeigen (ransack|growth|theft|sleeper|gift|cold)
			var hi := cabin.get_node("HomeIntrusion") as HomeIntrusion
			if a.get_slice("=", 1) == "theft":
				(cabin.get_node("StorageChest") as StorageChest).items = {"food": 6}
			hi.apply(a.get_slice("=", 1))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--water"):   # Wasser läuft in beiden Becken (--water=dirty: verunreinigt)
			for sb in get_tree().get_nodes_in_group("sink_basin"):
				(sb as SinkBasin).hold(true)
				(sb as SinkBasin)._level = 0.8
				if a.ends_with("dirty"):
					(sb as SinkBasin)._tint(true)
		if a.begins_with("--vigil="):   # Kerzen im Stubenfenster: 0..3 brennend, 4 = Morgen danach
			var cv := cabin.get_node("CandleVigil") as CandleVigil
			Research.notes.append("tunnel_massnahme11")
			var vk := int(a.get_slice("=", 1))
			cv.lit = mini(vk, 3)
			cv.night = -1 if vk < 4 else 0
			cv.fourth = vk == 4
			cv.refresh()
		if a.begins_with("--occasion="):   # besondere Tage: parcel | notice
			var oc := DayOccasions.new()
			oc.auto = false
			add_child(oc)
			oc._show(a.get_slice("=", 1))
		if a.begins_with("--hang="):   # Kreatur hängt kopfüber vor einem Fenster: --hang=WindowKids[,drop]
			var hc := Creature.new()
			hc.set_physics_process(false)
			add_child(hc)
			hc.mode = "probe"
			hc._target_entry = cabin.get_node(a.get_slice("=", 1).get_slice(",", 0))
			hc._start_hang()
			hc._hang_drop = float(a.get_slice(",", 1)) if a.contains(",") else 1.0
			hc._pose_hang()
		if a.begins_with("--guest="):   # Belagerung, Kinderzimmer: --guest=0..1[,f] (f = Spieluhr spielt)
			var kg := KidsRoomGuest.new()
			kg.progress = float(a.get_slice("=", 1))
			kg._shown = kg.progress
			kg.flee = a.ends_with("f")
			add_child(kg)
		if a.begins_with("--memories"):   # Erinnerungsstücke: --memories (alle am Platz) | --memories=lying (Fundstellen) | =warm|watch|door|circle
			var ks := Keepsakes.new()
			ks.auto = false
			add_child(ks)
			var mk := a.get_slice("=", 1) if a.contains("=") else ""
			if mk != "lying":
				for kid: String in Keepsakes.items():
					ks.found[kid] = 1
					ks.where[kid] = "home"
				if mk != "":
					ks.do_morning(mk)
				ks.refresh()
		if a.begins_with("--moment="):   # --moment=boat[,x]: Augenblick zeigen (x = falsches Ende), alle Zeilen
			var it: Dictionary = Keepsakes.items()[a.get_slice("=", 1).get_slice(",", 0)]
			var ml: Array = (it["moment"] as Array).duplicate()
			if a.ends_with(",x"):
				ml[-1] = it["wrong_end"]
			await get_tree().process_frame
			var mm := MemoryMoment.play(get_tree(), "test", ml, "", a.ends_with(",x"))
			(func() -> void:
				for i in 40:
					await get_tree().process_frame
					if is_instance_valid(mm) and mm._index < ml.size() - 1:
						mm.next()).call()
	if "--xmas" in OS.get_cmdline_user_args():   # Weihnachten: alles aufgebaut, Heiligabend (Christian 20.12.)
		TimeManager.day = 39
		var xm := Xmas.new()
		xm.auto = false
		add_child(xm)
		xm.out = true
		xm.wreath_lit = 4
		xm.cal_opened = range(1, 20)
		xm.cal_odd = {"21": ""}
		xm.tree_stage = 2
		xm.ornaments = 6
		xm.tree_lit = true
		xm.boots = 1
		xm.porch_on = true
		xm.gifts_opened = [1]
		if "--odd" in OS.get_cmdline_user_args():
			xm.wreath_fifth = true
			xm.tree_odd = true
		xm.refresh()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--snowman="):   # --snowman=x,z[,1]: (Alien-)Schneemann am Haus zeigen
			var sv := a.get_slice("=", 1).split(",")
			var sm := OddGuests.build_snowman(sv.size() > 2)
			sm.position = Vector3(float(sv[0]), 0, float(sv[1]))
			sm.rotation.y = atan2(-sm.position.x, -sm.position.z)
			add_child(sm)
	if "--hands" in OS.get_cmdline_user_args():   # Handabdrücke der Kreatur auf allen Fenstern
		for w in cabin.find_children("*", "CabinWindow", true, false):
			for k in 3:
				(w as CabinWindow).add_handprint()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sun=") and HouseMood.current:   # --sun=x,y,z: Sonnenrichtung (Lichtbahnen, Eisblumen, Eiszapfen)
			HouseMood.current.force_sun = _v(a.get_slice("=", 1)).normalized()
			sun.look_at_from_position(Vector3.ZERO, HouseMood.current.force_sun, Vector3.UP)
			e.ambient_light_energy = 0.35
			lamp.light_energy = 0.3
			WorldState.snow = 0.8
			WorldState.frost = 0.5
			TimeManager.hour = 11.0
			RenderingServer.global_shader_parameter_set("snow", 0.8)
			sun.shadow_enabled = true
			for i in 14:
				await get_tree().create_timer(0.1).timeout
			for d: Dictionary in HouseMood.current._wins:
				d["k"] = d["goal"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ghost="):   # Gestalt in den Eisblumen: --ghost=x (0..1), auf allen Scheiben
			WorldState.frost = 1.0
			WorldState.snow = 0.8
			await get_tree().create_timer(1.6).timeout
			for d: Dictionary in HouseMood.current._wins:
				((d["pane"] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("ghost", Vector2(float(a.get_slice("=", 1)), 1.0))
		if a.begins_with("--shine="):   # der Schein im Haus: --shine=WindowLiving,x,z[,b] (b = verbarrikadiert) oder --shine=door,x,z
			var sv := a.get_slice("=", 1).split(",")
			TimeManager.hour = 0.5
			sun.light_energy = 0.0
			lamp.light_energy = 0.12
			e.background_color = Color(0.01, 0.014, 0.025)
			e.ambient_light_color = Color(0.5, 0.6, 0.85)
			e.ambient_light_energy = 0.07
			var sh := ShineHouse.new()
			add_child(sh)
			sh.set_process(false)
			sh.glow = 1.0
			if sv[0] == "door":
				sh.source = {"kind": "door", "node": cabin.front_door}
			else:
				var win := cabin.find_child(sv[0], true, false) as CabinWindow
				sh.source = {"kind": "win", "node": win}
				if sv.size() > 3:
					win.barricade = win.max_barricade
					win._update_visuals()
				sh._shaft = LightShafts.build(win, win.width * 0.86, win.height * 0.86)
				sh._shaft.position = Vector3(0, win.height * 0.5, -win.wall_thickness * 0.5)
			for i in 3:
				await get_tree().physics_frame
			sh.aim = sh._reachable(Vector3(float(sv[1]), Cabin.FLOOR_Y, float(sv[2])))
			print("SCHEIN Ziel ", sh.aim)
			sh._draw(null)
	if "--truck" in OS.get_cmdline_user_args():   # Christians Auto auf dem Hof (Opel, 15.12.)
		var tr := EscapeTruck.new()
		tr.position = EscapeTruck.HOME
		add_child(tr)
	if "--props" in OS.get_cmdline_user_args():
		# Fundstücke (Kamerakartons usw.) und eine eingebaute Überwachungskamera an der Hausfront
		var sp := SupplyProps.new()
		sp.name = "SupplyProps"
		add_child(sp)
		var cam := SecurityCamera.new()
		cam.preview = true
		cam.wall_normal = Vector3(0, 0, 1)
		cam.position = Vector3(1.5, 2.6, Cabin.HALF_Z + 0.2)
		cam.look_target = Vector3(-2.0, 0.5, 12.0)
		add_child(cam)
	for i in 5:
		await get_tree().process_frame
	if open != "":
		var n := cabin.get_node_or_null(open)
		if n and "opened" in n:
			n.set("opened", true)
			n.call("_apply")
		elif n is CabinWindow:
			# Fenster mit Stoff verhängt zeigen
			(n as CabinWindow).covered = true
			n.call("_update_visuals")
	if Research.tier < 2:
		Research.tier = 2
		Research.changed.emit()
	var cam := Camera3D.new()
	cam.fov = fov
	add_child(cam)
	cam.position = cam_p
	cam.look_at(look)
	if "--blur" in OS.get_cmdline_user_args():   # Unschärfe wie beim Lesen (FocusBlur)
		var ca := CameraAttributesPractical.new()
		ca.dof_blur_far_enabled = true
		ca.dof_blur_far_distance = 0.9
		ca.dof_blur_far_transition = 1.6
		ca.dof_blur_amount = 0.09
		cam.attributes = ca
	if "--occlusion" in OS.get_cmdline_user_args():
		# zählt Zeichen-Objekte mit und ohne Sichtverdeckung (Christian 23.12.); dahinter ein Ersatzwald
		for k in 900:
			var a := k * 2.399
			var d := 12.0 + k * 0.05
			BuildKit.cylinder(self, 0.25, 12.0, Vector3(cos(a) * d, 6.0, sin(a) * d), BuildKit.color_mat(Color(0.3, 0.25, 0.2)), false)
		var vp := get_viewport()
		for on: bool in [false, true]:
			vp.use_occlusion_culling = on
			for i in 12:
				await get_tree().process_frame
			var n := RenderingServer.viewport_get_render_info(vp.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,
				RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
			print("SICHTVERDECKUNG %s: %d Objekte im Bild (%d Verdecker)" % ["an" if on else "aus", n, BuildKit.occluder_count])
	for i in 20:
		await get_tree().process_frame
	if "--dim" in OS.get_cmdline_user_args():   # Abendlicht statt Arbeitslicht
		e.ambient_light_energy = 0.12
		sun.light_energy = 0.0
		lamp.light_energy = 0.9
	# benutzte Hütte: --prints (nasse Spur von der Haustür), --steam=0..1 (Beschlag), --hand
	var hu := HouseUse.current
	for a in OS.get_cmdline_user_args():
		if a == "--prints" and hu:
			var w := 0.95
			for i in 14:
				hu.add_mark(0, Vector3(-3.0 + 0.10 * (1 if i % 2 == 0 else -1) - i * 0.02, Cabin.FLOOR_Y + 0.001, 4.1 - i * 0.3), -0.12, w, clampf(1.0 - i * 0.2, 0.0, 1.0), 1.0, i % 2 == 0)
				w *= 0.87
			hu.add_mark(1, Vector3(-2.3, Cabin.FLOOR_Y + 0.001, 2.6), 0.4, 0.9, 0.0, 1.0)
			hu._t = 999.0
		if a.begins_with("--steam=") and hu:
			hu.steam = float(a.get_slice("=", 1))
			hu.set_process(false)
			HouseMood.current._update_slow()
			for d: Dictionary in HouseMood.current._wins:
				var pane := d["pane"] as MeshInstance3D
				pane.visible = true
				(pane.material_override as ShaderMaterial).set_shader_parameter("fog_amount", hu.steam)
				if "--hand" in OS.get_cmdline_user_args():
					HouseMood.press_hand(pane, Vector2(0.45, 0.66), 0.066 / (d["win"] as CabinWindow).height, 1.0)
			HouseMood.current.set_process(false)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--adapt="):   # Nacht mit der echten Spielbeleuchtung, Augen 0..1 ans Dunkel gewöhnt (keine Lampe)
			env.queue_free()
			sun.queue_free()
			lamp.queue_free()
			TimeManager.hour = 23.0
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--level="): 
					FearConfig.get_default().night_level = float(b.get_slice("=", 1))
					FearConfig.get_default().night_level_snow = float(b.get_slice("=", 1))
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--hour="): TimeManager.hour = float(b.get_slice("=", 1))
			add_child(RetroFilter.new())
			var dn := DayNightEnvironment.new()
			add_child(dn)
			dn.set_process(false)
			for i in 5:
				dn.dark_adapt = float(a.get_slice("=", 1))
				dn._process(0.0001)
				await get_tree().process_frame
			dn._indoor = 1.0
			dn.dark_adapt = float(a.get_slice("=", 1))
			dn._process(0.0001)
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--set="):   # Vergleiche: --set=eigenschaft:wert|…
					for kv: String in b.substr(6).split("|", false):
						dn.env.set(kv.get_slice(":", 0), str_to_var(kv.get_slice(":", 1)))
			if "--power" in OS.get_cmdline_user_args():
				PowerManager.generator_running = true
				PowerManager.fuel = 50.0
			for i in 10:
				await get_tree().process_frame
	for a in OS.get_cmdline_user_args():   # Zweifel im Haus: --doubt=door_light|wall_shadow|palm_inside|clock_back (Kamera stellt sich davor)
		if a.begins_with("--doubt="):
			var du := DoubtUnease.new()
			du.eye = Vector3(0.0, Cabin.FLOOR_Y, 0.0)
			add_child(du)
			PowerManager.generator_running = true
			PowerManager.fuel = 50.0
			for sw in get_tree().get_nodes_in_group("light_switch"):
				sw.call("switch_to", a.get_slice("=", 1) == "wall_shadow")
			TimeManager.hour = 23.0
			await get_tree().physics_frame
			await get_tree().physics_frame
			var th := UneaseMore.make(du, a.get_slice("=", 1))
			print("ZWEIFEL ", th.get("point", "nichts"))
			if not th.is_empty():
				if th.has("clock"):
					th["clock"] = 3.0
					(th["tick"] as Callable).call(th, false, 0.1)
				var tn := th["node"] as Node3D
				var front := tn.global_transform.basis.z
				var cc := get_viewport().get_camera_3d()
				cc.global_position = (th["point"] as Vector3) + front * (2.4 if a.ends_with("shadow") else (1.9 if a.ends_with("light") else 0.9)) + Vector3(0.25, 1.1 if a.ends_with("light") else 0.2, 0.1)
				cc.look_at(th["point"])
	if "--ice" in OS.get_cmdline_user_args() and HouseMood.current:   # Eiszapfen an der Traufe
		WorldState.snow = 0.9
		HouseMood.current._update_ice(true, 0.0)
	StaticBatcher.preview(self, cabin, 5.0)
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()


func _v(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
