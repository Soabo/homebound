class_name Traces
extends RefCounted
## Spuren der Kreatur, die man morgens findet (Christians Wunsch: erst Andeutungen, dann Auftritte).
## Alles liegt in der Gruppe "traces" und wird mit Einbruch der nächsten Nacht weggeräumt.

static var _mud: StandardMaterial3D
static var _claw: StandardMaterial3D
static var _foot_mesh: PlaneMesh
static var _claw_mesh: QuadMesh


## Bilder von Christian (11.12.): Fußabdruck der Kreatur und Kratzspuren (assets/textures/tracks).
static func _mats() -> void:
	if _mud:
		return
	_mud = _print_mat("creature_foot", Color(0.16, 0.12, 0.09, 0.92))
	_claw = _print_mat("scratches", Color(0.1, 0.08, 0.06, 0.95))
	var ft := _mud.albedo_texture
	_foot_mesh = PlaneMesh.new()
	_foot_mesh.size = Vector2(0.27 * float(ft.get_width()) / ft.get_height(), 0.27)
	var ct := _claw.albedo_texture
	_claw_mesh = QuadMesh.new()
	_claw_mesh.size = Vector2(0.62 * float(ct.get_width()) / ct.get_height(), 0.62)


static func _print_mat(img: String, col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/tracks/%s.png" % img)
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 1.0
	return m


static func _holder(scene: Node, n: String) -> Node3D:
	var h := Node3D.new()
	h.name = n
	h.add_to_group("traces")
	scene.add_child(h)
	return h


## Abdrücke der Kreatur in einer Linie von a nach b.
static func footprints(scene: Node, a: Vector3, b: Vector3, on_floor: float = -1.0) -> void:
	_mats()
	var h := _holder(scene, "Footprints")
	var dir := (b - a)
	dir.y = 0.0
	var n := int(dir.length() / 0.9)
	if n <= 0:
		return
	var step := dir / float(n)
	var yaw := atan2(dir.x, dir.z)
	for i in n:
		var side := 0.22 if i % 2 == 0 else -0.22
		var p := a + step * (i + 0.5) + Vector3(cos(yaw), 0, -sin(yaw)) * side
		p.y = (on_floor if on_floor >= 0.0 else Terrain.height_at(p.x, p.z)) + 0.012
		var foot := MeshInstance3D.new()
		foot.mesh = _foot_mesh
		foot.material_override = _mud
		foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h.add_child(foot)
		foot.position = p
		# Bild: Zehen oben = lokal -z; Laufrichtung ist +z (yaw aus dir) → um 180° drehen, links gespiegelt
		foot.basis = Basis(Vector3.UP, yaw + PI) * Basis.from_scale(Vector3(-1.0 if i % 2 == 1 else 1.0, 1.0, 1.0))


## Schlamm im Haus: Abdrücke von der Stelle, an der sie stand, bis vor die Schlafzimmertür.
static func mud_trail(scene: Node, from: Vector3, to: Vector3) -> void:
	footprints(scene, from, to, Cabin.FLOOR_Y)


## Tiefe Kratzer in einer Außenwand.
static func claw_marks(scene: Node, pos: Vector3, normal: Vector3) -> void:
	_mats()
	var h := _holder(scene, "ClawMarks")
	h.position = pos + normal * 0.18
	h.look_at(h.position + normal, Vector3.UP)
	var mi := MeshInstance3D.new()
	mi.mesh = _claw_mesh
	mi.material_override = _claw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation_degrees.z = 8.0
	h.add_child(mi)


## Morgendliche Spuren rund ums Haus: Abdrücke bis unter ein Fenster, manchmal Kratzer am Holz.
static func morning(scene: Node, rng: RandomNumberGenerator) -> void:
	var windows := scene.get_tree().get_nodes_in_group("entry_point").filter(func(e: Node) -> bool: return e is CabinWindow)
	if windows.is_empty():
		return
	at_entry(scene, windows[rng.randi() % windows.size()] as Node3D, rng)


## Spuren vor einer bestimmten Stelle (auch HouseGuard: wo nachts wirklich etwas war)
static func at_entry(scene: Node, w: Node3D, rng: RandomNumberGenerator) -> void:
	var under: Vector3 = w.call("outside_point")
	var away := Vector3(under.x, 0, under.z).normalized()
	footprints(scene, under + away * 9.0 + Vector3(rng.randf_range(-2, 2), 0, 0), under)
	if rng.randf() < 0.5:
		var n := away
		if absf(n.x) > absf(n.z):
			n = Vector3(signf(n.x), 0, 0)
		else:
			n = Vector3(0, 0, signf(n.z))
		var off := rng.randf_range(1.1, 1.6) * (1.0 if rng.randf() < 0.5 else -1.0)  # neben dem Fenster
		var wall := Vector3(under.x + off * absf(n.z), 1.3, under.z + off * absf(n.x))
		wall.x = signf(n.x) * Cabin.HALF_X if n.x != 0.0 else wall.x
		wall.z = signf(n.z) * Cabin.HALF_Z if n.z != 0.0 else wall.z
		claw_marks(scene, wall, n)
	elif rng.randf() < 0.6:
		hand_on_glass(scene, w as CabinWindow, rng)


## Christian 17.12.: fettiger Abdruck einer zu langen Hand außen auf einer Fensterscheibe (Bild hand_glass).
static func hand_on_glass(scene: Node, w: CabinWindow, rng: RandomNumberGenerator) -> Node3D:
	var path := "res://assets/textures/tracks/hand_glass.png"
	if w == null or w.health <= 0.0 or not ResourceLoader.exists(path):
		return null
	var h := _holder(scene, "GlassHand")
	h.global_transform = w.global_transform
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.albedo_color = Color(0.85, 0.86, 0.82, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 0.25
	var mi := MeshInstance3D.new()
	mi.name = "Print"
	var qm := QuadMesh.new()
	var s := minf(0.34, minf(w.width, w.height) * 0.5)
	qm.size = Vector2(s, s)
	mi.mesh = qm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.add_child(mi)
	# außen vor dem Glas (wie der Atem-Beschlag), etwas schief, mal linke, mal rechte Hand
	mi.position = Vector3(rng.randf_range(-0.25, 0.25) * w.width, w.height * rng.randf_range(0.4, 0.62), 0.19)
	mi.rotation_degrees = Vector3(0, 180, rng.randf_range(-18, 18))
	if rng.randf() < 0.5:
		mi.scale.x = -1.0
	return h


static func clear(scene: Node) -> void:
	for t in scene.get_tree().get_nodes_in_group("traces"):
		t.queue_free()
