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
