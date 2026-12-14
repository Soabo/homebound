class_name RasthausWaldblick
extends RefCounted
## Rasthaus Waldblick an der B12 (Christian 14.12.2026: „neu und mit Liebe gestalten, hier einen LKW-Parkplatz“).
## Ein kleiner Autohof kurz vor der Grenze, seit dem Unfall wie stehengeblieben:
## Rasthaus (weißer Putz, dunkler Holzgiebel) mit Gaststube, Terrasse zum Wald und Laden (Funde wie bisher im Knoten
## „Shop“), Tankstelle mit Dach, Preismast an der Bundesstraße, PKW-Parkplatz, großer LKW-Parkplatz mit 16 Stellplätzen,
## LKW-Tankspur, Sanitärcontainer, Imbisswagen, abgestellte Sattelzüge und Auflieger, Fernfahrer-Lager.
## Der Sattelzug „DEG-RZ 117“ (Story) heißt weiter „SemiTruck“, Notiz lkw_raststation hängt daran.
## Lokal: +z = Süden (Bundesstraße bei z ≈ 46, Fahrbahnrand ≈ 40), +x = Osten.

const HWY_EDGE := 40.0                       ## Fahrbahnrand der B12
const HOF := Rect2(-22.0, -7.0, 30.0, 47.0)  ## PKW-Hof: x -22..8, z -7..40
const PARK := Rect2(8.0, -38.0, 34.0, 78.0)  ## LKW-Parkplatz: x 8..42, z -38..40
const BAY_W := 4.25                          ## Breite eines LKW-Stellplatzes
const ROW_N := Vector2(-38.0, -21.0)         ## nördliche Reihe (z von..bis)
const ROW_S := Vector2(-12.0, 5.0)           ## südliche Reihe


static func build(root: Node3D) -> void:
	_surfaces(root)
	var shop := _building(root)
	_shop_inside(shop)
	_restaurant_inside(shop)
	_terrace(shop)
	var canopy := _fuel_station(root)
	_price_pylon(root, Vector3(3.5, 0, 35.5))
	_car_park(root)
	var truck := _truck_park(root)
	_truck_fuel(root)
	_sanitary(root, Vector3(13.5, 0, 19.5))
	_snack_trailer(root, Vector3(20.5, 0, 26.0))
	_driver_camp(root)
	_lights(root)
	_guard_rails(root)
	_extras(root, canopy)
	PlaceKit.note(truck, "lkw_raststation", Vector3(9.85 + 0.5, 0.0, 0.4), true)


static func _g(root: Node3D, x: float, z: float) -> float:
	return PlaceKit.ground(root, x, z)


static func _paint() -> StandardMaterial3D:
	return PlaceDetail.col(Color(0.86, 0.86, 0.82), 0.7)


# --- Belag, Markierungen, Bordsteine -----------------------------------------------------------------

static func _surfaces(root: Node3D) -> void:
	var asphalt := PlaceKit.mat("asphalt")
	PlaceDetail.ground_patch(root, HOF, asphalt, 0.04, 2.0, "Hof")
	PlaceDetail.ground_patch(root, PARK, asphalt, 0.04, 2.0, "Truckpark")
	var paint := _paint()
	var worn := PlaceDetail.col(Color(0.66, 0.66, 0.62), 0.8)
	var yellow := PlaceDetail.col(Color(0.85, 0.68, 0.15), 0.7)
	# LKW-Stellplätze: Trennlinien, Nummern, „LKW“, Haltelinie
	for row in 2:
		var zr: Vector2 = [ROW_N, ROW_S][row]
		for k in 9:
			var x := PARK.position.x + k * BAY_W
			PlaceDetail.ground_line(root, Vector2(x, zr.x + 0.5), Vector2(x, zr.y - 0.3), 0.14, paint if k % 3 != 1 else worn)
		for k in 8:
			var cx := PARK.position.x + (k + 0.5) * BAY_W
			PlaceDetail.ground_text(root, str(row * 8 + k + 1), Vector2(cx, zr.y - 1.3), 0.0, 0.004)
			if k % 2 == 0:
				PlaceDetail.ground_text(root, "LKW", Vector2(cx, zr.y - 3.6), 0.0, 0.005, Color(0.8, 0.8, 0.76))
	# Fahrgassen: Pfeile (Einbahn: im Westen hinein, im Osten hinaus)
	for z: float in [-16.5, 9.5]:
		for x: float in [14.0, 25.0, 36.0]:
			_arrow(root, Vector2(x, z), 90.0, paint)
	for z: float in [12.0, 24.0, 33.0]:
		_arrow(root, Vector2(37.5, z), 0.0, paint)
	# Hof: Mittellinie der Einfahrt, Haltelinie zur B12, Zebrastreifen vor dem Rasthaus
	for k in 5:
		PlaceDetail.ground_line(root, Vector2(-6.0, 24.0 + k * 3.2), Vector2(-6.0, 25.6 + k * 3.2), 0.12, paint)
	PlaceDetail.ground_line(root, Vector2(-12.0, 38.8), Vector2(-6.2, 38.8), 0.4, paint)
	PlaceDetail.ground_line(root, Vector2(28.0, 38.8), Vector2(34.0, 38.8), 0.4, paint)
	for k in 6:
		PlaceDetail.ground_line(root, Vector2(-1.2 + k * 0.8, -5.2), Vector2(-1.2 + k * 0.8, -1.4), 0.4, worn)
	PlaceDetail.ground_text(root, "EINFAHRT", Vector2(-9.0, 31.0), 180.0, 0.005)
	PlaceDetail.ground_text(root, "LKW", Vector2(3.5, 9.5), 90.0, 0.007)
	_arrow(root, Vector2(3.5, 13.0), 90.0, paint)
	# Gelbe Sperrfläche vor der LKW-Tankspur
	for k in 6:
		PlaceDetail.ground_line(root, Vector2(24.0 + k * 0.9, 15.2), Vector2(25.2 + k * 0.9, 16.8), 0.25, yellow)
	# Ölflecken unter den Stellplätzen, Rinnen-Gullys
	var oil := PlaceDetail.col(Color(0.05, 0.05, 0.06, 0.55), 0.25)
	oil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var rng := RandomNumberGenerator.new()
	rng.seed = 1040
	for k in 22:
		var zr: Vector2 = [ROW_N, ROW_S][k % 2]
		var p := Vector2(rng.randf_range(PARK.position.x + 1.0, PARK.end.x - 1.0), rng.randf_range(zr.x + 3.0, zr.y - 2.0))
		BuildKit.cylinder(root, rng.randf_range(0.3, 0.9), 0.003, Vector3(p.x, _g(root, p.x, p.y) + 0.046, p.y), oil, false,
				Vector3.ZERO, -1.0, 14).scale = Vector3(1.0, 1.0, rng.randf_range(0.5, 1.0))
	var grate := PlaceDetail.col(Color(0.12, 0.12, 0.12), 0.5, 0.7)
	for p: Vector2 in [Vector2(25.0, -16.5), Vector2(25.0, 9.5), Vector2(-8.0, 20.0), Vector2(0.0, 2.0)]:
		BuildKit.box(root, Vector3(0.6, 0.02, 0.4), Vector3(p.x, _g(root, p.x, p.y) + 0.05, p.y), grate, false)
	# Bordsteine: Grünstreifen zwischen den Reihen, Rand zum Wald
	var curb := PlaceKit.mat("concrete")
	for seg: Array in [[Vector2(8.6, -38.0), Vector2(41.4, -38.0)], [Vector2(42.0, -38.0), Vector2(42.0, 14.0)],
			[Vector2(-22.0, -1.0), Vector2(-22.0, 38.0)], [Vector2(8.0, 5.0), Vector2(8.0, -7.0)]]:
		_curb(root, seg[0], seg[1], curb)
	# kahle Ebereschen am Nordrand vor dem Wildzaun
	for k in 4:
		var tp := PlaceKit.on_ground(root, 12.0 + k * 9.0, -40.6, 0.0)
		BuildKit.cylinder(root, 0.07, 3.2, tp + Vector3(0, 1.6, 0), PlaceKit.mat("bark"), true, Vector3.ZERO, 0.04, 7)
		for b in 4:
			var a := b * 1.6 + k
			BuildKit.beam_between(root, tp + Vector3(0, 2.2 + b * 0.25, 0), tp + Vector3(cos(a) * 0.9, 3.4 + b * 0.2, sin(a) * 0.9), 0.04, PlaceKit.mat("bark"))
		PlaceDetail.weeds(root, tp, 300 + k, 6, 1.0)


static func _arrow(root: Node3D, at: Vector2, yaw: float, mat: Material) -> void:
	var n := Node3D.new()
	n.position = Vector3(at.x, _g(root, at.x, at.y) + 0.05, at.y)
	n.rotation_degrees.y = yaw
	root.add_child(n)
	BuildKit.box(n, Vector3(0.25, 0.004, 2.4), Vector3(0, 0, -0.6), mat, false)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(n, Vector3(0.22, 0.004, 1.1), Vector3(s * 0.32, 0, 0.75), mat, false, Vector3(0, s * 35.0, 0))


static func _curb(root: Node3D, a: Vector2, b: Vector2, mat: Material) -> void:
	var d := b - a
	var n := int(ceil(d.length() / 2.0))
	for i in n:
		var p0 := a + d * float(i) / n
		var p1 := a + d * float(i + 1) / n
		var m := (p0 + p1) * 0.5
		BuildKit.box(root, Vector3(0.18, 0.18, (p1 - p0).length() - 0.02), Vector3(m.x, _g(root, m.x, m.y) + 0.07, m.y), mat, false,
				Vector3(0, rad_to_deg(atan2(d.x, d.y)), 0))


# --- Rasthaus ------------------------------------------------------------------------------------------

const HX := 9.0
const HZ := 5.0
const H := 3.4
const T := 0.24
const RISE := 2.4


## Rasthaus: Putzbau mit Satteldach (First in x), dunkle Holzgiebel, große Fenster; Gaststube im Westen, Laden im Osten.
static func _building(root: Node3D) -> Node3D:
	var h := Node3D.new()
	h.name = "Shop"
	h.position = PlaceKit.on_ground(root, -8.0, -13.0, 0.15)
	root.add_child(h)
	var wall := PlaceKit.mat("plaster")
	BuildKit.box(h, Vector3(HX * 2.0 + 0.3, 1.4, HZ * 2.0 + 0.3), Vector3(0, -0.7, 0), PlaceKit.mat("stone_dark"), true)
	var tiles := PlaceDetail.col(Color(0.56, 0.55, 0.52), 0.6)
	BuildKit.box(h, Vector3(9.8, 0.04, HZ * 2.0 - 0.2), Vector3(4.0, 0.02, 0), tiles, false)
	BuildKit.box(h, Vector3(7.8, 0.04, HZ * 2.0 - 0.2), Vector3(-5.0, 0.02, 0), PlaceKit.mat("furn"), false)
	var front := [Vector4(3.5, 3.0, 0.9, 2.5), Vector4(10.0, 1.8, 0.0, 2.4), Vector4(14.5, 3.6, 0.5, 2.6)]
	var back := [Vector4(3.0, 1.0, 0.0, 2.1), Vector4(15.0, 1.2, 1.2, 2.2)]
	var west := [Vector4(4.0, 4.0, 0.8, 2.6), Vector4(8.0, 1.0, 0.0, 2.2)]
	var east := [Vector4(4.0, 1.4, 1.0, 2.2)]
	var walls := {
		"Front": [BuildKit.wall(h, Vector2(-HX, HZ), Vector2(HX, HZ), 0.0, H, T, wall, front, "Front"), front],
		"Back": [BuildKit.wall(h, Vector2(HX, -HZ), Vector2(-HX, -HZ), 0.0, H, T, wall, back, "Back"), back],
		"West": [BuildKit.wall(h, Vector2(-HX, -HZ), Vector2(-HX, HZ), 0.0, H, T, wall, west, "West"), west],
		"East": [BuildKit.wall(h, Vector2(HX, HZ), Vector2(HX, -HZ), 0.0, H, T, wall, east, "East"), east],
	}
	var glass := Color(0.45, 0.52, 0.52, 0.38)
	for key: String in walls:
		var w: Node3D = walls[key][0]
		for o: Vector4 in walls[key][1]:
			if o.z > 0.01:
				PlaceDetail.window(w, Vector3(o.x, o.z, 0.0), 0.0, o.y, o.w - o.z, T, "rect", glass, "steel_dark", 1 if o.y > 2.0 else 0, false, "stone")
	# Glastür vorn (zweiflügelig, ein Flügel steht offen), Hintertür (Stahl, angelehnt), Terrassentür (Holz, offen)
	_glass_door(walls["Front"][0], 10.0, 1.8, 2.4)
	PlaceDetail.door(walls["Back"][0], Vector3(3.0, 0.0, -T * 0.25), 0.0, 0.96, 2.06, "steel", 14.0)
	PlaceDetail.door(walls["West"][0], Vector3(8.0, 0.0, -T * 0.25), 0.0, 0.96, 2.16, "plank", 70.0, false, "cabinet")
	# Innenwand Gaststube | Laden mit Durchgang
	BuildKit.wall(h, Vector2(-1.0, -HZ + T * 0.5), Vector2(-1.0, HZ - T * 0.5), 0.0, H, 0.14, wall, [Vector4(7.4, 2.0, 0.0, 2.3)], "Inner")
	# Decke, Dach, Giebel aus dunklem Holz
	BuildKit.box(h, Vector3(HX * 2.0, 0.1, HZ * 2.0), Vector3(0, H + 0.05, 0), PlaceDetail.col(Color(0.82, 0.8, 0.75), 0.9), false)
	var ang := rad_to_deg(atan2(RISE, HZ))
	var slope := sqrt(HZ * HZ + RISE * RISE) + 0.7
	for sz: float in [-1.0, 1.0]:
		BuildKit.box(h, Vector3(HX * 2.0 + 1.4, 0.14, slope), Vector3(0, H + RISE * 0.5 + 0.05, sz * (HZ * 0.5 + 0.3)), PlaceKit.mat("shingles"), true, Vector3(sz * ang, 0, 0))
		# Traufbrett + Rinne
		var ez := sz * (HZ + 0.62)
		var ey := H - 0.27
		BuildKit.box(h, Vector3(HX * 2.0 + 1.4, 0.18, 0.04), Vector3(0, ey, ez), PlaceKit.mat("wood_old"), false)
		PlaceDetail.gutter(h, Vector3(-HX - 0.6, ey - 0.08, ez + sz * 0.05), Vector3(HX + 0.6, ey - 0.08, ez + sz * 0.05), 0.0, "rust", Vector3(0, 0, sz * 0.4))
	BuildKit.box(h, Vector3(HX * 2.0 + 1.5, 0.12, 0.3), Vector3(0, H + RISE + 0.12, 0), PlaceKit.mat("wood_old"), false)
	var gable_wood := PlaceKit.mat("wood_old")
	for sx: float in [-1.0, 1.0]:
		BuildKit.gable(h, HZ * 2.0, RISE, T, Vector3(sx * (HX - T * 0.5), H, 0), 90.0, gable_wood)
		for sz: float in [-1.0, 1.0]:
			BuildKit.box(h, Vector3(0.04, 0.2, slope), Vector3(sx * (HX + 0.72), H + RISE * 0.5 - 0.05, sz * (HZ * 0.5 + 0.3)), gable_wood, false, Vector3(sz * ang, 0, 0))
		# kleines Giebelfenster mit Läden
		var gw := Node3D.new()
		gw.position = Vector3(sx * (HX + 0.02), H + 0.6, 0)
		gw.rotation_degrees.y = 90.0 * sx
		h.add_child(gw)
		BuildKit.box(gw, Vector3(0.7, 0.8, 0.02), Vector3(0, 0.4, 0.02), PlaceDetail.col(Color(0.05, 0.05, 0.06)), false)
		for s: float in [-1.0, 1.0]:
			BuildKit.box(gw, Vector3(0.36, 0.84, 0.04), Vector3(s * 0.56, 0.4, 0.06), PlaceDetail.col(Color(0.18, 0.3, 0.2), 0.7), false, Vector3(0, s * 25.0, 0))
	# Kamin
	BuildKit.box(h, Vector3(0.6, 2.2, 0.6), Vector3(-5.5, H + RISE - 0.2, -1.6), PlaceKit.mat("stone"), false)
	BuildKit.box(h, Vector3(0.75, 0.1, 0.75), Vector3(-5.5, H + RISE + 0.92, -1.6), PlaceKit.mat("concrete"), false)
	_facade(h)
	return h


