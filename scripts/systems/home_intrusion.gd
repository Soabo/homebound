class_name HomeIntrusion
extends Node3D
## Haustür offen gelassen (Christian 14.12.2026): Wer weit weg geht (> far_distance) und die Haustür offen lässt, findet bei
## der Rückkehr eine Überraschung. Werte und Texte: data/house/intrusions.json. Hängt als Kind an der Hütte (Hütten-Koordinaten).
## Arten:
##   ransack – durchwühlt (Papiere, Scherben, Bücher, Kissenfüllung, Schlammspuren, Krallenkratzer) → [E] Aufräumen
##   growth  – Wucherung mitten in der Stube, Fäden von der Schwelle → mit der Axt zerschlagen (Klumpen, Partikel)
##   theft   – aus der Truhe fehlt ein Vorrat (sonst das Holzlager); Schleifspuren in den Wald, dort liegt es (Fundstelle)
##   sleeper – jemand lag im Bett: nasser, zu langer Abdruck, zerwühlte Decke, Schlamm am Bett → [E] Bett abziehen
##   gift    – Steinkreis auf dem Couchtisch, in der Mitte ein Vogel ohne Augen (Fund blind_bird) → [E] Steine wegräumen
##   cold    – Ofen aus, Schnee bis in die Stube geweht; schmilzt, sobald der Ofen wieder brennt
##   inside  – die Tür ist bei der Rückkehr zu; drinnen Schritte auf dem Dachboden
## Zustand im Spielstand (Gruppe persistent): armed, away_since, active, told, last, seed, stolen.

var cfg: Dictionary = {}
var armed: bool = false
var away_since: float = 0.0
var unlocked: bool = false        ## Tür war zu, aber nicht abgeschlossen (29.12.): seltener, und nur manches
var _rolled: bool = false         ## für diesen Ausflug schon gewürfelt
var active: String = ""
var told: bool = false
var last: String = ""
var vis_seed: int = 1
var stolen: Dictionary = {}       ## {"item", "amount", "pos": [x, y, z]} – liegt im Wald
var _tick: float = 0.0
var _vis: Node3D
var _cabin: Cabin
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "HomeIntrusion"
	cfg = DataDB.load_json("res://data/house/intrusions.json")
	_cabin = get_parent() as Cabin
	_rng.randomize()
	add_to_group("persistent")
	GameState.restore(self)
	_rebuild()


func _cfgf(key: String, def: float) -> float:
	return float(cfg.get(key, def))


func _kind_cfg(kind: String) -> Dictionary:
	return (cfg.get("kinds", {}) as Dictionary).get(kind, {})


func _process(delta: float) -> void:
	_tick += delta
	if _tick < 1.0:
		return
	_tick = 0.0
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null or _cabin == null or _cabin.front_door == null:
		return
	var flat := Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z).length()
	# Losgegangen mit offener Tür?
	if flat < _cfgf("apply_distance", 70.0):
		_rolled = false
	var far := flat > _cfgf("far_distance", 150.0)
	var slack := false
	if far and not armed and not _rolled and active == "" and not _cabin.front_door.is_open:
		_rolled = true
		slack = not _cabin.front_door.is_locked and TimeManager.day >= int(_cfgf("unlocked_from_day", 4)) and GameState.slot >= 0 and _rng.randf() < _cfgf("unlocked_chance", 0.2)
	if not armed and active == "" and far and (_cabin.front_door.is_open or slack):
		armed = true
		unlocked = slack
		away_since = TimeManager.get_total_hours()
		print("[Haustür] offen gelassen, Spieler weit weg (Tag %d)" % TimeManager.day)
	# Zurück: Überraschung anlegen, bevor die Hütte in Sicht ist
	if armed and flat < _cfgf("apply_distance", 70.0):
		armed = false
		if TimeManager.get_total_hours() - away_since >= _cfgf("min_hours", 1.5):
			apply(pick())
			if unlocked:
				_cabin.front_door.set_open(true, true)   # nur angelehnt, als er heimkommt
	# Beim Betreten: der Gedanke
	if active != "" and not told and Cabin.is_inside(to_local(pl.global_position)):
		told = true
		_on_entered()
	# Diebesgut gefunden: Spuren verblassen
	if not stolen.is_empty():
		var stash := get_node_or_null("Stolen")
		var p := stash.get_child(0) as ItemPickup if stash and stash.get_child_count() > 0 else null
		if p == null or p.amount <= 0:
			stolen = {}
			if active == "theft":
				clean(true)
	# Kälte: schmilzt, sobald der Ofen wieder brennt
	if active == "cold" and told:
		var fire := _cabin.get_node_or_null("Fireplace") as Fireplace
		if fire and fire.hours_left() > 0.5:
			clean(true)


