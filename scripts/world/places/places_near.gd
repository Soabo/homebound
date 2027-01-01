class_name PlacesNear
extends RefCounted
## Orte in der Nähe der Hütte (hin und zurück vor der Nacht): alter Brunnen, Waldkapelle,
## Hochstand-Friedhof, Imkerei Brandl.



static func build(id: String, root: Node3D) -> bool:
	match id:
		"brunnen": OldWell.build(root)
		"kapelle": _kapelle(root)
		"friedhof": _friedhof(root)
		"imkerei": _imkerei(root)
		_: return false
	return true


## Waldkapelle St. Gunther (27.11. neu, so detailliert wie die Hütte): weiß gekalkte Kapelle mit Granitsockel und
## Eckquadern, steilem Schindeldach, Dachreiter mit Glocke und Zwiebelhaube, Vordach über der Rundbogentür.
## Innen: Granitboden, Bretterdecke, Kirchenbänke mit Kniebänken, Altar mit Antependium und Altarbild, Kerzen,
## Opferlichter, Kreuzweg, Votivtafeln, Liedtafel, Weihwasserbecken, Glockenseil, Spinnweben, Laub.
## Auf den Bänken liegen Steine – jeden Tag einer mehr. Knotennamen (Chapel, Candles, Matches, Stones) bleiben.
static func _kapelle(root: Node3D) -> void:
	root.rotation_degrees.y = 40.0
	const HX := 2.3
	const HZ := 3.6
	const T := 0.45
	const WALL_H := 3.2
	const FLOOR := 0.15
	const PITCH := 50.0
	var g0 := PlaceKit.ground(root, 0, 0)
	var h := Node3D.new()
	h.name = "Chapel"
	h.position = Vector3(0, g0, 0)
	root.add_child(h)
	var plaster := PlaceKit.mat("plaster")
	var granite := PlaceKit.mat("stone")
	# Sockel bis in den Hang, Granitband außen, Boden aus Granitplatten
	BuildKit.box(h, Vector3(HX * 2.0 + 0.1, 1.4, HZ * 2.0 + 0.1), Vector3(0, -0.6, 0), PlaceKit.mat("stone_dark"), true)
	BuildKit.box(h, Vector3(HX * 2.0 - T * 2.0 + 0.02, FLOOR, HZ * 2.0 - T * 2.0 + 0.02), Vector3(0, FLOOR * 0.5, 0), PlaceKit.mat("paving"), true)
	# Wände (wall-lokal: +z = außen)
	var front := BuildKit.wall(h, Vector2(-HX, HZ - T * 0.5), Vector2(HX, HZ - T * 0.5), 0.0, WALL_H, T, plaster, [Vector4(HX, 1.3, 0.0, 2.5)], "Front")
	var back := BuildKit.wall(h, Vector2(HX, -HZ + T * 0.5), Vector2(-HX, -HZ + T * 0.5), 0.0, WALL_H, T, plaster, [], "Back")
	var win_open := [Vector4(1.775, 0.7, 1.3, 2.8), Vector4(4.375, 0.7, 1.3, 2.8)]
	var left := BuildKit.wall(h, Vector2(-HX + T * 0.5, -HZ + T), Vector2(-HX + T * 0.5, HZ - T), 0.0, WALL_H, T, plaster, win_open, "Left")
	var right := BuildKit.wall(h, Vector2(HX - T * 0.5, HZ - T), Vector2(HX - T * 0.5, -HZ + T), 0.0, WALL_H, T, plaster, [Vector4(2.825, 0.7, 1.3, 2.8), Vector4(5.425, 0.7, 1.3, 2.8)], "Right")
	# Rundbogen über Tür und Fenstern, Bleiglasfenster mit Gitter
	PlaceDetail.arch_fill(front, Vector3(HX, 1.85, 0), 1.3, T, plaster)
	var amber := Color(0.75, 0.6, 0.3, 0.55)
	for w: Node3D in [left, right]:
		var ats: Array = [1.775, 4.375] if w == left else [2.825, 5.425]
		for at: float in ats:
			PlaceDetail.arch_fill(w, Vector3(at, 2.45, 0), 0.7, T, plaster)
			PlaceDetail.window(w, Vector3(at, 1.3, 0.04), 0.0, 0.7, 1.5, T, "arch", amber, "furn", 1, true)
	# Granit: Sockelband, Eckquader, Türgewände
	for side in 4:
		var along := HX * 2.0 if side % 2 == 0 else HZ * 2.0
		var nrm := [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)][side] as Vector3
		var off := HZ if side % 2 == 0 else HX
		var size := Vector3(along + 0.1, 0.42, 0.06) if side % 2 == 0 else Vector3(0.06, 0.42, along + 0.1)
		BuildKit.box(h, size, nrm * (off + 0.02) + Vector3(0, 0.21, 0), granite, false)
	for cx: float in [-1.0, 1.0]:
		for cz: float in [-1.0, 1.0]:
			for k in 6:
				var y := 0.6 + k * 0.42
				var long_x := k % 2 == 0
				BuildKit.box(h, Vector3(0.55 if long_x else 0.3, 0.38, 0.04), Vector3(cx * (HX - (0.275 if long_x else 0.15)), y, cz * (HZ + 0.02)), granite, false)
				BuildKit.box(h, Vector3(0.04, 0.38, 0.3 if long_x else 0.55), Vector3(cx * (HX + 0.02), y, cz * (HZ - (0.15 if long_x else 0.275))), granite, false)
	# Türgewände aus Granit mit Bogen, Tür (zweiflügelig, rechter Flügel halb offen)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(h, Vector3(0.16, 1.85, 0.12), Vector3(sx * 0.73, 0.925, HZ + 0.03), granite, false)
	HandKit.tube(h, HandKit.arc(Vector3(0, 1.85, HZ + 0.03), 0.73, 0, 180, 16), 0.08, granite, 6, Vector3(0, 0, 1))
	BuildKit.box(h, Vector3(0.16, 0.2, 0.14), Vector3(0, 2.6, HZ + 0.04), granite, false)   # Schlussstein
	PlaceDetail.door(h, Vector3(0, FLOOR, HZ - T * 0.5), 0.0, 1.3, 2.5, "arch", 55.0, true, "wood_old")
	# Schwelle: zwischen Dielenboden und Stufe klaffte in der Wanddicke eine 5 cm tiefe Rinne (22.12.)
	BuildKit.box(h, Vector3(1.3, 0.12, T + 0.06), Vector3(0, FLOOR - 0.06, HZ - T * 0.5), granite, true)
	# Stufen vor der Tür
	for k in 2:
		BuildKit.box(h, Vector3(1.8 - k * 0.2, 0.15, 0.4), Vector3(0, FLOOR - 0.075 - k * 0.15, HZ + 0.25 + k * 0.35), granite, true)
	# Giebel, Gesims
	var rise := HX * tan(deg_to_rad(PITCH))
	for sz: float in [-1.0, 1.0]:
		BuildKit.gable(h, HX * 2.0, rise, T, Vector3(0, WALL_H, sz * (HZ - T * 0.5)), 0.0, plaster)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(h, Vector3(0.12, 0.1, HZ * 2.0 + 0.1), Vector3(sx * (HX + 0.04), WALL_H - 0.05, 0), PlaceKit.mat("wood_old"), false)
	# Rundfenster im Frontgiebel (Okulus)
	var gm := BuildKit.glass_mat().duplicate() as StandardMaterial3D
	gm.albedo_color = Color(0.4, 0.5, 0.6, 0.6)
	BuildKit.cylinder(h, 0.3, 0.02, Vector3(0, WALL_H + 1.1, HZ + 0.01), gm, false, Vector3(90, 0, 0), -1.0, 18)
	HandKit.tube(h, HandKit.arc(Vector3(0, WALL_H + 1.1, HZ + 0.02), 0.32, 0, 360, 20), 0.035, granite, 6, Vector3(0, 0, 1))
	# Dach: zwei Schindelflächen mit Überstand, Stirnbretter, Firstbrett
	var eave := 0.5
	var run := HX + eave
	var slope_len := run / cos(deg_to_rad(PITCH)) + 0.12
	var ridge_y := WALL_H + rise
	for sx: float in [-1.0, 1.0]:
		var cx2 := sx * run * 0.5
		var cy2 := ridge_y - run * tan(deg_to_rad(PITCH)) * 0.5 + 0.09
		BuildKit.box(h, Vector3(slope_len, 0.12, HZ * 2.0 + 0.7), Vector3(cx2, cy2, 0), PlaceKit.mat("shingles"), true, Vector3(0, 0, -sx * PITCH))
		# Ortgang-Bretter an den Giebelseiten
		for sz: float in [-1.0, 1.0]:
			BuildKit.box(h, Vector3(slope_len, 0.22, 0.04), Vector3(cx2, cy2 - 0.08, sz * (HZ + 0.36)), PlaceKit.mat("wood_old"), false, Vector3(0, 0, -sx * PITCH))
		# Traufbrett und Rinne
		var ex := sx * (run - 0.02)
		var ey := ridge_y - run * tan(deg_to_rad(PITCH)) + 0.02
		BuildKit.box(h, Vector3(0.04, 0.2, HZ * 2.0 + 0.7), Vector3(ex, ey, 0), PlaceKit.mat("wood_old"), false)
		PlaceDetail.gutter(h, Vector3(ex + sx * 0.06, ey - 0.06, -HZ - 0.3), Vector3(ex + sx * 0.06, ey - 0.06, HZ + 0.25), FLOOR - 0.15, "rust",
				Vector3(-sx * (eave + 0.02), 0, -0.45))
	BuildKit.box(h, Vector3(0.26, 0.06, HZ * 2.0 + 0.72), Vector3(0, ridge_y + 0.17, 0), PlaceKit.mat("wood_old"), false)
	_kapelle_turret(h, Vector3(0, ridge_y, HZ - 1.0))
	# Vordach über der Tür auf zwei Kopfbändern
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(h, Vector3(0.9, 0.05, 1.4), Vector3(sx * 0.45, 3.0, HZ + 0.5), PlaceKit.mat("shingles"), false, Vector3(0, 0, -sx * 30.0))
		BuildKit.beam_between(h, Vector3(sx * 0.85, 2.2, HZ + 0.02), Vector3(sx * 0.85, 2.72, HZ + 1.05), 0.08, PlaceKit.mat("wood_old"))
	# Innen: Bretterdecke mit Unterzügen
	var ceil_y := WALL_H - 0.08
	BuildKit.box(h, Vector3(HX * 2.0 - T * 2.0, 0.04, HZ * 2.0 - T * 2.0), Vector3(0, ceil_y, 0), PlaceKit.mat("wood_h"), false)
	for k in 4:
		BuildKit.box(h, Vector3(HX * 2.0 - T * 2.0, 0.14, 0.14), Vector3(0, ceil_y - 0.09, -2.4 + k * 1.6), PlaceKit.mat("wood_old"), false)
	_kapelle_inside(h, FLOOR, HX - T, HZ - T, ceil_y)
	PlaceBenefits.chapel(h, FLOOR, ceil_y, HZ - T, ridge_y, PITCH)   # Loch im Dach, Altarkerzen (Christian 23.12.)
	# Außen: Bank, Feldkreuz, Weg aus Granitplatten, Laub, Unkraut am Sockel
	var bench := Node3D.new()
	bench.name = "OutsideBench"
	bench.position = Vector3(HX + 0.45, FLOOR - 0.15, 1.2)
	bench.rotation_degrees.y = -90.0   # Lehne zur Wand (saß mit dem Gesicht zur Mauer)
	h.add_child(bench)
	PlaceDetail.pew(bench, Vector3.ZERO, 1.4, "wood_old", false)
	_kapelle_cross(root, Vector3(3.6, 0, 5.8))
	_kapelle_grounds(root)
	for k in 7:
		var p := Vector3(0.0 + sin(k * 1.3) * 0.15, 0, HZ + 1.2 + k * 0.75)
		p.y = PlaceKit.ground(root, p.x, p.z) + 0.03
		BuildKit.box(root, Vector3(randf_range(0.6, 0.8), 0.06, randf_range(0.45, 0.6)), p, PlaceKit.mat("stone"), false, Vector3(0, randf_range(-15, 15), 0))
	PlaceDetail.litter(root, Vector3(0, 0, HZ + 2.0), 3.5, 401, 40, ["leaf", "leaf", "twig"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z))
	for k in 10:
		var a := k * 0.7
		PlaceDetail.weeds(h, Vector3(cos(a) * (HX + 0.15) if k % 2 == 0 else (HX + 0.1) * (1.0 if k % 4 == 1 else -1.0), FLOOR - 0.15, sin(a) * HZ), 900 + k, 6, 0.3)


