class_name Bats
extends Node3D
## Fledermäuse (Christian 23.12.2026): In der Dämmerung flattern ein paar um Schuppen und Kapelle, in der Höhle hängen sie an der Decke
## und stieben auf, wenn man mit Licht oder Lärm nahe kommt. Harmlos, kein Körper, keine Meldung.
## Werte: data/world/live_world.json „bats“. Knoten liegt unter LiveWorld.

static var current: Bats

var flying: Array[Dictionary] = []     ## {node, at, vel, to, home, r0, r1, h, a, dir, ph, leave}
var roost: Array[Dictionary] = []      ## {node, base}
var flushed_day: int = -1
var _rng := RandomNumberGenerator.new()
var _t: float = 0.0
var _check: float = 0.0
var _home: int = -1

static var _wing: ArrayMesh
static var _mat: StandardMaterial3D


static func cfg() -> Dictionary:
	return LiveWorld.data().get("bats", {})


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	name = "Bats"
	_rng.randomize()
	_build_roost()


## Flughaut mit den typischen Bögen am Hinterrand; Schulter im Ursprung, Spitze bei +x, vorn = -z.
static func wing_mesh() -> ArrayMesh:
	if _wing:
		return _wing
	var rim := [Vector3(0, 0, -0.012), Vector3(0.055, 0, -0.045), Vector3(0.155, 0, -0.012), Vector3(0.118, 0, 0.012), Vector3(0.092, 0, 0.048),
			Vector3(0.062, 0, 0.026), Vector3(0.036, 0, 0.055), Vector3(0.0, 0, 0.04)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector3(0.045, 0, 0.0)
	for i in rim.size():
		for v: Vector3 in [c, rim[i], rim[(i + 1) % rim.size()]]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	_wing = st.commit()
	return _wing


static func mat() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_color = Color(0.055, 0.045, 0.04)
		_mat.roughness = 0.85
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat


static func build(hanging: bool) -> Node3D:
	var n := Node3D.new()
	n.name = "Bat"
	var parts := [[Vector3(0, 0, 0), Vector3(0.017, 0.017, 0.038)], [Vector3(0, 0.006, -0.04), Vector3(0.0135, 0.0135, 0.0145)]]
	for e: Array in parts:
		_part(n, WaxKit.ball(), Transform3D(Basis.from_scale(e[1]), e[0]))
	for sx: float in [-1.0, 1.0]:
		var ear := PrismMesh.new()
		ear.size = Vector3(0.012, 0.018, 0.004)
		_part(n, ear, Transform3D(Basis(), Vector3(sx * 0.008, 0.021, -0.043)))
		var pivot := Node3D.new()
		pivot.name = "WingL" if sx < 0.0 else "WingR"
		pivot.position = Vector3(sx * 0.012, 0.004, -0.005)
		n.add_child(pivot)
		if hanging:   # Flügel um den Leib gelegt
			_part(pivot, WaxKit.ball(), Transform3D(Basis(Vector3.UP, sx * 0.1).scaled_local(Vector3(0.012, 0.021, 0.05)), Vector3(sx * 0.006, -0.006, 0.004)))
		else:
			_part(pivot, wing_mesh(), Transform3D(Basis.from_scale(Vector3(sx, 1, 1)), Vector3.ZERO))
	return n


static func _part(parent: Node3D, mesh: Mesh, t: Transform3D) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = t
	mi.material_override = mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 60.0
	parent.add_child(mi)


# --- Höhle ---------------------------------------------------------------------------------------------

func _build_roost() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 814
	for i in int(cfg().get("roost", 11)):
		var x := rng.randf_range(7.5, 12.5) if i > 2 else rng.randf_range(4.5, 7.0)
		var th := PI * 0.5 + rng.randf_range(-0.45, 0.45)
		var p := StreamCave.inner_point(x, th)
		var n := build(true)
		add_child(n)
		# kopfüber: Kopf (-z) zeigt nach unten, die Füße hängen am Fels
		n.global_transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, -PI * 0.5),
				Vector3(StreamCave.SITE.x, StreamCave.floor_height(), StreamCave.SITE.z) + p + Vector3(0, -0.05, 0))
		roost.append({"node": n, "base": n.global_transform, "ph": rng.randf() * TAU})


