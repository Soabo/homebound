class_name FerienlagerWaldfuchs
extends RefCounted
## Ferienlager Waldfuchs (Christian 14.12.2026: „neu und mit Liebe gestalten“).
## Ein Zeltlager-Gelände des Kreisjugendrings am Fuchsweiher, für den Winter zugesperrt – und doch sind alle Betten
## frisch bezogen. Eingangstor mit geschnitztem Fuchs, Appellplatz mit Fahnenmast und Wimpelkette, Speisehütte mit
## Veranda, Essensglocke und Küche (Funde Tent/Food/Batteries wie bisher), fünf Schlafhütten mit Tiernamen
## (Cabin_0..4: Bettwäsche in 0 und 4, Kinderbild in 2), Waschhaus, Plumpsklos, Lagerfeuer-Rund mit Marterpfahl-Totem,
## Spielplatz, Volleyballfeld, Bogenschießstand, Tischtennis, Kanus und Badesteg am Weiher, Schnitzeljagd-Pfeile.
## Lokal: Ortsmitte = Appellplatz, Lagerweg kommt von Osten (+x), der Fuchsweiher liegt im Südosten.

const CABIN_R := 15.0
const CABIN_CENTER := Vector2(-1.0, 0.0)
const CABINS := [
	["Fuchsbau", -110.0, Color(0.85, 0.42, 0.12)],
	["Dachsbau", -75.0, Color(0.35, 0.35, 0.38)],
	["Eulennest", -40.0, Color(0.55, 0.4, 0.25)],
	["Hirschsprung", -5.0, Color(0.6, 0.35, 0.2)],
	["Igelhöhle", 30.0, Color(0.45, 0.35, 0.3)],
]


static func build(root: Node3D) -> void:
	_grounds(root)
	_gate(root, Vector3(15.0, 0, 4.0))
	_assembly(root)
	var canteen := _canteen(root)
	for i in CABINS.size():
		_cabin(root, i)
	_washhouse(root, Vector3(-13.5, 0, -14.0))
	_campfire(root, Vector3(7.0, 0, -4.5))
	_playground(root, Vector3(21.5, 0, 9.5))
	_volleyball(root, Vector3(15.0, 0, -13.5))
	_archery(root, Vector3(-21.0, 0, -3.0))
	_table_tennis(root, Vector3(-5.0, 0, -4.5))
	_lake(root)
	_traces(root, canteen)


static func _g(root: Node3D, x: float, z: float) -> float:
	return PlaceKit.ground(root, x, z)


static func _cabin_pos(i: int) -> Vector2:
	var a := deg_to_rad(float(CABINS[i][1]))
	return CABIN_CENTER + Vector2(sin(a), cos(a)) * CABIN_R


# --- Boden: Appellplatz, Wege aus Kies -------------------------------------------------------------------

static func _grounds(root: Node3D) -> void:
	var gravel := PlaceKit.mat("gravel")
	PlaceDetail.ground_patch(root, Rect2(-6.5, -6.0, 13.0, 11.0), gravel, 0.03, 1.5, "Appellplatz")
	# Kieswege: Tor -> Platz -> Speisehütte, Platz -> Waschhaus, Platz -> Weiher
	for seg: Array in [[Vector2(14.0, 4.0), Vector2(5.5, 1.0)], [Vector2(0.0, -6.0), Vector2(0.0, -9.0)],
			[Vector2(-6.0, -5.0), Vector2(-12.0, -11.0)], [Vector2(6.0, 4.0), Vector2(20.0, 18.0)], [Vector2(20.0, 18.0), Vector2(25.0, 22.0)]]:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var d := b - a
		var n := int(ceil(d.length() / 1.5))
		for i in n:
			var p := a + d * (i + 0.5) / n
			BuildKit.box(root, Vector3(1.4, 0.04, d.length() / n + 0.05), Vector3(p.x, _g(root, p.x, p.y) + 0.02, p.y), gravel, false,
					Vector3(0, rad_to_deg(atan2(d.x, d.y)), 0))
	# Steineinfassung um den Appellplatz
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for k in 34:
		var t := k / 34.0
		var p: Vector2
		if t < 0.25:
			p = Vector2(-6.5 + t * 4.0 * 13.0, -6.0)
		elif t < 0.5:
			p = Vector2(6.5, -6.0 + (t - 0.25) * 4.0 * 11.0)
		elif t < 0.75:
			p = Vector2(6.5 - (t - 0.5) * 4.0 * 13.0, 5.0)
		else:
			p = Vector2(-6.5, 5.0 - (t - 0.75) * 4.0 * 11.0)
		if p.distance_to(Vector2(5.5, 1.0)) < 1.4 or p.distance_to(Vector2(0.0, -6.0)) < 1.0 or p.distance_to(Vector2(-6.0, -5.5)) < 1.0 or p.distance_to(Vector2(6.0, 4.5)) < 1.0:
			continue
		BuildKit.sphere(root, rng.randf_range(0.12, 0.2), Vector3(p.x, _g(root, p.x, p.y) + 0.06, p.y), PlaceKit.mat("stone"), Vector3(1.3, 0.6, 1.0), 6)


# --- Eingangstor --------------------------------------------------------------------------------------

## Tor aus zwei Rundholzpfosten mit Querbalken, geschnitztes Schild mit Fuchskopf; Infotafel „Saison beendet“, Lagerplan.
static func _gate(root: Node3D, at: Vector3) -> void:
	var g := Node3D.new()
	g.name = "Gate"
	g.position = PlaceKit.on_ground(root, at.x, at.z)
	g.rotation_degrees.y = 90.0     # Schild zeigt nach Osten (Ankommende)
	root.add_child(g)
	var bark := PlaceKit.mat("bark")
	var wood := PlaceKit.mat("wood_old")
	for sx: float in [-1.0, 1.0]:
		BuildKit.cylinder(g, 0.17, 4.2, Vector3(sx * 2.2, 2.1, 0), bark, true, Vector3.ZERO, 0.15, 10)
		BuildKit.cylinder(g, 0.1, 1.2, Vector3(sx * 2.2, 0.55, 0), PlaceKit.mat("stone_dark"), false, Vector3.ZERO, 0.2, 8)
		BuildKit.beam_between(g, Vector3(sx * 2.2, 3.0, 0), Vector3(sx * 1.4, 3.75, 0), 0.1, bark)
	BuildKit.cylinder(g, 0.16, 5.2, Vector3(0, 3.85, 0), bark, false, Vector3(0, 0, 90), -1.0, 10)
	# Schild: Brett mit ausgefräster Schrift, Fuchskopf in der Mitte (Dreiecke aus Brettchen)
	var board := Node3D.new()
	board.position = Vector3(0, 3.25, 0.05)
	g.add_child(board)
	BuildKit.box(board, Vector3(3.6, 0.55, 0.07), Vector3.ZERO, PlaceKit.mat("wood_h"), false)
	for sx: float in [-1.0, 1.0]:
		BuildKit.cylinder(board, 0.012, 0.35, Vector3(sx * 1.4, 0.42, 0), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 4)
	var lab := PlacesDay.label(board, "FERIENLAGER   WALDFUCHS", Vector3(0.0, 0.0, 0.04), 64, Color(0.18, 0.1, 0.04))
	lab.pixel_size = 0.0045
	var fox := PlaceDetail.col(Color(0.8, 0.38, 0.1), 0.7)
	var fox_n := Node3D.new()
	fox_n.position = Vector3(0, 0.55, 0.05)
	board.add_child(fox_n)
	BuildKit.box(fox_n, Vector3(0.42, 0.3, 0.05), Vector3(0, 0, 0), fox, false, Vector3(0, 0, 45))
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(fox_n, Vector3(0.14, 0.22, 0.05), Vector3(sx * 0.17, 0.22, 0), fox, false, Vector3(0, 0, -sx * 20.0))
		BuildKit.box(fox_n, Vector3(0.04, 0.04, 0.02), Vector3(sx * 0.08, 0.02, 0.035), PlaceKit.mat("dark"), false)
	BuildKit.box(fox_n, Vector3(0.18, 0.12, 0.051), Vector3(0, -0.18, 0.005), PlaceDetail.col(Color(0.95, 0.92, 0.85), 0.7), false, Vector3(0, 0, 45))
	# Kette quer über die Einfahrt (Saison zu), Vorhängeschloss
	PlaceDetail.cable(g, Vector3(-2.05, 0.8, 0.0), Vector3(2.05, 0.8, 0.0), 0.35, 0.015, Color(0.35, 0.33, 0.3))
	BuildKit.box(g, Vector3(0.07, 0.09, 0.03), Vector3(0, 0.42, 0), PlaceDetail.col(Color(0.6, 0.5, 0.2), 0.4, 0.8), false)
	# Infotafel mit Dach + Lagerplan
	var info := Node3D.new()
	info.position = Vector3(3.6, 0, 1.2)
	info.rotation_degrees.y = -15.0
	g.add_child(info)
	for sx: float in [-0.7, 0.7]:
		BuildKit.box(info, Vector3(0.1, 2.2, 0.1), Vector3(sx, 1.1, 0), wood, true)
	BuildKit.box(info, Vector3(1.7, 0.05, 0.6), Vector3(0, 2.28, 0), PlaceKit.mat("shingles"), false, Vector3(18, 0, 0))
	PlaceDetail.sign(info, "SAISON 2026 BEENDET\n\nDanke für einen wunderbaren Sommer!\nWir sehen uns im Juli wieder.\n\nEuer Betreuerteam\nKreisjugendring Freyung-Grafenau", Vector3(-0.32, 1.5, 0.06), Vector2(0.62, 0.8), 0.0, Color(0.93, 0.9, 0.8), Color(0.1, 0.1, 0.1), 16)
	_camp_map(info, Vector3(0.38, 1.5, 0.06))


