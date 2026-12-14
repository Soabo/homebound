class_name SecurityCamera
extends Interactable
## Eine Überwachungskamera an Hauswand oder Schuppen (GDD 7.5).
## Ursprung = Punkt auf der Wandoberfläche, wall_normal zeigt von der Wand weg.
## Ein Wandhalter mit Arm trägt das Gehäuse; das Gehäuse blickt auf look_target.
## Das Gehäuse liegt auf einer eigenen Sichtebene, die die Überwachungsbilder ausblenden –
## sonst sähe man auf dem Monitor das Innere der eigenen Kamera.

## Sichtebene (Bit) für Kameragehäuse – Überwachungskameras rendern sie nicht.
const BODY_LAYER := 1 << 3
const ARM_LENGTH := 0.32

@export var index: int = 0
@export var camera_name: String = "CAM"
@export var look_target: Vector3 = Vector3.ZERO
@export var wall_normal: Vector3 = Vector3(0, 0, 1)
## Bildwinkel (senkrecht, Grad) – Weitwinkel für Kameras, die viel zeigen sollen
@export var fov: float = 72.0
## Wo das Trugbild erscheint, das nur die Kamera sieht.
@export var phantom_spot: Vector3 = Vector3.ZERO

var _led_mat: StandardMaterial3D
var _head: Node3D
var _lens_local := Vector3.ZERO   ## Linse im Gehäuse-Knoten (nur beim Modell)
var _t: float = 0.0


## Aus einem Einbau-Eintrag des Versorgungs-Managers: Wandpunkt, Wandrichtung, Schwenk (yaw, Bogenmaß).
static func from_install(d: Dictionary) -> SecurityCamera:
	var cam := SecurityCamera.new()
	var i := int(d["index"])
	cam.index = i
	cam.name = "Camera%d" % (i + 1)
	var n: Vector3 = d["normal"]
	cam.wall_normal = n
	cam.position = d["pos"]
	cam.look_target = aim_target(d["pos"], n, float(d["yaw"]))
	cam.camera_name = "Kamera %d" % (i + 1)
	cam.fov = 80.0
	return cam


## Wohin eine Kamera schaut: von der Wand weg, um yaw seitlich geschwenkt, leicht nach unten.
static func aim_target(pos: Vector3, normal: Vector3, yaw: float) -> Vector3:
	var dir := normal.normalized().rotated(Vector3.UP, yaw)
	var t := pos + dir * 10.0
	t.y = Terrain.height_at(t.x, t.z) + 0.6
	return t


var preview: bool = false


func _ready() -> void:
	if not preview:
		add_to_group("security_camera")
	var n := wall_normal.normalized()
	var body_mat := BuildKit.tex_mat("metal", 0.2, Color(1.6, 1.6, 1.55), 0.5)
	var dark_mat := BuildKit.color_mat(Color(0.08, 0.08, 0.09), 0.4, 0.3)
	if ResourceLoader.exists(MODEL_HEAD) and ResourceLoader.exists(MODEL_BASE):
		_build_model(n)
	else:
		_build_boxes(n, body_mat, dark_mat)
	for vi in find_children("*", "VisualInstance3D", true, false):
		(vi as VisualInstance3D).layers = BODY_LAYER | (1 if preview else 0)
	if preview:
		return
	# zum Anvisieren (abbauen)
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.3, 0.3, 0.45)
	cs.shape = sh
	cs.position = n * ARM_LENGTH * 0.7
	area.add_child(cs)
	add_child(area)


## Christians Kamera-Modell (14.12.): Wandhalter (fest) und Gehäuse (schwenkt aufs Ziel) getrennt.
## Datei-Maße: Wandplatte bei z = -1 (Mitte y = PLATE_Y), Gelenk unter dem Gehäuse bei JOINT, Linse bei +z.
const MODEL_HEAD := "res://assets/models/props/security_camera_head.glb"
const MODEL_BASE := "res://assets/models/props/security_camera_base.glb"
const MODEL_SCALE := 0.18          ## Datei-Einheit → Meter (Gehäuse ≈ 34 cm lang)
const PLATE_Y := -0.45
const JOINT := Vector3(0.0, -0.08, 0.07)
const LENS := Vector3(0.0, 0.3, 1.0)   ## Linse in Datei-Maßen


func _build_model(n: Vector3) -> void:
	var mount := Node3D.new()
	add_child(mount)
	mount.basis = Basis.looking_at(-n, Vector3.UP if absf(n.y) < 0.9 else Vector3.FORWARD)   # +z = von der Wand weg
	var base := (load(MODEL_BASE) as PackedScene).instantiate() as Node3D
	mount.add_child(base)
	base.scale = Vector3.ONE * MODEL_SCALE
	base.position = Vector3(0, -PLATE_Y, 1.0) * MODEL_SCALE   # Platte liegt auf der Wand, Mitte im Wandpunkt
	var joint_local := (JOINT + Vector3(0, -PLATE_Y, 1.0)) * MODEL_SCALE
	_head = Node3D.new()
	add_child(_head)
	_head.position = mount.basis * joint_local
	var from := global_position + _head.position
	var up := Vector3.UP if absf((look_target - from).normalized().y) < 0.95 else Vector3.FORWARD
	_head.basis = Basis.looking_at(look_target - from, up)   # -z = Blickrichtung
	var head := (load(MODEL_HEAD) as PackedScene).instantiate() as Node3D
	_head.add_child(head)
	head.scale = Vector3.ONE * MODEL_SCALE
	head.rotation.y = PI   # Linse der Datei (+z) nach vorn (-z)
	head.position = Basis(Vector3.UP, PI) * (-JOINT * MODEL_SCALE)
	_lens_local = Basis(Vector3.UP, PI) * ((LENS - JOINT) * MODEL_SCALE)
	# Rote Betriebsleuchte vorn am Gehäuse
	_led_mat = BuildKit.emissive_mat(Color(1.0, 0.1, 0.05), 2.0)
	BuildKit.sphere(_head, 0.006, _lens_local + Vector3(0.045, 0.02, 0.01), _led_mat, Vector3.ONE, 4)
	# Kabel vom Halter an der Wand entlang nach unten
	var dark_mat := BuildKit.color_mat(Color(0.08, 0.08, 0.09), 0.4, 0.3)
	BuildKit.cylinder(mount, 0.006, 0.5, Vector3(0.04, -0.3, 0.01), dark_mat, false, Vector3.ZERO, -1.0, 5)


