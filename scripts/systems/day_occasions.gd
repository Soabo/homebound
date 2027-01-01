class_name DayOccasions
extends Node3D
## Besondere Tage in den ersten zwei Wochen (Christian 29.12.2026: „die ersten zehn Tage straffen“): An Tag 4, 8 und 10 kam bisher nichts
## Eigenes. Tag 4 = Päckchen von Katrin am Gartentor (warm), Tag 8 = Zettel an der Haustür (nichts dazu sagen), Tag 10 = Hubschrauber wirft
## eine Kiste ab. Jedes nur einmal und nur, solange der Tag passt (alte Spielstände holen nichts nach). Werte: data/tasks/occasions.json.

const DATA_PATH := "res://data/tasks/occasions.json"
const GATE := Vector3(-4.6, 0, 18.7)

static var current: DayOccasions

var auto := true
var made: Dictionary = {}          ## Anlass → Tag, an dem er kam
var taken: Dictionary = {}         ## Anlass → true (ausgepackt bzw. gelesen)
var crate_at := Vector3.INF
var _nodes: Dictionary = {}
var _t := 3.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "DayOccasions"
	current = self
	_rng.randomize()
	add_to_group("persistent")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night-test") or a.begins_with("--walk-test") or a.begins_with("--screenshot-tour"):
			auto = false
	GameState.restore(self)


func _exit_tree() -> void:
	if current == self:
		current = null


static func data(id: String) -> Dictionary:
	return (DataDB.load_json(DATA_PATH) as Dictionary).get(id, {})


func persist_key() -> String:
	return "day_occasions"


func get_state() -> Dictionary:
	return {"made": made.duplicate(), "taken": taken.duplicate(), "crate": [crate_at.x, crate_at.y, crate_at.z] if crate_at != Vector3.INF else []}


func set_state(s: Dictionary) -> void:
	made = (s.get("made", {}) as Dictionary).duplicate()
	taken = (s.get("taken", {}) as Dictionary).duplicate()
	var c: Array = s.get("crate", [])
	crate_at = Vector3(c[0], c[1], c[2]) if c.size() == 3 else Vector3.INF
	for n: Node in _nodes.values():
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	for id: String in made:
		_show(id)


func _process(delta: float) -> void:
	if not auto or not GameState.in_game():
		return
	_t -= delta
	if _t <= 0.0:
		_t = 3.0
		tick()


func tick() -> void:
	if EventBus.sleeping or GameState.dead or TimeManager.is_night():
		return
	for id: String in ["parcel", "notice", "airdrop"]:
		var d := data(id)
		if made.has(id) or TimeManager.day < int(d["day"]) or TimeManager.day > int(d["day"]) + int(d["late"]) \
				or TimeManager.hour < float(d["from_hour"]) or TimeManager.hour > float(d["to_hour"]):
			continue
		if id != "airdrop" and _seen(_place(id)):
			continue
		start(id)


func _seen(p: Vector3) -> bool:
	return Unease.current != null and Unease.current.sees(p + Vector3(0, 0.3, 0), 120.0)


func _place(id: String) -> Vector3:
	match id:
		"parcel": return Vector3(GATE.x, Terrain.height_at(GATE.x, GATE.z), GATE.z)
		"notice": return Vector3(-2.18, Cabin.FLOOR_Y + 1.5, Cabin.HALF_Z + Cabin.CLAD + 0.03)
	return crate_at


func start(id: String) -> bool:
	if id == "airdrop":
		crate_at = drop_spot()
		if crate_at == Vector3.INF:
			return false
		made[id] = TimeManager.day
		Tasks.flag("airdrop")
		var h := AirdropFlight.new()
		h.goal = crate_at
		h.landed.connect(_show.bind(id))
		add_child(h)
		return true
	made[id] = TimeManager.day
	if id == "parcel":
		Tasks.flag("parcel_here")
	_show(id)
	return true


## Lichter, flacher Platz im Tal, vom Hof aus gut zu Fuß zu erreichen, nicht auf einem Ort und nicht im Wasser
func drop_spot() -> Vector3:
	for i in 200:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(65.0, 100.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = Terrain.height_at(p.x, p.z)
		if absf(Terrain.height_at(p.x + 2.0, p.z) - p.y) > 0.7 or absf(Terrain.height_at(p.x, p.z + 2.0) - p.y) > 0.7:
			continue
		if Animal._blocked(p) or Forest.near_rock(p.x, p.z, 1.5) or Terrain.water_level_at(p.x, p.z) > p.y - 0.4:
			continue
		if Forest.trees.any(func(t: Vector4) -> bool: return Vector2(t.x - p.x, t.z - p.z).length() < 2.4):
			continue
		if WorldMap.places().values().any(func(w: Dictionary) -> bool: return w.has("pos") and Vector2(w["pos"][0] - p.x, w["pos"][1] - p.z).length() < 26.0):
			continue
		return p
	return Vector3.INF


func _show(id: String) -> void:
	if _nodes.has(id) and is_instance_valid(_nodes[id]):
		return
	if id != "airdrop" and taken.has(id) and id == "parcel":
		return
	var n := OccasionThing.new()
	n.name = "Occasion_" + id
	n.id = id
	n.owner_node = self
	n.position = _place(id)
	_nodes[id] = n
	add_child(n)


func take(id: String) -> void:
	taken[id] = true
	match id:   # ausgeschrieben, damit die Datenprüfung die Merker findet
		"parcel": Tasks.flag("occasion_parcel")
		"airdrop": Tasks.flag("occasion_airdrop")
	for it: String in data(id).get("gives", {}):
		Inventory.add(it, int(data(id)["gives"][it]))
	EventBus.notify(String(data(id).get("text", "")), float(data(id).get("seconds", 9.0)))
	# ein Brief dazu: aufschlagen und in Ruhe lesen, danach unter Notizen (Christian 01.01.2027: „ging zu schnell, nichts nachzulesen“)
	if data(id).has("note"):
		Research.read_note(String(data(id)["note"]))
		if GameState.slot >= 0:
			get_tree().call_group("research_menu", "open_note", String(data(id)["note"]))
	if id == "parcel" and _nodes.has(id):
		_nodes[id].queue_free()
		_nodes.erase(id)
