class_name AirdropFlight
extends Node3D
## Hubschrauber über dem Tal (Tag 10): kommt von Süden, wirft eine Kiste am Fallschirm ab, fliegt weiter nach Norden.

signal landed

const HEIGHT := 75.0
const SPEED := 26.0
const FALL := 3.6

var goal := Vector3.ZERO
var _heli: Node3D
var _rotor: Node3D
var _chute: Node3D
var _hum: AudioStreamPlayer3D
var _t := 0.0
var _down := false


func _ready() -> void:
	name = "AirdropFlight"
	_heli = Node3D.new()
	add_child(_heli)
	var dark := PlaceDetail.col(Color(0.09, 0.1, 0.1), 0.6, 0.3)
	BuildKit.sphere(_heli, 1.5, Vector3(0, 0, 0), dark, Vector3(1.0, 0.95, 1.9), 14)
	BuildKit.cylinder(_heli, 0.38, 6.4, Vector3(0, 0.35, 5.2), dark, false, Vector3(90, 0, 0), 0.2, 10)
	BuildKit.box(_heli, Vector3(0.12, 1.9, 1.0), Vector3(0, 1.1, 8.2), dark, false, Vector3(-20, 0, 0))
	BuildKit.box(_heli, Vector3(2.0, 0.08, 0.5), Vector3(0, 0.5, 7.4), dark, false)
	BuildKit.cylinder(_heli, 0.14, 0.9, Vector3(0, 1.7, 0), dark, false, Vector3.ZERO, -1.0, 8)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(_heli, Vector3(0.1, 0.1, 4.4), Vector3(sx * 1.2, -1.9, 0), dark, false)
		for sz: float in [-0.9, 0.9]:
			BuildKit.box(_heli, Vector3(0.08, 1.0, 0.08), Vector3(sx * 1.05, -1.45, sz), dark, false, Vector3(0, 0, sx * 16.0))
	_rotor = Node3D.new()
	_rotor.name = "Rotor"
	_rotor.position.y = 2.15
	_heli.add_child(_rotor)
	for k in 4:
		var arm := Node3D.new()
		arm.rotation_degrees.y = k * 90.0
		_rotor.add_child(arm)
		BuildKit.box(arm, Vector3(0.32, 0.04, 6.2), Vector3(0, 0, 3.1), dark, false)
	BuildKit.sphere(_heli, 0.14, Vector3(0, -1.3, 0.4), BuildKit.emissive_mat(Color(1.0, 0.12, 0.08), 6.0), Vector3.ONE, 8).name = "Beacon"
	_heli.position = Vector3(goal.x, goal.y + HEIGHT, goal.z + 620.0)
	_hum = SoundBank.attach_loop(_heli, "heli_loop", 8.0, 700.0, 1.0)
	if _hum:
		_hum.unit_size = 42.0


func _process(delta: float) -> void:
	_t += delta
	_heli.position.z -= SPEED * delta
	_heli.position.x = goal.x + sin(_t * 0.21) * 4.0
	_heli.rotation.z = sin(_t * 0.5) * 0.05
	_heli.rotation.x = -0.09
	_rotor.rotation.y += delta * 19.0
	(_heli.get_node("Beacon") as Node3D).visible = fmod(_t, 1.2) < 0.18
	if _chute == null and not _down and _heli.position.z <= goal.z + 2.0:
		_drop()
	if _chute:
		_chute.position.y -= FALL * delta
		_chute.position.x = goal.x + sin(_t * 0.8) * 0.9 * clampf((_chute.position.y - goal.y) / 30.0, 0.0, 1.0)
		_chute.rotation.z = sin(_t * 0.8 + 1.2) * 0.09
		if _chute.position.y <= goal.y:
			_down = true
			_chute.queue_free()
			_chute = null
			SoundBank.play_at(get_parent(), "bang", goal, -4.0, 0.7)
			landed.emit()
	if _heli.position.z < goal.z - 900.0 and _down:
		queue_free()


func _drop() -> void:
	_chute = Node3D.new()
	_chute.name = "Chute"
	add_child(_chute)
	_chute.position = Vector3(goal.x, _heli.position.y - 6.0, goal.z)
	BuildKit.box(_chute, Vector3(1.1, 0.67, 0.75), Vector3(0, 0.33, 0), PlaceDetail.col(Color(0.2, 0.24, 0.17), 0.75), false)
	var silk := PlaceDetail.col(Color(0.72, 0.7, 0.62), 0.8).duplicate() as StandardMaterial3D
	silk.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 2.6
	sm.height = 2.6
	sm.is_hemisphere = true
	sm.radial_segments = 16
	sm.rings = 6
	sm.material = silk
	dome.mesh = sm
	dome.position.y = 5.2
	_chute.add_child(dome)
	for k in 8:
		var a := k * TAU / 8.0
		BuildKit.beam_between(_chute, Vector3(cos(a) * 0.3, 0.68, sin(a) * 0.3), Vector3(cos(a) * 2.55, 5.2, sin(a) * 2.55), 0.025, silk)
