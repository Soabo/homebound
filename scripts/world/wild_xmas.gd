class_name WildXmas
extends Node3D
## Geschmückte Bäume draußen (Christian 23.12.2026: „In Bayern werden oft auch Bäume in der Natur dekoriert, ganz selten … Manchmal auch
## nur schwarze Kugeln?“). Ein paar junge Fichten am Wegrand tragen ab dem Advent Kugeln – das ist harmlos und gibt es wirklich.
## An manchen Tagen hängen dort nur schwarze. Gewechselt wird nur, wenn man weit weg ist; niemand sagt etwas dazu, es hat keine Folgen.
## Wo sie stehen und wann sie schwarz sind, hängt an WorldState.sky_seed. Werte: data/xmas/xmas.json „wild_trees“.
## Der Zweifel „fir_balls“ (UneaseMore) stellt ein solches Bäumchen dorthin, wo keins war.

const COLORS := ["red", "red", "gold", "blue", "green", "silver"]

static var current: WildXmas

var sites: Array[Dictionary] = []    ## {pos, height, node, black}
var _seed: int = -1
var _t: float = 0.0


static func cfg() -> Dictionary:
	return Xmas.data().get("wild_trees", {})


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	name = "WildXmas"


## Stellen am Wegrand suchen: Wanderwege im Wald, nicht zu nah an der Hütte und an Orten, eben, trocken, weit auseinander.
func find_sites() -> void:
	for s: Dictionary in sites:
		if s["node"] != null and is_instance_valid(s["node"]):
			(s["node"] as Node).queue_free()
	sites.clear()
	_seed = WorldState.sky_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("wildxmas_%d" % _seed)
	var ring: Array = cfg().get("ring", [120.0, 640.0])
	var hgt: Array = cfg().get("height", [1.7, 2.5])
	var segs := WorldMap.segments()
	for i in 900:
		if sites.size() >= int(cfg().get("count", 4)) or segs.is_empty():
			break
		var sg: Array = segs[rng.randi() % segs.size()]
		if int(sg[3]) > 1:
			continue
		var a: Vector2 = sg[0]
		var b: Vector2 = sg[1]
		var q := a.lerp(b, rng.randf()) + (b - a).normalized().orthogonal() * (float(sg[2]) + rng.randf_range(1.3, 2.2)) * (1.0 if rng.randf() < 0.5 else -1.0)
		if q.length() < float(ring[0]) or q.length() > float(ring[1]):
			continue
		var h := Terrain.height_at(q.x, q.y)
		if Terrain.water_level_at(q.x, q.y) > h - 0.1 or absf(Terrain.height_at(q.x + 1.0, q.y) - h) > 0.35 or absf(Terrain.height_at(q.x, q.y + 1.0) - h) > 0.35:
			continue
		if WorldMap.trail_info(q.x, q.y).x < float(sg[2]) + 0.6:   # nicht auf einem anderen Weg
			continue
		var ok := true
		for id: String in WorldMap.places():
			ok = ok and WorldMap.place_pos(id).distance_to(q) > 45.0
		for s: Dictionary in sites:
			ok = ok and Vector2((s["pos"] as Vector3).x, (s["pos"] as Vector3).z).distance_to(q) > 150.0
		if ok:
			sites.append({"pos": Vector3(q.x, h - 0.04, q.y), "height": rng.randf_range(float(hgt[0]), float(hgt[1])), "node": null, "black": false})


