class_name PropMeshes
extends RefCounted
## Netze aus Christians Modellen für MultiMeshes (viele gleiche Teile): Felsen. Die Form kommt aus dem Modell,
## das Aussehen weiter aus den bekannten Materialien (Stein-Foto dreiseitig, Moos, Schnee).

static var _cache := {}
## Christians Felsformen (09.12.), gleichmäßig verteilt über die Lage des Brockens
const ROCKS := ["rock_1", "rock_2", "rock_3"]


## Wie viele Felsformen es gibt (mindestens 1 = Kugel).
static func rock_variants() -> int:
	var n := 0
	for id in ROCKS:
		if ResourceLoader.exists(String(VehicleModel.cfg(id).get("file", ""))):
			n += 1
	return maxi(n, 1)


## Welche Form ein Brocken bekommt – hängt nur von x ab, damit das Moospolster dieselbe Form erhält.
static func rock_variant(x: float) -> int:
	return int(floorf(absf(x) * 13.7)) % rock_variants()


## Teilt Brocken (und ihre Farben) nach Form auf: Rückgabe [[Transforms, Farben], …] je Form.
static func split_rocks(transforms: Array[Transform3D], cols: Array[Color]) -> Array:
	var n := rock_variants()
	var out := []
	for v in n:
		var tv: Array[Transform3D] = []
		var cv: Array[Color] = []
		out.append([tv, cv])
	for i in transforms.size():
		var v := rock_variant(transforms[i].origin.x)
		(out[v][0] as Array).append(transforms[i])
		(out[v][1] as Array).append(cols[i] if i < cols.size() else Color.WHITE)
	return out


## Christians Büsche (14.12.): Fuß bei y = 0, Breite wie der alte gebaute Busch (Radius 0,72), Höhe im Verhältnis des Modells.
## Material = Laub-Shader (Wind, Schnee, Herbstfarben) mit der Textur des Modells, unten dunkler (Eckpunktfarbe).
## Mit Detailstufen (ImporterMesh.generate_lods), weil im Wald sehr viele davon stehen. null = Modell fehlt.
const BUSHES := ["bush_1", "bush_2", "bush_3"]


static func bush(variant: int) -> Mesh:
	var key := "bush_%d" % variant
	if _cache.has(key):
		return _cache[key]
	var path := String(VehicleModel.cfg(BUSHES[variant % BUSHES.size()]).get("file", ""))
	var mesh: Mesh = null
	if ResourceLoader.exists(path):
		var scn := (load(path) as PackedScene).instantiate()
		var mis := scn.find_children("*", "MeshInstance3D", true, false)
		if not mis.is_empty():
			mesh = _bush_from(mis[0] as MeshInstance3D)
		scn.free()
	_cache[key] = mesh
	return mesh


static func _bush_from(mi: MeshInstance3D) -> Mesh:
	var src := mi.mesh
	var arr := src.surface_get_arrays(0)
	var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ab := src.get_aabb()
	var s := 1.44 / maxf(ab.size.x, ab.size.z)
	var sy := 1.2 / (ab.size.y * 0.94)   # gleiche Höhe wie der alte Busch (Deckung im Gebüsch rechnet damit)
	var mid := ab.get_center()
	var foot := ab.position.y + ab.size.y * 0.06   # unterste Blattreste stecken etwas im Boden
	var out := PackedVector3Array()
	var cols := PackedColorArray()
	out.resize(pts.size())
	cols.resize(pts.size())
	var h := 1.2
	for i in pts.size():
		var p := Vector3((pts[i].x - mid.x) * s, (pts[i].y - foot) * sy, (pts[i].z - mid.z) * s)
		out[i] = p
		cols[i] = Color(1, 1, 1) * lerpf(0.5, 1.05, clampf(p.y / maxf(h, 0.1), 0.0, 1.0))
	arr[Mesh.ARRAY_VERTEX] = out
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TANGENT] = null
	var tex: Texture2D = null
	var sm := src.surface_get_material(0)
	if sm == null:
		sm = mi.get_active_material(0)
	if sm is StandardMaterial3D:
		tex = (sm as StandardMaterial3D).albedo_texture
	var m := BuildKit.foliage_mat("leaves", 0.12, 1.2, 0.0, false, false, 1.0, 0.04).duplicate() as ShaderMaterial
	if tex:
		m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("tint", Color(1.15, 0.9, 0.62))   # Spätherbst
	m.set_shader_parameter("snow_hold", 0.7)
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, m)
	im.generate_lods(25.0, 60.0, [])
	var mesh := im.get_mesh()
	mesh.surface_set_material(0, m)
	return mesh


## Felsbrocken (rock_1.glb, verkleinert mit tools/decimate_static.py), auf x/z ±1 und y ±`half_y` gebracht.
## Ohne Datei: die alte Kugel.
static func rock(half_y: float = 0.8, variant: int = 0) -> Mesh:
	var key := "rock_%.2f_%d" % [half_y, variant]
	if _cache.has(key):
		return _cache[key]
	var mesh: Mesh = null
	var avail: Array = ROCKS.filter(func(id): return ResourceLoader.exists(String(VehicleModel.cfg(id).get("file", ""))))
	var path := String(VehicleModel.cfg(avail[variant % avail.size()]).get("file", "")) if not avail.is_empty() else ""
	if ResourceLoader.exists(path):
		var scn := (load(path) as PackedScene).instantiate()
		var mis := scn.find_children("*", "MeshInstance3D", true, false)
		if not mis.is_empty():
			mesh = _normalized((mis[0] as MeshInstance3D).mesh, half_y)
		scn.free()
	if mesh == null:
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 7
		s.rings = 4
		mesh = s
	_cache[key] = mesh
	return mesh


