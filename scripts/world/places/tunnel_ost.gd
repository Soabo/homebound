class_name TunnelOst
extends RefCounted
## Tunnelportal „Tunnel Ost“ (Christian 14.12.2026: „neu und mit Liebe gestalten“). Eine Tunnelbaustelle von ReZort mitten in der
## Schicht verlassen: Portal aus Beton mit Flügelmauern in der Felswand, Röhre mit Stahlbögen, Spritzbeton, Lüftungsschlauch,
## Kabeln und Notausgangsschildern – am Ende verschließt fremdes Geflecht den Vortrieb (Notiz tunnel_abschaltfolge2).
## Davor die Baustelleneinrichtung: Bürocontainer „SiteOffice“ (Notizen tunnel_massnahme11, stef_tunnel, Bauplan bp_overload,
## Electronics), Lagercontainer „Store“ (Scrap, Fuel), Grubenlok mit Loren auf dem Gleis, Bagger, Zementsilo, Haufwerk, gestapelte
## Ausbaubögen, Lüfter (dreht noch), Aggregat und Kompressor, Lichtmast, Baustellenampel auf Rot, Bauschild, Bauzaun, Dixi-Klos,
## Schichttisch mit Brotzeit. Lokal: +x = in den Berg (Felswand ab x ≈ 26), Weg kommt von Westen.

const PORTAL_X := 22.0
const LENGTH := 44.0
const R := 3.0          ## Innenradius des Gewölbes
const SPRING := 2.6     ## Höhe des Bogenansatzes


static func build(root: Node3D) -> void:
	var floor_y := PlaceKit.ground(root, 0, 0)
	var tube := _tube(root, floor_y)
	_portal(root, floor_y)
	_site(root)
	var office := _office(root, Vector3(2.0, 0, -12.5))
	_store(root, Vector3(2.0, 0, 12.5))
	_rail_yard(root, floor_y)
	_machines(root)
	_traces(root, office)
	var _u := tube


static func _g(root: Node3D, x: float, z: float) -> float:
	return PlaceKit.ground(root, x, z)


# --- Röhre ------------------------------------------------------------------------------------------

