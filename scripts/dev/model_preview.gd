extends Node3D
## Schnelle Vorschau einer Modelldatei (Sekunden): vier Ansichten nebeneinander, Maße in der Konsole.
## godot --path . --rendering-driver vulkan res://scenes/dev/model_preview.tscn -- --model=res://… --out=BILD.png [--yaw=0]

func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var path := String(args.get("model", ""))
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.66, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.55, 0.58)
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	floor.mesh = pm
	add_child(floor)
	var shots := 4
	var span := 0.0
	var models: Array[Node3D] = []
	for i in shots:
		var m := (load(path) as PackedScene).instantiate() as Node3D
		add_child(m)
		models.append(m)
	await get_tree().process_frame
	var ab := _aabb(models[0])
	print("MASSE ", ab.size, " UNTEN ", ab.position.y)
	span = maxf(ab.size.x, ab.size.z) * 1.25
	for i in shots:
		models[i].rotation_degrees.y = float(args.get("yaw", "0")) + i * 90.0
		models[i].position = Vector3((i - 1.5) * span, -ab.position.y, 0)
	var cam := Camera3D.new()
	add_child(cam)
	var c := Vector3(0, ab.size.y * 0.5, 0)
	cam.position = c + Vector3(0, ab.size.y * 0.9, span * 2.6)
	cam.look_at(c)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(String(args.get("out", "/tmp/model.png")))
	get_tree().quit()


func _aabb(n: Node3D) -> AABB:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).get_aabb()
		var t := (mi as MeshInstance3D).global_transform
		for k in 8:
			var p := t * b.get_endpoint(k)
			lo = lo.min(p)
			hi = hi.max(p)
	return AABB(lo, hi - lo)
