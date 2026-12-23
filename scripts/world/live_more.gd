class_name LiveMore
extends Node3D
## Noch mehr Leben draußen (Christian 23.12.2026: „es soll immer irgendwie Partikeleffekte geben, Bewegung, Wind, Tiere“).
##   – Schwebeflocken: liegt Schnee, treiben immer einzelne Flocken durch die Luft – auch bei klarem Himmel und nachts im Lampenlicht
##   – Böen: läuft eine Böe über den Wald, wirbelt sie Laub und Schneestaub sichtbar vor sich her
##   – Lichtbahnen: steht die Sonne am Himmel, fallen zwischen den Stämmen schräge Strahlen ins Unterholz
##   – Krähen sitzen auf Dächern, Zäunen und Mauern (an jedem Ort), hüpfen, schauen sich um und fliegen auf, wenn man kommt
## Alles ohne Körper und ohne Schatten. Werte: data/world/live_world.json.

static var current: LiveMore

var _player: Player
var _rng := RandomNumberGenerator.new()
var _t: float = 0.0
var _flakes: CPUParticles3D
var _gust: CPUParticles3D
var _gust_snow: CPUParticles3D
var _gust_t: float = 6.0
var _gust_vel := Vector3.ZERO
var _gust_left: float = 0.0
var _beams: Array = []           ## {node, at, len, k}
var _beam_t: float = 0.0
var _crows: Array = []           ## {node, mode, from, to, t, dur, wait, hop}
var _crow_t: float = 15.0


static func _sec(group: String) -> Dictionary:
	return LiveWorld.data().get(group, {})


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	name = "LiveMore"
	_rng.randomize()
	var host := get_parent() as LiveWorld
	var f := _sec("float_flakes")
	_flakes = _soft("FloatFlakes", int(f.get("amount", 130)), 10.0, Vector3(10, 3.6, 10), 0.017, Color(0.96, 0.98, 1.0, 0.95), host)
	_flakes.gravity = Vector3(0, -0.05, 0)
	_flakes.spread = 180.0
	_flakes.initial_velocity_min = 0.03
	_flakes.initial_velocity_max = 0.22
	_flakes.tangential_accel_min = -0.05
	_flakes.tangential_accel_max = 0.05
	_flakes.scale_amount_min = 0.5
	_flakes.scale_amount_max = 1.5
	# Böe: Laub mit echter Blattform, das sich im Flug überschlägt
	_gust = CPUParticles3D.new()
	_gust.name = "GustLeaves"
	_gust.amount = maxi(1, int(_sec("gust").get("leaves", 42)))
	_gust.lifetime = 4.2
	_gust.one_shot = true
	_gust.explosiveness = 0.35
	_gust.emitting = false
	_gust.local_coords = false
	_gust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_gust.emission_box_extents = Vector3(3.2, 0.25, 3.2)
	_gust.particle_flag_rotate_y = true
	_gust.angle_max = 360.0
	_gust.angular_velocity_min = -420.0
	_gust.angular_velocity_max = 420.0
	_gust.damping_min = 0.3
	_gust.damping_max = 1.1
	_gust.scale_amount_min = 0.7
	_gust.scale_amount_max = 1.3
	_gust.mesh = leaf_mesh(0.075)
	var lc := Gradient.new()
	lc.colors = PackedColorArray([Color(0.95, 0.8, 0.6), Color(0.7, 0.5, 0.4), Color(1.1, 1.0, 0.6)])
	lc.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	_gust.color_initial_ramp = lc
	_gust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_gust)
	_gust_snow = _soft("GustSnow", 46, 3.0, Vector3(3.4, 0.25, 3.4), 0.55, Color(0.93, 0.95, 1.0, 0.16), host)
	_gust_snow.one_shot = true
	_gust_snow.preprocess = 0.0
	_gust_snow.explosiveness = 0.3
	_gust_snow.scale_amount_min = 0.5
	_gust_snow.scale_amount_max = 1.7
	for i in int(_sec("sun_beams").get("count", 7)):
		var b := LightShafts.build(self, _rng.randf_range(0.5, 1.2), _rng.randf_range(0.5, 1.2))
		(b.material_override as ShaderMaterial).set_shader_parameter("near_fade", 2.6)
		(b.material_override as ShaderMaterial).set_shader_parameter("widen", 0.5)
		(b.material_override as ShaderMaterial).set_shader_parameter("fade_in", 0.4)
		b.custom_aabb = AABB(Vector3(-16, -16, -16), Vector3(32, 32, 32))
		_beams.append({"node": b, "len": 8.0, "k": 0.0, "goal": 0.0})