## Trägt Baum i an diesem Tag nur schwarze Kugeln?
func black_on(i: int, day: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("black_%d_%d_%d" % [_seed, i, day])
	return day >= int(cfg().get("black_from_day", 18)) and rng.randf() < float(cfg().get("black_chance", 0.2))


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.2
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl:
		update(pl.global_position)


func update(pp: Vector3) -> void:
	if TimeManager.day < int(cfg().get("from_day", 12)):
		return
	if _seed != WorldState.sky_seed or sites.is_empty():
		find_sites()
	for i in sites.size():
		var s := sites[i]
		var d := pp.distance_to(s["pos"])
		var here: bool = s["node"] != null and is_instance_valid(s["node"])
		if here and d > 125.0:
			(s["node"] as Node).queue_free()
			s["node"] = null
		elif not here and d < 95.0:
			s["black"] = black_on(i, TimeManager.day)
			var n := build(self, bool(s["black"]), hash("%d_%d" % [_seed, i]), float(s["height"]), true)
			n.global_position = s["pos"]
			s["node"] = n


## Ein geschmücktes Bäumchen. black = nur schwarze Kugeln (manchmal eine einzige rote dazwischen).
static func build(parent: Node3D, black: bool, seed_value: int, height: float = 1.9, solid: bool = false) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var n := Node3D.new()
	n.name = "WildXmasTree"
	parent.add_child(n)
	n.rotation.y = rng.randf() * TAU
	var sunk := Node3D.new()   # der Ständer am Modell verschwindet im Boden
	sunk.name = "Sunk"
	sunk.position.y = -height * 0.13
	n.add_child(sunk)
	var holder := VehicleModel.build(sunk, "xmas_tree", false)
	holder.scale = Vector3.ONE * height / VehicleModel.size("xmas_tree").y
	for mi in holder.find_children("*", "MeshInstance3D", true, false):   # eigenes Material: der Christbaum in der Stube bleibt schneefrei
		var g := mi as MeshInstance3D
		for k in g.mesh.get_surface_count():
			g.set_surface_override_material(k, snow_mat(g.mesh.surface_get_material(k)))
	var pal: Array = []
	for i in rng.randi_range(1, 3):
		pal.append(COLORS[rng.randi() % COLORS.size()])
	var cnt: Array = cfg().get("balls", [15, 24])
	var total := rng.randi_range(int(cnt[0]), int(cnt[1]))
	var ids: Array = []
	for i in total:
		var c: String = "black" if black else String(pal[rng.randi() % pal.size()])
		ids.append("ball_%s_%s" % ["fancy" if rng.randf() < 0.35 else "plain", c])
	if black and rng.randf() < 0.3:
		ids[rng.randi() % ids.size()] = "ball_plain_red"
	hang(sunk, height, ids, rng)
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 0.16
		cy.height = height
		cs.shape = cy
		cs.position.y = height * 0.5
		body.add_child(cs)
		n.add_child(body)
	return n


static var _snow_mats: Dictionary = {}


static func snow_mat(src: Material) -> Material:
	if src == null:
		return null
	if not _snow_mats.has(src):
		_snow_mats[src] = SnowCover.register(src.duplicate())
	return _snow_mats[src]


const BANDS := 16
const SECTORS := 18
static var _tips: Array = []   ## Zweigspitzen des Baummodells (Höhe = 1): je Höhenband und Richtung der äußerste Punkt


static func _find_tips() -> void:
	var mm := VehicleModel.model_mesh("xmas_tree")
	if mm[0] == null:
		return
	var h := VehicleModel.size("xmas_tree").y
	var best := {}
	var mesh := mm[0] as Mesh
	for k in mesh.get_surface_count():
		for v: Vector3 in mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
			var p := ((mm[1] as Transform3D) * v) / h
			var u := (p.y - 0.2) / 0.68   # unten der Stamm, oben die Spitze: dort hängt nichts
			if u < 0.0 or u >= 1.0:
				continue
			var key := int(u * BANDS) * SECTORS + int((atan2(p.z, p.x) / TAU + 0.5) * SECTORS) % SECTORS
			var r := p.x * p.x + p.z * p.z
			if not best.has(key) or r > float(best[key][0]):
				best[key] = [r, p]
	for b in BANDS:
		for s in SECTORS:
			var e: Variant = best.get(b * SECTORS + s)
			_tips.append(e[1] if e != null else Vector3.INF)


## Kugeln über den ganzen Baum verteilen (unten mehr als oben); jede hängt an einer echten Zweigspitze.
static func hang(parent: Node3D, h: float, ids: Array, rng: RandomNumberGenerator) -> void:
	if _tips.is_empty():
		_find_tips()
	var used := {}
	for i in ids.size():
		var u := 1.0 - sqrt(1.0 - (float(i) + rng.randf_range(0.15, 0.85)) / ids.size())
		var s := int(i * 6.9 + rng.randf_range(0.0, 2.0)) % SECTORS
		for k in SECTORS:   # nächste freie Spitze in diesem Band
			var key := mini(int(u * BANDS), BANDS - 1) * SECTORS + (s + k) % SECTORS
			if key >= _tips.size() or used.has(key) or _tips[key] == Vector3.INF:
				continue
			used[key] = true
			var p: Vector3 = _tips[key] * h
			VehicleModel.prop(parent, ids[i], p * Vector3(0.97, 1, 0.97) + Vector3(0, -0.078, 0), rng.randf() * TAU, Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)))
			break
