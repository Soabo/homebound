extends Node3D
## Bildchen für einen Gegenstand (256 × 256, durchsichtiger Hintergrund):
## godot --path . --rendering-driver vulkan res://scenes/dev/icon_shot.tscn -- --kind=bee_hive --out=assets/icons/items/bee_hive.png

func _ready() -> void:
	var out := "/tmp/icon.png"
	var kind := "bee_hive"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.get_slice("=", 1)
		if a.begins_with("--kind="): kind = a.get_slice("=", 1)
	Look.set_style("klar")
	Look.patch_shaders()
	var vp := SubViewport.new()
	vp.size = Vector2i(512, 512)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0, 0, 0, 0)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.8, 0.82, 0.85)
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 40, 0)
	sun.light_energy = 1.3
	vp.add_child(sun)
	var n := Node3D.new()
	vp.add_child(n)
	match kind:
		"bee_hive":
			PlacesNear._magazine_hive(n, PlaceBenefits.HIVE_COLOR, false, 3)
			# zwei Gurte um den Kasten
			for x: float in [-0.13, 0.13]:
				BuildKit.box(n, Vector3(0.05, 0.96, 0.505), Vector3(x, 0.96, 0), BuildKit.color_mat(Color(0.35, 0.22, 0.12), 0.9), false)
		"fish_raw", "fish_cooked":
			HandItems._fish(n, kind == "fish_cooked")
			n.scale = Vector3.ONE * 8.0
			n.rotation_degrees = Vector3(12, 60, 52)
			n.position = Vector3(0.62, 0.35, 0)
	var cam := Camera3D.new()
	cam.fov = 24.0
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(1.9, 1.75, 3.0), Vector3(0, 0.86, 0))
	for i in 20:
		await get_tree().process_frame
	var img := vp.get_texture().get_image()
	img.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	img.save_png(out)
	get_tree().quit()