func _soft(n: String, amount: int, life: float, box: Vector3, size: float, col: Color, host: LiveWorld) -> CPUParticles3D:
	var p := host._particles(n, amount, life, box, size, col) if host else CPUParticles3D.new()
	if host:
		p.reparent(self, false)
	return p


## Zwei gekreuzte Blattflächen mit gezeichnetem Buchenblatt (auch für die fallenden Blätter in AirFx).
static func leaf_mesh(size: float) -> Mesh:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/gen/leaf_single.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.95
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(m)
	var h := size * 0.5
	# leicht geknickt, damit das Blatt von keiner Seite verschwindet
	for s: float in [-1.0, 1.0]:
		var pts := [Vector3(-h, 0, 0), Vector3(h, 0, 0), Vector3(h, h * 0.45, s * h * 0.9), Vector3(-h, h * 0.45, s * h * 0.9)]
		var uvs := [Vector2(0, 0.5), Vector2(1, 0.5), Vector2(1, 0.5 + s * 0.5), Vector2(0, 0.5 + s * 0.5)]
		for idx: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3(0, 1, 0))
			st.set_uv(uvs[idx])
			st.add_vertex(pts[idx])
	return st.commit()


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
	_update_flakes(pp, outside, wdir, ws)
	_update_gust(delta, pp, outside, wdir, ws)
	_update_beams(delta, pp, outside)
	_update_crows(delta, pp, outside)


func _view_dir() -> Vector3:
	var fwd := -_player.camera.global_transform.basis.z
	fwd.y = 0.0
	return fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD


# --- Schwebeflocken ------------------------------------------------------------------------------

func _update_flakes(pp: Vector3, outside: bool, wdir: Vector3, ws: float) -> void:
	var c := _sec("float_flakes")
	var w := WorldState.weather
	_flakes.emitting = outside and int(c.get("amount", 130)) > 0 and WorldState.snow >= float(c.get("from_snow", 0.12)) and w != "rain" and w != "storm" and w != "snow"
	_flakes.global_position = pp + Vector3(0, 2.2, 0) + _view_dir() * 4.0 - wdir * ws * 2.0
	_flakes.gravity = Vector3(wdir.x * ws * 0.35, -0.05, wdir.z * ws * 0.35)


# --- Böen, die man sieht ----------------------------------------------------------------------------

func _update_gust(delta: float, pp: Vector3, outside: bool, wdir: Vector3, ws: float) -> void:
	_gust_t -= delta
	if _gust_t > 0.0:
		return
	var c := _sec("gust")
	var ev: Array = c.get("every_seconds", [7, 18])
	_gust_t = _rng.randf_range(float(ev[0]), float(ev[1]))
	if outside and float(ev[1]) > 0.0 and ws > float(c.get("from_wind", 0.16)):
		blow(pp, wdir, ws)


func blow(pp: Vector3, wdir: Vector3, ws: float) -> void:
	# beginnt windwärts vor dem Spieler und läuft durchs Bild
	var at := pp + _view_dir() * _rng.randf_range(4.0, 9.0) - wdir * _rng.randf_range(3.0, 6.0)
	at.y = Terrain.height_at(at.x, at.z) + 0.25
	var sp := 1.6 + ws * 5.5
	for p: CPUParticles3D in [_gust, _gust_snow]:
		p.global_position = at
		p.direction = (wdir + Vector3(0, 0.42, 0)).normalized()
		p.spread = 26.0
		p.initial_velocity_min = sp * 0.55
		p.initial_velocity_max = sp * 1.15
		p.gravity = Vector3(wdir.x * ws * 1.6, -0.75, wdir.z * ws * 1.6)
		p.tangential_accel_min = -1.6
		p.tangential_accel_max = 1.6
	var snow := WorldState.snow
	if snow < 0.75:
		_gust.restart()
		_gust.emitting = true
	if snow > 0.2:
		_gust_snow.gravity = Vector3(wdir.x * ws * 1.2, -0.12, wdir.z * ws * 1.2)
		_gust_snow.restart()
		_gust_snow.emitting = true


