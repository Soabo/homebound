class_name GrenzeBucina
extends RefCounted
## Alter Grenzübergang Bučina (Christian 14.12.2026: „mit viel Liebe“). Ein kleiner Übergang am Grenzkamm, 2007 mit Schengen
## aufgegeben. Deutsche Seite (Süden, +z): Asphalt mit verblassten Markierungen, Kontrolldach über der Fahrbahn („ZOLL“,
## „Bundesrepublik Deutschland“), Kontrollhäuschen auf der Insel, Zollhaus „Zollhaus“ (Dienstbuch, Batterien, Essen, Lappen;
## Schalter, Schreibmaschine, Stempel, Kanonenofen, Aktenschrank, Garderobe mit Mütze, Grenzkarte, Plakat 1987), Wechselstube
## mit Kursen, ein altes Auto mit platten Reifen, Laternen, Hinweistafel. Grenze (z ≈ -12): Grenzstein D|Č, Grenzpfähle,
## Staatsgrenzen-Schild, hochgeklappte Schranke „Barrier“ (BarrierLook), Gedenkkreuz für die Toten am Eisernen Vorhang – eine
## Kerze brennt, obwohl niemand hier ist. Tschechische Seite (Norden, bergauf): Betonplatten der alten Straße, zweite Schranke
## am Boden, Panzersperren, Pass-Kontrollhütte als Ruine, Reste des Eisernen Vorhangs (Stacheldraht, Signalzaun mit Isolatoren,
## Kontrollstreifen), umgekippter Wachturm „Watchtower“ und die Funkhütte „Grenzfunk Bučina“: Funkgerät an, niemand da,
## Erde auf dem Boden (passt zum Funkspruch „wir haben nur Erde auf dem Boden gefunden“). Frische Spuren führen nur nach Norden.

const BORDER_Z := -12.0


static func build(root: Node3D) -> void:
	_road(root)
	_canopy(root)
	_booth(root, Vector3(0, 0, 5.5))
	_customs_house(root)
	_exchange(root)
	_border(root)
	_czech_side(root)
	_curtain(root)
	_watchtower(root)
	_radio_hut(root)
	_memorial(root)
	_roadside(root)
	PlaceDetail.litter(root, Vector3(0, 0, 2), 16.0, 1990, 70, ["leaf", "twig", "stone", "paper"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z) + 0.02)


static func _g(root: Node3D, x: float, z: float) -> float:
	return PlaceKit.ground(root, x, z)


## Schild an zwei Pfosten (fest), Text auf Tafel.
static func post_sign(root: Node3D, x: float, z: float, text: String, rot_y: float, size: Vector2, bg: Color, fg: Color, font: int = 48) -> Node3D:
	var n := Node3D.new()
	n.position = PlaceKit.on_ground(root, x, z)
	n.rotation_degrees.y = rot_y
	root.add_child(n)
	var top := 1.3 + size.y
	for sx: float in [-size.x * 0.38, size.x * 0.38]:
		BuildKit.cylinder(n, 0.035, top, Vector3(sx, top * 0.5, -0.03), PlaceKit.mat("metal"), true, Vector3.ZERO, -1.0, 8)
	PlaceDetail.sign(n, text, Vector3(0, 1.3 + size.y * 0.5, 0.0), size, 0.0, bg, fg, font)
	return n


# --- Deutsche Seite -----------------------------------------------------------------------------------

## Straße: Asphalt (deutsche Seite), Platz unter dem Kontrolldach, Mittelinsel, Markierungen, Bordsteine, Risse mit Unkraut.
static func _road(root: Node3D) -> void:
	var asphalt := PlaceKit.mat("asphalt")
	PlaceDetail.ground_patch(root, Rect2(-3.3, BORDER_Z, 6.6, 24.0 - BORDER_Z), asphalt, 0.04, 2.0, "Road")
	PlaceDetail.ground_patch(root, Rect2(-7.5, -1.5, 15.0, 14.0), asphalt, 0.045, 2.0, "Plaza")
	var paint := PlaceDetail.col(Color(0.78, 0.78, 0.72), 0.8)
	var z := 22.0
	while z > 13.0:
		PlaceDetail.ground_line(root, Vector2(0, z), Vector2(0, z - 1.5), 0.12, paint, 0.06)
		z -= 3.0
	for s: float in [-1.0, 1.0]:
		PlaceDetail.ground_line(root, Vector2(s * 2.9, 22.0), Vector2(s * 2.9, -1.5), 0.1, paint, 0.06)
		PlaceDetail.ground_line(root, Vector2(s * 1.6 + s * 2.6, -0.6), Vector2(s * 1.4, -0.6), 0.35, paint, 0.065)
	PlaceDetail.ground_text(root, "HALT", Vector2(-2.9, 0.6), 180.0, 0.006)
	PlaceDetail.ground_text(root, "ZOLL", Vector2(2.9, 12.5), 0.0, 0.006)
	# Mittelinsel mit Bordstein
	var curb := PlaceKit.mat("concrete")
	var ip := PlaceKit.on_ground(root, 0, 5.5)
	BuildKit.box(root, Vector3(2.2, 0.2, 9.0), ip + Vector3(0, 0.1, 0), curb, true)
	BuildKit.box(root, Vector3(2.0, 0.02, 8.8), ip + Vector3(0, 0.21, 0), PlaceKit.mat("gravel"), false)
	for s: float in [-1.0, 1.0]:
		for seg: Vector2 in [Vector2(12.5, 24.0), Vector2(BORDER_Z, -1.5)]:
			var zc := (seg.x + seg.y) * 0.5
			var a := PlaceKit.on_ground(root, s * 3.45, seg.x, 0.08)
			var b := PlaceKit.on_ground(root, s * 3.45, seg.y, 0.08)
			var _z := zc
			BuildKit.beam_between(root, a, b, 0.17, curb)
	# Risse mit Unkraut
	var rng := RandomNumberGenerator.new()
	rng.seed = 2007
	var crack := PlaceDetail.col(Color(0.08, 0.08, 0.08), 0.9)
	for k in 14:
		var a := Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-10.0, 22.0))
		var pts := PackedVector3Array()
		var dir := Vector2.from_angle(rng.randf() * TAU)
		for s in 5:
			pts.append(PlaceKit.on_ground(root, a.x, a.y, 0.06))
			dir = dir.rotated(rng.randf_range(-0.6, 0.6))
			a += dir * rng.randf_range(0.4, 0.9)
		HandKit.tube(root, pts, 0.012, crack, 3)
		if k % 2 == 0:
			PlaceDetail.weeds(root, pts[pts.size() - 1], 2000 + k, 4, 0.25)