## Gemalter Lagerplan auf der Infotafel: Weiher, Hütten, Feuerplatz, „Du bist hier“.
static func _camp_map(parent: Node3D, pos: Vector3) -> void:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	BuildKit.box(n, Vector3(0.6, 0.8, 0.012), Vector3.ZERO, PlaceDetail.col(Color(0.78, 0.86, 0.7), 0.8), false)
	BuildKit.cylinder(n, 0.14, 0.004, Vector3(0.17, -0.26, 0.008), PlaceDetail.col(Color(0.35, 0.55, 0.8), 0.6), false, Vector3(90, 0, 0), -1.0, 14)
	for i in CABINS.size():
		var p := _cabin_pos(i) / 60.0
		BuildKit.box(n, Vector3(0.04, 0.04, 0.004), Vector3(p.x, -p.y, 0.009), PlaceDetail.col(CABINS[i][2] as Color, 0.6), false)
	BuildKit.box(n, Vector3(0.12, 0.06, 0.004), Vector3(0, 0.2, 0.009), PlaceDetail.col(Color(0.5, 0.3, 0.15), 0.6), false)
	BuildKit.cylinder(n, 0.025, 0.004, Vector3(0.12, 0.08, 0.009), PlaceDetail.col(Color(0.85, 0.3, 0.1), 0.6), false, Vector3(90, 0, 0), -1.0, 8)
	BuildKit.cylinder(n, 0.018, 0.004, Vector3(0.25, -0.07, 0.01), PlaceDetail.col(Color(0.85, 0.1, 0.1), 0.5), false, Vector3(90, 0, 0), -1.0, 8)
	var l := PlacesDay.label(n, "LAGERPLAN\n\n\n\n\n\n\n● Du bist hier", Vector3(0, 0.02, 0.012), 20, Color(0.15, 0.15, 0.1))
	l.pixel_size = 0.0018


# --- Appellplatz ------------------------------------------------------------------------------------

## Fahnenmast mit Lagerfahne (Fuchs auf Grün, ausgefranst), Seil schlägt im Wind; Wimpelkette zur Speisehütte;
## Morgenrunde-Bank, Glocke am Pfosten, Tafel mit dem Tagesprogramm.
static func _assembly(root: Node3D) -> void:
	var fp := PlaceKit.on_ground(root, 0.0, -0.5)
	var mast := Node3D.new()
	mast.name = "FlagPole"
	mast.position = fp
	root.add_child(mast)
	var white := PlaceKit.mat("white")
	BuildKit.box(mast, Vector3(0.6, 0.25, 0.6), Vector3(0, 0.12, 0), PlaceKit.mat("concrete"), true)
	BuildKit.cylinder(mast, 0.07, 9.0, Vector3(0, 4.6, 0), white, true, Vector3.ZERO, 0.04, 10)
	BuildKit.sphere(mast, 0.09, Vector3(0, 9.15, 0), PlaceDetail.col(Color(0.8, 0.65, 0.2), 0.3, 0.8), Vector3.ONE, 8)
	PlaceDetail.cable(mast, Vector3(0.06, 9.0, 0), Vector3(0.08, 1.2, 0), 0.0, 0.006, Color(0.85, 0.85, 0.8))
	BuildKit.box(mast, Vector3(0.03, 0.15, 0.08), Vector3(0.09, 1.1, 0), PlaceKit.mat("metal"), false)
	# Fahne auf halbmast, unten ausgefranst
	var flag := Node3D.new()
	flag.position = Vector3(0.05, 5.4, 0)
	mast.add_child(flag)
	var green := PlaceDetail.col(Color(0.18, 0.38, 0.22), 0.9)
	var orange := PlaceDetail.col(Color(0.85, 0.42, 0.12), 0.9)
	BuildKit.box(flag, Vector3(1.4, 0.9, 0.01), Vector3(0.72, -0.45, 0), green, false, Vector3(0, 0, -4))
	BuildKit.box(flag, Vector3(0.34, 0.24, 0.012), Vector3(0.72, -0.42, 0), orange, false, Vector3(0, 0, 45))
	for k in 5:
		BuildKit.box(flag, Vector3(0.16, 0.12 + (k % 3) * 0.06, 0.01), Vector3(0.2 + k * 0.27, -0.95 - (k % 2) * 0.05, 0), green, false, Vector3(0, 0, k * 9.0 - 18.0))
	# Wimpelkette vom Mast zur Speisehütte und zum Tor
	for target: Vector3 in [PlaceKit.on_ground(root, 0.0, -9.0, 3.3) - fp, PlaceKit.on_ground(root, 13.0, 4.0, 3.2) - fp]:
		var a := Vector3(0, 7.6, 0)
		PlaceDetail.cable(mast, a, target, 1.0, 0.004, Color(0.8, 0.8, 0.75))
		for k in 14:
			var t := (k + 0.5) / 14.0
			var p := a.lerp(target, t) - Vector3(0, sin(t * PI) * 1.0, 0)
			var c := [Color(0.8, 0.2, 0.15), Color(0.95, 0.75, 0.2), Color(0.2, 0.5, 0.8), Color(0.25, 0.6, 0.3)][k % 4] as Color
			var tri := BuildKit.box(mast, Vector3(0.16, 0.22, 0.008), p - Vector3(0, 0.1, 0), PlaceDetail.col(c, 0.9), false)
			tri.rotation = Vector3(0, atan2(target.x - a.x, target.z - a.z) + PI * 0.5, PI * 0.25 * (1 if k % 2 == 0 else -1) * 0.2)
	# Glocke am Pfosten (Morgenrunde)
	var bp := PlaceKit.on_ground(root, 4.0, -4.6)
	BuildKit.box(root, Vector3(0.15, 2.4, 0.15), bp + Vector3(0, 1.2, 0), PlaceKit.mat("wood_old"), true)
	BuildKit.box(root, Vector3(0.6, 0.1, 0.12), bp + Vector3(0.25, 2.3, 0), PlaceKit.mat("wood_old"), false)
	BuildKit.lathe(root, PackedVector2Array([Vector2(0, 0.2), Vector2(0.06, 0.19), Vector2(0.09, 0.1), Vector2(0.12, 0.0), Vector2(0.1, 0.0), Vector2(0.0, 0.0)]),
			bp + Vector3(0.42, 2.0, 0), PlaceDetail.col(Color(0.55, 0.42, 0.18), 0.35, 0.8), 14)
	PlaceDetail.cable(root, bp + Vector3(0.42, 2.27, 0), bp + Vector3(0.42, 2.15, 0), 0.0, 0.01, Color(0.3, 0.3, 0.3))
	PlaceDetail.cable(root, bp + Vector3(0.42, 2.0, 0), bp + Vector3(0.42, 1.2, 0.05), 0.0, 0.006, Color(0.6, 0.5, 0.35))
	# Tafel mit dem Programm des letzten Tages
	var tafel := Node3D.new()
	tafel.name = "DayBoard"
	tafel.position = PlaceKit.on_ground(root, -1.9, -5.5)   # stand mitten in der Tischtennisplatte (Christian 27.12.)
	tafel.rotation_degrees.y = 8.0
	root.add_child(tafel)
	for sx: float in [-0.55, 0.55]:
		BuildKit.box(tafel, Vector3(0.08, 1.9, 0.08), Vector3(sx, 0.95, 0), PlaceKit.mat("wood_old"), true)
	PlaceDetail.sign(tafel, "HEUTE – ABSCHLUSSTAG\n\n8:00  Morgenrunde am Mast\n9:00  Packen & Hütten aufräumen\n11:00 Schnitzeljagd (Füchse gegen Eulen)\n15:00 Eltern kommen\n20:00 Abschlussfeuer\n\nNicht vergessen: Taschenlampen!", Vector3(0, 1.35, 0.05), Vector2(1.05, 0.85), 0.0, Color(0.12, 0.15, 0.12), Color(0.93, 0.93, 0.88), 16)
	# Bank für die Morgenrunde
	for k in 2:
		var p := PlaceKit.on_ground(root, -3.5 + k * 7.0, 3.6)
		BuildKit.box(root, Vector3(2.2, 0.06, 0.32), p + Vector3(0, 0.45, 0), PlaceKit.mat("wood_old"), true)
		for sx: float in [-0.9, 0.9]:
			BuildKit.box(root, Vector3(0.08, 0.45, 0.3), p + Vector3(sx, 0.225, 0), PlaceKit.mat("wood_old"), false)