## Hufeisenprofil als ein Netz (Spritzbeton), Stahlbögen alle 1,5 m, Sohle mit Gleis, Wasserrinne, Lüftungsschlauch,
## Kabelpritsche, Lampen (die ersten brennen), Notausgangsschilder, Lore; hinten das fremde Geflecht.
static func _tube(root: Node3D, floor_y: float) -> Node3D:
	var tube := Node3D.new()
	tube.name = "Tube"
	tube.position = Vector3(PORTAL_X, floor_y, 0)
	root.add_child(tube)
	var shot := PlaceDetail.col(Color(0.55, 0.55, 0.52), 0.95)
	# Querschnitt (y-z-Ebene), als Band von außen nach innen
	var outer := R + 0.35
	var pts := PackedVector2Array([Vector2(outer, 0), Vector2(outer, SPRING)])
	for i in range(1, 16):
		var a := PI * i / 16.0
		pts.append(Vector2(cos(a) * outer, SPRING + sin(a) * outer))
	pts.append_array([Vector2(-outer, SPRING), Vector2(-outer, 0), Vector2(-R, 0), Vector2(-R, SPRING)])
	for i in range(15, 0, -1):
		var a := PI * i / 16.0
		pts.append(Vector2(cos(a) * R, SPRING + sin(a) * R))
	pts.append_array([Vector2(R, SPRING), Vector2(R, 0)])
	var shell := HandKit.extrude(tube, pts, LENGTH * 0.5, shot)
	shell.rotation_degrees.y = 90.0
	shell.position = Vector3(LENGTH * 0.5, 0, 0)
	for sz: float in [-1.0, 1.0]:
		BuildKit.collider_box(tube, Vector3(LENGTH, SPRING + 1.5, 0.35), Vector3(LENGTH * 0.5, (SPRING + 1.5) * 0.5, sz * (R + 0.17)))
	BuildKit.collider_box(tube, Vector3(LENGTH, 0.3, R * 2.0 + 0.7), Vector3(LENGTH * 0.5, SPRING + R + 0.3, 0))
	BuildKit.box(tube, Vector3(LENGTH, 0.3, R * 2.0 + 0.4), Vector3(LENGTH * 0.5, -0.15, 0), PlaceKit.mat("stone_dark"), true)
	BuildKit.box(tube, Vector3(LENGTH, 0.06, R * 2.0 - 0.2), Vector3(LENGTH * 0.5, 0.02, 0), PlaceKit.mat("gravel"), false)
	# Stahlbögen
	var steel := PlaceDetail.col(Color(0.35, 0.3, 0.26), 0.6, 0.6)
	var n := int(LENGTH / 1.5)
	for k in n:
		var x := 0.8 + k * 1.5
		var arc := PackedVector3Array([Vector3(x, 0, -R + 0.1), Vector3(x, SPRING, -R + 0.1)])
		for i in range(1, 12):
			var a := PI - PI * i / 12.0
			arc.append(Vector3(x, SPRING + sin(a) * (R - 0.1), cos(a) * (R - 0.1)))
		arc.append_array([Vector3(x, SPRING, R - 0.1), Vector3(x, 0, R - 0.1)])
		HandKit.tube(tube, arc, 0.06, steel, 4, Vector3.RIGHT)
	# Gleis, Schwellen, Wasserrinne
	for k in int((LENGTH - 6.0) / 0.8):
		BuildKit.box(tube, Vector3(0.22, 0.1, 2.2), Vector3(0.5 + k * 0.8, 0.07, 0), PlaceKit.mat("wood_old"), false)
	for sz: float in [-0.6, 0.6]:
		BuildKit.box(tube, Vector3(LENGTH - 6.0, 0.09, 0.07), Vector3((LENGTH - 6.0) * 0.5, 0.165, sz), PlaceKit.mat("rust"), false)
	var water := PlaceDetail.col(Color(0.12, 0.14, 0.15, 0.8), 0.05, 0.2)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	BuildKit.box(tube, Vector3(LENGTH, 0.02, 0.35), Vector3(LENGTH * 0.5, 0.052, -R + 0.35), water, false)
	# Lüftungsschlauch an der Firste, Kabelpritsche an der Wand
	var duct := PlaceDetail.col(Color(0.85, 0.7, 0.15), 0.8)
	var dp := PackedVector3Array()
	for k in 12:
		dp.append(Vector3(-4.0 + k * (LENGTH - 2.0) / 11.0, SPRING + 1.9 - sin(k * 0.9) * 0.08, -1.4))
	HandKit.tube(tube, dp, 0.38, duct, 12)
	BuildKit.box(tube, Vector3(LENGTH - 4.0, 0.04, 0.25), Vector3((LENGTH - 4.0) * 0.5, 2.1, R - 0.2), PlaceKit.mat("metal"), false)
	for k in 3:
		BuildKit.box(tube, Vector3(LENGTH - 4.0, 0.035, 0.035), Vector3((LENGTH - 4.0) * 0.5, 2.15, R - 0.28 + k * 0.08), PlaceDetail.col([Color(0.05, 0.05, 0.05), Color(0.6, 0.3, 0.1), Color(0.1, 0.2, 0.5)][k] as Color), false)
	# Lampen: die ersten beiden brennen, dann Dunkel
	for k in 7:
		var lp := Vector3(3.0 + k * 6.0, 2.7, -R + 0.25)
		var on := k < 2
		var lm := BuildKit.emissive_mat(Color(1.0, 0.85, 0.55), 2.2 if on else 0.0)
		BuildKit.box(tube, Vector3(0.5, 0.12, 0.14), lp, lm, false)
		if on:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.82, 0.55)
			l.light_energy = 0.9
			l.omni_range = 7.0
			l.shadow_enabled = false
			l.light_volumetric_fog_energy = 0.0
			l.position = lp + Vector3(0, -0.3, 0.6)
			tube.add_child(l)
	for k in 4:
		PlaceDetail.sign(tube, "NOTAUSGANG ←", Vector3(6.0 + k * 10.0, 1.8, R - 0.32), Vector2(0.45, 0.16), 180.0, Color(0.1, 0.55, 0.25), Color(0.95, 0.95, 0.95), 26, false)
	PlaceDetail.sign(tube, "VORTRIEB  STATION 0+044", Vector3(LENGTH - 8.0, 2.3, -R + 0.3), Vector2(0.9, 0.22), 0.0, Color(0.95, 0.8, 0.1), Color(0.05, 0.05, 0.05), 26)
	# Lore auf dem Gleis
	var cart := Node3D.new()
	cart.position = Vector3(18.0, 0.22, 0)
	tube.add_child(cart)
	_lore(cart, PlaceKit.mat("rust"))
	# Am Ende: fremdes Geflecht verschließt den Vortrieb
	var wall := Node3D.new()
	wall.name = "Growth"
	wall.position = Vector3(LENGTH - 2.0, 0, 0)
	tube.add_child(wall)
	# fester Körper: durch das Geflecht kommt man nicht (20.12.: man lief durch alles hindurch)
	BuildKit.collider_box(wall, Vector3(1.6, 5.4, R * 2.0), Vector3(0.2, 2.7, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4444
	for i in 30:
		BuildKit.sphere(wall, rng.randf_range(0.4, 1.1), Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0.3, 5.0), rng.randf_range(-2.6, 2.6)), PlaceKit.mat("alien"), Vector3(0.6, 1.0, 1.0), 8)
	for i in 8:
		BuildKit.sphere(wall, 0.12, Vector3(-0.9, rng.randf_range(0.5, 4.5), rng.randf_range(-2.2, 2.2)), PlaceKit.mat("glow"), Vector3.ONE, 6)
	# Ranken kriechen schon die Stahlbögen entlang Richtung Ausgang
	var vine := PlaceDetail.col(Color(0.14, 0.1, 0.14), 0.6)
	for k in 5:
		var z := -2.4 + k * 1.2
		var vp := PackedVector3Array()
		for j in 6:
			vp.append(Vector3(-j * 1.4, 0.1 + absf(sin(j + k)) * (3.0 + k * 0.3), z + sin(j * 1.7 + k) * 0.4))
		HandKit.loft(wall, vp, PackedVector2Array([Vector2(0.12, 0.1), Vector2(0.1, 0.08), Vector2(0.08, 0.06), Vector2(0.06, 0.05), Vector2(0.04, 0.03), Vector2(0.01, 0.01)]), vine, 6)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.7, 0.45, 1.0)
	glow.light_energy = 1.4
	glow.omni_range = 12.0
	glow.shadow_enabled = false
	glow.light_volumetric_fog_energy = 0.0
	glow.position = Vector3(-2.0, 2.5, 0)
	wall.add_child(glow)
	BuildKit.box(tube, Vector3(0.8, 0.6, 0.8), Vector3(LENGTH - 6.0, 0.3, 1.6), PlaceKit.mat("wood_h"), true)
	PlaceKit.note(tube, "tunnel_abschaltfolge2", Vector3(LENGTH - 6.0, 0.62, 1.6))
	BuildKit.sphere(tube, 0.15, Vector3(LENGTH - 7.5, 0.12, -1.0), PlaceDetail.col(Color(0.95, 0.95, 0.92), 0.5), Vector3(1.0, 0.7, 1.15), 10)   # Helm
	# Fels über der Röhre (deckt den Einschnitt im Berg ab)
	# Abschnittsweise je 4 m: nur so hoch wie das Gelände links/rechts des Einschnitts (sonst ragt ein Klotz aus dem Hang)
	var roof_y := floor_y + SPRING + R + 0.35
	var seg := 2.0
	var cover := (PlaceKit.mat("rock") as BaseMaterial3D).duplicate() as BaseMaterial3D
	cover.albedo_color = cover.albedo_color * Color(0.62, 0.64, 0.6)
	SnowCover.register(cover)
	for k in int(LENGTH / seg):
		var x0 := PORTAL_X + 0.8 + k * seg
		var top := -INF
		for dx: float in [0.0, seg * 0.5, seg]:
			for sz: float in [-1.0, 1.0]:
				var gy := PlaceKit.ground(root, x0 + dx, sz * 4.6)
				top = gy if top == -INF else minf(top, gy)
		if top > roof_y + 0.3:
			top -= 0.15
			BuildKit.box(root, Vector3(seg + 0.05, top - roof_y, 7.4), Vector3(x0 + seg * 0.5, roof_y + (top - roof_y) * 0.5 + 0.05, 0), cover, false)
	return tube


