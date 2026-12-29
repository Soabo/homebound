class_name SinkBasin
extends Node3D
## Waschbecken mit echter Vertiefung (Christian 29.12.2026: „aktuell nur ein Brett, sollte eine Vertiefung sein … auch sehen, wenn da
## Wasser läuft“). Ursprung = Mitte des Beckenrands (Oberkante), Vorderseite +z, Hahn hinten. `run()` lässt das Wasser eine Weile
## laufen (Strahl, Spritzer, Wasser sammelt sich und läuft ab), `hold(true)` dauerhaft (nächtliches Vorkommnis). Sonst tropft es.

var size := Vector2(0.6, 0.44)      ## Breite, Tiefe
var depth := 0.17
var skirt := 0.012                  ## so weit reicht der Rand außen herunter
var spout := Vector3(0, 0.23, -0.05)   ## Auslauf
var chrome := false                 ## Bad: kleiner verchromter Hahn, sonst Schwanenhals aus Messing
var drips := true

var _left := 0.0
var _held := false
var _flow := 0.0
var _level := 0.0                   ## 0..1 gefüllt
var _stream: MeshInstance3D
var _pool: MeshInstance3D
var _splash: CPUParticles3D
var _mist: CPUParticles3D
var _knob: Node3D
var _drop: MeshInstance3D
var _drop_t := -1.0
var _wait := 2.0
var _wm: ShaderMaterial
var _pm: ShaderMaterial


func _ready() -> void:
	add_to_group("sink_basin")
	_build_bowl()
	_build_tap()
	_build_water()
	set_process(true)