## Glastür in einer Wandöffnung (Wandknoten: x entlang, +z außen); ein Flügel offen.
static func _glass_door(w: Node3D, at: float, width: float, height: float, labels := ["GEÖFFNET\n6 – 22 Uhr", "DRÜCKEN"]) -> void:
	var frame := PlaceDetail.col(Color(0.25, 0.26, 0.27), 0.4, 0.6)
	var gm := BuildKit.glass_mat()
	BuildKit.box(w, Vector3(width + 0.1, 0.08, T + 0.02), Vector3(at, height + 0.04, 0), frame, false)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(w, Vector3(0.06, height, T + 0.02), Vector3(at + sx * (width * 0.5 + 0.02), height * 0.5, 0), frame, false)
	for k in 2:
		var hinge := Node3D.new()
		var sx := -1.0 if k == 0 else 1.0
		hinge.position = Vector3(at + sx * width * 0.5, 0.0, 0.02)
		hinge.rotation_degrees.y = 0.0 if k == 0 else -62.0
		w.add_child(hinge)
		var lw := width * 0.5 - 0.02
		var c := Vector3(-sx * lw * 0.5, 0, 0)
		BuildKit.box(hinge, Vector3(lw, 0.1, 0.05), c + Vector3(0, 0.05, 0), frame, false)
		BuildKit.box(hinge, Vector3(lw, 0.06, 0.05), c + Vector3(0, height - 0.05, 0), frame, false)
		for s: float in [-1.0, 1.0]:
			BuildKit.box(hinge, Vector3(0.05, height, 0.05), c + Vector3(s * lw * 0.5, height * 0.5, 0), frame, false)
		BuildKit.box(hinge, Vector3(lw - 0.08, height - 0.16, 0.01), c + Vector3(0, height * 0.5, 0), gm, false)
		BuildKit.box(hinge, Vector3(0.03, 0.5, 0.03), c + Vector3(-sx * (lw * 0.5 - 0.12) * -1.0, 1.05, 0.06), PlaceKit.mat("metal"), false)
		if k == 0:
			BuildKit.collider_box(hinge, Vector3(lw, height, 0.06), c + Vector3(0, height * 0.5, 0))
		# Aufkleber „Geöffnet 6–22 Uhr“ und „DRÜCKEN“
		var l := PlacesDay.label(hinge, String(labels[k]), c + Vector3(0, 1.5, 0.012), 22, Color(0.95, 0.95, 0.9))
		l.pixel_size = 0.0025
	BuildKit.box(w, Vector3(width + 0.3, 0.02, 0.8), Vector3(at, 0.01, 0.55), PlaceDetail.col(Color(0.12, 0.12, 0.12), 1.0), false)   # Fußmatte


## Fassade: Schriftband, Vordach, Wandlampen, Fensterläden, Blumenkästen, Hausnummer, Öffnungszeiten.
static func _facade(h: Node3D) -> void:
	var z := HZ + T * 0.5
	var green := PlaceDetail.col(Color(0.12, 0.24, 0.16), 0.6)
	var cream := Color(0.95, 0.9, 0.75)
	BuildKit.box(h, Vector3(13.0, 0.62, 0.08), Vector3(0, 2.98, z + 0.05), green, false)
	BuildKit.box(h, Vector3(13.1, 0.04, 0.1), Vector3(0, 3.3, z + 0.05), PlaceKit.mat("wood_old"), false)
	BuildKit.box(h, Vector3(13.1, 0.04, 0.1), Vector3(0, 2.66, z + 0.05), PlaceKit.mat("wood_old"), false)
	var l := PlacesDay.label(h, "RASTHAUS  WALDBLICK", Vector3(0.6, 2.98, z + 0.1), 100, cream)
	l.pixel_size = 0.0036
	# Tannen-Zeichen links vom Schriftzug
	var fir := PlaceDetail.col(cream, 0.6)
	for k in 3:
		BuildKit.box(h, Vector3(0.36 - k * 0.1, 0.1, 0.02), Vector3(-5.6, 2.82 + k * 0.12, z + 0.1), fir, false)
	BuildKit.box(h, Vector3(0.05, 0.12, 0.02), Vector3(-5.6, 2.74, z + 0.1), fir, false)
	PlacesDay.label(h, "Gaststube", Vector3(-5.5, 2.52, z + 0.04), 30, Color(0.2, 0.2, 0.2))
	PlacesDay.label(h, "Shop · Kaffee · Zeitungen", Vector3(5.5, 2.73, z + 0.04), 26, Color(0.2, 0.2, 0.2))
	# Vordach über der Tür
	var steel := PlaceDetail.col(Color(0.3, 0.31, 0.32), 0.4, 0.6)
	BuildKit.box(h, Vector3(3.2, 0.08, 1.6), Vector3(1.0, 2.6, z + 0.8), steel, false, Vector3(-6, 0, 0))
	for sx: float in [-1.0, 1.0]:
		BuildKit.beam_between(h, Vector3(1.0 + sx * 1.4, 3.2, z), Vector3(1.0 + sx * 1.4, 2.62, z + 1.5), 0.03, steel)
	# Wandlampen (die über der Tür brennt noch)
	PlaceDetail.lamp(h, Vector3(-2.3, 2.3, z), "wall", false)
	PlaceDetail.lamp(h, Vector3(3.2, 2.3, z), "wall", true, 0.0, Color(1.0, 0.82, 0.55), 0.8, 6.0)
	# Fensterläden an den Gaststuben-Fenstern (grün), Blumenkästen mit vertrocknetem Zeug
	for xw: float in [-5.5]:
		for s: float in [-1.0, 1.0]:
			BuildKit.box(h, Vector3(0.75, 1.7, 0.05), Vector3(xw + s * 1.9, 1.7, z + 0.04), green, false)
			for k in 5:
				BuildKit.box(h, Vector3(0.6, 0.03, 0.06), Vector3(xw + s * 1.9, 1.0 + k * 0.34, z + 0.07), PlaceDetail.col(Color(0.1, 0.2, 0.13), 0.7), false)
		BuildKit.box(h, Vector3(2.8, 0.22, 0.25), Vector3(xw, 0.78, z + 0.2), PlaceKit.mat("wood_old"), false)
		for k in 9:
			BuildKit.cylinder(h, 0.008, 0.25, Vector3(xw - 1.2 + k * 0.3, 1.0, z + 0.2), PlaceDetail.col(Color(0.35, 0.28, 0.18)), false, Vector3(k * 7.0 - 28.0, 0, 0), 0.002, 4)
	PlaceDetail.sign(h, "Öffnungszeiten\nMo–So  6:00 – 22:00\nKüche bis 21:00\n\nWarme Küche · Brotzeit\nKaffee to go", Vector3(2.5, 1.45, z + 0.02), Vector2(0.42, 0.5), 0.0, Color(0.95, 0.95, 0.92), Color(0.1, 0.1, 0.1), 18)
	PlaceDetail.sign(h, "12", Vector3(8.6, 2.4, z + 0.02), Vector2(0.22, 0.18), 0.0, Color(0.15, 0.3, 0.6), Color(0.95, 0.95, 0.95), 40)
	# Gehweg mit Kante vor dem Haus
	BuildKit.box(h, Vector3(HX * 2.0 + 1.0, 0.16, 1.8), Vector3(0, -0.06, z + 0.95), PlaceKit.mat("paving"), true)
	# Felgen an der Hauswand (Christian 14.12.) – liegen jetzt beim Laden an der Ostseite
	for k in 3:
		var rim := VehicleModel.build(h, "rim")
		rim.name = "Rim%d" % k
		rim.position = Vector3(HX + 0.3, 0.0, 2.6 - k * 0.55)
		rim.rotation_degrees = Vector3(0, 90, -12)


# --- Laden ---------------------------------------------------------------------------------------------

