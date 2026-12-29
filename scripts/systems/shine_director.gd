class_name ShineDirector
extends Node
## Wann der Schein da ist (Kind des ThreatDirectors, Werte ThreatConfig „Schein“). Christian 25.12.2026: beides, aber gestaffelt –
## erst nur weit weg im Wald (harmlos), später näher, im Haus selten und erst in der zweiten Hälfte des Spiels.
## Harmloses und Echtes fängt gleich an: eine ferne Säule, die nur wieder ausgeht; Mondlicht am falschen Fenster, das nur daliegt.

static var current: ShineDirector

var td: Node
var auto := true
var seen: int = 0                   ## an wie vielen Tagen schon gesehen
var taken: int = 0
var last_real_day: int = -100
var last_house_night: int = -100
var patches: Array = []             ## [{x, z, day}] Kreise ohne Schnee
var touch: ShineTouch
var _seen_day := -1
var _day := -1
var _plan := ""                     ## "" | far | near
var _need := 0.0                    ## so viele Sekunden muss man heute noch draußen sein
var _check := 0.0
var _nodes: Array[Node3D] = []
var _nodes_for: Node = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	current = self
	_rng.randomize()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	touch = ShineTouch.new()
	add_child(touch)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night-test") or a.begins_with("--walk-test") or a.begins_with("--screenshot-tour"):
			auto = false


func _exit_tree() -> void:
	if current == self:
		current = null


func cfg() -> ThreatConfig:
	return td.get("config") as ThreatConfig


func get_state() -> Dictionary:
	return {"seen": seen, "taken": taken, "last_real": last_real_day, "last_house": last_house_night, "patches": patches.duplicate(true),
		"day": _day, "plan": _plan, "need": _need, "seen_day": _seen_day}


func set_state(s: Dictionary) -> void:
	seen = int(s.get("seen", 0))
	taken = int(s.get("taken", 0))
	last_real_day = int(s.get("last_real", -100))
	last_house_night = int(s.get("last_house", -100))
	patches = (s.get("patches", []) as Array).duplicate(true)
	_day = int(s.get("day", -1))
	_plan = String(s.get("plan", ""))
	_need = float(s.get("need", 0.0))
	_seen_day = int(s.get("seen_day", -1))
	_nodes_for = null


static func note_seen() -> void:
	if current and current._seen_day != TimeManager.day:
		current._seen_day = TimeManager.day
		current.seen += 1


static func note_taken() -> void:
	if current:
		current.taken += 1
	Tasks.flag("shine_taken")


static func active(tree: SceneTree) -> bool:
	return not tree.get_nodes_in_group("shine").is_empty() or ShineTouch.busy()


# --- Würfeln ---------------------------------------------------------------------------------------------------------

func roll_day() -> void:
	var c := cfg()
	_plan = ""
	if seen == 0 and TimeManager.day >= c.shine_from_day:
		_plan = "far"
		_need = _rng.randf_range(c.shine_first_seconds.x, c.shine_first_seconds.y)
		return
	if TimeManager.day < c.shine_from_day or _rng.randf() >= c.shine_day_chance:
		return
	_plan = roll_kind()
	_need = _rng.randf_range(c.shine_outside_seconds.x, c.shine_outside_seconds.y)


## Vor der ersten Sichtung und in den ersten Tagen immer nur fern.
func roll_kind() -> String:
	var c := cfg()
	if seen == 0 or TimeManager.day < c.shine_near_from_day or TimeManager.day - last_real_day < c.shine_gap_days:
		return "far"
	return "near" if _rng.randf() < c.shine_near_share else "far"


## Heute Nacht im Haus? "" | harmless | real (ruft der ThreatDirector beim Planen der Nacht)
func roll_house(night_day: int) -> String:
	var c := cfg()
	if Story.phase < c.shine_house_harmless_phase or night_day - last_house_night < c.shine_house_gap or _rng.randf() >= c.shine_house_chance:
		return ""
	last_house_night = night_day
	if Story.phase < c.shine_house_phase or _rng.randf() < c.shine_house_harmless_share:
		return "harmless"
	return "real"


func _dark_enough() -> bool:
	return TimeManager.is_night() or TimeManager.hour >= cfg().shine_from_hour


func _blocked(pl: Player) -> bool:
	if GameState.dead or GameState.ending_lock or EventBus.sleeping or Story.ending_running or pl.in_tent != null or pl.grabbed_by != null or pl.is_hidden():
		return true
	if bool(td.call("siege_planned")) or SiegeNight.current != null or active(get_tree()) or CollectorDirector.active(get_tree()) or GlassDirector.active(get_tree()) or RootChamber.is_inside(pl.global_position):
		return true
	for g: String in ["mauler", "creature", "seeker", "schellenbalg"]:
		if not get_tree().get_nodes_in_group(g).is_empty():
			return true
	return false


func _process(delta: float) -> void:
	_sync_patches()
	if not auto or not GameState.in_game():
		return
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null or not pl.is_inside_tree():
		return
	if TimeManager.day != _day:
		_day = TimeManager.day
		roll_day()
	if _plan == "":
		return
	var p := pl.global_position
	if Cabin.is_inside(p) or Shed.is_inside(p):
		return
	_need -= delta   # zählt den ganzen Tag; vorher erst ab 14 Uhr, dann reichte die Zeit bis zum Abend fast nie
	_check -= delta
	if _need > 0.0 or _check > 0.0 or not _dark_enough():
		return
	_check = 3.0
	if _blocked(pl) or (_plan == "near" and Vector2(p.x, p.z).length() < cfg().shine_home_m):
		return
	if start(_plan):
		if seen == 0:
			_need = 90.0   # übersehen? dann am selben Tag noch einmal
		else:
			_plan = ""