## Welche Überraschung? Gewichtet, nie dieselbe zweimal hintereinander, nur was gerade möglich ist.
func pick() -> String:
	var options: Array[String] = []
	var weights: Array[float] = []
	for kind: String in (cfg.get("kinds", {}) as Dictionary):
		if kind == last or not possible(kind):
			continue
		options.append(kind)
		weights.append(float(_kind_cfg(kind).get("weight", 1)))
	if options.is_empty():
		return "ransack"
	return options[_rng.rand_weighted(PackedFloat32Array(weights))]


func possible(kind: String) -> bool:
	if unlocked and not kind in ["ransack", "theft", "sleeper", "gift"]:
		return false
	match kind:
		"growth":
			return WorldState.source_alive
		"theft":
			return _theft_source() != ""
		"cold":
			return WorldState.snow > 0.1 or WorldState.weather == "snow"
	return true


## Legt die Überraschung an (Tests rufen das auch direkt).
func apply(kind: String) -> void:
	clean(false)
	active = kind
	last = kind
	told = false
	vis_seed = _rng.randi_range(1, 99999)
	match kind:
		"theft":
			_steal()
		"cold":
			var fire := _cabin.get_node_or_null("Fireplace") as Fireplace
			if fire:
				fire.burn_until = TimeManager.get_total_hours()
		"inside":
			_cabin.front_door.set_open(false, true)
	_rebuild()
	print("[Haustür] Überraschung: %s" % kind)


func _on_entered() -> void:
	var kc := _kind_cfg(active)
	var text := String(kc.get("text", ""))
	if active == "theft":
		if String(stolen.get("item", "")) == "wood":
			text = String(kc.get("text_wood", text))
		else:
			text = text % ("%d× %s" % [int(stolen.get("amount", 1)), Inventory.display_name(String(stolen.get("item", "")))])
	if unlocked:
		text = text.replace("Ich hab die Tür offen gelassen.", "Die Tür war zu. Aber nicht abgeschlossen.")
	EventBus.notify(text, 6.0)
	EventBus.fear_spike.emit(_cfgf("fear", 0.35))
	Tasks.flag("home_intruded")
	if active == "inside":
		_attic_steps()
		active = ""   # nichts liegt herum


## Schritte auf dem Dachboden, quer über die Hütte, dann ein dumpfer Schlag.
func _attic_steps() -> void:
	var scene := get_tree().current_scene
	for k in 7:
		var t := get_tree().create_timer(1.2 + k * 0.55)
		var x := lerpf(-3.0, 3.5, k / 6.0)
		t.timeout.connect(func() -> void:
			if is_instance_valid(scene):
				SoundBank.play_at(scene, "roof_steps", to_global(Vector3(x, Cabin.WALL_TOP + 0.6, -0.5)), -6.0))
	var thud := get_tree().create_timer(5.6)
	thud.timeout.connect(func() -> void:
		if is_instance_valid(scene):
			SoundBank.play_at(scene, "thud", to_global(Vector3(3.5, Cabin.WALL_TOP + 0.6, -0.5)), -2.0)
			EventBus.fear_spike.emit(0.2))


## Räumt alles weg (Aufräumen, Wucherung zerschlagen, Schnee geschmolzen).
func clean(fade: bool = false) -> void:
	if _vis and is_instance_valid(_vis):
		if fade:
			var v := _vis
			var tw := v.create_tween()
			tw.tween_property(v, "scale", Vector3(1, 0.02, 1), 1.5)
			tw.tween_callback(v.queue_free)
		else:
			remove_child(_vis)
			_vis.queue_free()
	_vis = null
	active = ""
	_flat_blanket()


