class_name HouseMood
extends Node3D
## Stimmung im Haus (Christian 23.12.2026: „Auch im Haus darf es etwas mehr Atmosphäre geben, vielleicht durch Licht“).
##   – Licht fällt sichtbar durch jedes Fenster: Sonnenbahn mit tanzendem Staub, an trüben Tagen ein weicher Schein, nachts Mondlicht
##   – Eisblumen wachsen an den Scheiben, Regentropfen laufen herunter
##   – Winterfliegen am sonnigen Fenster, selten huscht eine Maus an der Wand entlang
##   – Eiszapfen an der Traufe, sobald Schnee liegt; bei Sonne tropfen sie
## Nichts davon hat Schatten, Körper oder ein eigenes Licht – es kostet kaum etwas. Werte: data/world/live_world.json „house_…“.

static var current: HouseMood

var _wins: Array = []            ## {win, shaft, pane, dir, len}
var _dust: CPUParticles3D
var _flies: CPUParticles3D
var _ice: Array[Node3D] = []
var _drip: CPUParticles3D
var _slow: float = 0.0
var _mouse: Node3D
var _mouse_path: PackedVector3Array
var _mouse_at: float = 0.0
var _mouse_wait: float = 0.0
var _mouse_t: float = 60.0
var _rng := RandomNumberGenerator.new()
var _t: float = 0.0
## Nur für die Vorschau: Sonnenrichtung/-stärke von Hand
var force_sun := Vector3.ZERO


static func _sec(group: String) -> Dictionary:
	return LiveWorld.data().get(group, {})


func _ready() -> void:
	name = "HouseMood"
	current = self
	_rng.randomize()
	_collect.call_deferred()
	_build_ice()
	_dust = ParticlesKit.dust(Vector3(0.5, 0.5, 1.2), int(_sec("house_light").get("dust", 70)))
	_dust.name = "SunDust"
	_dust.lifetime = 9.0
	_dust.emitting = false
	_dust.local_coords = true
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var q := QuadMesh.new()
	q.size = Vector2(0.007, 0.007)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.9, 0.7, 0.75)
	m.vertex_color_use_as_albedo = true
	q.material = m
	_dust.mesh = q
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	_dust.color_ramp = ramp
	add_child(_dust)


func _exit_tree() -> void:
	if current == self:
		current = null


func _collect() -> void:
	var host := get_parent()
	if host == null:
		return
	for w in host.find_children("*", "CabinWindow", true, false):
		var win := w as CabinWindow
		var shaft := LightShafts.build(win, win.width * 0.86, win.height * 0.86)
		shaft.position = Vector3(0, win.height * 0.5, -win.wall_thickness * 0.5)
		var pane := MeshInstance3D.new()
		pane.name = "Pane"
		var qm := QuadMesh.new()
		qm.size = Vector2(win.width - 0.14, win.height - 0.14)
		pane.mesh = qm
		var pm := ShaderMaterial.new()
		pm.shader = load("res://shaders/pane.gdshader")
		pm.set_shader_parameter("frost_tex", load("res://assets/textures/gen/frost_pane.png"))
		pm.set_shader_parameter("aspect", win.width / win.height)
		pm.set_shader_parameter("seed", fmod(absf(win.global_position.x) * 0.37 + absf(win.global_position.z) * 0.61, 1.0))
		pm.set_shader_parameter("hand_tex", load("res://assets/textures/tracks/child_hand.png"))
		pane.material_override = pm
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pane.position = Vector3(0, win.height * 0.5, -0.012)
		pane.rotation.y = PI
		pane.visible = false
		win.add_child(pane)
		_wins.append({"win": win, "shaft": shaft, "pane": pane, "len": 2.0, "dir": Vector3.DOWN, "k": 0.0, "goal": 0.0, "sunny": false, "col": Color.WHITE})
	_slow = 0.0


func _player_pos() -> Vector3:
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	return pl.global_position if pl else global_position


func _process(delta: float) -> void:
	_t += delta
	_slow -= delta
	if _slow <= 0.0:
		_slow = 1.0
		_update_slow()
	for d: Dictionary in _wins:
		var k := move_toward(float(d["k"]), float(d["goal"]), delta * 0.12)
		if not is_equal_approx(k, float(d["k"])) or (k > 0.0 and _slow >= 1.0):
			d["k"] = k
			LightShafts.set_shaft(d["shaft"], d["dir"], float(d["len"]), d["col"], k)
	_update_mouse(delta)


