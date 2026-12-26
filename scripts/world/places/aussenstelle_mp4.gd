class_name AussenstelleMP4
extends RefCounted
## Außenstelle Messpunkt 4 von ReZort Industries (Christian 14.12.2026: „neu und mit Liebe gestalten“).
## Eine Forschungsstation mitten im Grenzwald, überstürzt geräumt: Doppelzaun mit Stacheldrahtrollen, Schiebetor halb offen,
## Wachhaus mit Drehkreuz (Medkit, Stefanies Polaroid), Hauptgebäude „Main“ mit Flur, Büros, Labor, Schlafraum (Notizen und Funde
## wie bisher), Hubschrauberlandeplatz mit Windsack, Fuhrpark, Dieseltank und Aggregat, Bohrkernlager, Messpfähle mit Kabeln,
## Antennenmast mit Schüssel, Tonne mit verbrannten Akten – und Schacht B mit Förderturm, aus dessen Boden fremde Wurzeln brechen.
## Lokal: +z = Süden (Tor), Gelände eben bis etwa ±40 m.

const FENCE := Rect2(-38.0, -30.0, 76.0, 58.0)   ## Zaun: x -38..38, z -30..28
const GATE_X := Vector2(-1.0, 7.0)               ## Toröffnung im Südzaun


static func build(root: Node3D) -> void:
	_grounds(root)
	_fence(root)
	var guard := _guard(root, Vector3(-5.0, 0, 23.5))
	var main := _main(root)
	_main_inside(main)
	_helipad(root, Vector3(13.0, 0, 9.0))
	_motor_pool(root)
	_utilities(root)
	_measuring(root)
	var sh := _shaft_b(root, Vector3(22.0, 0, -9.0))
	_roots(root, sh)
	_yard(root, guard)


static func _g(root: Node3D, x: float, z: float) -> float:
	return PlaceKit.ground(root, x, z)


# --- Boden ------------------------------------------------------------------------------------------

static func _grounds(root: Node3D) -> void:
	PlaceDetail.ground_patch(root, Rect2(FENCE.position + Vector2(0.5, 0.5), FENCE.size - Vector2(1, 1)), PlaceKit.mat("gravel"), 0.03, 4.0, "Gravel")
	var asphalt := PlaceKit.mat("asphalt")
	PlaceDetail.ground_patch(root, Rect2(-1.0, 3.0, 8.0, 25.0), asphalt, 0.05, 2.0, "Drive")            # Tor -> Hof
	PlaceDetail.ground_patch(root, Rect2(-22.0, -2.2, 46.0, 5.5), asphalt, 0.05, 2.0, "Apron")          # vor dem Hauptgebäude
	PlaceDetail.ground_patch(root, Rect2(20.0, 14.0, 16.0, 10.0), asphalt, 0.05, 2.0, "Parking")
	var paint := PlaceDetail.col(Color(0.86, 0.86, 0.82), 0.7)
	for k in 6:
		PlaceDetail.ground_line(root, Vector2(20.5 + k * 3.0, 14.5), Vector2(20.5 + k * 3.0, 20.0), 0.1, paint, 0.06)
	PlaceDetail.ground_text(root, "STOP", Vector2(3.0, 20.0), 180.0, 0.006, Color(0.86, 0.86, 0.82), 0.06)
	PlaceDetail.ground_line(root, Vector2(-0.5, 21.0), Vector2(6.5, 21.0), 0.35, paint, 0.06)


# --- Zaun und Tor -------------------------------------------------------------------------------------

## Doppelzaun: innen Maschendraht mit Stacheldrahtrolle obendrauf, außen niedriger Warnzaun mit Schildern; Kameras an
## den Ecken; Schiebetor halb aufgeschoben, Schranke hochgeklappt.
static func _fence(root: Node3D) -> void:
	var r := FENCE
	var pts := [Vector2(GATE_X.y, r.end.y), Vector2(r.end.x, r.end.y), Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.position.y),
			Vector2(r.position.x, r.end.y), Vector2(GATE_X.x, r.end.y)]
	PlaceKit.fence(root, pts, 2.6)
	var wire := PlaceDetail.col(Color(0.55, 0.56, 0.55), 0.35, 0.8)
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var d := b - a
		var n := int(d.length() / 3.0)
		for k in n:
			var p := a + d * (k + 0.5) / n
			var c := Vector3(p.x, _g(root, p.x, p.y) + 2.78, p.y)
			# Stacheldrahtrolle: Ringe quer zur Zaunlinie
			var ring := Node3D.new()
			ring.position = c
			ring.rotation.y = atan2(d.x, d.y)
			root.add_child(ring)
			HandKit.tube(ring, HandKit.arc(Vector3.ZERO, 0.3, 0, 360, 10, Vector3.RIGHT, Vector3.UP), 0.008, wire, 4, Vector3(0, 0, 1))
		# Warnschilder alle 12 m außen
		var m := int(d.length() / 12.0)
		for k in m:
			var p := a + d * (k + 0.5) / m
			var out := Vector2(-d.y, d.x).normalized()
			if (p + out - r.get_center()).length() < (p - r.get_center()).length():
				out = -out
			var sp := Vector3(p.x + out.x * 0.08, _g(root, p.x, p.y) + 1.4, p.y + out.y * 0.08)
			PlaceDetail.sign(root, "SPERRGEBIET\nBetreten verboten!\nReZort Industries", sp, Vector2(0.5, 0.34), rad_to_deg(atan2(out.x, out.y)), Color(0.95, 0.95, 0.92), Color(0.7, 0.08, 0.06), 20)
	# Kameras an den Ecken (schauen in den Hof)
	for c: Vector2 in [Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y)]:
		var cp := Vector3(c.x, _g(root, c.x, c.y) + 3.4, c.y)
		BuildKit.cylinder(root, 0.06, 3.4, cp - Vector3(0, 1.7, 0), PlaceKit.mat("metal"), true, Vector3.ZERO, -1.0, 8)
		var cam := Node3D.new()
		cam.position = cp
		cam.rotation.y = atan2(-c.x, -c.y)
		root.add_child(cam)
		BuildKit.box(cam, Vector3(0.16, 0.14, 0.38), Vector3(0, 0, 0.12), PlaceDetail.col(Color(0.9, 0.9, 0.88), 0.4), false, Vector3(-18, 0, 0))
		BuildKit.box(cam, Vector3(0.03, 0.03, 0.01), Vector3(0.05, 0.03, 0.31), BuildKit.emissive_mat(Color(1, 0.1, 0.05), 1.2), false)
	# Schiebetor: Torflügel halb aufgeschoben (liegt vor dem Zaun), Laufschiene, Schranke hochgeklappt
	var gate := Node3D.new()
	gate.name = "SlidingGate"
	gate.position = PlaceKit.on_ground(root, GATE_X.y + 4.0, r.end.y + 0.35)
	root.add_child(gate)
	var steel := PlaceDetail.col(Color(0.62, 0.64, 0.62), 0.35, 0.7)
	BuildKit.box(gate, Vector3(8.0, 0.08, 0.08), Vector3(0, 0.15, 0), steel, false)
	BuildKit.box(gate, Vector3(8.0, 0.08, 0.08), Vector3(0, 2.4, 0), steel, false)
	for k in 9:
		BuildKit.box(gate, Vector3(0.05, 2.3, 0.05), Vector3(-4.0 + k * 1.0, 1.27, 0), steel, false)
	BuildKit.beam_between(gate, Vector3(-4.0, 0.2, 0), Vector3(4.0, 2.35, 0), 0.06, steel)
	BuildKit.collider_box(gate, Vector3(8.0, 2.5, 0.12), Vector3(0, 1.25, 0))
	for k in 2:
		BuildKit.cylinder(gate, 0.1, 0.08, Vector3(-3.5 + k * 7.0, 0.1, 0), PlaceKit.mat("dark"), false, Vector3(90, 0, 0), -1.0, 10)
	BuildKit.box(root, Vector3(16.0, 0.06, 0.2), PlaceKit.on_ground(root, GATE_X.y + 4.0, r.end.y + 0.35, 0.03) - Vector3(4.0, 0, 0), steel, false)
	var bar := PlaceKit.on_ground(root, GATE_X.x - 0.2, r.end.y - 2.0)
	BuildKit.box(root, Vector3(0.5, 1.0, 0.5), bar + Vector3(0, 0.5, 0), PlaceDetail.col(Color(0.85, 0.15, 0.1), 0.5), true)
	var arm := Node3D.new()
	arm.position = bar + Vector3(0.3, 0.95, 0)
	arm.rotation_degrees.z = 78.0
	root.add_child(arm)
	for k in 8:
		BuildKit.box(arm, Vector3(0.75, 0.1, 0.1), Vector3(0.375 + k * 0.75, 0, 0), PlaceDetail.col(Color(0.95, 0.95, 0.92) if k % 2 == 0 else Color(0.85, 0.12, 0.1), 0.5), false)
	# Firmenschild am Tor
	var sgp := PlaceKit.on_ground(root, GATE_X.x - 4.5, r.end.y + 1.6)
	for sx: float in [-1.1, 1.1]:
		BuildKit.box(root, Vector3(0.12, 2.8, 0.12), sgp + Vector3(sx, 1.4, 0), steel, true)
	var board := PlaceDetail.sign(root, "ReZort Industries\nAußenstelle Messpunkt 4\n\nSperrgebiet – Zutritt nur mit Ausweis\nVideoüberwacht", sgp + Vector3(0, 2.0, 0.08), Vector2(2.4, 1.2), 0.0, Color(0.12, 0.2, 0.32), Color(0.95, 0.95, 0.9), 30)
	_logo(board, Vector3(-0.85, 0.32, 0.012), 0.18)