## Aufgeschreckt: alle los, am Spieler vorbei zum Ausgang.
func flush() -> void:
	flushed_day = TimeManager.day
	var out := Vector3(StreamCave.SITE.x - 7.0, StreamCave.floor_height() + 4.0, StreamCave.SITE.z)
	for e: Dictionary in roost:
		var h: Node3D = e["node"]
		if not h.visible:
			continue
		h.visible = false
		var b := _launch(h.global_position, -1)
		b["path"] = [Vector3(StreamCave.SITE.x + 1.0, StreamCave.floor_height() + 1.6, StreamCave.SITE.z), out,
				out + Vector3(_rng.randf_range(-30, -12), _rng.randf_range(8, 16), _rng.randf_range(-20, 20))]
		b["wait"] = _rng.randf() * 0.9
	if not roost.is_empty():
		SoundBank.play_rec(get_parent(), "bats_flush", (roost[0]["node"] as Node3D).global_position, -6.0, 25.0)


func _update_roost(pp: Vector3) -> void:
	var c := Vector3(StreamCave.SITE.x + 9.5, StreamCave.floor_height() + 1.5, StreamCave.SITE.z)
	var d := pp.distance_to(c)
	if flushed_day >= 0 and flushed_day != TimeManager.day and d > 40.0:   # am nächsten Tag hängen sie wieder da
		flushed_day = -1
		for e: Dictionary in roost:
			(e["node"] as Node3D).visible = true
	var show := d < 45.0
	for e: Dictionary in roost:
		var n: Node3D = e["node"]
		if flushed_day < 0:
			n.visible = show
		if n.visible:   # sie schaukeln ganz leicht
			var b: Transform3D = e["base"]
			n.global_transform = Transform3D(Basis(Vector3.RIGHT, sin(_t * 0.9 + float(e["ph"])) * 0.05) * b.basis, b.origin)
	if flushed_day >= 0 or d > 9.0:
		return
	var pl := get_tree().get_first_node_in_group("player") as Player
	var loud := pl != null and pl.last_noise_radius > float(cfg().get("flush_noise", 6.0)) and Time.get_ticks_msec() - pl.last_noise_msec < 400
	if loud or d < (float(cfg().get("flush_light", 4.5)) if pl and pl.light_shining() else 1.6):
		flush()


# --- Dämmerung --------------------------------------------------------------------------------------------

## Fliegen sie jetzt? Kurz vor bis gut nach Sonnenuntergang, nicht bei Regen, Sturm, Schneetreiben.
static func dusk() -> bool:
	var alt := DayNightEnvironment.sun_altitude_deg(TimeManager.hour)
	return TimeManager.hour > 12.0 and alt < 1.5 and alt > float(cfg().get("until_altitude", -13.0)) and WorldState.weather in ["clear", "cloudy", "fog"]


func _launch(at: Vector3, home: int) -> Dictionary:
	var n := build(false)
	add_child(n)
	n.global_position = at
	var b := {"node": n, "at": at, "vel": Vector3(_rng.randf_range(-1, 1), 0.2, _rng.randf_range(-1, 1)), "to": at, "home": home, "a": _rng.randf() * TAU,
		"dir": 1.0 if _rng.randf() < 0.5 else -1.0, "ph": _rng.randf() * TAU, "wait": 0.0, "path": [], "turn": 0.0}
	flying.append(b)
	return b


func start_dusk(home: int) -> void:
	var h: Array = (cfg().get("homes", []) as Array)[home]
	var cnt: Array = cfg().get("count", [2, 4])
	_home = home
	for i in _rng.randi_range(int(cnt[0]), int(cnt[1])):
		var g := Terrain.height_at(float(h[0]), float(h[1]))
		var a := _rng.randf() * TAU
		# sie kommen von weiter her aus dem Dunkel
		var b := _launch(Vector3(float(h[0]) + cos(a) * 34.0, g + 11.0, float(h[1]) + sin(a) * 34.0), home)
		b["a"] = a
		b["wait"] = _rng.randf_range(0.0, 9.0)


func _next_target(b: Dictionary) -> void:
	if int(b["home"]) < 0:
		var path: Array = b["path"]
		b["to"] = path.pop_front() if not path.is_empty() else (b["at"] as Vector3) + Vector3(0, 12, -30)
		b["gone"] = bool(b.get("last", false))
		b["last"] = path.is_empty()
		b["turn"] = 9.0
		return
	var h: Array = (cfg().get("homes", []) as Array)[int(b["home"])]
	if _rng.randf() < 0.12:
		b["dir"] = -float(b["dir"])
	var x := 0.0
	var z := 0.0
	for i in 8:   # nicht durch die Hütte: vor ihr kehren sie um
		var a := float(b["a"]) + float(b["dir"]) * _rng.randf_range(0.45, 1.15)
		var r := _rng.randf_range(float(h[3]), float(h[3]) + 4.0)
		x = float(h[0]) + cos(a) * r
		z = float(h[1]) + sin(a) * r
		if absf(x) > 8.5 or absf(z) > 7.0:
			b["a"] = a
			break
		b["dir"] = -float(b["dir"])
	b["to"] = Vector3(x, Terrain.height_at(x, z) + _rng.randf_range(2.6, float(h[2]) + 1.5), z)
	b["turn"] = _rng.randf_range(0.5, 1.1)


