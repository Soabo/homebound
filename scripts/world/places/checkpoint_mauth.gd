class_name CheckpointMauth
extends RefCounted
## Kontrollpunkt Mauth der Grenzpolizei (Christian 14.12.2026: „richtig schön, mit Liebe wie die Hütte“).
## Eine provisorische Kontrollstelle auf der alten Straße, mitten in der Nacht verlassen:
## asphaltierte Kontrollfläche mit Markierungen, zwei Schlagbäume (einer zu, einer hochgerissen), Kontrollhäuschen mit
## Funk und Kontrollbuch (letzter Eintrag bricht ab), Verkehrsleitanhänger mit blinkendem „POLIZEI – KONTROLLE“,
## Leitbaken, Bauzäune, Lichtmast (läuft noch), Stromaggregat mit Kabeln, Bürocontainer, Dixi-Klos, Fahnen,
## Mannschaftszelte (Tent1/Tent2 – Funde und Notizen wie bisher), Polizeiwagen, umgekippter LKW, verstreute Spuren.
## Lokal: +z = Straße nach Süden. Die Straße schlängelt sich leicht – `road_x` liefert ihre Mitte.

const LANE_W := 3.4        ## eine Fahrspur
const APRON := 18.0        ## Kontrollfläche reicht so weit vor und zurück


static func build(root: Node3D) -> void:
	# Ort so drehen, dass lokal +z der Straße folgt
	var wz := root.global_position.z
	var slope := 7.0 / 22.0 * cos((wz - 18.0) / 22.0)
	root.rotation.y = atan(slope)
	_apron(root)
	_barrier(root, -3.6, -1.0, true)
	_barrier(root, 3.6, 1.0, false)
	_booth(root, Vector3(road_x(root, 0.0) + LANE_W + 2.6, 0, 0.4))
	_traffic_control(root)
	_fences(root)
	_power_and_light(root)
	_office_container(root, Vector3(13.5, 0, -9.0), -90.0)
	_toilets(root, Vector3(17.5, 0, 4.0))
	_flags(root, Vector3(9.5, 0, -2.8))
	_tents(root)
	_camp(root)
	_vehicles(root)
	_sandbags(root)
	_traces(root)


# --- Straße und Fläche ---------------------------------------------------------------------------

## Mitte der Straße (lokales x) auf Höhe lz.
static func road_x(root: Node3D, lz: float) -> float:
	var lx := 0.0
	var yaw := root.global_rotation.y
	for i in 4:
		var w := root.global_position + Vector3(lx, 0, lz).rotated(Vector3.UP, yaw)
		lx += (Terrain.road_x_at(w.z) - w.x) / maxf(cos(yaw), 0.3)
	return lx


static func _g(root: Node3D, x: float, z: float) -> float:
	return PlaceKit.ground(root, x, z)


## Oberkante von Asphalt, Schotter oder Boden – für Laub und Zettel (24.12.: sie schwebten 8 cm über der Wiese).
static func _floor(root: Node3D, x: float, z: float) -> float:
	var g := _g(root, x, z)
	if absf(x - road_x(root, z)) < LANE_W + 0.5 and absf(z) < APRON:
		return g + 0.072
	if x > 8.0 and x < 28.0 and z > -13.0 and z < 11.0:
		return g + 0.047
	return g + 0.004


## Asphalt in 2-m-Streifen entlang der Straße, Mittellinie, Haltelinien, „HALT POLIZEI“ auf der Fahrbahn.
static func _apron(root: Node3D) -> void:
	var asphalt := PlaceKit.mat("asphalt")
	var paint := PlaceDetail.col(Color(0.88, 0.88, 0.84), 0.7)
	var worn := PlaceDetail.col(Color(0.7, 0.7, 0.66), 0.8)
	var z := -APRON
	while z < APRON:
		var x0 := road_x(root, z)
		var x1 := road_x(root, z + 2.0)
		var mid := Vector3((x0 + x1) * 0.5, 0, z + 1.0)
		mid.y = _g(root, mid.x, mid.z) + 0.035
		var yaw := rad_to_deg(atan2(x1 - x0, 2.0))
		var w := LANE_W * 2.0 + 1.0
		BuildKit.box(root, Vector3(w, 0.07, 2.08), mid, asphalt, false, Vector3(0, yaw, 0))
		# Mittellinie gestrichelt, Randlinien durchgezogen
		if int(z) % 4 == 0 and absf(z) > 4.5:
			BuildKit.box(root, Vector3(0.12, 0.004, 1.6), mid + Vector3(0, 0.038, 0), paint, false, Vector3(0, yaw, 0))
		for sx: float in [-1.0, 1.0]:
			var e := mid + Vector3(sx * (w * 0.5 - 0.35), 0.038, 0).rotated(Vector3.UP, deg_to_rad(yaw))
			BuildKit.box(root, Vector3(0.12, 0.004, 2.0), e, worn, false, Vector3(0, yaw, 0))
		z += 2.0
	# Bordsteine an der Kontrollfläche
	var curb := PlaceKit.mat("concrete")
	for sx: float in [-1.0, 1.0]:
		var zz := -10.0
		while zz < 10.0:
			var cx := road_x(root, zz + 1.0) + sx * (LANE_W + 0.65)
			BuildKit.box(root, Vector3(0.18, 0.16, 1.98), Vector3(cx, _g(root, cx, zz + 1.0) + 0.06, zz + 1.0), curb, false)
			zz += 2.0
	# Haltelinien vor den Schlagbäumen, Schrift auf der Fahrbahn
	for side: float in [-1.0, 1.0]:
		var sz := -side * 5.2
		var lx := road_x(root, sz) - side * LANE_W * 0.5
		BuildKit.box(root, Vector3(LANE_W - 0.3, 0.004, 0.45), Vector3(lx, _g(root, lx, sz) + 0.074, sz), paint, false)
		for k in 2:
			var tz := sz - side * (2.2 + k * 1.5)
			var tx := road_x(root, tz) - side * LANE_W * 0.5
			var lab := PlacesDay.label(root, ["HALT", "POLIZEI"][k], Vector3(tx, _g(root, tx, tz) + 0.076, tz), 150, Color(0.86, 0.86, 0.82))
			lab.rotation_degrees = Vector3(-90, 0 if side < 0.0 else 180, 0)
			lab.pixel_size = 0.006


# --- Schlagbäume ---------------------------------------------------------------------------------

## Schlagbaum über eine Spur: Betonsockel, Antriebskasten mit Gegengewicht, rot-weißer Baum mit Reflexstreifen und
## Lämpchen; zu = liegt auf der Stützgabel, offen = hochgerissen (und verbogen).
static func _barrier(root: Node3D, z: float, side: float, closed: bool) -> void:
	var post_x := road_x(root, z) - side * (LANE_W + 0.9)
	var base := Vector3(post_x, _g(root, post_x, z), z)
	var n := Node3D.new()
	n.name = "Barrier%s" % ("North" if side < 0.0 else "South")
	n.position = base
	root.add_child(n)
	var concrete := PlaceKit.mat("concrete")
	var housing := PlaceDetail.col(Color(0.88, 0.89, 0.86), 0.5, 0.3)
	var red := PlaceDetail.col(Color(0.78, 0.08, 0.06), 0.45, 0.1)
	var white := PlaceDetail.col(Color(0.94, 0.94, 0.92), 0.45, 0.1)
	BuildKit.box(n, Vector3(0.9, 0.3, 0.7), Vector3(0, 0.15, 0), concrete, true)
	BuildKit.box(n, Vector3(0.45, 1.05, 0.4), Vector3(0, 0.82, 0), housing, true)
	BuildKit.box(n, Vector3(0.47, 0.06, 0.42), Vector3(0, 1.37, 0), PlaceDetail.col(Color(0.2, 0.2, 0.22), 0.4, 0.5), false)
	PlacesDay.label(n, "POLIZEI", Vector3(0, 0.95, 0.205), 26, Color(0.1, 0.3, 0.15))
	# Drehachse, Gegengewicht hinten
	var arm := Node3D.new()
	arm.name = "Arm"
	arm.position = Vector3(0, 1.2, 0)
	arm.rotation_degrees.z = 0.0 if closed else -side * 72.0
	n.add_child(arm)
	var dir := side   # Baum zeigt zur Straßenmitte (+x bei side = -1 … gespiegelt)
	var length := LANE_W + 1.3
	BuildKit.cylinder(arm, 0.09, 0.5, Vector3.ZERO, PlaceDetail.col(Color(0.25, 0.25, 0.27), 0.4, 0.6), false, Vector3(90, 0, 0), -1.0, 12)
	BuildKit.box(arm, Vector3(0.5, 0.32, 0.26), Vector3(-dir * 0.45, 0, 0), PlaceDetail.col(Color(0.3, 0.3, 0.32), 0.5, 0.6), false)
	var stripes := 6
	for k in stripes:
		var seg := length / stripes
		var cx := dir * (seg * (k + 0.5))
		BuildKit.box(arm, Vector3(seg, 0.12, 0.09), Vector3(cx, 0, 0), red if k % 2 == 0 else white, false)
		# Reflexfolie
		BuildKit.box(arm, Vector3(seg * 0.6, 0.05, 0.005), Vector3(cx, 0, 0.047), PlaceDetail.col(Color(1.0, 0.95, 0.85), 0.2, 0.3), false)
	BuildKit.sphere(arm, 0.05, Vector3(dir * length * 0.66, 0.09, 0), BuildKit.emissive_mat(Color(1.0, 0.1, 0.05), 0.6), Vector3.ONE, 8)
	if closed:
		# Stützgabel am Ende
		var fx := post_x + dir * (length - 0.2)
		var fork := Node3D.new()
		fork.position = Vector3(fx, _g(root, fx, z), z)
		root.add_child(fork)
		BuildKit.box(fork, Vector3(0.4, 0.08, 0.4), Vector3(0, 0.04, 0), concrete, false)
		BuildKit.cylinder(fork, 0.04, 1.08, Vector3(0, 0.6, 0), white, false, Vector3.ZERO, -1.0, 8)
		for sz: float in [-1.0, 1.0]:
			BuildKit.box(fork, Vector3(0.03, 0.18, 0.03), Vector3(0, 1.2, sz * 0.07), PlaceDetail.col(Color(0.3, 0.3, 0.3), 0.5, 0.6), false, Vector3(sz * 15.0, 0, 0))
		BuildKit.collider_box(root, Vector3(absf(length), 0.15, 0.15), Vector3(post_x + dir * length * 0.5, base.y + 1.2, z))
	else:
		# hochgerissener Baum: am Ende leicht geknickt, Lämpchen aus
		PlaceDetail.cable(n, Vector3(0, 0.4, 0.21), Vector3(-dir * 1.2, -0.0, 0.6), 0.1, 0.012)


# --- Kontrollhäuschen ------------------------------------------------------------------------------

