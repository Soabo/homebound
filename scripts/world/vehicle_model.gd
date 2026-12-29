class_name VehicleModel
## Fahrzeuge und große Gegenstände aus Christians Modelldateien (09.12.2026, KI-Modelle mit Textur).
## Alle Dateien zeigen mit der Front nach +z und sind auf ~2 Einheiten normiert; hier werden sie auf echte Länge
## gebracht und mit den Rädern auf y = 0 gestellt. Größen stehen in data/world/vehicles.json.

const DATA := "res://data/world/vehicles.json"
static var _cfg: Dictionary = {}
static var _scenes: Dictionary = {}   ## Datei → Szene, nur solange die Welt gebaut wird (`release`)
static var _hold := true


## Modelldatei holen. Beim Weltbau gemerkt: Hält sie niemand fest, lädt Godot sie samt Bildern bei JEDEM Aufruf neu von der Platte
## (29.12.: 0,2 s und zig MB je Aufruf, in einer Schleife mehrere GB).
static func _scene(file: String) -> PackedScene:
	if _scenes.has(file):
		return _scenes[file]
	var sc := load(file) as PackedScene if file != "" else null
	if _hold and sc:
		_scenes[file] = sc
	return sc


## Welt steht: nur vermessene, nirgends aufgestellte Modelle wieder freigeben.
static func release() -> void:
	_hold = false
	_scenes.clear()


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
	var sc := _scene(String(c.get("file", "")))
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
		if c.has("glass") or c.has("metallic"):
			g.material_override = prop_material(id)
		elif c.has("paint") or c.has("albedo"):
			_recolor(g, c)
		if outdoor and c.get("snow", true):
			for k in g.mesh.get_surface_count():
				var mat := g.mesh.surface_get_material(k) as BaseMaterial3D
				if mat:
					SnowCover.register(mat)
	return root


static var _prop_mats: Dictionary = {}   ## id → gemeinsames Material
static var _prop_mesh: Dictionary = {}


## Gemeinsames Material kleiner Dinge: albedo = andere Farbe, metallic/roughness = feste Werte, glass = Deckkraft (durchsichtig).
static func prop_material(id: String) -> BaseMaterial3D:
	if _prop_mats.has(id):
		return _prop_mats[id]
	var c := cfg(id)
	var mm := model_mesh(id)
	var m: BaseMaterial3D = null
	if c.has("glass"):
		var gm := StandardMaterial3D.new()
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.cull_mode = BaseMaterial3D.CULL_DISABLED
		gm.albedo_color = Color(0.86, 0.92, 0.92, float(c["glass"]))
		gm.roughness = 0.04
		gm.metallic_specular = 0.9
		gm.rim_enabled = true   # Ränder heben sich ab, sonst sieht man das Glas kaum
		gm.rim = 0.35
		gm.rim_tint = 0.0
		m = gm
	elif mm[0] != null:
		m = ((mm[0] as Mesh).surface_get_material(0) as BaseMaterial3D).duplicate()
		if c.has("albedo"):
			m.albedo_texture = load(String(c["albedo"]))
		if c.has("clear"):   # Farbbild mit eigener Deckkraft (Wasserflasche: Deckel deckend, Kunststoff durchscheinend)
			m.albedo_texture = load(String(c["clear"]))
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness_texture = null
			m.metallic_texture = null
			m.metallic = 0.0
			m.roughness = 0.12
		if c.has("metallic"):
			m.metallic = float(c["metallic"])
			m.metallic_texture = null
			m.roughness = float(c.get("roughness", 0.2))
			m.roughness_texture = null
	_prop_mats[id] = m
	return m


## Kleines Ding (Flasche, Teller, Glas, Kugel) als ein einzelnes Teil ohne Namen – so fasst der StaticBatcher viele davon zusammen.
## pos = Mitte der Unterkante; tilt in Grad.
static func prop(parent: Node3D, id: String, pos: Vector3, yaw: float = 0.0, tilt: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	if not _prop_mesh.has(id):
		_prop_mesh[id] = model_mesh(id)
	var mm: Array = _prop_mesh[id]
	var mi := MeshInstance3D.new()
	mi.mesh = mm[0]
	mi.material_override = prop_material(id)
	mi.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(tilt.x), yaw, deg_to_rad(tilt.z))), pos) * (mm[1] as Transform3D)
	mi.visibility_range_end = 45.0
	parent.add_child(mi)
	return mi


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
	var sc := _scene(String(c.get("file", "")))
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
	var box: AABB
	if _boxes.has(c.get("file", "")):
		box = _boxes[c["file"]]   # Maße bekannt: Datei nicht noch einmal laden
	else:
		var sc := _scene(String(c.get("file", "")))
		if sc == null:
			return Vector3.ONE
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
