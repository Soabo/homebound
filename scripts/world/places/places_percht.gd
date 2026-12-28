class_name PlacesPercht
extends RefCounted
## Orte und Hinweise zum Schellenbalg (Christian 13./14.12.2026): Die Finsterauer Rauhpercht'n sind am 9. November zu sechst
## zum Probelauf aufgebrochen und waren im Wald auf einmal sieben. Xaver „Xare“ Kandlbinder kam nie zurück.
##  - Kreuzbuche: die Überfallstelle (Kreis im Schnee, Fellfetzen, Schelle, Fackel, Laufplan, fünf Spuren weg, die sechste endet)
##  - Vereinsheim: Larven an der Wand (ein Haken leer), Vereinsfoto, Chronik – die Maske ist nur Deko (nicht anziehbar)
##  - extras: Vermisstenplakate (Rasthaus, Kontrollpunkt, Kapelle), Zeugenaussage am Kontrollpunkt, Gästebuch + Kerze in der Kapelle
## Notizen/Texte: research.json notes perchten_*, vereinsheim_chronik, kapelle_xare.

const POSTER := "res://assets/story/vermisstenplakat.jpg"
const CLUB_PHOTO := "res://assets/story/vereinsfoto.jpg"


static func build(id: String, root: Node3D) -> bool:
	match id:
		"kreuzbuche": _kreuzbuche(root)
		"vereinsheim": _vereinsheim(root)
		_: return false
	return true


## Hinweise an Orten, die andere Skripte bauen.
static func extras(id: String, root: Node3D) -> void:
	match id:
		"kapelle":
			# geweihter Ort: der Schellenbalg bleibt am Rand stehen
			root.add_to_group("holy_place")
			root.set_meta("holy_radius", 16.0)
			var h := root.get_node_or_null("Chapel") as Node3D
			if h:
				image(h, POSTER, Vector3(1.48, 1.55, 3.61), Vector2(0.42, 0.56), 0.0)
				PlaceKit.note(h, "perchten_plakat", Vector3(1.48, 1.1, 3.75), true)
				var stand := h.get_node_or_null("VotiveStand") as Node3D
				if stand:
					PlaceDetail.candle(stand, Vector3(0.22, 0.815, 0.12), 0.2, true, false, 0.025)
					image(stand, POSTER, Vector3(-0.05, 1.07, -0.1), Vector2(0.09, 0.12), 0.0, Rect2(0.18, 0.28, 0.64, 0.48))
					PlaceKit.note(stand, "kapelle_xare", Vector3(0.1, 0.83, 0.12), true)
		"kontrollpunkt":
			poster_board(root, "PerchtPoster", PlaceKit.on_ground(root, 4.8, -6.5), -90.0)   # neben dem Lichtmast, Blick zur Straße
			var tent := root.get_node_or_null("Tent1") as Node3D
			if tent:
				PlaceKit.note(tent, "perchten_aussage", Vector3(0.45, 0.78, -0.8))
		"raststation":
			poster_board(root, "PerchtPoster", PlaceKit.on_ground(root, 0.4, -6.7), 0.0)   # vor dem Rasthaus, rechts vom Ladenfenster


# --- Bausteine --------------------------------------------------------------------------------

