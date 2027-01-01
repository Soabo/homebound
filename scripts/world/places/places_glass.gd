class_name PlacesGlass
extends RefCounted
## Die letzte Glashütte (Christian 25.12.2026): Hier lässt man den Gläsernen selbst frei. Ein Ofen, der warm ist, obwohl niemand da ist;
## Regale voller Glasformen (Hände, Füße, Rippen, halbe Gesichter); ein Werkbuch. Im Ofen steckt eine Linse, die man brauchen kann.
## Ringsum liegt Schnee, nur auf dem Dach nicht. Ofen und Freilassen: GlassFurnace. Text: research.json „glashuette_werkbuch“.

const SIZE := Vector2(9.0, 7.0)
const H := 3.0


static func build(id: String, root: Node3D) -> bool:
	if id != "glashuette":
		return false
	_hut(root)
	return true


## Waldglas: grünlich, dick, fast klar.
static func forest_glass(a: float = 0.34, tint := Color(0.42, 0.6, 0.47)) -> StandardMaterial3D:
	var key := "forest_glass_%.2f_%s" % [a, tint.to_html()]
	if PlaceKit._m.has(key):
		return PlaceKit._m[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tint.r, tint.g, tint.b, a)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06
	m.metallic_specular = 0.75
	m.rim_enabled = true
	m.rim = 0.7
	m.rim_tint = 0.4
	PlaceKit._m[key] = m
	return m


static func _hut(root: Node3D) -> void:
	var h := PlaceKit.hut(root, "GlassHut", PlaceKit.on_ground(root, 0, -2.0), SIZE, H, 0.0, "wood", "gable", "shingles", 1.1, true)
	_bare_roof(h)
	PlaceDetail.sign(root, "Glashütte", h.position + Vector3(1.9, 2.35, SIZE.y * 0.5 + 0.08), Vector2(1.3, 0.36), 0.0, Color(0.3, 0.22, 0.15), Color(0.85, 0.82, 0.7), 34, false)
	var f := GlassFurnace.new()
	f.name = "GlassFurnace"
	f.position = Vector3(0, 0.06, -0.9)
	h.add_child(f)
	# Fester Boden rund um den Ofen: gestampfter Lehm mit Asche
	BuildKit.cylinder(h, 2.0, 0.02, Vector3(0, 0.065, -0.7), PlaceKit.mat("mud"), false, Vector3.ZERO, -1.0, 24)
	_shelves(h)
	_workplace(h)
	_yard(root, h)


## Auf dem Dach bleibt kein Schnee liegen (eigene Kopie des Dachmaterials ohne Schneedurchgang).
static func _bare_roof(h: Node3D) -> void:
	var copies := {}
	for n in h.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var m := mi.material_override if mi.material_override else (mi.mesh.surface_get_material(0) if mi.mesh and mi.mesh.get_surface_count() > 0 else null)
		if m and SnowCover.has(m):
			if not copies.has(m):
				var c := m.duplicate() as Material
				c.next_pass = null
				copies[m] = c
			mi.material_override = copies[m]


# --- Glasformen ---------------------------------------------------------------------------------------

