class_name WildForest
extends Node3D
## Der große Wald außerhalb des Tals (das Tal selbst pflanzt `Forest`).
## Wird in Stücken von 64 x 64 m um den Spieler nachgeladen:
##  nah  = volle Bäume mit Kollision, Felsen, Gras, Farn, Büsche, liegende Stämme
##  fern = einfache Bäume ohne Kollision (bis ~420 m, dahinter zeigt das Fernsicht-Gelände Baumkronen)
## Jedes Stück wird aus seiner Position „gewürfelt“ – es sieht also immer gleich aus.

const CHUNK := 64.0
const SPACING := 4.0
const NEAR_RADIUS := 125.0
const FAR_RADIUS := 420.0
const DROP_RADIUS := 470.0
const BUDGET_MS := 3.0
## Hier pflanzt `Forest` (Tal)
const INNER := 110.0

var _chunks: Dictionary = {}       ## Vector2i -> {"lod": 1|2, "node": Node3D, "trees": Array}
var _tree_cache: Dictionary = {}   ## Vector2i -> Array[Dictionary]
var _meshes: Dictionary = {}
var _mats: Dictionary = {}
var _loading: bool = false
var _job: NearJob = null           ## nahes Stück, das gerade gebaut wird


## Wurzeln und Aststummel (Sichtweite ab Feldmitte, darum großzügig)
const ROOT_RANGE := 75.0
const SAPLING_RANGE := 110.0   ## Dickicht


func _ready() -> void:
	name = "WildForest"
	_me = self
	FallenTree.warm()   # Christians Totholz-Modelle vorab laden (kein Ruckler beim ersten Waldstück)
	for v in PropMeshes.rock_variants():
		PropMeshes.rock(0.8, v)
		PropMeshes.rock_collision(Transform3D(Basis.IDENTITY, Vector3((float(v) + 0.5) / 13.7, 0, 0))).free()   # Hülle vorab berechnen
	WildHides.warm()
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.55
	trunk.bottom_radius = 1.0
	trunk.height = 1.0
	trunk.radial_segments = 8
	trunk.rings = 1
	var trunk_lod := CylinderMesh.new()
	trunk_lod.top_radius = 0.5
	trunk_lod.bottom_radius = 1.0
	trunk_lod.height = 1.0
	trunk_lod.radial_segments = 5
	trunk_lod.rings = 1
	var rock := PropMeshes.rock()   # Christians Felsen (09.12.), sonst Kugel
	_meshes = {"trunk": trunk, "trunk_lod": trunk_lod, "cone": Forest._fir_layer_mesh(11), "cone_lod": Forest._fir_layer_mesh(5),
		"crown": Forest._leaf_cluster_mesh(), "cross": Forest._cross_quad_mesh(), "rock": rock,
		"bush0": Forest.bush_mesh(300), "bush1": Forest.bush_mesh(307), "bush2": Forest.bush_mesh(314),
		"mushroom": Forest.mushroom_mesh()}
	var needles := Forest.plant_mat("needles")
	_mats = {"bark": SnowCover.register(TreeKit.bark_mat("bark")), "birch": TreeKit.bark_mat("birch"), "smooth": TreeKit.bark_mat("smooth"),
		"pine": SnowCover.register(TreeKit.bark_mat("pine")), "dead": SnowCover.register(TreeKit.bark_mat("dead")), "needles": needles, "leaves": Forest.plant_mat("crowns"), "copper": Forest.plant_mat("copper"), "sapling": Forest.plant_mat("sapling"),
		"grass": Forest.plant_mat("grass"), "fern": Forest.plant_mat("fern"), "stone": SnowCover.register(_textured("stone", 1.2)),
		"log": SnowCover.register(BuildKit.tex_mat("bark", 1.0)), "moss": SnowCover.register(BuildKit.tex_mat("moss", 0.6)),
		"moss_tri": SnowCover.register(_textured("moss", 0.7)),
		"mushroom": _vertex_mat(), "pile": BuildKit.tex_mat("stone", 0.5)}


func _vertex_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	return m


