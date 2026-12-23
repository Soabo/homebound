class_name StoneCart
extends Interactable
## Förderkübel im Granitbruch (Christian 23.12.2026): Läuft die Seilwinde (PlaceWork „steinbruch“), liegen jeden Tag ein paar Steine mehr
## in der Lore. Woher sie kommen, sieht man nicht. Werte: place_works.json „steinbruch“ (stones_per_day, stones_max).

var stock: int = 0
var _stones: Array[Node3D] = []
var _shape: CollisionShape3D


func _ready() -> void:
	add_to_group("persistent")
	var model := VehicleModel.build(self, "mine_cart")
	var sz := VehicleModel.size("mine_cart")
	if model:
		model.name = "Cart"
	BuildKit.collider_box(self, Vector3(sz.x * 0.95, sz.y, sz.z * 0.95), Vector3(0, sz.y * 0.5, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 612
	for k in 12:
		var s := Node3D.new()
		s.name = "Stone_%d" % k
		add_child(s)
		var row := k / 6
		s.position = Vector3((float(k % 3) - 1.0) * sz.x * 0.22 + rng.randf_range(-0.04, 0.04), sz.y * 0.72 + row * 0.13, (float((k / 3) % 2) - 0.5) * sz.z * 0.36 + rng.randf_range(-0.05, 0.05))
		BuildKit.sphere(s, rng.randf_range(0.12, 0.17), Vector3.ZERO, PlaceKit.mat("stone"), Vector3(1.2, 0.8, 1.0), 7).rotation_degrees = Vector3(rng.randf() * 40.0, rng.randf() * 360.0, 0)
		_stones.append(s)
	var area := Area3D.new()
	_shape = CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(sz.x + 0.1, sz.y + 0.5, sz.z + 0.1)
	_shape.shape = sh
	_shape.position = Vector3(0, (sz.y + 0.5) * 0.5, 0)
	area.add_child(_shape)
	add_child(area)
	TimeManager.day_changed.connect(_on_day)
	GameState.restore(self)
	_show()


func _on_day(_d: int) -> void:
	if PlaceWork.running("steinbruch"):
		var c := PlaceWork.data("steinbruch")
		stock = mini(stock + int(c.get("stones_per_day", 4)), int(c.get("stones_max", 12)))
		_show()


func _show() -> void:
	for i in _stones.size():
		_stones[i].visible = i < stock


func get_prompt(_p: Node) -> String:
	if not PlaceWork.built("steinbruch"):
		return ""
	return "[E] Steine aufladen  (%d)" % stock if stock > 0 else "Lore – leer"


func interact(_p: Node) -> void:
	if stock <= 0:
		return
	var got := Inventory.add("stone", stock)
	if got <= 0:
		EventBus.notify("Mehr Steine kann ich nicht tragen.", 2.0)
		return
	stock -= got
	SoundBank.play_at(self, "collect_stone", global_position + Vector3(0, 0.6, 0), -4.0)
	HandGrime.touch("dirt")
	_show()


func persist_key() -> String:
	return "stone_cart"


func get_state() -> Dictionary:
	return {"stock": stock}


func set_state(s: Dictionary) -> void:
	stock = int(s.get("stock", 0))
	if not _stones.is_empty():
		_show()
