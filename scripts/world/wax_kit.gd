class_name WaxKit
extends RefCounted
## Wachs an Kerzen (Christian 23.12.2026): Wachsnasen am Rand, kleiner Wachsfuß, und an brennenden Kerzen läuft ab und zu ein Tropfen.


## Nasen und Fuß an eine Kerze (foot = Unterkante, r/h wie der Zylinder). burnt 0..1 = wie lange sie schon gebrannt hat.
static func runs(parent: Node3D, foot: Vector3, r: float, h: float, mat: Material, seed_value: int, burnt: float, fine: bool = true) -> void:
	_wick(parent, foot + Vector3(0, h, 0), clampf(r / 0.016, 1.0, 1.6))
	if burnt <= 0.02 or h < 0.03:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 13
	var n := 2 + int(burnt * 4.0)
	for i in n:
		var a := TAU * float(i) / n + rng.randf_range(-0.5, 0.5)
		var len := h * clampf(rng.randf_range(0.18, 0.75) * (0.45 + burnt), 0.12, 1.0)
		var w := r * rng.randf_range(0.28, 0.46)
		var out := Vector3(cos(a), 0, sin(a))
		_piece(parent, foot + out * (r * 0.96) + Vector3(0, h - len * 0.5 + r * 0.04, 0), Vector3(w * 0.5, len * 0.5, w * 0.42), a, mat, fine)
		_piece(parent, foot + out * (r * 1.02) + Vector3(0, h - len, 0), Vector3(w * 0.68, w * 0.9, w * 0.62), a, mat, fine)   # dicker Tropfen am Ende
	# weicher Rand oben und Wachsfuß unten
	_piece(parent, foot + Vector3(0, h - r * 0.08, 0), Vector3(r * 1.07, r * 0.22, r * 1.07), 0.0, mat, fine)
	if burnt > 0.35:
		for i in 3:
			var a := rng.randf() * TAU
			_piece(parent, foot + Vector3(cos(a), 0, sin(a)) * r * rng.randf_range(0.5, 1.0) + Vector3(0, r * 0.1, 0),
				Vector3(r * rng.randf_range(0.9, 1.4), r * 0.2, r * rng.randf_range(0.7, 1.2)), a, mat, fine)


static var _balls: Dictionary = {}


static func ball(fine: bool = true) -> SphereMesh:
	if not _balls.has(fine):
		var m := SphereMesh.new()
		m.radius = 1.0
		m.height = 2.0
		m.radial_segments = 8 if fine else 5
		m.rings = 4 if fine else 2
		_balls[fine] = m
	return _balls[fine]


static func _piece(parent: Node3D, pos: Vector3, half: Vector3, yaw: float, mat: Material, fine: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = ball(fine)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Transform3D(Basis(Vector3.UP, -yaw).scaled_local(Vector3(half.z, half.y, half.x)), pos)
	parent.add_child(mi)


static func _wick(parent: Node3D, top: Vector3, size: float) -> void:
	var wick := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.0009 * size
	c.bottom_radius = 0.0012 * size
	c.height = 0.009 * size
	c.radial_segments = 4
	c.rings = 0
	wick.mesh = c
	wick.material_override = BuildKit.color_mat(Color(0.05, 0.04, 0.035), 1.0)
	wick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wick.position = top + Vector3(0, 0.004 * size, 0)
	parent.add_child(wick)


## Kerzenflamme: ruhige, spitze Flamme statt der leuchtenden Kugel. top = Oberkante der Kerze.
static func flame(parent: Node3D, top: Vector3, size: float = 1.0) -> void:
	var f := FlameKit.flame(parent, 0.024 * size, 0.046 * size, top + Vector3(0, 0.026 * size, 0), 2.6, 0.0)
	f.visibility_range_end = 60.0


## Läuft an einer brennenden Kerze ab und zu ein Tropfen herunter? Als Kind anhängen; r/h wie die Kerze, foot = Unterkante.
class Drip:
	extends MeshInstance3D
	var foot := Vector3.ZERO
	var r: float = 0.014
	var h: float = 0.08
	var _t: float = 0.0
	var _y: float = 0.0
	var _a: float = 0.0

	func _ready() -> void:
		name = "WaxDrip"
		mesh = WaxKit.ball()
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visibility_range_end = 6.0
		visible = false
		_t = randf_range(3.0, 20.0)

	func _process(delta: float) -> void:
		_t -= delta
		if not visible:
			if _t <= 0.0:
				visible = true
				_y = 0.0
				_a = randf() * TAU
				_t = randf_range(9.0, 16.0)
			return
		# erst quillt er über den Rand, dann läuft er, wird langsamer und erstarrt
		_y = minf(_y + delta * 0.012 * maxf(1.0 - _y / h, 0.12), h * 0.92)
		var grow := clampf(_y / 0.006, 0.2, 1.0)
		var s := r * 0.26 * grow
		position = foot + Vector3(cos(_a) * r * 1.02, h - _y, sin(_a) * r * 1.02)
		scale = Vector3(s, s * 1.7, s)
		if _t <= 0.0:
			visible = false
			_t = randf_range(18.0, 70.0)
