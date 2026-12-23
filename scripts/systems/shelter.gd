class_name Shelter
extends RefCounted
## Unterschlupf außerhalb der Hütte (Christian 23.12.2026): Räume an instand gesetzten Orten, die vor Wetter und Dunkelheit schützen
## (Kälte wie im Zelt: Survival; Angst: Fear). Gegner hält das NICHT auf. Der Ort meldet seinen Raum mit `add` an; er zählt erst,
## wenn die zugehörige Arbeit fertig ist (PlaceWork.built).

static var _rooms: Array = []     ## {node, box (AABB, lokal), id}


static func add(node: Node3D, box: AABB, id: String) -> void:
	_rooms = _rooms.filter(func(r: Dictionary) -> bool: return is_instance_valid(r["node"]) and r["id"] != id)
	_rooms.append({"node": node, "box": box, "id": id})


## In welchem fertigen Raum steht dieser Punkt? ("" = in keinem)
static func id_at(p: Vector3) -> String:
	if ShepherdWagon.is_inside(p):
		return "schaefer"
	for r: Dictionary in _rooms:
		if not is_instance_valid(r["node"]):
			continue
		var n := r["node"] as Node3D
		if not n.is_inside_tree() or n.global_position.distance_squared_to(p) > 700.0 or not PlaceWork.built(String(r["id"])):
			continue
		if (r["box"] as AABB).has_point(n.to_local(p)):
			return r["id"]
	return ""


static func covers(p: Vector3) -> bool:
	return id_at(p) != ""