## Firmenzeichen „WURZELWERK“: Kreis mit drei verzweigten Wurzeln nach unten.
static func _logo(parent: Node3D, pos: Vector3, s: float, tone: Color = Color(0.65, 0.85, 0.75)) -> void:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	n.name = "ReZortLogo"
	n.scale.z = 0.35   # flach wie aufgedruckt
	var c := PlaceDetail.col(tone, 0.5)
	HandKit.tube(n, HandKit.arc(Vector3.ZERO, s, 0, 360, 18, Vector3.RIGHT, Vector3.UP), s * 0.08, c, 5, Vector3(0, 0, 1))
	for k in 3:
		var x := (k - 1) * s * 0.45
		HandKit.tube(n, PackedVector3Array([Vector3(x * 0.4, s * 0.5, 0), Vector3(x, -s * 0.1, 0), Vector3(x * 1.3, -s * 0.7, 0)]), s * 0.06, c, 4, Vector3(0, 0, 1))
		HandKit.tube(n, PackedVector3Array([Vector3(x, -s * 0.1, 0), Vector3(x + s * 0.25 * (1 if k != 0 else -1), -s * 0.55, 0)]), s * 0.04, c, 4, Vector3(0, 0, 1))


# --- Wachhaus -------------------------------------------------------------------------------------

## Wachhaus am Tor: Beton, rundum Fenster, Drehkreuz daneben, Schlüsselbrett, Monitore, Besucherbuch; Stefanies Polaroid
## klemmt innen an der Scheibe (Notiz stef_polaroid), Verbandskästen im Regal.
static func _guard(root: Node3D, at: Vector3) -> Node3D:
	var g := Node3D.new()
	g.name = "Guard"
	g.position = PlaceKit.on_ground(root, at.x, at.z, 0.12)
	root.add_child(g)
	var conc := PlaceKit.mat("concrete")
	BuildKit.box(g, Vector3(3.4, 0.9, 3.0), Vector3(0, -0.42, 0), PlaceKit.mat("stone_dark"), true)
	var win := [Vector4(1.6, 2.4, 0.9, 2.1)]
	var side := [Vector4(1.4, 1.6, 0.9, 2.1)]
	for w: Array in [[Vector2(-1.6, 1.4), Vector2(1.6, 1.4), win, "Front"], [Vector2(1.6, -1.4), Vector2(-1.6, -1.4), [], "Back"],
			[Vector2(-1.6, -1.4), Vector2(-1.6, 1.4), side, "Left"], [Vector2(1.6, 1.4), Vector2(1.6, -1.4), [Vector4(1.6, 0.9, 0.0, 2.1)], "Right"]]:
		var wall := BuildKit.wall(g, w[0], w[1], 0.0, 2.6, 0.16, conc, w[2], w[3])
		for o: Vector4 in w[2]:
			if o.z > 0.01:
				PlaceDetail.window(wall, Vector3(o.x, o.z, 0), 0.0, o.y, o.w - o.z, 0.16, "rect", Color(0.5, 0.56, 0.58, 0.35), "steel_dark", 1, false, "concrete")
			else:
				PlaceDetail.door(wall, Vector3(o.x, 0, -0.04), 0.0, 0.86, 2.05, "steel", 75.0)
	BuildKit.box(g, Vector3(3.8, 0.18, 3.4), Vector3(0, 2.69, 0), conc, true)
	BuildKit.box(g, Vector3(3.0, 0.04, 2.6), Vector3(0, 0.02, 0), PlaceDetail.col(Color(0.4, 0.42, 0.42), 0.6), false)
	PlaceDetail.sign(g, "PFORTE", Vector3(0, 2.4, 1.49), Vector2(0.8, 0.22), 0.0, Color(0.12, 0.2, 0.32), Color(0.95, 0.95, 0.9), 26)
	PlaceDetail.lamp(g, Vector3(0.9, 2.35, 1.48), "cage", false)
	# Pult unter dem Fenster: Monitore (einer zeigt noch ein Bild), Telefon, Besucherbuch, Stuhl
	var dark := PlaceDetail.col(Color(0.07, 0.07, 0.08), 0.5)
	BuildKit.box(g, Vector3(2.6, 0.06, 0.6), Vector3(0, 0.82, 1.0), PlaceKit.mat("table"), true)
	BuildKit.box(g, Vector3(2.6, 0.78, 0.05), Vector3(0, 0.4, 0.75), PlaceDetail.col(Color(0.5, 0.52, 0.52), 0.5, 0.4), false)
	for k in 2:
		BuildKit.box(g, Vector3(0.36, 0.28, 0.24), Vector3(-0.8 + k * 0.5, 1.0, 1.1), dark, false)
		BuildKit.box(g, Vector3(0.32, 0.22, 0.004), Vector3(-0.8 + k * 0.5, 1.0, 0.979), BuildKit.emissive_mat(Color(0.25, 0.32, 0.28), 0.6 if k == 0 else 0.0), false)
	BuildKit.box(g, Vector3(0.2, 0.06, 0.16), Vector3(0.4, 0.88, 1.0), PlaceDetail.col(Color(0.8, 0.78, 0.7), 0.5), false)
	BuildKit.box(g, Vector3(0.32, 0.03, 0.22), Vector3(0.9, 0.86, 0.95), PlaceDetail.col(Color(0.15, 0.25, 0.45), 0.7), false, Vector3(0, 12, 0))
	PlaceDetail.office_chair(g, Vector3(0.1, 0.04, 0.2), 20.0)
	# Polaroid an der Scheibe (innen)
	BuildKit.box(g, Vector3(0.09, 0.1, 0.004), Vector3(1.05, 1.85, 1.32), BuildKit.color_mat(Color(0.92, 0.92, 0.88)), false)
	BuildKit.box(g, Vector3(0.075, 0.07, 0.003), Vector3(1.05, 1.86, 1.317), BuildKit.color_mat(Color(0.25, 0.3, 0.22)), false)
	PlaceKit.note(g, "stef_polaroid", Vector3(1.05, 1.6, 1.2), true)
	# Schlüsselbrett, Regal mit Verbandskästen (Fund)
	var kb := PlaceDetail.sign(g, "SCHLÜSSEL", Vector3(-1.5, 1.6, -0.3), Vector2(0.45, 0.5), 90.0, Color(0.6, 0.45, 0.28), Color(0.95, 0.95, 0.9), 22)
	for k in 8:
		BuildKit.box(kb, Vector3(0.015, 0.06, 0.01), Vector3(-0.15 + (k % 4) * 0.1, -0.05 - (k / 4) * 0.13, 0.02), PlaceKit.mat("metal") if k != 5 else PlaceDetail.col(Color(0.7, 0.6, 0.3), 0.3, 0.8), false)
	PlaceDetail.shelf(g, Vector3(0.6, 0.04, -1.15), 0.0, Vector3(1.2, 1.6, 0.35), 3, "cabinet")
	PlaceKit.loot(g, "Medkit", "medkit", 2, Vector3(-0.8, 0.06, -0.8), "medkit")
	PlaceDetail.clutter(g, Vector3(0.6, 0.6, -1.15), Vector2(1.1, 0.3), 911, 4, ["binders", "boxes"])
	# Drehkreuz neben dem Wachhaus
	var tp := Vector3(2.4, 0, 0.4)
	for k in 3:
		BuildKit.box(g, Vector3(0.05, 1.4, 0.05), tp + Vector3(0, 0.4, -0.4 + k * 0.4), PlaceKit.mat("metal"), true)
	for k in 3:
		var a := k * 120.0
		BuildKit.box(g, Vector3(0.55, 0.04, 0.04), tp + Vector3(0.27, 0, 0).rotated(Vector3.UP, deg_to_rad(a)) + Vector3(0, 0.95, 0), PlaceKit.mat("metal"), false, Vector3(0, a, 0))
	BuildKit.box(g, Vector3(0.2, 0.3, 0.12), tp + Vector3(0, 1.25, 0.45), dark, false)
	BuildKit.box(g, Vector3(0.05, 0.04, 0.005), tp + Vector3(0, 1.3, 0.513), BuildKit.emissive_mat(Color(1, 0.15, 0.1), 1.2), false)
	return g


# --- Hauptgebäude -----------------------------------------------------------------------------------

const MX := 12.0     ## halbe Länge
const MZ := 5.5      ## halbe Tiefe
const MH := 3.2      ## Raumhöhe
const CORR := 2.2    ## Flurwand (z): Räume nördlich, Flur südlich


