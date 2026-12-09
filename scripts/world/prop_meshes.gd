class_name PropMeshes
extends RefCounted
## Netze aus Christians Modellen für MultiMeshes (viele gleiche Teile): Felsen. Die Form kommt aus dem Modell,
## das Aussehen weiter aus den bekannten Materialien (Stein-Foto dreiseitig, Moos, Schnee).

static var _cache := {}


## Felsbrocken (rock_1.glb, verkleinert mit tools/decimate_static.py), auf x/z ±1 und y ±`half_y` gebracht.
## Ohne Datei: die alte Kugel.
static func rock(half_y: float = 0.8) -> Mesh:
	var key := "rock_%.2f" % half_y
	if _cache.has(key):
		return _cache[key]
	var mesh: Mesh = null
	var path := String(VehicleModel.cfg("rock_1").get("file", ""))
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