# --- Erscheinen ---------------------------------------------------------------------------------------------------------

func start(kind: String) -> bool:
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null:
		return false
	var near := kind == "near"
	var at := _spot(pl, near)
	if at == Vector3.INF:
		return false
	if near:
		last_real_day = TimeManager.day
	var s := ShinePillar.spawn(get_tree().current_scene, at, not near, _rng.randf() < ShineConfig.get_default().figure_chance)
	_common_start(at)
	print("[Schein] ", kind, " bei ", s.global_position)
	return true


## Bei allen gleich: manchmal wird der Wald still, manchmal nicht.
func _common_start(at: Vector3) -> void:
	if _rng.randf() < 0.5:
		get_tree().call_group("nature_ambience", "silence_for", _rng.randf_range(20.0, 45.0), false)
	# der Huscher mag ihn nicht
	for s in get_tree().get_nodes_in_group("scurrier"):
		if (s as Node3D).global_position.distance_to(at) < 90.0:
			s.call("leave")


## Ein Ort außerhalb des Blickfelds, aber nicht weit daneben – man dreht den Kopf, und sie steht da.
func _spot(pl: Player, near: bool) -> Vector3:
	var c := cfg()
	var ring := c.shine_near_m if near else c.shine_far_m
	var fwd := -pl.global_basis.z
	var home := ShineConfig.get_default().home_distance + 25.0
	for i in 60:
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var d := fwd.rotated(Vector3.UP, side * _rng.randf_range(0.85, 1.7)) * _rng.randf_range(ring.x, ring.y)
		var p := pl.global_position + d
		p.y = Terrain.height_at(p.x, p.z)
		var lim := WorldMap.limit() - 25.0
		if absf(p.x) > lim or absf(p.z) > lim or Vector2(p.x, p.z).length() < home or Terrain.water_level_at(p.x, p.z) > p.y - 0.1:
			continue
		if ShinePillar.crowns_at(p) >= 2 or pl.camera.is_position_in_frustum(p + Vector3(0, 6, 0)) or pl.camera.is_position_in_frustum(p + Vector3(0, 1, 0)):
			continue
		return p
	return Vector3.INF


## Ereignis „shine:harmless“ / „shine:real“ des ThreatDirectors. Ist man nicht wach daheim, wartet es.
func start_house(kind: String) -> bool:
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null or _blocked(pl) or not Cabin.is_inside(pl.global_position) or Cabin.in_cellar(pl.global_position) or pl.global_position.y > Cabin.WALL_TOP - 0.3:
		return false
	var s := ShineHouse.spawn(get_tree().current_scene, kind != "real")
	if s == null:
		return false
	_common_start(pl.global_position)
	print("[Schein] im Haus: ", kind)
	return true


# --- Kreise ohne Schnee ----------------------------------------------------------------------------------------------------

static func mark(at: Vector3) -> void:
	if current == null or at == Vector3.INF:
		return
	current.patches.append({"x": at.x, "z": at.z, "day": TimeManager.get_total_hours() / 24.0})
	while current.patches.size() > 8:
		current.patches.pop_front()
	current._nodes_for = null


func _sync_patches() -> void:
	var scene := get_tree().current_scene
	if scene == null or scene == _nodes_for or scene.get_node_or_null("Terrain") == null:
		return
	_nodes_for = scene
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	var c := ShineConfig.get_default()
	var now := TimeManager.get_total_hours() / 24.0
	patches = patches.filter(func(d: Dictionary) -> bool: return now - float(d["day"]) < c.patch_days)
	for d: Dictionary in patches:
		var n := build_patch(Vector3(float(d["x"]), 0, float(d["z"])), c.patch_radius)
		scene.add_child(n)
		_nodes.append(n)


static func build_patch(at: Vector3, r: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := 4
	const SEG := 32
	var base := Terrain.height_at(at.x, at.z)
	var pts: Array[Vector3] = []
	for i in RINGS + 1:
		for k in SEG:
			var a := TAU * k / SEG
			var rr := r * i / RINGS
			var q := at + Vector3(cos(a) * rr, 0, sin(a) * rr)
			pts.append(Vector3(q.x - at.x, float(SnowTracks.ground(q)[0]) - base + 0.022, q.z - at.z))
	for i in RINGS:
		for k in SEG:
			var a := i * SEG + k
			var b := i * SEG + (k + 1) % SEG
			for j: int in [a, a + SEG, b, b, a + SEG, b + SEG]:
				st.set_uv(Vector2(pts[j].x, pts[j].z) / (r * 2.0) + Vector2(0.5, 0.5))
				st.set_normal(Vector3.UP)
				st.add_vertex(pts[j])
	var mi := MeshInstance3D.new()
	mi.name = "ShinePatch"
	mi.add_to_group("shine_patch")
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/shine_patch.gdshader")
	m.set_shader_parameter("photo_col", load("res://assets/textures/ground/ground_color_array.jpg"))
	m.set_shader_parameter("photo_nrm", load("res://assets/textures/ground/ground_normal_array.jpg"))
	m.render_priority = -19
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	mi.position = Vector3(at.x, base, at.z)
	return mi
