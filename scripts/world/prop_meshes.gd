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


## far = einfache Form für die Entfernung (BushLod); null, wenn es keine gibt.
static func bush(variant: int, far: bool = false) -> Mesh:
	var key := "bush_%d%s" % [variant % BUSHES.size(), "_far" if far else ""]
	if _cache.has(key):
		return _cache[key]
	var path := String(VehicleModel.cfg(BUSHES[variant % BUSHES.size()]).get("file", ""))
	if far:
		path = path.replace(".glb", "_far.glb")
	var mesh: Mesh = null
	if ResourceLoader.exists(path):
		var scn := (load(path) as PackedScene).instantiate()
		var mis := scn.find_children("*", "MeshInstance3D", true, false)
		if not mis.is_empty():
			var src := (mis[0] as MeshInstance3D).mesh.get_aabb()
			if not far:
				_bush_box[variant % BUSHES.size()] = src
			elif _bush_box.has(variant % BUSHES.size()) or bush(variant) != null:
				src = _bush_box.get(variant % BUSHES.size(), src)   # gleiche Maße wie die feine Form, sonst springt der Busch beim Umschalten
			mesh = _bush_from(mis[0] as MeshInstance3D, src)
		scn.free()
	_cache[key] = mesh
	return mesh


static var _bush_box: Dictionary = {}   ## Buschform → Maße der feinen Datei


const SINK := 0.17


static func _bush_from(mi: MeshInstance3D, ab: AABB) -> Mesh:
	var src := mi.mesh
	var arr := src.surface_get_arrays(0)
	var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var s := 1.44 / maxf(ab.size.x, ab.size.z)
	var sy := 1.2 / (ab.size.y * (1.0 - SINK))   # gleiche Höhe wie der alte Busch (Deckung im Gebüsch rechnet damit)
	var mid := ab.get_center()
	var foot := ab.position.y + ab.size.y * SINK   # der runde Bauch steckt im Boden (24.12.: mit 6 % schwebten sie wie Bälle)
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
	# 23.12.: Die Büsche blieben im Schnee ganz grün (Dreiecke der Modelle zeigen nach innen) – jetzt Häubchen nach Höhe
	m.set_shader_parameter("snow_hold", 0.95)
	m.set_shader_parameter("dabs", 1.0)
	m.set_shader_parameter("dabs_height", 1.0)
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, m)
	im.generate_lods(25.0, 60.0, [])
	var mesh := im.get_mesh()
	mesh.surface_set_material(0, m)
	return mesh


## Liegender Ast (Christians Modell „branch“): nur die Form. Seine gebackene Farbe zerfiel aus der Nähe in bunte Dreiecke
## (Christian 24.12.: „Was ist mit diesem armen Ast passiert?“) – jetzt runde Normalen und die Totholz-Rinde wie an den Stämmen.
## Rückgabe wie VehicleModel.model_mesh: [Netz, Lage]; [null, …] = Modell fehlt.
static func branch() -> Array:
	if _cache.has("branch"):
		return _cache["branch"]
	var out: Array = [null, Transform3D.IDENTITY]
	if ResourceLoader.exists(String(VehicleModel.cfg("branch").get("file", ""))):
		var bm := VehicleModel.model_mesh("branch")
		var src := bm[0] as Mesh
		if src:
			var arr := src.surface_get_arrays(0)
			var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: Variant = arr[Mesh.ARRAY_INDEX]
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_smooth_group(0)
			var n: int = (idx as PackedInt32Array).size() if idx != null and (idx as PackedInt32Array).size() > 0 else pts.size()
			for i in n:
				st.add_vertex(pts[idx[i]] if n != pts.size() or idx != null and (idx as PackedInt32Array).size() > 0 else pts[i])
			st.index()
			st.generate_normals()
			var m := st.commit()
			var bark := TreeKit.bark_mat("dead").duplicate() as ShaderMaterial
			bark.next_pass = null
			bark.set_shader_parameter("tint", Color(0.72, 0.58, 0.44))   # feuchtes, liegendes Holz: dunkler und brauner als stehendes
			m.surface_set_material(0, SnowCover.register(bark))
			out = [m, bm[1]]
	_cache["branch"] = out
	return out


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