## Flachdachbau aus Beton mit Fensterbändern, Vordach über dem Eingang, Firmenschild, Klimageräte und Antennen auf dem Dach.
## Innen: Flur entlang der Front, drei Räume (Büro West, Labor Mitte, Schlafraum Ost).
static func _main(root: Node3D) -> Node3D:
	var h := Node3D.new()
	h.name = "Main"
	h.position = PlaceKit.on_ground(root, -10.0, -8.0, 0.2)
	root.add_child(h)
	var conc := PlaceKit.mat("concrete")
	BuildKit.box(h, Vector3(MX * 2.0 + 0.4, 1.4, MZ * 2.0 + 0.4), Vector3(0, -0.7, 0), PlaceKit.mat("stone_dark"), true)
	BuildKit.box(h, Vector3(MX * 2.0 - 0.2, 0.04, MZ * 2.0 - 0.2), Vector3(0, 0.02, 0), PlaceDetail.col(Color(0.5, 0.52, 0.5), 0.5), false)
	var t := 0.24
	var front := [Vector4(3.0, 2.2, 1.0, 2.4), Vector4(7.5, 2.2, 1.0, 2.4), Vector4(12.0, 1.8, 0.0, 2.3), Vector4(16.5, 2.2, 1.0, 2.4), Vector4(21.0, 2.2, 1.0, 2.4)]
	var back := [Vector4(3.0, 2.6, 1.1, 2.4), Vector4(9.5, 2.4, 1.1, 2.4), Vector4(14.0, 2.6, 1.1, 2.4), Vector4(19.0, 1.0, 0.0, 2.1), Vector4(21.5, 1.6, 1.1, 2.4)]
	var side := [Vector4(2.5, 1.4, 1.1, 2.4)]
	var walls := {
		"Front": [BuildKit.wall(h, Vector2(-MX, MZ), Vector2(MX, MZ), 0.0, MH, t, conc, front, "Front"), front],
		"Back": [BuildKit.wall(h, Vector2(MX, -MZ), Vector2(-MX, -MZ), 0.0, MH, t, conc, back, "Back"), back],
		"West": [BuildKit.wall(h, Vector2(-MX, -MZ), Vector2(-MX, MZ), 0.0, MH, t, conc, side, "West"), side],
		"East": [BuildKit.wall(h, Vector2(MX, MZ), Vector2(MX, -MZ), 0.0, MH, t, conc, side, "East"), side],
	}
	for key: String in walls:
		var w: Node3D = walls[key][0]
		for o: Vector4 in walls[key][1]:
			if o.z > 0.01:
				PlaceDetail.window(w, Vector3(o.x, o.z, 0), 0.0, o.y, o.w - o.z, t, "rect", Color(0.42, 0.5, 0.52, 0.35), "steel_dark", 1, key == "Back", "concrete")
	# Eingang: Glastür (ein Flügel offen), Hintertür (Stahl, offen)
	RasthausWaldblick._glass_door(walls["Front"][0], 12.0, 1.8, 2.3, ["ZUTRITT NUR\nMIT AUSWEIS", "ZIEHEN"])
	PlaceDetail.door(walls["Back"][0], Vector3(19.0, 0, -t * 0.25), 0.0, 0.96, 2.06, "steel", 55.0)
	# Innenwände: Flur, Raumtrennungen
	var plaster := PlaceDetail.col(Color(0.82, 0.83, 0.8), 0.9)
	BuildKit.wall(h, Vector2(-MX + t * 0.5, CORR), Vector2(MX - t * 0.5, CORR), 0.0, MH, 0.14, plaster,
			[Vector4(4.0 - t * 0.5, 1.0, 0.0, 2.1), Vector4(12.0 - t * 0.5, 1.0, 0.0, 2.1), Vector4(20.0 - t * 0.5, 1.0, 0.0, 2.1), Vector4(9.5 - t * 0.5, 2.0, 1.1, 2.0)], "Corridor")
	for x: float in [-4.0, 4.0]:
		BuildKit.wall(h, Vector2(x, -MZ + t * 0.5), Vector2(x, CORR), 0.0, MH, 0.14, plaster, [], "Partition")
	# Glasscheibe ins Labor (Fenster in der Flurwand)
	BuildKit.box(h, Vector3(1.9, 0.9, 0.01), Vector3(-2.5, 1.55, CORR), PlaceKit.mat("glass"), false)
	# Innentüren (offen)
	for x: float in [-8.0, 0.0, 8.0]:
		PlaceDetail.door(h, Vector3(x, 0, CORR), 0.0, 0.96, 2.08, "plank", 80.0 if x != 0.0 else 30.0, false, "cabinet")
	# Decke, Dach, Attika
	BuildKit.box(h, Vector3(MX * 2.0, 0.08, MZ * 2.0), Vector3(0, MH - 0.04, 0), PlaceDetail.col(Color(0.88, 0.88, 0.86), 0.9), false)
	var roof := PlaceDetail.col(Color(0.35, 0.36, 0.36), 0.8)
	SnowCover.register(roof)
	BuildKit.box(h, Vector3(MX * 2.0 + 0.5, 0.2, MZ * 2.0 + 0.5), Vector3(0, MH + 0.1, 0), roof, true)
	for sz: float in [-1.0, 1.0]:
		BuildKit.box(h, Vector3(MX * 2.0 + 0.55, 0.4, 0.12), Vector3(0, MH + 0.3, sz * (MZ + 0.22)), conc, false)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(h, Vector3(0.12, 0.4, MZ * 2.0 + 0.55), Vector3(sx * (MX + 0.22), MH + 0.3, 0), conc, false)
	# Dach: Klimageräte, Lüfter, kleine Schüssel, Antennen
	for k in 3:
		var ap := Vector3(-8.0 + k * 6.0, MH + 0.2, -2.5)
		BuildKit.box(h, Vector3(1.4, 0.9, 0.9), ap + Vector3(0, 0.45, 0), PlaceDetail.col(Color(0.85, 0.86, 0.85), 0.4, 0.2), false)
		BuildKit.cylinder(h, 0.35, 0.04, ap + Vector3(0.3, 0.92, 0), PlaceKit.mat("dark"), false, Vector3.ZERO, -1.0, 14)
	BuildKit.cylinder(h, 0.6, 0.08, Vector3(9.0, MH + 1.2, 2.0), PlaceDetail.col(Color(0.9, 0.9, 0.88), 0.4), false, Vector3(60, 200, 0), 0.1, 16)
	BuildKit.box(h, Vector3(0.08, 1.0, 0.08), Vector3(9.0, MH + 0.7, 2.0), PlaceKit.mat("metal"), false)
	for k in 2:
		BuildKit.cylinder(h, 0.02, 3.0, Vector3(10.5 + k * 0.6, MH + 1.7, -4.0), PlaceKit.mat("metal"), false, Vector3.ZERO, 0.01, 6)
	# Vordach am Eingang mit Firmenschild
	var steel := PlaceDetail.col(Color(0.3, 0.32, 0.34), 0.4, 0.6)
	BuildKit.box(h, Vector3(4.2, 0.18, 2.4), Vector3(0, 2.75, MZ + 1.2), steel, false)
	for sx: float in [-1.9, 1.9]:
		BuildKit.box(h, Vector3(0.12, 2.75, 0.12), Vector3(sx, 1.375, MZ + 2.25), steel, true)
	var sign := PlaceDetail.sign(h, "ReZort Industries\nAußenstelle Messpunkt 4", Vector3(0, 2.95, MZ + 2.42), Vector2(3.6, 0.5), 0.0, Color(0.12, 0.2, 0.32), Color(0.95, 0.95, 0.9), 34)
	_logo(sign, Vector3(-1.55, 0, 0.012), 0.18)
	PlaceDetail.lamp(h, Vector3(0, 2.45, MZ + 1.2), "hanging", false, 0.0, Color(1.0, 0.85, 0.6), 1.2, 7.0, 0.22)
	# Hausnummer/Gebäudebuchstabe, Feuerlöscherkasten, Fahrradständer
	PlaceDetail.sign(h, "GEBÄUDE A", Vector3(-MX + 1.0, 2.8, MZ + t * 0.5 + 0.01), Vector2(1.2, 0.3), 0.0, Color(0.95, 0.95, 0.92), Color(0.12, 0.2, 0.32), 28)
	BuildKit.box(h, Vector3(0.4, 0.6, 0.2), Vector3(3.0, 1.2, MZ + 0.22), PlaceDetail.col(Color(0.8, 0.12, 0.1), 0.5), false)
	return h


