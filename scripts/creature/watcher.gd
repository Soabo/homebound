class_name Watcher
extends Node3D
## Die Gestalt in der Ferne (Christian 18.12.2026). Steht reglos zwischen den Stämmen. Sieht man weg und wieder hin,
## steht sie näher. Sie greift nie an, macht keinen Ton, niemand kommentiert sie. Kommt man ihr zu nah oder hat sie
## ihre Schritte getan, ist sie beim nächsten Wegsehen fort. Werte: data/threat/unease.json „watcher“.
## Gruppe „watcher“: zieht dem Bild langsam die Farbe ab (FearConfig drain_groups), sonst nichts.

var unease: Unease
var moves_left: int = 3
var seen_time: float = 0.0
var unseen_time: float = 0.0
var ever_seen: bool = false
var fear := Vector2.ZERO           ## (Stärke, nach so vielen Sekunden Hinsehen) – 0 = der Indikator bleibt still
var _age: float = 0.0
var _tick: float = 0.0


static func cfg() -> Dictionary:
	return Unease.data().get("watcher", {})


static func spawn(u: Unease) -> Watcher:
	if not u.get_tree().get_nodes_in_group("watcher").is_empty() or (TimeManager.is_night() and not bool(cfg().get("at_night", false))):
		return null
	var r: Array = cfg().get("start_distance", [48.0, 72.0])
	var p := u.spot_outside(float(r[0]), float(r[1]), 1.3)
	if p == Vector3.INF:
		return null
	var w := Watcher.new()
	w.unease = u
	w.name = "Watcher"
	var mv: Array = cfg().get("moves", [2, 4])
	w.moves_left = randi_range(int(mv[0]), int(mv[1]))
	w.add_child(Unease.figure())
	w.add_to_group("watcher")
	w.fear = u.roll_fear()
	u.get_tree().current_scene.add_child(w)
	w.global_position = p
	w._face()
	if u.sees(w.head()):
		u._fade_in(w, 6.0)
	return w


func head() -> Vector3:
	return global_position + Vector3(0, 1.6, 0)


func _face() -> void:
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl:
		var to := pl.global_position - global_position
		rotation.y = atan2(to.x, to.z)


func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	var dt := 0.15 - _tick
	_tick = 0.15
	_age += dt
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null or unease == null:
		queue_free()
		return
	var c := cfg()
	var seen := unease.sees(head(), 130.0)
	var d := global_position.distance_to(pl.global_position)
	if seen:
		seen_time += dt
		unseen_time = 0.0
		if seen_time > 0.5:
			ever_seen = true
		# Angstindikator: nur manchmal, verzögert (Unease.roll_fear beim Erscheinen)
		if fear.x > 0.0 and seen_time >= fear.y:
			EventBus.fear_spike.emit(fear.x)
			fear = Vector2.ZERO
		return
	unseen_time += dt
	# nie bemerkt: irgendwann geht sie wieder. Bei Nacht, im Haus, im Zelt: weg.
	if (not ever_seen and _age > float(c.get("timeout_seconds", 240.0))) or pl.in_tent != null \
			or (TimeManager.is_night() and not bool(c.get("at_night", false))):
		queue_free()
		return
	if not ever_seen or unseen_time < float(c.get("look_away_seconds", 1.3)):
		return
	# man hat weggesehen
	if moves_left <= 0 or d < float(c.get("vanish_distance", 13.0)):
		queue_free()
		return
	var step: Array = c.get("step", [9.0, 17.0])
	var want := maxf(float(c.get("closest", 15.0)), d - randf_range(float(step[0]), float(step[1])))
	var to := (global_position - pl.global_position)
	to.y = 0.0
	for i in 10:
		var dir := to.normalized().rotated(Vector3.UP, randf_range(-0.22, 0.22))
		var p := pl.global_position + dir * want
		p.y = Terrain.height_at(p.x, p.z)
		if Terrain.water_level_at(p.x, p.z) > p.y - 0.05 or Cabin.in_footprint(p.x, p.z, 1.5):
			continue
		if unease.sees(p + Vector3(0, 1.6, 0), 130.0):
			continue   # nur ungesehen umstellen
		global_position = p
		_face()
		moves_left -= 1
		seen_time = 0.0
		unseen_time = 0.0
		ever_seen = false
		_age = 0.0
		return
