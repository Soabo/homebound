class_name PlacesFar
extends RefCounted
## Orte für Mehrtagesmärsche: Außenstelle Messpunkt 4, Lusenschutzhaus (Ilse), Tunnelportal, Versunkenes Dorf,
## Wetterstation am Rachel, Gewächshäuser, Der Wal, Rasthaus an der B12, Alter Grenzübergang Bučina (Etappe 4).



static func build(id: String, root: Node3D) -> bool:
	match id:
		"aussenstelle": _aussenstelle(root)
		"ilse": _ilse(root)
		"tunnel": _tunnel(root)
		"dorf": _dorf(root)
		"wetterstation": _wetterstation(root)
		"gewaechshaus": _gewaechshaus(root)
		"wal": _wal(root)
		"raststation": _raststation(root)
		"grenze": _grenze(root)
		_: return false
	return true


static func _label(parent: Node3D, text: String, pos: Vector3, size: int = 40, col: Color = Color(0.1, 0.1, 0.1), yaw: float = 0.0) -> Label3D:
	return PlacesDay.label(parent, text, pos, size, col, yaw)


## Innenwand mit Türöffnung (lokal im Gebäude, entlang z bei x).
static func _inner_wall_z(h: Node3D, x: float, z0: float, z1: float, height: float, door_at: float) -> void:
	BuildKit.wall(h, Vector2(x, z0), Vector2(x, z1), 0.0, height, 0.12, PlaceKit.mat("concrete"), [Vector4(door_at - z0, 1.0, 0.0, 2.05)], "Inner")


## Außenstelle Messpunkt 4 – seit 14.12. neu gebaut (eigene Klasse AussenstelleMP4).
static func _aussenstelle(root: Node3D) -> void:
	AussenstelleMP4.build(root)


## Lusenschutzhaus (Ilse) – seit 14.12. neu gebaut (eigene Klasse LusenSchutzhaus).
static func _ilse(root: Node3D) -> void:
	LusenSchutzhaus.build(root)


## Tunnelportal – seit 14.12. neu gebaut (eigene Klasse TunnelOst).
static func _tunnel(root: Node3D) -> void:
	TunnelOst.build(root)


## Hütten aus PlaceKit.hut bekommen einen offenen Türflügel – wo die Tür zu bleiben muss, kommt er weg.
static func _drop_door_leaf(h: Node3D) -> void:
	var dl := h.find_child("DoorLeaf", true, false)
	if dl:
		dl.get_parent().remove_child(dl)
		dl.free()


## Eigener Zufall je Haus (die Ruinen behalten ihren Platz, auch wenn sich ihr Aufbau ändert).
static func _sub_rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


