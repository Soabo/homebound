class_name WetterwarteRachel
extends RefCounted
## Wetterstation am Rachel (Christian 14.12.2026: „neu und mit Liebe gestalten“). Die Wetterwarte auf dem höchsten Gipfel:
## Stationshaus aus Granit mit Holzaufbau und Beobachtungsturm (Windmesser dreht, Windfahne, Wolkenhöhenmesser), innen
## Schreibtisch mit Wetterbuch (Notiz wetter_log) und Wanderkarte (Fund Map), Barograph, Thermograph, Funkgerät, Kanonenofen,
## Pritsche, Ordner, Wetterkarten. Messgarten mit Wetterhütte, Regenmesser, Schneepegel, Sonnenscheinautograph (Glaskugel),
## Erdthermometern. Münzfernrohr (Inspect „Telescope“, zeigt die Talverwandlung), stillgelegte Radarstation mit zwei Kuppeln
## (Radome_0 mit Schild und verschweißter Tür „RadarDoor“, Radome_1 hinter Zaun), Gittermast, Aggregathütte, Solarpaneele,
## gelbe Wegweiser, Gipfelkreuz auf Granitblöcken mit Bank und Gipfelbuch (Stefanies Spur stef_gipfelbuch).
## Lokal: Gipfelfläche eben bis etwa ±13 m, nach Westen fällt der Hang steil ab.


static func build(root: Node3D) -> void:
	var h := _station(root, Vector3(-3.0, 0, 1.0))
	_station_inside(h)
	_tower(root, Vector3(2.4, 0, -0.6))
	_instruments(root, Vector3(2.6, 0, 6.6))
	_telescope(root, Vector3(-12.0, 0, 5.0))
	_radar(root)
	_utilities(root)
	_summit(root)
	PlaceDetail.litter(root, Vector3.ZERO, 12.0, 1453, 50, ["stone", "stone", "twig"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z) + 0.02)


static func _g(root: Node3D, x: float, z: float) -> float:
	return PlaceKit.ground(root, x, z)


# --- Stationshaus -------------------------------------------------------------------------------------

const HX := 3.5
const HZ := 2.5
const H := 2.7


## Stationshaus: Granitmauern, Satteldach aus Blech, Holzverschalung im Giebel, Fenster mit Läden, Tür (offen),
## Windfang, Schild „Wetterwarte Großer Rachel“.
static func _station(root: Node3D, at: Vector3) -> Node3D:
	var h := Node3D.new()
	h.name = "Station"
	h.position = PlaceKit.on_ground(root, at.x, at.z, 0.12)
	root.add_child(h)
	var stone := PlaceKit.mat("stone")
	var t := 0.4
	BuildKit.box(h, Vector3(HX * 2.0 + 0.4, 1.4, HZ * 2.0 + 0.4), Vector3(0, -0.7, 0), PlaceKit.mat("stone_dark"), true)
	BuildKit.box(h, Vector3(HX * 2.0 - 0.6, 0.05, HZ * 2.0 - 0.6), Vector3(0, 0.025, 0), PlaceKit.mat("wood_h"), false)
	var fr := [Vector4(1.6, 1.0, 0.9, 2.0), Vector4(4.0, 1.0, 0.0, 2.1), Vector4(5.9, 1.0, 0.9, 2.0)]
	var bk := [Vector4(2.2, 1.0, 1.0, 2.0), Vector4(5.0, 1.0, 1.0, 2.0)]
	var sd := [Vector4(2.5, 0.9, 1.0, 2.0)]
	var walls := {
		"Front": [BuildKit.wall(h, Vector2(-HX, HZ), Vector2(HX, HZ), 0.0, H, t, stone, fr, "Front"), fr],
		"Back": [BuildKit.wall(h, Vector2(HX, -HZ), Vector2(-HX, -HZ), 0.0, H, t, stone, bk, "Back"), bk],
		"Left": [BuildKit.wall(h, Vector2(-HX, -HZ), Vector2(-HX, HZ), 0.0, H, t, stone, sd, "Left"), sd],
		"Right": [BuildKit.wall(h, Vector2(HX, HZ), Vector2(HX, -HZ), 0.0, H, t, stone, [], "Right"), []],
	}
	var green := PlaceDetail.col(Color(0.16, 0.3, 0.22), 0.7)
	for key: String in walls:
		var w: Node3D = walls[key][0]
		for o: Vector4 in walls[key][1]:
			if o.z > 0.01:
				PlaceDetail.window(w, Vector3(o.x, o.z, 0), 0.0, o.y, o.w - o.z, t, "rect", Color(0.42, 0.48, 0.5, 0.4), "furn", 1, false, "stone")
				for s: float in [-1.0, 1.0]:
					BuildKit.box(w, Vector3(o.y * 0.5, o.w - o.z, 0.04), Vector3(o.x + s * (o.y * 0.75 + 0.03), (o.z + o.w) * 0.5, t * 0.5 + 0.03), green, false)
			else:
				PlaceDetail.door(w, Vector3(o.x, 0, -t * 0.25), 0.0, 0.96, 2.06, "plank", 55.0, false, "cabinet")
	# Dach: Blech, Giebel verschalt, kleiner Kamin
	var roof := PlaceKit.mat("tin")
	var rise := 1.6
	var ang := rad_to_deg(atan2(rise, HZ))
	var slope := sqrt(HZ * HZ + rise * rise) + 0.6
	for sz: float in [-1.0, 1.0]:
		BuildKit.box(h, Vector3(HX * 2.0 + 0.9, 0.1, slope), Vector3(0, H + rise * 0.5 + 0.05, sz * (HZ * 0.5 + 0.2)), roof, true, Vector3(sz * ang, 0, 0))
	for sx: float in [-1.0, 1.0]:
		BuildKit.gable(h, HZ * 2.0, rise, 0.2, Vector3(sx * (HX - 0.1), H, 0), 90.0, PlaceKit.mat("wood_old"))
	BuildKit.box(h, Vector3(HX * 2.0 + 1.0, 0.1, 0.2), Vector3(0, H + rise + 0.07, 0), PlaceKit.mat("metal"), false)
	BuildKit.box(h, Vector3(0.45, 1.6, 0.45), Vector3(-2.2, H + rise * 0.6, -0.9), stone, false)
	BuildKit.cylinder(h, 0.12, 0.6, Vector3(-2.2, H + rise * 0.6 + 1.1, -0.9), PlaceKit.mat("rust"), false, Vector3.ZERO, -1.0, 10)
	# Windfang vor der Tür, Schild
	var porch := PlaceKit.mat("wood_old")
	BuildKit.box(h, Vector3(1.8, 0.08, 1.0), Vector3(0.5, 2.31, HZ + 0.95), PlaceKit.mat("tin"), false, Vector3(9, 0, 0))   # fällt nach vorn ab
	for sx: float in [-0.35, 1.35]:
		BuildKit.box(h, Vector3(0.1, 2.75, 0.1), Vector3(sx, 0.87, HZ + 1.3), porch, true)
	BuildKit.box(h, Vector3(1.8, 0.16, 0.8), Vector3(0.5, -0.06, HZ + 0.65), PlaceKit.mat("stone"), true)
	var sign := PlaceDetail.sign(h, "WETTERWARTE\nGROSSER RACHEL · 1453 m", Vector3(-2.2, 2.35, HZ + t * 0.5 + 0.02), Vector2(2.0, 0.5), 0.0, Color(0.95, 0.95, 0.92), Color(0.12, 0.2, 0.32), 72)
	var _u := sign
	PlaceDetail.lamp(h, Vector3(1.3, 2.2, HZ + t * 0.5), "cage", false)
	# Holzstoß an der Rückwand, Schneeschuhe neben der Tür
	for row in 5:
		for k in 10:
			PlaceDetail.log_piece(h, 0.08, 0.4, Vector3(-2.5 + k * 0.18 + (row % 2) * 0.09, 0.12 + row * 0.15, -HZ - 0.4), Vector3(90, 0, 0))
	for k in 2:
		var sh := Node3D.new()
		sh.position = Vector3(1.9 + k * 0.32, 0.5, HZ + t * 0.5 + 0.06)
		sh.rotation_degrees = Vector3(-8, 0, 6 - k * 12)
		h.add_child(sh)
		HandKit.tube(sh, HandKit.arc(Vector3.ZERO, 0.14, 0, 360, 14, Vector3.RIGHT, Vector3.UP, 0.42), 0.012, PlaceDetail.col(Color(0.3, 0.2, 0.12), 0.7), 5, Vector3(0, 0, 1))
		BuildKit.box(sh, Vector3(0.22, 0.5, 0.01), Vector3(0, 0, 0), PlaceDetail.col(Color(0.15, 0.12, 0.1), 0.9), false)
	return h


