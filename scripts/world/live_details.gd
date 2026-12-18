class_name LiveDetails
extends Node3D
## Lebendige Welt, zweiter Teil (Christian 18.12.2026: „Insekten, Kleintiere, Nebelbänke, Kaminrauch und so weiter“).
## Kleines Leben, das man nur im Augenwinkel bemerkt – alles ohne festen Körper, nichts davon wird gemeldet:
##   – Wintermücken tanzen an milden, ruhigen Mittagen; Fliegen sitzen über dem Organismus
##   – Nachtfalter kreisen um brennende Lampen
##   – Mäuse huschen über den Boden, kleine Vögel wechseln von Baum zu Baum
##   – Nebelbänke liegen in den Senken
##   – der Rauch aus dem Schornstein hängt am Feuer und am Wind; Lagerfeuer rauchen
##   – Tropfen fallen nach Regen von den Bäumen, nachts selten eine Sternschnuppe
## Werte: data/world/live_world.json. Knoten liegt unter LiveWorld.

static var current: LiveDetails

var _player: Player
var _rng := RandomNumberGenerator.new()
var _t: float = 0.0

var _gnats: CPUParticles3D
var _gnat_home := Vector3.INF
var _gnat_wait: float = 4.0
var _flies: CPUParticles3D

var _moths: Array[MeshInstance3D] = []
var _moth_lamp: Node3D
var _moth_check: float = 0.0

var _mice: Array[Dictionary] = []
var _mouse_t: float = 14.0
var _birds: Array[Dictionary] = []
var _bird_t: float = 9.0

var _banks: Array[Dictionary] = []
var _bank_t: float = 0.0
var _bank_strength: float = 0.0

var _chimney: CPUParticles3D
var _chimney_level: float = 0.0
var _camp_smoke: CPUParticles3D
var _fire_check: float = 0.0
var _camp_fire: Node3D

var _drips: CPUParticles3D
var _star: MeshInstance3D
var _star_vel := Vector3.ZERO
var _star_t: float = 0.0
var _star_wait: float = 60.0


static func _sec(group: String) -> Dictionary:
	return LiveWorld.data().get(group, {})


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	name = "LiveDetails"
	_rng.randomize()
	var g := _sec("gnats")
	_gnats = _swarm("Gnats", int(g.get("amount", 34)), 0.5, 0.015, Color(0.16, 0.14, 0.12, 0.85))
	var f := _sec("organism_flies")
	_flies = _swarm("OrganismFlies", int(f.get("amount", 22)), 0.7, 0.02, Color(0.04, 0.04, 0.04, 0.9))
	_build_moths()
	_build_banks()
	_build_drips()
	_camp_smoke = ParticlesKit.plume(40, 7.0)
	_camp_smoke.name = "CampSmoke"
	_camp_smoke.scale_amount_min = 0.6
	_camp_smoke.scale_amount_max = 1.0
	_camp_smoke.preprocess = 0.0
	_camp_smoke.emitting = false
	_camp_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_camp_smoke)


func _process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Player
		if _player == null:
			return
	_t += delta
	var pp := _player.global_position
	var outside := not Cabin.is_inside(pp) and not Shed.is_inside(pp) and not RootChamber.is_inside(pp)
	var wind := Wind.current
	var wdir := Vector3(wind.dir.x, 0, wind.dir.y).normalized() if wind else Vector3(1, 0, 0)
	var ws := wind.at(pp) if wind else 0.2
	_update_gnats(delta, pp, outside, ws)
	_update_flies(pp, outside)
	_update_moths(delta, pp)
	_update_mice(delta, pp, outside)
	_update_birds(delta, pp, outside)
	_update_banks(delta, pp, ws)
	_update_smoke(delta, pp, wdir, ws)
	_update_drips(pp, outside)
	_update_star(delta, pp, outside)


