class_name CarWreck
extends Node3D
## Verrosteter alter Pickup an der Zufahrtsstraße – Fundgrube für Schrott,
## Benzin, Batterie und Elektronik (GDD 3.2 / 6.2).
## Fahrzeug zeigt lokal nach +x, Fahrerseite ist +z. Seit 09.12.2026 Christians Modell (data/world/vehicles.json).

const SPOT := Vector3(4.6, 0.0, 33.0)
const WHEEL_R := 0.38

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "CarWreck"
	_rng.seed = 1971
	position = Vector3(SPOT.x, Terrain.height_at(SPOT.x, SPOT.z) - 0.12, SPOT.z)
	rotation_degrees = Vector3(-3.0, 22.0, 4.0)
	# Christians Modell (09.12.2026): Front der Datei +z → hier +x
	var model := VehicleModel.build(self, "pickup_wreck")
	model.rotation_degrees.y = 90.0
	_build_overgrowth()
	_build_colliders()
	# abgefallene Felge im Gras (Christians Modell, 14.12.)
	var rim := VehicleModel.build(self, "rim")
	rim.name = "Rim"
	rim.position = Vector3(1.2, 0.12, 1.3)
	rim.rotation_degrees = Vector3(84, 0, 30)

	_node("Scrap", "scrap", 1, 8, 0, "tin_snips", "Schrott abschneiden", 2.0, "collect_metal", Vector3(-1.4, 0.95, 0), Vector3(1.8, 0.6, 1.6))
	_node("Battery", "battery", 1, 1, 0, "", "Batterie ausbauen", 2.4, "collect_metal", Vector3(1.65, 1.15, 0), Vector3(1.2, 0.35, 1.5))
	_node("Fuel", "fuel_can", 1, 1, 0, "", "Benzin abzapfen", 2.5, "step_grass", Vector3(-0.95, 0.95, -0.95), Vector3(0.5, 0.5, 0.35))
	_node("Radio", "electronics", 1, 2, 0, "", "Autoradio ausbauen", 1.8, "collect_metal", Vector3(0.62, 1.2, 0.3), Vector3(0.4, 0.3, 0.5))
	_node("Glovebox", "food", 1, 2, 0, "", "Handschuhfach durchsuchen", 1.0, "switch", Vector3(0.62, 1.2, -0.45), Vector3(0.35, 0.3, 0.4))


func _build_overgrowth() -> void:
	var grass := BuildKit.cutout_mat("grass_blades", Color(0.85, 0.95, 0.6))
	var fern := BuildKit.cutout_mat("fern", Color(0.8, 0.95, 0.65))
	for k in 26:
		var p := Vector3(_rng.randf_range(-2.6, 2.6), 0.0, _rng.randf_range(-1.1, 1.1))
		if absf(p.z) < 0.85 and absf(p.x) < 2.3 and _rng.randf() < 0.6:
			p.z = signf(p.z + 0.01) * _rng.randf_range(0.9, 1.1)
		var size := _rng.randf_range(0.35, 0.7)
		for a: float in [0.0, 90.0]:
			var q := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(size, size)
			qm.material = fern if k % 3 == 0 else grass
			q.mesh = qm
			q.position = p + Vector3(0, size * 0.5 + 0.05, 0)
			q.rotation_degrees.y = a + _rng.randf() * 40.0
			add_child(q)


func _build_colliders() -> void:
	var sz := VehicleModel.size("pickup_wreck")
	BuildKit.collider_box(self, Vector3(sz.z * 0.96, sz.y * 0.55, sz.x * 0.8), Vector3(0, sz.y * 0.3, 0))
	BuildKit.collider_box(self, Vector3(sz.z * 0.28, sz.y * 0.4, sz.x * 0.8), Vector3(0.3, sz.y * 0.75, 0))


func _node(n: String, item: String, per: int, amount: int, regrow: int, tool: String, label: String,
		t: float, snd: String, at: Vector3, col: Vector3) -> void:
	var r := ResourceNode.new()
	r.name = n
	r.item_id = item
	r.per_action = per
	r.amount = amount
	r.max_amount = amount
	r.regrow_per_day = regrow
	r.tool = tool
	r.action_label = label
	r.action_time = t
	r.sound = snd
	r.anchor = at
	r.collider_size = col
	add_child(r)
