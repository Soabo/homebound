class_name OddGuests
extends Node3D
## Gäste, die niemand eingeladen hat (Christian 23.12.2026):
##   Der Schneemann – nach einer längeren Schneeperiode steht er eines Morgens einfach da und schaut zum Haus. Nach einer Nacht
##   ist es keiner mehr (Alien-Schneemann, gleicher Fleck). Noch später ist er weg.
##   Der Wolpertinger – ausgestopft über der Schank im Rasthaus (`StuffedWolpertinger`). Beim nächsten Besuch schaut er vielleicht
##   woanders hin, oder das Brett ist leer. Lebendig sitzt er im Wald (Zweifel „wolpertinger“) und auf der Wildkamera.
## Wie bei allen Zweifeln: keine Meldung, kein Gedanke, kein Körper, alles ändert sich nur ungesehen.
## Werte: data/threat/unease.json „snowman“ und „wolpertinger“.

static var current: OddGuests

enum { NONE, SNOWMAN, ALIEN }

var auto: bool = true            ## in Tests aus: `step()` von Hand
var stage: int = NONE
var since: int = 0               ## Tag, an dem dieser Zustand begann
var at := Vector3.ZERO
var yaw: float = 0.0
var snow_days: int = 0           ## Morgen in Folge mit geschlossener Schneedecke
var counted: int = -1
var next_day: int = 0            ## frühestens wieder an diesem Tag
var visits: int = 0              ## wie oft der Spieler schon vor dem ausgestopften stand
var pose: int = 0                ## 0 schaut in die Stube, 1/2 nach links/rechts, 3 Brett leer
var _near: bool = false          ## steht gerade davor (gesehen)
var _node: Node3D
var _tick: float = 1.0
var _unseen: float = 0.0
var _fear: Vector2 = Vector2.ZERO
var _seen: float = 0.0
var _rng := RandomNumberGenerator.new()


static func cfg(group: String) -> Dictionary:
	return Unease.data().get(group, {})


func persist_key() -> String:
	return "odd_guests"


func get_state() -> Dictionary:
	return {"stage": stage, "since": since, "at": [at.x, at.y, at.z], "yaw": yaw, "snow_days": snow_days, "counted": counted,
		"next": next_day, "visits": visits, "pose": pose}


func set_state(s: Dictionary) -> void:
	stage = int(s.get("stage", NONE))
	since = int(s.get("since", 0))
	var a: Array = s.get("at", [0, 0, 0])
	at = Vector3(float(a[0]), float(a[1]), float(a[2]))
	yaw = float(s.get("yaw", 0.0))
	snow_days = int(s.get("snow_days", 0))
	counted = int(s.get("counted", -1))
	next_day = int(s.get("next", 0))
	visits = int(s.get("visits", 0))
	pose = int(s.get("pose", 0))
	_near = false
	_show()
	_pose_stuffed()


func _ready() -> void:
	name = "OddGuests"
	current = self
	add_to_group("persistent")
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night-test") or a.begins_with("--walk-test") or a.begins_with("--screenshot-tour"):
			auto = false
	GameState.restore(self)


func _exit_tree() -> void:
	if current == self:
		current = null


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	if auto:
		step(0.5)


func step(dt: float) -> void:
	if Unease.current == null or get_tree().get_first_node_in_group("player") == null or GameState.dead:
		return
	_step_snowman(dt)
	_step_stuffed()


# --- Schneemann --------------------------------------------------------------------------------

## Sieht der Spieler diesen Fleck (Bauch oder Kopf), oder steht er direkt daneben?
func _watched(p: Vector3) -> bool:
	var u := Unease.current
	return u.player_pos().distance_to(p) < 5.0 or u.sees(p + Vector3(0, 0.7, 0)) or u.sees(p + Vector3(0, 1.5, 0))


func _step_snowman(dt: float) -> void:
	var c := cfg("snowman")
	var day := TimeManager.day
	var hour := TimeManager.hour
	# jeden Morgen einmal: liegt noch eine geschlossene Schneedecke?
	var fresh := false
	if hour >= float(c.get("morning_hour", 5.0)) and counted != day:
		counted = day
		snow_days = snow_days + 1 if WorldState.snow >= float(c.get("min_snow", 0.55)) else 0
		fresh = true
	if stage == NONE:
		if fresh and snow_days >= int(c.get("snow_days", 3)) and day >= next_day and hour < 12.0 \
				and not Tutorial.active() and _rng.randf() < float(c.get("chance", 0.5)):
			var p := find_spot()
			if p != Vector3.INF:
				_set_stage(SNOWMAN, p)
		return
	var seen := _watched(at)
	_unseen = 0.0 if seen else _unseen + dt
	if seen:
		_seen += dt
		if _fear.x > 0.0 and _seen > _fear.y:
			EventBus.fear_spike.emit(_fear.x)
			_fear = Vector2.ZERO
		return
	if WorldState.snow < float(c.get("melt_snow", 0.2)):
		_set_stage(NONE, at)
		return
	# erst in der nächsten Nacht (nach Mitternacht) ändert sich etwas
	var nights := day - since
	if stage == SNOWMAN:
		if nights >= int(c.get("nights_snowman", 1)) and hour >= float(c.get("change_hour", 1.0)):
			_set_stage(ALIEN, at)
	elif nights >= int(c.get("nights_alien", 2)) and hour >= float(c.get("change_hour", 1.0)):
		_set_stage(NONE, at)
	elif _unseen > float(c.get("turn_seconds", 25.0)):
		# wer eine Weile nicht hingesehen hat, dem schaut er hinterher
		var to := Unease.current.player_pos() - at
		yaw = atan2(to.x, to.z)
		if _node:
			_node.rotation.y = yaw


