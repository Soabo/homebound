class_name RestSpot
extends Node3D
## Rastplatz an einem langen Weg (map.json rest_spots, Story-Bibel »Rastplätze mit Feuerstelle«):
## Steinring mit Feuerstelle (1 Holz/Torf anzünden), Wanderbank, ein kleiner Holzstapel, Schild.
## Wer sein Zelt hier aufbaut (ThreatConfig camp_rest_radius), hat eine ruhigere Nacht (camp_rest_factor),
## und das Feuer wärmt wie ein Lagerfeuer. Auf der Karte als △ eingezeichnet.

var spot_id: String = ""
var title: String = "Rastplatz"
var face := Vector2(0, 1)


static func near(p: Vector3, radius: float, tree: SceneTree) -> bool:
	for r in tree.get_nodes_in_group("rest_spot"):
		var n := r as Node3D
		if Vector2(n.global_position.x - p.x, n.global_position.z - p.z).length() < radius:
			return true
	return false


static func make(id: String) -> RestSpot:
	for r: Dictionary in WorldMap.data().get("rest_spots", []):
		if String(r["id"]) != id:
			continue
		var q := Vector2(float(r["pos"][0]), float(r["pos"][1]))
		var spot := RestSpot.new()
		spot.name = "Rest_" + id
		spot.spot_id = id
		spot.title = String(r.get("name", "Rastplatz"))
		spot.position = Vector3(q.x, Terrain.height_at(q.x, q.y), q.y)
		var f: Array = r.get("face", [0, 1])
		spot.rotation.y = atan2(float(f[0]), float(f[1]))   # +z zeigt zum Weg
		return spot
	return null


## Die Wanderbank am Rastplatz (Weltlage) – daneben stellt sich manchmal der Wechselbalg.
func bench_transform() -> Transform3D:
	return (get_node("Bench") as Node3D).global_transform


