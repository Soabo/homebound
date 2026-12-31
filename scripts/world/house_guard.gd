class_name HouseGuard
extends Node3D
## Das Haus ist keine Festung (Christian 31.12.2026): Beim Einzug ist ein Fenster zerbrochen, andere sind gesprungen, die Haustür hat
## gelitten. Und nachts geht manchmal etwas ums Haus und probiert der Reihe nach, wo es hereinkäme – an der schwächsten Stelle bleibt es länger
## und macht etwas kaputt. Es kommt nie herein und wird nie gezeigt oder kommentiert; ob es nur der Wind war, sieht man erst am Schaden.
## Auch ohne Schaden klingt es gleich (harmless). Wann: ThreatDirector („house_probe“), Werte: data/threat/house_guard.json.

static var current: HouseGuard
var damaged: Array = []        ## Stellen, an denen es in der letzten Nacht wirklich war (für Spuren am Morgen)
var busy := false
var _rng := RandomNumberGenerator.new()
var _check := 5.0


static func data() -> Dictionary:
	return DataDB.load_json("res://data/threat/house_guard.json")


func _ready() -> void:
	name = "HouseGuard"
	current = self
	_rng.randomize()


func _exit_tree() -> void:
	if current == self:
		current = null


## Alle Zugänge, die ins Haus führen (nicht der Schäferwagen)
func entries() -> Array:
	return get_tree().get_nodes_in_group("entry_point").filter(func(e: Node) -> bool:
		return e is Node3D and Cabin.is_inside((e as Node3D).call("inside_point")))


## Neues Spiel: So findet man die Hütte vor.
func wear_start() -> void:
	var s: Dictionary = data().get("start", {})
	var wins: Dictionary = s.get("windows", {})
	for e: Node in entries():
		if e is CabinWindow and wins.has(String(e.name)):
			var w := e as CabinWindow
			w.health = w.max_health * float(wins[String(e.name)])
			w._update_visuals()
		elif e is Door:
			(e as Door).health = (e as Door).max_health * float(s.get("door", 1.0))
	Tasks.flag("house_worn")


## Alles einmal geflickt? (Aufgabe „Die Hütte flicken“)
func patched() -> bool:
	for e: Node in entries():
		if e is Door and ((e as Door).is_broken() or (e as Door).health < (e as Door).max_health * 0.95):
			return false
		if e is CabinWindow and bool(e.call("is_breached")):
			return false
	return true


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = 2.0
	if Tasks.flags.has("house_worn") and not Tasks.flags.has("house_patched") and patched():
		Tasks.flag("house_patched")


# --- Was zieht an? --------------------------------------------------------------------------------------

## 0 = heil, 1 = offen
static func weakness(e: Node) -> float:
	if bool(e.call("is_breached")):
		return 1.0
	return clampf(1.0 - float(e.call("strength")) / 180.0, 0.0, 1.0)


## Licht hinter der Scheibe, das man von draußen sieht
func lit(e: Node) -> bool:
	if not (e is CabinWindow) or (e as CabinWindow).covered or (e as CabinWindow).barricade > 0.0:
		return false
	var at: Vector3 = e.call("inside_point")
	var r := float((data().get("draw", {}) as Dictionary).get("light_range", 4.8))
	for l in get_tree().get_nodes_in_group("lamp"):
		var la := l as Lamp
		if la and la.is_on and la.light and la.light.visible and la.global_position.distance_to(at) < r and Cabin.is_inside(Vector3(la.global_position.x, Cabin.FLOOR_Y + 0.5, la.global_position.z)):
			return true
	return false


func any_light() -> bool:
	for e: Node in entries():
		if lit(e):
			return true
	return false


## Wie sehr eine Stelle anzieht: Schwäche, Licht, jemand dahinter
func draw_of(e: Node) -> float:
	var d: Dictionary = data().get("draw", {})
	var v := weakness(e) * float(d.get("weak", 1.0))
	if lit(e):
		v += float(d.get("light", 0.6))
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p and p.global_position.distance_to(e.call("inside_point")) < float(d.get("near_range", 4.0)):
		v += float(d.get("near", 0.25))
	return v


# --- Der Rundgang ----------------------------------------------------------------------------------------

func _pick_int(a: Array) -> int:
	return _rng.randi_range(int(a[0]), int(a[1]))


func _pick_f(a: Array) -> float:
	return _rng.randf_range(float(a[0]), float(a[1]))


## Reihe der Stellen ums Haus, die letzte ist die anziehendste.
func plan_round() -> Array:
	var c: Dictionary = data().get("probe", {})
	var all := entries()
	if all.is_empty():
		return []
	var goal: Node = null
	var best := -1.0
	for e: Node in all:
		var v := draw_of(e) + _rng.randf_range(0.0, 0.35)
		if v > best:
			best = v
			goal = e
	var angle := func(e: Node) -> float: return atan2((e as Node3D).global_position.z, (e as Node3D).global_position.x)
	all.sort_custom(func(a: Node, b: Node) -> bool: return angle.call(a) < angle.call(b))
	var n := mini(_pick_int(c.get("stops", [3, 5])), all.size())
	var dir := 1 if _rng.randf() < 0.5 else -1
	var g := all.find(goal)
	var out: Array = []
	for i in n:
		out.append(all[posmod(g - dir * (n - 1 - i), all.size())])
	return out


