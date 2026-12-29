class_name LastNights
extends Node3D
## Endspurt (Schacht offen): die letzten Nächte steigern sich sichtbar. Christian 29.12.2026 („Phase 4 und 5 prüfen und ausbauen“):
## Bisher kündigten nur vier Sätze an, was kommt. Jetzt stehen nachts Wesen reglos im Wald und schauen alle zum Brunnen – jede Nacht
## mehr –, und die Erde bebt immer öfter. Beides tut nichts und wird nicht kommentiert. Werte: ThreatConfig „Endspurt“.

const WELL := Vector3(13.5, 0, -13.0)

static var current: LastNights

var auto := true
var watchers: Array = []        ## [{node: DayFigure, go: float}]
var quakes := 0
var _t := 0.0
var _quake := 90.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "LastNights"
	current = self
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night-test") or a.begins_with("--walk-test") or a.begins_with("--screenshot-tour"):
			auto = false


func _exit_tree() -> void:
	if current == self:
		current = null


## Wievielte Nacht seit dem Öffnen (0 = dieselbe), -1 = Schacht zu
static func night() -> int:
	return -1 if Story.shaft_open_day < 0 else clampi(TimeManager.day - Story.shaft_open_day, 0, Story.endgame_nights())


static func wanted() -> int:
	var n := night()
	if n < 0 or Story.ending_running or SiegeNight.current != null or not TimeManager.is_night():
		return 0
	var c: PackedInt32Array = ThreatDirector.config.endgame_watchers
	return c[mini(n, c.size() - 1)]


func _sees(p: Vector3) -> bool:
	return Unease.current != null and Unease.current.sees(p + Vector3(0, 1.0, 0), 90.0)


func _process(delta: float) -> void:
	for w: Dictionary in watchers:
		_step(w, delta)
	if not auto or not GameState.in_game():
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.7
		update_watchers()
	if night() >= 0 and not Story.ending_running and not GameState.dead and not EventBus.sleeping:
		_quake -= delta
		if _quake <= 0.0:
			quake()


# --- Die, die zum Brunnen schauen ----------------------------------------------------------------------

## Höchstens einer kommt oder geht je Takt, und nur ungesehen.
func update_watchers() -> void:
	watchers = watchers.filter(func(w: Dictionary) -> bool: return is_instance_valid(w["node"]))
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null:
		return
	if watchers.size() > wanted():
		for w: Dictionary in watchers:
			if not _sees((w["node"] as Node3D).global_position):
				(w["node"] as Node3D).queue_free()
				watchers.erase(w)
				return
	elif watchers.size() < wanted():
		var p := find_spot(pl.global_position)
		if p != Vector3.INF:
			add_watcher(p)


func find_spot(from: Vector3) -> Vector3:
	for i in 20:
		var a := _rng.randf() * TAU
		var p := WELL + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(11.0, 30.0)
		p.y = Terrain.height_at(p.x, p.z)
		if Cabin.blocks_ground(p, 2.5) or p.distance_to(from) < 15.0 or Terrain.water_level_at(p.x, p.z) > p.y - 0.05 or Animal._blocked(p) or _sees(p):
			continue
		if watchers.any(func(w: Dictionary) -> bool: return (w["node"] as Node3D).global_position.distance_to(p) < 4.0):
			continue
		return p
	return Vector3.INF


func add_watcher(p: Vector3) -> DayFigure:
	var kinds := ["creature", "creature", "seeker", "scurrier"]
	var f := SiegeExtras.deco_figure(self, kinds[_rng.randi() % kinds.size()])
	f.name = "WellWatcher%d" % _rng.randi()
	f.global_position = p
	f.rotation.y = atan2(-(WELL.x - p.x), -(WELL.z - p.z))
	f._clip("idle" if f.what != "scurrier" else "crouch")
	watchers.append({"node": f, "go": -1.0})
	return f


## Steht. Kommt man nah heran, dreht es langsam den Körper – und ist dann fort, so schnell es kann.
func _step(w: Dictionary, delta: float) -> void:
	var f := w["node"] as DayFigure
	if not is_instance_valid(f):
		return
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null:
		return
	var to := pl.global_position - f.global_position
	to.y = 0.0
	if float(w["go"]) >= 0.0:
		w["go"] = float(w["go"]) + delta
		f._run(-to, 6.0, delta)
		if float(w["go"]) > 7.0 or (float(w["go"]) > 1.0 and not _sees(f.global_position)):
			f.queue_free()
	elif to.length() < 6.5:
		w["go"] = 0.0
		f._clip("run", 6.0)
	elif to.length() < 11.0:
		f._face_dir(to, delta, 0.8)


# --- Beben ------------------------------------------------------------------------------------------------

func quake() -> void:
	var c := ThreatDirector.config
	var k := clampf(float(maxi(night(), 0)) / float(Story.endgame_nights()), 0.0, 1.0)
	var gap := c.endgame_quake_first.lerp(c.endgame_quake_last, k)
	_quake = _rng.randf_range(gap.x, gap.y)
	quakes += 1
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null:
		return
	var scene := get_tree().current_scene
	var p := pl.global_position
	SoundBank.play_at(scene, "thunder", p + Vector3(0, -3.0, 0), lerpf(-12.0, -3.0, k), 0.45)
	EventBus.screen_shake.emit(lerpf(0.12, 0.4, k))
	get_tree().call_group("nature_ambience", "silence_for", _rng.randf_range(12.0, 25.0))
	for lamp in get_tree().get_nodes_in_group("lamp"):
		lamp.call("flicker", _rng.randf_range(1.0, 2.5))
	if Cabin.is_inside(p):
		for i in 1 + int(k * 3.0):
			var d := p + Vector3(_rng.randf_range(-1.6, 1.6), 0, _rng.randf_range(-1.6, 1.6))
			Fx.burst(scene, Vector3(d.x, Cabin.WALL_TOP - 0.1, d.z), "dust", Vector3.DOWN, 0.7)
		SoundBank.play_at(scene, "clatter", p + Vector3(_rng.randf_range(-3, 3), 0.5, _rng.randf_range(-3, 3)), lerpf(-16.0, -8.0, k), 0.9)
