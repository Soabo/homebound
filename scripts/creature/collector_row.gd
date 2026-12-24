class_name CollectorRow
extends Node3D
## Die Reihe hinter dem Sammler (Christian 24.12.: „Nur Fremde und Tiere“): Menschen in Kapuzenanzügen und Waldtiere gehen lautlos
## hintereinander her, die Köpfe gesenkt, genau auf seinem Weg. Keiner schaut sich um. Keiner hat einen festen Körper.
## Nur wenn er jemanden mitnimmt (oder ein fernes Geräusch hört), drehen alle zugleich den Kopf.

const STRANGER := "res://assets/models/people/stranger.glb"
const FILE_HEIGHT := 1.99
const FILE_FOOT := -0.998

var cfg: CollectorConfig
var members: Array = []             ## {kind, node, gap (Abstand vom Sammler), dist, …}
var turn: float = 0.0               ## 0 = Kopf gesenkt, 1 = alle sehen zu `watch`
var watch := Vector3.INF
var _path: Array[Vector3] = []      ## Weg des Sammlers, neuester Punkt zuerst
var _rng := RandomNumberGenerator.new()
const STEP := 0.3


# --- Figuren -------------------------------------------------------------------------------------------

## Ein Fremder (0 = weißer Schutzanzug mit Maske, 1–3 = dunkle Kapuzenanzüge, über dem Gesicht eine blasse Haut).
static func build_stranger(which: int) -> Dictionary:
	var root := Node3D.new()
	root.name = "Stranger"
	var inst := (load(STRANGER) as PackedScene).instantiate() as Node3D
	root.add_child(inst)
	var h: float = [1.8, 1.74, 1.88, 1.66][which % 4]
	var s := h / FILE_HEIGHT
	inst.scale = Vector3(s * [1.0, 0.94, 1.0, 1.08][which % 4], s, s)
	inst.position.y = -FILE_FOOT * s
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/models/people/stranger_%d.jpg" % (which % 4 + 1))
	m.roughness = 0.9
	m.metallic_specular = 0.25
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = m
	var sk: Skeleton3D = null
	for n in inst.find_children("*", "Skeleton3D", true, false):
		sk = n
	var bones := {}
	if sk:
		for b in sk.get_bone_count():
			bones[sk.get_bone_name(b)] = b
	return {"kind": "stranger", "node": root, "skel": sk, "bones": bones, "inst": inst, "base_y": inst.position.y, "height": h,
		"stride": 0.62, "bow": randf_range(0.5, 0.85), "drag": randf_range(0.0, 1.0)}


static func build_animal(kind: String) -> Dictionary:
	var root := Node3D.new()
	root.name = "Follower_" + kind
	var model := Node3D.new()
	root.add_child(model)
	model.rotation.y = PI            # Tiere schauen nach -z, die Reihe geht nach +z
	var rig := AnimalRig.build(model, kind)
	for c in root.find_children("*", "CollisionObject3D", true, false):
		c.queue_free()
	return {"kind": "animal", "animal": kind, "node": root, "model": model, "rig": rig, "stride": {"deer": 0.62, "fox": 0.4, "lynx": 0.5}.get(kind, 0.5), "bow": randf_range(0.35, 0.6)}


static func _bone(f: Dictionary, n: String, q: Quaternion) -> void:
	var sk: Skeleton3D = f["skel"]
	if sk and (f["bones"] as Dictionary).has(n):
		var b: int = f["bones"][n]
		sk.set_bone_pose_rotation(b, sk.get_bone_rest(b).basis.get_rotation_quaternion() * q)


## walked = zurückgelegter Weg (m), move 0..1 = geht gerade, look = Kopfdrehung (rad, nur wenn turn > 0)
static func pose_stranger(f: Dictionary, walked: float, move: float, look: float, turn: float = 0.0) -> void:
	var ph := walked / float(f["stride"]) * PI
	var amp := 0.4 * move
	for s: Array in [["L", 0.0], ["R", PI]]:
		var w := sin(ph + float(s[1]))
		var lift := maxf(cos(ph + float(s[1])), 0.0)       # vorschwingendes Bein: Knie beugt
		_bone(f, "Thigh" + s[0], Quaternion(Vector3.RIGHT, -w * amp - lift * 0.16 * move))
		_bone(f, "Knee" + s[0], Quaternion(Vector3.RIGHT, (0.1 + lift * (0.62 - 0.25 * float(f["drag"]))) * move))
		# Arme hängen fast still
		_bone(f, "Arm" + s[0], Quaternion(Vector3.RIGHT, w * 0.07 * move + 0.04))
	_bone(f, "Spine", Quaternion(Vector3.RIGHT, 0.12) * Quaternion(Vector3.BACK, sin(ph) * 0.025 * move))
	var bow := float(f["bow"]) * (1.0 - turn * 0.8)
	_bone(f, "Head", Quaternion(Vector3.UP, clampf(look, -1.3, 1.3) * turn) * Quaternion(Vector3.RIGHT, bow))
	(f["inst"] as Node3D).position.y = float(f["base_y"]) - 0.035 * move * absf(sin(ph))