func _textured(kind: String, repeat_m: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = TextureFactory.get_texture(kind)
	m.texture_filter = Look.tex_filter()
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	var s := 1.0 / repeat_m
	m.uv1_scale = Vector3(s, s, s)
	m.roughness = 0.95
	if kind != "stone":
		Look.dress(m, kind, repeat_m)
	if kind == "stone":
		Look.apply_photo(m, "rock")   # Felsbrocken und Granit: Foto-Fels im klaren Stil
	return m


func _process(_delta: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	update_around(p.global_position, BUDGET_MS)


## Lädt/entlädt Stücke um einen Punkt. budget_ms <= 0: alles sofort.
func update_around(focus: Vector3, budget_ms: float) -> void:
	var start := Time.get_ticks_usec()
	var f := Vector2(focus.x, focus.z)
	# Entladen bzw. auf einfach zurückstufen
	for key: Vector2i in _chunks.keys():
		var d := _center(key).distance_to(f)
		var c: Dictionary = _chunks[key]
		if d > DROP_RADIUS:
			(c["node"] as Node3D).queue_free()
			_chunks.erase(key)
			_tree_cache.erase(key)
			Cover.remove_owner(key)
		elif int(c["lod"]) == 2 and d > NEAR_RADIUS + 30.0:
			(c["node"] as Node3D).queue_free()
			_chunks.erase(key)
			Cover.remove_owner(key)
	for key: Vector2i in _tree_cache.keys():
		if _center(key).distance_to(f) > DROP_RADIUS + 64.0:
			_tree_cache.erase(key)
	# Nachladen nach Entfernung (nah zuerst)
	var cc := Vector2i(int(floorf(focus.x / CHUNK)), int(floorf(focus.z / CHUNK)))
	var r := int(ceilf(FAR_RADIUS / CHUNK)) + 1
	var todo: Array = []
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var key := cc + Vector2i(dx, dz)
			if _inner_only(key):
				continue
			var d := _center(key).distance_to(f)
			if d > FAR_RADIUS:
				continue
			var want := 2 if d < NEAR_RADIUS else 1
			var have := int(_chunks[key]["lod"]) if _chunks.has(key) else 0
			if have != want:
				todo.append([d, key, want])
	todo.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var stepwise := budget_ms > 0.0
	var limit := start + int(budget_ms * 1000.0)
	_loading = not todo.is_empty() or _job != null
	if not stepwise:
		_drop_job()
	elif _job:
		# Ein nahes Stück ist in Arbeit: weiterbauen. Ist der Spieler inzwischen woanders, verwerfen.
		if _center(_job.key).distance_to(f) > NEAR_RADIUS + 30.0:
			_drop_job()
		elif not _work_job(limit):
			return
	for t: Array in todo:
		if stepwise and Time.get_ticks_usec() > limit:
			return
		var key: Vector2i = t[1]
		var lod := int(t[2])
		if stepwise and lod == 2:
			# Nahes Stück = großer Brocken (viele Bäume, Kollision, Bodenpflanzen): über mehrere Bilder verteilt
			# bauen, sonst ruckelt es beim Laufen. Das einfache Stück bleibt so lange stehen.
			if _job == null:
				_job = NearJob.new(key)
				if not _work_job(limit):
					return
			continue
		if stepwise and not _dice_trees(key, limit):
			return
		if _chunks.has(key):
			(_chunks[key]["node"] as Node3D).queue_free()
			_chunks.erase(key)
		_build_chunk(key, lod)


## Wird um den Spieler herum gerade noch Wald nachgeladen?
func is_loading() -> bool:
	return _loading


## Zwischenstand eines nahen Stücks, das gerade über mehrere Bilder gebaut wird.
class NearJob:
	extends RefCounted
	var key: Vector2i
	var stage: int = 0
	var index: int = 0
	var root: Node3D
	var body: StaticBody3D
	var parts: TreeKit.Parts
	var ground: GroundParts

	func _init(k: Vector2i) -> void:
		key = k


## Bäume eines Stücks als Listen für die Sammel-Netze.
## Bodenpflanzen und Felsen eines Stücks.
class GroundParts:
	extends RefCounted
	var rng: RandomNumberGenerator
	var tries: int = 0
	var body: StaticBody3D
	var rock_root: Node3D   ## Felsen bekommen je einen eigenen Körper, gleich beim Verstreuen (verteilt die Rechenzeit)
	var grass: Array[Transform3D] = []
	var grass_cols: Array[Color] = []
	var ferns: Array[Transform3D] = []
	var fern_cols: Array[Color] = []
	var bushes: Array[Transform3D] = []
	var bush_cols: Array[Color] = []
	var bushes_done := false
	var litter_done := false
	var twigs: Array[Transform3D] = []
	var twig_cols: Array[Color] = []
	var branches: Array[Transform3D] = []   ## Christians Ast-Modell (17.12.)
	var branch_cols: Array[Color] = []
	var shrooms: Array[Transform3D] = []
	var shroom_cols: Array[Color] = []
	var rocks: Array[Transform3D] = []
	var rock_cols: Array[Color] = []
	var cover: Array[Vector4] = []   ## dichte Büsche zum Verstecken (x, z, Radius, Höhe)
	var moss: Array[Transform3D] = []      ## Moospolster auf Felsen


func _drop_job() -> void:
	if _job == null:
		return
	if _job.root and not _job.root.is_inside_tree():
		_job.root.free()
	if _job.ground and _job.ground.body and not _job.ground.body.is_inside_tree():
		_job.ground.body.free()
	_job = null


func _exit_tree() -> void:
	_drop_job()


## Baut am nahen Stück weiter, bis die Zeit für dieses Bild um ist. Rückgabe: false = für dieses Bild ist Schluss.
func _work_job(limit: int) -> bool:
	var j := _job
	match j.stage:
		0:
			# Bäume auswürfeln (wird gemerkt)
			if not _dice_trees(j.key, limit):
				return false
			j.root = Node3D.new()
			j.root.name = "W_%d_%d_2" % [j.key.x, j.key.y]
			j.body = StaticBody3D.new()
			j.body.name = "Colliders"
			j.root.add_child(j.body)
			j.parts = TreeKit.Parts.new()
			j.stage = 1
			return Time.get_ticks_usec() <= limit
		1:
			var trees := _trees(j.key)
			while j.index < trees.size():
				TreeKit.build(trees[j.index], 2, j.parts, j.body)
				j.index += 1
				if j.index % 2 == 0 and Time.get_ticks_usec() > limit:
					return false
			j.stage = 2
			return Time.get_ticks_usec() <= limit
		2, 3, 4:
			if not Terrain.claim_heavy_step():
				return false
			var p := j.parts
			if j.stage == 2:
				_mm(j.root, "Trunks", _meshes["trunk"], p.trunks, p.trunk_cols, _mats["bark"], true)
				_mm(j.root, "BirchTrunks", _meshes["trunk"], p.birch, p.birch_cols, _mats["birch"], true)
				_mm(j.root, "BeechTrunks", _meshes["trunk"], p.smooth, p.smooth_cols, _mats["smooth"], true)
				_mm(j.root, "PineTrunks", _meshes["trunk"], p.pine, p.pine_cols, _mats["pine"], true)
				_mm(j.root, "DeadTrunks", _meshes["trunk"], p.dead, p.dead_cols, _mats["dead"], true)
				for k: String in p.twigs:
					_mm(j.root, "Roots_" + k, TreeKit.root_mesh(), p.twigs[k][0], p.twigs[k][1], _mats[k], false, ROOT_RANGE)
			elif j.stage == 3:
				_mm(j.root, "Needles", _meshes["cone"], p.cones, p.cone_cols, _mats["needles"], true)
				SnowPads.add_fields(j.root, p.cones)
			else:
				_mm(j.root, "Crowns", _meshes["crown"], p.crowns, p.crown_cols, _mats["leaves"], true)
				_mm(j.root, "Thicket", TreeKit.sapling_mesh(), p.saplings, p.sapling_cols, _mats["sapling"], false, SAPLING_RANGE)
				_mm(j.root, "Copper", _meshes["crown"], p.copper, p.copper_cols, _mats["copper"], false, ROOT_RANGE)
			j.stage += 1
			return false
		5:
			# Tausch: einfaches Stück weg, volles Stück hin
			if not Terrain.claim_heavy_step():
				return false
			if _chunks.has(j.key):
				(_chunks[j.key]["node"] as Node3D).queue_free()
			add_child(j.root)
			_chunks[j.key] = {"lod": 2, "node": j.root}
			j.parts = null
			j.ground = _ground_start(j.key)
			j.ground.rock_root = j.root
			j.stage = 6
			return false
		6:
			if not _ground_scatter(j.key, j.ground, limit):
				return false
			j.stage = 7
			return false
		7:
			if not Terrain.claim_heavy_step():
				return false
			if is_instance_valid(j.root):
				_ground_bushes(j.root, j.ground)
				_ground_litter(j.key, j.ground)
			j.stage = 8
			return false
		_:
			if not Terrain.claim_heavy_step():
				return false
			if not (is_instance_valid(j.root) and _chunks.has(j.key) and _chunks[j.key]["node"] == j.root):
				j.ground.body.free()
				_job = null
				return false
			# Fertigstellen in vier Schritten, je Bild einer
			_ground_finish(j.key, j.root, j.ground, j.stage - 8)
			j.stage += 1
			if j.stage >= 8 + FINISH_STEPS:
				_job = null
			return false
	return false


func _center(key: Vector2i) -> Vector2:
	return Vector2((key.x + 0.5) * CHUNK, (key.y + 0.5) * CHUNK)


## Liegt das Stück ganz im Tal (dort pflanzt `Forest`)?
func _inner_only(key: Vector2i) -> bool:
	var x0 := key.x * CHUNK
	var z0 := key.y * CHUNK
	return x0 >= -INNER and x0 + CHUNK <= INNER and z0 >= -INNER and z0 + CHUNK <= INNER


static func _chunk_rng(key: Vector2i, salt: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, key.y, salt))
	return rng


## Bäume eines Stücks (Position, Höhe, Art) – einmal gewürfelt, solange in der Nähe gemerkt.
## In Lücken wächst Jungwuchs (junge Fichten und Laubbäume).
func _trees(key: Vector2i) -> Array:
	if not _tree_cache.has(key):
		_dice_trees(key, -1)
	return _tree_cache[key]


## Angefangenes Auswürfeln: {key, rng, row, out} – läuft über mehrere Bilder weiter (29.12.: 5–12 ms am Stück ließen das Laufen stocken).
var _dice: Dictionary = {}


## Würfelt die Bäume eines Stücks bis zur Zeitgrenze (limit < 0: ganz). true = fertig und gemerkt.
## Die Würfelfolge ist dieselbe, egal in wie vielen Schritten – der Wald bleibt, wie er war.
func _dice_trees(key: Vector2i, limit: int) -> bool:
	if _tree_cache.has(key):
		return true
	if _dice.get("key") != key:
		_dice = {"key": key, "rng": _chunk_rng(key, 1), "row": 0, "out": []}
	var rng: RandomNumberGenerator = _dice["rng"]
	var cfg := TreeKit.cfg()
	var out: Array = _dice["out"]
	var n := int(CHUNK / SPACING)
	for gz in range(int(_dice["row"]), n):
		if limit >= 0 and Time.get_ticks_usec() > limit:
			_dice["row"] = gz
			return false
		for gx in n:
			var x := key.x * CHUNK + gx * SPACING + SPACING * 0.5 + rng.randf_range(-1.6, 1.6)
			var z := key.y * CHUNK + gz * SPACING + SPACING * 0.5 + rng.randf_range(-1.6, 1.6)
			var roll := rng.randf()
			var kind_roll := rng.randf()
			var size_roll := rng.randf()
			var young_roll := rng.randf()
			var yaw := rng.randf() * TAU
			var seed_value := rng.randi()
			if maxf(absf(x), absf(z)) <= INNER:
				continue
			if Terrain.stream_distance(x, z) < 3.2 or (z > 14.0 and Terrain.road_distance(x, z) < 3.6):
				continue
			var g := Terrain.height_at(x, z)
			if Terrain.water_level_at(x, z) > g - 0.2:
				continue
			var dens := WorldMap.tree_density(x, z, g)
			var dw := WorldMap.deadwood_at(x, z)
			if roll > 0.82 * dens:
				# Lücke: Jungwuchs, wo noch Wald ist (nicht auf Lichtungen, Wegen, Orten) – auf Totholzflächen viel junger Wald
				if dens > 0.35 and young_roll < cfg.forest_young_chance * dens * (1.0 + dw.y) and WorldMap.trail_info(x, z).x > 1.0:
					out.append(TreeKit.make(x, z, g, "young_spruce" if kind_roll < 0.6 or g > 90.0 else "young_leaf", size_roll, yaw, seed_value))
				continue
			var wet := 1.0 - smoothstep(4.0, 16.0, Terrain.stream_distance(x, z))
			var edge := 1.0 - smoothstep(0.3, 0.8, dens)
			var kind := TreeKit.pick_kind(kind_roll, g, wet, edge, WorldMap.beech_at(x, z, g))
			# Totholz (Borkenkäfer): viele Fichten stehen tot und silbergrau
			if (kind == "spruce" or kind == "dead") and dw.x > 0.0 and fposmod(young_roll * 7.31, 1.0) < dw.x:
				kind = "snag"
			# Filz: Spirken statt Wald
			if WorldMap.bog_factor(x, z) > 0.3:
				kind = "bog_pine" if kind_roll < 0.85 else "snag"
			var made := TreeKit.make(x, z, g, kind, size_roll, yaw, seed_value)
			made["open"] = edge
			out.append(made)
	# Dickicht aus jungen Fichten in Gruppen (Christians Waldfotos 01.01.2027) – eigener Zufall, die Bäume oben bleiben, wo sie waren
	_dice["row"] = n
	if not _dice.has("trng"):
		_dice["trng"] = _chunk_rng(key, 7)
		_dice["trow"] = 0
	var trng: RandomNumberGenerator = _dice["trng"]
	var tn := int(CHUNK / 2.2)
	for gz in range(int(_dice["trow"]), tn):
		if limit >= 0 and Time.get_ticks_usec() > limit:
			_dice["trow"] = gz
			return false
		for gx in tn:
			var x := key.x * CHUNK + gx * 2.2 + 1.1 + trng.randf_range(-0.8, 0.8)
			var z := key.y * CHUNK + gz * 2.2 + 1.1 + trng.randf_range(-0.8, 0.8)
			var tr := trng.randf()
			var ts := trng.randf()
			var tk := trng.randi()
			if tr > cfg.thicket_fill * WorldMap.thicket_at(x, z) or maxf(absf(x), absf(z)) <= INNER or WorldMap.trail_info(x, z).x < 1.3:
				continue
			if Terrain.stream_distance(x, z) < 3.2 or (z > 14.0 and Terrain.road_distance(x, z) < 3.8):
				continue
			var g := Terrain.height_at(x, z)
			if Terrain.water_level_at(x, z) > g - 0.2 or WorldMap.tree_density(x, z, g, false) < 0.6 or WorldMap.bog_factor(x, z) > 0.1:
				continue
			out.append(TreeKit.make(x, z, g, "young_thicket", ts, tr * 9.0, tk))
	# Schachten: einzelne alte Hutebuchen auf der Weide (feste Plätze je Schachten)
	for s: Dictionary in WorldMap.schachten():
		var sp: Vector2 = s["pos"]
		var sr: float = s["r"]
		if sp.x + sr < key.x * CHUNK or sp.x - sr > (key.x + 1) * CHUNK or sp.y + sr < key.y * CHUNK or sp.y - sr > (key.y + 1) * CHUNK:
			continue
		var srng := RandomNumberGenerator.new()
		srng.seed = hash(String(s["id"]))
		for i in int(s["trees"]):
			var a := srng.randf() * TAU
			var d := srng.randf_range(0.25, 0.7) * sr
			var size := srng.randf()
			var tyaw := srng.randf() * TAU
			var tseed := srng.randi()
			var tx := sp.x + cos(a) * d
			var tz := sp.y + sin(a) * d
			if floorf(tx / CHUNK) != key.x or floorf(tz / CHUNK) != key.y or WorldMap.trail_info(tx, tz).x < 8.0:
				continue
			out.append(TreeKit.make(tx, tz, Terrain.height_at(tx, tz), "hute", size, tyaw, tseed))
	_tree_cache[key] = out
	_dice = {}
	return true


static var _me: WildForest


## Bäume (x, Boden, z, Stammradius) um eine Stelle im großen Wald – nur aus Stücken, die schon gewürfelt sind.
static func trees_near(p: Vector3, r: float) -> Array[Vector4]:
	var out: Array[Vector4] = []
	if _me == null or not is_instance_valid(_me):
		return out
	for cx in range(floori((p.x - r) / CHUNK), floori((p.x + r) / CHUNK) + 1):
		for cz in range(floori((p.z - r) / CHUNK), floori((p.z + r) / CHUNK) + 1):
			for t: Dictionary in _me._tree_cache.get(Vector2i(cx, cz), []):
				if TreeKit.is_young(t):
					continue
				var q := Vector4(float(t["x"]), float(t["g"]), float(t["z"]), float(t.get("r", 0.25)))
				if Vector2(q.x - p.x, q.z - p.z).length() <= r:
					out.append(q)
	return out


## Ein Stück sofort bauen (einfache Stücke immer so; nahe nur bei Teleport, Tests, Bildschirmfotos).
func _build_chunk(key: Vector2i, lod: int) -> void:
	var trees := _trees(key)
	var root := Node3D.new()
	root.name = "W_%d_%d_%d" % [key.x, key.y, lod]
	var body: StaticBody3D
	if lod == 2:
		body = StaticBody3D.new()
		body.name = "Colliders"
		root.add_child(body)
	var p := TreeKit.Parts.new()
	for t: Dictionary in trees:
		if lod == 1 and TreeKit.is_young(t):
			continue   # Jungwuchs nur im Nahbereich
		TreeKit.build(t, lod, p, body)
	var shadows := lod == 2
	_mm(root, "Trunks", _meshes["trunk" if lod == 2 else "trunk_lod"], p.trunks, p.trunk_cols, _mats["bark"], shadows)
	_mm(root, "BirchTrunks", _meshes["trunk" if lod == 2 else "trunk_lod"], p.birch, p.birch_cols, _mats["birch"], shadows)
	_mm(root, "BeechTrunks", _meshes["trunk" if lod == 2 else "trunk_lod"], p.smooth, p.smooth_cols, _mats["smooth"], shadows)
	_mm(root, "PineTrunks", _meshes["trunk" if lod == 2 else "trunk_lod"], p.pine, p.pine_cols, _mats["pine"], shadows)
	_mm(root, "DeadTrunks", _meshes["trunk" if lod == 2 else "trunk_lod"], p.dead, p.dead_cols, _mats["dead"], shadows)
	for k: String in p.twigs:
		_mm(root, "Roots_" + k, TreeKit.root_mesh(), p.twigs[k][0], p.twigs[k][1], _mats[k], false, ROOT_RANGE)
	_mm(root, "Needles", _meshes["cone" if lod == 2 else "cone_lod"], p.cones, p.cone_cols, _mats["needles"], shadows)
	if lod == 2:
		SnowPads.add_fields(root, p.cones)
	_mm(root, "Crowns", _meshes["crown"], p.crowns, p.crown_cols, _mats["leaves"], shadows)
	_mm(root, "Thicket", TreeKit.sapling_mesh(), p.saplings, p.sapling_cols, _mats["sapling"], false, SAPLING_RANGE)
	_mm(root, "Copper", _meshes["crown"], p.copper, p.copper_cols, _mats["copper"], false, ROOT_RANGE)
	add_child(root)
	_chunks[key] = {"lod": lod, "node": root}
	if lod == 2:
		var gp := _ground_start(key)
		gp.rock_root = root
		_ground_scatter(key, gp, -1)
		for step in FINISH_STEPS:
			_ground_finish(key, root, gp, step)


## Nahbereich: Felsen, Gras (auf Lichtungen dicht), Farn, Büsche, liegende Stämme.
## In drei Teilen, damit es sich über mehrere Bilder verteilen lässt: anfangen, verstreuen, fertigstellen.
func _ground_start(key: Vector2i) -> GroundParts:
	var gp := GroundParts.new()
	gp.rng = _chunk_rng(key, 2)
	gp.body = StaticBody3D.new()
	gp.body.name = "GroundColliders"
	return gp


## Rückgabe: true = fertig verstreut. limit < 0: ohne Zeitgrenze.
func _ground_scatter(key: Vector2i, gp: GroundParts, limit: int) -> bool:
	var rng := gp.rng
	var x0 := key.x * CHUNK
	var z0 := key.y * CHUNK
	var cfg := TreeKit.cfg()
	while gp.tries < cfg.wild_ground_tries:
		if limit >= 0 and gp.tries % 12 == 0 and Time.get_ticks_usec() > limit:
			return false
		gp.tries += 1
		var x := x0 + rng.randf() * CHUNK
		var z := z0 + rng.randf() * CHUNK
		var roll := rng.randf()
		var s := rng.randf_range(0.35, 1.2)
		var yaw := rng.randf() * TAU
		if maxf(absf(x), absf(z)) <= INNER:
			continue
		var ti := WorldMap.trail_info(x, z)
		if ti.x < 0.3 or Terrain.road_distance(x, z) < 3.0 and z > 14.0:
			continue
		var g := Terrain.height_at(x, z)
		if Terrain.water_level_at(x, z) > g - 0.05:
			continue
		var meadow := WorldMap.meadow(x, z)
		# In Orten und Mulden nur Gras (keine Felsen, Büsche, Farne mitten im Lager)
		var in_place := meadow > 0.5 and WorldMap.tree_density(x, z, g) <= 0.0
		var bi := WorldMap.basin_info(x, z)
		if bi.x > 0.3:
			if bi.y > 0.5 and rng.randf() < 0.85:
				continue
			in_place = true
		var grass_share := 0.32 + meadow * 0.55
		# Bayerwald (Etappe 3): Granit-Blockmeere und Latschen im Filz
		var bf := WorldMap.blockfield_at(x, z)
		var bogf := WorldMap.bog_factor(x, z)
		if in_place and roll >= grass_share and bogf <= 0.45:
			continue
		var high := smoothstep(150.0, 200.0, g)
		if bf.x > 0.15 and not in_place and rng.randf() < bf.x * 0.13:
			_granite(gp, rng, x, z, g, yaw, lerpf(0.8, 2.4, rng.randf()) * bf.y * (0.6 + 0.6 * bf.x), ti.x)
			continue
		if bogf > 0.45 and roll < 0.75:
			if rng.randf() < WorldMap.latschen_share() * 0.3 and ti.x > 3.5:
				# Latsche: niedriges, breites Kiefergestrüpp, dunkelgrün – dicht genug zum Verstecken
				var ls := rng.randf_range(1.1, 1.7)
				var lsc := Vector3(ls * 1.9, ls * 0.75, ls * 1.6)
				var lseat := Terrain.seat(x, z, 0.7 * maxf(lsc.x, lsc.z), 0.45)
				gp.bushes.append(Transform3D(lseat.basis * Basis.from_euler(Vector3(0, yaw, 0)).scaled(lsc), lseat.origin - Vector3(0, 0.05, 0)))
				gp.bush_cols.append(Color(0.2, 0.3, 0.17).lerp(Color(0.28, 0.38, 0.22), rng.randf()))
				var lr := 0.72 * minf(lsc.x, lsc.z)
				if lr >= cfg.cover_min_radius and 1.15 * lsc.y >= 0.95:
					gp.cover.append(Vector4(x, z, lr, 1.15 * lsc.y))
			else:
				# Wollgras und Pfeifengras: helle Büschel
				gp.grass.append(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)).scaled(Vector3(s * 0.55, s * 0.5, s * 0.55)), Vector3(x, g - 0.02, z)))
				gp.grass_cols.append(Color(1.25, 1.18, 0.9).lerp(Color(1.4, 1.38, 1.3), rng.randf() * 0.6))
			continue
		if roll < grass_share:
			# Gras: auf Lichtungen und am Wegrand dicht, im Wald dünn
			if rng.randf() > 0.25 + meadow * 0.75 or high > 0.8:
				continue
			gp.grass.append(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)).scaled(Vector3(s * 0.6, s * 0.65, s * 0.6)), Vector3(x, g - 0.02, z)))
			gp.grass_cols.append(Color(0.75, 0.9, 0.6).lerp(Color(1.1, 1.05, 0.7), rng.randf()))
		elif roll < 0.8:
			if meadow > 0.6 or high > 0.5:
				continue
			# Farn in Gruppen
			for k in rng.randi_range(cfg.fern_clump.x, cfg.fern_clump.y):
				var fx := x + (rng.randf_range(-0.9, 0.9) if k > 0 else 0.0)
				var fz := z + (rng.randf_range(-0.9, 0.9) if k > 0 else 0.0)
				var fs := s * rng.randf_range(0.8, 1.2)
				# im Winter liegt der Farn flach und braun (die Hälfte ist vergangen; weiter gewürfelt, damit alles andere am Platz bleibt)
				var ft := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.15, 0.15), rng.randf() * TAU, 0)).scaled(Vector3(fs, fs * 0.55, fs)),
						Vector3(fx, Terrain.height_at(fx, fz) - 0.03, fz))
				if k % 2 == 1:
					rng.randf()
					rng.randf()
					continue
				gp.ferns.append(ft)
				gp.fern_cols.append(Color(0.8, 0.95, 0.7).lerp(Color(1.0, 1.0, 0.65), rng.randf() * 0.4) * rng.randf_range(0.7, 1.1))
		elif roll < 0.935:
			var thicket := rng.randf() < cfg.wild_thicket_share
			var bramble := not thicket and rng.randf() < 0.2
			var bs := rng.randf_range(1.35, 2.0) if thicket else s
			if high > 0.6 or ti.x < bs * 1.4 or WorldMap.cable_distance(x, z) < bs * 1.4:   # Büsche nicht in den Weg / die Kabeltrasse
				continue
			var sc := Vector3(bs * 2.0, bs * 0.45, bs * 1.7) if bramble else Vector3(bs * 1.25, bs * 0.9, bs * 1.2)
			# am Hang wächst er aus der Böschung heraus: nur halb gekippt, tiefer und kleiner (24.12.: hing als Ball über dem Weg)
			var bseat := Terrain.seat(x, z, 0.7 * maxf(sc.x, sc.z), 0.45)
			var steep := 1.0 - bseat.basis.y.y
			sc *= 1.0 - 0.4 * smoothstep(0.008, 0.04, steep)
			gp.bushes.append(Transform3D(bseat.basis * Basis.from_euler(Vector3(0, yaw, 0)).scaled(sc), bseat.origin - Vector3(0, 0.05, 0)))
			var col := Color(0.48, 0.62, 0.4).lerp(Color(0.72, 0.82, 0.52), rng.randf())
			if thicket:
				col = Color(0.38, 0.52, 0.32).lerp(Color(0.55, 0.7, 0.4), rng.randf())
			elif bramble:
				col = Color(0.32, 0.4, 0.26).lerp(Color(0.45, 0.5, 0.3), rng.randf())
			gp.bush_cols.append(col)
			if steep > 0.036 and ti.x < 5.0:   # Böschung am Weg (steiler als gut 30°): hier wächst nichts Rundes heraus
				gp.bushes.pop_back()
				gp.bush_cols.pop_back()
				continue
			var radius := 0.72 * minf(sc.x, sc.z)
			var height := 1.15 * sc.y
			if radius >= cfg.cover_min_radius and height >= 0.95:
				gp.cover.append(Vector4(x, z, radius, height))
		else:
			if rng.randf() < 0.35 and high < 0.5:
				continue
			# Granitblock („Wollsack“): ab und zu auch mitten im Wald ein großer, runder Brocken
			var rs := s * (1.0 + high * 0.8) * (2.2 if rng.randf() < 0.12 else 1.0)
			_granite(gp, rng, x, z, g, yaw, rs, ti.x)
	return true


