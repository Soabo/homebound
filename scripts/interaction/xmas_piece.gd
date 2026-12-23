class_name XmasPiece
extends Interactable
## Ein Stück Weihnachten zum Anfassen (Christian 20.12.2026). Zustand und Regeln liegen bei `Xmas`; hier nur Aussehen und Tasten.
## kind: wreath (Adventskranz), calendar (Adventskalender), tree (Christbaum in der Stube), fir (kleine Fichte am Zaun),
##       gift (Geschenk unterm Baum, index), boots (Stiefel vor der Tür), porch (Lichterkette an der Gred)

var kind: String = "wreath"
var index: int = 0
var _area: Area3D
var _shape: BoxShape3D
var _vis: Node3D
var _lights: Array[OmniLight3D] = []
var _t: float = 0.0


func _ready() -> void:
	_area = Area3D.new()
	var cs := CollisionShape3D.new()
	_shape = BoxShape3D.new()
	cs.shape = _shape
	_area.add_child(cs)
	add_child(_area)
	if kind in ["wreath", "tree"]:
		add_to_group("cozy_light")   # Kerzenschein beruhigt wie Lampe und Ofen (Stealth.near_light)
	rebuild()


func x() -> Xmas:
	return Xmas.current


## Für Stealth.near_light: brennt hier gerade etwas?
func burning() -> bool:
	if x() == null:
		return false
	return (kind == "wreath" and x().out and x().wreath_burning() > 0) or (kind == "tree" and x().tree_lit)


func _box(size: Vector3, center: Vector3) -> void:
	_shape.size = size
	(_area.get_child(0) as CollisionShape3D).position = center
	(_area.get_child(0) as CollisionShape3D).disabled = false


func rebuild() -> void:
	if not is_inside_tree() or x() == null:
		return
	if _vis:
		_vis.queue_free()
	_vis = Node3D.new()
	add_child(_vis)
	_lights.clear()
	(_area.get_child(0) as CollisionShape3D).disabled = true
	match kind:
		"wreath": _wreath()
		"calendar": _calendar()
		"tree": _tree()
		"fir": _fir()
		"gift": _gift()
		"boots": _boots()
		"porch": _porch()


# --- Tasten ----------------------------------------------------------------------------------------

func get_prompt(_p: Node) -> String:
	var m := x()
	match kind:
		"wreath":
			if m.wreath_lit < Xmas.advent_count():
				return "[E] Adventskranz – Kerze anzünden"
			return "Adventskranz"
		"calendar":
			var n := m.next_door()
			if n > 0:
				return "[E] Adventskalender – Türchen %d%s" % [n, "" if m.cal_odd.has(str(n)) else " öffnen"]
			return "Adventskalender"
		"tree":
			if m.tree_stage == 1:
				return "[E] Christbaum aufstellen"
			if m.tree_stage == 2 and not m.tree_decorated():
				return "[E] Christbaum schmücken"
			if m.tree_stage == 2:
				return "[E] Kerzen am Baum %s" % ("ausblasen" if m.tree_lit else "anzünden")
		"fir":
			return "[E] Kleine Fichte – als Christbaum schlagen"
		"gift":
			var g: Dictionary = (Xmas.data()["gifts"]["list"] as Array)[index]
			return "[E] »%s« auspacken" % String(g.get("label", ""))
		"boots":
			return "[E] Stiefel" if m.boots == 1 else "Stiefel"
		"porch":
			return "[E] Lichterkette %s" % ("aus" if m.porch_on else "an")
	return ""


func get_secondary_prompt(_p: Node) -> String:
	if kind == "wreath" and x().wreath_burning() > 0:
		return "[R] Kerzen ausblasen"
	return ""


func interact(_p: Node) -> void:
	var m := x()
	match kind:
		"wreath": m.wreath_light()
		"calendar": m.open_door()
		"tree": m.tree_step()
		"fir": m.cut_fir()
		"gift": m.open_gift(index)
		"boots": m.take_boots()
		"porch": m.toggle_porch()


func secondary_interact(_p: Node) -> void:
	if kind == "wreath":
		x().wreath_blow()


# --- Aussehen --------------------------------------------------------------------------------------

func _flame(pos: Vector3, energy: float = 0.4, rng: float = 2.6) -> void:
	WaxKit.flame(_vis, pos - Vector3(0, 0.012, 0), 1.0)
	if energy > 0.0:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.7, 0.42)
		l.light_energy = energy
		l.omni_range = rng
		l.shadow_enabled = false
		l.position = pos + Vector3(0, 0.05, 0)
		_vis.add_child(l)
		_lights.append(l)