## Kontrolldach über der Fahrbahn: vier Stützen, Dachplatte, Blende mit Schrift, Leuchten (aus, eine hängt am Kabel).
static func _canopy(root: Node3D) -> void:
	var c := Node3D.new()
	c.name = "Canopy"
	c.position = PlaceKit.on_ground(root, 0, 5.5)
	root.add_child(c)
	var conc := PlaceKit.mat("concrete")
	var steel := PlaceDetail.col(Color(0.36, 0.4, 0.42), 0.5, 0.6)
	var h := 5.0
	for sx: float in [-6.6, 6.6]:
		for sz: float in [-3.4, 3.4]:
			var gy := _g(root, sx, 5.5 + sz) - c.position.y
			BuildKit.box(c, Vector3(0.36, h - gy + 0.2, 0.36), Vector3(sx, gy + (h - gy) * 0.5, sz), steel, true)
			BuildKit.box(c, Vector3(0.6, 0.3, 0.6), Vector3(sx, gy + 0.15, sz), conc, false)
	BuildKit.box(c, Vector3(15.2, 0.4, 9.4), Vector3(0, h + 0.2, 0), conc, false)
	var fascia := PlaceDetail.col(Color(0.92, 0.92, 0.88), 0.6)
	for sz: float in [-1.0, 1.0]:
		BuildKit.box(c, Vector3(15.4, 0.9, 0.12), Vector3(0, h + 0.4, sz * 4.76), fascia, false)
		BuildKit.box(c, Vector3(15.4, 0.12, 0.14), Vector3(0, h - 0.02, sz * 4.77), PlaceDetail.col(Color(0.15, 0.3, 0.55), 0.5), false)
	var south := PlacesDay.label(c, "ZOLL", Vector3(-4.6, h + 0.42, 4.84), 120, Color(0.1, 0.2, 0.45))
	south.pixel_size = 0.005
	var south2 := PlacesDay.label(c, "BUNDESREPUBLIK DEUTSCHLAND", Vector3(2.2, h + 0.42, 4.84), 90, Color(0.1, 0.1, 0.1))
	south2.pixel_size = 0.0045
	var north := PlacesDay.label(c, "ZOLL · CLO", Vector3(0, h + 0.42, -4.84), 120, Color(0.1, 0.2, 0.45))
	north.pixel_size = 0.005
	north.rotation_degrees.y = 180.0
	# Leuchten unter dem Dach (aus), eine hängt herab
	for k in 6:
		var lx := -5.0 + (k % 3) * 5.0
		var lz := -2.0 if k < 3 else 2.0
		if k == 4:
			var hang := PlaceKit.on_ground(root, lx, 5.5 + lz, 2.6) - c.position
			PlaceDetail.cable(c, Vector3(lx, h - 0.02, lz), hang + Vector3(0, 0.1, 0), 0.05, 0.01)
			BuildKit.box(c, Vector3(1.2, 0.12, 0.3), hang, PlaceDetail.col(Color(0.85, 0.85, 0.82), 0.5), false, Vector3(0, 20, 70))
			continue
		BuildKit.box(c, Vector3(1.2, 0.1, 0.3), Vector3(lx, h - 0.05, lz), PlaceDetail.col(Color(0.85, 0.85, 0.82), 0.5), false)
		BuildKit.box(c, Vector3(1.1, 0.01, 0.22), Vector3(lx, h - 0.105, lz), PlaceDetail.col(Color(0.7, 0.72, 0.7), 0.2), false)
	# Eiszapfen an der Blende
	var ice := PlaceDetail.col(Color(0.85, 0.92, 0.98), 0.05)
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	for k in 18:
		var len := rng.randf_range(0.15, 0.6)
		BuildKit.cylinder(c, 0.03, len, Vector3(-7.2 + k * 0.85, h - 0.05 - len * 0.5, 4.8), ice, false, Vector3.ZERO, 0.0, 6)


## Kontrollhäuschen auf der Insel: Glas rundum, Schiebefenster, Pult mit Stempel, Heizlüfter, Kalender 2007.
static func _booth(root: Node3D, at: Vector3) -> void:
	var b := Node3D.new()
	b.name = "Booth"
	b.position = PlaceKit.on_ground(root, at.x, at.z, 0.2)
	root.add_child(b)
	var white := PlaceDetail.col(Color(0.88, 0.88, 0.84), 0.6)
	# Brüstung ringsum statt massivem Klotz (22.12.: der Stuhl stand oben auf dem Klotz, das Pult lag darauf)
	BuildKit.box(b, Vector3(1.6, 0.1, 2.2), Vector3(0, 0.05, 0), PlaceKit.mat("concrete"), false)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(b, Vector3(0.07, 0.9, 2.2), Vector3(s * 0.765, 0.45, 0), white, false)
		BuildKit.box(b, Vector3(1.46, 0.9, 0.07), Vector3(0, 0.45, s * 1.065), white, false)
	BuildKit.collider_box(b, Vector3(1.6, 2.3, 2.2), Vector3(0, 1.15, 0))
	for k in 4:
		var x := -0.75 if k % 2 == 0 else 0.75
		var z := -1.05 if k < 2 else 1.05
		BuildKit.box(b, Vector3(0.08, 1.4, 0.08), Vector3(x, 1.6, z), white, false)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(b, Vector3(0.01, 1.3, 2.0), Vector3(s * 0.77, 1.6, 0), PlaceKit.mat("glass"), false)
		BuildKit.box(b, Vector3(1.4, 1.3, 0.01), Vector3(0, 1.6, s * 1.07), PlaceKit.mat("glass"), false)
	BuildKit.box(b, Vector3(1.9, 0.14, 2.5), Vector3(0, 2.37, 0), PlaceDetail.col(Color(0.15, 0.3, 0.55), 0.5), false)
	BuildKit.box(b, Vector3(1.48, 0.04, 0.45), Vector3(0, 0.92, -0.81), PlaceKit.mat("table"), false)
	BuildKit.box(b, Vector3(0.06, 0.08, 0.06), Vector3(0.2, 0.98, -0.7), PlaceDetail.col(Color(0.15, 0.1, 0.08), 0.5), false)
	BuildKit.box(b, Vector3(0.25, 0.32, 0.01), Vector3(-0.4, 1.7, 1.03), PlaceKit.mat("paper"), false)
	PlacesDay.label(b, "DEZ 2007", Vector3(-0.4, 1.8, 1.02), 18, Color(0.6, 0.1, 0.08)).rotation_degrees.y = 180.0
	PlaceDetail.chair(b, Vector3(0, 0.1, 0.1), 180.0, "metal")