## Einmal je Sekunde: Sonnenstand, Wetter, Frost.
func _update_slow() -> void:
	var c := _sec("house_light")
	var pp := _player_pos()
	var near := pp.distance_to(global_position) < 22.0
	var env := DayNightEnvironment.current
	var sun_dir := Vector3.ZERO
	var sun_k := 0.0
	var sun_col := Color(1.0, 0.9, 0.7)
	var moon_dir := Vector3.ZERO
	var moon_k := 0.0
	var day := 0.0
	if env:
		sun_dir = -env.sun.global_basis.z
		sun_k = env.sun.light_energy if env.sun.visible else 0.0
		sun_col = env.sun.light_color
		moon_dir = -env.moon.global_basis.z
		moon_k = env.moon.light_energy * env.moon_clear if env.moon.visible else 0.0
		day = smoothstep(-6.0, 10.0, DayNightEnvironment.sun_altitude_deg(TimeManager.hour))
	if force_sun != Vector3.ZERO:
		sun_dir = force_sun
		sun_k = 1.1
		day = 1.0
	var best: Dictionary = {}
	var best_d := 1e9
	var frost := clampf(WorldState.frost * 0.45 + (0.32 if WorldState.snow > 0.2 else 0.0) + (0.16 if TimeManager.is_night() else 0.0), 0.0, float(_sec("house_pane").get("frost_max", 0.7)))
	var rain := 0.0
	match WorldState.weather:
		"rain": rain = 0.65
		"storm": rain = 1.0
	for d: Dictionary in _wins:
		var win: CabinWindow = d["win"]
		var pane: MeshInstance3D = d["pane"]
		var whole := win.health > 0.0 and not win.covered
		var mist := HouseUse.current.fog_at(win.global_position) if HouseUse.current else 0.0
		d["mist"] = mist
		pane.visible = near and whole and (frost > 0.03 or rain > 0.0 or mist > 0.02)
		if pane.visible:
			var pm := pane.material_override as ShaderMaterial
			pm.set_shader_parameter("frost_amount", frost)
			pm.set_shader_parameter("rain_amount", rain)
			pm.set_shader_parameter("fog_amount", mist)
		var inward := -win.global_basis.z.normalized()
		var open := 0.0 if win.covered or not near else (0.25 if win.barricade > 0.0 else 1.0)
		var goal := 0.0
		d["sunny"] = false
		var want_dir := sun_dir
		var want_col := sun_col
		var into_sun := sun_dir.dot(inward)
		var into_moon := moon_dir.dot(inward)
		if sun_k > 0.05 and into_sun > 0.12:
			d["sunny"] = open > 0.0 and sun_k > 0.35
			goal = float(c.get("sun", 0.11)) * sun_k * smoothstep(0.12, 0.45, into_sun)
		elif moon_k > 0.03 and into_moon > 0.12 and day < 0.2:
			want_dir = moon_dir
			want_col = Color(0.6, 0.72, 1.0)
			goal = float(c.get("moon", 0.16)) * moon_k
		# Christian 24.12.: „Es kommt von mehreren Seiten. Müsste eigentlich nur von Sonnenseite kommen“ – das bläuliche Himmelslicht der
		# Schattenseite ist weg, an trüben Tagen gibt es gar keine Bahn. Auch von Sonne auf Mond wechselt eine Bahn nur, wenn sie aus ist.
		if goal > 0.0 and float(d["k"]) > 0.004 and want_dir.dot(d["dir"]) < 0.9:
			goal = 0.0
		elif goal > 0.0:
			d["dir"] = want_dir
			d["col"] = want_col
		d["goal"] = goal * open
		if float(d["goal"]) > 0.0:
			d["len"] = _reach(win, d["dir"], 6.0)
		var dist := win.global_position.distance_to(pp)
		if d["sunny"] and dist < best_d:
			best_d = dist
			best = d
	# Staub tanzt nur in der nächsten echten Sonnenbahn
	_dust.emitting = not best.is_empty() and best_d < 9.0
	if _dust.emitting:
		var win: CabinWindow = best["win"]
		var dir: Vector3 = best["dir"]
		var from := win.to_global(Vector3(0, win.height * 0.5, -win.wall_thickness * 0.5))
		_dust.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), from + dir * float(best["len"]) * 0.42)
		_dust.emission_box_extents = Vector3(win.width * 0.42, win.height * 0.42, float(best["len"]) * 0.42)
	_update_flies(best, best_d)
	_update_ice(near, sun_k)


