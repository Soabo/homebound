class_name ShinePillar
extends Node3D
## Der Schein im Wald (Christian 25.12.2026): eine schmale, kalte Lichtsäule ohne Quelle. Sie wandert lautlos, in ihr steigt der Schnee
## nach oben, und manchmal steht jemand darin, den man daneben nicht sieht. Licht zieht sie an (Uhr-LED, Lagerfeuer); wer im Dunkeln
## steht, an dem zieht sie vorbei. Unter dichten Kronen, Dächern, im Gebüsch und im Versteck erreicht sie einen nicht.
## Kein echtes Licht (bewegte Scheinwerfer standen bei Christians Abstürzen im Verdacht): Netz mit Shader, Flocken, heller Fleck am Boden.

enum State { APPEAR, WANDER, DWELL, BLINK, FADE }

var cfg: ShineConfig = ShineConfig.get_default()
var state: State = State.APPEAR
var harmless := false               ## nur in der Ferne: kommt nicht näher
var glow := 0.0                     ## 0..1
var figure: Dictionary = {}
var figure_at := Vector3.INF
var attracted := ""                 ## "" | light | fire
var _t := 0.0
var _life := 60.0
var _dwell := 0.0
var _heading := Vector3.FORWARD
var _turn_t := 0.0
var _seen_t := 0.0
var _floor_t := 0.0
var _shade := 0.0
var _shade_t := 0.0
var _had_figure := false
var _mat: ShaderMaterial
var _floor: MeshInstance3D
var _floor_mat: ShaderMaterial
var _flakes: CPUParticles3D
var _rng := RandomNumberGenerator.new()


static func spawn(parent: Node, at: Vector3, far: bool, with_figure: bool) -> ShinePillar:
	var s := ShinePillar.new()
	s.harmless = far
	s.position = Vector3(at.x, Terrain.height_at(at.x, at.z), at.z)
	parent.add_child(s)
	if with_figure:
		s.place_figure()
	return s


func _ready() -> void:
	name = "ShinePillar"
	add_to_group("shine")
	_rng.randomize()
	var span := cfg.far_seconds if harmless else cfg.near_seconds
	_life = _rng.randf_range(span.x, span.y)
	_heading = Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
	var cyl := CylinderMesh.new()
	cyl.top_radius = cfg.radius * 0.9
	cyl.bottom_radius = cfg.radius
	cyl.height = cfg.height
	cyl.radial_segments = 28
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	var col := MeshInstance3D.new()
	col.name = "Column"
	col.mesh = cyl
	col.position.y = cfg.height * 0.5 - 1.0
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/shine_pillar.gdshader")
	_mat.render_priority = 2
	col.material_override = _mat
	add_child(col)
	_floor = MeshInstance3D.new()
	_floor.name = "Glow"
	_floor.mesh = ImmediateMesh.new()
	_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = load("res://shaders/shine_floor.gdshader")
	_floor_mat.set_shader_parameter("shape", 0)
	_floor.material_override = _floor_mat
	add_child(_floor)
	_flakes = _build_flakes()
	add_child(_flakes)
	_draw_floor()


## Schnee, der nach oben fällt.
func _build_flakes() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "RisingSnow"
	p.amount = 110
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(cfg.radius * 0.62, 2.2, cfg.radius * 0.62)
	p.position.y = 2.0
	p.direction = Vector3.UP
	p.spread = 6.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.45
	p.initial_velocity_max = 1.1
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.15, 0.8, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	p.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(0.03, 0.03)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ParticlesKit._soft_dot()
	m.albedo_color = Color(0.86, 0.93, 1.0, 0.95)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.render_priority = 3
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Heller Fleck, der dem Gelände folgt.
func _draw_floor() -> void:
	var im := _floor.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := cfg.radius * 2.6
	const RINGS := 4
	const SEG := 16
	var pts: Array[Vector3] = []
	for i in RINGS + 1:
		for k in SEG:
			var a := TAU * k / SEG
			var x := cos(a) * r * i / RINGS
			var z := sin(a) * r * i / RINGS
			pts.append(Vector3(x, float(SnowTracks.ground(global_position + Vector3(x, 0, z))[0]) - global_position.y + 0.04, z))
	for i in RINGS:
		for k in SEG:
			var a := i * SEG + k
			var b := i * SEG + (k + 1) % SEG
			for j: int in [a, b, a + SEG, b, b + SEG, a + SEG]:
				im.surface_set_uv(Vector2(pts[j].x, pts[j].z) / (r * 2.0) + Vector2(0.5, 0.5))
				im.surface_add_vertex(pts[j])
	im.surface_end()


# --- Jemand im Licht ---------------------------------------------------------------------------------------