## Kontrollhäuschen am Straßenrand: Rundum-Fenster (eins eingeschlagen), Tür hinten offen, Flachdach mit Überstand,
## innen Pult mit Funkgerät, Monitor (Rauschen), Telefon, Kontrollbuch, umgekippter Stuhl, Heizlüfter, Kaffee.
static func _booth(root: Node3D, at: Vector3) -> void:
	const HX := 1.2
	const HZ := 1.05
	const H := 2.45
	const T := 0.08
	var b := Node3D.new()
	b.name = "Booth"
	b.position = Vector3(at.x, _g(root, at.x, at.z) + 0.22, at.z)
	root.add_child(b)
	var shell := PlaceDetail.col(Color(0.86, 0.87, 0.84), 0.55, 0.15)
	var green := PlaceDetail.col(Color(0.12, 0.33, 0.2), 0.5, 0.2)
	var inner := PlaceDetail.col(Color(0.8, 0.8, 0.76), 0.85)
	# Sockel und Stufe
	BuildKit.box(b, Vector3(HX * 2.0 + 0.3, 0.3, HZ * 2.0 + 0.3), Vector3(0, -0.07, 0), PlaceKit.mat("concrete"), true)
	BuildKit.box(b, Vector3(0.9, 0.12, 0.35), Vector3(0.5, -0.16, HZ + 0.33), PlaceKit.mat("concrete"), true)
	BuildKit.box(b, Vector3(HX * 2.0 - 0.1, 0.01, HZ * 2.0 - 0.1), Vector3(0, 0.085, 0), PlaceDetail.col(Color(0.25, 0.25, 0.26), 0.9), false)
	# Wände: Straßenseite (-x) mit großem Fenster, Seiten mit Fenstern, Rückseite (+z) mit Tür
	var y0 := 0.08
	BuildKit.wall(b, Vector2(-HX, -HZ), Vector2(-HX, HZ), y0, H, T, shell, [Vector4(HZ, 1.6, 0.95, 2.05)], "Road")
	BuildKit.wall(b, Vector2(HX, -HZ), Vector2(-HX, -HZ), y0, H, T, shell, [Vector4(HX, 1.3, 0.95, 2.05)], "North")
	BuildKit.wall(b, Vector2(HX, HZ), Vector2(HX, -HZ), y0, H, T, shell, [Vector4(HZ, 1.2, 0.95, 2.05)], "East")
	BuildKit.wall(b, Vector2(-HX, HZ), Vector2(HX, HZ), y0, H, T, shell, [Vector4(HX + 0.5, 0.85, 0.0, 2.05)], "Back")
	# grüner Streifen, Schrift
	for side: Array in [[Vector3(-HX - T * 0.5 - 0.005, 0.6, 0), 90.0, 2.0 * HZ], [Vector3(0, 0.6, -HZ - T * 0.5 - 0.005), 180.0, 2.0 * HX],
			[Vector3(HX + T * 0.5 + 0.005, 0.6, 0), -90.0, 2.0 * HZ]]:
		var s := Node3D.new()
		s.position = side[0]
		s.rotation_degrees.y = side[1]
		b.add_child(s)
		BuildKit.box(s, Vector3(float(side[2]), 0.18, 0.01), Vector3.ZERO, green, false)
	var lab := PlacesDay.label(b, "POLIZEI", Vector3(-HX - T * 0.5 - 0.01, 2.35, 0), 64, Color(0.95, 0.95, 0.92), -90.0)
	lab.outline_size = 0
	# Dach mit Überstand und Blaulicht-Kasten
	BuildKit.box(b, Vector3(HX * 2.0 + 0.6, 0.14, HZ * 2.0 + 0.6), Vector3(0, H + y0 + 0.07, 0), SnowCover.register(PlaceDetail.col(Color(0.3, 0.32, 0.33), 0.6, 0.4)), true)
	BuildKit.box(b, Vector3(HX * 2.0 + 0.62, 0.22, 0.03), Vector3(0, H + y0 + 0.02, -HZ - 0.3), green, false)
	BuildKit.box(b, Vector3(0.5, 0.12, 0.2), Vector3(0, H + y0 + 0.2, 0), PlaceDetail.col(Color(0.15, 0.2, 0.6), 0.2, 0.2), false)
	BuildKit.box(b, Vector3(HX * 2.0 - 0.1, 0.02, HZ * 2.0 - 0.1), Vector3(0, H + y0 - 0.01, 0), inner, false)
	# Fenster: Straßenseite eingeschlagen (Scherben auf dem Pult)
	PlaceDetail.window(b, Vector3(-HX, y0 + 1.5, 0), -90.0, 1.6, 1.1, T + 0.02, "rect", Color(0.5, 0.6, 0.62, 0.0), "steel_dark", 0, false, "steel_dark")
	PlaceDetail.window(b, Vector3(0, y0 + 1.5, -HZ), 180.0, 1.3, 1.1, T + 0.02, "rect", Color(0.5, 0.6, 0.62, 0.35), "steel_dark", 0, false, "steel_dark")
	PlaceDetail.window(b, Vector3(HX, y0 + 1.5, 0), 90.0, 1.2, 1.1, T + 0.02, "rect", Color(0.5, 0.6, 0.62, 0.35), "steel_dark", 0, false, "steel_dark")
	var shards := PlaceDetail.col(Color(0.7, 0.8, 0.82), 0.1, 0.3)
	for k in 7:
		BuildKit.box(b, Vector3(0.06 + (k % 3) * 0.04, 0.003, 0.05 + (k % 2) * 0.05), Vector3(-HX + 0.25 + fmod(k * 0.13, 0.4), y0 + 0.93, -0.6 + k * 0.17), shards, false, Vector3(0, k * 47.0, 0))
	for k in 5:
		BuildKit.box(b, Vector3(0.08, 0.003, 0.06), Vector3(-HX - 0.4 - (k % 2) * 0.3, -0.2, -0.5 + k * 0.25), shards, false, Vector3(0, k * 61.0, 0))
	# Tür offen nach außen
	PlaceDetail.door(b, Vector3(0.5, y0, HZ), 0.0, 0.85, 2.05, "steel", -80.0, false, "steel_dark")
	# Kratzspuren neben der Tür (wie Krallen)
	_scratches(b, Vector3(-0.45, y0 + 1.3, HZ + 0.05), 0.0, 0.55)
	# Pult entlang Straßen- und Nordseite
	PlaceDetail.table(b, Vector3(-HX + 0.4, y0, 0), Vector3(0.6, 0.9, 1.9), "table")
	PlaceDetail.table(b, Vector3(0.2, y0, -HZ + 0.35), Vector3(1.2, 0.9, 0.5), "table")
	var top := y0 + 0.9
	var dark := PlaceDetail.col(Color(0.07, 0.07, 0.08), 0.4)
	# Funkgerät mit Hörer und LED
	BuildKit.box(b, Vector3(0.32, 0.1, 0.22), Vector3(-HX + 0.32, top + 0.05, -0.55), dark, false)
	BuildKit.box(b, Vector3(0.2, 0.04, 0.005), Vector3(-HX + 0.32, top + 0.07, -0.439), BuildKit.emissive_mat(Color(1.0, 0.55, 0.1), 0.9), false)
	BuildKit.box(b, Vector3(0.06, 0.05, 0.16), Vector3(-HX + 0.52, top + 0.03, -0.55), dark, false, Vector3(0, 20, 80))
	PlaceDetail.cable(b, Vector3(-HX + 0.45, top + 0.05, -0.5), Vector3(-HX + 0.55, top + 0.02, -0.45), 0.05, 0.004)
	# Monitor mit Rauschen (Kennzeichenkamera)
	BuildKit.box(b, Vector3(0.36, 0.26, 0.05), Vector3(-HX + 0.25, top + 0.3, 0.25), dark, false, Vector3(0, 90, 0))
	BuildKit.box(b, Vector3(0.32, 0.22, 0.004), Vector3(-HX + 0.278, top + 0.3, 0.25), BuildKit.emissive_mat(Color(0.35, 0.4, 0.42), 0.5), false, Vector3(0, 90, 0))
	BuildKit.box(b, Vector3(0.05, 0.16, 0.05), Vector3(-HX + 0.25, top + 0.08, 0.25), dark, false)
	# Telefon, Becher, Papiere, Taschenlampe
	BuildKit.box(b, Vector3(0.2, 0.07, 0.18), Vector3(0.0, top + 0.035, -HZ + 0.32), PlaceDetail.col(Color(0.85, 0.82, 0.72), 0.5), false)
	BuildKit.box(b, Vector3(0.22, 0.05, 0.06), Vector3(0.0, top + 0.09, -HZ + 0.3), PlaceDetail.col(Color(0.85, 0.82, 0.72), 0.5), false)
	BuildKit.lathe(b, PackedVector2Array([Vector2(0, 0), Vector2(0.04, 0), Vector2(0.042, 0.1), Vector2(0.038, 0.1), Vector2(0.036, 0.01), Vector2(0, 0.01)]), Vector3(-HX + 0.5, top, 0.6), PlaceDetail.col(Color(0.25, 0.3, 0.55), 0.3), 10)
	PlaceDetail.clutter(b, Vector3(0.55, top, -HZ + 0.3), Vector2(0.4, 0.3), 560, 3, ["papers"])
	# Kontrollbuch: der letzte Eintrag bricht ab
	BuildKit.box(b, Vector3(0.32, 0.025, 0.24), Vector3(-HX + 0.42, top + 0.012, 0.05), PlaceDetail.col(Color(0.12, 0.2, 0.4), 0.6), false, Vector3(0, 12, 0))
	BuildKit.box(b, Vector3(0.3, 0.004, 0.22), Vector3(-HX + 0.42, top + 0.027, 0.05), PlaceKit.mat("paper"), false, Vector3(0, 12, 0))
	PlaceKit.inspect(b, "Kontrollbuch", "[E] Kontrollbuch lesen",
			"KONTROLLSTELLE MAUTH – Nachtschicht\n21:40  Pkw DEG-…, Fahrer allein, o. B.\n22:05  Fahrer meldet Gestalt am Waldrand. Groß. Reh? – Fahrer weitergeschickt.\n22:17  Funk gestört. Rauschen auf allen Kanälen.\n22:24  Glocken?? Aus Richtung Wald. Kollege H. geht nachsehen.\n22:31  H. antwortet nicht. Lichtmast flackert.\n22:3",
			Vector3(-HX + 0.42, top + 0.05, 0.05), Vector3(0.5, 0.3, 0.5))
	# Stuhl umgekippt, Heizlüfter, Jacke am Haken, Schlüsselkasten, Deckenleuchte (aus)
	var chair := PlaceDetail.office_chair(b, Vector3(-0.2, y0, 0.3), 120.0)
	chair.rotation_degrees = Vector3(0, 120, 82)
	chair.position.y += 0.25
	BuildKit.box(b, Vector3(0.3, 0.35, 0.18), Vector3(HX - 0.3, y0 + 0.175, 0.6), PlaceDetail.col(Color(0.8, 0.79, 0.75), 0.5), false)
	BuildKit.box(b, Vector3(0.22, 0.2, 0.005), Vector3(HX - 0.3, y0 + 0.2, 0.509), BuildKit.emissive_mat(Color(1.0, 0.35, 0.1), 0.6), false)
	BuildKit.box(b, Vector3(0.05, 0.05, 0.05), Vector3(HX - 0.08, y0 + 1.75, 0.6), PlaceKit.mat("metal"), false)
	BuildKit.box(b, Vector3(0.12, 0.75, 0.42), Vector3(HX - 0.12, y0 + 1.35, 0.6), PlaceDetail.col(Color(0.12, 0.22, 0.14), 0.9), false)
	BuildKit.box(b, Vector3(0.3, 0.4, 0.08), Vector3(HX - 0.05, y0 + 1.5, -0.4), PlaceDetail.col(Color(0.6, 0.62, 0.6), 0.5, 0.5), false, Vector3(0, 90, 0))
	PlaceDetail.lamp(b, Vector3(0, H - 0.35, 0), "hanging", false, 0.0, Color(1.0, 0.85, 0.6), 1.2, 7.0, 0.35)
	# Feuerlöscher draußen an der Rückwand
	var red := PlaceDetail.col(Color(0.75, 0.08, 0.06), 0.4, 0.2)
	BuildKit.cylinder(b, 0.075, 0.5, Vector3(-0.5, y0 + 0.5, HZ + 0.12), red, false, Vector3.ZERO, -1.0, 12)