## Die glatte Bettdecke liegt nur da, wenn sie niemand zerwühlt hat.
func _flat_blanket() -> void:
	var flat := _cabin.get_node_or_null("Bed/Blanket") as Node3D if _cabin else null
	if flat:
		flat.visible = active != "sleeper"


# --- Diebstahl ----------------------------------------------------------------------------------

## Was lässt sich stehlen? Truhe (größter Vorrat, kein Einzelstück) oder Holzlager.
func _theft_source() -> String:
	var chest := _cabin.get_node_or_null("StorageChest") as StorageChest
	if chest:
		var best := ""
		var best_n := 0
		for id: String in chest.items:
			var it := DataDB.item(id)
			if int(it.get("stack", 2)) <= 1:
				continue
			if int(chest.items[id]) > best_n:
				best = id
				best_n = int(chest.items[id])
		if best != "":
			return best
	var store := _cabin.get_node_or_null("WoodStore") as WoodStore
	if store and store.count > 0:
		return "wood"
	return ""


func _steal() -> void:
	var id := _theft_source()
	var n := 0
	if id == "wood":
		var store := _cabin.get_node_or_null("WoodStore") as WoodStore
		n = store.count
		store.count = 0
		store.set_state({"count": 0})
	elif id != "":
		var chest := _cabin.get_node_or_null("StorageChest") as StorageChest
		n = clampi(int(ceil(int(chest.items[id]) * 0.5)), 1, 8)
		chest.items[id] = int(chest.items[id]) - n
		if int(chest.items[id]) <= 0:
			chest.items.erase(id)
	if n <= 0:
		return
	var d := _cfg_range("stolen_distance", Vector2(45, 75))
	var a := _rng.randf_range(-PI * 0.75, PI * 0.75)   # nicht nach Süden zur Zufahrt
	var p := Vector2(sin(a), -cos(a)) * _rng.randf_range(d.x, d.y)
	stolen = {"item": id, "amount": n, "pos": [p.x, 0.0, p.y]}


func _cfg_range(key: String, def: Vector2) -> Vector2:
	var a: Array = cfg.get(key, [def.x, def.y])
	return Vector2(float(a[0]), float(a[1]))


# --- Aussehen -------------------------------------------------------------------------------------

func _rebuild() -> void:
	if _vis and is_instance_valid(_vis):
		remove_child(_vis)
		_vis.queue_free()
	_vis = null
	_build_stolen()
	_flat_blanket()
	if active == "" or active == "inside":
		return
	_vis = Node3D.new()
	_vis.name = "Visuals"
	add_child(_vis)
	var r := RandomNumberGenerator.new()
	r.seed = vis_seed
	match active:
		"ransack":
			_ransack(r)
		"growth":
			_growth(r)
		"theft":
			_drag_marks(r)
		"sleeper":
			_sleeper(r)
		"gift":
			_gift(r)
		"cold":
			_snow_drift(r)


## Das Gestohlene liegt im Wald (eigener Knoten mit festem Namen – Fund gehört zum Spielstand).
func _build_stolen() -> void:
	var old := get_node_or_null("Stolen")
	if old:
		remove_child(old)
		old.queue_free()
	if stolen.is_empty():
		return
	var at: Array = stolen.get("pos", [0, 0, 0])
	var gx := float(at[0])
	var gz := float(at[2])
	var holder := Node3D.new()
	holder.name = "Stolen"
	add_child(holder)
	var id := String(stolen.get("item", "food"))
	var look := "logs" if id == "wood" else ("cans" if id == "food" else ("bottles" if id.contains("water") else "crate"))
	var p := PlaceKit.loot(holder, "Stash%d" % int(absf(gx) * 10.0 + absf(gz)), id, int(stolen.get("amount", 1)),
			Vector3(gx, Terrain.height_at(gx, gz) - global_position.y, gz), look, int(stolen.get("amount", 1)))
	var _u := p


func _floor() -> float:
	return Cabin.FLOOR_Y


static func _dark(c: Color, rough: float = 0.9) -> StandardMaterial3D:
	return PlaceDetail.col(c, rough)


