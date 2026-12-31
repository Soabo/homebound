class_name KeepsakeModels
extends RefCounted
## Kleine Modelle der Erinnerungsstücke (Keepsakes), Boden bei y = 0, Vorderseite nach +z. Liegt in vehicles.json ein Eintrag
## „mem_<id>“ (Modell von Christian), wird der genommen.

static func build(n: Node3D, id: String) -> void:
	if not VehicleModel.cfg("mem_" + id).is_empty():
		VehicleModel.build(n, "mem_" + id, false)
		if id == "book":   # Christians Modell hat ein leeres Etikett
			_text(n, "Lena\nDeutsch 3b", Vector3(0.0008, 0.0157, -0.044), 0.00023, Color(0.12, 0.15, 0.4))
		elif id == "stone":
			_papa(n)
		elif id == "marble":
			_glass(n)
		return
	match id:
		"book": _book(n)
		"scarf": _scarf(n)
		"torch": _torch(n)
		"boat": _boat(n)
		"bracelet": _bracelet(n)
		"tractor": _tractor(n)
		"stone": _stone(n)
		"harmonica": _harmonica(n)
		"marble": _marble(n)
		"photo": _photo(n)


## Stelle und Richtung der vier Buchstaben auf Christians Stein (ausgerechnet: tools/prep_memories_3112.py).
const PAPA := [
	[Vector3(-0.0299, 0.0331, 0.0203), Vector3(-0.58, 0.444, 0.683)],
	[Vector3(-0.0173, 0.0347, 0.0287), Vector3(-0.471, 0.464, 0.751)],
	[Vector3(-0.0049, 0.0331, 0.0357), Vector3(-0.286, 0.432, 0.856)],
	[Vector3(0.0085, 0.0352, 0.0364), Vector3(0.086, 0.476, 0.875)],
]


## „PAPA“ in Pinselfarbe auf der freien Seite: jeder Buchstabe liegt für sich auf der Rundung.
static func _papa(n: Node3D) -> void:
	for i in PAPA.size():
		var nrm: Vector3 = PAPA[i][1]
		_text(n, "PAPA"[i], (PAPA[i][0] as Vector3) + nrm * 0.0006, 0.0005, Color(0.5, 0.05, 0.06))
		var l := n.get_child(n.get_child_count() - 1) as Label3D
		l.basis = Basis.looking_at(-nrm, Vector3.UP) * Basis(Vector3.BACK, deg_to_rad([5.0, -4.0, 3.0, -7.0][i]))


## Christians Murmel ist milchig; zur Geschichte gehört, dass man durch sie hindurchsieht: Weiß wird Glas, die Schlieren bleiben.
## Erst die Rückwand, dann die Vorderseite. Liegt in einem Kronkorken, damit sie nicht davonrollt.
static func _glass(n: Node3D) -> void:
	var mi := n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var front := StandardMaterial3D.new()
	front.albedo_texture = load("res://assets/models/memories/marble_glass.png")
	front.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	front.roughness = 0.04
	front.metallic_specular = 0.8
	front.render_priority = 1
	var back := front.duplicate() as StandardMaterial3D
	back.cull_mode = BaseMaterial3D.CULL_FRONT
	back.render_priority = 0
	mi.material_override = front
	var behind := mi.duplicate() as MeshInstance3D
	behind.material_override = back
	mi.add_sibling(behind)
	(n.get_child(0) as Node3D).position.y += 0.004
	BuildKit.cylinder(n, 0.016, 0.005, Vector3(0, 0.0025, 0), BuildKit.color_mat(Color(0.7, 0.6, 0.25), 0.35, 0.7), false, Vector3.ZERO, 0.0135, 14)
	_name(n)


## Daheim: Heft und Foto lehnen aufrecht.
static func standing(id: String) -> Transform3D:
	match id:
		"book": return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(76.0)), Vector3(0, 0.103, 0.0))
		"photo": return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(74.0)), Vector3(0, 0.053, 0.0))
	return Transform3D.IDENTITY