## Kratzer wie von Krallen (Christians Abdruck-Bild), auf eine Fläche gelegt
static func _scratches(parent: Node3D, pos: Vector3, rot_y: float, size: float) -> void:
	var path := "res://assets/textures/tracks/scratches.png"
	if not ResourceLoader.exists(path):
		return
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size * 0.7, size)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path)
	m.albedo_color = Color(0.25, 0.22, 0.2, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = Vector3(0, rot_y, 8)
	parent.add_child(mi)


# --- Verkehrsführung -------------------------------------------------------------------------------

static func _traffic_control(root: Node3D) -> void:
	# Verkehrsleitanhänger vor der Kontrollstelle (Nordseite), Pfeil und Schrift blinken
	_vla(root, Vector3(road_x(root, -16.0) + LANE_W * 0.5 + 0.2, 0, -16.0), 1.0)
	# Leitbaken: Spur verengt sich vor den Schlagbäumen, zwei umgefahren
	for side: float in [-1.0, 1.0]:
		for k in 6:
			var bz := -side * (14.0 - k * 1.6)
			var off := lerpf(LANE_W + 0.5, LANE_W * 0.55, float(k) / 5.0)
			var bx := road_x(root, bz) + side * off
			_beacon(root, Vector3(bx, _g(root, bx, bz), bz), side, (k == 2 and side > 0.0) or (k == 4 and side < 0.0))
	# Leitkegel im Zickzack vor dem Häuschen, einer umgefallen
	var orange := PlaceDetail.col(Color(0.95, 0.4, 0.08), 0.6)
	var white := PlaceDetail.col(Color(0.95, 0.95, 0.92), 0.6)
	for k in 8:
		var cz := -2.6 + k * 0.75
		var cx := road_x(root, cz) + (0.4 if k % 2 == 0 else 1.1)
		var cone := Node3D.new()
		cone.position = Vector3(cx, _g(root, cx, cz) + 0.07, cz)
		if k == 5:
			cone.rotation_degrees.z = 88.0
			cone.position.y += 0.12
		root.add_child(cone)
		BuildKit.box(cone, Vector3(0.36, 0.03, 0.36), Vector3(0, 0.015, 0), PlaceDetail.col(Color(0.1, 0.1, 0.1)), false)
		BuildKit.lathe(cone, PackedVector2Array([Vector2(0, 0.03), Vector2(0.15, 0.03), Vector2(0.03, 0.7), Vector2(0, 0.7)]), Vector3.ZERO, orange, 10)
		BuildKit.cylinder(cone, 0.095, 0.08, Vector3(0, 0.35, 0), white, false, Vector3.ZERO, 0.075, 10)
	# Nagelband quer über die Südspur
	var sz := 6.5
	var sx := road_x(root, sz) + LANE_W * 0.5
	var sp := Vector3(sx, _g(root, sx, sz) + 0.1, sz)
	BuildKit.box(root, Vector3(LANE_W, 0.03, 0.12), sp, PlaceDetail.col(Color(0.1, 0.1, 0.1), 0.6), false, Vector3(0, -6, 0))
	for k in 16:
		BuildKit.box(root, Vector3(0.015, 0.06, 0.015), sp + Vector3(-LANE_W * 0.47 + k * LANE_W / 16.0, 0.03, 0).rotated(Vector3.UP, deg_to_rad(-6.0)), PlaceKit.mat("metal"), false)
	# Schilder: Tempo 60 / 30, „Achtung Kontrollstelle“, STOP, HALT POLIZEI
	_round_sign(root, Vector3(road_x(root, -24.0) - LANE_W - 1.4, 0, -24.0), "60", 180.0)
	_round_sign(root, Vector3(road_x(root, -12.0) - LANE_W - 1.4, 0, -12.0), "30", 180.0)
	_round_sign(root, Vector3(road_x(root, 24.0) + LANE_W + 1.4, 0, 24.0), "60", 0.0)
	_round_sign(root, Vector3(road_x(root, 12.0) + LANE_W + 1.4, 0, 12.0), "30", 0.0)
	var wx := road_x(root, -20.0) - LANE_W - 1.6
	_post_sign(root, Vector3(wx, 0, -20.0), "ACHTUNG\nKONTROLLSTELLE\n500 m", 180.0, Color(0.98, 0.85, 0.15), Color(0.08, 0.08, 0.08))
	var hx := road_x(root, -6.5) - LANE_W - 1.0
	_post_sign(root, Vector3(hx, 0, -6.5), "HALT\nPOLIZEI\nGrenzkontrolle", 180.0, Color(0.92, 0.92, 0.9), Color(0.1, 0.35, 0.15))
	_stop_sign(root, Vector3(road_x(root, 5.0) + LANE_W + 1.0, 0, 5.0), 0.0)
	# Warndreieck auf der Fahrbahn
	var tri := Vector3(road_x(root, -9.0) - 1.2, 0, -9.0)
	tri.y = _g(root, tri.x, tri.z) + 0.08
	for k in 3:
		var a := k * 120.0
		BuildKit.box(root, Vector3(0.5, 0.06, 0.03), tri + Vector3(0, 0.25, 0) + Vector3(0, 0.15, 0).rotated(Vector3.FORWARD, deg_to_rad(a + 90.0)), PlaceDetail.col(Color(0.85, 0.1, 0.08), 0.4), false, Vector3(0, 0, a))
	# Kennzeichenkamera am Mast über der Fahrbahn
	var cx2 := road_x(root, -1.5) - LANE_W - 1.0
	var cp := Vector3(cx2, _g(root, cx2, -1.5), -1.5)
	BuildKit.cylinder(root, 0.08, 4.6, cp + Vector3(0, 2.3, 0), PlaceKit.mat("metal"), true, Vector3.ZERO, 0.06, 10)
	BuildKit.box(root, Vector3(2.2, 0.08, 0.08), cp + Vector3(1.1, 4.5, 0), PlaceKit.mat("metal"), false)
	for k in 2:
		var cam := Node3D.new()
		cam.position = cp + Vector3(1.4 + k * 0.6, 4.38, 0)
		cam.rotation_degrees.x = -18.0
		root.add_child(cam)
		BuildKit.box(cam, Vector3(0.14, 0.14, 0.34), Vector3.ZERO, PlaceDetail.col(Color(0.85, 0.85, 0.82), 0.5, 0.3), false)
		BuildKit.box(cam, Vector3(0.18, 0.02, 0.4), Vector3(0, 0.08, -0.02), PlaceDetail.col(Color(0.85, 0.85, 0.82), 0.5, 0.3), false)
		BuildKit.cylinder(cam, 0.04, 0.02, Vector3(0, 0, -0.18), PlaceDetail.col(Color(0.05, 0.05, 0.05), 0.2), false, Vector3(90, 0, 0), -1.0, 10)
	BuildKit.box(root, Vector3(0.3, 0.45, 0.2), cp + Vector3(0, 1.4, 0.12), PlaceDetail.col(Color(0.75, 0.76, 0.72), 0.5, 0.4), false)


## Verkehrsleitanhänger: Anhänger mit gelber Tafel, blinkenden Lampen in den Ecken und Leuchtschrift.
static func _vla(root: Node3D, pos: Vector3, face: float) -> void:
	var t := Node3D.new()
	t.name = "TrafficTrailer"
	t.position = Vector3(pos.x, _g(root, pos.x, pos.z), pos.z)
	t.rotation_degrees.y = 0.0 if face > 0.0 else 180.0   # Tafel (lokal -z) zeigt dem Verkehr von Norden entgegen
	root.add_child(t)
	var yellow := PlaceDetail.col(Color(0.95, 0.75, 0.1), 0.5, 0.2)
	var frame := PlaceDetail.col(Color(0.2, 0.2, 0.21), 0.5, 0.6)
	BuildKit.box(t, Vector3(1.9, 0.25, 2.4), Vector3(0, 0.55, 0), frame, true)
	for sx: float in [-1.0, 1.0]:
		BuildKit.cylinder(t, 0.3, 0.18, Vector3(sx * 1.0, 0.3, 0.2), PlaceDetail.col(Color(0.06, 0.06, 0.06), 0.9), false, Vector3(0, 0, 90), -1.0, 14)
		BuildKit.cylinder(t, 0.15, 0.19, Vector3(sx * 1.0, 0.3, 0.2), PlaceDetail.col(Color(0.6, 0.6, 0.6), 0.4, 0.7), false, Vector3(0, 0, 90), -1.0, 10)
		BuildKit.box(t, Vector3(0.08, 0.6, 0.08), Vector3(sx * 0.8, 0.3, -1.1), frame, false)   # Stützen
	BuildKit.box(t, Vector3(0.1, 0.1, 1.2), Vector3(0, 0.5, 1.7), frame, false)   # Deichsel
	BuildKit.box(t, Vector3(0.12, 2.0, 0.12), Vector3(0, 1.65, -0.6), frame, false)
	# Tafel
	var board := Node3D.new()
	board.position = Vector3(0, 2.75, -0.62)
	t.add_child(board)
	BuildKit.box(board, Vector3(2.4, 2.0, 0.1), Vector3.ZERO, yellow, false)
	BuildKit.box(board, Vector3(2.0, 1.4, 0.02), Vector3(0, -0.1, -0.055), PlaceDetail.col(Color(0.05, 0.05, 0.05), 0.4), false)
	var amber := BuildKit.emissive_mat(Color(1.0, 0.6, 0.12), 2.2)
	var lamps: Array[StandardMaterial3D] = []
	for corner: Vector2 in [Vector2(-1.0, 0.82), Vector2(1.0, 0.82), Vector2(-1.0, -0.88), Vector2(1.0, -0.88)]:
		var lm := BuildKit.emissive_mat(Color(1.0, 0.65, 0.15), 3.0)
		BuildKit.cylinder(board, 0.11, 0.06, Vector3(corner.x, corner.y, -0.07), lm, false, Vector3(90, 0, 0), -1.0, 14)
		lamps.append(lm)
	var text := PlacesDay.label(board, "POLIZEI\n— KONTROLLE —", Vector3(0, 0.15, -0.07), 54, Color(1.0, 0.68, 0.2), 180.0)
	text.outline_size = 0
	text.shaded = false
	var arrow := PlacesDay.label(board, "⬅", Vector3(0, -0.45, -0.07), 120, Color(1.0, 0.68, 0.2), 180.0)
	arrow.outline_size = 0
	arrow.shaded = false
	# Blinken im Wechsel (läuft noch auf Akku)
	var timer := Timer.new()
	timer.wait_time = 0.55
	timer.autostart = true
	board.add_child(timer)
	var state := [false]
	timer.timeout.connect(func() -> void:
		state[0] = not state[0]
		for i in lamps.size():
			lamps[i].emission_energy_multiplier = 3.0 if (i % 2 == 0) == state[0] else 0.0
		arrow.modulate.a = 1.0 if state[0] else 0.25)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.65, 0.2)
	glow.light_energy = 0.6
	glow.omni_range = 7.0
	glow.shadow_enabled = false
	glow.position = Vector3(0, 0, -0.6)
	board.add_child(glow)
	timer.timeout.connect(func() -> void: glow.light_energy = 0.6 if state[0] else 0.15)
	SnowCover.register(yellow)
	PlacesDay.label(t, "ZUR KONTROLLE\nRECHTS HALTEN", Vector3(0, 1.4, -0.68), 22, Color(0.1, 0.1, 0.1), 180.0)


