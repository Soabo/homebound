class_name VehicleModel
## Fahrzeuge und große Gegenstände aus Christians Modelldateien (09.12.2026, KI-Modelle mit Textur).
## Alle Dateien zeigen mit der Front nach +z und sind auf ~2 Einheiten normiert; hier werden sie auf echte Länge
## gebracht und mit den Rädern auf y = 0 gestellt. Größen stehen in data/world/vehicles.json.

const DATA := "res://data/world/vehicles.json"
static var _cfg: Dictionary = {}
static var _boxes: Dictionary = {}   ## Datei → AABB in der Datei (einmal gemessen)


static func cfg(id: String) -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	return _cfg.get(id, {})


## Baut das Modell `id` als Kind von `parent`. Der zurückgegebene Knoten steht mit der Unterkante auf y = 0,
## Front +z; Länge (z) oder Höhe (y) wie in vehicles.json. `outdoor` meldet die Materialien für Schnee an.
static func build(parent: Node3D, id: String, outdoor := true) -> Node3D:
	var c := cfg(id)
	var root := Node3D.new()
	root.name = "Model"
	parent.add_child(root)
	var sc := load(String(c.get("file", ""))) as PackedScene
	if sc == null:
		push_warning("VehicleModel: Datei fehlt für " + id)
		return root
	var m := sc.instantiate() as Node3D
	var box := _box(String(c["file"]), m)
	var sv := _scale(c, box)
	m.scale = sv
	m.position = Vector3(-(box.position.x + box.size.x * 0.5) * sv.x, -box.position.y * sv.y + float(c.get("lift", 0.0)),
			-(box.position.z + box.size.z * 0.5) * sv.z)
	root.add_child(m)
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# Farbe umstellen (vehicles.json): paint = gräulich lackiert, Reifen schwarz; albedo = andere Farbtextur
		if c.has("paint") or c.has("albedo"):
			_recolor(g, c)
		if outdoor and c.get("snow", true):
			for k in g.mesh.get_surface_count():
				var mat := g.mesh.surface_get_material(k) as BaseMaterial3D
				if mat:
					SnowCover.register(mat)
	return root


## Umgefärbtes Material: albedo = andere Farbtextur (z. B. gelbes Wrack, tools/recolor_albedo.py),
## paint = einfarbig gräulich lackiert, Reifen (Teile unten an den Seiten, in Datei-Einheiten) bleiben schwarz.
static func _recolor(g: MeshInstance3D, c: Dictionary) -> void:
	for k in g.mesh.get_surface_count():
		var src := g.get_active_material(k) as BaseMaterial3D
		if src == null:
			continue
		if c.has("paint"):
			var pd: Dictionary = c["paint"]
			var sm := ShaderMaterial.new()
			sm.shader = load("res://shaders/vehicle_paint.gdshader")
			sm.set_shader_parameter("body", Color(float(pd.get("gray", 0.5)), float(pd.get("gray", 0.5)), float(pd.get("gray", 0.5)) * 1.03))
			sm.set_shader_parameter("tire_x", float(pd.get("tire_x", 0.4)))
			sm.set_shader_parameter("tire_y", float(pd.get("tire_y", -0.3)))
			g.set_surface_override_material(k, sm)
		elif c.has("albedo"):
			var mat := src.duplicate() as BaseMaterial3D
			mat.albedo_texture = load(String(c["albedo"]))
			g.set_surface_override_material(k, mat)


