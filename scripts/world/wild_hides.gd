class_name WildHides
extends RefCounted
## Verstecke unterwegs im großen Wald (Christian 24.12.2026: „Das Schleichen kommt bisher sowieso zu wenig zur Geltung“):
## hohle Stämme, Felsspalten, Mulden unter umgestürzten Wurzeltellern. Es sind normale Verstecke (`HideSpot`, Stil „open“).
## Je Waldstück wird aus seiner Lage gewürfelt (steht also immer am selben Fleck), meist in Reichweite eines Wegs.
## Werte: data/world/wild_hides.json.

const PATH := "res://data/world/wild_hides.json"
static var _data: Dictionary = {}
static var _log_mesh: ArrayMesh
static var _mats: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = DataDB.load_json(PATH)
	return _data


## Was steht in diesem Waldstück? {} = nichts, sonst {kind, pos, yaw}
static func plan(key: Vector2i, chunk: float, inner: float) -> Dictionary:
	var c := data()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, key.y, 2412))
	if rng.randf() > float(c.get("chance", 0.6)):
		return {}
	var w: Dictionary = c.get("kinds", {"log": 1.0})
	var sum := 0.0
	for k: String in w:
		sum += float(w[k])
	var roll := rng.randf() * sum
	var kind := "log"
	for k: String in w:
		roll -= float(w[k])
		if roll <= 0.0:
			kind = k
			break
	var best := {}
	var bd := INF
	for i in 14:
		var x := key.x * chunk + rng.randf_range(6.0, chunk - 6.0)
		var z := key.y * chunk + rng.randf_range(6.0, chunk - 6.0)
		var yaw := rng.randf() * TAU
		if maxf(absf(x), absf(z)) <= inner + 4.0:
			continue
		var g := Terrain.height_at(x, z)
		var ti := WorldMap.trail_info(x, z).x
		if WorldMap.tree_density(x, z, g) < float(c.get("density", 0.5)) or ti < 5.0 or Terrain.road_distance(x, z) < 8.0 or Terrain.water_level_at(x, z) > g - 0.4 \
				or WorldMap.bog_factor(x, z) > 0.02:
			continue
		var steep := maxf(absf(Terrain.height_at(x + 2.0, z) - Terrain.height_at(x - 2.0, z)), absf(Terrain.height_at(x, z + 2.0) - Terrain.height_at(x, z - 2.0)))
		if steep > 1.7:
			continue
		var free := true
		for id: String in WorldMap.places():
			var pl: Dictionary = WorldMap.places()[id]
			if (pl["pos"] as Vector2).distance_to(Vector2(x, z)) < maxf(float(pl.get("clear", 20.0)), 16.0) + 10.0:
				free = false
				break
		if not free:
			continue
		var d := absf(ti - 14.0) if ti < 1000.0 else 40.0    # am liebsten gut zehn Meter neben einem Weg
		if d < bd:
			bd = d
			best = {"kind": kind, "pos": Vector3(x, g, z), "yaw": yaw}
	return best


## Baut das Versteck in das Waldstück `root` (liegt im Ursprung). trees = Bäume des Stücks (damit kein Stamm mittendrin steht).
static func populate(root: Node3D, key: Vector2i, chunk: float, inner: float, trees: Array = []) -> Node3D:
	var p := settled_plan(key, chunk, inner, trees)
	if p.is_empty():
		return null
	var n := build(String(p["kind"]), p["pos"], float(p["yaw"]))
	n.name = "WildHide_%d_%d" % [key.x, key.y]
	n.get_node("Hide").name = "Hide_%d_%d" % [key.x, key.y]   # eigener Name: die Gegner merken sich benutzte Verstecke einzeln
	root.add_child(n)
	return n


static var _settled: Dictionary = {}