## Leitbake: rot-weiß gestreifte Tafel auf Fußplatte; fallen = umgefahren.
static func _beacon(root: Node3D, pos: Vector3, side: float, fallen: bool) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = 90.0
	if fallen:
		n.rotation_degrees = Vector3(0, 70.0 * side, 86.0)
		n.position.y += 0.12
	root.add_child(n)
	var red := PlaceDetail.col(Color(0.8, 0.08, 0.06), 0.4, 0.1)
	var white := PlaceDetail.col(Color(0.95, 0.95, 0.93), 0.4, 0.1)
	BuildKit.box(n, Vector3(0.5, 0.06, 0.35), Vector3(0, 0.03, 0), PlaceDetail.col(Color(0.12, 0.12, 0.12), 0.9), false)
	BuildKit.box(n, Vector3(0.05, 0.25, 0.05), Vector3(0, 0.18, 0), PlaceDetail.col(Color(0.2, 0.2, 0.2), 0.6), false)
	for k in 5:
		BuildKit.box(n, Vector3(0.25, 0.2, 0.03), Vector3(0, 0.4 + k * 0.2, 0), red if k % 2 == 0 else white, false)
	# Warnleuchte oben
	BuildKit.cylinder(n, 0.07, 0.08, Vector3(0, 1.36, 0), BuildKit.emissive_mat(Color(1.0, 0.65, 0.15), 0.0 if fallen else 1.0), false, Vector3(90, 0, 0), -1.0, 10)


static func _round_sign(root: Node3D, pos: Vector3, text: String, rot_y: float) -> void:
	var n := Node3D.new()
	n.position = Vector3(pos.x, _g(root, pos.x, pos.z), pos.z)
	n.rotation_degrees.y = rot_y
	root.add_child(n)
	_mobile_foot(n)
	BuildKit.cylinder(n, 0.035, 2.2, Vector3(0, 1.1, 0), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 8)
	BuildKit.cylinder(n, 0.33, 0.02, Vector3(0, 2.0, 0.04), PlaceDetail.col(Color(0.8, 0.08, 0.06), 0.4), false, Vector3(90, 0, 0), -1.0, 24)
	BuildKit.cylinder(n, 0.26, 0.022, Vector3(0, 2.0, 0.045), PlaceDetail.col(Color(0.96, 0.96, 0.94), 0.4), false, Vector3(90, 0, 0), -1.0, 24)
	var lab := PlacesDay.label(n, text, Vector3(0, 2.0, 0.058), 120, Color(0.05, 0.05, 0.05))
	lab.outline_size = 0
	lab.pixel_size = 0.0028
	BuildKit.cylinder(n, 0.33, 0.02, Vector3(0, 2.0, 0.025), PlaceDetail.col(Color(0.6, 0.6, 0.62), 0.5, 0.5), false, Vector3(90, 0, 0), -1.0, 24)


static func _stop_sign(root: Node3D, pos: Vector3, rot_y: float) -> void:
	var n := Node3D.new()
	n.position = Vector3(pos.x, _g(root, pos.x, pos.z), pos.z)
	n.rotation_degrees.y = rot_y
	root.add_child(n)
	_mobile_foot(n)
	BuildKit.cylinder(n, 0.035, 2.1, Vector3(0, 1.05, 0), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 8)
	BuildKit.cylinder(n, 0.33, 0.02, Vector3(0, 1.95, 0.04), PlaceDetail.col(Color(0.95, 0.95, 0.93), 0.4), false, Vector3(90, 22.5, 0), -1.0, 8)
	BuildKit.cylinder(n, 0.3, 0.022, Vector3(0, 1.95, 0.045), PlaceDetail.col(Color(0.78, 0.07, 0.06), 0.4), false, Vector3(90, 22.5, 0), -1.0, 8)
	var lab := PlacesDay.label(n, "STOP", Vector3(0, 1.95, 0.058), 90, Color(0.97, 0.97, 0.95))
	lab.outline_size = 0
	lab.pixel_size = 0.0028


static func _post_sign(root: Node3D, pos: Vector3, text: String, rot_y: float, bg: Color, fg: Color) -> void:
	var n := Node3D.new()
	n.position = Vector3(pos.x, _g(root, pos.x, pos.z), pos.z)
	n.rotation_degrees.y = rot_y
	root.add_child(n)
	_mobile_foot(n)
	for sx: float in [-0.35, 0.35]:
		BuildKit.cylinder(n, 0.03, 2.0, Vector3(sx, 1.0, 0), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 8)
	PlaceDetail.sign(n, text, Vector3(0, 1.6, 0.04), Vector2(0.95, 0.75), 0.0, bg, fg, 28)


## Fußplatte für mobile Schilder (schwarz-gelber Betonfuß)
static func _mobile_foot(n: Node3D) -> void:
	BuildKit.box(n, Vector3(0.7, 0.12, 0.4), Vector3(0, 0.06, 0), PlaceDetail.col(Color(0.15, 0.15, 0.15), 0.9), false)
	BuildKit.box(n, Vector3(0.7, 0.03, 0.4), Vector3(0, 0.135, 0), PlaceDetail.col(Color(0.9, 0.75, 0.1), 0.6), false)


# --- Bauzäune --------------------------------------------------------------------------------------

## Mobile Bauzaunfelder mit grüner Sichtschutzplane, auf Betonfüßen; einige umgeweht/umgerissen.
static func _fences(root: Node3D) -> void:
	for side: float in [-1.0, 1.0]:
		var k := 0
		var z := -11.0
		while z < 11.0:
			var x0 := road_x(root, z) + side * (LANE_W + 2.3)
			var x1 := road_x(root, z + 3.4) + side * (LANE_W + 2.3)
			if not (side > 0.0 and z > -5.0 and z < 4.0):   # Lücke beim Häuschen
				var fallen := (side < 0.0 and k == 3) or (side > 0.0 and k == 5)
				_fence_panel(root, Vector3(x0, 0, z), Vector3(x1, 0, z + 3.4), fallen, side, k)
			z += 3.5
			k += 1


static func _fence_panel(root: Node3D, a: Vector3, b: Vector3, fallen: bool, side: float, k: int) -> void:
	var mid := (a + b) * 0.5
	mid.y = _g(root, mid.x, mid.z)
	var n := Node3D.new()
	n.position = mid
	n.rotation.y = atan2(b.x - a.x, b.z - a.z) + PI * 0.5
	if fallen:
		n.rotation_degrees.x = -side * 84.0
		n.position.y += 0.08
	root.add_child(n)
	var steel := PlaceDetail.col(Color(0.7, 0.72, 0.7), 0.4, 0.7)
	var len := a.distance_to(b) - 0.1
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(n, Vector3(0.25, 0.14, 0.6), Vector3(sx * len * 0.5, 0.07, 0), PlaceDetail.col(Color(0.55, 0.55, 0.53), 0.9), false)
		BuildKit.cylinder(n, 0.02, 2.0, Vector3(sx * len * 0.5, 1.1, 0), steel, false, Vector3.ZERO, -1.0, 6)
	for y: float in [0.15, 2.08]:
		BuildKit.cylinder(n, 0.018, len, Vector3(0, y, 0), steel, false, Vector3(0, 0, 90), -1.0, 6)
	var mesh := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(len, 1.9)
	mesh.mesh = q
	mesh.material_override = PlaceKit.chainlink_mat()
	mesh.position = Vector3(0, 1.12, 0)
	n.add_child(mesh)
	# grüne Sichtschutzplane auf jedem zweiten Feld, eins mit Polizei-Banner
	if k % 2 == 0:
		var plane := BuildKit.box(n, Vector3(len - 0.1, 1.7, 0.01), Vector3(0, 1.1, 0.03), PlaceDetail.col(Color(0.12, 0.28, 0.16), 0.9), false)
		plane.name = "Screen"
		if k == 2:
			var lab := PlacesDay.label(n, "POLIZEI", Vector3(0, 1.2, 0.04 * side), 80, Color(0.92, 0.92, 0.88), 0.0 if side < 0.0 else 180.0)
			lab.outline_size = 0
	if not fallen:
		BuildKit.collider_box(n, Vector3(len, 2.0, 0.12), Vector3(0, 1.0, 0))


# --- Strom und Licht ---------------------------------------------------------------------------------

