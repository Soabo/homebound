extends Node3D
## Schnelle Ansicht des kleinen Lebens (LiveDetails): Maus, kleiner Vogel, Mückenschwarm, Nebelbank, Rauchfahne im Wind.
## godot --path . res://scenes/dev/live_preview.tscn -- --out=/tmp/leben.png

func _ready() -> void:
	var out := "/tmp/leben.png"
	var dusk := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.get_slice("=", 1)
		if a == "--dusk": dusk = true
	Look.set_style("klar")
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.5, 0.56, 0.63)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_energy = 0.6
	e.fog_enabled = true
	e.fog_light_color = Color(0.5, 0.56, 0.63)
	e.fog_density = 0.008
	if dusk:
		e.background_color = Color(0.12, 0.15, 0.2)
		e.fog_light_color = Color(0.12, 0.15, 0.2)
		e.ambient_light_energy = 0.25
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-28, 40, 0)
	sun.shadow_enabled = true
	sun.light_energy = 0.25 if dusk else 1.0
	add_child(sun)
	BuildKit.box(self, Vector3(120, 0.2, 120), Vector3(0, -0.1, 0), BuildKit.color_mat(Color(0.2, 0.24, 0.18) if dusk else Color(0.82, 0.84, 0.87), 1.0), false)
	for i in 18:
		BuildKit.cylinder(self, 0.22, 9.0, Vector3(-20.0 + i * 2.3 + sin(i * 7.0), 4.5, -14.0 - fmod(i * 5.3, 16.0)), BuildKit.color_mat(Color(0.22, 0.18, 0.15), 1.0), false)
	BuildKit.box(self, Vector3(1.0, 3.0, 1.0), Vector3(9.0, 1.5, -9.0), BuildKit.color_mat(Color(0.5, 0.48, 0.45), 1.0), false)
	var d := LiveDetails.new()
	add_child(d)
	d.set_process(false)
	# Mäuse: eine nah, eine in üblicher Entfernung
	var m1 := d._build_mouse()
	add_child(m1)
	m1.position = Vector3(-0.5, 0, -0.2)
	m1.rotation.y = 1.2
	var m2 := d._build_mouse()
	add_child(m2)
	m2.position = Vector3(1.6, 0, -3.0)
	m2.rotation.y = -1.3
	# kleine Vögel
	for i in 2:
		var b := d._build_bird()
		add_child(b)
		b.position = Vector3(-2.2 + i * 0.9, 2.3 + i * 0.3, -4.0 - i)
		b.rotation.y = 1.2
		(b.get_node("WingL") as Node3D).rotation.z = -0.7 + i
		(b.get_node("WingR") as Node3D).rotation.z = 0.7 - i
	d._gnats.global_position = Vector3(0.9, 1.5, -1.6)
	d._gnats.emitting = true
	var bank: CPUParticles3D = d._banks[0]["node"]
	bank.global_position = Vector3(-6.0, 1.1, -24.0)
	bank.color = Color(1, 1, 1, 1)
	bank.emitting = true
	var smoke := ParticlesKit.plume()
	smoke.preprocess = 12.0
	smoke.gravity = Vector3(-0.9, 0.07, 0.2)
	smoke.position = Vector3(9.0, 3.1, -9.0)
	add_child(smoke)
	var cam := Camera3D.new()
	cam.fov = 62.0
	add_child(cam)
	cam.global_position = Vector3(0.6, 1.65, 3.4)
	cam.look_at(Vector3(0.4, 1.2, -5.0))
	cam.current = true
	for i in 40:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()
