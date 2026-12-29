class_name BarterTray
extends Interactable
## Tauschschale in der Wechselstube von Bučina (Christian 29.12.2026). Legt man etwas hinein und geht, liegt beim nächsten Mal etwas anderes da.
## Mit [R] wählt man, was man hergibt. Wer tauscht, sieht man nie; nach ein paar Mal liegt ein Zettel dabei. Werte: place_works.json „grenze“.

var given := ""               ## liegt in der Schale
var given_at := -1.0
var back := {}                ## was dafür dalag
var trades := 0
var _pick := 0
var _slip := -1
var _vis: Node3D
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	add_to_group("persistent")
	var steel := PlaceDetail.col(Color(0.62, 0.63, 0.62), 0.45, 0.25)
	BuildKit.box(self, Vector3(0.5, 0.012, 0.34), Vector3(0, 0.006, 0), steel, false)
	for sz: float in [-1.0, 1.0]:
		BuildKit.box(self, Vector3(0.5, 0.05, 0.012), Vector3(0, 0.025, sz * 0.17), steel, false)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(self, Vector3(0.012, 0.05, 0.34), Vector3(sx * 0.25, 0.025, 0), steel, false)
	BuildKit.box(self, Vector3(0.47, 0.004, 0.31), Vector3(0, 0.0135, 0), PlaceDetail.col(Color(0.16, 0.22, 0.17), 0.95), false)
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.6, 0.4, 0.45)
	cs.shape = b
	cs.position = Vector3(0, 0.18, 0)
	area.add_child(cs)
	add_child(area)
	GameState.restore(self)
	refresh()


static func cfg() -> Dictionary:
	return PlaceWork.data("grenze")


## Was man gerade hergeben könnte: Einträge [Gegenstand, Anzahl]
func offers() -> Array:
	var out: Array = []
	for o: Dictionary in cfg().get("trades", []):
		if Inventory.count(String(o["give"])) >= int(o["n"]):
			out.append(o)
	return out


func _offer() -> Dictionary:
	var o := offers()
	return {} if o.is_empty() else o[_pick % o.size()]


func get_prompt(_p: Node) -> String:
	if not back.is_empty():
		return "[E] Nehmen, was daliegt"
	if given != "":
		return "[E] %s zurücknehmen" % Inventory.display_name(given)
	var o := _offer()
	if o.is_empty():
		return "Tauschschale – leer"
	return "[E] %s hineinlegen%s" % [Inventory.display_name(String(o["give"])), "  (%d)" % int(o["n"]) if int(o["n"]) > 1 else ""]


func get_secondary_prompt(_p: Node) -> String:
	return "[R] Etwas anderes" if back.is_empty() and given == "" and offers().size() > 1 else ""


func secondary_interact(_p: Node) -> void:
	_pick += 1


func _row(id: String) -> Dictionary:
	for o: Dictionary in cfg().get("trades", []):
		if String(o["give"]) == id:
			return o
	return {}


func interact(_p: Node) -> void:
	if not back.is_empty():
		for id: String in back:
			Inventory.add(id, int(back[id]))
		back = {}
		SoundBank.play_ui(self, "pickup", -4.0)
		if _slip >= 0:
			EventBus.notify(String((cfg().get("slips", []) as Array)[_slip]), 9.0)
			_slip = -1
	elif given != "":
		Inventory.add(given, int(_row(given).get("n", 1)))
		given = ""
	else:
		var o := _offer()
		if o.is_empty():
			EventBus.notify(String(cfg().get("look", "")), 7.0)
			return
		if not Inventory.remove(String(o["give"]), int(o["n"])):
			return
		given = String(o["give"])
		given_at = TimeManager.get_total_hours()
		SoundBank.play_at(self, "place", global_position, -4.0)
	refresh()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 2.0
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if given != "" and pl and pl.global_position.distance_to(global_position) > float(cfg().get("away_m", 60.0)):
		swap_if_due()


## Getauscht wird nur, wenn niemand hinsieht und genug Zeit vergangen ist.
func swap_if_due() -> bool:
	if given == "" or TimeManager.get_total_hours() - given_at < float(cfg().get("hours", 14.0)):
		return false
	var gets: Array = _row(given).get("gets", [])
	if gets.is_empty():
		return false
	back = (gets[_rng.randi() % gets.size()] as Dictionary).duplicate()
	given = ""
	trades += 1
	var at: Array = cfg().get("slip_after", [])
	_slip = at.find(float(trades)) if at.has(float(trades)) else at.find(trades)
	refresh()
	return true


func refresh() -> void:
	if not is_inside_tree():
		return
	if _vis:
		_vis.queue_free()
	_vis = Node3D.new()
	add_child(_vis)
	if given != "":
		_put(given, Vector3(0, 0.012, 0))
	var i := 0
	for id: String in back:
		_put(id, Vector3(-0.1 + i * 0.2, 0.012, 0))
		i += 1
	if _slip >= 0:
		BuildKit.box(_vis, Vector3(0.12, 0.002, 0.08), Vector3(0.02, 0.014, 0.11), PlaceKit.mat("paper"), false, Vector3(0, 12, 0))


## Kleines Bündel in Papier, mit Schnur – so sieht man nicht, was drin ist
func _put(id: String, at: Vector3) -> void:
	var hash_v := absi(id.hash())
	var s := 0.1 + (hash_v % 5) * 0.012
	var paper := PlaceDetail.col(Color(0.58, 0.48, 0.34), 0.95)
	BuildKit.box(_vis, Vector3(s * 1.3, s * 0.8, s), at + Vector3(0, s * 0.4, 0), paper, false, Vector3(0, hash_v % 40, 0))
	BuildKit.box(_vis, Vector3(s * 1.32, s * 0.82, 0.006), at + Vector3(0, s * 0.4, 0), PlaceDetail.col(Color(0.75, 0.68, 0.5), 0.9), false, Vector3(0, hash_v % 40, 0))


func persist_key() -> String:
	return "barter_tray"


func get_state() -> Dictionary:
	return {"given": given, "at": given_at, "back": back.duplicate(), "trades": trades, "slip": _slip}


func set_state(s: Dictionary) -> void:
	given = String(s.get("given", ""))
	given_at = float(s.get("at", -1.0))
	back = (s.get("back", {}) as Dictionary).duplicate()
	trades = int(s.get("trades", 0))
	_slip = int(s.get("slip", -1))
	refresh()