## Ab dieser Brocken-Höhe (Maßstab y) ist ein Felsen fest – darunter steigt man einfach drüber.
const ROCK_SOLID_HEIGHT := 0.32


## Ein Granitblock: rundlich, hellgrau mit Moos oben und an der Nordseite; ab 0,7 m mit Kollision.
func _granite(gp: GroundParts, rng: RandomNumberGenerator, x: float, z: float, g: float, yaw: float, rs: float, trail_edge: float) -> void:
	if trail_edge < rs * 1.7 + 0.3:   # Felsen nicht auf oder direkt am Weg
		return
	var sc := Vector3(rs * rng.randf_range(1.0, 1.6), rs * rng.randf_range(0.55, 0.85), rs * rng.randf_range(1.0, 1.45))
	var rb := Basis.from_euler(Vector3(rng.randf() * 0.35, yaw, rng.randf() * 0.35))
	var key := Vector2i(floori(x / CHUNK), floori(z / CHUNK))
	if WildHides.covers(WildHides.settled_plan(key, CHUNK, INNER, _trees(key)), x, z, 0.8 * maxf(sc.x, sc.z)):
		return
	# am Hang mitgekippt und so tief, dass er auch auf der Talseite aufliegt (24.12.: Platten ragten frei über den Weg)
	var seat := Terrain.seat(x, z, 0.8 * maxf(sc.x, sc.z))
	gp.rocks.append(Transform3D(seat.basis * rb.scaled(sc), seat.origin + seat.basis.y * sc.y * 0.25))
	if rng.randf() < 0.65:
		gp.moss.append(Transform3D(seat.basis * rb.scaled(Vector3(sc.x * 0.93, sc.y * 0.55, sc.z * 0.93)), seat.origin + seat.basis * Vector3(0, sc.y * 0.62, -sc.z * 0.12)))
	gp.rock_cols.append(Color(0.8, 0.79, 0.76) * rng.randf_range(0.82, 1.08) if rng.randf() < 0.6 else Color(0.45, 0.6, 0.32) * rng.randf_range(0.8, 1.1))
	if sc.y > ROCK_SOLID_HEIGHT:   # Christian 14.12.: Hülle in Felsform statt Kugel, auch kleinere Brocken fest
		var rb_body := StaticBody3D.new()
		rb_body.name = "Rock_%d" % gp.rocks.size()
		rb_body.add_child(PropMeshes.rock_collision(gp.rocks[gp.rocks.size() - 1]))
		if gp.rock_root:
			var holder := gp.rock_root.get_node_or_null("RockBodies")
			if holder == null:
				holder = Node3D.new()
				holder.name = "RockBodies"
				gp.rock_root.add_child(holder)
			holder.add_child(rb_body)
		else:
			gp.body.add_child(rb_body)