static func _shop_inside(h: Node3D) -> void:
	var dark := PlaceDetail.col(Color(0.1, 0.1, 0.1), 0.5)
	var white := PlaceDetail.col(Color(0.88, 0.88, 0.86), 0.5)
	# zwei Regalreihen (Gondeln) mit Waren
	for k in 2:
		var gz := -2.8 + k * 2.0
		var g := Node3D.new()
		g.position = Vector3(2.5, 0.04, gz)
		h.add_child(g)
		BuildKit.box(g, Vector3(5.0, 1.6, 0.08), Vector3(0, 0.8, 0), white, true)
		for lv in 4:
			for s: float in [-1.0, 1.0]:
				BuildKit.box(g, Vector3(5.0, 0.03, 0.34), Vector3(0, 0.12 + lv * 0.48, s * 0.21), white, false)
				var kinds: Array = [["cans", "boxes"], ["bottles", "jars"], ["boxes", "cans"], ["jars", "bottles"]][lv]
				PlaceDetail.clutter(g, Vector3(0, 0.14 + lv * 0.48, s * 0.21), Vector2(4.8, 0.28), 700 + k * 10 + lv * 2 + int(s + 1.0), 9, kinds)
			BuildKit.box(g, Vector3(5.0, 0.06, 0.04), Vector3(0, 0.1 + lv * 0.48, 0.4), PlaceDetail.col(Color(0.85, 0.15, 0.12), 0.5), false)
		BuildKit.box(g, Vector3(0.05, 1.7, 0.8), Vector3(2.52, 0.85, 0), PlaceDetail.col(Color(0.2, 0.35, 0.25), 0.6), true)
		var tag := PlacesDay.label(g, ["Konserven · Brot · Süßes", "Getränke · Haushalt · Hygiene"][k], Vector3(2.55, 1.85, 0), 26, Color(0.15, 0.15, 0.15), 90.0)
		tag.pixel_size = 0.003
	# umgefallene Ware im Gang
	for k in 4:
		BuildKit.cylinder(h, 0.04, 0.11, Vector3(1.0 + k * 0.4, 0.08, -1.8 + (k % 2) * 0.2), PlaceDetail.col(Color(0.7, 0.2, 0.15), 0.4, 0.6), false, Vector3(90, k * 50.0, 0), -1.0, 10)
	# Kühlregal an der Rückwand (leuchtet schwach)
	var fridge := BuildKit.emissive_mat(Color(0.75, 0.88, 1.0), 0.35)
	BuildKit.box(h, Vector3(4.5, 2.1, 0.7), Vector3(3.2, 1.07, -4.45), white, true)
	BuildKit.box(h, Vector3(4.3, 1.8, 0.01), Vector3(3.2, 1.1, -4.09), fridge, false)
	for k in 4:
		BuildKit.box(h, Vector3(0.03, 1.85, 0.03), Vector3(1.2 + k * 1.33, 1.1, -4.07), dark, false)
		PlaceDetail.clutter(h, Vector3(3.2, 0.3 + k * 0.45, -4.4), Vector2(4.0, 0.4), 740 + k, 10, ["bottles"])
	PlacesDay.label(h, "KÜHLWARE", Vector3(3.2, 2.2, -4.08), 30, Color(0.15, 0.3, 0.55))
	# Kasse: Theke, Kasse, Zigarettenregal, Lotto
	var counter := Node3D.new()
	counter.position = Vector3(7.0, 0.04, 2.6)
	h.add_child(counter)
	BuildKit.box(counter, Vector3(0.8, 1.0, 2.6), Vector3(0, 0.5, 0), PlaceKit.mat("cabinet"), true)
	BuildKit.box(counter, Vector3(0.9, 0.05, 2.7), Vector3(0, 1.02, 0), PlaceDetail.col(Color(0.3, 0.3, 0.3), 0.3), false)
	BuildKit.box(counter, Vector3(0.36, 0.22, 0.3), Vector3(0.1, 1.15, -0.6), dark, false)
	BuildKit.box(counter, Vector3(0.3, 0.16, 0.005), Vector3(-0.08, 1.25, -0.6), BuildKit.emissive_mat(Color(0.2, 0.5, 0.3), 0.25), false, Vector3(0, -90, 0))
	BuildKit.box(counter, Vector3(0.25, 0.03, 0.35), Vector3(-0.15, 1.06, 0.2), PlaceDetail.col(Color(0.15, 0.15, 0.15)), false)   # Kartenterminal
	PlaceDetail.clutter(counter, Vector3(0, 1.04, 0.8), Vector2(0.5, 0.6), 760, 5, ["boxes", "papers"])
	PlaceKit.note(h, "rast_zettel", Vector3(7.0, 1.08, 2.1))
	# Zigarettenregal hinter der Kasse: Schrank mit Fächern voller bunter Schachteln
	BuildKit.box(h, Vector3(0.4, 2.0, 2.4), Vector3(8.65, 1.04, 2.6), PlaceKit.mat("cabinet"), true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 761
	for row in 6:
		BuildKit.box(h, Vector3(0.02, 0.02, 2.3), Vector3(8.44, 0.5 + row * 0.25, 2.6), PlaceKit.mat("metal"), false)
		for k in 14:
			var c := Color.from_hsv(rng.randf(), rng.randf_range(0.3, 0.8), rng.randf_range(0.5, 0.95))
			BuildKit.box(h, Vector3(0.05, 0.19, 0.12), Vector3(8.43, 0.6 + row * 0.25, 1.55 + k * 0.155), PlaceDetail.col(c, 0.6), false)
	PlaceDetail.sign(h, "LOTTO\nToto · Rubbellose", Vector3(8.84, 2.4, 2.6), Vector2(1.2, 0.4), -90.0, Color(0.85, 0.75, 0.1), Color(0.6, 0.05, 0.05), 28)
	# Kaffeeautomat mit Bechern, Zeitungsständer, Autozubehör, Werbeaufsteller
	var cm := Node3D.new()
	cm.position = Vector3(8.5, 0.04, -1.0)
	cm.rotation_degrees.y = -90.0
	h.add_child(cm)
	BuildKit.box(cm, Vector3(0.7, 1.8, 0.6), Vector3(0, 0.9, 0), PlaceDetail.col(Color(0.18, 0.12, 0.08), 0.5), true)
	BuildKit.box(cm, Vector3(0.5, 0.35, 0.01), Vector3(0, 1.35, 0.305), BuildKit.emissive_mat(Color(0.9, 0.6, 0.3), 0.3), false)
	PlacesDay.label(cm, "KAFFEE\n1,80 €", Vector3(0, 1.35, 0.32), 28, Color(0.15, 0.08, 0.04))
	for k in 5:
		BuildKit.cylinder(cm, 0.035, 0.09, Vector3(-0.45 - (k % 2) * 0.08, 1.05 + 0.0, 0.1 - k * 0.08), PlaceDetail.col(Color(0.95, 0.95, 0.92), 0.6), false, Vector3.ZERO, 0.04, 8)
	var rack := Node3D.new()
	rack.position = Vector3(0.0, 0.04, 3.9)
	h.add_child(rack)
	BuildKit.box(rack, Vector3(1.0, 1.3, 0.35), Vector3(0, 0.65, 0), PlaceKit.mat("metal"), true)
	for k in 3:
		var p := PlaceDetail.sign(rack, ["WALDKURIER\nFörster Wendt weiter vermisst", "WALDKURIER\nRauhpercht'n: Xare bleibt verschwunden", "Bayerwald-Bote\nWintereinbruch an der Grenze"][k],
				Vector3(-0.3 + k * 0.3, 0.6 + k * 0.25, 0.19), Vector2(0.28, 0.38), 0.0, Color(0.9, 0.88, 0.82), Color(0.1, 0.1, 0.1), 12, false)
		p.rotation_degrees.x = -12.0
	PlaceDetail.shelf(h, Vector3(8.7, 0.04, -3.2), -90.0, Vector3(1.6, 1.8, 0.4), 4, "cabinet")
	PlaceDetail.clutter(h, Vector3(8.7, 0.5, -3.2), Vector2(0.3, 1.5), 762, 6, ["bottles", "boxes"])
	PlaceDetail.sign(h, "AUTOZUBEHÖR\nÖl · Frostschutz · Birnen", Vector3(8.84, 2.0, -3.2), Vector2(1.0, 0.3), -90.0, Color(0.15, 0.3, 0.6), Color(0.95, 0.95, 0.95), 22)
	# Funde (Namen bleiben – Spielstand)
	PlaceKit.loot(h, "Food", "food", 4, Vector3(1.5, 1.64, -2.8), "cans")
	PlaceKit.loot(h, "Water", "water", 4, Vector3(3.6, 1.64, -0.8), "bottles")
	PlaceKit.loot(h, "Rags", "cloth_dirty", 4, Vector3(4.3, 1.64, -2.8), "rags", 2)
	PlaceKit.loot(h, "Fuel", "fuel_can", 3, Vector3(8.3, 0.06, -4.4), "canister")
	PlaceKit.loot(h, "CarParts", "car_parts", 2, Vector3(7.6, 0.06, -3.3), "parts", 1)
	PlaceKit.loot(h, "Battery", "battery", 1, Vector3(8.55, 0.95, -3.6), "case")
	# Licht: Röhren an der Decke (aus), eine flackert
	for k in 3:
		var tube := BuildKit.emissive_mat(Color(0.9, 0.95, 1.0), 2.0 if k == 1 else 0.0)
		BuildKit.box(h, Vector3(1.3, 0.06, 0.14), Vector3(1.5 + k * 2.6, H - 0.05, -0.6), PlaceDetail.col(Color(0.8, 0.8, 0.8)), false)
		BuildKit.box(h, Vector3(1.2, 0.03, 0.1), Vector3(1.5 + k * 2.6, H - 0.09, -0.6), tube, false)
		if k == 1:
			var lt := OmniLight3D.new()
			lt.light_color = Color(0.85, 0.92, 1.0)
			lt.light_energy = 0.9
			lt.omni_range = 7.0
			lt.shadow_enabled = false
			lt.light_volumetric_fog_energy = 0.0
			lt.position = Vector3(4.1, H - 0.4, -0.6)
			h.add_child(lt)
			_flicker(h, [tube], lt, 1.2, 0.08, 4040)
	PlaceDetail.litter(h, Vector3(4.0, 0.06, 0), 3.5, 721, 25, ["paper", "leaf"])


## Flackern: Leuchtmaterialien + Licht gehen zufällig kurz aus.
static func _flicker(parent: Node3D, mats: Array, light: Light3D, energy: float, chance: float, seed_v: int) -> void:
	var timer := Timer.new()
	timer.wait_time = 0.11
	timer.autostart = true
	parent.add_child(timer)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var base: Array[float] = []
	for m: StandardMaterial3D in mats:
		base.append(m.emission_energy_multiplier)
	timer.timeout.connect(func() -> void:
		var off := rng.randf() < chance
		for i in mats.size():
			(mats[i] as StandardMaterial3D).emission_energy_multiplier = 0.0 if off else base[i]
		if light:
			light.light_energy = 0.0 if off else energy)


# --- Gaststube -----------------------------------------------------------------------------------------

static func _restaurant_inside(h: Node3D) -> void:
	var cloth := PlaceDetail.col(Color(0.72, 0.18, 0.16), 0.9)
	var white := PlaceDetail.col(Color(0.94, 0.94, 0.9), 0.4)
	var tables := [Vector3(-7.4, 0.04, -0.8), Vector3(-7.4, 0.04, 2.2), Vector3(-4.2, 0.04, 3.6), Vector3(-4.2, 0.04, 0.6)]
	for i in tables.size():
		var tp: Vector3 = tables[i]
		PlaceDetail.table(h, tp, Vector3(1.4, 0.76, 0.85), "table")
		BuildKit.box(h, Vector3(1.0, 0.005, 1.0), tp + Vector3(0, 0.765, 0), cloth, false, Vector3(0, 45, 0))
		for s: float in [-1.0, 1.0]:
			PlaceDetail.chair(h, tp + Vector3(-0.35, 0, s * 0.65), 0.0 if s > 0 else 180.0, "furn", i == 2 and s > 0)
			PlaceDetail.chair(h, tp + Vector3(0.35, 0, s * 0.65), 0.0 if s > 0 else 180.0, "furn")
		# Gedeck: Teller, Besteck, Glas; an einem Tisch ein halb gegessenes Essen
		for s: float in [-1.0, 1.0]:
			BuildKit.cylinder(h, 0.13, 0.015, tp + Vector3(s * 0.32, 0.775, s * 0.18), white, false, Vector3.ZERO, -1.0, 14)
			BuildKit.box(h, Vector3(0.02, 0.005, 0.2), tp + Vector3(s * 0.32 + 0.17, 0.775, s * 0.18), PlaceKit.mat("metal"), false)
		BuildKit.cylinder(h, 0.04, 0.12, tp + Vector3(0, 0.83, 0), PlaceDetail.col(Color(0.7, 0.75, 0.72, 0.5), 0.1), false, Vector3.ZERO, 0.045, 10)
		if i == 1:
			BuildKit.sphere(h, 0.06, tp + Vector3(-0.32, 0.8, -0.18), PlaceDetail.col(Color(0.85, 0.75, 0.45), 0.8), Vector3(1.0, 0.7, 1.0), 8)
			BuildKit.box(h, Vector3(0.14, 0.03, 0.1), tp + Vector3(-0.28, 0.8, -0.14), PlaceDetail.col(Color(0.35, 0.2, 0.12), 0.8), false)
			BuildKit.cylinder(h, 0.045, 0.09, tp + Vector3(0.32, 0.82, 0.18), white, false, Vector3.ZERO, 0.04, 10)
			BuildKit.box(h, Vector3(0.3, 0.003, 0.42), tp + Vector3(0.1, 0.772, 0.32), PlaceKit.mat("paper"), false, Vector3(0, 20, 0))
		# Tischaufsteller und Kerze
		BuildKit.box(h, Vector3(0.1, 0.14, 0.003), tp + Vector3(0.0, 0.84, -0.12), PlaceDetail.col(Color(0.95, 0.9, 0.7)), false, Vector3(-12, 0, 0))
	# Schanktheke mit Zapfhahn, Flaschenregal, Kaffeemaschine
	var bar := Node3D.new()
	bar.position = Vector3(-5.0, 0.04, -3.4)
	h.add_child(bar)
	BuildKit.box(bar, Vector3(5.2, 1.1, 0.6), Vector3(0, 0.55, 0), PlaceKit.mat("cabinet"), true)
	BuildKit.box(bar, Vector3(5.3, 0.06, 0.72), Vector3(0, 1.13, 0.04), PlaceKit.mat("table"), false)
	for k in 3:
		BuildKit.cylinder(bar, 0.025, 0.36, Vector3(-0.8 + k * 0.25, 1.34, 0.15), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 8)
		BuildKit.box(bar, Vector3(0.04, 0.12, 0.04), Vector3(-0.8 + k * 0.25, 1.5, 0.22), PlaceDetail.col(Color(0.1, 0.1, 0.1)), false)
	for k in 4:
		BuildKit.cylinder(bar, 0.18, 0.04, Vector3(-2.0 + k * 1.1, 0.72, 0.9), PlaceDetail.col(Color(0.25, 0.15, 0.1), 0.6), true, Vector3.ZERO, -1.0, 12)   # Barhocker
		BuildKit.cylinder(bar, 0.03, 0.7, Vector3(-2.0 + k * 1.1, 0.35, 0.9), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 6)
	for lv in 3:
		BuildKit.box(h, Vector3(4.6, 0.04, 0.3), Vector3(-5.0, 1.5 + lv * 0.4, -4.73), PlaceKit.mat("furn"), false)
		PlaceDetail.clutter(h, Vector3(-5.0, 1.52 + lv * 0.4, -4.73), Vector2(4.4, 0.22), 780 + lv, 12, ["bottles"])
	BuildKit.box(h, Vector3(0.5, 0.55, 0.45), Vector3(-7.2, 1.45, -3.4), PlaceDetail.col(Color(0.65, 0.66, 0.68), 0.3, 0.7), false)
	PlaceDetail.sign(h, "STAMMTISCH", Vector3(-7.4, 2.75, 2.2), Vector2(0.7, 0.2), 90.0, Color(0.3, 0.2, 0.12), Color(0.9, 0.8, 0.55), 24)
	BuildKit.cylinder(h, 0.004, 0.5, Vector3(-7.4, 3.1, 2.2), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 4)
	# Wände: Geweihe, Bilder vom Lusen, Uhr (steht auf 22:31), Garderobe mit vergessener Jacke
	for k in 3:
		var ant := VehicleModel.build(h, "antler")
		ant.position = Vector3(-8.8, 2.4, -3.0 + k * 1.2)
		ant.rotation_degrees.y = 90.0
		ant.scale = Vector3.ONE * 0.7
		BuildKit.box(h, Vector3(0.04, 0.26, 0.2), Vector3(-8.85, 2.35, -3.0 + k * 1.2), PlaceKit.mat("cabinet"), false)
	PlaceDetail.picture(h, Vector3(-4.0, 2.0, 4.86), Vector2(0.7, 0.5), 180.0)
	PlaceDetail.picture(h, Vector3(-1.2, 1.9, -1.6), Vector2(0.5, 0.65), -90.0)
	var clock := Node3D.new()
	clock.position = Vector3(-1.08, 2.6, 2.0)
	clock.rotation_degrees.y = -90.0
	h.add_child(clock)
	BuildKit.cylinder(clock, 0.18, 0.04, Vector3.ZERO, PlaceDetail.col(Color(0.95, 0.95, 0.92), 0.5), false, Vector3(90, 0, 0), -1.0, 18)
	BuildKit.box(clock, Vector3(0.015, 0.13, 0.01), Vector3(0.0, 0.065, 0.025), PlaceKit.mat("dark"), false, Vector3(0, 0, -150))   # 22 Uhr …
	BuildKit.box(clock, Vector3(0.012, 0.16, 0.01), Vector3(0.0, 0.08, 0.03), PlaceKit.mat("dark"), false, Vector3(0, 0, -186))   # … 31
	var coat := Vector3(-1.4, 0.04, 4.4)
	BuildKit.cylinder(h, 0.025, 1.8, coat + Vector3(0, 0.9, 0), PlaceKit.mat("cabinet"), true, Vector3.ZERO, -1.0, 8)
	BuildKit.box(h, Vector3(0.4, 0.8, 0.18), coat + Vector3(0.1, 1.3, 0.05), PlaceDetail.col(Color(0.15, 0.2, 0.3), 0.9), false, Vector3(0, 0, 6))
	# Lampen: Hängelampen über den Tischen (aus)
	for tp: Vector3 in tables:
		PlaceDetail.lamp(h, Vector3(tp.x, H - 0.5, tp.z), "hanging", false)
	PlaceDetail.cobweb(h, Vector3(-8.85, H - 0.05, -4.85), Vector3(1, 0, 0), Vector3(0, 0, 1), 0.4)


## Terrasse an der Westseite mit Blick in den Wald: Holzdeck, Geländer, Bierbänke, Schirme, Tafel.
static func _terrace(h: Node3D) -> void:
	var deck := Node3D.new()
	deck.name = "Terrace"
	deck.position = Vector3(-HX - 3.6, 0, 0)
	h.add_child(deck)
	var wood := PlaceKit.mat("wood_old")
	# Deck auf Stützen bis zum Boden
	BuildKit.box(deck, Vector3(7.0, 0.08, 9.0), Vector3(0, -0.04, 0), PlaceKit.mat("wood_h"), true)
	for sx: float in [-3.3, 0.0, 3.3]:
		for sz: float in [-4.3, 0.0, 4.3]:
			BuildKit.box(deck, Vector3(0.14, 1.2, 0.14), Vector3(sx, -0.65, sz), wood, false)
	for s: Array in [[Vector3(-3.45, 0, -4.45), Vector3(-3.45, 0, 4.45)], [Vector3(-3.45, 0, -4.45), Vector3(3.4, 0, -4.45)], [Vector3(-3.45, 0, 4.45), Vector3(1.0, 0, 4.45)]]:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var d := b - a
		var n := int(d.length() / 1.2)
		for i in n + 1:
			BuildKit.box(deck, Vector3(0.08, 1.0, 0.08), a + d * float(i) / n + Vector3(0, 0.5, 0), wood, false)
		var hr := BuildKit.box(deck, Vector3(0.1, 0.06, d.length()), (a + b) * 0.5 + Vector3(0, 1.0, 0), wood, true)
		hr.rotation.y = atan2(d.x, d.z)
		var hr2 := BuildKit.box(deck, Vector3(0.05, 0.05, d.length()), (a + b) * 0.5 + Vector3(0, 0.55, 0), wood, false)
		hr2.rotation.y = atan2(d.x, d.z)
	# Bierbankgarnituren
	for k in 3:
		var tp := Vector3(-1.2 + (k % 2) * 0.3, 0.0, -2.8 + k * 2.6)
		PlaceDetail.table(deck, tp, Vector3(2.2, 0.76, 0.5), "wood_old")
		for s: float in [-1.0, 1.0]:
			BuildKit.box(deck, Vector3(2.2, 0.05, 0.25), tp + Vector3(0, 0.47, s * 0.6), wood, true)
			for sx: float in [-0.9, 0.9]:
				BuildKit.box(deck, Vector3(0.04, 0.45, 0.2), tp + Vector3(sx, 0.225, s * 0.6), PlaceKit.mat("metal"), false)
		if k == 1:
			BuildKit.box(deck, Vector3(0.12, 0.06, 0.12), tp + Vector3(0.6, 0.79, 0), PlaceDetail.col(Color(0.5, 0.5, 0.48), 0.3, 0.6), false)  # Aschenbecher
	# zusammengeklappte Schirme in Ständern
	for k in 2:
		var up := Vector3(1.8, 0.0, -1.6 + k * 3.4)
		BuildKit.box(deck, Vector3(0.5, 0.12, 0.5), up + Vector3(0, 0.06, 0), PlaceKit.mat("concrete"), false)
		BuildKit.cylinder(deck, 0.025, 2.6, up + Vector3(0, 1.3, 0), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 6)
		BuildKit.cylinder(deck, 0.16, 1.6, up + Vector3(0, 1.85, 0), PlaceDetail.col(Color(0.75, 0.15, 0.12), 0.8), false, Vector3.ZERO, 0.04, 10)
	# Tafel mit dem Tagesgericht, Blumenkästen, gestapelte Stühle unter Plane
	var board := Node3D.new()
	board.position = Vector3(2.6, 0, 3.6)
	board.rotation_degrees.y = 200.0
	deck.add_child(board)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(board, Vector3(0.05, 1.1, 0.05), Vector3(s * 0.3, 0.52, s * 0.0 + 0.15), wood, false, Vector3(-12, 0, 0))
		BuildKit.box(board, Vector3(0.05, 1.1, 0.05), Vector3(s * 0.3, 0.52, -0.15), wood, false, Vector3(12, 0, 0))
	PlaceDetail.sign(board, "HEUTE\nSchweinsbraten mit Knödel  11,90\nKaiserschmarrn  8,50\nLeberkässemmel  3,80", Vector3(0, 0.75, 0.13), Vector2(0.6, 0.65), 0.0, Color(0.1, 0.12, 0.1), Color(0.92, 0.92, 0.88), 18)
	for k in 3:
		BuildKit.box(deck, Vector3(0.5, 0.9 + k * 0.0, 0.5), Vector3(2.7, 0.45 + k * 0.42, -3.6), PlaceKit.mat("furn"), k == 0)
	BuildKit.box(deck, Vector3(0.65, 0.02, 0.7), Vector3(2.7, 1.62, -3.6), PlaceDetail.col(Color(0.2, 0.3, 0.45), 0.8), false, Vector3(0, 0, 8))
	for k in 3:
		BuildKit.box(deck, Vector3(1.0, 0.22, 0.25), Vector3(-3.55, 1.12, -3.0 + k * 3.0), PlaceKit.mat("wood_old"), false)
	PlaceDetail.litter(deck, Vector3(0, 0.03, 0), 4.0, 790, 30, ["leaf", "twig"])


# --- Tankstelle ------------------------------------------------------------------------------------------

## PKW-Tankstelle: Dach auf vier Stützen mit rotem Band, zwei Zapfinseln, Licht unter dem Dach (eins flackert).
static func _fuel_station(root: Node3D) -> Vector3:
	var c := PlaceKit.on_ground(root, -9.0, 15.0)
	var white := PlaceKit.mat("white")
	var red := PlaceDetail.col(Color(0.75, 0.1, 0.08), 0.5)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			BuildKit.box(root, Vector3(0.45, 5.0, 0.45), c + Vector3(sx * 6.0, 2.5, sz * 3.2), white, true)
			BuildKit.box(root, Vector3(0.7, 0.9, 0.7), c + Vector3(sx * 6.0, 0.45, sz * 3.2), PlaceDetail.col(Color(0.85, 0.75, 0.1), 0.6), false)  # Anfahrschutz
	var roof := PlaceDetail.col(Color(0.88, 0.88, 0.85), 0.7)
	SnowCover.register(roof)
	BuildKit.box(root, Vector3(16.0, 0.9, 10.0), c + Vector3(0, 5.45, 0), roof, false)
	BuildKit.box(root, Vector3(16.1, 0.35, 10.1), c + Vector3(0, 5.2, 0), red, false)
	BuildKit.box(root, Vector3(15.6, 0.04, 9.6), c + Vector3(0, 4.98, 0), PlaceDetail.col(Color(0.78, 0.78, 0.76), 0.6), false)
	for side: float in [-1.0, 1.0]:
		var l := PlacesDay.label(root, "WALDBLICK", c + Vector3(0, 5.55, side * 5.06), 140, Color(0.75, 0.1, 0.08), 0.0 if side > 0 else 180.0)
		l.pixel_size = 0.006
	# Deckenleuchten: zwei brennen noch, eine davon flackert
	var lamps: Array = []
	for k in 6:
		var lp := c + Vector3(-4.5 + (k % 3) * 4.5, 4.95, -2.0 + (k / 3) * 4.0)
		var lm := BuildKit.emissive_mat(Color(1.0, 0.97, 0.9), 2.2 if k in [1, 4] else 0.0)
		BuildKit.box(root, Vector3(1.1, 0.04, 0.5), lp, lm, false)
		lamps.append(lm)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.95, 0.85)
	light.light_energy = 1.4
	light.omni_range = 11.0
	light.shadow_enabled = false
	light.light_volumetric_fog_energy = 0.0
	light.position = c + Vector3(0, 4.4, 0)
	root.add_child(light)
	_flicker(root, [lamps[4]], null, 0.0, 0.2, 515)
	# Zapfinseln
	for k in 2:
		var ip := c + Vector3(-3.0 + k * 6.0, 0, 0)
		BuildKit.box(root, Vector3(1.4, 0.22, 4.6), ip + Vector3(0, 0.11, 0), PlaceKit.mat("concrete"), true)
		for s: float in [-1.0, 1.0]:
			BuildKit.cylinder(root, 0.1, 1.0, ip + Vector3(0, 0.6, s * 2.1), PlaceDetail.col(Color(0.85, 0.7, 0.1), 0.5), true, Vector3.ZERO, -1.0, 10)
		_pump(root, ip + Vector3(0, 0.22, 0), k)
		# Papiertuchspender, Eimer mit Abzieher, Mülleimer
		BuildKit.box(root, Vector3(0.3, 0.4, 0.2), ip + Vector3(0.3, 1.1, -1.4), PlaceDetail.col(Color(0.2, 0.35, 0.6), 0.5), false)
		PlaceDetail.bucket(root, ip + Vector3(-0.45, 0.22, 1.5), "metal")
		BuildKit.cylinder(root, 0.015, 0.7, ip + Vector3(-0.45, 0.6, 1.5), PlaceDetail.col(Color(0.1, 0.1, 0.1)), false, Vector3(0, 0, 10), -1.0, 4)
		BuildKit.cylinder(root, 0.2, 0.75, ip + Vector3(0.3, 0.6, 1.7), PlaceDetail.col(Color(0.2, 0.3, 0.25), 0.6, 0.3), true, Vector3.ZERO, -1.0, 12)
	# Luft & Wasser
	var air := PlaceKit.on_ground(root, 0.5, 8.0)
	BuildKit.box(root, Vector3(0.45, 1.5, 0.35), air + Vector3(0, 0.75, 0), PlaceDetail.col(Color(0.15, 0.35, 0.7), 0.5, 0.3), true)
	PlacesDay.label(root, "LUFT\nWASSER", air + Vector3(0, 1.25, 0.18), 30, Color(0.95, 0.95, 0.95))
	HandKit.tube(root, PackedVector3Array([air + Vector3(0.22, 1.0, 0.0), air + Vector3(0.5, 0.25, 0.25), air + Vector3(0.3, 0.6, 0.45)]), 0.012, PlaceKit.mat("dark"), 5)
	return c