## Innen: Arbeitsplatz am Fenster (Wetterbuch, Wanderkarte), Barograph und
## Thermograph mit Schreibtrommeln, Funkgerät, Kanonenofen mit Rohr, Pritsche mit Wolldecke, Ordnerregal, Wetterkarten,
## Thermometer, Fernglas am Haken, Lampe.
static func _station_inside(h: Node3D) -> void:
	var dark := PlaceDetail.col(Color(0.12, 0.12, 0.12), 0.5)
	var white := PlaceDetail.col(Color(0.93, 0.93, 0.9), 0.6)
	var dp := Vector3(-1.6, 0.04, -HZ + 0.65)
	PlaceDetail.table(h, dp, Vector3(2.4, 0.76, 0.8), "table")
	PlaceKit.loot(h, "Map", "hiking_map", 1, dp + Vector3(-0.6, 0.78, 0.05), "paper")
	PlaceKit.note(h, "wetter_log", dp + Vector3(0.3, 0.78, 0.05))
	BuildKit.box(h, Vector3(0.36, 0.05, 0.5), dp + Vector3(0.3, 0.785, 0.05), PlaceDetail.col(Color(0.2, 0.3, 0.2), 0.8), false, Vector3(0, -8, 0))
	PlaceDetail.chair(h, dp + Vector3(0, 0, 0.75), 180.0, "furn")
	# Barograph + Thermograph mit Schreibtrommeln
	for k in 2:
		var b := Node3D.new()
		b.position = Vector3(dp.x + 1.0, dp.y + 0.76, dp.z - 0.15 + k * 0.35)
		h.add_child(b)
		BuildKit.box(b, Vector3(0.38, 0.1, 0.22), Vector3(0, 0.05, 0), PlaceKit.mat("furn"), false)
		BuildKit.cylinder(b, 0.06, 0.12, Vector3(-0.08, 0.17, 0), white, false, Vector3.ZERO, -1.0, 12)
		BuildKit.box(b, Vector3(0.16, 0.01, 0.01), Vector3(0.04, 0.19, 0.02), dark, false, Vector3(0, 0, 8))
		BuildKit.box(b, Vector3(0.34, 0.2, 0.2), Vector3(0, 0.17, 0), PlaceKit.mat("glass"), false)
	# Funkgerät auf dem Fensterbrett-Regal, Thermometer an der Wand
	BuildKit.box(h, Vector3(1.2, 0.04, 0.3), Vector3(1.6, 1.1, -HZ + 0.4), PlaceKit.mat("furn"), false)
	BuildKit.box(h, Vector3(0.45, 0.2, 0.25), Vector3(1.6, 1.22, -HZ + 0.4), dark, false)
	var led := BuildKit.emissive_mat(Color(1.0, 0.6, 0.2), 0.0)
	BuildKit.box(h, Vector3(0.12, 0.04, 0.005), Vector3(1.5, 1.25, -HZ + 0.53), led, false).name = "RadioLed"
	var send := PlaceWork.add(h, "Sender", "wetter_funk", Vector3(1.6, 1.08, -HZ + 0.42), Vector3(0.6, 0.35, 0.4))
	var light_led := func() -> void:
		led.emission_energy_multiplier = 2.5 if send.is_done() else 0.0
	send.changed.connect(light_led)
	light_led.call()
	BuildKit.box(h, Vector3(0.06, 0.4, 0.02), Vector3(0.0, 1.5, -HZ + 0.21), white, false)
	BuildKit.box(h, Vector3(0.015, 0.25, 0.01), Vector3(0.0, 1.44, -HZ + 0.225), PlaceKit.mat("red"), false)
	# Kanonenofen mit Rohr zum Kamin
	var stove := Node3D.new()
	stove.position = Vector3(-2.2, 0.04, -0.9)
	h.add_child(stove)
	BuildKit.cylinder(stove, 0.25, 0.75, Vector3(0, 0.45, 0), dark, true, Vector3.ZERO, 0.22, 12)
	BuildKit.cylinder(stove, 0.07, H - 0.55, Vector3(0, 0.8 + (H - 0.55) * 0.5, 0), dark, false, Vector3.ZERO, -1.0, 8)
	for k in 3:
		BuildKit.cylinder(stove, 0.03, 0.1, Vector3(cos(k * 2.1) * 0.18, 0.05, sin(k * 2.1) * 0.18), dark, false, Vector3.ZERO, -1.0, 6)
	# Pritsche mit Wolldecke
	BuildKit.box(h, Vector3(0.8, 0.4, 1.9), Vector3(2.6, 0.24, 0.9), PlaceKit.mat("furn"), true)
	BuildKit.box(h, Vector3(0.75, 0.1, 1.85), Vector3(2.6, 0.49, 0.9), PlaceKit.mat("cloth"), false)
	BuildKit.box(h, Vector3(0.78, 0.05, 1.0), Vector3(2.6, 0.56, 1.2), PlaceDetail.col(Color(0.45, 0.2, 0.15), 0.95), false, Vector3(0, 4, 2))
	# Ordnerregal mit Wetterbüchern seit 1951, Wetterkarten, Kalender
	PlaceDetail.shelf(h, Vector3(-3.05, 0.04, 1.2), 90.0, Vector3(1.4, 1.8, 0.35), 4, "cabinet")
	PlaceDetail.clutter(h, Vector3(-3.05, 0.5, 1.2), Vector2(0.3, 1.3), 1951, 10, ["binders", "books"])
	PlaceDetail.sign(h, "BAYERISCHER WALD\nRachel · Lusen · Grenzkamm", Vector3(-HX + 0.14, 1.6, -1.0), Vector2(1.0, 0.7), 90.0, Color(0.85, 0.88, 0.78), Color(0.15, 0.25, 0.15), 40)
	var chart := PlaceDetail.sign(h, "WETTERLAGE", Vector3(0.6, 1.65, HZ - 0.22), Vector2(0.8, 0.6), 180.0, Color(0.95, 0.95, 0.92), Color(0.1, 0.1, 0.1), 18)
	for k in 4:
		HandKit.tube(chart, HandKit.arc(Vector3(0.05 * k, -0.05, 0.012), 0.1 + k * 0.06, 200, 340, 10, Vector3.RIGHT, Vector3.UP), 0.004, PlaceDetail.col(Color(0.15, 0.3, 0.6), 0.6), 3, Vector3(0, 0, 1))
	PlaceDetail.lamp(h, Vector3(0, H - 0.05, 0), "hanging", false, 0.0, Color(1.0, 0.85, 0.6), 1.2, 7.0, 1.62)
	PlaceDetail.cobweb(h, Vector3(HX - 0.25, H - 0.05, -HZ + 0.25), Vector3(-1, 0, 0), Vector3(0, 0, 1), 0.35)
	PlaceKit.loot(h, "Food", "food", 2, Vector3(2.4, 0.06, -1.7), "cans")