# --- Lichtbahnen zwischen den Stämmen ------------------------------------------------------------------

func _update_beams(delta: float, pp: Vector3, outside: bool) -> void:
	var c := _sec("sun_beams")
	var env := DayNightEnvironment.current
	var power := 0.0
	var dir := Vector3.DOWN
	var col := Color.WHITE
	if env and outside and Settings.quality != "low":
		var sunny := env.sun.visible and env.sun.light_energy > 0.25
		if sunny:
			dir = -env.sun.global_basis.z
			col = env.sun.light_color
			power = float(c.get("strength", 0.1)) * env.sun.light_energy
		elif env.moon.visible and env.moon.light_energy > 0.05:
			dir = -env.moon.global_basis.z
			col = Color(0.55, 0.68, 1.0)
			power = float(c.get("moon", 0.12)) * env.moon.light_energy
		if WorldState.weather == "fog":
			power *= 1.5
	_beam_t -= delta
	var place := _beam_t <= 0.0
	if place:
		_beam_t = 0.4
	for b: Dictionary in _beams:
		var n: MeshInstance3D = b["node"]
		var far := n.global_position.distance_to(pp) > 34.0
		var goal := 0.0 if far or power <= 0.0 or not bool(b.get("ok", false)) else power * float(b.get("gain", 1.0))
		b["k"] = move_toward(float(b["k"]), goal, delta * 0.05)
		if place and float(b["k"]) <= 0.001 and power > 0.0:
			_place_beam(b, pp, dir)
			place = false   # höchstens eine je Durchgang
		LightShafts.set_shaft(n, dir, float(b["len"]), col, float(b["k"]))


func _place_beam(b: Dictionary, pp: Vector3, dir: Vector3) -> void:
	b["ok"] = false
	if dir.y > -0.06:
		return
	for i in 6:
		var at := pp + _view_dir().rotated(Vector3.UP, _rng.randf_range(-1.2, 1.2)) * _rng.randf_range(7.0, 26.0)
		# nur zwischen Bäumen: rundherum Kronen
		if Stealth.canopy(at) < 0.3:
			continue
		var ground := Terrain.height_at(at.x, at.z)
		var h := _rng.randf_range(4.5, 8.0)
		var n: MeshInstance3D = b["node"]
		var len := minf(h / maxf(-dir.y, 0.2), 15.0)
		n.global_position = Vector3(at.x, ground + h, at.z) - dir * len * 0.35
		n.look_at(n.global_position + dir, Vector3.UP)
		b["len"] = len * 1.25
		b["gain"] = _rng.randf_range(0.5, 1.25)
		b["ok"] = true
		return


func beams_on() -> int:
	return _beams.filter(func(b: Dictionary) -> bool: return bool(b.get("ok", false))).size()


# --- Krähen ---------------------------------------------------------------------------------------------

static var _black: StandardMaterial3D