## Dürre Zweige und Pilze verstreuen (viele Gelände-Abfragen – darum eigener Schritt beim Nachladen).
static var _branch_model: Array = [null, Transform3D.IDENTITY]
static var _branch_loaded := false


func _ground_litter(key: Vector2i, gp: GroundParts) -> void:
	if not _branch_loaded:
		_branch_loaded = true
		if ResourceLoader.exists(String(VehicleModel.cfg("branch").get("file", ""))):
			_branch_model = PropMeshes.branch()
	if gp.litter_done:
		return
	gp.litter_done = true
	var rng := _chunk_rng(key, 3)
	var x0 := key.x * CHUNK
	var z0 := key.y * CHUNK
	var twigs := gp.twigs
	var twig_cols := gp.twig_cols
	var shrooms := gp.shrooms
	var shroom_cols := gp.shroom_cols
	for k in 70:
		var x := x0 + rng.randf() * CHUNK
		var z := z0 + rng.randf() * CHUNK
		var g := Terrain.height_at(x, z)
		var ok := maxf(absf(x), absf(z)) > INNER and WorldMap.tree_density(x, z, g) > 0.4 and WorldMap.trail_info(x, z).x > 0.5 \
			and Terrain.water_level_at(x, z) < g - 0.1
		var roll := rng.randf()
		var yaw := rng.randf() * TAU
		var len := rng.randf_range(0.6, 2.2)
		if not ok:
			continue
		if roll < 0.3 and _branch_model[0] != null:
			# liegender Ast mit Seitentrieben (Modell), mal größer, mal kleiner
			var bs := rng.randf_range(0.8, 1.7)
			gp.branches.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(bs, bs, bs)), Vector3(x, g - 0.04, z)) * (_branch_model[1] as Transform3D))
			gp.branch_cols.append(Color.WHITE)
		elif roll < 0.75:
			var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5 + rng.randf_range(-0.1, 0.1))
			twigs.append(Transform3D(b.scaled_local(Vector3(rng.randf_range(0.025, 0.05), len, rng.randf_range(0.025, 0.05))), Vector3(x, g + 0.03, z)))
			twig_cols.append(Color(0.75, 0.68, 0.6) * rng.randf_range(0.7, 1.0))
		else:
			var cap := Color(0.7, 0.35, 0.2) if rng.randf() < 0.4 else Color(0.85, 0.72, 0.5)
			for m in rng.randi_range(3, 7):
				var mx := x + rng.randf_range(-0.4, 0.4)
				var mz := z + rng.randf_range(-0.4, 0.4)
				var s := rng.randf_range(0.6, 1.3)
				shrooms.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(mx, Terrain.height_at(mx, mz) - 0.01, mz)))
				shroom_cols.append(cap * rng.randf_range(0.85, 1.1))


