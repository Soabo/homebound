class_name CollectorDirector
extends Node
## Wann der Sammler unterwegs ist (Kind des ThreatDirectors, Werte ThreatConfig „Sammler“). Christian 24.12.2026.
## Je Tag wird einmal gewürfelt, ob auf einem langen Marsch etwas geschieht – und wenn ja, was:
##   nothing – der Wald wird still, in der Ferne rieselt Schnee aus Kronen, es knarrt … und das war's
##   pass    – er zieht mit seiner Reihe in der Ferne vorbei (das erste Mal immer)
##   hunt    – er kommt auf der eigenen Spur (höchstens alle collector_gap_days Tage)
## Alle drei fangen genau gleich an (`start_signs`), damit man es nicht lernen kann.

static var current: CollectorDirector

var td: Node
var auto := true
var lost := false                   ## man weiß nicht, wo man ist (Karte ohne eigenen Pfeil)
var met: int = 0                    ## wie oft schon gesehen (0 = noch nie)
var last_hunt_day: int = -100
var taken: int = 0
var _day := -1
var _plan := ""                     ## "" | nothing | pass | hunt
var _need := 0.0                    ## so viele Meter muss man heute noch draußen gehen
var _prev := Vector3.INF
var _rng := RandomNumberGenerator.new()
var _signs_t := -1.0                ## laufende Vorzeichen (Sekunden)
var _signs_at := Vector3.INF
var _signs_dir := Vector3.ZERO
var _signs_next := 0.0
var _kind := ""
var _check := 0.0


func _ready() -> void:
	current = self
	_rng.randomize()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night-test") or a.begins_with("--walk-test") or a.begins_with("--screenshot-tour"):
			auto = false


func _exit_tree() -> void:
	if current == self:
		current = null


func cfg() -> ThreatConfig:
	return td.get("config") as ThreatConfig


func get_state() -> Dictionary:
	return {"lost": lost, "met": met, "last_hunt": last_hunt_day, "taken": taken, "day": _day, "plan": _plan, "need": _need}


func set_state(s: Dictionary) -> void:
	lost = bool(s.get("lost", false))
	met = int(s.get("met", 0))
	last_hunt_day = int(s.get("last_hunt", -100))
	taken = int(s.get("taken", 0))
	_day = int(s.get("day", -1))
	_plan = String(s.get("plan", ""))
	_need = float(s.get("need", 0.0))
	_prev = Vector3.INF
	_signs_t = -1.0


static func note_taken() -> void:
	if current:
		current.lost = true
		current.taken += 1
	Tasks.flag("collector_taken")


static func is_lost() -> bool:
	return current != null and current.lost


static func active(tree: SceneTree) -> bool:
	return not tree.get_nodes_in_group("collector").is_empty() or not tree.get_nodes_in_group("collector_take").is_empty()


func roll_day() -> void:
	var c := cfg()
	_plan = ""
	if met == 0 and TimeManager.day >= c.collector_from_day:
		_plan = "pass"
		_need = _rng.randf_range(c.collector_first_walk_m.x, c.collector_first_walk_m.y)
		return
	if TimeManager.day < c.collector_from_day or _rng.randf() >= c.collector_day_chance:
		return
	_plan = roll_kind()
	_need = _rng.randf_range(c.collector_walk_m.x, c.collector_walk_m.y)


## Was wird daraus? Vor der ersten Begegnung nie eine Jagd.
func roll_kind() -> String:
	var c := cfg()
	var r := _rng.randf()
	if r < c.collector_nothing_share:
		return "nothing"
	if met == 0 or TimeManager.day - last_hunt_day < c.collector_gap_days:
		return "pass"
	return "pass" if r < c.collector_nothing_share + c.collector_pass_share else "hunt"


func _far_enough(p: Vector3) -> bool:
	return Vector2(p.x, p.z).length() > cfg().collector_home_m


func _blocked(pl: Player) -> bool:
	if GameState.dead or GameState.ending_lock or EventBus.sleeping or TimeManager.is_night() or pl.in_tent != null or pl.input_locked or pl.is_hidden():
		return true
	if TimeManager.config.night_start_hour - TimeManager.hour < 1.0 or active(get_tree()) or ShineDirector.active(get_tree()) or GlassDirector.active(get_tree()) or Collector.under_roof(pl):
		return true
	for g: String in ["mauler", "creature", "seeker", "schellenbalg", "watcher", "day_figure"]:
		if not get_tree().get_nodes_in_group(g).is_empty():
			return true
	return false