## Ein Fremder oder ein Tier steht ein Stück voraus. Man sieht ihn nur, solange das Licht auf ihm liegt.
func place_figure() -> void:
	var at := Vector3.INF
	for i in 14:
		var d := _heading.rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * _rng.randf_range(5.0, 12.0)
		var p := global_position + d
		p.y = Terrain.height_at(p.x, p.z)
		if Terrain.water_level_at(p.x, p.z) < p.y - 0.05 and Vector2(p.x, p.z).length() > cfg.home_distance and crowns_at(p) < cfg.crowns:
			at = p
			break
	if at == Vector3.INF:
		return
	figure = CollectorRow.build_stranger(_rng.randi() % 4) if _rng.randf() < 0.75 else CollectorRow.build_animal("deer")
	var n: Node3D = figure["node"]
	n.top_level = true
	add_child(n)
	n.global_position = at
	n.rotation.y = _rng.randf() * TAU
	if figure["kind"] == "stranger":
		CollectorRow.pose_stranger(figure, 0.0, 0.0, 0.0)
	n.visible = false
	figure_at = at
	_had_figure = true
	# Spuren führen hinein – keine heraus
	var st := SnowTracks.current
	if st and figure["kind"] == "stranger" and SnowTracks.can_print(at):
		var from := Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
		var left := false
		for i in 15:
			var p := at + from * (0.35 + 0.62 * (14 - i))
			p.y = Terrain.height_at(p.x, p.z)
			left = not left
			if SnowTracks.can_print(p):
				var yaw := atan2(from.x, from.z)
				st.add_print(st.ring_for("stranger"), p + Vector3(cos(yaw), 0, -sin(yaw)) * (0.11 if left else -0.11), yaw, 1.0, left)


func _update_figure(delta: float) -> void:
	if figure.is_empty():
		return
	var n: Node3D = figure["node"]
	var d := Collector._flat(n.global_position - global_position).length()
	var lit := (1.0 - smoothstep(cfg.radius * 0.55, cfg.radius * 1.05, d)) * clampf(glow * 1.6, 0.0, 1.0)
	n.visible = lit > 0.02
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).transparency = 1.0 - lit
	if state != State.DWELL:
		return
	# er hebt den Kopf, dann lösen sich die Füße vom Boden
	var k := clampf(1.0 - _dwell / maxf(float(figure.get("dwell", 8.0)), 0.1), 0.0, 1.0)
	n.global_position.y = figure_at.y + cfg.figure_lift * smoothstep(0.35, 1.0, k)
	if figure["kind"] == "stranger":
		CollectorRow._bone(figure, "Head", Quaternion(Vector3.RIGHT, lerpf(float(figure["bow"]), -0.75, smoothstep(0.05, 0.5, k))))
	elif delta > 0.0:
		CollectorRow.pose_animal(figure, 0.0, 0.0, 0.0, delta, 1.0)


# --- Wohin ---------------------------------------------------------------------------------------------------

## Stämme im Umkreis von 3,2 m (nur draußen im großen Wald; im Tal 0).
static func crowns_at(p: Vector3) -> int:
	var tree := Engine.get_main_loop() as SceneTree
	var wf := tree.current_scene.get_node_or_null("WildForest") as WildForest if tree and tree.current_scene else null
	if wf == null:
		return 0
	var c := 0
	var key := Vector2i(floori(p.x / WildForest.CHUNK), floori(p.z / WildForest.CHUNK))
	for t: Dictionary in wf._trees(key):
		if Vector2(float(t["x"]) - p.x, float(t["z"]) - p.z).length_squared() < 10.24 and not TreeKit.is_young(t):
			c += 1
	return c


static func sheltered(pl: Player) -> bool:
	return pl.is_hidden() or pl.is_concealed() or pl.in_tent != null or Collector.under_roof(pl) \
			or crowns_at(pl.global_position) >= ShineConfig.get_default().crowns


## Was ihn gerade anzieht: eigenes Licht, sonst ein Feuer. INF = nichts.
func _lure() -> Vector3:
	attracted = ""
	if harmless:
		return Vector3.INF
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl and pl.light_shining() and pl.global_position.distance_to(global_position) < cfg.light_range and not Cabin.is_inside(pl.global_position):
		attracted = "light"
		Tasks.flag("shine_lit")
		return pl.global_position
	for f in get_tree().get_nodes_in_group("campfire"):
		if f.has_method("burning") and f.call("burning") and (f as Node3D).global_position.distance_to(global_position) < cfg.fire_range:
			attracted = "fire"
			return (f as Node3D).global_position
	return Vector3.INF


func _step(dir: Vector3, speed: float, delta: float) -> void:
	var p := global_position + dir * speed * delta
	if Vector2(p.x, p.z).length() < cfg.home_distance:
		end()
		return
	p.y = Terrain.height_at(p.x, p.z)
	var w := Terrain.water_level_at(p.x, p.z)
	p.y = maxf(p.y, w if w > -900.0 else p.y)
	global_position = p


func end() -> void:
	if state != State.FADE:
		state = State.FADE
		_t = 0.0