## Zollhaus neben der Straße: verputzt, Flachdach mit Überstand, Schalterfenster zur Straße, innen eingerichtet.
static func _customs_house(root: Node3D) -> void:
	var hx := 4.5
	var hz := 2.8
	var hh := 3.0
	var h := Node3D.new()
	h.name = "Zollhaus"
	h.position = PlaceKit.on_ground(root, -12.0, 5.5, 0.15)
	root.add_child(h)
	var plaster := PlaceKit.mat("plaster")
	var t := 0.3
	BuildKit.box(h, Vector3(hx * 2.0 + 0.3, 0.5, hz * 2.0 + 0.3), Vector3(0, -0.25, 0), PlaceKit.mat("stone_dark"), true)
	BuildKit.box(h, Vector3(hx * 2.0 - 0.4, 0.05, hz * 2.0 - 0.4), Vector3(0, 0.025, 0), PlaceDetail.col(Color(0.45, 0.42, 0.36), 0.7), true)
	# Ostseite (zur Straße, +x): Tür + Schalterfenster; Westseite zwei Fenster; Nord/Süd je eins
	var east := [Vector4(1.4, 1.0, 0.0, 2.15), Vector4(3.8, 1.6, 0.9, 2.1)]
	var west := [Vector4(1.6, 1.2, 1.0, 2.1), Vector4(4.0, 1.2, 1.0, 2.1)]
	var sides := [Vector4(4.5, 1.2, 1.0, 2.1)]
	var walls := {
		"East": [BuildKit.wall(h, Vector2(hx, hz), Vector2(hx, -hz), 0.0, hh, t, plaster, east, "East"), east],
		"West": [BuildKit.wall(h, Vector2(-hx, -hz), Vector2(-hx, hz), 0.0, hh, t, plaster, west, "West"), west],
		"South": [BuildKit.wall(h, Vector2(-hx, hz), Vector2(hx, hz), 0.0, hh, t, plaster, sides, "South"), sides],
		"North": [BuildKit.wall(h, Vector2(hx, -hz), Vector2(-hx, -hz), 0.0, hh, t, plaster, sides, "North"), sides],
	}
	for key: String in walls:
		var w: Node3D = walls[key][0]
		for o: Vector4 in walls[key][1]:
			if o.z > 0.01:
				PlaceDetail.window(w, Vector3(o.x, o.z, 0), 0.0, o.y, o.w - o.z, t, "rect", Color(0.42, 0.48, 0.5, 0.4), "furn", 1, key == "West", "stone")
			else:
				PlaceDetail.door(w, Vector3(o.x, 0, -t * 0.25), 0.0, 0.96, 2.1, "plank", 70.0, false, "cabinet")
	# Sockelstreifen, Flachdach mit Überstand und Blende, Fallrohr
	for key: String in walls:
		var w: Node3D = walls[key][0]
		var len := hz * 2.0 if key in ["East", "West"] else hx * 2.0
		BuildKit.box(w, Vector3(len, 0.4, 0.04), Vector3(len * 0.5, 0.2, t * 0.5 + 0.02), PlaceDetail.col(Color(0.4, 0.38, 0.34), 0.8), false)
	BuildKit.box(h, Vector3(hx * 2.0 + 1.4, 0.25, hz * 2.0 + 1.4), Vector3(0, hh + 0.12, 0), PlaceKit.mat("concrete"), true)
	BuildKit.box(h, Vector3(hx * 2.0 + 1.45, 0.35, 0.08), Vector3(0, hh + 0.2, hz + 0.72), PlaceDetail.col(Color(0.5, 0.35, 0.22), 0.7), false)
	BuildKit.box(h, Vector3(hx * 2.0 + 1.45, 0.35, 0.08), Vector3(0, hh + 0.2, -hz - 0.72), PlaceDetail.col(Color(0.5, 0.35, 0.22), 0.7), false)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(h, Vector3(0.08, 0.35, hz * 2.0 + 1.45), Vector3(s * (hx + 0.72), hh + 0.2, 0), PlaceDetail.col(Color(0.5, 0.35, 0.22), 0.7), false)
	BuildKit.cylinder(h, 0.05, hh, Vector3(hx + 0.2, hh * 0.5, hz + 0.2), PlaceKit.mat("rust"), false, Vector3.ZERO, -1.0, 8)
	# Schild über der Tür, Wappenblech, Briefkasten, Lampe
	var sign := PlaceDetail.sign(h, "ZOLLAMT BUČINA\nGrenzaufsichtsstelle", Vector3(hx + t * 0.5 + 0.02, 2.55, 1.4), Vector2(1.6, 0.42), 90.0, Color(0.93, 0.93, 0.9), Color(0.1, 0.2, 0.45), 60)
	var _u := sign
	BuildKit.box(h, Vector3(0.04, 0.5, 0.42), Vector3(hx + t * 0.5 + 0.02, 2.55, -1.0), PlaceDetail.col(Color(0.15, 0.3, 0.55), 0.5), false)
	PlacesDay.label(h, "ZOLL", Vector3(hx + t * 0.5 + 0.05, 2.55, -1.0), 60, Color(0.95, 0.85, 0.2)).rotation_degrees.y = 90.0
	BuildKit.box(h, Vector3(0.18, 0.32, 0.28), Vector3(hx + t * 0.5 + 0.09, 1.2, -2.3), PlaceDetail.col(Color(0.85, 0.65, 0.1), 0.5, 0.3), false)
	PlaceDetail.lamp(h, Vector3(hx + t * 0.5, 2.3, 2.3), "cage", false, 90.0)
	_customs_inside(h, hx, hz)


static func _customs_inside(h: Node3D, hx: float, hz: float) -> void:
	var dark := PlaceDetail.col(Color(0.1, 0.1, 0.1), 0.5)
	# Schalter am Straßenfenster: Tresen, Glasscheibe mit Durchreiche
	BuildKit.box(h, Vector3(0.6, 1.05, 1.8), Vector3(hx - 0.6, 0.53, -1.0), PlaceKit.mat("table"), true)
	BuildKit.box(h, Vector3(0.02, 0.9, 1.7), Vector3(hx - 0.9, 1.5, -1.0), PlaceKit.mat("glass"), false)
	BuildKit.box(h, Vector3(0.3, 0.02, 0.4), Vector3(hx - 0.6, 1.06, -1.0), PlaceKit.mat("metal"), false)
	# Schreibtisch mit Dienstbuch, Schreibmaschine, Stempeln, Telefon
	var dp := Vector3(-1.6, 0.05, -hz + 0.75)
	PlaceDetail.table(h, dp, Vector3(1.8, 0.75, 0.8), "table")
	PlaceKit.note(h, "grenze_dienstbuch", dp + Vector3(-0.4, 0.77, 0.05))
	PlaceKit.loot(h, "Battery", "battery", 2, dp + Vector3(0.55, 0.77, -0.15), "box", 1)
	var tw := Node3D.new()
	tw.position = dp + Vector3(0.25, 0.76, 0.05)
	h.add_child(tw)
	BuildKit.box(tw, Vector3(0.4, 0.12, 0.3), Vector3(0, 0.06, 0), dark, false, Vector3(-8, 0, 0))
	BuildKit.box(tw, Vector3(0.36, 0.02, 0.12), Vector3(0, 0.14, 0.08), PlaceDetail.col(Color(0.2, 0.2, 0.2)), false)
	BuildKit.box(tw, Vector3(0.22, 0.003, 0.3), Vector3(0, 0.2, -0.12), PlaceKit.mat("paper"), false, Vector3(-70, 0, 0))
	for k in 3:
		BuildKit.cylinder(h, 0.02, 0.08, dp + Vector3(-0.85 + k * 0.06, 0.8, 0.25), PlaceDetail.col(Color(0.5, 0.25, 0.1), 0.6), false, Vector3.ZERO, -1.0, 8)
	BuildKit.box(h, Vector3(0.2, 0.08, 0.16), dp + Vector3(0.75, 0.8, 0.25), PlaceDetail.col(Color(0.75, 0.7, 0.6), 0.5), false)
	PlaceDetail.chair(h, dp + Vector3(0, 0, 0.75), 180.0, "furn")
	# Aktenschrank, Ordner, Kanonenofen, Garderobe mit Dienstmütze
	PlaceDetail.shelf(h, Vector3(-hx + 0.35, 0.05, 0.0), 90.0, Vector3(1.1, 1.9, 0.4), 4, "cabinet")
	PlaceDetail.clutter(h, Vector3(-hx + 0.35, 0.5, 0.0), Vector2(0.35, 1.0), 1987, 10, ["binders", "papers"])
	var stove := Node3D.new()
	stove.position = Vector3(1.5, 0.05, -hz + 0.6)
	h.add_child(stove)
	BuildKit.cylinder(stove, 0.25, 0.7, Vector3(0, 0.4, 0), dark, true, Vector3.ZERO, 0.2, 12)
	BuildKit.cylinder(stove, 0.07, 2.3, Vector3(0, 1.9, 0), dark, false, Vector3.ZERO, -1.0, 8)
	var rack := Node3D.new()
	rack.position = Vector3(-hx + 0.5, 0.05, hz - 0.5)
	h.add_child(rack)
	BuildKit.cylinder(rack, 0.03, 1.8, Vector3(0, 0.9, 0), PlaceKit.mat("furn"), false, Vector3.ZERO, -1.0, 8)
	BuildKit.cylinder(rack, 0.13, 0.08, Vector3(0.12, 1.75, 0), PlaceDetail.col(Color(0.2, 0.28, 0.22), 0.7), false, Vector3.ZERO, 0.12, 12)
	BuildKit.cylinder(rack, 0.16, 0.02, Vector3(0.12, 1.71, 0.05), dark, false, Vector3(10, 0, 0), -1.0, 12)
	BuildKit.box(rack, Vector3(0.45, 0.9, 0.12), Vector3(0, 1.15, 0.12), PlaceDetail.col(Color(0.22, 0.3, 0.24), 0.8), false)
	# Wartebank für Reisende, Grenzkarte, Plakat, Fahnen
	BuildKit.box(h, Vector3(1.6, 0.06, 0.4), Vector3(1.8, 0.45, hz - 0.45), PlaceKit.mat("furn"), true)
	for sx: float in [1.1, 2.5]:
		BuildKit.box(h, Vector3(0.06, 0.42, 0.36), Vector3(sx, 0.22, hz - 0.45), PlaceKit.mat("furn"), false)
	PlaceKit.loot(h, "Food", "food", 2, Vector3(2.4, 0.5, hz - 0.45), "cans")
	PlaceKit.loot(h, "Rags", "cloth_dirty", 3, Vector3(-2.9, 0.06, 2.0), "rags", 1)
	var map := PlaceDetail.sign(h, "GRENZVERLAUF\nAbschnitt Mauth – Bučina", Vector3(-1.6, 1.75, -hz + 0.17), Vector2(1.2, 0.8), 0.0, Color(0.85, 0.88, 0.78), Color(0.15, 0.25, 0.15), 40)
	for k in 6:
		BuildKit.box(map, Vector3(0.18, 0.012, 0.004), Vector3(-0.45 + k * 0.18, -0.15 + sin(k * 1.3) * 0.1, 0.012), PlaceDetail.col(Color(0.7, 0.1, 0.08)), false, Vector3(0, 0, 20 - k * 12.0))
	PlaceDetail.sign(h, "ZOLLAMT BUČINA\nGrenzübertritt nur mit\ngültigem Reisepass – 1987", Vector3(-2.0, 1.6, hz - 0.17), Vector2(0.7, 0.5), 180.0, Color(0.85, 0.8, 0.65), Color(0.2, 0.1, 0.05), 40)
	for k in 2:
		BuildKit.box(h, Vector3(0.4, 0.26, 0.01), Vector3(-3.4 + k * 0.5, 1.95, -hz + 0.17), PlacesFar._flag_mat(["blue", "red"][k]), false, Vector3(0, 0, -10))
		BuildKit.cylinder(h, 0.01, 0.6, Vector3(-3.6 + k * 0.5, 1.95, -hz + 0.19), dark, false, Vector3(0, 0, -10), -1.0, 4)
	PlaceDetail.lamp(h, Vector3(0, 2.6, 0), "hanging", false, 0.0, Color(1.0, 0.85, 0.6), 1.2, 7.0, 0.4)
	PlaceDetail.cobweb(h, Vector3(-hx + 0.2, 2.9, -hz + 0.2), Vector3(1, 0, 0), Vector3(0, 0, 1), 0.4)
	PlaceDetail.cobweb(h, Vector3(hx - 0.2, 2.9, hz - 0.2), Vector3(-1, 0, 0), Vector3(0, 0, -1), 0.35)