# --- Speisehütte --------------------------------------------------------------------------------------

## Speisehütte: größere Holzhütte mit Veranda, Essensglocke, Wochenplan; innen lange Tische, Küchenzeile mit Herd,
## Spüle, Töpfen, Geschirrstapeln, Kinderbilder-Pinnwand, Lagerausrüstung (Zelt-Fund).
static func _canteen(root: Node3D) -> Node3D:
	var c := PlaceKit.hut(root, "Canteen", Vector3(0, _g(root, 0, -14.0), -14.0), Vector2(12.0, 7.0), 2.8, 0.0, "wood", "gable", "shingles", 1.3, true)
	var wood := PlaceKit.mat("wood_old")
	# Veranda mit Dach auf Rundholzstützen, Geländer, Stufen
	BuildKit.box(c, Vector3(12.4, 0.1, 2.4), Vector3(0, -0.02, 4.7), PlaceKit.mat("wood_h"), true)
	for sx: float in [-5.9, -2.0, 2.0, 5.9]:
		BuildKit.cylinder(c, 0.1, 2.6, Vector3(sx, 1.3, 5.75), PlaceKit.mat("bark"), true, Vector3.ZERO, -1.0, 8)
	BuildKit.box(c, Vector3(13.0, 0.1, 2.8), Vector3(0, 2.72, 4.8), PlaceKit.mat("shingles"), true, Vector3(8, 0, 0))   # fällt nach vorn auf die Stützen ab
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(c, Vector3(4.0, 0.06, 0.06), Vector3(sx * 4.0, 0.9, 5.8), wood, false)
		BuildKit.box(c, Vector3(4.0, 0.06, 0.06), Vector3(sx * 4.0, 0.5, 5.8), wood, false)
	BuildKit.box(c, Vector3(2.2, 0.15, 0.5), Vector3(0, -0.12, 6.1), wood, true)
	# Schild über der Tür, Essensglocke (Triangel) an der Veranda
	BuildKit.box(c, Vector3(3.6, 0.4, 0.04), Vector3(0, 2.3, 3.6), PlaceDetail.col(Color(0.95, 0.9, 0.75), 0.7), false)
	PlacesDay.label(c, "SPEISEHÜTTE", Vector3(0, 2.3, 3.63), 44, Color(0.15, 0.3, 0.12))
	var steel := PlaceDetail.col(Color(0.5, 0.5, 0.52), 0.3, 0.8)
	HandKit.tube(c, PackedVector3Array([Vector3(4.3, 2.2, 5.75), Vector3(4.6, 1.7, 5.75), Vector3(4.0, 1.7, 5.75), Vector3(4.28, 2.15, 5.75)]), 0.012, steel, 6)
	BuildKit.cylinder(c, 0.008, 0.35, Vector3(4.75, 1.85, 5.75), steel, false, Vector3(0, 0, 30), -1.0, 4)
	PlaceDetail.cable(c, Vector3(4.3, 2.55, 5.75), Vector3(4.3, 2.2, 5.75), 0.0, 0.005)
	# Wochenplan neben der Tür
	var board := PlaceDetail.sign(c, "WOCHENPLAN\nMo Schnitzeljagd · Di Bach · Mi Wanderung Lusen\nDo Lagerfeuer · Fr Abschlussfest", Vector3(-2.6, 1.6, 3.58), Vector2(1.4, 0.7), 0.0, Color(0.62, 0.45, 0.28), Color(0.1, 0.08, 0.05), 24)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2468
	for k in 6:
		var col := Color.from_hsv(rng.randf(), 0.4, 0.95)
		BuildKit.box(board, Vector3(0.2, 0.15, 0.004), Vector3(-0.55 + k * 0.22, -0.22 + (k % 2) * 0.06, 0.012), PlaceDetail.col(col, 0.9), false, Vector3(0, 0, rng.randf_range(-10, 10)))
	# innen: zwei lange Tische mit Bänken, karierte Wachstücher, Geschirr
	for k in 2:
		var tx := -2.6 + k * 4.2
		PlaceDetail.table(c, Vector3(tx, 0, 0.4), Vector3(3.4, 0.76, 0.9), "table")
		BuildKit.box(c, Vector3(3.45, 0.006, 0.95), Vector3(tx, 0.77, 0.4), PlaceDetail.col(Color(0.75, 0.2, 0.18), 0.9), false)
		for sz: float in [-0.7, 0.7]:
			BuildKit.box(c, Vector3(3.3, 0.05, 0.3), Vector3(tx, 0.45, 0.4 + sz), PlaceKit.mat("furn"), true)
			for sx: float in [-1.4, 1.4]:
				BuildKit.box(c, Vector3(0.06, 0.45, 0.26), Vector3(tx + sx, 0.22, 0.4 + sz), PlaceKit.mat("furn"), false)
		for d in 6:
			var px := tx - 1.3 + d * 0.52
			var pz := 0.4 + (0.25 if d % 2 == 0 else -0.25)
			BuildKit.cylinder(c, 0.11, 0.015, Vector3(px, 0.78, pz), PlaceDetail.col(Color(0.95, 0.95, 0.92), 0.3), false, Vector3.ZERO, -1.0, 12)
			BuildKit.lathe(c, PackedVector2Array([Vector2(0, 0), Vector2(0.035, 0), Vector2(0.04, 0.09), Vector2(0.036, 0.09), Vector2(0.032, 0.01), Vector2(0, 0.01)]),
					Vector3(px + 0.16, 0.78, pz), PlaceDetail.col([Color(0.3, 0.5, 0.75), Color(0.8, 0.3, 0.2), Color(0.3, 0.6, 0.3)][d % 3], 0.3), 10)
		# Kakaokanne
		BuildKit.cylinder(c, 0.09, 0.26, Vector3(tx, 0.91, 0.4), PlaceDetail.col(Color(0.85, 0.85, 0.82), 0.3, 0.6), false, Vector3.ZERO, 0.07, 12)
	# Küchenzeile an der Rückwand: Herd, Spüle, Regal mit Töpfen, Geschirrstapel, Vorrat (Food)
	var kz := -3.05
	BuildKit.box(c, Vector3(5.0, 0.9, 0.6), Vector3(2.8, 0.45, kz), PlaceKit.mat("cabinet"), true)
	BuildKit.box(c, Vector3(5.05, 0.04, 0.64), Vector3(2.8, 0.92, kz), PlaceDetail.col(Color(0.7, 0.7, 0.68), 0.3, 0.6), false)
	BuildKit.box(c, Vector3(0.9, 0.9, 0.62), Vector3(4.9, 0.47, kz), PlaceDetail.col(Color(0.92, 0.92, 0.9), 0.4), false)
	for k in 4:
		BuildKit.cylinder(c, 0.1, 0.015, Vector3(4.7 + (k % 2) * 0.4, 0.95, kz - 0.15 + (k / 2) * 0.3), PlaceKit.mat("dark"), false, Vector3.ZERO, -1.0, 12)
	BuildKit.cylinder(c, 0.2, 0.3, Vector3(4.7, 1.1, kz - 0.15), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 14)   # großer Topf
	BuildKit.box(c, Vector3(0.7, 0.18, 0.45), Vector3(2.0, 0.86, kz), PlaceKit.mat("metal"), false)   # Spülbecken
	HandKit.tube(c, PackedVector3Array([Vector3(2.0, 0.94, kz - 0.28), Vector3(2.0, 1.25, kz - 0.28), Vector3(2.0, 1.25, kz - 0.1)]), 0.015, PlaceKit.mat("metal"), 6)
	for k in 4:
		BuildKit.cylinder(c, 0.11, 0.07, Vector3(0.9 + (k % 2) * 0.25, 0.98 + (k / 2) * 0.0, kz + 0.05 - (k / 2) * 0.24), PlaceDetail.col(Color(0.95, 0.95, 0.92), 0.3), false, Vector3.ZERO, -1.0, 12)
	BuildKit.box(c, Vector3(4.6, 0.04, 0.3), Vector3(2.8, 1.75, -3.3), PlaceKit.mat("furn"), false)
	for k in 5:
		BuildKit.cylinder(c, 0.1 + (k % 2) * 0.03, 0.16, Vector3(1.0 + k * 0.8, 1.85, -3.3), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 12)
	PlaceDetail.clutter(c, Vector3(-1.2, 1.77, -3.3), Vector2(1.6, 0.25), 919, 6, ["cans", "jars"])
	BuildKit.box(c, Vector3(2.0, 0.04, 0.3), Vector3(-1.2, 1.75, -3.3), PlaceKit.mat("furn"), false)
	PlaceKit.loot(c, "Food", "food", 3, Vector3(3.2, 0.95, kz), "cans")
	# Pinnwand mit Kinderbildern (Westwand)
	var pin := PlaceDetail.sign(c, "", Vector3(-5.915, 1.55, 1.2), Vector2(1.8, 1.0), 90.0, Color(0.6, 0.45, 0.3), Color(0.2, 0.15, 0.1), 8, true)
	for k in 9:
		var col := Color.from_hsv(rng.randf(), 0.35, 0.97)
		BuildKit.box(pin, Vector3(0.28, 0.22, 0.004), Vector3(-0.65 + (k % 3) * 0.55 + rng.randf_range(-0.05, 0.05), 0.28 - (k / 3) * 0.3, 0.012), PlaceDetail.col(col, 0.9), false, Vector3(0, 0, rng.randf_range(-12, 12)))
		BuildKit.sphere(pin, 0.012, Vector3(-0.65 + (k % 3) * 0.55, 0.37 - (k / 3) * 0.3, 0.018), PlaceDetail.col(Color(0.85, 0.15, 0.12), 0.4), Vector3.ONE, 5)
	# Lagerausrüstung in der Ecke: Zelt (Fund), Paddel, Rettungswesten, Batterien
	PlaceKit.loot(c, "Tent", "tent", 1, Vector3(-4.9, 0.06, -2.5), "bag")
	PlaceKit.loot(c, "Batteries", "battery", 2, Vector3(-3.9, 0.06, -2.9), "case")
	for k in 3:
		BuildKit.box(c, Vector3(0.12, 1.5, 0.04), Vector3(-5.8, 0.75, -1.6 + k * 0.25), PlaceKit.mat("wood_old"), false, Vector3(0, 90, 8))
		BuildKit.box(c, Vector3(0.18, 0.32, 0.05), Vector3(-5.78, 1.4, -1.6 + k * 0.25), PlaceDetail.col(Color(0.85, 0.35, 0.1), 0.6), false, Vector3(0, 90, 8))
	for k in 3:
		BuildKit.box(c, Vector3(0.45, 0.55, 0.12), Vector3(-3.0 + k * 0.5, 1.4, -3.38), PlaceDetail.col(Color(0.9, 0.45, 0.1), 0.6), false)
	PlaceDetail.lamp(c, Vector3(-2.6, 2.4, 0.4), "hanging", false, 0.0, Color(1.0, 0.85, 0.6), 1.2, 7.0, 1.35)
	PlaceDetail.lamp(c, Vector3(1.6, 2.4, 0.4), "hanging", false, 0.0, Color(1.0, 0.85, 0.6), 1.2, 7.0, 1.6)
	PlaceDetail.cobweb(c, Vector3(5.85, 2.7, -3.35), Vector3(-1, 0, 0), Vector3(0, 0, 1), 0.4)
	PlaceBenefits.camp_kitchen(c)   # Herd und Truhe (Christian 23.12.)
	return c