## Lage eines Scheits wie in `firewood`, aber als reiner Transform für `firewood_stack`.
static func firewood_xf(pos: Vector3, length: float, radius: float, roll_deg: float = 0.0, yaw_deg: float = 0.0) -> Transform3D:
	var sz := VehicleModel.size("firewood")
	var spin := Basis(Vector3.BACK, deg_to_rad(roll_deg)) * Basis.from_scale(Vector3(radius * 2.0 / sz.x, radius * 2.0 / sz.y, length / sz.z))
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_deg + 90.0)), pos) * Transform3D(spin, Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, -sz.y * 0.5, 0))


## Viele feste Scheite als ein einziges Teil (29.12.: der Stapel am Hochsitz kostete 105 Zeichenaufrufe, je Schattenlage noch einmal).
static func firewood_stack(parent: Node3D, spots: Array[Transform3D]) -> MultiMeshInstance3D:
	var mm := VehicleModel.model_mesh("firewood")
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mm[0]
	multi.instance_count = spots.size()
	for i in spots.size():
		multi.set_instance_transform(i, spots[i] * (mm[1] as Transform3D))
	var mi := MultiMeshInstance3D.new()
	mi.name = "FirewoodStack"
	mi.multimesh = multi
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	# Schatten werfen schlichte Rundhölzer, etwas dünner als die Scheite (28 statt 2000 Dreiecke je Scheit, je Schattenlage)
	var sz := VehicleModel.size("firewood")
	var rod := CylinderMesh.new()
	rod.top_radius = 0.46
	rod.bottom_radius = 0.46
	rod.height = 0.97
	rod.radial_segments = 7
	rod.rings = 0
	var sm := MultiMesh.new()
	sm.transform_format = MultiMesh.TRANSFORM_3D
	sm.mesh = rod
	sm.instance_count = spots.size()
	var fit := Transform3D(Basis.from_scale(sz) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, sz.y * 0.5, 0))
	for i in spots.size():
		sm.set_instance_transform(i, spots[i] * fit)
	var smi := MultiMeshInstance3D.new()
	smi.name = "FirewoodShadow"
	smi.multimesh = sm
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	parent.add_child(smi)
	return mi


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


## Teil eines Modells in Datei-Koordinaten einsetzen (nicht mittig gerückt wie VehicleModel.build) – für Modelle aus mehreren
## Teilen (Lampenkopf, Lehne + Unterteil des Bürostuhls), die denselben Ursprung haben.
static func part(parent: Node3D, file: String, scl: float, pos := Vector3.ZERO, rot_deg := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = rot_deg
	parent.add_child(n)
	var sc := load("res://assets/models/props/%s.glb" % file) as PackedScene
	if sc == null:
		push_warning("PropMeshes: Modell fehlt: " + file)
		return n
	var m := sc.instantiate() as Node3D
	m.scale = Vector3.ONE * scl
	n.add_child(m)
	if file.begins_with("office_chair"):
		_no_sky_mirror(m, file)
	return n


## Metall spiegelt den Himmel, auch unter dem Schreibtisch: Das Stuhlkreuz leuchtete nachts grün (Christian 30.12.) → matt lackiert.
static func _no_sky_mirror(m: Node3D, file: String) -> void:
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		if not _cache.has("matt_" + file):
			var base := mi.mesh.surface_get_material(0) as StandardMaterial3D
			if base == null:
				return
			var mat := base.duplicate() as StandardMaterial3D
			mat.metallic = 0.0
			mat.metallic_texture = null
			mat.metallic_specular = 0.08
			if file.ends_with("_base"):
				mat.albedo_color = Color(0.42, 0.43, 0.45)   # Metallfarbe ist fast weiß – matt braucht sie ein ruhiges Grau
			_cache["matt_" + file] = mat
		mi.material_override = _cache["matt_" + file]


## Christians Steinchen (22.12.): Netz mit eigenem Aussehen, Mitte im Ursprung, halbe Länge 1, halbe Höhe 0,66.
static func pebble_mesh() -> Mesh:
	if _cache.has("pebble"):
		return _cache["pebble"]
	var mesh: Mesh = null
	var scn := (load("res://assets/models/props/pebble.glb") as PackedScene).instantiate()
	var mis := scn.find_children("*", "MeshInstance3D", true, false)
	if not mis.is_empty():
		mesh = (mis[0] as MeshInstance3D).mesh
	scn.free()
	_cache["pebble"] = mesh
	return mesh


## Ein Steinchen (halbe Länge r) an Ort pos.
static func pebble(parent: Node, r: float, pos: Vector3, rot_deg := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = pebble_mesh()
	mi.scale = Vector3.ONE * r
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


# --- Hängelampen (Christians Modelle 22.12.) ---------------------------------------------------------

## farm = Bauernlampe aus Holz, plain = grüner Blechschirm. s = Maßstab, head = Höhe des Kopfs, top = Höhe der Rosette (Meter).
const PENDANTS := {
	"farm": {"s": 0.526, "head": 0.456, "top": 0.068, "bulb_y": 0.155, "bulb_r": 0.034, "bulb_h": 2.0},
	"plain": {"s": 0.545, "head": 0.277, "top": 0.049, "bulb_y": 0.056, "bulb_r": 0.056, "bulb_h": 1.0},
}
const CHAIN_PITCH := 0.034


## Hängelampe: Ursprung = Decke, Unterkante des Lampenkopfs bei y = -length. Die Kette dazwischen hat so viele Glieder, wie nötig.
## bulb = Leuchtmaterial der Birne (sitzt über der Birne des Modells, damit sie an- und ausgehen kann).
static func pendant(parent: Node3D, kind: String, length: float, bulb: Material) -> Node3D:
	var d: Dictionary = PENDANTS[kind]
	var s := float(d["s"])
	var n := Node3D.new()
	n.name = "Pendant"
	parent.add_child(n)
	var len := maxf(length, float(d["head"]) + float(d["top"]) * 0.5)
	part(n, "lamp_%s_top" % kind, s, Vector3(0, -0.99 * s, 0)).name = "Top"
	part(n, "lamp_%s_head" % kind, s, Vector3(0, -len + 0.997 * s, 0)).name = "Head"
	BuildKit.sphere(n, float(d["bulb_r"]), Vector3(0, -len + float(d["bulb_y"]), 0), bulb, Vector3(1.0, float(d["bulb_h"]), 1.0), 10)
	var gap := len - float(d["head"]) - float(d["top"]) + 0.02
	var count := int(ceilf(gap / CHAIN_PITCH))
	if count > 0:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _chain_link()
		mm.instance_count = count
		for k in count:
			mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, PI * 0.5 * (k % 2) + 0.3),
					Vector3(0, -float(d["top"]) + 0.01 - (k + 0.5) * gap / count, 0)))
		var mi := MultiMeshInstance3D.new()
		mi.name = "Chain"
		mi.multimesh = mm
		mi.material_override = BuildKit.color_mat(Color(0.16, 0.13, 0.11), 0.55, 0.7)
		n.add_child(mi)
	return n