## Innenleben: Flur (Notlicht rot, Feuerlöscher, Evakuierungsschild, Aushänge, umgekippter Wagen mit Akten), Büro West
## (Schreibtische, Monitore, Aktenschränke, Netzplan mit roten Fäden, Aktenvernichter), Labor Mitte (Abzug, Mikroskop,
## Zentrifuge, Probenkühlschrank, Glastank mit Probe), Schlafraum Ost (Stockbetten, Spinde, Teeküche). Notizen/Funde wie bisher.
static func _main_inside(h: Node3D) -> void:
	var dark := PlaceDetail.col(Color(0.06, 0.06, 0.07), 0.4)
	var grey := PlaceDetail.col(Color(0.62, 0.63, 0.62), 0.5, 0.3)
	var white := PlaceDetail.col(Color(0.9, 0.9, 0.88), 0.4)
	# --- Flur
	for k in 4:
		var ep := Vector3(-9.0 + k * 6.0, 2.85, CORR - 0.1)
		BuildKit.box(h, Vector3(0.3, 0.12, 0.08), ep, BuildKit.emissive_mat(Color(1.0, 0.1, 0.05), 1.8), false)
		if k % 2 == 0:
			var el := OmniLight3D.new()
			el.light_color = Color(1.0, 0.15, 0.08)
			el.light_energy = 0.45
			el.omni_range = 6.0
			el.shadow_enabled = false
			el.light_volumetric_fog_energy = 0.0
			el.position = ep + Vector3(0, -0.2, 0.6)
			h.add_child(el)
	PlaceDetail.sign(h, "EVAKUIERUNG\nSammelplatz: Tor Süd\nUnterlagen NICHT mitnehmen!", Vector3(-3.0, 1.6, CORR + 0.08), Vector2(0.7, 0.45), 0.0, Color(0.95, 0.95, 0.93), Color(0.7, 0.1, 0.08), 26)
	PlaceDetail.sign(h, "NOTAUSGANG →", Vector3(6.0, 2.5, CORR + 0.08), Vector2(0.6, 0.18), 0.0, Color(0.1, 0.55, 0.25), Color(0.95, 0.95, 0.95), 22)
	BuildKit.box(h, Vector3(0.18, 0.5, 0.18), Vector3(-11.6, 0.3, 4.5), PlaceDetail.col(Color(0.8, 0.1, 0.08), 0.4), false)
	var pin := PlaceDetail.sign(h, "AUSHÄNGE", Vector3(-6.5, 1.55, CORR + 0.08), Vector2(1.2, 0.8), 0.0, Color(0.6, 0.45, 0.3), Color(0.2, 0.15, 0.1), 18)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4004
	for k in 6:
		BuildKit.box(pin, Vector3(0.24, 0.3, 0.004), Vector3(-0.42 + (k % 3) * 0.42, 0.12 - (k / 3) * 0.33, 0.012), PlaceDetail.col(Color(0.95, 0.95, 0.9), 0.9), false, Vector3(0, 0, rng.randf_range(-8, 8)))
	# Aktenwagen im Flur umgekippt, Papiere überall
	var cart := Node3D.new()
	cart.position = Vector3(2.0, 0.25, 3.8)
	cart.rotation_degrees = Vector3(0, 20, 85)
	h.add_child(cart)
	BuildKit.box(cart, Vector3(0.9, 0.05, 0.5), Vector3.ZERO, grey, false)
	BuildKit.box(cart, Vector3(0.9, 0.05, 0.5), Vector3(0, 0.45, 0), grey, false)
	PlaceDetail.clutter(h, Vector3(1.0, 0.06, 4.2), Vector2(1.2, 0.8), 4005, 6, ["binders"])
	PlaceDetail.litter(h, Vector3(0, 0.06, 3.8), 7.0, 4006, 70, ["paper", "paper", "paper"], func(x: float, z: float) -> float:
		# drinnen auf dem Boden, draußen im Gras (24.12.: die Zettel vor der Tür schwebten auf Fußbodenhöhe)
		return 0.042 if absf(x) < MX and absf(z) < MZ + 0.1 else PlaceKit.ground(h.get_parent() as Node3D, x + h.position.x, z + h.position.z) - h.position.y + 0.004)
	# --- Büro West
	for k in 3:
		var dp := Vector3(-10.4 + k * 2.4, 0.04, -4.2)
		PlaceDetail.table(h, dp, Vector3(1.6, 0.76, 0.8), "table")
		var scr := BuildKit.emissive_mat(Color(0.1, 0.25, 0.4), 0.9 if k == 1 else 0.0)
		BuildKit.box(h, Vector3(0.5, 0.36, 0.06), dp + Vector3(0, 1.0, -0.2), dark, false)
		BuildKit.box(h, Vector3(0.46, 0.3, 0.005), dp + Vector3(0, 1.0, -0.165), scr, false)
		BuildKit.box(h, Vector3(0.44, 0.02, 0.15), dp + Vector3(0, 0.79, 0.15), dark, false)
		PlaceDetail.office_chair(h, dp + Vector3(0, 0, 0.75), 180.0 + k * 25.0)
		PlaceDetail.clutter(h, dp + Vector3(0.5, 0.76, 0.0), Vector2(0.5, 0.4), 410 + k, 3, ["papers", "binders"])
	PlaceKit.note(h, "ast_wurzelwerk", Vector3(-10.4, 0.82, -4.0))
	PlaceKit.loot(h, "Drive", "rz_drive", 1, Vector3(-8.0, 0.82, -4.05), "card")
	PlaceKit.note(h, "ast_einsatzplan", Vector3(-7.6, 0.82, -4.0))
	for k in 3:
		var fc := Node3D.new()
		fc.position = Vector3(-11.55, 0.04, -1.6 + k * 0.6)
		fc.rotation_degrees.y = 90.0
		h.add_child(fc)
		BuildKit.box(fc, Vector3(0.55, 1.3, 0.5), Vector3(0, 0.65, 0), grey, true)
		for d in 3:
			BuildKit.box(fc, Vector3(0.44, 0.36, 0.02), Vector3(0, 0.25 + d * 0.42, 0.26 + (0.2 if (k == 1 and d == 1) else 0.0)), grey, false)
			if k == 1 and d == 1:
				BuildKit.box(fc, Vector3(0.4, 0.28, 0.26), Vector3(0, 0.25 + d * 0.42, 0.34), PlaceDetail.col(Color(0.3, 0.31, 0.3), 0.7), false)   # offene Lade
			BuildKit.box(fc, Vector3(0.12, 0.03, 0.03), Vector3(0, 0.38 + d * 0.42, 0.28 + (0.2 if (k == 1 and d == 1) else 0.0)), PlaceKit.mat("metal"), false)
	PlaceKit.note(h, "ast_risiken", Vector3(-10.9, 0.06, 1.5))
	PlaceKit.loot(h, "Electronics", "electronics", 4, Vector3(-6.0, 0.06, 1.4), "case")
	# Netzplan an der Wand: Messpunkte MP1–MP6 mit roten Fäden zu „MP4“
	var map := PlaceDetail.sign(h, "MESSNETZ  MP1 – MP6", Vector3(-4.09, 1.75, -1.5), Vector2(2.4, 1.3), -90.0, Color(0.85, 0.88, 0.82), Color(0.15, 0.15, 0.15), 22)
	var mp := [Vector2(-0.8, 0.3), Vector2(-0.3, -0.25), Vector2(0.1, 0.35), Vector2(0.25, -0.05), Vector2(0.7, 0.25), Vector2(0.85, -0.35)]
	for k in mp.size():
		BuildKit.sphere(map, 0.03, Vector3(mp[k].x, mp[k].y - 0.1, 0.015), PlaceDetail.col(Color(0.8, 0.1, 0.08), 0.4), Vector3.ONE, 6)
		if k != 3:
			BuildKit.beam_between(map, Vector3(mp[k].x, mp[k].y - 0.1, 0.012), Vector3(mp[3].x, mp[3].y - 0.1, 0.012), 0.004, PlaceDetail.col(Color(0.75, 0.1, 0.08), 0.6))
	BuildKit.cylinder(map, 0.08, 0.004, Vector3(mp[3].x, mp[3].y - 0.1, 0.012), PlaceDetail.col(Color(0.8, 0.1, 0.08), 0.4), false, Vector3(90, 0, 0), 0.07, 16)
	# Aktenvernichter mit überquellendem Korb
	BuildKit.box(h, Vector3(0.45, 0.65, 0.35), Vector3(-5.0, 0.36, -4.7), dark, false)
	for k in 12:
		BuildKit.box(h, Vector3(0.004, 0.12, 0.004), Vector3(-5.15 + (k % 6) * 0.06, 0.75, -4.75 + (k / 6) * 0.08), PlaceKit.mat("paper"), false, Vector3(0, 0, (k % 3) * 20.0 - 20.0))
	PlaceDetail.lamp(h, Vector3(-8.0, MH - 0.4, -1.5), "hanging", false, 0.0, Color(1.0, 0.85, 0.6), 1.2, 7.0, 0.4)
	# --- Labor Mitte
	var bench := Node3D.new()
	bench.position = Vector3(0, 0.04, -4.6)
	h.add_child(bench)
	BuildKit.box(bench, Vector3(7.6, 0.92, 0.75), Vector3(0, 0.46, 0), white, true)
	BuildKit.box(bench, Vector3(7.7, 0.04, 0.8), Vector3(0, 0.94, 0), PlaceDetail.col(Color(0.15, 0.17, 0.18), 0.3), false)
	var hood := Node3D.new()
	hood.position = Vector3(-2.4, 0.96, -4.7)
	h.add_child(hood)
	BuildKit.box(hood, Vector3(1.6, 1.3, 0.05), Vector3(0, 0.65, -0.3), grey, false)
	BuildKit.box(hood, Vector3(1.6, 0.06, 0.7), Vector3(0, 1.3, 0.05), grey, false)
	for sx: float in [-0.78, 0.78]:
		BuildKit.box(hood, Vector3(0.04, 1.3, 0.7), Vector3(sx, 0.65, 0.05), grey, false)
	BuildKit.box(hood, Vector3(1.5, 0.55, 0.01), Vector3(0, 0.8, 0.38), PlaceKit.mat("glass"), false, Vector3(-8, 0, 0))
	BuildKit.box(hood, Vector3(0.3, 0.6, 0.3), Vector3(0, 1.6, -0.2), grey, false)
	var mic := Node3D.new()
	mic.position = Vector3(0.0, 0.96, -4.5)
	h.add_child(mic)
	BuildKit.box(mic, Vector3(0.22, 0.04, 0.28), Vector3(0, 0.02, 0), dark, false)
	BuildKit.box(mic, Vector3(0.06, 0.32, 0.06), Vector3(0, 0.18, -0.1), dark, false)
	BuildKit.cylinder(mic, 0.03, 0.18, Vector3(0, 0.33, 0.0), dark, false, Vector3(30, 0, 0), -1.0, 8)
	BuildKit.box(mic, Vector3(0.12, 0.012, 0.12), Vector3(0, 0.12, 0.02), PlaceKit.mat("metal"), false)
	BuildKit.cylinder(h, 0.22, 0.3, Vector3(1.2, 1.11, -4.55), white, false, Vector3.ZERO, 0.2, 16)   # Zentrifuge
	BuildKit.cylinder(h, 0.18, 0.02, Vector3(1.2, 1.27, -4.55), PlaceDetail.col(Color(0.3, 0.5, 0.7, 0.6), 0.2), false, Vector3.ZERO, -1.0, 14)
	var glass := BuildKit.glass_mat().duplicate() as StandardMaterial3D
	glass.albedo_color = Color(0.7, 0.85, 0.8, 0.35)
	for k in 6:
		var fp := Vector3(2.0 + k * 0.14, 0.96, -4.45 + (k % 2) * 0.12)
		BuildKit.lathe(h, PackedVector2Array([Vector2(0, 0), Vector2(0.05, 0), Vector2(0.05, 0.02), Vector2(0.015, 0.1), Vector2(0.015, 0.16), Vector2(0, 0.16)]), fp, glass, 10)
		BuildKit.lathe(h, PackedVector2Array([Vector2(0, 0), Vector2(0.04, 0), Vector2(0.014, 0.07), Vector2(0, 0.07)]), fp + Vector3(0, 0.005, 0), PlaceDetail.col([Color(0.2, 0.7, 0.4), Color(0.6, 0.3, 0.7), Color(0.8, 0.6, 0.1)][k % 3], 0.2), 10)
	PlaceKit.note(h, "ast_schutzstatus", Vector3(-0.9, 1.0, -4.45))
	# Probenkühlschrank (leuchtet), Glastank mit der Probe, Laborwagen mit Zellen (Fund)
	BuildKit.box(h, Vector3(0.8, 1.9, 0.7), Vector3(3.4, 0.99, -1.0), white, true)
	BuildKit.box(h, Vector3(0.7, 1.6, 0.01), Vector3(3.04, 1.05, -1.0), BuildKit.emissive_mat(Color(0.7, 0.85, 1.0), 0.4), false, Vector3(0, 90, 0))
	PlaceDetail.clutter(h, Vector3(3.4, 0.5, -1.0), Vector2(0.5, 0.5), 4007, 6, ["jars"])
	var tank := BuildKit.cylinder(h, 0.5, 1.8, Vector3(-2.6, 0.94, -1.4), PlaceKit.mat("glass"), false, Vector3.ZERO, -1.0, 16)
	BuildKit.sphere(tank, 0.25, Vector3(0, -0.2, 0), PlaceKit.mat("alien"), Vector3(1.0, 1.4, 1.0), 9)
	BuildKit.cylinder(h, 0.55, 0.12, Vector3(-2.6, 0.06, -1.4), grey, false, Vector3.ZERO, -1.0, 16)
	BuildKit.cylinder(h, 0.55, 0.08, Vector3(-2.6, 1.88, -1.4), grey, false, Vector3.ZERO, -1.0, 16)
	var tl := OmniLight3D.new()
	tl.light_color = Color(0.5, 1.0, 0.7)
	tl.light_energy = 0.4
	tl.omni_range = 3.0
	tl.shadow_enabled = false
	tl.light_volumetric_fog_energy = 0.0
	tl.position = Vector3(-2.6, 1.0, -1.4)
	h.add_child(tl)
	PlaceDetail.table(h, Vector3(0.8, 0.04, 0.6), Vector3(1.6, 0.9, 0.7), "steel_dark")
	PlaceKit.loot(h, "Cells", "battery", 3, Vector3(0.8, 0.96, 0.6), "case")
	PlaceDetail.sign(h, "☣ BIOGEFAHR\nStufe 3 – Proben MP4", Vector3(0.0, 2.3, -MZ + 0.14), Vector2(0.6, 0.35), 0.0, Color(0.95, 0.8, 0.1), Color(0.05, 0.05, 0.05), 26)
	var wb := PropMeshes.whiteboard(h, Vector3(-3.9, 1.55, -2.0), 90.0, 1.6, false, 0.9)
	var _u := wb
	BuildKit.box(h, Vector3(0.25, 0.25, 0.15), Vector3(3.8, 1.6, -0.2), PlaceDetail.col(Color(0.2, 0.6, 0.3), 0.5), false)
	PlaceDetail.lamp(h, Vector3(0.0, MH - 0.4, -2.0), "hanging", false, 0.0, Color(1.0, 0.85, 0.6), 1.2, 7.0, 0.4)
	# --- Schlafraum Ost
	for k in 2:
		var bx := 5.2 + k * 2.6
		for lv in 2:
			BuildKit.box(h, Vector3(0.95, 0.1, 2.0), Vector3(bx, 0.45 + lv * 1.05, -4.3), PlaceDetail.col(Color(0.35, 0.38, 0.4), 0.4, 0.5), lv == 0)
			BuildKit.box(h, Vector3(0.9, 0.1, 1.9), Vector3(bx, 0.55 + lv * 1.05, -4.3), PlaceKit.mat("cloth"), false)
			BuildKit.box(h, Vector3(0.7, 0.05, 0.9), Vector3(bx, 0.62 + lv * 1.05, -3.9), PlaceDetail.col(Color(0.35, 0.38, 0.3), 0.95), false, Vector3(0, k * 14.0 + lv * 9.0, 4))
		for sz: float in [-5.25, -3.35]:
			for sx: float in [-0.45, 0.45]:
				BuildKit.box(h, Vector3(0.05, 1.7, 0.05), Vector3(bx + sx, 0.85, sz), PlaceDetail.col(Color(0.35, 0.38, 0.4), 0.4, 0.5), false)
	for k in 4:
		var lp := Vector3(11.55, 0.04, -1.8 + k * 0.5)
		BuildKit.box(h, Vector3(0.5, 1.9, 0.48), lp + Vector3(0, 0.95, 0), PlaceDetail.col(Color(0.35, 0.4, 0.45), 0.4, 0.5), true)
		for v in 3:
			BuildKit.box(h, Vector3(0.01, 0.02, 0.3), lp + Vector3(-0.26, 1.6 + v * 0.05, 0), dark, false)
	PlaceKit.loot(h, "Food", "food", 4, Vector3(9.5, 0.06, 1.4), "cans")
	PlaceKit.loot(h, "Water", "water", 3, Vector3(8.4, 0.06, 1.5), "bottles")
	PlaceKit.loot(h, "Nails", "nails", 24, Vector3(6.0, 0.06, 1.5), "box", 12)
	BuildKit.box(h, Vector3(1.6, 0.9, 0.6), Vector3(6.5, 0.45, -0.2), PlaceKit.mat("cabinet"), true)
	PlaceDetail.clutter(h, Vector3(6.5, 0.9, -0.2), Vector2(1.4, 0.4), 406, 4, ["cans", "jars", "bottles"])
	BuildKit.box(h, Vector3(0.3, 0.25, 0.25), Vector3(7.0, 1.02, -0.2), PlaceDetail.col(Color(0.85, 0.85, 0.82), 0.4, 0.3), false)   # Wasserkocher
	PlaceDetail.picture(h, Vector3(7.8, 1.7, -MZ + 0.14), Vector2(0.5, 0.35))
	PlaceDetail.lamp(h, Vector3(8.0, MH - 0.4, -2.0), "hanging", false, 0.0, Color(1.0, 0.85, 0.6), 1.2, 7.0, 0.4)
	PlaceDetail.cobweb(h, Vector3(MX - 0.15, MH - 0.1, -MZ + 0.15), Vector3(-1, 0, 0), Vector3(0, 0, 1), 0.4)