## Wechselstube: kleiner Kiosk, Schriftband, Kurstafel, eingeschlagene Scheibe, leere Flaschen im Regal.
static func _exchange(root: Node3D) -> void:
	var k := Node3D.new()
	k.name = "Exchange"
	k.position = PlaceKit.on_ground(root, 11.5, 7.5, 0.1)
	k.rotation_degrees.y = -90.0
	root.add_child(k)
	var plaster := PlaceDetail.col(Color(0.82, 0.78, 0.66), 0.8)
	var open := [Vector4(2.8, 1.4, 0.9, 2.1)]
	var front := BuildKit.wall(k, Vector2(-2.0, 1.5), Vector2(2.0, 1.5), 0.0, 2.6, 0.2, plaster, [Vector4(1.0, 0.9, 0.0, 2.05)] + open, "Front")
	BuildKit.wall(k, Vector2(2.0, -1.5), Vector2(-2.0, -1.5), 0.0, 2.6, 0.2, plaster, [], "Back")
	BuildKit.wall(k, Vector2(-2.0, -1.5), Vector2(-2.0, 1.5), 0.0, 2.6, 0.2, plaster, [], "Left")
	BuildKit.wall(k, Vector2(2.0, 1.5), Vector2(2.0, -1.5), 0.0, 2.6, 0.2, plaster, [], "Right")
	BuildKit.box(k, Vector3(3.9, 0.3, 2.9), Vector3(0, -0.13, 0), PlaceKit.mat("concrete"), true)   # Boden fehlte (29.12.)
	BuildKit.box(k, Vector3(4.4, 0.18, 3.4), Vector3(0, 2.69, 0), PlaceKit.mat("concrete"), true)
	# Fenster: eingeschlagen, Scherben innen
	BuildKit.box(front, Vector3(1.6, 0.06, 0.3), Vector3(2.8, 0.88, 0.1), PlaceKit.mat("concrete"), false)
	var shards := PlaceKit.mat("glass")
	for s in 4:
		HandKit.extrude(front, PackedVector2Array([Vector2(2.2 + s * 0.32, 0.95), Vector2(2.45 + s * 0.32, 0.95), Vector2(2.3 + s * 0.32, 1.35 + (s % 2) * 0.3)]), 0.005, shards)
	PlaceDetail.door(front, Vector3(1.0, 0, -0.05), 0.0, 0.9, 2.05, "plank", 0.0, false, "cabinet")
	var band := PlaceDetail.sign(k, "WECHSELSTUBE · SMĚNÁRNA · EXCHANGE", Vector3(0, 2.35, 1.62), Vector2(3.8, 0.38), 0.0, Color(0.95, 0.8, 0.15), Color(0.15, 0.1, 0.05), 60)
	var _u := band
	PlaceDetail.sign(k, "KURS 21.12.2007\n1 € = 26,40 Kč\nTABAK · SPIRITUOSEN", Vector3(-1.2, 1.4, 1.62), Vector2(0.9, 0.7), 0.0, Color(0.1, 0.1, 0.1), Color(0.95, 0.9, 0.6), 36)
	BuildKit.box(k, Vector3(3.2, 1.0, 0.5), Vector3(0.2, 0.5, 0.6), PlaceKit.mat("table"), true)
	var tray := BarterTray.new()   # Tauschschale (Christian 29.12.)
	tray.name = "BarterTray"
	tray.position = Vector3(0.75, 1.0, 0.6)
	k.add_child(tray)
	PlacesDay.label(k, "DÁM – DOSTANU", Vector3(0.75, 0.75, 0.857), 40, Color(0.85, 0.85, 0.82))
	PlaceDetail.shelf(k, Vector3(0, 0.0, -1.2), 0.0, Vector3(3.0, 1.9, 0.35), 4, "furn")
	PlaceDetail.clutter(k, Vector3(0, 0.68, -1.02), Vector2(2.8, 0.3), 2007, 14, ["bottles", "boxes"])