## Zapfsäule: Gehäuse, zwei Anzeigen (eine glimmt), Zapfpistolen im Halter, Schläuche, Preisschilder.
static func _pump(root: Node3D, at: Vector3, k: int) -> void:
	var n := Node3D.new()
	n.position = at
	root.add_child(n)
	var body := PlaceDetail.col(Color(0.92, 0.92, 0.9), 0.4)
	var red := PlaceDetail.col(Color(0.75, 0.1, 0.08), 0.5)
	var dark := PlaceDetail.col(Color(0.07, 0.07, 0.07), 0.5)
	BuildKit.box(n, Vector3(0.7, 1.9, 1.1), Vector3(0, 0.95, 0), body, true)
	BuildKit.box(n, Vector3(0.74, 0.25, 1.14), Vector3(0, 1.98, 0), red, false)
	for s: float in [-1.0, 1.0]:
		var face := Node3D.new()
		face.position = Vector3(s * 0.36, 0, 0)
		face.rotation_degrees.y = 90.0 * s
		n.add_child(face)
		BuildKit.box(face, Vector3(0.6, 0.36, 0.01), Vector3(0, 1.45, 0), dark, false)
		var lit := BuildKit.emissive_mat(Color(0.3, 0.9, 0.4), 0.6 if (k == 0 and s > 0) else 0.0)
		BuildKit.box(face, Vector3(0.5, 0.1, 0.005), Vector3(0, 1.52, 0.008), lit, false)
		if k == 0 and s > 0:
			PlacesDay.label(face, "0,00   0,00", Vector3(0, 1.52, 0.014), 20, Color(0.4, 1.0, 0.5)).pixel_size = 0.002
		for j in 3:
			var fuel_c := [Color(0.1, 0.1, 0.1), Color(0.1, 0.55, 0.2), Color(0.1, 0.3, 0.7)][j] as Color
			BuildKit.box(face, Vector3(0.14, 0.1, 0.01), Vector3(-0.2 + j * 0.2, 1.18, 0.005), PlaceDetail.col(fuel_c, 0.5), false)
			# Zapfpistole im Halter + Schlauch
			BuildKit.box(face, Vector3(0.06, 0.18, 0.1), Vector3(-0.2 + j * 0.2, 0.9, 0.06), dark, false, Vector3(-15, 0, 0))
			HandKit.tube(face, PackedVector3Array([Vector3(-0.2 + j * 0.2, 1.75, 0.02), Vector3(-0.2 + j * 0.2 + 0.05, 1.1, 0.35), Vector3(-0.2 + j * 0.2, 0.82, 0.1)]), 0.014, dark, 5)
		PlacesDay.label(face, "Diesel   Super E10   Super", Vector3(0, 1.05, 0.012), 16, Color(0.2, 0.2, 0.2)).pixel_size = 0.0022


