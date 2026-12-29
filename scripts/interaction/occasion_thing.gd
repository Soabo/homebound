class_name OccasionThing
extends Interactable
## Was ein besonderer Tag hinstellt (DayOccasions): Päckchen, Zettel an der Tür, abgeworfene Kiste mit Fallschirm.

var id := ""
var owner_node: DayOccasions
var _lid: Node3D
var _smoke: CPUParticles3D


func _ready() -> void:
	var size := Vector3.ONE * 0.5
	match id:
		"parcel":
			size = Vector3(0.6, 0.5, 0.5)
			_parcel()
		"notice":
			size = Vector3(0.34, 0.44, 0.16)
			_notice()
		"airdrop":
			size = Vector3(1.4, 1.1, 1.2)
			_crate()
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = Vector3(0, 0.0 if id == "notice" else size.y * 0.5, 0)
	area.add_child(cs)
	add_child(area)


func _parcel() -> void:
	rotation_degrees.y = 24.0
	var card := PlaceDetail.col(Color(0.55, 0.41, 0.26), 0.9)
	var tape := PlaceDetail.col(Color(0.72, 0.6, 0.4), 0.35)
	BuildKit.box(self, Vector3(0.42, 0.28, 0.32), Vector3(0, 0.15, 0), card, false)
	BuildKit.box(self, Vector3(0.425, 0.285, 0.05), Vector3(0, 0.15, 0), tape, false)
	BuildKit.box(self, Vector3(0.15, 0.003, 0.1), Vector3(0.1, 0.293, 0.08), PlaceKit.mat("paper"), false, Vector3(0, 4, 0))
	var l := PlacesDay.label(self, "Christian\nHaus am Reschbach\n(bitte beim Tor abstellen!)", Vector3(0.1, 0.296, 0.08), 12, Color(0.1, 0.15, 0.4))
	l.rotation_degrees = Vector3(-90, 4, 0)
	l.pixel_size = 0.0011
	# ein Stern aus Buntpapier
	for k in 3:
		BuildKit.box(self, Vector3(0.05, 0.002, 0.05), Vector3(-0.13, 0.294 + k * 0.001, -0.08), PlaceDetail.col(Color(0.85, 0.65, 0.1), 0.6), false, Vector3(0, k * 30.0, 0))


func _notice() -> void:
	BuildKit.box(self, Vector3(0.24, 0.33, 0.003), Vector3.ZERO, PlaceKit.mat("paper"), false, Vector3(0, 0, -2.5))
	for c: Vector2 in [Vector2(-0.1, 0.15), Vector2(0.11, 0.15), Vector2(-0.11, -0.15), Vector2(0.1, -0.15)]:
		BuildKit.box(self, Vector3(0.05, 0.018, 0.002), Vector3(c.x, c.y, 0.003), PlaceDetail.col(Color(0.8, 0.78, 0.68), 0.3), false, Vector3(0, 0, 45.0 * signf(c.x * c.y)))
	BuildKit.box(self, Vector3(0.2, 0.03, 0.001), Vector3(0, 0.115, 0.003), PlaceDetail.col(Color(0.1, 0.3, 0.2), 0.6), false, Vector3(0, 0, -2.5))
	var l := PlacesDay.label(self, String(DayOccasions.data("notice")["paper"]), Vector3(0, -0.02, 0.0045), 14, Color(0.1, 0.1, 0.12))
	l.rotation_degrees.z = -2.5
	l.pixel_size = 0.0011
	var h := PlacesDay.label(self, "REZORT INDUSTRIES", Vector3(0, 0.115, 0.0045), 14, Color(0.92, 0.95, 0.92))
	h.rotation_degrees.z = -2.5
	h.pixel_size = 0.0011


