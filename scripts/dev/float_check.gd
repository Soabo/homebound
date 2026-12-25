extends Node3D
## Durchlauf nach Baufehlern an allen Orten (Christian 24.12.2026: „Fliegende Abdeckungen. Kannst du sowas nicht in einem generellen
## Durchlauf entfernen?“). Baut jeden Ort einzeln und meldet:
##   SCHWEBT  – Teile, die weder den Boden noch (über andere Teile) etwas berühren, das am Boden steht
##   SCHRIFT  – Schrift, die in oder hinter einer Fläche liegt (verschwindet ab und zu)
##   STECKT   – Teile, die mitten in einem Fahrzeug stehen
## NICHT --headless (Sammel-Netze haben dort keine Lagen): xvfb-run -a godot --path . --rendering-method gl_compatibility --rendering-driver opengl3
##   res://scenes/dev/float_check.tscn -- [--places=a,b] [--gap=0.05] [--out=/tmp/float.txt]

const VEHICLES := ["PoliceCar", "Model"]
var gap := 0.05
var _lines: PackedStringArray = []


func _ready() -> void:
	var ids: Array = WorldMap.places().keys()
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--places="): ids = Array(a.get_slice("=", 1).split(","))
		if a.begins_with("--gap="): gap = float(a.get_slice("=", 1))
		if a.begins_with("--out="): out = a.get_slice("=", 1)
	BuildKit.trace = true
	Look.set_style("klar")
	Look.patch_shaders()
	for id: String in ids:
		await _place(id)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string("\n".join(_lines))
	print("FERTIG: %d Meldungen" % _lines.size())
	get_tree().quit()


func _say(s: String) -> void:
	_lines.append(s)
	print(s)


func _place(id: String) -> void:
	var root: Node3D = null
	match id:
		"hochsitz": root = RangerTower.new()
		"hoehle": root = StreamCave.new()
		"absturz": root = CrashSite.new()
		"struktur": root = AlienStructure.new()
		"huette": root = Cabin.new()
		"schuppen": root = Shed.new()
	if root:
		add_child(root)
	else:
		root = Node3D.new()
		root.name = id
		add_child(root)
		root.global_position = WorldMap.place_point(id)
		if not (PlacesNear.build(id, root) or PlacesDay.build(id, root) or PlacesFar.build(id, root) or PlacesPercht.build(id, root) or PlacesGlass.build(id, root)):
			_say("%s: unbekannt" % id)
	for i in 4:
		await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	_check(id, root)
	print("   %s geprüft (%d ms)" % [id, Time.get_ticks_msec() - t0])
	root.queue_free()
	for i in 3:
		await get_tree().process_frame


## Teil = {node, c (Mitte), a (3 Achsen), h (3 halbe Längen), r (Umkreis)}
func _part(node: Node3D, xf: Transform3D, box: AABB) -> Dictionary:
	var ax: Array[Vector3] = []
	var h: Array[float] = []
	for k in 3:
		var v: Vector3 = xf.basis[k]
		var l := maxf(v.length(), 0.00001)
		ax.append(v / l)
		h.append(maxf(box.size[k] * 0.5 * l, 0.0))
	return {"node": node, "c": xf * box.get_center(), "a": ax, "h": h, "r": Vector3(h[0], h[1], h[2]).length()}