## Versunkenes Dorf: Grund des abgelassenen Stausees. Hausruinen, Kirche mit Glocke, gebrochener Damm.
static func _dorf(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1962
	var stone := PlaceKit.mat("stone")
	for i in 6:
		var a := rng.randf_range(0, TAU)
		var r := rng.randf_range(16.0, 45.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var ruin := Node3D.new()
		ruin.name = "Ruin_%d" % i
		ruin.position = PlaceKit.on_ground(root, p.x, p.z)
		ruin.rotation_degrees.y = rng.randf_range(0, 90)
		root.add_child(ruin)
		var w := rng.randf_range(6.0, 9.0)
		var d := rng.randf_range(5.0, 7.0)
		DrownedVillage.house(ruin, w, d, _sub_rng(1962 + i * 31))
		if i == 1:
			PlaceKit.loot(ruin, "Scrap", "scrap", 8, Vector3(1.0, 0.06, 0.5), "parts", 2)
		elif i == 2:
			PlaceKit.loot(ruin, "Nails", "nails", 15, Vector3(-1.0, 0.06, 0.0), "box", 15)
			PlaceKit.loot(ruin, "Planks", "planks", 6, Vector3(1.2, 0.06, -1.0), "logs", 2)
		elif i == 4:
			PlaceKit.loot(ruin, "Food", "food", 2, Vector3(0.0, 0.06, 0.8), "cans")
	# Bayerwald (Etappe 4): Altenreuth war ein Glashüttendorf – Ruine des Glasofens mit Scherbenhalde
	var ruins: Array[Vector3] = []
	for r in root.get_children():
		if r.name.begins_with("Ruin_"):
			ruins.append((r as Node3D).position)
	var best := Vector3.ZERO
	var best_d := -1.0
	for k in 16:
		var a := TAU * k / 16.0
		var c := Vector3(cos(a) * 30.0, 0, sin(a) * 30.0 - 6.0)
		var d := INF
		for rp: Vector3 in ruins:
			d = minf(d, Vector2(rp.x - c.x, rp.z - c.z).length())
		d = minf(d, Vector2(c.x, c.z + 6.0).length() - 12.0)   # Abstand zur Kirche
		if d > best_d:
			best_d = d
			best = c
	_glass_furnace(root, PlaceKit.on_ground(root, best.x, best.z), rng)
	# Kirche mit begehbarem Turm (Christian 14.11.: schöner, und man muss hineinkommen)
	var ch := Node3D.new()
	ch.name = "Church"
	ch.position = PlaceKit.on_ground(root, 0, -6.0)
	root.add_child(ch)
	DrownedVillage.church(ch, _sub_rng(77))
	PlaceKit.note(ch, "dorf_chronik", Vector3(-0.5, 1.29, -5.9))   # auf dem Altar
	PlaceKit.note(ch, "stef_dorf", Vector3(0.5, 1.29, -5.9))   # Stefanies Spur: Zeitungsausschnitt
	# Gestrandete Boote
	for k in 3:
		var bp := PlaceKit.on_ground(root, rng.randf_range(-40, 40), rng.randf_range(20, 50), 0.1)
		BuildKit.box(root, Vector3(1.2, 0.4, 3.4), bp, PlaceKit.mat("wood_old"), true, Vector3(rng.randf_range(-12, 12), rng.randf() * 180.0, rng.randf_range(-20, 20)))
	# Damm im Süden mit Bruch, durch den der Bach läuft
	var dam_z := 150.0
	var dam_y := PlaceKit.ground(root, -60.0, dam_z)
	for side: float in [-1.0, 1.0]:
		var c := Vector3(side * 70.0 - 24.0, dam_y + 4.0, dam_z)
		BuildKit.box(root, Vector3(120.0, 16.0, 7.0), c + Vector3(side * 0.0, -2.0, 0), PlaceKit.mat("concrete"), true)
	_label(root, "STAUSEE ALTENREUTH  1964", Vector3(40.0, dam_y + 9.0, dam_z - 3.6), 120, Color(0.25, 0.25, 0.25), 180.0)


## Wetterstation am Rachel – seit 14.12. neu gebaut (eigene Klasse WetterwarteRachel).
static func _wetterstation(root: Node3D) -> void:
	WetterwarteRachel.build(root)


## Gewächshäuser: drei lange Glashäuser, zerbrochen. Drinnen wachsen nur noch fremde Pflanzen.
static func _gewaechshaus(root: Node3D) -> void:
	var frame := PlaceKit.mat("metal")
	var glass := PlaceKit.mat("glass")
	var rng := RandomNumberGenerator.new()
	rng.seed = 333
	for gh in 3:
		var house := Node3D.new()
		house.name = "Greenhouse_%d" % gh
		house.position = PlaceKit.on_ground(root, -18.0 + gh * 14.0, 0)
		root.add_child(house)
		var len := 30.0
		var w := 9.0
		for k in int(len / 3.0) + 1:
			var z := -len * 0.5 + k * 3.0
			for sx: float in [-1.0, 1.0]:
				BuildKit.box(house, Vector3(0.08, 2.6, 0.08), Vector3(sx * w * 0.5, 1.3, z), frame, false)
				BuildKit.box(house, Vector3(w * 0.56, 0.06, 0.06), Vector3(sx * w * 0.25, 3.2, z), frame, false, Vector3(0, 0, -sx * 18.0))
		for sx: float in [-1.0, 1.0]:
			for k in 10:
				if rng.randf() < 0.45:
					continue
				BuildKit.box(house, Vector3(0.02, 2.4, 2.9), Vector3(sx * w * 0.5, 1.3, -len * 0.5 + 1.5 + k * 3.0), glass, false)
			BuildKit.collider_box(house, Vector3(0.2, 2.6, len), Vector3(sx * w * 0.5, 1.3, 0))
		# Beete mit fremden Pflanzen
		for k in 18:
			var p := Vector3(rng.randf_range(-3.5, 3.5), 0, rng.randf_range(-13.0, 13.0))
			var pl := Node3D.new()
			pl.position = p
			if gh == 2 and absf(p.x) < 2.3 and p.z > -7.5 and p.z < 6.0:
				rng.randf_range(0.7, 1.5)   # hier stehen später die Winterbeete (Zufallsfolge bleibt gleich)
				rng.randf()
				pl.free()
				continue
			house.add_child(pl)
			# Christians Fremdpflanzen-Modell (11.12.)
			pl.scale = Vector3.ONE * rng.randf_range(0.7, 1.5)
			pl.rotation.y = rng.randf() * TAU
			VehicleModel.build(pl, "alien_plant", false)
	PlaceKit.loot(root.get_node("Greenhouse_1"), "Seeds", "alien_seeds", 4, Vector3(0.0, 0.0, 2.0), "alien", 2)
	SupplyProps.panes(root.get_node("Greenhouse_1"), "Panes", 4, Vector3(-4.15, 0.0, -11.9), 90.0)
	var office := PlaceKit.hut(root, "Office", PlaceKit.on_ground(root, 0, -24.0), Vector2(5.0, 3.0), 2.5, 0.0, "concrete", "flat", "concrete", 1.0, true)
	PlaceDetail.table(office, Vector3(-1.2, 0.04, -0.9), Vector3(1.6, 0.745, 0.7), "table")
	PlaceKit.note(office, "gw_bericht", Vector3(-1.4, 0.79, -0.9))
	PlaceKit.loot(office, "Filter", "water_filter", 1, Vector3(1.4, 0.06, -0.9), "box")
	PlaceKit.loot(office, "Food", "food", 2, Vector3(1.6, 0.06, 0.6), "cans")
	PlaceKit.loot(office, "Nails", "nails", 10, Vector3(-1.6, 0.06, 0.8), "box", 10)
	_gewaechshaus_details(root, office)
	PlaceBenefits.greenhouse(root.get_node("Greenhouse_2"))   # Winterbeete (Christian 23.12.)


## Der Wal – seit 14.12. neu gebaut (eigene Klasse DerWal).
static func _wal(root: Node3D) -> void:
	DerWal.build(root)


## Rasthaus Waldblick an der B12 – seit 14.12. neu gebaut mit LKW-Parkplatz (eigene Klasse RasthausWaldblick).
static func _raststation(root: Node3D) -> void:
	RasthausWaldblick.build(root)


## Alter Grenzübergang Bučina – seit 14.12. neu gebaut (eigene Klasse GrenzeBucina).
static func _grenze(root: Node3D) -> void:
	GrenzeBucina.build(root)


static func _flag_mat(c: String) -> Material:
	match c:
		"blue": return BuildKit.color_mat(Color(0.15, 0.3, 0.7), 0.6)
		"black": return BuildKit.color_mat(Color(0.06, 0.06, 0.06), 0.6)
		"gold": return BuildKit.color_mat(Color(0.9, 0.72, 0.1), 0.5)
		"red": return PlaceKit.mat("red")
	return PlaceKit.mat("white")


## Glasofen der alten Glashütte Altenreuth: runder Ziegelsockel, halb eingestürzte Kuppel mit Arbeitsöffnungen,
## Kaminstumpf, Scherben in Grün, Blau und Bernstein, Schlacke. Schild + Notiz.
static func _glass_furnace(root: Node3D, at: Vector3, rng: RandomNumberGenerator) -> void:
	var f := Node3D.new()
	f.name = "Glashuette"
	f.position = at
	root.add_child(f)
	var brick := BuildKit.color_mat(Color(0.5, 0.26, 0.18), 0.95)
	var soot := BuildKit.color_mat(Color(0.12, 0.1, 0.09), 1.0)
	BuildKit.cylinder(f, 2.6, 1.1, Vector3(0, 0.45, 0), brick, true, Vector3.ZERO, -1.0, 16)
	var dome := BuildKit.sphere(f, 2.3, Vector3(0, 1.0, 0), brick, Vector3(1.0, 0.75, 1.0), 14)
	dome.rotation_degrees = Vector3(18, 0, 0)   # eingesackt
	for k in 4:   # Arbeitslöcher (Glasmacher standen rundherum)
		var a := TAU * k / 4.0 + 0.4
		BuildKit.box(f, Vector3(0.55, 0.45, 0.3), Vector3(cos(a) * 2.25, 1.2, sin(a) * 2.25), soot, false, Vector3(0, -rad_to_deg(a), 0))
	BuildKit.cylinder(f, 0.55, 2.4, Vector3(-1.6, 2.2, -1.2), brick, true, Vector3(0, 0, 6), 0.45, 10)   # Kaminstumpf
	DrownedVillage.rubble(f, Vector3(1.8, 0, 1.6), 9, 1.2, brick, rng)
	# Scherbenhalde: viele kleine Glasstücke, leicht glänzend
	var colors := [Color(0.25, 0.55, 0.3, 0.75), Color(0.2, 0.35, 0.65, 0.75), Color(0.7, 0.45, 0.12, 0.75), Color(0.75, 0.8, 0.78, 0.6)]
	for i in 70:
		var col: Color = colors[rng.randi() % colors.size()]
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.08
		m.metallic_specular = 0.9
		var r := rng.randf_range(2.8, 5.5)
		var a := rng.randf() * TAU
		var gx := cos(a) * r
		var gz := sin(a) * r
		BuildKit.box(f, Vector3(rng.randf_range(0.04, 0.12), 0.01, rng.randf_range(0.03, 0.09)),
				Vector3(gx, PlaceKit.ground(root, at.x + gx, at.z + gz) - at.y + 0.02, gz),
				m, false, Vector3(rng.randf_range(-20, 20), rng.randf() * 180.0, rng.randf_range(-20, 20)))
	# Schild
	var sp := Vector3(0, 0, 3.6)
	BuildKit.box(f, Vector3(0.1, 1.4, 0.1), sp + Vector3(0, 0.7, 0), PlaceKit.mat("wood_old"), true)
	BuildKit.box(f, Vector3(1.3, 0.55, 0.05), sp + Vector3(0, 1.3, 0.06), PlaceKit.mat("wood_old"), false)
	_label(f, "Glashütte Altenreuth\n1721 – 1898", sp + Vector3(0, 1.3, 0.1), 24, Color(0.92, 0.88, 0.78))
	PlaceKit.note(f, "dorf_glashuette", Vector3(0.45, 0.01, 3.4))


## Lebendige Orte: Pflanztische mit Töpfen, Bewässerungsrohre unter dem Dach, Heizungsrohre, Glasscherben, Erdsäcke,
## Wasserbehälter, Schild „ReZort AgroBio – Versuchsanbau“, Büro mit Messtabelle und Probenkühlschrank.
static func _gewaechshaus_details(root: Node3D, office: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 334
	var pot := PlaceDetail.col(Color(0.6, 0.3, 0.18), 0.8)
	for gh in 3:
		var house := root.get_node_or_null("Greenhouse_%d" % gh) as Node3D
		if house == null:
			continue
		for sx: float in [-1.0, 1.0]:
			for k in 4:
				var tp := Vector3(sx * 3.4, 0, -10.5 + k * 7.0)
				PlaceDetail.table(house, tp, Vector3(1.0, 0.8, 4.0), "wood_old")
				for p in 6:
					var pp := tp + Vector3(rng.randf_range(-0.3, 0.3), 0.8, -1.6 + p * 0.64)
					BuildKit.lathe(house, PackedVector2Array([Vector2(0, 0), Vector2(0.07, 0), Vector2(0.1, 0.16), Vector2(0, 0.16)]), pp, pot, 8)
					if rng.randf() < 0.4:
						BuildKit.cylinder(house, 0.01, 0.3, pp + Vector3(0, 0.3, 0), PlaceKit.mat("alien"), false, Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-20, 20)), 0.004, 4)
			HandKit.tube(house, PackedVector3Array([Vector3(sx * 2.0, 3.23, -15.0), Vector3(sx * 2.0, 3.23, 15.0)]), 0.025, PlaceDetail.col(Color(0.15, 0.15, 0.15), 0.6), 6)
			HandKit.tube(house, PackedVector3Array([Vector3(sx * 4.3, 0.2, -15.0), Vector3(sx * 4.3, 0.2, 15.0)]), 0.05, PlaceKit.mat("rust"), 8)
		for k in 16:
			BuildKit.box(house, Vector3(rng.randf_range(0.1, 0.35), 0.005, rng.randf_range(0.1, 0.3)), Vector3(rng.randf_range(-4.8, 4.8), 0.01, rng.randf_range(-15, 15)), PlaceKit.mat("glass"), false, Vector3(0, rng.randf() * 360.0, 0))
		for k in 3:
			BuildKit.box(house, Vector3(0.5, 0.25, 0.8), Vector3(-1.0 + k * 0.6, 0.12, 13.5), PlaceKit.mat("sackcloth"), false, Vector3(0, k * 20.0, 0))
	var tank := PlaceKit.on_ground(root, -27.0, -10.0)
	BuildKit.cylinder(root, 1.2, 2.4, tank + Vector3(0, 1.2, 0), PlaceDetail.col(Color(0.2, 0.35, 0.3), 0.6, 0.2), true, Vector3.ZERO, -1.0, 16)
	PlaceDetail.sign(root, "ReZort AgroBio\nVersuchsanbau MP4-G\nZutritt nur mit Schutzkleidung", PlaceKit.on_ground(root, 0, -18.0, 1.5), Vector2(0.9, 0.5), 0.0, Color(0.92, 0.95, 0.9), Color(0.15, 0.4, 0.2), 28)
	BuildKit.box(root, Vector3(0.08, 1.4, 0.08), PlaceKit.on_ground(root, -0.4, -18.0, 0.7), PlaceKit.mat("metal"), true)
	BuildKit.box(root, Vector3(0.08, 1.4, 0.08), PlaceKit.on_ground(root, 0.4, -18.0, 0.7), PlaceKit.mat("metal"), true)
	PlaceDetail.sign(office, "WACHSTUM (cm/Tag)\nKW44: 0,8  KW45: 2,1\nKW46: 6,4 (!!)  KW47: —", Vector3(0.6, 1.5, -1.45), Vector2(0.8, 0.5), 0.0, Color(0.95, 0.95, 0.93), Color(0.1, 0.1, 0.2), 24)
	BuildKit.box(office, Vector3(0.6, 1.5, 0.6), Vector3(2.1, 0.81, -1.1), PlaceDetail.col(Color(0.9, 0.9, 0.9), 0.4), true)
	BuildKit.box(office, Vector3(0.02, 0.4, 0.04), Vector3(1.79, 1.1, -0.9), PlaceKit.mat("metal"), false)
	PlaceDetail.chair(office, Vector3(-1.2, 0.06, -0.2), 180.0, "furn")
	PlaceDetail.litter(root, Vector3(0, 0, 0), 22.0, 335, 90, ["leaf", "leaf", "twig", "paper"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z) + 0.02)