## Stromaggregat (läuft noch, brummt leise) mit Kabeln zum Lichtmast, Häuschen und Container; Lichtmast-Anhänger
## (Teleskopmast, vier Strahler – einer flackert) und ein zweiter, umgestürzter.
static func _power_and_light(root: Node3D) -> void:
	var gen := Vector3(10.5, 0, 4.5)
	gen.y = _g(root, gen.x, gen.z)
	var g := Node3D.new()
	g.name = "Generator"
	g.position = gen
	g.rotation_degrees.y = 10.0
	root.add_child(g)
	var green := PlaceDetail.col(Color(0.15, 0.32, 0.18), 0.5, 0.3)
	BuildKit.box(g, Vector3(2.4, 0.2, 1.3), Vector3(0, 0.45, 0), PlaceDetail.col(Color(0.2, 0.2, 0.2), 0.6, 0.5), true)
	BuildKit.box(g, Vector3(2.2, 1.2, 1.15), Vector3(0, 1.15, 0), green, true)
	for k in 6:
		BuildKit.box(g, Vector3(0.02, 0.5, 0.9), Vector3(-0.9 + k * 0.1, 1.2, 0), PlaceDetail.col(Color(0.08, 0.1, 0.08), 0.8), false)
	BuildKit.box(g, Vector3(0.5, 0.4, 0.01), Vector3(0.7, 1.25, 0.58), PlaceDetail.col(Color(0.1, 0.1, 0.1), 0.6), false)
	BuildKit.box(g, Vector3(0.06, 0.03, 0.005), Vector3(0.6, 1.35, 0.586), BuildKit.emissive_mat(Color(0.2, 1.0, 0.3), 2.0), false)
	PlacesDay.label(g, "STROMERZEUGER 60 kVA", Vector3(-0.3, 1.55, 0.58), 22, Color(0.9, 0.9, 0.85))
	BuildKit.cylinder(g, 0.05, 0.4, Vector3(-0.8, 1.9, -0.3), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 8)
	for sx: float in [-1.0, 1.0]:
		BuildKit.cylinder(g, 0.28, 0.16, Vector3(sx * 0.7, 0.28, -0.7), PlaceDetail.col(Color(0.06, 0.06, 0.06), 0.9), false, Vector3(90, 0, 0), -1.0, 12)
	SnowCover.register(green)
	var hum := AudioStreamPlayer3D.new()
	hum.stream = SoundBank.get_sound("generator")
	hum.volume_db = -14.0
	hum.max_distance = 30.0
	hum.autoplay = true
	g.add_child(hum)
	# Lichtmast (an, ein Strahler flackert)
	var tower := _light_tower(root, Vector3(4.0 + road_x(root, -7.0) + LANE_W, 0, -7.0), true, false)
	# zweiter Lichtmast umgestürzt, quer ins Gebüsch
	_light_tower(root, Vector3(road_x(root, 9.5) - LANE_W - 5.0, 0, 9.5), false, true)
	# Kabel am Boden (mit kleinen Brücken über die Straße)
	var booth_p := Vector3(road_x(root, 0.0) + LANE_W + 2.6, 0, 1.4)
	for target: Vector3 in [tower, booth_p, Vector3(12.0, 0, -7.6)]:
		var a := gen + Vector3(-1.1, 0.15, 0.3)
		var b := Vector3(target.x, _g(root, target.x, target.z) + 0.05, target.z)
		var steps := 6
		for i in steps:
			var p0 := a.lerp(b, float(i) / steps)
			var p1 := a.lerp(b, float(i + 1) / steps)
			p0.y = _g(root, p0.x, p0.z) + 0.03
			p1.y = _g(root, p1.x, p1.z) + 0.03
			PlaceDetail.cable(root, p0, p1, 0.02, 0.018, Color(0.06, 0.06, 0.06))
	# Kabelbrücke über die Nordspur zum Kennzeichenmast
	var bz := -1.0
	var bx := road_x(root, bz)
	BuildKit.box(root, Vector3(LANE_W * 2.0, 0.06, 0.5), Vector3(bx, _g(root, bx, bz) + 0.1, bz), PlaceDetail.col(Color(0.95, 0.75, 0.1), 0.6), false)
	# Kraftstoffkanister
	for k in 4:
		var jp := Vector3(12.2 + k * 0.45, 0, 6.6)
		jp.y = _g(root, jp.x, jp.z)
		BuildKit.box(root, Vector3(0.18, 0.46, 0.34), jp + Vector3(0, 0.23, 0), PlaceKit.mat("olive"), false, Vector3(0, k * 9.0, 0))
		BuildKit.box(root, Vector3(0.06, 0.06, 0.1), jp + Vector3(0, 0.49, 0.1), PlaceKit.mat("olive"), false)


static func _light_tower(root: Node3D, pos: Vector3, on: bool, fallen: bool) -> Vector3:
	var p := Vector3(pos.x, _g(root, pos.x, pos.z), pos.z)
	var t := Node3D.new()
	t.position = p
	t.rotation_degrees.y = -35.0
	root.add_child(t)
	var yellow := PlaceDetail.col(Color(0.92, 0.72, 0.1), 0.5, 0.3)
	var steel := PlaceDetail.col(Color(0.65, 0.66, 0.64), 0.4, 0.7)
	BuildKit.box(t, Vector3(1.4, 1.1, 2.0), Vector3(0, 0.85, 0), yellow, true)
	for sx: float in [-1.0, 1.0]:
		BuildKit.cylinder(t, 0.28, 0.16, Vector3(sx * 0.72, 0.28, 0), PlaceDetail.col(Color(0.06, 0.06, 0.06), 0.9), false, Vector3(0, 0, 90), -1.0, 12)
		BuildKit.box(t, Vector3(0.08, 0.6, 0.08), Vector3(sx * 1.2, 0.3, sx * 0.8), steel, false, Vector3(0, 0, sx * 30.0))
	SnowCover.register(yellow)
	var mast := Node3D.new()
	mast.position = Vector3(0, 1.4, -0.7)
	if fallen:
		mast.rotation_degrees.x = 78.0
	t.add_child(mast)
	for k in 3:
		BuildKit.cylinder(mast, 0.09 - k * 0.02, 2.6, Vector3(0, 1.3 + k * 2.4, 0), steel, false, Vector3.ZERO, -1.0, 10)
	var head := Node3D.new()
	head.position = Vector3(0, 7.4, 0)
	mast.add_child(head)
	BuildKit.box(head, Vector3(1.6, 0.08, 0.08), Vector3.ZERO, steel, false)
	var heads: Array[StandardMaterial3D] = []
	for k in 4:
		var f := Node3D.new()
		f.position = Vector3(-0.6 + k * 0.4, 0.18, 0)
		f.rotation_degrees.x = -30.0
		head.add_child(f)
		BuildKit.box(f, Vector3(0.36, 0.3, 0.12), Vector3.ZERO, PlaceDetail.col(Color(0.2, 0.2, 0.22), 0.5, 0.5), false)
		var lm := BuildKit.emissive_mat(Color(1.0, 0.96, 0.85), 3.5 if on else 0.0)
		BuildKit.box(f, Vector3(0.3, 0.24, 0.01), Vector3(0, 0, -0.065), lm, false)
		heads.append(lm)
	if on:
		var light := SpotLight3D.new()
		light.light_color = Color(1.0, 0.95, 0.85)
		light.light_energy = 3.0
		light.spot_range = 30.0
		light.spot_angle = 55.0
		light.shadow_enabled = false
		light.light_volumetric_fog_energy = 0.0
		light.position = Vector3(0, 0, -0.3)
		light.rotation_degrees = Vector3(-55, 0, 0)
		head.add_child(light)
		# ein Strahler flackert unregelmäßig
		var timer := Timer.new()
		timer.wait_time = 0.13
		timer.autostart = true
		head.add_child(timer)
		var rng := RandomNumberGenerator.new()
		rng.seed = 2207
		timer.timeout.connect(func() -> void:
			var off := rng.randf() < 0.18
			heads[2].emission_energy_multiplier = 0.0 if off else 3.5
			light.light_energy = 2.4 if off else 3.0)
		PlacesDay.label(t, "LICHTMAST 4", Vector3(0, 1.1, 1.01), 26, Color(0.1, 0.1, 0.1))
	return p


# --- Bürocontainer ----------------------------------------------------------------------------------