## Kipplore: Mulde auf Fahrgestell, Räder, Kupplung.
static func _lore(n: Node3D, mat: Material) -> void:
	var dark := PlaceDetail.col(Color(0.08, 0.08, 0.08), 0.5, 0.5)
	BuildKit.box(n, Vector3(1.4, 0.16, 1.1), Vector3(0, 0.3, 0), dark, false)
	BuildKit.collider_box(n, Vector3(1.6, 1.1, 1.1), Vector3(0, 0.6, 0))   # 20.12.: man lief durch die Lore
	# Mulde längs zum Gleis (22.12.: stand übereck, die Brocken stachen durch die Wand)
	var bin := Node3D.new()
	bin.position = Vector3(0, 0.38, 0)
	bin.scale = Vector3(1.55, 1.0, 1.15)
	n.add_child(bin)
	BuildKit.lathe(bin, PackedVector2Array([Vector2(0, 0), Vector2(0.55, 0), Vector2(0.7, 0.7), Vector2(0.66, 0.7), Vector2(0.52, 0.04), Vector2(0, 0.04)]), Vector3.ZERO, mat, 4, Vector3(0, 45, 0))
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.6, 0.6]:
			BuildKit.cylinder(n, 0.16, 0.06, Vector3(sx, 0.16, sz), dark, false, Vector3(90, 0, 0), -1.0, 12)
	for sx: float in [-0.85, 0.85]:
		BuildKit.box(n, Vector3(0.25, 0.08, 0.08), Vector3(sx, 0.3, 0), dark, false)
	for k in 6:
		BuildKit.sphere(n, 0.18, Vector3(-0.3 + (k % 3) * 0.3, 1.0, -0.2 + (k / 3) * 0.4), PlaceKit.mat("rock"), Vector3(1.2, 0.8, 1.0), 6)


# --- Portal ------------------------------------------------------------------------------------------

## Stirnwand aus Beton mit Gewölbeöffnung, Kranzgesims, Flügelmauern schräg in den Hang, Firmenschild, Station, Baustellenampel.
static func _portal(root: Node3D, floor_y: float) -> void:
	var p := Node3D.new()
	p.name = "Portal"
	p.position = Vector3(PORTAL_X, floor_y, 0)
	p.rotation_degrees.y = -90.0    # Wandebene = lokale x/y, Vorderseite (+z) zeigt nach -x (zur Baustelle)
	root.add_child(p)
	var conc := PlaceKit.mat("concrete")
	var wall_w := 15.0
	var top := SPRING + R + 2.6
	BuildKit.wall(p, Vector2(-wall_w * 0.5, 0), Vector2(wall_w * 0.5, 0), 0.0, top, 1.0, conc, [Vector4(wall_w * 0.5, R * 2.0 + 0.7, 0.0, SPRING + R + 0.35)], "Head")
	PlaceDetail.arch_fill(p, Vector3(0, SPRING, 0), R * 2.0 + 0.7, 1.0, conc)
	BuildKit.box(p, Vector3(wall_w + 0.6, 0.4, 1.4), Vector3(0, top + 0.2, 0.1), conc, false)
	# Gewölbering (Laibung) aus dunklerem Beton
	var ring := PackedVector3Array()
	for i in 17:
		var a := PI * i / 16.0
		ring.append(Vector3(cos(a) * (R + 0.55), SPRING + sin(a) * (R + 0.55), 0.55))
	HandKit.tube(p, ring, 0.2, PlaceKit.mat("stone_dark"), 6, Vector3(0, 0, 1))
	# Flügelmauern: abgestuft, schräg zum Hang
	for s: float in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.position = Vector3(s * wall_w * 0.5, 0, 0)
		wing.rotation_degrees.y = s * -35.0
		p.add_child(wing)
		for k in 5:
			var hk := top - k * 1.4
			BuildKit.box(wing, Vector3(2.0, hk, 0.8), Vector3(s * (1.0 + k * 2.0), hk * 0.5, 0.0), conc, true)
			BuildKit.box(wing, Vector3(2.0, 0.25, 1.0), Vector3(s * (1.0 + k * 2.0), hk + 0.12, 0.0), conc, false)
	# Beschriftung, Firmenzeichen, Stationsschild, Jahreszahl
	var sign := PlaceDetail.sign(p, "", Vector3(0, top - 0.9, 0.52), Vector2(6.2, 1.1), 0.0, Color(0.12, 0.2, 0.32), Color(0.95, 0.95, 0.9), 8)
	var l := PlacesDay.label(sign, "TUNNEL OST\nReZort Industries · Infrastrukturprojekt", Vector3(0.4, 0, 0.012), 70, Color(0.95, 0.95, 0.9))
	l.pixel_size = 0.004
	AussenstelleMP4._logo(sign, Vector3(-2.6, 0, 0.012), 0.36)
	PlacesDay.label(p, "2019", Vector3(0, SPRING + R + 0.75, 0.53), 60, Color(0.25, 0.25, 0.25))
	PlaceDetail.sign(p, "BAUSTELLE – BETRETEN VERBOTEN\nHelmpflicht!", Vector3(-5.3, 2.0, 0.52), Vector2(1.6, 0.6), 0.0, Color(0.95, 0.8, 0.1), Color(0.05, 0.05, 0.05), 26)
	PlaceDetail.sign(p, "ACHTUNG SPRENGARBEITEN\n1 langer Ton = Sprengung\n2 kurze Töne = Entwarnung", Vector3(5.3, 2.0, 0.52), Vector2(1.6, 0.7), 0.0, Color(0.85, 0.12, 0.1), Color(0.98, 0.98, 0.95), 22)
	# Baustellenampel neben dem Gleis (rot an)
	var amp := Node3D.new()
	amp.position = Vector3(-R - 1.2, 0, 1.4)
	p.add_child(amp)
	BuildKit.cylinder(amp, 0.05, 2.4, Vector3(0, 1.2, 0), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 8)
	BuildKit.box(amp, Vector3(0.3, 0.7, 0.25), Vector3(0, 2.6, 0), PlaceDetail.col(Color(0.9, 0.75, 0.1), 0.5), false)
	for k in 2:
		BuildKit.cylinder(amp, 0.1, 0.05, Vector3(0, 2.78 - k * 0.32, 0.13), BuildKit.emissive_mat(Color(1.0, 0.1, 0.05), 2.5) if k == 0 else PlaceDetail.col(Color(0.1, 0.25, 0.1), 0.3), false, Vector3(90, 0, 0), -1.0, 12)
	# Lüfter an der Portalwand (dreht langsam), speist den Lüftungsschlauch
	var fan := Node3D.new()
	fan.position = Vector3(R + 2.0, SPRING + 1.4, 1.2)
	p.add_child(fan)
	BuildKit.cylinder(fan, 0.75, 1.8, Vector3.ZERO, PlaceDetail.col(Color(0.3, 0.45, 0.35), 0.5, 0.4), false, Vector3(90, 0, 0), -1.0, 18)
	var blades := Node3D.new()
	blades.position = Vector3(0, 0, 0.92)
	fan.add_child(blades)
	for k in 5:
		BuildKit.box(blades, Vector3(0.12, 0.62, 0.03), Vector3(sin(k * TAU / 5.0) * 0.32, cos(k * TAU / 5.0) * 0.32, 0), PlaceKit.mat("metal"), false, Vector3(0, 20, -k * 72.0))
	var spin := blades.create_tween().set_loops()
	spin.tween_property(blades, "rotation:z", TAU, 3.5).from(0.0)
	for k in 3:
		BuildKit.box(fan, Vector3(0.05, 0.05, 0.02), Vector3(-0.5 + k * 0.5, 0.0, 0.95), PlaceKit.mat("metal"), false, Vector3(0, 0, 90))
	var hum := AudioStreamPlayer3D.new()
	hum.stream = SoundBank.get_sound("generator")
	hum.volume_db = -18.0
	hum.max_distance = 25.0
	hum.pitch_scale = 0.7
	hum.autoplay = true
	fan.add_child(hum)