## Wie `plan`, aber schon zwischen die Bäume gerückt (gemerkt je Waldstück).
static func settled_plan(key: Vector2i, chunk: float, inner: float, trees: Array) -> Dictionary:
	if _settled.has(key):
		return _settled[key]
	var p := plan(key, chunk, inner)
	if p.is_empty():
		_settled[key] = p
		return p
	var at: Vector3 = p["pos"]
	# etwas zur Seite rücken, falls ein Baum im Weg steht
	for k in 9:
		var q := at + (Vector3.ZERO if k == 0 else Vector3(cos(k * 0.8), 0, sin(k * 0.8)) * 2.4)
		var ok := true
		for t: Dictionary in trees:
			if t.has("x") and covers({"pos": q, "yaw": p["yaw"]}, float(t["x"]), float(t["z"]), 0.6):   # auch vor dem Eingang kein Stamm
				ok = false
				break
		if ok:
			at = Vector3(q.x, Terrain.height_at(q.x, q.z), q.z)
			break
	p["pos"] = at
	_settled[key] = p
	return p


## Liegt der Kreis (x, z, r) auf dem Versteck oder vor seinem Eingang? Dort wächst kein Felsen (Christian 27.12.: ein Brocken ragte in den Stamm).
static func covers(p: Dictionary, x: float, z: float, r: float) -> bool:
	if p.is_empty():
		return false
	var f := Vector2(sin(float(p["yaw"])), cos(float(p["yaw"])))
	var at := Vector2((p["pos"] as Vector3).x, (p["pos"] as Vector3).z)
	var q := Vector2(x, z)
	return q.distance_to(Geometry2D.get_closest_point_to_segment(q, at - f * 1.9, at + f * 3.0)) < r + 0.75


## Neigung des Bodens unter dem Versteck (lokale +z = Öffnung)
static func _on_slope(at: Vector3, yaw: float, half: float) -> Transform3D:
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var a := at + f * half
	var b := at - f * half
	var ha := Terrain.height_at(a.x, a.z)
	var hb := Terrain.height_at(b.x, b.z)
	var z := Vector3(a.x - b.x, ha - hb, a.z - b.z).normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x).normalized(), z), Vector3(at.x, (ha + hb) * 0.5, at.z))


static func build(kind: String, at: Vector3, yaw: float) -> Node3D:
	match kind:
		"rocks": return _rocks(at, yaw)
		"roots": return _roots(at, yaw)
	return _log(at, yaw)


static func _spot(n: Node3D, label: String, anchor: Vector3, eye: float, move: Vector2, area: Vector3, center: Vector3, exit_dist: float) -> HideSpot:
	var h := HideSpot.new()
	h.name = "Hide"
	h.style = "open"
	h.label = label
	h.anchor = anchor
	h.eye = eye
	h.crouch_drop = minf(eye * 0.3, 0.2)
	h.move = move
	h.face = Vector3(0, 0, 1)
	h.exit_dist = exit_dist
	h.area_size = area
	h.area_center = center
	n.add_child(h)
	return h


static func bark() -> StandardMaterial3D:
	if not _mats.has("bark"):
		var m := StandardMaterial3D.new()
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var b := "res://assets/textures/ground/bark_dead_"
		m.albedo_texture = load(b + "color.jpg")
		m.normal_enabled = true
		m.normal_texture = load(b + "normal.jpg")
		m.roughness = 0.95
		m.albedo_color = Color(0.72, 0.68, 0.64)
		m.vertex_color_use_as_albedo = true
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_mats["bark"] = SnowCover.register(m)
		var i := StandardMaterial3D.new()
		i.albedo_texture = load(b + "color.jpg")
		i.normal_enabled = true
		i.normal_texture = load(b + "normal.jpg")
		i.albedo_color = Color(0.5, 0.37, 0.27)
		i.vertex_color_use_as_albedo = true
		i.roughness = 1.0
		i.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["inner"] = i
	return _mats["bark"]


const LOG_R := 0.66
const LOG_LEN := 3.6