## Ein Bild (z. B. Plakat, Foto) als flache Fläche, Vorderseite +z. region = Ausschnitt der Textur (0..1).
static func image(parent: Node3D, path: String, pos: Vector3, size: Vector2, rot_y: float, region := Rect2(0, 0, 1, 1)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(path) as Texture2D if ResourceLoader.exists(path) else null
	m.roughness = 0.9
	m.uv1_scale = Vector3(region.size.x, region.size.y, 1)
	m.uv1_offset = Vector3(region.position.x, region.position.y, 0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Anschlagbrett auf einem Pfosten mit dem Vermisstenplakat (Vorderseite +z, gedreht um rot_y).
static func poster_board(root: Node3D, n: String, pos: Vector3, rot_y: float) -> Node3D:
	var b := Node3D.new()
	b.name = n
	b.position = pos
	b.rotation_degrees.y = rot_y
	root.add_child(b)
	var wood := PlaceKit.mat("wood_old")
	BuildKit.box(b, Vector3(0.1, 2.0, 0.1), Vector3(0, 0.75, -0.06), wood, true)
	BuildKit.box(b, Vector3(0.8, 0.95, 0.04), Vector3(0, 1.5, 0), wood, false)
	BuildKit.box(b, Vector3(0.92, 0.06, 0.18), Vector3(0, 2.0, 0.02), wood, false)
	image(b, POSTER, Vector3(0, 1.5, 0.022), Vector2(0.48, 0.64), 0.0)
	# alte Zettel daneben, eingerissen
	BuildKit.box(b, Vector3(0.14, 0.2, 0.004), Vector3(-0.31, 1.72, 0.022), PlaceKit.mat("paper"), false, Vector3(0, 0, 6))
	BuildKit.box(b, Vector3(0.12, 0.16, 0.004), Vector3(0.32, 1.28, 0.022), PlaceKit.mat("paper"), false, Vector3(0, 0, -9))
	PlaceKit.note(b, "perchten_plakat", Vector3(0, 1.2, 0.3), true)
	return b


## Perchtenlarve (Christians Modelle 22.12., nur die vordere Kopfhälfte – tools/pack_2212.py). Rückseite flach bei z = 0,
## Gesicht nach +z, 75 cm hoch, Ursprung = Mitte. kind: 0 = braune Teufelslarve, 1 = weiße Zottellarve. Deko, nicht anziehbar.
static func larve(parent: Node3D, pos: Vector3, rot := Vector3.ZERO, s: float = 1.0, kind: int = 0) -> Node3D:
	var n := PropMeshes.part(parent, "perchta_mask_%d" % (kind % 2 + 1), 0.375 * s, pos, rot)
	n.name = "Larve"
	(n.get_child(0) as Node3D).position.z = 0.05 * 0.375 * s
	return n


## Kuhschelle (für Funde und Deko)
static func bell(parent: Node3D, pos: Vector3, rot := Vector3.ZERO, s: float = 1.0) -> Node3D:
	var b := Node3D.new()
	b.position = pos
	b.rotation_degrees = rot
	b.scale = Vector3.ONE * s
	parent.add_child(b)
	var brass := PlaceDetail.col(Color(0.5, 0.36, 0.18), 0.45, 0.8)
	BuildKit.lathe(b, PackedVector2Array([Vector2(0, 0.0), Vector2(0.07, 0.0), Vector2(0.06, 0.06), Vector2(0.045, 0.13), Vector2(0.03, 0.15), Vector2(0, 0.15)]), Vector3.ZERO, brass, 12)
	BuildKit.box(b, Vector3(0.05, 0.035, 0.012), Vector3(0, 0.165, 0), PlaceDetail.col(Color(0.2, 0.13, 0.08), 0.8), false)
	return b


## Stiefelspuren einer flüchtenden Person (Christian 28.12.: vorher schwarze Rechtecke): dieselben echten Mulden wie die eigenen Abdrücke.
static func _footprints(from: Vector2, dir: Vector2, length: float, rng: RandomNumberGenerator, out: Array) -> void:
	var stride := 0.95   # im Laufen
	var side := Vector2(-dir.y, dir.x)
	for i in int(length / stride):
		var left := i % 2 == 0
		var p := from + dir * (i * stride + rng.randf_range(-0.06, 0.06)) + side * ((0.13 if left else -0.13) + rng.randf_range(-0.03, 0.03))
		out.append([p, atan2(-dir.x, -dir.y) + (0.1 if left else -0.1) + rng.randf_range(-0.07, 0.07), left, 1.12])


## Weicher dunkler Fleck, der dem Boden folgt (aufgewühlte Erde im Schnee).
static func _smudge(root: Node3D, c: Vector2, r: float, turn: float, mat: Material) -> void:
	const N := 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in N + 1:
		for ix in N + 1:
			var uv := Vector2(float(ix) / N, float(iz) / N)
			var q := c + ((uv - Vector2(0.5, 0.5)) * 2.0 * r).rotated(turn)
			st.set_uv(uv)
			st.set_normal(Vector3.UP)
			var w := root.to_global(Vector3(q.x, 0, q.y))
			w.y = float(SnowTracks.ground(w)[0]) + 0.015   # Höhe des gezeichneten Geländes, sonst verschwindet er darunter
			st.add_vertex(root.to_local(w))
	for iz in N:
		for ix in N:
			var a := iz * (N + 1) + ix
			for i: int in [a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1]:
				st.add_index(i)
	var mi := MeshInstance3D.new()
	mi.name = "Smudge"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Punkt auf der Rinde der alten Buche: Höhe h, Richtung dir, Abstand vor der Rinde (Stamm ist gebogen und unten dicker, siehe _old_beech)
static func _on_bark(dir: Vector3, h: float, gap: float) -> Vector3:
	var t := h / 5.6
	var r := lerpf(0.46, 0.36, t) + 0.32 * pow(1.0 - minf(t * 3.0, 1.0), 2.0)
	return Vector3(sin(t * 2.2) * 0.12, h, cos(t * 1.4) * 0.06 - 0.06) + dir.normalized() * (r + gap)


# --- Kreuzbuche (Überfallstelle) ------------------------------------------------------------

static func _kreuzbuche(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 914
	var tree := Node3D.new()
	tree.name = "Beech"
	tree.position = PlaceKit.on_ground(root, -4.5, -3.0, -0.15)
	root.add_child(tree)
	_old_beech(tree, rng)
	_kreuzbuche_shrine(root, tree)
	# Der zertrampelte Kreis im Schnee: aufgewühlte Erde, darin Dutzende Tritte übereinander
	var mud := StandardMaterial3D.new()
	mud.albedo_texture = Cabin.stain_texture()
	mud.albedo_color = Color(0.12, 0.092, 0.07, 1.0)
	mud.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mud.cull_mode = BaseMaterial3D.CULL_DISABLED
	mud.roughness = 1.0
	var prng := RandomNumberGenerator.new()
	prng.seed = 2812
	for i in 15:
		var a := i * TAU / 15.0
		_smudge(root, Vector2(cos(a), sin(a)) * prng.randf_range(2.95, 3.4), prng.randf_range(0.5, 0.85), prng.randf() * TAU, mud)
	var prints: Array = []
	for i in 95:
		var a := prng.randf() * TAU
		prints.append([Vector2(cos(a), sin(a)) * prng.randf_range(2.6, 3.8), -a + (PI if prng.randf() < 0.3 else 0.0) + prng.randf_range(-0.6, 0.6), prng.randf() < 0.5, 1.0])
	# Fünf Spuren führen weg (in Panik, auseinander) – die sechste hört nach drei Schritten auf
	for k in 5:
		var a := 2.2 + k * 0.32
		_footprints(Vector2(cos(a), sin(a)) * 3.4, Vector2(cos(a), sin(a)), 9.0 + k, prng, prints)
	_footprints(Vector2(cos(0.4), sin(0.4)) * 3.4, Vector2(cos(0.4), sin(0.4)), 2.9, prng, prints)
	SnowTracks.fixed_prints(root, "boot", prints)
	# Büschel ausgerissener Haare, eine abgebrannte Fackel, eine verlorene Larve, der Laufplan
	var fur_mat := BuildKit.tex_mat("fabric", 0.3, Color(0.3, 0.22, 0.16), 1.0)
	var hair := PlaceDetail.col(Color(0.1, 0.075, 0.055), 1.0)
	for k in 6:
		var p := Vector2(rng.randf_range(-2.5, 2.5), rng.randf_range(-2.5, 2.5))
		var way := prng.randf() * 360.0
		for h in 16:
			BuildKit.cylinder(root, 0.0035, prng.randf_range(0.08, 0.2), PlaceKit.on_ground(root, p.x + prng.randf_range(-0.05, 0.05), p.y + prng.randf_range(-0.05, 0.05), 0.012), hair, false,
					Vector3(90.0 + prng.randf_range(-14, 14), way + prng.randf_range(-35, 35), 0), 0.001, 3)
	var fur := PlaceKit.loot(root, "Fur", "perchten_fur", 1, PlaceKit.on_ground(root, 1.2, 0.6, 0.0), "none")
	var fv := Node3D.new()
	fur.add_child(fv)
	fur.visuals.append(fv)
	BuildKit.box(fv, Vector3(0.4, 0.05, 0.3), Vector3(0, 0.03, 0), fur_mat, false, Vector3(0, 25, 4))
	var b := PlaceKit.loot(root, "Bell", "perchten_bell", 1, PlaceKit.on_ground(root, 0.6, 2.1, 0.0), "none")
	var bv := Node3D.new()
	b.add_child(bv)
	b.visuals.append(bv)
	bell(bv, Vector3(0, 0.07, 0), Vector3(0, 30, 82))
	var t := PlaceKit.loot(root, "Torch", "torch", 1, PlaceKit.on_ground(root, -1.6, 1.4, 0.0), "none")
	var tv := Node3D.new()
	t.add_child(tv)
	t.visuals.append(tv)
	var stick := HandItems.build(tv, "torch")
	stick.rotation_degrees = Vector3(0, 40, 88)
	stick.position = Vector3(0, 0.03, 0)
	larve(root, PlaceKit.on_ground(root, -1.9, -1.6, 0.03), Vector3(-86, 70, 0), 0.9, 0)
	var paper := Node3D.new()
	paper.position = PlaceKit.on_ground(root, 1.9, -1.2, 0.01)
	root.add_child(paper)
	BuildKit.box(paper, Vector3(0.21, 0.004, 0.29), Vector3.ZERO, PlaceKit.mat("paper"), false, Vector3(0, 20, 0))
	PlaceKit.note(root, "perchten_laufplan", paper.position + Vector3(0, 0.05, 0), true)
	PlaceDetail.litter(root, Vector3.ZERO, 6.0, 914, 18, ["leaf", "twig"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z))
	_kreuzbuche_search(root, rng)


# --- Vereinsheim der Rauhpercht'n ------------------------------------------------------------

static func _vereinsheim(root: Node3D) -> void:
	var h := PlaceKit.hut(root, "Clubhouse", PlaceKit.on_ground(root, 0, -2.0), Vector2(8.0, 6.0), 2.8, 0.0, "wood", "gable", "shingles", 1.1, true)
	PlaceDetail.sign(root, "Finsterauer Rauhpercht'n e. V.\nVereinsheim", h.position + Vector3(-2.4, 2.4, 3.08), Vector2(1.6, 0.5), 0.0,
			Color(0.32, 0.2, 0.12), Color(0.92, 0.86, 0.7), 30, false)
	# Rückwand innen: Larvenwand – sechs Haken, einer leer („XARE“)
	var wall_z := -2.85
	var wood := PlaceKit.mat("wood_old")
	BuildKit.box(h, Vector3(5.6, 0.14, 0.05), Vector3(-0.6, 2.0, wall_z + 0.03), wood, false)
	BuildKit.box(h, Vector3(4.9, 0.12, 0.05), Vector3(-0.98, 1.12, wall_z + 0.03), wood, false)   # zweite Leiste für die Schellengürtel
	for i in 6:
		var x := -2.9 + i * 0.92
		if i == 5:
			BuildKit.cylinder(h, 0.015, 0.12, Vector3(x, 1.85, wall_z + 0.1), PlaceDetail.col(Color(0.1, 0.1, 0.1), 0.6, 0.7), false, Vector3(90, 0, 0), -1.0, 6)
			PlaceDetail.sign(h, "XARE", Vector3(x, 2.0, wall_z + 0.065), Vector2(0.34, 0.1), 0.0, Color(0.85, 0.8, 0.65), Color(0.1, 0.08, 0.06), 26, false)
			continue
		larve(h, Vector3(x, 1.6, wall_z + 0.06), Vector3(0, 0, [1.5, -2.0, 0.5, 2.5, -1.0][i]), [1.0, 0.94, 0.97, 1.0, 0.92][i], i)
		# Schellengürtel darunter
		for k in 3:
			bell(h, Vector3(x - 0.12 + k * 0.12, 0.95, wall_z + 0.08), Vector3(0, 0, 180), 0.9)
		BuildKit.box(h, Vector3(0.42, 0.05, 0.03), Vector3(x, 1.12, wall_z + 0.07), PlaceDetail.col(Color(0.25, 0.15, 0.08), 0.8), false)
	PlaceKit.inspect(h, "MaskWall", "[E] Larvenwand ansehen",
			"Sechs Haken, fünf Larven aus Zirbenholz. Über dem sechsten Haken steht „XARE“. Der Haken ist leer – und darunter fehlt auch der Schellengürtel.",
			Vector3(-0.6, 1.4, wall_z + 0.6), Vector3(5.2, 1.4, 0.8))
	# Vereinsfoto an der linken Wand
	var photo := Node3D.new()
	photo.position = Vector3(-3.86, 1.65, 0.5)   # neben dem Fenster (hing halb davor)
	photo.rotation_degrees.y = 90.0
	h.add_child(photo)
	BuildKit.box(photo, Vector3(0.96, 0.74, 0.03), Vector3(0, 0, -0.01), PlaceDetail.col(Color(0.3, 0.2, 0.1), 0.7), false)
	image(photo, CLUB_PHOTO, Vector3(0, 0, 0.008), Vector2(0.88, 0.66), 0.0)
	PlaceKit.inspect(h, "ClubPhoto", "[E] Vereinsfoto ansehen",
			"Das Vereinsfoto vom Probelauf im ersten Schnee: sechs Perchten vor dem Vereinsheim. Einer ist mit Kugelschreiber eingekreist. Daneben: „Xare – kimm hoam.“",
			Vector3(-3.5, 1.5, 0.5), Vector3(0.6, 1.0, 1.2))
	# Tisch mit Chronik, Bänke, Ofen, Werkbank zum Schnitzen
	PlaceDetail.table(h, Vector3(0.6, 0, 0.2), Vector3(2.2, 0.76, 0.9), "table")
	for sz: float in [-0.75, 0.75]:
		PlaceDetail.pew(h, Vector3(0.6, 0, 0.2 + sz * 1.05), 2.0, "furn", false).rotation_degrees.y = 0.0 if sz > 0.0 else 180.0   # Lehnen außen, Blick zum Tisch
	PlaceKit.note(h, "vereinsheim_chronik", Vector3(0.3, 0.8, 0.2))
	bell(h, Vector3(1.2, 0.78, 0.35), Vector3(0, 0, 90), 1.0)
	PlaceDetail.candle(h, Vector3(1.4, 0.78, 0.0), 0.12, false)
	BuildKit.box(h, Vector3(1.6, 0.85, 0.6), Vector3(2.8, 0.425, -2.4), PlaceKit.mat("table"), true)
	larve(h, Vector3(2.45, 0.87, -2.4), Vector3(-89, 80, 0), 0.85, 1)   # liegt zum Ausbessern auf der Werkbank
	PlaceDetail.clutter(h, Vector3(3.2, 0.86, -2.4), Vector2(0.5, 0.4), 77, 3, ["tools"])
	var tl := PlaceKit.loot(h, "Torches", "torch", 2, Vector3(-3.2, 0.06, 2.2), "none")
	for k in 2:
		var v := Node3D.new()
		tl.add_child(v)
		tl.visuals.append(v)
		var st := HandItems.build(v, "torch")
		st.rotation_degrees = Vector3(0, 10 + k * 25, 88)
		st.position = Vector3(0, 0.03 + k * 0.035, k * 0.06)
	PlaceKit.loot(h, "Rags", "cloth_dirty", 3, Vector3(-2.4, 0.06, 2.4), "rags", 1)
	PlaceKit.loot(h, "Food", "food", 1, Vector3(3.0, 0.9, -2.2), "cans")
	PlaceDetail.lamp(h, Vector3(0.6, 2.7, 0.2), "hanging_farm", false, 0.0, Color(1.0, 0.85, 0.6), 1.2, 7.0, 1.45)
	PlaceDetail.litter(root, Vector3(0, 0, 3.5), 5.0, 471, 14, ["leaf", "twig", "paper"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z))


## Eine alte, kahle Buche: glatte silbergraue Rinde, Wurzelanläufe, die sich in den Boden krallen, Gabelung in
## gut fünf Metern, dreimal verzweigte Äste. Ein paar trockene Blätter hängen noch (Buchen halten ihr Laub).
static func _old_beech(tree: Node3D, rng: RandomNumberGenerator) -> void:
	var bark := Look.photo_mat(PlaceKit.mat("stone"), "rock", 1.3, Color(0.6, 0.61, 0.58))
	var moss := PlaceDetail.col(Color(0.2, 0.26, 0.12), 1.0)
	# Stamm, unten ausgestellt, leicht gebogen
	var pts := PackedVector3Array()
	var radii := PackedVector2Array()
	for k in 9:
		var t := k / 8.0
		var h := t * 5.6
		pts.append(Vector3(sin(t * 2.2) * 0.12, h, cos(t * 1.4) * 0.06 - 0.06))
		var r := lerpf(0.46, 0.36, t) + 0.32 * pow(1.0 - minf(t * 3.0, 1.0), 2.0)
		radii.append(Vector2(r, r * 0.94))
	HandKit.loft(tree, pts, radii, bark, 16)
	BuildKit.collider_box(tree, Vector3(0.9, 5.0, 0.9), Vector3(0, 2.5, 0))
	# Wurzelanläufe
	for k in 6:
		var a := k * TAU / 6.0 + rng.randf_range(-0.25, 0.25)
		var d := Vector3(cos(a), 0, sin(a))
		var len := rng.randf_range(1.1, 1.9)
		HandKit.loft(tree, PackedVector3Array([d * 0.25 + Vector3(0, 0.75, 0), d * 0.6 + Vector3(0, 0.25, 0), d * len * 0.75 + Vector3(0, 0.05, 0),
				d * len + Vector3(0, -0.12, 0)]), PackedVector2Array([Vector2(0.24, 0.3), Vector2(0.17, 0.2), Vector2(0.09, 0.08), Vector2(0.03, 0.03)]), bark, 8)
	# Moos auf der Wetterseite, Flechten
	for k in 8:
		var h := rng.randf_range(0.2, 2.2)
		var a := rng.randf_range(PI * 1.2, PI * 1.8)
		var blob := BuildKit.sphere(tree, rng.randf_range(0.1, 0.22), Vector3(cos(a) * 0.43, h, sin(a) * 0.43), moss, Vector3(1.0, 1.6, 0.25), 7)
		blob.rotation.y = -a + PI * 0.5
	# Krone: drei Hauptäste, je zwei bis drei Verzweigungen
	var dry := PlaceDetail.col(Color(0.5, 0.33, 0.16), 1.0)
	for k in 3:
		var a := k * TAU / 3.0 + 0.4
		var dir := Vector3(cos(a) * 0.55, 1.0, sin(a) * 0.55).normalized()
		_beech_limb(tree, pts[8] + Vector3(0, -0.2, 0), dir, 3.6, 0.27, 3, rng, bark, dry)


static func _beech_limb(tree: Node3D, from: Vector3, dir: Vector3, len: float, r: float, depth: int, rng: RandomNumberGenerator,
		bark: Material, dry: Material) -> void:
	var bend := Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.1, 0.15), rng.randf_range(-0.3, 0.3))
	var mid := from + dir * len * 0.5 + bend * len * 0.25
	var end := from + (dir + bend * 0.5).normalized() * len
	HandKit.loft(tree, PackedVector3Array([from, mid, end]), PackedVector2Array([Vector2(r, r), Vector2(r * 0.8, r * 0.8), Vector2(r * 0.55, r * 0.55)]), bark,
			10 if depth >= 2 else 6)
	if depth <= 0:
		# trockene Blätter am Zweigende
		if rng.randf() < 0.45:
			for l in 3:
				BuildKit.box(tree, Vector3(0.07, 0.004, 0.045), end + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.1, 0.05), rng.randf_range(-0.12, 0.12)),
						dry, false, Vector3(rng.randf_range(-60, 60), rng.randf() * 360.0, rng.randf_range(-40, 40)))
		return
	var n := 2 if depth == 1 else rng.randi_range(2, 3)
	var out := (end - from).normalized()
	for k in n:
		var side := out.cross(Vector3.UP).normalized().rotated(out, rng.randf() * TAU)
		var nd := (out * 0.75 + side * rng.randf_range(0.35, 0.7) + Vector3(0, 0.15, 0)).normalized()
		var start := mid.lerp(end, rng.randf_range(0.5, 1.0)) if k > 0 else end
		_beech_limb(tree, start, nd, len * rng.randf_range(0.55, 0.72), r * 0.55, depth - 1, rng, bark, dry)


