class_name GlassDirector
extends Node
## Wann der Gläserne da ist (Kind des ThreatDirectors, Werte ThreatConfig „Gläserner“). Erst wenn man ihn in der letzten Glashütte
## freigelassen hat, und dann auch erst nach gut einem Tag. Das erste Mal schleicht er nur nach. Danach ist er draußen eine echte Gefahr,
## bei Tag und in der Nacht (Christian 25.12.2026). Am Haus: nur eine Gestalt, die die Eisblumen am Fenster frei lassen.

static var current: GlassDirector

var td: Node
var auto := true
var released_at := -1.0             ## Spielstunden; −1 = noch im Ofen
var last_hunt := -1000.0
var hunts := 0
var cracks := 0.0                   ## 0..1, bleibt für immer
var ghost_day := -100
var _check := 2.0
var _outside := 0.0                 ## Sekunden draußen seit der letzten Jagd
var _ghost: ShaderMaterial
var _ghost_win: Node3D
var _ghost_t := 0.0
var _rng := RandomNumberGenerator.new()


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
	return {"released": released_at, "last": last_hunt, "hunts": hunts, "cracks": cracks, "ghost_day": ghost_day}


func set_state(s: Dictionary) -> void:
	released_at = float(s.get("released", -1.0))
	last_hunt = float(s.get("last", -1000.0))
	hunts = int(s.get("hunts", 0))
	cracks = float(s.get("cracks", 0.0))
	ghost_day = int(s.get("ghost_day", -100))


func on_released() -> void:
	if released_at < 0.0:
		released_at = TimeManager.get_total_hours()


func add_crack(amount: float = 1.0) -> void:
	cracks = clampf(cracks + 0.22 * amount, 0.0, 1.0)


static func active(tree: SceneTree) -> bool:
	return not tree.get_nodes_in_group("glassman").is_empty()


func awake() -> bool:
	return released_at >= 0.0 and TimeManager.get_total_hours() - released_at >= cfg().glass_delay_hours


func _blocked(pl: Player) -> bool:
	if GameState.dead or GameState.ending_lock or EventBus.sleeping or Story.ending_running or pl.grabbed_by != null or pl.is_hidden():
		return true
	if SiegeNight.current != null or active(get_tree()) or CollectorDirector.active(get_tree()) or ShineDirector.active(get_tree()) or RootChamber.is_inside(pl.global_position):
		return true
	for g: String in ["mauler", "creature", "seeker", "schellenbalg"]:
		if not get_tree().get_nodes_in_group(g).is_empty():
			return true
	return false


## Wahrscheinlichkeit je Spielstunde gerade jetzt (0 = kann nicht kommen)
func chance_per_hour() -> float:
	var c := cfg()
	if not awake() or TimeManager.get_total_hours() - last_hunt < c.glass_gap_hours:
		return 0.0
	var k := c.glass_night_chance if TimeManager.is_night() else c.glass_day_chance
	# klares Wetter ist seines: Nebel und Schneetreiben verraten ihn
	return k * (1.0 if WorldState.weather in ["clear", "cloudy"] else c.glass_bad_weather)


func _process(delta: float) -> void:
	_update_ghost(delta)
	if not auto or not GameState.in_game() or released_at < 0.0:
		return
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null or not pl.is_inside_tree():
		return
	var p := pl.global_position
	var out := not Cabin.is_inside(p) and not Shed.is_inside(p)
	if out:
		_outside += delta
	_check -= delta
	if _check > 0.0:
		return
	_check = 3.0
	if ThreatDirector.peaceful():
		return
	if not out:
		_try_ghost(pl)
		return
	if _outside < cfg().glass_outside_seconds or Vector2(p.x, p.z).length() < cfg().glass_home_m or Collector.under_roof(pl) or _blocked(pl):
		return
	if _rng.randf() < chance_per_hour() * 3.0 * TimeManager.get_hours_per_second():
		start()


func start() -> GlassStalker:
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null:
		return null
	var g := GlassStalker.spawn(get_tree().current_scene, pl, hunts == 0)
	hunts += 1
	last_hunt = TimeManager.get_total_hours()
	_outside = 0.0
	print("[Gläserner] %s bei %s" % ["schleicht nach" if g.harmless else "jagt", g.global_position])
	return g


# --- Gestalt in den Eisblumen --------------------------------------------------------------------------------------------

## In einer Frostnacht lassen die Eisblumen auf einer Scheibe eine Form frei. Kommt und geht nur ungesehen.
func _try_ghost(pl: Player) -> void:
	if _ghost != null or not awake() or not TimeManager.is_night() or TimeManager.day - ghost_day < 3 or HouseMood.current == null or _blocked(pl) \
			or pl.is_hidden() or _rng.randf() > 0.02:
		return
	show_ghost(pl)


func show_ghost(pl: Player) -> bool:
	for d: Dictionary in HouseMood.current._wins:
		var win := d["win"] as Node3D
		var pane := d["pane"] as MeshInstance3D
		if not pane.visible or win.global_position.distance_to(pl.global_position) > 9.0 or (d["win"] as CabinWindow).barricade > 0.0:
			continue
		if float((pane.material_override as ShaderMaterial).get_shader_parameter("frost_amount")) < 0.35 or Unease.current.sees(pane.global_position):
			continue
		_ghost = pane.material_override as ShaderMaterial
		_ghost_win = win
		_ghost_t = 0.0
		ghost_day = TimeManager.day
		_ghost.set_shader_parameter("ghost", Vector2(_rng.randf_range(0.38, 0.62), 1.0))
		return true
	return false


func _update_ghost(delta: float) -> void:
	if _ghost == null:
		return
	_ghost_t += delta
	if not is_instance_valid(_ghost_win):
		_ghost = null
		return
	var seen := Unease.current != null and Unease.current.sees(_ghost_win.global_position + Vector3(0, 0.6, 0))
	if (_ghost_t > 45.0 or not TimeManager.is_night()) and not seen:
		_ghost.set_shader_parameter("ghost", Vector2.ZERO)
		_ghost = null
