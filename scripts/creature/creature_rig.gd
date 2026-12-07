class_name CreatureRig
extends Node
## Überträgt die Haltung der unsichtbaren Gelenk-Knoten (hips, torso, neck, head, arm_±1, forearm_±1,
## leg_±1, knee_±1 – dieselben wie beim früher gebauten Modell) auf das Skelett des echten Modells
## (assets/models/creature/creature.glb, Mixamo-Knochen).
## So bleiben alle Bewegungen der Kreatur (Gehen, auf allen Vieren, Hocken, Kopf drehen, Schlagen) gleich.
##
## Prinzip: Für jedes Gelenk wird die Drehung gegenüber der Ruhehaltung im Modellraum bestimmt und auf
## den passenden Knochen gelegt. Eine einmalige Ausrichtung (align) bringt die Knochen in der Ruhe auf
## die Richtung der Gelenke – damit hängen die Arme wie früher statt in A-Pose abzustehen.

## Gelenk → Knochen (Seite +1 = +x = links der Figur, die nach +z schaut)
const MAP := {
	"hips": "mixamorigHips",
	"torso": "mixamorigSpine",
	"neck": "mixamorigNeck",
	"head": "mixamorigHead",
	"arm_1": "mixamorigLeftArm",
	"forearm_1": "mixamorigLeftForeArm",
	"arm_-1": "mixamorigRightArm",
	"forearm_-1": "mixamorigRightForeArm",
	"leg_1": "mixamorigLeftUpLeg",
	"knee_1": "mixamorigLeftLeg",
	"leg_-1": "mixamorigRightUpLeg",
	"knee_-1": "mixamorigRightLeg",
}
## Knochen, deren Richtung (zum Kind-Knochen) beim Ausrichten zählt
const AIM := {
	"mixamorigSpine": "mixamorigNeck",
	"mixamorigNeck": "mixamorigHead",
	"mixamorigHead": "mixamorigHeadTop_End",
	"mixamorigLeftArm": "mixamorigLeftForeArm",
	"mixamorigLeftForeArm": "mixamorigLeftHand",
	"mixamorigRightArm": "mixamorigRightForeArm",
	"mixamorigRightForeArm": "mixamorigRightHand",
	"mixamorigLeftUpLeg": "mixamorigLeftLeg",
	"mixamorigLeftLeg": "mixamorigLeftFoot",
	"mixamorigRightUpLeg": "mixamorigRightLeg",
	"mixamorigRightLeg": "mixamorigRightFoot",
}
## Höhe der Hüfte im alten Gelenkgerüst (für das Verschieben beim Hocken/auf allen Vieren)
const JOINT_HIPS_Y := 1.05

var skeleton: Skeleton3D
var joints_root: Node3D
var _joints: Dictionary = {}        ## Knochen-Index → Gelenk-Knoten
var _rest_basis: Dictionary = {}    ## Knochen-Index → Gelenk-Drehung in Ruhe (Modellraum)
var _align: Dictionary = {}         ## Knochen-Index → einmalige Ausrichtung
var _hips_rest_y: float = 0.0
var _hips_idx: int = -1
var _hips_joint: Node3D


## parts = Gelenk-Knoten aus CreatureModel.build (Ruhehaltung, noch nicht verändert).
func setup(sk: Skeleton3D, root: Node3D, parts: Dictionary) -> void:
	skeleton = sk
	joints_root = root
	for key: String in MAP:
		var idx := skeleton.find_bone(MAP[key])
		var j := parts.get(key) as Node3D
		if idx < 0 or j == null:
			continue
		_joints[idx] = j
		_rest_basis[idx] = _model_basis(j)
	_hips_idx = skeleton.find_bone("mixamorigHips")
	_hips_joint = parts.get("hips") as Node3D
	if _hips_idx >= 0:
		_hips_rest_y = skeleton.get_bone_rest(_hips_idx).origin.y
	# Ausrichtung: Knochenrichtung in Ruhe → Richtung des Gelenks in Ruhe
	for idx: int in _joints:
		var bone := skeleton.get_bone_name(idx)
		if not AIM.has(bone):
			_align[idx] = Basis.IDENTITY
			continue
		var child := skeleton.find_bone(AIM[bone])
		var a := skeleton.get_bone_global_rest(idx)
		var b := skeleton.get_bone_global_rest(child)
		var bone_dir := (b.origin - a.origin).normalized()
		var down := bone.contains("Arm") or bone.contains("Leg")
		var joint_dir: Vector3 = (_rest_basis[idx] as Basis) * (Vector3.DOWN if down else Vector3.UP)
		_align[idx] = _arc(a.basis * Vector3.UP if bone_dir.length() < 0.001 else bone_dir, joint_dir.normalized())
	apply()


func _process(_delta: float) -> void:
	apply()


## Drehung eines Gelenks im Modellraum (bis hinauf zu joints_root).
func _model_basis(n: Node3D) -> Basis:
	var b := n.basis.orthonormalized()
	var p := n.get_parent() as Node3D
	while p and p != joints_root:
		b = p.basis.orthonormalized() * b
		p = p.get_parent() as Node3D
	return b


## Kürzeste Drehung, die Richtung a auf Richtung b dreht.
static func _arc(a: Vector3, b: Vector3) -> Basis:
	var axis := a.cross(b)
	var d := clampf(a.dot(b), -1.0, 1.0)
	if axis.length() < 0.0001:
		return Basis.IDENTITY if d > 0.0 else Basis(Vector3.FORWARD, PI)
	return Basis(axis.normalized(), acos(d))


func apply() -> void:
	if skeleton == null or not is_instance_valid(skeleton):
		return
	var globals: Array[Transform3D] = []
	globals.resize(skeleton.get_bone_count())
	for i in skeleton.get_bone_count():
		var rest := skeleton.get_bone_rest(i)
		var parent := skeleton.get_bone_parent(i)
		var pg := globals[parent] if parent >= 0 else Transform3D.IDENTITY
		var local := rest
		if i == _hips_idx and is_instance_valid(_hips_joint):
			# Hüfte tiefer beim Hocken/auf allen Vieren – im Verhältnis der Modellgröße
			var dy := (_hips_joint.position.y - JOINT_HIPS_Y) * (_hips_rest_y / JOINT_HIPS_Y)
			local.origin = rest.origin + Vector3(0, dy, 0)
			skeleton.set_bone_pose_position(i, local.origin)
		if _joints.has(i):
			var j := _joints[i] as Node3D
			if is_instance_valid(j):
				var delta := _model_basis(j) * (_rest_basis[i] as Basis).inverse()
				var want := (delta * (_align[i] as Basis) * skeleton.get_bone_global_rest(i).basis).orthonormalized()
				var loc := (pg.basis.orthonormalized().inverse() * want).orthonormalized()
				skeleton.set_bone_pose_rotation(i, loc.get_rotation_quaternion())
				local = Transform3D(loc, local.origin)
		globals[i] = pg * local