# --- Draußen -------------------------------------------------------------------------------------

## Hubschrauberlandeplatz: Betonkreis mit „H“, Randleuchten, Windsack am Mast.
static func _helipad(root: Node3D, at: Vector3) -> void:
	var p := PlaceKit.on_ground(root, at.x, at.z)
	var n := Node3D.new()
	n.name = "Helipad"
	n.position = p
	root.add_child(n)
	BuildKit.cylinder(n, 6.5, 0.12, Vector3(0, 0.06, 0), PlaceKit.mat("concrete"), true, Vector3.ZERO, -1.0, 32)
	var paint := PlaceDetail.col(Color(0.92, 0.92, 0.88), 0.6)
	HandKit.tube(n, HandKit.arc(Vector3(0, 0.125, 0), 5.6, 0, 360, 40, Vector3.RIGHT, Vector3.BACK), 0.12, paint, 4)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(n, Vector3(0.6, 0.01, 4.0), Vector3(sx * 1.2, 0.125, 0), paint, false)
	BuildKit.box(n, Vector3(1.8, 0.01, 0.6), Vector3(0, 0.125, 0), paint, false)
	for k in 12:
		var a := TAU * k / 12.0
		BuildKit.cylinder(n, 0.08, 0.15, Vector3(cos(a) * 6.3, 0.18, sin(a) * 6.3), PlaceDetail.col(Color(0.95, 0.75, 0.2), 0.3), false, Vector3.ZERO, -1.0, 8)
	# Windsack
	var wp := Vector3(8.5, 0, -4.0)
	BuildKit.cylinder(n, 0.06, 5.0, wp + Vector3(0, 2.5, 0), PlaceKit.mat("metal"), true, Vector3.ZERO, 0.04, 8)
	var sock := Node3D.new()
	sock.position = wp + Vector3(0, 4.8, 0)
	sock.rotation_degrees = Vector3(0, 120, -25)
	n.add_child(sock)
	for k in 5:
		BuildKit.cylinder(sock, 0.22 - k * 0.03, 0.3, Vector3(0.15 + k * 0.3, 0, 0), PlaceDetail.col(Color(0.95, 0.45, 0.1) if k % 2 == 0 else Color(0.95, 0.95, 0.92), 0.8), false, Vector3(0, 0, 90), 0.19 - k * 0.03, 12)