## Kollision passend zur Felsform (Christian 14.12.: in große Steine konnte man hineinlaufen – vorher eine Kugel).
## t = derselbe Transform wie im MultiMesh. Liefert eine CollisionShape3D am Ort des Brockens (Hülle aus der Modellform).
static func rock_collision(t: Transform3D, half_y: float = 0.8) -> CollisionShape3D:
	var v := rock_variant(t.origin.x)
	var key := "hull_%.2f_%d" % [half_y, v]
	if not _cache.has(key):
		var m := rock(half_y, v)
		var hull := m.create_convex_shape(true, true) as ConvexPolygonShape3D
		_cache[key] = _extreme_points(hull.points if hull else PackedVector3Array())
	var src: PackedVector3Array = _cache[key]
	var pts := PackedVector3Array()
	pts.resize(src.size())
	for i in src.size():
		pts[i] = t.basis * src[i]
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = t.origin
	return cs


## Wenige äußerste Punkte der Hülle (je Richtung einer) – reicht für die Form und baut sich schnell
## (viele Felsen pro Waldstück, Bauzeit pro Bild begrenzt).
static func _extreme_points(src: PackedVector3Array) -> PackedVector3Array:
	if src.size() <= 18:
		return src
	var out := PackedVector3Array()
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				if dx == 0 and dy == 0 and dz == 0:
					continue
				var d := Vector3(dx, dy, dz).normalized()
				var best := src[0]
				for q in src:
					if q.dot(d) > best.dot(d):
						best = q
				if not out.has(best):
					out.append(best)
	return out


static func _normalized(src: Mesh, half_y: float) -> ArrayMesh:
	var arr := src.surface_get_arrays(0)
	var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ab := src.get_aabb()
	var c := ab.get_center()
	var s := Vector3(2.0 / ab.size.x, 2.0 * half_y / ab.size.y, 2.0 / ab.size.z)
	for i in pts.size():
		pts[i] = (pts[i] - c) * s
		if i < nrm.size():
			nrm[i] = (nrm[i] / s).normalized()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = pts
	out[Mesh.ARRAY_NORMAL] = nrm
	out[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return m


## Holzscheit (Christians Modell 11.12., vehicles.json firewood) wie ein liegender Zylinder: Mitte `pos`,
## Länge entlang lokal x (wie BuildKit.cylinder mit Drehung (·, ·, 90)), Radius, Drehung um die Längsachse.
static func firewood(parent: Node3D, pos: Vector3, length: float, radius: float, roll_deg: float = 0.0, yaw_deg: float = 0.0) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Log"
	holder.position = pos
	holder.rotation_degrees = Vector3(0, yaw_deg + 90.0, 0)
	parent.add_child(holder)
	var spin := Node3D.new()
	spin.rotation_degrees.z = roll_deg
	holder.add_child(spin)
	var sz := VehicleModel.size("firewood")
	var m := VehicleModel.build(spin, "firewood", false)
	m.position.y = -sz.y * 0.5
	spin.scale = Vector3(radius * 2.0 / sz.x, radius * 2.0 / sz.y, length / sz.z)
	return holder


## Whiteboard (Christians Modell 11.12., vehicles.json whiteboard) an einer Wand: `center` = Mitte der Tafel, `yaw_deg` = Blickrichtung
## der Vorderseite (0 = +z), `width` in m, `clean` = saubere Rückseite nach vorn (zum Beschriften), `tint` < 1 = dunkler/schmutziger.
static func whiteboard(parent: Node3D, center: Vector3, yaw_deg: float, width: float, clean: bool = false, tint: float = 1.0) -> Node3D:
	var holder := Node3D.new()
	holder.name = "WhiteboardModel"
	holder.position = center
	holder.rotation_degrees.y = yaw_deg
	parent.add_child(holder)
	var sz := VehicleModel.size("whiteboard")
	var s := width / sz.x
	var m := Node3D.new()
	m.rotation_degrees.y = 180.0 if clean else 0.0
	m.scale = Vector3.ONE * s
	m.position = Vector3(0, -sz.y * s * 0.56, 0.001 if clean else 0.01)
	holder.add_child(m)
	var model := VehicleModel.build(m, "whiteboard", false)
	if tint < 0.999:
		_tint(model, tint)
	return holder


## Alle Materialien darunter als Kopie abdunkeln (graue, schmutzige Tafel).
static func _tint(n: Node, f: float) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(i)
			if mat is BaseMaterial3D:
				var c := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				c.albedo_color = Color(c.albedo_color.r * f, c.albedo_color.g * f * 0.97, c.albedo_color.b * f * 0.9, c.albedo_color.a)
				c.roughness = minf(1.0, c.roughness + 0.25)
				mi.set_surface_override_material(i, c)
	for ch in n.get_children():
		_tint(ch, f)
