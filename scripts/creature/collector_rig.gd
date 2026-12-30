class_name CollectorRig
extends Node3D
## Christians Sammler-Modell (30.12.2026): `assets/models/collector/collector.glb`, 2 m hoch in der Datei, Mixamo-Knochen, keine Bewegungen.
## Die Bewegung rechnet `apply()` jedes Bild aus der Haltung von `CollectorModel` (Bücken, Kopf, Füße, Arme, Greifen): Füße stehen
## fest, Beine und Arme über Zwei-Glieder-Rechnung, alles andere als Drehung gegenüber der Ruhehaltung der Datei. Blick +z.

const PATH := "res://assets/models/collector/collector.glb"
const FILE_HEIGHT := 2.0
const B := "mixamorig"
const HAND_REACH := 0.62      ## Handgelenk bis Fingerspitzen (m)

static var _scene: PackedScene

var skel: Skeleton3D
var s := 1.0                  ## Maßstab Datei → Meter
var hip_x := 0.3
var stand := 4.7
var thigh := 1.0
var shin := 1.0
var ankle := 0.3
var upper := 1.0
var fore := 0.8
var _g0: Dictionary = {}      ## Knochen → Ruhelage im Modellraum (Meter)
var _g: Dictionary = {}       ## Knochen → Lage dieses Bild
var _id: Dictionary = {}


static func available() -> bool:
	return ResourceLoader.exists(PATH)


func setup(height: float) -> void:
	name = "Rig"
	if _scene == null:
		_scene = load(PATH) as PackedScene
	s = height / FILE_HEIGHT
	stand = height
	var m := _scene.instantiate() as Node3D
	m.scale = Vector3.ONE * s
	add_child(m)
	for ap in m.find_children("*", "AnimationPlayer", true, false):
		ap.free()   # nur Probe-Verrenkungen der Skelett-Software
	skel = m.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		mi.extra_cull_margin = 3.0
		mi.material_override = _skin(mi)
	for i in skel.get_bone_count():
		var n := skel.get_bone_name(i).trim_prefix(B)
		var r := skel.get_bone_global_rest(i)
		_id[n] = i
		_g0[n] = Transform3D(r.basis, r.origin * s)
	hip_x = absf(_at("LeftUpLeg").x)
	thigh = _at("LeftUpLeg").distance_to(_at("LeftLeg"))
	shin = _at("LeftLeg").distance_to(_at("LeftFoot"))
	ankle = _at("LeftFoot").y
	upper = _at("RightArm").distance_to(_at("RightForeArm"))
	fore = _at("RightForeArm").distance_to(_at("RightHand"))


static var _mat: StandardMaterial3D