func _crate() -> void:
	var green := PlaceDetail.col(Color(0.2, 0.24, 0.17), 0.75)
	var steel := PlaceDetail.col(Color(0.12, 0.13, 0.13), 0.5, 0.6)
	BuildKit.box(self, Vector3(1.1, 0.6, 0.75), Vector3(0, 0.3, 0), green, true)
	for x: float in [-0.4, 0.4]:
		BuildKit.box(self, Vector3(0.06, 0.62, 0.77), Vector3(x, 0.3, 0), steel, false)
	_lid = Node3D.new()
	_lid.name = "Lid"
	_lid.position = Vector3(0, 0.6, -0.375)
	add_child(_lid)
	BuildKit.box(_lid, Vector3(1.12, 0.07, 0.77), Vector3(0, 0.035, 0.385), green, false)
	for x: float in [-0.4, 0.4]:
		BuildKit.box(_lid, Vector3(0.06, 0.08, 0.79), Vector3(x, 0.037, 0.385), steel, false)
	PlacesDay.label(self, "MP 4\nVERPFLEGUNG", Vector3(0, 0.34, 0.379), 40, Color(0.85, 0.85, 0.78))
	_lid.rotation_degrees.x = -100.0 if owner_node and owner_node.taken.has(id) else 0.0
	# Fallschirm liegt zusammengesunken daneben, Leinen zur Kiste
	var silk := PlaceDetail.col(Color(0.72, 0.7, 0.62), 0.8)
	for k in 5:
		var a := k * 1.25
		var g := global_position + Vector3(1.9 + cos(a) * 0.55, 0, 0.5 + sin(a) * 0.6)
		var y := Terrain.height_at(g.x, g.z) - global_position.y
		BuildKit.sphere(self, 0.6, Vector3(g.x - global_position.x, y + 0.02, g.z - global_position.z), silk, Vector3(1.25, 0.16 + 0.08 * (k % 3), 1.05), 12)
	for k in 6:
		PlaceDetail.cable(self, Vector3(0.5, 0.6, -0.3 + k * 0.12), Vector3(1.5, Terrain.height_at(global_position.x + 1.5, global_position.z) - global_position.y + 0.08, -0.1 + k * 0.2), 0.06, 0.005, Color(0.75, 0.73, 0.65))
	# roter Rauch, solange sie frisch und zu ist – so findet man sie
	if owner_node and not owner_node.taken.has(id) and TimeManager.day == int(owner_node.made.get(id, -1)):
		_smoke = ParticlesKit.smoke()
		_smoke.position = Vector3(-0.75, 0.1, 0.2)
		_smoke.amount = 110
		_smoke.lifetime = 14.0
		_smoke.initial_velocity_min = 1.4
		_smoke.initial_velocity_max = 2.1
		_smoke.scale_amount_min = 1.0
		_smoke.scale_amount_max = 2.4
		_smoke.spread = 16.0
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.75, 0.1, 0.07, 0.0))
		ramp.add_point(0.1, Color(0.75, 0.12, 0.08, 0.6))
		ramp.set_color(ramp.get_point_count() - 1, Color(0.5, 0.2, 0.18, 0.0))
		_smoke.color_ramp = ramp
		add_child(_smoke)
		TimeManager.phase_changed.connect(func(_n: bool) -> void:
			if is_instance_valid(_smoke):
				_smoke.emitting = false)


func get_prompt(_p: Node) -> String:
	if id == "airdrop" and owner_node.taken.has(id):
		return "Leere Kiste"
	return String(DayOccasions.data(id).get("prompt", ""))


func interact(_p: Node) -> void:
	if id == "airdrop":
		if owner_node.taken.has(id):
			return
		if _smoke:
			_smoke.emitting = false
		SoundBank.play_at(self, "collect_metal", global_position + Vector3(0, 0.6, 0), -2.0)
		create_tween().tween_property(_lid, "rotation_degrees:x", -100.0, 0.9).set_ease(Tween.EASE_OUT)
	elif id == "parcel":
		SoundBank.play_at(self, "backpack", global_position, -4.0)
	owner_node.take(id)