## Preismast an der B12: Autohof-Name, Tanne, Preise, Hinweise auf Restaurant, Duschen, LKW-Parkplatz.
static func _price_pylon(root: Node3D, pos: Vector3) -> void:
	var p := PlaceKit.on_ground(root, pos.x, pos.z)
	var n := Node3D.new()
	n.name = "Pylon"
	n.position = p
	n.rotation_degrees.y = 0.0
	root.add_child(n)
	var steel := PlaceDetail.col(Color(0.55, 0.56, 0.56), 0.4, 0.6)
	BuildKit.box(n, Vector3(1.8, 0.4, 0.6), Vector3(0, 0.2, 0), PlaceKit.mat("concrete"), true)
	for sx: float in [-0.65, 0.65]:
		BuildKit.box(n, Vector3(0.16, 8.0, 0.16), Vector3(sx, 4.0, 0), steel, true)
	var green := PlaceDetail.col(Color(0.1, 0.24, 0.15), 0.5)
	BuildKit.box(n, Vector3(1.8, 2.2, 0.35), Vector3(0, 7.0, 0), green, false)
	for side: float in [-1.0, 1.0]:
		var face := Node3D.new()
		face.position = Vector3(0, 0, side * 0.18)
		face.rotation_degrees.y = 0.0 if side > 0 else 180.0
		n.add_child(face)
		var fir := PlaceDetail.col(Color(0.95, 0.9, 0.75), 0.5)
		for k in 4:
			BuildKit.box(face, Vector3(0.9 - k * 0.2, 0.18, 0.01), Vector3(0, 7.3 + k * 0.2, 0.0), fir, false)
		var t := PlacesDay.label(face, "AUTOHOF\nWALDBLICK", Vector3(0, 6.65, 0.012), 60, Color(0.95, 0.9, 0.75))
		t.pixel_size = 0.005
		PlaceDetail.sign(face, "Diesel        1,79\nSuper E10   1,85\nSuper          1,92\nAdBlue        0,89", Vector3(0, 5.2, 0.0), Vector2(1.6, 1.1), 0.0, Color(0.06, 0.06, 0.06), Color(1.0, 0.75, 0.2), 30)
		PlaceDetail.sign(face, "Restaurant · Shop\nDuschen · WC", Vector3(0, 4.25, 0.0), Vector2(1.6, 0.5), 0.0, Color(0.92, 0.92, 0.88), Color(0.1, 0.1, 0.1), 24)
		PlaceDetail.sign(face, "LKW-Parkplatz  24 h", Vector3(0, 3.8, 0.0), Vector2(1.6, 0.3), 0.0, Color(0.15, 0.3, 0.65), Color(0.95, 0.95, 0.95), 24)
	# Lampen beleuchten den Mast von unten (aus)
	for side: float in [-1.0, 1.0]:
		PlaceDetail.lamp(n, Vector3(0, 0.45, side * 0.4), "flood", false, 0.0 if side > 0 else 180.0)


# --- PKW-Parkplatz ---------------------------------------------------------------------------------------

static func _car_park(root: Node3D) -> void:
	var paint := _paint()
	for k in 9:
		var x := -20.0 + k * 2.6
		PlaceDetail.ground_line(root, Vector2(x, -6.0), Vector2(x, -1.2), 0.12, paint)
	# Behindertenparkplatz (blaues Feld + Zeichen)
	var blue := PlaceDetail.col(Color(0.15, 0.3, 0.65), 0.6)
	BuildKit.box(root, Vector3(2.4, 0.004, 4.6), PlaceKit.on_ground(root, 0.5, -3.6, 0.05), blue, false)
	PlaceDetail.ground_text(root, "P", Vector2(0.5, -3.0), 0.0, 0.008, Color(0.95, 0.95, 0.95), 0.056)
	# verlassene Autos
	_car(root, "CarRed", Vector3(-17.4, 0, -3.5), 3.0, Color(0.45, 0.08, 0.07), "")
	_car(root, "CarGrey", Vector3(-9.6, 0, -3.4), -4.0, Color(0.55, 0.57, 0.58), "door")
	_car(root, "CarGreen", Vector3(-12.2, 0, 4.5), 74.0, Color(0.16, 0.28, 0.2), "flat")
	var wreck := VehicleModel.build(root, "pickup_wreck")
	wreck.name = "OldPickup"
	wreck.position = PlaceKit.on_ground(root, -19.0, 24.0)
	wreck.rotation_degrees.y = 160.0
	# Fahrradständer, Hundewiese-Schild, Picknickplatz am Waldrand
	var bs := PlaceKit.on_ground(root, 3.2, -6.4)
	for k in 5:
		BuildKit.cylinder(root, 0.02, 0.8, bs + Vector3(k * 0.4, 0.4, 0), PlaceKit.mat("metal"), false, Vector3(0, 0, 90), -1.0, 6)
		HandKit.tube(root, HandKit.arc(bs + Vector3(k * 0.4, 0.0, 0), 0.35, 0, 180, 8), 0.018, PlaceKit.mat("metal"), 6, Vector3(1, 0, 0))
	for k in 2:
		var tp := PlaceKit.on_ground(root, -20.0, 8.0 + k * 4.0)
		PlaceDetail.table(root, tp, Vector3(1.8, 0.75, 0.7), "wood_old", 90.0)
		for s: float in [-1.0, 1.0]:
			BuildKit.box(root, Vector3(0.3, 0.05, 1.8), tp + Vector3(s * 0.65, 0.45, 0), PlaceKit.mat("wood_old"), true)
	CheckpointMauth._post_sign(root, PlaceKit.on_ground(root, -21.0, 16.0), "Hunde bitte\nan die Leine", 90.0, Color(0.2, 0.45, 0.25), Color(0.95, 0.95, 0.95))
	# Telefonzelle (Gelb, Hörer hängt herunter)
	var ph := PlaceKit.on_ground(root, 6.0, -5.0)
	var booth := Node3D.new()
	booth.name = "PhoneBooth"
	booth.position = ph
	booth.rotation_degrees.y = 180.0
	root.add_child(booth)
	var yellow := PlaceDetail.col(Color(0.95, 0.78, 0.1), 0.5)
	BuildKit.box(booth, Vector3(1.0, 0.1, 1.0), Vector3(0, 0.05, 0), PlaceKit.mat("concrete"), false)
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.5, 0.5]:
			BuildKit.box(booth, Vector3(0.06, 2.3, 0.06), Vector3(sx, 1.2, sz), yellow, true)
	for side in 3:
		var w := Node3D.new()
		w.rotation_degrees.y = side * 90.0 + 90.0
		booth.add_child(w)
		BuildKit.box(w, Vector3(0.94, 1.6, 0.01), Vector3(0, 1.3, 0.5), PlaceKit.mat("glass"), false)
		BuildKit.box(w, Vector3(0.94, 0.3, 0.02), Vector3(0, 0.3, 0.5), yellow, false)
	BuildKit.box(booth, Vector3(1.06, 0.3, 1.06), Vector3(0, 2.45, 0), yellow, false)
	PlacesDay.label(booth, "TELEFON", Vector3(0, 2.45, 0.54), 30, Color(0.1, 0.1, 0.1))
	BuildKit.box(booth, Vector3(0.35, 0.5, 0.14), Vector3(0, 1.45, -0.42), PlaceDetail.col(Color(0.2, 0.2, 0.2), 0.5, 0.4), false)
	BuildKit.box(booth, Vector3(0.06, 0.2, 0.06), Vector3(0.05, 0.75, -0.3), PlaceKit.mat("dark"), false, Vector3(10, 0, 0))
	HandKit.tube(booth, PackedVector3Array([Vector3(0.12, 1.3, -0.36), Vector3(0.18, 1.0, -0.3), Vector3(0.05, 0.86, -0.3)]), 0.008, PlaceKit.mat("dark"), 4)


## Einfaches, aber stimmiges Auto: Karosserie, Kabine mit Scheiben, Räder mit Felgen, Lichter, Kennzeichen.
## state "" | "door" (Fahrertür offen, Innenlicht glimmt) | "flat" (platte Reifen, schief).
static func _car(root: Node3D, n: String, pos: Vector3, yaw: float, color: Color, state: String) -> Node3D:
	var car := Node3D.new()
	car.name = n
	car.position = PlaceKit.on_ground(root, pos.x, pos.z)
	car.rotation_degrees.y = yaw
	root.add_child(car)
	var paint := PlaceDetail.col(color, 0.35, 0.4)
	SnowCover.register(paint)
	var dark := PlaceDetail.col(Color(0.05, 0.05, 0.05), 0.8)
	var glass := PlaceDetail.col(Color(0.12, 0.15, 0.17), 0.1, 0.3)
	var chrome := PlaceDetail.col(Color(0.7, 0.7, 0.72), 0.25, 0.9)
	var lift := -0.12 if state == "flat" else 0.0
	BuildKit.box(car, Vector3(1.78, 0.62, 4.3), Vector3(0, 0.62 + lift, 0), paint, true)
	BuildKit.box(car, Vector3(1.6, 0.06, 2.1), Vector3(0, 1.35 + lift, -0.2), paint, false)
	# Kabine: Säulen + Scheiben
	for s: float in [-1.0, 1.0]:
		BuildKit.box(car, Vector3(0.02, 0.38, 1.9), Vector3(s * 0.79, 1.13 + lift, -0.2), glass, false)
		BuildKit.box(car, Vector3(0.06, 0.42, 0.08), Vector3(s * 0.77, 1.13 + lift, -0.2), paint, false)
	BuildKit.box(car, Vector3(1.56, 0.46, 0.02), Vector3(0, 1.12 + lift, 0.92), glass, false, Vector3(-30, 0, 0))
	BuildKit.box(car, Vector3(1.56, 0.42, 0.02), Vector3(0, 1.12 + lift, -1.3), glass, false, Vector3(25, 0, 0))
	for s: float in [-1.0, 1.0]:
		BuildKit.box(car, Vector3(0.08, 0.44, 0.06), Vector3(s * 0.76, 1.12 + lift, 0.92), paint, false, Vector3(-30, 0, 0))
		BuildKit.box(car, Vector3(0.08, 0.44, 0.06), Vector3(s * 0.76, 1.12 + lift, -1.3), paint, false, Vector3(25, 0, 0))
	# Räder
	for sx: float in [-0.86, 0.86]:
		for sz: float in [-1.35, 1.35]:
			var r := 0.33 if state != "flat" or sz > 0 else 0.25
			BuildKit.cylinder(car, r, 0.22, Vector3(sx, r, sz), dark, false, Vector3(0, 0, 90), -1.0, 14)
			BuildKit.cylinder(car, 0.18, 0.23, Vector3(sx, r, sz), chrome, false, Vector3(0, 0, 90), -1.0, 10)
	# Lichter, Grill, Stoßstangen, Kennzeichen, Spiegel
	for s: float in [-1.0, 1.0]:
		BuildKit.box(car, Vector3(0.36, 0.14, 0.02), Vector3(s * 0.62, 0.78 + lift, 2.15), PlaceDetail.col(Color(0.9, 0.9, 0.85), 0.2), false)
		BuildKit.box(car, Vector3(0.3, 0.14, 0.02), Vector3(s * 0.65, 0.8 + lift, -2.15), PlaceDetail.col(Color(0.6, 0.05, 0.05), 0.3), false)
		BuildKit.box(car, Vector3(0.05, 0.1, 0.16), Vector3(s * 0.95, 1.0 + lift, 0.75), paint, false)
	for e: float in [-1.0, 1.0]:
		BuildKit.box(car, Vector3(1.8, 0.16, 0.12), Vector3(0, 0.42 + lift, e * 2.17), dark, false)
		BuildKit.box(car, Vector3(0.52, 0.11, 0.01), Vector3(0, 0.55 + lift, e * 2.235), PlaceDetail.col(Color(0.95, 0.95, 0.92), 0.5), false)
	BuildKit.box(car, Vector3(0.9, 0.16, 0.02), Vector3(0, 0.78 + lift, 2.155), dark, false)
	if state == "flat":
		car.rotation_degrees.z = -2.5
	if state == "door":
		var door := Node3D.new()
		door.position = Vector3(-0.9, 0, 0.55)
		door.rotation_degrees.y = -55.0
		car.add_child(door)
		BuildKit.box(door, Vector3(0.06, 0.6, 1.1), Vector3(0, 0.66, -0.55), paint, false)
		BuildKit.box(door, Vector3(0.02, 0.36, 0.95), Vector3(0, 1.13, -0.55), glass, false)
		var dl := BuildKit.emissive_mat(Color(1.0, 0.85, 0.55), 0.8)
		BuildKit.box(car, Vector3(0.12, 0.02, 0.08), Vector3(0, 1.33 + lift, 0.1), dl, false)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.82, 0.5)
		l.light_energy = 0.25
		l.omni_range = 1.6
		l.shadow_enabled = false
		l.position = Vector3(0, 1.1, 0.1)
		car.add_child(l)
		# Schlüssel steckt, Handy auf dem Sitz
		BuildKit.box(car, Vector3(0.6, 0.08, 0.6), Vector3(-0.4, 0.98, 0.2), PlaceDetail.col(Color(0.15, 0.15, 0.16), 0.8), false)
		BuildKit.box(car, Vector3(0.08, 0.01, 0.15), Vector3(-0.35, 1.03, 0.2), PlaceKit.mat("dark"), false, Vector3(0, 20, 0))
	return car


# --- LKW-Parkplatz ---------------------------------------------------------------------------------------

static func _bay_center(row: int, k: int) -> Vector2:
	var zr: Vector2 = [ROW_N, ROW_S][row]
	return Vector2(PARK.position.x + (k + 0.5) * BAY_W, (zr.x + zr.y) * 0.5)