## Schweigt die Natur gerade (etwas ist da) oder ist das Tal schon gekippt? Dann zeigt sich kein Tier.
func _quiet() -> bool:
	if WorldState.stage() >= int(_sec("small_life").get("until_stage", 3)):
		return true
	for n in get_tree().current_scene.get_children():
		if n is NatureAmbience and (n as NatureAmbience).silence_level() > 0.5:
			return true
	return false


func _ground(x: float, z: float) -> float:
	return Terrain.height_at(x, z)


func _view_dir() -> Vector3:
	var fwd := -_player.camera.global_transform.basis.z
	fwd.y = 0.0
	return fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD


# --- Mücken und Fliegen ------------------------------------------------------------------------

func _swarm(n: String, amount: int, radius: float, size: float, col: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = n
	p.amount = maxi(1, amount)
	p.lifetime = 1.7
	p.preprocess = 1.7
	p.emitting = false
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.75
	# Richtungswechsel: sie tanzen, statt geradeaus zu fliegen
	p.orbit_velocity_min = -0.6
	p.orbit_velocity_max = 0.6
	p.radial_accel_min = -1.4
	p.radial_accel_max = -0.4
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p


func gnats_allowed(outside: bool, ws: float) -> bool:
	var c := _sec("gnats")
	var hrs: Array = c.get("hours", [10.0, 15.5])
	var h := TimeManager.hour
	var w := WorldState.weather
	return int(c.get("amount", 34)) > 0 and outside and not TimeManager.is_night() and h >= float(hrs[0]) and h <= float(hrs[1]) \
		and (w == "clear" or w == "cloudy" or w == "") and WorldState.snowing() <= 0.0 and ws <= float(c.get("max_wind", 0.45))


func _update_gnats(delta: float, pp: Vector3, outside: bool, ws: float) -> void:
	var ok := gnats_allowed(outside, ws)
	if not ok:
		_gnats.emitting = false
		_gnat_home = Vector3.INF
		return
	if _gnat_home == Vector3.INF or Vector2(_gnat_home.x - pp.x, _gnat_home.z - pp.z).length() > 22.0:
		# erst verschwinden lassen, dann ein Stück voraus neu tanzen
		_gnats.emitting = false
		_gnat_wait -= delta
		if _gnat_wait > 0.0:
			return
		_gnat_wait = _rng.randf_range(3.0, 9.0)
		var dir := _view_dir().rotated(Vector3.UP, _rng.randf_range(-0.7, 0.7))
		var at := pp + dir * _rng.randf_range(6.0, 12.0)
		if Animal._blocked(at):
			return
		_gnat_home = Vector3(at.x, _ground(at.x, at.z) + _rng.randf_range(1.4, 2.2), at.z)
	_gnats.emitting = true
	# der ganze Schwarm hebt und senkt sich
	_gnats.global_position = _gnat_home + Vector3(sin(_t * 0.37) * 0.25, sin(_t * 0.9) * 0.22, cos(_t * 0.29) * 0.25)


func gnats_on() -> bool:
	return _gnats.emitting


func _update_flies(pp: Vector3, outside: bool) -> void:
	var c := _sec("organism_flies")
	var best := Vector3.INF
	var bd := float(c.get("distance", 28.0))
	if outside and int(c.get("amount", 22)) > 0 and not TimeManager.is_night():
		for pt: Dictionary in WorldState.patches:
			var d := Vector2(float(pt["x"]) - pp.x, float(pt["z"]) - pp.z).length()
			if d < bd:
				bd = d
				best = Vector3(float(pt["x"]), 0, float(pt["z"]))
	_flies.emitting = best != Vector3.INF
	if _flies.emitting:
		_flies.global_position = Vector3(best.x, _ground(best.x, best.z) + 0.55 + sin(_t * 0.7) * 0.1, best.z)


func flies_on() -> bool:
	return _flies.emitting


# --- Nachtfalter an Lampen ----------------------------------------------------------------------

func _build_moths() -> void:
	var c := _sec("moths")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.78, 0.72, 0.62)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.roughness = 1.0
	for i in int(c.get("count", 3)):
		var mi := MeshInstance3D.new()
		mi.name = "Moth%d" % i
		var q := QuadMesh.new()
		q.size = Vector2(0.045, 0.026)
		mi.mesh = q
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_moths.append(mi)


