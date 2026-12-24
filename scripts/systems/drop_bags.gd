class_name DropBags
extends Node3D
## Alle Bündel, die der Spieler irgendwo abgelegt hat (siehe DropBag). Sie bleiben liegen und stehen im Spielstand.

const MERGE := 1.8      ## so nah (m) an einem Bündel kommt Abgelegtes dort hinein

var next_id: int = 0


func _ready() -> void:
	name = "DropBags"
	add_to_group("drop_bags")
	add_to_group("persistent")
	GameState.restore(self)


static func get_for(tree: SceneTree) -> DropBags:
	return tree.get_first_node_in_group("drop_bags") as DropBags


func persist_key() -> String:
	return "drop_bags"


func bags() -> Array[DropBag]:
	var out: Array[DropBag] = []
	for c in get_children():
		if c is DropBag and not c.is_queued_for_deletion():
			out.append(c)
	return out


func get_state() -> Dictionary:
	var list: Array = []
	for b in bags():
		list.append({"n": b.number, "x": b.position.x, "y": b.position.y, "z": b.position.z, "items": b.items.duplicate()})
	return {"bags": list, "next": next_id}


func set_state(s: Dictionary) -> void:
	for b in bags():
		b.queue_free()
	next_id = int(s.get("next", 0))
	for e: Dictionary in s.get("bags", []):
		var its := {}
		for id: String in e.get("items", {}):
			its[id] = int(e["items"][id])
		if not its.is_empty():
			_make(int(e.get("n", next_id)), Vector3(float(e["x"]), float(e["y"]), float(e["z"])), its)


func _make(n: int, pos: Vector3, its: Dictionary) -> DropBag:
	var b := DropBag.new()
	b.name = "Bag_%d" % n
	b.number = n
	b.items = its
	b.position = pos
	add_child(b)
	return b


## Vom Rucksack auf den Boden. Gibt zurück, wie viele Stück abgelegt wurden (0 = geht nicht).
func drop(player: Node3D, id: String, amount: int) -> int:
	var n := mini(amount, Inventory.count(id))
	if n <= 0 or not can_drop(id):
		return 0
	var at := _spot(player)
	var bag: DropBag = null
	for b in bags():
		if b.global_position.distance_to(at) < MERGE or b.global_position.distance_to(player.global_position) < MERGE:
			bag = b
			break
	if not Inventory.remove(id, n):
		return 0
	if bag == null:
		bag = _make(next_id, at, {})
		next_id += 1
	bag.items[id] = int(bag.items.get(id, 0)) + n
	return n


## Platz auf dem Boden knapp vor dem Spieler (nicht in einer Wand, nicht im Wasser schwebend).
func _spot(player: Node3D) -> Vector3:
	var fwd := -player.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var eye := player.global_position + Vector3(0, 0.9, 0)
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = []
	if player is CollisionObject3D:
		skip.append((player as CollisionObject3D).get_rid())
	var reach := 0.95
	var q := PhysicsRayQueryParameters3D.create(eye, eye + fwd * (reach + 0.3))
	q.exclude = skip
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		reach = maxf(eye.distance_to(hit["position"]) - 0.32, 0.0)
	var top := eye + fwd * reach
	q = PhysicsRayQueryParameters3D.create(top, top - Vector3(0, 3.0, 0))
	q.exclude = skip
	hit = space.intersect_ray(q)
	if hit.is_empty():
		return player.global_position
	return hit["position"]


## Was für das Spiel wichtig ist, legt man nicht in der Wildnis ab – nur in die Truhe: Einzelstücke (Werkzeug, Kameras, Schlüssel,
## Zelt …), alle Funde für die Forschung und Teile mit `"important": true` in items.json (Sprengladung, Funkteile, Autoteile …).
static func can_drop(id: String) -> bool:
	var def := DataDB.item(id)
	return GameMenus.can_discard(id) and String(def.get("category", "")) != "Fund" and not bool(def.get("important", false))