static func _shelves(h: Node3D) -> void:
	var hx := SIZE.x * 0.5
	var hz := SIZE.y * 0.5
	var spots := [[Vector3(-hx + 0.08, 0.06, 1.55), 90.0, 2.0], [Vector3(hx - 0.08, 0.06, -1.7), -90.0, 2.4], [Vector3(-1.9, 0.06, -hz + 0.08), 0.0, 3.0]]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1899
	for i in spots.size():
		var w: float = spots[i][2]
		var s := PlaceDetail.shelf(h, spots[i][0], spots[i][1], Vector3(w, 2.0, 0.42), 4, "furn")
		s.name = "Shelf%d" % i
		BuildKit.collider_box(s, Vector3(w, 2.0, 0.4), Vector3(0, 1.0, 0.2))
		var forms: Array[Node3D] = []
		for b in range(1, 4):
			var y := 0.06 + 1.92 * b / 3.0 + 0.0125
			var x := -w * 0.5 + 0.16
			while x < w * 0.5 - 0.12:
				var kind := rng.randi() % 5
				var n := Node3D.new()
				n.position = Vector3(x, y, 0.21)
				n.rotation.y = rng.randf_range(-0.25, 0.25)
				s.add_child(n)
				forms.append(n)
				match kind:
					0: hand(n, rng)
					1: foot(n)
					2: ribs(n)
					3: face(n)
					_: bottle(n, rng)
				x += [0.21, 0.17, 0.32, 0.23, 0.13][kind]
		_merge(s, forms)
		# unterstes Brett: Kisten und Stroh
		PlaceDetail.clutter(s, Vector3(0, 0.075, 0.21), Vector2(w - 0.3, 0.3), 300 + i, 4, ["boxes", "bottles"])


## Alle Glasteile eines Regals zu einem Netz je Material (Durchsichtiges fasst der StaticBatcher nicht zusammen).
static func _merge(shelf: Node3D, forms: Array[Node3D]) -> void:
	var tools := {}
	for n in forms:
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var mat := mi.material_override if mi.material_override else mi.mesh.surface_get_material(0)
			if not tools.has(mat):
				tools[mat] = SurfaceTool.new()
				(tools[mat] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
			(tools[mat] as SurfaceTool).append_from(mi.mesh, 0, n.transform * mi.transform)
	for n in forms:
		n.free()
	for mat: Material in tools:
		var out := MeshInstance3D.new()
		out.name = "Glass"
		out.mesh = (tools[mat] as SurfaceTool).commit()
		out.material_override = mat
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.visibility_range_end = 30.0
		shelf.add_child(out, true)


## Eine Hand aus Glas, Finger nach oben, zu dünn und zu lang.
static func hand(p: Node3D, rng: RandomNumberGenerator) -> void:
	var m := forest_glass()
	HandKit.loft(p, PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0.05, 0), Vector3(0, 0.11, 0.005), Vector3(0, 0.17, 0.01)]),
			PackedVector2Array([Vector2(0.034, 0.028), Vector2(0.026, 0.022), Vector2(0.042, 0.018), Vector2(0.044, 0.014)]), m, 10)
	for k in 4:
		var x := -0.033 + k * 0.022
		var l := [0.12, 0.15, 0.145, 0.11][k] as float
		var c := rng.randf_range(0.0, 0.05)
		HandKit.loft(p, PackedVector3Array([Vector3(x, 0.165, 0.01), Vector3(x * 1.15, 0.165 + l * 0.5, 0.012 + c * 0.4), Vector3(x * 1.25, 0.165 + l, 0.012 + c)]),
				PackedVector2Array([Vector2(0.0095, 0.0095), Vector2(0.0078, 0.0078), Vector2(0.002, 0.002)]), m, 7)
	HandKit.loft(p, PackedVector3Array([Vector3(0.036, 0.09, 0.01), Vector3(0.068, 0.13, 0.02), Vector3(0.08, 0.185, 0.03)]),
			PackedVector2Array([Vector2(0.012, 0.012), Vector2(0.009, 0.009), Vector2(0.002, 0.002)]), m, 7)


static func foot(p: Node3D) -> void:
	var m := forest_glass()
	HandKit.loft(p, PackedVector3Array([Vector3(0, 0.035, -0.09), Vector3(0, 0.045, -0.03), Vector3(0, 0.03, 0.06), Vector3(0, 0.016, 0.13)]),
			PackedVector2Array([Vector2(0.028, 0.03), Vector2(0.034, 0.042), Vector2(0.044, 0.026), Vector2(0.046, 0.012)]), m, 10)
	HandKit.loft(p, PackedVector3Array([Vector3(0, 0.06, -0.055), Vector3(0, 0.14, -0.06), Vector3(0, 0.22, -0.055)]),
			PackedVector2Array([Vector2(0.03, 0.032), Vector2(0.023, 0.026), Vector2(0.028, 0.03)]), m, 10)
	for k in 5:
		HandKit.loft(p, PackedVector3Array([Vector3(-0.036 + k * 0.018, 0.014, 0.12), Vector3(-0.04 + k * 0.02, 0.01, 0.175)]), PackedVector2Array([Vector2(0.01, 0.009), Vector2(0.003, 0.003)]), m, 6)