## Bürocontainer der Grenzpolizei: Fenster mit Gittern, Tür offen, Stufen; innen Schreibtische, Lagekarte,
## Spinde, Kaffeemaschine, Erste Hilfe, Funkmast auf dem Dach.
static func _office_container(root: Node3D, at: Vector3, yaw: float) -> void:
	const HX := 3.0
	const HZ := 1.22
	const H := 2.6
	const T := 0.08
	var c := Node3D.new()
	c.name = "Container"
	c.position = Vector3(at.x, _g(root, at.x, at.z) + 0.3, at.z)
	c.rotation_degrees.y = yaw
	root.add_child(c)
	var inner := PlaceDetail.col(Color(0.82, 0.83, 0.8), 0.8)
	var outer := PlaceDetail.col(Color(0.86, 0.87, 0.84), 0.6, 0.2)
	var steel := PlaceKit.mat("steel_dark")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			BuildKit.box(c, Vector3(0.35, 0.6, 0.35), Vector3(sx * (HX - 0.3), -0.3, sz * (HZ - 0.25)), PlaceKit.mat("concrete"), true)
	BuildKit.box(c, Vector3(HX * 2.0, 0.12, HZ * 2.0), Vector3(0, -0.06, 0), steel, true)
	BuildKit.box(c, Vector3(HX * 2.0 - 0.16, 0.01, HZ * 2.0 - 0.16), Vector3(0, 0.005, 0), PlaceDetail.col(Color(0.3, 0.32, 0.36), 0.9), false)
	BuildKit.box(c, Vector3(HX * 2.0 + 0.06, 0.14, HZ * 2.0 + 0.06), Vector3(0, H + 0.07, 0), SnowCover.register(PlaceDetail.col(Color(0.8, 0.81, 0.78), 0.6, 0.3)), true)
	BuildKit.box(c, Vector3(HX * 2.0 - 0.16, 0.02, HZ * 2.0 - 0.16), Vector3(0, H - 0.01, 0), inner, false)
	BuildKit.wall(c, Vector2(-HX, HZ - T * 0.5), Vector2(HX, HZ - T * 0.5), 0.0, H, T, outer, [Vector4(HX + 1.7, 0.95, 0.0, 2.05), Vector4(HX - 1.4, 1.2, 0.95, 1.85)], "Front")
	BuildKit.wall(c, Vector2(HX, -HZ + T * 0.5), Vector2(-HX, -HZ + T * 0.5), 0.0, H, T, outer, [Vector4(HX + 0.6, 1.2, 0.95, 1.85)], "Back")
	BuildKit.wall(c, Vector2(-HX + T * 0.5, -HZ + T), Vector2(-HX + T * 0.5, HZ - T), 0.0, H, T, outer, [], "Left")
	BuildKit.wall(c, Vector2(HX - T * 0.5, HZ - T), Vector2(HX - T * 0.5, -HZ + T), 0.0, H, T, outer, [], "Right")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			BuildKit.box(c, Vector3(0.12, H + 0.1, 0.12), Vector3(sx * (HX - 0.04), H * 0.5, sz * (HZ - 0.04)), steel, false)
	PlaceDetail.door(c, Vector3(1.7, 0.0, HZ - T * 0.5), 0.0, 0.95, 2.05, "steel", -95.0)
	PlaceDetail.window(c, Vector3(-1.4, 1.4, HZ - 0.02), 0.0, 1.2, 0.9, 0.1, "rect", Color(0.5, 0.58, 0.6, 0.4), "steel_dark", 1, true, "steel_dark")
	PlaceDetail.window(c, Vector3(-0.6, 1.4, -HZ + 0.02), 180.0, 1.2, 0.9, 0.1, "rect", Color(0.5, 0.58, 0.6, 0.4), "steel_dark", 1, true, "steel_dark")
	var grate := PlaceDetail.col(Color(0.3, 0.31, 0.3), 0.6, 0.7)
	for k in 2:
		BuildKit.box(c, Vector3(1.1, 0.04, 0.3), Vector3(1.7, -0.12 - k * 0.15, HZ + 0.2 + k * 0.28), grate, true)
	PlacesDay.label(c, "GRENZPOLIZEI\nKONTROLLSTELLE MAUTH", Vector3(0.2, 2.3, HZ + 0.062), 34, Color(0.1, 0.3, 0.15))
	# Christian 24.12.: Schrift lag genau in der Tafel und verschwand; die Tafel hing außerdem über dem Fenstergitter
	BuildKit.box(c, Vector3(2.0, 0.42, 0.014), Vector3(0.2, 2.3, HZ + 0.045), PlaceDetail.col(Color(0.94, 0.94, 0.92), 0.5), false)
	_scratches(c, Vector3(-2.3, 1.2, HZ + 0.05), 0.0, 0.9)
	# Funkmast mit Abspannseilen auf dem Dach
	var mx := -2.3
	BuildKit.cylinder(c, 0.04, 4.0, Vector3(mx, H + 2.1, -0.6), PlaceKit.mat("metal"), false, Vector3.ZERO, 0.02, 8)
	for k in 3:
		BuildKit.box(c, Vector3(0.6 - k * 0.15, 0.015, 0.015), Vector3(mx, H + 2.6 + k * 0.6, -0.6), PlaceKit.mat("metal"), false)
	for d: Vector3 in [Vector3(-0.6, 0, -0.5), Vector3(0.7, 0, -0.5), Vector3(0, 0, 0.9)]:
		PlaceDetail.cable(c, Vector3(mx, H + 3.6, -0.6), Vector3(mx, H + 0.15, -0.6) + d, 0.05, 0.005, Color(0.4, 0.4, 0.4))
	# Innen: zwei Schreibtische, Lagekarte, Spinde, Kaffeeecke
	var y := 0.01
	var dark := PlaceDetail.col(Color(0.06, 0.06, 0.07), 0.4)
	for k in 2:
		var dx := -1.9 + k * 1.9
		PlaceDetail.table(c, Vector3(dx, y, -0.75), Vector3(1.4, 0.75, 0.7), "table")
		BuildKit.box(c, Vector3(0.48, 0.3, 0.03), Vector3(dx, y + 1.05, -0.95), dark, false)
		BuildKit.box(c, Vector3(0.44, 0.26, 0.005), Vector3(dx, y + 1.05, -0.933), BuildKit.emissive_mat(Color(0.12, 0.2, 0.35), 0.3 + k * 0.4), false)
		BuildKit.box(c, Vector3(0.44, 0.02, 0.15), Vector3(dx, y + 0.76, -0.6), dark, false)
		BuildKit.box(c, Vector3(0.07, 0.17, 0.05), Vector3(dx, y + 0.83, -0.97), dark, false)   # Monitorfuß
		BuildKit.box(c, Vector3(0.24, 0.015, 0.16), Vector3(dx, y + 0.757, -0.95), dark, false)
		PlaceDetail.office_chair(c, Vector3(dx + 0.1, y, -0.1), 170.0 + k * 40.0)
		PlaceDetail.clutter(c, Vector3(dx + 0.45, y + 0.75, -0.8), Vector2(0.35, 0.3), 9000 + k, 3, ["papers", "binders"])
	# Lagekarte an der Rückwand mit rot eingekreistem Sperrkreis MP4
	PlaceDetail.sign(c, "LAGEKARTE\nB12 · Mauth · Finsterau\nSperrkreis MP4 (rot)\n\nSchichtplan: 2 Mann / Nacht\nFunkkanal 4 – Störungen melden!", Vector3(1.3, 1.7, -HZ + 0.06), Vector2(1.3, 0.85), 0.0, Color(0.9, 0.92, 0.86), Color(0.12, 0.22, 0.14), 26)
	BuildKit.cylinder(c, 0.18, 0.004, Vector3(1.55, 1.6, -HZ + 0.075), PlaceKit.mat("red"), false, Vector3(90, 0, 0), -1.0, 18)
	# Spinde an der rechten Stirnseite, einer offen
	for k in 3:
		var lz := -0.8 + k * 0.55
		BuildKit.box(c, Vector3(0.5, 1.9, 0.5), Vector3(HX - 0.32, y + 0.95, lz), PlaceDetail.col(Color(0.55, 0.6, 0.62), 0.5, 0.5), false)
		for s in 4:
			BuildKit.box(c, Vector3(0.005, 0.03, 0.3), Vector3(HX - 0.57, y + 1.6 - s * 0.05, lz), dark, false)
	BuildKit.box(c, Vector3(0.02, 1.85, 0.48), Vector3(HX - 0.75, y + 0.95, 0.55 + 0.2), PlaceDetail.col(Color(0.55, 0.6, 0.62), 0.5, 0.5), false, Vector3(0, 60, 0))
	BuildKit.box(c, Vector3(0.12, 0.7, 0.35), Vector3(HX - 0.35, y + 1.3, 0.3), PlaceDetail.col(Color(0.12, 0.22, 0.14), 0.9), false)
	# Kaffeeecke an der linken Stirnseite
	PlaceDetail.table(c, Vector3(-HX + 0.4, y, 0.6), Vector3(0.6, 0.9, 0.9), "table")
	BuildKit.box(c, Vector3(0.25, 0.35, 0.3), Vector3(-HX + 0.35, y + 1.07, 0.55), dark, false)
	BuildKit.box(c, Vector3(0.03, 0.03, 0.005), Vector3(-HX + 0.485, y + 1.15, 0.5), BuildKit.emissive_mat(Color(1.0, 0.2, 0.1), 1.5), false)
	for k in 3:
		BuildKit.lathe(c, PackedVector2Array([Vector2(0, 0), Vector2(0.04, 0), Vector2(0.042, 0.1), Vector2(0.038, 0.1), Vector2(0.036, 0.01), Vector2(0, 0.01)]),
				Vector3(-HX + 0.55, y + 0.9, 0.85 + k * 0.1), PlaceDetail.col([Color(0.9, 0.9, 0.88), Color(0.25, 0.3, 0.55), Color(0.7, 0.15, 0.1)][k] as Color, 0.3), 10)
	BuildKit.box(c, Vector3(0.3, 0.22, 0.1), Vector3(0.0, 1.6, HZ - 0.12), PlaceDetail.col(Color(0.15, 0.55, 0.25), 0.5), false)
	BuildKit.box(c, Vector3(0.1, 0.03, 0.005), Vector3(0.0, 1.6, HZ - 0.175), PlaceDetail.col(Color(0.95, 0.95, 0.95)), false)
	BuildKit.box(c, Vector3(0.03, 0.1, 0.005), Vector3(0.0, 1.6, HZ - 0.175), PlaceDetail.col(Color(0.95, 0.95, 0.95)), false)
	PlaceKit.loot(c, "Medkit", "medkit", 1, Vector3(0.7, y + 0.06, 0.8), "medkit")
	PlaceKit.loot(c, "Batteries", "battery", 2, Vector3(-1.9, y + 0.77, -0.55), "case", 1)
	# Neonröhren (eine flackert noch)
	var tubes: Array[StandardMaterial3D] = []
	for sx: float in [-1.0, 1.0]:
		var tube := BuildKit.emissive_mat(Color(0.85, 0.95, 1.0), 1.2)
		BuildKit.box(c, Vector3(1.2, 0.06, 0.16), Vector3(sx * 1.4, H - 0.05, 0), PlaceDetail.col(Color(0.8, 0.8, 0.78), 0.5), false)
		BuildKit.box(c, Vector3(1.1, 0.03, 0.08), Vector3(sx * 1.4, H - 0.09, 0), tube, false)
		tubes.append(tube)
	var fl := OmniLight3D.new()
	fl.light_color = Color(0.85, 0.95, 1.0)
	fl.light_energy = 0.6
	fl.omni_range = 4.5
	fl.shadow_enabled = false
	fl.position = Vector3(0, H - 0.4, 0)
	c.add_child(fl)
	var timer := Timer.new()
	timer.wait_time = 0.09
	timer.autostart = true
	c.add_child(timer)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5600
	timer.timeout.connect(func() -> void:
		var off := rng.randf() < 0.25
		tubes[0].emission_energy_multiplier = 0.0 if off else 1.2
		fl.light_energy = 0.3 if off else 0.6)


# --- Toiletten, Fahnen ------------------------------------------------------------------------------

static func _toilets(root: Node3D, at: Vector3) -> void:
	for k in 2:
		var p := at + Vector3(k * 1.25, 0, 0)
		var t := Node3D.new()
		t.name = "Toilet%d" % k
		t.position = Vector3(p.x, _g(root, p.x, p.z), p.z)
		t.rotation_degrees.y = 180.0 + k * 4.0
		root.add_child(t)
		var blue := PlaceDetail.col(Color(0.1, 0.32, 0.65), 0.5, 0.1)
		var grey := PlaceDetail.col(Color(0.88, 0.88, 0.85), 0.5)
		BuildKit.box(t, Vector3(1.15, 0.12, 1.15), Vector3(0, 0.06, 0), blue, true)
		BuildKit.box(t, Vector3(1.1, 2.1, 1.1), Vector3(0, 1.17, 0), blue, true)
		BuildKit.box(t, Vector3(1.18, 0.12, 1.18), Vector3(0, 2.28, 0), grey, false)
		BuildKit.box(t, Vector3(0.8, 1.95, 0.02), Vector3(0, 1.1, 0.56), grey, false)
		BuildKit.box(t, Vector3(0.12, 0.05, 0.02), Vector3(0.3, 1.2, 0.575), PlaceDetail.col(Color(0.1, 0.7, 0.2) if k == 0 else Color(0.8, 0.1, 0.1), 0.4), false)
		PlacesDay.label(t, "TOI", Vector3(0, 1.8, 0.575), 40, Color(0.1, 0.32, 0.65))
		SnowCover.register(grey)


## Fahnenmast: Deutschland, Bayern (Rauten), Bundespolizei – hängen schlaff herunter.
static func _flags(root: Node3D, at: Vector3) -> void:
	var cols := [[Color(0.05, 0.05, 0.05), Color(0.8, 0.08, 0.06), Color(0.95, 0.78, 0.1)]]
	for k in 3:
		var p := at + Vector3(k * 1.3, 0, 0)
		p.y = _g(root, p.x, p.z)
		BuildKit.box(root, Vector3(0.4, 0.2, 0.4), p + Vector3(0, 0.1, 0), PlaceKit.mat("concrete"), false)
		BuildKit.cylinder(root, 0.04, 7.0, p + Vector3(0, 3.6, 0), PlaceDetail.col(Color(0.85, 0.86, 0.84), 0.3, 0.6), true, Vector3.ZERO, 0.03, 10)
		BuildKit.sphere(root, 0.06, p + Vector3(0, 7.15, 0), PlaceDetail.col(Color(0.8, 0.7, 0.3), 0.3, 0.7), Vector3.ONE, 8)
		var f := Node3D.new()
		f.position = p + Vector3(0.05, 6.9, 0)
		f.rotation_degrees.z = 4.0
		root.add_child(f)
		match k:
			0:
				for s in 3:
					BuildKit.box(f, Vector3(0.012, 0.6, 1.0), Vector3(0, -0.3 - s * 0.6, 0.0), PlaceDetail.col((cols[0] as Array)[s] as Color, 0.9), false)
			1:
				for r in 6:
					for q in 3:
						var bl := (r + q) % 2 == 0
						BuildKit.box(f, Vector3(0.012, 0.3, 0.33), Vector3(0, -0.15 - r * 0.3, -0.33 + q * 0.33), PlaceDetail.col(Color(0.1, 0.45, 0.8) if bl else Color(0.96, 0.96, 0.95), 0.9), false, Vector3(25, 0, 0))
			2:
				BuildKit.box(f, Vector3(0.012, 1.8, 1.0), Vector3(0, -0.9, 0), PlaceDetail.col(Color(0.1, 0.3, 0.6), 0.9), false)
				BuildKit.box(f, Vector3(0.014, 0.25, 0.25), Vector3(0, -0.6, 0), PlaceDetail.col(Color(0.9, 0.78, 0.2), 0.6), false, Vector3(45, 0, 0))
		# Fahnenseil klappert am Mast
		PlaceDetail.cable(root, p + Vector3(0.05, 7.0, 0), p + Vector3(0.05, 1.0, 0), 0.0, 0.004, Color(0.85, 0.85, 0.82))


# --- Zelte, Fahrzeuge, Sandsäcke, Spuren -----------------------------------------------------------