## Christian 26.12.2026: „Sieht noch nicht aus wie ein Rastplatz“. Neu: ebene, baumfreie Fläche (WorldMap), festgetretener Boden,
## Feuerstelle mit Steinring in der Mitte, zwei halbierte Stämme und die Parkbank ums Feuer, dahinter ein Brotzeittisch mit Bänken,
## Brennholz unter einem kleinen Schindeldach, Hackstock, Findlinge am Rand und die Tafel vorn am Weg.
func _ready() -> void:
	add_to_group("rest_spot")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spot_id)
	var m := 1.0 if rng.randf() < 0.5 else -1.0   # manche Plätze seitenverkehrt
	var old := PlaceKit.mat("wood_old")
	var logs := PlaceKit.mat("logs")
	# Boden: festgetretene Erde, ums Feuer dunkler
	PlaceDetail.ground_disc(self, Vector2(0, -0.1), 3.0, _soil(), 0.025)
	PlaceDetail.ground_disc(self, Vector2.ZERO, 1.05, BuildKit.color_mat(Color(0.075, 0.065, 0.06), 1.0), 0.035)
	# Feuerstelle in der Mitte
	var fire := RestFire.new()
	fire.name = "RestFire"
	add_child(fire)
	# Parkbank hinter dem Feuer, Blick übers Feuer zum Weg
	var bench := Node3D.new()
	bench.name = "Bench"
	bench.position = Vector3(0, -0.02, -2.15)
	add_child(bench)
	VehicleModel.build(bench, "park_bench")
	BuildKit.collider_box(bench, Vector3(1.6, 0.5, 0.45), Vector3(0, 0.25, 0))
	var seat := Seat.new()
	seat.name = "Seat"
	seat.label = "Bank"
	seat.spot = Vector3(0, 0.04, 0.32)
	seat.facing = Vector3(0, 0, 1)
	seat.eye = 1.12
	seat.area_size = Vector3(1.6, 0.5, 0.45)
	seat.area_offset = Vector3(0, 0.5, 0)
	bench.add_child(seat)
	# zwei halbierte Stämme links und rechts vom Feuer (Sitzfläche oben flach, auf Querhölzern)
	for s: float in [-1.0, 1.0]:
		var half := Node3D.new()
		half.name = "LogSeat_%d" % (0 if s < 0.0 else 1)
		half.position = Vector3(1.85 * s, 0, 0.15)
		half.rotation_degrees.y = 90.0 + 12.0 * s
		add_child(half)
		BuildKit.cylinder(half, 0.2, 1.7, Vector3(0, 0.25, 0), logs, false, Vector3(0, 0, 90), -1.0, 12)
		BuildKit.box(half, Vector3(1.72, 0.035, 0.36), Vector3(0, 0.43, 0), old, false)
		for x: float in [-0.55, 0.55]:
			BuildKit.cylinder(half, 0.09, 0.5, Vector3(x, 0.07, 0), logs, false, Vector3(90, 0, 0), -1.0, 8)
		BuildKit.collider_box(half, Vector3(1.7, 0.45, 0.42), Vector3(0, 0.22, 0))
	_picnic(Vector3(-3.35 * m, 0, -3.0), 24.0 * m)
	_wood_roof(Vector3(3.5 * m, 0, -2.7), -28.0 * m)
	# Holzstapel (einmal mitnehmen)
	PlaceKit.loot(self, "Wood", "wood", 3, Vector3(2.75 * m, 0.0, -1.15), "logs", 1, 60.0 * m)
	# Hackstock mit ein paar Spänen
	var hs := Vector3(3.15 * m, 0, 0.35)
	if FallenTree.available():
		FallenTree.stump(self, hs, rng.randf() * 360.0, 0.2, 0.42)
	BuildKit.collider_box(self, Vector3(0.4, 0.42, 0.4), hs + Vector3(0, 0.21, 0))
	PropMeshes.firewood(self, hs + Vector3(-0.42 * m, 0.06, 0.2), 0.36, 0.06, 0.0, 35.0)
	PropMeshes.firewood(self, hs + Vector3(-0.3 * m, 0.06, -0.35), 0.34, 0.055, 90.0, -50.0)
	# Findlinge am Rand, dazwischen Gras
	for i in 5:
		var a := deg_to_rad(200.0 + 32.0 * i + rng.randf_range(-7.0, 7.0))
		var rr := rng.randf_range(4.6, 5.3)
		var q := Vector3(cos(a) * rr, 0, sin(a) * rr)
		var sz := rng.randf_range(0.5, 0.95)
		q.y = PlaceKit.ground(self, q.x, q.z) + sz * 0.12
		var rock := MeshInstance3D.new()
		rock.mesh = PropMeshes.rock(0.8, i % PropMeshes.rock_variants())
		rock.material_override = PlaceKit.mat("rock")
		rock.scale = Vector3.ONE * sz * 0.55
		rock.position = q
		rock.rotation_degrees = Vector3(rng.randf_range(-8, 8), rng.randf() * 360.0, rng.randf_range(-8, 8))
		add_child(rock)
		BuildKit.collider_box(self, Vector3(sz * 0.8, sz * 0.6, sz * 0.8), q)
	for i in 7:
		var a2 := rng.randf() * TAU
		var w := Vector3(cos(a2) * 4.1, 0, sin(a2) * 4.1)
		w.y = PlaceKit.ground(self, w.x, w.z)
		PlaceDetail.weeds(self, w, hash(spot_id) + i, 6, 0.5)
	_board(Vector3(2.3 * m, 0, 3.3), -14.0 * m)
	_far_limit(self)


static var _soil_mat: Material


## Festgetretener, brauner Boden – eigener Stoff, damit nur er zuschneit.
static func _soil() -> Material:
	if _soil_mat == null:
		var b := PlaceKit.mat("gravel").duplicate() as BaseMaterial3D
		b.albedo_color = Color(0.86, 0.75, 0.62)
		_soil_mat = SnowCover.register(b)
	return _soil_mat