static func _text(n: Node3D, text: String, pos: Vector3, px: float, col: Color, rot := Vector3(-90, 0, 0), font := "thought") -> void:
	var l := Label3D.new()
	l.name = "Text_%d" % n.get_child_count()
	l.text = text
	l.font = UiStyle.font(font)
	l.font_size = 48
	l.pixel_size = px
	l.outline_size = 0
	l.modulate = col
	l.shaded = true
	l.double_sided = false
	l.position = pos
	l.rotation_degrees = rot
	n.add_child(l)


static func _name(n: Node3D) -> void:
	for i in n.get_child_count():
		if String(n.get_child(i).name).begins_with("@"):
			n.get_child(i).name = "Part%d" % i


static func _book(n: Node3D) -> void:
	BuildKit.box(n, Vector3(0.148, 0.006, 0.208), Vector3(0, 0.0035, 0), BuildKit.color_mat(Color(0.9, 0.88, 0.8)), false)
	BuildKit.box(n, Vector3(0.152, 0.0015, 0.212), Vector3(0, 0.0075, 0), BuildKit.color_mat(Color(0.2, 0.42, 0.33), 0.7), false, Vector3(0, 0, 1.2))
	BuildKit.box(n, Vector3(0.092, 0.001, 0.05), Vector3(0, 0.0095, -0.04), BuildKit.color_mat(Color(0.93, 0.91, 0.84)), false)
	_text(n, "Lena\nDeutsch 3b", Vector3(0, 0.0105, -0.04), 0.0004, Color(0.12, 0.15, 0.4))
	BuildKit.cylinder(n, 0.011, 0.001, Vector3(0.048, 0.009, 0.06), BuildKit.color_mat(Color(0.93, 0.78, 0.2)), false, Vector3.ZERO, -1.0, 10)   # Aufkleber
	BuildKit.cylinder(n, 0.008, 0.001, Vector3(0.034, 0.0095, 0.076), BuildKit.color_mat(Color(0.8, 0.3, 0.4)), false, Vector3.ZERO, -1.0, 10)
	_name(n)


static func _scarf(n: Node3D) -> void:
	var wool := BuildKit.tex_mat("fabric", 0.12, Color(1.25, 0.28, 0.24))
	var dark := BuildKit.tex_mat("fabric", 0.12, Color(0.85, 0.2, 0.18))
	for i in 3:   # drei lockere Lagen
		BuildKit.box(n, Vector3(0.2 - i * 0.012, 0.022, 0.15 - i * 0.008), Vector3(i * 0.004, 0.012 + i * 0.022, i * 0.003), wool if i % 2 == 0 else dark, false, Vector3(i * 1.5, i * 4.0 - 3.0, 1.0 - i))
	BuildKit.box(n, Vector3(0.075, 0.012, 0.1), Vector3(0.05, 0.07, 0.045), wool, false, Vector3(14, 6, 0))
	for k in 9:   # Fransen
		BuildKit.cylinder(n, 0.0022, 0.045, Vector3(0.018 + k * 0.0083, 0.045, 0.1), dark, false, Vector3(22 + (k % 3) * 5, 0, (k % 4) * 3 - 4), -1.0, 4)
	_name(n)


static func _torch(n: Node3D) -> void:
	var red := BuildKit.color_mat(Color(0.75, 0.12, 0.09), 0.45)
	var steel := BuildKit.color_mat(Color(0.7, 0.71, 0.72), 0.3, 0.8)
	BuildKit.cylinder(n, 0.016, 0.1, Vector3(-0.02, 0.022, 0), red, false, Vector3(0, 0, 90), -1.0, 14)
	BuildKit.cylinder(n, 0.022, 0.03, Vector3(0.042, 0.022, 0), steel, false, Vector3(0, 0, 90), 0.016, 14)
	BuildKit.cylinder(n, 0.02, 0.003, Vector3(0.0585, 0.022, 0), BuildKit.color_mat(Color(0.85, 0.88, 0.85), 0.1), false, Vector3(0, 0, 90), -1.0, 14)
	BuildKit.cylinder(n, 0.0165, 0.008, Vector3(-0.072, 0.022, 0), steel, false, Vector3(0, 0, 90), -1.0, 14)
	BuildKit.box(n, Vector3(0.018, 0.004, 0.008), Vector3(0.0, 0.038, 0), steel, false)
	_text(n, "BEN", Vector3(-0.034, 0.0395, 0.0), 0.0003, Color(0.95, 0.93, 0.85))
	_name(n)