## Brennt die Lampe wirklich (eingeschaltet UND Strom da)?
func _lamp_lit(l: Node) -> bool:
	var lt: Variant = l.get("light")
	return bool(l.get("is_on")) and lt is Node3D and (lt as Node3D).visible


func _update_moths(delta: float, pp: Vector3) -> void:
	var c := _sec("moths")
	_moth_check -= delta
	if _moth_check <= 0.0:
		_moth_check = 2.0
		_moth_lamp = null
		if TimeManager.is_night() and not _moths.is_empty():
			var bd := float(c.get("distance", 16.0))
			for l in get_tree().get_nodes_in_group("lamp"):
				if l is Node3D and _lamp_lit(l):
					var d := (l as Node3D).global_position.distance_to(pp)
					if d < bd:
						bd = d
						_moth_lamp = l
	var on := _moth_lamp != null and is_instance_valid(_moth_lamp) and _lamp_lit(_moth_lamp)
	var i := 0
	for m in _moths:
		m.visible = on
		if on:
			var lt: Variant = _moth_lamp.get("light")
			var mid: Vector3 = (lt as Node3D).global_position if lt is Node3D else _moth_lamp.global_position
			# unruhige Bahn: Kreis, dessen Weite und Tempo ständig wechseln, mit Stößen zur Lampe hin
			var k := float(i) * 2.1
			var a := _t * (2.6 + float(i) * 0.7) + sin(_t * 1.3 + k) * 1.8
			var r := 0.22 + 0.16 * sin(_t * 2.3 + k) + 0.08 * sin(_t * 7.1 + k)
			m.global_position = mid + Vector3(cos(a) * r, -0.16 + sin(_t * 3.1 + k) * 0.12, sin(a) * r)
			m.scale = Vector3(0.25 + 0.75 * absf(sin(_t * 31.0 + k)), 1, 1)   # Flügelschlag
		i += 1


func moths_on() -> bool:
	return not _moths.is_empty() and _moths[0].visible


# --- Mäuse --------------------------------------------------------------------------------------

func _build_mouse() -> Node3D:
	var n := Node3D.new()
	n.name = "Mouse"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.16, 0.13)
	mat.roughness = 1.0
	var body := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.028
	s.height = 0.056
	s.radial_segments = 8
	s.rings = 4
	body.mesh = s
	body.scale = Vector3(1.0, 0.95, 2.0)
	body.position = Vector3(0, 0.028, 0)
	body.material_override = mat
	n.add_child(body)
	var head := MeshInstance3D.new()
	head.mesh = s
	head.scale = Vector3(0.62, 0.6, 0.85)
	head.position = Vector3(0, 0.032, -0.058)
	head.material_override = mat
	n.add_child(head)
	for sx: float in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		ear.mesh = s
		ear.scale = Vector3(0.3, 0.32, 0.12)
		ear.position = Vector3(sx * 0.016, 0.05, -0.05)
		ear.material_override = mat
		n.add_child(ear)
	var tail := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.006, 0.006, 0.09)
	tail.mesh = b
	tail.position = Vector3(0, 0.014, 0.095)
	tail.material_override = mat
	n.add_child(tail)
	for c in n.get_children():
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


