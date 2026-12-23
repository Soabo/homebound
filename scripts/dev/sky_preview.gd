extends Node3D
## Schnelle Ansicht des Himmels, der Fledermäuse und des Atems mit echter Tageszeit (Christian 23.12.).
## godot --path . res://scenes/dev/sky_preview.tscn -- --out=/tmp/himmel.png --hour=22 [--aurora=1] [--halo=1] [--snow=0.9] [--from=x,h,z --to=x,h,z] [--fov=75]
##   [--bats=N] N Fledermäuse vor der Kamera   [--breath] Atemwolke   [--lamp] Lampe an der Kamera

func _v(s: String) -> Vector3:
	return Vector3(float(s.get_slice(",", 0)), float(s.get_slice(",", 1)), float(s.get_slice(",", 2)))


func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=", true, 1)
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Look.set_style("klar")
	Look.patch_shaders()
	TimeManager.running = false
	TimeManager.set_time(5, float(a.get("hour", "22")))
	WorldState.weather = "clear"
	WorldState.snow = float(a.get("snow", "0.9"))
	RenderingServer.global_shader_parameter_set("snow", WorldState.snow)
	RareSky.force_aurora = float(a.get("aurora", "0"))
	RareSky.force_halo = float(a.get("halo", "0"))
	add_child(DayNightEnvironment.new())
	if a.has("bare"):   # nur eine Schneefläche mit Stämmen (für den Atem: schnell)
		BuildKit.box(self, Vector3(120, 0.2, 120), Vector3(0, -0.1, 0), BuildKit.color_mat(Color(0.8, 0.83, 0.88), 1.0), false)
		for i in 14:
			BuildKit.cylinder(self, 0.25, 12.0, Vector3(-9.0 + i * 1.5, 6.0, -7.0 - fmod(i * 5.3, 9.0)), BuildKit.color_mat(Color(0.2, 0.16, 0.13), 1.0), false)
	else:
		add_child(Terrain.new())
		add_child(Forest.new())
	var cam := Camera3D.new()
	cam.fov = float(a.get("fov", "75"))
	cam.far = 1500.0
	add_child(cam)
	var f := _v(String(a.get("from", "0,1.7,14")))
	var t := _v(String(a.get("to", "0,14,-30")))
	cam.look_at_from_position(f + Vector3(0, 0.0 if a.has("bare") else Terrain.height_at(f.x, f.z), 0), t + Vector3(0, 0.0 if a.has("bare") else Terrain.height_at(t.x, t.z), 0))
	cam.current = true
	if a.has("lamp"):
		var l := SpotLight3D.new()
		l.spot_range = 20.0
		l.spot_angle = 32.0
		l.light_energy = 2.5
		l.position = Vector3(-0.25, -0.3, 0)
		cam.add_child(l)
	if a.has("bats"):
		for i in int(a["bats"]):
			var b := Bats.build(i % 4 == 3)
			cam.add_child(b)
			b.position = Vector3(-0.55 + 0.38 * (i % 4), 0.22 - 0.3 * (i / 4), -1.0 - 0.25 * (i / 4))
			b.rotation = Vector3(-PI * 0.5 if i % 4 == 3 else 0.5, i * 1.3, 0.2)
			for w: String in ["WingL", "WingR"]:
				if i % 4 != 3:
					(b.get_node(w) as Node3D).rotation.z = (0.6 - 0.5 * (i % 3)) * (1.0 if w == "WingR" else -1.0)
	if a.has("breath"):
		var br := BreathFog.new()
		cam.add_child(br)
		br.set_process(false)
		br.color = Color(1, 1, 1, float(a.get("breath", "0.16")))
		br.preprocess = 1.1
		br.restart()
		br.emitting = true
	for i in (8):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(String(a.get("out", "/tmp/himmel.png")))
	OS.kill(OS.get_process_id())
