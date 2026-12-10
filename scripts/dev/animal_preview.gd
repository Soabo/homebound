extends Node3D
## Schnelle Vorschau der Tiere (Christians Modelle mit eingerechneten Knochen), seitlich, mitten im Lauf.
## godot --path . --rendering-driver vulkan res://scenes/dev/animal_preview.tscn -- --out=BILD.png [--t=0.3] [--pose=walk|idle|stare|flee]

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.66, 0.7)
	env.environment.ambient_light_color = Color(0.7, 0.7, 0.72)
	env.environment.ambient_light_energy = 0.6
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor := BuildKit.box(self, Vector3(30, 0.1, 10), Vector3(0, -0.05, 0), BuildKit.color_mat(Color(0.75, 0.75, 0.75)), false)
	var kinds := String(args.get("kinds", "deer,wolf,fox,lynx,hare,hedgehog")).split(",")
	var pose := String(args.get("pose", "walk"))
	var t := float(args.get("t", "0.3"))
	var x := -float(kinds.size() - 1) * 1.1
	var animals: Array = []
	for k in kinds:
		var a := Animal.new()
		a.kind = k
		a.cfg = WildlifeConfig.new()
		a.position = Vector3(x, 0, 0)
		add_child(a)
		a.rotation_degrees.y = 90.0   # Kopf nach -x → nach links im Bild
		animals.append(a)
		x += 2.2
	await get_tree().process_frame
	var dt := 1.0 / 30.0
	for a: Animal in animals:
		a.set_process(false)
		a._state = "flee" if pose == "flee" else "move"
		a._speed = 1.2
		var steps := int(t / dt)
		for i in maxi(steps, 1):
			a._t += dt
			if pose in ["walk", "flee"]:
				a._gait(dt)
			else:
				a._idle_pose(dt)
			if a.rig:
				a.rig.sync(dt, pose in ["walk", "flee"])
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 1.2, 9.5)
	cam.look_at(Vector3(0, 0.45, 0))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(String(args.get("out", "/tmp/animals.png")))
	get_tree().quit()
