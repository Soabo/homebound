class_name OldWell
## Alter Brunnen hinter der Hütte (Christian 14.12.: „1 bis 9 nochmal mit Liebe“).
## Ziehbrunnen aus unbehauenem Granit in drei versetzten Lagen mit Abdeckplatten, Moos auf der Nordseite.
## Darüber ein Zimmermanns-Dach: zwei Säulen mit Kopfbändern, Haspel mit Kurbel und Seil, Satteldach mit Sparren,
## Schindeln, geschnitzten Windbrettern und eingeschnitzter Jahreszahl. Die Abdeckung ist zugenagelt, mit Kette und
## Vorhängeschloss gesichert, ein Stein liegt obenauf. Aus den Fugen kriechen graue Wurzeln (Wurzelknoten darunter),
## durch die Bretterritzen steigt bei Kälte ein feiner Hauch. Trittsteine zur Hütte, Granittrog mit Eis, Bank, Laub.
## Knotennamen für die Geschichte bleiben: Boards, Winch, WellCollider, WellShaft, Notiz brunnen_hinweis.

const R_IN := 0.62      ## Schacht innen
const R_OUT := 0.92     ## Mauer außen
const WALL_H := 0.82    ## Mauerhöhe über dem Gelände


static func build(root: Node3D) -> void:
	var y := PlaceKit.ground(root, 0, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1887
	_wall(root, y, rng)
	var body := BuildKit.collider_box(root, Vector3(R_OUT * 2.0, WALL_H + 0.05, R_OUT * 2.0), Vector3(0, y + WALL_H * 0.5, 0))
	body.name = "WellCollider"
	_cover(root, y, rng)
	_winch_open(root, y)
	_roof(root, y)
	var shaft := WellShaft.new()
	shaft.name = "WellShaft"
	shaft.position = Vector3(0, y, 0)
	shaft.boards = root.get_node("Boards")
	shaft.winch = root.get_node("Winch")
	root.add_child(shaft)
	PlaceKit.note(root, "brunnen_hinweis", Vector3(0.0, y + 0.55, R_OUT + 0.06), true)
	_surroundings(root, y, rng)
	_roots(root, y, rng)
	_breath(root, y)


## Mauer: drei Lagen unregelmäßiger Granitblöcke, jede Lage um einen halben Stein versetzt, dazwischen dunkle Fugen.
static func _wall(root: Node3D, y: float, rng: RandomNumberGenerator) -> void:
	var stone := PlaceKit.mat("stone")
	var stone_dark := PlaceKit.mat("stone_dark")
	var mortar := PlaceDetail.col(Color(0.36, 0.35, 0.32), 1.0)
	# Fugenkern (schließt die Lücken zwischen den Blöcken)
	BuildKit.lathe(root, PackedVector2Array([Vector2(R_IN + 0.02, -0.1), Vector2(R_OUT - 0.05, -0.1), Vector2(R_OUT - 0.05, WALL_H - 0.08),
			Vector2(R_IN + 0.02, WALL_H - 0.08)]), Vector3(0, y, 0), mortar, 20)
	var rows := 3
	var row_h := (WALL_H - 0.1) / rows
	for row in rows:
		var n := 11 - row
		var off := (0.5 if row % 2 == 1 else 0.0) + rng.randf_range(-0.1, 0.1)
		for i in n:
			var a := TAU * (i + off) / n
			var arc_len := TAU * (R_IN + R_OUT) * 0.5 / n
			var sz := Vector3(arc_len * rng.randf_range(0.97, 1.06), row_h * rng.randf_range(0.86, 0.98), (R_OUT - R_IN) * rng.randf_range(0.85, 1.05))
			var r := (R_IN + R_OUT) * 0.5 + rng.randf_range(-0.02, 0.03)
			var p := Vector3(cos(a) * r, y + row * row_h + row_h * 0.5 - 0.04, sin(a) * r)
			var m := stone if rng.randf() < 0.7 else stone_dark
			BuildKit.box(root, sz, p, m, false, Vector3(rng.randf_range(-3, 3), -rad_to_deg(a) + 90.0 + rng.randf_range(-4, 4), rng.randf_range(-2, 2)))
	# Abdeckplatten: keilförmige Granitplatten, leicht überstehend
	var cap_y := y + WALL_H - 0.04
	for i in 9:
		var a0 := TAU * i / 9.0 + 0.04
		var a1 := TAU * (i + 1) / 9.0 - 0.04
		var pts := PackedVector2Array()
		for k in 5:
			var a := lerpf(a0, a1, k / 4.0)
			pts.append(Vector2(cos(a), sin(a)) * (R_IN - 0.02))
		for k in 5:
			var a := lerpf(a1, a0, k / 4.0)
			pts.append(Vector2(cos(a), sin(a)) * (R_OUT + 0.07))
		var slab := HandKit.extrude(root, pts, 0.045, stone)
		slab.rotation_degrees = Vector3(90, 0, 0)
		slab.position = Vector3(0, cap_y + rng.randf_range(-0.008, 0.012), 0)
		# eine Platte ist gesprungen und abgesackt
		if i == 6:
			slab.rotation_degrees = Vector3(90 + 3.5, 0, 2.0)
			slab.position.y -= 0.03
	# Moos auf der Nordseite (-z): flache, weiche Polster an der Mauer
	var moss := PlaceDetail.col(Color(0.13, 0.18, 0.08), 1.0)
	for k in 14:
		var a := rng.randf_range(PI * 1.15, PI * 1.85)
		var h := rng.randf_range(0.04, WALL_H * 0.6)
		var p := Vector3(cos(a) * (R_OUT - 0.01), y + h, sin(a) * (R_OUT - 0.01))
		var blob := BuildKit.sphere(root, rng.randf_range(0.07, 0.14), p, moss, Vector3(1.0, 0.55, 0.22), 7)
		blob.rotation.y = -a + PI * 0.5
	for k in 6:
		var a := rng.randf_range(PI * 1.2, PI * 1.8)
		BuildKit.box(root, Vector3(0.22, 0.015, 0.16), Vector3(cos(a) * (R_OUT - 0.1), cap_y + 0.05, sin(a) * (R_OUT - 0.1)), moss, false,
				Vector3(0, -rad_to_deg(a), 0))


## Zugenagelte Abdeckung: Bretter, zwei Querleisten, Kette mit Vorhängeschloss, Stein obenauf (Knoten „Boards“).
static func _cover(root: Node3D, y: float, rng: RandomNumberGenerator) -> void:
	var boards := Node3D.new()
	boards.name = "Boards"
	root.add_child(boards)
	var wood := PlaceKit.mat("wood_old")
	var top := y + WALL_H + 0.02
	for k in 6:
		var z := -0.62 + k * 0.248
		var len := 2.0 * sqrt(maxf(0.0, pow(R_OUT + 0.02, 2.0) - z * z)) + 0.06
		BuildKit.box(boards, Vector3(len, 0.04, 0.23), Vector3(rng.randf_range(-0.03, 0.03), top + (0.004 if k % 2 == 0 else 0.0), z), wood, false,
				Vector3(0, rng.randf_range(-2.5, 2.5), 0))
	for sx: float in [-0.45, 0.45]:
		BuildKit.box(boards, Vector3(0.1, 0.035, 1.6), Vector3(sx, top + 0.04, 0), wood, false, Vector3(0, sx * 4.0, 0))
	# Nagelköpfe
	var nail := PlaceDetail.col(Color(0.2, 0.17, 0.15), 0.5, 0.8)
	for sx: float in [-0.45, 0.45]:
		for k in 6:
			BuildKit.cylinder(boards, 0.008, 0.006, Vector3(sx, top + 0.06, -0.62 + k * 0.248), nail, false, Vector3.ZERO, -1.0, 6)
	# Kette über die Bretter, an einer Öse in der Mauer, Vorhängeschloss
	var iron := PlaceDetail.col(Color(0.22, 0.15, 0.1), 0.6, 0.75)
	var pts := PackedVector3Array()
	for k in 11:
		var t := k / 10.0
		var x := lerpf(-R_OUT - 0.04, R_OUT + 0.04, t)
		var h := top + 0.07 * sin(t * PI) + 0.03
		if absf(x) > R_OUT - 0.05:
			h = lerpf(top + 0.03, y + WALL_H - 0.25, (absf(x) - (R_OUT - 0.05)) / 0.09)
		pts.append(Vector3(x, h, 0.18))
	# Glieder: abwechselnd quer und längs stehende Ringe entlang der Linie
	var curve := Curve3D.new()
	for q in pts:
		curve.add_point(q)
	var total := curve.get_baked_length()
	var n := int(total / 0.045)
	for k in n:
		var t := k * total / n
		var c := curve.sample_baked(t)
		var c2 := curve.sample_baked(minf(t + 0.02, total))
		var fwd := (c2 - c).normalized()
		var side := Vector3.UP if k % 2 == 0 else fwd.cross(Vector3.UP).normalized()
		HandKit.tube(boards, HandKit.arc(c, 0.022, 0, 360, 8, fwd, side, 0.013), 0.0045, iron, 4)
	var lock := Node3D.new()
	lock.position = Vector3(R_OUT + 0.06, y + WALL_H - 0.32, 0.18)
	boards.add_child(lock)
	BuildKit.box(lock, Vector3(0.03, 0.07, 0.06), Vector3.ZERO, PlaceDetail.col(Color(0.45, 0.35, 0.15), 0.5, 0.8), false)
	HandKit.tube(lock, HandKit.arc(Vector3(0, 0.035, 0), 0.022, 0, 180, 6, Vector3.BACK, Vector3.UP), 0.005, iron, 5)
	BuildKit.box(root, Vector3(0.03, 0.04, 0.03), Vector3(R_OUT + 0.02, y + WALL_H - 0.25, 0.18), iron, false)
	# Granitbrocken als Beschwerung
	BuildKit.sphere(boards, 0.16, Vector3(-0.3, top + 0.1, -0.25), PlaceKit.mat("stone"), Vector3(1.3, 0.7, 1.0), 8)


## Geöffneter Zustand (Story Phase 5): dunkles Loch, Seilwinde der Firma, Seil hinab (Knoten „Winch“).
static func _winch_open(root: Node3D, y: float) -> void:
	var winch := Node3D.new()
	winch.name = "Winch"
	root.add_child(winch)
	BuildKit.cylinder(winch, R_IN, 0.04, Vector3(0, y + WALL_H - 0.02, 0), PlaceKit.mat("dark"), false, Vector3.ZERO, -1.0, 18)
	BuildKit.box(winch, Vector3(0.5, 0.35, 0.35), Vector3(0.0, y + WALL_H + 0.2, -0.72), PlaceKit.mat("metal"), false)
	BuildKit.cylinder(winch, 0.12, 0.5, Vector3(0.0, y + WALL_H + 0.45, -0.72), PlaceKit.mat("rust"), false, Vector3(0, 0, 90), -1.0, 10)
	BuildKit.cylinder(winch, 0.015, 1.1, Vector3(0.0, y + WALL_H + 0.55, 0.0), PlaceKit.mat("fabric"), false, Vector3.ZERO, -1.0, 6)
	PlaceDetail.sign(winch, "ReZort · Seilwinde\nmax. 180 kg", Vector3(0, y + WALL_H + 0.25, -0.54), Vector2(0.3, 0.12), 0.0,
			Color(0.95, 0.75, 0.1), Color(0.1, 0.1, 0.1), 14)


## Zimmermanns-Dach: Säulen auf Steinsockeln, Kopfbänder, Haspel mit Kurbel, Satteldach mit Sparren und Schindeln.
static func _roof(root: Node3D, y: float) -> void:
	var timber := Look.photo_mat(PlaceKit.mat("wood_old"), "logs", 1.2, Color(0.72, 0.66, 0.6))
	var wood := PlaceKit.mat("wood_old")
	var stone := PlaceKit.mat("stone")
	var iron := PlaceDetail.col(Color(0.18, 0.13, 0.1), 0.55, 0.75)
	var post_x := R_OUT + 0.12
	var top := y + 2.15
	for sx: float in [-1.0, 1.0]:
		var gy := PlaceKit.ground(root, sx * post_x, 0.0)
		BuildKit.box(root, Vector3(0.24, 0.22, 0.24), Vector3(sx * post_x, gy + 0.08, 0), stone, false)
		BuildKit.box(root, Vector3(0.13, top - gy - 0.18, 0.13), Vector3(sx * post_x, (top + gy + 0.18) * 0.5, 0), timber, true)
		# Kopfbänder zum Rähm
		for sz: float in [-1.0, 1.0]:
			BuildKit.beam_between(root, Vector3(sx * post_x, top - 0.55, 0), Vector3(sx * post_x, top - 0.06, sz * 0.5), 0.07, timber)
	# Rähm (längs), auf dem die Sparren liegen
	BuildKit.box(root, Vector3(post_x * 2.0 + 0.4, 0.12, 0.12), Vector3(0, top, 0), timber, false)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(root, Vector3(0.12, 0.12, 1.5), Vector3(sx * post_x, top, 0), timber, false)
	# Haspel: Rundholz zwischen den Säulen, Seil aufgewickelt, Eisenkurbel rechts
	var hy := y + 1.55
	BuildKit.cylinder(root, 0.09, post_x * 2.0 - 0.1, Vector3(0, hy, 0), Look.photo_mat(PlaceKit.mat("logs"), "logs", 0.8, Color(0.8, 0.72, 0.62)),
			false, Vector3(0, 0, 90), -1.0, 12)
	var rope := PlaceDetail.col(Color(0.4, 0.34, 0.24), 1.0)
	for k in 9:
		BuildKit.cylinder(root, 0.1 + (k % 2) * 0.006, 0.026, Vector3(-0.25 + k * 0.03, hy, 0), rope, false, Vector3(0, 0, 90), -1.0, 12)
	BuildKit.cylinder(root, 0.012, 0.42, Vector3(0.0, hy - 0.3, 0.09), rope, false, Vector3.ZERO, -1.0, 6)
	PlaceDetail.bucket(root, Vector3(0.0, hy - 0.72, 0.09), "wood_old")
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(root, Vector3(0.05, 0.14, 0.14), Vector3(sx * (post_x - 0.09), hy, 0), iron, false)
	var crank := Node3D.new()
	crank.position = Vector3(post_x + 0.1, hy, 0)
	root.add_child(crank)
	BuildKit.cylinder(crank, 0.02, 0.14, Vector3(0.0, 0, 0), iron, false, Vector3(0, 0, 90), -1.0, 6)
	BuildKit.box(crank, Vector3(0.025, 0.32, 0.035), Vector3(0.07, -0.14, 0), iron, false, Vector3(0, 0, 0))
	BuildKit.cylinder(crank, 0.022, 0.14, Vector3(0.14, -0.29, 0), wood, false, Vector3(0, 0, 90), -1.0, 8)
	# Satteldach: First längs x, Dachflächen nach ±z
	var ridge := top + 0.75
	var half := 0.95
	var pitch := rad_to_deg(atan2(ridge - top, half))
	var len := Vector2(half, ridge - top).length() + 0.22
	var shingles := PlaceKit.mat("shingles")
	for sz: float in [-1.0, 1.0]:
		var c := Vector3(0, (ridge + top) * 0.5 + 0.06, sz * half * 0.5)
		# Sparren
		for k in 4:
			var x := lerpf(-post_x - 0.15, post_x + 0.15, k / 3.0)
			BuildKit.box(root, Vector3(0.07, 0.1, len), Vector3(x, c.y - 0.05, c.z + sz * 0.05), timber, false, Vector3(sz * pitch, 0, 0))
		# Lattung + Schindeln
		BuildKit.box(root, Vector3(post_x * 2.0 + 0.6, 0.05, len + 0.05), c + Vector3(0, 0.03, sz * 0.06), shingles, true, Vector3(sz * pitch, 0, 0))
		# Windbretter mit ausgesägtem Ende an beiden Giebeln
		for sx: float in [-1.0, 1.0]:
			BuildKit.box(root, Vector3(0.03, 0.18, len + 0.1), Vector3(sx * (post_x + 0.31), c.y - 0.02, c.z + sz * 0.06), wood, false, Vector3(sz * pitch, 0, 0))
			BuildKit.sphere(root, 0.05, Vector3(sx * (post_x + 0.31), top - 0.12, sz * (half + 0.2)), wood, Vector3(0.6, 1.0, 1.0), 6)
	BuildKit.box(root, Vector3(post_x * 2.0 + 0.66, 0.06, 0.24), Vector3(0, ridge + 0.1, 0), wood, false)
	# Giebelbrett mit eingeschnitzter Jahreszahl (zur Hütte hin, −x Seite)
	var gable := Node3D.new()
	gable.position = Vector3(-post_x - 0.31, top + 0.25, 0)
	gable.rotation_degrees.y = -90.0
	root.add_child(gable)
	BuildKit.box(gable, Vector3(0.9, 0.3, 0.03), Vector3.ZERO, wood, false)
	var lbl := Label3D.new()
	lbl.text = "✝ 18 · 87 ✝"
	lbl.font_size = 40
	lbl.pixel_size = 0.004
	lbl.modulate = Color(0.15, 0.1, 0.07)
	lbl.outline_size = 0
	lbl.position = Vector3(0, 0, 0.018)
	lbl.shaded = true
	gable.add_child(lbl)
	var lbl2 := lbl.duplicate() as Label3D
	lbl2.text = "J. H.  –  G. W."
	lbl2.font_size = 22
	lbl2.position = Vector3(0, -0.09, 0.018)
	gable.add_child(lbl2)


## Rund um den Brunnen: Pflasterring, Trittsteine zur Hütte, Granittrog mit Eis, Bank, Eimer, Seil, Laub, Unkraut.
static func _surroundings(root: Node3D, y: float, rng: RandomNumberGenerator) -> void:
	var stone := PlaceKit.mat("stone")
	var wood := PlaceKit.mat("wood_old")
	# Pflasterring aus flachen Granitplatten, zwei Reihen
	for ring in 2:
		var n := 16 + ring * 6
		var r := R_OUT + 0.28 + ring * 0.42
		for i in n:
			if ring == 1 and rng.randf() < 0.25:
				continue   # Lücken – das Pflaster ist alt, Gras wächst dazwischen
			var a := TAU * (i + rng.randf_range(-0.15, 0.15)) / n + ring * 0.13
			var p := PlaceKit.on_ground(root, cos(a) * r, sin(a) * r, 0.015)
			BuildKit.box(root, Vector3(TAU * r / n * 0.82, 0.06, 0.32), p, stone, false, Vector3(rng.randf_range(-3, 3), -rad_to_deg(a) + 90.0, rng.randf_range(-2, 2)))
	# Trittsteine Richtung Hütte (die Hütte liegt von hier aus im Südwesten)
	var to_house := Vector2(-13.5, 13.0).normalized()
	for k in 7:
		var d := 2.3 + k * 0.85
		var side := Vector2(-to_house.y, to_house.x) * (0.12 if k % 2 == 0 else -0.12)
		var q := to_house * d + side
		BuildKit.box(root, Vector3(0.5 + rng.randf_range(-0.08, 0.1), 0.07, 0.4), PlaceKit.on_ground(root, q.x, q.y, 0.02), stone, false,
				Vector3(rng.randf_range(-3, 3), rng.randf() * 180.0, 0))
	# Granittrog mit gefrorenem Wasser, Eiszapfen am Rand
	var tp := PlaceKit.on_ground(root, 2.0, 1.0)
	var trough := Node3D.new()
	trough.position = tp
	trough.rotation_degrees.y = 20.0
	root.add_child(trough)
	BuildKit.box(trough, Vector3(1.2, 0.12, 0.55), Vector3(0, 0.06, 0), stone, true)
	for sz: float in [-1.0, 1.0]:
		BuildKit.box(trough, Vector3(1.2, 0.42, 0.1), Vector3(0, 0.27, sz * 0.225), stone, true)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(trough, Vector3(0.1, 0.42, 0.35), Vector3(sx * 0.55, 0.27, 0), stone, true)
	var ice := PlaceDetail.col(Color(0.55, 0.65, 0.7), 0.08, 0.0)
	BuildKit.box(trough, Vector3(1.0, 0.02, 0.35), Vector3(0, 0.38, 0), ice, false)
	BuildKit.box(trough, Vector3(0.18, 0.012, 0.1), Vector3(0.2, 0.392, 0.05), PlaceDetail.col(Color(0.36, 0.26, 0.14), 1.0), false, Vector3(0, 30, 0))
	for k in 5:
		BuildKit.cylinder(trough, 0.012, rng.randf_range(0.06, 0.16), Vector3(-0.45 + k * 0.22, 0.38, 0.29), ice, false, Vector3(180, 0, 0), 0.001, 5)
	# alte Holzbank an der Nordseite, eine Latte gebrochen
	var bench := Node3D.new()
	bench.position = PlaceKit.on_ground(root, -0.4, -2.3)
	root.add_child(bench)
	for sx: float in [-0.6, 0.6]:
		BuildKit.box(bench, Vector3(0.28, 0.42, 0.3), Vector3(sx, 0.21, 0), stone, true)
	BuildKit.box(bench, Vector3(1.7, 0.06, 0.32), Vector3(0, 0.45, 0), wood, true)
	BuildKit.box(bench, Vector3(0.7, 0.04, 0.1), Vector3(0.6, 0.3, 0.28), wood, false, Vector3(0, 20, 35))
	# zweiter Eimer umgekippt, Seilrolle, Laub, Unkraut zwischen den Platten
	PlaceDetail.bucket(root, PlaceKit.on_ground(root, 2.7, -0.4), "metal", true)
	for k in 3:
		HandKit.tube(root, HandKit.arc(PlaceKit.on_ground(root, 1.3, -1.7, 0.03 + k * 0.03), 0.22 - k * 0.03, 0, 360, 14, Vector3.RIGHT, Vector3.FORWARD), 0.015,
				PlaceKit.mat("sackcloth"), 5)
	PlaceDetail.litter(root, Vector3.ZERO, 3.2, 61, 36, ["leaf", "leaf", "twig", "stone"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z) + 0.02)
	for k in 10:
		var a := TAU * k / 10.0 + 0.2
		PlaceDetail.weeds(root, PlaceKit.on_ground(root, cos(a) * (R_OUT + 0.15), sin(a) * (R_OUT + 0.15)), 610 + k, 6, 0.12)


## Graue Wurzeln kriechen aus den Fugen und ins Gras – fühlen sich an, als wären sie warm (der Knoten darunter).
static func _roots(root: Node3D, y: float, rng: RandomNumberGenerator) -> void:
	var mat := PlaceDetail.col(Color(0.24, 0.23, 0.25), 0.55, 0.05)
	for k in 7:
		var a := rng.randf() * TAU
		var dir := Vector2(cos(a), sin(a))
		var pts := PackedVector3Array()
		var start := dir * (R_OUT - 0.02)
		pts.append(Vector3(start.x, y + rng.randf_range(0.08, 0.35), start.y))
		var p := start
		var len := rng.randf_range(0.9, 2.3)
		var steps := 6
		for s in steps:
			var t := float(s + 1) / steps
			dir = dir.rotated(rng.randf_range(-0.45, 0.45))
			p += dir * len / steps
			pts.append(PlaceKit.on_ground(root, p.x, p.y, lerpf(0.03, -0.05, t)))
		var radii := PackedVector2Array()
		for s in pts.size():
			var r := lerpf(0.035, 0.008, float(s) / (pts.size() - 1))
			radii.append(Vector2(r, r * 0.8))
		HandKit.loft(root, pts, radii, mat, 6)
		# feine Seitenwurzel
		if k % 2 == 0:
			var mid := pts[3]
			var side := Vector3(-dir.y, 0, dir.x) * rng.randf_range(0.3, 0.5)
			HandKit.tube(root, PackedVector3Array([mid, mid + side * 0.5 + Vector3(0, 0.02, 0), PlaceKit.on_ground(root, mid.x + side.x, mid.z + side.z, -0.03)]),
					0.008, mat, 5)


## Bei Kälte steigt ein feiner Hauch durch die Bretterritzen – als atme etwas da unten.
static func _breath(root: Node3D, y: float) -> void:
	var p := ParticlesKit.smoke()
	p.name = "WellBreath"
	p.amount = 7
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.5, 0.02, 0.5)
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.18
	p.gravity = Vector3(0.02, 0.03, 0.0)
	p.scale_amount_min = 0.35
	p.scale_amount_max = 0.6
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.85, 0.88, 0.92, 0.0))
	ramp.add_point(0.3, Color(0.85, 0.88, 0.92, 0.14))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.85, 0.88, 0.92, 0.0))
	p.color_ramp = ramp
	p.position = Vector3(0, y + WALL_H + 0.06, 0)
	root.add_child(p)