# --- Baustelle ------------------------------------------------------------------------------------

## Bauzaun im Westen mit offenem Tor, großes Bauschild, Kiesfläche, Lichtmast, Dixi-Klos, Pfützen.
static func _site(root: Node3D) -> void:
	PlaceDetail.ground_patch(root, Rect2(-20.0, -20.0, 42.0, 40.0), PlaceKit.mat("gravel"), 0.03, 4.0, "SiteGravel")
	var mud := PlaceDetail.col(Color(0.2, 0.17, 0.13), 0.95)
	PlaceDetail.ground_patch(root, Rect2(6.0, -4.0, 16.0, 8.0), mud, 0.05, 2.0, "Mud")
	var water := PlaceDetail.col(Color(0.15, 0.17, 0.18, 0.75), 0.05, 0.2)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var rng := RandomNumberGenerator.new()
	rng.seed = 2019
	for k in 7:
		var p := Vector2(rng.randf_range(-14.0, 18.0), rng.randf_range(-16.0, 16.0))
		BuildKit.cylinder(root, rng.randf_range(0.5, 1.4), 0.01, Vector3(p.x, _g(root, p.x, p.y) + 0.07, p.y), water, false, Vector3.ZERO, -1.0, 16).scale = Vector3(1.0, 1.0, rng.randf_range(0.5, 1.0))
	# Bauzaun im Westen (Tor offen, ein Feld umgeweht)
	for k in 12:
		var z := -21.0 + k * 3.5
		if absf(z + 1.75) < 3.5:
			continue
		CheckpointMauth._fence_panel(root, Vector3(-20.5, 0, z), Vector3(-20.5, 0, z + 3.5), k == 9, -1.0, k)
	var gate := Node3D.new()
	gate.position = PlaceKit.on_ground(root, -20.5, 1.7)
	gate.rotation_degrees.y = 65.0
	root.add_child(gate)
	BuildKit.box(gate, Vector3(0.03, 2.0, 3.4), Vector3(0, 1.15, -1.7), PlaceKit.chainlink_mat(), false)
	BuildKit.box(gate, Vector3(0.05, 0.05, 3.4), Vector3(0, 2.15, -1.7), PlaceKit.mat("metal"), false)
	BuildKit.box(gate, Vector3(0.05, 0.05, 3.4), Vector3(0, 0.15, -1.7), PlaceKit.mat("metal"), false)
	BuildKit.box(gate, Vector3(0.05, 2.0, 0.05), Vector3(0, 1.15, -3.4), PlaceKit.mat("metal"), false)
	BuildKit.box(gate, Vector3(0.09, 2.5, 0.09), Vector3(0, 1.0, 0.0), PlaceKit.mat("metal"), false)   # Torpfosten (24.12.: das Tor hing in der Luft)
	# Bauschild
	var bp := PlaceKit.on_ground(root, -19.0, -7.0)
	var board := Node3D.new()
	board.name = "ProjectBoard"
	board.position = bp
	board.rotation_degrees.y = -90.0
	root.add_child(board)
	for sx: float in [-1.6, 1.6]:
		BuildKit.box(board, Vector3(0.14, 3.6, 0.14), Vector3(sx, 1.8, 0), PlaceKit.mat("wood_old"), true)
	var s := PlaceDetail.sign(board, "INFRASTRUKTURPROJEKT OSTBAHN\nTunnel Ost · Bauabschnitt 3\n\nBauherr: ReZort Industries GmbH\nLänge: 1.840 m · Vortrieb: 44 m\nBauzeit: 2019 – 2022\n\nSTAND: EINGESTELLT",
			Vector3(0, 2.4, 0.09), Vector2(3.4, 1.9), 0.0, Color(0.95, 0.95, 0.92), Color(0.12, 0.2, 0.32), 30)
	AussenstelleMP4._logo(s, Vector3(1.3, 0.62, 0.012), 0.22)
	BuildKit.box(s, Vector3(2.0, 0.3, 0.01), Vector3(0.2, -0.75, 0.012), PlaceDetail.col(Color(0.85, 0.12, 0.1), 0.5), false, Vector3(0, 0, 8))
	# Lichtmast (brennt, ein Strahler flackert) und Dixi-Klos
	CheckpointMauth._light_tower(root, Vector3(-6.0, 0, 8.0), true, false)
	CheckpointMauth._toilets(root, Vector3(-16.0, 0, 15.0))