## Schlammige Abdrücke von a nach b (Hütten-Koordinaten, auf dem Boden y).
func _prints(a: Vector2, b: Vector2, y: float, mat: Material, step: float = 0.38) -> void:
	var d := b - a
	var n := int(d.length() / step)
	var dir := d.normalized()
	for k in n:
		var c := a + dir * (k * step) + dir.orthogonal() * (0.1 if k % 2 == 0 else -0.1)
		var yy := y if y > -100.0 else Terrain.height_at(c.x, c.y) - global_position.y
		BuildKit.box(_vis, Vector3(0.11, 0.004, 0.27), Vector3(c.x, yy + 0.006, c.y), mat, false, Vector3(0, rad_to_deg(atan2(dir.x, dir.y)), 0))


func _mess_point(pos: Vector3, prompt: String) -> void:
	var m := Mess.new()
	m.name = "Mess"
	m.owner_node = self
	m.prompt = prompt
	m.position = pos
	_vis.add_child(m)


func _ransack(r: RandomNumberGenerator) -> void:
	var y := _floor()
	var mud := _dark(Color(0.16, 0.12, 0.08))
	_prints(Vector2(-3.2, 4.8), Vector2(-2.6, 1.0), y, mud)
	_prints(Vector2(-2.6, 1.0), Vector2(-0.8, 3.6), y, mud)
	PlaceDetail.litter(_vis, Vector3(-2.4, y, 2.6), 1.9, vis_seed, 26, ["paper", "paper", "leaf"], func(_x: float, _z: float) -> float: return y + 0.004)
	# Scherben unter dem Esstisch
	var plate := _dark(Color(0.86, 0.82, 0.74), 0.6)
	for k in 9:
		var s := Node3D.new()
		s.position = Vector3(-0.4 + r.randf_range(-0.6, 0.6), y + 0.006, 3.3 + r.randf_range(-0.4, 0.4))
		s.rotation_degrees = Vector3(-90, r.randf() * 360.0, 0)
		_vis.add_child(s)
		HandKit.extrude(s, PackedVector2Array([Vector2(0, 0), Vector2(r.randf_range(0.05, 0.1), 0), Vector2(0.02, r.randf_range(0.05, 0.09))]), 0.004, plate)
	# Bücher auf dem Boden, aufgeschlagen
	for k in 4:
		var bp := Vector3(-3.4 + k * 0.35, y + 0.02, 0.9 + r.randf_range(-0.2, 0.2))
		BuildKit.box(_vis, Vector3(0.22, 0.03, 0.3), bp, _dark(Color(0.3 + k * 0.1, 0.15, 0.1), 0.7), false, Vector3(0, r.randf() * 180.0, r.randf_range(-6, 6)))
		BuildKit.box(_vis, Vector3(0.2, 0.004, 0.28), bp + Vector3(0, 0.018, 0), PlaceKit.mat("paper"), false, Vector3(0, r.randf() * 180.0, 0))
	# Kissenfüllung vor dem Sofa
	var fluff := _dark(Color(0.92, 0.9, 0.86), 1.0)
	for k in 14:
		BuildKit.sphere(_vis, r.randf_range(0.03, 0.07), Vector3(-2.0 + r.randf_range(-0.5, 0.5), y + 0.03, 1.75 + r.randf_range(-0.8, 0.8)), fluff, Vector3(1.3, 0.6, 1.0), 6)
	BuildKit.box(_vis, Vector3(0.45, 0.1, 0.4), Vector3(-1.75, y + 0.05, 2.4), _dark(Color(0.45, 0.32, 0.25), 0.9), false, Vector3(8, 35, 4))
	# umgekippter Eimer, Wasserlache
	BuildKit.cylinder(_vis, 0.14, 0.3, Vector3(-1.2, y + 0.14, 0.6), PlaceKit.mat("metal"), false, Vector3(0, 30, 90), 0.12, 12)
	BuildKit.cylinder(_vis, 0.5, 0.003, Vector3(-1.4, y + 0.004, 0.8), PlaceDetail.col(Color(0.2, 0.22, 0.25, 1.0), 0.1, 0.0), false, Vector3.ZERO, -1.0, 16)
	# tiefe Krallenkratzer in den Dielen
	_claws(Vector3(-2.9, y + 0.003, 3.4), 30.0)
	_claws(Vector3(-1.2, y + 0.003, 1.6), -50.0)
	_mess_point(Vector3(-2.4, y, 2.6), String(_kind_cfg("ransack").get("prompt", "[E] Aufräumen")))