## Wie weit reicht die Bahn, bis sie auf Boden oder Wand trifft?
func _reach(win: CabinWindow, dir: Vector3, most: float) -> float:
	if not is_inside_tree():
		return most
	var from := win.to_global(Vector3(0, win.height * 0.5, -win.wall_thickness * 0.5 - 0.25))
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * most)
	var pl := get_tree().get_first_node_in_group("player") as CollisionObject3D
	if pl:
		q.exclude = [pl.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return most if hit.is_empty() else maxf(from.distance_to(hit["position"]) + 0.3, 0.6)


# --- Winterfliegen am Fenster --------------------------------------------------------------------

func _update_flies(best: Dictionary, dist: float) -> void:
	if _flies == null and LiveDetails.current:
		_flies = LiveDetails.current._swarm("WindowFlies", int(_sec("house_life").get("flies", 4)), 0.22, 0.012, Color(0.05, 0.05, 0.05, 0.95))
	if _flies == null:
		return
	var on := not best.is_empty() and dist < 9.0 and TimeManager.hour > 10.0 and TimeManager.hour < 15.5 and WorldState.stage() < 4 and TimeManager.day % 2 == 0
	if on:
		var win: CabinWindow = best["win"]
		_flies.global_position = win.to_global(Vector3(win.width * 0.2, win.height * 0.62, -0.1))
	_flies.emitting = on


# --- Maus im Haus -------------------------------------------------------------------------------------

func spawn_mouse(forced: bool = false) -> bool:
	var paths: Array = _sec("house_life").get("mouse_paths", [])
	if paths.is_empty() or LiveDetails.current == null or _mouse != null:
		return false
	var raw: Array = paths[_rng.randi() % paths.size()]
	var pts := PackedVector3Array()
	for p: Array in raw:
		pts.append(Vector3(float(p[0]), Cabin.FLOOR_Y, float(p[1])))
	if _rng.randf() < 0.5:
		pts.reverse()
	if not forced and _player_pos().distance_to(pts[0]) < 1.8:
		return false
	_mouse_path = pts
	_mouse_at = 0.0
	_mouse_wait = 0.0
	_mouse = LiveDetails.current._build_mouse()
	add_child(_mouse)
	_mouse.global_position = pts[0]
	return true


func _update_mouse(delta: float) -> void:
	var c := _sec("house_life")
	_mouse_t -= delta
	if _mouse_t <= 0.0:
		var ev: Array = c.get("mouse_every_seconds", [70, 200])
		_mouse_t = _rng.randf_range(float(ev[0]), float(ev[1]))
		if float(ev[1]) > 0.0 and Cabin.is_inside(_player_pos()) and WorldState.stage() < 4 and not EventBus.sleeping:
			spawn_mouse()
	if _mouse == null:
		return
	var total := 0.0
	for i in _mouse_path.size() - 1:
		total += _mouse_path[i].distance_to(_mouse_path[i + 1])
	var scared := _mouse.global_position.distance_to(_player_pos()) < 1.6
	if _mouse_wait > 0.0 and not scared:
		_mouse_wait -= delta
		_mouse.rotation.x = sin(_t * 22.0) * 0.07
		return
	_mouse_at += delta * (2.6 if scared else 1.7)
	if _mouse_at >= total:
		_mouse.queue_free()
		_mouse = null
		return
	if not scared and _rng.randf() < delta * 1.1:
		_mouse_wait = _rng.randf_range(0.3, 1.6)
	var left := _mouse_at
	for i in _mouse_path.size() - 1:
		var seg := _mouse_path[i].distance_to(_mouse_path[i + 1])
		if left <= seg:
			var dir := (_mouse_path[i + 1] - _mouse_path[i]).normalized()
			_mouse.global_position = _mouse_path[i] + dir * left + Vector3(0, absf(sin(_t * 26.0)) * 0.01, 0)
			_mouse.rotation = Vector3(0, atan2(-dir.x, -dir.z), 0)
			return
		left -= seg


# --- Eiszapfen an der Traufe ------------------------------------------------------------------------------

func _build_ice() -> void:
	var run := Cabin.HALF_Z + 0.7
	var y := Cabin.WALL_TOP + Cabin.ROOF_RISE - run * Cabin.ROOF_RISE / Cabin.HALF_Z + 0.09
	var cone := CylinderMesh.new()
	cone.top_radius = 1.0
	cone.bottom_radius = 0.06
	cone.height = 1.0
	cone.radial_segments = 7
	cone.rings = 1
	var ice := StandardMaterial3D.new()
	ice.albedo_color = Color(0.80, 0.90, 0.97, 0.62)
	ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice.roughness = 0.08
	ice.metallic_specular = 0.8
	ice.rim_enabled = true
	ice.rim = 0.5
	var r := RandomNumberGenerator.new()
	r.seed = 2312
	# Christian 26.12.: Über der Gred hängt das Vordach unter der Traufe – dort wuchsen Zapfen aus der Unterseite. Sie hängen jetzt an der
	# Vorderkante des Vordachs („P“), die große Traufe bekommt nur neben dem Vordach welche.
	var edge := Cabin.porch_edge()
	for part: String in ["S", "N", "P"]:
		var side := -1.0 if part == "N" else 1.0
		var n := MultiMeshInstance3D.new()
		n.name = "Icicles_%s" % part
		var list: Array[Transform3D] = []
		var x := edge.position.x + 0.05 if part == "P" else -Cabin.HALF_X - 0.6
		while x < (edge.end.x - 0.3 if part == "P" else Cabin.HALF_X + 0.6):
			x += r.randf_range(0.04, 0.24) * (1.0 if r.randf() < 0.75 else 3.0)
			if side < 0.0 and x > -1.6 and x < 2.6:
				continue   # hier schließt das Büro an
			if part == "S" and x > edge.position.x - 0.1 and x < edge.end.x + 0.1:
				continue   # hier liegt das Vordach davor
			var l := r.randf_range(0.05, 0.16) if r.randf() < 0.65 else r.randf_range(0.18, 0.42)
			var rad := 0.008 + l * 0.045
			list.append(Transform3D(Basis().scaled(Vector3(rad, l, rad)), Vector3(x, -l * 0.5, r.randf_range(-0.015, 0.015))))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cone
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		n.multimesh = mm
		n.set_meta("xs", list.map(func(t: Transform3D) -> float: return t.origin.x))   # für Tests (ohne Bildschirm liefert das Netz keine Stellen)
		n.material_override = ice
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visibility_range_end = 60.0
		n.position = Vector3(0, edge.position.y, edge.position.z) if part == "P" else Vector3(0, y, side * (run + 0.02))
		n.visible = false
		add_child(n)
		_ice.append(n)
	_drip = CPUParticles3D.new()
	_drip.name = "EaveDrips"
	_drip.amount = 9
	_drip.lifetime = 0.75
	_drip.randomness = 1.0
	_drip.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_drip.emission_box_extents = Vector3(edge.size.x * 0.5, 0.02, 0.02)
	_drip.gravity = Vector3(0, -9.8, 0)
	_drip.initial_velocity_max = 0.0
	_drip.emitting = false
	var q := QuadMesh.new()
	q.size = Vector2(0.006, 0.03)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.85, 0.93, 1.0, 0.75)
	m.roughness = 0.1
	q.material = m
	_drip.mesh = q
	_drip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drip.position = Vector3(edge.get_center().x, edge.position.y - 0.2, edge.position.z)
	add_child(_drip)