## Bürocontainer (unten Büro, oben ein zweiter mit Außentreppe): Planschrank, Tisch mit Schichtbuch, Notizen, Bauplan.
static func _office(root: Node3D, at: Vector3) -> Node3D:
	var o := PlaceKit.hut(root, "SiteOffice", PlaceKit.on_ground(root, at.x, at.z), Vector2(6.0, 2.6), 2.5, 0.0, "tin", "flat", "tin", 0.9, true)
	BuildKit.box(o, Vector3(1.6, 0.05, 0.8), Vector3(-1.5, 0.76, -0.7), PlaceKit.mat("table"), true)
	for sx: float in [-0.75, 0.75]:
		BuildKit.box(o, Vector3(0.05, 0.74, 0.7), Vector3(-1.5 + sx, 0.38, -0.7), PlaceKit.mat("metal"), false)
	PlaceKit.note(o, "tunnel_massnahme11", Vector3(-1.8, 0.79, -0.7))
	PlaceKit.blueprint(o, "bp_overload", "Überlastungsmodul", Vector3(-1.0, 0.79, -0.7))
	# zweiter Tisch an der Rückwand (22.12.: Parkschein und Ladestation schwebten neben dem Schreibtisch)
	BuildKit.box(o, Vector3(1.5, 0.04, 0.5), Vector3(0.25, 0.77, -0.94), PlaceKit.mat("table"), true)
	for sx: float in [-0.7, 0.7]:
		BuildKit.box(o, Vector3(0.05, 0.75, 0.45), Vector3(0.25 + sx, 0.38, -0.94), PlaceKit.mat("metal"), false)
	PlaceKit.note(o, "stef_tunnel", Vector3(-0.2, 0.79, -0.85))   # Stefanies Spur: alter Parkschein
	PlaceKit.loot(o, "Electronics", "electronics", 3, Vector3(2.0, 0.06, -0.7), "case")
	PlaceDetail.chair(o, Vector3(-1.5, 0.06, 0.0), 180.0, "furn")
	PlaceDetail.sign(o, "TUNNEL OST – BAUABSCHNITT 3\nVortrieb: 44 m – EINGESTELLT\nMaßnahme 11 umsetzen!", Vector3(0.6, 1.5, -1.22), Vector2(1.0, 0.55), 0.0, Color(0.92, 0.94, 0.96), Color(0.1, 0.15, 0.35), 24)
	# Planschrank, Helme am Haken, Funkgerät-Ladestation, Kaffeemaschine
	BuildKit.box(o, Vector3(1.0, 0.9, 0.7), Vector3(2.3, 0.45, 0.6), PlaceDetail.col(Color(0.5, 0.52, 0.52), 0.4, 0.5), true)
	for k in 4:
		BuildKit.box(o, Vector3(0.95, 0.02, 0.02), Vector3(2.3, 0.2 + k * 0.2, 0.96), PlaceKit.mat("metal"), false)
	for k in 3:
		BuildKit.sphere(o, 0.14, Vector3(2.6 - k * 0.35, 1.65, 1.2), PlaceDetail.col([Color(0.95, 0.95, 0.92), Color(0.95, 0.8, 0.1), Color(0.95, 0.95, 0.92)][k], 0.5), Vector3(1.0, 0.75, 1.1), 10)
	BuildKit.box(o, Vector3(0.35, 0.12, 0.2), Vector3(0.6, 0.85, -1.0), PlaceDetail.col(Color(0.1, 0.1, 0.1), 0.5), false)
	for k in 3:
		BuildKit.box(o, Vector3(0.05, 0.2, 0.04), Vector3(0.5 + k * 0.08, 0.98, -1.0), PlaceDetail.col(Color(0.15, 0.15, 0.15), 0.5), false)
	BuildKit.box(o, Vector3(0.05, 0.03, 0.005), Vector3(0.66, 1.0, -0.98), BuildKit.emissive_mat(Color(0.2, 1.0, 0.3), 1.0), false)
	PlaceDetail.clutter(o, Vector3(-1.2, 0.79, -0.5), Vector2(0.4, 0.2), 4646, 1, ["papers"])
	PlaceDetail.lamp(o, Vector3(0, 2.05, 0), "hanging", false, 0.0, Color(1.0, 0.85, 0.6), 1.2, 7.0, 0.45)
	# zweiter Container obendrauf mit Treppe und Geländer
	var steel := PlaceDetail.col(Color(0.82, 0.83, 0.82), 0.5, 0.3)
	SnowCover.register(steel)
	BuildKit.box(o, Vector3(6.0, 2.5, 2.6), Vector3(0, 3.95, 0), steel, true)
	for k in 3:
		BuildKit.box(o, Vector3(0.9, 0.8, 0.02), Vector3(-2.0 + k * 2.0, 4.2, 1.31), PlaceKit.mat("glass"), false)
	PlacesDay.label(o, "BAULEITUNG", Vector3(0, 4.95, 1.32), 40, Color(0.12, 0.2, 0.32))
	for k in 9:
		BuildKit.box(o, Vector3(0.9, 0.05, 0.25), Vector3(3.6, 0.25 + k * 0.3, 1.0 - k * 0.27), PlaceKit.mat("metal"), false)
	# Wangen unter den Stufen, Podest auf Stützen, verschlossene Tür oben
	for sx: float in [3.17, 4.03]:
		BuildKit.beam_between(o, Vector3(sx, 0.0, 1.22), Vector3(sx, 2.72, -1.2), 0.07, PlaceKit.mat("metal"))
		BuildKit.box(o, Vector3(0.07, 2.72, 0.07), Vector3(sx, 1.36, -2.05), PlaceKit.mat("metal"), true)
	BuildKit.collider_box(o, Vector3(0.9, 0.06, 3.65), Vector3(3.6, 1.42, 0.0), Vector3(48.0, 0, 0))
	BuildKit.box(o, Vector3(0.03, 2.0, 0.85), Vector3(3.015, 3.78, -0.75), PlaceDetail.col(Color(0.45, 0.48, 0.5), 0.5, 0.3), false)
	BuildKit.box(o, Vector3(0.05, 0.03, 0.12), Vector3(3.045, 3.75, -0.45), PlaceDetail.col(Color(0.1, 0.1, 0.1), 0.4), false)
	BuildKit.box(o, Vector3(1.0, 0.06, 1.0), Vector3(3.6, 2.75, -1.6), PlaceKit.mat("metal"), true)
	BuildKit.beam_between(o, Vector3(4.05, 1.0, 1.3), Vector3(4.05, 3.6, -1.1), 0.04, PlaceKit.mat("metal"))
	for q: Vector3 in [Vector3(4.05, 0.45, 1.3), Vector3(4.05, 3.16, -1.12)]:   # Geländerpfosten
		BuildKit.box(o, Vector3(0.04, 1.1 if q.y < 1.0 else 0.88, 0.04), q, PlaceKit.mat("metal"), false)
	return o