## Sattelzüge (Christians Modell) und gebaute Auflieger in den Stellplätzen; Infotafel, Zaun, Paletten, Altreifen.
static func _truck_park(root: Node3D) -> Node3D:
	# Der Sattelzug aus der Geschichte: südliche Reihe, Stellplatz 11, Front zur Fahrgasse (+z)
	var b := _bay_center(1, 2)
	var truck := _semi(root, "SemiTruck", Vector3(b.x, 0, ROW_S.x + 6.7), -90.0)
	var front := 9.85
	PlacesDay.label(truck, "DEG-RZ 117", Vector3(front + 0.06, 0.55, 0), 40, Color(0.1, 0.1, 0.1), 90.0)
	BuildKit.box(truck, Vector3(0.01, 0.16, 0.5), Vector3(front + 0.05, 0.55, 0), BuildKit.color_mat(Color(0.95, 0.95, 0.9), 0.5), false)
	# Blauer Lacksplitter an der Stoßstange (Story: Maßnahme 11)
	BuildKit.box(truck, Vector3(0.03, 0.12, 0.2), Vector3(front + 0.04, 0.62, 0.7), BuildKit.color_mat(Color(0.15, 0.3, 0.75), 0.4), false)
	# Zweiter Sattelzug: nördliche Reihe, Front zur Fahrgasse (+z); im Führerhaus brennt noch das Leselicht
	var b2 := _bay_center(0, 5)
	var t2 := _semi(root, "SemiTruck2", Vector3(b2.x, 0, ROW_N.x + 7.0), -90.0)
	var cab := OmniLight3D.new()
	cab.light_color = Color(1.0, 0.78, 0.45)
	cab.light_energy = 0.35
	cab.omni_range = 2.2
	cab.shadow_enabled = false
	cab.light_volumetric_fog_energy = 0.0
	cab.position = Vector3(front - 1.4, 2.6, 0)
	t2.add_child(cab)
	PlacesDay.label(t2, "FRG-LK 402", Vector3(front + 0.06, 0.55, 0), 40, Color(0.1, 0.1, 0.1), 90.0)
	BuildKit.box(t2, Vector3(0.01, 0.16, 0.5), Vector3(front + 0.05, 0.55, 0), BuildKit.color_mat(Color(0.95, 0.95, 0.9), 0.5), false)
	# Auflieger ohne Zugmaschine
	var b3 := _bay_center(0, 1)
	_trailer(root, "ReeferTrailer", Vector3(b3.x, 0, (ROW_N.x + ROW_N.y) * 0.5), 0.0, "reefer")
	var b4 := _bay_center(1, 6)
	_trailer(root, "TarpTrailer", Vector3(b4.x, 0, (ROW_S.x + ROW_S.y) * 0.5), 0.0, "tarp")
	var b5 := _bay_center(0, 7)
	_trailer(root, "BoxTrailer", Vector3(b5.x, 0, (ROW_N.x + ROW_N.y) * 0.5 + 0.4), 2.0, "box")
	# Infotafel an der Einfahrt
	var ip := PlaceKit.on_ground(root, 8.6, 11.0)
	var board := Node3D.new()
	board.position = ip
	board.rotation_degrees.y = -90.0
	root.add_child(board)
	for sx: float in [-0.75, 0.75]:
		BuildKit.cylinder(board, 0.05, 2.6, Vector3(sx, 1.3, 0), PlaceKit.mat("metal"), true, Vector3.ZERO, -1.0, 8)
	PlaceDetail.sign(board, "LKW-PARKPLATZ\n16 Stellplätze\n\nParkdauer max. 24 Std.\nKühlaggregate 22–6 Uhr\nbitte abschalten!\n\nDuschen im Sanitärcontainer\nSchlüssel an der Kasse",
			Vector3(0, 1.8, 0.06), Vector2(1.5, 1.2), 0.0, Color(0.15, 0.3, 0.65), Color(0.95, 0.95, 0.95), 24)
	# Wildzaun zum Wald (Norden + Osten)
	PlaceKit.fence(root, [Vector2(8.0, -39.5), Vector2(43.5, -39.5), Vector2(43.5, 16.0)], 1.8, [Vector2(20.0, 23.0)])
	# Paletten, Altreifen, Spanngurt, abgerissene Plane, Müllcontainer
	for k in 5:
		PlaceDetail.pallet(root, PlaceKit.on_ground(root, 41.0, 8.0) + Vector3(0, k * 0.15, 0), k * 4.0)
	PlaceDetail.pallet(root, PlaceKit.on_ground(root, 40.2, 10.6), 70.0, true)
	var tire := PlaceDetail.col(Color(0.05, 0.05, 0.05), 0.9)
	for k in 6:
		var tp := PlaceKit.on_ground(root, 40.5 + (k % 2) * 0.2, -2.0 + (k / 3) * 1.2, 0.0)
		BuildKit.cylinder(root, 0.52, 0.3, tp + Vector3(0, 0.15 + (k % 3) * 0.3, 0), tire, k % 3 == 0, Vector3(0, 0, 0), -1.0, 16)
	for k in 2:
		var dp := PlaceKit.on_ground(root, 9.5 + k * 2.4, -37.0)
		var dumpster := Node3D.new()
		dumpster.position = dp
		root.add_child(dumpster)
		BuildKit.box(dumpster, Vector3(2.0, 1.3, 1.2), Vector3(0, 0.75, 0), PlaceDetail.col([Color(0.15, 0.3, 0.2), Color(0.2, 0.25, 0.45)][k], 0.6, 0.3), true)
		BuildKit.box(dumpster, Vector3(2.05, 0.06, 1.25), Vector3(0, 1.45, -0.05 + k * 0.2), PlaceDetail.col(Color(0.1, 0.1, 0.1), 0.7), false, Vector3(-k * 35.0, 0, 0))
		for sx: float in [-0.85, 0.85]:
			for sz: float in [-0.5, 0.5]:
				BuildKit.cylinder(dumpster, 0.07, 0.06, Vector3(sx, 0.07, sz), PlaceKit.mat("dark"), false, Vector3(0, 0, 90), -1.0, 8)
		if k == 1:
			for j in 4:
				BuildKit.box(dumpster, Vector3(0.4, 0.3, 0.3), Vector3(-0.6 + j * 0.4, 1.5, 0.1), PlaceDetail.col(Color(0.15, 0.15, 0.14), 0.9), false, Vector3(0, j * 30.0, 10))
	# Ein abgerissener Spanngurt und Ladungsreste auf der Fahrgasse
	PlaceDetail.cable(root, PlaceKit.on_ground(root, 30.0, -15.0, 0.03), PlaceKit.on_ground(root, 34.0, -17.5, 0.03), 0.0, 0.02, Color(0.9, 0.55, 0.1))
	PlaceDetail.crate(root, PlaceKit.on_ground(root, 29.0, -14.2), Vector3(0.8, 0.5, 0.6), 23.0)
	PlaceDetail.crate(root, PlaceKit.on_ground(root, 31.4, -18.0), Vector3(0.6, 0.4, 0.5), -40.0)
	return truck


## Sattelzug aus Christians Modell; Zugmaschine bei lokal +x (wie früher), dann als Ganzes gedreht.
static func _semi(root: Node3D, n: String, pos: Vector3, yaw: float) -> Node3D:
	var truck := Node3D.new()
	truck.name = n
	truck.position = PlaceKit.on_ground(root, pos.x, pos.z)
	truck.rotation_degrees.y = yaw
	root.add_child(truck)
	var ssz := VehicleModel.size("semi_truck")
	var sm := VehicleModel.build(truck, "semi_truck")
	sm.rotation_degrees.y = 90.0
	sm.position.x = 9.85 - ssz.z * 0.5
	BuildKit.collider_box(truck, Vector3(ssz.z * 0.97, ssz.y * 0.95, ssz.x * 0.85), Vector3(sm.position.x, ssz.y * 0.475, 0))
	# Unterlegkeile an den Hinterrädern
	for s: float in [-1.0, 1.0]:
		BuildKit.box(truck, Vector3(0.3, 0.18, 0.22), Vector3(-5.0, 0.09, s * 1.3), PlaceDetail.col(Color(0.85, 0.6, 0.1), 0.6), false, Vector3(0, 0, 25))
	return truck


## Auflieger ohne Zugmaschine (Front +z): reefer = Kühlauflieger mit brummendem Aggregat, tarp = Plane (eine Seite
## aufgerissen, Ladung sichtbar), box = Koffer (Hecktür halb offen, leer). Stützbeine vorn, drei Achsen hinten.
static func _trailer(root: Node3D, n: String, pos: Vector3, yaw: float, kind: String) -> Node3D:
	var t := Node3D.new()
	t.name = n
	t.position = PlaceKit.on_ground(root, pos.x, pos.z)
	t.rotation_degrees.y = yaw
	root.add_child(t)
	const L := 13.6
	const W := 2.55
	const DECK := 1.25
	const TOP := 4.0
	var dark := PlaceDetail.col(Color(0.08, 0.08, 0.09), 0.6)
	var steel := PlaceDetail.col(Color(0.35, 0.36, 0.37), 0.4, 0.6)
	var body_c := {"reefer": Color(0.9, 0.9, 0.88), "tarp": Color(0.18, 0.32, 0.22), "box": Color(0.75, 0.74, 0.7)}[kind] as Color
	var body := PlaceDetail.col(body_c, 0.5, 0.1)
	SnowCover.register(body)
	# Fahrgestell, Unterfahrschutz, Achsen, Stützbeine, Königszapfen
	BuildKit.box(t, Vector3(0.9, 0.3, L), Vector3(0, DECK - 0.2, 0), dark, false)
	BuildKit.box(t, Vector3(W, 0.12, L), Vector3(0, DECK, 0), steel, false)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(t, Vector3(0.04, 0.3, 6.0), Vector3(s * 1.2, DECK - 0.55, 0.5), steel, false)
	for k in 3:
		var az := -L * 0.5 + 1.6 + k * 1.35
		BuildKit.cylinder(t, 0.06, W - 0.3, Vector3(0, 0.52, az), dark, false, Vector3(0, 0, 90), -1.0, 8)
		for s: float in [-1.0, 1.0]:
			BuildKit.cylinder(t, 0.52, 0.36, Vector3(s * 0.98, 0.52, az), dark, false, Vector3(0, 0, 90), -1.0, 16)
			BuildKit.cylinder(t, 0.28, 0.37, Vector3(s * 0.98, 0.52, az), steel, false, Vector3(0, 0, 90), -1.0, 10)
		BuildKit.box(t, Vector3(W + 0.1, 0.05, 1.1), Vector3(0, 1.08, az), dark, false)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(t, Vector3(0.12, DECK - 0.15, 0.12), Vector3(s * 0.75, (DECK - 0.15) * 0.5, L * 0.5 - 3.0), steel, false)
		BuildKit.box(t, Vector3(0.35, 0.05, 0.35), Vector3(s * 0.75, 0.03, L * 0.5 - 3.0), steel, false)
		BuildKit.box(t, Vector3(0.4, 0.5, 0.02), Vector3(s * 1.0, 0.75, -L * 0.5 + 0.2), dark, false)   # Schmutzfänger
	BuildKit.cylinder(t, 0.05, 0.1, Vector3(0, DECK - 0.4, L * 0.5 - 1.0), steel, false, Vector3.ZERO, -1.0, 8)
	BuildKit.box(t, Vector3(W, 0.2, 0.1), Vector3(0, 0.6, -L * 0.5 - 0.05), PlaceDetail.col(Color(0.8, 0.15, 0.1), 0.5), false)   # Heckunterfahrschutz
	for s: float in [-1.0, 1.0]:
		BuildKit.box(t, Vector3(0.3, 0.12, 0.03), Vector3(s * 0.9, 0.95, -L * 0.5 - 0.02), PlaceDetail.col(Color(0.7, 0.05, 0.05), 0.3), false)
	# Seitenmarkierung (Konturmarkierung rot/gelb) und Begrenzungsleuchten
	var amber := PlaceDetail.col(Color(0.95, 0.55, 0.1), 0.3)
	for k in 6:
		for s: float in [-1.0, 1.0]:
			BuildKit.box(t, Vector3(0.03, 0.06, 0.08), Vector3(s * (W * 0.5 + 0.01), DECK - 0.15, -L * 0.5 + 1.0 + k * 2.3), amber, false)
	BuildKit.collider_box(t, Vector3(W, TOP - 0.4, L), Vector3(0, (TOP + 0.4) * 0.5, 0))
	match kind:
		"reefer", "box":
			BuildKit.box(t, Vector3(W, TOP - DECK - 0.06, L), Vector3(0, (TOP + DECK + 0.06) * 0.5, 0), body, false)
			for s: float in [-1.0, 1.0]:
				BuildKit.box(t, Vector3(0.02, 0.06, L), Vector3(s * (W * 0.5 + 0.01), DECK + 0.25, 0), PlaceDetail.col(Color(0.8, 0.1, 0.08), 0.4), false)
				for k in 9:
					BuildKit.box(t, Vector3(0.02, TOP - DECK - 0.2, 0.06), Vector3(s * (W * 0.5 + 0.005), (TOP + DECK) * 0.5, -L * 0.5 + 0.4 + k * 1.6), PlaceDetail.col(body_c.darkened(0.12), 0.5), false)
			# Hecktüren mit Verschlussstangen
			var hz := -L * 0.5 - 0.01
			for s: float in [-1.0, 1.0]:
				var leaf := Node3D.new()
				leaf.position = Vector3(s * W * 0.5, DECK + 0.06, hz)
				leaf.rotation_degrees.y = (-s * 105.0) if (kind == "box" and s > 0) else 0.0
				t.add_child(leaf)
				BuildKit.box(leaf, Vector3(W * 0.5 - 0.02, TOP - DECK - 0.15, 0.04), Vector3(-s * W * 0.25, (TOP - DECK) * 0.5, -0.02), body, false)
				for j in 2:
					BuildKit.cylinder(leaf, 0.02, TOP - DECK - 0.2, Vector3(-s * (0.25 + j * 0.6), (TOP - DECK) * 0.5, -0.06), steel, false, Vector3.ZERO, -1.0, 6)
			if kind == "box":
				# leer und dunkel – nur ein paar Spanngurte und eine umgekippte Palette
				BuildKit.box(t, Vector3(W - 0.15, 0.02, L - 0.2), Vector3(0, DECK + 0.08, 0), PlaceKit.mat("wood_h"), false)
				PlaceDetail.pallet(t, Vector3(0.3, DECK + 0.09, -5.5), 20.0)
				PlacesDay.label(t, "SPEDITION WIMMER · PASSAU", Vector3(W * 0.5 + 0.03, 3.1, 0), 90, Color(0.15, 0.25, 0.5), 90.0).pixel_size = 0.006
			else:
				# Kühlaggregat vorn: brummt, Anzeige blinkt
				var unit := Node3D.new()
				unit.position = Vector3(0, TOP - 1.3, L * 0.5 + 0.25)
				t.add_child(unit)
				BuildKit.box(unit, Vector3(W - 0.3, 1.9, 0.5), Vector3.ZERO, PlaceDetail.col(Color(0.82, 0.83, 0.82), 0.4, 0.2), false)
				for k in 10:
					BuildKit.box(unit, Vector3(W - 0.6, 0.03, 0.02), Vector3(0, -0.6 + k * 0.13, 0.26), dark, false)
				var disp := BuildKit.emissive_mat(Color(0.3, 0.8, 1.0), 1.5)
				BuildKit.box(unit, Vector3(0.22, 0.1, 0.01), Vector3(0.6, 0.75, 0.255), disp, false)
				PlacesDay.label(unit, "-18.0", Vector3(0.6, 0.75, 0.262), 22, Color(0.5, 0.9, 1.0)).pixel_size = 0.0022
				_flicker(unit, [disp], null, 0.0, 0.35, 818)
				var hum := AudioStreamPlayer3D.new()
				hum.stream = SoundBank.get_sound("generator")
				hum.volume_db = -14.0
				hum.unit_size = 4.0
				hum.max_distance = 30.0
				hum.pitch_scale = 1.35
				hum.autoplay = true
				unit.add_child(hum)
				PlacesDay.label(t, "BRUNNER\nKühllogistik · Freyung", Vector3(W * 0.5 + 0.03, 2.9, 0), 80, Color(0.1, 0.35, 0.6), 90.0).pixel_size = 0.006
				PlacesDay.label(t, "BRUNNER\nKühllogistik · Freyung", Vector3(-W * 0.5 - 0.03, 2.9, 0), 80, Color(0.1, 0.35, 0.6), -90.0).pixel_size = 0.006
		"tarp":
			var tarp := PlaceDetail.col(body_c, 0.9)
			SnowCover.register(tarp)
			BuildKit.box(t, Vector3(W, 0.06, L), Vector3(0, TOP - 0.03, 0), tarp, false)
			for k in 7:
				for s: float in [-1.0, 1.0]:
					BuildKit.box(t, Vector3(0.06, TOP - DECK, 0.06), Vector3(s * (W * 0.5 - 0.03), (TOP + DECK) * 0.5, -L * 0.5 + 0.1 + k * 2.23), steel, false)
			# linke Plane ganz, rechte aufgerissen (hängt in Fetzen)
			BuildKit.box(t, Vector3(0.03, TOP - DECK, L), Vector3(-W * 0.5, (TOP + DECK) * 0.5, 0), tarp, false)
			BuildKit.box(t, Vector3(0.03, TOP - DECK, 5.0), Vector3(W * 0.5, (TOP + DECK) * 0.5, -4.3), tarp, false)
			BuildKit.box(t, Vector3(0.03, 0.9, 6.0), Vector3(W * 0.5, TOP - 0.45, 2.8), tarp, false)
			for k in 4:
				BuildKit.box(t, Vector3(0.03, 1.2 + k * 0.3, 0.5), Vector3(W * 0.5 + 0.05 + k * 0.04, TOP - 0.9 - k * 0.12, 0.3 + k * 1.3), tarp, false, Vector3(k * 8.0 - 12.0, 0, 15.0 + k * 6.0))
			BuildKit.box(t, Vector3(0.03, 2.2, 0.9), Vector3(W * 0.5 + 0.9, 0.05, 2.0), tarp, false, Vector3(0, 0, 88))
			# Ladung: Holzpaletten mit Säcken, eine Kiste aufgebrochen
			for k in 5:
				var lz := -5.5 + k * 2.4
				PlaceDetail.pallet(t, Vector3(0.0, DECK + 0.06, lz), 0.0)
				for j in 3:
					BuildKit.box(t, Vector3(0.9, 0.3, 0.55), Vector3(-0.4 + (j % 2) * 0.8, DECK + 0.35 + (j / 2) * 0.3, lz), PlaceKit.mat("sackcloth"), false, Vector3(0, j * 7.0, 0))
			PlacesDay.label(t, "DÜNGER · 25 kg", Vector3(W * 0.5 + 0.02, DECK + 0.6, -1.0), 30, Color(0.1, 0.1, 0.1), 90.0)
			for k in 3:
				BuildKit.box(root, Vector3(0.9, 0.28, 0.55), PlaceKit.on_ground(root, pos.x + 2.4 + k * 0.6, pos.z + 1.0 - k * 0.8, 0.14), PlaceKit.mat("sackcloth"), false, Vector3(0, k * 40.0, 4))
	return t