## Hohler, liegender Stamm: außen Rinde, innen morsch und dunkel, vorn offen mit gesplittertem Rand.
static func log_mesh() -> ArrayMesh:
	if _log_mesh:
		return _log_mesh
	bark()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var am := ArrayMesh.new()
	const SEG := 26
	const RINGS := 16
	var jag := PackedFloat32Array()
	for i in SEG:
		jag.append(rng.randf_range(-0.22, 0.14) + 0.14 * sin(TAU * i / SEG * 3.0))
	for part in 2:   # 0 außen, 1 innen
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows: Array = []
		for r in RINGS + 1:
			var t := float(r) / RINGS
			var row: Array = []
			for i in SEG:
				var a := TAU * i / SEG
				var lump := 1.0 + 0.045 * sin(a * 3.0 + t * 5.0) + 0.03 * sin(a * 7.0 - t * 9.0) + 0.02 * sin(t * 31.0 + a * 2.0)
				var rad := LOG_R * lump * lerpf(1.06, 0.9, 1.0 - t) if part == 0 else LOG_R * lerpf(0.7, 0.86, t) * (1.0 + 0.04 * sin(a * 5.0 + t * 12.0))
				var z := lerpf(-LOG_LEN * 0.5, LOG_LEN * 0.5, t)
				if r == RINGS:
					z += jag[i]
				elif r == RINGS - 1:
					z += jag[i] * 0.5
				if part == 1:
					z = lerpf(-LOG_LEN * 0.5 + 0.3, z, smoothstep(0.0, 0.2, t))   # Boden der Höhle – vorher schob sich der erste Ring vor den zweiten
				row.append(Vector3(cos(a) * rad, sin(a) * rad * 0.94, z))
			rows.append(row)
		var shade := func(t: float) -> Color:
			return Color.WHITE if part == 0 else Color(1, 1, 1) * lerpf(0.12, 1.0, pow(t, 1.6))
		for r in RINGS:
			for i in SEG:
				var j := (i + 1) % SEG
				var q := [rows[r][i], rows[r][j], rows[r + 1][j], rows[r + 1][i]]
				var u := [Vector2(float(i) / SEG * 3.0, float(r) / RINGS * 2.4), Vector2(float(i + 1) / SEG * 3.0, float(r) / RINGS * 2.4),
					Vector2(float(i + 1) / SEG * 3.0, float(r + 1) / RINGS * 2.4), Vector2(float(i) / SEG * 3.0, float(r + 1) / RINGS * 2.4)]
				var ts := [float(r) / RINGS, float(r) / RINGS, float(r + 1) / RINGS, float(r + 1) / RINGS]
				for k: int in ([0, 2, 1, 0, 3, 2] if part == 0 else [0, 1, 2, 0, 2, 3]):
					st.set_color(shade.call(ts[k]))
					st.set_uv(u[k])
					st.add_vertex(q[k])
		# hinten zu (außen: gebrochene Scheibe, innen: dunkel)
		for i in SEG:
			var j := (i + 1) % SEG
			var c := Vector3(0, 0, -LOG_LEN * 0.5 + (0.1 if part == 0 else 0.3))
			for v: Vector3 in ([c, rows[0][i], rows[0][j]] if part == 0 else [c, rows[0][j], rows[0][i]]):
				st.set_color(Color(0.75, 0.7, 0.62) if part == 0 else Color(0.1, 0.1, 0.1))
				st.set_uv(Vector2(v.x, v.y))
				st.add_vertex(v)
		if part == 1:
			# Bruchkante vorn zwischen außen und innen
			var outer: Array = []
			for i in SEG:
				var a := TAU * i / SEG
				var lump := 1.0 + 0.045 * sin(a * 3.0 + 5.0) + 0.03 * sin(a * 7.0 - 9.0) + 0.02 * sin(31.0 + a * 2.0)
				outer.append(Vector3(cos(a) * LOG_R * 1.06 * lump, sin(a) * LOG_R * 1.06 * lump * 0.94, LOG_LEN * 0.5 + jag[i]))
			for i in SEG:
				var j := (i + 1) % SEG
				var q := [rows[RINGS][i], outer[i], outer[j], rows[RINGS][j]]
				for k: int in [0, 1, 2, 0, 2, 3]:
					st.set_color(Color(2.2, 2.0, 1.7))
					st.set_uv(Vector2(q[k].x, q[k].y) * 1.5)
					st.add_vertex(q[k])
		st.index()
		st.generate_normals()
		st.generate_tangents()
		st.commit(am)
		am.surface_set_material(part, _mats["bark"] if part == 0 else _mats["inner"])
	_log_mesh = am
	return am


