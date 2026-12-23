extends Node3D
## Schnelle Ansicht aller Ersatz-Texturen (Christian 23.12.): Tafeln je Material, davor Gras, Farn, Laub, Nadeln.
## godot --path . res://scenes/dev/look_preview.tscn -- --out=/tmp/look.png [--plants] [--style=retro]

func _ready() -> void:
	var out := "/tmp/look.png"
	var style := "klar"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.get_slice("=", 1)
		if a.begins_with("--style="): style = a.get_slice("=", 1)
	Look.set_style(style)
	Look.patch_shaders()
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.6, 0.65, 0.7)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	add_child(cam)
	if "--plants" in OS.get_cmdline_user_args():
		BuildKit.box(self, Vector3(40, 0.2, 40), Vector3(0, -0.1, 0), BuildKit.tex_mat("grass_ground", 1.0, Color(0.35, 0.29, 0.2)), false)
		var r := RandomNumberGenerator.new()
		r.seed = 3
		var quad := Forest._cross_quad_mesh()
		for i in 260:
			var kind: String = ["grass", "grass", "grass", "fern"][i % 4]
			var mi := MeshInstance3D.new()
			mi.mesh = quad
			mi.material_override = Forest.plant_mat(kind)
			mi.position = Vector3(r.randf_range(-7, 7), 0, r.randf_range(-9, 1.5))
			mi.rotation.y = r.randf() * TAU
			var s := r.randf_range(0.5, 0.9) if kind == "fern" else r.randf_range(0.35, 0.8)
			mi.scale = Vector3(s * 1.2, s, s * 1.2)
			add_child(mi)
		var cr := MeshInstance3D.new()
		cr.mesh = Forest._leaf_cluster_mesh()
		cr.material_override = Forest.plant_mat("bush_leaves")
		cr.position = Vector3(-2.6, 0.9, -3.5)
		add_child(cr)
		# echte Bäume aus dem Baukasten (Stämme + Nadeln/Laub als Sammel-Netze)
		var p := TreeKit.Parts.new()
		var kinds := ["spruce", "spruce", "spruce", "young_spruce", "beech", "spruce", "pine", "spruce", "spruce", "young_spruce", "birch", "spruce"]
		for i in kinds.size():
			var x := -11.0 + i * 2.1 + sin(i * 5.0)
			var z := -9.0 - fmod(i * 5.7, 9.0)
			var kh := 3.0 if String(kinds[i]).begins_with("young") else 13.0 + fmod(i * 3.7, 6.0)
			TreeKit.build({"x": x, "z": z, "g": 0.0, "h": kh, "r": 0.2, "yaw": i * 1.0, "seed": i + 5, "kind": kinds[i]}, 2, p, null)
		var trunk := CylinderMesh.new()
		trunk.top_radius = 0.5
		trunk.bottom_radius = 1.0
		trunk.height = 1.0
		var sets: Array = []
		for k: String in p.twigs:
			sets.append([TreeKit.root_mesh(), p.twigs[k][0], p.twigs[k][1], TreeKit.bark_mat(k)])
		for g: Array in sets + [[trunk, p.trunks, p.trunk_cols, TreeKit.bark_mat("bark")], [trunk, p.pine, p.pine_cols, TreeKit.bark_mat("pine")],
				[trunk, p.smooth, p.smooth_cols, TreeKit.bark_mat("smooth")], [trunk, p.birch, p.birch_cols, TreeKit.bark_mat("birch")],
				[Forest._fir_layer_mesh(11), p.cones, p.cone_cols, Forest.plant_mat("needles")], [Forest._leaf_cluster_mesh(), p.crowns, p.crown_cols, Forest.plant_mat("crowns")]]:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = g[0]
			mm.instance_count = (g[1] as Array).size()
			for k in mm.instance_count:
				mm.set_instance_transform(k, g[1][k])
				mm.set_instance_color(k, g[2][k])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = g[3]
			add_child(mmi)
		for i in 6:
			var b := LightShafts.build(self, 0.9, 0.9)
			b.custom_aabb = AABB(Vector3(-20, -20, -20), Vector3(40, 40, 40))
			b.position = Vector3(-8.0 + i * 2.7, 7.5, -8.0 - fmod(i * 3.1, 6.0))
			(b.material_override as ShaderMaterial).set_shader_parameter("near_fade", 2.6)
			(b.material_override as ShaderMaterial).set_shader_parameter("widen", 0.5)
			LightShafts.set_shaft(b, -sun.global_basis.z, 14.0, Color(1.0, 0.85, 0.62), 0.12)
		for i in 3:
			var crow := LiveMore.build_crow()
			crow.position = Vector3(-0.9 + i * 0.55, 0.0 if i < 2 else 1.7, 1.2)
			crow.rotation.y = 0.8 + i * 1.7
			add_child(crow)
			LiveMore.crow_fly(crow, i == 2, 0.4)
		FlameKit.flame(self, 0.72, 0.78, Vector3(1.6, 0.44, 0.6), 3.0)
		FlameKit.sparks(self, 0.16, 1.5, Vector3(1.6, 0.3, 0.6), 18)
		cam.position = Vector3(0, 1.55, 3.6)
		cam.look_at(Vector3(0, 2.4, -6.0))
		if "--roots" in OS.get_cmdline_user_args():   # Wurzeln und Aststummel aus der Nähe
			var t0: Vector3 = p.trunks[0].origin
			cam.position = Vector3(t0.x + 1.6, 1.7, t0.z + 2.4)
			cam.look_at(Vector3(t0.x, 0.9, t0.z))
	else:
		var list := [["planks_h", 0.7], ["planks_v", 0.7], ["planks_h", 1.2], ["planks_v", 1.2], ["floor", 1.4], ["logs", 0.6], ["bark", 0.8], ["stone", 0.4],
			["stone", 0.8], ["stone_dark", 0.9], ["concrete", 0.5], ["shingles", 1.3], ["fabric", 0.4], ["fabric_red", 0.4], ["cardboard", 0.3], ["blanket", 0.5],
			["rug", 1.2], ["metal", 0.4], ["grass_ground", 0.6], ["moss", 0.5], ["alien_skin", 0.8], ["rock", 1.0]]
		for i in list.size():
			var p := Vector3((i % 8) * 1.7 - 5.95, 4.2 - (i / 8) * 1.75, 0)
			BuildKit.box(self, Vector3(1.55, 1.4, 0.4), p, BuildKit.tex_mat(String(list[i][0]), float(list[i][1]), Color(1.45, 1.2, 0.85) if list[i][0] == "cardboard" else Color.WHITE), false)
			var l := Label3D.new()
			l.text = "%s %.1f" % [list[i][0], list[i][1]]
			l.pixel_size = 0.005
			l.outline_size = 8
			l.position = p + Vector3(0, -0.6, 0.23)
			add_child(l)
		BuildKit.cylinder(self, 0.6, 0.3, Vector3(4.6, 0.7, 0), BuildKit.log_end_mat(1.36), false, Vector3(90, 0, 0), -1.0, 20)
		cam.position = Vector3(0, 2.4, 7.4)
		cam.look_at(Vector3(0, 2.4, 0))
	cam.fov = 62.0
	cam.current = true
	for i in 40 if "--plants" in OS.get_cmdline_user_args() else 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