## Fuhrpark: zwei weiße Transporter (einer mit offener Schiebetür, Kisten halb ausgeladen), Geländewagen, Tankfund.
static func _motor_pool(root: Node3D) -> void:
	_van(root, "Van1", Vector3(22.0, 0, 17.3), 2.0, true)
	_van(root, "Van2", Vector3(25.0, 0, 17.0), -3.0, false)
	var c := RasthausWaldblick._car(root, "Jeep", Vector3(31.0, 0, 17.6), 0.0, Color(0.2, 0.26, 0.2), "")
	var _u := c
	PlaceKit.loot(root, "Fuel", "fuel_can", 1, PlaceKit.on_ground(root, 20.5, 21.0), "canister")
	for k in 3:
		PlaceDetail.crate(root, PlaceKit.on_ground(root, 19.6 + k * 0.3, 16.0 + k * 0.7), Vector3(0.6, 0.45, 0.45), k * 25.0)


## Weißer Kastenwagen mit Firmenaufschrift.
static func _van(root: Node3D, n: String, pos: Vector3, yaw: float, open: bool) -> void:
	var v := Node3D.new()
	v.name = n
	v.position = PlaceKit.on_ground(root, pos.x, pos.z)
	v.rotation_degrees.y = yaw
	root.add_child(v)
	var paint := PlaceDetail.col(Color(0.9, 0.9, 0.88), 0.35, 0.3)
	SnowCover.register(paint)
	var glass := PlaceDetail.col(Color(0.12, 0.15, 0.17), 0.1, 0.3)
	var dark := PlaceDetail.col(Color(0.05, 0.05, 0.05), 0.8)
	BuildKit.box(v, Vector3(2.0, 2.1, 3.6), Vector3(0, 1.35, -0.9), paint, true)
	BuildKit.box(v, Vector3(2.0, 1.2, 1.4), Vector3(0, 0.95, 1.6), paint, true)
	BuildKit.box(v, Vector3(1.9, 0.6, 0.06), Vector3(0, 1.85, 1.15), glass, false, Vector3(-25, 0, 0))
	BuildKit.box(v, Vector3(1.96, 0.5, 0.02), Vector3(0, 1.45, 2.31), dark, false)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(v, Vector3(0.02, 0.5, 0.9), Vector3(s * 1.0, 1.75, 0.9), glass, false)
		BuildKit.box(v, Vector3(0.36, 0.14, 0.02), Vector3(s * 0.7, 0.95, 2.31), PlaceDetail.col(Color(0.9, 0.9, 0.85), 0.2), false)
		var lab := PlacesDay.label(v, "ReZort Industries\nMessdienst", Vector3(s * 1.015, 1.5, -0.9), 50, Color(0.12, 0.2, 0.32), 90.0 * s)
		lab.pixel_size = 0.005
	for sx: float in [-0.95, 0.95]:
		for sz: float in [-1.9, 1.5]:
			BuildKit.cylinder(v, 0.36, 0.26, Vector3(sx, 0.36, sz), dark, false, Vector3(0, 0, 90), -1.0, 14)
			BuildKit.cylinder(v, 0.18, 0.27, Vector3(sx, 0.36, sz), PlaceKit.mat("metal"), false, Vector3(0, 0, 90), -1.0, 10)
	if open:
		BuildKit.box(v, Vector3(0.05, 1.7, 1.2), Vector3(1.06, 1.25, -1.6), paint, false)   # Schiebetür nach hinten geschoben
		BuildKit.box(v, Vector3(0.01, 1.6, 1.1), Vector3(1.005, 1.25, -0.3), PlaceDetail.col(Color(0.08, 0.08, 0.08), 0.9), false)
		PlaceDetail.crate(v, Vector3(0.4, 0.5, -0.4), Vector3(0.6, 0.45, 0.45), 10.0, false)
		PlaceDetail.crate(v, Vector3(1.7, 0.0, -0.4), Vector3(0.6, 0.45, 0.45), -20.0)


## Aggregat in einem Wellblechhäuschen, Dieseltank mit Leiter und Auffangwanne, zwei Container, Bohrkernlager unter
## einem Dach, Antennenmast mit Schüssel und Abspannseilen, Flutlichtmasten, Fahnenmast.
static func _utilities(root: Node3D) -> void:
	var gp := PlaceKit.on_ground(root, -30.0, 8.0)
	var gen := Node3D.new()
	gen.name = "GeneratorHouse"
	gen.position = gp
	root.add_child(gen)
	PlaceDetail.corrugated(gen, Vector2(4.0, 2.6), Vector3(0, 1.3, -1.5), Vector3.ZERO, "corrugated", 0.02, true)
	for sx: float in [-1.0, 1.0]:
		PlaceDetail.corrugated(gen, Vector2(3.0, 2.6), Vector3(sx * 2.0, 1.3, 0), Vector3(0, 90, 0), "corrugated", 0.02, true)
	PlaceDetail.corrugated(gen, Vector2(4.4, 3.4), Vector3(0, 2.7, 0), Vector3(-88, 0, 0), "tin", 0.02, true)
	BuildKit.box(gen, Vector3(2.4, 1.3, 1.1), Vector3(0, 0.65, -0.4), PlaceDetail.col(Color(0.25, 0.32, 0.25), 0.6, 0.3), true)
	for k in 10:
		BuildKit.box(gen, Vector3(0.02, 0.7, 0.015), Vector3(-1.0 + k * 0.22, 0.75, 0.16), PlaceDetail.col(Color(0.05, 0.05, 0.05)), false)
	BuildKit.box(gen, Vector3(0.4, 0.5, 0.1), Vector3(0.9, 1.5, -1.42), PlaceDetail.col(Color(0.6, 0.62, 0.62), 0.4, 0.5), false)
	PlaceDetail.sign(gen, "NETZERSATZANLAGE\nTank leer – Nachfüllung beantragt", Vector3(0, 2.42, 1.55), Vector2(1.4, 0.35), 0.0, Color(0.95, 0.95, 0.92), Color(0.1, 0.1, 0.1), 20)
	BuildKit.box(gen, Vector3(4.0, 0.08, 0.08), Vector3(0, 2.62, 1.5), PlaceKit.mat("metal"), false)   # Träger vorn, daran das Schild
	var tp := PlaceKit.on_ground(root, -30.0, 15.0)
	BuildKit.box(root, Vector3(3.8, 0.4, 2.2), tp + Vector3(0, 0.2, 0), PlaceKit.mat("concrete"), true)
	BuildKit.cylinder(root, 0.85, 3.2, tp + Vector3(0, 1.23, 0), PlaceDetail.col(Color(0.75, 0.75, 0.72), 0.4, 0.4), true, Vector3(0, 0, 90), -1.0, 18)
	for k in 6:
		BuildKit.box(root, Vector3(0.04, 0.04, 0.5), tp + Vector3(1.75, 0.5 + k * 0.3, 0), PlaceKit.mat("metal"), false)
	for sz: float in [-0.23, 0.23]:
		BuildKit.box(root, Vector3(0.04, 1.75, 0.04), tp + Vector3(1.75, 1.25, sz), PlaceKit.mat("metal"), false)   # Holme der Leiter
	PlacesDay.label(root, "DIESEL", tp + Vector3(0, 1.3, 0.87), 60, Color(0.7, 0.1, 0.08))
	for k in 2:
		var cont := Node3D.new()
		cont.position = PlaceKit.on_ground(root, -30.0 + k * 3.0, -22.0)
		cont.rotation_degrees.y = 90.0
		root.add_child(cont)
		BuildKit.box(cont, Vector3(6.0, 2.5, 2.4), Vector3(0, 1.25, 0), PlaceDetail.col([Color(0.55, 0.15, 0.1), Color(0.15, 0.3, 0.45)][k], 0.6, 0.3), true)
		PlaceDetail.corrugated(cont, Vector2(6.0, 2.5), Vector3(0, 1.25, 1.22), Vector3.ZERO, "rust" if k == 0 else "corrugated")
		PlacesDay.label(cont, ["MP4-LAGER 1", "MP4-LAGER 2"][k], Vector3(0, 2.0, 1.25), 40, Color(0.95, 0.95, 0.9))
	# Bohrkernlager: Regale mit Kernkisten, Kerne aus grauem Granit – und einer, der innen dunkel geädert ist
	var cp := PlaceKit.on_ground(root, -27.5, -9.0)
	var core := Node3D.new()
	core.name = "CoreStore"
	core.position = cp
	core.rotation_degrees.y = 90.0
	root.add_child(core)
	var wood := PlaceKit.mat("wood_old")
	for sx: float in [-2.6, 2.6]:
		for sz: float in [-1.0, 1.0]:
			BuildKit.box(core, Vector3(0.14, 2.6, 0.14), Vector3(sx, 1.3, sz), wood, true)
	PlaceDetail.corrugated(core, Vector2(6.0, 2.6), Vector3(0, 2.7, 0), Vector3(-82, 0, 0), "tin", 0.02, false)
	var granite := PlaceDetail.col(Color(0.62, 0.6, 0.58), 0.8)
	var vein := PlaceDetail.col(Color(0.15, 0.3, 0.22), 0.4)
	for lv in 3:
		BuildKit.box(core, Vector3(5.1, 0.05, 1.92), Vector3(0, 0.4 + lv * 0.7, 0), wood, false)
		for k in 6:
			var bp := Vector3(-2.1 + k * 0.84, 0.48 + lv * 0.7, 0)
			BuildKit.box(core, Vector3(0.75, 0.1, 1.4), bp, PlaceKit.mat("cabinet"), false)
			for j in 4:
				BuildKit.cylinder(core, 0.06, 1.2, bp + Vector3(-0.27 + j * 0.18, 0.08, 0), vein if (lv == 1 and k == 3 and j == 2) else granite, false, Vector3(90, 0, 0), -1.0, 8)
	BuildKit.box(core, Vector3(5.3, 0.1, 0.06), Vector3(0, 2.25, 1.06), wood, false)
	PlaceDetail.sign(core, "BOHRKERNE  B-1 … B-18\nTiefe 12 – 340 m", Vector3(0, 2.25, 1.1), Vector2(1.6, 0.35), 0.0, Color(0.95, 0.95, 0.92), Color(0.1, 0.1, 0.1), 22)
	# Antennenmast mit Schüssel und Abspannseilen
	var ap := PlaceKit.on_ground(root, 30.0, -21.0)
	var mast := Node3D.new()
	mast.name = "Mast"
	mast.position = ap
	root.add_child(mast)
	var steel := PlaceKit.mat("metal")
	for k in 3:
		var a := TAU * k / 3.0
		BuildKit.cylinder(mast, 0.04, 18.0, Vector3(cos(a) * 0.3, 9.0, sin(a) * 0.3), steel, k == 0, Vector3.ZERO, 0.02, 6)
	for y in range(1, 18, 2):
		for k in 3:
			var a := TAU * k / 3.0
			var b := TAU * (k + 1) / 3.0
			BuildKit.beam_between(mast, Vector3(cos(a) * 0.3, y, sin(a) * 0.3), Vector3(cos(b) * 0.3, y + 1.0, sin(b) * 0.3), 0.02, steel)
	BuildKit.cylinder(mast, 1.3, 0.15, Vector3(0.6, 13.0, 0.8), PlaceDetail.col(Color(0.9, 0.9, 0.88), 0.4), false, Vector3(60, 30, 0), 0.2, 18)
	BuildKit.cylinder(mast, 0.5, 0.1, Vector3(-0.4, 15.5, 0.3), PlaceDetail.col(Color(0.9, 0.9, 0.88), 0.4), false, Vector3(75, -60, 0), 0.08, 14)
	BuildKit.cylinder(mast, 0.34, 0.03, Vector3(0, 17.98, 0), steel, false, Vector3.ZERO, -1.0, 12)
	BuildKit.box(mast, Vector3(0.18, 0.18, 0.18), Vector3(0, 18.08, 0), BuildKit.emissive_mat(Color(1, 0.1, 0.05), 2.0), false)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var anchor := Vector3(cos(a) * 6.5, _g(root, ap.x + cos(a) * 6.5, ap.z + sin(a) * 6.5) - ap.y, sin(a) * 6.5)
		PlaceDetail.cable(mast, Vector3(0, 14.0, 0), anchor, 0.2, 0.01, Color(0.4, 0.4, 0.4))
		BuildKit.box(mast, Vector3(0.5, 0.3, 0.5), anchor + Vector3(0, 0.1, 0), PlaceKit.mat("concrete"), false)
	# Flutlichtmasten an den Ecken des Hofs (aus)
	for p: Vector2 in [Vector2(-34, 24), Vector2(34, 24), Vector2(-34, -26), Vector2(34, -26)]:
		var lp := PlaceKit.on_ground(root, p.x, p.y)
		BuildKit.cylinder(root, 0.1, 7.0, lp + Vector3(0, 3.5, 0), PlaceKit.mat("metal"), true, Vector3.ZERO, 0.07, 8)
		PlaceDetail.lamp(root, lp + Vector3(0, 6.9, 0), "flood", false, rad_to_deg(atan2(-p.x, -p.y)))
	# Fahnenmast mit ReZort-Fahne (zerfetzt)
	var fp := PlaceKit.on_ground(root, 9.5, 22.0)
	BuildKit.cylinder(root, 0.06, 8.0, fp + Vector3(0, 4.0, 0), PlaceKit.mat("metal"), true, Vector3.ZERO, 0.04, 8)
	var flag := BuildKit.box(root, Vector3(1.4, 0.9, 0.01), fp + Vector3(0.72, 7.4, 0), PlaceDetail.col(Color(0.12, 0.2, 0.32), 0.9), false, Vector3(0, 0, -3))
	_logo(flag, Vector3(-0.3, 0.05, 0.008), 0.2)
	PlaceDetail.sign(flag, "ReZort", Vector3(0.25, 0, 0.008), Vector2(0.6, 0.3), 0.0, Color(0.12, 0.2, 0.32), Color(0.95, 0.95, 0.9), 40, false)


