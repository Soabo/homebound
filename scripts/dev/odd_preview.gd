extends Node3D
## Schnelle Ansicht der vielen „Zweifel“-Dinge aus UneaseMore, je fünf nebeneinander.
## godot --path . res://scenes/dev/odd_preview.tscn -- --out=/tmp/odd --kinds=forest_chair,stone_tower,…   (ohne --kinds: alle für draußen)

class PreviewUnease extends Unease:
	var root: Node3D
	var next_spot := Vector3.ZERO
	var eye := Vector3.ZERO
	var flat_y := 0.0
	func _ready() -> void:
		_rng.randomize()
	func _process(_d: float) -> void:
		pass
	func spot_outside(_a: float, _b: float, _s: float = 1.1, _u: bool = false) -> Vector3:
		return next_spot
	func _place(n: Node3D, p: Vector3, _far: bool) -> void:
		root.add_child(n)
		# die Vorschau hat einen ebenen Boden: Geländehöhe abziehen
		n.global_position = Vector3(p.x, flat_y + (p.y - Terrain.height_at(p.x, p.z)), p.z)
		Unease.ghostify(n)
	func sees(_p: Vector3, _m: float = 110.0) -> bool:
		return false
	func _scene() -> Node:
		return root
	func player_pos() -> Vector3:
		return eye
	func view_dir() -> Vector3:
		return Vector3(0, 0, -1)
	func _fade_in(_n: Node3D, _s: float) -> void:
		pass


func _ready() -> void:
	var out := "/tmp/odd"
	var kinds: Array = ["forest_chair", "forest_table", "upside_tree", "stone_tower", "stone_ring", "hanging_coats", "hanging_stones",
		"stick_signs", "bike_in_tree", "ground_shadow", "scarecrows", "crt_forest", "door_row", "stairs_nowhere", "lantern_row",
		"antler_ring", "candle_ring", "many_teddies", "log_arrow", "deer_line", "bench_coat", "music_box_stump"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.get_slice("=", 1)
		if a.begins_with("--kinds="): kinds = Array(a.get_slice("=", 1).split(","))
	Look.set_style("klar")
	TimeManager.hour = 12.0
	WorldState.snow = 0.6
	# flache Stelle unter Bäumen suchen
	var base := Vector3.INF
	for i in 4000:
		var c := Vector3(-100.0 + float(i % 80) * 2.5, 0, 30.0 + float(i / 80) * 2.5)
		var h := Terrain.height_at(c.x, c.z)
		var ok := true
		for dx: float in [-14.0, -7.0, 0.0, 7.0, 14.0]:
			if Stealth.canopy(Vector3(c.x + dx, h, c.z)) < 0.35 or absf(Terrain.height_at(c.x + dx, c.z) - h) > 0.35 or absf(Terrain.height_at(c.x + dx, c.z + 6.0) - h) > 0.5:
				ok = false
		if ok:
			base = Vector3(c.x, h, c.z)
			break
	if base == Vector3.INF:
		base = Vector3(0, Terrain.height_at(0, 60.0), 60.0)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.6, 0.65, 0.7)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_energy = 0.7
	e.fog_enabled = true
	e.fog_light_color = Color(0.6, 0.65, 0.7)
	e.fog_density = 0.01
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	BuildKit.box(self, Vector3(160, 0.2, 160), base + Vector3(0, -0.12, 0), BuildKit.color_mat(Color(0.82, 0.84, 0.87), 1.0), false)
	for i in 14:
		BuildKit.cylinder(self, 0.25, 10.0, base + Vector3(-26.0 + i * 4.0 + sin(i * 7.0), 5.0, -9.0 - fmod(i * 5.3, 9.0)), BuildKit.color_mat(Color(0.22, 0.18, 0.15), 1.0), false)
	var u := PreviewUnease.new()
	u.root = self
	u.flat_y = base.y
	u.eye = base + Vector3(0, 0, 9.0)
	add_child(u)
	var cam := Camera3D.new()
	cam.fov = 66.0
	add_child(cam)
	cam.global_position = base + Vector3(0, 2.6, 10.5)
	cam.look_at(base + Vector3(0, 1.6, -1.0))
	cam.current = true
	var shot := 0
	var i := 0
	while i < kinds.size():
		var made: Array = []
		var names := ""
		for k in 5:
			if i >= kinds.size():
				break
			var kind := String(kinds[i])
			i += 1
			var x := (float(k) - 2.0) * 6.2
			u.next_spot = Vector3(base.x + x, Terrain.height_at(base.x + x, base.z), base.z)
			var t := UneaseMore.make(u, kind)
			names += kind + ("" if t.is_empty() else "✓") + " "
			if not t.is_empty() and t.get("node") != null:
				made.append(t["node"])
				var nn := t["node"] as Node3D
				print("  ", kind, " soll ", u.next_spot - base, " ist ", nn.global_position - base, " Maß ", nn.scale, " Eltern ", nn.get_parent().name)
		print("Bild %d: %s" % [shot, names])
		for f in 30:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, shot])
		shot += 1
		for n: Node in made:
			if is_instance_valid(n):
				n.queue_free()
		await get_tree().process_frame
	get_tree().quit()