## Lagerplatz hinter dem Häuschen: Schotter, Bauzaun rundum (ohne Planen, Tor offen), Biertischgarnitur mit
## halb gegessener Brotzeit und Kartenspiel, leerer Hundezwinger (Tür offen, Napf umgekippt), Wasserpaletten unter
## Plane, Kistenstapel, Waschtisch mit Kanister, Wäscheleine zwischen den Zelten.
static func _camp(root: Node3D) -> void:
	var gravel := PlaceKit.mat("gravel")
	# Schotterflächen (4-m-Platten, leicht versetzt) – Lager, Weg zum Häuschen, unter dem Aggregat
	var gx := 8.0
	while gx < 27.0:
		var gz := -13.0
		while gz < 11.0:
			var p := Vector3(gx + 2.0, 0, gz + 2.0)
			p.y = _g(root, p.x, p.z) + 0.02
			BuildKit.box(root, Vector3(4.05, 0.05, 4.05), p, gravel, false)
			gz += 4.0
		gx += 4.0
	for k in 3:
		var p := Vector3(road_x(root, 0.0) + LANE_W + 0.8 + k * 1.8, 0, 2.2)
		p.y = _g(root, p.x, p.z) + 0.02
		BuildKit.box(root, Vector3(1.85, 0.05, 2.6), p, gravel, false)
	# Bauzaun ums Lager (Tor zur Straße offen)
	var pts := [Vector2(9.0, -14.0), Vector2(28.0, -14.0), Vector2(28.0, 11.5), Vector2(9.0, 11.5)]
	for i in 3:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var n := int(a.distance_to(b) / 3.45)
		for k in n:
			var pa := a.lerp(b, float(k) / n)
			var pb := a.lerp(b, float(k + 1) / n)
			if i == 1 and k == n - 2:
				continue   # Lücke an der Ostseite: dort ging jemand in den Wald
			_fence_panel(root, Vector3(pa.x, 0, pa.y), Vector3(pb.x, 0, pb.y), i == 2 and k == 1, 1.0, 1)
	# Biertischgarnitur zwischen den Zelten
	var tb := Node3D.new()
	tb.name = "BeerTable"
	tb.position = PlaceKit.on_ground(root, 20.5, 2.6, 0.04)
	tb.rotation_degrees.y = 12.0
	root.add_child(tb)
	var wood := PlaceKit.mat("table")
	var leg := PlaceDetail.col(Color(0.2, 0.2, 0.21), 0.5, 0.6)
	BuildKit.box(tb, Vector3(2.2, 0.035, 0.5), Vector3(0, 0.76, 0), wood, true)
	for sx: float in [-0.85, 0.85]:
		BuildKit.box(tb, Vector3(0.04, 0.74, 0.42), Vector3(sx, 0.37, 0), leg, false, Vector3(0, 0, 0))
	for sz: float in [-0.6, 0.6]:
		BuildKit.box(tb, Vector3(2.2, 0.035, 0.25), Vector3(0, 0.46, sz), wood, false)
		for sx: float in [-0.85, 0.85]:
			BuildKit.box(tb, Vector3(0.04, 0.45, 0.2), Vector3(sx, 0.225, sz), leg, false)
	# Brotzeit: Teller, Brezen-Reste, Thermoskanne, umgekippter Becher, Kartenspiel
	var plate := PlaceDetail.col(Color(0.92, 0.92, 0.9), 0.4)
	for k in 2:
		VehicleModel.prop(tb, "plate", Vector3(-0.6 + k * 0.9, 0.778, 0.05), k * 2.0)
		BuildKit.box(tb, Vector3(0.12, 0.03, 0.06), Vector3(-0.6 + k * 0.9, 0.81, 0.05), PlaceDetail.col(Color(0.55, 0.32, 0.12), 0.6), false, Vector3(0, k * 40.0, 0))
	BuildKit.cylinder(tb, 0.045, 0.3, Vector3(0.4, 0.93, -0.12), PlaceDetail.col(Color(0.15, 0.3, 0.2), 0.4, 0.4), false, Vector3.ZERO, -1.0, 12)
	VehicleModel.prop(tb, "beer_mug", Vector3(-0.95, 0.778, -0.08), 1.1)
	VehicleModel.prop(tb, "beer_bottle", Vector3(0.62, 0.778, -0.12), 0.4)
	for k in 9:
		BuildKit.box(tb, Vector3(0.06, 0.002, 0.09), Vector3(-0.15 + (k % 3) * 0.08 + k * 0.01, 0.78 + k * 0.001, -0.1 + (k / 3) * 0.04), PlaceDetail.col(Color(0.95, 0.95, 0.93) if k % 4 else Color(0.75, 0.1, 0.1), 0.6), false, Vector3(0, k * 23.0, 0))
	# Hundezwinger, leer, Tür offen, Napf umgekippt
	var kn := Node3D.new()
	kn.name = "Kennel"
	kn.position = PlaceKit.on_ground(root, 25.5, -9.5)
	root.add_child(kn)
	var bars := PlaceDetail.col(Color(0.55, 0.56, 0.55), 0.4, 0.7)
	BuildKit.box(kn, Vector3(2.0, 0.08, 3.0), Vector3(0, 0.04, 0), PlaceKit.mat("concrete"), true)
	for side: Array in [[Vector3(-1.0, 0, 0), 90.0, 3.0], [Vector3(1.0, 0, 0), 90.0, 3.0], [Vector3(0, 0, -1.5), 0.0, 2.0]]:
		var w := Node3D.new()
		w.position = side[0]
		w.rotation_degrees.y = side[1]
		kn.add_child(w)
		var len := float(side[2])
		for k in int(len / 0.12):
			BuildKit.cylinder(w, 0.01, 1.8, Vector3(-len * 0.5 + 0.06 + k * 0.12, 0.98, 0), bars, false, Vector3.ZERO, -1.0, 5)
		for y: float in [0.1, 1.86]:
			BuildKit.cylinder(w, 0.02, len, Vector3(0, y, 0), bars, false, Vector3(0, 0, 90), -1.0, 6)
		BuildKit.collider_box(w, Vector3(len, 1.9, 0.08), Vector3(0, 0.95, 0))
	var door := Node3D.new()
	door.position = Vector3(-1.0, 0, 1.5)
	door.rotation_degrees.y = -110.0
	kn.add_child(door)
	for k in 8:
		BuildKit.cylinder(door, 0.01, 1.8, Vector3(0.06 + k * 0.12, 0.98, 0), bars, false, Vector3.ZERO, -1.0, 5)
	BuildKit.box(kn, Vector3(0.8, 0.6, 0.9), Vector3(0.45, 0.38, -1.0), PlaceKit.mat("wood_old"), false)
	BuildKit.cylinder(kn, 0.12, 0.06, Vector3(-0.3, 0.14, 0.4), PlaceDetail.col(Color(0.65, 0.66, 0.66), 0.3, 0.8), false, Vector3(0, 0, 70), 0.09, 12)
	PlaceDetail.cable(kn, Vector3(0.95, 1.0, -1.4), Vector3(0.2, 0.09, 0.9), 0.05, 0.012, Color(0.55, 0.15, 0.1))
	PlaceDetail.sign(kn, "DIENSTHUND
ARKO", Vector3(1.03, 1.5, -0.6), Vector2(0.4, 0.22), 90.0, Color(0.92, 0.92, 0.88), Color(0.1, 0.3, 0.15), 22)
	# Wasserpaletten unter Plane, Kistenstapel
	for k in 2:
		var pp := PlaceKit.on_ground(root, 11.5 + k * 1.3, 9.4)
		PlaceDetail.pallet(root, pp, 0.0)
		for r in 2:
			for c in 3:
				BuildKit.box(root, Vector3(0.38, 0.32, 0.27), pp + Vector3(-0.4 + c * 0.4, 0.3 + r * 0.33, 0), PlaceDetail.col(Color(0.75, 0.85, 0.95), 0.2), false)
	# Plane liegt auf den Kanistern und hängt an den Seiten herunter (Christian 24.12.: „Fliegende Abdeckungen“ – war ein schwebendes Brett)
	PlaceDetail.tarp(root, PlaceKit.on_ground(root, 12.15, 9.4, 0.8), Vector2(2.5, 0.3), 0.36, SnowCover.register(PlaceDetail.col(Color(0.2, 0.32, 0.55), 0.7)))
	for k in 4:
		PlaceDetail.crate(root, PlaceKit.on_ground(root, 9.8 + (k % 2) * 0.7, -12.0, (k / 2) * 0.45), Vector3(0.65, 0.45, 0.45), k * 9.0)
	# Waschtisch mit Kanister und Spiegel
	var ws := PlaceKit.on_ground(root, 19.0, 9.8)
	PlaceDetail.table(root, ws, Vector3(1.2, 0.85, 0.5), "table")
	BuildKit.box(root, Vector3(0.3, 0.38, 0.2), ws + Vector3(-0.35, 1.04, 0), PlaceDetail.col(Color(0.15, 0.4, 0.75), 0.4), false)
	BuildKit.cylinder(root, 0.17, 0.08, ws + Vector3(0.25, 0.9, 0), PlaceDetail.col(Color(0.7, 0.72, 0.72), 0.3, 0.7), false, Vector3.ZERO, 0.2, 14)
	BuildKit.box(root, Vector3(0.3, 0.4, 0.01), ws + Vector3(0.1, 1.55, -0.24), PlaceDetail.col(Color(0.7, 0.75, 0.78), 0.05, 0.9), false)
	BuildKit.box(root, Vector3(0.04, 1.0, 0.04), ws + Vector3(0.1, 1.2, -0.27), PlaceKit.mat("metal"), false)
	# Wäscheleine zwischen den Zelten mit Socken und Hemd
	var la := PlaceKit.on_ground(root, 18.8, 3.8, 1.7)
	var lb := PlaceKit.on_ground(root, 22.2, 5.6, 1.7)
	for e: Vector3 in [la, lb]:
		BuildKit.cylinder(root, 0.03, 1.7, e - Vector3(0, 0.85, 0), PlaceKit.mat("wood_old"), false, Vector3.ZERO, -1.0, 6)
	PlaceDetail.cable(root, la, lb, 0.15, 0.004, Color(0.85, 0.85, 0.8))
	for k in 3:
		var t := 0.25 + k * 0.25
		var q := la.lerp(lb, t) - Vector3(0, 0.15 * sin(t * PI) + 0.18, 0)
		BuildKit.box(root, Vector3(0.3 if k != 1 else 0.6, 0.35 if k != 1 else 0.55, 0.01), q, PlaceDetail.col([Color(0.2, 0.25, 0.2), Color(0.55, 0.65, 0.75), Color(0.25, 0.25, 0.3)][k] as Color, 0.9), false, Vector3(0, rad_to_deg(atan2(lb.x - la.x, lb.z - la.z)) + 90.0, 0))


## Mannschaftszelte (Namen Tent1/Tent2 bleiben – Funde und Notizen gehören zum Spielstand)
static func _tents(root: Node3D) -> void:
	var olive := PlaceKit.mat("olive")
	var spots := [Vector3(16.5, 0, -1.0), Vector3(23.5, 0, 6.5)]
	for t in 2:
		var sp: Vector3 = spots[t]
		var tent := Node3D.new()
		tent.name = "Tent%d" % (t + 1)
		tent.position = PlaceKit.on_ground(root, sp.x, sp.z)
		tent.rotation_degrees.y = -90.0
		root.add_child(tent)
		PlacesDay._army_tent(tent)
		if t == 0:
			BuildKit.box(tent, Vector3(1.6, 0.05, 0.8), Vector3(0, 0.75, -1.0), PlaceKit.mat("wood"), true)
			for lx: float in [-0.7, 0.7]:
				BuildKit.box(tent, Vector3(0.05, 0.73, 0.7), Vector3(lx, 0.365, -1.0), PlaceKit.mat("metal"), false)
			PlaceKit.note(tent, "kontrollpunkt_funk", Vector3(-0.3, 0.78, -1.0))
			BuildKit.box(tent, Vector3(0.4, 0.3, 0.3), Vector3(0.4, 0.92, -1.1), PlaceKit.mat("steel_dark"), false)
			PlaceKit.loot(tent, "Rations", "ration", 4, Vector3(-0.8, 0.0, 1.0), "box", 1)
			PlaceKit.loot(tent, "Medkits", "medkit", 2, Vector3(0.8, 0.0, 1.2), "medkit")
			PlaceDetail.sign(tent, "FUNKPLAN\nKanal 4 · Mauth\nKanal 7 · Finsterau\nKanal 9 · Ilse (Lusen)", Vector3(0, 1.3, -2.44), Vector2(0.9, 0.6), 0.0, Color(0.88, 0.9, 0.82), Color(0.15, 0.25, 0.15), 26)
		else:
			PlaceKit.loot(tent, "Water", "water", 2, Vector3(0.0, 0.0, 0.8), "bottles")
			PlaceKit.loot(tent, "Fuel", "fuel_can", 1, Vector3(-0.9, 0.0, -1.2), "canister")
			# Wolldecken der Grenzpolizei (Stoff, Christian 12.12.)
			PlaceKit.loot(tent, "Blankets", "cloth", 4, Vector3(1.0, 0.3, 0.7), "cloth", 2)
			for k in 4:
				BuildKit.box(tent, Vector3(0.7, 0.3, 1.8), Vector3(-1.0 + (k % 2) * 2.0, 0.15, -1.5 + (k / 2) * 2.2), olive, false)
		# Feldbetten, Lampe, Kiste
		for b in 2:
			var cot := Node3D.new()
			cot.position = Vector3(-0.9 + b * 1.8, 0, 0.8 if t == 0 else -0.2)
			tent.add_child(cot)
			BuildKit.box(cot, Vector3(0.7, 0.04, 1.9), Vector3(0, 0.42, 0), olive, false)
			for sz: float in [-0.85, 0.85]:
				BuildKit.box(cot, Vector3(0.75, 0.42, 0.04), Vector3(0, 0.21, sz), PlaceKit.mat("metal"), false)
			BuildKit.box(cot, Vector3(0.6, 0.08, 0.5), Vector3(0, 0.48, -0.6), PlaceKit.mat("cloth"), false)
			# zerwühlter Schlafsack
			BuildKit.box(cot, Vector3(0.62, 0.1, 1.2), Vector3(0.02, 0.5, 0.25), PlaceDetail.col(Color(0.2, 0.25, 0.18), 0.9), false, Vector3(0, 6, 3))
		PlaceDetail.lamp(tent, Vector3(0, 1.9, 0), "hanging", false, 0.0, Color(1.0, 0.85, 0.6), 1.2, 7.0, 0.42)
		PlaceDetail.crate(tent, Vector3(1.3, 0, -2.0), Vector3(0.6, 0.4, 0.4), 10.0)
		# Stiefel vor dem Eingang
		for k in 2:
			BuildKit.box(tent, Vector3(0.11, 0.22, 0.28), Vector3(-0.3 + k * 0.16, 0.11, 2.8), PlaceDetail.col(Color(0.08, 0.07, 0.06), 0.6), false, Vector3(0, k * 14.0, 0))


static func _vehicles(root: Node3D) -> void:
	# Polizeiwagen am Straßenrand, Fahrertür offen gelassen (Christians Modell)
	var car := Node3D.new()
	car.name = "PoliceCar"
	var cz := 10.5
	# Christian 24.12.: die Leitbaken standen im Auto – es parkt jetzt neben der Spur statt darin
	car.position = PlaceKit.on_ground(root, road_x(root, cz) - LANE_W - 1.28, cz, 0.0)
	car.rotation_degrees.y = 8.0
	root.add_child(car)
	VehicleModel.settle(car, "police_car", func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z))
	VehicleModel.build(car, "police_car")
	var csz := VehicleModel.size("police_car")
	BuildKit.collider_box(car, Vector3(csz.x * 0.85, csz.y * 0.9, csz.z * 0.97), Vector3(0, csz.y * 0.45, 0))
	# Umgekippter Militär-LKW (abseits, auf der Seite im Graben)
	var truck := Node3D.new()
	truck.name = "ArmyTruck"
	truck.position = PlaceKit.on_ground(root, road_x(root, 15.0) - LANE_W - 9.0, 15.0, 0.0)
	truck.rotation_degrees = Vector3(0, 70, 0)
	root.add_child(truck)
	var tsz := VehicleModel.size("army_truck")
	var lay := Node3D.new()
	lay.rotation_degrees.z = 86.0
	lay.position = Vector3(0, tsz.x * 0.5 - 0.05, 0)
	truck.add_child(lay)
	var tm := VehicleModel.build(lay, "army_truck")
	tm.position.y = -tsz.y * 0.5
	BuildKit.collider_box(truck, Vector3(tsz.y * 0.95, tsz.x * 0.95, tsz.z * 0.96), Vector3(0, tsz.x * 0.475, 0))


