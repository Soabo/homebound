class_name ShineHouse
extends Node3D
## Der Schein im Haus (Christian 25.12.2026). Anfangs liegt nur Mondlicht auf den Dielen – durch ein Fenster, durch das der Mond gar nicht
## scheint. Dann wandert es: durchs Zimmer, durch die Ritzen der Bretter, unter der Haustür durch. Brennt Licht bei einem, kommt es heran;
## im Dunkeln zieht es seine Bahn. Stoff vor dem Fenster sperrt es aus. `harmless` = dasselbe Licht, das nur daliegt und wieder geht.
## Kein Schatten, kein Licht-Knoten: Bahn (LightShafts) und heller Fleck am Boden.

var cfg: ShineConfig = ShineConfig.get_default()
var harmless := false
var glow := 0.0
var aim := Vector3.ZERO            ## Mitte des Flecks am Boden
var source: Dictionary = {}         ## {kind win|door, node}
var dir := Vector3.DOWN
var corners: Array[Vector3] = []
var visited := 0
var _goal := Vector3.ZERO
var _t := 0.0
var _life := 60.0
var _still := 10.0
var _off := false                   ## blendet gerade aus (Fensterwechsel oder Ende)
var _gap := 0.0
var _last: Node = null
var _goal_t := 0.0
var _shaft: MeshInstance3D
var _patch: MeshInstance3D
var _mat: ShaderMaterial
var _rng := RandomNumberGenerator.new()


static func spawn(parent: Node, only_harmless: bool) -> ShineHouse:
	var s := ShineHouse.new()
	s.harmless = only_harmless
	parent.add_child(s)
	if s.source.is_empty() and not s._pick_source(true):
		s.queue_free()
		return null
	return s


func _ready() -> void:
	name = "ShineHouse"
	add_to_group("shine")
	_rng.randomize()
	_life = _rng.randf_range(cfg.house_seconds.x, cfg.house_seconds.y)
	_still = _rng.randf_range(cfg.still_seconds.x, cfg.still_seconds.y)
	_patch = MeshInstance3D.new()
	_patch.name = "FloorLight"
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	pm.subdivide_width = 6
	pm.subdivide_depth = 6
	_patch.mesh = pm
	_patch.custom_aabb = AABB(Vector3(-20, -3, -20), Vector3(40, 8, 40))
	_patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/shine_floor.gdshader")
	_mat.set_shader_parameter("shape", 1)
	_patch.material_override = _mat
	add_child(_patch)


static func _pl(tree: SceneTree) -> Player:
	return tree.get_first_node_in_group("player") as Player


# --- Durch welches Fenster? --------------------------------------------------------------------------------------

static func moon_dir() -> Vector3:
	var env := DayNightEnvironment.current
	return -env.moon.global_basis.z if env and env.moon and env.moon.visible else Vector3.ZERO


## Punkt innen vor der Öffnung, Blick ins Zimmer.
static func _mouth(s: Dictionary) -> Vector3:
	var n: Node3D = s["node"]
	if s["kind"] == "door":
		return Vector3(Cabin.front_door_x() + Cabin.FRONT_DOOR_W * 0.5, Cabin.FLOOR_Y, Cabin.HALF_Z - 0.16)
	var w := n as CabinWindow
	return w.to_global(Vector3(0, w.height * 0.5, -w.wall_thickness * 0.5 - 0.12))


static func _inward(s: Dictionary) -> Vector3:
	return Vector3(0, 0, -1) if s["kind"] == "door" else -(s["node"] as Node3D).global_basis.z.normalized()


