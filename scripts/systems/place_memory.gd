class_name PlaceMemory
extends Node
## Alte Orte verändern sich (Christian 27.12.2026). Merkt sich, wann man zuletzt an einem Ort war. Kommt man nach Tagen wieder, ist
## manchmal etwas anders: ein gedeckter Tisch, Stühle mit dem Gesicht zur Wand, Striche auf der Tischplatte – so viele, wie man Tage
## fort war. Kein Kommentar. Entsteht nur ungesehen und bleibt, bis man gegangen ist. Werte data/world/place_memory.json,
## freie Stellen data/world/place_spots.json (Werkzeug scenes/dev/place_spots.tscn).

const PATH := "res://data/world/place_memory.json"
const SPOTS := "res://data/world/place_spots.json"

static var current: PlaceMemory
static var _data: Dictionary = {}
static var _spots: Dictionary = {}

var auto := true
var last: Dictionary = {}       ## Ort → Spielstunde, zu der man zuletzt dort war
var rolled: Dictionary = {}     ## Ort → für diesen Besuch schon gewürfelt (= last)
var active: Dictionary = {}     ## Ort → {kind, seed, days, seen, taken}
var history: Array = []
var nodes: Dictionary = {}      ## Ort → {root, point, …}
var _t := 0.0
var _rng := RandomNumberGenerator.new()


static func data() -> Dictionary:
	if _data.is_empty():
		_data = DataDB.load_json(PATH)
	return _data


static func spots(id: String) -> Dictionary:
	if _spots.is_empty():
		_spots = DataDB.load_json(SPOTS)
	return _spots.get(id, {})


func persist_key() -> String:
	return "place_memory"


func get_state() -> Dictionary:
	return {"last": last.duplicate(), "rolled": rolled.duplicate(), "active": active.duplicate(true), "history": history.duplicate()}


func set_state(s: Dictionary) -> void:
	for id: String in nodes.keys():
		_drop(id)
	last = (s.get("last", {}) as Dictionary).duplicate()
	rolled = (s.get("rolled", {}) as Dictionary).duplicate()
	active = (s.get("active", {}) as Dictionary).duplicate(true)
	history = (s.get("history", []) as Array).duplicate()


func _ready() -> void:
	name = "PlaceMemory"
	current = self
	add_to_group("persistent")
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night-test") or a.begins_with("--walk-test") or a.begins_with("--screenshot-tour"):
			auto = false
	GameState.restore(self)


func _exit_tree() -> void:
	if current == self:
		current = null


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _sees(p: Vector3) -> bool:
	return Unease.current != null and Unease.current.sees(p, 160.0)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	if auto and GameState.in_game():
		check(0.25)


## Ein Takt (Tests rufen ihn selbst auf).
func check(dt: float) -> void:
	var pl := _player()
	if pl == null or not pl.is_inside_tree():
		return
	var now := TimeManager.get_total_hours()
	var at := Vector2(pl.global_position.x, pl.global_position.z)
	var all := WorldMap.places()
	for id: String in all:
		if id in data().get("skip", []):
			continue
		var d := (all[id]["pos"] as Vector2).distance_to(at)
		var r := maxf(float(all[id]["clear"]) * 0.8, 16.0) + 6.0
		if d < r:
			last[id] = now
			if active.has(id):
				active[id]["seen"] = true
				rolled[id] = now
		elif active.has(id) and d > maxf(float(data().get("gone_m", 175.0)), r + 40.0):
			if nodes.has(id) and not _sees(nodes[id]["point"]):
				_drop(id)
			if bool(active[id].get("seen", false)) and not nodes.has(id):
				active.erase(id)   # man war da und ist gegangen: beim nächsten Mal ist es wieder fort
				if DayEncounters.current and not TimeManager.is_night() and _rng.randf() < float(data().get("return_figure_chance", 0.15)):
					DayEncounters.current.follow_later()
		elif d < maxf(float(data().get("build_m", 150.0)), r + 25.0) and d > r + 8.0 and not active.has(id):
			_maybe(id, now)
		if active.has(id) and not nodes.has(id) and d < maxf(float(data().get("build_m", 150.0)), r + 25.0):
			_build(id)
		if nodes.has(id):
			_tick(id, dt, pl)


func _maybe(id: String, now: float) -> void:
	if not last.has(id):
		# Spielstände von früher: besucht, aber Zeit unbekannt
		if not Tasks.flags.has("visit_" + id):
			return
		last[id] = now - 72.0
	if float(rolled.get(id, -1.0)) == float(last[id]) or now - float(last[id]) < float(data().get("min_days", 2.0)) * 24.0:
		return
	rolled[id] = last[id]
	if _rng.randf() < float(data().get("chance", 0.75)):
		change(id)