# --- Beobachtungsturm -------------------------------------------------------------------------------

## Turm neben dem Haus: Granitsockel, Holzaufbau mit Fensterband, Plattform mit Geländer; obenauf Schalenkreuz-Windmesser
## (dreht), Windfahne, Wolkenhöhenmesser, Blitzableiter; Steigleiter außen.
static func _tower(root: Node3D, at: Vector3) -> void:
	var t := Node3D.new()
	t.name = "Tower"
	t.position = PlaceKit.on_ground(root, at.x, at.z)
	root.add_child(t)
	var stone := PlaceKit.mat("stone")
	var wood := PlaceKit.mat("wood_old")
	BuildKit.box(t, Vector3(3.0, 3.0, 3.0), Vector3(0, 1.5, 0), stone, true)
	BuildKit.box(t, Vector3(2.8, 2.4, 2.8), Vector3(0, 4.2, 0), PlaceKit.mat("wood_h"), true)
	for s in 4:
		var side := Node3D.new()
		side.rotation_degrees.y = s * 90.0
		t.add_child(side)
		BuildKit.box(side, Vector3(2.2, 0.8, 0.02), Vector3(0, 4.5, 1.41), PlaceDetail.col(Color(0.35, 0.42, 0.45, 0.6), 0.1, 0.3), false)
		for k in 3:
			BuildKit.box(side, Vector3(0.06, 0.85, 0.04), Vector3(-1.1 + k * 1.1, 4.5, 1.42), wood, false)
	var deck := 5.45
	BuildKit.box(t, Vector3(3.6, 0.15, 3.6), Vector3(0, deck, 0), wood, true)
	for s in 4:
		var side := Node3D.new()
		side.rotation_degrees.y = s * 90.0
		t.add_child(side)
		BuildKit.box(side, Vector3(3.6, 0.06, 0.06), Vector3(0, deck + 1.0, 1.77), PlaceKit.mat("metal"), false)
		for k in 7:
			BuildKit.box(side, Vector3(0.04, 1.0, 0.04), Vector3(-1.75 + k * 0.58, deck + 0.5, 1.77), PlaceKit.mat("metal"), false)
	# Steigleiter
	for k in 18:
		BuildKit.box(t, Vector3(0.5, 0.03, 0.03), Vector3(0.0, 0.3 + k * 0.3, -1.6), PlaceKit.mat("metal"), false)
	for sx: float in [-0.25, 0.25]:
		BuildKit.box(t, Vector3(0.04, 5.6, 0.04), Vector3(sx, 2.8, -1.6), PlaceKit.mat("metal"), false)
	# Mast mit Messgeräten
	BuildKit.cylinder(t, 0.05, 3.0, Vector3(0, deck + 1.5, 0), PlaceKit.mat("metal"), false, Vector3.ZERO, 0.035, 8)
	var cups := WorkSpinner.new()   # steht, bis die Messfühler ersetzt sind (PlaceWork, 23.12.)
	cups.name = "Anemometer"
	cups.work_id = "wetter_fuehler"
	cups.axis = Vector3.UP
	cups.speed = 3.9
	cups.position = Vector3(0, deck + 3.05, 0)
	t.add_child(cups)
	for k in 3:
		var a := TAU * k / 3.0
		BuildKit.box(cups, Vector3(0.6, 0.02, 0.02), Vector3(cos(a) * 0.3, 0, sin(a) * 0.3), PlaceKit.mat("metal"), false, Vector3(0, -rad_to_deg(a), 0))
		BuildKit.sphere(cups, 0.08, Vector3(cos(a) * 0.6, 0, sin(a) * 0.6), PlaceKit.mat("red"), Vector3(1, 1, 0.7), 8)
	var vane := Node3D.new()
	vane.position = Vector3(0, deck + 2.4, 0)
	vane.rotation_degrees.y = 40.0
	t.add_child(vane)
	BuildKit.box(vane, Vector3(1.0, 0.02, 0.02), Vector3(0, 0, 0), PlaceKit.mat("metal"), false)
	BuildKit.box(vane, Vector3(0.3, 0.25, 0.01), Vector3(-0.45, 0.05, 0), PlaceKit.mat("dark"), false)
	BuildKit.cylinder(vane, 0.04, 0.12, Vector3(0.55, 0, 0), PlaceKit.mat("dark"), false, Vector3(0, 0, 90), 0.0, 8)
	BuildKit.box(t, Vector3(0.5, 0.35, 0.4), Vector3(1.2, deck + 0.25, 1.2), PlaceDetail.col(Color(0.9, 0.9, 0.88), 0.4, 0.2), false)
	BuildKit.box(t, Vector3(0.3, 0.01, 0.3), Vector3(1.2, deck + 0.43, 1.2), PlaceDetail.col(Color(0.2, 0.25, 0.3), 0.1, 0.5), false)
	BuildKit.cylinder(t, 0.012, 1.5, Vector3(-1.5, deck + 0.75, -1.5), PlaceKit.mat("metal"), false, Vector3.ZERO, 0.004, 4)