## Drei Buschformen im Wechsel (Christians Modelle, 14.12.) – eigener Schritt, damit das Fertigstellen nicht ruckelt.
func _ground_bushes(root: Node3D, gp: GroundParts) -> void:
	if gp.bushes_done:
		return
	gp.bushes_done = true
	for v in 3:
		var bv: Array[Transform3D] = []
		var cv: Array[Color] = []
		for i in range(v, gp.bushes.size(), 3):
			bv.append(gp.bushes[i])
			cv.append(gp.bush_cols[i])
		_mm(root, "Bushes%d" % v, _meshes["bush%d" % v], bv, cv, null, true)
		if not bv.is_empty():
			BushLod.adopt(root.get_child(root.get_child_count() - 1) as MultiMeshInstance3D, v, bv, cv)


## Gras, über dem etwas Gebautes liegt (Hüttenboden, Tisch), fällt weg – sonst wächst es durch die Dielen (25.12.2026, in allen Orten).
func _drop_covered(gp: GroundParts) -> void:
	if not is_inside_tree() or gp.grass.is_empty():
		return
	var space := get_world_3d().direct_space_state
	var grass: Array[Transform3D] = []
	var cols: Array[Color] = []
	for i in gp.grass.size():
		var o := gp.grass[i].origin
		if WorldMap.meadow(o.x, o.z) > 0.5:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3(0, 0.9, 0), o - Vector3(0, 0.1, 0)))
			if not hit.is_empty() and not (hit["collider"] as Node).get_parent().get_parent() is Terrain:   # Geländestück → Terrain
				continue
		grass.append(gp.grass[i])
		cols.append(gp.grass_cols[i])
	gp.grass = grass
	gp.grass_cols = cols


