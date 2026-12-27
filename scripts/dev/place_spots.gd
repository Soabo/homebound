extends Node3D
## Sucht an jedem Ort freie Stellen für PlaceMemory (Christian 27.12.2026: alte Orte verändern sich) und schreibt data/world/place_spots.json:
##   table – freie Stelle auf einem Tisch [x, y, z, drehung, breite, tiefe]   wall – Stuhl mit Gesicht zur Wand [x, y, z, drehung]
##   floor – freie Stelle drinnen am Boden [x, y, z]                          yard – freie, ebene Stelle draußen [x, y, z]
## Alles in Koordinaten des Ortes. Nach Umbauten an Orten neu laufen lassen (nicht --headless, wie float_check):
##   xvfb-run -a godot --path . --rendering-method gl_compatibility --rendering-driver opengl3 res://scenes/dev/place_spots.tscn -- [--places=a,b]

const OUT := "res://data/world/place_spots.json"
const SKIP := ["brunnen", "absturz", "struktur", "hoehle", "hochsitz"]
var _parts: Array = []


func _ready() -> void:
	Look.set_style("klar")
	var ids: Array = WorldMap.places().keys()
	var all := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--places="):
			ids = Array(a.get_slice("=", 1).split(","))
			all = DataDB.load_json(OUT)
	for id: String in ids:
		if id not in SKIP:
			all[id] = await _place(id)
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	var lines: PackedStringArray = []
	for id: String in all:
		lines.append(" \"%s\": %s" % [id, JSON.stringify(all[id])])
	f.store_string("{\n" + ",\n".join(lines) + "\n}\n")
	f.close()
	get_tree().quit()


func _place(id: String) -> Dictionary:
	PlaceDetail.record = []
	var root := Node3D.new()
	root.name = id
	add_child(root)
	root.global_position = WorldMap.place_point(id)
	if not (PlacesNear.build(id, root) or PlacesDay.build(id, root) or PlacesFar.build(id, root) or PlacesPercht.build(id, root) or PlacesGlass.build(id, root)):
		print(id, " unbekannt")
	for i in 5:
		await get_tree().physics_frame
	var rec: Array = PlaceDetail.record
	PlaceDetail.record = null
	_parts.clear()
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		if not (g as Node3D).is_visible_in_tree():
			continue
		if g is MeshInstance3D and g.mesh:
			_add(g.global_transform, g.mesh.get_aabb())
		elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh:
			for i in mini(g.multimesh.instance_count, 3000):
				_add(g.global_transform * g.multimesh.get_instance_transform(i), g.multimesh.mesh.get_aabb())
	var res := {"table": [], "wall": [], "floor": [], "yard": []}
	var centers: Array[Vector3] = []
	for r: Dictionary in rec:
		var n := r["node"] as Node3D
		if not is_instance_valid(n) or not n.is_inside_tree() or n.global_basis.y.y < 0.95:
			continue
		centers.append(n.global_position)
		if r["kind"] == "table":
			_table(root, n, r["size"], res)
	for c in centers:
		_rooms(root, c, res)
	_yard(root, id, res)
	print("%s: Tisch %d, Wand %d, Boden %d, Hof %d" % [id, res["table"].size(), res["wall"].size(), res["floor"].size(), res["yard"].size()])
	root.queue_free()
	for i in 3:
		await get_tree().process_frame
	return res


func _add(xf: Transform3D, box: AABB) -> void:
	_parts.append({"inv": xf.affine_inverse(), "box": box, "w": xf * box})


## Steht in diesem Kasten (Mitte, halbe Maße, Drehung) schon etwas Sichtbares? (Stichproben alle ~8 cm)
func _free(c: Vector3, h: Vector3, yaw: float) -> bool:
	var b := Basis(Vector3.UP, yaw)
	var reach := Vector3(h.length(), h.y, h.length())
	var near := AABB(c - reach, reach * 2.0)
	for p: Dictionary in _parts:
		if not (p["w"] as AABB).intersects(near):
			continue
		var box := (p["box"] as AABB).grow(0.001)
		var inv: Transform3D = p["inv"]
		# Kleinteile: ihre Mitte im Kasten; Großes: Raster des Kastens im Teil
		var m: Vector3 = b.inverse() * (inv.affine_inverse() * box.get_center() - c)
		if absf(m.x) < h.x and absf(m.y) < h.y and absf(m.z) < h.z:
			return false
		var nx := maxi(ceili(h.x * 2.0 / 0.08), 2)
		var ny := maxi(ceili(h.y * 2.0 / 0.12), 2)
		var nz := maxi(ceili(h.z * 2.0 / 0.08), 2)
		for x in nx + 1:
			for y in ny + 1:
				for z in nz + 1:
					if box.has_point(inv * (c + b * Vector3(lerpf(-h.x, h.x, float(x) / nx), lerpf(-h.y, h.y, float(y) / ny), lerpf(-h.z, h.z, float(z) / nz)))):
						return false
	return true


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b))


func _r(v: float) -> float:
	return snappedf(v, 0.01)