# --- Messgarten -------------------------------------------------------------------------------------

## Niedriger Holzzaun um den Messgarten; Wetterhütte, Regenmesser, Schneepegel, Sonnenscheinautograph (Glaskugel auf Sockel),
## Erdthermometer, Ombrometer-Stand.
static func _instruments(root: Node3D, at: Vector3) -> void:
	var white := PlaceDetail.col(Color(0.93, 0.93, 0.9), 0.6)
	var wood := PlaceKit.mat("wood_old")
	var c := Vector2(at.x, at.z)
	var r := Rect2(c - Vector2(3.0, 2.5), Vector2(6.0, 5.0))
	for seg: Array in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(r.position.x + 1.4, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
		var a: Vector2 = seg[0]
		var b: Vector2 = seg[1]
		var d := b - a
		var n := int(d.length() / 1.2)
		for k in n + 1:
			var p := a + d * float(k) / n
			BuildKit.box(root, Vector3(0.08, 0.9, 0.08), Vector3(p.x, _g(root, p.x, p.y) + 0.45, p.y), wood, false)
		var m := (a + b) * 0.5
		BuildKit.box(root, Vector3(0.05, 0.08, d.length()), Vector3(m.x, _g(root, m.x, m.y) + 0.8, m.y), wood, false, Vector3(0, rad_to_deg(atan2(d.x, d.y)), 0))
	PlaceDetail.sign(root, "MESSFELD\nBitte nicht betreten", Vector3(r.end.x + 0.05, _g(root, r.end.x, c.y) + 1.0, c.y), Vector2(0.6, 0.3), 90.0, Color(0.95, 0.95, 0.92), Color(0.12, 0.2, 0.32), 56)
	# Wetterhütte (Knoten „Screen“)
	var sc := Node3D.new()
	sc.name = "Screen"
	sc.position = PlaceKit.on_ground(root, c.x - 1.5, c.y - 1.0)
	root.add_child(sc)
	for sx: float in [-0.35, 0.35]:
		for sz: float in [-0.3, 0.3]:
			BuildKit.box(sc, Vector3(0.06, 1.2, 0.06), Vector3(sx, 0.6, sz), white, false)
	BuildKit.box(sc, Vector3(0.8, 0.7, 0.7), Vector3(0, 1.55, 0), white, true)
	for k in 6:
		BuildKit.box(sc, Vector3(0.82, 0.02, 0.06), Vector3(0, 1.3 + k * 0.1, 0.36), white, false, Vector3(40, 0, 0))
	BuildKit.box(sc, Vector3(0.9, 0.05, 0.8), Vector3(0, 1.93, 0), white, false, Vector3(-6, 0, 0))
	BuildKit.box(sc, Vector3(0.5, 0.06, 0.25), Vector3(0, 0.95, 0.5), wood, false)   # Trittbrett
	# Instand setzen (Christian 23.12.): Messfühler hier, Funkgerät im Haus → Wetterbericht auf dem Tablet
	var work := PlaceWork.add(sc, "Sensors", "wetter_fuehler", Vector3(0, 1.15, 0.1), Vector3(1.0, 0.85, 0.95))
	var rime := Node3D.new()
	rime.name = "Rime"
	sc.add_child(rime)
	var frost := PlaceDetail.col(Color(0.88, 0.93, 0.97), 0.35)
	var rrng := RandomNumberGenerator.new()
	rrng.seed = 1453
	for k in 70:
		BuildKit.sphere(rime, rrng.randf_range(0.012, 0.034), Vector3(rrng.randf_range(-0.41, 0.41), 1.3 + (k % 6) * 0.1 + rrng.randf_range(-0.02, 0.03), 0.385), frost, Vector3(2.2, 0.8, 0.7), 6)
	for k in 14:
		BuildKit.sphere(rime, rrng.randf_range(0.03, 0.06), Vector3(rrng.randf_range(-0.42, 0.42), 1.945, 0.38 - rrng.randf() * 0.12), frost, Vector3(2.0, 0.5, 1.0), 6)
	for k in 9:
		BuildKit.cylinder(rime, 0.014, rrng.randf_range(0.1, 0.26), Vector3(-0.4 + k * 0.1, 1.86 - 0.08, 0.41), frost, false, Vector3(180, 0, 0), 0.001, 5)
	var show_rime := func() -> void:
		rime.visible = work.fault != ""
	work.changed.connect(show_rime)
	show_rime.call()
	# Regenmesser (Hellmann), Schneepegel, Sonnenscheinautograph, Erdthermometer
	var rg := PlaceKit.on_ground(root, c.x + 1.5, c.y - 1.5)
	BuildKit.box(root, Vector3(0.08, 1.0, 0.08), rg + Vector3(0, 0.5, 0), PlaceKit.mat("metal"), false)
	BuildKit.cylinder(root, 0.1, 0.35, rg + Vector3(0, 1.15, 0), PlaceKit.mat("metal"), false, Vector3.ZERO, 0.08, 12)
	var sp := PlaceKit.on_ground(root, c.x + 2.5, c.y + 1.5)
	BuildKit.box(root, Vector3(0.1, 3.0, 0.1), sp + Vector3(0, 1.5, 0), PlaceDetail.col(Color(0.9, 0.3, 0.1), 0.6), false)
	for k in 15:
		BuildKit.box(root, Vector3(0.11, 0.02, 0.11), sp + Vector3(0, 0.2 + k * 0.2, 0), PlaceDetail.col(Color(0.05, 0.05, 0.05)), false)
	var sun := PlaceKit.on_ground(root, c.x, c.y + 1.2)
	BuildKit.cylinder(root, 0.18, 1.1, sun + Vector3(0, 0.55, 0), PlaceKit.mat("concrete"), true, Vector3.ZERO, -1.0, 12)
	BuildKit.box(root, Vector3(0.32, 0.06, 0.32), sun + Vector3(0, 1.13, 0), PlaceKit.mat("metal"), false)
	var glass := BuildKit.glass_mat().duplicate() as StandardMaterial3D
	glass.albedo_color = Color(0.85, 0.92, 0.95, 0.4)
	glass.metallic_specular = 1.0
	BuildKit.sphere(root, 0.1, sun + Vector3(0, 1.28, 0), glass, Vector3.ONE, 14)
	HandKit.tube(root, HandKit.arc(sun + Vector3(0, 1.28, 0), 0.13, 200, 340, 8, Vector3.RIGHT, Vector3.UP), 0.012, PlaceKit.mat("metal"), 4, Vector3(0, 0, 1))
	for k in 4:
		BuildKit.cylinder(root, 0.01, 0.3, PlaceKit.on_ground(root, c.x - 2.6 + k * 0.25, c.y + 2.0, 0.12), PlaceKit.mat("glass"), false, Vector3(20, 0, 0), -1.0, 6)


# --- Münzfernrohr ------------------------------------------------------------------------------------

## Münzfernrohr am Westrand (Inspect „Telescope“, done_flag telescope): Säule, Doppelfernrohr mit Blenden, Münzschlitz,
## Schild mit Bergpanorama. Der Text zeigt, wie weit sich das Tal verwandelt hat.
static func _telescope(root: Node3D, at: Vector3) -> void:
	var tp := PlaceKit.on_ground(root, at.x, at.z)
	var n := Node3D.new()
	n.name = "Viewer"
	n.position = tp
	n.rotation_degrees.y = -70.0    # blickt nach Westen ins Tal
	root.add_child(n)
	var paint := PlaceDetail.col(Color(0.15, 0.32, 0.22), 0.4, 0.5)
	SnowCover.register(paint)
	BuildKit.box(n, Vector3(0.6, 0.15, 0.6), Vector3(0, 0.07, 0), PlaceKit.mat("concrete"), false)
	BuildKit.cylinder(n, 0.08, 1.1, Vector3(0, 0.7, 0), paint, true, Vector3.ZERO, 0.06, 10)
	var head := Node3D.new()
	head.position = Vector3(0, 1.35, 0)
	head.rotation_degrees.x = -6.0
	n.add_child(head)
	BuildKit.box(head, Vector3(0.42, 0.28, 0.36), Vector3.ZERO, paint, false)
	for s: float in [-1.0, 1.0]:
		BuildKit.cylinder(head, 0.07, 0.42, Vector3(s * 0.11, 0.04, -0.3), paint, false, Vector3(90, 0, 0), 0.08, 12)
		BuildKit.cylinder(head, 0.06, 0.08, Vector3(s * 0.08, 0.06, 0.22), PlaceKit.mat("dark"), false, Vector3(90, 0, 0), -1.0, 10)
	BuildKit.box(head, Vector3(0.5, 0.06, 0.05), Vector3(0, 0.18, 0.22), paint, false, Vector3(-20, 0, 0))
	BuildKit.box(head, Vector3(0.05, 0.02, 0.003), Vector3(0.12, -0.05, 0.181), PlaceKit.mat("dark"), false)
	PlacesDay.label(head, "1 €", Vector3(0.12, -0.09, 0.183), 18, Color(0.95, 0.9, 0.5)).pixel_size = 0.002
	for s: float in [-1.0, 1.0]:
		BuildKit.box(head, Vector3(0.08, 0.04, 0.04), Vector3(s * 0.28, -0.05, 0), PlaceKit.mat("metal"), false)
	PlaceDetail.sign(n, "PANORAMA\nLusen · Finsterau · Reschbach · Hütte", Vector3(0, 0.95, 0.12), Vector2(0.5, 0.2), 0.0, Color(0.95, 0.92, 0.82), Color(0.1, 0.1, 0.1), 40)
	var scope := PlaceKit.inspect(root, "Telescope", "[E] Durchs Fernrohr ins Tal schauen", "", tp, Vector3(0.8, 1.6, 0.8))
	scope.done_flag = "telescope"
	scope.text_provider = func() -> String:
		var st := WorldState.stage()
		var what: String = ["Das Tal sieht aus wie immer. Nur über der Hütte hängt ein feiner Dunst.",
			"Im Wald rund um die Hütte: Flecken, wo die Bäume grauer sind als sonst.",
			"Nebelbänke liegen still in den Senken, obwohl Wind geht. Ein Netz aus hellen Linien zieht sich durch den Wald.",
			"Der Bach glänzt violett. Lichtungen, die es vor Wochen nicht gab, liegen wie Pockennarben im Wald.",
			"Das ganze Tal atmet. Von hier oben sieht man, dass die hellen Linien auf einen Punkt zulaufen – die Hütte."][clampi(st, 0, 4)]
		return "Durchs Fernrohr: " + what


# --- Radarstation ------------------------------------------------------------------------------------

## Stillgelegte Radarstation: zwei Kuppeln auf Betontürmen (Treppe außen, Stahltür, Lüftungsgitter, Antennenstummel),
## Radome_0 mit Schild und verschweißter Tür (Inspect RadarDoor), Radome_1 hinter Stacheldrahtzaun.
static func _radar(root: Node3D) -> void:
	for k in 2:
		var rp := PlaceKit.on_ground(root, -12.0 if k == 0 else 12.0, -11.0 if k == 0 else 12.0)
		var radar := Node3D.new()
		radar.name = "Radome_%d" % k
		radar.position = rp
		radar.rotation_degrees.y = 30.0 if k == 0 else -150.0
		root.add_child(radar)
		var conc := PlaceKit.mat("concrete")
		BuildKit.box(radar, Vector3(5.6, 0.4, 5.6), Vector3(0, 0.2, 0), conc, true)
		BuildKit.cylinder(radar, 2.3, 6.0, Vector3(0, 3.0, 0), conc, true, Vector3.ZERO, -1.0, 16)
		BuildKit.cylinder(radar, 2.7, 0.3, Vector3(0, 6.1, 0), conc, false, Vector3.ZERO, -1.0, 16)
		var door := BuildKit.box(radar, Vector3(1.0, 2.0, 0.08), Vector3(0, 1.4, 2.28), PlaceKit.mat("steel_dark"), false)
		var _u := door
		for j in 5:
			BuildKit.box(radar, Vector3(0.6, 0.03, 0.04), Vector3(1.2, 3.6 + j * 0.09, 1.95), PlaceKit.mat("dark"), false, Vector3(0, 30, 0))
		# Außentreppe um den Turm
		for j in 14:
			var a := deg_to_rad(40.0 + j * 18.0)
			BuildKit.box(radar, Vector3(0.92, 0.08, 0.72), Vector3(cos(a) * 2.6, 0.4 + j * 0.4, sin(a) * 2.6), PlaceKit.mat("metal"), false, Vector3(0, -rad_to_deg(a) + 90.0, 0))
		var dome := BuildKit.sphere(radar, 3.7, Vector3(0, 8.9, 0), PlaceKit.mat("white"), Vector3(1.0, 0.92, 1.0), 24)
		var _d := dome
		for ry: float in [-1.6, 0.0, 1.6, 2.8]:
			var rr := sqrt(maxf(3.72 * 3.72 - ry * ry / (0.92 * 0.92), 0.1))
			BuildKit.cylinder(radar, rr + 0.02, 0.05, Vector3(0, 8.9 + ry, 0), PlaceKit.mat("steel_dark"), false, Vector3.ZERO, -1.0, 24)
		for j in 8:
			var a := TAU * j / 8.0
			var arc := PackedVector3Array()
			for i in 9:
				var b := -PI * 0.2 + PI * 0.7 * i / 8.0
				arc.append(Vector3(cos(a) * cos(b) * 3.72, 8.9 + sin(b) * 3.42, sin(a) * cos(b) * 3.72))
			HandKit.tube(radar, arc, 0.025, PlaceKit.mat("steel_dark"), 4)
		BuildKit.cylinder(radar, 0.04, 1.4, Vector3(0, 12.9, 0), PlaceKit.mat("metal"), false, Vector3.ZERO, 0.01, 6)
		BuildKit.box(radar, Vector3(0.1, 0.1, 0.1), Vector3(0, 13.6, 0), BuildKit.emissive_mat(Color(1, 0.1, 0.05), 1.2 if k == 1 else 0.0), false)
		if k == 0:
			var sign_p := Vector3(0, 0, 3.6)
			BuildKit.box(radar, Vector3(0.08, 1.6, 0.08), sign_p + Vector3(0, 0.8, 0), PlaceKit.mat("metal"), true)
			BuildKit.box(radar, Vector3(1.4, 0.7, 0.04), sign_p + Vector3(0, 1.45, 0.05), PlaceKit.mat("white"), false)
			PlacesFar._label(radar, "MILITÄRISCHER\nSICHERHEITSBEREICH\nRadarstation – stillgelegt", sign_p + Vector3(0, 1.45, 0.08), 22, Color(0.7, 0.08, 0.05))
			PlaceKit.inspect(radar, "RadarDoor", "[E] Stahltür am Radarturm", "Verschweißt. Jemand hat mit Kreide daneben geschrieben: »Sie hören noch.« Darunter, frischer: »Wer?«", Vector3(0, 0, 2.6), Vector3(1.4, 2.0, 0.6))
			var chalk := PlacesDay.label(radar, "Sie hören noch.\n      Wer?", Vector3(0.9, 1.6, 2.19), 30, Color(0.92, 0.92, 0.9))
			chalk.rotation_degrees.y = 22.0
			chalk.pixel_size = 0.003
			# Schweißnaht um die Tür
			for s: float in [-1.0, 1.0]:
				BuildKit.box(radar, Vector3(0.04, 2.0, 0.03), Vector3(s * 0.5, 1.4, 2.33), PlaceDetail.col(Color(0.25, 0.18, 0.12), 0.4, 0.7), false)
		else:
			PlaceKit.fence(radar, [Vector2(-3.8, -3.8), Vector2(3.8, -3.8), Vector2(3.8, 3.8), Vector2(-3.8, 3.8), Vector2(-3.8, -3.8)], 2.2, [Vector2(26.0, 28.5)])


# --- Technik -------------------------------------------------------------------------------------

## Gittermast mit Abspannung, Aggregathütte, Solarpaneele, Batteriekasten, Kabel.
static func _utilities(root: Node3D) -> void:
	var mp := PlaceKit.on_ground(root, -4.0, -10.0)
	var steel := PlaceKit.mat("metal")
	for k in 3:
		var a := TAU * k / 3.0
		BuildKit.cylinder(root, 0.03, 14.0, mp + Vector3(cos(a) * 0.22, 7.0, sin(a) * 0.22), steel, k == 0, Vector3.ZERO, 0.015, 6)
	for y in range(1, 14):
		for k in 3:
			var a := TAU * k / 3.0
			var b := TAU * (k + 1) / 3.0
			BuildKit.beam_between(root, mp + Vector3(cos(a) * 0.22, y, sin(a) * 0.22), mp + Vector3(cos(b) * 0.22, y + 0.9, sin(b) * 0.22), 0.015, steel)
	BuildKit.cylinder(root, 0.25, 0.03, mp + Vector3(0, 13.99, 0), steel, false, Vector3.ZERO, -1.0, 12)
	BuildKit.box(root, Vector3(0.14, 0.14, 0.14), mp + Vector3(0, 14.07, 0), BuildKit.emissive_mat(Color(1, 0.1, 0.05), 2.0), false)
	for k in 3:
		var a := TAU * k / 3.0 + 0.3
		var anchor := PlaceKit.on_ground(root, mp.x + cos(a) * 6.0, mp.z + sin(a) * 6.0)
		PlaceDetail.cable(root, mp + Vector3(0, 10.0, 0), anchor + Vector3(0, 0.1, 0), 0.1, 0.008, Color(0.4, 0.4, 0.4))
		BuildKit.box(root, Vector3(0.35, 0.2, 0.35), anchor + Vector3(0, 0.05, 0), PlaceKit.mat("concrete"), false)
	var gp := PlaceKit.on_ground(root, -9.0, -4.0)
	var gen := Node3D.new()
	gen.name = "GeneratorShed"
	gen.position = gp
	gen.rotation_degrees.y = 90.0
	root.add_child(gen)
	BuildKit.box(gen, Vector3(2.4, 1.9, 1.8), Vector3(0, 0.95, 0), PlaceKit.mat("wood"), true)
	BuildKit.box(gen, Vector3(2.7, 0.08, 2.1), Vector3(0, 1.98, 0), PlaceKit.mat("tin"), false, Vector3(-2.5, 0, 0))
	BuildKit.box(gen, Vector3(0.9, 1.7, 0.03), Vector3(0.2, 0.9, 0.91), PlaceKit.mat("wood_old"), false)
	for k in 6:
		BuildKit.box(gen, Vector3(0.5, 0.02, 0.03), Vector3(-0.8, 1.1 + k * 0.08, 0.92), PlaceKit.mat("dark"), false)
	for k in 3:
		var pv := PlaceKit.on_ground(root, -10.5 + k * 1.4, 0.5)
		BuildKit.box(root, Vector3(0.06, 1.0, 0.06), pv + Vector3(0, 0.5, 0), steel, false)
		BuildKit.box(root, Vector3(1.2, 0.04, 0.8), pv + Vector3(0, 1.05, 0), PlaceDetail.col(Color(0.08, 0.1, 0.2), 0.2, 0.5), false, Vector3(-35, 0, 0))
	BuildKit.box(root, Vector3(0.6, 0.5, 0.4), PlaceKit.on_ground(root, -9.2, 1.8, 0.25), PlaceDetail.col(Color(0.55, 0.57, 0.55), 0.4, 0.5), true)
	PlaceDetail.cable(root, PlaceKit.on_ground(root, -9.2, 1.8, 0.4), PlaceKit.on_ground(root, -6.5, 1.0, 1.5), 0.1, 0.012)


# --- Gipfel ------------------------------------------------------------------------------------------

## Gipfelkreuz auf Granitblöcken am höchsten Punkt, Bank, Gipfelbuch-Kasten (Stefanies Spur), gelbe Wegweiser am Wegende.
static func _summit(root: Node3D) -> void:
	var best := Vector2(14.0, -14.0)
	var best_h := -INF
	for k in 25:
		var q := Vector2(14.0, -16.0) + Vector2((k % 5) - 2, (k / 5) - 2) * 1.5
		var gh := _g(root, q.x, q.y)
		if gh > best_h:
			best_h = gh
			best = q
	var cross := Node3D.new()
	cross.name = "SummitCross"
	cross.position = Vector3(best.x, best_h, best.y)
	cross.rotation_degrees.y = 210.0
	root.add_child(cross)
	for k in 5:
		var r := 1.3 - k * 0.15
		var mi := MeshInstance3D.new()
		mi.mesh = PropMeshes.rock(r * 0.7, k % 3)
		mi.material_override = PlaceKit.mat("rock")
		mi.position = Vector3((k % 3) * 1.1 - 1.1, 0.05 + k * 0.06, (k / 3) * 1.2 - 0.6)
		mi.scale = Vector3(r, r * 0.9, r)
		cross.add_child(mi)
	BuildKit.collider_box(cross, Vector3(3.2, 1.2, 2.6), Vector3(0, 0.1, 0))
	var wood := PlaceKit.mat("wood_old")
	BuildKit.box(cross, Vector3(0.22, 5.2, 0.22), Vector3(0, 3.0, 0), wood, true)
	BuildKit.box(cross, Vector3(2.3, 0.22, 0.2), Vector3(0, 4.3, 0), wood, false)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(cross, Vector3(0.24, 0.24, 0.24), Vector3(s * 1.2, 4.3, 0), PlaceDetail.col(Color(0.7, 0.55, 0.2), 0.3, 0.8), false)
	PlaceDetail.sign(cross, "RACHEL\n1453 m", Vector3(0, 2.1, 0.12), Vector2(0.5, 0.3), 0.0, Color(0.55, 0.4, 0.25), Color(0.95, 0.9, 0.75), 60, false)
	BuildKit.box(cross, Vector3(0.4, 0.3, 0.22), Vector3(0, 1.5, 0.22), PlaceKit.mat("tin"), false)
	PlaceKit.note(cross, "stef_gipfelbuch", Vector3(0, 1.4, 0.4), true)   # Stefanies Spur: Gipfelbuch im Kasten am Kreuz
	var bench := Node3D.new()
	bench.position = Vector3(0, 0, 2.8)
	bench.rotation_degrees.y = 180.0
	cross.add_child(bench)
	# Boden genau unter der Bank (24.12.: gemessen wurde daneben, sie schwebte 26 cm)
	var bw := root.to_local(bench.global_position)
	bench.position.y = _g(root, bw.x, bw.z) - bw.y + bench.position.y - 0.02
	PlaceDetail.pew(bench, Vector3.ZERO, 1.6, "wood_old", false)
	# Gelbe Wegweiser am Ende des Gratwegs
	var sp := PlaceKit.on_ground(root, -8.5, 12.5)
	BuildKit.cylinder(root, 0.05, 2.6, sp + Vector3(0, 1.3, 0), PlaceKit.mat("metal"), true, Vector3.ZERO, -1.0, 8)
	var signs := [["Rachelsee  1:15 h", 160.0], ["Lusen  4:30 h", 230.0], ["Gipfelkreuz  0:05 h", 330.0]]
	for k in signs.size():
		var yaw: float = signs[k][1]
		var sg := PlaceDetail.sign(root, String(signs[k][0]), sp + Vector3(0, 2.3 - k * 0.22, 0), Vector2(0.9, 0.18), yaw, Color(0.95, 0.8, 0.15), Color(0.1, 0.1, 0.1), 64)
		sg.position += Vector3(0.45, 0, 0).rotated(Vector3.UP, deg_to_rad(yaw))
	PlaceDetail.sign(root, "Großer Rachel 1453 m", sp + Vector3(0, 2.62, 0.06), Vector2(0.9, 0.16), 0.0, Color(0.95, 0.95, 0.92), Color(0.1, 0.1, 0.1), 64)
