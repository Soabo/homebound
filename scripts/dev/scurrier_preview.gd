extends Node3D
## Schnelle Ansicht des Huschers (Platzhalter-Körper): im Lauf und im Stand, daneben ein 1,8-m-Pfosten zum Größenvergleich.
## godot --path . res://scenes/dev/scurrier_preview.tscn -- --out=/tmp/huscher.png

func _ready() -> void:
	var out := "/tmp/huscher.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.get_slice("=", 1)
	Look.set_style("klar")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.6, 0.66)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_energy = 0.8
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 40, 0)
	sun.shadow_enabled = true
	add_child(sun)
	BuildKit.box(self, Vector3(40, 0.2, 40), Vector3(0, -0.1, 0), BuildKit.color_mat(Color(0.8, 0.82, 0.85), 1.0), false)
	BuildKit.box(self, Vector3(0.08, 1.8, 0.08), Vector3(0, 0.9, -0.6), BuildKit.color_mat(Color(0.7, 0.2, 0.2), 1.0), false)
	var list: Array[Scurrier] = []
	for i in 3:
		var s := Scurrier.new()
		s.effect_only = true
		add_child(s)
		s.set_process(false)
		s.position = Vector3(-2.2 + i * 2.2, 0, 0)
		s.rotation.y = [1.2, -0.5, PI * 0.5][i]
		s._moving = i != 1
		s._phase = [0.9, 0.0, 2.6][i]
		list.append(s)
	var cam := Camera3D.new()
	cam.fov = 45.0
	add_child(cam)
	cam.global_position = Vector3(0.5, 1.3, 5.6)
	cam.look_at(Vector3(0, 0.5, 0))
	cam.current = true
	for f in 25:
		for s in list:
			var ph := s._phase
			s._animate(0.0)
			s._phase = ph
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