## Ein Kettenglied (länglicher Ring, 5 cm).
static func _chain_link() -> Mesh:
	if _cache.has("chain"):
		return _cache["chain"]
	var pts := PackedVector3Array()
	for i in 13:
		var a := TAU * i / 12.0
		pts.append(Vector3(cos(a) * 0.011, sin(a) * 0.011 + (0.011 if sin(a) >= 0.0 else -0.011), 0))
	var tmp := Node3D.new()
	HandKit.tube(tmp, pts, 0.0032, null, 5)
	_cache["chain"] = (tmp.get_child(0) as MeshInstance3D).mesh
	tmp.free()
	return _cache["chain"]


## Wasserflasche (Christians Modell 25.12.2026). fill 0 = leer, sonst Füllstand 0..1; water = Farbe des Wassers.
static func water_bottle(parent: Node3D, pos: Vector3, yaw: float = 0.0, fill: float = 0.0, tilt: Vector3 = Vector3.ZERO,
		water: Color = Color(0.42, 0.62, 0.78)) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation = Vector3(deg_to_rad(tilt.x), yaw, deg_to_rad(tilt.z))
	parent.add_child(n)
	VehicleModel.prop(n, "water_bottle", Vector3.ZERO)
	if fill > 0.0:
		var h := 0.25
		var prof := PackedVector2Array([Vector2(0.0, 0.012)])
		for q: Vector2 in [Vector2(0.125, 0.0), Vector2(0.139, 0.05), Vector2(0.139, 0.2), Vector2(0.129, 0.3), Vector2(0.122, 0.35), Vector2(0.135, 0.42),
				Vector2(0.138, 0.6), Vector2(0.138, 0.74), Vector2(0.12, 0.8), Vector2(0.092, 0.85)]:
			if q.y <= fill:
				prof.append(Vector2(q.x * h, maxf(q.y * h, 0.012)))
		prof.append(Vector2(prof[prof.size() - 1].x, fill * h))
		prof.append(Vector2(0.0, fill * h))
		var w := BuildKit.lathe(n, prof, Vector3.ZERO, BuildKit.color_mat(water, 0.08), 12)
		w.visibility_range_end = 45.0
	return n