func _process(delta: float) -> void:
	if _lights.is_empty():
		return
	# Kerzen flackern leicht
	_t += delta
	for i in _lights.size():
		var l := _lights[i]
		if is_instance_valid(l):
			l.light_energy = l.get_meta("base", l.light_energy) as float * (0.88 + 0.12 * sin(_t * (7.0 + i * 1.7) + i * 2.1))


func _remember_lights() -> void:
	for l in _lights:
		l.set_meta("base", l.light_energy)


func _wreath() -> void:
	var m := x()
	if not m.out:
		return
	_box(Vector3(0.36, 0.22, 0.36), Vector3(0, 0.1, 0))
	var has_model := _model("xmas_wreath")
	if not has_model:
		var green := BuildKit.color_mat(Color(0.1, 0.22, 0.12), 1.0)
		# Kranz aus kurzen Tannenbüscheln
		for i in 18:
			var a := TAU * i / 18.0
			BuildKit.sphere(_vis, 0.034, Vector3(cos(a) * 0.115, 0.03 + 0.006 * (i % 3), sin(a) * 0.115), green, Vector3(1.25, 0.8, 1.0 + 0.2 * (i % 2)), 6)
	var ribbon := BuildKit.color_mat(Color(0.55, 0.08, 0.08), 0.7)
	var wax := BuildKit.color_mat(Color(0.62, 0.1, 0.1), 0.6)
	var burning := m.wreath_burning()
	var count := 5 if m.wreath_fifth else 4
	for i in count:
		var a := TAU * i / float(count) + 0.4
		var p := Vector3(cos(a) * 0.115, 0.05, sin(a) * 0.115)
		# brannte schon: etwas kürzer
		var h := 0.085 - 0.012 * float(maxi(Xmas.advent_count() - i, 0)) if i < 4 else 0.085
		BuildKit.cylinder(_vis, 0.014, h, p + Vector3(0, h * 0.5, 0), wax, false, Vector3.ZERO, -1.0, 8)
		if i < 4:
			WaxKit.runs(_vis, p, 0.014, h, wax, i + 3, clampf(0.28 * float(Xmas.advent_count() - i), 0.0, 1.0))   # je länger gebrannt, desto mehr Wachs
		if i < burning:
			var drip := WaxKit.Drip.new()
			drip.foot = p
			drip.h = h
			drip.material_override = wax
			_vis.add_child(drip)
		if not has_model:
			BuildKit.box(_vis, Vector3(0.05, 0.012, 0.004), p + Vector3(cos(a) * 0.03, 0.0, sin(a) * 0.03), ribbon, false, Vector3(0, -rad_to_deg(a) + 90.0, 0))
		if i < burning:
			_flame(p + Vector3(0, h + 0.012, 0), 0.38 if i == 0 else 0.16)
	_remember_lights()


func _calendar() -> void:
	var m := x()
	if not m.out:
		return
	_box(Vector3(0.5, 0.42, 0.12), Vector3(0, 0, 0.05))
	# Stoffkalender mit 24 Säckchen an der Wand (4 Reihen zu 6)
	BuildKit.box(_vis, Vector3(0.46, 0.38, 0.008), Vector3(0, 0, 0.004), BuildKit.color_mat(Color(0.42, 0.1, 0.1), 1.0), false)
	BuildKit.box(_vis, Vector3(0.5, 0.02, 0.02), Vector3(0, 0.2, 0.01), BuildKit.color_mat(Color(0.3, 0.2, 0.12), 0.9), false)
	var cols := [Color(0.82, 0.78, 0.66), Color(0.2, 0.36, 0.22), Color(0.75, 0.6, 0.25), Color(0.8, 0.8, 0.82)]
	for n in range(1, 25):
		var cx := -0.19 + ((n - 1) % 6) * 0.076
		var cy := 0.135 - int((n - 1) / 6.0) * 0.09
		var open := m.door_stands_open(n)
		var c: Color = cols[(n * 7) % cols.size()]
		if open:
			# leeres Säckchen hängt schlaff und offen
			BuildKit.box(_vis, Vector3(0.05, 0.03, 0.006), Vector3(cx, cy - 0.022, 0.012), BuildKit.color_mat(c.darkened(0.45), 1.0), false)
		else:
			BuildKit.box(_vis, Vector3(0.052, 0.06, 0.026), Vector3(cx, cy, 0.02), BuildKit.color_mat(c, 1.0), false)
			var lb := Label3D.new()
			lb.text = str(n)
			lb.font_size = 20
			lb.pixel_size = 0.0011
			lb.modulate = Color(0.12, 0.08, 0.06)
			lb.outline_size = 0
			lb.shaded = true
			lb.position = Vector3(cx, cy, 0.0345)
			_vis.add_child(lb)


