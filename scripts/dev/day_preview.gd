extends Node3D
## Schnelle Ansicht der Tagbegegnungen: Wesen halb hinter dem Stamm, Kreatur kauernd, frischer Kadaver.
## godot --path . res://scenes/dev/day_preview.tscn -- --out=/tmp/tag.png

func _ready() -> void:
	var out := "/tmp/tag.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.get_slice("=", 1)
	Look.set_style("klar")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.6, 0.65, 0.7)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_energy = 0.7
	e.fog_enabled = true
	e.fog_light_color = Color(0.6, 0.65, 0.7)
	e.fog_density = 0.012
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 40, 0)
	sun.shadow_enabled = true
	add_child(sun)
	BuildKit.box(self, Vector3(120, 0.2, 120), Vector3(0, -0.1, 0), BuildKit.color_mat(Color(0.82, 0.84, 0.87), 1.0), false)
	for i in 16:
		BuildKit.cylinder(self, 0.25, 10.0, Vector3(-18.0 + i * 2.6 + sin(i * 7.0), 5.0, -12.0 - fmod(i * 5.3, 14.0)), BuildKit.color_mat(Color(0.22, 0.18, 0.15), 1.0), false)
	BuildKit.cylinder(self, 0.28, 10.0, Vector3(0, 5.0, -6.0), BuildKit.color_mat(Color(0.22, 0.18, 0.15), 1.0), false)
	var conf := DayEncounters.data()
	var a := DayFigure.new()
	a.what = "mauler"
	a.mode = "behind_tree"
	a.conf = conf
	add_child(a)
	a.position = Vector3(0.5, 0, -6.75)
	a.rotation.y = PI
	var b := DayFigure.new()
	b.what = "creature"
	b.mode = "at_stream"
	b.conf = conf
	add_child(b)
	b.position = Vector3(-4.0, 0, -4.0)
	b.rotation.y = PI * 0.8
	var c := DayEncounters.build_carcass()
	if c:
		add_child(c)
		c.position = Vector3(3.2, 0, -2.5)
		c.rotation.y = 0.6
	var cam := Camera3D.new()
	cam.fov = 62.0
	add_child(cam)
	cam.global_position = Vector3(0.3, 1.65, 4.0)
	cam.look_at(Vector3(0.0, 1.0, -6.0))
	cam.current = true
	for i in 50:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