static func build_crow() -> Node3D:
	if _black == null:
		_black = StandardMaterial3D.new()
		_black.albedo_color = Color(0.035, 0.036, 0.045)
		_black.roughness = 0.45
		_black.cull_mode = BaseMaterial3D.CULL_DISABLED
	var n := Node3D.new()
	n.name = "Crow"
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 12
	s.rings = 7
	var part := func(parent: Node3D, mesh: Mesh, pos: Vector3, scl: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = _black
		m.position = pos
		m.scale = scl
		m.rotation = rot
		m.visibility_range_end = 90.0
		parent.add_child(m)
		return m
	var body := Node3D.new()
	body.name = "Body"
	body.position = Vector3(0, 0.15, 0)
	n.add_child(body)
	part.call(body, s, Vector3.ZERO, Vector3(0.062, 0.068, 0.135), Vector3(0.45, 0, 0))
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 0.085, -0.115)
	body.add_child(head)
	part.call(head, s, Vector3.ZERO, Vector3(0.042, 0.042, 0.05))
	var beak := CylinderMesh.new()
	beak.top_radius = 0.0
	beak.bottom_radius = 1.0
	beak.height = 1.0
	beak.radial_segments = 6
	part.call(head, beak, Vector3(0, -0.006, -0.075), Vector3(0.016, 0.062, 0.018), Vector3(-PI * 0.5 - 0.12, 0, 0))
	var box := BoxMesh.new()
	part.call(body, box, Vector3(0, -0.055, 0.165), Vector3(0.06, 0.012, 0.15), Vector3(0.4, 0, 0))
	for sx: float in [-1.0, 1.0]:
		# angelegter Flügel und ausgebreiteter Flügel (nur im Flug sichtbar)
		var fold: MeshInstance3D = part.call(body, s, Vector3(sx * 0.055, 0.004, 0.035), Vector3(0.018, 0.05, 0.15), Vector3(0.42, 0, 0))
		fold.name = "FoldL" if sx < 0 else "FoldR"
		var wing := Node3D.new()
		wing.name = "WingL" if sx < 0 else "WingR"
		wing.position = Vector3(sx * 0.04, 0.03, 0)
		wing.visible = false
		body.add_child(wing)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a := [Vector3(0, 0, -0.07), Vector3(sx * 0.22, 0.01, -0.09), Vector3(sx * 0.42, 0.0, 0.0), Vector3(sx * 0.36, 0, 0.05), Vector3(sx * 0.2, 0, 0.1), Vector3(0, 0, 0.1)]
		for i in range(1, 5):
			for v: Vector3 in [a[0], a[i], a[i + 1]]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
		part.call(wing, st.commit(), Vector3.ZERO, Vector3.ONE)
		var leg := part.call(n, box, Vector3(sx * 0.025, 0.045, 0.01), Vector3(0.007, 0.09, 0.007)) as MeshInstance3D
		leg.name = "LegL" if sx < 0 else "LegR"
	return n


static func crow_fly(n: Node3D, flying: bool, flap: float = 0.0) -> void:
	for s: String in ["L", "R"]:
		(n.get_node("Body/Fold" + s) as Node3D).visible = not flying
		(n.get_node("Leg" + s) as Node3D).visible = not flying
		var w := n.get_node("Body/Wing" + s) as Node3D
		w.visible = flying
		w.rotation.z = (flap if s == "R" else -flap)


## Sitzplatz suchen: oben auf etwas Gebautem (Dach, Zaun, Mauer), nicht im Baum, nicht zu nah.
func perch(pp: Vector3) -> Vector3:
	var c := _sec("crows")
	var dist: Array = c.get("distance", [12, 34])
	var space := get_world_3d().direct_space_state
	for i in 26:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(float(dist[0]), float(dist[1]))
		var x := pp.x + cos(a) * d
		var z := pp.z + sin(a) * d
		if Stealth.canopy(Vector3(x, pp.y, z)) > 0.12:
			continue
		var g := Terrain.height_at(x, z)
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, g + 14.0, z), Vector3(x, g + 0.75, z))
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit["normal"] as Vector3).y < 0.72 or not (hit["collider"] is StaticBody3D):
			continue
		return hit["position"]
	return Vector3.INF


func spawn_crows(forced: bool = false) -> int:
	var c := _sec("crows")
	var pp := _player.global_position
	var first := perch(pp)
	if first == Vector3.INF:
		return 0
	var cnt: Array = c.get("count", [1, 4])
	var from := first + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized() * 45.0 + Vector3(0, 22, 0)
	var made := 0
	for i in _rng.randi_range(int(cnt[0]), int(cnt[1])):
		var spot := first
		if i > 0:
			# Nachbarn suchen sich eigene Plätze ganz in der Nähe
			var q := PhysicsRayQueryParameters3D.create(first + Vector3(_rng.randf_range(-2.2, 2.2), 3.0, _rng.randf_range(-2.2, 2.2)), Vector3.ZERO)
			q.to = q.from - Vector3(0, 4.5, 0)
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty() or (hit["normal"] as Vector3).y < 0.72 or (hit["position"] as Vector3).y < Terrain.height_at(q.from.x, q.from.z) + 0.6:
				continue
			spot = hit["position"]
		var n := build_crow()
		add_child(n)
		n.global_position = spot if forced else from
		n.rotation.y = _rng.randf() * TAU
		crow_fly(n, not forced)
		_crows.append({"node": n, "mode": "sit" if forced else "come", "from": from + Vector3(i * 1.5, i * 0.7, 0), "to": spot, "t": -i * 0.8,
			"dur": 5.0, "stay": _rng.randf_range(30.0, 110.0), "act": _rng.randf_range(0.5, 3.0), "yaw": 0.0, "ph": _rng.randf() * TAU, "alert": _rng.randf_range(0.0, 0.7)})
		made += 1
	return made