const FINISH_STEPS := 4


## Schritt 0: liegende Stämme, 1: Steinhaufen/Gras, 2: Felsen, 3: Kleinkram und Verstecke – immer in dieser Reihenfolge (Würfelfolge).
func _ground_finish(key: Vector2i, root: Node3D, gp: GroundParts, step: int) -> void:
	match step:
		0: _finish_logs(key, root, gp)
		1:
			_stone_pile(key, root, gp.rng)
			_drop_covered(gp)
			_mm(root, "Grass", _meshes["cross"], gp.grass, gp.grass_cols, _mats["grass"], false)
			_mm(root, "Ferns", _meshes["cross"], gp.ferns, gp.fern_cols, _mats["fern"], false)
			_ground_bushes(root, gp)
			Cover.remove_owner(key)
			for c: Vector4 in gp.cover:
				Cover.add(key, c.x, c.y, c.z, c.w)
		2: _finish_rocks(root, gp)
		_: _finish_litter(key, root, gp)


func _finish_logs(key: Vector2i, root: Node3D, gp: GroundParts) -> void:
	var rng := gp.rng
	var x0 := key.x * CHUNK
	var z0 := key.y * CHUNK
	# Ein, zwei liegende Stämme – auf Totholzflächen viele (umgestürzte tote Fichten)
	var dwc := WorldMap.deadwood_at(x0 + CHUNK * 0.5, z0 + CHUNK * 0.5)
	for k in rng.randi_range(0, 2) + (rng.randi_range(2, 5) if dwc.x > 0.15 else 0):
		var x := x0 + rng.randf_range(6.0, CHUNK - 6.0)
		var z := z0 + rng.randf_range(6.0, CHUNK - 6.0)
		var g := Terrain.height_at(x, z)
		if maxf(absf(x), absf(z)) <= INNER or WorldMap.tree_density(x, z, g) < 0.5 or WorldMap.trail_info(x, z).x < 3.0:
			continue
		var r := rng.randf_range(0.2, 0.35)
		var len := rng.randf_range(3.0, 7.0)
		var yaw := rng.randf() * 180.0
		var fallen: Node3D = null
		if FallenTree.available():
			# Christian 09.12.: umgestürzter Baum mit Wurzelteller (sein Modell) statt glattem Zylinder
			fallen = FallenTree.lying(root, gp.body, Vector3(x, g - 0.05, z), yaw, r * 1.15, len, _mats["log"], _mats["moss"], rng,
					WorldMap.deadwood_at(x, z).x > 0.15)
		else:
			var lg := BuildKit.cylinder(root, r, len, Vector3(x, g + r * 0.7, z), _mats["log"], false, Vector3(0, yaw, 90), r * 0.8, 8)
			var moss := BuildKit.cylinder(lg, r * 1.02, len * 0.6, Vector3(-r * 0.25, 0, 0), _mats["moss"], false, Vector3.ZERO, r * 0.85, 8)
			moss.scale = Vector3(1.0, 1.0, 0.6)
			var cs := CollisionShape3D.new()
			var shape := CylinderShape3D.new()
			shape.radius = r
			shape.height = len
			cs.shape = shape
			cs.position = Vector3(x, g + r * 0.7, z)
			cs.rotation_degrees = Vector3(0, yaw, 90)
			gp.body.add_child(cs)
		# Holz hacken (Axt) – Stand in Supplies.wild, weil das Stück entladen wird
		var wood := ResourceNode.new()
		wood.name = "WildLog_%d" % k
		wood.wild_key = "log_%d_%d_%d" % [key.x, key.y, k]
		wood.item_id = "wood"
		wood.per_action = 1   # Christian 26.11.: Holz immer einzeln
		wood.max_amount = Supplies.config.wild_log_wood
		wood.amount = wood.max_amount
		wood.regrow_per_day = Supplies.config.wild_log_regrow
		wood.tool = "axe"
		wood.action_label = "Holz hacken"
		wood.action_time = 1.8
		wood.sound = "chop"
		wood.anchor = Vector3(x, g - 0.1, z)
		wood.collider_size = Vector3(1.4, r * 2.0 + 0.4, 1.4)
		wood.solid = false
		FallenTree.place_chop(wood, fallen, r * 1.15)
		root.add_child(wood)
	# Christian 09.12.: abgebrochene Stämme im Totholz und lose Wurzeln im Laub (seine Modelle)
	if FallenTree.has(FallenTree.SNAG) or FallenTree.has(FallenTree.ROOT):
		for k in rng.randi_range(0, 2) + (rng.randi_range(1, 4) if dwc.x > 0.15 else 0):
			var x := x0 + rng.randf_range(5.0, CHUNK - 5.0)
			var z := z0 + rng.randf_range(5.0, CHUNK - 5.0)
			var g := Terrain.height_at(x, z)
			if maxf(absf(x), absf(z)) <= INNER or WorldMap.tree_density(x, z, g) < 0.4 or WorldMap.trail_info(x, z).x < 2.5 \
					or Terrain.water_level_at(x, z) > g - 0.1:
				continue
			if dwc.x > 0.15 and FallenTree.has(FallenTree.BROKEN) and k % 3 != 2:
				# Christian 17.12.: abgebrochene tote Stämme auf den Totholzflächen
				FallenTree.broken(root, gp.body, Vector3(x, g, z), rng.randf() * 360.0, rng.randf_range(0.22, 0.36))
			elif k % 2 == 0 and FallenTree.has(FallenTree.SNAG):
				FallenTree.snag(root, gp.body, Vector3(x, g, z), rng.randf() * 360.0, rng.randf_range(0.2, 0.34))
			elif FallenTree.has(FallenTree.ROOT):
				FallenTree.root_piece(root, Vector3(x, g, z), rng.randf() * 360.0, rng.randf_range(1.4, 2.6), rng.randf_range(-6, 6))