## Messfeld hinter dem Hauptgebäude: Reihen von Messpfählen mit Kabeln zu einem Verteilerkasten, orange Schutzrohre der
## Kabeltrasse von Schacht B zum Nordzaun, Wetterhütte.
static func _measuring(root: Node3D) -> void:
	var orange := PlaceDetail.col(Color(0.95, 0.45, 0.1), 0.5)
	var box := PlaceKit.on_ground(root, 0.0, -21.5)
	BuildKit.box(root, Vector3(0.9, 1.3, 0.45), box + Vector3(0, 0.65, 0), PlaceDetail.col(Color(0.55, 0.6, 0.58), 0.5, 0.3), true)
	PlacesDay.label(root, "MP4 · VERTEILER 3", box + Vector3(0, 1.0, 0.23), 26, Color(0.1, 0.1, 0.1))
	BuildKit.box(root, Vector3(0.06, 0.06, 0.005), box + Vector3(0.3, 1.15, 0.23), BuildKit.emissive_mat(Color(0.2, 1.0, 0.3), 1.0), false)
	for row in 3:
		for k in 6:
			var p := Vector2(-14.0 + k * 5.6, -25.5 + row * 2.0)
			var pp := PlaceKit.on_ground(root, p.x, p.y)
			BuildKit.cylinder(root, 0.04, 1.2, pp + Vector3(0, 0.6, 0), PlaceDetail.col(Color(0.85, 0.85, 0.82), 0.5), false, Vector3.ZERO, -1.0, 6)
			BuildKit.box(root, Vector3(0.08, 0.08, 0.08), pp + Vector3(0, 1.22, 0), orange, false)
			PlaceDetail.cable(root, pp + Vector3(0, 0.3, 0), box + Vector3(0, 0.25, 0), 0.25, 0.008)
			if row == 0:
				PlacesDay.label(root, "MP4-%02d" % (k + 1), pp + Vector3(0, 0.95, 0.05), 18, Color(0.1, 0.1, 0.1))
	# Schutzrohre der Kabeltrasse von Schacht B nach Norden
	for k in 10:
		var p := Vector2(22.0 - k * 0.3, -14.0 - k * 1.6)
		var pp := PlaceKit.on_ground(root, p.x, p.y)
		BuildKit.cylinder(root, 0.05, 1.1, pp + Vector3(0, 0.35, 0), orange, false, Vector3.ZERO, -1.0, 8)
	# Wetterhütte
	var wp := PlaceKit.on_ground(root, 16.5, -26.5)
	for sx: float in [-0.35, 0.35]:
		for sz: float in [-0.35, 0.35]:
			BuildKit.box(root, Vector3(0.06, 1.2, 0.06), wp + Vector3(sx, 0.6, sz), PlaceKit.mat("white"), false)
	BuildKit.box(root, Vector3(0.9, 0.8, 0.9), wp + Vector3(0, 1.6, 0), PlaceKit.mat("white"), true)
	for k in 6:
		BuildKit.box(root, Vector3(0.92, 0.02, 0.05), wp + Vector3(0, 1.3 + k * 0.1, 0.46), PlaceDetail.col(Color(0.8, 0.8, 0.78)), false, Vector3(30, 0, 0))


# --- Schacht B -------------------------------------------------------------------------------------