## Christians Modell (vehicles.json) unter _vis stellen. false = Datei fehlt → der Aufrufer baut den Notbehelf.
func _model(id: String, yaw: float = 0.0, pos: Vector3 = Vector3.ZERO) -> bool:
	if not ResourceLoader.exists(String(VehicleModel.cfg(id).get("file", ""))):
		return false
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	_vis.add_child(holder)
	VehicleModel.build(holder, id, false)
	return true


func _fir_shape(h: float, lit: bool) -> void:
	if _model("xmas_tree"):
		return
	var needle := BuildKit.color_mat(Color(0.07, 0.17, 0.1), 1.0)
	needle.vertex_color_use_as_albedo = true
	BuildKit.cylinder(_vis, 0.035, h * 0.3, Vector3(0, h * 0.15, 0), BuildKit.color_mat(Color(0.25, 0.17, 0.1), 1.0), false, Vector3.ZERO, 0.03, 8)
	var mesh := Forest._fir_layer_mesh(9)
	var layers := 7
	for i in layers:
		var u := i / float(layers - 1)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = needle
		var r := lerpf(h * 0.3, h * 0.07, u)
		mi.scale = Vector3(r, h * 0.3, r)
		mi.position = Vector3(0, h * (0.16 + 0.68 * u * 0.85), 0)
		mi.rotation.y = i * 1.3
		_vis.add_child(mi)
	if lit:
		pass


func _fir() -> void:
	var m := x()
	if m.fir_available():
		_box(Vector3(1.0, 1.9, 1.0), Vector3(0, 0.95, 0))
		_fir_shape(float(Xmas.data()["tree"].get("height", 1.85)), false)
	elif m.tree_stage > 0:
		# nur der Stumpf bleibt
		BuildKit.cylinder(_vis, 0.04, 0.1, Vector3(0, 0.05, 0), BuildKit.color_mat(Color(0.5, 0.4, 0.26), 1.0), false, Vector3.ZERO, -1.0, 8)


