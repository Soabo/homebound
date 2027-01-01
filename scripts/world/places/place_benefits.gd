class_name PlaceBenefits
extends RefCounted
## „Jeder Ort bringt etwas, das bleibt“, zweiter Teil (Christian 23.12.2026): Was an Imkerei, Rasthaus, Granitbruch, Ferienlager, Kapelle
## und Gewächshäusern vor und nach dem Herrichten zu sehen ist. Ablauf und Werte: PlaceWork, data/world/place_works.json.
## (Klause: KlauseWheel, Wetterwarte: WetterwarteRachel, Karren: ShepherdWagon, Brunnen: WellSpring, Hochsitz: RangerTower.)

const HIVE_COLOR := Color(0.62, 0.72, 0.5)     ## derselbe lindgrüne Kasten wie in der Imkerei


## Knoten samt Körpern ein- und ausblenden
static func set_active(n: Node3D, on: bool) -> void:
	n.visible = on
	for cs in n.find_children("*", "CollisionShape3D", true, false):
		(cs as CollisionShape3D).set_deferred("disabled", not on)


static func _box_node(parent: Node3D, n: String) -> Node3D:
	var g := Node3D.new()
	g.name = n
	parent.add_child(g)
	return g


# --- Imkerei Brandl: der eine Kasten, in dem es noch summt -----------------------------------------------------

static func last_hive(root: Node3D, hive: Node3D) -> void:
	var work := PlaceWork.add(root, "LastHive", "volk", hive.position, Vector3(0.75, 1.35, 0.8))
	var wood := PlaceKit.mat("paper")
	BuildKit.box(hive, Vector3(0.12, 0.004, 0.09), Vector3(-0.14, 1.392, 0.14), wood, false, Vector3(0, 14, 0)).name = "BrandlNote"
	var rag := _box_node(hive, "Rag")
	BuildKit.box(rag, Vector3(0.36, 0.07, 0.04), Vector3(0, 0.5, 0.25), PlaceDetail.col(Color(0.62, 0.58, 0.5), 1.0), false, Vector3(6, 0, 1.5))
	var snd := Node3D.new()
	snd.name = "HiveSound"
	snd.position = hive.position
	root.add_child(snd)
	var hum := SoundBank.attach_loop(snd, "bee_hum", -12.0, 6.0, 0.8)
	if hum:
		hum.unit_size = 1.1
	var apply := func() -> void:
		set_active(hive, not work.is_done())
		rag.visible = work.step >= 1
		if hum:
			hum.stream_paused = work.is_done()
	work.changed.connect(apply)
	apply.call()


# --- Rasthaus Waldblick: Notstrom -------------------------------------------------------------------------------