static func _ring(hw: float, hd: float, r: float, y: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	r = minf(r, minf(hw, hd))
	for c in 4:
		var cx := (hw - r) * (1.0 if c == 0 or c == 3 else -1.0)
		var cz := (hd - r) * (1.0 if c < 2 else -1.0)
		for k in 7:
			var a := (c + k / 6.0) * PI * 0.5
			out.append(Vector3(cx + cos(a) * r, y, cz + sin(a) * r))
	return out


func _build_bowl() -> void:
	var w := size.x * 0.5
	var d := size.y * 0.5
	var rings := [
		_ring(w, d, 0.035, -skirt), _ring(w, d, 0.035, 0.004), _ring(w - 0.003, d - 0.003, 0.034, 0.009), _ring(w - 0.008, d - 0.008, 0.032, 0.011),
		_ring(w - 0.024, d - 0.024, 0.05, 0.011), _ring(w - 0.03, d - 0.03, 0.055, 0.008), _ring(w - 0.034, d - 0.034, 0.06, -0.002),
		_ring(w - 0.044, d - 0.042, 0.065, -depth * 0.55), _ring(w - 0.05, d - 0.048, 0.07, -depth + 0.035), _ring(w - 0.06, d - 0.058, 0.075, -depth + 0.013),
		_ring(w - 0.078, d - 0.076, 0.08, -depth + 0.002), _ring(w - 0.11, d - 0.105, 0.08, -depth), _ring(0.026, 0.026, 0.026, -depth - 0.006)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := (rings[0] as PackedVector3Array).size()
	for r: PackedVector3Array in rings:
		for p in r:
			st.set_color(Color.WHITE * lerpf(1.0, 0.62, smoothstep(0.0, depth, -p.y) if r[0].y > -depth * 1.2 and rings.find(r) > 5 else 0.0))   # unten dunkler: man sieht die Tiefe
			st.add_vertex(p)
	for i in rings.size() - 1:
		for k in n:
			var a := i * n + k
			var b := i * n + (k + 1) % n
			for j: int in [a, a + n, b, b, a + n, b + n]:
				st.add_index(j)
	st.generate_normals()
	var bowl := MeshInstance3D.new()
	bowl.name = "Bowl"
	bowl.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.6, 0.59, 0.55)
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.16
	m.metallic_specular = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	bowl.material_override = m
	add_child(bowl)
	# Abfluss mit Sieb
	var steel := BuildKit.color_mat(Color(0.62, 0.63, 0.63), 0.25, 0.85)
	var hole := BuildKit.color_mat(Color(0.02, 0.02, 0.02), 0.9)
	BuildKit.cylinder(self, 0.03, 0.004, Vector3(0, -depth - 0.002, 0), steel, false, Vector3.ZERO, 0.027, 20).name = "Drain"
	for i in 7:
		var a := TAU * i / 6.0
		var q := Vector3.ZERO if i == 6 else Vector3(cos(a), 0, sin(a)) * 0.015
		BuildKit.cylinder(self, 0.0036, 0.001, q + Vector3(0, -depth + 0.0008, 0), hole, false, Vector3.ZERO, -1.0, 8).name = "DrainHole%d" % i


func _pipe(points: Array, r: float, mat: Material) -> void:
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var c := BuildKit.cylinder(self, r, a.distance_to(b) + 0.002, (a + b) * 0.5, mat, false, Vector3.ZERO, -1.0, 12)
		var up := (b - a).normalized()
		c.quaternion = Quaternion(Vector3.UP, up)
		c.name = "Pipe%d" % get_child_count()
		BuildKit.sphere(self, r, b, mat, Vector3.ONE, 10).name = "Joint%d" % get_child_count()


func _build_tap() -> void:
	var mat := BuildKit.color_mat(Color(0.8, 0.81, 0.82), 0.14, 0.95) if chrome else BuildKit.color_mat(Color(0.62, 0.47, 0.24), 0.28, 0.85)
	var back := -size.y * 0.5 - (0.0 if chrome else 0.035)
	if chrome:
		back = -size.y * 0.5 + 0.02
	var foot := Vector3(0, 0.01 if chrome else -0.005, back)
	BuildKit.cylinder(self, 0.024, 0.014, foot + Vector3(0, 0.007, 0), mat, false, Vector3.ZERO, 0.02, 18).name = "TapFoot"
	# Schwanenhals: senkrecht hoch, im Bogen nach vorn, Auslauf nach unten
	var pts: Array = [foot, Vector3(0, spout.y - 0.005, back)]
	var rad := (spout.z - back) * 0.5
	for i in range(1, 10):
		var a := PI - PI * i / 9.0
		pts.append(Vector3(0, spout.y - 0.005 + sin(a) * rad * (0.55 if chrome else 0.95), (back + spout.z) * 0.5 + cos(a) * rad))
	pts.append(spout)
	_pipe(pts, 0.011 if chrome else 0.0125, mat)
	BuildKit.cylinder(self, 0.0145, 0.016, spout + Vector3(0, 0.004, 0), mat, false, Vector3.ZERO, -1.0, 14).name = "Spout"
	# Kreuzgriff
	_knob = Node3D.new()
	_knob.name = "Knob"
	_knob.position = Vector3(0.055 if chrome else 0.085, 0.045, back)
	add_child(_knob)
	BuildKit.cylinder(self, 0.013, 0.045, _knob.position - Vector3(0, 0.022, 0), mat, false, Vector3.ZERO, 0.011, 12).name = "KnobFoot"
	for r: float in [0.0, 90.0]:
		BuildKit.cylinder(_knob, 0.0052, 0.05, Vector3(0, 0.008, 0), mat, false, Vector3(0, r, 90), -1.0, 8)
	BuildKit.sphere(_knob, 0.01, Vector3(0, 0.012, 0), BuildKit.color_mat(Color(0.88, 0.87, 0.82), 0.2), Vector3(1, 0.6, 1), 10)


func _build_water() -> void:
	_wm = ShaderMaterial.new()
	_wm.shader = load("res://shaders/tap_water.gdshader")
	_stream = MeshInstance3D.new()
	_stream.name = "Stream"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0075
	cm.bottom_radius = 0.0062
	cm.height = 1.0
	cm.radial_segments = 14
	cm.rings = 22
	cm.cap_top = false
	cm.cap_bottom = false
	_stream.mesh = cm
	_stream.material_override = _wm
	add_child(_stream)
	_pm = ShaderMaterial.new()
	_pm.shader = load("res://shaders/sink_pool.gdshader")
	_pm.set_shader_parameter("hit", Vector2(spout.x, spout.z))
	_pool = MeshInstance3D.new()
	_pool.name = "Pool"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := _ring(size.x * 0.5 - 0.064, size.y * 0.5 - 0.062, 0.075, 0.0)
	for i in ring.size():
		for p: Vector3 in [Vector3.ZERO, ring[i], ring[(i + 1) % ring.size()]]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	_pool.mesh = st.commit()
	_pool.material_override = _pm
	add_child(_pool)
	_splash = _drops(26, 0.32, 0.0021, Vector2(0.35, 0.85), 58.0)
	_splash.name = "Splash"
	_mist = _drops(14, 0.45, 0.0011, Vector2(0.25, 0.6), 75.0)
	_mist.name = "Spray"
	_drop = BuildKit.sphere(self, 0.0032, spout, _drop_mat(), Vector3(1, 1.35, 1), 8)
	_drop.name = "Drop"
	_drop.visible = false
	_show()


func _drop_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.85, 0.93, 0.98, 0.6)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic_specular = 0.9
	return m