func _tree() -> void:
	var m := x()
	var h := float(Xmas.data()["tree"].get("height", 1.85))
	if m.tree_stage == 1:
		_box(Vector3(0.9, 0.5, 0.9), Vector3(0, 0.25, 0))
		# Christbaumständer wartet
		BuildKit.cylinder(_vis, 0.16, 0.07, Vector3(0, 0.035, 0), BuildKit.color_mat(Color(0.14, 0.2, 0.14), 0.5, 0.6), false, Vector3.ZERO, 0.2, 10)
		return
	if m.tree_stage < 2:
		return
	_box(Vector3(1.0, h, 1.0), Vector3(0, h * 0.5, 0))
	BuildKit.cylinder(_vis, 0.16, 0.07, Vector3(0, 0.035, 0), BuildKit.color_mat(Color(0.14, 0.2, 0.14), 0.5, 0.6), false, Vector3.ZERO, 0.2, 10)
	_fir_shape(h, m.tree_lit)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2412
	var red := BuildKit.color_mat(Color(0.62, 0.06, 0.07), 0.25, 0.6)
	var straw := BuildKit.color_mat(Color(0.86, 0.74, 0.4), 0.9)
	var glass := BuildKit.color_mat(Color(0.75, 0.82, 0.9), 0.15, 0.8)
	var silver := BuildKit.color_mat(Color(0.8, 0.8, 0.82), 0.3, 0.9)
	var steps := m.ornaments

	var spot := func(u: float, a: float) -> Vector3:
		var r := lerpf(h * 0.3, h * 0.07, u) * 0.86
		return Vector3(cos(a) * r, h * (0.16 + 0.68 * u * 0.85) - 0.02, sin(a) * r)
	if steps >= 1:
		if ResourceLoader.exists(String(VehicleModel.cfg("ball_plain_red").get("file", ""))):
			var ids: Array = []   # Christians Kugeln (23.12.): nur rot, glatt und verziert – „Die roten Kugeln“ (ornament_steps)
			for i in 15:
				ids.append(["ball_plain_red", "ball_fancy_red", "ball_plain_red"][i % 3])
			WildXmas.hang(_vis, h, ids, rng)
		else:
			for i in 9:
				BuildKit.sphere(_vis, 0.03, spot.call(rng.randf_range(0.05, 0.8), rng.randf() * TAU), red, Vector3.ONE, 8)
	if steps >= 2:
		var star := BuildKit.box(_vis, Vector3(0.07, 0.07, 0.012), spot.call(0.35, 1.2), BuildKit.color_mat(Color(0.85, 0.78, 0.62), 1.0), false, Vector3(0, -70, 45))
		star.name = "SaltStar"
	if steps >= 3:
		for i in 7:
			var p: Vector3 = spot.call(rng.randf_range(0.1, 0.85), rng.randf() * TAU)
			for k in 3:
				BuildKit.box(_vis, Vector3(0.055, 0.004, 0.004), p, straw, false, Vector3(0, rng.randf() * 180.0, k * 60.0))
	if steps >= 4:
		var bp: Vector3 = spot.call(0.93, 2.4)
		BuildKit.sphere(_vis, 0.022, bp, glass, Vector3(1.5, 1, 1), 8)
		BuildKit.box(_vis, Vector3(0.05, 0.004, 0.012), bp + Vector3(-0.04, 0.005, 0), silver, false, Vector3(0, 0, 18))
	if steps >= 5:
		for i in 14:
			var p: Vector3 = spot.call(rng.randf_range(0.05, 0.9), rng.randf() * TAU)
			BuildKit.box(_vis, Vector3(0.004, 0.16, 0.002), p + Vector3(0, -0.08, 0), silver, false, Vector3(rng.randf_range(-6, 6), rng.randf() * 180.0, 0))
	if steps >= 6:
		var tip := BuildKit.cylinder(_vis, 0.004, 0.16, Vector3(0.012, h * 0.985, 0), BuildKit.color_mat(Color(0.8, 0.68, 0.25), 0.2, 0.9), false, Vector3(0, 0, -9), 0.022, 8)
		tip.name = "Tip"
	if m.tree_odd:
		# eine Kugel mehr: dunkel, fast schwarz, auf Augenhöhe
		var o := VehicleModel.prop(_vis, "ball_plain_black", (spot.call(0.62, 1.55 + PI) as Vector3) * Vector3(1.12, 1, 1.12) + Vector3(0, -0.04, 0))
		o.name = "OddOrnament"
	# Kerzen in Haltern an den Zweigspitzen
	if m.tree_decorated():
		var wax := BuildKit.color_mat(Color(0.9, 0.86, 0.74), 0.6)
		for i in 9:
			var p: Vector3 = spot.call(0.08 + 0.095 * i, i * 2.4)
			p *= Vector3(1.08, 1, 1.08)
			BuildKit.cylinder(_vis, 0.007, 0.06, p + Vector3(0, 0.04, 0), wax, false, Vector3.ZERO, -1.0, 6)
			if m.tree_lit:
				_flame(p + Vector3(0, 0.082, 0), 0.5 if i == 4 else (0.0 if i % 3 != 0 else 0.22), 3.2)
	_remember_lights()


func _gift() -> void:
	var m := x()
	if not m.gifts_there():
		return
	var cols := [[Color(0.55, 0.1, 0.12), Color(0.85, 0.75, 0.4)], [Color(0.12, 0.25, 0.42), Color(0.85, 0.85, 0.88)], [Color(0.16, 0.34, 0.2), Color(0.7, 0.12, 0.12)]]
	var sizes := [Vector3(0.3, 0.12, 0.2), Vector3(0.2, 0.16, 0.2), Vector3(0.34, 0.06, 0.28)]
	var s: Vector3 = sizes[index % 3]
	var c: Array = cols[index % 3]
	if m.gifts_opened.has(index):
		# aufgerissenes Papier
		BuildKit.box(_vis, Vector3(s.x * 1.2, 0.006, s.z * 1.2), Vector3(0, 0.004, 0), BuildKit.color_mat(c[0], 0.9), false, Vector3(0, 20.0 * index, 0))
		BuildKit.box(_vis, s * Vector3(0.9, 0.85, 0.9), Vector3(0, s.y * 0.43, 0), BuildKit.color_mat(Color(0.5, 0.4, 0.28), 1.0), false, Vector3(0, 12, 0))
		return
	_box(s + Vector3(0.06, 0.06, 0.06), Vector3(0, s.y * 0.5, 0))
	if _model(["gift_red", "gift_blue", "gift_yellow"][index % 3], deg_to_rad(15.0 - 20.0 * index)):
		return
	BuildKit.box(_vis, s, Vector3(0, s.y * 0.5, 0), BuildKit.color_mat(c[0], 0.8), false, Vector3(0, 15.0 - 20.0 * index, 0))
	BuildKit.box(_vis, Vector3(s.x + 0.004, s.y + 0.004, 0.025), Vector3(0, s.y * 0.5, 0), BuildKit.color_mat(c[1], 0.5), false, Vector3(0, 15.0 - 20.0 * index, 0))
	BuildKit.box(_vis, Vector3(0.025, s.y + 0.004, s.z + 0.004), Vector3(0, s.y * 0.5, 0), BuildKit.color_mat(c[1], 0.5), false, Vector3(0, 15.0 - 20.0 * index, 0))