## Sandsackstellungen (U-Form) vor dem Häuschen und an der Nordseite
static func _sandbags(root: Node3D) -> void:
	var bag := BuildKit.tex_mat("fabric", 0.4, Color(0.9, 0.82, 0.6))
	var spots := [[Vector3(road_x(root, -14.0) - LANE_W - 2.2, 0, -14.0), 0.0], [Vector3(road_x(root, 7.0) + LANE_W + 5.5, 0, 7.0), 180.0]]
	for s: Array in spots:
		var c: Vector3 = s[0]
		var n := Node3D.new()
		n.position = Vector3(c.x, _g(root, c.x, c.z), c.z)
		n.rotation_degrees.y = s[1]
		root.add_child(n)
		var pts: Array[Vector3] = []
		for k in 5:
			pts.append(Vector3(-1.6 + k * 0.8, 0, -1.0))
		for k in 2:
			pts.append(Vector3(-1.9, 0, -0.3 + k * 0.75))
			pts.append(Vector3(1.9, 0, -0.3 + k * 0.75))
		for p: Vector3 in pts:
			var side := absf(p.x) > 1.8
			for row in 3:
				BuildKit.box(n, Vector3(0.75 if not side else 0.42, 0.24, 0.42 if not side else 0.75), p + Vector3((row % 2) * 0.12, 0.13 + row * 0.24, 0), bag, false, Vector3(0, (row * 7) % 11 - 5, 2 * (row % 2) - 1))
		BuildKit.collider_box(n, Vector3(4.0, 0.75, 0.45), Vector3(0, 0.37, -1.0))
		for sx: float in [-1.0, 1.0]:
			BuildKit.collider_box(n, Vector3(0.45, 0.75, 1.4), Vector3(sx * 1.9, 0.37, 0.05))


## Was in Eile liegen blieb: Mütze, Taschenlampe (brennt noch, zeigt in den Wald), Absperrband, Papiere, Funkgerät,
## Fußspuren, die in den Wald führen; Laub und Zettel überall.
static func _traces(root: Node3D) -> void:
	# Dienstmütze auf der Fahrbahn
	var mz := 1.8
	var mp := Vector3(road_x(root, mz) - 1.4, 0, mz)
	mp.y = _g(root, mp.x, mp.z) + 0.1
	BuildKit.cylinder(root, 0.13, 0.08, mp + Vector3(0, 0.04, 0), PlaceDetail.col(Color(0.1, 0.25, 0.4), 0.7), false, Vector3(0, 0, 8), 0.14, 14)
	BuildKit.box(root, Vector3(0.18, 0.012, 0.1), mp + Vector3(0, 0.005, 0.12), PlaceDetail.col(Color(0.05, 0.05, 0.05), 0.3), false)
	# Taschenlampe am Waldrand, leuchtet noch schwach in den Wald (Richtung -x)
	var fp := Vector3(road_x(root, -2.0) - LANE_W - 10.0, 0, -2.0)
	fp.y = _g(root, fp.x, fp.z) + 0.05
	var fl := Node3D.new()
	fl.name = "DroppedTorch"
	fl.position = fp
	fl.rotation_degrees = Vector3(0, -80, 90)
	root.add_child(fl)
	BuildKit.cylinder(fl, 0.025, 0.24, Vector3.ZERO, PlaceDetail.col(Color(0.08, 0.08, 0.08), 0.4, 0.5), false, Vector3.ZERO, -1.0, 10)
	BuildKit.cylinder(fl, 0.035, 0.05, Vector3(0, 0.14, 0), PlaceDetail.col(Color(0.08, 0.08, 0.08), 0.4, 0.5), false, Vector3.ZERO, -1.0, 10)
	BuildKit.cylinder(fl, 0.03, 0.005, Vector3(0, 0.167, 0), BuildKit.emissive_mat(Color(1.0, 0.92, 0.75), 1.5), false, Vector3.ZERO, -1.0, 10)
	var beam := SpotLight3D.new()
	beam.light_color = Color(1.0, 0.9, 0.7)
	beam.light_energy = 1.2
	beam.spot_range = 9.0
	beam.spot_angle = 20.0
	beam.shadow_enabled = false
	beam.light_volumetric_fog_energy = 0.0
	beam.position = Vector3(0, 0.17, 0)
	beam.rotation_degrees = Vector3(90, 0, 0)
	fl.add_child(beam)
	# Handfunkgerät daneben
	BuildKit.box(root, Vector3(0.06, 0.03, 0.18), fp + Vector3(0.5, 0.0, 0.3), PlaceDetail.col(Color(0.08, 0.08, 0.08), 0.5), false, Vector3(0, 30, 0))
	BuildKit.cylinder(root, 0.006, 0.12, fp + Vector3(0.52, 0.0, 0.42), PlaceDetail.col(Color(0.05, 0.05, 0.05), 0.5), false, Vector3(90, 30, 0), -1.0, 6)
	# Absperrband zwischen Bake und Lichtmast, abgerissen, flattert
	var a := Vector3(road_x(root, -5.5) - LANE_W - 0.8, 0, -5.5)
	var b := a + Vector3(-4.0, 0, 1.5)
	a.y = _g(root, a.x, a.z) + 0.9
	b.y = _g(root, b.x, b.z) + 0.1
	PlaceDetail.cable(root, a, b, 0.25, 0.012, Color(0.9, 0.1, 0.08))
	BuildKit.cylinder(root, 0.03, 1.0, Vector3(a.x, a.y - 0.45, a.z), PlaceDetail.col(Color(0.9, 0.9, 0.88), 0.5), false, Vector3.ZERO, -1.0, 6)
	# Laub, Zettel, Zweige
	PlaceDetail.litter(root, Vector3(0, 0, 0), 16.0, 4545, 90, ["leaf", "leaf", "paper", "twig", "paper"], func(x: float, z: float) -> float: return _floor(root, x, z))