## Eine Maus huscht ein paar Meter vor dem Spieler über den Boden. [code]forced[/code] überspringt Zeit und Ruhe (Tests).
func spawn_mouse(forced: bool = false) -> bool:
	var c := _sec("mice")
	var dist: Array = c.get("distance", [4.0, 10.0])
	var pp := _player.global_position
	for i in 8:
		var dir := _view_dir().rotated(Vector3.UP, _rng.randf_range(-0.85, 0.85))
		var at := pp + dir * _rng.randf_range(float(dist[0]), float(dist[1]))
		if Animal._blocked(at) or (not forced and Terrain.yard_distance(at.x, at.z) < 1.0 and Vector2(at.x, at.z).length() < 9.0):
			continue
		var n := _build_mouse()
		add_child(n)
		n.global_position = Vector3(at.x, _ground(at.x, at.z), at.z)
		# läuft quer zum Blick, nie auf den Spieler zu
		var run := Vector3(-dir.z, 0, dir.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
		run = (run + dir * _rng.randf_range(0.0, 0.5)).normalized()
		_mice.append({"node": n, "dir": run, "run": _rng.randf_range(0.35, 0.9), "pause": 0.0,
			"bursts": _rng.randi_range(2, 5), "gone": 0.0})
		return true
	return false


func _update_mice(delta: float, pp: Vector3, outside: bool) -> void:
	var c := _sec("mice")
	_mouse_t -= delta
	if _mouse_t <= 0.0:
		var ev: Array = c.get("every_seconds", [14, 45])
		_mouse_t = _rng.randf_range(float(ev[0]), float(ev[1]))
		if outside and _mice.size() < 2 and float(ev[1]) > 0.0 and not _quiet():
			spawn_mouse()
	var speed := float(c.get("speed", 2.4))
	for m: Dictionary in _mice.duplicate():
		var n: Node3D = m["node"]
		var pos := n.global_position
		var flee := pos.distance_to(pp) < float(c.get("shy_distance", 2.6))
		if float(m["gone"]) > 0.0:
			# verschwindet im Schnee / unter dem Laub
			m["gone"] = float(m["gone"]) + delta
			n.scale = Vector3.ONE * maxf(0.05, 1.0 - float(m["gone"]) / 0.3)
			n.global_position.y -= delta * 0.12
			if float(m["gone"]) >= 0.3:
				n.queue_free()
				_mice.erase(m)
			continue
		if flee:
			var away := pos - pp
			away.y = 0.0
			m["dir"] = away.normalized() if away.length() > 0.05 else m["dir"]
			m["run"] = 0.5
			m["pause"] = 0.0
			m["bursts"] = 0
		if float(m["pause"]) > 0.0:
			m["pause"] = float(m["pause"]) - delta
			# schnuppert: Kopf zuckt
			n.rotation.x = sin(_t * 22.0) * 0.06
			continue
		var d: Vector3 = m["dir"]
		var k := 1.7 if flee else 1.0
		pos += d * speed * k * delta
		pos.y = _ground(pos.x, pos.z) + absf(sin(_t * 26.0)) * 0.012
		n.global_position = pos
		n.rotation = Vector3(0, atan2(-d.x, -d.z), 0)
		m["run"] = float(m["run"]) - delta
		if float(m["run"]) <= 0.0:
			if int(m["bursts"]) <= 0 or Animal._blocked(pos):
				m["gone"] = 0.001
			else:
				m["bursts"] = int(m["bursts"]) - 1
				m["pause"] = _rng.randf_range(0.25, 1.3)
				m["run"] = _rng.randf_range(0.35, 0.9)
				m["dir"] = d.rotated(Vector3.UP, _rng.randf_range(-0.9, 0.9))


func mice_count() -> int:
	return _mice.size()


# --- Kleine Vögel im Geäst ---------------------------------------------------------------------

func _build_bird() -> Node3D:
	var n := Node3D.new()
	n.name = "SmallBird"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.09, 0.085, 0.08)
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var body := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.035
	s.height = 0.07
	s.radial_segments = 6
	s.rings = 3
	body.mesh = s
	body.scale = Vector3(1, 1, 1.8)
	body.material_override = mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(body)
	for sx: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.name = "WingL" if sx < 0.0 else "WingR"
		var w := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.11, 0.06)
		q.orientation = PlaneMesh.FACE_Y
		w.mesh = q
		w.position = Vector3(sx * 0.055, 0, 0)
		w.material_override = mat
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(w)
		n.add_child(pivot)
	return n