## LKW-Tankspur: hohes Dach, zwei Diesel-/AdBlue-Säulen, Anfahrschutz, Schild „Nur LKW“.
static func _truck_fuel(root: Node3D) -> void:
	var c := PlaceKit.on_ground(root, 32.0, 23.5)
	var white := PlaceKit.mat("white")
	var blue := PlaceDetail.col(Color(0.12, 0.28, 0.6), 0.5)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			BuildKit.box(root, Vector3(0.45, 6.4, 0.45), c + Vector3(sx * 4.0, 3.2, sz * 4.5), white, true)
	BuildKit.box(root, Vector3(10.0, 0.8, 11.0), c + Vector3(0, 6.8, 0), white, false)
	BuildKit.box(root, Vector3(10.1, 0.3, 11.1), c + Vector3(0, 6.55, 0), blue, false)
	for side: float in [-1.0, 1.0]:
		var l := PlacesDay.label(root, "LKW · DIESEL · AdBlue", Vector3(c.x + side * 5.06, c.y + 6.85, c.z), 90, Color(0.12, 0.28, 0.6), 90.0 * side)
		l.pixel_size = 0.006
	for k in 2:
		var ip := c + Vector3(-1.6 + k * 3.2, 0, 0)
		BuildKit.box(root, Vector3(1.2, 0.25, 6.0), ip + Vector3(0, 0.12, 0), PlaceKit.mat("concrete"), true)
		_pump(root, ip + Vector3(0, 0.25, 0.8), 1)
		var ad := Node3D.new()
		ad.position = ip + Vector3(0, 0.25, -1.4)
		root.add_child(ad)
		BuildKit.box(ad, Vector3(0.6, 1.6, 0.7), Vector3(0, 0.8, 0), blue, true)
		PlacesDay.label(ad, "AdBlue", Vector3(0.31, 1.3, 0), 30, Color(0.95, 0.95, 0.95), 90.0)
		for s: float in [-1.0, 1.0]:
			BuildKit.cylinder(root, 0.12, 1.1, ip + Vector3(0, 0.6, s * 3.2), PlaceDetail.col(Color(0.85, 0.7, 0.1), 0.5), true, Vector3.ZERO, -1.0, 10)
	CheckpointMauth._post_sign(root, PlaceKit.on_ground(root, 26.5, 17.0), "NUR LKW\nmax. Höhe 4,5 m", 0.0, Color(0.15, 0.3, 0.65), Color(0.95, 0.95, 0.95))


## Sanitärcontainer für Fernfahrer: WC / Dusche (Münzautomat), eine Tür angelehnt, drinnen flackert das Licht.
static func _sanitary(root: Node3D, pos: Vector3) -> void:
	var c := Node3D.new()
	c.name = "Sanitary"
	c.position = PlaceKit.on_ground(root, pos.x, pos.z, 0.25)
	c.rotation_degrees.y = 0.0
	root.add_child(c)
	var shell := PlaceDetail.col(Color(0.82, 0.84, 0.82), 0.5, 0.2)
	SnowCover.register(shell)
	BuildKit.box(c, Vector3(6.0, 0.25, 2.5), Vector3(0, -0.12, 0), PlaceKit.mat("concrete"), true)
	PlaceDetail.corrugated(c, Vector2(6.0, 2.5), Vector3(0, 1.3, -1.25), Vector3.ZERO, "tin", 0.02, true)
	PlaceDetail.corrugated(c, Vector2(2.5, 2.5), Vector3(-3.0, 1.3, 0), Vector3(0, 90, 0), "tin", 0.02, true)
	PlaceDetail.corrugated(c, Vector2(2.5, 2.5), Vector3(3.0, 1.3, 0), Vector3(0, 90, 0), "tin", 0.02, true)
	BuildKit.box(c, Vector3(6.1, 0.12, 2.6), Vector3(0, 2.6, 0), shell, true)
	# Front mit drei Türen
	var front := [Vector4(1.0, 0.9, 0.0, 2.05), Vector4(3.0, 0.9, 0.0, 2.05), Vector4(5.0, 0.9, 0.0, 2.05)]
	BuildKit.wall(c, Vector2(-3.0, 1.25), Vector2(3.0, 1.25), 0.0, 2.55, 0.06, shell, front, "Front")
	var labels := ["WC  ♂", "WC  ♀", "DUSCHE"]
	for k in 3:
		var x := -2.0 + k * 2.0
		var open := 70.0 if k == 2 else 0.0
		PlaceDetail.door(c, Vector3(x, 0.0, 1.22), 0.0, 0.86, 2.0, "steel", open)
		PlaceDetail.sign(c, labels[k], Vector3(x, 2.3, 1.29), Vector2(0.6, 0.18), 0.0, Color(0.15, 0.3, 0.65), Color(0.95, 0.95, 0.95), 24)
	# Trennwände innen, Duschkabine mit Vorhang, Spiegel, Münzautomat
	for x: float in [-1.0, 1.0]:
		BuildKit.box(c, Vector3(0.05, 2.5, 2.4), Vector3(x, 1.25, 0), shell, true)
	BuildKit.box(c, Vector3(0.9, 0.6, 0.6), Vector3(-2.0, 0.4, -0.8), PlaceDetail.col(Color(0.95, 0.95, 0.95), 0.2), false)
	BuildKit.box(c, Vector3(0.9, 0.6, 0.6), Vector3(0.0, 0.4, -0.8), PlaceDetail.col(Color(0.95, 0.95, 0.95), 0.2), false)
	BuildKit.box(c, Vector3(0.9, 0.04, 0.9), Vector3(2.0, 0.02, -0.6), PlaceDetail.col(Color(0.5, 0.55, 0.58), 0.3), false)
	BuildKit.cylinder(c, 0.08, 0.02, Vector3(2.0, 2.1, -0.6), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 10)
	BuildKit.box(c, Vector3(0.04, 1.6, 1.2), Vector3(1.6, 1.3, -0.4), PlaceDetail.col(Color(0.75, 0.8, 0.85, 0.85), 0.6), false, Vector3(0, 12, 0))
	BuildKit.box(c, Vector3(0.25, 0.35, 0.12), Vector3(2.6, 1.4, 1.1), PlaceDetail.col(Color(0.4, 0.4, 0.42), 0.3, 0.7), false)
	PlacesDay.label(c, "2 €\n6 Min.", Vector3(2.6, 1.42, 1.04), 18, Color(0.9, 0.9, 0.9), 180.0)
	# Licht in der Dusche flackert
	var tube := BuildKit.emissive_mat(Color(0.85, 0.95, 1.0), 2.5)
	BuildKit.box(c, Vector3(0.6, 0.04, 0.1), Vector3(2.0, 2.5, 0.0), tube, false)
	var lt := OmniLight3D.new()
	lt.light_color = Color(0.8, 0.9, 1.0)
	lt.light_energy = 0.8
	lt.omni_range = 4.0
	lt.shadow_enabled = false
	lt.light_volumetric_fog_energy = 0.0
	lt.position = Vector3(2.0, 2.2, 0.3)
	c.add_child(lt)
	_flicker(c, [tube], lt, 0.8, 0.25, 4711)
	# Stufen, Lüfter, Wasserleitung mit Dämmung
	BuildKit.box(c, Vector3(6.0, 0.18, 0.5), Vector3(0, -0.1, 1.5), PlaceKit.mat("concrete"), true)
	BuildKit.box(c, Vector3(0.5, 0.3, 0.5), Vector3(-2.0, 2.82, 0), PlaceKit.mat("metal"), false)
	HandKit.tube(c, PackedVector3Array([Vector3(3.05, 2.0, -1.0), Vector3(3.15, 1.0, -1.0), Vector3(3.15, -0.2, -1.4)]), 0.05, PlaceDetail.col(Color(0.15, 0.15, 0.15), 0.9), 8)


## Imbisswagen „Brummi-Grill“: Anhänger mit geschlossener Klappe, Speisetafel, Gasflaschen, Lichterkette, Stehtische.
static func _snack_trailer(root: Node3D, pos: Vector3) -> void:
	var c := Node3D.new()
	c.name = "SnackTrailer"
	c.position = PlaceKit.on_ground(root, pos.x, pos.z)
	c.rotation_degrees.y = 180.0
	root.add_child(c)
	var red := PlaceDetail.col(Color(0.7, 0.12, 0.1), 0.45, 0.2)
	var white := PlaceDetail.col(Color(0.92, 0.9, 0.85), 0.45, 0.2)
	SnowCover.register(white)
	BuildKit.box(c, Vector3(4.0, 2.2, 2.2), Vector3(0, 1.6, 0), white, true)
	BuildKit.box(c, Vector3(4.02, 0.5, 2.22), Vector3(0, 0.75, 0), red, false)
	BuildKit.box(c, Vector3(3.0, 1.0, 0.06), Vector3(0, 2.0, 1.13), PlaceDetail.col(Color(0.55, 0.56, 0.57), 0.4, 0.6), false)   # Klappe zu
	for k in 10:
		BuildKit.box(c, Vector3(3.0, 0.02, 0.01), Vector3(0, 1.55 + k * 0.1, 1.165), PlaceDetail.col(Color(0.4, 0.4, 0.42), 0.4, 0.6), false)
	BuildKit.box(c, Vector3(3.2, 0.06, 0.4), Vector3(0, 1.45, 1.3), PlaceKit.mat("metal"), false)
	var l := PlacesDay.label(c, "BRUMMI-GRILL", Vector3(0, 2.85, 1.12), 70, Color(0.7, 0.12, 0.1))
	l.pixel_size = 0.005
	for s: float in [-1.0, 1.0]:
		BuildKit.cylinder(c, 0.38, 0.24, Vector3(s * 1.0, 0.38, 0), PlaceKit.mat("dark"), false, Vector3(0, 0, 90), -1.0, 14)
	BuildKit.box(c, Vector3(1.2, 0.08, 0.08), Vector3(-2.6, 0.55, 0), PlaceKit.mat("metal"), false)
	BuildKit.cylinder(c, 0.04, 0.55, Vector3(-3.1, 0.28, 0), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 6)
	for k in 2:
		BuildKit.cylinder(c, 0.15, 0.6, Vector3(2.3, 0.3, -0.4 + k * 0.4), PlaceDetail.col(Color(0.85, 0.4, 0.1), 0.5, 0.3), false, Vector3.ZERO, -1.0, 12)
	var board := PlaceDetail.sign(c, "Currywurst · Pommes   4,50\nLeberkässemmel   3,50\nBratwurst im Weckerl   3,80\nKaffee   1,50\n\nWINTERPAUSE", Vector3(1.6, 0.0, 2.0) + Vector3(0, 1.1, 0), Vector2(0.75, 0.9), 15.0, Color(0.08, 0.1, 0.08), Color(0.95, 0.95, 0.9), 18)
	board.rotation_degrees.x = -8.0
	# Lichterkette zum Laternenmast (aus)
	var bulbs := PlaceDetail.col(Color(0.9, 0.85, 0.6), 0.3)
	var a := Vector3(-2.0, 2.7, 1.1)
	var b := Vector3(-6.5, 2.3, 4.0)
	PlaceDetail.cable(c, a, b, 0.4, 0.006)
	for k in 8:
		var t := (k + 0.5) / 8.0
		var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.4, 0)
		BuildKit.sphere(c, 0.035, p - Vector3(0, 0.05, 0), bulbs, Vector3.ONE, 6)
	BuildKit.cylinder(c, 0.05, 2.5, Vector3(-6.5, 1.25, 4.0), PlaceKit.mat("wood_old"), true, Vector3.ZERO, -1.0, 8)
	# Stehtische mit Schnee-Hauben
	for k in 2:
		var tp := Vector3(-1.4 + k * 2.6, 0, 3.4)
		BuildKit.cylinder(c, 0.04, 1.05, tp + Vector3(0, 0.52, 0), PlaceKit.mat("metal"), true, Vector3.ZERO, -1.0, 6)
		BuildKit.cylinder(c, 0.35, 0.04, tp + Vector3(0, 1.07, 0), PlaceKit.mat("tin"), false, Vector3.ZERO, -1.0, 14)
		BuildKit.cylinder(c, 0.3, 0.03, tp + Vector3(0, 0.02, 0), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 12)
	BuildKit.cylinder(c, 0.22, 0.8, Vector3(1.8, 0.4, 3.0), PlaceDetail.col(Color(0.2, 0.3, 0.25), 0.6, 0.3), true, Vector3.ZERO, -1.0, 12)


