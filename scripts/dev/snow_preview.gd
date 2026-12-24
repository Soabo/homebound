extends Node3D
## Schnelle Ansicht von Spuren im Schnee, Lampenbild und Farbstimmungen auf echtem Gelände (Christian 23.12.).
## godot --path . res://scenes/dev/snow_preview.tscn -- --out=/tmp/schnee.png [--snow=0.9] [--night] [--old] [--at=30,-40]
##   [--ice=1 [--holes=x,z;x,z]] Eis
##   [--forest] echter Talwald + Unterholz, [--load=0.9] Schneelast, [--under=1.0] Regler, [--from=x,h,z --to=x,h,z] Blick (h über Boden)
##   [--down] (Blick auf den Boden) [--mood=night|dusk|dawn|day|inside|ORT]

func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=", true, 1)
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var night := a.has("night")
	Look.set_style("klar")
	Look.patch_shaders()
	WorldState.snow = float(a.get("snow", "0.9"))
	RenderingServer.global_shader_parameter_set("snow", WorldState.snow)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.01, 0.013, 0.02) if night else Color(0.6, 0.66, 0.74)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.45, 0.52, 0.7) if night else Color(0.72, 0.79, 0.92)
	e.ambient_light_energy = 0.03 if night else 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	env.environment = e
	add_child(env)
	if not night:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-20, 60, 0)
		sun.light_color = Color(1.0, 0.9, 0.78)
		sun.shadow_enabled = true
		sun.light_energy = 1.1
		add_child(sun)
	WorldState.ice = float(a.get("ice", "0"))
	RenderingServer.global_shader_parameter_set("ice", WorldState.ice)
	var ter := Terrain.new()
	add_child(ter)
	if a.has("from"):
		ter.load_around(Vector3(float(String(a["from"]).get_slice(",", 0)), 0, float(String(a["from"]).get_slice(",", 2))), 70.0)
	if a.has("holes"):
		var iw := IceWorld.new()
		add_child(iw)
		for h: String in String(a["holes"]).split(";"):
			print("LOCH ", iw.break_at(Vector3(float(h.get_slice(",", 0)), 0, float(h.get_slice(",", 1)))))
	var at := Vector2(float(String(a.get("at", "30,-40")).get_slice(",", 0)), float(String(a.get("at", "30,-40")).get_slice(",", 1)))
	var c := Vector3(at.x, Terrain.height_at(at.x, at.y), at.y)
	if a.has("forest"):
		RenderingServer.global_shader_parameter_set("snow_load", float(a.get("load", "0.9")))
		add_child(Forest.new())
		Settings.undergrowth = float(a.get("under", "1.0"))
		var u := Undergrowth.new()
		add_child(u)
		u.set_process(false)
		if Settings.undergrowth > 0.0:
			var t0 := Time.get_ticks_msec()
			u.finish_now(c)
			print("UNTERHOLZ ", u.counts(), " in ", Time.get_ticks_msec() - t0, " ms")
	var bark := TreeKit.bark_mat("bark")
	for i in (0 if a.has("forest") else 14):
		var x := at.x - 11.0 + i * 1.7 + sin(i * 5.0)
		var z := at.y - 9.0 - fmod(i * 4.3, 13.0)
		BuildKit.cylinder(self, 0.17 + 0.05 * sin(i * 3.0), 9.0, Vector3(x, Terrain.height_at(x, z) + 4.3, z), bark, false)
	var st := SnowTracks.new()
	var plain := a.has("noprints")
	add_child(st)
	st.set_process(false)
	if plain:
		st.visible = false
	# eigene Stiefel (vom Betrachter weg), daneben Reh, Fuchs, Hase, Krähe, quer die Kreatur
	for i in (0 if plain else 12):
		var l := i % 2 == 0
		st.add_print(st.boots(), c + Vector3(-0.1 + (-0.12 if l else 0.12), 0, 1.9 - i * 0.62), (0.1 if l else -0.1), 1.0, l)
	for i in 16:
		st._animal_print("deer", c + Vector3(1.05 + i * 0.05, 0, 2.0 - i * 0.5), -0.1, i % 2 == 0, 2.0)
	for i in 24:
		st._animal_print("fox", c + Vector3(-1.05 - i * 0.03, 0, 2.0 - i * 0.36), 0.08, i % 2 == 0, 1.0)
	for i in 6:
		st._animal_print("hare", c + Vector3(1.9 + i * 0.3, 0, 1.0 - i * 1.1), -0.26, false, 1.0)
	for i in 16:
		st._animal_print("crow", c + Vector3(-1.75 + sin(i * 0.4) * 0.15, 0, 1.9 - i * 0.13), 0.3 * cos(i * 0.4), i % 2 == 0, 0.0)
	for i in 8:
		st.add_print(st.claws(), c + Vector3(-3.0 + i * 0.85, 0, -3.2 + (0.16 if i % 2 == 0 else -0.16)), -PI * 0.5, 1.0, i % 2 == 0)
	var cam := Camera3D.new()
	cam.fov = 62.0
	add_child(cam)
	cam.global_position = c + Vector3(0.0, 1.65, 3.6)
	cam.global_position += Vector3(0, -0.35, -1.0) if a.has("down") else Vector3.ZERO
	cam.look_at(c + (Vector3(0, 0.0, 1.2) if a.has("down") else Vector3(0.0, 0.35, -2.0)))
	if a.has("from"):
		var f := String(a["from"]).split(",")
		var t := String(a["to"]).split(",")
		cam.global_position = Vector3(float(f[0]), Terrain.height_at(float(f[0]), float(f[2])) + float(f[1]), float(f[2]))
		cam.look_at(Vector3(float(t[0]), Terrain.height_at(float(t[0]), float(t[2])) + float(t[1]), float(t[2])))
	if a.has("collector"):
		# --collector=x,z,bücken[,richtung°] Sammler mit Reihe im Wald, --log=x,z,richtung° hohler Stamm; --fog=dichte
		var v := String(a["collector"]).split(",")
		var cm := CollectorModel.new()
		add_child(cm)
		var cy := deg_to_rad(float(v[3]) if v.size() > 3 else 90.0)
		var hd := Vector3(sin(cy), 0, cos(cy))
		cm.global_position = Vector3(float(v[0]), Terrain.height_at(float(v[0]), float(v[1])), float(v[1]))
		cm.rotation.y = cy
		cm.bend = float(v[2])
		cm.ground = 0.0
		cm.tilt = 0.35 * cm.bend
		for i in 2:
			var fp := cm.global_position + hd * (0.6 if i == 0 else -0.5) + Vector3(hd.z, 0, -hd.x) * (0.18 if i == 0 else -0.18)
			cm.feet[i] = cm.to_local(Vector3(fp.x, Terrain.height_at(fp.x, fp.z), fp.z))
		cm.pose()
		var rw := CollectorRow.new()
		add_child(rw)
		rw.setup(CollectorConfig.get_default(), cm.global_position, -hd, 7)
		for i in 30:
			for m: Dictionary in rw.members:
				m["move"] = 1.0
			rw.advance(cm.global_position, 0.05)
			for m: Dictionary in rw.members:
				if m["kind"] == "stranger":
					CollectorRow.pose_stranger(m, float(m["walked"]), 1.0, 0.0)
	if a.has("log"):
		var v := String(a["log"]).split(",")
		add_child(WildHides.build(String(a.get("hide", "log")), Vector3(float(v[0]), Terrain.height_at(float(v[0]), float(v[1])), float(v[1])), deg_to_rad(float(v[2]))))
	if a.has("fog"):
		e.fog_enabled = true
		e.fog_light_color = Color(0.62, 0.67, 0.74)
		e.fog_density = float(a["fog"])
	if night:
		var l := SpotLight3D.new()
		l.shadow_enabled = true
		l.light_color = Color(1.0, 0.97, 0.9)
		l.spot_range = 24.0
		l.spot_attenuation = 1.0
		if a.has("old"):
			l.light_energy = 4.5
			l.spot_angle = 30.0
			l.spot_angle_attenuation = 1.4
		else:
			l.light_energy = PlayerHands.LED_ENERGY
			l.spot_attenuation = PlayerHands.LED_FALLOFF
			l.spot_angle = 37.0
			l.spot_angle_attenuation = 0.35
			l.light_projector = load("res://assets/textures/light/watch_beam.png")
		cam.add_child(l)
		l.position = Vector3(-0.22, -0.25, -0.35)
	if a.has("mood"):
		var f := RetroFilter.new()
		add_child(f)
		f.set_process(false)
		f.set_look("klar")
		var id := String(a["mood"])
		var d: Dictionary = ColorMood.data()
		var m := ColorMood.of((d["times"] as Dictionary).get(id, d["inside"] if id == "inside" else {}))
		if (d["places"] as Dictionary).has(id):
			m = ColorMood.of(d["times"]["night" if night else "day"])
			m.add(ColorMood.of(d["places"][id]), 1.0)
		f.set_grade(Color(0.82, 0.92, 1.12) if night and id != "inside" else Color.WHITE, Color.BLACK, m.sat * (0.65 if night else 1.05), 1.08 if night else m.contrast)
		f.set_tones(m.shadow, m.light)
	for i in 30:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(String(a.get("out", "/tmp/schnee.png")))
	get_tree().quit()
