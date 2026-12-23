class_name KlauseWheel
extends RefCounted
## Wasserrad an der Reschbachklause (Christian 23.12.2026): Erst das verkeilte Treibholz losschlagen, dann das Rad einbauen – danach
## bekommt die Hütte dauerhaft etwas Strom (PowerManager.hydro). Manchmal steht es morgens. Woran es liegt, sieht man nur am Rad:
## Treibholz, Eis, graue Fäden, ein kleiner roter Schal – oder gar nichts. Ablauf und Werte: PlaceWork „klause“, place_works.json.


static func build(root: Node3D, work: PlaceWork, lvl: float, down: float, gate: float, z0: float, z1: float, crest: float, west: float) -> void:
	var jam := _jam(root, lvl, gate, z0)
	var r := clampf((lvl - down) * 0.42, 0.75, 1.15)
	var c := Vector3(0, down + r - 0.12, z1 + 0.32 + r)
	var rig := _wheel(root, c, r, gate)
	var frame := _frame(root, c, r, gate, down, crest, z1, west)
	var body := BuildKit.collider_box(root, Vector3(gate * 2.0 - 0.3, r * 1.7, r * 1.7), c)
	body.name = "WheelBody"
	var faults := _faults(root, rig, c, r, gate)
	var snd := AudioStreamPlayer3D.new()
	snd.name = "WheelCreak"
	snd.stream = SoundBank.get_sound("tree_creak")
	snd.pitch_scale = 1.35
	snd.volume_db = -15.0
	snd.unit_size = 4.0
	snd.max_distance = 34.0
	snd.position = c
	root.add_child(snd)
	rig.creak = snd
	var apply := func() -> void:
		var cfg := work.cfg()
		jam.visible = work.step == 0
		var up := work.is_done()
		rig.visible = up
		frame.visible = up
		(body.get_child(0) as CollisionShape3D).disabled = not up
		for k: String in faults:
			(faults[k] as Node3D).visible = up and work.fault == k
		PowerManager.set_hydro(up and work.fault == "", int(cfg.get("power_cap", 4)), float(cfg.get("generator_saving", 0.7)))
	work.changed.connect(apply)
	apply.call()


