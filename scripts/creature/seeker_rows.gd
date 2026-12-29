class_name SeekerRows
extends Node3D
## Was der Sucher durchsucht hat (Christian 29.12.2026): Steine, Zapfen und Zweige, der Größe nach in geraden Reihen auf dem Boden.
## Entsteht nur ungesehen, wird nie erwähnt, verschwindet nach zwei Tagen, wenn man weit weg ist. Nicht gespeichert.

const KEEP_HOURS := 44.0
static var _meshes: Dictionary = {}

var made_at := 0.0
var _t := 5.0


## `toward` = wohin die Reihen zeigen (Lager oder Hütte). null = kein Platz, wird gesehen oder schon genug da.
static func lay(parent: Node, at: Vector3, toward: Vector3, most: int, seed_value: int) -> SeekerRows:
	var old := parent.get_tree().get_nodes_in_group("seeker_rows")
	if old.size() >= most or old.any(func(n: Node) -> bool: return (n as Node3D).global_position.distance_to(at) < 7.0):
		return null
	if Unease.current and Unease.current.sees(at + Vector3(0, 0.2, 0), 60.0):
		return null
	if Cabin.blocks_ground(at, 1.4) or Shed.is_inside(at) or Forest.near_rock(at.x, at.z, 1.0) or Terrain.water_level_at(at.x, at.z) > Terrain.height_at(at.x, at.z) - 0.05:
		return null
	var r := SeekerRows.new()
	r.name = "SeekerRows%d" % (seed_value % 100000)
	parent.add_child(r)
	r.global_position = Vector3(at.x, Terrain.height_at(at.x, at.z), at.z)
	r._build(toward, seed_value)
	return r


func _ready() -> void:
	add_to_group("seeker_rows")
	made_at = TimeManager.get_total_hours()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 5.0
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl and TimeManager.get_total_hours() - made_at > KEEP_HOURS and pl.global_position.distance_to(global_position) > 45.0:
		queue_free()


static func _mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var m: PrimitiveMesh
	if kind == "stone":
		var s := SphereMesh.new()
		s.radius = 0.5
		s.height = 0.62
		s.radial_segments = 7
		s.rings = 4
		s.material = BuildKit.tex_mat("stone", 0.4)
		m = s
	else:
		var c := CylinderMesh.new()
		c.radial_segments = 6
		c.rings = 1
		c.height = 1.0
		c.bottom_radius = 0.16 if kind == "cone" else 0.035
		c.top_radius = 0.05 if kind == "cone" else 0.02
		c.material = BuildKit.tex_mat("bark", 0.4)
		m = c
	_meshes[kind] = m
	return m


func _build(toward: Vector3, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var dir := (toward - global_position) * Vector3(1, 0, 1)
	dir = dir.normalized() if dir.length() > 0.2 else Vector3.FORWARD
	var side := dir.cross(Vector3.UP)
	var kinds := ["stone", "cone", "twig"]
	for row in kinds.size():
		var kind: String = kinds[row]
		var n := rng.randi_range(7, 10)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _mesh(kind)
		mm.instance_count = n
		var along := -1.0
		for i in n:
			var k := float(i) / float(n - 1)
			var size := lerpf(0.06, 0.25, k) if kind == "stone" else lerpf(0.07, 0.2, k) if kind == "cone" else lerpf(0.18, 0.75, k)
			along += 0.05 + (size * 0.7 if kind != "twig" else 0.09)
			var p := dir * along + side * (float(row) - 1.0) * 0.7
			var g := global_position + p
			p.y = Terrain.height_at(g.x, g.z) - global_position.y
			var b := Basis(Vector3.UP, atan2(dir.x, dir.z))
			if kind == "stone":
				p.y += size * 0.2
				b = b.rotated(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(size, size * 0.8, size * 0.9))
			else:
				p.y += size * 0.14 if kind == "cone" else 0.012
				b = b * Basis(Vector3.BACK, PI * 0.5)   # quer zur Reihe hingelegt
				b = b.scaled_local(Vector3(size, size, size) if kind == "cone" else Vector3(0.4, size, 0.4))
			mm.set_instance_transform(i, Transform3D(b, p))
		var mi := MultiMeshInstance3D.new()
		mi.name = "Row_" + kind
		mi.multimesh = mm
		mi.visibility_range_end = 45.0
		add_child(mi)
