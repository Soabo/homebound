class_name AnimalRig
extends Node3D
## Christians Tiermodelle (10.12.2026). Die Dateien hatten kein Skelett – tools/rig_quadruped.py rechnet bei
## Reh, Fuchs, Wolf und Luchs Knochen ein (Root, Leg0..3, Knee0..3, Head, Tail). Hase und Igel bleiben starr.
## build() setzt das Modell in den Modell-Knoten eines Animal (Front nach -z, Füße auf y = 0) und legt unsichtbare
## Hilfsknoten „leg0..3“, „head“, „tail“ an. Animal bewegt diese wie bei den alten gebauten Tieren;
## sync() überträgt ihre Drehung jedes Bild auf die Knochen, die Knie beugen sich beim Vorschwingen von selbst.
## Größen und Knochen-Lage: data/world/animal_models.json.

const DATA_PATH := "res://data/world/animal_models.json"
static var _data: Dictionary = {}

var skeleton: Skeleton3D
var eye_node: Node3D           ## Augenmitte (für den Augenreflex)
var _bones: Dictionary = {}    ## Hilfsknoten-Name → Knochen-Index
var _knees: Array[int] = []
var _rest: Dictionary = {}     ## Knochen-Index → Ruhedrehung
var _proxies: Dictionary = {}
var _prev_leg: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _bend: Array[float] = [0.0, 0.0, 0.0, 0.0]


static func cfg(kind: String) -> Dictionary:
	if _data.is_empty():
		_data = DataDB.load_json(DATA_PATH)
	return _data.get(kind, {})


static func has_model(kind: String) -> bool:
	var c := cfg(kind)
	return not c.is_empty() and ResourceLoader.exists(String(c.get("file", "")))


## Baut das Modell in model (Animal._model). Gibt null zurück, wenn es keins gibt (dann bleibt das alte gebaute Tier).
static func build(model: Node3D, kind: String) -> AnimalRig:
	if not has_model(kind):
		return null
	var c := cfg(kind)
	var rig := AnimalRig.new()
	rig.name = "Rig"
	model.add_child(rig)
	var inst := (load(String(c["file"])) as PackedScene).instantiate() as Node3D
	inst.name = "Mesh"
	rig.add_child(inst)
	var box := AABB()
	var first := true
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		box = g.get_aabb() if first else box.merge(g.get_aabb())
		first = false
	var s := 1.0
	if c.has("height"):
		s = float(c["height"]) / maxf(box.size.y, 0.001)
	elif c.has("length"):
		s = float(c["length"]) / maxf(box.size.z, 0.001)
	# Datei-Front +z → Tier-Front -z (wie alle Animal-Modelle): halbe Drehung um die Hochachse
	inst.scale = Vector3.ONE * s
	inst.rotation_degrees.y = 180.0
	inst.position = Vector3((box.position.x + box.size.x * 0.5) * s, -box.position.y * s, (box.position.z + box.size.z * 0.5) * s)
	rig.set_meta("scale", s)
	for n in inst.find_children("*", "Skeleton3D", true, false):
		rig.skeleton = n as Skeleton3D
	rig._setup(model, c)
	return rig


func _setup(model: Node3D, c: Dictionary) -> void:
	if skeleton:
		var names := {"Root": "", "Head": "head", "Tail": "tail"}
		for k in 4:
			names["Leg%d" % k] = "leg%d" % k
		for b in skeleton.get_bone_count():
			_rest[b] = skeleton.get_bone_rest(b).basis.get_rotation_quaternion()
			var bn := skeleton.get_bone_name(b)
			if bn.begins_with("Knee"):
				_knees.append(b)
			elif names.get(bn, "") != "":
				_bones[names[bn]] = b
	# Hilfsknoten (Animal sucht sie per Namen im Modell)
	for pn in ["leg0", "leg1", "leg2", "leg3", "head", "tail"]:
		var p := Node3D.new()
		p.name = pn
		model.add_child(p)
		_proxies[pn] = p
	# Augen: am Kopf-Knochen (bzw. am Modell), Lage in Datei-Einheiten
	var eye: Array = c.get("eye", [0.1, 0.3, 0.8])
	var holder: Node3D = self
	if skeleton and _bones.has("head"):
		var att := BoneAttachment3D.new()
		att.bone_idx = _bones["head"]
		skeleton.add_child(att)
		holder = att
		eye_node = Node3D.new()
		holder.add_child(eye_node)
		eye_node.position = Vector3(0, float(eye[1]), float(eye[2])) - skeleton.get_bone_global_rest(_bones["head"]).origin
	else:
		eye_node = Node3D.new()
		get_node("Mesh").add_child(eye_node)
		eye_node.position = Vector3(0, float(eye[1]), float(eye[2]))
	eye_node.name = "Eyes"
	eye_node.set_meta("spread", float(eye[0]))


## Augenkugeln für den Reflex (Material vom Animal). Additiv: ohne Licht unsichtbar.
func add_eyes(mat: StandardMaterial3D, radius_m: float) -> void:
	if eye_node == null:
		return
	var s := float(get_meta("scale", 1.0))
	var sp := float(eye_node.get_meta("spread", 0.1))
	for sx: float in [-1.0, 1.0]:
		BuildKit.sphere(eye_node, radius_m / s, Vector3(sx * sp, 0, 0), mat, Vector3.ONE, 6)


func eye_position() -> Vector3:
	return eye_node.global_position if eye_node else global_position + Vector3(0, 0.5, 0)


## Jedes Bild: Drehung der Hilfsknoten auf die Knochen. Die Datei ist um 180° gedreht → x und z drehen andersherum.
func sync(delta: float, moving: bool) -> void:
	if skeleton == null:
		return
	for pn: String in _bones:
		var p: Node3D = _proxies.get(pn)
		if p == null:
			continue
		var r := p.rotation
		var q := Quaternion.from_euler(Vector3(-r.x, r.y, -r.z))
		skeleton.set_bone_pose_rotation(_bones[pn], _rest[_bones[pn]] * q)
	# Knie: beim Vorschwingen anwinkeln (Vorderbein nach hinten, Sprunggelenk hinten nach vorn)
	for k in mini(4, _knees.size()):
		var leg: Node3D = _proxies.get("leg%d" % k)
		var swing := leg.rotation.x if leg else 0.0
		var vel := (swing - _prev_leg[k]) / maxf(delta, 0.001)
		_prev_leg[k] = swing
		var target := clampf(absf(vel) * 0.18, 0.0, 0.9) if moving and vel * (1.0 if k < 2 else -1.0) < 0.0 else 0.08
		_bend[k] = lerpf(_bend[k], target, clampf(delta * 10.0, 0.0, 1.0))
		var sign := 1.0 if k < 2 else -1.0
		skeleton.set_bone_pose_rotation(_knees[k], _rest[_knees[k]] * Quaternion(Vector3.RIGHT, _bend[k] * sign))