## Was ginge an diesem Ort?
func options(id: String) -> Dictionary:
	var sp := spots(id)
	var out := {}
	var kinds: Dictionary = data().get("kinds", {})
	var recent := history.slice(maxi(history.size() - int(data().get("no_repeat", 4)), 0))
	for k: String in kinds:
		var c: Dictionary = kinds[k]
		if k in recent or _fitting(sp, c).is_empty():
			continue
		if bool(c.get("snow", false)) and WorldState.snow < WorldState.config.track_min_snow:
			continue
		out[k] = float(c.get("weight", 1.0))
	return out


func _fitting(sp: Dictionary, c: Dictionary) -> Array:
	var list: Array = sp.get(String(c["need"]), [])
	if not c.has("min_size"):
		return list
	var m: Array = c["min_size"]
	return list.filter(func(e: Array) -> bool: return float(e[4]) >= float(m[0]) and float(e[5]) >= float(m[1]))


## Legt fest, was an diesem Ort anders ist. kind leer = würfeln.
func change(id: String, kind: String = "") -> String:
	if kind == "":
		var pool := options(id)
		var total := 0.0
		for k: String in pool:
			total += float(pool[k])
		var r := _rng.randf() * total
		for k: String in pool:
			r -= float(pool[k])
			if r <= 0.0:
				kind = k
				break
	if kind == "":
		return ""
	var days := int((TimeManager.get_total_hours() - float(last.get(id, TimeManager.get_total_hours() - 72.0))) / 24.0)
	active[id] = {"kind": kind, "seed": _rng.randi() % 1000000, "days": maxi(days, 1), "seen": false, "taken": false}
	history.append(kind)
	if history.size() > 8:
		history.pop_front()
	print("[Alte Orte] %s: %s (nach %d Tagen)" % [id, kind, days])
	return kind


func _drop(id: String) -> void:
	var n := nodes[id]["root"] as Node3D
	if is_instance_valid(n):
		n.queue_free()
	nodes.erase(id)


# --- Bauen ------------------------------------------------------------------------------------------------

func _build(id: String, place: Node3D = null) -> void:
	var a: Dictionary = active[id]
	var kind := String(a["kind"])
	var c: Dictionary = (data().get("kinds", {}) as Dictionary).get(kind, {})
	if place == null:
		place = get_tree().current_scene.get_node_or_null("Places/" + id) as Node3D
	var list := _fitting(spots(id), c) if not c.is_empty() else []
	if place == null or list.is_empty():
		active.erase(id)
		return
	var r := RandomNumberGenerator.new()
	r.seed = int(a["seed"])
	var e: Array = list[r.randi() % list.size()]
	var at := place.to_global(Vector3(e[0], e[1], e[2]))
	if _sees(at + Vector3(0, 0.5, 0)):
		return   # nächster Takt
	var n := Node3D.new()
	n.name = "Changed_" + id
	get_tree().current_scene.add_child(n)
	n.global_position = at
	if e.size() > 3:
		n.global_rotation.y = place.global_rotation.y + float(e[3])
	var info := {"root": n, "point": at + Vector3(0, 0.4, 0), "kind": kind, "seen_t": 0.0, "t": 0.0, "fear": Unease.current.roll_fear() if Unease.current else Vector2.ZERO}
	var solid := false
	match kind:
		"candle": _candles(n, r, float(e[4]))
		"laid": _laid(n, r)
		"tally": _tally(n, r, int(a["days"]))
		"teddy": _teddy(n, r)
		"gift":
			solid = true
			info["fear"] = Vector2.ZERO
			if not bool(a["taken"]):
				var g: Array = data().get("gifts", [["food", 1]])
				var it: Array = g[r.randi() % g.size()]
				info["pick"] = _pickup(n, id, String(it[0]), int(it[1]))
		"wood_gift":
			solid = true
			info["fear"] = Vector2.ZERO
			if not bool(a["taken"]):
				for i in 7:
					PropMeshes.firewood(n, Vector3((i % 4) * 0.13 - 0.2 + (0.06 if i > 3 else 0.0), 0.07 + (0.11 if i > 3 else 0.0), 0), 0.42, 0.06, 0.0, 90.0 + r.randf_range(-5, 5))
				info["pick"] = _pickup(n, id, "wood", 4, Vector3(0.6, 0.3, 0.45))
		"music_box":
			var mb := Node3D.new()
			n.add_child(mb)
			VehicleModel.build(mb, "music_box", false)
			var bs := VehicleModel.size("music_box")
			mb.scale = Vector3.ONE * (0.17 / maxf(maxf(bs.x, bs.y), 0.01))
		"chair_stack":
			for i in r.randi_range(2, 3):
				PlaceDetail.chair(n, Vector3(0, i * 0.47, 0), r.randf_range(-25.0, 25.0) + (180.0 if i % 2 == 1 else 0.0))
		"wall_chairs":
			for w: Array in list:
				var ch := PlaceDetail.chair(n, Vector3.ZERO, 0.0)
				ch.global_position = place.to_global(Vector3(w[0], w[1], w[2]))
				ch.global_rotation.y = place.global_rotation.y + float(w[3])
		"guest":
			var f := Unease.figure()
			n.add_child(f)
			f.global_rotation.y = r.randf() * TAU
			info["point"] = at + Vector3(0, 1.3, 0)
		"chair_ring":
			var cnt := r.randi_range(6, 8)
			for i in cnt:
				var ang := TAU * i / cnt
				PlaceDetail.chair(n, _on(n, cos(ang) * 1.35, sin(ang) * 1.35), 90.0 - rad_to_deg(ang))   # Lehne nach außen
		"scarecrow":
			VehicleModel.build(n, "scarecrow")
			var pp := _player().global_position if _player() else place.global_position
			n.global_rotation.y = atan2(pp.x - at.x, pp.z - at.z)
			info["point"] = at + Vector3(0, 1.2, 0)
		"votives": _votives(n, place, r)
		"stones": _stones(n, r)
		"prints":
			if not _prints(place, at, r):
				n.queue_free()
				active.erase(id)
				return
	if not solid:
		Unease.ghostify(n)
	nodes[id] = info