func _claws(at: Vector3, yaw: float) -> void:
	var dark := _dark(Color(0.05, 0.04, 0.03))
	var light := _dark(Color(0.75, 0.62, 0.45))
	for k in 4:
		var p := at + Vector3(k * 0.045, 0, 0).rotated(Vector3.UP, deg_to_rad(yaw))
		BuildKit.box(_vis, Vector3(0.012, 0.003, 0.5), p, dark, false, Vector3(0, yaw, 0))
		BuildKit.box(_vis, Vector3(0.004, 0.0035, 0.48), p + Vector3(0.008, 0, 0), light, false, Vector3(0, yaw, 0))


func _growth(_r: RandomNumberGenerator) -> void:
	var y := _floor()
	var g := HouseGrowth.new()
	g.name = "HouseGrowth"
	g.owner_node = self
	g.position = Vector3(-2.1, y, 3.3)
	_vis.add_child(g)
	# Fäden von der Schwelle her
	var vein := BuildKit.color_mat(Color(0.3, 0.28, 0.31), 0.3, 0.1)
	var glow := BuildKit.emissive_mat(Color(0.75, 0.55, 1.0), 1.0)
	for k in 6:
		var a := Vector3(-3.5 + (k - 2.5) * 0.18, y + 0.02, 4.7)
		var b := g.position + Vector3((k - 2.5) * 0.15, 0.02, 0.25)
		var mid := (a + b) * 0.5 + Vector3((k % 3 - 1) * 0.3, 0.0, 0.0)
		HandKit.tube(_vis, PackedVector3Array([a, mid, b]), 0.022, glow if k % 3 == 0 else vein, 4)
	for k in 4:
		var w := Vector3(-4.1 + k * 0.15, y, 4.25)
		HandKit.tube(_vis, PackedVector3Array([w + Vector3(0, 0.02, 0), w + Vector3(0.05, 0.6 + k * 0.2, 0), w + Vector3(-0.05, 1.1 + k * 0.25, 0)]), 0.018, vein, 4)


func _drag_marks(r: RandomNumberGenerator) -> void:
	if stolen.is_empty():
		return
	var y := _floor()
	var mud := _dark(Color(0.14, 0.11, 0.08))
	var chest := _cabin.get_node_or_null("StorageChest") as Node3D
	var from := Vector2(chest.position.x, chest.position.z + 0.5) if chest and String(stolen.get("item", "")) != "wood" else Vector2(2.0, 0.0)
	var door := Vector2(-3.0, 4.2)
	for pair: Array in [[from, Vector2(0.5, 3.6)], [Vector2(0.5, 3.6), door]]:
		var a: Vector2 = pair[0]
		var b: Vector2 = pair[1]
		for s: float in [-0.12, 0.12]:
			var n := (b - a).normalized().orthogonal() * s
			var pa := Vector3(a.x + n.x, y + 0.004, a.y + n.y)
			var pb := Vector3(b.x + n.x, y + 0.004, b.y + n.y)
			BuildKit.beam_between(_vis, pa, pb, 0.03, mud)
	# draußen weiter bis zum Fund
	var at: Array = stolen.get("pos", [0, 0, 0])
	var target := Vector2(float(at[0]), float(at[2]))
	var start := Vector2(-3.0, 6.0)
	var d := target - start
	var steps := int(d.length() / 1.6)
	for k in steps:
		var c := start + d * (float(k) / steps) + d.normalized().orthogonal() * sin(k * 0.7) * 0.6
		var gy := Terrain.height_at(c.x, c.y) - global_position.y
		BuildKit.box(_vis, Vector3(0.35, 0.01, 1.1), Vector3(c.x, gy + 0.02, c.y), mud, false, Vector3(0, rad_to_deg(atan2(d.x, d.y)) + r.randf_range(-12, 12), 0))