func _check(id: String, root: Node3D) -> void:
	var parts: Array = []
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree() or gi is Label3D or gi is CPUParticles3D or gi is GPUParticles3D:
			continue
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
			if gi.name == "LightShaft":
				continue
			parts.append(_part(gi, gi.global_transform, (gi as MeshInstance3D).mesh.get_aabb()))
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh and (gi as MultiMeshInstance3D).multimesh.mesh:
			var mm := (gi as MultiMeshInstance3D).multimesh
			var n := mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
			for i in mini(n, 1500):
				parts.append(_part(gi, gi.global_transform * mm.get_instance_transform(i), mm.mesh.get_aabb()))
	var n := parts.size()
	var up: PackedInt32Array = []
	up.resize(n)
	for i in n:
		up[i] = i
	# Raster (1,5 m) für Nachbarn; große Teile stehen in vielen Feldern
	var grid := {}
	for i in n:
		var p: Dictionary = parts[i]
		var e := _extent(p) + Vector3.ONE * gap
		var lo := ((p["c"] as Vector3) - e) / 1.5
		var hi := ((p["c"] as Vector3) + e) / 1.5
		for x in range(floori(lo.x), floori(hi.x) + 1):
			for y in range(floori(lo.y), floori(hi.y) + 1):
				for z in range(floori(lo.z), floori(hi.z) + 1):
					var k := Vector3i(x, y, z)
					if not grid.has(k):
						grid[k] = PackedInt32Array()
					grid[k].append(i)
	for cell: PackedInt32Array in grid.values():
		for a in cell.size():
			for b in range(a + 1, cell.size()):
				var ra := _root(up, cell[a])
				var rb := _root(up, cell[b])
				if ra != rb and _touch(parts[cell[a]], parts[cell[b]]):
					up[ra] = rb
	var grounded := {}
	for i in n:
		if _on_ground(parts[i]):
			grounded[_root(up, i)] = true
	var groups := {}
	for i in n:
		var r := _root(up, i)
		if not grounded.has(r):
			if not groups.has(r):
				groups[r] = []
			groups[r].append(i)
	for r: int in groups:
		var g: Array = groups[r]
		var box := AABB(parts[g[0]]["c"], Vector3.ZERO)
		for i: int in g:
			var e := _extent(parts[i])
			box = box.merge(AABB((parts[i]["c"] as Vector3) - e, e * 2.0))
		if maxf(box.size.x, maxf(box.size.y, box.size.z)) < 0.05:
			continue
		var mid := box.get_center()
		var node: Node = parts[g[0]]["node"]
		# Wie weit ist das nächste fremde Teil weg?
		var next := 9.0
		var keep := gap
		for g2: float in [0.08, 0.12, 0.2, 0.35, 0.6, 1.0, 2.0]:
			gap = g2
			for i: int in g:
				for k in n:
					if next > 8.0 and _root(up, k) != r and _touch(parts[i], parts[k]):
						next = g2
			if next < 8.0:
				break
		gap = keep
		_say("%s SCHWEBT %.2f m, Lücke < %.2f: %d Teile, Größe %s, lokal %s, %s" % [id, box.position.y - Terrain.height_at(mid.x, mid.z), next, g.size(),
				str(box.size.snappedf(0.01)), str(root.to_local(mid).snappedf(0.01)), _name(root, node)])
	# Schrift
	for l in root.find_children("*", "Label3D", true, false):
		var lab := l as Label3D
		if not lab.is_visible_in_tree() or lab.no_depth_test or lab.billboard != BaseMaterial3D.BILLBOARD_DISABLED or lab.text.strip_edges() == "":
			continue
		var out := lab.global_basis.z.normalized()
		var at := lab.global_position
		var cell: PackedInt32Array = grid.get(Vector3i(floori(at.x / 1.5), floori(at.y / 1.5), floori(at.z / 1.5)), PackedInt32Array())
		for i in cell:
			var t := _surface(parts[i], at, out)
			if t > -0.001 and t < 0.012 and not String(_name(root, parts[i]["node"])).contains("/Model/"):
				_say("%s SCHRIFT „%s“ liegt %.1f mm hinter %s, lokal %s" % [id, lab.text.replace("\n", " / ").left(40), t * 1000.0, _name(root, parts[i]["node"]), str(root.to_local(at).snappedf(0.01))])
				break
	# Fahrzeuge: steht etwas Fremdes darin?
	for i in n:
		var v: Node3D = parts[i]["node"]
		if not String(v.get_path()).contains("/Model/") or float(parts[i]["r"]) < 1.6:
			continue
		var holder := v
		while holder.get_parent() is Node3D and String(holder.name) != "Model":
			holder = holder.get_parent()
		holder = holder.get_parent()
		for k in n:
			var o: Node3D = parts[k]["node"]
			if k == i or holder.is_ancestor_of(o) or float(parts[k]["r"]) > 1.5 or o == holder:
				continue
			var d: Vector3 = (parts[k]["c"] as Vector3) - (parts[i]["c"] as Vector3)
			var in_it := true
			for x in 3:
				in_it = in_it and absf(d.dot(parts[i]["a"][x])) < float(parts[i]["h"][x]) * 0.92
			if in_it:
				_say("%s STECKT in %s: %s, lokal %s" % [id, _name(root, v), _name(root, o), str(root.to_local(parts[k]["c"]).snappedf(0.01))])


