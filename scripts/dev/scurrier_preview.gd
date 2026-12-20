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
	BuildKit.box(self, Vector3(0.06, 1.8, 0.06), Vector3(-0.75, 0.9, -0.3), BuildKit.color_mat(Color(0.7, 0.2, 0.2), 1.0), false)
	# --clips=run:0.2,run:0.6,lurk:0.3,… (Clip:Anteil der Länge); --yaw=Grad
	var clips := "run:0.05,run:0.3,run:0.55,run:0.8,lurk:0.0,lurk:0.3,scratch:0.0,scratch:0.5,pounce:0.35,pounce:0.75,pounce:1.0"
	var yaw := 70.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--clips="): clips = a.get_slice("=", 1)
		if a.begins_with("--yaw="): yaw = float(a.get_slice("=", 1))
	var list: Array[Scurrier] = []
	var parts := clips.split(",")
	for i in parts.size():
		var s := Scurrier.new()
		s.effect_only = true
		add_child(s)
		s.set_process(false)
		s.position = Vector3((i - (parts.size() - 1) * 0.5) * 1.5, 0, 0)
		s.rotation_degrees.y = yaw
		var cl := parts[i].get_slice(":", 0)
		if s._anim:
			s._anim.stop()
			s._anim.play("h/" + cl, 0.0)
			s._anim.seek(ScurrierModel.clip_length(cl) * float(parts[i].get_slice(":", 1)), true)
			s._anim.pause()
		var lb := Label3D.new()
		lb.text = parts[i]
		lb.font_size = 40
		lb.modulate = Color(0.1, 0.1, 0.1)
		lb.position = s.position + Vector3(0, 1.75, 0)
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(lb)
		list.append(s)
	var span := parts.size() * 1.5
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = span + 0.6
	add_child(cam)
	cam.global_position = Vector3(0, 2.2, 12.0)
	cam.look_at(Vector3(0, 0.75, 0))
	cam.current = true
	for f in 25:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