## Lagercontainer (Doppeltür offen): Regale, Schrott, Kanister (Funde wie bisher), Kabeltrommel, Spritzbetonsäcke.
static func _store(root: Node3D, at: Vector3) -> void:
	var s := PlaceKit.hut(root, "Store", PlaceKit.on_ground(root, at.x, at.z), Vector2(6.0, 2.6), 2.5, 180.0, "tin", "flat", "tin", 1.6, false)
	PlaceKit.loot(s, "Scrap", "scrap", 8, Vector3(-1.4, 0.06, 0.0), "parts", 2)
	PlaceKit.loot(s, "Fuel", "fuel_can", 2, Vector3(1.6, 0.06, 0.4), "canister")
	PlaceDetail.shelf(s, Vector3(-2.4, 0.04, -0.9), 0.0, Vector3(1.0, 1.8, 0.4), 4, "cabinet")
	PlaceDetail.clutter(s, Vector3(-2.4, 0.5, -0.9), Vector2(0.9, 0.3), 4648, 6, ["boxes", "tools"])
	for k in 6:
		BuildKit.box(s, Vector3(0.6, 0.18, 0.4), Vector3(0.0 + (k % 2) * 0.62, 0.15 + (k / 2) * 0.19, -0.9), PlaceKit.mat("sackcloth"), false, Vector3(0, k * 4.0, 0))
	BuildKit.cylinder(s, 0.55, 0.6, Vector3(2.2, 0.55, -0.6), PlaceKit.mat("wood_old"), true, Vector3(90, 0, 0), -1.0, 14)
	BuildKit.cylinder(s, 0.4, 0.62, Vector3(2.2, 0.55, -0.6), PlaceDetail.col(Color(0.05, 0.05, 0.05), 0.6), false, Vector3(90, 0, 0), -1.0, 14)


## Grubengleis vom Portal auf den Platz: Gleis, Prellbock, Grubenlok (gelb) mit zwei Kipploren, eine umgekippt mit Haufwerk.
static func _rail_yard(root: Node3D, floor_y: float) -> void:
	var y := floor_y
	var x0 := 2.0
	for k in int((PORTAL_X - x0) / 0.8):
		BuildKit.box(root, Vector3(0.22, 0.1, 2.2), Vector3(x0 + k * 0.8, y + 0.07, 0), PlaceKit.mat("wood_old"), false)
	for sz: float in [-0.6, 0.6]:
		BuildKit.box(root, Vector3(PORTAL_X - x0, 0.09, 0.07), Vector3((PORTAL_X + x0) * 0.5, y + 0.165, sz), PlaceKit.mat("rust"), false)
	BuildKit.box(root, Vector3(0.6, 0.9, 2.0), Vector3(x0 - 0.4, y + 0.45, 0), PlaceDetail.col(Color(0.85, 0.15, 0.1), 0.5), true)   # Prellbock
	# Grubenlok
	var loco := Node3D.new()
	loco.name = "Loco"
	loco.position = Vector3(6.0, y + 0.22, 0)
	root.add_child(loco)
	var yellow := PlaceDetail.col(Color(0.92, 0.72, 0.1), 0.5, 0.3)
	SnowCover.register(yellow)
	var dark := PlaceDetail.col(Color(0.08, 0.08, 0.08), 0.5, 0.5)
	BuildKit.box(loco, Vector3(3.0, 0.25, 1.2), Vector3(0, 0.3, 0), dark, true)
	BuildKit.box(loco, Vector3(1.8, 0.9, 1.1), Vector3(-0.5, 0.88, 0), yellow, true)
	BuildKit.box(loco, Vector3(1.0, 1.5, 1.15), Vector3(0.95, 1.18, 0), yellow, true)
	BuildKit.box(loco, Vector3(1.05, 0.06, 1.2), Vector3(0.95, 1.95, 0), dark, false)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(loco, Vector3(0.6, 0.5, 0.02), Vector3(0.95, 1.4, s * 0.58), PlaceDetail.col(Color(0.07, 0.09, 0.1), 0.08, 0.4), false)
	for k in 6:
		BuildKit.box(loco, Vector3(0.02, 0.6, 1.0), Vector3(-1.3 + k * 0.18, 0.95, 0), dark, false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-0.6, 0.6]:
			BuildKit.cylinder(loco, 0.2, 0.08, Vector3(sx, 0.2, sz), dark, false, Vector3(90, 0, 0), -1.0, 12)
		BuildKit.box(loco, Vector3(0.15, 0.15, 0.15), Vector3(sx * 1.55, 0.6, 0.4), BuildKit.emissive_mat(Color(1.0, 0.9, 0.6), 0.0), false)
	PlacesDay.label(loco, "Lok 3", Vector3(-0.5, 0.95, 0.56), 40, Color(0.1, 0.1, 0.1))
	for k in 2:
		var c := Node3D.new()
		c.position = Vector3(9.2 + k * 2.0, y + 0.06, 0)
		root.add_child(c)
		_lore(c, PlaceKit.mat("rust"))
	var tipped := Node3D.new()
	tipped.position = PlaceKit.on_ground(root, 12.0, -3.6)
	tipped.rotation_degrees = Vector3(0, 20, 95)
	root.add_child(tipped)
	_lore(tipped, PlaceKit.mat("rust"))
	for k in 8:
		BuildKit.sphere(root, 0.22, PlaceKit.on_ground(root, 12.8 + (k % 3) * 0.35, -4.4 - (k / 3) * 0.3, 0.1), PlaceKit.mat("rock"), Vector3(1.2, 0.7, 1.0), 6)