## Am Stamm: Holzkreuz mit Wetterdach (daher der Name), eingeritztes Herz, Xares Foto in einer Klarsichthülle,
## Grablichter und gefrorene Blumen von seiner Mutter.
static func _kreuzbuche_shrine(root: Node3D, tree: Node3D) -> void:
	var front := Vector3(0.2, 0, 1.0).normalized()   # Seite zur Lichtung
	var yaw := rad_to_deg(atan2(front.x, front.z))
	var shrine := Node3D.new()
	shrine.name = "Shrine"
	shrine.position = front * 0.44 + Vector3(0, 1.75, 0)
	shrine.rotation_degrees.y = yaw
	tree.add_child(shrine)
	# Christians kleines Marterl (22.12.), am Stamm befestigt, darunter das Täfelchen
	var mt := VehicleModel.build(shrine, "marterl_small")
	mt.position = Vector3(0, -0.45, VehicleModel.size("marterl_small").z * 0.5 - 0.02)
	PlaceDetail.sign(shrine, "Herr, gib ihm\ndie ewige Ruh", Vector3(0, -0.56, 0.085), Vector2(0.28, 0.1), 0.0, Color(0.8, 0.75, 0.6), Color(0.2, 0.12, 0.08), 14)
	# Foto in der Klarsichthülle, mit Reißnägeln
	var photo := Node3D.new()
	photo.name = "XarePhoto"
	photo.position = _on_bark(front.rotated(Vector3.UP, 0.55), 1.45, 0.02)   # steckte halb im Stamm (Christian 28.12.)
	photo.rotation_degrees.y = yaw + rad_to_deg(0.55)
	tree.add_child(photo)
	BuildKit.box(photo, Vector3(0.17, 0.22, 0.004), Vector3.ZERO, PlaceDetail.col(Color(0.92, 0.92, 0.9), 0.15), false)
	image(photo, CLUB_PHOTO, Vector3(0, 0.02, 0.004), Vector2(0.14, 0.12), 0.0, Rect2(0.76, 0.2, 0.16, 0.5))
	PlaceDetail.sign(photo, "Xare – kimm hoam", Vector3(0, -0.07, 0.004), Vector2(0.15, 0.04), 0.0, Color(0.92, 0.92, 0.9), Color(0.15, 0.15, 0.4), 12)
	# eingeritztes Herz mit Buchstaben (alt, verwachsen)
	var carve := Label3D.new()
	carve.text = "♥\nX + L\n2019"
	carve.font_size = 40
	carve.pixel_size = 0.004
	carve.modulate = Color(0.25, 0.24, 0.22)
	carve.outline_size = 0
	carve.shaded = true
	carve.position = _on_bark(front.rotated(Vector3.UP, -0.6), 1.25, 0.012)
	carve.rotation_degrees.y = yaw - rad_to_deg(0.6)
	tree.add_child(carve)
	# Grablichter (eins brennt), gefrorene Blumen
	var base := tree.position + front * 0.6
	PlaceDetail.votive(root, base + Vector3(0.1, 0.02, 0.05), true)
	PlaceDetail.votive(root, base + Vector3(-0.2, 0.02, 0.12), false, Color(0.9, 0.85, 0.75))
	PlaceDetail.votive(root, base + Vector3(0.32, 0.02, -0.05), false)
	var stem := PlaceDetail.col(Color(0.18, 0.22, 0.12), 1.0)
	var bloom := PlaceDetail.col(Color(0.55, 0.12, 0.14), 0.9)
	for k in 7:
		var fp := base + Vector3(-0.1 + k * 0.03, 0.03, 0.25 + (k % 2) * 0.02)
		BuildKit.cylinder(root, 0.004, 0.4, fp + Vector3(0.18, 0.01, 0), stem, false, Vector3(0, 10 * k, 84), -1.0, 4)
		BuildKit.sphere(root, 0.032, fp + Vector3(-0.02, 0.025, 0), bloom, Vector3(1.0, 0.8, 1.0), 6)


