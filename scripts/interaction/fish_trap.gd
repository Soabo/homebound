class_name FishTrap
extends Interactable
## Reuse am Steg des Rachelsees (Christian 29.12.2026: Orte, zu denen man wiederkommt). Ist sie geflickt (PlaceWork „see“), fängt sie
## jeden Tag etwas, solange der See nicht zufriert. Selten liegt etwas darin, das kein Fisch ist (jedes nur einmal, ohne ein Wort dazu mehr).

var stock := 0
var odd := -1                 ## Nummer des seltsamen Fundes, -1 = keiner
var odd_seen: Array = []
var _fish: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	add_to_group("persistent")
	var wire := PlaceDetail.col(Color(0.24, 0.27, 0.22), 0.6, 0.5)
	# liegende Drahtreuse: Reifen und Längsdrähte, halb aus dem Wasser gezogen
	for k in 5:
		HandKit.tube(self, HandKit.arc(Vector3(0, 0.26, -0.5 + k * 0.25), 0.25 - (0.05 if k == 4 else 0.0), 0, 360, 16, Vector3.RIGHT, Vector3.UP), 0.008, wire, 5)
	for k in 14:
		var a := TAU * k / 14.0
		BuildKit.beam_between(self, Vector3(cos(a) * 0.25, 0.26 + sin(a) * 0.25, -0.5), Vector3(cos(a) * 0.21, 0.26 + sin(a) * 0.21, 0.5), 0.005, wire)
	PlaceDetail.cable(self, Vector3(0, 0.5, 0.45), Vector3(0.45, 0.55, 0.9), 0.1, 0.01, Color(0.6, 0.52, 0.35))
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for k in 3:
		var f := Node3D.new()
		f.name = "Fish%d" % k
		f.position = Vector3(-0.08 + k * 0.08, 0.07 + k * 0.035, -0.12 + k * 0.1)
		f.rotation_degrees.y = rng.randf_range(-25, 25)
		add_child(f)
		HandItems._fish(f, false)
		f.get_child(0).get_parent().rotation_degrees.x = 90.0
		_fish.append(f)
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.7, 0.65, 1.2)
	cs.shape = b
	cs.position = Vector3(0, 0.32, 0)
	area.add_child(cs)
	add_child(area)
	TimeManager.day_changed.connect(_on_day)
	GameState.restore(self)
	refresh()


static func cfg() -> Dictionary:
	return PlaceWork.data("see")


func _on_day(_d: int) -> void:
	if not PlaceWork.running("see"):
		return
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl and pl.global_position.distance_to(global_position) < 12.0 and not EventBus.sleeping:
		return
	catch(_rng.randf(), _rng.randf())


func catch(roll: float, odd_roll: float) -> void:
	var c := cfg()
	var odds: Array = c.get("odd", [])
	var left := range(odds.size()).filter(func(i: int) -> bool: return not odd_seen.has(i))
	if odd < 0 and Story.phase >= int(c.get("odd_from_phase", 2)) and not left.is_empty() and odd_roll < float(c.get("odd_chance", 0.08)):
		odd = int(left[0])
		stock = 0
	elif odd < 0 and roll < float(c.get("fish_chance", 0.8)):
		stock = mini(stock + 1, int(c.get("fish_max", 3)))
	refresh()


func refresh() -> void:
	visible = PlaceWork.built("see")
	for i in _fish.size():
		_fish[i].visible = i < stock


func get_prompt(_p: Node) -> String:
	if not PlaceWork.built("see"):
		return ""
	if odd >= 0:
		return "[E] Reuse leeren"
	return "[E] Fische herausnehmen  (%d)" % stock if stock > 0 else "Reuse – leer"


func interact(_p: Node) -> void:
	if not PlaceWork.built("see"):
		return
	if odd >= 0:
		EventBus.notify(String((cfg().get("odd", []) as Array)[odd]), 6.0)
		odd_seen.append(odd)
		odd = -1
		return
	if stock <= 0:
		return
	var got := Inventory.add("fish_raw", stock)
	if got <= 0:
		EventBus.notify("Mehr kann ich nicht tragen.", 2.0)
		return
	stock -= got
	SoundBank.play_at(self, "drip", global_position + Vector3(0, 0.3, 0), -2.0)
	refresh()


func persist_key() -> String:
	return "fish_trap"


func get_state() -> Dictionary:
	return {"stock": stock, "odd": odd, "seen": odd_seen.duplicate()}


func set_state(s: Dictionary) -> void:
	stock = int(s.get("stock", 0))
	odd = int(s.get("odd", -1))
	odd_seen = (s.get("seen", []) as Array).map(func(x: Variant) -> int: return int(x))
	if not _fish.is_empty():
		refresh()