# --- Schlafhütten ------------------------------------------------------------------------------------

## Schlafhütte mit Tiernamen: Vorplatz-Stufe, geschnitztes Namensschild mit Tierzeichen, zwei Stockbetten (frisch
## bezogen!), Kleiderhaken, Rucksäcke, Taschenlampe; Bettwäsche-Fund in 0 und 4, Kinderbild in 2.
static func _cabin(root: Node3D, i: int) -> void:
	var p := _cabin_pos(i)
	var a := deg_to_rad(float(CABINS[i][1]))
	var cab := PlaceKit.hut(root, "Cabin_%d" % i, Vector3(p.x, _g(root, p.x, p.y), p.y), Vector2(3.6, 4.0), 2.3, rad_to_deg(a) + 180.0, "wood", "gable", "shingles", 0.9, true)
	var wood := PlaceKit.mat("wood_old")
	var tint := CABINS[i][2] as Color
	# Vorplatz aus Brettern, Namensschild über der Tür
	BuildKit.box(cab, Vector3(2.4, 0.08, 1.2), Vector3(0, -0.03, 2.65), PlaceKit.mat("wood_h"), true)
	var sign := PlaceDetail.sign(cab, String(CABINS[i][0]), Vector3(0, 2.12, 2.1), Vector2(1.5, 0.3), 0.0, Color(0.85, 0.75, 0.55), Color(0.25, 0.14, 0.05), 40)
	BuildKit.cylinder(sign, 0.1, 0.02, Vector3(-0.6, 0, 0.012), PlaceDetail.col(tint, 0.7), false, Vector3(90, 0, 0), -1.0, 10)
	BuildKit.cylinder(sign, 0.1, 0.02, Vector3(0.6, 0, 0.012), PlaceDetail.col(tint, 0.7), false, Vector3(90, 0, 0), -1.0, 10)
	# zwei Stockbetten an den Seitenwänden
	var sheet := PlaceKit.mat("cloth")
	var blanket := PlaceDetail.col([Color(0.55, 0.15, 0.12), Color(0.2, 0.3, 0.5), Color(0.25, 0.4, 0.25), Color(0.55, 0.45, 0.2), Color(0.4, 0.25, 0.4)][i], 0.95)
	for sx: float in [-1.0, 1.0]:
		var bx := sx * 1.25
		for lv in 2:
			var y := 0.35 + lv * 1.0
			BuildKit.box(cab, Vector3(0.85, 0.08, 1.95), Vector3(bx, y, -0.8), PlaceKit.mat("wood_h"), lv == 0)
			BuildKit.box(cab, Vector3(0.8, 0.1, 1.9), Vector3(bx, y + 0.09, -0.8), sheet, false)
			BuildKit.box(cab, Vector3(0.82, 0.06, 1.2), Vector3(bx, y + 0.17, -0.45), blanket, false)
			BuildKit.box(cab, Vector3(0.84, 0.03, 0.18), Vector3(bx, y + 0.21, -1.02), sheet, false)   # umgeschlagene Kante
			BuildKit.box(cab, Vector3(0.5, 0.1, 0.32), Vector3(bx, y + 0.19, -1.55), sheet, false)    # Kissen, aufgeschüttelt
		for sz: float in [-1.75, 0.15]:
			BuildKit.box(cab, Vector3(0.07, 1.75, 0.07), Vector3(bx - 0.4, 0.875, sz), wood, false)
			BuildKit.box(cab, Vector3(0.07, 1.75, 0.07), Vector3(bx + 0.4, 0.875, sz), wood, false)
		# Leiter zum oberen Bett
		for r in 4:
			BuildKit.box(cab, Vector3(0.04, 0.04, 0.35), Vector3(bx - sx * 0.44, 0.4 + r * 0.3, 0.0), wood, false)
		BuildKit.box(cab, Vector3(0.04, 1.4, 0.04), Vector3(bx - sx * 0.44, 0.75, -0.17), wood, false)
		BuildKit.box(cab, Vector3(0.04, 1.4, 0.04), Vector3(bx - sx * 0.44, 0.75, 0.17), wood, false)
		# Rucksack am Fußende, Stofftier auf einem der Betten
		BuildKit.box(cab, Vector3(0.3, 0.42, 0.22), Vector3(bx, 0.21, 0.55), PlaceDetail.col(Color.from_hsv(fmod(i * 0.21 + sx * 0.3 + 1.0, 1.0), 0.6, 0.7), 0.8), false, Vector3(-12, sx * 20.0, 0))
	# Kleiderhaken an der Rückwand mit Regenjacke, Taschenlampe auf dem Fensterbrett, Gummistiefel vor der Tür
	BuildKit.box(cab, Vector3(1.6, 0.08, 0.04), Vector3(0, 1.6, -1.9), wood, false)
	BuildKit.box(cab, Vector3(0.4, 0.65, 0.12), Vector3(-0.35, 1.3, -1.83), PlaceDetail.col([Color(0.9, 0.75, 0.1), Color(0.15, 0.4, 0.75), Color(0.8, 0.2, 0.15)][i % 3], 0.6), false)
	BuildKit.cylinder(cab, 0.02, 0.15, Vector3(0.8, 0.95, -1.9), PlaceKit.mat("dark"), false, Vector3(0, 0, 90), -1.0, 8)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(cab, Vector3(0.1, 0.25, 0.2), Vector3(0.7 + s * 0.08, 0.125, 2.6), PlaceDetail.col([Color(0.8, 0.15, 0.12), Color(0.95, 0.8, 0.1), Color(0.15, 0.35, 0.7), Color(0.2, 0.45, 0.2), Color(0.8, 0.4, 0.6)][i], 0.5), false)
	if i == 2:
		PlaceKit.note(cab, "lager_bild", Vector3(0.0, 1.4, -1.85), true)
		BuildKit.box(cab, Vector3(0.4, 0.3, 0.01), Vector3(0.0, 1.4, -1.86), PlaceDetail.col(Color(0.95, 0.95, 0.9), 0.9), false)
	if i == 0 or i == 4:
		# Bettwäsche der Kinderbetten (Stoff, Christian 12.12.)
		PlaceKit.loot(cab, "Bedding", "cloth", 3, Vector3(1.25, 0.53, 0.2), "cloth", 1)
	PlaceDetail.cobweb(cab, Vector3(1.7, 2.25, -1.9), Vector3(-1, 0, 0), Vector3(0, 0, 1), 0.3)