## Schachthaus „Schacht B“ (Knoten ShaftB, Kartenleser ShaftLock wie bisher): Betonbau mit Stahltür und Förderturm darüber
## (Stahlgerüst, Seilscheibe); innen Schachtdeckel, Treppe in den Schutt, Seilwinde (Fund), Abschaltfolge 1 (Notiz).
static func _shaft_b(root: Node3D, at: Vector3) -> Node3D:
	var sh := PlaceKit.hut(root, "ShaftB", PlaceKit.on_ground(root, at.x, at.z), Vector2(6.0, 6.0), 3.6, -90.0, "concrete", "flat", "concrete", 1.3, false)
	PlacesFar._drop_door_leaf(sh)   # eigene Stahltür mit Kartenleser
	PlacesDay.label(sh, "SCHACHT B", Vector3(-1.6, 2.6, 3.08), 50, Color(0.9, 0.85, 0.1))
	var door := BuildKit.box(sh, Vector3(1.3, 2.05, 0.08), Vector3(0, 1.025, 3.0), PlaceKit.mat("steel_dark"), true)
	door.name = "ShaftDoor"
	BuildKit.box(sh, Vector3(0.15, 0.25, 0.05), Vector3(0.9, 1.3, 3.08), PlaceKit.mat("dark"), false)
	var reader := BuildKit.box(sh, Vector3(0.06, 0.04, 0.01), Vector3(0.9, 1.36, 3.11), BuildKit.emissive_mat(Color(1.0, 0.15, 0.1), 1.5), false)
	var lock := PlaceKit.inspect(sh, "ShaftLock", "[E] Schlüsselkarte an den Leser halten", "Gesperrt. Neben der Tür ein Kartenleser: »MP4 – nur mit Karte«.", Vector3(0, 0, 3.2), Vector3(1.6, 2.1, 0.6))
	lock.needs = {"keycard_m4": 1}
	lock.done_flag = "shaft_b_open"
	lock.done_prompt = "Schacht B – offen"
	lock.done_text = "Der Leser piept grün. Die Tür gleitet auf. Drinnen: eine schwere Seilwinde und eine Treppe, die nach wenigen Metern im Schutt endet."
	var open_door := func() -> void:
		door.visible = false
		for c in door.get_children():
			c.queue_free()
		reader.material_override = BuildKit.emissive_mat(Color(0.2, 1.0, 0.3), 1.5)
	if lock.done:
		open_door.call()
	lock.acted.connect(open_door)
	PlaceDetail.sign(sh, "⚠ Absturzgefahr\nZutritt nur mit Karte", Vector3(1.6, 1.8, 3.08), Vector2(0.45, 0.3), 0.0, Color(0.95, 0.8, 0.1), Color(0.05, 0.05, 0.05), 24)
	# gelb-schwarze Streifen am Türrahmen
	for k in 8:
		BuildKit.box(sh, Vector3(0.08, 0.2, 0.02), Vector3(-0.72, 0.15 + k * 0.25, 3.09), PlaceDetail.col(Color(0.95, 0.8, 0.1) if k % 2 == 0 else Color(0.05, 0.05, 0.05), 0.5), false)
		BuildKit.box(sh, Vector3(0.08, 0.2, 0.02), Vector3(0.72, 0.15 + k * 0.25, 3.09), PlaceDetail.col(Color(0.05, 0.05, 0.05) if k % 2 == 0 else Color(0.95, 0.8, 0.1), 0.5), false)
	# Inneres
	BuildKit.box(sh, Vector3(2.4, 0.2, 2.4), Vector3(0, 0.1, -1.0), PlaceKit.mat("steel_dark"), false)
	BuildKit.cylinder(sh, 1.0, 0.1, Vector3(0, 0.22, -1.0), PlaceKit.mat("dark"), false, Vector3.ZERO, -1.0, 16)
	for k in 5:
		BuildKit.box(sh, Vector3(1.0, 0.18, 0.3), Vector3(1.9, 0.09, 1.8 - k * 0.3), PlaceKit.mat("concrete"), false)
	PlaceKit.loot(sh, "Winch", "shaft_winch", 1, Vector3(-1.8, 0.06, 1.6), "device")
	PlaceKit.note(sh, "ast_abschaltfolge1", Vector3(1.6, 0.06, -2.4))
	var el := OmniLight3D.new()
	el.light_color = Color(1.0, 0.15, 0.08)
	el.light_energy = 0.5
	el.omni_range = 5.0
	el.shadow_enabled = false
	el.light_volumetric_fog_energy = 0.0
	el.position = Vector3(0, 3.0, 0)
	sh.add_child(el)
	BuildKit.box(sh, Vector3(0.3, 0.12, 0.08), Vector3(0, 3.3, -2.85), BuildKit.emissive_mat(Color(1.0, 0.1, 0.05), 1.8), false)
	# Förderturm über dem Dach: vier Stahlstützen, Streben, Plattform, Seilscheibe, Seil in den Schacht
	var steel := PlaceDetail.col(Color(0.55, 0.3, 0.18), 0.6, 0.6)
	SnowCover.register(steel)
	var top := 9.5
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			BuildKit.beam_between(sh, Vector3(sx * 2.6, 3.7, sz * 2.6 - 1.0), Vector3(sx * 0.9, top, sz * 0.9 - 1.0), 0.16, steel)
	for y: float in [5.5, 7.5]:
		var w := lerpf(2.6, 0.9, (y - 3.7) / (top - 3.7))
		for s in 4:
			var a := Vector3([-w, w, w, -w][s], y, [-w, -w, w, w][s] - 1.0)
			var b := Vector3([w, w, -w, -w][s], y, [-w, w, w, -w][s] - 1.0)
			BuildKit.beam_between(sh, a, b, 0.08, steel)
	BuildKit.box(sh, Vector3(2.4, 0.1, 2.4), Vector3(0, top, -1.0), steel, false)
	var wheel := Node3D.new()
	wheel.position = Vector3(0, top + 1.0, -1.0)
	wheel.rotation_degrees.y = 90.0
	sh.add_child(wheel)
	HandKit.tube(wheel, HandKit.arc(Vector3.ZERO, 0.9, 0, 360, 24, Vector3.RIGHT, Vector3.UP), 0.06, steel, 6, Vector3(0, 0, 1))
	for k in 6:
		BuildKit.beam_between(wheel, Vector3.ZERO, Vector3(cos(k * PI / 3.0) * 0.9, sin(k * PI / 3.0) * 0.9, 0), 0.04, steel)
	for s: float in [-0.6, 0.6]:
		BuildKit.box(sh, Vector3(0.1, 1.1, 0.1), Vector3(s, top + 0.55, -1.0), steel, false)
	PlaceDetail.cable(sh, Vector3(0, top + 0.1, -1.9), Vector3(0, 3.6, -1.0), 0.0, 0.02, Color(0.3, 0.3, 0.3))
	return sh


## Fremde Wurzeln brechen um Schacht B durch Kies und Beton, glimmen schwach; Risse im Boden.
static func _roots(root: Node3D, sh: Node3D) -> void:
	var at := Vector2(sh.position.x, sh.position.z)
	var mat := PlaceDetail.col(Color(0.12, 0.1, 0.09), 0.7)
	var glow := BuildKit.emissive_mat(Color(0.45, 0.85, 0.6), 0.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8044
	for k in 9:
		var a := rng.randf() * TAU
		var start := at + Vector2(cos(a), sin(a)) * rng.randf_range(3.4, 4.2)
		var pts := PackedVector3Array()
		var p := start
		var d := Vector2(cos(a), sin(a))
		for j in 6:
			var y := _g(root, p.x, p.y) + (0.12 if j % 2 == 0 else -0.05)
			pts.append(Vector3(p.x, y, p.y))
			d = d.rotated(rng.randf_range(-0.5, 0.5))
			p += d * rng.randf_range(0.6, 1.1)
		HandKit.loft(root, pts, PackedVector2Array([Vector2(0.12, 0.1), Vector2(0.09, 0.08), Vector2(0.07, 0.06), Vector2(0.05, 0.04), Vector2(0.03, 0.03), Vector2(0.01, 0.01)]), mat, 6)
		if k % 3 == 0:
			BuildKit.sphere(root, 0.05, pts[2] + Vector3(0, 0.08, 0), glow, Vector3(1, 0.6, 1), 6)
	for k in 6:
		var a := rng.randf() * TAU
		var p := at + Vector2(cos(a), sin(a)) * rng.randf_range(3.2, 6.0)
		BuildKit.box(root, Vector3(0.04, 0.005, rng.randf_range(0.6, 1.6)), Vector3(p.x, _g(root, p.x, p.y) + 0.04, p.y), PlaceDetail.col(Color(0.05, 0.05, 0.05), 0.9), false, Vector3(0, rng.randf() * 180.0, 0))


## Kleinkram im Hof: Tonne mit verbrannten Akten (Asche, Papierfetzen), umgekippte Kiste mit Dokumenten, Absperrband,
## Schubkarre, Fußspuren, Laub und Papier.
static func _yard(root: Node3D, guard: Node3D) -> void:
	var _u := guard
	var bp := PlaceKit.on_ground(root, 10.0, -15.0)
	PlaceDetail.barrel(root, bp, "rust")
	BuildKit.cylinder(root, 0.27, 0.05, bp + Vector3(0, 0.86, 0), PlaceDetail.col(Color(0.12, 0.11, 0.1), 1.0), false, Vector3.ZERO, -1.0, 12)
	for k in 8:
		var a := k * 0.8
		BuildKit.box(root, Vector3(0.18, 0.004, 0.24), bp + Vector3(cos(a) * (0.6 + k * 0.1), 0.03, sin(a) * (0.6 + k * 0.1)), PlaceDetail.col(Color(0.85, 0.82, 0.7).darkened(0.1 * (k % 4)), 0.9), false, Vector3(0, k * 40.0, 0))
	PlaceDetail.crate(root, PlaceKit.on_ground(root, 11.2, -14.0), Vector3(0.6, 0.4, 0.45), 30.0)
	PlaceDetail.cable(root, PlaceKit.on_ground(root, 18.0, -3.0, 1.0), PlaceKit.on_ground(root, 26.0, -3.0, 1.0), 0.15, 0.015, Color(0.95, 0.85, 0.1))
	for x: float in [18.0, 26.0]:
		BuildKit.cylinder(root, 0.04, 1.0, PlaceKit.on_ground(root, x, -3.0, 0.5), PlaceDetail.col(Color(0.9, 0.4, 0.1), 0.5), false, Vector3.ZERO, -1.0, 6)
	PlaceDetail.litter(root, Vector3.ZERO, 30.0, 407, 140, ["leaf", "leaf", "paper", "twig"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z) + 0.05)