static func _log(at: Vector3, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.transform = _on_slope(at, yaw, LOG_LEN * 0.5)
	# liegt auf der höchsten Bodenwelle auf – sonst schaut der Waldboden innen durch das Holz (Christian 27.12.: „man kann hindurchsehen“)
	var lift := 0.0
	for k in 13:
		for sx: float in [-0.3, 0.0, 0.3]:
			var w := n.transform * Vector3(sx, 0, LOG_LEN * (float(k) / 12.0 - 0.5))
			lift = maxf(lift, Terrain.height_at(w.x, w.z) - w.y - (0.05 if sx != 0.0 else 0.0))
	n.position.y += minf(lift, 0.4)
	var mi := MeshInstance3D.new()
	mi.name = "HollowLog"
	mi.mesh = log_mesh()
	mi.position.y = LOG_R * 0.86
	mi.rotation.z = fposmod(at.x * 1.7, TAU)
	n.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = LOG_R * 0.97
	cy.height = LOG_LEN
	cs.shape = cy
	cs.position.y = LOG_R * 0.86
	cs.rotation_degrees.x = 90
	body.add_child(cs)
	n.add_child(body)
	_spot(n, "Hohler Stamm", Vector3(0, 0.18, LOG_LEN * 0.5 - 1.05), 0.42, Vector2(0.1, 0.55), Vector3(1.5, 1.4, LOG_LEN + 0.5), Vector3(0, 0.62, 0.15), 1.45)
	return n


static func _root_mat() -> Material:
	bark()
	return _mats["inner"]


static var _hulls: Dictionary = {}


## Hülle einer Felsform – einmal berechnet und gemerkt (29.12.: 68 ms je Fels, das waren die großen Ruckler beim Laufen im Wald).
static func hull_points(v: int) -> PackedVector3Array:
	if not _hulls.has(v):
		var h := PropMeshes.rock(0.8, v).create_convex_shape(true, true) as ConvexPolygonShape3D
		_hulls[v] = h.points if h else PackedVector3Array()
	return _hulls[v]


## Alles, was sonst das erste Versteck im Wald ausbremst, schon beim Start vorbereiten.
static func warm() -> void:
	for v in 3:
		hull_points(v)
	log_mesh()
	stone()


static func _rock(n: Node3D, body: StaticBody3D, pos: Vector3, size: Vector3, rot: Vector3, v: int) -> void:
	if not _mats.has("rock"):
		_mats["rock"] = null
	var mi := MeshInstance3D.new()
	mi.name = "Boulder%d" % n.get_child_count()
	mi.mesh = PropMeshes.rock(0.8, v)
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = size
	mi.material_override = stone()
	n.add_child(mi)
	var cs := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for p in hull_points(v):
		pts.append(p * size)
	hull.points = pts
	cs.shape = hull
	cs.position = pos
	cs.rotation_degrees = rot
	body.add_child(cs)


static func stone() -> Material:
	if _mats.get("rock") == null:
		var m := StandardMaterial3D.new()
		m.albedo_texture = TextureFactory.get_texture("stone")
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / 1.2
		m.roughness = 0.95
		Look.apply_photo(m, "rock")
		_mats["rock"] = SnowCover.register(m)
	return _mats["rock"]


## Felsspalte: zwei Brocken, einer dahinter, ein flacher Block liegt darüber.
static func _rocks(at: Vector3, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.transform = _on_slope(at, yaw, 1.5)
	var body := StaticBody3D.new()
	n.add_child(body)
	_rock(n, body, Vector3(-1.25, 0.45, -0.1), Vector3(0.72, 1.15, 1.35), Vector3(4, 12, 8), 0)
	_rock(n, body, Vector3(1.25, 0.4, -0.2), Vector3(0.75, 1.05, 1.25), Vector3(-3, -20, -7), 1)
	_rock(n, body, Vector3(0.05, 0.45, -1.55), Vector3(1.1, 1.0, 0.6), Vector3(0, 5, 0), 2)
	_rock(n, body, Vector3(0.1, 1.45, -0.5), Vector3(1.4, 0.62, 1.2), Vector3(-9, 24, 6), 0)
	_spot(n, "Felsspalte", Vector3(0, 0.05, -0.25), 0.72, Vector2(0.12, 0.3), Vector3(1.6, 1.4, 1.4), Vector3(0, 0.75, 0.35), 1.3)
	return n


## Mulde unter einem umgestürzten Baum: der Wurzelteller steht schräg über einem, Wurzeln hängen herab.
static func _roots(at: Vector3, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.transform = _on_slope(at, yaw, 1.6)
	var body := StaticBody3D.new()
	n.add_child(body)
	# Teller schräg nach vorn geneigt, der Stamm geht nach hinten weg
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(38.0)) * Basis(Vector3.UP, -PI * 0.5)
	FallenTree.root_plate(n, Vector3(0, 1.15, -0.35), tilt, 1.75, int(absf(at.x)) % 3)
	var trunk := BuildKit.cylinder(n, 0.36, 7.0, Vector3(0, 0.62, -4.3), bark(), false, Vector3(-86, 0, 0), 0.27, 12)
	trunk.name = "Trunk"
	for k in 4:
		var x: float = [-0.95, -0.5, 0.62, 1.05][k]
		FleshKit.limb(n, [Vector3(x * 0.8, 1.9, 0.35), Vector3(x, 1.25, 0.75), Vector3(x * 1.12, 0.55, 0.8), Vector3(x * 1.05, 0.0, 0.95)], [0.05, 0.035, 0.024, 0.01], _root_mat(), 6, 4)
	for sx: float in [-1.0, 1.0]:
		_rock(n, body, Vector3(sx * 1.35, 0.15, -0.35), Vector3(0.6, 0.65, 0.85), Vector3(0, 30 * sx, 0), 0)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(2.4, 2.6, 0.5)
	cs.shape = b
	cs.position = Vector3(0, 1.3, -0.85)
	cs.rotation_degrees.x = 30
	body.add_child(cs)
	var c2 := CollisionShape3D.new()
	var cy := CylinderShape3D.new()
	cy.radius = 0.33
	cy.height = 6.4
	c2.shape = cy
	c2.position = Vector3(0, 0.62, -4.4)
	c2.rotation_degrees.x = 94
	body.add_child(c2)
	_spot(n, "Unter den Wurzeln", Vector3(0, 0.02, 0.05), 0.7, Vector2(0.25, 0.15), Vector3(2.0, 1.4, 1.2), Vector3(0, 0.7, 0.55), 1.2)
	return n


## Unter einem Lastwagen oder Auflieger: flach auf dem Bauch. node = Fahrzeug, side = lokale Seite, nach der man hinausschaut.
static func under_truck(node: Node3D, at: Vector3, face: Vector3, area: Vector3, label: String = "Unter dem Laster") -> HideSpot:
	var h := HideSpot.new()
	h.name = "HideUnder"
	h.style = "open"
	h.label = label
	h.anchor = at
	h.eye = 0.36
	h.crouch_drop = 0.1
	h.move = Vector2(0.5, 0.25)
	h.face = face
	h.exit_dist = 1.45
	h.area_size = area
	h.area_center = at + face * 1.0 + Vector3(0, 0.5, 0)
	node.add_child(h)
	return h