## Umrisse aus Ellipsen: [Mitte x, Mitte y, Halbachse x, Halbachse y, Drehung in Grad], alles 0..1 des Rechtecks, y = 0 am Kopfende
const BODY := [[0.5, 0.15, 0.085, 0.062, 0.0], [0.5, 0.24, 0.05, 0.05, 0.0], [0.5, 0.35, 0.17, 0.12, 0.0], [0.5, 0.49, 0.125, 0.1, 0.0],
	[0.27, 0.43, 0.045, 0.17, -14.0], [0.73, 0.42, 0.045, 0.17, 11.0], [0.2, 0.62, 0.035, 0.07, 6.0], [0.78, 0.61, 0.035, 0.07, -8.0],
	[0.42, 0.69, 0.062, 0.18, -4.0], [0.59, 0.69, 0.062, 0.18, 5.0], [0.39, 0.89, 0.045, 0.09, 0.0], [0.63, 0.88, 0.045, 0.09, 0.0]]
const FOOT := [[0.5, 0.84, 0.2, 0.11, 0.0], [0.56, 0.6, 0.15, 0.2, 0.0], [0.48, 0.37, 0.26, 0.15, 0.0], [0.24, 0.16, 0.075, 0.1, -12.0],
	[0.44, 0.11, 0.06, 0.09, -3.0], [0.62, 0.14, 0.055, 0.08, 6.0], [0.77, 0.21, 0.05, 0.065, 14.0]]
static var _shapes: Dictionary = {}