## Nie durch Schuppen oder Hütte: an der Wand entlang schieben (Mitte x/z, halbe Breite/Tiefe mit Abstand, Höhe).
static func _outside(p: Vector3) -> Vector3:
	for w: Array in [[Shed.ORIGIN.x, Shed.ORIGIN.z, Shed.HALF.x + 0.5, Shed.HALF.y + 0.5, 3.6], [0.0, 0.0, Cabin.HALF_X + 0.7, Cabin.HALF_Z + 0.7, 6.5]]:
		var dx := p.x - float(w[0])
		var dz := p.z - float(w[1])
		var ox := float(w[2]) - absf(dx)
		var oz := float(w[3]) - absf(dz)
		if ox <= 0.0 or oz <= 0.0 or p.y > Terrain.height_at(p.x, p.z) + float(w[4]):
			continue
		if ox < oz:
			p.x += ox * (1.0 if dx >= 0.0 else -1.0)
		else:
			p.z += oz * (1.0 if dz >= 0.0 else -1.0)
	return p


func _update_flying(delta: float, pp: Vector3) -> void:
	for b: Dictionary in flying.duplicate():
		var n: Node3D = b["node"]
		if float(b["wait"]) > 0.0:
			b["wait"] = float(b["wait"]) - delta
			n.visible = false
			continue
		n.visible = true
		var at: Vector3 = b["at"]
		b["turn"] = float(b["turn"]) - delta
		if bool(b.get("leave", false)):
			b["to"] = at + ((at - pp) * Vector3(1, 0, 1)).normalized() * 12.0 + Vector3(0, 5, 0)
		elif float(b["turn"]) <= 0.0 or at.distance_to(b["to"]) < 0.9:
			_next_target(b)
		if bool(b.get("gone", false)) or (bool(b.get("leave", false)) and at.distance_to(pp) > 45.0) or at.distance_to(pp) > 110.0:
			n.queue_free()
			flying.erase(b)
			continue
		var speed := float(cfg().get("speed", 6.0))
		var jit := Vector3(sin(_t * 7.3 + float(b["ph"])), sin(_t * 9.1 + float(b["ph"]) * 2.0) * 0.9, cos(_t * 6.1 + float(b["ph"]))) * 2.2
		if int(b["home"]) < 0 and at.x > StreamCave.SITE.x:
			jit *= 0.15   # im engen Gang fliegen sie gerade
		var want := ((b["to"] as Vector3) - at).normalized() * speed + jit
		var vel := (b["vel"] as Vector3).lerp(want, clampf(delta * 6.0, 0.0, 1.0))
		at = _outside(at + vel * delta)
		b["vel"] = vel
		b["at"] = at
		var flat := Vector2(vel.x, vel.z).length()
		var side := (want - vel).dot(Vector3(vel.z, 0, -vel.x).normalized()) if flat > 0.1 else 0.0
		var flap := sin(_t * 62.0 + float(b["ph"])) * 0.95 + 0.15
		n.transform = Transform3D(Basis.from_euler(Vector3(atan2(vel.y, flat) * 0.6, atan2(-vel.x, -vel.z), clampf(side * 0.12, -0.8, 0.8))), at + Vector3(0, flap * -0.012, 0))
		(n.get_node("WingL") as Node3D).rotation.z = -flap
		(n.get_node("WingR") as Node3D).rotation.z = flap


func _process(delta: float) -> void:
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null:
		return
	_t += delta
	var pp := pl.global_position
	if not flying.is_empty():
		_update_flying(delta, pp)
	_check -= delta
	if _check > 0.0:
		return
	_check = 0.1 if pp.distance_to(StreamCave.SITE) < 60.0 else 1.5
	_update_roost(pp)
	var home := -1
	if dusk() and LiveDetails.current and not LiveDetails.current._quiet():
		var i := 0
		for h: Array in cfg().get("homes", []):
			if Vector2(pp.x - float(h[0]), pp.z - float(h[1])).length() < float(cfg().get("distance", 42.0)):
				home = i
			i += 1
	if home != _home:
		for b: Dictionary in flying:
			if int(b["home"]) >= 0:
				b["leave"] = true
		_home = -1
		if home >= 0:
			start_dusk(home)