func _update_ice(near: bool, sun_k: float) -> void:
	var from := float(_sec("house_ice").get("from_snow", 0.25))
	var grow := clampf((WorldState.snow - from) / 0.45, 0.0, 1.0)
	for n in _ice:
		n.visible = grow > 0.02
		n.scale = Vector3(1, 0.25 + 0.75 * grow, 1)
	_drip.emitting = near and grow > 0.02 and sun_k > 0.45 and TimeManager.hour > 10.0


## Für Tests.
func shafts_on() -> int:
	var c := 0
	for d: Dictionary in _wins:
		c += int(float(d["goal"]) > 0.0)
	return c


func windows() -> int:
	return _wins.size()


func icicles_on() -> bool:
	return not _ice.is_empty() and _ice[0].visible


func pane_on() -> bool:
	return _wins.any(func(d: Dictionary) -> bool: return (d["pane"] as Node3D).visible)


# --- Beschlag -------------------------------------------------------------------------------------------

## Scheiben, die gerade deutlich beschlagen sind (für die Kinderhand, Unease „pane_hand“): [{win, pane, mist, …}]
func misty(from: float = 0.4) -> Array:
	return _wins.filter(func(d: Dictionary) -> bool: return is_instance_valid(d["win"]) and (d["pane"] as Node3D).visible and float(d.get("mist", 0.0)) >= from)


## Eine Hand in den Beschlag drücken (Stärke 0 = wieder weg). uv = Mitte auf der Scheibe
static func press_hand(pane: MeshInstance3D, uv: Vector2, half: float, strength: float) -> void:
	if is_instance_valid(pane):
		(pane.material_override as ShaderMaterial).set_shader_parameter("hand", Vector4(uv.x, uv.y, half, strength))