static func ribs(p: Node3D) -> void:
	var m := forest_glass(0.4)
	HandKit.loft(p, PackedVector3Array([Vector3(0, 0.02, -0.07), Vector3(0, 0.2, -0.09), Vector3(0, 0.38, -0.06)]), PackedVector2Array([Vector2(0.014, 0.014)]), m, 7)
	for k in 6:
		var y := 0.09 + k * 0.045
		var r := [0.1, 0.125, 0.135, 0.13, 0.11, 0.08][k] as float
		for s: float in [-1.0, 1.0]:
			var pts := PackedVector3Array()
			for j in 7:
				var a := deg_to_rad(8.0 + j * 24.0)
				pts.append(Vector3(sin(a) * r * s, y - j * 0.007, -cos(a) * r * 0.75))
			HandKit.loft(p, pts, PackedVector2Array([Vector2(0.0075, 0.0075), Vector2(0.006, 0.006), Vector2(0.003, 0.003)]), m, 6)


## Ein halbes Gesicht, wie aus der Form gebrochen: Stirn, eine Augenhöhle, Wange, offener Mund.
static func face(p: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const NX := 16
	const NY := 22
	var pts := []
	for j in NY + 1:
		var v := j / float(NY)
		for i in NX + 1:
			var u := i / float(NX)
			var a := lerpf(-0.35, 1.45, u) - 0.12 * sin(v * 17.0) * (1.0 - u)
			var w := 0.082 * (0.62 + 0.45 * sin(v * PI * 0.86 + 0.32))
			var z := cos(a) * w * 1.05
			var x := sin(a) * w
			var y := v * 0.25
			# Augenhöhle, Nase, Mund
			z -= 0.030 * exp(-(pow((x - 0.034) / 0.02, 2.0) + pow((y - 0.152) / 0.017, 2.0)))
			z += 0.026 * exp(-(pow(x / 0.013, 2.0) + pow((y - 0.118) / 0.03, 2.0)))
			z -= 0.034 * exp(-(pow(x / 0.032, 2.0) + pow((y - 0.054) / 0.016, 2.0)))
			pts.append(Vector3(x - 0.02, y, z - 0.03))
	for j in NY:
		for i in NX:
			var a := j * (NX + 1) + i
			for k: int in [a, a + NX + 1, a + 1, a + 1, a + NX + 1, a + NX + 2]:
				st.add_vertex(pts[k])
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	if not PlaceKit._m.has("glass_face"):
		var fm := forest_glass(0.5).duplicate() as StandardMaterial3D
		fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		PlaceKit._m["glass_face"] = fm
	mi.material_override = PlaceKit._m["glass_face"]
	mi.rotation.x = -0.12
	mi.position.z = 0.02
	p.add_child(mi)


static func bottle(p: Node3D, rng: RandomNumberGenerator) -> void:
	var tint: Color = [Color(0.3, 0.55, 0.36), Color(0.5, 0.42, 0.22), Color(0.4, 0.58, 0.6)][rng.randi() % 3]
	var r := rng.randf_range(0.035, 0.05)
	var t := rng.randf_range(0.18, 0.3)
	BuildKit.lathe(p, PackedVector2Array([Vector2(0.0, 0.0), Vector2(r, 0.004), Vector2(r, t * 0.55), Vector2(r * 0.4, t * 0.75), Vector2(r * 0.32, t), Vector2(r * 0.4, t + 0.008)]), Vector3.ZERO, forest_glass(0.45, tint))


# --- Arbeitsplatz -----------------------------------------------------------------------------------------

static func _workplace(h: Node3D) -> void:
	var iron := PlaceKit.mat("steel_dark")
	var wood := PlaceKit.mat("wood_old")
	# Pult mit dem Werkbuch links vom Eingang, Kerze daneben
	PlaceDetail.table(h, Vector3(-2.75, 0.06, 2.95), Vector3(1.3, 0.78, 0.6), "table")
	BuildKit.box(h, Vector3(0.34, 0.035, 0.26), Vector3(-2.75, 0.862, 2.93), PlaceDetail.col(Color(0.2, 0.12, 0.07), 0.8), false, Vector3(0, 8, 0))
	BuildKit.box(h, Vector3(0.32, 0.02, 0.24), Vector3(-2.75, 0.888, 2.93), PlaceKit.mat("paper"), false, Vector3(0, 8, 0))
	PlaceKit.note(h, "glashuette_werkbuch", Vector3(-2.75, 0.87, 2.93), true)
	PlaceDetail.candle(h, Vector3(-2.3, 0.84, 3.0), 0.1, false)
	# Glasmacherbank: zwei Schienen, auf denen die Pfeife rollt; Marbelplatte
	for sx: float in [-0.45, 0.45]:
		BuildKit.box(h, Vector3(0.07, 0.7, 0.9), Vector3(2.9 + sx, 0.41, 1.9), wood, false)
	BuildKit.box(h, Vector3(0.86, 0.06, 0.5), Vector3(2.9, 0.5, 1.9), wood, false)
	BuildKit.collider_box(h, Vector3(1.0, 0.76, 0.9), Vector3(2.9, 0.44, 1.9))
	HandKit.tube(h, PackedVector3Array([Vector3(2.1, 0.79, 1.75), Vector3(3.6, 0.79, 1.85)]), 0.013, iron, 8)
	BuildKit.sphere(h, 0.06, Vector3(2.08, 0.79, 1.75), forest_glass(0.5), Vector3(1.2, 1, 1), 12)
	# Pfeifen an der Wand rechts neben der Tür
	BuildKit.box(h, Vector3(1.5, 0.07, 0.06), Vector3(2.0, 1.75, SIZE.y * 0.5 - 0.17), wood, false)
	for k in 6:
		HandKit.tube(h, PackedVector3Array([Vector3(1.4 + k * 0.23, 0.066, SIZE.y * 0.5 - 0.32), Vector3(1.4 + k * 0.23, 1.8, SIZE.y * 0.5 - 0.19)]), 0.011, iron, 7)
	# Holz, Sand, Pottasche, Wassertrog
	PlaceKit.loot(h, "Wood", "wood", 4, Vector3(3.55, 0.06, 0.35), "wood")
	# Sandkiste: helle Quarzkörner, eine Schaufel steckt darin
	for q: Array in [[Vector3(1.0, 0.5, 0.04), Vector3(-3.85, 0.31, -2.42)], [Vector3(1.0, 0.5, 0.04), Vector3(-3.85, 0.31, -3.2)], [Vector3(0.04, 0.5, 0.74), Vector3(-3.37, 0.31, -2.81)], [Vector3(0.04, 0.5, 0.74), Vector3(-4.33, 0.31, -2.81)]]:
		BuildKit.box(h, q[0], q[1], wood, false)
	BuildKit.collider_box(h, Vector3(1.0, 0.5, 0.8), Vector3(-3.85, 0.31, -2.81))
	BuildKit.lathe(h, PackedVector2Array([Vector2(0.36, 0.0), Vector2(0.25, 0.08), Vector2(0.1, 0.14), Vector2(0.01, 0.15)]), Vector3(-3.85, 0.36, -2.81), PlaceDetail.col(Color(0.62, 0.57, 0.47), 1.0))
	BuildKit.box(h, Vector3(0.92, 0.3, 0.74), Vector3(-3.85, 0.215, -2.81), PlaceDetail.col(Color(0.62, 0.57, 0.47), 1.0), false)
	PlaceDetail.bucket(h, Vector3(-3.05, 0.06, -2.2), "metal")
	PlaceDetail.bucket(h, Vector3(1.75, 0.06, 0.9), "metal")
	PlaceKit.loot(h, "Food", "food", 1, Vector3(-3.25, 0.86, 2.85), "cans")
	SupplyProps.panes(h, "Panes", 4, Vector3(-4.1, 0.06, 0.55), 90.0)   # was hier zuletzt gemacht wurde
	var tl := PlaceKit.loot(h, "Torches", "torch", 2, Vector3(3.9, 0.06, 2.9), "none")
	for k in 2:
		var v := Node3D.new()
		tl.add_child(v)
		tl.visuals.append(v)
		var st := HandItems.build(v, "torch")
		st.rotation_degrees = Vector3(0, 80 + k * 14, 88)
		st.position = Vector3(k * 0.1, 0.03 + k * 0.03, 0)
	PlaceDetail.lamp(h, Vector3(-2.2, 2.75, 1.2), "hanging_farm", false, 0.0, Color(1.0, 0.85, 0.6), 1.2, 7.0, 1.2)
	# Scherben, Strohhalme
	PlaceDetail.litter(h, Vector3(0.4, 0.065, 1.4), 2.4, 1904, 14, ["leaf", "twig"])


static func _yard(root: Node3D, h: Node3D) -> void:
	# Schmelzwasser hält einen Streifen ums Haus frei
	var c := h.position
	PlaceDetail.ground_patch(root, Rect2(c.x - SIZE.x * 0.5 - 0.9, c.z - SIZE.y * 0.5 - 0.9, SIZE.x + 1.8, 0.9), PlaceKit.mat("mud"), 0.03, 0.9)
	PlaceDetail.ground_patch(root, Rect2(c.x - SIZE.x * 0.5 - 0.9, c.z - SIZE.y * 0.5, 0.9, SIZE.y), PlaceKit.mat("mud"), 0.03, 0.9)
	PlaceDetail.ground_patch(root, Rect2(c.x + SIZE.x * 0.5, c.z - SIZE.y * 0.5, 0.9, SIZE.y), PlaceKit.mat("mud"), 0.03, 0.9)
	# Scherbenhaufen hinter dem Haus, Holzstoß frisch geschlichtet
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 60:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 1.3
		var p := PlaceKit.on_ground(root, 6.6 + cos(a) * r, -3.0 + sin(a) * r)
		var up := maxf(0.42 * (1.0 - r / 1.4), 0.02)
		BuildKit.box(root, Vector3(rng.randf_range(0.06, 0.2), 0.012, rng.randf_range(0.05, 0.16)), p + Vector3(0, up, 0), forest_glass(0.55), false,
				Vector3(rng.randf_range(-35, 35), rng.randf() * 360.0, rng.randf_range(-35, 35)))
	BuildKit.sphere(root, 1.0, PlaceKit.on_ground(root, 6.6, -3.0) + Vector3(0, -0.12, 0), PlaceKit.mat("mud"), Vector3(1.35, 0.5, 1.35), 14)
	for row in 5:
		for k in 9 - row % 2:
			var z := -4.2 + k * 0.24 + (row % 2) * 0.12
			var g := PlaceKit.on_ground(root, -6.1, -3.2)
			PlaceDetail.log_piece(root, 0.115, 1.0, Vector3(-6.1, g.y + 0.1 + row * 0.2, z), Vector3(0, 0, 90))
	BuildKit.collider_box(root, Vector3(1.0, 1.1, 2.3), PlaceKit.on_ground(root, -6.1, -3.2) + Vector3(0, 0.5, 0))
	PlaceDetail.litter(root, Vector3(0, 0, 4.0), 5.0, 1905, 12, ["leaf", "twig"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z))