## Fernfahrer-Lager neben dem zweiten Sattelzug: Campingstuhl, Gaskocher mit Topf, Kanister, Kühlbox, Wäscheleine
## vom Spiegel zum Laternenmast, Hausschuhe – als wäre er gerade nur kurz weg.
static func _driver_camp(root: Node3D) -> void:
	var b := _bay_center(0, 5)
	var at := Vector3(b.x + 2.3, 0, ROW_N.y - 3.2)
	var p := PlaceKit.on_ground(root, at.x, at.z)
	var n := Node3D.new()
	n.name = "DriverCamp"
	n.position = p
	n.rotation_degrees.y = -20.0
	root.add_child(n)
	var steel := PlaceDetail.col(Color(0.3, 0.3, 0.32), 0.4, 0.6)
	var fabric := PlaceDetail.col(Color(0.12, 0.25, 0.45), 0.9)
	# Campingstuhl
	for s: float in [-1.0, 1.0]:
		BuildKit.beam_between(n, Vector3(s * 0.25, 0, 0.25), Vector3(-s * 0.25, 0.45, -0.25), 0.02, steel)
		BuildKit.beam_between(n, Vector3(s * 0.25, 0, -0.25), Vector3(s * 0.25, 0.9, -0.35), 0.02, steel)
	BuildKit.box(n, Vector3(0.5, 0.02, 0.45), Vector3(0, 0.45, 0), fabric, false, Vector3(-8, 0, 0))
	BuildKit.box(n, Vector3(0.5, 0.45, 0.02), Vector3(0, 0.7, -0.32), fabric, false, Vector3(-10, 0, 0))
	# Klapptisch, Gaskocher, Topf, Tasse, Zeitung
	var tp := Vector3(0.8, 0, 0.1)
	BuildKit.box(n, Vector3(0.6, 0.03, 0.45), tp + Vector3(0, 0.6, 0), PlaceDetail.col(Color(0.85, 0.85, 0.82), 0.5), false)
	for sx: float in [-0.25, 0.25]:
		BuildKit.beam_between(n, tp + Vector3(sx, 0, -0.18), tp + Vector3(sx, 0.6, 0.18), 0.015, steel)
	BuildKit.cylinder(n, 0.1, 0.08, tp + Vector3(-0.12, 0.66, 0), PlaceDetail.col(Color(0.15, 0.15, 0.15), 0.4, 0.6), false, Vector3.ZERO, -1.0, 10)
	BuildKit.cylinder(n, 0.09, 0.1, tp + Vector3(-0.12, 0.75, 0), PlaceKit.mat("metal"), false, Vector3.ZERO, 0.095, 12)
	BuildKit.cylinder(n, 0.04, 0.09, tp + Vector3(0.15, 0.66, 0.1), PlaceDetail.col(Color(0.7, 0.15, 0.12), 0.5), false, Vector3.ZERO, -1.0, 10)
	BuildKit.box(n, Vector3(0.28, 0.005, 0.38), tp + Vector3(0.12, 0.62, -0.1), PlaceKit.mat("paper"), false, Vector3(0, 15, 0))
	# Kühlbox, Wasserkanister, Hausschuhe, Gasflasche
	BuildKit.box(n, Vector3(0.55, 0.38, 0.35), Vector3(-0.7, 0.19, 0.3), PlaceDetail.col(Color(0.15, 0.35, 0.6), 0.5), true)
	BuildKit.box(n, Vector3(0.58, 0.05, 0.38), Vector3(-0.7, 0.41, 0.3), PlaceDetail.col(Color(0.9, 0.9, 0.88), 0.5), false)
	BuildKit.box(n, Vector3(0.25, 0.38, 0.18), Vector3(-0.3, 0.19, 0.8), PlaceDetail.col(Color(0.9, 0.9, 0.85, 0.85), 0.4), false)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(n, Vector3(0.1, 0.05, 0.27), Vector3(0.2 + s * 0.07, 0.025, 0.6), PlaceDetail.col(Color(0.35, 0.25, 0.18), 0.9), false, Vector3(0, s * 12.0, 0))
	BuildKit.cylinder(n, 0.14, 0.45, Vector3(1.4, 0.22, -0.3), PlaceDetail.col(Color(0.15, 0.45, 0.25), 0.5, 0.3), false, Vector3.ZERO, -1.0, 12)
	# Wäscheleine vom Außenspiegel (≈ an der Zugmaschine) zum Laternenmast
	var a := root.to_local(n.to_global(Vector3(-1.6, 2.4, -1.2)))
	var c := Vector3(b.x + 6.0, _g(root, b.x + 6.0, ROW_N.y + 0.6) + 2.0, ROW_N.y + 0.6)
	PlaceDetail.cable(root, a, c, 0.35, 0.004, Color(0.8, 0.8, 0.75))
	for k in 4:
		var t := (k + 1.0) / 5.0
		var q := a.lerp(c, t) - Vector3(0, sin(t * PI) * 0.35 + 0.22, 0)
		BuildKit.box(root, Vector3(0.35 if k != 2 else 0.12, 0.45 if k != 2 else 0.3, 0.02), q, PlaceDetail.col([Color(0.8, 0.8, 0.78), Color(0.2, 0.25, 0.4), Color(0.3, 0.3, 0.3), Color(0.6, 0.15, 0.12)][k], 0.9), false, Vector3(0, rad_to_deg(atan2(c.x - a.x, c.z - a.z)) + 90.0, 0))
	BuildKit.cylinder(root, 0.06, 2.3, c - Vector3(0, 1.0, 0), PlaceKit.mat("metal"), true, Vector3.ZERO, -1.0, 8)


## Laternen: hohe Doppelmasten über dem LKW-Parkplatz und Pilzleuchten am Hof; die meisten sind dunkel.
static func _lights(root: Node3D) -> void:
	var spots := [[Vector2(16.5, -38.9), false, false], [Vector2(33.5, -38.9), true, true], [Vector2(42.7, -12.0), true, false],
			[Vector2(42.7, 9.0), false, false], [Vector2(-21.0, 2.0), false, false], [Vector2(-21.0, 24.0), false, false],
			[Vector2(7.0, 30.0), true, false]]
	var i := 0
	for s: Array in spots:
		var at := s[0] as Vector2
		var p := PlaceKit.on_ground(root, at.x, at.y)
		var pole := Node3D.new()
		pole.name = "LampPost%d" % i
		pole.position = p
		root.add_child(pole)
		var steel := PlaceDetail.col(Color(0.45, 0.47, 0.46), 0.4, 0.6)
		var tall := at.x > 10.0
		var hgt := 10.0 if tall else 6.0
		BuildKit.box(pole, Vector3(0.5, 0.5, 0.5), Vector3(0, 0.2, 0), PlaceKit.mat("concrete"), true)
		BuildKit.cylinder(pole, 0.12, hgt, Vector3(0, hgt * 0.5, 0), steel, true, Vector3.ZERO, 0.07, 10)
		var heads: Array = []
		# Ausleger zeigt immer auf die Fläche (Nordrand nach Süden, Ostrand nach Westen)
		var rot := 0.0
		if at.x > 40.0 or (at.x > 0.0 and at.y > 25.0):
			rot = -90.0
		elif at.x < -15.0:
			rot = 90.0
		pole.rotation_degrees.y = rot
		var arm := 2.6 if tall else 1.2
		for j in (2 if tall else 1):
			var reach := arm * (j + 1) / (2.0 if tall else 1.0)
			BuildKit.box(pole, Vector3(0.08, 0.08, reach), Vector3(0, hgt - 0.1, reach * 0.5), steel, false)
			BuildKit.box(pole, Vector3(0.45, 0.14, 0.7), Vector3(0, hgt - 0.15, reach), PlaceDetail.col(Color(0.2, 0.21, 0.22), 0.5, 0.5), false)
			var lm := BuildKit.emissive_mat(Color(1.0, 0.75, 0.45), 2.8 if s[1] else 0.0)
			BuildKit.box(pole, Vector3(0.38, 0.02, 0.6), Vector3(0, hgt - 0.23, reach), lm, false)
			heads.append(lm)
		if s[1]:
			var l := SpotLight3D.new()
			l.light_color = Color(1.0, 0.72, 0.42)
			l.light_energy = 2.2 if tall else 1.4
			l.spot_range = hgt + 8.0
			l.spot_angle = 60.0
			l.shadow_enabled = false
			l.light_volumetric_fog_energy = 0.0
			l.position = Vector3(0, hgt - 0.4, arm)
			l.rotation_degrees.x = -90.0
			pole.add_child(l)
			if s[2]:
				_flicker(pole, heads, l, l.light_energy, 0.22, 90 + i)
		i += 1


## Leitplanken an der B12 (folgen dem Gelände), mit Lücken an Ein- und Ausfahrt; Leitpfosten.
static func _guard_rails(root: Node3D) -> void:
	var hz := 1086.0 - root.global_position.z
	var metal := PlaceKit.mat("metal")
	for k in 16:
		var x := -60.0 + k * 8.0
		for side: float in [-1.0, 1.0]:
			if side < 0.0 and ((x > -18.0 and x < 6.0) or (x > 22.0 and x < 38.0)):
				continue
			var a := PlaceKit.on_ground(root, x - 4.0, hz + side * 6.2, 0.55)
			var b := PlaceKit.on_ground(root, x + 4.0, hz + side * 6.2, 0.55)
			if absf(a.y - b.y) > 1.6:
				continue
			BuildKit.box(root, Vector3(8.0, 0.3, 0.1), (a + b) * 0.5, metal, true, Vector3(0, 0, rad_to_deg(atan2(b.y - a.y, 8.0))))
			for e: Vector3 in [a, (a + b) * 0.5]:
				BuildKit.box(root, Vector3(0.1, 0.7, 0.1), e - Vector3(0, 0.3, -side * 0.08), metal, false)
	# Leitpfosten mit Reflektoren an den Einmündungen
	var white := PlaceKit.mat("white")
	for x: float in [-19.0, 7.0, 23.0, 39.0]:
		var p := PlaceKit.on_ground(root, x, HWY_EDGE - 0.6)
		BuildKit.box(root, Vector3(0.12, 1.0, 0.12), p + Vector3(0, 0.5, 0), white, false)
		BuildKit.box(root, Vector3(0.13, 0.08, 0.13), p + Vector3(0, 0.8, 0), PlaceDetail.col(Color(0.1, 0.1, 0.1)), false)
		BuildKit.box(root, Vector3(0.05, 0.12, 0.005), p + Vector3(0, 0.7, 0.065), PlaceDetail.col(Color(0.95, 0.5, 0.1), 0.2), false)
	CheckpointMauth._round_sign(root, PlaceKit.on_ground(root, 22.0, 38.0), "60", 180.0)


## Kleinkram auf dem Hof: Mülltrennung, Streusalz-Kiste, Schneeschaufel, Laub und Papier.
static func _extras(root: Node3D, canopy: Vector3) -> void:
	var _u := canopy
	var bins := PlaceKit.on_ground(root, 4.5, -7.6)
	for k in 3:
		var c := [Color(0.85, 0.7, 0.1), Color(0.15, 0.35, 0.7), Color(0.25, 0.25, 0.25)][k] as Color
		BuildKit.box(root, Vector3(0.6, 1.0, 0.7), bins + Vector3(k * 0.7, 0.5, 0), PlaceDetail.col(c, 0.6), true)
		BuildKit.box(root, Vector3(0.62, 0.06, 0.72), bins + Vector3(k * 0.7, 1.02, -0.05 * k), PlaceDetail.col(c.darkened(0.2), 0.6), false, Vector3(-k * 10.0, 0, 0))
	var salt := PlaceKit.on_ground(root, -20.6, 30.0)
	BuildKit.box(root, Vector3(1.2, 0.8, 0.8), salt + Vector3(0, 0.4, 0), PlaceDetail.col(Color(0.85, 0.7, 0.1), 0.6), true)
	PlacesDay.label(root, "STREUGUT", salt + Vector3(0.61, 0.5, 0), 30, Color(0.1, 0.1, 0.1), 90.0)
	BuildKit.box(root, Vector3(0.45, 0.03, 0.4), salt + Vector3(0.8, 0.6, 0.1), PlaceDetail.col(Color(0.15, 0.3, 0.6), 0.5), false, Vector3(0, 0, -70))
	BuildKit.cylinder(root, 0.02, 1.3, salt + Vector3(0.9, 0.65, 0.1), PlaceKit.mat("wood_old"), false, Vector3(0, 0, -20), -1.0, 6)
	PlaceDetail.litter(root, Vector3(0, 0, 10), 30.0, 722, 110, ["leaf", "paper", "twig"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z) + 0.05)
	PlaceDetail.litter(root, Vector3(25, 0, -8), 18.0, 723, 60, ["leaf", "paper"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z) + 0.05)
