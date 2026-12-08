class_name EyeShine
extends Node
## Augenreflex wie bei Tieren nachts (Christian 08.12.): Trifft der LED-Kegel der Uhr die Augen eines Wesens
## und schaut es ungefähr zum Spieler, blitzen sie hell auf – oft sieht man zuerst nur zwei Punkte im Dunkeln.
## Hängt als Kind am Wesen; `setup` bekommt das Augenmaterial und die Augen-Knoten. Werte: data/creatures/eye_shine.tres.

const CONFIG_PATH := "res://data/creatures/eye_shine.tres"
static var _cfg: EyeShineConfig

var mat: StandardMaterial3D
var eyes: Array[Node3D] = []
var color: Color = Color(0.92, 0.88, 0.6)
var base_energy: float = 0.0
var base_color: Color = Color.BLACK
## Gerade angeleuchtet (für Tests und andere Systeme)
var lit: bool = false
## Warum gerade kein Reflex (für Tests)
var why: String = ""
var _player: Node
var _check: float = 0.0
var _clear: bool = false


static func cfg() -> EyeShineConfig:
	if _cfg == null:
		_cfg = load(CONFIG_PATH) as EyeShineConfig
		if _cfg == null:
			_cfg = EyeShineConfig.new()
	return _cfg


## Hängt einen Augenreflex an `owner_node`. `tint` = Farbe des Reflexes.
static func attach(owner_node: Node, eye_mat: StandardMaterial3D, eye_nodes: Array, tint: Color) -> EyeShine:
	var e := EyeShine.new()
	e.name = "EyeShine"
	e.mat = eye_mat
	for n in eye_nodes:
		if n is Node3D:
			e.eyes.append(n)
	e.color = tint
	eye_mat.emission_enabled = true
	e.base_energy = eye_mat.emission_energy_multiplier
	e.base_color = eye_mat.emission
	owner_node.add_child(e)
	return e


func _process(delta: float) -> void:
	if mat == null or eyes.is_empty():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return
	var c := cfg()
	var hit := _in_beam(c, delta)
	lit = hit
	var target := c.energy if hit else base_energy
	var k := clampf(delta * (c.rise_speed if hit else c.fall_speed), 0.0, 1.0)
	mat.emission_energy_multiplier = lerpf(mat.emission_energy_multiplier, target, k)
	var f := clampf(inverse_lerp(base_energy, c.energy, mat.emission_energy_multiplier), 0.0, 1.0)
	mat.emission = base_color.lerp(color, f)


func eye_center() -> Vector3:
	var p := Vector3.ZERO
	var n := 0
	for e in eyes:
		if is_instance_valid(e) and e.is_visible_in_tree():
			p += e.global_position
			n += 1
	return p / n if n > 0 else Vector3.INF


func _in_beam(c: EyeShineConfig, delta: float) -> bool:
	if not _player.has_method("light_shining") or not _player.light_shining():
		why = "off"
		return false
	var hands = _player.get("hands")
	if hands and hands.get("screen_mode"):
		why = "display"
		return false   # nur die LED, nicht das weiße Display
	var eye := eye_center()
	if eye == Vector3.INF:
		return false
	var cam: Transform3D = _player.camera.global_transform
	var to := eye - cam.origin
	var dist := to.length()
	if dist > c.max_distance or dist < 0.3:
		why = "dist %.1f" % dist
		return false
	if (-cam.basis.z).dot(to / dist) < cos(deg_to_rad(c.beam_cone_deg)):
		why = "cone %.2f" % (-cam.basis.z).dot(to / dist)
		return false
	# Augen müssen ungefähr zur Lampe schauen (Blickrichtung der Augen = +z des Kopfes bzw. der Figur)
	var face := Vector3.ZERO
	for e in eyes:
		if is_instance_valid(e):
			face += e.global_transform.basis.z.normalized()
	if face.length() > 0.01 and face.normalized().dot(-to / dist) < c.facing_min:
		why = "facing %.2f" % face.normalized().dot(-to / dist)
		return false
	# freie Sicht (nicht zu oft prüfen)
	_check -= delta
	if _check <= 0.0:
		_check = 0.15
		var ex: Array[RID] = []
		if _player is CollisionObject3D:
			ex.append((_player as CollisionObject3D).get_rid())
		var n := get_parent()
		while n:   # das Wesen selbst verdeckt seine Augen nicht
			if n is CollisionObject3D:
				ex.append((n as CollisionObject3D).get_rid())
			n = n.get_parent()
		var w := (get_parent() as Node3D).get_world_3d() if get_parent() is Node3D else null
		# Fensterglas lässt den Blick durch (Stealth.line_clear)
		_clear = w == null or Stealth.line_clear(w, cam.origin, eye - to / dist * 0.12, ex)
	why = "" if _clear else "blocked"
	return _clear