func _table(root: Node3D, n: Node3D, size: Vector3, res: Dictionary) -> void:
	var yaw := n.global_rotation.y
	for s: Vector2 in [Vector2(1.0, 0.6), Vector2(0.6, 0.5), Vector2(0.36, 0.3), Vector2(0.24, 0.24)]:   # größte freie Fläche zuerst
		if s.x > size.x - 0.04 or s.y > size.z - 0.04:
			continue
		for i in 40:
			var t := Vector2(((i * 7) % 10) / 9.0 - 0.5, ((i * 3) % 4) / 3.0 - 0.5)
			var q := n.global_transform * Vector3(t.x * (size.x - s.x - 0.04), size.y, t.y * (size.z - s.y - 0.04))
			if _free(q + Vector3(0, 0.17, 0), Vector3(s.x * 0.5, 0.155, s.y * 0.5), yaw):
				var l := root.to_local(q)
				res["table"].append([_r(l.x), _r(l.y), _r(l.z), _r(yaw - root.global_rotation.y), s.x, s.y])
				return


func _rooms(root: Node3D, c: Vector3, res: Dictionary) -> void:
	for i in 220:
		if res["wall"].size() >= 5 and res["floor"].size() >= 6:
			return
		var a := i * 2.399963
		var r := 0.6 + 3.2 * sqrt(i / 220.0)
		var p := c + Vector3(cos(a) * r, 0.0, sin(a) * r)
		if not _ray(c + Vector3(0, 1.3, 0), p + Vector3(0, 1.3, 0)).is_empty():
			continue
		var up := _ray(p + Vector3(0, 1.2, 0), p + Vector3(0, 7.0, 0))
		var down := _ray(p + Vector3(0, 1.0, 0), p - Vector3(0, 0.35, 0))
		if up.is_empty() or down.is_empty():
			continue
		p.y = down["position"].y
		if absf(p.y - c.y) > 0.12:
			continue
		if res["floor"].size() < 6 and _far(root, p, res["floor"], 1.2) and _free(p + Vector3(0, 0.95, 0), Vector3(0.3, 0.88, 0.3), 0.0):
			var l := root.to_local(p)
			res["floor"].append([_r(l.x), _r(l.y), _r(l.z)])
		if res["wall"].size() >= 5:
			continue
		for k in 8:
			var d := Vector3.FORWARD.rotated(Vector3.UP, k * PI / 4.0)
			var hit := _ray(p + Vector3(0, 1.15, 0), p + d * 3.0 + Vector3(0, 1.15, 0))
			var low := _ray(p + Vector3(0, 0.3, 0), p + d * 3.0 + Vector3(0, 0.3, 0))
			if hit.is_empty() or low.is_empty() or absf((hit["position"] as Vector3).distance_to(p) - (low["position"] as Vector3).distance_to(p)) > 0.6 or (hit["collider"] as Node).get_parent() is Door or absf(hit["normal"].y) > 0.1:
				continue
			var nrm := Vector3(hit["normal"].x, 0, hit["normal"].z).normalized()
			var q: Vector3 = hit["position"] + nrm * 0.62
			q.y = p.y
			var yaw := atan2(nrm.x, nrm.z)   # Lehne (+z) von der Wand weg, Gesicht zur Wand
			if _ray(q + Vector3(0, 0.5, 0), q - Vector3(0, 0.1, 0)).is_empty() or not _far(root, q, res["wall"], 1.0):
				continue
			if _free(q + Vector3(0, 0.55, 0), Vector3(0.26, 0.46, 0.28), yaw):
				var l2 := root.to_local(q)
				res["wall"].append([_r(l2.x), _r(l2.y), _r(l2.z), _r(yaw - root.global_rotation.y)])
				break


func _far(root: Node3D, p: Vector3, list: Array, d: float) -> bool:
	for e: Array in list:
		if root.to_global(Vector3(e[0], e[1], e[2])).distance_to(p) < d:
			return false
	return true


func _yard(root: Node3D, id: String, res: Dictionary) -> void:
	var clear := maxf(float(WorldMap.places()[id]["clear"]), 14.0)
	for i in 260:
		if res["yard"].size() >= 5:
			return
		var a := i * 2.399963
		var r := 3.0 + (minf(clear, 26.0) - 3.0) * sqrt(i / 260.0)
		var p := root.global_position + Vector3(cos(a) * r, 0.0, sin(a) * r)
		p.y = Terrain.height_at(p.x, p.z)
		if Terrain.water_level_at(p.x, p.z) > p.y - 0.1 or not WorldMap.cut_at(Vector2(p.x, p.z)).is_empty() or Terrain.road_distance(p.x, p.z) < 5.0:
			continue
		var ok := true
		for k in 8:
			var q := p + Vector3(cos(k * PI / 4.0), 0, sin(k * PI / 4.0)) * 1.6
			ok = ok and absf(Terrain.height_at(q.x, q.z) - p.y) < 0.3
		if not ok or not _far(root, p, res["yard"], 6.0) or not _ray(p + Vector3(0, 0.6, 0), p + Vector3(0, 9.0, 0)).is_empty():
			continue
		if _free(p + Vector3(0, 1.2, 0), Vector3(1.8, 0.95, 1.8), 0.0):
			var l := root.to_local(p)
			res["yard"].append([_r(l.x), _r(l.y), _r(l.z)])