## Altes Auto mit platten Reifen am Straßenrand, Schnee auf dem Dach.
static func _roadside(root: Node3D) -> void:
	RasthausWaldblick._car(root, "OldCar", Vector3(5.2, 0, 17.5), 172.0, Color(0.5, 0.62, 0.55), "flat")
	# Laternen (aus), eine geknickt
	var rust := PlaceKit.mat("rust")
	for k in 3:
		var lp := PlaceKit.on_ground(root, -4.3, 13.0 + k * 5.0)
		var bent := k == 2
		var pole := Node3D.new()
		pole.position = lp
		pole.rotation_degrees.z = -18.0 if bent else 0.0
		root.add_child(pole)
		BuildKit.cylinder(pole, 0.07, 6.0, Vector3(0, 3.0, 0), rust, true, Vector3.ZERO, 0.05, 8)
		BuildKit.box(pole, Vector3(1.4, 0.06, 0.08), Vector3(0.65, 5.95, 0), rust, false)
		BuildKit.box(pole, Vector3(0.6, 0.14, 0.28), Vector3(1.3, 5.88, 0), PlaceDetail.col(Color(0.3, 0.3, 0.3), 0.5, 0.4), false)
	# Hinweistafel zur Geschichte
	post_sign(root, 7.0, 15.0, "GRENZÜBERGANG BUČINA\nBis 1989 verlief hier der Eiserne Vorhang.\n1990 für Fußgänger und Radfahrer geöffnet,\n2007 mit Schengen aufgegeben.", 270.0, Vector2(1.6, 0.9), Color(0.25, 0.32, 0.22), Color(0.95, 0.95, 0.88), 34)
	post_sign(root, 3.9, 21.0, "Staatsgrenze\n100 m", 0.0, Vector2(0.8, 0.5), Color(0.95, 0.95, 0.92), Color(0.1, 0.1, 0.1), 50)
	post_sign(root, -3.9, 9.5, "ZOLL\nCELNICE", 180.0, Vector2(0.7, 0.5), Color(0.15, 0.3, 0.6), Color(0.95, 0.95, 0.95), 56)
	# Wegweiser, Bank, Telefonkasten
	var wp := PlaceKit.on_ground(root, -5.0, 19.0)
	BuildKit.box(root, Vector3(0.1, 2.3, 0.1), wp + Vector3(0, 1.15, 0), PlaceKit.mat("metal"), true)
	PlaceDetail.sign(root, "Železná Ruda 31 km", wp + Vector3(0.45, 2.05, 0), Vector2(0.9, 0.16), 0.0, Color(0.95, 0.95, 0.92), Color(0.1, 0.1, 0.1), 48, false)
	PlaceDetail.sign(root, "Mauth 9 km", wp + Vector3(-0.45, 1.8, 0), Vector2(0.9, 0.16), 180.0, Color(0.95, 0.85, 0.2), Color(0.1, 0.1, 0.1), 48, false)
	var bench := Node3D.new()
	bench.position = PlaceKit.on_ground(root, -8.0, 12.0)
	bench.rotation_degrees.y = 90.0
	root.add_child(bench)
	PlaceDetail.pew(bench, Vector3.ZERO, 1.4, "wood_old", false)
	var tel := PlaceKit.on_ground(root, -6.6, 11.0)
	BuildKit.box(root, Vector3(0.08, 1.4, 0.08), tel + Vector3(0, 0.7, 0), PlaceKit.mat("metal"), false)
	BuildKit.box(root, Vector3(0.4, 0.55, 0.25), tel + Vector3(0, 1.45, 0), PlaceDetail.col(Color(0.85, 0.65, 0.1), 0.5, 0.3), false)
	PlacesDay.label(root, "NOTRUF", tel + Vector3(0, 1.62, 0.13), 30, Color(0.1, 0.1, 0.1))


# --- Grenze -----------------------------------------------------------------------------------------

## Grenzstein, Grenzpfähle, Staatsgrenzen-Schild, Schranke (hochgeklappt), frische Spuren nur nach Norden.
static func _border(root: Node3D) -> void:
	var stone_p := PlaceKit.on_ground(root, 4.0, BORDER_Z)
	BuildKit.box(root, Vector3(0.45, 0.8, 0.3), stone_p + Vector3(0, 0.3, 0), PlaceKit.mat("stone"), true)
	BuildKit.box(root, Vector3(0.47, 0.06, 0.32), stone_p + Vector3(0, 0.71, 0), PlaceKit.mat("stone"), false, Vector3(0, 0, 3))
	PlacesFar._label(root, "D", stone_p + Vector3(0, 0.45, 0.16), 34, Color(0.1, 0.1, 0.1))
	PlacesFar._label(root, "Č", stone_p + Vector3(0, 0.45, -0.16), 34, Color(0.1, 0.1, 0.1), 180.0)
	PlacesFar._label(root, "1/14", stone_p + Vector3(0, 0.748, 0.0), 24, Color(0.1, 0.1, 0.1)).rotation_degrees.x = -90.0
	var de := PlaceKit.on_ground(root, -4.6, BORDER_Z + 1.2)
	var cz := PlaceKit.on_ground(root, 5.6, BORDER_Z - 1.4)
	for k in 6:
		var c := ["white", "blue", "white", "black", "red", "gold"][k] as String
		BuildKit.cylinder(root, 0.09, 0.3, de + Vector3(0, 0.15 + k * 0.3, 0), PlacesFar._flag_mat(c), k == 0, Vector3.ZERO, -1.0, 10)
	for k in 6:
		var c := ["red", "white", "blue"][k % 3] as String
		BuildKit.cylinder(root, 0.09, 0.3, cz + Vector3(0, 0.15 + k * 0.3, 0), PlacesFar._flag_mat(c), k == 0, Vector3.ZERO, -1.0, 10)
	BuildKit.cylinder(root, 0.11, 0.08, de + Vector3(0, 1.84, 0), PlaceDetail.col(Color(0.1, 0.1, 0.1)), false, Vector3.ZERO, 0.0, 10)
	BuildKit.cylinder(root, 0.11, 0.08, cz + Vector3(0, 1.84, 0), PlaceDetail.col(Color(0.1, 0.1, 0.1)), false, Vector3.ZERO, 0.0, 10)
	post_sign(root, 7.0, BORDER_Z + 1.5, "STAATSGRENZE\nSTÁTNÍ HRANICE", 0.0, Vector2(1.8, 0.8), Color(0.95, 0.95, 0.92), Color(0.1, 0.12, 0.35), 56)
	post_sign(root, -7.0, BORDER_Z - 1.5, "STÁTNÍ HRANICE\nSTAATSGRENZE", 180.0, Vector2(1.8, 0.8), Color(0.95, 0.95, 0.92), Color(0.6, 0.08, 0.06), 56)
	# Schranke: Betonfuß, Gegengewicht, rot-weißer Baum hochgeklappt
	var bp := PlaceKit.on_ground(root, -3.9, BORDER_Z + 5.0)
	BuildKit.box(root, Vector3(0.45, 1.1, 0.45), bp + Vector3(0, 0.55, 0), PlaceKit.mat("concrete"), true)
	var arm := Node3D.new()
	arm.name = "Barrier"
	arm.position = bp + Vector3(0, 1.05, 0)
	arm.rotation_degrees = Vector3(0, 0, 68)
	root.add_child(arm)
	BuildKit.box(arm, Vector3(0.8, 0.3, 0.3), Vector3(-0.5, 0, 0), PlaceKit.mat("concrete"), false)
	for k in 9:
		BuildKit.box(arm, Vector3(0.75, 0.12, 0.12), Vector3(0.4 + k * 0.75, 0, 0), PlaceKit.mat("red" if k % 2 == 0 else "white"), false)
	var foot := PlaceKit.on_ground(root, 3.9, BORDER_Z + 5.0)
	BuildKit.box(root, Vector3(0.25, 0.9, 0.25), foot + Vector3(0, 0.45, 0), PlaceKit.mat("concrete"), true)
	BuildKit.box(root, Vector3(0.3, 0.12, 0.3), foot + Vector3(0, 0.9, 0), PlaceKit.mat("rust"), false)
	PlaceKit.inspect(root, "BarrierLook", "[E] Schranke ansehen", "Rostig, hochgeklappt. Seit über dreißig Jahren hat hier keiner mehr kontrolliert. Im Schnee davor: frische Spuren – sie führen nur in eine Richtung, über die Grenze.", bp, Vector3(1.0, 1.4, 1.0))
	# frische Spuren über die Grenze – nur Richtung Norden
	var print_mat := PlaceDetail.col(Color(0.08, 0.07, 0.06), 0.9)
	for k in 26:
		var z := BORDER_Z + 8.0 - k * 0.75
		var x := -1.2 + sin(k * 0.3) * 0.4 + (0.17 if k % 2 == 0 else -0.17)
		BuildKit.box(root, Vector3(0.12, 0.004, 0.28), PlaceKit.on_ground(root, x, z, 0.07), print_mat, false, Vector3(0, sin(k * 0.3) * 10.0, 0))