## Ein, zwei kleine Vögel wechseln vor dem Spieler von einem Baum zum nächsten.
func spawn_birds(forced: bool = false) -> int:
	var c := _sec("small_birds")
	var dist: Array = c.get("distance", [7.0, 30.0])
	var hgt: Array = c.get("height", [2.5, 7.0])
	var cnt: Array = c.get("count", [1, 3])
	var pp := _player.global_position
	var from := Vector3.INF
	var to := Vector3.INF
	for i in 12:
		var dir := _view_dir().rotated(Vector3.UP, _rng.randf_range(-1.0, 1.0))
		var a := pp + dir * _rng.randf_range(float(dist[0]), float(dist[1]))
		var b := a + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized() * _rng.randf_range(6.0, 16.0)
		# nur, wo Bäume stehen – sie kommen aus dem Geäst und verschwinden darin
		if forced or (Stealth.canopy(a) > 0.3 and Stealth.canopy(b) > 0.3):
			from = Vector3(a.x, _ground(a.x, a.z) + _rng.randf_range(float(hgt[0]), float(hgt[1])), a.z)
			to = Vector3(b.x, _ground(b.x, b.z) + _rng.randf_range(float(hgt[0]), float(hgt[1])), b.z)
			break
	if from == Vector3.INF:
		return 0
	var made := 0
	for i in _rng.randi_range(int(cnt[0]), int(cnt[1])):
		var n := _build_bird()
		n.visible = false
		add_child(n)
		var off := Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.6, 0.6))
		_birds.append({"node": n, "from": from + off, "to": to + off * 1.5, "t": -float(i) * _rng.randf_range(0.25, 0.7),
			"dur": from.distance_to(to) / float(c.get("speed", 7.5)), "ph": _rng.randf() * TAU})
		made += 1
	return made


func _update_birds(delta: float, _pp: Vector3, outside: bool) -> void:
	var c := _sec("small_birds")
	_bird_t -= delta
	if _bird_t <= 0.0:
		var ev: Array = c.get("every_seconds", [9, 28])
		_bird_t = _rng.randf_range(float(ev[0]), float(ev[1]))
		if outside and _birds.is_empty() and float(ev[1]) > 0.0 and not TimeManager.is_night() and WorldState.weather != "storm" and not _quiet():
			spawn_birds()
	for b: Dictionary in _birds.duplicate():
		var n: Node3D = b["node"]
		b["t"] = float(b["t"]) + delta
		var t := float(b["t"])
		if t < 0.0:
			continue
		var u := t / maxf(float(b["dur"]), 0.2)
		if u >= 1.0:
			n.queue_free()
			_birds.erase(b)
			continue
		var from: Vector3 = b["from"]
		var to: Vector3 = b["to"]
		var ph := float(b["ph"])
		# Wellenflug: ein paar Flügelschläge, dann mit angelegten Flügeln ein Stück fallen
		var wave := sin(t * 7.0 + ph)
		var pos := from.lerp(to, u) + Vector3(0, wave * 0.22 - sin(u * PI) * 0.5, 0)
		n.visible = true
		n.global_position = pos
		var d := to - from
		n.rotation = Vector3(0, atan2(-d.x, -d.z), 0)
		var flap := sin(t * 55.0 + ph) * 1.0 if wave > -0.2 else 1.25
		(n.get_node("WingL") as Node3D).rotation.z = -flap
		(n.get_node("WingR") as Node3D).rotation.z = flap


func birds_count() -> int:
	return _birds.size()


# --- Nebelbänke in den Senken ---------------------------------------------------------------------