func _name(root: Node, n: Node) -> String:
	var s := String(root.get_path_to(n))
	if n.has_meta("src"):
		return String(n.get_meta("src")) + "  " + s.left(60)
	if n is MeshInstance3D:
		var m := (n as MeshInstance3D).mesh
		s += " (%s)" % (m.resource_path.get_file() if m.resource_path.get_file() != "" else m.get_class())
	return s


static func _extent(p: Dictionary) -> Vector3:
	var e := Vector3.ZERO
	for k in 3:
		e += (p["a"][k] as Vector3).abs() * float(p["h"][k])
	return e


static func _root(up: PackedInt32Array, i: int) -> int:
	while up[i] != i:
		i = up[i]
	return i


func _on_ground(p: Dictionary) -> bool:
	var c: Vector3 = p["c"]
	for s in 9:
		var q := c
		if s < 8:
			for k in 3:
				q += (p["a"][k] as Vector3) * float(p["h"][k]) * (1.0 if s & (1 << k) else -1.0)
		if q.y <= Terrain.height_at(q.x, q.z) + gap + 0.03:
			return true
	return false


## Berühren sich zwei gedrehte Kisten (Trennachsen, mit Spielraum gap)?
func _touch(a: Dictionary, b: Dictionary) -> bool:
	var d: Vector3 = (b["c"] as Vector3) - (a["c"] as Vector3)
	if d.length() > float(a["r"]) + float(b["r"]) + gap:
		return false
	var axes: Array[Vector3] = []
	for k in 3:
		axes.append(a["a"][k])
		axes.append(b["a"][k])
	for i in 3:
		for j in 3:
			var x := (a["a"][i] as Vector3).cross(b["a"][j])
			if x.length_squared() > 0.0001:
				axes.append(x.normalized())
	for ax in axes:
		var ra := 0.0
		var rb := 0.0
		for k in 3:
			ra += absf(ax.dot(a["a"][k])) * float(a["h"][k])
			rb += absf(ax.dot(b["a"][k])) * float(b["h"][k])
		if absf(d.dot(ax)) > ra + rb + gap:
			return false
	return true


## Wie weit liegt die Oberfläche der Kiste in Richtung out vor dem Punkt (m)? Liegt der Punkt seitlich daneben: -1.
static func _surface(p: Dictionary, at: Vector3, out: Vector3) -> float:
	var lo := -INF
	var hi := INF
	var d: Vector3 = at - (p["c"] as Vector3)
	for k in 3:
		var ax: Vector3 = p["a"][k]
		var h := float(p["h"][k])
		var s := d.dot(ax)
		var v := out.dot(ax)
		if absf(v) < 0.0001:
			if absf(s) > h - 0.002:
				return -1.0
			continue
		var t1 := (-h - s) / v
		var t2 := (h - s) / v
		lo = maxf(lo, minf(t1, t2))
		hi = minf(hi, maxf(t1, t2))
	if hi < lo or lo > 0.02:
		return -1.0   # beginnt erst deutlich davor (z. B. ein Rahmen, eine Tür)
	return hi