# --- Tschechische Seite -----------------------------------------------------------------------------

## Alte Betonplatten-Straße bergauf, zweite Schranke am Boden, Panzersperren, Pass-Kontrollhütte als Ruine.
static func _czech_side(root: Node3D) -> void:
	var conc := PlaceKit.mat("concrete")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1948
	var z := BORDER_Z
	while z > -27.0:
		for sx: float in [-1.5, 1.5]:
			var w := 2.85 if rng.randf() > 0.15 else 2.6
			var slab := DerWal.strip(root, Vector2(sx, z - 0.05), Vector2(sx, z - 2.95), w, w, conc, 0.07 + (0.06 if rng.randf() < 0.2 else 0.0))
			slab.name = "Slab_%d_%d" % [int(-z), int(sx * 10.0)]
			if rng.randf() < 0.5:
				PlaceDetail.weeds(root, PlaceKit.on_ground(root, sx * 2.0, z - 3.0), int(-z * 10.0) + int(sx), 5, 0.3)
		z -= 3.0
	# zweite Schranke, umgerissen am Boden
	var bp := PlaceKit.on_ground(root, 3.6, BORDER_Z - 4.0)
	BuildKit.box(root, Vector3(0.4, 1.0, 0.4), bp + Vector3(0, 0.5, 0), PlaceDetail.col(Color(0.3, 0.45, 0.32), 0.7), true)
	var arm := Node3D.new()
	arm.position = bp + Vector3(-0.3, 0.12, 0)
	arm.rotation_degrees = Vector3(0, 20, -4)
	root.add_child(arm)
	for k in 7:
		BuildKit.box(arm, Vector3(0.7, 0.11, 0.11), Vector3(-0.4 - k * 0.7, 0, 0), PlaceKit.mat("red" if k % 2 == 0 else "white"), false)
	# Panzersperren (Stahl-Igel)
	var steel := PlaceKit.mat("rust")
	for k in 4:
		var hp := PlaceKit.on_ground(root, (-5.5 if k < 2 else 5.5) + (k % 2) * 1.6 * (-1.0 if k < 2 else 1.0), BORDER_Z - 7.0 - (k % 2) * 1.5)
		var hog := Node3D.new()
		hog.position = hp + Vector3(0, 0.55, 0)
		hog.rotation_degrees.y = k * 37.0
		root.add_child(hog)
		for a in 3:
			BuildKit.box(hog, Vector3(1.6, 0.14, 0.14), Vector3.ZERO, steel, a == 0, [Vector3(0, 0, 45), Vector3(0, 0, -45), Vector3(0, 90, 45)][a])
	# Pass-Kontrollhütte (Ruine): Betonkasten, halbes Dach, Schild halb abgefallen
	var hut := Node3D.new()
	hut.name = "PassControl"
	hut.position = PlaceKit.on_ground(root, -8.5, BORDER_Z - 4.5, 0.05)
	root.add_child(hut)
	var grey := PlaceDetail.col(Color(0.55, 0.55, 0.52), 0.9)
	BuildKit.wall(hut, Vector2(-1.6, 1.2), Vector2(1.6, 1.2), 0.0, 2.4, 0.2, grey, [Vector4(2.2, 0.9, 0.0, 2.0)], "Front")
	BuildKit.wall(hut, Vector2(1.6, -1.2), Vector2(-1.6, -1.2), 0.0, 2.4, 0.2, grey, [Vector4(1.6, 1.0, 0.9, 1.8)], "Back")
	BuildKit.wall(hut, Vector2(-1.6, -1.2), Vector2(-1.6, 1.2), 0.0, 1.6, 0.2, grey, [], "Left")
	BuildKit.wall(hut, Vector2(1.6, 1.2), Vector2(1.6, -1.2), 0.0, 2.4, 0.2, grey, [Vector4(1.2, 0.9, 0.9, 1.8)], "Right")
	BuildKit.box(hut, Vector3(2.0, 0.15, 2.8), Vector3(0.6, 2.35, 0), conc, false, Vector3(0, 0, -12))
	var sign := Node3D.new()
	sign.position = Vector3(-0.4, 2.0, 1.32)
	sign.rotation_degrees.z = 24.0
	hut.add_child(sign)
	PlaceDetail.sign(sign, "PASOVÁ KONTROLA", Vector3.ZERO, Vector2(1.6, 0.3), 0.0, Color(0.85, 0.85, 0.8), Color(0.1, 0.12, 0.4), 50)
	for k in 5:
		BuildKit.box(hut, Vector3(rng.randf_range(0.2, 0.5), 0.15, rng.randf_range(0.2, 0.4)), Vector3(rng.randf_range(-1.3, 1.3), 0.08, rng.randf_range(-0.9, 0.9)), grey, false, Vector3(0, rng.randf() * 90.0, rng.randf_range(-15, 15)))