func _finish_rocks(root: Node3D, gp: GroundParts) -> void:
	var rng := gp.rng
	# je Felsform ein eigenes MultiMesh (Christians Felsen, gleichmäßig verteilt)
	var rs := PropMeshes.split_rocks(gp.rocks, gp.rock_cols)
	for v in rs.size():
		_mm(root, "Rocks" + ("" if v == 0 else str(v)), PropMeshes.rock(0.8, v), rs[v][0], rs[v][1], _mats["stone"], true)
	var mc: Array[Color] = []
	for i in gp.moss.size():
		mc.append(Color(0.7, 0.85, 0.55) * rng.randf_range(0.8, 1.1))
	var ms := PropMeshes.split_rocks(gp.moss, mc)
	for v in ms.size():
		_mm(root, "RockMoss" + ("" if v == 0 else str(v)), PropMeshes.rock(0.8, v), ms[v][0], ms[v][1], _mats["moss_tri"], false)


func _finish_litter(key: Vector2i, root: Node3D, gp: GroundParts) -> void:
	# Waldboden: dürre Zweige und Pilzgruppen (verstreut im eigenen Schritt, _ground_litter)
	_ground_litter(key, gp)
	var twigs := gp.twigs
	var twig_cols := gp.twig_cols
	var shrooms := gp.shrooms
	var shroom_cols := gp.shroom_cols
	_mm(root, "Twigs", _meshes["trunk_lod"], twigs, twig_cols, _mats["bark"], false)
	if _branch_model[0] != null:
		_mm(root, "Branches", _branch_model[0], gp.branches, gp.branch_cols, null, false)
	_mm(root, "Mushrooms", _meshes["mushroom"], shrooms, shroom_cols, _mats["mushroom"], false)
	root.add_child(gp.body)
	WildHides.populate(root, key, CHUNK, INNER, _trees(key))   # hohle Stämme, Felsspalten, Wurzelmulden (Christian 24.12.)