func _process(delta: float) -> void:
	_t += delta
	_life -= delta
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null or EventBus.sleeping or GameState.dead:
		queue_free()
		return
	match state:
		State.APPEAR:
			glow = move_toward(glow, 1.0, delta / 6.0)
			if glow >= 1.0:
				state = State.WANDER
		State.WANDER:
			glow = move_toward(glow, 1.0, delta / 3.0)
			_wander(delta)
			if _life <= 0.0 or (not harmless and Cabin.is_inside(pl.global_position)):
				end()
		State.DWELL:
			_dwell -= delta
			if _dwell <= 0.0:
				state = State.BLINK
				_t = 0.0
		State.BLINK:
			# auf einmal dunkel – und wer darin stand, ist nicht mehr da
			glow = move_toward(glow, 0.0, delta / 0.22)
			if _t > 1.6:
				if not figure.is_empty():
					(figure["node"] as Node3D).queue_free()
					figure = {}
					ShineDirector.mark(figure_at)
				state = State.WANDER if _life > 12.0 else State.FADE
				_t = 0.0
		State.FADE:
			glow = move_toward(glow, 0.0, delta / 4.0)
			if glow <= 0.0:
				if not _had_figure:
					ShineDirector.mark(global_position)
				queue_free()
				return
	_shade_t -= delta
	if _shade_t <= 0.0:
		_shade_t = 0.5
		_shade = 0.6 if crowns_at(global_position) >= cfg.crowns else 0.0
	_update_figure(delta)
	_draw(delta)
	_touch(pl, delta)
	_watch_seen(pl, delta)


func _wander(delta: float) -> void:
	var lure := _lure()
	if lure != Vector3.INF:
		var to := Collector._flat(lure - global_position)
		if to.length() > 0.15:
			_heading = _heading.slerp(to.normalized(), clampf(delta * 1.2, 0.0, 1.0)).normalized() if _heading.dot(to.normalized()) > -0.98 else to.normalized()
			_step(_heading, minf(cfg.speed_light if attracted == "light" else cfg.speed_fire, to.length() * 1.5), delta)
		return
	if not figure.is_empty():
		var to := Collector._flat(figure_at - global_position)
		if to.length() < 0.12:
			state = State.DWELL
			_dwell = _rng.randf_range(cfg.figure_seconds.x, cfg.figure_seconds.y)
			figure["dwell"] = _dwell
			_t = 0.0
			return
		_heading = to.normalized()
		_step(_heading, minf(cfg.speed_wander, to.length() + 0.1), delta)
		return
	_turn_t -= delta
	if _turn_t <= 0.0:
		_turn_t = _rng.randf_range(4.0, 9.0)
		_heading = _heading.rotated(Vector3.UP, _rng.randf_range(-0.9, 0.9))
		if harmless:
			# nie auf den Spieler zu
			var pl := get_tree().get_first_node_in_group("player") as Player
			var away := Collector._flat(global_position - pl.global_position).normalized()
			if _heading.dot(away) < -0.2:
				_heading = away.rotated(Vector3.UP, _rng.randf_range(-1.2, 1.2))
	# manchmal bleibt sie einfach stehen
	_step(_heading, cfg.speed_wander * smoothstep(-0.3, 0.4, sin(_t * 0.35)), delta)


func _draw(delta: float) -> void:
	var day := Stealth.daylight()
	var g := glow * lerpf(cfg.glow_night, cfg.glow_day, day) * (1.0 - _shade)
	_mat.set_shader_parameter("strength", g)
	_mat.set_shader_parameter("height", cfg.height)
	_floor_mat.set_shader_parameter("strength", glow * (1.0 - _shade) * lerpf(1.0, 0.35, day))
	_flakes.emitting = glow > 0.35
	_flakes.visible = glow > 0.12
	_floor_t -= delta
	if _floor_t <= 0.0 and state != State.DWELL:
		_floor_t = 0.12
		_draw_floor()


func _touch(pl: Player, delta: float) -> void:
	if harmless or glow < 0.5 or state in [State.FADE, State.BLINK]:
		return
	var d := Collector._flat(pl.global_position - global_position).length()
	if d > cfg.radius or absf(pl.global_position.y - global_position.y) > 6.0:
		return
	if sheltered(pl):
		Tasks.flag("shine_hidden")
		return
	ShineTouch.expose(1.0 - smoothstep(cfg.radius * 0.6, cfg.radius, d) * 0.6, delta, "out")


func _watch_seen(pl: Player, delta: float) -> void:
	if _seen_t < 0.0 or glow < 0.4:
		return
	if pl.camera.is_position_in_frustum(global_position + Vector3(0, 4, 0)) and Unease.current and Unease.current.sees(global_position + Vector3(0, 4, 0), 140.0):
		_seen_t += delta
		if _seen_t > 1.2:
			_seen_t = -1.0
			Tasks.flag("shine_seen")
			ShineDirector.note_seen()