static func _on(n: Node3D, x: float, z: float) -> Vector3:
	var g := n.to_global(Vector3(x, 0, z))
	return Vector3(x, Terrain.height_at(g.x, g.z) - n.global_position.y, z)


func _pickup(n: Node3D, id: String, item: String, amount: int, size := Vector3(0.24, 0.24, 0.24)) -> ItemPickup:
	var p := ItemPickup.new()
	p.name = "PlaceGift_" + id
	p.item_id = item
	p.amount = amount
	p.collider_size = size
	p.collider_offset = Vector3(0, size.y * 0.5, 0)
	n.add_child(p)
	p.remove_from_group("persistent")
	if item != "wood" and p.find_children("*", "MeshInstance3D", true, false).is_empty():
		# in ein Tuch geschlagen
		BuildKit.box(n, Vector3(0.2, 0.12, 0.16), Vector3(0, 0.06, 0), PlaceDetail.col(Color(0.55, 0.42, 0.33), 0.95), false)
	return p


func _candles(n: Node3D, r: RandomNumberGenerator, width: float) -> void:
	var cnt := 1 if width < 0.3 or r.randf() < 0.5 else r.randi_range(3, 6)
	for i in cnt:
		var off := Vector3.ZERO if cnt == 1 else Vector3(cos(TAU * i / cnt), 0, sin(TAU * i / cnt)) * 0.11
		PlaceDetail.candle(n, off, r.randf_range(0.06, 0.18), true, i == 0)


## Für vier gedeckt, frisch. Niemand da.
func _laid(n: Node3D, r: RandomNumberGenerator) -> void:
	for i in 4:
		var x := -0.24 if i % 2 == 0 else 0.24
		var z := -0.15 if i < 2 else 0.15
		VehicleModel.prop(n, "plate", Vector3(x, 0, z), r.randf() * 360.0)
		VehicleModel.prop(n, "water_glass", Vector3(x + 0.17, 0, z + (0.07 if i < 2 else -0.07)))
	PlaceDetail.candle(n, Vector3.ZERO, 0.14, true, true)


## Eingeritzte Striche, in Fünfergruppen: so viele, wie man Tage fort war.
func _tally(n: Node3D, r: RandomNumberGenerator, days: int) -> void:
	var m := PlaceDetail.col(Color(0.1, 0.07, 0.045), 1.0)
	var cnt := mini(days, 40)
	for i in cnt:
		var g := i / 5
		var x := -0.14 + (g % 4) * 0.085
		var z := -0.09 + (g / 4) * 0.12
		var s: MeshInstance3D
		if i % 5 == 4:
			s = BuildKit.box(n, Vector3(0.075, 0.0016, 0.004), Vector3(x + 0.022, 0.001, z), m, false, Vector3(0, 38.0 + r.randf_range(-5, 5), 0))
		else:
			s = BuildKit.box(n, Vector3(0.004, 0.0016, r.randf_range(0.055, 0.075)), Vector3(x + (i % 5) * 0.015, 0.001, z), m, false, Vector3(0, r.randf_range(-7, 7), 0))
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _teddy(n: Node3D, r: RandomNumberGenerator) -> void:
	var h := Node3D.new()
	h.rotation.y = r.randf() * TAU
	n.add_child(h)
	VehicleModel.build(h, "teddy", false)
	var sz := VehicleModel.size("teddy")
	if sz.y > 0.01:
		h.scale = Vector3.ONE * (0.28 / sz.y)


