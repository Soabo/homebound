extends Node3D
## Schnelle Ansicht des Sammlers und seiner Reihe, daneben ein 1,8-m-Pfosten.
## godot --path . res://scenes/dev/collector_preview.tscn -- --out=/tmp/sammler.png [--shot=stand|bend|head|row|card] [--yaw=Grad]

func _ready() -> void:
	var out := "/tmp/sammler.png"
	var shot := "stand"
	var yaw := 25.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.get_slice("=", 1)
		if a.begins_with("--shot="): shot = a.get_slice("=", 1)
		if a.begins_with("--yaw="): yaw = float(a.get_slice("=", 1))
	Look.set_style("klar")
	var card := shot == "card"
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.WHITE if card else Color(0.55, 0.6, 0.66)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_energy = 0.45 if card else 0.7
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 40, 0)
	sun.shadow_enabled = true
	add_child(sun)
	if not card:
		BuildKit.box(self, Vector3(60, 0.2, 60), Vector3(0, -0.1, 0), BuildKit.color_mat(Color(0.8, 0.82, 0.85), 1.0), false)
		BuildKit.box(self, Vector3(0.3, 1.8, 0.3), Vector3(1.9, 0.9, 0), BuildKit.color_mat(Color(0.7, 0.2, 0.2), 1.0), false)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40
	cam.current = true
	if shot in ["log", "rocks", "roots"]:
		SnowCover.update(0.0, 0.0)
		for i in 2:
			var n := WildHides.build(shot, Vector3(300, 0, 300), 0.0)
			add_child(n)
			n.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw + i * 95.0)), Vector3(i * 5.0 - 2.5, 0, 0))
		cam.position = Vector3(0, 2.0, 7.5)
		cam.look_at(Vector3(0, 0.7, 0))
	elif shot == "row":
		for i in 4:
			var s := CollectorRow.build_stranger(i)
			add_child(s["node"])
			(s["node"] as Node3D).position = Vector3((i - 1.5) * 1.1, 0, 0)
			(s["node"] as Node3D).rotation_degrees.y = yaw
			CollectorRow.pose_stranger(s, 0.8 + i * 1.3, 1.0, 0.0)
		var d := CollectorRow.build_animal("deer")
		add_child(d["node"])
		(d["node"] as Node3D).position = Vector3(3.4, 0, 0)
		(d["node"] as Node3D).rotation_degrees.y = yaw
		CollectorRow.pose_animal(d, 1.0, 1.0, 0.0, 0.016)
		cam.position = Vector3(0.5, 1.5, 6.5)
		cam.look_at(Vector3(0.5, 0.9, 0))
	else:
		var poses: Array = [[0.0, yaw], [0.0, yaw + 90.0], [0.0, yaw + 180.0]]
		if shot == "bend":
			poses = [[0.5, yaw], [1.0, yaw], [1.0, yaw + 60.0]]
		elif shot in ["head", "card"]:
			poses = [[0.0, yaw]]
		for i in poses.size():
			var m := CollectorModel.new()
			add_child(m)
			m.position = Vector3((i - (poses.size() - 1) * 0.5) * 2.7, 0, 0)
			m.rotation_degrees.y = poses[i][1]
			m.bend = poses[i][0]
			m.feet = [Vector3(m.hip_x, 0, 0.55), Vector3(-m.hip_x, 0.0, -0.5)]
			m.arm_swing = 0.6
			m.tilt = 0.5 if shot == "bend" else 0.1
			if shot == "reach":
				m.bend = [0.75, 1.0, 0.75][i]
				m.ground = 0.0
				m.reach_weight = 1.0
				m.reach = Vector3(-0.2, 1.1, 1.9)
			m.pose()
		if shot == "head":
			cam.position = Vector3(0, 4.4, 2.2)
			cam.look_at(Vector3(0, 4.15, 0))
		else:
			cam.position = Vector3(0, 2.4, 7.6)
			cam.look_at(Vector3(0, 2.35, 0))
	for f in 20:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