# --- Waschhaus und Plumpsklos -------------------------------------------------------------------------

static func _washhouse(root: Node3D, at: Vector3) -> void:
	var w := PlaceKit.hut(root, "Washhouse", PlaceKit.on_ground(root, at.x, at.z), Vector2(5.0, 3.0), 2.3, 40.0, "wood", "gable", "shingles", 1.1, true)
	PlaceDetail.sign(w, "WASCHHAUS", Vector3(0, 2.05, 1.6), Vector2(1.2, 0.25), 0.0, Color(0.85, 0.75, 0.55), Color(0.2, 0.12, 0.05), 32)
	# lange Waschrinne mit Hähnen, Spiegel darüber, Zahnputzbecher auf dem Brett
	BuildKit.box(w, Vector3(4.4, 0.3, 0.5), Vector3(0, 0.85, -1.15), PlaceKit.mat("metal"), true)
	for k in 5:
		HandKit.tube(w, PackedVector3Array([Vector3(-1.8 + k * 0.9, 1.0, -1.42), Vector3(-1.8 + k * 0.9, 1.22, -1.42), Vector3(-1.8 + k * 0.9, 1.22, -1.28)]), 0.015, PlaceKit.mat("metal"), 6)
		BuildKit.box(w, Vector3(0.45, 0.55, 0.01), Vector3(-1.8 + k * 0.9, 1.65, -1.42), PlaceDetail.col(Color(0.7, 0.75, 0.78), 0.05, 0.9), false)
		BuildKit.cylinder(w, 0.035, 0.09, Vector3(-1.65 + k * 0.9, 1.4, -1.35), PlaceDetail.col(Color.from_hsv(k * 0.18, 0.6, 0.85), 0.4), false, Vector3.ZERO, 0.04, 8)
	BuildKit.box(w, Vector3(4.4, 0.03, 0.14), Vector3(0, 1.35, -1.36), PlaceKit.mat("furn"), false)
	# Handtuchhaken, ein Handtuch hängt noch (mit Fuchs bestickt)
	BuildKit.box(w, Vector3(0.4, 0.6, 0.02), Vector3(2.35, 1.2, 0.0), PlaceDetail.col(Color(0.85, 0.42, 0.12), 0.9), false, Vector3(0, 90, 0))
	BuildKit.box(w, Vector3(0.03, 0.03, 0.12), Vector3(2.38, 1.5, 0.0), PlaceKit.mat("metal"), false)
	# Plumpsklos daneben (Herz in der Tür)
	for k in 2:
		var op := PlaceKit.on_ground(root, at.x - 6.0 + k * 1.6, at.z + 3.5)
		var o := Node3D.new()
		o.name = "Outhouse%d" % k
		o.position = op
		o.rotation_degrees.y = 60.0
		root.add_child(o)
		BuildKit.box(o, Vector3(1.2, 2.1, 1.2), Vector3(0, 1.05, 0), PlaceKit.mat("wood"), true)
		BuildKit.box(o, Vector3(1.4, 0.06, 1.5), Vector3(0, 2.14, 0), PlaceKit.mat("shingles"), false, Vector3(-3.5, 0, 0))
		BuildKit.box(o, Vector3(0.9, 1.9, 0.03), Vector3(0, 0.98, 0.61), PlaceKit.mat("wood_old"), false)
		var heart := PlaceDetail.col(Color(0.05, 0.04, 0.03))
		for s: float in [-1.0, 1.0]:
			BuildKit.box(o, Vector3(0.09, 0.12, 0.02), Vector3(s * 0.04, 1.72, 0.63), heart, false, Vector3(0, 0, -s * 40.0))
		PlacesDay.label(o, ["♂", "♀"][k] as String, Vector3(0, 2.0, 0.63), 40, Color(0.15, 0.1, 0.05))


# --- Lagerfeuer-Rund --------------------------------------------------------------------------------

## Lagerfeuer-Rund: Feuerstelle mit Steinkranz und verkohlten Scheiten, Stammbänke im Kreis, Holzstapel,
## Stockbrotstecken, geschnitzter Totempfahl mit Fuchs obendrauf.
static func _campfire(root: Node3D, at: Vector3) -> void:
	var fp := PlaceKit.on_ground(root, at.x, at.z)
	var n := Node3D.new()
	n.name = "Campfire"
	n.position = fp
	root.add_child(n)
	BuildKit.cylinder(n, 1.0, 0.04, Vector3(0, 0.02, 0), PlaceDetail.col(Color(0.1, 0.09, 0.08), 1.0), false, Vector3.ZERO, -1.0, 18)
	for k in 12:
		var a := TAU * k / 12.0
		BuildKit.sphere(n, 0.17, Vector3(cos(a) * 0.8, 0.08, sin(a) * 0.8), PlaceKit.mat("stone"), Vector3(1.2, 0.7, 1.0), 7)
	for k in 6:
		BuildKit.cylinder(n, 0.05, 0.6, Vector3(cos(k * 1.1) * 0.2, 0.1, sin(k * 1.1) * 0.2), PlaceDetail.col(Color(0.07, 0.06, 0.05), 1.0), false, Vector3(78, k * 60.0, 0), 0.03, 6)
	var bark := PlaceKit.mat("bark")
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		var lp := Vector3(cos(a) * 3.0, 0, sin(a) * 3.0)
		lp.y = _g(root, fp.x + lp.x, fp.z + lp.z) - fp.y
		BuildKit.cylinder(n, 0.22, 2.0, lp + Vector3(0, 0.22, 0), bark, true, Vector3(0, -rad_to_deg(a), 90), -1.0, 10)
		BuildKit.box(n, Vector3(0.12, 0.02, 1.9), lp + Vector3(0, 0.44, 0), PlaceKit.mat("wood_h"), false, Vector3(0, -rad_to_deg(a) + 90.0, 0))
	# Stockbrotstecken, an einen Stamm gelehnt
	for k in 5:
		BuildKit.cylinder(n, 0.012, 1.3, Vector3(2.4 + k * 0.08, 0.5, 1.6), PlaceDetail.col(Color(0.55, 0.45, 0.3)), false, Vector3(30, 0, 20 + k * 3.0), 0.008, 5)
	# Holzstapel unter einem Dach
	var wp := Vector3(-4.0, 0, -2.5)
	BuildKit.box(n, Vector3(2.0, 0.06, 0.9), wp + Vector3(0, 1.4, 0), PlaceKit.mat("shingles"), false, Vector3(12, 0, 0))
	for sx: float in [-0.95, 0.95]:
		BuildKit.box(n, Vector3(0.08, 1.33, 0.08), wp + Vector3(sx, 0.665, 0.35), PlaceKit.mat("wood_old"), false)
		BuildKit.box(n, Vector3(0.08, 1.45, 0.08), wp + Vector3(sx, 0.725, -0.35), PlaceKit.mat("wood_old"), false)
	for k in 4:
		var fw := VehicleModel.build(n, "firewood")
		fw.position = wp + Vector3(-0.6 + k * 0.4, 0.0, 0.0)
	# Totempfahl: übereinander geschnitzte Gesichter, Fuchs obendrauf, Flügel ausgebreitet
	var tp := Vector3(0, 0, -4.4)
	var paint := [Color(0.75, 0.2, 0.15), Color(0.2, 0.45, 0.25), Color(0.9, 0.75, 0.2), Color(0.2, 0.35, 0.65)]
	for k in 4:
		BuildKit.cylinder(n, 0.3, 0.7, tp + Vector3(0, 0.35 + k * 0.7, 0), PlaceKit.mat("wood_old"), k == 0, Vector3.ZERO, -1.0, 12)
		var c := PlaceDetail.col(paint[k] as Color, 0.7)
		for s: float in [-1.0, 1.0]:
			BuildKit.box(n, Vector3(0.12, 0.07, 0.04), tp + Vector3(s * 0.12, 0.48 + k * 0.7, 0.29), c, false)
			BuildKit.box(n, Vector3(0.03, 0.03, 0.03), tp + Vector3(s * 0.12, 0.48 + k * 0.7, 0.315), PlaceKit.mat("dark"), false)
		BuildKit.box(n, Vector3(0.24, 0.05, 0.04), tp + Vector3(0, 0.25 + k * 0.7, 0.29), c, false)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(n, Vector3(0.8, 0.3, 0.06), tp + Vector3(s * 0.65, 2.3, 0), PlaceDetail.col(paint[0] as Color, 0.7), false, Vector3(0, 0, s * 15.0))
	var fox := PlaceDetail.col(Color(0.8, 0.38, 0.1), 0.7)
	BuildKit.box(n, Vector3(0.45, 0.35, 0.45), tp + Vector3(0, 3.0, 0), fox, false, Vector3(0, 45, 0))
	for s: float in [-1.0, 1.0]:
		BuildKit.box(n, Vector3(0.12, 0.2, 0.06), tp + Vector3(s * 0.15, 3.25, 0.05), fox, false, Vector3(0, 0, -s * 15.0))
	BuildKit.box(n, Vector3(0.14, 0.12, 0.22), tp + Vector3(0, 2.95, 0.3), PlaceDetail.col(Color(0.95, 0.92, 0.85), 0.7), false)