func _build_banks() -> void:
	var c := _sec("fog_banks")
	var size := float(c.get("puff_m", 6.5))
	var radius := float(c.get("radius_m", 12.0))
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.86, 0.89, 0.93, float(c.get("alpha", 0.1)))
	m.albedo_texture = tex
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# dicht vor der Kamera ausblenden (sonst füllen die großen Flächen das ganze Bild und kosten Bildrate)
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 3.0
	m.distance_fade_max_distance = 12.0
	# weich in den Boden übergehen statt harter Schnittkante
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = m
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	for i in int(c.get("count", 5)):
		var p := CPUParticles3D.new()
		p.name = "FogBank%d" % i
		p.amount = maxi(1, int(c.get("puffs", 14)))
		p.lifetime = 36.0
		p.preprocess = 36.0
		p.emitting = false
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(radius, 0.35, radius)
		p.direction = Vector3(1, 0, 0)
		p.spread = 180.0
		p.flatness = 1.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = 0.03
		p.initial_velocity_max = 0.12
		p.scale_amount_min = 0.7
		p.scale_amount_max = 1.4
		p.color_ramp = ramp
		p.mesh = q
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		_banks.append({"node": p, "pos": Vector3.INF, "alpha": 0.0, "want": 0.0})


## Wie tief liegt die Stelle unter ihrer Umgebung (Meter)? Am Wasser gilt sie zusätzlich als Senke.
func hollow_at(x: float, z: float) -> float:
	var c := _sec("fog_banks")
	var r := float(c.get("probe_m", 24.0))
	var h := _ground(x, z)
	var sum := 0.0
	for i in 8:
		var a := TAU * float(i) / 8.0
		sum += _ground(x + cos(a) * r, z + sin(a) * r)
	var bonus := float(c.get("water_bonus_m", 1.0)) if Terrain.stream_distance(x, z) < 10.0 else 0.0
	return sum / 8.0 - h + bonus


func _bank_weather(ws: float) -> float:
	var c := _sec("fog_banks")
	var h := TimeManager.hour
	var w := WorldState.weather
	var s := float(c.get("day_share", 0.3))
	if TimeManager.is_night() or h < 9.5 or h > 15.0 or w == "fog" or WorldState.wetness > 0.4:
		s = 1.0
	if w == "storm":
		s *= 0.2
	# Wind bläst sie aus den Senken
	return s * clampf(1.3 - ws * 1.1, 0.15, 1.0)


func _update_banks(delta: float, pp: Vector3, ws: float) -> void:
	var c := _sec("fog_banks")
	if _banks.is_empty():
		return
	_bank_strength = move_toward(_bank_strength, _bank_weather(ws), delta * 0.05)
	var range_m := float(c.get("range_m", 115.0))
	_bank_t -= delta
	if _bank_t <= 0.0:
		_bank_t = 0.5
		# eine Stelle pro Halbsekunde prüfen – die Suche kostet so gut wie nichts
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(float(c.get("min_distance_m", 22.0)), range_m)
		var at := Vector3(pp.x + cos(a) * d, 0, pp.z + sin(a) * d)
		if absf(at.x) < WorldMap.limit() and absf(at.z) < WorldMap.limit() and Vector2(at.x, at.z).length() > float(c.get("keep_from_cabin_m", 26.0)) \
				and hollow_at(at.x, at.z) >= float(c.get("min_hollow_m", 1.4)):
			var free: Dictionary = {}
			var ok := true
			for b: Dictionary in _banks:
				var bp: Vector3 = b["pos"]
				if bp == Vector3.INF:
					if free.is_empty():
						free = b
				elif Vector2(bp.x - at.x, bp.z - at.z).length() < float(c.get("spacing_m", 30.0)):
					ok = false
			if ok and not free.is_empty():
				at.y = _ground(at.x, at.z) + float(c.get("height_m", 1.1))
				free["pos"] = at
				free["want"] = 1.0
				var n: CPUParticles3D = free["node"]
				n.global_position = at
				n.restart()
				n.emitting = true
	for b: Dictionary in _banks:
		var bp: Vector3 = b["pos"]
		if bp == Vector3.INF:
			continue
		if Vector2(bp.x - pp.x, bp.z - pp.z).length() > range_m + 40.0:
			b["want"] = 0.0
		b["alpha"] = move_toward(float(b["alpha"]), float(b["want"]), delta / 8.0)
		var n: CPUParticles3D = b["node"]
		n.color = Color(1, 1, 1, float(b["alpha"]) * _bank_strength)
		if float(b["want"]) <= 0.0 and float(b["alpha"]) <= 0.0:
			n.emitting = false
			b["pos"] = Vector3.INF