static func _shape_tex(shape: Array) -> ImageTexture:
	if _shapes.has(shape):
		return _shapes[shape]
	var w := 96
	var h := 192
	var img := Image.create(w, h, true, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = 7
	n.frequency = 0.05
	for y in h:
		for x in w:
			var v := 0.0
			for e: Array in shape:
				var q := Vector2((x + 0.5) / w - float(e[0]), (y + 0.5) / h - float(e[1])).rotated(-deg_to_rad(float(e[4])))
				v = maxf(v, 1.0 - Vector2(q.x / float(e[2]), q.y / float(e[3])).length())
			# fleckiger, weicher Rand
			img.set_pixel(x, y, Color(1, 1, 1, smoothstep(-0.12, 0.3, v + n.get_noise_2d(x, y) * 0.22 - 0.05) if v > 0.0 else 0.0))
	img.generate_mipmaps()
	_shapes[shape] = ImageTexture.create_from_image(img)
	return _shapes[shape]


## Flacher Fleck mit weichem Umriss (Nässe, Schlamm). Negative Breite = gespiegelt.
static func _smear(p: Node3D, at: Vector3, size: Vector2, color: Color, rough: float, shape: Array, yaw: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.albedo_texture = _shape_tex(shape)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = rough
	m.uv1_scale.x = signf(size.x)
	var mi := MeshInstance3D.new()
	mi.name = "Smear%d" % p.get_child_count()
	var pm := PlaneMesh.new()
	pm.size = Vector2(absf(size.x), size.y)
	mi.mesh = pm
	mi.material_override = m
	mi.position = at
	mi.rotation_degrees.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)


func _sleeper(r: RandomNumberGenerator) -> void:
	var y := _floor()
	var bed := _cabin.get_node_or_null("Bed") as Node3D
	var b := Node3D.new()
	b.name = "BedMess"
	b.transform = bed.transform if bed else Transform3D(Basis(), Vector3(-5.82, y, -4.32))
	_vis.add_child(b)
	var W := Bed.WIDTH
	var L := Bed.LENGTH
	# Abdruck (Bett-Koordinaten: Kopfende z = 0): dunkel, nass, länger als das Bett
	# 27.12.: weicher Umriss eines Körpers statt eines Rechtecks – Arme und Beine zu lang, die Füße reichen bis ans Bettende
	_smear(b, Vector3(W * 0.5 + 0.1, 0.505, L * 0.5 + 0.02), Vector2(1.15, L - 0.12), Color(0.09, 0.08, 0.08, 0.72), 0.2, BODY, -4.0)
	# zurückgeschlagene, zerwühlte Decke am Fußende (Christians Modell, 27.12.)
	var duvet := Node3D.new()
	duvet.name = "MessyDuvet"
	duvet.position = Vector3(W * 0.5 - 0.02, 0.49, L - 0.72)
	duvet.rotation_degrees.y = r.randf_range(-9.0, 9.0)
	duvet.scale = Vector3(1.0, 1.35, 1.0)
	b.add_child(duvet)
	VehicleModel.build(duvet, "messy_duvet", false)
	# lange Kratzer am Kopfteil, Schlamm auf dem Boden neben dem Bett
	for k in 4:
		BuildKit.box(b, Vector3(0.012, 0.45, 0.004), Vector3(W * 0.5 - 0.1 + k * 0.05, 0.75, -0.045), _dark(Color(0.85, 0.72, 0.55)), false, Vector3(0, 0, 8))
	for k in 7:
		var lp := Vector3(W + 0.35 + (0.08 if k % 2 == 0 else -0.08), 0.006, L - 0.2 - k * 0.32)
		_smear(b, lp, Vector2(0.17 if k % 2 == 0 else -0.17, 0.36), Color(0.13, 0.095, 0.06, 0.9), 0.85, FOOT, r.randf_range(-10.0, 10.0))
	_mess_point(b.transform * Vector3(W + 0.6, 0.0, 1.0), String(_kind_cfg("sleeper").get("prompt", "[E] Bett abziehen")))


func _gift(r: RandomNumberGenerator) -> void:
	var top := Vector3(-3.95, _floor() + 0.44, 1.75)
	var stone := PlaceKit.mat("stone")
	for k in 9:
		var a := TAU * k / 9.0
		BuildKit.sphere(_vis, r.randf_range(0.025, 0.04), top + Vector3(cos(a) * 0.17, 0.02, sin(a) * 0.32), stone, Vector3(1.2, 0.7, 1.0), 6)
	# der Vogel ohne Augen: aufhebbarer Fund
	var p := ItemPickup.new()
	p.name = "GiftBird"
	p.item_id = "blind_bird"
	p.amount = 1
	p.collider_size = Vector3(0.3, 0.15, 0.3)
	p.collider_offset = Vector3(0, 0.07, 0)
	p.position = top
	_vis.add_child(p)
	var v := Node3D.new()
	p.add_child(v)
	var black := _dark(Color(0.04, 0.04, 0.05), 0.5)
	BuildKit.sphere(v, 0.09, Vector3(0, 0.05, 0), black, Vector3(0.8, 0.6, 1.4), 8)
	BuildKit.sphere(v, 0.05, Vector3(0, 0.08, 0.12), black, Vector3.ONE, 8)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(v, Vector3(0.22, 0.01, 0.12), Vector3(s * 0.13, 0.04, -0.01), black, false, Vector3(0, s * 20.0, s * 10.0))
		BuildKit.sphere(v, 0.012, Vector3(s * 0.025, 0.09, 0.155), _dark(Color(0.35, 0.05, 0.05), 0.3), Vector3.ONE, 6)
	p.visuals.append(v)
	_mess_point(top + Vector3(0, -0.44, -0.45), String(_kind_cfg("gift").get("prompt", "[E] Steine wegräumen")))


func _snow_drift(r: RandomNumberGenerator) -> void:
	var y := _floor()
	var snow := PlaceDetail.col(Color(0.92, 0.94, 0.98), 0.85)
	for k in 16:
		var t := r.randf()
		var p := Vector3(-3.5 + r.randf_range(-0.6, 0.6) * (1.0 - t * 0.5), y, 4.2 - t * 2.4)
		var s := lerpf(0.55, 0.2, t) * r.randf_range(0.7, 1.2)
		BuildKit.sphere(_vis, s, p, snow, Vector3(1.6, 0.22, 1.2), 10)


# --- Spielstand -----------------------------------------------------------------------------------

func persist_key() -> String:
	return str(get_path())


func get_state() -> Dictionary:
	return {"armed": armed, "away_since": away_since, "active": active, "unlocked": unlocked, "told": told, "last": last, "seed": vis_seed, "stolen": stolen.duplicate(true)}


func set_state(s: Dictionary) -> void:
	armed = bool(s.get("armed", false))
	unlocked = bool(s.get("unlocked", false))
	away_since = float(s.get("away_since", 0.0))
	active = String(s.get("active", ""))
	told = bool(s.get("told", false))
	last = String(s.get("last", ""))
	vis_seed = int(s.get("seed", 1))
	stolen = (s.get("stolen", {}) as Dictionary).duplicate(true)
	if is_inside_tree():
		_rebuild()


## [E]-Stelle zum Aufräumen.
class Mess extends Interactable:
	var owner_node: HomeIntrusion
	var prompt: String = "[E] Aufräumen"

	func _ready() -> void:
		var area := Area3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.6, 1.0, 1.6)
		cs.shape = sh
		cs.position = Vector3(0, 0.5, 0)
		area.add_child(cs)
		add_child(area)

	func get_prompt(_p: Node) -> String:
		return prompt

	func interact(_p: Node) -> void:
		SoundBank.play_at(get_tree().current_scene, "rustle", global_position + Vector3(0, 0.5, 0), -4.0)
		owner_node.clean(true)