# --- Spiel und Sport ---------------------------------------------------------------------------------

static func _playground(root: Node3D, at: Vector3) -> void:
	var wood := PlaceKit.mat("wood_old")
	var p0 := PlaceKit.on_ground(root, at.x, at.z)
	# Schaukel (zwei Sitze, einer hängt schief)
	var sw := p0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			BuildKit.beam_between(root, sw + Vector3(sx * 1.6, 0, sz * 0.7), sw + Vector3(sx * 1.4, 2.4, 0), 0.08, wood)
	BuildKit.cylinder(root, 0.07, 3.0, sw + Vector3(0, 2.42, 0), wood, false, Vector3(0, 0, 90), -1.0, 8)
	for k in 2:
		var x := -0.7 + k * 1.4
		var tilt := 0.0 if k == 0 else 0.25
		for sx: float in [-0.22, 0.22]:
			PlaceDetail.cable(root, sw + Vector3(x + sx, 2.4, 0), sw + Vector3(x + sx, 0.5 + (tilt * sx * 2.0), tilt), 0.0, 0.01, Color(0.6, 0.5, 0.35))
		BuildKit.box(root, Vector3(0.5, 0.04, 0.2), sw + Vector3(x, 0.5, tilt), PlaceDetail.col(Color(0.15, 0.15, 0.15), 0.6), false, Vector3(0, 0, -tilt * 40.0))
	# ein kleiner Handschuh auf dem Sitz
	BuildKit.box(root, Vector3(0.1, 0.03, 0.14), sw + Vector3(-0.7, 0.53, 0), PlaceDetail.col(Color(0.85, 0.2, 0.25), 0.9), false, Vector3(0, 30, 0))
	# Kletterturm mit Rutsche
	var kt := PlaceKit.on_ground(root, at.x + 4.5, at.z - 3.0)
	for sx: float in [-0.8, 0.8]:
		for sz: float in [-0.8, 0.8]:
			BuildKit.box(root, Vector3(0.12, 2.6, 0.12), kt + Vector3(sx, 1.3, sz), wood, true)
	BuildKit.box(root, Vector3(1.7, 0.08, 1.7), kt + Vector3(0, 1.3, 0), PlaceKit.mat("wood_h"), true)
	for sz: float in [-1.0, 1.0]:
		BuildKit.box(root, Vector3(1.7, 0.6, 0.04), kt + Vector3(0, 1.65, sz * 0.82), wood, false)
	BuildKit.box(root, Vector3(1.9, 0.06, 1.9), kt + Vector3(0, 2.7, 0), PlaceDetail.col(Color(0.2, 0.45, 0.25), 0.7), false, Vector3(0, 0, 8))
	var slide := PlaceDetail.col(Color(0.85, 0.2, 0.15), 0.3, 0.2)
	var sl := BuildKit.box(root, Vector3(2.6, 0.04, 0.6), kt + Vector3(-1.95, 0.7, 0), slide, false)
	sl.rotation_degrees = Vector3(0, 0, 27)   # oben am Turm, unten im Sand (24.12.: lag verkehrt herum in der Luft)
	for k in 6:
		BuildKit.box(root, Vector3(0.05, 0.05, 0.5), kt + Vector3(0.86, 0.2 + k * 0.22, 0), wood, false)   # Kletterstufen
	for sz: float in [-0.24, 0.24]:
		BuildKit.box(root, Vector3(0.05, 1.45, 0.05), kt + Vector3(0.89, 0.72, sz), wood, false)   # Holme der Kletterstufen
	# Sandkasten mit Eimerchen und Schaufel
	var sb := PlaceKit.on_ground(root, at.x - 1.0, at.z + 4.0)
	for s in 4:
		var n := Node3D.new()
		n.position = sb
		n.rotation_degrees.y = s * 90.0
		root.add_child(n)
		BuildKit.box(n, Vector3(3.0, 0.25, 0.12), Vector3(0, 0.12, 1.45), wood, false)
	BuildKit.box(root, Vector3(2.8, 0.12, 2.8), sb + Vector3(0, 0.06, 0), PlaceDetail.col(Color(0.78, 0.7, 0.52), 1.0), false)
	PlaceDetail.bucket(root, sb + Vector3(0.6, 0.12, 0.3), "metal", true)
	BuildKit.cylinder(root, 0.09, 0.15, sb + Vector3(-0.5, 0.18, -0.4), PlaceDetail.col(Color(0.2, 0.45, 0.85), 0.5), false, Vector3.ZERO, 0.07, 10)
	BuildKit.box(root, Vector3(0.04, 0.02, 0.4), sb + Vector3(-0.3, 0.14, 0.6), PlaceDetail.col(Color(0.95, 0.8, 0.1), 0.5), false, Vector3(0, 40, 0))
	# Wippe
	var wp := PlaceKit.on_ground(root, at.x + 4.5, at.z + 3.0)
	BuildKit.box(root, Vector3(0.3, 0.45, 0.3), wp + Vector3(0, 0.22, 0), wood, true)
	var plank := BuildKit.box(root, Vector3(3.2, 0.08, 0.3), wp + Vector3(0, 0.48, 0), PlaceKit.mat("wood_h"), false)
	plank.rotation_degrees.z = 12.0
	for s: float in [-1.0, 1.0]:
		BuildKit.box(root, Vector3(0.04, 0.25, 0.3), wp + Vector3(s * 1.3, 0.48 + s * 0.27 + 0.12, 0), PlaceKit.mat("metal"), false)


static func _volleyball(root: Node3D, at: Vector3) -> void:
	var sand := PlaceDetail.col(Color(0.76, 0.68, 0.5), 1.0)
	PlaceDetail.ground_patch(root, Rect2(at.x - 7.0, at.z - 3.5, 14.0, 7.0), sand, 0.03, 2.0, "Sandfeld")
	var p := PlaceKit.on_ground(root, at.x, at.z)
	for sx: float in [-1.0, 1.0]:
		BuildKit.cylinder(root, 0.05, 2.6, p + Vector3(0, 1.3, sx * 4.0), PlaceKit.mat("metal"), true, Vector3.ZERO, -1.0, 8)
	var net := BuildKit.color_mat(Color(0.15, 0.15, 0.15, 0.55), 1.0)
	net.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net.cull_mode = BaseMaterial3D.CULL_DISABLED
	BuildKit.box(root, Vector3(0.01, 0.8, 8.0), p + Vector3(0, 2.0, 0), net, false, Vector3(3, 0, 0))
	BuildKit.box(root, Vector3(0.02, 0.06, 8.0), p + Vector3(0, 2.4, 0), PlaceDetail.col(Color(0.95, 0.95, 0.92), 0.7), false)
	var white := PlaceDetail.col(Color(0.92, 0.92, 0.9), 0.8)
	for seg: Array in [[Vector2(-6.5, -3.0), Vector2(6.5, -3.0)], [Vector2(-6.5, 3.0), Vector2(6.5, 3.0)], [Vector2(-6.5, -3.0), Vector2(-6.5, 3.0)], [Vector2(6.5, -3.0), Vector2(6.5, 3.0)]]:
		PlaceDetail.ground_line(root, at_2(at) + (seg[0] as Vector2), at_2(at) + (seg[1] as Vector2), 0.06, white, 0.045)
	BuildKit.sphere(root, 0.11, PlaceKit.on_ground(root, at.x + 5.2, at.z + 4.6, 0.11), PlaceDetail.col(Color(0.95, 0.95, 0.9), 0.6), Vector3.ONE, 10)