func _build_boxes(n: Vector3, body_mat: Material, dark_mat: Material) -> void:
	# Wandhalter: Platte auf der Wand, Arm nach außen (lokal +Z = von der Wand weg)
	var mount := Node3D.new()
	add_child(mount)
	mount.basis = Basis.looking_at(-n, Vector3.UP if absf(n.y) < 0.9 else Vector3.FORWARD)
	BuildKit.box(mount, Vector3(0.14, 0.18, 0.025), Vector3(0, 0, 0.012), body_mat, false)
	for sx: float in [-0.045, 0.045]:
		for sy: float in [-0.065, 0.065]:
			BuildKit.cylinder(mount, 0.008, 0.01, Vector3(sx, sy, 0.028), dark_mat, false, Vector3(90, 0, 0), -1.0, 6)
	BuildKit.cylinder(mount, 0.018, ARM_LENGTH, Vector3(0, 0, ARM_LENGTH * 0.5), body_mat, false, Vector3(90, 0, 0), 0.014, 8)
	BuildKit.sphere(mount, 0.03, Vector3(0, 0, ARM_LENGTH), dark_mat, Vector3.ONE, 8)
	# Kabel: vom Halter an der Wand entlang nach unten
	BuildKit.cylinder(mount, 0.007, 0.5, Vector3(0.05, -0.33, 0.01), dark_mat, false, Vector3.ZERO, -1.0, 5)
	BuildKit.cylinder(mount, 0.007, 0.07, Vector3(0.05, -0.07, 0.03), dark_mat, false, Vector3(70, 0, 0), -1.0, 5)
	# Gehäuse am Gelenk, blickt aufs Ziel
	_head = Node3D.new()
	add_child(_head)
	var joint := n * ARM_LENGTH
	_head.position = joint
	var up := Vector3.UP if absf((look_target - global_position - joint).normalized().y) < 0.95 else Vector3.FORWARD
	_head.basis = Basis.looking_at(look_target - (global_position + joint), up)
	BuildKit.box(_head, Vector3(0.04, 0.06, 0.04), Vector3(0, -0.035, 0), dark_mat, false)
	BuildKit.box(_head, Vector3(0.11, 0.1, 0.26), Vector3(0, -0.1, -0.06), body_mat, false)
	BuildKit.box(_head, Vector3(0.15, 0.015, 0.31), Vector3(0, -0.04, -0.08), body_mat, false)
	BuildKit.box(_head, Vector3(0.015, 0.06, 0.3), Vector3(0.07, -0.07, -0.08), body_mat, false)
	BuildKit.box(_head, Vector3(0.015, 0.06, 0.3), Vector3(-0.07, -0.07, -0.08), body_mat, false)
	BuildKit.cylinder(_head, 0.04, 0.02, Vector3(0, -0.1, -0.195), dark_mat, false, Vector3(90, 0, 0), -1.0, 12)
	BuildKit.cylinder(_head, 0.028, 0.012, Vector3(0, -0.1, -0.207), BuildKit.glass_mat(), false, Vector3(90, 0, 0), -1.0, 12)
	_led_mat = BuildKit.emissive_mat(Color(1.0, 0.1, 0.05), 2.0)
	BuildKit.sphere(_head, 0.008, Vector3(0.035, -0.065, -0.192), _led_mat, Vector3.ONE, 4)


func get_prompt(_p: Node) -> String:
	return "%s  [E] abbauen" % camera_name


func interact(_p: Node) -> void:
	if Inventory.add("camera_%d" % (index + 1), 1) > 0:
		Supplies.uninstall_camera(index)
		SoundBank.play_ui(self, "pickup", -4.0)
		EventBus.notify("%s abgebaut." % camera_name, 2.0)


## Blickpunkt des Überwachungsbilds: vor der Linse, Richtung Ziel.
func eye_transform() -> Transform3D:
	var lens := global_position + wall_normal.normalized() * ARM_LENGTH + Vector3(0, -0.1, 0)
	if _lens_local != Vector3.ZERO and _head and _head.is_inside_tree():
		lens = _head.global_transform * _lens_local
	var dir := (look_target - lens).normalized()
	var t := Transform3D(Basis(), lens + dir * 0.25)
	return t.looking_at(look_target, Vector3.UP)


func _process(delta: float) -> void:
	if preview:
		return
	_t += delta
	var on := PowerManager.has_power() and fmod(_t, 2.0) < 0.15
	_led_mat.emission_energy_multiplier = 3.0 if on else 0.0