func banks_active() -> int:
	var n := 0
	for b: Dictionary in _banks:
		if b["pos"] != Vector3.INF:
			n += 1
	return n


## Für Tests und Vorschau: eine Bank sofort an diese Stelle legen.
func force_bank(at: Vector3) -> void:
	for b: Dictionary in _banks:
		if b["pos"] == Vector3.INF:
			at.y = _ground(at.x, at.z) + float(_sec("fog_banks").get("height_m", 1.1))
			b["pos"] = at
			b["want"] = 1.0
			b["alpha"] = 1.0
			_bank_strength = 1.0
			var n: CPUParticles3D = b["node"]
			n.global_position = at
			n.restart()
			n.emitting = true
			n.color = Color(1, 1, 1, 1)
			return


# --- Rauch: Schornstein und Lagerfeuer ---------------------------------------------------------------

## Wie stark brennt es im Haus (0 = kalt, 0..0.3 = Glut/warme Kacheln, 1 = volles Feuer)?
func house_fire() -> float:
	var best := 0.0
	for h in get_tree().get_nodes_in_group("heat_source"):
		if not (h is Node3D) or not Cabin.is_inside((h as Node3D).global_position):
			continue
		if h.has_method("strength"):
			best = maxf(best, float(h.call("strength")))
			if h.has_method("stored_heat") and float(h.call("strength")) <= 0.0:
				best = maxf(best, float(h.call("stored_heat")) * 0.25)
		elif h.has_method("lit") and bool(h.call("lit")):
			best = maxf(best, 0.7)
	return best


func _update_smoke(delta: float, pp: Vector3, wdir: Vector3, ws: float) -> void:
	var c := _sec("chimney")
	if _chimney == null or not is_instance_valid(_chimney):
		_chimney = get_tree().get_first_node_in_group("chimney_smoke") as CPUParticles3D
	_fire_check -= delta
	if _fire_check <= 0.0:
		_fire_check = 1.5
		_chimney_level = house_fire()
		# nächstes brennendes Feuer im Freien
		_camp_fire = null
		var bd := float(_sec("camp_smoke").get("distance", 70.0))
		for h in get_tree().get_nodes_in_group("heat_source"):
			if h is Node3D and h.has_method("burning") and bool(h.call("burning")):
				var d := (h as Node3D).global_position.distance_to(pp)
				if d < bd:
					bd = d
					_camp_fire = h
	# der Wind legt die Fahne um; bei Windstille steigt sie fast senkrecht
	var lean := wdir * ws * float(c.get("wind_lean", 1.5))
	if _chimney:
		var lvl := _chimney_level
		_chimney.emitting = lvl > 0.01
		if _chimney.emitting:
			var rise: Array = c.get("rise", [0.45, 1.0])
			_chimney.initial_velocity_min = lerpf(float(rise[0]), float(rise[1]), lvl) * 0.7
			_chimney.initial_velocity_max = lerpf(float(rise[0]), float(rise[1]), lvl)
			_chimney.gravity = lean + Vector3(0, 0.07, 0)
			_chimney.color = Color(1, 1, 1, clampf(0.3 + lvl * 0.9, 0.0, 1.0))
	var on := _camp_fire != null and is_instance_valid(_camp_fire)
	_camp_smoke.emitting = on
	if on:
		_camp_smoke.global_position = _camp_fire.global_position + Vector3(0, 0.7, 0)
		_camp_smoke.gravity = lean * 0.8 + Vector3(0, 0.1, 0)