## Steinhaufen zum Aufsammeln – am Bach oder See fast immer einer, sonst seltener (SupplyConfig wild_stone_*).
func _stone_pile(key: Vector2i, root: Node3D, rng: RandomNumberGenerator) -> void:
	var x0 := key.x * CHUNK
	var z0 := key.y * CHUNK
	var best := Vector2.INF
	var wet_best := false
	for k in 16:
		var x := x0 + rng.randf_range(4.0, CHUNK - 4.0)
		var z := z0 + rng.randf_range(4.0, CHUNK - 4.0)
		var g := Terrain.height_at(x, z)
		if maxf(absf(x), absf(z)) <= INNER or Terrain.water_level_at(x, z) > g - 0.15 or WorldMap.trail_info(x, z).x < 0.8:
			continue
		# Wasser in 2–4 m Nähe? (Ufer von Bach und See)
		var wet := false
		for a in 6:
			var q := Vector2(x, z) + Vector2.from_angle(TAU * a / 6.0) * 3.0
			if Terrain.water_level_at(q.x, q.y) > Terrain.height_at(q.x, q.y) + 0.05:
				wet = true
				break
		if best == Vector2.INF or (wet and not wet_best):
			best = Vector2(x, z)
			wet_best = wet
	if best == Vector2.INF:
		return
	var chance := Supplies.config.wild_stone_chance_water if wet_best else Supplies.config.wild_stone_chance
	if rng.randf() >= chance:
		return
	var g := Terrain.height_at(best.x, best.y)
	var pile := ResourceNode.new()
	pile.name = "WildStones"
	pile.wild_key = "stone_%d_%d" % [key.x, key.y]
	pile.item_id = "stone"
	pile.per_action = 2
	pile.max_amount = Supplies.config.wild_stones
	pile.amount = pile.max_amount
	pile.regrow_per_day = Supplies.config.wild_stones_regrow
	pile.action_label = "Steine sammeln"
	pile.action_time = 1.2
	pile.sound = "collect_stone"
	pile.anchor = Vector3(best.x, g, best.y)
	pile.collider_size = Vector3(1.0, 0.5, 1.0)
	pile.solid = false
	root.add_child(pile)
	for i in 6:
		var px := best.x + rng.randf_range(-0.35, 0.35)
		var pz := best.y + rng.randf_range(-0.35, 0.35)
		BuildKit.sphere(root, rng.randf_range(0.1, 0.2), Vector3(px, Terrain.height_at(px, pz) + 0.06, pz), _mats["pile"],
				Vector3(1.2, 0.6, 1.0), 6)


func _mm(root: Node3D, n: String, mesh: Mesh, transforms: Array[Transform3D], colors: Array[Color], mat: Material, shadows: bool, view: float = 0.0) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if view > 0.0:
		mmi.visibility_range_end = view
		mmi.visibility_range_end_margin = 6.0
	root.add_child(mmi)
