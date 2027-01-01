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
	if args.has("gear"):
		# Bärenfalle offen/zu, Wildkameras heil/verdreht/zerschlagen/Funk
		for i in 2:
			var bt := Structure.new()
			bt.type = "bear_trap"
			bt.preview = true
			bt._build_bear_trap()
			bt._set_jaws(i == 0, false)
			bt.position = Vector3(-0.95 + i * 1.05, 0, 0)
			bt.set_script(null)
			add_child(bt)
		for i in 4:
			var h := Node3D.new()
			add_child(h)
			h.position = Vector3(-0.5 + i * 0.35, -0.55, 0.5)
			TrailCamMount.build_camera(h, Vector3(0, 1.0, 0.06), i == 3)
			var hd := h.get_node("CamHead") as Node3D
			if i == 1: hd.rotation.y = 1.2
			if i == 2:
				hd.rotation = Vector3(0.5, 0, 0.45)
				(hd.get_node("Smashed") as Node3D).visible = true
		var c3 := Camera3D.new()
		c3.fov = 50
		add_child(c3)
		c3.position = Vector3(0, 1.0, 2.0)
		c3.look_at(Vector3(0, 0.1, 0))
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(String(args.get("out", "/tmp/gear.png")))
		get_tree().quit()
		return
	if args.has("scrap"):
		# Fundstellen (ScrapSpot) nebeneinander, z. B. --scrap=clothes_bag,tarp,jacket
		var kinds := String(args["scrap"]).split(",")
		for i in kinds.size():
			var sp := ScrapSpot.new()
			sp.kind = kinds[i]
			sp.spot_id = i + 1
			sp.position = Vector3((i - (kinds.size() - 1) * 0.5) * 2.2, 0, 0)
			add_child(sp)
		var c2 := Camera3D.new()
		add_child(c2)
		c2.position = Vector3(0, 2.2, 4.2)
		c2.look_at(Vector3(0, 0.4, 0))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(String(args.get("out", "/tmp/model.png")))
		get_tree().quit()
		return
	if args.has("changeling"):
		# Tarnung des Wechselbalgs neben dem Original, z. B. --changeling=office_chair: echt | feiner Fehler | deutlicher Fehler
		PlaceDetail.office_chair(self, Vector3(-1.4, 0, 0), 180.0)
		for i in 2:
			var ch := Node3D.new()
			ch.position = Vector3(i * 1.4, 0, 0)
			add_child(ch)
			ChangelingModel.build(ch, String(args["changeling"]), i == 0)
		var c5 := Camera3D.new()
		add_child(c5)
		c5.position = Vector3(1.6, 1.5, 3.2)
		c5.look_at(Vector3(0, 0.55, 0))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(String(args.get("out", "/tmp/model.png")))
		get_tree().quit()
		return
	if args.has("tent"):
		# Iglu-Zelt (TentModel): intakt links, zerrissen rechts; --tent=inside = Blick von innen zum Eingang
		var sz := Vector3(2.15, 1.3, 2.2)
		var a := TentModel.build(self, sz)
		a.position = Vector3(-1.6, 0, 0)
		var b := TentModel.build(self, sz, {"torn": true})
		b.position = Vector3(1.6, 0, 0)
		b.rotation_degrees.y = 180.0 if String(args["tent"]) == "back" else 0.0
		var cam := Camera3D.new()
		add_child(cam)
		match String(args["tent"]):
			"inside":
				b.visible = false
				cam.fov = 80.0
				cam.position = Vector3(-1.85, 0.45, -0.3)
				cam.look_at(Vector3(-1.6, 0.6, 1.2))
			"roof":
				b.visible = false
				cam.fov = 85.0
				cam.position = Vector3(-1.85, 0.4, -0.2)
				cam.look_at(Vector3(-1.4, 1.3, -0.6))
			"back":
				cam.position = Vector3(0, 2.3, -5.0)
				cam.look_at(Vector3(0, 0.5, 0))
			_:
				cam.position = Vector3(0.4, 2.0, 5.2)
				cam.look_at(Vector3(0, 0.55, 0))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(String(args.get("out", "/tmp/model.png")))
		get_tree().quit()
		return
	if args.has("bushes"):
		# Christians Büsche (14.12.) so, wie sie im Wald stehen: drei Formen, Instanzfarben, normaler Busch / Dickicht / Brombeere
		var cols := [Color(0.48, 0.62, 0.4), Color(0.38, 0.52, 0.32), Color(0.32, 0.4, 0.26)]
		var scs := [Vector3(1.25, 0.9, 1.2), Vector3(2.1, 1.6, 2.0), Vector3(3.0, 0.7, 2.6)]
		for v in 3:
			for k in 3:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = true
				mm.mesh = PropMeshes.bush(v, true) if args.has("far") else Forest.bush_mesh(300 + v * 7)
				mm.instance_count = 1
				mm.set_instance_transform(0, Transform3D(Basis.from_euler(Vector3(0, k * 1.1, 0)).scaled(scs[k]), Vector3(-4.0 + v * 4.0, 0, -k * 3.2)))
				mm.set_instance_color(0, cols[k])
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				add_child(mmi)
		var cam4 := Camera3D.new()
		add_child(cam4)
		cam4.position = Vector3(0, 3.2, 6.5)
		cam4.look_at(Vector3(0, 0.5, -3.0))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(String(args.get("out", "/tmp/model.png")))
		get_tree().quit()
		return
	if args.has("trees"):
		if args.has("snow"):
			RenderingServer.global_shader_parameter_set("snow", 0.9)
			SnowCover.update(0.9, 0.0)
		# Wurzeln lebender Bäume (TreeKit, nah) an einer echten Stelle im Tal
		var g0 := Terrain.height_at(30.0, -40.0)
		floor.position = Vector3(30.0, g0 - 0.02, -40.0)
		var parts := TreeKit.Parts.new()
		var kinds := ["spruce", "beech", "pine", "leaf"] if not args.has("bark") else ["spruce", "pine", "beech", "birch", "snag"]
		for i in kinds.size():
			var x := 26.0 + i * 3.2
			var t := TreeKit.make(x, -40.0, Terrain.height_at(x, -40.0), kinds[i], 0.9, i * 1.3, 11 + i)
			TreeKit.build(t, 2, parts, null)
		var tm := CylinderMesh.new()
		tm.top_radius = 0.55
		tm.bottom_radius = 1.0
		tm.height = 1.0
		for k: String in parts.twigs:
			({"bark": parts.trunks, "smooth": parts.smooth, "pine": parts.pine, "dead": parts.dead}[k] as Array).append_array(parts.twigs[k][0])
		for pair in [[parts.trunks, "bark"], [parts.smooth, "smooth"], [parts.pine, "pine"], [parts.birch, "birch"], [parts.dead, "dead"]]:
			var arr: Array = pair[0]
			var bm := TreeKit.bark_mat(String(pair[1]))
			if args.has("mm") and not arr.is_empty():
				# wie im Spiel: als Sammel-Netz (MultiMesh)
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = true
				mm.mesh = tm
				mm.instance_count = arr.size()
				for k in arr.size():
					mm.set_instance_transform(k, arr[k])
					mm.set_instance_color(k, Color(0.8, 0.78, 0.76))
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				if args.has("dbg"):
					bm = bm.duplicate()
					bm.set_shader_parameter("debug_mode", int(args.get("dbg", "1")))
				mmi.material_override = SnowCover.register(bm) if args.has("snow") else bm
				add_child(mmi)
				continue
			for k in arr.size():
				var mi := MeshInstance3D.new()
				mi.mesh = tm
				mi.transform = arr[k]
				mi.material_override = bm
				add_child(mi)
		var cam3 := Camera3D.new()
		add_child(cam3)
		cam3.position = Vector3(31.0, g0 + 2.2, -34.0) if not args.has("bark") else Vector3(32.4, g0 + 1.6, -35.5)
		cam3.look_at(Vector3(31.0, g0 + 0.3, -40.0) if not args.has("bark") else Vector3(32.4, g0 + 1.2, -40.0))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(String(args.get("out", "/tmp/model.png")))
		get_tree().quit()
		return
	if args.has("dead"):
		# Totholzstelle: umgestürzte tote Fichten und abgebrochene Stämme (Christian 17.12.)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		FallenTree.dead_tree(self, null, Vector3(-5, 0, 0), 15.0, 0.3, rng)
		FallenTree.dead_tree(self, null, Vector3(-1, 0, -4), 150.0, 0.22, rng)
		FallenTree.broken(self, null, Vector3(3, 0, 1), 0.0, 0.3)
		FallenTree.broken(self, null, Vector3(6, 0, -2), 120.0, 0.24)
		var cam4 := Camera3D.new()
		add_child(cam4)
		cam4.position = Vector3(1, 3.0, 9)
		cam4.look_at(Vector3(0, 0.6, -1))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(String(args.get("out", "/tmp/model.png")))
		get_tree().quit()
		return
	if args.has("fallen"):
		# umgestürzte Bäume (FallenTree) und ein Baumstumpf, von schräg vorn
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		var bark := BuildKit.tex_mat("bark", 1.0)
		var moss := BuildKit.tex_mat("moss", 0.6)
		FallenTree.lying(self, null, Vector3(-4, 0, 0), 20.0, 0.35, 6.0, bark, moss, rng)
		FallenTree.lying(self, null, Vector3(2, 0, -3), 160.0, 0.28, 4.5, bark, moss, rng)
		FallenTree.stump(self, Vector3(3, 0, 3), 0.0, 0.35, 0.7)
		rng.seed = 1
		while rng.randf() >= 0.5:
			pass
		rng.seed = 2
		FallenTree._lying_snag(self, null, Vector3(-3, 0, 4), -15.0, 0.3, rng)
		FallenTree.snag(self, null, Vector3(5, 0, -1), 0.0, 0.3)
		FallenTree.root_piece(self, Vector3(-1, 0, 2.5), 30.0, 2.0)
		for k in 3:
			FallenTree.deadwood(self, null, Vector3(-7 + k * 1.2, 0, 1 - k * 1.5), 70.0, 0.3, 5.0, k)
		var rmm := MeshInstance3D.new()
		rmm.mesh = PropMeshes.rock(0.8, 1)
		rmm.material_override = BuildKit.tex_mat("rock", 1.2)
		rmm.scale = Vector3(1.2, 0.8, 1.0)
		rmm.position = Vector3(6, 0.2, 3)
		add_child(rmm)
		var cam2 := Camera3D.new()
		add_child(cam2)
		cam2.position = Vector3(2, 3.5, 10)
		cam2.look_at(Vector3(0, 0.5, 0))
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(String(args.get("out", "/tmp/model.png")))
		get_tree().quit()
		return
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