## Dachreiter: Holztürmchen mit Schallöffnungen, Glocke, Zwiebelhaube aus Blech, Kreuz.
static func _kapelle_turret(h: Node3D, at: Vector3) -> void:
	var t := Node3D.new()
	t.name = "Turret"
	t.position = at
	h.add_child(t)
	var wood := PlaceKit.mat("wood_old")
	BuildKit.box(t, Vector3(0.9, 0.9, 0.9), Vector3(0, -0.15, 0), PlaceKit.mat("plaster"), false)
	# Glockenstube: vier Eckpfosten, Schallläden, Glocke
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			BuildKit.box(t, Vector3(0.1, 0.9, 0.1), Vector3(sx * 0.4, 0.75, sz * 0.4), wood, false)
	for side in 4:
		var rot := side * 90.0
		var n := Node3D.new()
		n.rotation_degrees.y = rot
		t.add_child(n)
		for k in 3:
			BuildKit.box(n, Vector3(0.7, 0.08, 0.02), Vector3(0, 0.45 + k * 0.1, 0.4), wood, false, Vector3(35, 0, 0))
		BuildKit.box(n, Vector3(0.9, 0.08, 0.08), Vector3(0, 1.22, 0.42), wood, false)
	var bronze := BuildKit.color_mat(Color(0.42, 0.33, 0.16), 0.35, 0.85)
	BuildKit.lathe(t, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.2, 0.0), Vector2(0.18, 0.05), Vector2(0.14, 0.2), Vector2(0.12, 0.33), Vector2(0.05, 0.38), Vector2(0.0, 0.38)]),
			Vector3(0, 0.79, 0), bronze, 14)
	BuildKit.box(t, Vector3(0.84, 0.06, 0.06), Vector3(0, 1.2, 0), wood, false)   # Glockenbalken liegt auf den Rahmenhölzern
	# Zwiebelhaube (grüne Patina) mit Kreuz
	var patina := BuildKit.color_mat(Color(0.32, 0.5, 0.42), 0.55, 0.4)
	BuildKit.box(t, Vector3(1.0, 0.08, 1.0), Vector3(0, 1.28, 0), wood, false)
	BuildKit.lathe(t, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.52, 0.0), Vector2(0.56, 0.12), Vector2(0.5, 0.32), Vector2(0.32, 0.55),
			Vector2(0.14, 0.78), Vector2(0.1, 0.92), Vector2(0.14, 1.02), Vector2(0.08, 1.12), Vector2(0.03, 1.3), Vector2(0.0, 1.32)]), Vector3(0, 1.32, 0), patina, 16)
	var iron := BuildKit.color_mat(Color(0.12, 0.11, 0.1), 0.5, 0.7)
	BuildKit.box(t, Vector3(0.04, 0.6, 0.04), Vector3(0, 2.9, 0), iron, false)
	BuildKit.box(t, Vector3(0.3, 0.04, 0.04), Vector3(0, 3.0, 0), iron, false)
	BuildKit.sphere(t, 0.06, Vector3(0, 2.64, 0), BuildKit.color_mat(Color(0.75, 0.6, 0.25), 0.3, 0.9), Vector3.ONE, 10)


## Innenraum der Kapelle. ix/iz = halbe Innenmaße, y = Bodenhöhe.
static func _kapelle_inside(h: Node3D, y: float, ix: float, iz: float, ceil_y: float) -> void:
	# Altarstufe, Kommunionbank mit Durchgang
	BuildKit.box(h, Vector3(ix * 2.0, 0.15, 1.2), Vector3(0, y + 0.075, -iz + 0.6), PlaceKit.mat("stone"), true)
	var rail := PlaceKit.mat("furn")
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(h, Vector3(ix - 0.4, 0.06, 0.16), Vector3(sx * (ix * 0.5 + 0.2), y + 0.8, -iz + 1.22), rail, false)
		for k in 5:
			BuildKit.cylinder(h, 0.025, 0.72, Vector3(sx * (0.5 + k * (ix - 0.5) / 4.6), y + 0.42, -iz + 1.22), rail, false, Vector3.ZERO, 0.02, 8)
		BuildKit.collider_box(h, Vector3(ix - 0.4, 0.8, 0.16), Vector3(sx * (ix * 0.5 + 0.2), y + 0.4, -iz + 1.22))
	var ay := y + 0.15
	# Altar: Steintisch, weißes Tuch, rotes Antependium mit Goldborte
	BuildKit.box(h, Vector3(1.5, 0.95, 0.7), Vector3(0, ay + 0.475, -iz + 0.5), PlaceKit.mat("stone"), true)
	BuildKit.box(h, Vector3(1.62, 0.025, 0.78), Vector3(0, ay + 0.96, -iz + 0.5), PlaceDetail.col(Color(0.92, 0.9, 0.84), 0.9), false)
	BuildKit.box(h, Vector3(1.6, 0.25, 0.01), Vector3(0, ay + 0.84, -iz + 0.895), PlaceDetail.col(Color(0.92, 0.9, 0.84), 0.9), false)
	BuildKit.box(h, Vector3(1.3, 0.6, 0.01), Vector3(0, ay + 0.4, -iz + 0.86), PlaceDetail.col(Color(0.5, 0.08, 0.07), 0.8), false)
	BuildKit.box(h, Vector3(1.3, 0.03, 0.012), Vector3(0, ay + 0.68, -iz + 0.862), PlaceDetail.col(Color(0.75, 0.6, 0.25), 0.3, 0.9), false)
	BuildKit.box(h, Vector3(0.2, 0.2, 0.012), Vector3(0, ay + 0.42, -iz + 0.862), PlaceDetail.col(Color(0.75, 0.6, 0.25), 0.3, 0.9), false, Vector3(0, 0, 45))
	# Altaraufbau: Säulen, Altarbild (St. Gunther als Einsiedler im Wald), Kreuz, Gesims
	var gold := PlaceDetail.col(Color(0.7, 0.55, 0.22), 0.35, 0.85)
	var wall_z := -iz + 0.04
	BuildKit.box(h, Vector3(1.8, 0.3, 0.2), Vector3(0, ay + 1.12, wall_z + 0.1), PlaceKit.mat("furn"), false)
	for sx: float in [-1.0, 1.0]:
		BuildKit.cylinder(h, 0.07, 1.5, Vector3(sx * 0.72, ay + 2.0, wall_z + 0.12), PlaceDetail.col(Color(0.45, 0.18, 0.12), 0.4), false, Vector3.ZERO, 0.06, 12)
		BuildKit.box(h, Vector3(0.2, 0.08, 0.2), Vector3(sx * 0.72, ay + 2.78, wall_z + 0.12), gold, false)
	PlaceDetail.picture(h, Vector3(0, ay + 1.95, wall_z + 0.02), Vector2(1.1, 1.3), 0.0, Color(0.7, 0.55, 0.22),
			[Color(0.12, 0.16, 0.12), Color(0.1, 0.08, 0.06)], true)
	# angedeutete Figur im Bild: Einsiedler in brauner Kutte, Heiligenschein
	BuildKit.box(h, Vector3(0.18, 0.55, 0.004), Vector3(-0.1, ay + 1.75, wall_z + 0.03), PlaceDetail.col(Color(0.32, 0.2, 0.12), 0.9), false)
	BuildKit.cylinder(h, 0.06, 0.004, Vector3(-0.1, ay + 2.08, wall_z + 0.03), PlaceDetail.col(Color(0.85, 0.7, 0.4), 0.9), false, Vector3(90, 0, 0), -1.0, 10)
	BuildKit.cylinder(h, 0.1, 0.003, Vector3(-0.1, ay + 2.1, wall_z + 0.029), gold, false, Vector3(90, 0, 0), -1.0, 14)
	for k in 5:
		BuildKit.box(h, Vector3(0.04, 0.5 + k * 0.08, 0.004), Vector3(0.12 + k * 0.08, ay + 1.6 + k * 0.04, wall_z + 0.03), PlaceDetail.col(Color(0.08, 0.14, 0.08), 0.9), false)
	BuildKit.box(h, Vector3(1.9, 0.12, 0.26), Vector3(0, ay + 2.86, wall_z + 0.12), PlaceKit.mat("furn"), false)
	BuildKit.box(h, Vector3(0.06, 0.5, 0.04), Vector3(0, ay + 3.15 - 0.2, wall_z + 0.2), PlaceKit.mat("furn"), false)
	# Kreuz auf dem Altar, Leuchter mit Kerzen, Vasen mit Trockenblumen
	BuildKit.box(h, Vector3(0.04, 0.42, 0.03), Vector3(0, ay + 1.18, -iz + 0.38), gold, false)
	BuildKit.box(h, Vector3(0.2, 0.035, 0.03), Vector3(0, ay + 1.3, -iz + 0.38), gold, false)
	for sx: float in [-1.0, 1.0]:
		BuildKit.lathe(h, PackedVector2Array([Vector2(0, 0), Vector2(0.07, 0), Vector2(0.06, 0.02), Vector2(0.015, 0.06), Vector2(0.02, 0.2), Vector2(0.04, 0.24), Vector2(0, 0.24)]),
				Vector3(sx * 0.5, ay + 0.97, -iz + 0.42), gold, 10)
		BuildKit.lathe(h, PackedVector2Array([Vector2(0, 0), Vector2(0.05, 0), Vector2(0.07, 0.08), Vector2(0.04, 0.2), Vector2(0.05, 0.24), Vector2(0, 0.24)]),
				Vector3(sx * 0.28, ay + 0.97, -iz + 0.62), PlaceDetail.col(Color(0.82, 0.8, 0.75), 0.3), 10)
		for f in 6:
			var a := f * 1.05
			BuildKit.cylinder(h, 0.005, 0.32, Vector3(sx * 0.28 + cos(a) * 0.02, ay + 1.33, -iz + 0.62 + sin(a) * 0.02), PlaceDetail.col(Color(0.45, 0.38, 0.22), 1.0), false,
					Vector3(cos(a) * 12.0, 0, sin(a) * 12.0), 0.003, 4)
			BuildKit.sphere(h, 0.022, Vector3(sx * 0.28 + cos(a) * 0.06, ay + 1.5, -iz + 0.62 + sin(a) * 0.06), PlaceDetail.col(Color(0.5, 0.32, 0.3), 1.0), Vector3(1, 0.7, 1), 6)
	PlaceKit.loot(h, "Candles", "candles", 4, Vector3(0.62, ay + 0.97, -iz + 0.68), "candles")
	# Advent (Christian 20.12.): vier Kerzen vorn auf dem Altar – an jedem Adventssonntag brennt eine mehr
	XmasGlow.add(h, "advent", Vector3(0, ay + 0.97, -iz + 0.82), int(Xmas.data().get("valley", {}).get("chapel_until_stage", 4)))
	PlaceKit.loot(h, "Matches", "matches", 1, Vector3(-0.62, ay + 0.97, -iz + 0.7), "box")
	# Ewiges Licht (rote Ampel) an der Kette
	var lamp := Node3D.new()
	lamp.position = Vector3(0.9, ceil_y - 0.02, -iz + 1.2)   # Kette bis zur Decke
	h.add_child(lamp)
	BuildKit.cylinder(lamp, 0.004, 0.9, Vector3(0, -0.45, 0), PlaceDetail.col(Color(0.6, 0.5, 0.2), 0.4, 0.8), false, Vector3.ZERO, -1.0, 4)
	PlaceDetail.votive(lamp, Vector3(0, -1.0, 0), true)
	# Bänke (je drei pro Seite), Steine darauf
	var benches: Array[Vector3] = []
	for row in 3:
		for sx: float in [-1.0, 1.0]:
			var p := Vector3(sx * 1.08, y, 1.55 - row * 1.0)
			benches.append(p)
			PlaceDetail.pew(h, p, 1.25, "cabinet")
	PlaceKit.note(h, "stef_kapelle", Vector3(-1.08, y, 1.75))
	# Weihwasserbecken, Lesepult mit Gästebuch, Opferlichter, Opferstock, Glockenseil
	BuildKit.lathe(h, PackedVector2Array([Vector2(0, 0), Vector2(0.06, 0), Vector2(0.06, 0.04), Vector2(0.16, 0.12), Vector2(0.16, 0.16), Vector2(0.13, 0.16), Vector2(0.12, 0.13), Vector2(0, 0.13)]),
			Vector3(-0.95, y + 0.95, iz - 0.12), PlaceKit.mat("stone"), 14)
	BuildKit.box(h, Vector3(0.12, 0.95, 0.12), Vector3(-0.95, y + 0.475, iz - 0.12), PlaceKit.mat("stone"), false)
	var lect := Node3D.new()
	lect.position = Vector3(-1.45, y, iz - 0.75)
	# Christian 20.12.: Das Buch soll in den Raum schauen – die tiefe Lesekante zeigt jetzt zur Raummitte (vorher zur Wand)
	lect.rotation_degrees.y = rad_to_deg(atan2(lect.position.x, lect.position.z))
	h.add_child(lect)
	BuildKit.box(lect, Vector3(0.1, 1.05, 0.1), Vector3(0, 0.525, 0), PlaceKit.mat("furn"), true)
	BuildKit.box(lect, Vector3(0.5, 0.03, 0.38), Vector3(0, 1.1, 0), PlaceKit.mat("furn"), false, Vector3(-18, 0, 0))
	BuildKit.box(lect, Vector3(0.36, 0.035, 0.26), Vector3(0, 1.135, 0.01), PlaceDetail.col(Color(0.35, 0.12, 0.08), 0.8), false, Vector3(-18, 0, 0))
	BuildKit.box(lect, Vector3(0.34, 0.006, 0.24), Vector3(0, 1.155, 0.01), PlaceKit.mat("paper"), false, Vector3(-18, 0, 0))
	BuildKit.cylinder(lect, 0.004, 0.14, Vector3(0.12, 1.17, 0.02), PlaceDetail.col(Color(0.1, 0.1, 0.3)), false, Vector3(0, 30, 80), -1.0, 4)
	PlaceKit.note(lect, "kapelle_buch", Vector3(0, 1.0, 0.05))
	var stand := Node3D.new()
	stand.name = "VotiveStand"
	stand.position = Vector3(1.4, y, iz - 0.55)
	h.add_child(stand)
	var iron := PlaceDetail.col(Color(0.1, 0.09, 0.08), 0.6, 0.7)
	BuildKit.box(stand, Vector3(0.7, 0.03, 0.35), Vector3(0, 0.8, 0), iron, true)
	BuildKit.box(stand, Vector3(0.7, 0.03, 0.25), Vector3(0, 0.95, -0.08), iron, false)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(stand, Vector3(0.03, 0.95, 0.03), Vector3(sx * 0.33, 0.475, 0.12), iron, false)
		BuildKit.box(stand, Vector3(0.03, 0.95, 0.03), Vector3(sx * 0.33, 0.475, -0.12), iron, false)
	var lit_count := 0
	for k in 10:
		var tier := k / 5
		var lit := (k * 7) % 3 != 0
		PlaceDetail.votive(stand, Vector3(-0.26 + (k % 5) * 0.13, 0.815 + tier * 0.15, 0.06 - tier * 0.14), lit)
		lit_count += 1 if lit else 0
	var vl := OmniLight3D.new()
	vl.light_color = Color(1.0, 0.45, 0.3)
	vl.light_energy = 0.55
	vl.omni_range = 3.2
	vl.shadow_enabled = false
	vl.position = Vector3(0, 1.2, 0.1)
	stand.add_child(vl)
	BuildKit.box(h, Vector3(0.22, 0.32, 0.18), Vector3(1.4, y + 0.16, iz - 0.15), iron, true)   # Opferstock
	BuildKit.box(h, Vector3(0.1, 0.008, 0.02), Vector3(1.4, y + 0.325, iz - 0.15), PlaceDetail.col(Color(0.02, 0.02, 0.02)), false)
	PlaceDetail.sign(h, "Für die Armen\nder Pfarrei", Vector3(1.4, y + 0.5, iz - 0.02), Vector2(0.24, 0.12), 180.0, Color(0.85, 0.82, 0.72), Color(0.1, 0.08, 0.06), 20, false)
	BuildKit.cylinder(h, 0.012, ceil_y - y - 0.9, Vector3(0.75, y + 0.9 + (ceil_y - y - 0.9) * 0.5, iz - 0.3), PlaceKit.mat("sackcloth"), false, Vector3.ZERO, -1.0, 6)
	BuildKit.sphere(h, 0.035, Vector3(0.75, y + 0.88, iz - 0.3), PlaceKit.mat("sackcloth"), Vector3(1, 1.6, 1), 6)
	# Kreuzweg (je drei Stationen pro Seite), Votivtafeln beim Altar, Liedtafel
	for sx: float in [-1.0, 1.0]:
		for k in 3:
			# Fenster links z −1,73…−1,03 und 0,88…1,58, rechts −2,63…−1,93 und −0,03…0,68 (22.12.: Bilder hingen davor in der Luft)
			var z: float = ([1.85, 0.35, -0.8] if sx < 0.0 else [2.0, 1.1, -0.9])[k]
			var pic := PlaceDetail.picture(h, Vector3(sx * (ix - 0.02), y + 1.95, z), Vector2(0.26, 0.32), -sx * 90.0, Color(0.3, 0.22, 0.12),
					[Color(0.35, 0.3, 0.25), Color(0.28, 0.22, 0.15)])
			var lab := Label3D.new()
			lab.shaded = true   # bemalt, leuchtet nachts nicht
			lab.text = ["I", "IV", "VII", "X", "XII", "XIV"][k + (0 if sx < 0.0 else 3)]
			lab.font_size = 22
			lab.pixel_size = 0.0018
			lab.modulate = Color(0.1, 0.08, 0.05)
			lab.outline_size = 0
			lab.position = Vector3(0, 0.22, 0.02)
			pic.add_child(lab)
			BuildKit.box(pic, Vector3(0.012, 0.06, 0.012), Vector3(0, 0.22, 0.02), PlaceDetail.col(Color(0.2, 0.15, 0.1)), false)
	for k in 4:
		PlaceDetail.picture(h, Vector3(ix - 0.02, y + 1.0 + (k % 2) * 0.3, -1.72 + (k / 2) * 0.3), Vector2(0.18, 0.22), -90.0, Color(0.5, 0.4, 0.25),
				[Color(0.6, 0.55, 0.42), Color(0.45, 0.38, 0.28)])
	var hymn := PlaceDetail.sign(h, "84\n312\n—\n27", Vector3(-ix + 0.02, y + 1.75, -0.28), Vector2(0.3, 0.55), 90.0, Color(0.18, 0.12, 0.08), Color(0.9, 0.86, 0.75), 46)   # 20.12.: hing quer vor dem Fenster – jetzt an der Wand zwischen den Kreuzwegbildern
	hymn.name = "HymnBoard"
	# Spinnweben, Laub an der Tür, ein umgekippter Strauß
	PlaceDetail.cobweb(h, Vector3(-ix, ceil_y - 0.1, -iz), Vector3(1, 0, 0), Vector3(0, 0, 1), 0.45)
	PlaceDetail.cobweb(h, Vector3(ix, ceil_y - 0.1, iz), Vector3(-1, 0, 0), Vector3(0, 0, -1), 0.4)
	PlaceDetail.cobweb(h, Vector3(-ix, ceil_y - 0.1, iz), Vector3(1, 0, 0), Vector3(0, 0, -1), 0.3)
	PlaceDetail.litter(h, Vector3(0.3, y, iz - 0.5), 0.9, 77, 18, ["leaf", "leaf", "leaf", "twig"])
	# Steine auf den Bänken (wächst mit den Tagen)
	var stones := Node3D.new()
	stones.name = "Stones"
	h.add_child(stones)
	var place := func() -> void:
		for c in stones.get_children():
			c.queue_free()
		var count := clampi(TimeManager.day + 3, 4, 18)
		var rng := RandomNumberGenerator.new()
		rng.seed = 4711
		for i in count:
			var b := benches[i % benches.size()]
			var off := -0.5 + (i / benches.size()) * 0.33
			BuildKit.sphere(stones, rng.randf_range(0.05, 0.08), b + Vector3(off, 0.5, rng.randf_range(-0.06, 0.1)), PlaceKit.mat("stone_dark"), Vector3(1.2, 0.7, 1.0), 6)
	place.call()
	# Die Verbindung muss mit dem Ort verschwinden – sonst ruft die Uhr nach einem Neustart
	# (Tod, neuer Tag) noch die alte, längst gelöschte Kapelle auf.
	var on_day := func(_d: int) -> void: place.call()
	TimeManager.day_changed.connect(on_day)
	stones.tree_exiting.connect(func() -> void:
		if TimeManager.day_changed.is_connected(on_day):
			TimeManager.day_changed.disconnect(on_day))