func _update_crows(delta: float, pp: Vector3, outside: bool) -> void:
	var c := _sec("crows")
	_crow_t -= delta
	if _crow_t <= 0.0:
		var ev: Array = c.get("every_seconds", [25, 70])
		_crow_t = _rng.randf_range(float(ev[0]), float(ev[1]))
		var quiet := LiveDetails.current != null and LiveDetails.current._quiet()
		if outside and _crows.is_empty() and float(ev[1]) > 0.0 and not TimeManager.is_night() and not quiet and WorldState.weather != "storm":
			spawn_crows()
	var shy := float(c.get("shy_distance", 8.5)) * (1.5 if _player.velocity.length() > 4.0 else 1.0)
	for d: Dictionary in _crows.duplicate():
		var n: Node3D = d["node"]
		d["t"] = float(d["t"]) + delta
		var t := float(d["t"])
		match String(d["mode"]):
			"come", "go":
				if t < 0.0:
					continue
				var k := clampf(t / float(d["dur"]), 0.0, 1.0)
				var a: Vector3 = d["from"]
				var b: Vector3 = d["to"]
				var go := String(d["mode"]) == "go"
				var e := k * k if go else 1.0 - (1.0 - k) * (1.0 - k)
				var pos := a.lerp(b, e) + Vector3(0, sin(k * PI) * (1.5 if go else -1.5), 0)
				var dir := pos - n.global_position
				n.global_position = pos
				if Vector2(dir.x, dir.z).length() > 0.001:
					n.rotation = Vector3(0, atan2(-dir.x, -dir.z), 0)
				# schlagen, dazwischen gleiten; beim Abheben heftig
				var beat := 11.0 if (go and k < 0.4) or (not go and k > 0.8) else 6.5
				var glide := 0.25 if not go and fmod(t, 2.6) > 1.7 and k < 0.8 else 1.0
				crow_fly(n, true, sin(_t * beat + float(d["ph"])) * 0.75 * glide + 0.15)
				if k >= 1.0:
					if go:
						n.queue_free()
						_crows.erase(d)
					else:
						d["mode"] = "sit"
						d["t"] = 0.0
						crow_fly(n, false)
			"sit":
				var near := n.global_position.distance_to(pp)
				if near < shy:
					d["alert"] = float(d["alert"]) - delta
				if (near < shy and float(d["alert"]) <= 0.0) or t > float(d["stay"]) or near > 95.0 or TimeManager.is_night():
					var away := n.global_position - pp
					away.y = 0.0
					away = away.normalized().rotated(Vector3.UP, _rng.randf_range(-0.7, 0.7))
					d["mode"] = "go"
					d["t"] = 0.0
					d["dur"] = 6.5
					d["from"] = n.global_position
					d["to"] = n.global_position + away * 60.0 + Vector3(0, 24, 0)
					if near < shy and SoundBank.has_recording("crow"):
						SoundBank.play_at(self, "crow", n.global_position, -4.0)
					continue
				d["act"] = float(d["act"]) - delta
				var head := n.get_node("Body/Head") as Node3D
				if float(d["act"]) <= 0.0:
					d["act"] = _rng.randf_range(0.6, 3.5)
					d["yaw"] = _rng.randf_range(-1.2, 1.2)
					if _rng.randf() < 0.22:
						d["hop"] = 0.28
						n.rotation.y += _rng.randf_range(-0.8, 0.8)
				head.rotation.y = lerp_angle(head.rotation.y, float(d["yaw"]), clampf(delta * 14.0, 0.0, 1.0))   # ruckartig wie echte Vögel
				var hop := float(d.get("hop", 0.0))
				if hop > 0.0:
					d["hop"] = hop - delta
					n.global_position.y = (d["to"] as Vector3).y + maxf(sin((1.0 - hop / 0.28) * PI), 0.0) * 0.06
				(n.get_node("Body") as Node3D).rotation.x = sin(_t * 1.3 + float(d["ph"])) * 0.03


func crows_count() -> int:
	return _crows.size()