## Reste des Eisernen Vorhangs: Stacheldrahtzaun (schiefe Betonpfosten, einige umgefallen), Kontrollstreifen, Signalzaun
## mit weißen Isolatoren an Auslegern.
static func _curtain(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1989
	var wire := PlaceKit.mat("rust")
	var conc := PlaceKit.mat("concrete")
	for row: Array in [[-17.0, 2.3, true], [-22.5, 1.8, false]]:
		var rz: float = row[0]
		var hgt: float = row[1]
		var barbed: bool = row[2]
		var prev := Vector3.INF
		for k in 16:
			var lx := -30.0 + k * 4.0
			if absf(lx) < 3.5:
				prev = Vector3.INF
				continue
			var lp := PlaceKit.on_ground(root, lx, rz + rng.randf_range(-0.4, 0.4))
			var fallen := rng.randf() < 0.2
			var post := Node3D.new()
			post.position = lp
			post.rotation_degrees = Vector3(rng.randf_range(-6, 6), 0, 80.0 if fallen else rng.randf_range(-5, 5))
			root.add_child(post)
			BuildKit.box(post, Vector3(0.16, hgt, 0.16), Vector3(0, hgt * 0.5, 0), conc, not fallen)
			if barbed:
				BuildKit.box(post, Vector3(0.12, 0.6, 0.12), Vector3(0, hgt + 0.15, -0.2), conc, false, Vector3(-45, 0, 0))
			else:
				for wy in 5:
					BuildKit.box(post, Vector3(0.3, 0.03, 0.03), Vector3(0.15, 0.4 + wy * 0.3, 0), PlaceKit.mat("metal"), false)
					BuildKit.cylinder(post, 0.04, 0.08, Vector3(0.3, 0.42 + wy * 0.3, 0), PlaceDetail.col(Color(0.92, 0.92, 0.88), 0.2), false, Vector3.ZERO, 0.025, 8)
			if not fallen and prev != Vector3.INF and rng.randf() < 0.8:
				for wy in (4 if barbed else 5):
					var y0: float = 0.4 + wy * (0.5 if barbed else 0.3)
					var off := Vector3(0.3, 0.02, 0) if not barbed else Vector3.ZERO
					var a := prev + Vector3(0, y0, 0) + off
					var b := lp + Vector3(0, y0 + rng.randf_range(-0.25, 0.1), 0) + off
					BuildKit.beam_between(root, a, b, 0.012 if barbed else 0.008, wire)
			prev = Vector3.INF if fallen else lp
	# Kontrollstreifen dazwischen (früher geeggt, heute verwildert)
	var strip_mat := PlaceDetail.col(Color(0.32, 0.28, 0.22), 1.0)
	DerWal.strip(root, Vector2(-30, -19.8), Vector2(-3.5, -19.8), 3.6, 3.6, strip_mat, 0.03)
	DerWal.strip(root, Vector2(3.5, -19.8), Vector2(30, -19.8), 3.6, 3.6, strip_mat, 0.03)
	for k in 6:
		PlaceDetail.weeds(root, PlaceKit.on_ground(root, rng.randf_range(-28, 28), -19.8 + rng.randf_range(-1.5, 1.5)), 1989 + k, 6, 0.5)


## Umgekippter Wachturm drüben (Holzbeine, Kanzel, Scheinwerfer zerschlagen, Leiter).
static func _watchtower(root: Node3D) -> void:
	var tw := Node3D.new()
	tw.name = "Watchtower"
	tw.position = PlaceKit.on_ground(root, 15.0, -25.0)
	tw.rotation_degrees = Vector3(0, 25, -16)
	root.add_child(tw)
	var wood := PlaceKit.mat("wood_old")
	for lx: float in [-1.2, 1.2]:
		for lz: float in [-1.2, 1.2]:
			BuildKit.box(tw, Vector3(0.18, 6.4, 0.18), Vector3(lx * (1.0 - 0.1), 3.2, lz * 0.9), wood, true, Vector3(lz * 3.0, 0, -lx * 3.0))
	for y: float in [1.8, 3.8]:
		for s: float in [-1.0, 1.0]:
			BuildKit.beam_between(tw, Vector3(-1.15, y, s * 1.1), Vector3(1.15, y + 1.6, s * 1.1), 0.06, wood)
	BuildKit.box(tw, Vector3(3.2, 0.15, 3.2), Vector3(0, 6.3, 0), wood, false)
	for s in 4:
		var n := Node3D.new()
		n.rotation_degrees.y = s * 90.0
		tw.add_child(n)
		BuildKit.box(n, Vector3(3.2, 1.0, 0.1), Vector3(0, 6.9, 1.55), wood, false)
		BuildKit.box(n, Vector3(3.2, 0.06, 0.12), Vector3(0, 8.2, 1.55), wood, false)
	for k in 4:
		BuildKit.box(tw, Vector3(0.1, 1.3, 0.1), Vector3([-1.5, 1.5, -1.5, 1.5][k], 7.85, [-1.5, -1.5, 1.5, 1.5][k]), wood, false)
	BuildKit.box(tw, Vector3(3.7, 0.12, 3.7), Vector3(0, 8.6, 0), PlaceKit.mat("tin"), false, Vector3(0, 0, 8))
	BuildKit.cylinder(tw, 0.28, 0.4, Vector3(1.2, 7.7, 1.2), PlaceDetail.col(Color(0.2, 0.25, 0.2), 0.5, 0.5), false, Vector3(90, 0, 0), -1.0, 12)
	BuildKit.cylinder(tw, 0.25, 0.02, Vector3(1.2, 7.7, 1.42), PlaceDetail.col(Color(0.1, 0.1, 0.1), 0.2), false, Vector3(90, 0, 0), -1.0, 12)
	for k in 12:
		BuildKit.box(tw, Vector3(0.5, 0.04, 0.05), Vector3(0, 0.4 + k * 0.5, -1.3), wood, false)
	for sx: float in [-0.23, 0.23]:
		BuildKit.box(tw, Vector3(0.06, 6.6, 0.06), Vector3(sx, 3.3, -1.3), wood, false)   # Holme der Leiter
	# losgerissene Bretter am Boden
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in 6:
		BuildKit.box(root, Vector3(0.12, 0.03, rng.randf_range(1.0, 2.4)), PlaceKit.on_ground(root, 12.0 + rng.randf_range(-3, 3), -22.0 + rng.randf_range(-2, 2), 0.04), wood, false, Vector3(0, rng.randf() * 180.0, 0))


## Funkhütte „Grenzfunk Bučina“: Bretterhütte mit Antennenmast (rotes Blinklicht), Funkgerät läuft, niemand da, frische Erde
## und Wurzeln auf dem Boden. Von Zeit zu Zeit knackt es im Lautsprecher.
static func _radio_hut(root: Node3D) -> void:
	var h := Node3D.new()
	h.name = "RadioHut"
	h.position = PlaceKit.on_ground(root, -14.0, BORDER_Z + 0.5, 0.1)
	h.rotation_degrees.y = 90.0
	root.add_child(h)
	var wood := PlaceKit.mat("wood_old")
	BuildKit.wall(h, Vector2(-1.3, 1.1), Vector2(1.3, 1.1), 0.0, 2.3, 0.12, wood, [Vector4(0.8, 0.85, 0.0, 1.95), Vector4(1.9, 0.7, 1.0, 1.6)], "Front")
	BuildKit.wall(h, Vector2(1.3, -1.1), Vector2(-1.3, -1.1), 0.0, 2.3, 0.12, wood, [], "Back")
	BuildKit.wall(h, Vector2(-1.3, -1.1), Vector2(-1.3, 1.1), 0.0, 2.3, 0.12, wood, [], "Left")
	BuildKit.wall(h, Vector2(1.3, 1.1), Vector2(1.3, -1.1), 0.0, 2.3, 0.12, wood, [Vector4(1.1, 0.6, 1.0, 1.6)], "Right")
	BuildKit.box(h, Vector3(3.0, 0.08, 2.7), Vector3(0, 2.37, 0.05), PlaceKit.mat("tin"), true, Vector3(-3, 0, 0))
	BuildKit.box(h, Vector3(2.5, 0.04, 2.1), Vector3(0, 0.02, 0), PlaceKit.mat("wood_h"), false)
	var door := Node3D.new()
	door.position = Vector3(-0.38, 0, 1.12)
	door.rotation_degrees.y = -110.0
	h.add_child(door)
	BuildKit.box(door, Vector3(0.82, 1.92, 0.05), Vector3(0.41, 0.97, 0), wood, false)
	PlaceDetail.sign(h, "GRENZFUNK BUČINA\nrelé · Relais", Vector3(0.4, 2.1, 1.18), Vector2(1.1, 0.3), 0.0, Color(0.9, 0.9, 0.86), Color(0.1, 0.1, 0.1), 40)
	# drinnen: Tisch, Funkgerät an (grüne Leuchte), Tasse, Block, Stuhl zurückgeschoben
	PlaceDetail.table(h, Vector3(0.2, 0.04, -0.7), Vector3(1.4, 0.75, 0.6), "table")
	var radio := Node3D.new()
	radio.name = "Radio"
	radio.position = Vector3(0.3, 0.8, -0.8)
	h.add_child(radio)
	BuildKit.box(radio, Vector3(0.5, 0.2, 0.3), Vector3(0, 0.1, 0), PlaceDetail.col(Color(0.2, 0.24, 0.2), 0.5, 0.3), false)
	var led := BuildKit.emissive_mat(Color(0.2, 1.0, 0.3), 2.0)
	BuildKit.box(radio, Vector3(0.04, 0.03, 0.01), Vector3(-0.15, 0.15, 0.155), led, false)
	BuildKit.box(radio, Vector3(0.18, 0.06, 0.01), Vector3(0.08, 0.12, 0.155), BuildKit.emissive_mat(Color(1.0, 0.6, 0.2), 0.8), false)
	BuildKit.box(radio, Vector3(0.06, 0.2, 0.06), Vector3(-0.32, 0.12, 0.05), PlaceDetail.col(Color(0.08, 0.08, 0.08)), false, Vector3(0, 0, 18))
	BuildKit.cylinder(h, 0.04, 0.09, Vector3(-0.2, 0.84, -0.55), PlaceDetail.col(Color(0.85, 0.85, 0.82), 0.4), false, Vector3.ZERO, -1.0, 10)
	BuildKit.box(h, Vector3(0.15, 0.01, 0.21), Vector3(-0.5, 0.8, -0.65), PlaceKit.mat("paper"), false, Vector3(0, 12, 0))
	PlaceDetail.chair(h, Vector3(0.4, 0.04, 0.3), 160.0, "furn", true)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.4, 1.0, 0.5)
	glow.light_energy = 0.25
	glow.omni_range = 2.5
	glow.shadow_enabled = false
	glow.light_volumetric_fog_energy = 0.0
	glow.position = Vector3(0.3, 1.1, -0.5)
	h.add_child(glow)
	# frische Erde und Wurzeln auf dem Boden
	var soil := PlaceDetail.col(Color(0.16, 0.12, 0.08), 1.0)
	BuildKit.sphere(h, 0.6, Vector3(-0.6, -0.05, 0.3), soil, Vector3(1.4, 0.3, 1.0), 10)
	var root_mat := PlaceDetail.col(Color(0.22, 0.17, 0.12), 0.8)
	for k in 5:
		var a := k * 1.25
		HandKit.tube(h, PackedVector3Array([Vector3(-0.6, 0.05, 0.3), Vector3(-0.6 + cos(a) * 0.5, 0.12, 0.3 + sin(a) * 0.4), Vector3(-0.6 + cos(a + 0.3) * 0.9, 0.03, 0.3 + sin(a + 0.3) * 0.7)]), 0.025, root_mat, 4)
	PlaceKit.inspect(h, "RadioLook", "[E] Funkgerät ansehen", "Es ist an. Auf der Frequenz nur Rauschen – und ganz leise, immer wieder, dieselben Zahlen. Auf dem Boden frische Erde, als wäre jemand aus dem Boden gekommen. Oder hineingegangen.", Vector3(0.3, 0.9, -0.6), Vector3(1.2, 1.2, 1.0))
	# Knacken im Lautsprecher
	var timer := Timer.new()
	timer.wait_time = 11.0
	timer.autostart = true
	h.add_child(timer)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(radio) and radio.is_inside_tree():
			SoundBank.play_at(radio, "static", radio.global_position, -16.0, randf_range(0.8, 1.1))
			timer.wait_time = randf_range(8.0, 22.0))
	# Antennenmast mit rotem Blinklicht, Abspannseile
	var mp := Vector3(-1.9, 0, 0)
	var mast_mat := PlaceDetail.col(Color(0.75, 0.75, 0.72), 0.5, 0.6)
	BuildKit.cylinder(h, 0.06, 10.0, mp + Vector3(0, 5.0, 0), mast_mat, true, Vector3.ZERO, 0.035, 8)
	for k in 4:
		BuildKit.box(h, Vector3(1.2 - k * 0.2, 0.03, 0.03), mp + Vector3(0, 6.0 + k * 1.1, 0), mast_mat, false, Vector3(0, k * 45.0, 0))
	var red := BuildKit.emissive_mat(Color(1.0, 0.12, 0.06), 2.5)
	var lamp := BuildKit.sphere(h, 0.09, mp + Vector3(0, 10.05, 0), red, Vector3.ONE, 8)
	var blink := lamp.create_tween().set_loops()
	blink.tween_property(red, "emission_energy_multiplier", 0.0, 0.05).set_delay(1.1)
	blink.tween_property(red, "emission_energy_multiplier", 2.5, 0.05).set_delay(0.9)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var anchor := Vector3(mp.x + cos(a) * 4.0, 0, mp.z + sin(a) * 4.0)
		var wp := h.transform * anchor
		var gy := _g(root, wp.x, wp.z) - h.position.y
		PlaceDetail.cable(h, mp + Vector3(0, 7.0, 0), Vector3(anchor.x, gy + 0.1, anchor.z), 0.08, 0.006, Color(0.4, 0.4, 0.4))