## Keine Wand zwischen Öffnung und Punkt? Gemessen über den Möbeln und über den Türstürzen (2,25 m) – Durchgänge gelten als Wand.
func _room_clear(a: Vector3, b: Vector3) -> bool:
	var y := Cabin.FLOOR_Y + 2.25
	var q := PhysicsRayQueryParameters3D.create(Vector3(a.x, y, a.z), Vector3(b.x, y, b.z))
	var pl := _pl(get_tree())
	if pl:
		q.exclude = [pl.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _pick_source(first: bool) -> bool:
	var pl := _pl(get_tree())
	if pl == null:
		return false
	var opts: Array = []
	for w in get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow and not (w as CabinWindow).covered and Cabin.is_inside(_mouth({"kind": "win", "node": w})):
			opts.append({"kind": "win", "node": w})
	var cabin := get_tree().current_scene.get_node_or_null("Cabin") as Cabin
	if cabin and cabin.front_door and not first and not cabin.front_door.is_open:
		opts.append({"kind": "door", "node": cabin.front_door})
	var best := -1e9
	var pick: Dictionary = {}
	for s: Dictionary in opts:
		var m := _mouth(s)
		var score := -m.distance_to(pl.global_position) + _rng.randf_range(0.0, 1.5)
		if _room_clear(m, pl.global_position):
			score += 8.0
		if s["node"] == _last:
			score -= 6.0
		# nicht dort, wo gerade der echte Mond hereinscheint
		if s["kind"] == "win" and moon_dir().dot(_inward(s)) > 0.12:
			score -= 5.0
		if first and m.distance_to(pl.global_position) > 7.0:
			continue
		if score > best:
			best = score
			pick = s
	if pick.is_empty():
		return false
	source = pick
	_last = pick["node"]
	visited += 1
	_off = false
	var m := _mouth(source)
	aim = _reachable(m + _inward(source) * _rng.randf_range(1.0, 1.7) + _inward(source).cross(Vector3.UP) * _rng.randf_range(-0.5, 0.5))
	_goal = aim
	if _shaft:
		_shaft.queue_free()
		_shaft = null
	if source["kind"] == "win":
		var w := source["node"] as CabinWindow
		_shaft = LightShafts.build(w, w.width * 0.86, w.height * 0.86)
		_shaft.position = Vector3(0, w.height * 0.5, -w.wall_thickness * 0.5)
	return true


## Punkt so weit zurücknehmen, dass er im selben Zimmer und in Reichweite liegt.
func _reachable(p: Vector3) -> Vector3:
	var m := _mouth(source)
	var n := _inward(source)
	var v := Collector._flat(p - m)
	# nicht zu schräg an der Wand entlang, nicht direkt unter dem Fenster
	var depth := clampf(v.dot(n), 0.55, cfg.house_reach)
	var side := v - n * v.dot(n)
	side = side.limit_length(depth * 1.3)
	for k: float in [1.0, 0.8, 0.6, 0.42, 0.28]:
		var q := Vector3(m.x, Cabin.FLOOR_Y, m.z) + (n * depth + side) * k
		if _room_clear(m, q + (q - Vector3(m.x, q.y, m.z)).normalized() * 0.35):
			return q
	return Vector3(m.x, Cabin.FLOOR_Y, m.z) + n * 0.55


# --- Ablauf -----------------------------------------------------------------------------------------------------------

func end() -> void:
	_life = minf(_life, 0.0)


func _process(delta: float) -> void:
	_t += delta
	_life -= delta
	var pl := _pl(get_tree())
	if pl == null or GameState.dead or EventBus.sleeping or not TimeManager.is_night():
		queue_free()
		return
	if _life <= 0.0 or not Cabin.is_inside(pl.global_position) or Cabin.in_cellar(pl.global_position):
		_off = true
	if source["kind"] == "win" and (source["node"] as CabinWindow).covered:
		if not _off and glow > 0.2 and not harmless:
			Tasks.flag("shine_covered")
		_off = true
	if source["kind"] == "door" and (source["node"] as Door).is_open:
		_off = true
	glow = move_toward(glow, 0.0 if _off else 1.0, delta / (1.4 if _off else 5.0))
	if glow <= 0.0 and _off:
		_gap += delta
		if _life <= 0.0 or harmless or not Cabin.is_inside(pl.global_position):
			queue_free()
			return
		if _gap > 2.5:
			_gap = 0.0
			if not _pick_source(false):
				queue_free()
				return
	if not _off:
		_move(pl, delta)
	_draw(pl)
	if not harmless and glow > 0.5 and not _off and _t > 4.0:
		var k := touch_at(pl)
		if k > 0.0:
			ShineTouch.expose(k, delta, "home")


## Brennt bei ihm Licht (Uhr, Lampe, Feuer)?
static func lit(pl: Player) -> bool:
	return pl.light_shining() or Stealth.near_light(pl.get_tree(), pl.global_position, 4.5)


func _move(pl: Player, delta: float) -> void:
	if _t < _still or harmless:
		return
	var speed := cfg.house_wander
	var m := _mouth(source)
	if lit(pl) and not pl.is_hidden():
		if _room_clear(m, pl.global_position):
			_goal = _reachable(pl.global_position)
			speed = cfg.house_light
			Tasks.flag("shine_lit")
		else:
			# er ist nebenan: das Licht geht hier aus und liegt gleich darauf dort
			_goal_t += delta
			if _goal_t > 5.0:
				_goal_t = 0.0
				_off = true
			return
	else:
		_goal_t -= delta
		if _goal_t <= 0.0:
			_goal_t = _rng.randf_range(5.0, 9.0)
			var n := _inward(source)
			_goal = _reachable(m + n * _rng.randf_range(0.8, cfg.house_reach) + n.cross(Vector3.UP) * _rng.randf_range(-2.4, 2.4))
	aim = aim.move_toward(_goal, speed * delta)


func _quad() -> void:
	corners.clear()
	var y := Cabin.FLOOR_Y + 0.014
	if source["kind"] == "door":
		var m := _mouth(source)
		var v := Collector._flat(aim - m)
		var l := minf(v.length() + 0.5, cfg.door_reach) * smoothstep(0.0, 1.0, glow)
		var d := v.normalized() if v.length() > 0.05 else Vector3(0, 0, -1)
		var h := Cabin.FRONT_DOOR_W * 0.5
		var tip := Vector3(m.x, y, m.z) + d * l
		corners.assign([Vector3(m.x - h, y, m.z), Vector3(m.x + h, y, m.z), tip + Vector3(h * 1.7, 0, 0), tip - Vector3(h * 1.7, 0, 0)])
		dir = d
		return
	var w := source["node"] as CabinWindow
	var c := w.to_global(Vector3(0, w.height * 0.5, -w.wall_thickness * 0.5))
	dir = (aim - c).normalized()
	for q: Vector2 in [Vector2(-0.43, 0.93), Vector2(0.43, 0.93), Vector2(0.43, 0.07), Vector2(-0.43, 0.07)]:
		var o := w.to_global(Vector3(q.x * w.width, q.y * w.height, -w.wall_thickness * 0.5))
		corners.append(o + dir * ((o.y - y) / maxf(-dir.y, 0.05)))


func _draw(_player: Player) -> void:
	_quad()
	for i in 4:
		_mat.set_shader_parameter("c%d" % i, corners[i])
	var g := glow
	if source["kind"] == "win":
		var w := source["node"] as CabinWindow
		var boards := w.barricade > 0.0
		_mat.set_shader_parameter("shape", 1)
		_mat.set_shader_parameter("slits", 1.0 if boards else 0.0)
		if is_instance_valid(_shaft):
			var c := w.to_global(Vector3(0, w.height * 0.5, -w.wall_thickness * 0.5))
			LightShafts.set_shaft(_shaft, dir, c.distance_to(aim) + 0.3, Color(0.6, 0.73, 1.0), g * 0.16 * (0.3 if boards else 1.0))
	else:
		_mat.set_shader_parameter("shape", 2)
	_mat.set_shader_parameter("strength", g * cfg.house_glow)
	_patch.visible = g > 0.004


func _exit_tree() -> void:
	if is_instance_valid(_shaft):
		_shaft.queue_free()


## Wie viel Licht liegt auf ihm (0..1)? Füße, Hüfte, Kopf einzeln entlang der Strahlen zurück zum Fenster.
func touch_at(pl: Player) -> float:
	if pl.is_hidden() or corners.size() < 4:
		return 0.0
	var p := pl.global_position
	if source["kind"] == "door":
		var poly := PackedVector2Array()
		for c in corners:
			poly.append(Vector2(c.x, c.z))
		return 0.8 if absf(p.y - Cabin.FLOOR_Y) < 0.5 and Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), poly) else 0.0
	var w := source["node"] as CabinWindow
	if not _room_clear(_mouth(source), p):
		return 0.0
	var inv := w.global_transform.affine_inverse()
	var ld := inv.basis * dir
	var k := 0.0
	for h: float in [0.1, 0.9, 1.55]:
		var lp := inv * (p + Vector3(0, h, 0))
		var s := (lp.z + w.wall_thickness * 0.5) / ld.z if absf(ld.z) > 0.01 else -1.0
		if s <= 0.0:
			continue
		var q := lp - ld * s
		if absf(q.x) < w.width * 0.5 + 0.12 and q.y > -0.1 and q.y < w.height + 0.1:
			k += 0.34
	return minf(k * 1.4, 1.0) * (0.6 if w.barricade > 0.0 else 1.0)
