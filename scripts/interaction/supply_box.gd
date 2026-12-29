class_name SupplyBox
extends Interactable
## Versorgungskiste am Kontrollpunkt Mauth (Christian 29.12.2026). Der Posten ist verlassen, trotzdem wird alle paar Tage geliefert – nie sieht
## man, von wem. Aufschließen mit der ReZort-Karte aus Messstelle 4-Nord. Auf dem Lieferschein steht jedes Mal etwas anderes.
## Werte und Texte: place_works.json „kontrollpunkt“.

var opened := 0              ## wie oft geleert
var next_day := 0            ## ab diesem Tag ist wieder etwas darin
var _lid: Node3D
var _goods: Node3D
var _led: StandardMaterial3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	add_to_group("persistent")
	var body := PlaceDetail.col(Color(0.24, 0.29, 0.27), 0.55, 0.4)
	var dark := PlaceDetail.col(Color(0.07, 0.08, 0.08), 0.6)
	BuildKit.box(self, Vector3(1.2, 0.06, 0.7), Vector3(0, 0.03, 0), body, false)
	for sz: float in [-1.0, 1.0]:
		BuildKit.box(self, Vector3(1.2, 0.6, 0.04), Vector3(0, 0.33, sz * 0.33), body, false)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(self, Vector3(0.04, 0.6, 0.62), Vector3(sx * 0.58, 0.33, 0), body, false)
	BuildKit.box(self, Vector3(1.12, 0.01, 0.62), Vector3(0, 0.066, 0), dark, false)
	BuildKit.collider_box(self, Vector3(1.2, 0.66, 0.7), Vector3(0, 0.33, 0))
	PlacesDay.label(self, "REZORT · MP 4", Vector3(-0.2, 0.4, 0.352), 32, Color(0.85, 0.88, 0.85))
	BuildKit.box(self, Vector3(0.12, 0.16, 0.03), Vector3(0.42, 0.42, 0.36), dark, false)
	_led = BuildKit.emissive_mat(Color(1.0, 0.15, 0.1), 2.0)
	BuildKit.box(self, Vector3(0.02, 0.02, 0.01), Vector3(0.42, 0.47, 0.378), _led, false).name = "Led"
	_goods = Node3D.new()
	_goods.name = "Goods"
	add_child(_goods)
	for k in 5:
		BuildKit.box(_goods, Vector3(0.18, 0.12, 0.26), Vector3(-0.42 + k * 0.21, 0.15 + (k % 2) * 0.03, 0.05), PlaceDetail.col(Color(0.42, 0.4, 0.28), 0.8), false, Vector3(0, k * 5.0 - 10.0, 0))
	_lid = Node3D.new()
	_lid.name = "Lid"
	_lid.position = Vector3(0, 0.63, -0.35)
	add_child(_lid)
	BuildKit.box(_lid, Vector3(1.24, 0.06, 0.74), Vector3(0, 0.03, 0.36), body, false)
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.3, 0.85, 0.8)
	cs.shape = b
	cs.position = Vector3(0, 0.42, 0)
	area.add_child(cs)
	add_child(area)
	TimeManager.day_changed.connect(func(_d: int) -> void: refresh())
	GameState.restore(self)
	refresh()


static func cfg() -> Dictionary:
	return PlaceWork.data("kontrollpunkt")


func full() -> bool:
	return TimeManager.day >= next_day


func refresh() -> void:
	var f := full()
	_goods.visible = f
	_lid.rotation_degrees.x = 0.0 if f else -98.0
	_led.emission = Color(1.0, 0.15, 0.1) if f else Color(0.2, 1.0, 0.3)
	_led.albedo_color = _led.emission


func get_prompt(_p: Node) -> String:
	if not full():
		return "Leere Kiste"
	return "[E] Karte vorhalten" if Inventory.count("keycard_m4") > 0 else "[E] Versiegelte Kiste ansehen"


func interact(_p: Node) -> void:
	if not full():
		return
	if Inventory.count("keycard_m4") <= 0:
		EventBus.notify(String(cfg().get("look", "")), 7.0)
		return
	var c := cfg()
	var lists: Array = c.get("contents", [])
	var give: Dictionary = lists[opened % lists.size()]
	for id: String in give:
		Inventory.add(id, int(give[id]))
	var slips: Array = c.get("slips", [])
	EventBus.notify(String(slips[mini(opened, slips.size() - 1)]), 9.0)
	opened += 1
	var gap: Array = c.get("days", [4, 6])
	next_day = TimeManager.day + _rng.randi_range(int(gap[0]), int(gap[1]))
	SoundBank.play_at(self, "switch", global_position + Vector3(0, 0.5, 0), -4.0)
	SoundBank.play_at(self, "collect_metal", global_position + Vector3(0, 0.6, 0), -4.0)
	refresh()


func persist_key() -> String:
	return "supply_box"


func get_state() -> Dictionary:
	return {"opened": opened, "next": next_day}


func set_state(s: Dictionary) -> void:
	opened = int(s.get("opened", 0))
	next_day = int(s.get("next", 0))
	if _lid:
		refresh()
