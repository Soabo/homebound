extends Node3D
## Schnelle Ansicht der Figuren (Christian 20.12.): Stefanie, Wendt, Wendt entstellt (von hinten, Kopf verdreht), Mann im Schutzanzug,
## dazu die Geschenke in allen Farben. godot --path . res://scenes/dev/people_preview.tscn -- --out=/tmp/leute.png [--close]

func _ready() -> void:
	var out := "/tmp/leute.png"
	var close := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.get_slice("=", 1)
		if a == "--close": close = true
	Look.set_style("klar")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.6, 0.66)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.85, 0.85)
	e.ambient_light_energy = 0.9
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 160, 0)
	add_child(sun)
	BuildKit.box(self, Vector3(40, 0.2, 40), Vector3(0, -0.1, 0), BuildKit.color_mat(Color(0.8, 0.82, 0.85), 1.0), false)
	var ids := ["person_stefanie", "person_wendt", "person_wendt", "person_wendt", "person_suit"]
	for i in ids.size():
		var h := Node3D.new()
		h.position = Vector3((i - 2) * 1.3, 0, 0)
		add_child(h)
		VehicleModel.build(h, ids[i], false)
		if i == 2:
			Unease.disfigure(h, float(VehicleModel.cfg("person_wendt").get("neck", 0.66)), 0.0001)
		if i == 3:
			h.rotation.y = PI
			Unease.disfigure(h, float(VehicleModel.cfg("person_wendt").get("neck", 0.66)), 2.8)
	var gifts := ["gift_yellow", "gift_blue", "gift_green", "gift_orange", "gift_red", "gift_purple"]
	for i in gifts.size():
		var g := Node3D.new()
		g.position = Vector3((i - 2.5) * 0.6, 0, 1.4)
		add_child(g)
		VehicleModel.build(g, gifts[i], false)
	var cam := Camera3D.new()
	add_child(cam)
	if "--face" in OS.get_cmdline_user_args():
		cam.fov = 4.5
		cam.global_position = Vector3(-2.6, 1.5, 7.5)
		cam.look_at(Vector3(-2.6, 1.5, 0))
	elif close:
		cam.fov = 20.0
		cam.global_position = Vector3(0, 1.62, 7.5)
		cam.look_at(Vector3(0, 1.55, 0))
	else:
		cam.fov = 42.0
		cam.global_position = Vector3(0, 1.5, 7.0)
		cam.look_at(Vector3(0, 0.85, 0))
	cam.current = true
	for f in 20:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
