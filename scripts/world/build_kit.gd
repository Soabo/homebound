class_name BuildKit
extends RefCounted
## Werkzeugkasten zum Bauen der Welt per Code:
## Kisten, Zylinder, Wände mit Öffnungen, Materialien.
## Alle Maße in Metern.

static var _materials: Dictionary = {}
static var _wood_shader: Shader
static var _stone_shader: Shader


# --- Materialien --------------------------------------------------------

static func color_mat(color: Color, roughness: float = 0.9, metallic: float = 0.0) -> StandardMaterial3D:
	var key := "c_%s_%.2f_%.2f" % [color.to_html(), roughness, metallic]
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	Look.grime(m)
	_materials[key] = m
	return m


## Eigenes Material pro Aufruf, damit es einzeln an/aus geschaltet werden kann.
static func emissive_mat(color: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


static func glass_mat() -> StandardMaterial3D:
	var key := "glass"
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.55, 0.65, 0.7, 0.1)
	m.roughness = 0.4
	# kaum Glanz: der Lichtfleck der Uhrlampe auf der Scheibe war nachts viel zu hell (Christian 11/2026)
	m.metallic_specular = 0.05
	_materials[key] = m
	return m


static func wood_mat(color: Color, axis: int = 1, stripe: float = 0.28, groove: float = 0.12) -> ShaderMaterial:
	var key := "w_%s_%d_%.2f_%.2f" % [color.to_html(), axis, stripe, groove]
	if _materials.has(key):
		return _materials[key]
	if _wood_shader == null:
		_wood_shader = load("res://shaders/wood_stripes.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _wood_shader
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("axis", axis)
	m.set_shader_parameter("stripe_size", stripe)
	m.set_shader_parameter("groove", groove)
	_materials[key] = m
	return m


static func stone_mat(color: Color, size: float = 0.32) -> ShaderMaterial:
	var key := "s_%s_%.2f" % [color.to_html(), size]
	if _materials.has(key):
		return _materials[key]
	if _stone_shader == null:
		_stone_shader = load("res://shaders/stone.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _stone_shader
	m.set_shader_parameter("base_color", color)
	m.set_shader_parameter("stone_size", size)
	_materials[key] = m
	return m


## Material mit Pixel-Textur, in Weltkoordinaten projiziert (keine UVs nötig).
## repeat_m = wie viele Meter eine Textur-Kachel abdeckt.
static func tex_mat(kind: String, repeat_m: float = 1.0, tint: Color = Color.WHITE,
		roughness: float = 0.9) -> StandardMaterial3D:
	var key := "t_%s_%.2f_%s_%.2f" % [kind, repeat_m, tint.to_html(), roughness]
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = TextureFactory.get_texture(kind)
	m.albedo_color = tint
	m.roughness = roughness
	m.texture_filter = Look.tex_filter()
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	var s := 1.0 / repeat_m
	m.uv1_scale = Vector3(s, s, s)
	_materials[key] = m
	if kind == "rock":
		Look.apply_photo(m, "rock")   # Höhle, Steine: Foto-Fels im klaren Stil
	else:
		Look.dress(m, kind, repeat_m)   # alle übrigen Pixeltexturen → Foto-Satz (Christian 23.12.)
	if kind == "shingles":
		SnowCover.register(m)   # Schnee auf allen Schindeldächern
	return m


## Für bewegte Dinge (Werkzeuge in der Hand, Türen): Texturen am Objekt festmachen statt an der Welt.
## Sonst „wandert“ die Holz-/Metallstruktur über das Objekt, wenn es sich bewegt.
static func localize_materials(n: Node) -> void:
	var list: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		list.append(n)
	for mi: MeshInstance3D in list:
		var m := mi.material_override as StandardMaterial3D
		if m == null and mi.mesh and mi.mesh.get_surface_count() > 0:
			m = mi.get_active_material(0) as StandardMaterial3D
		if m == null or not m.uv1_world_triplanar:
			continue
		var key := "local_%d" % m.get_instance_id()
		if not _materials.has(key):
			var l := m.duplicate() as StandardMaterial3D
			l.uv1_world_triplanar = false
			_materials[key] = l
		mi.material_override = _materials[key]


## Jahresringe: Textur über normale UVs (Deckfläche des Zylinders).
## Stirnholz mit Jahresringen. diameter = Durchmesser des Stamms, auf den EIN Ringbild passen soll (Standard: Scheit 0,32 m).
static func log_end_mat(diameter: float = 0.32) -> StandardMaterial3D:
	var key := "log_end_%.2f" % diameter
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = TextureFactory.get_texture("log_end")
	m.texture_filter = Look.tex_filter()
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3(1.0 / diameter, 1.0 / diameter, 1.0 / diameter)
	m.uv1_offset = Vector3(0.5, 0.5, 0.5)
	m.roughness = 0.9
	if Look.apply_photo(m, "log_end"):
		m.normal_scale = 0.6
	_materials[key] = m
	return m


## Pflanzen-Karte: Textur mit Transparenz, beidseitig sichtbar.
static func cutout_mat(kind: String, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var key := "cut_%s_%s" % [kind, tint.to_html()]
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = TextureFactory.get_texture(kind)
	m.albedo_color = tint
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.4 if Look.smooth else 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = Look.tex_filter()
	m.roughness = 1.0
	m.vertex_color_use_as_albedo = true
	_materials[key] = m
	return m


## Pflanzen-Material, das sich im Wind wiegt (shaders/foliage.gdshader).
## sway = Ausschlag in m bei vollem Wind, height_ref = lokale Höhe für vollen Ausschlag, rigid 1 = ganzes Teil bewegt sich gleich.
static func foliage_mat(kind: String, sway: float, height_ref: float = 1.0, rigid: float = 0.0, alpha: bool = true,
		triplanar: bool = false, tex_scale: float = 1.0, flutter: float = 0.03) -> ShaderMaterial:
	var key := "fol_%s_%.2f_%.2f_%.2f_%s_%s_%.2f_%.2f" % [kind, sway, height_ref, rigid, alpha, triplanar, tex_scale, flutter]
	if _materials.has(key):
		return _materials[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/foliage.gdshader")
	m.set_shader_parameter("albedo_tex", TextureFactory.get_texture(kind))
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("height_ref", height_ref)
	m.set_shader_parameter("rigid", rigid)
	m.set_shader_parameter("use_alpha", alpha)
	m.set_shader_parameter("triplanar", triplanar)
	m.set_shader_parameter("tex_scale", tex_scale)
	m.set_shader_parameter("flutter", flutter)
	_materials[key] = m
	return m


# --- Grundformen --------------------------------------------------------

static func box(parent: Node, size: Vector3, pos: Vector3, mat: Material, collide: bool = true,
		rot_deg: Vector3 = Vector3.ZERO, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if trace:
		traced(mi)
	if Look.smooth and minf(size.x, minf(size.y, size.z)) > 0.012:
		# klarer Stil: abgeschrägte Kanten (Netz je Maß geteilt, Material am Objekt)
		mi.mesh = Look.bevel_box(size)
		mi.material_override = mat
	else:
		var bm := BoxMesh.new()
		bm.size = size
		bm.material = mat
		mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	if node_name != "":
		mi.name = node_name
	parent.add_child(mi)
	if size.y < 0.25 and size.x > 1.5 and size.z > 1.5 and PlaceKit.is_shingles(mat):
		# Dach: von unten sieht man die Schalung, nicht die Schindeln (Christian 23.12.)
		box(mi, Vector3(size.x - 0.06, 0.02, size.z - 0.06), Vector3(0, -size.y * 0.5 - 0.012, 0), PlaceKit.mat("wood_h"), false)
	if collide:
		var shape := BoxShape3D.new()
		shape.size = size
		_attach_collider(mi, shape)
		_auto_occluder(mi, size, mat)
	return mi


# --- Sichtverdeckung (Christian 23.12.2026: „Berechnung von Haus innen und außen“) ------------------------
## Feste, undurchsichtige große Flächen (Wände, Decken, Dächer, Böden) verdecken, was dahinter liegt: Die Engine zeichnet
## es dann gar nicht erst. Drinnen fällt so der Wald hinter den Wänden weg, draußen die ganze Einrichtung.
## Für den Durchlauf nach Schwebendem (scripts/dev/float_check.gd): jedes Teil merkt sich, aus welcher Zeile es kommt.
static var trace := false


static func traced(mi: Node) -> void:
	for f: Dictionary in get_stack():
		if not (String(f["source"]).get_file() in ["build_kit.gd", "place_kit.gd"]):
			mi.set_meta("src", "%s:%d" % [String(f["source"]).get_file(), int(f["line"])])
			return


const OCCLUDER_MIN := 1.4           ## Kisten: zwei Seiten mindestens so groß (m)
const OCCLUDER_WALL_MIN := 0.45     ## Wandstücke dürfen kleiner sein – sie stehen lückenlos nebeneinander
static var _occluder_shapes: Dictionary = {}
static var occluder_count: int = 0


static func _opaque(mat: Material) -> bool:
	var m := mat as BaseMaterial3D
	return m != null and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and m.albedo_color.a > 0.99


static func _auto_occluder(mi: MeshInstance3D, size: Vector3, mat: Material) -> void:
	var big := int(size.x >= OCCLUDER_MIN) + int(size.y >= OCCLUDER_MIN) + int(size.z >= OCCLUDER_MIN)
	if big >= 2 and _opaque(mat):
		occluder(mi, size, Vector3.ZERO)


## Verdecker etwas kleiner als die Fläche selbst, damit an Kanten nie etwas Sichtbares verschwindet.
static func occluder(parent: Node, size: Vector3, pos: Vector3) -> OccluderInstance3D:
	var s := Vector3(maxf(size.x - 0.04, size.x * 0.5), maxf(size.y - 0.04, size.y * 0.5), maxf(size.z - 0.04, size.z * 0.5))
	var key := s.snapped(Vector3.ONE * 0.005)
	if not _occluder_shapes.has(key):
		var b := BoxOccluder3D.new()
		b.size = s
		_occluder_shapes[key] = b
	var o := OccluderInstance3D.new()
	o.name = "Occluder"
	o.occluder = _occluder_shapes[key]
	o.position = pos
	parent.add_child(o)
	occluder_count += 1
	return o


## Kiste über zwei Eckpunkte (min/max) – praktisch für Räume und Möbel.
static func box_mm(parent: Node, from: Vector3, to: Vector3, mat: Material, collide: bool = true,
		node_name: String = "") -> MeshInstance3D:
	var lo := Vector3(minf(from.x, to.x), minf(from.y, to.y), minf(from.z, to.z))
	var hi := Vector3(maxf(from.x, to.x), maxf(from.y, to.y), maxf(from.z, to.z))
	return box(parent, hi - lo, (lo + hi) * 0.5, mat, collide, Vector3.ZERO, node_name)


## Vierkant-Balken von a nach b (lokale Koordinaten des Elternknotens).
static func beam_between(parent: Node, a: Vector3, b: Vector3, thick: float, mat: Material) -> MeshInstance3D:
	var d := b - a
	var bx := box(parent, Vector3(thick, thick, d.length()), (a + b) * 0.5, mat, false)
	var n := d.normalized()
	bx.transform = Transform3D(Basis.looking_at(n, Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT), (a + b) * 0.5)
	return bx


static func cylinder(parent: Node, radius: float, height: float, pos: Vector3, mat: Material,
		collide: bool = false, rot_deg: Vector3 = Vector3.ZERO, top_radius: float = -1.0,
		segments: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if trace:
		traced(mi)
	var cm := CylinderMesh.new()
	cm.bottom_radius = radius
	cm.top_radius = radius if top_radius < 0.0 else top_radius
	cm.height = height
	cm.radial_segments = Look.segments(segments)
	cm.rings = 1
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	if collide:
		var shape := CylinderShape3D.new()
		shape.radius = maxf(radius, cm.top_radius)
		shape.height = height
		_attach_collider(mi, shape)
	return mi


static func sphere(parent: Node, radius: float, pos: Vector3, mat: Material,
		scale: Vector3 = Vector3.ONE, segments: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if trace:
		traced(mi)
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = Look.segments(segments)
	sm.rings = maxi(Look.segments(segments) / 2, 4)
	sm.material = mat
	mi.mesh = sm
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi


## Drehkörper aus einem Profil (x = Radius, y = Höhe), z. B. Fässer, Reifen, Kannen.
static func lathe(parent: Node, profile: PackedVector2Array, pos: Vector3, mat: Material,
		segments: int = 16, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in profile.size() - 1:
		var a := profile[i]
		var b := profile[i + 1]
		var slope := Vector2(b.y - a.y, -(b.x - a.x)).normalized()
		for k in segments:
			var t0 := TAU * k / segments
			var t1 := TAU * (k + 1) / segments
			var d0 := Vector3(cos(t0), 0, sin(t0))
			var d1 := Vector3(cos(t1), 0, sin(t1))
			var q := [d0 * a.x + Vector3(0, a.y, 0), d1 * a.x + Vector3(0, a.y, 0),
					d1 * b.x + Vector3(0, b.y, 0), d0 * b.x + Vector3(0, b.y, 0)]
			var n := [d0 * slope.x + Vector3(0, slope.y, 0), d1 * slope.x + Vector3(0, slope.y, 0)]
			var uv := [Vector2(float(k) / segments, a.y), Vector2(float(k + 1) / segments, a.y),
					Vector2(float(k + 1) / segments, b.y), Vector2(float(k) / segments, b.y)]
			# Reihenfolge so, dass die Außenseite die Vorderseite ist
			for idx: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal(n[0] if idx == 0 or idx == 3 else n[1])
				st.set_uv(uv[idx])
				st.add_vertex(q[idx])
	var mi := MeshInstance3D.new()
	if trace:
		traced(mi)
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


## Unsichtbarer Kollisionskörper, z. B. als Rampe unter einer Treppe.
## Fester Körper in Form eines (gestauchten) Balls – für Felsbrocken aus `sphere` mit `scale`. radii = Halbachsen.
static func collider_ellipsoid(parent: Node, radii: Vector3, pos: Vector3, body_name: String = "") -> StaticBody3D:
	var body := StaticBody3D.new()
	if body_name != "":
		body.name = body_name
	body.position = pos
	var pts := PackedVector3Array()
	for iy in range(-2, 3):
		var lat := iy * PI / 5.0
		var ring := 1 if absi(iy) == 2 else 8
		for k in ring:
			var a := TAU * k / ring + iy * 0.3
			pts.append(Vector3(cos(lat) * cos(a), sin(lat), cos(lat) * sin(a)) * radii)
	pts.append(Vector3(0, radii.y, 0))
	pts.append(Vector3(0, -radii.y, 0))
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = sh
	body.add_child(cs)
	parent.add_child(body)
	return body


static func collider_box(parent: Node, size: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation_degrees = rot_deg
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	parent.add_child(body)
	return body


## Gerade Wand von a nach b (Draufsicht, x/z) mit Öffnungen.
## openings: Liste von Vector4(mitte_entlang_wand, breite, unterkante, oberkante)
static func wall(parent: Node, a: Vector2, b: Vector2, y0: float, height: float, thickness: float,
		mat: Material, openings: Array = [], node_name: String = "Wall") -> Node3D:
	mat = PlaceKit.wall_mat(mat)
	var root := Node3D.new()
	root.name = node_name
	parent.add_child(root)
	var d := b - a
	var length := d.length()
	var dir := d / length
	root.position = Vector3(a.x, y0, a.y)
	root.rotation.y = -atan2(dir.y, dir.x)

	var sorted := openings.duplicate()
	sorted.sort_custom(func(p: Vector4, q: Vector4) -> bool: return p.x < q.x)
	# Öffnungen übereinander (Kirchturm: Tor, Schlitz, Schallfenster): in Spalten zerlegen. Bis 22.12. füllte die obere
	# Öffnung die untere wieder zu – das Tor von Altenreuth war über 1,80 m vermauert, die Kirche unbetretbar.
	var stacked := false
	for i in range(1, sorted.size()):
		if sorted[i].x - sorted[i].y * 0.5 < sorted[i - 1].x + sorted[i - 1].y * 0.5 - 0.001:
			stacked = true
	if stacked:
		var xs: Array[float] = [0.0, length]
		for o: Vector4 in sorted:
			xs.append(clampf(o.x - o.y * 0.5, 0.0, length))
			xs.append(clampf(o.x + o.y * 0.5, 0.0, length))
		xs.sort()
		for i in xs.size() - 1:
			if xs[i + 1] - xs[i] < 0.002:
				continue
			var m := (xs[i] + xs[i + 1]) * 0.5
			var holes: Array = sorted.filter(func(o: Vector4) -> bool: return absf(o.x - m) < o.y * 0.5)
			holes.sort_custom(func(p: Vector4, q: Vector4) -> bool: return p.z < q.z)
			var y := 0.0
			for o: Vector4 in holes:
				if o.z > y + 0.001:
					_wall_piece(root, xs[i], xs[i + 1], y, o.z, thickness, mat)
				y = maxf(y, o.w)
			if y < height - 0.001:
				_wall_piece(root, xs[i], xs[i + 1], y, height, thickness, mat)
		return root
	var cursor := 0.0
	for o: Vector4 in sorted:
		var s := o.x - o.y * 0.5
		var e := o.x + o.y * 0.5
		if s > cursor + 0.001:
			_wall_piece(root, cursor, s, 0.0, height, thickness, mat)
		if o.z > 0.001:
			_wall_piece(root, s, e, 0.0, o.z, thickness, mat)
		if o.w < height - 0.001:
			_wall_piece(root, s, e, o.w, height, thickness, mat)
		cursor = e
	if cursor < length - 0.001:
		_wall_piece(root, cursor, length, 0.0, height, thickness, mat)
	return root


## Stück einer Rundholzwand: liegende Stämme von a nach b (Draufsicht),
## an Öffnungen unterbrochen, an den Enden überstehend (Eckköpfe).
## openings wie bei wall(); first_row_y = Mitte der untersten Stammlage.
static func log_wall(parent: Node, a: Vector2, b: Vector2, first_row_y: float, top_y: float,
		radius: float, overhang: float, mat: Material, openings: Array = []) -> Node3D:
	var root := Node3D.new()
	root.name = "Logs"
	parent.add_child(root)
	var d := b - a
	var length := d.length()
	var dir := d / length
	root.position = Vector3(a.x, 0, a.y)
	root.rotation.y = -atan2(dir.y, dir.x)
	var step := radius * 1.85
	var y := first_row_y
	var row := 0
	while y <= top_y:
		# Freie Abschnitte dieser Lage bestimmen
		var cuts: Array[Vector2] = []
		for o: Vector4 in openings:
			if y + radius * 0.6 > o.z and y - radius * 0.6 < o.w:
				cuts.append(Vector2(o.x - o.y * 0.5, o.x + o.y * 0.5))
		cuts.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
		var start := -overhang
		var segments: Array[Vector2] = []
		for c in cuts:
			if c.x > start + 0.05:
				segments.append(Vector2(start, c.x))
			start = c.y
		if length + overhang > start + 0.05:
			segments.append(Vector2(start, length + overhang))
		var rr := radius * (0.92 + 0.08 * sin(float(row) * 2.3))
		for s in segments:
			var len := s.y - s.x
			cylinder(root, rr, len, Vector3((s.x + s.y) * 0.5, y, 0), mat, false,
					Vector3(0, 0, 90), -1.0, 12)
			# Stammenden mit Jahresringen
			for e: float in [s.x - 0.004, s.y + 0.004]:
				cylinder(root, rr * 0.97, 0.01, Vector3(e, y, 0), log_end_mat(), false, Vector3(0, 0, 90), -1.0, 12)
		y += step
		row += 1
	_log_fillers(root, openings, first_row_y, top_y, radius, step, mat)
	return root


## Ganze Stammlagen weichen einem Fenster aus – darüber und darunter bliebe ein Loch bis zur Innenwand (Christian 27.12., Badfenster).
## Dort sitzt ein behauenes Kantholz zwischen den Stammenden.
static func _log_fillers(root: Node3D, openings: Array, first_row_y: float, top_y: float, radius: float, step: float, mat: Material) -> void:
	for o: Vector4 in openings:
		var lo := INF
		var hi := -INF
		var y := first_row_y
		while y <= top_y:
			if y + radius * 0.6 > o.z and y - radius * 0.6 < o.w:
				lo = minf(lo, y - step * 0.5)
				hi = maxf(hi, y + step * 0.5)
			y += step
		for g: Vector2 in [Vector2(lo - 0.03, o.z), Vector2(o.w, hi + 0.03)]:
			if is_finite(g.x) and is_finite(g.y) and g.y - g.x > 0.05 and g.x > first_row_y - radius:
				var f := box(root, Vector3(o.y + 0.02, g.y - g.x, radius * 1.86), Vector3(o.x, (g.x + g.y) * 0.5, 0), mat, false)
				f.name = "LogFiller"


## Dreieckiger Giebel (Prisma). Basis liegt auf y=0, Spitze bei y=height.
static func gable(parent: Node, base_width: float, height: float, thickness: float, pos: Vector3,
		rot_y_deg: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := base_width * 0.5
	var ht := thickness * 0.5
	var f := [Vector3(-hw, 0, ht), Vector3(hw, 0, ht), Vector3(0, height, ht)]
	var k := [Vector3(-hw, 0, -ht), Vector3(hw, 0, -ht), Vector3(0, height, -ht)]
	_tri(st, f[0], f[1], f[2])
	_tri(st, k[0], k[2], k[1])
	_quad(st, f[0], k[0], k[1], f[1])
	_quad(st, f[1], k[1], k[2], f[2])
	_quad(st, f[2], k[2], k[0], f[0])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	if trace:
		traced(mi)
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees.y = rot_y_deg
	parent.add_child(mi)
	return mi


# --- intern -------------------------------------------------------------

static func _wall_piece(root: Node3D, s: float, e: float, y_from: float, y_to: float,
		thickness: float, mat: Material) -> void:
	var size := Vector3(e - s, y_to - y_from, thickness)
	var pos := Vector3((s + e) * 0.5, (y_from + y_to) * 0.5, 0.0)
	if mat == null:
		collider_box(root, size, pos)
		if size.x >= OCCLUDER_WALL_MIN and size.y >= OCCLUDER_WALL_MIN:
			occluder(root, size, pos)
	else:
		box(root, size, pos, mat, true)
		# box() nimmt nur große Flächen – schmale Wandstücke neben Fenstern hier dazu
		if minf(size.x, size.y) < OCCLUDER_MIN and size.x >= OCCLUDER_WALL_MIN and size.y >= OCCLUDER_WALL_MIN and _opaque(mat):
			occluder(root, size, pos)


static func _attach_collider(mi: MeshInstance3D, shape: Shape3D) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	# Godot nutzt im Uhrzeigersinn orientierte Vorderseiten.
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tri(st, a, b, c)
	_tri(st, a, c, d)