## Aggregat hinter dem Haus; läuft es, gibt es drinnen Licht, einen Heizlüfter in der Gaststube und die Werkbank im Laden.
static func rasthaus_power(h: Node3D) -> void:
	var top: float = RasthausWaldblick.H
	var gen := _box_node(h, "Genset")
	gen.position = Vector3(1.6, -0.15, -6.15)
	BuildKit.box(gen, Vector3(1.9, 0.12, 1.1), Vector3(0, 0.02, 0), PlaceKit.mat("concrete"), true)
	var model := _box_node(gen, "Engine")
	Cabin.generator_model(model, 0.08)
	model.position = Vector3(-4.7, 0, 3.83)   # das Modell ist um diese Stelle herum gebaut
	BuildKit.collider_box(gen, Vector3(1.4, 0.9, 0.8), Vector3(0, 0.5, 0))
	PlaceDetail.cable(gen, Vector3(-0.6, 0.6, 0.35), Vector3(-0.9, 1.3, 1.02), 0.1, 0.014)
	BuildKit.box(gen, Vector3(0.3, 0.42, 0.14), Vector3(-0.9, 1.5, 1.0), PlaceDetail.col(Color(0.5, 0.52, 0.5), 0.5, 0.5), false)
	var led := BuildKit.emissive_mat(Color(0.25, 1.0, 0.35), 0.0)
	BuildKit.sphere(gen, 0.02, Vector3(-0.82, 1.6, 0.92), led, Vector3.ONE, 6).name = "PowerLed"
	var hum := SoundBank.attach_loop(gen, "generator", -7.0, 38.0, 0.5)
	var smoke := ParticlesKit.smoke()
	smoke.name = "Exhaust"
	smoke.amount = 10
	smoke.lifetime = 3.0
	smoke.emission_sphere_radius = 0.03
	smoke.scale_amount_min = 0.15
	smoke.scale_amount_max = 0.3
	smoke.position = Vector3(0.75, 0.7, -0.3)
	gen.add_child(smoke)
	# Licht: Röhren im Laden, Birnen über den Tischen, Theke
	var lit := _box_node(h, "PowerLights")
	var tube := BuildKit.emissive_mat(Color(0.92, 0.96, 1.0), 2.4)
	for k: int in [0, 2]:
		BuildKit.box(lit, Vector3(1.2, 0.02, 0.1), Vector3(1.5 + k * 2.6, top - 0.112, -0.6), tube, false)
	var bulb := BuildKit.emissive_mat(Color(1.0, 0.8, 0.5), 3.2)
	for tp: Vector2 in [Vector2(-7.4, -0.8), Vector2(-7.4, 2.2), Vector2(-4.2, 3.6), Vector2(-4.2, 0.6)]:
		BuildKit.sphere(lit, 0.045, Vector3(tp.x, top - 0.98, tp.y), bulb, Vector3.ONE, 8)
	for l: Array in [[Vector3(4.1, top - 0.5, 0.0), Color(0.88, 0.94, 1.0), 1.5, 8.5], [Vector3(-5.6, top - 0.9, 1.4), Color(1.0, 0.78, 0.5), 1.7, 7.5]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = l[3]
		o.shadow_enabled = true
		o.distance_fade_enabled = true
		o.distance_fade_begin = 70.0
		o.distance_fade_length = 15.0
		lit.add_child(o)
	# Heizlüfter an der Innenwand der Gaststube
	var fan := _box_node(h, "Heater")
	fan.position = Vector3(-1.35, 0.04, -0.3)
	BuildKit.box(fan, Vector3(0.16, 0.42, 0.62), Vector3(0, 0.26, 0), PlaceDetail.col(Color(0.82, 0.8, 0.74), 0.5), true)
	var coil := BuildKit.emissive_mat(Color(1.0, 0.36, 0.1), 0.0)
	for k in 5:
		BuildKit.box(fan, Vector3(0.01, 0.012, 0.5), Vector3(-0.085, 0.14 + k * 0.06, 0), coil, false)
	for k in 9:
		BuildKit.box(fan, Vector3(0.008, 0.34, 0.008), Vector3(-0.095, 0.26, -0.24 + k * 0.06), PlaceKit.mat("dark"), false)
	var heat := PlaceHeat.new()
	heat.name = "RoomHeat"
	heat.work_id = "raststation"
	h.add_child(heat)
	Shelter.add(h, AABB(Vector3(-8.85, -0.2, -4.9), Vector3(17.7, 3.4, 9.8)), "raststation")
	# Werkbank im Laden neben der Tür: Tisch mit Schraubstock, Werkzeug, Lampe
	var bench := _box_node(h, "BenchTable")
	bench.position = Vector3(3.3, 0.04, 4.4)
	PlaceDetail.table(bench, Vector3.ZERO, Vector3(1.9, 0.86, 0.62), "wood_old")
	BuildKit.box(bench, Vector3(0.16, 0.14, 0.2), Vector3(0.7, 0.94, -0.12), PlaceDetail.col(Color(0.16, 0.26, 0.34), 0.5, 0.6), false)
	BuildKit.box(bench, Vector3(0.18, 0.06, 0.05), Vector3(0.7, 1.03, -0.24), PlaceKit.mat("metal"), false)
	BuildKit.box(bench, Vector3(0.4, 0.2, 0.22), Vector3(-0.62, 0.97, 0.08), PlaceDetail.col(Color(0.62, 0.1, 0.08), 0.5, 0.4), false)
	BuildKit.cylinder(bench, 0.012, 0.3, Vector3(0.05, 0.88, -0.08), PlaceKit.mat("wood"), false, Vector3(90, 28, 0), -1.0, 6)
	BuildKit.box(bench, Vector3(0.05, 0.05, 0.12), Vector3(0.12, 0.89, 0.05), PlaceKit.mat("metal"), false, Vector3(0, 118, 0))
	var wb := Workbench.new()
	wb.name = "Workbench"
	wb.anchor = Vector3(0, 0.9, 0)
	wb.rotation_degrees.y = 90.0
	bench.add_child(wb)
	var work := PlaceWork.add(h, "Notstrom", "raststation", gen.position + Vector3(0, 0.1, 0), Vector3(1.5, 1.0, 0.95))
	var apply := func() -> void:
		var on := work.is_done() and work.fault == ""
		lit.visible = on
		smoke.emitting = on
		led.emission_energy_multiplier = 3.0 if on else 0.0
		coil.emission_energy_multiplier = 2.6 if on else 0.0
		if hum:
			hum.stream_paused = not on
	work.changed.connect(apply)
	apply.call()


# --- Granitbruch: Seilwinde ------------------------------------------------------------------------------------

static func quarry_winch(root: Node3D, at: Vector2, yaw: float) -> void:
	var w := _box_node(root, "Winch")
	w.position = PlaceKit.on_ground(root, at.x, at.y)
	w.rotation_degrees.y = yaw
	var wood := PlaceKit.mat("wood_old")
	var rust := PlaceKit.mat("rust")
	var stone := PlaceKit.mat("stone")
	# Schacht mit Steinkranz, dunkel
	BuildKit.cylinder(w, 0.85, 0.03, Vector3(0, 0.06, -1.5), PlaceDetail.col(Color(0.015, 0.015, 0.02), 1.0), false, Vector3.ZERO, -1.0, 18)
	for k in 13:
		var a := TAU * k / 13.0
		BuildKit.box(w, Vector3(0.46, 0.42, 0.3), Vector3(cos(a) * 1.02, 0.12, -1.5 + sin(a) * 1.02), stone, false, Vector3((k % 3) * 4.0 - 4.0, -rad_to_deg(a) + 90.0, (k % 2) * 4.0))
	BuildKit.collider_box(w, Vector3(2.2, 1.1, 2.2), Vector3(0, 0.45, -1.5))
	# Dreibock mit Umlenkrolle
	var tip := Vector3(0, 3.1, -1.5)
	for f: Vector3 in [Vector3(-1.35, -0.1, -2.6), Vector3(1.35, -0.1, -2.6), Vector3(-1.2, -0.1, -0.35), Vector3(1.2, -0.1, -0.35)]:
		BuildKit.beam_between(w, f, tip + Vector3(f.x * 0.06, 0, 0), 0.13, wood)
	BuildKit.cylinder(w, 0.17, 0.07, tip + Vector3(0, -0.22, 0), rust, false, Vector3(0, 0, 90), -1.0, 16)
	# Trommel mit Zahnrad und Motorgehäuse
	var base := Vector3(0, 0, 0.7)
	for sx: float in [-0.55, 0.55]:
		BuildKit.box(w, Vector3(0.1, 0.8, 0.6), base + Vector3(sx, 0.4, 0), rust, false)
	BuildKit.box(w, Vector3(1.7, 0.1, 0.8), base + Vector3(0, 0.03, 0), wood, false)
	BuildKit.box(w, Vector3(0.5, 0.45, 0.55), base + Vector3(0.95, 0.3, 0), PlaceDetail.col(Color(0.24, 0.34, 0.26), 0.6, 0.4), false)
	BuildKit.collider_box(w, Vector3(2.0, 0.9, 0.8), base + Vector3(0.25, 0.45, 0))
	var drum := WorkSpinner.new()
	drum.name = "Drum"
	drum.work_id = "steinbruch"
	drum.speed = 0.35
	drum.position = base + Vector3(0, 0.62, 0)
	w.add_child(drum)
	BuildKit.cylinder(drum, 0.17, 1.0, Vector3.ZERO, rust, false, Vector3(0, 0, 90), -1.0, 14)
	BuildKit.cylinder(drum, 0.3, 0.05, Vector3(-0.44, 0, 0), rust, false, Vector3(0, 0, 90), -1.0, 18)
	for k in 14:
		var a := TAU * k / 14.0
		BuildKit.box(drum, Vector3(0.05, 0.06, 0.05), Vector3(-0.44, cos(a) * 0.32, sin(a) * 0.32), rust, false, Vector3(rad_to_deg(a), 0, 0))
	for k in 12:
		BuildKit.cylinder(drum, 0.185, 0.03, Vector3(-0.3 + k * 0.05, 0, 0), PlaceDetail.col(Color(0.2, 0.19, 0.18), 0.6, 0.6), false, Vector3(0, 0, 90), -1.0, 12)
	var steel := Color(0.16, 0.15, 0.14)
	var slack := _box_node(w, "RopeSlack")
	HandKit.tube(slack, PackedVector3Array([Vector3(0.1, 0.5, 0.5), Vector3(0.5, 0.06, 0.1), Vector3(0.9, 0.05, -0.2), Vector3(0.5, 0.05, -0.25), Vector3(0.2, 0.3, -0.45)]), 0.012, PlaceDetail.col(steel, 0.6, 0.6), 5)
	var rope := _box_node(w, "Rope")
	PlaceDetail.cable(rope, base + Vector3(0, 0.78, -0.05), tip + Vector3(0, -0.06, 0.08), 0.0, 0.012, steel)
	PlaceDetail.cable(rope, tip + Vector3(0, -0.2, -0.12), Vector3(0, 0.05, -1.62), 0.0, 0.012, steel)
	var cart := StoneCart.new()
	cart.name = "StoneCart"
	cart.position = Vector3(-2.3, PlaceKit.ground(root, (w.transform * Vector3(-2.3, 0, 0.3)).x, (w.transform * Vector3(-2.3, 0, 0.3)).z) - w.position.y, 0.3)
	w.add_child(cart)
	var work := PlaceWork.add(w, "WinchWork", "steinbruch", base + Vector3(0.1, 0, 0), Vector3(1.9, 1.1, 0.95))
	var apply := func() -> void:
		slack.visible = work.step == 0 or work.fault != ""
		rope.visible = not slack.visible
	work.changed.connect(apply)
	apply.call()


# --- Ferienlager: Küche und Vorratslager ------------------------------------------------------------------------

static func camp_kitchen(c: Node3D) -> void:
	var iron := PlaceDetail.col(Color(0.1, 0.1, 0.1), 0.5, 0.5)
	var dirt := _box_node(c, "KitchenDirt")
	PlaceDetail.litter(dirt, Vector3(2.8, 0.07, -2.1), 2.0, 555, 46, ["leaf", "paper", "leaf", "twig"])
	PlaceDetail.cobweb(dirt, Vector3(0.4, 1.7, -3.4), Vector3(1, 0, 0), Vector3(0, 0, 1), 0.4)
	PlaceDetail.cobweb(dirt, Vector3(5.3, 1.7, -3.4), Vector3(-1, 0, 0), Vector3(0, 0, 1), 0.35)
	for k in 5:
		BuildKit.cylinder(dirt, 0.04, 0.11, Vector3(1.3 + k * 0.63, 0.1, -2.35 + (k % 2) * 0.35), PlaceDetail.col(Color(0.5, 0.4, 0.3), 0.6, 0.5), false, Vector3(90, k * 47.0, 0), -1.0, 9)
	# Herd: Feuertür, Rohr abgerutscht oder gerade
	BuildKit.box(c, Vector3(0.36, 0.3, 0.02), Vector3(4.9, 0.47, -2.735), iron, false)
	var off := _box_node(c, "StovePipeOff")
	BuildKit.cylinder(off, 0.06, 1.3, Vector3(5.35, 0.72, -2.95), PlaceKit.mat("rust"), false, Vector3(4, 0, -12), -1.0, 12)
	var on := _box_node(c, "StovePipeOn")
	BuildKit.cylinder(on, 0.06, 2.0, Vector3(5.2, 1.93, -3.25), iron, false, Vector3.ZERO, -1.0, 12)
	BuildKit.cylinder(on, 0.075, 0.04, Vector3(5.2, 1.4, -3.25), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 12)
	var stove := CookStove.new()
	stove.name = "CampStove"
	stove.remote = true
	stove.anchor = Vector3(4.9, 0.94, -3.05)
	stove.door_center = Vector3(4.9, 0.47, -2.72)
	c.add_child(stove)
	var chest := StorageChest.new()
	chest.name = "CampChest"
	chest.position = Vector3(5.1, 0.06, 2.75)
	chest.rotation_degrees.y = 180.0
	c.add_child(chest)
	# ein siebter Teller, leer gegessen (steht nur da, wenn etwas aus der Truhe fehlt)
	var plate := _box_node(c, "SeventhPlate")
	VehicleModel.prop(plate, "plate", Vector3(3.5, 0.778, 0.4), 0.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 9:
		BuildKit.sphere(plate, 0.004, Vector3(3.5 + rng.randf_range(-0.08, 0.08), 0.795, 0.4 + rng.randf_range(-0.08, 0.08)), PlaceDetail.col(Color(0.5, 0.33, 0.16), 1.0), Vector3.ONE, 4)
	BuildKit.box(plate, Vector3(0.02, 0.005, 0.18), Vector3(3.44, 0.797, 0.42), PlaceKit.mat("metal"), false, Vector3(0, 40, 3))
	Shelter.add(c, AABB(Vector3(-6.0, -0.2, -3.5), Vector3(12.0, 3.2, 7.0)), "ferienlager")
	var work := PlaceWork.add(c, "KitchenWork", "ferienlager", Vector3(4.9, 0.0, -2.95), Vector3(1.1, 1.25, 0.95))
	var apply := func() -> void:
		dirt.visible = work.step == 0
		off.visible = not work.is_done()
		on.visible = work.is_done()
		set_active(stove, work.is_done())
		set_active(chest, work.is_done())
	work.changed.connect(apply)
	apply.call()
	plate.visible = false
	var on_day := func(_d: int) -> void: camp_theft(c, randf())
	TimeManager.day_changed.connect(on_day)
	c.tree_exiting.connect(func() -> void:
		if TimeManager.day_changed.is_connected(on_day):
			TimeManager.day_changed.disconnect(on_day))


## An manchen Tagen fehlt ein Essen aus der Truhe, und auf dem Tisch steht ein Teller mehr. Nur, wenn der Spieler nicht da ist.
static func camp_theft(c: Node3D, chance: float) -> bool:
	if not c.is_inside_tree() or not PlaceWork.built("ferienlager"):
		return false
	var pl := c.get_tree().get_first_node_in_group("player") as Node3D
	if pl and pl.global_position.distance_to(c.global_position) < 45.0:
		return false
	var plate := c.get_node("SeventhPlate") as Node3D
	plate.visible = false
	if chance >= float(PlaceWork.data("ferienlager").get("theft_chance", 0.13)):
		return false
	var chest := c.get_node("CampChest") as StorageChest
	for id: String in chest.items:
		if DataDB.item(id).get("category", "") == "Nahrung" and int(chest.items[id]) > 0:
			chest.items[id] = int(chest.items[id]) - 1
			if int(chest.items[id]) <= 0:
				chest.items.erase(id)
			plate.visible = true
			return true
	return false


# --- Waldkapelle ------------------------------------------------------------------------------------------------

## h = Kapelle (Boden y, Decke ceil_y, Innenmaße ix/iz, First ridge). Loch im Dach mit Schneewehe, Altarkerzen.
static func chapel(h: Node3D, y: float, ceil_y: float, iz: float, ridge: float, pitch: float) -> void:
	var wood := PlaceKit.mat("wood_old")
	var hole := _box_node(h, "RoofHole")
	var hx := 1.05
	var hz := -0.05
	BuildKit.box(hole, Vector3(0.72, 0.012, 0.62), Vector3(hx, ceil_y - 0.027, hz), PlaceDetail.col(Color(0.02, 0.022, 0.028), 1.0), false, Vector3(0, 7, 0))
	for s: Array in [[-0.3, 0.12, 38.0, 0.5], [0.05, -0.2, -24.0, 0.62], [0.3, 0.2, 16.0, 0.44], [-0.1, 0.27, -46.0, 0.36]]:
		BuildKit.box(hole, Vector3(0.11, s[3], 0.02), Vector3(hx + s[0], ceil_y - 0.03 - float(s[3]) * 0.4, hz + s[1]), PlaceKit.mat("wood_h"), false, Vector3(s[2], 20.0 * s[0], 12))
	var snow := PlaceDetail.col(Color(0.86, 0.89, 0.93), 0.9)
	for s: Array in [[Vector3(1.02, y + 0.02, 0.05), 0.42, Vector3(1.2, 0.32, 0.9)], [Vector3(0.72, y + 0.0, 0.22), 0.3, Vector3(1.1, 0.25, 1.0)], [Vector3(1.1, y + 0.47, -0.4), 0.24, Vector3(1.5, 0.22, 0.6)], [Vector3(1.0, y + 0.47, 0.55), 0.2, Vector3(1.6, 0.25, 0.7)]]:
		BuildKit.sphere(hole, s[1], s[0], snow, s[2], 12)
	# außen: Schindeln weg, dunkle Schalung
	var ox := 1.25
	var oy := ridge - ox * tan(deg_to_rad(pitch)) + 0.25
	BuildKit.box(hole, Vector3(0.8, 0.02, 0.7), Vector3(ox, oy, hz), PlaceDetail.col(Color(0.03, 0.03, 0.035), 1.0), false, Vector3(0, 4, -pitch))
	var patch := _box_node(h, "RoofPatch")
	for k in 5:
		BuildKit.box(patch, Vector3(0.95, 0.03, 0.2), Vector3(ox, oy + 0.02 + (k % 2) * 0.01, hz - 0.36 + k * 0.18), wood, false, Vector3(0, (k % 3 - 1) * 2.0, -pitch))
		BuildKit.box(patch, Vector3(0.9, 0.022, 0.15), Vector3(hx, ceil_y - 0.034, hz - 0.3 + k * 0.15), wood, false, Vector3(0, (k % 3 - 1) * 1.5, 0))
	# Altarkerzen: Stummel oder neu und brennend
	var ay := y + 0.15
	var stubs := _box_node(h, "CandleStubs")
	var fresh := _box_node(h, "CandlesLit")
	var dead := _box_node(h, "CandlesOut")
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(sx * 0.5, ay + 1.21, -iz + 0.42)
		PlaceDetail.candle(stubs, at, 0.035, false, false, 0.022)
		PlaceDetail.candle(fresh, at, 0.26, true, false, 0.02)
		PlaceDetail.candle(dead, at, 0.21, false, false, 0.02)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.74, 0.42)
	glow.light_energy = 0.9
	glow.omni_range = 4.5
	glow.shadow_enabled = false
	glow.light_volumetric_fog_energy = 0.0
	glow.position = Vector3(0, ay + 1.6, -iz + 0.75)
	fresh.add_child(glow)
	Shelter.add(h, AABB(Vector3(-1.9, y - 0.2, -3.2), Vector3(3.8, 3.4, 6.4)), "kapelle")
	var work := PlaceWork.add(h, "ChapelWork", "kapelle", Vector3(0, y + 1.29, -iz + 0.34), Vector3(1.7, 1.15, 0.6))   # über der Altarplatte: Kerzen und Streichhölzer bleiben erreichbar
	var apply := func() -> void:
		hole.visible = work.step == 0
		patch.visible = work.step > 0
		stubs.visible = work.step < 2
		fresh.visible = work.is_done() and work.fault == ""
		dead.visible = work.is_done() and work.fault != ""
	work.changed.connect(apply)
	apply.call()


# --- Gewächshaus -------------------------------------------------------------------------------------------------

## house = das östliche Glashaus (9 x 30 m, Mitte im Ursprung): Folie über Dach und Lücken, Giebel mit Durchgang, drei Beete, Heizkessel.
static func greenhouse(house: Node3D) -> void:
	var len := 30.0
	var w := 9.0
	var foil := StandardMaterial3D.new()
	foil.albedo_color = Color(0.86, 0.9, 0.93, 0.34)
	foil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	foil.cull_mode = BaseMaterial3D.CULL_DISABLED
	foil.roughness = 0.2
	var wood := PlaceKit.mat("wood_old")
	var cloth := PlaceKit.mat("canvas")
	var cover := _box_node(house, "Cover")
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(cover, Vector3(w * 0.545, 0.01, len), Vector3(sx * w * 0.25, 3.25, 0), foil, false, Vector3(0, 0, -sx * 18.0))
		BuildKit.box(cover, Vector3(0.01, 2.5, len), Vector3(sx * (w * 0.5 + 0.05), 1.3, 0), foil, false)
		for k in 10:
			if rng.randf() < 0.45:
				var z := -len * 0.5 + 1.5 + k * 3.0
				BuildKit.box(cover, Vector3(0.03, 2.2, 0.16), Vector3(sx * (w * 0.5 + 0.08), 1.25, z), wood, false, Vector3(rng.randf_range(-32, 32), 0, 0))
				if rng.randf() < 0.5:
					BuildKit.box(cover, Vector3(0.02, 1.2, 1.4), Vector3(sx * (w * 0.5 + 0.07), 1.0 + rng.randf() * 0.6, z), cloth, false, Vector3(rng.randf_range(-5, 5), 0, 0))
	# Giebel: vorn und hinten Folie mit Durchgang (1,2 m)
	for sz: float in [-1.0, 1.0]:
		var z := sz * len * 0.5
		for sx: float in [-1.0, 1.0]:
			BuildKit.box(cover, Vector3(w * 0.5 - 0.6, 2.6, 0.01), Vector3(sx * (w * 0.25 + 0.3), 1.3, z), foil, false)
			BuildKit.box(cover, Vector3(0.09, 2.3, 0.09), Vector3(sx * 0.62, 1.15, z), wood, false)
			BuildKit.collider_box(cover, Vector3(w * 0.5 - 0.6, 2.6, 0.08), Vector3(sx * (w * 0.25 + 0.3), 1.3, z))
		BuildKit.box(cover, Vector3(1.33, 0.09, 0.09), Vector3(0, 2.3, z), wood, false)
		BuildKit.box(cover, Vector3(1.2, 0.35, 0.01), Vector3(0, 2.5, z), foil, false)
		BuildKit.gable(cover, w, 1.38, 0.01, Vector3(0, 2.6, z), 0.0, foil)
	# drei Beete in der Mitte
	var beds := _box_node(house, "WinterBeds")
	for i in 3:
		var gb := GardenBed.new()
		gb.name = "GreenBed%d" % i
		gb.indoor = true
		gb.index = Supplies.GREEN_FROM + i
		gb.position = Vector3(0, 0, -5.0 + i * 4.0)
		gb.rotation_degrees.y = 90.0
		beds.add_child(gb)
	# Heizkessel vorn rechts, Rohre zu den alten Heizungsrohren
	var kettle := _box_node(house, "Kettle")
	kettle.position = Vector3(3.3, 0, 14.0)
	var rust := PlaceKit.mat("rust")
	var drum := PlaceDetail.col(Color(0.2, 0.3, 0.27), 0.55, 0.4)
	BuildKit.cylinder(kettle, 0.38, 1.25, Vector3(0, 0.72, 0), drum, true, Vector3.ZERO, -1.0, 18)
	BuildKit.cylinder(kettle, 0.4, 0.04, Vector3(0, 1.36, 0), rust, false, Vector3.ZERO, -1.0, 18)
	BuildKit.cylinder(kettle, 0.07, 1.9, Vector3(0, 2.3, 0), rust, false, Vector3.ZERO, -1.0, 10)
	HandKit.tube(kettle, PackedVector3Array([Vector3(0.3, 0.4, 0), Vector3(0.75, 0.4, 0), Vector3(1.0, 0.2, 0), Vector3(1.0, 0.2, 1.0)]), 0.045, rust, 7)
	BuildKit.box(kettle, Vector3(0.24, 0.2, 0.03), Vector3(0, 0.45, -0.38), PlaceKit.mat("dark"), false)
	var ember := BuildKit.emissive_mat(Color(1.0, 0.45, 0.12), 0.0)
	BuildKit.box(kettle, Vector3(0.16, 0.05, 0.02), Vector3(0, 0.45, -0.392), ember, false).name = "KettleEmber"
	var heat := PlaceHeat.new()
	heat.name = "RoomHeat"
	heat.work_id = "gewaechshaus"
	heat.strength = 0.4
	house.add_child(heat)
	Shelter.add(house, AABB(Vector3(-4.5, -0.6, -15.0), Vector3(9.0, 4.4, 30.0)), "gewaechshaus")
	var work := PlaceWork.add(house, "GreenWork", "gewaechshaus", kettle.position, Vector3(1.0, 1.5, 1.0))
	var apply := func() -> void:
		set_active(cover, work.step > 0)
		set_active(beds, work.is_done())
		ember.emission_energy_multiplier = 2.6 if work.is_done() and work.fault == "" else 0.0
	work.changed.connect(apply)
	apply.call()