## Wucherung in der Stube: drei Axthiebe, zerfällt in Klumpen (wie die Wucherungen draußen).
class HouseGrowth extends Interactable:
	var owner_node: HomeIntrusion
	var hp: int = 3
	var _model: Node3D

	func _ready() -> void:
		add_to_group("axe_target")
		if OrganismNode.Patch.has_model():
			_model = VehicleModel.build(self, "growth")
			_model.scale = Vector3(0.85, 0.75, 0.85)
		else:
			_model = Node3D.new()
			add_child(_model)
			BuildKit.sphere(_model, 0.5, Vector3(0, 0.15, 0), BuildKit.color_mat(Color(0.35, 0.25, 0.35), 0.3), Vector3(1.4, 0.5, 1.2), 12)
		var light := OmniLight3D.new()
		light.light_color = Color(0.7, 0.5, 1.0)
		light.light_energy = 0.35
		light.omni_range = 3.5
		light.shadow_enabled = false
		light.light_volumetric_fog_energy = 0.0
		light.position = Vector3(0, 0.5, 0)
		add_child(light)
		var area := Area3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.6, 0.7, 1.6)
		cs.shape = sh
		cs.position = Vector3(0, 0.35, 0)
		area.add_child(cs)
		add_child(area)

	func get_prompt(_p: Node) -> String:
		if Inventory.equipped() == "axe":
			return "[Linksklick] Wucherung weghacken"
		return "Wucherung – mit der Axt entfernen"

	func axe_hit(p: Node) -> void:
		hp -= 1
		var fx_parent := owner_node.get_parent()
		SoundBank.play_at(fx_parent, "chop", global_position + Vector3(0, 0.3, 0), -4.0)
		var at := OrganismNode.hit_point(self, p, 0.25)
		Fx.burst(fx_parent, at, "growth", at - global_position + Vector3(0, 0.5, 0))
		Fx.burst(fx_parent, at, "growth_glow", Vector3.UP)
		Fx.burst(fx_parent, at, "spores", Vector3.UP, 0.6)
		var k := 0.78 + 0.07 * float(maxi(hp, 0))
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector3(k * 1.12, k * 0.8, k * 1.12), 0.07)
		tw.tween_property(self, "scale", Vector3.ONE * k, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if hp <= 0:
			var mat: Material = BuildKit.color_mat(Color(0.3, 0.25, 0.32), 0.3, 0.1)
			for m in find_children("*", "MeshInstance3D", true, false):
				var mm := (m as MeshInstance3D).get_active_material(0)
				if mm:
					mat = mm
					break
			Fx.lumps(fx_parent, global_position + Vector3(0, 0.25, 0), mat, randi_range(5, 7), 0.2, 2.6)
			Fx.burst(fx_parent, global_position + Vector3(0, 0.3, 0), "growth", Vector3.UP, 2.0)
			Fx.burst(fx_parent, global_position + Vector3(0, 0.4, 0), "spores", Vector3.UP, 2.0)
			if randf() < 0.5:
				Inventory.add("organism_sample", 1)
			owner_node.clean(false)