func _process(delta: float) -> void:
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null or not pl.is_inside_tree():
		return
	if lost:
		_check_found(pl)
	if _signs_t >= 0.0:
		_run_signs(delta, pl)
	if not auto or not GameState.in_game():
		return
	if TimeManager.day != _day:
		_day = TimeManager.day
		roll_day()
	if _plan == "" or _signs_t >= 0.0:
		return
	# gegangene Meter draußen, weit weg von der Hütte
	var p := pl.global_position
	if _prev != Vector3.INF:
		var d := Vector2(p.x - _prev.x, p.z - _prev.z).length()
		if d < 3.0 and _far_enough(p):
			_need -= d
	_prev = p
	_check -= delta
	if _need > 0.0 or _check > 0.0:
		return
	_check = 4.0
	if _blocked(pl) or not _far_enough(p) or WorldMap.tree_density(p.x, p.z, p.y) < cfg().collector_density:
		return
	if start(_plan):   # kein Platz gefunden: gleich noch einmal, nicht erst an einem anderen Tag
		_plan = ""


# --- Anfang (immer gleich) ------------------------------------------------------------------------------

## Los: erst die Vorzeichen, dann (je nach Art) er.
func start(kind: String) -> bool:
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null:
		return false
	_kind = kind
	var at := _hunt_spot(pl) if kind != "pass" else _pass_spot(pl)
	if at == Vector3.INF:
		return false
	_signs_at = at
	_signs_dir = (pl.global_position - at)
	_signs_dir.y = 0.0
	_signs_dir = _signs_dir.normalized()
	_signs_t = 0.0
	_signs_next = 2.5
	get_tree().call_group("nature_ambience", "silence_for", _rng.randf_range(45.0, 70.0))
	var scene := get_tree().current_scene
	if not SoundBank.play_rec(scene, "collector_far", at + Vector3(0, 6, 0), 0.0, 160.0):
		SoundBank.play_rec(scene, "tree_creak", at + Vector3(0, 6, 0), 4.0, 140.0)
	crown_snow(scene, at, _rng)
	if kind == "nothing":
		return true
	if kind == "pass":
		var side := Vector3(-_signs_dir.z, 0, _signs_dir.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var from := at - side * 45.0
		Collector.spawn(scene, from, at + side * 90.0, true)
	else:
		last_hunt_day = TimeManager.day
		Collector.spawn(scene, at, pl.global_position)
	print("[Sammler] ", kind, " bei ", at)
	return true


func _run_signs(delta: float, _pl: Player) -> void:
	_signs_t += delta
	if _signs_t > 34.0 or _kind != "nothing":
		_signs_t = -1.0   # ab hier macht er seine Geräusche selbst
		return
	# „nichts“: dieselben Zeichen ziehen ein Stück durch den Wald und hören auf
	_signs_at += _signs_dir.rotated(Vector3.UP, 0.5) * delta * 1.4
	_signs_next -= delta
	if _signs_next <= 0.0:
		_signs_next = _rng.randf_range(5.0, 11.0)
		crown_snow(get_tree().current_scene, _signs_at, _rng)


func _unseen(at: Vector3) -> bool:
	return Unease.current == null or not (Unease.current.sees(at + Vector3(0, 4.0, 0), 140.0) or Unease.current.sees(at + Vector3(0, 1.5, 0), 140.0))


func _ok_spot(p: Vector3) -> bool:
	var g := Terrain.height_at(p.x, p.z)
	var lim := WorldMap.limit() - 20.0
	return absf(p.x) < lim and absf(p.z) < lim and Vector2(p.x, p.z).length() > CollectorConfig.get_default().home_distance + 15.0 \
			and Terrain.water_level_at(p.x, p.z) < g - 0.1 and Terrain.road_distance(p.x, p.z) > 6.0


## Zum Jagen: neben der eigenen Spur, 70–90 m zurück. Ohne Spur irgendwo außer Sicht im Wald.
func _hunt_spot(pl: Player) -> Vector3:
	var c := CollectorConfig.get_default()
	var pp := pl.global_position
	var st := SnowTracks.current
	if st:
		var r := st.boots()
		for s in range(r.total - 1, maxi(r.total - SnowTracks.MAX, 0), -4):
			var at := r.at[posmod(s, SnowTracks.MAX)]
			var d := Vector2(at.x - pp.x, at.z - pp.z).length()
			if d < c.spawn_distance.x or d > c.spawn_distance.y or r.alpha[posmod(s, SnowTracks.MAX)] < 0.15:
				continue
			var p := at + Vector3(_rng.randf_range(-9.0, 9.0), 0, _rng.randf_range(-9.0, 9.0))
			if _ok_spot(p) and _unseen(p):
				return Vector3(p.x, Terrain.height_at(p.x, p.z), p.z)
	for i in 40:
		var a := _rng.randf() * TAU
		var p := pp + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(c.spawn_distance.x, c.spawn_distance.y)
		if _ok_spot(p) and _unseen(p) and WorldMap.tree_density(p.x, p.z, p.y) > 0.3:
			return Vector3(p.x, Terrain.height_at(p.x, p.z), p.z)
	return Vector3.INF


## Zum Vorbeiziehen: die Mitte seines Weges liegt 38–60 m vor einem, der Anfang außer Sicht.
func _pass_spot(pl: Player) -> Vector3:
	var fwd := -pl.global_basis.z
	for i in 40:
		var d := fwd.rotated(Vector3.UP, _rng.randf_range(-0.9, 0.9))
		var p := pl.global_position + d * _rng.randf_range(38.0, 60.0)
		if _ok_spot(p):
			return Vector3(p.x, Terrain.height_at(p.x, p.z), p.z)
	return Vector3.INF


## Schnee rieselt aus den Kronen, ein Stamm knarrt, Zweige knacken – so weit oben, dass man es zwischen den Bäumen sieht.
static func crown_snow(parent: Node, at: Vector3, rng: RandomNumberGenerator) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var g := Terrain.height_at(at.x, at.z)
	if WorldState.snow > 0.15:
		var p := CPUParticles3D.new()
		p.amount = 70
		p.lifetime = 4.5
		p.one_shot = true
		p.explosiveness = 0.72
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(1.6, 1.2, 1.6)
		p.direction = Vector3.DOWN
		p.spread = 14.0
		p.gravity = Vector3(0, -2.6, 0)
		p.initial_velocity_min = 0.2
		p.initial_velocity_max = 1.4
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.7
		var q := QuadMesh.new()
		q.size = Vector2(0.34, 0.34)
		var m := StandardMaterial3D.new()
		m.albedo_texture = ParticlesKit._soft_dot()
		m.albedo_color = Color(0.93, 0.95, 1.0, 0.5)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		q.material = m
		p.mesh = q
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(p)
		p.global_position = Vector3(at.x + rng.randf_range(-1.5, 1.5), g + rng.randf_range(6.0, 9.5), at.z + rng.randf_range(-1.5, 1.5))
		p.emitting = true
		p.get_tree().create_timer(6.0).timeout.connect(p.queue_free)
	var up := Vector3(at.x, g + 5.0, at.z)
	if rng.randf() < 0.55:
		SoundBank.play_rec(parent, "tree_creak", up, -2.0, 90.0)
	else:
		SoundBank.play_at(parent, "twig_snap", up - Vector3(0, 3.5, 0), -6.0, rng.randf_range(0.8, 1.0))


# --- Orientierung nach dem Aufwachen ---------------------------------------------------------------------

## Einen Weg, die Straße, einen Ort oder die Hütte gefunden: jetzt weiß man wieder, wo man ist.
func _check_found(pl: Player) -> void:
	if not get_tree().get_nodes_in_group("collector_take").is_empty():
		return
	var p := pl.global_position
	var c := CollectorConfig.get_default()
	var home := Vector2(p.x, p.z).length() < 70.0
	if home or WorldMap.trail_info(p.x, p.z).x < c.found_trail or Terrain.road_distance(p.x, p.z) < 4.0:
		lost = false
		return
	for id: String in WorldMap.places():
		if (WorldMap.places()[id]["pos"] as Vector2).distance_to(Vector2(p.x, p.z)) < c.found_place:
			lost = false
			return