static func _boat(n: Node3D) -> void:
	var bark := BuildKit.tex_mat("bark", 0.25, Color(0.85, 0.68, 0.52))
	var hull := BuildKit.sphere(n, 0.045, Vector3(0, 0.024, 0), bark, Vector3(2.1, 0.55, 0.85), 14)
	hull.name = "Hull"
	BuildKit.sphere(n, 0.038, Vector3(0, 0.04, 0), BuildKit.color_mat(Color(0.42, 0.29, 0.18)), Vector3(2.05, 0.3, 0.78), 12)
	BuildKit.cylinder(n, 0.0028, 0.11, Vector3(0.008, 0.1, 0), BuildKit.color_mat(Color(0.85, 0.72, 0.5)), false, Vector3(0, 0, -5), -1.0, 6)
	BuildKit.box(n, Vector3(0.062, 0.07, 0.001), Vector3(-0.022, 0.11, 0.002), BuildKit.color_mat(Color(0.78, 0.8, 0.85)), false, Vector3(3, 14, -7))
	_name(n)


static func _bracelet(n: Node3D) -> void:
	var cols := [Color(0.8, 0.2, 0.25), Color(0.2, 0.45, 0.8), Color(0.95, 0.75, 0.2), Color(0.25, 0.6, 0.3)]
	for i in 26:
		var a := TAU * i / 26.0
		BuildKit.sphere(n, 0.0052, Vector3(cos(a) * 0.031, 0.005 + 0.002 * sin(a * 2.0), sin(a) * 0.026), BuildKit.color_mat(cols[i % 4], 0.8), Vector3.ONE, 6)
	for k in 2:   # Knotenenden
		BuildKit.cylinder(n, 0.0016, 0.03, Vector3(0.044, 0.004, 0.004 - k * 0.008), BuildKit.color_mat(cols[k * 3]), false, Vector3(0, 20 - k * 40, 86), -1.0, 4)
	_name(n)


static func _tractor(n: Node3D) -> void:
	var red := BuildKit.color_mat(Color(0.72, 0.1, 0.08), 0.5)
	var black := BuildKit.color_mat(Color(0.06, 0.06, 0.065), 0.8)
	BuildKit.box(n, Vector3(0.036, 0.03, 0.062), Vector3(0, 0.04, 0.028), red, false)
	BuildKit.box(n, Vector3(0.044, 0.012, 0.045), Vector3(0, 0.032, -0.022), red, false)
	BuildKit.box(n, Vector3(0.05, 0.014, 0.034), Vector3(0, 0.034, -0.062), red, false)
	BuildKit.box(n, Vector3(0.026, 0.02, 0.006), Vector3(0, 0.05, -0.036), black, false, Vector3(-10, 0, 0))
	BuildKit.cylinder(n, 0.0025, 0.03, Vector3(0.011, 0.068, 0.045), black, false, Vector3.ZERO, -1.0, 6)
	BuildKit.cylinder(n, 0.009, 0.002, Vector3(0, 0.063, -0.006), black, false, Vector3(35, 0, 0), -1.0, 10)
	for sx: float in [-1.0, 1.0]:
		for w: Array in [[0.026, -0.022, 0.014, 0.0], [0.015, 0.045, 0.01, 9.0 if sx > 0.0 else 0.0]]:
			BuildKit.cylinder(n, w[0], w[2], Vector3(sx * 0.031, w[0], w[1]), black, false, Vector3(0, 0, 90.0 + float(w[3])), -1.0, 16)
			BuildKit.cylinder(n, float(w[0]) * 0.5, float(w[2]) + 0.002, Vector3(sx * 0.031, w[0], w[1]), BuildKit.color_mat(Color(0.9, 0.75, 0.15)), false, Vector3(0, 0, 90.0 + float(w[3])), -1.0, 10)
	_name(n)