static func at_2(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


static func _archery(root: Node3D, at: Vector3) -> void:
	# drei Strohballen-Scheiben mit Pfeilen, Schießlinie, Ständer mit Bögen
	for k in 3:
		var p := PlaceKit.on_ground(root, at.x, at.z - 4.0 + k * 4.0)
		BuildKit.box(root, Vector3(0.6, 1.0, 1.2), p + Vector3(0, 0.5, 0), PlaceDetail.col(Color(0.8, 0.7, 0.4), 1.0), true)
		var face := Node3D.new()
		face.position = p + Vector3(0.32, 1.0, 0)
		face.rotation_degrees.y = 90.0
		root.add_child(face)
		for r in 5:
			var c := [Color(0.95, 0.95, 0.92), Color(0.1, 0.1, 0.1), Color(0.2, 0.45, 0.8), Color(0.85, 0.15, 0.12), Color(0.95, 0.8, 0.1)][r] as Color
			BuildKit.cylinder(face, 0.45 - r * 0.085, 0.006, Vector3(0, 0, 0.004 + r * 0.002), PlaceDetail.col(c, 0.8), false, Vector3(90, 0, 0), -1.0, 18)
		for a in 2 + k:
			var ap := Vector3(sin(a * 2.3 + k) * 0.2, cos(a * 1.7) * 0.2, 0.3)
			BuildKit.cylinder(face, 0.006, 0.6, ap, PlaceDetail.col(Color(0.6, 0.5, 0.3)), false, Vector3(90 + a * 4.0, 0, 0), -1.0, 4)
			BuildKit.box(face, Vector3(0.05, 0.04, 0.08), ap + Vector3(0, 0, 0.28), PlaceDetail.col(Color(0.9, 0.3, 0.2)), false)
	for k in 9:
		PlaceDetail.ground_line(root, Vector2(at.x + 12.0, at.z - 5.0 + k * 1.2), Vector2(at.x + 12.0, at.z - 4.4 + k * 1.2), 0.08, PlaceDetail.col(Color(0.95, 0.95, 0.9), 0.8), 0.03)
	var rack := PlaceKit.on_ground(root, at.x + 13.5, at.z + 4.5)
	BuildKit.box(root, Vector3(1.2, 0.08, 0.3), rack + Vector3(0, 1.0, 0), PlaceKit.mat("wood_old"), false)
	for sx: float in [-0.5, 0.5]:
		BuildKit.box(root, Vector3(0.08, 1.0, 0.08), rack + Vector3(sx, 0.5, 0), PlaceKit.mat("wood_old"), false)
	for k in 2:
		HandKit.tube(root, HandKit.arc(rack + Vector3(-0.3 + k * 0.5, 0.95, 0.1), 0.65, -70, 70, 8, Vector3.UP, Vector3.FORWARD), 0.015, PlaceKit.mat("cabinet"), 5)
	CheckpointMauth._post_sign(root, PlaceKit.on_ground(root, at.x + 12.5, at.z - 6.2), "BOGENSCHIESSEN\nnur mit Betreuer!", 90.0, Color(0.85, 0.75, 0.2), Color(0.1, 0.1, 0.1))


static func _table_tennis(root: Node3D, at: Vector3) -> void:
	var p := PlaceKit.on_ground(root, at.x, at.z)
	var n := Node3D.new()
	n.position = p
	n.rotation_degrees.y = 25.0
	root.add_child(n)
	BuildKit.box(n, Vector3(1.0, 0.7, 0.2), Vector3(0, 0.35, 0), PlaceKit.mat("concrete"), true)
	BuildKit.box(n, Vector3(1.55, 0.08, 2.75), Vector3(0, 0.74, 0), PlaceDetail.col(Color(0.2, 0.42, 0.3), 0.6), true)
	BuildKit.box(n, Vector3(1.56, 0.005, 0.03), Vector3(0, 0.78, 1.36), PlaceDetail.col(Color(0.92, 0.92, 0.9)), false)
	BuildKit.box(n, Vector3(1.56, 0.005, 0.03), Vector3(0, 0.78, -1.36), PlaceDetail.col(Color(0.92, 0.92, 0.9)), false)
	BuildKit.box(n, Vector3(0.02, 0.005, 2.75), Vector3(0, 0.78, 0), PlaceDetail.col(Color(0.92, 0.92, 0.9)), false)
	BuildKit.box(n, Vector3(1.7, 0.15, 0.03), Vector3(0, 0.86, 0), PlaceKit.mat("metal"), false)
	BuildKit.cylinder(n, 0.08, 0.01, Vector3(0.4, 0.79, 0.8), PlaceDetail.col(Color(0.8, 0.1, 0.1), 0.6), false, Vector3.ZERO, -1.0, 10)
	BuildKit.box(n, Vector3(0.03, 0.01, 0.1), Vector3(0.4, 0.79, 0.93), PlaceDetail.col(Color(0.5, 0.35, 0.2)), false)


# --- Am Weiher ---------------------------------------------------------------------------------------

## Kanuständer am Weg, Badesteg ins Wasser des Fuchsweihers (sucht sich das Ufer selbst), Rettungsring, Schild.
static func _lake(root: Node3D) -> void:
	# Kanuständer mit drei umgedrehten Kanus
	var kp := PlaceKit.on_ground(root, 22.5, 18.5)
	var rack := Node3D.new()
	rack.name = "CanoeRack"
	rack.position = kp
	rack.rotation_degrees.y = 40.0
	root.add_child(rack)
	var wood := PlaceKit.mat("wood_old")
	for sx: float in [-1.6, 1.6]:
		for sz: float in [-0.5, 0.5]:
			BuildKit.box(rack, Vector3(0.1, 1.8, 0.1), Vector3(sx, 0.9, sz), wood, true)
		for k in 3:
			BuildKit.box(rack, Vector3(0.12, 0.08, 1.2), Vector3(sx, 0.45 + k * 0.6, 0), wood, false)
	for k in 3:
		_canoe(rack, Vector3(0, 0.62 + k * 0.6, 0), [Color(0.85, 0.35, 0.1), Color(0.15, 0.4, 0.6), Color(0.75, 0.15, 0.12)][k])
	BuildKit.collider_box(rack, Vector3(4.0, 1.9, 1.0), Vector3(0, 0.95, 0))
	# Ufer suchen: von (20, 20) Richtung Weiher, bis der Boden unter Wasser liegt
	var dir := Vector2(0.72, 0.69).normalized()
	var start := Vector2(20.0, 20.0)
	var shore := start
	var water := 0.0
	var found := false
	for i in 80:
		var q := start + dir * (i * 0.5)
		var w := root.to_global(Vector3(q.x, 0, q.y))
		var wl := Terrain.water_level_at(w.x, w.z)
		if wl > -9000.0 and Terrain.height_at(w.x, w.z) < wl + 0.25:
			shore = q
			water = wl - root.global_position.y
			found = true
			break
	if not found:
		push_warning("[Ferienlager] kein Ufer für den Badesteg gefunden")
		return
	print("[Ferienlager] Steg am Ufer bei ", shore, " Wasser ", water)
	# Holzstufen den Hang hinunter bis zum Ufer, dann der Steg 8 m hinaus
	# Pfad zum Ufer: Kies, an steilen Stellen Rundholzstufen
	var top := start + dir * 2.0
	var steps := int(top.distance_to(shore) / 0.6)
	var yaw := rad_to_deg(atan2(dir.x, dir.y))
	var last_y := _g(root, top.x, top.y)
	for i in steps:
		var q := top.lerp(shore, float(i) / maxf(steps, 1))
		var q2 := top.lerp(shore, float(i + 1) / maxf(steps, 1))
		var y := _g(root, q.x, q.y)
		var pa := Vector3(q.x, y + 0.03, q.y)
		var pb := Vector3(q2.x, _g(root, q2.x, q2.y) + 0.03, q2.y)
		var seg := BuildKit.box(root, Vector3(1.2, 0.04, pa.distance_to(pb) + 0.06), (pa + pb) * 0.5, PlaceKit.mat("gravel"), false)
		seg.transform = Transform3D(Basis.looking_at(pb - pa, Vector3.UP), (pa + pb) * 0.5)
		if absf(y - last_y) > 0.14:
			BuildKit.cylinder(root, 0.07, 1.1, Vector3(q.x, y + 0.05, q.y), PlaceKit.mat("bark"), false, Vector3(0, yaw, 90), -1.0, 7)
			last_y = y
	var jetty := Node3D.new()
	jetty.name = "Jetty"
	jetty.position = Vector3(shore.x, water + 0.45, shore.y)
	jetty.rotation_degrees.y = rad_to_deg(atan2(dir.x, dir.y))
	root.add_child(jetty)
	BuildKit.box(jetty, Vector3(1.6, 0.08, 9.0), Vector3(0, 0, 4.2), PlaceKit.mat("wood_h"), true)
	for k in 5:
		for sx: float in [-0.75, 0.75]:
			BuildKit.cylinder(jetty, 0.09, 3.0, Vector3(sx, -1.4, k * 2.1), PlaceKit.mat("bark"), false, Vector3.ZERO, -1.0, 8)
	for k in 4:
		BuildKit.box(jetty, Vector3(1.64, 0.04, 0.2), Vector3(0, 0.05, 0.6 + k * 2.2), wood, false)
	# Badeleiter am Ende, Rettungsring an einem Pfosten, Schild
	for sx: float in [-0.22, 0.22]:
		HandKit.tube(jetty, PackedVector3Array([Vector3(sx, -1.2, 8.75), Vector3(sx, 0.55, 8.75), Vector3(sx, 0.75, 8.5), Vector3(sx, 0.05, 8.3)]), 0.02, PlaceKit.mat("metal"), 6)
	for k in 3:
		BuildKit.cylinder(jetty, 0.012, 0.44, Vector3(0, -0.3 - k * 0.35, 8.75), PlaceKit.mat("metal"), false, Vector3(0, 0, 90), -1.0, 4)
	BuildKit.box(jetty, Vector3(0.1, 1.3, 0.1), Vector3(-0.75, 0.65, 0.4), wood, false)
	var ring := Node3D.new()
	ring.position = Vector3(-0.82, 0.9, 0.4)
	ring.rotation_degrees.y = 90.0
	jetty.add_child(ring)
	HandKit.tube(ring, HandKit.arc(Vector3.ZERO, 0.28, 0, 360, 16), 0.06, PlaceDetail.col(Color(0.9, 0.3, 0.1), 0.6), 8, Vector3(0, 0, 1))
	PlaceDetail.sign(jetty, "BADEN NUR UNTER\nAUFSICHT!", Vector3(0.75, 1.0, 0.4), Vector2(0.6, 0.3), 90.0, Color(0.95, 0.95, 0.92), Color(0.75, 0.1, 0.08), 22)
	BuildKit.box(jetty, Vector3(0.08, 1.3, 0.08), Vector3(0.78, 0.6, 0.4), wood, false)
	# ein einzelner Kinderschuh am Stegende
	BuildKit.box(jetty, Vector3(0.08, 0.07, 0.18), Vector3(0.4, 0.075, 8.4), PlaceDetail.col(Color(0.2, 0.45, 0.8), 0.6), false, Vector3(0, 25, 0))


## Kanu kieloben: Rumpf aus zwei Hälften, Spitzen, Duchten.
static func _canoe(parent: Node3D, pos: Vector3, color: Color) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = Vector3(0, 90, 180)
	parent.add_child(n)
	var hull := PlaceDetail.col(color, 0.45, 0.1)
	SnowCover.register(hull)
	var pts := PackedVector3Array()
	var prof := PackedVector2Array()
	for k in 9:
		var t := k / 8.0
		pts.append(Vector3(0, 0, -2.0 + t * 4.0))
		var w := sin(t * PI) * 0.42 + 0.03
		prof.append(Vector2(w, w * 0.8))
	HandKit.loft(n, pts, prof, hull, 10)
	BuildKit.box(n, Vector3(0.75, 0.04, 3.4), Vector3(0, 0.0, 0), PlaceDetail.col(color.darkened(0.3), 0.6), false)
	for k in 3:
		BuildKit.box(n, Vector3(0.72, 0.03, 0.08), Vector3(0, 0.02, -1.0 + k * 1.0), PlaceKit.mat("wood_old"), false)


# --- Spuren -----------------------------------------------------------------------------------------

## Schnitzeljagd-Pfeile aus Kreide/Zweigen, die vom Platz in den Wald führen; Fahrräder, Laub, eine vergessene
## Taschenlampe am Waldrand (aus); Wäscheleine zwischen zwei Hütten mit Handtüchern.
static func _traces(root: Node3D, canteen: Node3D) -> void:
	var _u := canteen
	# Zweig-Pfeile auf dem Boden Richtung Norden in den Wald
	var twig := PlaceDetail.col(Color(0.35, 0.27, 0.18), 0.9)
	var arrows := [Vector2(-8.0, -8.0), Vector2(-10.0, -18.0), Vector2(-12.0, -26.0), Vector2(-14.0, -33.0)]
	for k in arrows.size():
		var p: Vector2 = arrows[k]
		var nxt: Vector2 = arrows[mini(k + 1, arrows.size() - 1)] if k < arrows.size() - 1 else p + Vector2(-0.4, -1.0)
		var yaw := atan2(nxt.x - p.x, nxt.y - p.y)
		var a := Node3D.new()
		a.position = PlaceKit.on_ground(root, p.x, p.y, 0.03)
		a.rotation.y = yaw
		root.add_child(a)
		BuildKit.cylinder(a, 0.02, 1.1, Vector3(0, 0, 0), twig, false, Vector3(90, 0, 0), -1.0, 5)
		for s: float in [-1.0, 1.0]:
			BuildKit.cylinder(a, 0.018, 0.45, Vector3(s * 0.14, 0, 0.42), twig, false, Vector3(90, s * 35.0, 0), -1.0, 5)
	# Kreidepfeil auf einem Stein am Waldrand
	var st := PlaceKit.on_ground(root, -14.5, -35.0)
	BuildKit.sphere(root, 0.5, st + Vector3(0, 0.25, 0), PlaceKit.mat("stone"), Vector3(1.3, 0.8, 1.0), 9)
	var chalk := PlacesDay.label(root, "→ FÜCHSE", st + Vector3(0, 0.66, 0), 40, Color(0.95, 0.95, 0.92))
	chalk.rotation_degrees = Vector3(-90, 180, 0)
	chalk.pixel_size = 0.003
	# Fahrräder am Ständer neben der Speisehütte
	for k in 4:
		var bp := PlaceKit.on_ground(root, -7.6 + k * 0.7, -9.5)
		var bike := Node3D.new()
		bike.position = bp
		bike.rotation_degrees.y = 90.0 + (k % 2) * 6.0
		root.add_child(bike)
		var frame := PlaceDetail.col([Color(0.7, 0.1, 0.1), Color(0.1, 0.3, 0.7), Color(0.2, 0.6, 0.2), Color(0.9, 0.75, 0.1)][k], 0.4, 0.4)
		for sz: float in [-0.5, 0.5]:
			HandKit.tube(bike, HandKit.arc(Vector3(0, 0.33, sz), 0.3, 0, 360, 14, Vector3.FORWARD, Vector3.UP), 0.025, PlaceKit.mat("dark"), 5, Vector3.RIGHT)
		BuildKit.beam_between(bike, Vector3(0, 0.33, -0.5), Vector3(0, 0.65, 0.05), 0.035, frame)
		BuildKit.beam_between(bike, Vector3(0, 0.33, -0.5), Vector3(0, 0.33, 0.0), 0.035, frame)
		BuildKit.beam_between(bike, Vector3(0, 0.33, 0.0), Vector3(0, 0.75, 0.42), 0.035, frame)
		BuildKit.beam_between(bike, Vector3(0, 0.65, 0.05), Vector3(0, 0.75, 0.42), 0.035, frame)
		BuildKit.beam_between(bike, Vector3(0, 0.75, 0.42), Vector3(0, 0.33, 0.5), 0.03, frame)
		BuildKit.box(bike, Vector3(0.03, 0.18, 0.03), Vector3(0, 0.82, 0.42), PlaceKit.mat("metal"), false)
		BuildKit.box(bike, Vector3(0.5, 0.03, 0.03), Vector3(0, 0.9, 0.42), PlaceKit.mat("dark"), false)
		BuildKit.box(bike, Vector3(0.12, 0.05, 0.22), Vector3(0, 0.72, -0.05), PlaceKit.mat("dark"), false)
	BuildKit.box(root, Vector3(3.2, 0.1, 0.3), PlaceKit.on_ground(root, -6.55, -9.5, 0.05), PlaceKit.mat("metal"), false)
	# Wäscheleine zwischen Hütte 1 und 2 mit zwei Handtüchern
	var a2 := _cabin_pos(1)
	var b2 := _cabin_pos(2)
	var pa := PlaceKit.on_ground(root, a2.x + 2.5, a2.y + 1.5, 1.9)
	var pb := PlaceKit.on_ground(root, b2.x - 1.0, b2.y - 2.5, 1.9)
	for e: Vector3 in [pa, pb]:
		BuildKit.box(root, Vector3(0.08, 1.95, 0.08), e - Vector3(0, 0.95, 0), PlaceKit.mat("wood_old"), true)
	PlaceDetail.cable(root, pa, pb, 0.25, 0.004, Color(0.85, 0.85, 0.8))
	for k in 2:
		var t := 0.35 + k * 0.3
		var q := pa.lerp(pb, t) - Vector3(0, sin(t * PI) * 0.25 + 0.28, 0)
		BuildKit.box(root, Vector3(0.45, 0.6, 0.01), q, PlaceDetail.col([Color(0.2, 0.55, 0.7), Color(0.9, 0.6, 0.2)][k], 0.9), false, Vector3(0, rad_to_deg(atan2(pb.x - pa.x, pb.z - pa.z)) + 90.0, 0))
	PlaceDetail.litter(root, Vector3(0, 0, 0), 22.0, 1357, 140, ["leaf", "leaf", "twig", "paper"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z) + 0.03)