## Grablichter, eine Reihe von draußen bis an den Ort heran.
func _votives(n: Node3D, place: Node3D, r: RandomNumberGenerator) -> void:
	var to := place.global_position - n.global_position
	to.y = 0.0
	var dir := to.normalized() if to.length() > 0.5 else Vector3.FORWARD
	var cnt := r.randi_range(5, 8)
	for i in cnt:
		var g := n.global_position + dir * (float(i) - cnt * 0.5) * 0.42
		PlaceDetail.votive(n, n.to_local(Vector3(g.x, Terrain.height_at(g.x, g.z), g.z)), i != cnt - 1)   # das letzte ist aus


func _stones(n: Node3D, r: RandomNumberGenerator) -> void:
	var y := 0.0
	var cnt := r.randi_range(6, 10)
	for i in cnt:
		var s := lerpf(0.36, 0.1, float(i) / cnt) * r.randf_range(0.85, 1.15)
		y += s * 0.4
		var p := PropMeshes.pebble(n, s * 0.5, Vector3(r.randf_range(-0.02, 0.02), y, r.randf_range(-0.02, 0.02)), Vector3(0, r.randf() * 360.0, 0))
		p.material_override = PlaceKit.mat("stone")
		y += s * 0.28


## Im Schnee: jemand ging zum Haus hin. Zurück ging niemand.
func _prints(place: Node3D, from: Vector3, r: RandomNumberGenerator) -> bool:
	var st := SnowTracks.current
	if st == null:
		return false
	var dir := place.global_position - from
	dir.y = 0.0
	var len := dir.length()
	dir = dir.normalized()
	var ring: SnowTracks.Ring = st.boots()
	if r.randf() < 0.35 and st.ring_for("creature") != null:
		ring = st.ring_for("creature")
	var cnt := 0
	var left := false
	var d := -10.0
	while d < len - 1.0:
		var g := from + dir * d
		g.y = Terrain.height_at(g.x, g.z)
		d += 0.7
		left = not left
		if get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(g + Vector3(0, 0.5, 0), g + dir * 0.7 + Vector3(0, 0.5, 0))):
			break   # Hauswand
		if SnowTracks.can_print(g):
			st.add_print(ring, g + Vector3(-dir.z, 0, dir.x) * (0.12 if left else -0.12), atan2(-dir.x, -dir.z), 1.0, left, 1.0, 0.2)
			cnt += 1
	return cnt >= 8


# --- Läuft ------------------------------------------------------------------------------------------------

func _tick(id: String, dt: float, pl: Player) -> void:
	var i: Dictionary = nodes[id]
	if not is_instance_valid(i["root"]):
		nodes.erase(id)
		return
	var d := pl.global_position.distance_to(i["point"])
	if i.has("pick") and not is_instance_valid(i["pick"]):
		i.erase("pick")
		active[id]["taken"] = true
		for c in (i["root"] as Node3D).get_children():
			c.queue_free()
	var seen := d < 60.0 and _sees(i["point"])
	if seen:
		i["seen_t"] = float(i["seen_t"]) + dt
		var f: Vector2 = i["fear"]
		if f.x > 0.0 and d < 25.0 and float(i["seen_t"]) > f.y:
			EventBus.fear_spike.emit(f.x)
			i["fear"] = Vector2.ZERO
	var k: Dictionary = data()["kinds"][i["kind"]]
	match String(i["kind"]):
		"guest":
			# steht drinnen; wer näher kommt und einmal nicht hinschaut, findet niemanden
			if not seen and (float(i["seen_t"]) > 0.7 or d < float(k.get("gone_m", 13.0))):
				(i["root"] as Node3D).visible = false
		"music_box":
			i["t"] = float(i["t"]) - dt
			if d > float(k.get("stop_m", 9.0)) and d < 70.0 and float(i["t"]) <= 0.0 and not i.has("done"):
				i["t"] = _rng.randf_range(float(k["every"][0]), float(k["every"][1]))
				SoundBank.play_rec(i["root"], "music_box", i["point"], -4.0, 60.0)
			elif d <= float(k.get("stop_m", 9.0)):
				i["done"] = true