## Bagger am Portal, Zementsilo, Haufwerk aus dem Vortrieb, gestapelte Ausbaubögen, Bewehrungsstahl, Aggregat + Kompressor,
## Mischer, Schubkarre.
static func _machines(root: Node3D) -> void:
	var dig := Node3D.new()
	dig.name = "Excavator"
	dig.position = PlaceKit.on_ground(root, 12.0, 9.5)
	dig.rotation_degrees.y = 200.0
	root.add_child(dig)
	VehicleModel.build(dig, "excavator")
	var esz := VehicleModel.size("excavator")
	BuildKit.collider_box(dig, Vector3(esz.x * 0.7, esz.y * 0.6, esz.z * 0.5), Vector3(0, esz.y * 0.3, 0))
	# Zementsilo auf vier Beinen
	var sp := PlaceKit.on_ground(root, -10.0, 15.0)
	var silo := Node3D.new()
	silo.name = "Silo"
	silo.position = sp
	root.add_child(silo)
	var white := PlaceDetail.col(Color(0.88, 0.88, 0.85), 0.5, 0.2)
	SnowCover.register(white)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			BuildKit.box(silo, Vector3(0.18, 4.0, 0.18), Vector3(sx * 1.1, 2.0, sz * 1.1), PlaceKit.mat("metal"), true)
	BuildKit.cylinder(silo, 1.6, 7.0, Vector3(0, 7.5, 0), white, true, Vector3.ZERO, -1.0, 20)
	BuildKit.cylinder(silo, 0.25, 1.8, Vector3(0, 3.1, 0), white, false, Vector3.ZERO, 1.6, 20)
	BuildKit.cylinder(silo, 0.35, 0.3, Vector3(0, 11.1, 0), white, false, Vector3.ZERO, 0.2, 12)
	for k in 30:
		BuildKit.box(silo, Vector3(0.45, 0.03, 0.03), Vector3(0, 1.0 + k * 0.34, 1.7), PlaceKit.mat("metal"), false)
	for sx: float in [-0.25, 0.25]:
		BuildKit.box(silo, Vector3(0.03, 10.3, 0.03), Vector3(sx, 6.0, 1.7), PlaceKit.mat("metal"), false)
	for k in 5:
		for sx: float in [-0.25, 0.25]:
			BuildKit.box(silo, Vector3(0.03, 0.03, 0.12), Vector3(sx, 4.4 + k * 1.5, 1.64), PlaceKit.mat("metal"), false)   # Halter der Leiter
	PlacesDay.label(silo, "ReZort\nSPRITZBETON", Vector3(0, 8.5, 1.62), 80, Color(0.12, 0.2, 0.32))
	# Haufwerk (Ausbruch aus dem Tunnel)
	var hp := Vector2(-4.0, -15.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 441
	BuildKit.sphere(root, 4.0, PlaceKit.on_ground(root, hp.x, hp.y, -1.6), PlaceDetail.col(Color(0.45, 0.43, 0.4), 1.0), Vector3(1.4, 0.65, 1.0), 14)
	# fester Körper in Hügelform (20.12.: man lief durch den Haufen): Kuppe als gewölbte Hülle, man kann hinaufsteigen
	var heap_body := StaticBody3D.new()
	heap_body.name = "HeapBody"
	heap_body.position = PlaceKit.on_ground(root, hp.x, hp.y, 0.0)
	root.add_child(heap_body)
	var hull := PackedVector3Array()
	for ring: float in [0.0, 0.35, 0.6, 0.8, 0.93, 1.0]:
		var hy := -1.6 + 2.6 * sqrt(1.0 - ring * ring)
		if hy < -0.3:
			continue
		for k in 12:
			var ha := TAU * k / 12.0
			hull.append(Vector3(cos(ha) * 5.6 * ring, hy, sin(ha) * 4.0 * ring))
	var heap_shape := ConvexPolygonShape3D.new()
	heap_shape.points = hull
	var heap_cs := CollisionShape3D.new()
	heap_cs.shape = heap_shape
	heap_body.add_child(heap_cs)
	for k in 30:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.0, 5.0)
		var q := hp + Vector2(cos(a) * d * 1.3, sin(a) * d)
		# Höhe der Haufen-Oberfläche an dieser Stelle (Christian 20.12.: die Brocken schwebten bis 1,5 m über dem Haufen –
		# die alte Formel rechnete mit einem viel höheren Kegel, als der flache Hügel ist)
		var rel := Vector2((q.x - hp.x) / 5.6, (q.y - hp.y) / 4.0)
		var top := -1.6 + 2.6 * sqrt(maxf(1.0 - rel.length_squared(), 0.0))
		var rr := rng.randf_range(0.15, 0.45)
		BuildKit.sphere(root, rr, PlaceKit.on_ground(root, q.x, q.y, maxf(top, 0.0) + rr * 0.25), PlaceKit.mat("rock"), Vector3(1.2, 0.8, 1.0), 6)
	# gestapelte Ausbaubögen auf Kanthölzern
	var ap := PlaceKit.on_ground(root, -10.0, -4.0)
	var steel := PlaceDetail.col(Color(0.35, 0.3, 0.26), 0.6, 0.6)
	for k in 2:
		BuildKit.box(root, Vector3(0.15, 0.15, 6.5), ap + Vector3(-1.2 + k * 2.4, 0.08, 0), PlaceKit.mat("wood_old"), false)
	for k in 6:
		var arc := PackedVector3Array()
		for i in 10:
			var a := PI * i / 9.0
			arc.append(ap + Vector3(cos(a) * 2.6, 0.22 + k * 0.13, sin(a) * 2.6 - 1.3) - Vector3(0, 0, 0))
		var n := Node3D.new()
		root.add_child(n)
		HandKit.tube(n, arc, 0.06, steel, 4)
		n.position = Vector3.ZERO
	BuildKit.collider_box(root, Vector3(5.4, 0.9, 3.0), ap + Vector3(0, 0.45, 0))
	# Bewehrungsstahl
	for k in 14:
		BuildKit.cylinder(root, 0.014, 6.0, PlaceKit.on_ground(root, -2.0, 4.0 + k * 0.05, 0.05 + (k % 3) * 0.028), PlaceKit.mat("rust"), false, Vector3(0, 0, 90), -1.0, 5)
	# Aggregat + Kompressor
	var gp := PlaceKit.on_ground(root, -13.0, 3.0)
	BuildKit.box(root, Vector3(2.6, 1.4, 1.2), gp + Vector3(0, 0.7, 0), PlaceDetail.col(Color(0.25, 0.32, 0.25), 0.6, 0.3), true)
	PlacesDay.label(root, "ReZort · 150 kVA", gp + Vector3(0, 1.1, 0.61), 30, Color(0.95, 0.95, 0.9))
	var kp := PlaceKit.on_ground(root, -13.0, -0.5)
	BuildKit.box(root, Vector3(2.0, 1.1, 1.2), kp + Vector3(0, 0.75, 0), PlaceDetail.col(Color(0.92, 0.72, 0.1), 0.5, 0.3), true)
	for sz: float in [-0.5, 0.5]:
		BuildKit.cylinder(root, 0.3, 0.2, kp + Vector3(0.6, 0.3, sz * 1.25), PlaceKit.mat("dark"), false, Vector3(90, 0, 0), -1.0, 12)
	BuildKit.box(root, Vector3(1.0, 0.06, 0.06), kp + Vector3(-1.4, 0.45, 0), PlaceKit.mat("metal"), false)
	HandKit.tube(root, PackedVector3Array([kp + Vector3(1.0, 0.8, 0), kp + Vector3(4.0, 0.05, 1.0), kp + Vector3(12.0, 0.05, 0.5), Vector3(PORTAL_X - 0.5, _g(root, 0, 0) + 0.3, -2.4)]), 0.035, PlaceKit.mat("dark"), 5)
	PlaceDetail.cable(root, gp + Vector3(1.3, 0.8, 0), PlaceKit.on_ground(root, -6.0, 8.0, 0.8), 0.1, 0.02)