func _drops(n: int, life: float, r: float, speed: Vector2, spread: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.008
	p.direction = Vector3.UP
	p.spread = spread
	p.gravity = Vector3(0, -7.0, 0)
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.4
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = _drop_mat()
	p.mesh = sm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	add_child(p)
	return p


# --- Laufen lassen --------------------------------------------------------------------------------------

func run(seconds: float, dirty: bool = false) -> void:
	_left = maxf(_left, seconds)
	_tint(dirty)


func hold(on: bool) -> void:
	_held = on
	if on:
		_tint(WorldState.water_contaminated())


func is_running() -> bool:
	return _held or _left > 0.0


func _tint(dirty: bool) -> void:
	_wm.set_shader_parameter("tint", Color(0.42, 0.45, 0.2, 0.7) if dirty else Color(0.78, 0.88, 0.94, 0.42))
	_pm.set_shader_parameter("tint", Color(0.3, 0.32, 0.14, 0.75) if dirty else Color(0.62, 0.74, 0.78, 0.35))


func _surface() -> float:
	return -depth + 0.003 + _level * depth * 0.3


func _process(delta: float) -> void:
	var on := is_running()
	_left = maxf(_left - delta, 0.0)
	if not on and _flow <= 0.0 and _level <= 0.0:
		_drip(delta)
		return
	_flow = move_toward(_flow, 1.0 if on else 0.0, delta * (4.0 if on else 3.0))
	_level = move_toward(_level, 1.0 if on else 0.0, delta * (0.16 if on else 0.3))
	_knob.rotation.y = lerpf(_knob.rotation.y, 2.6 if on else 0.0, clampf(delta * 7.0, 0.0, 1.0))
	_show()


func _show() -> void:
	var y := _surface()
	var top := spout.y - 0.004
	_stream.visible = _flow > 0.01
	_stream.position = Vector3(spout.x, (top + y) * 0.5, spout.z)
	_stream.scale = Vector3(1, top - y, 1)
	_wm.set_shader_parameter("flow", _flow)
	_pool.visible = _level > 0.01
	_pool.position.y = y
	_pool.scale = Vector3.ONE * lerpf(0.9, 1.0, _level)
	_pm.set_shader_parameter("flow", _flow)
	for p: CPUParticles3D in [_splash, _mist]:
		p.position = Vector3(spout.x, y + 0.004, spout.z)
		if p.emitting != (_flow > 0.5):
			p.emitting = _flow > 0.5


## Zugedreht tropft er alle paar Sekunden: Der Tropfen wächst am Auslauf und fällt.
func _drip(delta: float) -> void:
	if not drips:
		return
	if _drop_t < 0.0:
		_wait -= delta
		if _wait <= 0.0:
			_drop_t = 0.0
			_drop.visible = true
		return
	_drop_t += delta
	var fall := maxf(_drop_t - 1.1, 0.0)
	var y := spout.y - 0.006 - 4.9 * fall * fall
	_drop.scale = Vector3(1, 1.35, 1) * clampf(_drop_t / 1.0, 0.15, 1.0)
	_drop.position.y = y
	if y < _surface():
		_drop.visible = false
		_drop_t = -1.0
		_wait = randf_range(2.0, 5.0)
