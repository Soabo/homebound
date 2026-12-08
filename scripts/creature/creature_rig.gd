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
##
## Seit 08.12. (Christian): Die echten Bewegungen aus der Modelldatei können dazugemischt werden
## (`play_clip`, `clip_weight`). Dann kommen Beine, Rumpf und Arme aus der Datei; Kopfdrehen und
## Neigen kommen weiter aus dem Gerüst obendrauf, ein Arm kann fürs Schlagen/Hineingreifen ans Gerüst
## zurückgegeben werden (`arm_proc`). clip_weight 0 = genau wie früher (Hocke, allen Vieren, Auftritte).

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
## Anteil der Datei an Hals und Kopf (Rest: aufrechter Kopf aus dem Gerüst)
const HEAD_CLIP_SHARE := 0.35

var skeleton: Skeleton3D
var joints_root: Node3D
var _joints: Dictionary = {}        ## Knochen-Index → Gelenk-Knoten
var _rest_basis: Dictionary = {}    ## Knochen-Index → Gelenk-Drehung in Ruhe (Modellraum)
var _align: Dictionary = {}         ## Knochen-Index → einmalige Ausrichtung
var _hips_rest_y: float = 0.0
var _hips_idx: int = -1
var _hips_joint: Node3D

## Bewegungen aus der Datei (null = nur Gerüst)
var anim: AnimationPlayer
## 0 = nur Gerüst, 1 = nur Datei
var clip_weight: float = 0.0
## Arm zurück ans Gerüst (Seite +1/-1 → 0..1), z. B. beim Schlagen
var arm_proc: Dictionary = {1: 0.0, -1: 0.0}
var _clip: String = ""
var _arm_bones: Dictionary = {}    ## Knochen-Index → Seite (+1/-1) für Schulter, Arm, Unterarm, Hand, Finger
var _head_idx: int = -1
var _neck_idx: int = -1
var _head_joint: Node3D
var _head_rest_rot: Vector3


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
	_head_idx = skeleton.find_bone("mixamorigHead")
	_neck_idx = skeleton.find_bone("mixamorigNeck")
	_head_joint = parts.get("head") as Node3D
	if _head_joint:
		_head_rest_rot = _head_joint.rotation
	for i in skeleton.get_bone_count():
		var n := skeleton.get_bone_name(i)
		if n.begins_with("mixamorigLeft") and (n.contains("Shoulder") or n.contains("Arm") or n.contains("Hand")):
			_arm_bones[i] = 1
		elif n.begins_with("mixamorigRight") and (n.contains("Shoulder") or n.contains("Arm") or n.contains("Hand")):
			_arm_bones[i] = -1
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


func _process(delta: float) -> void:
	apply(delta)


## Bewegungen aus der Datei übernehmen (AnimationPlayer wird von Hand weitergestellt).
func use_animations(ap: AnimationPlayer, loops: Array) -> void:
	anim = ap
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for n: String in loops:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR


## Spielt einen Clip aus der Datei (weich überblendet), falls er nicht schon läuft.
func play_clip(clip: String, speed: float = 1.0, blend: float = 0.3) -> void:
	if anim == null or not anim.has_animation(clip):
		return
	anim.speed_scale = speed
	if clip != _clip:
		_clip = clip
		anim.play(clip, blend)


func current_clip() -> String:
	return _clip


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


func apply(delta: float = 0.0) -> void:
	if skeleton == null or not is_instance_valid(skeleton):
		return
	var n := skeleton.get_bone_count()
	var w := clampf(clip_weight, 0.0, 1.0) if anim else 0.0
	# 1. Haltung aus der Datei (falls dazugemischt)
	var clip_rot: Array[Quaternion] = []
	var clip_pos: Array[Vector3] = []
	if anim:
		if w > 0.0 and _clip != "":
			anim.advance(delta)
		clip_rot.resize(n)
		clip_pos.resize(n)
		for i in n:
			clip_rot[i] = skeleton.get_bone_pose_rotation(i)
			clip_pos[i] = skeleton.get_bone_pose_position(i)
	# 2. Haltung aus dem Gerüst, 3. mischen
	var globals: Array[Transform3D] = []
	globals.resize(n)
	for i in n:
		var rest := skeleton.get_bone_rest(i)
		var parent := skeleton.get_bone_parent(i)
		var pg := globals[parent] if parent >= 0 else Transform3D.IDENTITY
		var loc_basis := rest.basis
		var loc_origin := rest.origin
		if i == _hips_idx and is_instance_valid(_hips_joint):
			# Hüfte tiefer beim Hocken/auf allen Vieren – im Verhältnis der Modellgröße
			var dy := (_hips_joint.position.y - JOINT_HIPS_Y) * (_hips_rest_y / JOINT_HIPS_Y)
			loc_origin = rest.origin + Vector3(0, dy, 0)
		if _joints.has(i):
			var j := _joints[i] as Node3D
			if is_instance_valid(j):
				var d := _model_basis(j) * (_rest_basis[i] as Basis).inverse()
				var want := (d * (_align[i] as Basis) * skeleton.get_bone_global_rest(i).basis).orthonormalized()
				loc_basis = (pg.basis.orthonormalized().inverse() * want).orthonormalized()
		var q := loc_basis.get_rotation_quaternion()
		if anim:
			var wb := w
			if _arm_bones.has(i):
				wb *= 1.0 - clampf(float(arm_proc.get(_arm_bones[i], 0.0)), 0.0, 1.0)
			elif i == _head_idx or i == _neck_idx:
				wb *= HEAD_CLIP_SHARE   # Zombie-Clips lassen den Kopf hängen – die Augen sollen sichtbar bleiben
			if wb > 0.0:
				q = q.slerp(clip_rot[i], wb)
				loc_origin = loc_origin.lerp(clip_pos[i], wb)
			skeleton.set_bone_pose_position(i, loc_origin)
			skeleton.set_bone_pose_rotation(i, q)
		else:
			if i == _hips_idx:
				skeleton.set_bone_pose_position(i, loc_origin)
			if _joints.has(i):
				skeleton.set_bone_pose_rotation(i, q)
		var local := Transform3D(Basis(q), loc_origin)
		# Kopf drehen/neigen kommt bei Bewegungen aus der Datei obendrauf (Blick zur Kamera, unheimliches Neigen)
		if i == _head_idx and w > 0.0 and is_instance_valid(_head_joint):
			var extra := _head_joint.rotation - _head_rest_rot
			var turn := Basis.from_euler(Vector3(extra.x * 0.6, extra.y, extra.z)) 
			var g := (pg * local).basis.orthonormalized()
			var want_g := Basis(Quaternion(Basis.IDENTITY.get_rotation_quaternion()).slerp(turn.get_rotation_quaternion(), w)) * g
			var lb := (pg.basis.orthonormalized().inverse() * want_g).orthonormalized()
			skeleton.set_bone_pose_rotation(i, lb.get_rotation_quaternion())
			local = Transform3D(lb, loc_origin)
		globals[i] = pg * local