## Die Suche: zerrissenes Absperrband an Stamm und Pflöcken, gelbe Spurentafeln mit Nummern, orange Sprühkreise
## um die Abdrücke, eine zerbrochene Rute aus Birkenreisig, Splitter einer Kuhglocke.
static func _kreuzbuche_search(root: Node3D, rng: RandomNumberGenerator) -> void:
	var stake_mat := PlaceKit.mat("wood")
	var posts: Array[Vector3] = []
	for k in 6:
		var a := k * TAU / 6.0 + 0.5
		var p := PlaceKit.on_ground(root, cos(a) * 6.5, sin(a) * 6.5)
		BuildKit.box(root, Vector3(0.05, 1.0, 0.05), p + Vector3(0, 0.45, 0), stake_mat, false, Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)))
		posts.append(p + Vector3(0, 0.85, 0))
	for k in 6:
		if k == 2 or k == 4:
			continue
		PlaceDetail.cable(root, posts[k], posts[(k + 1) % 6], 0.3, 0.012, Color(0.85, 0.12, 0.08) if k % 2 == 0 else Color(0.92, 0.9, 0.88))
	for k in [2, 4]:
		var p: Vector3 = posts[k]
		BuildKit.box(root, Vector3(0.03, 0.7, 0.01), p + Vector3(0.04, -0.4, 0), PlaceDetail.col(Color(0.85, 0.12, 0.08)), false, Vector3(0, 0, 10))
	# Spurentafeln (gelbe Klappschilder) an den Abdrücken
	var yellow := PlaceDetail.col(Color(0.95, 0.78, 0.08), 0.6)
	var spots := [Vector2(2.5, 1.2), Vector2(-1.0, 3.0), Vector2(-3.4, 0.8), Vector2(1.0, -2.6), Vector2(3.3, 2.6), Vector2(-2.2, -2.4)]
	for k in spots.size():
		var sp: Vector2 = spots[k]
		var m := Node3D.new()
		m.position = PlaceKit.on_ground(root, sp.x, sp.y)
		m.rotation_degrees.y = rng.randf() * 360.0
		root.add_child(m)
		for sz: float in [-1.0, 1.0]:
			BuildKit.box(m, Vector3(0.12, 0.13, 0.006), Vector3(0, 0.06, sz * 0.024), yellow, false, Vector3(-sz * 20.0, 0, 0))   # oben zusammen, unten offen (standen kopf)
		var lbl := Label3D.new()
		lbl.text = str(k + 1)
		lbl.font_size = 64
		lbl.pixel_size = 0.0018
		lbl.modulate = Color(0.05, 0.05, 0.05)
		lbl.outline_size = 0
		lbl.shaded = true
		lbl.position = Vector3(0, 0.066, 0.027)
		lbl.rotation_degrees.x = -20.0
		m.add_child(lbl)
		# orangener Sprühkreis drumherum
		var ring := HandKit.arc(PlaceKit.on_ground(root, sp.x + 0.3, sp.y, 0.02), 0.35, 0, 340, 14, Vector3.RIGHT, Vector3.BACK)
		for i in ring.size():
			ring[i].y = PlaceKit.ground(root, ring[i].x, ring[i].z) + 0.015
		HandKit.tube(root, ring, 0.012, PlaceDetail.col(Color(1.0, 0.42, 0.05), 0.8), 4)
	# zerbrochene Rute aus Birkenreisig
	var twig := PlaceDetail.col(Color(0.32, 0.22, 0.16), 1.0)
	var rp := PlaceKit.on_ground(root, -0.6, 0.9, 0.03)
	for k in 14:
		var len := rng.randf_range(0.5, 0.9)
		BuildKit.cylinder(root, 0.006, len, rp + Vector3(rng.randf_range(-0.04, 0.04), 0.01, rng.randf_range(-0.04, 0.04)), twig, false,
				Vector3(90 + rng.randf_range(-8, 8), 35 + rng.randf_range(-12, 12), 0), 0.002, 4)
	BuildKit.cylinder(root, 0.03, 0.08, rp + Vector3(0.05, 0.02, -0.06), PlaceDetail.col(Color(0.6, 0.2, 0.15)), false, Vector3(90, 35, 0), -1.0, 8)
	for k in 9:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.6, 1.8)
		var p := PlaceKit.on_ground(root, 1.4 + cos(a) * d, -0.8 + sin(a) * d, 0.012)
		BuildKit.box(root, Vector3(rng.randf_range(0.03, 0.07), 0.004, rng.randf_range(0.02, 0.05)), p, PlaceDetail.col(Color(0.35, 0.3, 0.22), 0.5, 0.7), false,
				Vector3(rng.randf_range(-20, 20), rng.randf() * 360.0, 0))