func chimney_smoking() -> bool:
	return _chimney != null and _chimney.emitting


func camp_smoking() -> bool:
	return _camp_smoke.emitting


# --- Tropfen von den Bäumen ---------------------------------------------------------------------

func _build_drips() -> void:
	var c := _sec("drips")
	_drips = CPUParticles3D.new()
	_drips.name = "TreeDrips"
	_drips.amount = maxi(1, int(c.get("amount", 16)))
	_drips.lifetime = 1.15
	_drips.emitting = false
	_drips.local_coords = false
	_drips.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_drips.emission_box_extents = Vector3(9, 0.3, 9)
	_drips.direction = Vector3(0, -1, 0)
	_drips.spread = 0.0
	_drips.gravity = Vector3(0, -9.0, 0)
	_drips.randomness = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.09)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.8, 0.86, 0.92, 0.4)
	q.material = m
	_drips.mesh = q
	_drips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_drips)


func _update_drips(pp: Vector3, outside: bool) -> void:
	var c := _sec("drips")
	var w := WorldState.weather
	_drips.emitting = outside and int(c.get("amount", 16)) > 0 and w != "rain" and w != "storm" \
		and WorldState.wetness >= float(c.get("from_wetness", 0.35)) and Stealth.canopy(pp) > 0.3
	if _drips.emitting:
		_drips.global_position = Vector3(pp.x, pp.y + 6.0, pp.z)


func drips_on() -> bool:
	return _drips.emitting


# --- Sternschnuppe -----------------------------------------------------------------------------

func shoot_star() -> void:
	if _star != null:
		return
	var pp := _player.global_position
	_star = MeshInstance3D.new()
	_star.name = "ShootingStar"
	var q := QuadMesh.new()
	q.size = Vector2(46.0, 1.1)
	_star.mesh = q
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 1))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture = tex
	m.albedo_color = Color(0.9, 0.95, 1.0, 0.9)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	_star.material_override = m
	_star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_star)
	# hoch am Himmel, in der Blickhälfte; fällt schräg
	var a := atan2(_view_dir().z, _view_dir().x) + _rng.randf_range(-1.3, 1.3)
	var elev := _rng.randf_range(0.5, 1.0)
	var out := Vector3(cos(a) * cos(elev), sin(elev), sin(a) * cos(elev))
	var side := out.cross(Vector3.UP).normalized() * (1.0 if _rng.randf() < 0.5 else -1.0)
	var dir := (side + Vector3(0, _rng.randf_range(-0.7, -0.2), 0)).normalized()
	_star.global_transform = Transform3D(Basis(dir, out.cross(dir).normalized(), -out), pp + out * 900.0)
	_star_vel = dir * _rng.randf_range(650.0, 1000.0)
	_star_t = _rng.randf_range(0.35, 0.7)


func _update_star(delta: float, _pp: Vector3, outside: bool) -> void:
	var c := _sec("shooting_stars")
	if _star != null:
		_star_t -= delta
		_star.global_position += _star_vel * delta
		(_star.material_override as StandardMaterial3D).albedo_color.a = clampf(_star_t / 0.25, 0.0, 0.9)
		if _star_t <= 0.0:
			_star.queue_free()
			_star = null
		return
	_star_wait -= delta
	if _star_wait > 0.0:
		return
	var ev: Array = c.get("every_seconds", [70, 220])
	_star_wait = _rng.randf_range(float(ev[0]), float(ev[1]))
	if outside and float(ev[1]) > 0.0 and TimeManager.is_night() and WorldState.weather == "clear":
		shoot_star()


func star_active() -> bool:
	return _star != null