## Verkeilte Stämme im Tor (weg, sobald man sie losgeschlagen hat)
static func _jam(root: Node3D, lvl: float, gate: float, z0: float) -> Node3D:
	var n := Node3D.new()
	n.name = "Driftwood"
	root.add_child(n)
	var bark := Look.photo_mat(PlaceKit.mat("logs"), "logs", 0.9, Color(0.66, 0.62, 0.58))
	for s: Array in [[Vector3(-1.5, lvl + 0.02, z0 - 0.5), Vector3(1.1, lvl + 0.42, 0.35), 0.13], [Vector3(1.6, lvl - 0.05, z0 - 0.7), Vector3(-0.6, lvl + 0.36, 0.5), 0.11],
			[Vector3(-0.4, lvl - 0.1, z0 - 1.5), Vector3(0.3, lvl + 0.5, 0.45), 0.1], [Vector3(-1.2, lvl + 0.16, 0.0), Vector3(1.25, lvl + 0.1, -0.2), 0.12],
			[Vector3(0.9, lvl - 0.15, z0 - 1.0), Vector3(0.75, lvl + 0.62, 0.3), 0.08]]:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		HandKit.loft(n, PackedVector3Array([a, a.lerp(b, 0.5) + Vector3(0, 0.04, 0), b]), PackedVector2Array([Vector2(s[2], s[2]), Vector2(s[2], s[2]) * 0.92, Vector2(s[2], s[2]) * 0.8]), bark, 8)
	var twig := PlaceDetail.col(Color(0.2, 0.15, 0.1), 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1998
	for k in 16:
		var p := Vector3(rng.randf_range(-gate, gate), lvl + rng.randf_range(0.0, 0.3), rng.randf_range(z0 - 0.6, 0.3))
		BuildKit.cylinder(n, 0.018, rng.randf_range(0.4, 1.0), p, twig, false, Vector3(rng.randf_range(-70, 70), rng.randf() * 360.0, rng.randf_range(40, 110)), 0.006, 5)
	return n


## Rad: zwei Felgen, acht Speichen je Seite, zwölf Schaufeln, Welle
static func _wheel(root: Node3D, c: Vector3, r: float, gate: float) -> WheelRig:
	var rig := WheelRig.new()
	rig.name = "WaterWheel"
	rig.position = c
	rig.work_id = "klause"
	rig.axis = Vector3.RIGHT
	rig.speed = -1.05        # das Wasser drückt die Seite zur Mauer hinunter
	root.add_child(rig)
	var wood := PlaceKit.mat("wood_old")
	var iron := PlaceKit.mat("rust")
	var hw := gate - 0.32
	for sx: float in [-1.0, 1.0]:
		for ring: float in [r - 0.05, r - 0.3]:
			HandKit.tube(rig, HandKit.arc(Vector3(sx * hw, 0, 0), ring, 0, 360, 28, Vector3.BACK, Vector3.UP), 0.035, wood, 5, Vector3.RIGHT)
		for k in 4:
			BuildKit.box(rig, Vector3(0.06, (r - 0.06) * 2.0, 0.08), Vector3(sx * (hw - 0.04), 0, 0), wood, false, Vector3(k * 45.0, 0, 0))
	for k in 12:
		var a := TAU * k / 12.0
		BuildKit.box(rig, Vector3(hw * 2.0, 0.34, 0.03), Vector3(0, sin(a), cos(a)) * (r - 0.15), wood, false, Vector3(rad_to_deg(-a) + 90.0 + 14.0, 0, 0))
	BuildKit.cylinder(rig, 0.06, gate * 2.0 + 1.0, Vector3.ZERO, iron, false, Vector3(0, 0, 90), -1.0, 10)
	return rig


## Lagerböcke auf den Seitenmauern, Lichtmaschine mit Riemen, Kabel zum Pfeiler
static func _frame(root: Node3D, c: Vector3, r: float, gate: float, down: float, crest: float, z1: float, west: float) -> Node3D:
	var n := Node3D.new()
	n.name = "WheelFrame"
	root.add_child(n)
	var wood := PlaceKit.mat("wood_old")
	var iron := PlaceKit.mat("rust")
	var foot := down + 0.3
	for sx: float in [-1.0, 1.0]:
		var x := sx * (gate + 0.42)
		for dz: float in [-0.45, 0.45]:
			BuildKit.beam_between(n, Vector3(x, foot, c.z + dz), Vector3(x, c.y + 0.05, c.z), 0.11, wood)
		BuildKit.box(n, Vector3(0.16, 0.18, 0.24), Vector3(x, c.y, c.z), iron, false)
	# Lichtmaschine auf einem Brett an der Ostseite, Riemenscheiben, Riemen
	var gx := gate + 0.72
	var gp := Vector3(gx, foot + 0.35, c.z + 0.75)
	BuildKit.box(n, Vector3(0.4, 0.05, 0.6), gp + Vector3(0, -0.17, 0), wood, false)
	for dz: float in [-0.22, 0.22]:
		BuildKit.box(n, Vector3(0.08, 0.32, 0.08), gp + Vector3(0, -0.32, dz), wood, false)
	BuildKit.cylinder(n, 0.13, 0.24, gp, PlaceDetail.col(Color(0.5, 0.51, 0.5), 0.4, 0.7), false, Vector3(0, 0, 90), -1.0, 14)
	BuildKit.cylinder(n, 0.07, 0.05, gp + Vector3(-0.17, 0, 0), iron, false, Vector3(0, 0, 90), -1.0, 12)
	BuildKit.cylinder(n, 0.22, 0.05, Vector3(gp.x - 0.17, c.y, c.z), iron, false, Vector3(0, 0, 90), -1.0, 16)
	var belt := PlaceDetail.col(Color(0.06, 0.06, 0.06), 0.8)
	for s: float in [-1.0, 1.0]:
		var d := (gp + Vector3(-0.17, 0, 0) - Vector3(gp.x - 0.17, c.y, c.z)).normalized()
		var side := Vector3.RIGHT.cross(d) * s
		BuildKit.beam_between(n, Vector3(gp.x - 0.17, c.y, c.z) + side * 0.22, gp + Vector3(-0.17, 0, 0) + side * 0.07, 0.02, belt)
	# Kabel an der Mauer hoch und am Steg entlang nach Westen, dort in ein altes Rohr im Boden
	var black := Color(0.05, 0.05, 0.05)
	var top := Vector3(gate + 0.5, crest + 0.5, z1 + 0.36)
	PlaceDetail.cable(n, gp + Vector3(0.1, 0.12, 0), top, 0.12, 0.014, black)
	PlaceDetail.cable(n, top, Vector3(-gate - 0.5, crest + 0.5, z1 + 0.36), 0.1, 0.014, black)
	var x := -gate - 0.5
	var y := crest + 0.5
	while x > west + 2.4:
		var nx := maxf(x - 1.8, west + 1.2)
		PlaceDetail.cable(n, Vector3(x, y, z1 + 0.36 if y > crest + 0.45 else z1 - 0.05), Vector3(nx, crest + 0.42, z1 - 0.05), 0.07, 0.014, black)
		x = nx
		y = crest + 0.42
	var end := PlaceKit.on_ground(root, west - 0.4, z1 + 0.9)
	PlaceDetail.cable(n, Vector3(x, y, z1 - 0.05), end + Vector3(0, 0.45, 0), 0.1, 0.014, black)
	BuildKit.cylinder(n, 0.05, 0.6, end + Vector3(0, 0.2, 0), iron, false, Vector3.ZERO, -1.0, 10)
	return n


## Woran das Rad hängt – je Art ein Bild, nie ein Wort dazu. „still“ hat keins.
static func _faults(root: Node3D, rig: Node3D, c: Vector3, r: float, gate: float) -> Dictionary:
	var out := {}
	var hw := gate - 0.35
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	# Treibholz zwischen den Schaufeln
	var drift := Node3D.new()
	drift.name = "FaultDrift"
	drift.position = c
	root.add_child(drift)
	for s: Array in [[Vector3(-0.9, -0.5, -r * 1.05), Vector3(0.6, 0.9, 0.1), 0.1], [Vector3(0.9, 0.2, -r * 1.1), Vector3(-0.2, r * 1.15, 0.3), 0.08], [Vector3(-hw, r * 0.7, -r * 0.8), Vector3(hw, r * 0.55, -r * 0.7), 0.09]]:
		HandKit.loft(drift, PackedVector3Array([s[0], (s[0] as Vector3).lerp(s[1], 0.5) + Vector3(0.05, 0.03, 0), s[1]]), PackedVector2Array([Vector2(s[2], s[2]), Vector2(s[2], s[2]) * 0.9, Vector2(s[2], s[2]) * 0.7]),
				Look.photo_mat(PlaceKit.mat("logs"), "logs", 0.9, Color(0.66, 0.62, 0.58)), 7)
	out["drift"] = drift
	# Eis: Klumpen und Zapfen an Felgen und Schaufeln
	var ice := Node3D.new()
	ice.name = "FaultIce"
	ice.position = c
	root.add_child(ice)
	var im := BuildKit.color_mat(Color(0.72, 0.83, 0.9, 0.82), 0.12)
	im.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var rime := BuildKit.color_mat(Color(0.8, 0.87, 0.92), 0.55)
	# Eiskrusten sitzen auf den Schaufeln und drehen mit
	var crust := Node3D.new()
	crust.name = "Crust"
	rig.add_child(crust)
	for k in 12:
		var a := TAU * k / 12.0
		var x := -hw
		while x < hw:
			var w := rng.randf_range(0.12, 0.4)
			if rng.randf() < 0.72:
				BuildKit.sphere(crust, 0.5, Vector3(x + w * 0.5, sin(a) * (r - 0.05), cos(a) * (r - 0.05)), rime, Vector3(w * 1.25, 0.07, rng.randf_range(0.12, 0.3)), 9).rotation_degrees.x = rad_to_deg(-a)
			x += w
	ice.visibility_changed.connect(func() -> void: crust.visible = ice.visible)
	for k in 90:
		var a := rng.randf_range(-0.15, PI + 0.15)
		var l := rng.randf_range(0.1, 0.5) * (1.0 if k % 5 != 0 else 1.6)
		var p := Vector3(rng.randf_range(-hw, hw), sin(a) * r * 0.95 - l * 0.5, cos(a) * r * 0.95)
		BuildKit.cylinder(ice, rng.randf_range(0.012, 0.028), l, p, im, false, Vector3(180, 0, 0), 0.002, 6)
	for k in 11:
		var x := lerpf(-hw, hw, k / 10.0)
		var top := -r * rng.randf_range(0.15, 0.55)
		BuildKit.cylinder(ice, rng.randf_range(0.02, 0.05), top + r, Vector3(x, (top - r) * 0.5, r * 0.86 + rng.randf_range(-0.06, 0.06)), im, false, Vector3.ZERO, rng.randf_range(0.05, 0.09), 7)
	out["ice"] = ice
	# graue Fäden, straff um Rad und Lager gewickelt
	var weave := Node3D.new()
	weave.name = "FaultWeave"
	weave.position = c
	root.add_child(weave)
	var am := PlaceKit.mat("alien")
	for k in 15:
		var x := rng.randf_range(-hw, hw)
		var a := rng.randf() * 360.0
		HandKit.tube(weave, HandKit.arc(Vector3(x, 0, 0), r + 0.03, a, a + rng.randf_range(120, 300), 18, Vector3.BACK, Vector3(rng.randf_range(-0.3, 0.3), 1, 0)), rng.randf_range(0.008, 0.026), am, 5, Vector3.RIGHT)
	for k in 9:
		var a := rng.randf() * TAU
		HandKit.tube(weave, PackedVector3Array([Vector3(rng.randf_range(-hw, hw), sin(a) * r, cos(a) * r), Vector3(signf(rng.randf() - 0.5) * (gate + 0.3), rng.randf_range(-0.3, 0.4), rng.randf_range(-0.5, 0.5))]), 0.009, am, 4)
	out["weave"] = weave
	# ein kleiner roter Strickschal, um eine Schaufel gewickelt (hängt am Rad)
	var scarf := Node3D.new()
	scarf.name = "FaultScarf"
	rig.add_child(scarf)
	var red := BuildKit.tex_mat("fabric", 0.1, Color(0.62, 0.1, 0.09), 1.0)
	var path := PackedVector3Array()
	for k in 25:
		var t := k / 24.0
		path.append(Vector3(0.1 + t * 0.14, r * 0.9 + 0.075 * cos(t * TAU * 1.7), 0.02 + 0.075 * sin(t * TAU * 1.7)))
	HandKit.loft(scarf, path, PackedVector2Array([Vector2(0.05, 0.02)]), red, 8, Vector3.RIGHT)
	for e: Array in [[0.12, 0.46], [0.2, 0.3]]:
		var hang := PackedVector3Array()
		for k in 9:
			var t := k / 8.0
			hang.append(Vector3(e[0] + sin(t * 3.0) * 0.03, r * 0.93 - t * float(e[1]), 0.1 + sin(t * 2.2) * 0.05))
		HandKit.loft(scarf, hang, PackedVector2Array([Vector2(0.052, 0.012)]), red, 8, Vector3.BACK)
		for k in 6:
			var end: Vector3 = hang[8]
			BuildKit.cylinder(scarf, 0.005, 0.06, end + Vector3(-0.045 + k * 0.018, -0.03, 0), red, false, Vector3.ZERO, -1.0, 4)
	out["scarf"] = scarf
	return out


## Rad, das beim Laufen ab und zu knarrt
class WheelRig extends WorkSpinner:
	var creak: AudioStreamPlayer3D
	var _next: float = 2.0

	func _process(delta: float) -> void:
		super(delta)
		if level < 0.5 or creak == null:
			return
		_next -= delta
		if _next <= 0.0:
			_next = randf_range(3.5, 8.0)
			var cam := get_viewport().get_camera_3d()
			if cam and cam.global_position.distance_to(global_position) < 40.0:
				creak.pitch_scale = randf_range(1.2, 1.5)
				creak.play()