## Gedenkkreuz für die Toten am Eisernen Vorhang: Holzkreuz, Tafel, Kranz, Grablichter – eines brennt frisch.
static func _memorial(root: Node3D) -> void:
	var m := Node3D.new()
	m.name = "Memorial"
	m.position = PlaceKit.on_ground(root, -7.5, BORDER_Z + 3.0)
	m.rotation_degrees.y = 160.0
	root.add_child(m)
	var wood := PlaceKit.mat("wood_old")
	BuildKit.box(m, Vector3(1.2, 0.3, 0.8), Vector3(0, 0.15, 0), PlaceKit.mat("stone"), true)
	BuildKit.box(m, Vector3(0.14, 2.4, 0.12), Vector3(0, 1.45, -0.2), wood, false)
	BuildKit.box(m, Vector3(1.0, 0.14, 0.12), Vector3(0, 2.05, -0.2), wood, false)
	BuildKit.box(m, Vector3(0.6, 0.16, 0.06), Vector3(0, 2.4, -0.12), wood, false, Vector3(0, 0, 0))
	PlaceDetail.sign(m, "DEN OPFERN DES\nEISERNEN VORHANGS\n1948 – 1989", Vector3(0, 1.35, -0.12), Vector2(0.55, 0.36), 0.0, Color(0.6, 0.55, 0.42), Color(0.1, 0.08, 0.05), 40)
	var wreath := PackedVector3Array()
	for k in 25:
		var a := TAU * k / 24.0
		wreath.append(Vector3(cos(a) * 0.28, 0.9 + sin(a) * 0.28, -0.1))
	HandKit.tube(m, wreath, 0.06, PlaceDetail.col(Color(0.12, 0.25, 0.12), 0.9), 6)
	BuildKit.box(m, Vector3(0.08, 0.3, 0.02), Vector3(0.12, 0.7, -0.07), PlaceDetail.col(Color(0.7, 0.1, 0.08), 0.6), false, Vector3(0, 0, 15))
	for k in 4:
		var cp := Vector3(-0.42 + k * 0.28, 0.3, 0.15 + (k % 2) * 0.12)
		BuildKit.cylinder(m, 0.045, 0.12, cp + Vector3(0, 0.06, 0), PlaceDetail.col(Color(0.7, 0.1, 0.08), 0.3), false, Vector3.ZERO, -1.0, 10)
	# die eine Kerze, die brennt – obwohl niemand hier ist
	var cp := Vector3(0.14, 0.42, 0.27)
	var flame := BuildKit.emissive_mat(Color(1.0, 0.7, 0.3), 3.0)
	BuildKit.sphere(m, 0.018, cp + Vector3(0, 0.03, 0), flame, Vector3(0.7, 1.6, 0.7), 6)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.65, 0.3)
	l.light_energy = 0.6
	l.omni_range = 2.5
	l.shadow_enabled = false
	l.light_volumetric_fog_energy = 0.0
	l.position = cp + Vector3(0, 0.1, 0)
	m.add_child(l)
	var tw := l.create_tween().set_loops()
	tw.tween_property(l, "light_energy", 0.45, 0.13)
	tw.tween_property(l, "light_energy", 0.65, 0.17)
	tw.tween_property(l, "light_energy", 0.5, 0.09)
	PlaceKit.inspect(m, "CandleLook", "[E] Grablicht ansehen", "Eine Kerze brennt, frisch angezündet. Der Schnee rund um das Kreuz ist unberührt.", cp, Vector3(0.8, 0.8, 0.8))
