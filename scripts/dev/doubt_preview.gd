extends Node3D
## Schnelle Ansicht der „Zweifel“-Dinge: Gestalt, Tür im Wald, Teddy auf dem Stumpf, schwebender Stein.
## godot --path . res://scenes/dev/doubt_preview.tscn -- --out=/tmp/zweifel.png

func _ready() -> void:
	var out := "/tmp/zweifel.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.get_slice("=", 1)
	Look.set_style("klar")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.68, 0.74)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.85, 0.82)
	e.ambient_light_energy = 0.7
	e.fog_enabled = true
	e.fog_light_color = Color(0.62, 0.68, 0.74)
	e.fog_density = 0.012
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 40, 0)
	sun.shadow_enabled = true
	add_child(sun)
	BuildKit.box(self, Vector3(80, 0.2, 80), Vector3(0, -0.1, 0), BuildKit.color_mat(Color(0.3, 0.36, 0.24), 1.0), false)
	for i in 14:
		BuildKit.cylinder(self, 0.22, 9.0, Vector3(-14.0 + i * 2.3 + sin(i * 7.0), 4.5, -12.0 - fmod(i * 5.3, 9.0)), BuildKit.color_mat(Color(0.25, 0.2, 0.16), 1.0), false)
	var fig := Unease.figure()
	fig.position = Vector3(-4.2, 0, -9.0)
	add_child(fig)
	var fig2 := Unease.figure()
	fig2.position = Vector3(-1.6, 0, -2.5)
	add_child(fig2)
	var door := Unease.build_forest_door()
	door.position = Vector3(1.2, 0, -5.0)
	add_child(door)
	var teddy := Unease.build_teddy()
	if teddy:
		teddy.position = Vector3(3.4, 0, -2.2)
		add_child(teddy)
	var wolp := UneaseMore.build_wolpertinger()
	wolp.position = Vector3(-0.2, 0, -1.6)
	wolp.rotation.y = 0.4
	add_child(wolp)
	var rock := MeshInstance3D.new()
	rock.mesh = PropMeshes.rock(0.8, 0)
	rock.material_override = PlaceKit.mat("stone")
	rock.scale = Vector3(0.7, 0.55, 0.7)
	rock.position = Vector3(5.6, 1.4, -5.5)
	add_child(rock)
	var cam := Camera3D.new()
	cam.fov = 62.0
	add_child(cam)
	cam.global_position = Vector3(1.0, 1.65, 3.2)
	cam.look_at(Vector3(1.0, 1.1, -5.0))
	cam.current = true
	for i in 8:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
