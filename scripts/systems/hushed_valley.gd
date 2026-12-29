class_name HushedValley
extends Node3D
## Phase 5, bevor der Schacht offen ist (Christian 29.12.2026: „Phase 4 und 5 ausbauen“): Bisher steigerte sich da nichts. Jetzt wird das
## Tal über `hush_days` Tage still: Vögel und Tiere werden weniger, einmal zieht ein Rudel fort, abends flackern alle Lampen zugleich,
## zuletzt die ersten leisen Beben. Nichts davon wird kommentiert. Werte: ThreatConfig „Endspurt“ (hush_*).

static var current: HushedValley

var auto := true
var _t := 0.0
var _quake := 300.0
var _flicker_day := -1
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "HushedValley"
	current = self
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night-test") or a.begins_with("--walk-test") or a.begins_with("--screenshot-tour"):
			auto = false


func _exit_tree() -> void:
	if current == self:
		current = null


## 0 = alles wie immer, 1 = ganz still
static func level() -> float:
	if Story.phase < 5:
		return 0.0
	if Story.shaft_open_day >= 0:
		return 1.0
	return clampf(float(TimeManager.day - Story.phase_day(5)) / ThreatDirector.config.hush_days, 0.0, 1.0)


## Faktor für alles, was lebt (Wildlife)
static func animals() -> float:
	return lerpf(1.0, ThreatDirector.config.hush_animals, level())


func _process(delta: float) -> void:
	if not auto or not GameState.in_game() or level() <= 0.0 or EventBus.sleeping or GameState.dead or Story.ending_running:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 4.0
		tick()
	if level() >= ThreatDirector.config.hush_quake_from and Story.shaft_open_day < 0 and SiegeNight.current == null and not ThreatDirector.peaceful():
		_quake -= delta
		if _quake <= 0.0 and LastNights.current:
			var g := ThreatDirector.config.hush_quake_gap
			_quake = _rng.randf_range(g.x, g.y)
			LastNights.current.quake()


func tick() -> void:
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null:
		return
	if not Tasks.flags.has("hush_exodus") and level() > 0.1 and not TimeManager.is_night() and not Cabin.is_inside(pl.global_position) \
			and pl.in_tent == null and _rng.randf() < 0.12:
		exodus(pl)
	if TimeManager.hour > 17.5 and TimeManager.hour < 23.0 and _flicker_day != TimeManager.day and Cabin.is_inside(pl.global_position) \
			and SiegeNight.current == null and not ThreatDirector.peaceful() and _rng.randf() < 0.02:
		_flicker_day = TimeManager.day
		if _rng.randf() < ThreatDirector.config.hush_flicker_chance * level():
			for lamp in get_tree().get_nodes_in_group("lamp"):
				lamp.call("flicker", _rng.randf_range(1.5, 3.0))


## Ein Rudel zieht im Gänsemarsch fort vom Brunnen, ohne den Spieler zu beachten.
func exodus(pl: Player) -> int:
	var wl := get_parent().get_node_or_null("Wildlife") as Wildlife
	if wl == null:
		return 0
	var pp := pl.global_position
	var out := (pp - LastNights.WELL) * Vector3(1, 0, 1)
	var dir := (out.normalized() if out.length() > 12.0 else Vector3(-1, 0, 0.3).normalized())
	var side := dir.cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var start := pp + side * _rng.randf_range(16.0, 22.0) - dir * 34.0
	if Unease.current and Unease.current.sees(start + Vector3(0, 1, 0), 90.0):
		return 0
	var made := 0
	for i in 6:
		var p := start - dir * (float(i) * 3.2 + _rng.randf_range(0.0, 1.0)) + side * _rng.randf_range(-0.7, 0.7)
		if Animal._blocked(p):
			continue
		var a := wl._add("deer", Vector3(p.x, Terrain.height_at(p.x, p.z), p.z))
		a.march = dir
		a.lifetime = 80.0
		made += 1
	if made > 0:
		Tasks.flag("hush_exodus")
	return made