## Feldkreuz mit kleinem Dach und Herrgott, davor Grablicht und Trockenblumen.
## Christian 14.12. („mit Liebe“): Rund um die Kapelle. Hinten ein kleiner Waldfriedhof hinter einer Feldsteinmauer:
## Grabsteine mit Inschrift (Glasmacher, Holzhauer, ein Kind mit Engel, ein Förster), Grabhügel mit Tannenzweigen,
## ein frisches Grab ohne Namen. Granitstufen vor der Tür, Bank unter dem Vordach-Eck, Holzlege an der Seite,
## Brunnentrog mit Weihwasser-Kelle, Laterne am Tor.
static func _kapelle_grounds(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4040
	var stone := PlaceKit.mat("stone")
	var wood := PlaceKit.mat("wood_old")
	var iron := PlaceDetail.col(Color(0.08, 0.08, 0.08), 0.5, 0.7)
	# Feldsteinmauer (U-förmig hinter der Kapelle), Tor mit zwei Pfosten
	var z0 := -5.0
	var z1 := -13.0   # Christian 27.12.: die hinteren Grabhügel (bis -11,7) steckten in der Mauer
	var x0 := -4.5
	var x1 := 4.5
	var segs := [[Vector2(x0, z0), Vector2(x0, z1)], [Vector2(x0, z1), Vector2(x1, z1)], [Vector2(x1, z1), Vector2(x1, z0)],
			[Vector2(x0, z0), Vector2(-0.8, z0)], [Vector2(0.8, z0), Vector2(x1, z0)]]
	for sg: Array in segs:
		var a: Vector2 = sg[0]
		var b: Vector2 = sg[1]
		var n := int(a.distance_to(b) / 0.42)
		for i in n:
			var q := a.lerp(b, (i + 0.5) / n)
			var yaw := rad_to_deg(atan2(b.x - a.x, b.y - a.y))
			for layer in 2:
				var gp := PlaceKit.on_ground(root, q.x + rng.randf_range(-0.04, 0.04), q.y + rng.randf_range(-0.04, 0.04), 0.14 + layer * 0.26)
				BuildKit.box(root, Vector3(0.36, 0.26, rng.randf_range(0.38, 0.48)), gp, stone if rng.randf() < 0.7 else PlaceKit.mat("stone_dark"), layer == 0,
						Vector3(rng.randf_range(-4, 4), yaw + 90.0 + rng.randf_range(-6, 6), rng.randf_range(-3, 3)))
	for sx: float in [-1.0, 1.0]:
		var pp := PlaceKit.on_ground(root, sx * 0.95, z0)
		BuildKit.box(root, Vector3(0.4, 1.3, 0.4), pp + Vector3(0, 0.65, 0), stone, true)
		BuildKit.box(root, Vector3(0.48, 0.08, 0.48), pp + Vector3(0, 1.34, 0), stone, false)
	PlaceDetail.lamp(root, PlaceKit.on_ground(root, 0.95, z0, 1.38), "cage", false)
	# offenes Eisentor (ein Flügel)
	var gate := Node3D.new()
	gate.position = PlaceKit.on_ground(root, -0.72, z0)
	gate.rotation_degrees.y = -70.0
	root.add_child(gate)
	for k in 7:
		BuildKit.box(gate, Vector3(0.018, 1.0, 0.018), Vector3(0.1 + k * 0.11, 0.55, 0), iron, false)
		BuildKit.sphere(gate, 0.022, Vector3(0.1 + k * 0.11, 1.07, 0), iron, Vector3(1, 1.6, 1), 5)
	for ly: float in [0.15, 0.9]:
		BuildKit.box(gate, Vector3(0.78, 0.03, 0.02), Vector3(0.43, ly, 0), iron, false)
	# Gräber: Hügel und Grabsteine
	const GRAVES := ["Joh. Pankraz Hilz\nGlasmacher\n1844 – 1897", "Theres Hilz\n1851 – 1902", "Alois Weinzierl\nHolzhauer\n† 1923 im Stollen",
			"Kind\nder Familie\nErtl\n1931", "Ludwig Wendt\nRevierförster\n1902 – 1971", ""]
	# je Grab: Modell, Höhe, Ort der Inschrift (Anteile der Höhe, z = Steinfläche), Schriftmaß
	const STONES := [["grave_1", 1.05, Vector3(0.0, 0.58, 0.046), 0.0009], ["grave_2", 1.1, Vector3(0.0, 0.5, 0.041), 0.0012],
			["grave_1", 0.92, Vector3(0.0, 0.58, 0.046), 0.00082], ["grave_3", 1.25, Vector3(0.13, 0.4, 0.152), 0.00068],
			["grave_2", 1.15, Vector3(0.0, 0.5, 0.041), 0.0011]]
	for i in GRAVES.size():
		var gx := -3.0 + (i % 3) * 3.0
		var gz := -7.0 - (i / 3) * 2.8
		var g := Node3D.new()
		g.position = PlaceKit.on_ground(root, gx, gz)
		g.rotation_degrees.y = rng.randf_range(-4, 4)
		root.add_child(g)
		var fresh := String(GRAVES[i]) == ""
		BuildKit.sphere(g, 0.6, Vector3(0, -0.02, -0.9), PlaceDetail.col(Color(0.24, 0.19, 0.13) if fresh else Color(0.2, 0.24, 0.13), 1.0), Vector3(0.75, 0.22, 1.6), 10)
		if fresh:
			# frisches Grab: Holzkreuz ohne Namen, Erde dunkel, eine Schaufel steckt daneben
			BuildKit.box(g, Vector3(0.06, 1.0, 0.05), Vector3(0, 0.5, 0), wood, false)
			BuildKit.box(g, Vector3(0.45, 0.06, 0.05), Vector3(0, 0.75, 0), wood, false)
			BuildKit.box(g, Vector3(0.04, 0.9, 0.04), Vector3(0.7, 0.4, -1.2), wood, false, Vector3(10, 0, -12))
			BuildKit.box(g, Vector3(0.2, 0.28, 0.02), Vector3(0.62, 0.0, -1.22), PlaceKit.mat("metal"), false, Vector3(10, 0, -12))
			PlaceKit.inspect(root, "FreshGrave", "[E] Grab ansehen",
					"Ein frisches Grab. Kein Name, kein Datum. Die Erde ist nicht gefroren – obwohl ringsum alles hart ist.",
					g.position + Vector3(0, 0.4, -0.6), Vector3(1.0, 0.8, 2.0))
			continue
		# Christians Grabsteine (22.12.); Christian 20.12.: man liest sie vom Fußende aus, über den Hügel hinweg (Vorderseite nach -z)
		var st := Node3D.new()
		st.name = "Gravestone_%d" % i
		st.position = Vector3(0, -0.05, 0.14)
		st.rotation_degrees = Vector3(rng.randf_range(-2.5, 1.0), 180.0, rng.randf_range(-2.5, 2.5))
		g.add_child(st)
		var gd: Array = STONES[i]
		var gm := VehicleModel.build(st, String(gd[0]))
		var gs := float(gd[1]) / VehicleModel.size(String(gd[0])).y
		gm.scale = Vector3.ONE * gs
		var gz2 := VehicleModel.size(String(gd[0])) * gs
		BuildKit.collider_box(st, Vector3(gz2.x * 0.9, gz2.y, gz2.z * 0.7), Vector3(0, gz2.y * 0.5, 0))
		var at: Vector3 = gd[2]
		var lb := PlacesDay.label(st, String(GRAVES[i]), at * float(gd[1]), 64, Color(0.13, 0.115, 0.1))
		lb.name = "Inscription"
		lb.pixel_size = float(gd[3])
		# Tannenzweige und Grablicht
		for k in 4:
			BuildKit.box(g, Vector3(0.35, 0.03, 0.12), Vector3(rng.randf_range(-0.2, 0.2), 0.11, -0.6 - k * 0.25), PlaceDetail.col(Color(0.1, 0.2, 0.1), 1.0), false,
					Vector3(0, rng.randf() * 180.0, 0))
		if i % 2 == 0:
			PlaceDetail.votive(g, Vector3(0.15, 0.0, -0.15), i == 4)
	# Granitstufen vor der Tür (Vorderseite +z)
	for k in 3:
		# oberste Platte 8 cm unter der Türstufe – vorher 11 cm, daran blieb man hängen (22.12.)
		var sp := PlaceKit.on_ground(root, 0.0, 4.4 + k * 0.45, -0.02 - k * 0.07)
		BuildKit.box(root, Vector3(1.6 - k * 0.1, 0.2, 0.45), sp, stone, true)
	# Bank an der Seite, Holzlege unter Schleppdach
	var bench := Node3D.new()
	bench.position = PlaceKit.on_ground(root, -2.75, 2.2)
	bench.rotation_degrees.y = 90.0
	root.add_child(bench)
	PlaceDetail.pew(bench, Vector3.ZERO, 1.6, "wood_old", false)
	var lp := PlaceKit.on_ground(root, 3.3, -2.0)
	var lean := Node3D.new()
	lean.position = lp
	root.add_child(lean)
	for sz: float in [-1.0, 1.0]:
		BuildKit.box(lean, Vector3(0.1, 1.6, 0.1), Vector3(0.7, 0.8, sz * 1.0), wood, false)
	BuildKit.box(lean, Vector3(1.2, 0.04, 2.4), Vector3(0.3, 1.75, 0), PlaceKit.mat("shingles"), false, Vector3(0, 0, -14))
	for row in 5:
		for k in 8:
			PropMeshes.firewood(lean, Vector3(0.25, 0.1 + row * 0.19, -0.85 + k * 0.24 + (row % 2) * 0.1), 0.42, 0.095, randf() * 180.0, 0.0)   # Stirnseiten nach außen (lagen längs hintereinander wie Stangen)
	BuildKit.collider_box(lean, Vector3(0.44, 1.0, 2.05), Vector3(0.25, 0.5, 0.0))
	# Weihwassertrog am Tor
	var tp := PlaceKit.on_ground(root, 1.7, z0 + 0.6)
	BuildKit.box(root, Vector3(0.5, 0.55, 0.35), tp + Vector3(0, 0.28, 0), stone, true)
	BuildKit.box(root, Vector3(0.38, 0.02, 0.24), tp + Vector3(0, 0.56, 0), PlaceDetail.col(Color(0.55, 0.65, 0.7), 0.08), false)
	BuildKit.cylinder(root, 0.008, 0.3, tp + Vector3(0.1, 0.62, 0), iron, false, Vector3(0, 0, 60), -1.0, 5)
	PlaceDetail.litter(root, Vector3(0, 0, -8.0), 5.0, 4041, 40, ["leaf", "leaf", "twig"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z) + 0.02)


static func _kapelle_cross(root: Node3D, at: Vector3) -> void:
	var g := PlaceKit.ground(root, at.x, at.z)
	var c := Node3D.new()
	c.name = "FieldCross"
	c.position = Vector3(at.x, g, at.z)
	c.rotation_degrees.y = -20.0
	root.add_child(c)
	var wood := PlaceKit.mat("wood_old")
	BuildKit.box(c, Vector3(0.6, 0.3, 0.6), Vector3(0, 0.1, 0), PlaceKit.mat("stone"), true)
	BuildKit.box(c, Vector3(0.14, 1.9, 0.12), Vector3(0, 1.05, 0), wood, true)
	# Christians kleines Marterl (22.12.) an der Säule
	var mt := VehicleModel.build(c, "marterl_small")
	mt.scale = Vector3.ONE * 1.6
	mt.position = Vector3(0, 1.05, VehicleModel.size("marterl_small").z * 0.8 + 0.05)
	PlaceDetail.votive(c, Vector3(0.15, 0.25, 0.25), true)
	PlaceDetail.votive(c, Vector3(-0.12, 0.25, 0.22), false)


## Hochstand-Friedhof: ein Dutzend umgestürzter Hochsitze im Kreis, alle zur Mitte gedreht.
static func _friedhof(root: Node3D) -> void:
	var wood := PlaceKit.mat("wood_old")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1212
	for i in 12:
		var a := TAU * i / 12.0
		var r := 14.0 + rng.randf_range(-1.0, 1.5)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = PlaceKit.ground(root, p.x, p.z)
		var stand := Node3D.new()
		stand.name = "Stand_%d" % i
		stand.position = p
		root.add_child(stand)
		# Blick zur Mitte
		stand.rotation.y = atan2(-p.x, -p.z)
		var fallen := i % 3 != 0
		if fallen:
			stand.rotation_degrees.x = rng.randf_range(-78.0, -62.0)
		if VehicleModel.cfg("hochsitz").has("file") and ResourceLoader.exists(String(VehicleModel.cfg("hochsitz")["file"])):
			_friedhof_stand_model(root, stand, i, fallen, rng, p)
			continue
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				BuildKit.cylinder(stand, 0.07, 3.2, Vector3(sx * 0.6, 1.6, sz * 0.6), wood, false, Vector3(sz * 4.0, 0, -sx * 4.0), 0.06, 6)
		BuildKit.box(stand, Vector3(1.5, 0.08, 1.5), Vector3(0, 3.2, 0), wood, false)
		BuildKit.box(stand, Vector3(1.4, 0.7, 0.06), Vector3(0, 3.6, -0.7), wood, false)
		for sx: float in [-1.0, 1.0]:
			BuildKit.box(stand, Vector3(0.06, 0.7, 1.4), Vector3(sx * 0.7, 3.6, 0), wood, false)
		BuildKit.box(stand, Vector3(1.6, 0.06, 1.6), Vector3(0, 4.2, 0), PlaceKit.mat("shingles"), false, Vector3(-10, 0, 0))
		# Leiter, unten abgesägt
		for k in 6:
			BuildKit.box(stand, Vector3(0.5, 0.05, 0.05), Vector3(0, 1.4 + k * 0.32, 0.95), wood, false)
		BuildKit.collider_box(root, Vector3(1.6, 1.2 if fallen else 4.0, 1.6), p + Vector3(0, 0.6 if fallen else 2.0, 0))
	# In der Mitte: verbrannter Kreis aus Steinen
	for i in 9:
		var a := TAU * i / 9.0
		var p := Vector3(cos(a) * 2.2, 0, sin(a) * 2.2)
		BuildKit.sphere(root, rng.randf_range(0.18, 0.28), PlaceKit.on_ground(root, p.x, p.z, 0.08), PlaceKit.mat("stone"), Vector3(1.2, 0.7, 1.0), 7)
	PlaceDetail.ground_disc(root, Vector2.ZERO, 1.9, BuildKit.color_mat(Color(0.05, 0.045, 0.04)))
	# Funde
	PlaceKit.loot(root, "Binoculars", "binoculars", 1, PlaceKit.on_ground(root, 11.5, 3.5), "tool", 1, 30.0)
	PlaceKit.loot(root, "Wood", "wood", 6, PlaceKit.on_ground(root, -10.0, 7.0), "logs", 2)
	PlaceKit.loot(root, "Scrap", "scrap", 4, PlaceKit.on_ground(root, 6.0, -11.5), "parts", 2)
	var post := PlaceKit.on_ground(root, 0.0, 3.4)
	BuildKit.box(root, Vector3(0.1, 1.4, 0.1), post + Vector3(0, 0.7, 0), wood, true)
	PlaceKit.note(root, "friedhof_liste", post + Vector3(0, 1.1, 0.06), true)
	_friedhof_details(root, rng)


## Christian 09.12.: sein Hochsitz-Modell statt der gebauten Kisten. Stehend, umgekippt (auf der Seite, halb im Laub)
## oder eingeknickt (vorn abgesackt, Leiter weggebrochen) – jeder etwas anders gedreht.
static func _friedhof_stand_model(root: Node3D, stand: Node3D, i: int, fallen: bool, rng: RandomNumberGenerator, p: Vector3) -> void:
	stand.rotation_degrees.x = 0.0
	var m := VehicleModel.build(stand, "hochsitz")
	var sz := VehicleModel.size("hochsitz")
	var kind := 0 if not fallen else (1 if i % 3 == 1 else 2)
	match kind:
		0:
			m.rotation_degrees = Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
			BuildKit.collider_box(root, Vector3(1.4, sz.y, 1.4), p + Vector3(0, sz.y * 0.5, 0))
		1:
			# umgekippt: liegt auf der Seite, Kanzel zur Mitte
			stand.rotation_degrees.x = 0.0
			m.rotation_degrees = Vector3(-84.0 + rng.randf_range(-5, 5), 0, rng.randf_range(-12, 12))
			m.position = Vector3(0, sz.z * 0.42, 0)
			BuildKit.collider_box(stand, Vector3(sz.x, sz.z * 0.8, sz.y), Vector3(0, sz.z * 0.4, -sz.y * 0.5))
		2:
			# eingeknickt: vorn abgesackt, schräg, halb im Boden
			m.rotation_degrees = Vector3(-32.0 + rng.randf_range(-6, 6), 0, rng.randf_range(-14, 14))
			m.position = Vector3(0, -0.6, 0)
			BuildKit.collider_box(stand, Vector3(1.6, sz.y * 0.65, 1.8), Vector3(0, sz.y * 0.3, -0.8))


## Lebendige Orte: Sitzbretter, Schießscharten, Strichlisten in den Pfosten, herumliegende Sprossen und Bretter,
## verkohlte Scheite in der Mitte, Geweih, Blechdose als Laterne, Zettelpfosten mit Schutzdach, Laub.
static func _crow(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var b := Node3D.new()
	b.position = pos
	b.rotation_degrees.y = yaw
	parent.add_child(b)
	var black := PlaceDetail.col(Color(0.03, 0.03, 0.035), 0.4)
	BuildKit.sphere(b, 0.11, Vector3(0, 0.11, 0), black, Vector3(0.8, 0.8, 1.5), 8)
	BuildKit.sphere(b, 0.065, Vector3(0, 0.2, -0.14), black, Vector3.ONE, 8)
	BuildKit.cylinder(b, 0.022, 0.08, Vector3(0, 0.19, -0.22), PlaceDetail.col(Color(0.08, 0.08, 0.08), 0.3), false, Vector3(90, 0, 0), 0.004, 6)
	BuildKit.box(b, Vector3(0.1, 0.02, 0.18), Vector3(0, 0.12, 0.2), black, false, Vector3(-20, 0, 0))
	for sx: float in [-0.03, 0.03]:
		BuildKit.cylinder(b, 0.005, 0.06, Vector3(sx, 0.03, 0), black, false, Vector3.ZERO, -1.0, 4)


static func _friedhof_details(root: Node3D, rng: RandomNumberGenerator) -> void:
	var wood := PlaceKit.mat("wood_old")
	for i in 12:
		var stand := root.get_node_or_null("Stand_%d" % i) as Node3D
		if stand == null or stand.get_node_or_null("Model") != null:
			continue
		BuildKit.box(stand, Vector3(1.2, 0.05, 0.3), Vector3(0, 3.65, -0.45), wood, false)
		BuildKit.box(stand, Vector3(1.3, 0.05, 0.2), Vector3(0, 3.95, 0.68), wood, false)
		for k in rng.randi_range(3, 7):
			BuildKit.box(stand, Vector3(0.008, 0.08, 0.004), Vector3(-0.66 + k * 0.025, 1.4, 0.66), PlaceDetail.col(Color(0.12, 0.1, 0.08)), false)
		if i % 4 == 1:
			BuildKit.cylinder(stand, 0.04, 0.09, Vector3(0.5, 3.4, -0.62), PlaceKit.mat("rust"), false, Vector3.ZERO, -1.0, 8)
	# herumliegende Leitersprossen und Bretter
	for k in 14:
		var a := rng.randf() * TAU
		var r := rng.randf_range(4.0, 12.0)
		var p := PlaceKit.on_ground(root, cos(a) * r, sin(a) * r, 0.03)
		BuildKit.box(root, Vector3(rng.randf_range(0.5, 1.6), 0.04, 0.1 if k % 2 == 0 else 0.22), p, wood, false, Vector3(rng.randf_range(-6, 6), rng.randf() * 360.0, 0))
	# verkohlte Scheite und Asche in der Mitte, Geweih
	var char := PlaceDetail.col(Color(0.06, 0.05, 0.045), 1.0)
	for k in 7:
		var a := TAU * k / 7.0
		BuildKit.cylinder(root, 0.06, 0.8, PlaceKit.on_ground(root, cos(a) * 0.5, sin(a) * 0.5, 0.08), char, false, Vector3(80, -rad_to_deg(a), 0), 0.04, 6)
	# Geweih (Christians Modell 11.12.) liegt neben der Feuerstelle
	var ant := Node3D.new()
	ant.name = "Antler"
	ant.position = PlaceKit.on_ground(root, 1.3, -0.6)
	ant.rotation_degrees.y = 140.0
	root.add_child(ant)
	VehicleModel.build(ant, "antler")
	# Schutzdach über dem Zettelpfosten
	var post := PlaceKit.on_ground(root, 0.0, 3.4)
	BuildKit.box(root, Vector3(0.4, 0.03, 0.3), post + Vector3(0, 1.45, 0.06), PlaceKit.mat("shingles"), false, Vector3(-15, 0, 0))
	for k in 3:
		BuildKit.box(root, Vector3(0.002, 0.003, 0.05), post + Vector3(-0.03 + k * 0.03, 1.32, 0.055), PlaceKit.mat("metal"), false)
	PlaceDetail.litter(root, Vector3.ZERO, 15.0, 1213, 110, ["leaf", "leaf", "leaf", "twig", "twig", "stone"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z) + 0.02)
	_friedhof_story(root, rng)


## Christian 14.12. („mit Liebe“): Jemand hat die Hochsitze aus dem ganzen Revier hierher geschleift. Schleifspuren
## führen von außen heran, herausgerissene Ankerpfosten mit Betonfuß liegen daneben, jeder Hochsitz trägt noch sein
## Revier-Täfelchen (von überall her). In der Mitte ein geschnitzter Stumpf mit dem Zeichen, ringsum Geweihe mit den
## Spitzen nach außen. An einem Hochsitz hängt eine zerrissene Lodenjacke mit Hut, Krähen sitzen auf den Dächern,
## eine kaputte Wildkamera am Pfahl zeigt auf den Kreis.
## Wie weit ein Hochsitz (stehend oder umgekippt) von seinem Fußpunkt aus in eine Richtung reicht (Ortskoordinaten, waagrecht).
static func _reach(root: Node3D, stand: Node3D, dirv: Vector2) -> float:
	var far := 1.2
	for mi in stand.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		# Kette der Verschiebungen/Drehungen bis zum Ort von Hand (der Ort hängt beim Bauen noch nicht im Baum)
		var t := Transform3D.IDENTITY
		var n: Node = g
		while n != null and n != root:
			if n is Node3D:
				t = (n as Node3D).transform * t
			n = n.get_parent()
		var box := g.get_aabb()
		for k in 8:
			var c := t * (box.position + box.size * Vector3(k & 1, (k >> 1) & 1, (k >> 2) & 1))
			if c.y - stand.position.y < 2.4:   # nur was in Kopfhöhe oder darunter im Weg ist
				far = maxf(far, (Vector2(c.x, c.z) - Vector2(stand.position.x, stand.position.z)).dot(dirv))
	return minf(far, 6.5)


static func _friedhof_story(root: Node3D, rng: RandomNumberGenerator) -> void:
	var mud := PlaceDetail.col(Color(0.17, 0.13, 0.1), 1.0)
	var wood := PlaceKit.mat("wood_old")
	var concrete := PlaceKit.mat("concrete")
	const REVIERE := ["Revier 3 · Finsterau", "Revier 7 · Mauth", "Revier 1 · Bischofsreut", "Revier 4 · Wendt",
			"Revier 9 · Hohenau", "Revier 2 · Waldhäuser", "Revier 11 · Mitterfirmiansreut", "Revier 5 · Annathal",
			"Revier 8 · Leopoldsreut", "Revier 6 · Kreuzberg", "Revier 12 · Philippsreut", "Revier 10 · Schönbrunn"]
	for i in 12:
		var stand := root.get_node_or_null("Stand_%d" % i) as Node3D
		if stand == null:
			continue
		var p := Vector2(stand.position.x, stand.position.z)
		var out := p.normalized()
		# Schleifspur: zwei tiefe Furchen von außen her (die Kufen der Pfosten), aufgewühlte Erde
		var a := Vector2(out.y, -out.x).rotated(rng.randf_range(-0.6, 0.6))
		var from := p + (out.rotated(rng.randf_range(-0.5, 0.5))) * rng.randf_range(14.0, 22.0)
		for side: float in [-0.55, 0.55]:
			var o := Vector2(-out.y, out.x) * side
			DerWal.strip(root, from + o, p + o + out * 1.2, 0.22, 0.3, mud, 0.03)
		# herausgerissener Ankerpfosten mit Betonklumpen, liegt in der Spur
		var ap := p + out * rng.randf_range(2.5, 4.5) + a * 0.3
		var anc := Node3D.new()
		anc.position = PlaceKit.on_ground(root, ap.x, ap.y, 0.12)
		anc.rotation = Vector3(0, rng.randf() * TAU, PI * 0.5 + rng.randf_range(-0.15, 0.15))
		root.add_child(anc)
		BuildKit.cylinder(anc, 0.07, 1.1, Vector3(0, 0.3, 0), wood, false, Vector3.ZERO, 0.06, 7)
		BuildKit.sphere(anc, 0.22, Vector3(0, -0.3, 0), concrete, Vector3(1.0, 1.2, 0.9), 7)
		# Revier-Täfelchen an der Leiter (blechernes Schild mit Nummer und Ort)
		# Christian 17.12.: schwebten an umgekippten Hochsitzen – jetzt jedes auf einem eigenen Pflock vor dem Hochsitz
		# Christian 20.12.: standen teils IM Hochsitz und zeigten hinein. Jetzt: auf der Seite zur Ortsmitte, so weit vor dem
		# Hochsitz, wie der (auch umgekippt) wirklich reicht, Schrift zur Mitte.
		var inw := -out
		var sp := p + inw * (_reach(root, stand, inw) + 0.9)
		var post := Node3D.new()
		post.name = "RevierPost_%d" % i
		post.position = PlaceKit.on_ground(root, sp.x, sp.y, -0.15)
		post.rotation = Vector3(rng.randf_range(-0.04, 0.04), atan2(inw.x, inw.y), rng.randf_range(-0.05, 0.05))
		root.add_child(post)
		BuildKit.cylinder(post, 0.045, 1.25, Vector3(0, 0.62, 0), wood, true, Vector3.ZERO, 0.04, 7)
		BuildKit.cylinder(post, 0.048, 0.02, Vector3(0, 1.245, 0), BuildKit.log_end_mat(), false, Vector3.ZERO, -1.0, 7)
		var plate := Node3D.new()
		plate.position = Vector3(0, 1.05, 0.05)
		post.add_child(plate)
		PlaceDetail.sign(plate, String(REVIERE[i]).replace(" · ", "\n"), Vector3.ZERO, Vector2(0.5, 0.17), 0.0, Color(0.15, 0.32, 0.18), Color(0.92, 0.9, 0.82), 60)
		# Krähen auf den stehenden Hochsitzen
		if i % 3 == 0 and i != 6:
			for c in 1 + (i % 2):
				_crow(stand, Vector3(-0.4 + c * 0.7, VehicleModel.size("hochsitz").y, 0.1 * c), rng.randf() * 360.0)
	# geschnitzter Stumpf in der Mitte, das Zeichen eingebrannt
	var stump := Node3D.new()
	stump.name = "CarvedStump"
	stump.position = PlaceKit.on_ground(root, 0.0, 0.0, -0.05)
	root.add_child(stump)
	var bark := PlaceKit.mat("bark")
	BuildKit.cylinder(stump, 0.42, 0.75, Vector3(0, 0.37, 0), bark, true, Vector3.ZERO, 0.46, 12)
	# ein einziges Ringbild über die ganze Schnittfläche (20.12.: war gekachelt – sieben kleine Scheiben nebeneinander)
	BuildKit.cylinder(stump, 0.4, 0.02, Vector3(0, 0.755, 0), BuildKit.log_end_mat(0.82), false, Vector3.ZERO, -1.0, 16)
	var burnt := PlaceDetail.col(Color(0.05, 0.04, 0.035), 1.0)
	HandKit.tube(stump, HandKit.arc(Vector3(0, 0.768, 0), 0.25, 0, 300, 18, Vector3.RIGHT, Vector3.BACK, 0.25), 0.018, burnt, 5)
	HandKit.tube(stump, HandKit.arc(Vector3(0, 0.768, 0), 0.13, 40, 340, 12, Vector3.RIGHT, Vector3.BACK), 0.016, burnt, 5)
	for k in 3:
		var aa := TAU * k / 3.0
		HandKit.tube(stump, PackedVector3Array([Vector3(cos(aa) * 0.05, 0.768, sin(aa) * 0.05), Vector3(cos(aa) * 0.33, 0.768, sin(aa) * 0.33)]), 0.012, burnt, 4)
	for k in 5:
		var aa := TAU * k / 5.0
		HandKit.loft(stump, PackedVector3Array([Vector3(cos(aa) * 0.4, 0.1, sin(aa) * 0.4), Vector3(cos(aa) * 0.62, 0.0, sin(aa) * 0.62),
				Vector3(cos(aa) * 0.85, -0.08, sin(aa) * 0.85)]), PackedVector2Array([Vector2(0.12, 0.09), Vector2(0.06, 0.05), Vector2(0.02, 0.02)]), bark, 6)
	PlaceKit.inspect(root, "StumpLook", "[E] Stumpf ansehen",
			"Jemand hat ein Zeichen in den Stumpf gebrannt. Kreise, Linien nach außen – wie auf den Pflöcken der Firma. Das Holz ist noch warm.",
			stump.position + Vector3(0, 0.6, 0), Vector3(1.0, 1.0, 1.0))
	# Geweihe im Kreis um die Feuerstelle, Spitzen nach außen
	for k in 7:
		var aa := TAU * k / 7.0 + 0.2
		var g := Node3D.new()
		g.position = PlaceKit.on_ground(root, cos(aa) * 3.1, sin(aa) * 3.1)
		g.rotation.y = -aa + PI * 0.5
		root.add_child(g)
		VehicleModel.build(g, "antler")
	# zerrissene Lodenjacke und Hut am Pfosten eines umgekippten Hochsitzes
	var loden := PlaceDetail.col(Color(0.2, 0.26, 0.16), 1.0)
	var jp := PlaceKit.on_ground(root, -6.2, 8.8)
	BuildKit.box(root, Vector3(0.09, 1.6, 0.09), jp + Vector3(0, 0.8, 0), wood, true, Vector3(0, 0, 6))
	var jacket := Node3D.new()
	jacket.position = jp + Vector3(0.12, 1.05, 0.08)
	jacket.rotation_degrees = Vector3(0, 30, 4)
	root.add_child(jacket)
	BuildKit.box(jacket, Vector3(0.48, 0.66, 0.08), Vector3.ZERO, loden, false)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(jacket, Vector3(0.11, 0.5, 0.09), Vector3(sx * 0.27, -0.1, 0.0), loden, false, Vector3(0, 0, sx * 8.0))
	BuildKit.box(jacket, Vector3(0.12, 0.3, 0.1), Vector3(0.12, -0.18, 0.02), PlaceDetail.col(Color(0.08, 0.07, 0.06), 1.0), false, Vector3(0, 0, 12))
	for k in 3:
		BuildKit.box(jacket, Vector3(0.02, 0.18, 0.1), Vector3(-0.1 + k * 0.05, -0.3, 0.01), loden, false, Vector3(0, 0, -15 + k * 14))
	var hat := Node3D.new()
	hat.position = jp + Vector3(-0.08, 1.6, 0.0)   # sitzt auf der Pfostenspitze
	hat.rotation_degrees = Vector3(0, 0, 8)
	root.add_child(hat)
	BuildKit.cylinder(hat, 0.17, 0.015, Vector3.ZERO, loden, false, Vector3.ZERO, -1.0, 14)
	BuildKit.cylinder(hat, 0.1, 0.12, Vector3(0, 0.065, 0), loden, false, Vector3.ZERO, 0.08, 12)
	BuildKit.cylinder(hat, 0.102, 0.025, Vector3(0, 0.02, 0), PlaceDetail.col(Color(0.3, 0.2, 0.12)), false, Vector3.ZERO, -1.0, 12)
	BuildKit.cylinder(hat, 0.01, 0.16, Vector3(-0.08, 0.12, -0.03), PlaceDetail.col(Color(0.15, 0.12, 0.1)), false, Vector3(0, 0, 25), 0.03, 5)
	# kaputte Wildkamera an einem Pfahl, Linse auf den Kreis, Gehäuse offen, Karte fehlt
	var cp := PlaceKit.on_ground(root, 9.5, -9.5)
	BuildKit.cylinder(root, 0.06, 1.5, cp + Vector3(0, 0.75, 0), bark, true, Vector3.ZERO, -1.0, 8)
	var cam := Node3D.new()
	cam.position = cp + Vector3(0, 1.15, 0)
	root.add_child(cam)
	cam.look_at(root.global_position + Vector3(0, PlaceKit.ground(root, 0, 0) + 0.5, 0), Vector3.UP)
	var camo := PlaceDetail.col(Color(0.28, 0.26, 0.18), 0.8)
	BuildKit.box(cam, Vector3(0.11, 0.16, 0.08), Vector3(0, 0, -0.08), camo, false)
	BuildKit.cylinder(cam, 0.022, 0.02, Vector3(0, 0.02, -0.125), PlaceDetail.col(Color(0.05, 0.05, 0.06), 0.2), false, Vector3(90, 0, 0), -1.0, 10)
	BuildKit.box(cam, Vector3(0.1, 0.15, 0.015), Vector3(0.09, 0, -0.02), camo, false, Vector3(0, 70, 0))
	BuildKit.box(cam, Vector3(0.012, 0.2, 0.012), Vector3(0, 0, -0.04), PlaceDetail.col(Color(0.1, 0.1, 0.1)), false)
	PlaceKit.inspect(root, "TrailCamLook", "[E] Wildkamera ansehen",
			"Eine Wildkamera, aufgebrochen. Das Fach für die Speicherkarte ist leer. Auf dem Gehäuse steht mit Edding: „G. W. – Friedhof“.",
			cp + Vector3(0, 1.1, 0), Vector3(0.6, 0.8, 0.6))



## Imkerei Brandl: Bienenhaus, Bienenkästen in zwei Reihen. In manchen wächst graues Geflecht.
static func _imkerei(root: Node3D) -> void:
	root.rotation_degrees.y = -35.0
	var h := PlaceKit.hut(root, "BeeHouse", Vector3(0, PlaceKit.ground(root, 0, -6.0), -6.0), Vector2(6.0, 4.0), 2.5, 0.0, "wood", "gable", "shingles", 1.0, true)
	# Regal mit Honig, Wachs
	BuildKit.box(h, Vector3(2.4, 0.04, 0.4), Vector3(-1.4, 1.0, -1.6), PlaceKit.mat("wood"), true)
	BuildKit.box(h, Vector3(2.4, 0.04, 0.4), Vector3(-1.4, 1.5, -1.6), PlaceKit.mat("wood"), true)
	# Wangen: das Regal steht auf dem Boden (die Bretter schwebten vor der Wand)
	for sx: float in [-2.58, -1.4, -0.22]:
		BuildKit.box(h, Vector3(0.05, 1.54, 0.38), Vector3(sx, 0.77, -1.6), PlaceKit.mat("wood_old"), false)
	PlaceKit.loot(h, "Honey", "honey", 3, Vector3(-1.8, 1.02, -1.6), "jars")
	PlaceKit.loot(h, "Wax", "wax", 2, Vector3(-0.8, 1.52, -1.6), "box")
	BuildKit.box(h, Vector3(1.4, 0.8, 0.7), Vector3(1.6, 0.4, -1.5), PlaceKit.mat("wood_h"), true)
	BuildKit.box(h, Vector3(0.4, 0.3, 0.3), Vector3(1.4, 0.95, -1.5), PlaceKit.mat("tin"), false)
	PlaceKit.note(h, "imkerei_notiz", Vector3(0.82, 1.35, 2.1), true)
	# Bauplan: Leuchte mit Bewegungsmelder (Brandl schützte so die Bienenstöcke)
	PlaceKit.blueprint(h, "bp_motion", "Bewegungsmelder-Leuchte", Vector3(1.95, 0.81, -1.4))
	BuildKit.box(h, Vector3(0.25, 0.32, 0.01), Vector3(0.82, 1.45, 2.08), PlaceKit.mat("paper"), false)
	var sign := Label3D.new()
	sign.shaded = true   # bemalt, leuchtet nachts nicht
	sign.text = "IMKEREI BRANDL\nWaldhonig aus Finsterau"
	sign.font_size = 48
	sign.pixel_size = 0.004
	sign.modulate = Color(0.2, 0.12, 0.05)
	sign.outline_size = 0
	sign.position = Vector3(-1.4, 2.0, 2.09)
	h.add_child(sign)
	BuildKit.box(h, Vector3(1.6, 0.55, 0.03), Vector3(-1.4, 2.0, 2.07), PlaceKit.mat("wood_h"), false)
	# Advent (Christian 20.12.): Papierstern an der Front – leuchtet, bis das Tal zu weit verwandelt ist
	XmasGlow.add(h, "star", Vector3(1.9, 2.0, 2.12), int(Xmas.data().get("valley", {}).get("imkerei_until_stage", 2)))
	# Bienenkästen (Magazinbeuten auf Böcken), zwei Reihen, pastellfarben – zwei stehen offen, graues Geflecht quillt heraus
	const HIVE_COLS := [Color(0.86, 0.82, 0.68), Color(0.85, 0.68, 0.25), Color(0.45, 0.62, 0.72), Color(0.62, 0.72, 0.5)]
	for row in 2:
		for k in 4:
			var p := Vector3(-4.5 + k * 3.0, 0, 2.0 + row * 3.2)
			p.y = PlaceKit.ground(root, p.x, p.z)
			var hive := Node3D.new()
			hive.name = "Hive_%d_%d" % [row, k]
			hive.position = p
			hive.rotation_degrees.y = randf_range(-4, 4)
			root.add_child(hive)
			var open := (row == 1 and k == 2) or (row == 0 and k == 0)
			_magazine_hive(hive, HIVE_COLS[(row * 3 + k) % 4], open, row * 4 + k)
			if row == 0 and k == 3:
				PlaceBenefits.last_hive(root, hive)   # in diesem Kasten summt es noch (Christian 23.12.)
	PlaceKit.loot(root, "Comb", "alien_comb", 1, PlaceKit.on_ground(root, 1.5, 5.2, 1.06), "alien")
	PlaceKit.loot(root, "Comb2", "alien_comb", 1, PlaceKit.on_ground(root, -4.5, 2.0, 1.06), "alien")
	_imkerei_details(root, h)


## Lebendige Orte: Honigschleuder, Rähmchen, Smoker, Imkerhut am Haken, Gläser im Regal, Wachsblöcke, Kalender;
## draußen Fluglöcher, Steine auf den Deckeln, Schubkarre, Bank, Schild „Honig ab Hof“, verblühtes Beet, Laub.
## Magazinbeute: Bock mit Beinen, Boden mit Flugbrett und Flugloch, zwei Zargen mit Griffmulden, Blechdeckel, Stein.
## Offen: Deckel liegt daneben, die Rähmchen ragen heraus, graues Geflecht quillt über den Rand, tote Bienen davor.
static func _magazine_hive(hive: Node3D, c: Color, open: bool, idx: int) -> void:
	var wood := PlaceKit.mat("wood_old")
	var paint := PlaceDetail.col(c, 0.75)
	var paint2 := PlaceDetail.col(c.darkened(0.12), 0.75)
	var dark := PlaceDetail.col(Color(0.05, 0.04, 0.03), 1.0)
	# Bock
	for sx: float in [-0.25, 0.25]:
		for sz: float in [-0.22, 0.22]:
			BuildKit.box(hive, Vector3(0.06, 0.4, 0.06), Vector3(sx, 0.2, sz), wood, false, Vector3(sz * 12.0, 0, -sx * 12.0))
	BuildKit.box(hive, Vector3(0.62, 0.05, 0.56), Vector3(0, 0.41, 0), wood, true)
	# Boden mit Flugbrett vorn (+z)
	BuildKit.box(hive, Vector3(0.52, 0.07, 0.48), Vector3(0, 0.47, 0), paint2, true)
	BuildKit.box(hive, Vector3(0.44, 0.02, 0.14), Vector3(0, 0.45, 0.3), wood, false, Vector3(-12, 0, 0))
	BuildKit.box(hive, Vector3(0.3, 0.02, 0.01), Vector3(0, 0.495, 0.242), dark, false)
	# Zargen
	var top := 0.5
	var floors := 2 if open else 2 + (idx % 2)
	for z in floors:
		var yy := top + 0.135
		BuildKit.box(hive, Vector3(0.5, 0.25, 0.46), Vector3(0, yy, 0), paint if z % 2 == 0 else paint2, true)
		for sx: float in [-1.0, 1.0]:
			BuildKit.box(hive, Vector3(0.012, 0.035, 0.16), Vector3(sx * 0.252, yy + 0.04, 0), dark, false)
		BuildKit.box(hive, Vector3(0.505, 0.008, 0.465), Vector3(0, top + 0.27, 0), PlaceDetail.col(Color(0.3, 0.24, 0.16)), false)
		top += 0.27
	if open:
		# Rähmchen gezogen, schräg herausstehend, Geflecht
		for f in 6:
			var fr := Node3D.new()
			fr.position = Vector3(-0.2 + f * 0.08, top + 0.08, 0)
			fr.rotation_degrees = Vector3(0, 0, randf_range(-14, 14))
			hive.add_child(fr)
			BuildKit.box(fr, Vector3(0.02, 0.26, 0.42), Vector3.ZERO, PlaceDetail.col(Color(0.62, 0.48, 0.22), 0.6), false)
		var alien := PlaceKit.mat("alien")
		for f in 9:
			BuildKit.cylinder(hive, 0.015, randf_range(0.4, 0.75), Vector3(randf_range(-0.2, 0.2), top + 0.3, randf_range(-0.18, 0.18)), alien, false,
					Vector3(randf_range(-45, 45), 0, randf_range(-45, 45)), 0.003, 5)
		for f in 4:
			BuildKit.sphere(hive, randf_range(0.05, 0.09), Vector3(randf_range(-0.2, 0.2), top + 0.03, randf_range(-0.2, 0.2)), alien, Vector3(1.2, 0.6, 1.0), 7)
		# Deckel liegt schräg am Bock
		BuildKit.box(hive, Vector3(0.58, 0.05, 0.54), Vector3(0.48, 0.28, 0.05), PlaceKit.mat("tin"), false, Vector3(0, 25, 62))
		# tote Bienen vor dem Flugloch
		var bee := PlaceDetail.col(Color(0.12, 0.09, 0.03), 0.8)
		for b in 14:
			BuildKit.sphere(hive, 0.007, Vector3(randf_range(-0.35, 0.35), 0.012 - hive.position.y + PlaceKit.ground(hive.get_parent() as Node3D, hive.position.x, hive.position.z), randf_range(0.35, 0.8)),
					bee, Vector3(0.7, 0.6, 1.4), 4)
	else:
		# Blechdeckel mit Überstand, Stein darauf
		BuildKit.box(hive, Vector3(0.56, 0.06, 0.52), Vector3(0, top + 0.03, 0), PlaceKit.mat("tin"), true)
		BuildKit.box(hive, Vector3(0.58, 0.012, 0.54), Vector3(0, top + 0.066, 0), PlaceKit.mat("tin"), false)
		BuildKit.sphere(hive, 0.1, Vector3(0.05, top + 0.12, -0.05), PlaceKit.mat("stone"), Vector3(1.3, 0.7, 1.0), 7)


## Christian 14.12.: das typisch bayerische Bienenhaus – offener Stand mit Pultdach, vorn bunt bemalte Flugbretter
## in zwei Reihen (Herz, Sonne, Kreuz, Raute …), darunter die Fluglöcher. Hinter einem Brett quillt das Geflecht hervor.
## Daneben Strohkörbe auf einem Brett, Bienentränke, Wildbienen-Hotel, Staketenzaun mit Tor, Schild „Achtung Bienen“.
static func _imkerei_stand(root: Node3D) -> void:
	var wood := PlaceKit.mat("wood_old")
	var st := Node3D.new()
	st.name = "BeeStand"
	st.position = PlaceKit.on_ground(root, 6.8, 1.5)
	st.rotation_degrees.y = -90.0   # Front nach Westen, zu den Kästen
	root.add_child(st)
	var w := 3.6
	var d := 1.3
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(st, Vector3(0.12, 2.1, 0.12), Vector3(sx * w * 0.5, 1.05, -d * 0.5), wood, true)
		BuildKit.box(st, Vector3(0.12, 2.35, 0.12), Vector3(sx * w * 0.5, 1.17, d * 0.5), wood, true)
	BuildKit.box(st, Vector3(w + 0.12, 1.9, 0.04), Vector3(0, 1.05, -d * 0.5 - 0.04), PlaceKit.mat("wood"), true)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(st, Vector3(0.04, 2.0, d), Vector3(sx * (w * 0.5 + 0.06), 1.1, 0), PlaceKit.mat("wood"), true)
	BuildKit.box(st, Vector3(w + 0.8, 0.06, d + 0.8), Vector3(0, 2.28, 0.15), PlaceKit.mat("shingles"), true, Vector3(-10, 0, 0))
	BuildKit.box(st, Vector3(w + 0.1, 0.06, d), Vector3(0, 0.45, 0), wood, true)
	BuildKit.box(st, Vector3(w + 0.1, 0.06, d), Vector3(0, 1.3, 0), wood, true)
	# Flugbretter: zwei Reihen à fünf, bunt bemalt mit Zeichen, Flugloch und Anflugbrett
	const COLS := [Color(0.2, 0.35, 0.65), Color(0.7, 0.15, 0.12), Color(0.85, 0.7, 0.15), Color(0.2, 0.5, 0.3), Color(0.85, 0.85, 0.78)]
	const SIGNS := ["♥", "☼", "✝", "◆", "✿", "★", "☽", "♥", "✝", "☼"]
	var dark := PlaceDetail.col(Color(0.04, 0.03, 0.02), 1.0)
	for row in 2:
		for i in 5:
			var idx := row * 5 + i
			var x := -w * 0.5 + 0.36 + i * 0.72
			var y := 0.48 + row * 0.85
			var c: Color = COLS[(idx + row) % 5]
			BuildKit.box(st, Vector3(0.66, 0.75, 0.03), Vector3(x, y + 0.38, d * 0.5), PlaceDetail.col(c.lerp(Color(0.6, 0.6, 0.58), 0.3), 0.85), true)
			var lbl := Label3D.new()
			lbl.shaded = true   # bemalt, leuchtet nachts nicht
			lbl.text = SIGNS[idx]
			lbl.font_size = 96
			lbl.pixel_size = 0.0028
			lbl.modulate = Color(0.95, 0.92, 0.82) if c.get_luminance() < 0.5 else Color(0.25, 0.12, 0.08)
			lbl.outline_size = 0
			lbl.shaded = true
			lbl.position = Vector3(x, y + 0.48, d * 0.5 + 0.018)
			st.add_child(lbl)
			BuildKit.box(st, Vector3(0.18, 0.02, 0.01), Vector3(x, y + 0.12, d * 0.5 + 0.017), dark, false)
			BuildKit.box(st, Vector3(0.3, 0.015, 0.1), Vector3(x, y + 0.1, d * 0.5 + 0.06), wood, false, Vector3(-10, 0, 0))
	# hinter einem Brett quillt das Geflecht hervor (oben, zweites von links)
	var alien := PlaceKit.mat("alien")
	var gx := -w * 0.5 + 0.36 + 0.72
	for f in 10:
		BuildKit.cylinder(st, 0.012, randf_range(0.3, 0.7), Vector3(gx + randf_range(-0.25, 0.25), 1.6 + randf_range(-0.2, 0.3), d * 0.5 + 0.05), alien, false,
				Vector3(randf_range(40, 100), 0, randf_range(-50, 50)), 0.002, 5)
	BuildKit.box(st, Vector3(0.66, 0.4, 0.03), Vector3(gx + 0.05, 1.05, d * 0.5 + 0.2), PlaceDetail.col(Color(0.5, 0.15, 0.12).lerp(Color(0.6, 0.6, 0.58), 0.3)), false,
			Vector3(-70, 8, 0))
	# Strohkörbe (alte Bienenkörbe) auf dem Brett der Hütte, Bienentränke, Wildbienen-Hotel
	var straw := PlaceDetail.col(Color(0.72, 0.6, 0.35), 1.0)
	var band := PlaceDetail.col(Color(0.45, 0.35, 0.2), 1.0)
	var sp := PlaceKit.on_ground(root, -3.6, -3.2)
	BuildKit.box(root, Vector3(1.6, 0.05, 0.45), sp + Vector3(0, 0.6, 0), wood, true)
	for sx: float in [-0.5, 0.5]:
		BuildKit.box(root, Vector3(0.08, 0.6, 0.08), sp + Vector3(sx * 1.4, 0.3, 0), wood, false)
	for k in 3:
		var kp := sp + Vector3(-0.5 + k * 0.5, 0.625, 0)
		var skep := BuildKit.lathe(root, PackedVector2Array([Vector2(0, 0), Vector2(0.2, 0), Vector2(0.21, 0.1), Vector2(0.19, 0.22), Vector2(0.14, 0.31),
				Vector2(0.06, 0.36), Vector2(0, 0.37)]), kp, straw, 14)
		skep.rotation_degrees.y = k * 25.0
		for r in 5:
			var ry := 0.04 + r * 0.065
			var rr: float = [0.205, 0.21, 0.2, 0.17, 0.12][r]
			BuildKit.cylinder(root, rr + 0.006, 0.012, kp + Vector3(0, ry, 0), band, false, Vector3.ZERO, -1.0, 14)
		BuildKit.box(root, Vector3(0.06, 0.03, 0.01), kp + Vector3(0, 0.03, 0.2), PlaceDetail.col(Color(0.04, 0.03, 0.02)), false)
	var tp := PlaceKit.on_ground(root, 1.5, 9.0)
	PlaceDetail.barrel(root, tp, "wood")
	for k in 6:
		BuildKit.cylinder(root, 0.03, 0.02, tp + Vector3(randf_range(-0.2, 0.2), 0.86, randf_range(-0.2, 0.2)), PlaceDetail.col(Color(0.7, 0.55, 0.35)), false, Vector3.ZERO, -1.0, 8)
	var hp := PlaceKit.on_ground(root, -7.0, 0.5)
	BuildKit.box(root, Vector3(0.08, 1.2, 0.08), hp + Vector3(0, 0.6, 0), wood, true)
	var hotel := Node3D.new()
	hotel.position = hp + Vector3(0, 1.35, 0)
	hotel.rotation_degrees.y = 80.0
	root.add_child(hotel)
	BuildKit.box(hotel, Vector3(0.5, 0.4, 0.2), Vector3(0, 0, -0.02), wood, false)
	BuildKit.box(hotel, Vector3(0.62, 0.04, 0.3), Vector3(0, 0.24, 0), PlaceKit.mat("shingles"), false, Vector3(-10, 0, 0))
	var logs := PlaceKit.mat("logs")
	for k in 10:
		var lx := -0.18 + (k % 5) * 0.09
		var ly := -0.09 + (k / 5) * 0.18
		BuildKit.cylinder(hotel, 0.042, 0.16, Vector3(lx, ly, 0.0), logs, false, Vector3(90, 0, 0), -1.0, 8)
		for h in 3:
			BuildKit.cylinder(hotel, 0.006, 0.01, Vector3(lx + (h - 1) * 0.018, ly + (h % 2) * 0.012, 0.081), PlaceDetail.col(Color(0.05, 0.04, 0.03)), false,
					Vector3(90, 0, 0), -1.0, 5)
	# Staketenzaun mit Tor an der Wegseite, Schild „Achtung Bienen“
	var stake := PlaceKit.mat("wood_old")
	for k in 28:
		var t := float(k) / 27.0
		var fx := lerpf(-8.5, 8.5, t)
		if absf(fx - 0.5) < 0.6:
			continue
		var fp := PlaceKit.on_ground(root, fx, 11.0)
		BuildKit.box(root, Vector3(0.05, 1.0, 0.025), fp + Vector3(0, 0.5, 0), stake, false, Vector3(0, 0, randf_range(-3, 3)))
	for ly: float in [0.35, 0.8]:
		for seg in 2:
			var x0 := -8.5 if seg == 0 else 1.1
			var x1 := -0.1 if seg == 0 else 8.5
			var a := PlaceKit.on_ground(root, x0, 10.95, ly)
			var b := PlaceKit.on_ground(root, x1, 10.95, ly)
			BuildKit.beam_between(root, a, b, 0.045, stake)
	var gate := Node3D.new()
	gate.position = PlaceKit.on_ground(root, -0.1, 10.98)
	gate.rotation_degrees.y = -55.0
	root.add_child(gate)
	for k in 6:
		BuildKit.box(gate, Vector3(0.05, 0.95, 0.025), Vector3(0.1 + k * 0.2, 0.5, 0), stake, false)
	for ly: float in [0.3, 0.75]:
		BuildKit.box(gate, Vector3(1.15, 0.05, 0.03), Vector3(0.6, ly, -0.03), stake, false)
	PlaceDetail.sign(root, "Achtung Bienen!\nBitte Abstand halten", PlaceKit.on_ground(root, 2.0, 11.03, 1.0), Vector2(0.5, 0.25), 0.0,
			Color(0.95, 0.85, 0.2), Color(0.1, 0.08, 0.05), 22)


## Picknickplatz von damals auf der Bank: Stefanies rot-weiß karierte Decke, ein Becher, ein Kranz aus vertrockneten Wiesenblumen und das
## offene Etui. Auf dem Rot sieht man die Mundharmonika schon vom Weg aus (Christian 01.01.2027).
static func _harmonica_stage(bench: Node3D) -> void:
	var s := Node3D.new()
	s.name = "Picnic"
	s.position = Vector3(0.38, 0.475, 0.0)
	bench.add_child(s)
	var red := PlaceDetail.col(Color(0.62, 0.05, 0.05), 0.95)
	var white := PlaceDetail.col(Color(0.84, 0.8, 0.74), 0.95)
	# Decke: Karos aus 7 × 5 Feldern, vorn hängt sie über die Kante
	for i in 7:
		for k in 5:
			BuildKit.box(s, Vector3(0.0805, 0.012, 0.0705), Vector3(-0.24 + i * 0.08, 0.006, -0.14 + k * 0.07), red if (i + k) % 2 == 0 else white, false)
		for k in 3:
			BuildKit.box(s, Vector3(0.0805, 0.0705, 0.008), Vector3(-0.24 + i * 0.08, -0.028 - k * 0.07, -0.182 - 0.004 * k), red if (i + k) % 2 == 1 else white, false, Vector3(-4 + (i % 3) * 2, 0, 0))
	# Etui: aufgeklappt, innen heller Filz; die Mundharmonika liegt davor
	var tin := PlaceDetail.col(Color(0.16, 0.2, 0.3), 0.4, 0.4)
	var felt := PlaceDetail.col(Color(0.75, 0.68, 0.5), 1.0)
	BuildKit.box(s, Vector3(0.15, 0.02, 0.05), Vector3(0.08, 0.022, 0.07), tin, false, Vector3(0, -8, 0))
	BuildKit.box(s, Vector3(0.14, 0.004, 0.04), Vector3(0.08, 0.033, 0.07), felt, false, Vector3(0, -8, 0))
	BuildKit.box(s, Vector3(0.15, 0.05, 0.012), Vector3(0.084, 0.05, 0.1), tin, false, Vector3(18, -8, 0))
	# Emaillebecher
	var enamel := PlaceDetail.col(Color(0.9, 0.9, 0.86), 0.25)
	BuildKit.cylinder(s, 0.036, 0.075, Vector3(-0.19, 0.05, 0.05), enamel, false, Vector3.ZERO, 0.04, 14)
	BuildKit.cylinder(s, 0.0405, 0.005, Vector3(-0.19, 0.088, 0.05), PlaceDetail.col(Color(0.1, 0.16, 0.42), 0.3), false, Vector3.ZERO, -1.0, 14)
	# Blumenkranz
	for k in 16:
		var a := TAU * k / 16.0
		var p := Vector3(-0.1 + cos(a) * 0.062, 0.018, -0.07 + sin(a) * 0.055)
		BuildKit.cylinder(s, 0.004, 0.04, p, PlaceDetail.col(Color(0.34, 0.32, 0.16), 1.0), false, Vector3(90, -rad_to_deg(a), 0), -1.0, 4)
		if k % 2 == 0:
			BuildKit.sphere(s, 0.011, p + Vector3(0, 0.006, 0), PlaceDetail.col([Color(0.8, 0.62, 0.2), Color(0.55, 0.35, 0.55), Color(0.82, 0.78, 0.68)][(k / 2) % 3], 1.0), Vector3(1, 0.7, 1), 6)
	var wind := WindReed.new()
	wind.name = "WindReed"
	s.add_child(wind)


static func _imkerei_details(root: Node3D, h: Node3D) -> void:
	var metal := PlaceKit.mat("metal")
	# Honigschleuder (Edelstahltrommel mit Kurbel) auf der Werkbank-Seite
	var ex := Node3D.new()
	ex.position = Vector3(2.35, 0.06, 0.4)
	h.add_child(ex)
	BuildKit.cylinder(ex, 0.3, 0.7, Vector3(0, 0.55, 0), PlaceDetail.col(Color(0.75, 0.76, 0.78), 0.3, 0.4), true, Vector3.ZERO, -1.0, 16)
	for k in 3:
		var a := TAU * k / 3.0
		BuildKit.cylinder(ex, 0.025, 0.25, Vector3(cos(a) * 0.26, 0.1, sin(a) * 0.26), metal, false, Vector3.ZERO, -1.0, 6)
	BuildKit.box(ex, Vector3(0.65, 0.04, 0.06), Vector3(0, 0.92, 0), metal, false)
	BuildKit.box(ex, Vector3(0.04, 0.18, 0.04), Vector3(0.3, 1.02, 0), metal, false)
	BuildKit.cylinder(ex, 0.02, 0.12, Vector3(0.36, 1.1, 0), PlaceDetail.col(Color(0.1, 0.1, 0.1)), false, Vector3(0, 0, 90), -1.0, 6)
	BuildKit.cylinder(ex, 0.03, 0.08, Vector3(0, 0.25, 0.3), metal, false, Vector3(90, 0, 0), -1.0, 6)
	# Rähmchen-Stapel, Smoker, Gläser, Wachsblöcke
	for k in 6:
		var f := Node3D.new()
		f.position = Vector3(1.55 + (k % 3) * 0.02, 0.86 + k * 0.03, -1.45)
		f.rotation_degrees.y = (k % 2) * 6.0
		h.add_child(f)
		BuildKit.box(f, Vector3(0.45, 0.025, 0.25), Vector3.ZERO, PlaceKit.mat("wood"), false)
		BuildKit.box(f, Vector3(0.4, 0.01, 0.2), Vector3(0, 0.014, 0), PlaceDetail.col(Color(0.75, 0.6, 0.25), 0.5), false)
	var smoker := Node3D.new()
	smoker.position = Vector3(1.0, 0.81, -1.45)
	h.add_child(smoker)
	BuildKit.cylinder(smoker, 0.06, 0.2, Vector3(0, 0.1, 0), PlaceDetail.col(Color(0.4, 0.38, 0.35), 0.4, 0.8), false, Vector3.ZERO, -1.0, 10)
	BuildKit.lathe(smoker, PackedVector2Array([Vector2(0.06, 0), Vector2(0.03, 0.06), Vector2(0.012, 0.1), Vector2(0, 0.1)]), Vector3(0, 0.2, 0), metal, 10)
	BuildKit.box(smoker, Vector3(0.1, 0.04, 0.16), Vector3(-0.1, 0.1, 0), PlaceKit.mat("cloth"), false, Vector3(0, 0, 20))
	PlaceDetail.clutter(h, Vector3(-1.4, 1.52, -1.6), Vector2(2.2, 0.36), 401, 5, ["jars"])
	PlaceDetail.clutter(h, Vector3(-1.4, 1.02, -1.6), Vector2(2.2, 0.36), 402, 4, ["jars", "boxes"])
	for k in 3:
		BuildKit.box(h, Vector3(0.14, 0.08, 0.1), Vector3(-0.3 - k * 0.16, 1.06 + (k % 2) * 0.0, -1.55), PlaceDetail.col(Color(0.85, 0.7, 0.3), 0.6), false, Vector3(0, k * 10.0, 0))
	# Imkerhut mit Schleier und Handschuhe am Haken neben der Tür
	BuildKit.box(h, Vector3(0.04, 0.04, 0.1), Vector3(1.4, 1.75, 1.88), metal, false)
	BuildKit.cylinder(h, 0.2, 0.02, Vector3(1.4, 1.62, 1.82), PlaceDetail.col(Color(0.9, 0.88, 0.8), 0.8), false, Vector3(70, 0, 0), -1.0, 14)
	var veil := BuildKit.color_mat(Color(0.15, 0.15, 0.15, 0.55), 0.9)
	veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil.cull_mode = BaseMaterial3D.CULL_DISABLED
	BuildKit.cylinder(h, 0.17, 0.35, Vector3(1.4, 1.42, 1.86), veil, false, Vector3(70, 0, 0), 0.2, 14)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(h, Vector3(0.1, 0.28, 0.05), Vector3(1.7 + sx * 0.07, 1.45, 1.9), PlaceDetail.col(Color(0.85, 0.75, 0.55), 0.9), false, Vector3(0, 0, sx * 6.0))
	PlaceDetail.sign(h, "Schleudern:\nSa 14.11.\n— 38 Gläser —\nKasten 3 + 6:\nSIEHE NOTIZ", Vector3(-2.95, 1.5, 0.5), Vector2(0.35, 0.45), 90.0, Color(0.95, 0.93, 0.85), Color(0.2, 0.15, 0.1), 22)
	PlaceDetail.lamp(h, Vector3(0, 2.4, 0), "hanging", false, 0.0, Color(1.0, 0.85, 0.6), 1.2, 7.0, 1.7)
	PlaceDetail.cobweb(h, Vector3(-2.9, 2.4, -1.9), Vector3(1, 0, 0), Vector3(0, 0, 1), 0.4)
	_imkerei_stand(root)
	# Schubkarre, Bank, Schild am Weg, verblühtes Beet
	var wb := Node3D.new()
	wb.position = PlaceKit.on_ground(root, 4.2, -2.5)
	wb.rotation_degrees.y = 30.0
	root.add_child(wb)
	BuildKit.lathe(wb, PackedVector2Array([Vector2(0, 0), Vector2(0.3, 0.0), Vector2(0.42, 0.3), Vector2(0.4, 0.3), Vector2(0.28, 0.02), Vector2(0, 0.02)]), Vector3(0, 0.3, 0), PlaceKit.mat("rust"), 12).scale = Vector3(1.0, 1.0, 1.5)
	BuildKit.cylinder(wb, 0.16, 0.06, Vector3(0, 0.16, 0.75), PlaceDetail.col(Color(0.08, 0.08, 0.08)), false, Vector3(0, 0, 90), -1.0, 12)
	for sx: float in [-1.0, 1.0]:
		BuildKit.beam_between(wb, Vector3(sx * 0.05, 0.16, 0.76), Vector3(sx * 0.28, 0.58, -0.95), 0.03, PlaceKit.mat("wood_old"))
		BuildKit.box(wb, Vector3(0.03, 0.3, 0.03), Vector3(sx * 0.22, 0.15, -0.35), metal, false)
	var bench := Node3D.new()
	bench.name = "HoneyBench"
	bench.position = PlaceKit.on_ground(root, -1.75, -3.5)
	bench.rotation_degrees.y = 180.0   # Lehne zur Hauswand (man saß mit dem Gesicht zur Wand)
	root.add_child(bench)
	PlaceDetail.pew(bench, Vector3.ZERO, 1.6, "wood_old", false)
	_harmonica_stage(bench)
	var sp := PlaceKit.on_ground(root, -6.5, 6.5)
	BuildKit.box(root, Vector3(0.1, 1.5, 0.1), sp + Vector3(0, 0.75, 0), PlaceKit.mat("wood_old"), true)
	PlaceDetail.sign(root, "Honig ab Hof\n€ 6,– / Glas\nKasse des Vertrauens", sp + Vector3(0, 1.3, 0.06), Vector2(0.6, 0.36), 0.0, Color(0.95, 0.85, 0.35), Color(0.25, 0.15, 0.05), 30)
	BuildKit.box(root, Vector3(0.25, 0.2, 0.18), sp + Vector3(0, 0.9, 0.1), PlaceKit.mat("tin"), false)
	for k in 12:
		var p := PlaceKit.on_ground(root, 3.0 + (k % 4) * 0.5, -4.5 + (k / 4) * 0.5)
		BuildKit.cylinder(root, 0.006, 0.45, p + Vector3(0, 0.22, 0), PlaceDetail.col(Color(0.35, 0.3, 0.15), 1.0), false, Vector3(randf_range(-15, 15), 0, randf_range(-15, 15)), 0.003, 4)
		BuildKit.sphere(root, 0.03, p + Vector3(0, 0.45, 0), PlaceDetail.col(Color(0.3, 0.22, 0.12), 1.0), Vector3.ONE, 5)
	BuildKit.box(root, Vector3(2.2, 0.15, 1.7), PlaceKit.on_ground(root, 3.75, -3.75, 0.0), PlaceKit.mat("wood_old"), false)
	PlaceDetail.litter(root, Vector3(0, 0, 2.0), 7.0, 455, 70, ["leaf", "leaf", "twig"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z) + 0.02)