func _boots() -> void:
	var m := x()
	if m.boots == 0:
		return
	_box(Vector3(0.5, 0.4, 0.4), Vector3(0, 0.2, 0))
	var leather := BuildKit.color_mat(Color(0.16, 0.11, 0.08), 0.8)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(_vis, Vector3(0.1, 0.06, 0.27), Vector3(s * 0.09, 0.03, 0.02), leather, false, Vector3(0, s * 6, 0))
		BuildKit.cylinder(_vis, 0.052, 0.24, Vector3(s * 0.09, 0.17, -0.06), leather, false, Vector3(0, 0, 0), 0.048, 8)
		if m.boots == 1:
			# Fichtenzweig und Nüsse schauen heraus
			BuildKit.sphere(_vis, 0.04, Vector3(s * 0.09, 0.3, -0.06), BuildKit.color_mat(Color(0.08, 0.2, 0.11), 1.0), Vector3(1, 1.6, 1), 6)
			BuildKit.sphere(_vis, 0.018, Vector3(s * 0.09 + 0.02, 0.285, -0.03), BuildKit.color_mat(Color(0.45, 0.3, 0.16), 0.8), Vector3.ONE, 6)


func _porch() -> void:
	var m := x()
	if not m.out:
		return
	_box(Vector3(0.22, 0.22, 0.16), Vector3.ZERO)
	# Steckdose mit Stecker an der Hauswand, Kabel hinauf zur Traufe
	BuildKit.box(_vis, Vector3(0.09, 0.09, 0.04), Vector3.ZERO, BuildKit.color_mat(Color(0.2, 0.2, 0.2), 0.6), false)
	var cable := BuildKit.color_mat(Color(0.05, 0.08, 0.05), 0.8)
	var d: Dictionary = Xmas.data()["porch_lights"]
	var a := Vector3(d["from"][0], Cabin.FLOOR_Y + float(d["from"][1]), d["from"][2]) - position
	var b := Vector3(d["to"][0], Cabin.FLOOR_Y + float(d["to"][1]), d["to"][2]) - position
	BuildKit.beam_between(_vis, Vector3(0, 0.05, 0.02), Vector3(0, a.y - 0.3, 0.02), 0.008, cable)
	var n := int(d.get("bulbs", 22))
	var on := m.porch_burning()
	var cols := [Color(1.0, 0.78, 0.4), Color(1.0, 0.3, 0.2), Color(0.4, 0.9, 0.4), Color(0.4, 0.55, 1.0)]
	var prev := a
	for i in range(1, n + 1):
		var u := i / float(n)
		var p := a.lerp(b, u) + Vector3(0, -0.09 * absf(sin(u * PI * 5.5)), 0)
		BuildKit.beam_between(_vis, prev, p, 0.006, cable)
		prev = p
		var c: Color = cols[i % cols.size()]
		var mat := BuildKit.emissive_mat(c, 2.6) if on else BuildKit.color_mat(c.darkened(0.6), 0.4)
		BuildKit.sphere(_vis, 0.016, p + Vector3(0, -0.02, 0), mat, Vector3(1, 1.4, 1), 6)
		if on and i % 6 == 3:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.75, 0.5)
			l.light_energy = 0.35
			l.omni_range = 3.5
			l.shadow_enabled = false
			l.position = p + Vector3(0, -0.1, 0)
			_vis.add_child(l)