static func pose_animal(f: Dictionary, walked: float, move: float, look: float, delta: float, turn: float = 0.0) -> void:
	var ph := walked / float(f["stride"]) * PI
	var model: Node3D = f["model"]
	for k in 4:
		var leg := model.get_node_or_null("leg%d" % k) as Node3D
		if leg:
			leg.rotation.x = sin(ph + [0.0, PI, PI * 0.5, PI * 1.5][k]) * 0.36 * move
	var head := model.get_node_or_null("head") as Node3D
	if head:
		head.rotation = Vector3(-float(f["bow"]) * (1.0 - turn), clampf(look, -1.2, 1.2) * turn, 0)
	if f["rig"]:
		(f["rig"] as AnimalRig).sync(delta, move > 0.2)


# --- Reihe ---------------------------------------------------------------------------------------------

func setup(c: CollectorConfig, at: Vector3, back: Vector3, seed_val: int = -1) -> void:
	cfg = c
	name = "CollectorRow"
	if seed_val >= 0:
		_rng.seed = seed_val
	else:
		_rng.randomize()
	# Weg rückwärts vorgeben, damit die Reihe von Anfang an hinter ihm steht
	_path.clear()
	for i in 120:
		_path.append(at + back * STEP * i)
	var kinds: Array = []
	var order := [0, 1, 2, 3]
	for i in order.size():
		_swap(order, i, _rng.randi_range(0, 3))
	for i in _rng.randi_range(c.strangers.x, c.strangers.y):
		kinds.append(order[i % 4])
	var pool := ["deer", "deer", "fox", "lynx"]
	for i in _rng.randi_range(c.animals.x, c.animals.y):
		kinds.insert(_rng.randi_range(0, kinds.size()), pool[_rng.randi() % pool.size()])
	var gap := c.row_first
	for k in kinds:
		var f: Dictionary = build_stranger(k) if k is int else build_animal(k)
		f["gap"] = gap
		f["walked"] = _rng.randf() * 5.0
		f["side"] = _rng.randf_range(-0.14, 0.14)
		f["left"] = false
		f["print_at"] = 0.0
		f["pos"] = Vector3.INF
		gap += _rng.randf_range(c.row_gap.x, c.row_gap.y) + (0.5 if not (k is int) else 0.0)
		add_child(f["node"])
		members.append(f)
	advance(at, 0.0)


static func _swap(a: Array, i: int, j: int) -> void:
	var t: Variant = a[i]
	a[i] = a[j]
	a[j] = t


func _at(d: float) -> Vector3:
	var i := d / STEP
	var a := mini(int(i), _path.size() - 1)
	var b := mini(a + 1, _path.size() - 1)
	return _path[a].lerp(_path[b], i - floorf(i))


func length() -> float:
	return float(members[-1]["gap"]) if not members.is_empty() else 0.0


## Der Sammler steht jetzt bei `at`: alle rücken auf seinem Weg nach.
func advance(at: Vector3, delta: float) -> void:
	if _path.is_empty():
		return
	while Vector2(at.x - _path[0].x, at.z - _path[0].z).length() >= STEP:
		_path.push_front(_path[0] + (at - _path[0]).normalized() * STEP)
		if _path.size() > 160:
			_path.pop_back()
	var lead := Vector2(at.x - _path[0].x, at.z - _path[0].z).length()
	for f: Dictionary in members:
		var d := maxf(float(f["gap"]) - lead, 0.0)
		var p := _at(d)
		var fwd := _at(maxf(d - 0.6, 0.0)) - _at(d + 0.6)
		fwd.y = 0.0
		if fwd.length() < 0.01:
			fwd = Vector3(0, 0, 1)
		fwd = fwd.normalized()
		p += Vector3(-fwd.z, 0, fwd.x) * float(f["side"])
		p.y = Terrain.height_at(p.x, p.z)
		var n: Node3D = f["node"]
		var last: Vector3 = f["pos"]
		var moved := 0.0 if last == Vector3.INF else Vector2(p.x - last.x, p.z - last.z).length()
		f["pos"] = p
		f["walked"] = float(f["walked"]) + moved
		var sp := moved / delta if delta > 0.0 else 0.0
		f["move"] = move_toward(float(f.get("move", 0.0)), clampf(sp / 0.8, 0.0, 1.0), delta * 2.5)
		n.global_position = p
		var yaw := atan2(fwd.x, fwd.z)
		n.rotation.y = yaw if last == Vector3.INF else lerp_angle(n.rotation.y, yaw, clampf(delta * 5.0, 0.0, 1.0))
		var look := 0.0
		if turn > 0.0 and watch != Vector3.INF:
			look = wrapf(atan2(watch.x - p.x, watch.z - p.z) - n.rotation.y, -PI, PI)
		if f["kind"] == "stranger":
			pose_stranger(f, float(f["walked"]), float(f["move"]), look, turn)
		else:
			pose_animal(f, float(f["walked"]), float(f["move"]), look, delta, turn)
		_print(f, p, n.rotation.y)


## Abdrücke im Schnee: Schuhe und Hufe, hintereinander.
func _print(f: Dictionary, p: Vector3, yaw: float) -> void:
	var st := SnowTracks.current
	if st == null or float(f["walked"]) - float(f["print_at"]) < float(f["stride"]):
		return
	f["print_at"] = f["walked"]
	f["left"] = not bool(f["left"])
	if not SnowTracks.can_print(p):
		return
	var left: bool = f["left"]
	if f["kind"] == "stranger":
		var side := Vector3(cos(yaw), 0, -sin(yaw)) * (0.11 if left else -0.11)
		st.add_print(st.ring_for("stranger"), p + side, yaw + PI, 1.0, left)
	elif st.animal_ring(String(f["animal"])):
		st._animal_print(String(f["animal"]), p, yaw + PI, left, 0.0)