## loud = false: man schläft oder ist weit weg – es passiert nur, man hört nichts.
func probe(loud: bool) -> void:
	if busy:
		return
	var c: Dictionary = data().get("probe", {})
	var way := plan_round()
	if way.is_empty():
		return
	var harmless := _rng.randf() < float(c.get("harmless", 0.4))
	var hurts := 0 if harmless else _pick_int(c.get("damage_stops", [1, 2]))
	# Schaden: immer an der letzten Stelle, der zweite an der schwächsten unterwegs
	# (ist die schon offen, trifft es die nächste – ein Loch schützt den Rest nicht)
	var rest := way.filter(func(e: Node) -> bool: return not bool(e.call("is_breached")))
	rest.sort_custom(func(a: Node, b: Node) -> bool: return weakness(a) + (2.0 if a == way[-1] else 0.0) > weakness(b) + (2.0 if b == way[-1] else 0.0))
	var targets := rest.slice(0, hurts)
	if not loud:
		for e: Node in targets:
			_hurt(e, false)
		return
	busy = true
	await _round(way, targets, c)
	busy = false
	# Stand die letzte Stelle offen, bleibt es manchmal nicht beim Tasten
	if is_inside_tree() and is_instance_valid(way[-1]) and _may_go_on() and not harmless:
		ThreatDirector.quiet_intruder(way[-1])


func _round(way: Array, targets: Array, c: Dictionary) -> void:
	for i in way.size():
		var e := way[i] as Node3D
		if not is_instance_valid(e) or not _may_go_on():
			return
		var last := i == way.size() - 1
		await _steps_to(e)
		var n := _pick_int(c.get("last_touches", [3, 5]) if last else c.get("touches", [1, 3]))
		for k in n:
			if not is_inside_tree() or not is_instance_valid(e) or not _may_go_on():
				return
			_touch(e)
			await get_tree().create_timer(_pick_f(c.get("touch_gap", [1.1, 2.6]))).timeout
		if is_inside_tree() and is_instance_valid(e) and e in targets and _may_go_on():
			_hurt(e, true)
		if not is_inside_tree():
			return
		await get_tree().create_timer(_pick_f(c.get("pause", [3.5, 8.0]))).timeout
		if not is_inside_tree():
			return


## Wer hinausgeht, findet niemanden: Der Rundgang bricht ab. Auch wenn die Kreatur wirklich da ist oder der Morgen kommt.
func _may_go_on() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	return p != null and not GameState.dead and TimeManager.is_night() and SiegeNight.current == null and not is_instance_valid(ThreatDirector.creature) \
			and Cabin.is_inside(p.global_position) and not EventBus.sleeping


## Ein paar Schritte an der Wand entlang auf die Stelle zu
func _steps_to(e: Node3D) -> void:
	var at: Vector3 = e.call("outside_point")
	var in_p: Vector3 = e.call("inside_point")
	var out := (at - in_p) * Vector3(1, 0, 1)
	var along := out.normalized().cross(Vector3.UP) * (1.0 if _rng.randf() < 0.5 else -1.0)
	for k in range(4, 0, -1):
		if not is_inside_tree():
			return
		var p := at + along * k * 0.75
		p.y = Creature._ground(p).y + 0.1
		CreatureSounds.play(get_parent(), "step", p, -5.0, _rng.randf_range(0.88, 1.02), 26.0)
		await get_tree().create_timer(_rng.randf_range(0.55, 0.85)).timeout


## Ein Griff an die Stelle: Klinke, Rahmen, Brett. Kein Klang, der nur bei echtem Schaden vorkommt.
func _touch(e: Node3D) -> void:
	var mid := e.global_position + Vector3(0, 1.1 if e is Door else 0.45, 0)
	var r := _rng.randf()
	if e is Door:
		if r < 0.45:
			e.call("rattle")
		else:
			SoundBank.play_at(get_parent(), "board_creak" if r < 0.75 else "scratch", mid, -4.0, _rng.randf_range(0.85, 1.0))
		return
	if (e as CabinWindow).barricade > 0.0 or (e as CabinWindow).health <= 0.0:
		SoundBank.play_at(get_parent(), "board_creak" if r < 0.7 else "scratch", mid, -3.0, _rng.randf_range(0.85, 1.0))
	elif r < 0.45:
		SoundBank.play_at(get_parent(), "scratch", mid, -5.0, _rng.randf_range(0.9, 1.1))
	elif r < 0.75 or not SoundBank.play_rec(get_parent(), "creature_window_tap", mid, -3.0, 22.0):
		SoundBank.play_at(get_parent(), "board_creak", mid, -4.0, _rng.randf_range(0.9, 1.05))


func _hurt(e: Node, loud: bool) -> void:
	var c: Dictionary = data().get("probe", {})
	var hit := false
	if e is CabinWindow:
		var w := e as CabinWindow
		hit = w.wear(_pick_f(c.get("boards", [30, 55])), _pick_f(c.get("glass", [18, 34])), loud)
	elif e is Door:
		hit = (e as Door).wear(_pick_f(c.get("door", [25, 45])), loud)
	if hit and not damaged.has(e):
		damaged.append(e)


## Vom ThreatDirector im Morgengrauen: manchmal Abdrücke und Kratzer dort, wo wirklich etwas war.
func morning() -> void:
	var c: Dictionary = data().get("probe", {})
	for e: Node in damaged:
		if is_instance_valid(e) and _rng.randf() < float(c.get("trace", 0.6)):
			Traces.at_entry(get_parent(), e as Node3D, _rng)
	damaged.clear()