## Brotzeittisch: schwere Bohlen auf Kreuzbeinen, eine Bank an jeder Seite.
func _picnic(at: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.name = "Picnic"
	n.position = PlaceKit.on_ground(self, at.x, at.z)
	n.rotation_degrees.y = yaw
	add_child(n)
	var w := PlaceKit.mat("wood_h")
	var dark := PlaceKit.mat("wood_old")
	for i in 5:
		BuildKit.box(n, Vector3(1.8, 0.05, 0.14), Vector3(0, 0.75, -0.3 + 0.15 * i), w, false)
	for s: float in [-1.0, 1.0]:
		for i in 2:
			BuildKit.box(n, Vector3(1.8, 0.05, 0.13), Vector3(0, 0.45, s * (0.66 + 0.14 * i)), w, false)
		for t: float in [-1.0, 1.0]:   # schräge Beine
			BuildKit.box(n, Vector3(0.07, 0.86, 0.09), Vector3(0.65 * s, 0.36, 0.42 * t), dark, false, Vector3(-32.0 * t, 0, 0))
		BuildKit.box(n, Vector3(0.06, 0.09, 1.72), Vector3(0.65 * s, 0.38, 0), dark, false)
		BuildKit.box(n, Vector3(0.06, 0.08, 0.72), Vector3(0.65 * s, 0.69, 0), dark, false)
	BuildKit.collider_box(n, Vector3(1.8, 0.78, 0.74), Vector3(0, 0.39, 0))
	for s: float in [-1.0, 1.0]:
		BuildKit.collider_box(n, Vector3(1.8, 0.47, 0.28), Vector3(0, 0.235, 0.73 * s))


## Brennholz unter einem kleinen Pultdach (hinten niedriger).
func _wood_roof(at: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.name = "WoodRoof"
	n.position = PlaceKit.on_ground(self, at.x, at.z)
	n.rotation_degrees.y = yaw
	add_child(n)
	var dark := PlaceKit.mat("wood_old")
	for x: float in [-0.85, 0.85]:
		BuildKit.box(n, Vector3(0.09, 1.75, 0.09), Vector3(x, 0.8, 0.42), dark, false)
		BuildKit.box(n, Vector3(0.09, 1.45, 0.09), Vector3(x, 0.65, -0.42), dark, false)
	BuildKit.box(n, Vector3(1.9, 0.08, 0.08), Vector3(0, 1.62, 0.42), dark, false)
	BuildKit.box(n, Vector3(1.9, 0.08, 0.08), Vector3(0, 1.33, -0.42), dark, false)
	var roof := Node3D.new()
	roof.position = Vector3(0, 1.55, 0)
	roof.rotation_degrees.x = -19.0   # vorn hoch, hinten tief
	n.add_child(roof)
	BuildKit.box(roof, Vector3(2.2, 0.04, 1.35), Vector3(0, 0.02, 0), PlaceKit.mat("shingles"), false)
	var st := Node3D.new()
	st.name = "WoodStack"
	st.scale = Vector3.ONE * 0.82
	n.add_child(st)
	VehicleModel.build(st, "woodstack", false)
	BuildKit.collider_box(n, Vector3(1.8, 1.3, 0.9), Vector3(0, 0.65, 0))


## Tafel vorn am Weg: Name, darunter die Bitte ans Feuer. Kleines Dach darüber.
func _board(at: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.name = "Board"
	n.position = PlaceKit.on_ground(self, at.x, at.z)
	n.rotation_degrees.y = yaw
	add_child(n)
	var dark := PlaceKit.mat("wood_old")
	for x: float in [-0.62, 0.62]:
		BuildKit.box(n, Vector3(0.09, 2.0, 0.09), Vector3(x, 0.9, 0), dark, true)
	BuildKit.box(n, Vector3(1.2, 0.72, 0.04), Vector3(0, 1.36, 0), PlaceKit.mat("wood_h"), false)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(n, Vector3(1.55, 0.03, 0.3), Vector3(0, 1.96, 0.12 * s), dark, false, Vector3(28.0 * s, 0, 0))
	PlaceDetail.sign(n, title, Vector3(0, 1.52, 0.03), Vector2(1.08, 0.24), 0.0, Color(0.86, 0.82, 0.7), Color(0.14, 0.2, 0.12), 92)
	PlaceDetail.sign(n, "Feuer nur in der Feuerstelle\nBitte ganz löschen", Vector3(0, 1.18, 0.03), Vector2(0.8, 0.24), 0.0, Color(0.86, 0.82, 0.7), Color(0.14, 0.12, 0.1), 62)


static func _far_limit(n: Node) -> void:
	for c in n.find_children("*", "GeometryInstance3D", true, false):
		if (c as GeometryInstance3D).visibility_range_end <= 0.0:
			(c as GeometryInstance3D).visibility_range_end = 160.0


## Feuerstelle: E anzünden (1 Holz/Torf) bzw. löschen, R nachlegen. Wärmt (heat_source), leuchtet, lockt aber an.
class RestFire extends Interactable:
	var burn_until: float = 0.0
	var _light: OmniLight3D
	var _flame: MeshInstance3D
	var _sparks: CPUParticles3D
	var _t: float = 0.0
	var _cfg: SurvivalConfig

	func _ready() -> void:
		_cfg = SurvivalConfig.get_default()
		add_to_group("heat_source")
		add_to_group("campfire")
		add_to_group("persistent")
		var stone := BuildKit.tex_mat("stone", 0.4)
		for i in 11:   # Steinring aus Feldsteinen, jeder etwas anders
			var a := TAU * i / 11.0
			var r := 0.15 + 0.035 * sin(i * 2.3)
			PropMeshes.pebble(self, r, Vector3(cos(a) * 0.6, r * 0.35, sin(a) * 0.6), Vector3(i * 23.0, i * 67.0, i * 31.0)).material_override = stone
		BuildKit.cylinder(self, 0.46, 0.03, Vector3(0, 0.035, 0), BuildKit.color_mat(Color(0.05, 0.04, 0.03)), false, Vector3.ZERO, -1.0, 12)
		var logs := BuildKit.tex_mat("bark", 0.4)
		for k in 3:
			BuildKit.cylinder(self, 0.05, 0.6, Vector3(0, 0.1, 0), logs, false, Vector3(70, k * 60.0, 0), 0.04, 6)
		_flame = FlameKit.flame(self, 0.76, 0.82, Vector3(0, 0.46, 0), 1.7)
		_sparks = FlameKit.sparks(self, 0.16, 1.5, Vector3(0, 0.3, 0), 18)
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.62, 0.3)
		_light.omni_range = 9.0
		_light.position = Vector3(0, 0.6, 0)
		add_child(_light)
		var area := Area3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.3, 0.8, 1.3)
		cs.shape = sh
		cs.position = Vector3(0, 0.4, 0)
		area.add_child(cs)
		add_child(area)
		GameState.restore(self)

	func hours_left() -> float:
		return maxf(burn_until - TimeManager.get_total_hours(), 0.0)

	func burning() -> bool:
		return hours_left() > 0.0

	func heat_at(pos: Vector3) -> float:
		if not burning():
			return 0.0
		return clampf(1.0 - global_position.distance_to(pos) / _cfg.campfire_radius, 0.0, 1.0)

	func put_out() -> void:
		burn_until = TimeManager.get_total_hours()

	func get_prompt(_p: Node) -> String:
		if burning():
			return "Feuerstelle (brennt noch ca. %d Min.)  [E] Löschen" % int(hours_left() * 60.0)
		return "Feuerstelle am Rastplatz  [E] Anzünden (1 Holz oder Torf)"

	func get_secondary_prompt(_p: Node) -> String:
		return "[R] Holz nachlegen (%d dabei)" % Inventory.count_fuel() if burning() else ""

	func interact(_p: Node) -> void:
		if burning():
			put_out()
			EventBus.notify("Feuer gelöscht.", 2.0)
			return
		if not Inventory.remove_fuel(1):
			EventBus.notify("Ich brauche Holz oder Torf.", 2.0)
			return
		burn_until = TimeManager.get_total_hours() + _cfg.campfire_hours_per_wood
		Tasks.flag("campfire")
		EventBus.notify("Das Feuer brennt. Hier lässt es sich aushalten.", 2.5)

	func secondary_interact(_p: Node) -> void:
		if not burning() or not Inventory.remove_fuel(1):
			return
		burn_until = maxf(burn_until, TimeManager.get_total_hours()) + _cfg.campfire_hours_per_wood
		EventBus.notify("Holz nachgelegt – brennt noch ca. %d Min." % int(hours_left() * 60.0), 2.0)

	func _process(delta: float) -> void:
		_t += delta
		var s := clampf(hours_left() / 0.4, 0.0, 1.0)
		_flame.visible = s > 0.02
		_sparks.emitting = s > 0.25
		_flame.scale = Vector3(1.0, 0.6 + 0.4 * s + sin(_t * 9.0) * 0.08, 1.0) * maxf(s, 0.3)
		_light.visible = s > 0.02
		_light.light_energy = s * (1.6 + sin(_t * 11.0) * 0.25)

	func persist_key() -> String:
		return str(get_path())

	func get_state() -> Dictionary:
		return {"burn_until": burn_until}

	func set_state(st: Dictionary) -> void:
		burn_until = float(st.get("burn_until", 0.0))