static func _stone(n: Node3D) -> void:
	BuildKit.sphere(n, 0.05, Vector3(0, 0.02, 0), BuildKit.color_mat(Color(0.62, 0.62, 0.6), 0.85), Vector3(1.15, 0.42, 0.85), 18)
	_text(n, "PAPA", Vector3(0, 0.0425, 0.002), 0.00062, Color(0.78, 0.15, 0.2))
	for p: Vector3 in [Vector3(-0.03, 0.036, -0.022), Vector3(0.028, 0.037, -0.021)]:
		BuildKit.sphere(n, 0.0055, p, BuildKit.color_mat(Color(0.95, 0.78, 0.2)), Vector3(1, 0.5, 1), 8)
	_name(n)


static func _harmonica(n: Node3D) -> void:
	var steel := BuildKit.color_mat(Color(0.78, 0.78, 0.76), 0.28, 0.85)
	BuildKit.box(n, Vector3(0.1, 0.009, 0.026), Vector3(0, 0.013, 0), BuildKit.tex_mat("planks_h", 0.2, Color(0.75, 0.4, 0.28)), false)
	for y: float in [0.005, 0.021]:
		BuildKit.box(n, Vector3(0.102, 0.008, 0.022), Vector3(0, y, -0.002), steel, false)
	for k in 10:
		BuildKit.box(n, Vector3(0.006, 0.005, 0.001), Vector3(-0.0405 + k * 0.009, 0.013, 0.0131), BuildKit.color_mat(Color(0.05, 0.04, 0.03)), false)
	_name(n)


static func _marble(n: Node3D) -> void:
	# in einem Kronkorken, damit sie nicht davonrollt
	BuildKit.cylinder(n, 0.016, 0.005, Vector3(0, 0.0025, 0), BuildKit.color_mat(Color(0.7, 0.6, 0.25), 0.35, 0.7), false, Vector3.ZERO, 0.0135, 14)
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(0.25, 0.55, 0.85, 0.55)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.roughness = 0.03
	g.metallic_specular = 0.9
	BuildKit.sphere(n, 0.0085, Vector3(0, 0.021, 0), BuildKit.color_mat(Color(0.95, 0.9, 0.7), 0.3), Vector3(0.35, 1.0, 0.8), 10)
	BuildKit.sphere(n, 0.017, Vector3(0, 0.021, 0), g, Vector3.ONE, 20)
	_name(n)


static func _photo(n: Node3D) -> void:
	BuildKit.box(n, Vector3(0.088, 0.001, 0.107), Vector3(0, 0.001, 0), BuildKit.color_mat(Color(0.93, 0.92, 0.88), 0.6), false)
	var flat := func(size: Vector2, x: float, z: float, col: Color, h: float) -> void:
		BuildKit.box(n, Vector3(size.x, 0.0004, size.y), Vector3(x, h, z), BuildKit.color_mat(col, 0.4), false)
	flat.call(Vector2(0.078, 0.078), 0.0, -0.009, Color(0.62, 0.74, 0.82), 0.0017)     # Himmel
	flat.call(Vector2(0.078, 0.03), 0.0, 0.015, Color(0.36, 0.42, 0.24), 0.0021)       # Wiese
	flat.call(Vector2(0.05, 0.026), 0.006, -0.012, Color(0.36, 0.24, 0.16), 0.0025)    # Schutzhaus
	flat.call(Vector2(0.056, 0.008), 0.006, -0.027, Color(0.45, 0.2, 0.15), 0.0028)
	for p: Array in [[-0.022, 0.026, Color(0.2, 0.28, 0.4)], [-0.008, 0.024, Color(0.75, 0.16, 0.15)], [0.006, 0.017, Color(0.3, 0.6, 0.35)], [0.018, 0.013, Color(0.9, 0.7, 0.2)]]:
		flat.call(Vector2(0.008, float(p[1])), float(p[0]), 0.02 - float(p[1]) * 0.5, p[2], 0.0031)
		BuildKit.cylinder(n, 0.0036, 0.0004, Vector3(float(p[0]), 0.0034, 0.018 - float(p[1])), BuildKit.color_mat(Color(0.88, 0.7, 0.56)), false, Vector3.ZERO, -1.0, 8)
	_text(n, "Lusen, wir vier", Vector3(0, 0.0022, 0.042), 0.00026, Color(0.12, 0.13, 0.3))
	_name(n)