## Stellt ein Fahrzeug auf unebenen Boden: Höhe aus den vier Radpunkten, Neigung längs und quer.
## `ground` = Callable(x, z) -> Höhe im Raum des Elternknotens; `id` liefert die Maße. Drehung y vorher setzen.
static func settle(node: Node3D, id: String, ground: Callable) -> void:
	var sz := size(id)
	var hw := sz.x * 0.38
	var hl := sz.z * 0.4
	var b := Basis(Vector3.UP, node.rotation.y)
	var p := node.position
	var hf := 0.5 * (float(ground.call(p.x + (b * Vector3(-hw, 0, hl)).x, p.z + (b * Vector3(-hw, 0, hl)).z))
			+ float(ground.call(p.x + (b * Vector3(hw, 0, hl)).x, p.z + (b * Vector3(hw, 0, hl)).z)))
	var hb := 0.5 * (float(ground.call(p.x + (b * Vector3(-hw, 0, -hl)).x, p.z + (b * Vector3(-hw, 0, -hl)).z))
			+ float(ground.call(p.x + (b * Vector3(hw, 0, -hl)).x, p.z + (b * Vector3(hw, 0, -hl)).z)))
	var hl_ := 0.5 * (float(ground.call(p.x + (b * Vector3(-hw, 0, hl)).x, p.z + (b * Vector3(-hw, 0, hl)).z))
			+ float(ground.call(p.x + (b * Vector3(-hw, 0, -hl)).x, p.z + (b * Vector3(-hw, 0, -hl)).z)))
	var hr := 0.5 * (float(ground.call(p.x + (b * Vector3(hw, 0, hl)).x, p.z + (b * Vector3(hw, 0, hl)).z))
			+ float(ground.call(p.x + (b * Vector3(hw, 0, -hl)).x, p.z + (b * Vector3(hw, 0, -hl)).z)))
	node.position.y = (hf + hb) * 0.5
	node.rotation.x = -atan2(hf - hb, hl * 2.0)
	node.rotation.z = atan2(hl_ - hr, hw * 2.0)


## Netz + Grundlage für MultiMeshes (viele gleiche Stücke, z. B. Kabel, Äste): [Mesh, Transform3D].
## Die Transform bringt das Dateinetz auf die Maße aus vehicles.json (Unterkante y = 0, mittig) – Instanz-Transform * diese.
static func model_mesh(id: String) -> Array:
	var c := cfg(id)
	var sc := load(String(c.get("file", ""))) as PackedScene
	if sc == null:
		return [null, Transform3D.IDENTITY]
	var m := sc.instantiate() as Node3D
	var box := _box(String(c["file"]), m)
	var sv := _scale(c, box)
	var mis := m.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = null
	var local := Transform3D.IDENTITY
	if not mis.is_empty():
		var g := mis[0] as MeshInstance3D
		mesh = g.mesh
		var n: Node = g
		while n != m and n is Node3D:
			local = (n as Node3D).transform * local
			n = n.get_parent()
	m.free()
	var base := Transform3D(Basis.from_scale(sv), Vector3(-(box.position.x + box.size.x * 0.5) * sv.x, -box.position.y * sv.y,
			-(box.position.z + box.size.z * 0.5) * sv.z))
	return [mesh, base * local]


## Echte Maße des gebauten Modells (Breite, Höhe, Länge) – für Kollision und Fundstellen.
static func size(id: String) -> Vector3:
	var c := cfg(id)
	var sc := load(String(c.get("file", ""))) as PackedScene
	if sc == null:
		return Vector3.ONE
	var box: AABB
	if _boxes.has(c["file"]):
		box = _boxes[c["file"]]
	else:
		var m := sc.instantiate() as Node3D
		box = _box(String(c["file"]), m)
		m.free()
	return box.size * _scale(c, box)


## Maßstab je Achse: length (z) oder height (y) bestimmt alles; width/height zusammen mit length stauchen einzelne
## Achsen (für Modelle, deren Verhältnisse nicht ganz stimmen).
static func _scale(c: Dictionary, box: AABB) -> Vector3:
	var s := 1.0
	if c.has("length"):
		s = float(c["length"]) / maxf(box.size.z, 0.001)
	elif c.has("height"):
		s = float(c["height"]) / maxf(box.size.y, 0.001)
	var v := Vector3.ONE * s
	if c.has("length") and c.has("width"):
		v.x = float(c["width"]) / maxf(box.size.x, 0.001)
	if c.has("length") and c.has("height"):
		v.y = float(c["height"]) / maxf(box.size.y, 0.001)
	return v


static func _box(file: String, m: Node3D) -> AABB:
	if _boxes.has(file):
		return _boxes[file]
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		var t := Transform3D.IDENTITY
		var n: Node = g
		while n != m and n is Node3D:
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var b := g.get_aabb()
		for k in 8:
			var p := t * b.get_endpoint(k)
			lo = lo.min(p)
			hi = hi.max(p)
	var box := AABB(lo, hi - lo)
	_boxes[file] = box
	return box