func _set_stage(s: int, p: Vector3) -> void:
	if s == SNOWMAN:
		var to := Vector3(clampf(p.x, -Cabin.HALF_X, Cabin.HALF_X), 0, clampf(p.z, -Cabin.HALF_Z, Cabin.HALF_Z)) - p
		yaw = atan2(to.x, to.z)
		at = p
	if s == NONE:
		var g: Array = cfg("snowman").get("again_days", [9, 16])
		next_day = TimeManager.day + _rng.randi_range(int(g[0]), int(g[1]))
	stage = s
	since = TimeManager.day
	_seen = 0.0
	_unseen = 0.0
	_fear = Unease.current.roll_fear() if s == ALIEN else Vector2.ZERO
	_show()
	print("[Zweifel] Schneemann: Zustand %d (Tag %d, %.1f Uhr)" % [s, TimeManager.day, TimeManager.hour])


func _show() -> void:
	if _node and is_instance_valid(_node):
		_node.queue_free()
	_node = null
	if stage == NONE:
		return
	_node = build_snowman(stage == ALIEN)
	add_child(_node)
	_node.global_position = at
	_node.rotation.y = yaw


static func build_snowman(alien: bool) -> Node3D:
	var n := Node3D.new()
	n.name = "Snowman"
	VehicleModel.build(n, "snowman_alien" if alien else "snowman", true)
	Unease.ghostify(n)
	return n


## Freier, gerade nicht einsehbarer Fleck am Haus (Liste in den Daten). Vector3.INF = keiner.
func find_spot() -> Vector3:
	var list: Array = (cfg("snowman").get("spots", []) as Array).duplicate()
	while not list.is_empty():
		var i := _rng.randi() % list.size()
		var s: Array = list[i]
		list.remove_at(i)
		var p := Vector3(float(s[0]), Terrain.height_at(float(s[0]), float(s[1])) - 0.03, float(s[1]))
		if spot_free(p) and not overgrown(p) and not _watched(p):
			return p
	return Vector3.INF


## Steht dort schon ein Gewächs der Talverwandlung? (hat keinen festen Körper; der Schneemann steckte darin, 27.12.)
func overgrown(p: Vector3) -> bool:
	for g in get_tree().current_scene.find_children("Patches", "Node3D", true, false):
		for c in g.get_children():
			if c is Node3D and Vector2((c as Node3D).global_position.x - p.x, (c as Node3D).global_position.z - p.z).length() < 1.8:
				return true
	return false


## Nichts Festes im Weg (auch nichts, was der Spieler dort gebaut hat)?
func spot_free(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.75
	sh.height = 1.4
	q.shape = sh
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.1, 0))
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


# --- Der ausgestopfte Wolpertinger -----------------------------------------------------------------

## Ist sein Brett im Rasthaus gerade leer? Dann sitzt er eher im Wald.
static func stuffed_gone() -> bool:
	return current != null and current.pose == 3


func _stuffed() -> StuffedWolpertinger:
	return get_tree().get_first_node_in_group("stuffed_wolpertinger") as StuffedWolpertinger


func _pose_stuffed() -> void:
	var w := _stuffed()
	if w:
		w.show_pose(pose)


func _step_stuffed() -> void:
	var w := _stuffed()
	if w == null:
		return
	if w.pose != pose:
		w.show_pose(pose)
	var c := cfg("wolpertinger")
	var u := Unease.current
	var p := w.global_position + Vector3(0, 0.25, 0)
	var d := u.player_pos().distance_to(p)
	if not _near:
		if d < float(c.get("see_distance", 8.0)) and u.sees(p):
			_near = true
			visits += 1
		return
	if d > float(c.get("leave_distance", 28.0)) and not u.sees(p):
		_near = false
		roll_pose()


## Nach jedem Besuch, sobald man fort ist: schaut er woanders hin, ist er weg – oder ist alles wie immer?
func roll_pose() -> void:
	var c := cfg("wolpertinger")
	var r := _rng.randf()
	var gone := float(c.get("gone_chance", 0.3)) if visits >= int(c.get("gone_from_visit", 2)) else 0.0
	if r < gone:
		pose = 3
	elif r < gone + float(c.get("turn_chance", 0.45)):
		pose = 1 + _rng.randi() % 2
	else:
		pose = 0
	_pose_stuffed()