## Dunkler als in der Datei: Zwischen Stämmen soll man ihn kaum sehen. Kein Metall.
static func _skin(mi: MeshInstance3D) -> StandardMaterial3D:
	if _mat == null:
		_mat = (mi.mesh.surface_get_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
		_mat.metallic = 0.0
		_mat.metallic_texture = null
		_mat.metallic_specular = 0.3
		_mat.albedo_color = Color(0.6, 0.6, 0.59)
		_mat.rim_enabled = true
		_mat.rim = 0.1
		_mat.rim_tint = 0.6
	return _mat


func _at(n: String) -> Vector3:
	return (_g0[n] as Transform3D).origin


## Knochen drehen: `turn` = Drehung gegenüber der Ruhe (Modellraum). Seine Lage folgt aus dem Elternknochen.
func _turn(n: String, turn: Basis) -> void:
	var i: int = _id[n]
	var p := skel.get_bone_parent(i)
	var pn := skel.get_bone_name(p).trim_prefix(B)
	var pg: Transform3D = _g[pn]
	var b := (turn * (_g0[n] as Transform3D).basis).orthonormalized()
	_g[n] = Transform3D(b, pg * (skel.get_bone_rest(i).origin * s))
	skel.set_bone_pose_rotation(i, (pg.basis.inverse() * b).get_rotation_quaternion())


## Wo wird der Knochen liegen (Elternknochen steht schon)?
func _origin(n: String) -> Vector3:
	var i: int = _id[n]
	return (_g[skel.get_bone_name(skel.get_bone_parent(i)).trim_prefix(B)] as Transform3D) * (skel.get_bone_rest(i).origin * s)


## Glied `n` so drehen, dass sein Kindknochen `child` in Richtung a → b liegt.
func _aim(n: String, child: String, a: Vector3, b: Vector3) -> Basis:
	var front := Vector3(0, 0, 1)
	var t := CollectorModel._limb_basis(a, b, front) * CollectorModel._limb_basis(_at(n), _at(child), front).inverse()
	_turn(n, t)
	return t


func apply(m: CollectorModel) -> void:
	var b := smoothstep(0.0, 1.0, m.bend)
	var mid := (m.feet[0] + m.feet[1]) * 0.5
	var lo := minf(m.feet[0].y, m.feet[1].y)
	var spread := Vector2(m.feet[0].x - m.feet[1].x, m.feet[0].z - m.feet[1].z).length()
	var h0 := _at("Hips").y
	var up := h0 - _at("LeftUpLeg").y
	var leg := thigh + shin
	# Becken über den Füßen; ein langer Schritt und das Bücken bringen es tiefer
	var reach_y := sqrt(maxf(pow(leg * 0.965, 2.0) - pow(maxf(spread - hip_x * 2.0, 0.0) * 0.5, 2.0), 0.5)) + ankle + up
	var hip_y := lo + minf(h0 - 0.05, reach_y) - b * 0.62
	var hips := Vector3(mid.x * 0.5 + m.sway * 0.05, hip_y, _at("Hips").z + mid.z * 0.5 - b * 0.42)
	var p := lerpf(0.0, 1.2, b)
	var roll := m.sway * 0.05
	var hb := Basis(Vector3.RIGHT, p * 0.38) * Basis(Vector3.BACK, roll)
	var i: int = _id["Hips"]
	var hg := (hb * (_g0["Hips"] as Transform3D).basis).orthonormalized()
	_g["Hips"] = Transform3D(hg, hips)
	skel.set_bone_pose_position(i, hips / s)
	skel.set_bone_pose_rotation(i, hg.get_rotation_quaternion())
	_turn("Spine", Basis(Vector3.RIGHT, p * 0.62) * Basis(Vector3.BACK, -roll * 0.3))
	_turn("Spine1", Basis(Vector3.RIGHT, p * 0.85) * Basis(Vector3.BACK, -roll * 0.6))
	var cb := Basis(Vector3.UP, m.look * 0.12) * Basis(Vector3.RIGHT, p * 1.05) * Basis(Vector3.BACK, -roll)
	_turn("Spine2", cb)
	# Hals und Kopf: In der Ruhe reckt er den Trichter schon vor; gebückt hängt er zum Boden (ground 1) oder zeigt nach vorn (0)
	_turn("Neck", Basis(Vector3.UP, m.look * 0.5) * Basis(Vector3.RIGHT, lerpf(-0.05, 1.55, b)) * Basis(Vector3.BACK, m.tilt * 0.4))
	var hd := Basis(Vector3.UP, m.look) * Basis(Vector3.RIGHT, lerpf(-0.08, lerpf(0.1, 1.15, m.ground), b)) * Basis(Vector3.BACK, m.tilt)
	_turn("Head", hd)
	m.head_pos = (_g["Head"] as Transform3D).origin + hd * Vector3(0, 0.22, 0.12)
	for k in 2:
		var side: String = ["Left", "Right"][k]
		var x := 1.0 if k == 0 else -1.0
		# Bein: Knie nach hinten
		var a := _origin(side + "UpLeg")
		var an := m.feet[k] + Vector3(0, ankle, 0)
		if a.distance_to(an) > leg - 0.01:
			an = a + (an - a).normalized() * (leg - 0.01)
		var kn := CollectorModel._mid(a, an, thigh, shin, Vector3(x * 0.12, 0, -1))
		_aim(side + "UpLeg", side + "Leg", a, kn)
		_aim(side + "Leg", side + "Foot", kn, an)
		_turn(side + "Foot", Basis())
		# Arm: hängt neben dem Körper, pendelt schwach; gebückt fast bis zum Boden
		_turn(side + "Shoulder", cb)
		var sh := _origin(side + "Arm")
		var sw := m.arm_swing * x * 0.16
		var ud := Vector3(x * lerpf(0.2, 0.24, b), -1.0, sw + lerpf(-0.02, -0.25, b)).normalized()
		var el := sh + ud * upper
		var wr := el + Vector3(x * lerpf(0.1, 0.0, b), -1.0, sw * 1.5 + lerpf(0.24, 0.5, b)).normalized() * fore
		if k == 1 and m.reach_weight > 0.0 and m.reach != Vector3.INF:
			var goal := wr.lerp(m.reach, smoothstep(0.0, 1.0, m.reach_weight))
			var dd := goal - sh
			if dd.length() > upper + fore - 0.02:
				goal = sh + dd.normalized() * (upper + fore - 0.02)
			el = CollectorModel._mid(sh, goal, upper, fore, Vector3(x * 0.8, 0.4, -0.6))
			wr = goal
		elif wr.y < HAND_REACH + lo:
			wr.y = HAND_REACH + lo   # nicht in den Boden greifen
			el = CollectorModel._mid(sh, wr, upper, fore, Vector3(x * 0.5, 0, -1))
		_aim(side + "Arm", side + "ForeArm", sh, el)
		var ft := _aim(side + "ForeArm", side + "Hand", el, wr)
		_turn(side + "Hand", ft * Basis(Vector3.RIGHT, -0.5 * m.reach_weight) if k == 1 and m.reach_weight > 0.0 else ft)