## Schichttisch unter einer Plane: Brotzeitdosen, Thermoskanne, Kartenspiel, ein halbes Wurstbrot; Helme am Boden,
## Stiefelspuren in den Matsch Richtung Tunnel, keine zurück.
static func _traces(root: Node3D, office: Node3D) -> void:
	var _u := office
	var tp := PlaceKit.on_ground(root, 8.0, -9.0)
	var t := Node3D.new()
	t.name = "ShiftTable"
	t.position = tp
	t.rotation_degrees.y = 15.0
	root.add_child(t)
	PlaceDetail.table(t, Vector3.ZERO, Vector3(2.0, 0.76, 0.7), "wood_old")
	for s: float in [-1.0, 1.0]:
		BuildKit.box(t, Vector3(2.0, 0.05, 0.28), Vector3(0, 0.45, s * 0.6), PlaceKit.mat("wood_old"), true)
	for sx: float in [-1.1, 1.1]:
		for sz: float in [-0.7, 0.7]:
			BuildKit.box(t, Vector3(0.06, 2.3, 0.06), Vector3(sx, 1.15, sz), PlaceKit.mat("metal"), false)
	var tarp := PlaceDetail.col(Color(0.2, 0.35, 0.55), 0.8)
	SnowCover.register(tarp)
	BuildKit.box(t, Vector3(2.6, 0.03, 1.8), Vector3(0, 2.32, 0), tarp, false, Vector3(6, 0, 0))
	for k in 3:
		BuildKit.box(t, Vector3(0.22, 0.08, 0.16), Vector3(-0.7 + k * 0.6, 0.8, -0.1 + (k % 2) * 0.15), PlaceDetail.col([Color(0.2, 0.45, 0.7), Color(0.8, 0.2, 0.15), Color(0.25, 0.55, 0.3)][k], 0.5), false, Vector3(0, k * 20.0, 0))
	BuildKit.cylinder(t, 0.04, 0.3, Vector3(0.5, 0.92, 0.15), PlaceDetail.col(Color(0.3, 0.32, 0.35), 0.3, 0.6), false, Vector3.ZERO, -1.0, 10)
	BuildKit.box(t, Vector3(0.12, 0.03, 0.09), Vector3(-0.3, 0.79, 0.2), PlaceDetail.col(Color(0.8, 0.6, 0.4), 0.9), false, Vector3(0, 30, 0))
	for k in 5:
		BuildKit.box(t, Vector3(0.06, 0.003, 0.09), Vector3(0.1 + k * 0.08, 0.765, -0.2 + (k % 2) * 0.05), PlaceDetail.col(Color(0.95, 0.95, 0.92), 0.8), false, Vector3(0, k * 25.0, 0))
	for k in 2:
		BuildKit.sphere(root, 0.15, PlaceKit.on_ground(root, 11.0 + k * 1.6, -1.6 + k * 2.4, 0.1), PlaceDetail.col(Color(0.95, 0.8, 0.1) if k == 0 else Color(0.95, 0.95, 0.92), 0.5), Vector3(1.0, 0.7, 1.15), 10)
	# Stiefelspuren in den Matsch, alle Richtung Portal
	var print_mat := PlaceDetail.col(Color(0.08, 0.07, 0.06, 0.8), 0.9)
	print_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for row in 3:
		for k in 10:
			var x := 8.0 + k * 1.3
			var z := -2.5 + row * 2.0 + (0.18 if k % 2 == 0 else -0.18)
			BuildKit.box(root, Vector3(0.28, 0.004, 0.11), Vector3(x, _g(root, x, z) + 0.08, z), print_mat, false, Vector3(0, 0, 0))
	PlaceDetail.litter(root, Vector3(0, 0, 0), 18.0, 4647, 80, ["stone", "leaf", "twig", "paper"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z) + 0.05)
