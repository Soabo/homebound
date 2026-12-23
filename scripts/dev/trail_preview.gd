extends Node3D
## Schnelle Ansicht der Wildkamera-Bilder: ein Stück Wald am hellen Tag, zehn Motive, so wie sie die Ansicht zeigt.
## godot --path . res://scenes/dev/trail_preview.tscn -- --out=/tmp/wild.png [--kinds=deer,wendt,unknown]

func _ready() -> void:
	var out := "/tmp/wild.png"
	var kinds := "deer,wendt,unknown,scurrier,creature_near,company,figure,lens,stefanie,mauler,self,seeker"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.get_slice("=", 1)
		if a.begins_with("--kinds="): kinds = a.get_slice("=", 1)
	Look.set_style("klar")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.6, 0.7, 0.8)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.72, 0.75)
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 60, 0)
	sun.shadow_enabled = true
	add_child(sun)
	BuildKit.box(self, Vector3(80, 0.4, 80), Vector3(0, -0.2, 0), BuildKit.tex_mat("snow", 3.0) if false else BuildKit.color_mat(Color(0.78, 0.8, 0.82), 1.0), true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var bark := BuildKit.color_mat(Color(0.3, 0.24, 0.2), 1.0)
	for i in 60:
		var p := Vector3(rng.randf_range(-22, 22), 0, rng.randf_range(3, 34))
		if absf(p.x) < 1.6 and p.z < 12.0:
			continue
		BuildKit.cylinder(self, rng.randf_range(0.12, 0.26), 9.0, p + Vector3(0, 4.5, 0), bark, false, Vector3.ZERO, -1.0, 8)
	var tc := TrailCams.new()
	tc.auto = false
	add_child(tc)
	await get_tree().process_frame
	await get_tree().physics_frame
	var xf := Transform3D(Basis(), Vector3(0, 1.1, 0))
	var layer := CanvasLayer.new()
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var grid := GridContainer.new()
	grid.columns = 4
	layer.add_child(grid)
	var list := kinds.split(",")
	for i in list.size():
		var k := list[i]
		var shot := {"kind": k, "dist": 7.0, "side": [-0.2, 0.1, 0.25][i % 3], "heading": "cross"}
		match k:
			"wendt": shot.merge({"dist": 4.2, "side": 0.1, "heading": "toward"}, true)
			"unknown": shot.merge({"dist": 8.0, "side": 0.5}, true)
			"creature_near": shot.merge({"kind": "creature", "dist": 1.6, "side": 0.05, "heading": "toward"}, true)
			"figure": shot.merge({"dist": 11.0, "heading": "toward"}, true)
			"self": shot.merge({"dist": 6.0, "heading": "away"}, true)
			"wolpertinger": shot.merge({"dist": 3.4, "side": 0.1, "heading": "toward"}, true)
			"scurrier": shot.merge({"dist": 5.0}, true)
			"stefanie": shot.merge({"dist": 5.5, "side": -0.05}, true)
		var img := await tc.render(xf, shot)
		var tr := TextureRect.new()
		tr.custom_minimum_size = Vector2(400, 300)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.texture = ImageTexture.create_from_image(img) if img else null
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/trail_ir.gdshader") as Shader
		m.set_shader_parameter("seed", float(i))
		tr.material = m
		grid.add_child(tr)
		var lb := Label.new()
		lb.text = k
		lb.position = Vector2(6, 2)
		tr.add_child(lb)
	for f in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
