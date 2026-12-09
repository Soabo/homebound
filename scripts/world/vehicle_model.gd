class_name VehicleModel
extends RefCounted
## Echte Fahrzeug-Modelle statt gebauter Kisten (Christian 09.12.). Liegt assets/models/vehicles/<id>.glb vor,
## blendet `swap` das gebaute Fahrzeug aus (Kollision, Bedienung, Schilder und Notizen bleiben) und setzt das Modell
## in passender Länge auf den Boden. Werte je Fahrzeug: data/world/vehicles.json (length, yaw, lift).

const DIR := "res://assets/models/vehicles/"
static var _cfg: Dictionary = {}


static func cfg(id: String) -> Dictionary:
	if _cfg.is_empty():
		_cfg = DataDB.load_json("res://data/world/vehicles.json")
	return _cfg.get(id, {})


static func has_model(id: String) -> bool:
	return ResourceLoader.exists(DIR + id + ".glb")


## Ersetzt die sichtbaren Teile von `node` durch das Modell `id`. `front` = Richtung der Front des alten Fahrzeugs
## (lokal, z. B. Vector3.FORWARD * -1 für +z). Rückgabe: das Modell oder null (keine Datei → alles bleibt, wie es ist).
static func swap(node: Node3D, id: String, front: Vector3 = Vector3(0, 0, 1)) -> Node3D:
	if not has_model(id):
		return null
	var scene := load(DIR + id + ".glb") as PackedScene
	if scene == null:
		return null
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visible = false
	var model := scene.instantiate() as Node3D
	model.name = "Model"
	var holder := Node3D.new()
	holder.name = "VehicleModel"
	node.add_child(holder)
	holder.add_child(model)
	var c := cfg(id)
	# Größe: längste waagrechte Seite = length; Boden auf y = 0, Mitte über dem Ursprung
	var box := _aabb(model)
	var long_side := maxf(box.size.x, box.size.z)
	var s := float(c.get("length", 4.5)) / maxf(long_side, 0.001)
	model.scale = Vector3.ONE * s
	var center := box.get_center() * s
	model.position = Vector3(-center.x, -box.position.y * s, -center.z)
	# Ausrichtung: die lange Seite des Modells entlang der Front des alten Fahrzeugs, dazu yaw aus der Datei
	var along_x := box.size.x > box.size.z
	var base_yaw := atan2(front.x, front.z) - (PI * 0.5 if along_x else 0.0)
	holder.rotation.y = base_yaw + deg_to_rad(float(c.get("yaw", 0.0)))
	holder.position.y = float(c.get("lift", 0.0))
	return model


static func _aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var t := root.global_transform.affine_inverse() * m.global_transform if m.is_inside_tree() and root.is_inside_tree() else _rel(root, m)
		var b := t * m.mesh.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


static func _rel(root: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t
