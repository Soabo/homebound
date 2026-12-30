class_name Keepsakes
extends Node3D
## Erinnerungsstücke an Stefanie, Lena und Ben (Christian 29.12.2026). Zehn Dinge liegen im Haus und an den Orten des einen
## Familiensommers. Aufheben = ein kurzer warmer Augenblick (MemoryMoment), daheim bekommt jedes seinen Platz: Regalbrett im
## Kinderzimmer, Stefanies Sachen auf dem Ofengesims. Bis Story-Phase 3 rücken sie höchstens an einen lieben Platz.
## Ab Phase 4 benutzen die Wesen sie (kein Kommentar!): falsche Sätze, das Lied aus dem leeren Zimmer, ein zweites Stück,
## eines draußen im Hof mit kleinen Spuren, alle im Kreis. Meist ist nichts dabei, manchmal schon – beides fängt gleich an.
## Texte, Stellen und Chancen: data/story/memories.json.

const PATH := "res://data/story/memories.json"
const Y := Cabin.FLOOR_Y
const SHELF := AABB(Vector3(-7.9, Y + 1.39, 0.27), Vector3(1.52, 0.03, 0.19))
const ROOMS := [Vector3(-7.4, Y + 0.6, -1.9), Vector3(1.0, Y + 0.6, -6.4), Vector3(0.0, Y + 3.0, 0.0), Vector3(4.0, Y + 0.6, 2.0), Vector3(-3.5, Y + 0.6, -2.8)]

static var current: Keepsakes
static var _data: Dictionary = {}

var auto := true
var found: Dictionary = {}      ## id → Tag
var where: Dictionary = {}      ## id → "carried" | "home" | "moved" | "yard"
var moved: Dictionary = {}      ## id → [x, y, z, Drehung] (für moved und yard)
var all_seen := false
var history: Array = []
var pieces: Dictionary = {}     ## id → Piece
var twist: Dictionary = {}      ## laufendes Ereignis {kind, …}
var plan: Dictionary = {}       ## {kind, at, until}
var _rolled_day := -1
var _rest: Dictionary = {}      ## id → gefundene Auflage am Fundort (sonst schweben sie nach dem nächsten `refresh`, Christian 30.12.)
var _morning: Array = []        ## [Art, bis Spielstunde] – wartet, bis niemand hinsieht
var _t := 0.0
var _rng := RandomNumberGenerator.new()


static func data() -> Dictionary:
	if _data.is_empty():
		_data = DataDB.load_json(PATH)
	return _data


static func items() -> Dictionary:
	return data().get("items", {})


static func tw() -> Dictionary:
	return data().get("twist", {})


## Kippen sie schon?
static func turned() -> bool:
	return Story.phase >= int(tw().get("from_phase", 4))


func persist_key() -> String:
	return "keepsakes"


func get_state() -> Dictionary:
	return {"found": found.duplicate(), "where": where.duplicate(), "moved": moved.duplicate(true), "all": all_seen, "history": history.duplicate(), "rolled": _rolled_day}


func set_state(s: Dictionary) -> void:
	found = (s.get("found", {}) as Dictionary).duplicate()
	where = (s.get("where", {}) as Dictionary).duplicate()
	moved = (s.get("moved", {}) as Dictionary).duplicate(true)
	all_seen = bool(s.get("all", false))
	history = (s.get("history", []) as Array).duplicate()
	_rolled_day = int(s.get("rolled", -1))
	if is_inside_tree() and not pieces.is_empty():
		refresh()


func _ready() -> void:
	name = "Keepsakes"
	current = self
	add_to_group("persistent")
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night-test") or a.begins_with("--walk-test") or a.begins_with("--screenshot-tour"):
			auto = false
	_build_shelf()
	GameState.restore(self)
	for id: String in items():
		var p := Piece.new()
		p.id = id
		p.owner_node = self
		p.name = "Keep_" + id
		add_child(p)
		p.setup()
		pieces[id] = p
	TimeManager.phase_changed.connect(_on_phase)
	refresh()
	# Fundstellen erst, wenn die festen Körper der Orte stehen: auf die Fläche darunter setzen
	await get_tree().physics_frame
	await get_tree().physics_frame
	if is_inside_tree():
		_settle()


func _exit_tree() -> void:
	if current == self:
		current = null


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _scene() -> Node:
	return get_parent()


func _sees(p: Vector3) -> bool:
	return Unease.current != null and Unease.current.sees(p, 60.0)


# --- Plätze --------------------------------------------------------------------------------------------

func _build_shelf() -> void:
	var wood := BuildKit.tex_mat("planks_h", 0.6, Color(0.95, 0.85, 0.7))
	var c := SHELF.get_center()
	var b := BuildKit.box(self, SHELF.size, c, wood, false)
	b.name = "ShelfBoard"
	for x: float in [-7.75, -6.55]:
		BuildKit.box(self, Vector3(0.03, 0.14, 0.03), Vector3(x, Y + 1.32, SHELF.end.z - 0.02), wood, false).name = "ShelfLeg%d" % int(-x * 10.0)
		BuildKit.box(self, Vector3(0.03, 0.03, 0.15), Vector3(x, Y + 1.375, c.z), wood, false).name = "ShelfArm%d" % int(-x * 10.0)
	for s: Array in [["Shelf", c + Vector3(0, 0.03, 0), Vector3(1.5, 0.3, 0.24), false], ["OvenLedgeSpot", Vector3(-5.05, Y + 1.66, 1.75), Vector3(0.24, 0.24, 1.2), true]]:
		var sp := Spot.new()
		sp.name = s[0]
		sp.owner_node = self
		sp.oven = s[3]
		sp.size = s[2]
		sp.position = s[1]
		add_child(sp)
	# Stefanies Liste vom Sommer: sagt, wo überall etwas liegen geblieben ist
	var n := ResearchNote.new()
	n.name = "HolidayList"
	n.note_id = "urlaubsliste"
	n.hide_paper = true
	n.anchor = Vector3(-7.2, Y + 1.12, 0.38)
	add_child(n)
	var paper := BuildKit.box(self, Vector3(0.17, 0.23, 0.003), Vector3(-7.2, Y + 1.24, 0.425), BuildKit.color_mat(Color(0.88, 0.87, 0.8), 0.9), false, Vector3(0, 0, 3))
	paper.name = "ListPaper"
	for k in 8:
		BuildKit.box(paper, Vector3(0.12 - (k % 3) * 0.015, 0.004, 0.001), Vector3(-0.005, 0.085 - k * 0.022, -0.002), BuildKit.color_mat(Color(0.2, 0.24, 0.45)), false).name = "Line%d" % k


static func home_of(id: String) -> Array:
	var h: Array = items()[id]["home"]
	return [float(h[0]), Y + float(h[1]), float(h[2]), float(h[3])]


static func on_oven(id: String) -> bool:
	return float((items()[id]["home"] as Array)[0]) > -6.0


## Fundort in Weltkoordinaten (INF = Ort nicht da, z. B. in Vorschau-Szenen)
func find_spot(id: String) -> Vector3:
	var it: Dictionary = items()[id]
	var p := Vector3(float(it["pos"][0]), float(it["pos"][1]), float(it["pos"][2]))
	if String(it["where"]) == "house":
		return p
	var place := _scene().get_node_or_null("Places/" + String(it["where"])) as Node3D
	return on_place(place, it) if place else Vector3.INF


## „on“ = Teil des Ortes (Bank), auf dem es liegt; pos gilt dann von dort aus.
static func on_place(place: Node3D, it: Dictionary) -> Vector3:
	var p := Vector3(float(it["pos"][0]), float(it["pos"][1]), float(it["pos"][2]))
	var on := place.find_child(String(it["on"]), true, false) as Node3D if it.has("on") else null
	return (on if on else place).to_global(p)


func _settle() -> void:
	var space := get_world_3d().direct_space_state
	for id: String in pieces:
		if where.has(id):
			continue
		var from := find_spot(id)
		if from == Vector3.INF:
			continue
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 3.5, 0)))
		if not hit.is_empty():
			_rest[id] = (hit["position"] as Vector3) + Vector3(0, float(items()[id].get("lift", 0.0)), 0)   # lift: Tischdecke
			(pieces[id] as Piece).global_position = _rest[id]


func refresh() -> void:
	for id: String in pieces:
		var p := pieces[id] as Piece
		var w := String(where.get(id, ""))
		p.visible = w != "carried"
		p.process_mode = Node.PROCESS_MODE_INHERIT
		match w:
			"":
				var at: Vector3 = _rest.get(id, find_spot(id))
				p.visible = at != Vector3.INF
				if at != Vector3.INF:
					p.position = at
					p.rotation_degrees = Vector3(0, float(absi(id.hash()) % 360), 0)
			"home":
				var h := home_of(id)
				p.position = Vector3(h[0], h[1], h[2])
				p.rotation_degrees = Vector3(0, h[3], 0)
			"moved", "yard":
				var m: Array = moved.get(id, home_of(id))
				p.position = Vector3(float(m[0]), float(m[1]), float(m[2]))
				p.rotation_degrees = Vector3(0, float(m[3]), 0)
		p.stand(w == "home")
		p.enable(p.visible)


func at_home() -> Array:
	return where.keys().filter(func(id: String) -> bool: return where[id] == "home")


func carried(oven: Variant = null) -> Array:
	return where.keys().filter(func(id: String) -> bool: return where[id] == "carried" and (oven == null or on_oven(id) == bool(oven)))


# --- Finden, hinstellen, erinnern ------------------------------------------------------------------------

## Ist gerade etwas hinter einem her? Dann kein Augenblick – der kommt beim Hinstellen.
func in_danger() -> bool:
	var pl := _player()
	if pl == null:
		return true
	if SiegeNight.current != null or pl.fear.level > 0.75:
		return true
	for g in ["creature", "mauler", "seeker", "scurrier", "changeling", "schellenbalg", "collector"]:
		for n in get_tree().get_nodes_in_group(g):
			if n is Node3D and (n as Node3D).global_position.distance_to(pl.global_position) < 35.0:
				return true
	return false


func take(id: String) -> void:
	var first := not found.has(id)
	var from_yard := String(where.get(id, "")) == "yard"
	where[id] = "carried"
	SoundBank.play_ui(self, "pickup", -8.0)
	if first:
		found[id] = TimeManager.day
		Tasks.flag("memory_first")
		if in_danger():
			moved[id] = []   # Augenblick steht noch aus
		else:
			remember(id)
	refresh()
	if from_yard:
		_yard_taken()


func put_home(oven: bool) -> void:
	var ids := carried(oven)
	if ids.is_empty():
		return
	SoundBank.play_at(self, "place", Vector3(-5.05, Y + 1.6, 1.7) if oven else SHELF.get_center(), -6.0)
	var late := ""
	for id: String in ids:
		if moved.has(id) and (moved[id] as Array).is_empty():
			late = id
		moved.erase(id)
		where[id] = "home"
	refresh()
	if at_home().size() >= 5:
		Tasks.flag("memory_five")
	if late != "" and not in_danger():
		remember(late)
	elif at_home().size() == items().size() and not all_seen and not in_danger():
		all_seen = true
		Tasks.flag("memory_all")
		var a: Dictionary = data()["all_moment"]
		_calm(MemoryMoment.play(get_tree(), "all", a["moment"], String(a.get("sound", ""))))


func put_back(id: String) -> void:
	where[id] = "home"
	moved.erase(id)
	refresh()
	SoundBank.play_at(self, "place", (pieces[id] as Piece).global_position, -8.0)


## again = daheim noch einmal: ab Phase 4 endet es manchmal anders.
func remember(id: String, again: bool = false, force_wrong: bool = false) -> MemoryMoment:
	var it: Dictionary = items()[id]
	var lines: Array = (it["moment"] as Array).duplicate()
	var wrong := force_wrong or (again and turned() and _rng.randf() < float(tw().get("wrong_end", 0.35)))
	if wrong:
		lines[lines.size() - 1] = it["wrong_end"]
	var m := MemoryMoment.play(get_tree(), id, lines, String(it.get("sound", "")), wrong)
	if not wrong:
		_calm(m)
	return m


func _calm(m: MemoryMoment) -> void:
	m.finished.connect(func() -> void:
		var pl := _player()
		if pl:   # für einen Moment war alles gut
			pl.fear.spike = 0.0
			pl.fear.level *= 0.4)


func look_text(id: String, force_wrong: bool = false) -> String:
	var it: Dictionary = items()[id]
	if force_wrong or (turned() and _rng.randf() < float(tw().get("wrong_look", 0.3))):
		return String(it["wrong_look"])
	return String(it["look"])


# --- Was sich von selbst tut -----------------------------------------------------------------------------

func _on_phase(is_night: bool) -> void:
	if not auto or not GameState.in_game():
		return
	if is_night:
		roll_night()
	else:
		roll_morning()


func roll_night() -> void:
	if ThreatDirector.peaceful() or not turned() or _rolled_day == TimeManager.day or at_home().is_empty():
		return
	_rolled_day = TimeManager.day
	if _rng.randf() >= float(tw().get("night_chance", 0.65)):
		return
	var h: Array = tw().get("hours", [21.5, 27.5])
	var day0 := TimeManager.get_total_hours() - TimeManager.hour
	plan = {"kind": _pick(tw().get("kinds", {})), "at": day0 + _rng.randf_range(maxf(float(h[0]), TimeManager.hour + 0.3), float(h[1])), "until": day0 + 29.0}


func roll_morning() -> void:
	plan = {}
	_clear_yard_prints()
	if at_home().is_empty():
		return
	var until := TimeManager.get_total_hours() + 5.0
	if turned():
		if _rng.randf() < float(tw().get("morning_chance", 0.4)):
			_morning = [_pick(tw().get("morning_kinds", {})), until]
	elif _rng.randf() < float(tw().get("warm_chance", 0.3)):
		_morning = ["warm", until]


func _pick(pool: Dictionary) -> String:
	var recent := history.slice(maxi(history.size() - int(tw().get("no_repeat", 2)), 0))
	var opts := {}
	var sum := 0.0
	for k: String in pool:
		if k in recent or (k == "circle" and at_home().size() < 4):
			continue
		opts[k] = float(pool[k])
		sum += float(pool[k])
	var r := _rng.randf() * sum
	for k: String in opts:
		r -= float(opts[k])
		if r <= 0.0:
			return k
	return String(opts.keys()[0]) if not opts.is_empty() else ""


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.2
	if auto and GameState.in_game():
		tick(0.2)


## Ein Takt (Tests rufen ihn selbst auf).
func tick(dt: float) -> void:
	var pl := _player()
	if pl == null or GameState.dead or EventBus.sleeping:
		return
	var now := TimeManager.get_total_hours()
	if not _morning.is_empty():
		if now > float(_morning[1]) or String(_morning[0]) == "":
			_morning = []
		elif do_morning(String(_morning[0])):
			_morning = []
	if not twist.is_empty():
		_run(dt, pl)
	elif not plan.is_empty() and now >= float(plan["at"]):
		if now > float(plan["until"]) or String(plan["kind"]) == "":
			plan = {}
		elif Cabin.is_inside(pl.global_position) and SiegeNight.current == null and MemoryMoment.current == null and pl.in_tent == null:
			if start(String(plan["kind"])):
				plan = {}


func _note(kind: String) -> void:
	history.append(kind)
	if history.size() > 6:
		history.pop_front()


## Alle betroffenen Stellen müssen ungesehen sein, sonst später.
func do_morning(kind: String) -> bool:
	var ids := at_home()
	if ids.is_empty():
		return true
	var spots: Dictionary = data()["spots"]
	var pl := _player()
	var eye := pl.global_position if pl else Vector3(0, 90, 0)
	if kind == "circle":
		var c: Array = spots["circle"]
		var mid := Vector3(float(c[0]), Y + float(c[1]), float(c[2]))
		if _sees(mid) or eye.distance_to(mid) < 2.5:
			return false
		for id: String in ids:
			if _sees((pieces[id] as Piece).global_position):
				return false
		for i in ids.size():
			var a := TAU * i / ids.size()
			where[ids[i]] = "moved"
			moved[ids[i]] = [mid.x + cos(a) * float(c[3]), mid.y, mid.z + sin(a) * float(c[3]), rad_to_deg(-a) - 90.0]
	else:
		ids.shuffle()
		var id := String(ids[0])
		var list: Array = (spots[kind] as Array).duplicate()
		list.shuffle()
		var s: Array = list[0]
		var to := Vector3(float(s[0]), Y + float(s[1]), float(s[2]))
		if _sees(to) or _sees((pieces[id] as Piece).global_position) or eye.distance_to(to) < 1.5:
			return false
		where[id] = "moved"
		moved[id] = [to.x, to.y, to.z, float(s[3])]
	_note(kind)
	refresh()
	print("[Erinnerungen] Morgen: ", kind)
	return true


## Beginnt ein nächtliches Ereignis. false = geht gerade nicht (jemand sieht hin), später noch einmal.
func start(kind: String, danger: int = -1) -> bool:
	var pl := _player()
	var ids := at_home()
	if ids.is_empty():
		return true
	ids.shuffle()
	var bad := _rng.randf() < float(tw().get("danger", 0.35)) if danger < 0 else danger == 1
	var tnew := {"kind": kind, "danger": bad, "t": 0.0}
	match kind:
		"song", "child":
			var at := _far_room(pl)
			if at == Vector3.INF:
				return false
			tnew["at"] = at
			if kind == "song":
				var a := AudioStreamPlayer3D.new()
				a.name = "GhostSong"
				a.stream = SoundBank.get_sound("music_box")
				a.volume_db = -7.0
				a.pitch_scale = 0.88
				a.unit_size = 2.6
				a.max_distance = 26.0
				add_child(a)
				a.global_position = at
				a.play()
				tnew["audio"] = a
			else:
				CreatureSounds.play(_scene(), "child", at, -9.0, 1.0, 26.0)
		"steps":
			tnew["at"] = _far_room(pl)
			if tnew["at"] == Vector3.INF:
				return false
			tnew["left"] = _rng.randi_range(7, 11)
			tnew["next"] = 0.0
			tnew["dir"] = ((Vector3(-3.0, 0, 0.5) - (tnew["at"] as Vector3)) * Vector3(1, 0, 1)).normalized()
		"double":
			var list: Array = (data()["spots"]["double"] as Array).duplicate()
			list.shuffle()
			var ok := false
			for s: Array in list:
				var to := Vector3(float(s[0]), Y + float(s[1]), float(s[2]))
				if _sees(to) or pl.global_position.distance_to(to) < 2.5:
					continue
				var d := Piece.new()
				d.id = ids[0]
				d.owner_node = self
				d.twin = true
				d.name = "KeepTwin"
				add_child(d)
				d.setup()
				d.position = to
				d.rotation_degrees.y = float(s[3])
				tnew["node"] = d
				ok = true
				break
			if not ok:
				return false
		"outside":
			var id := String(ids[0])
			var to := _yard_point()
			if to == Vector3.INF or _sees((pieces[id] as Piece).global_position):
				return false
			where[id] = "yard"
			moved[id] = [to.x, to.y, to.z, rad_to_deg(atan2(to.x + 3.0, to.z - 5.0))]
			refresh()
			_yard_prints(to)
			tnew["id"] = id
	twist = tnew
	_note(kind)
	# Der Angstindikator springt nur manchmal an, und erst danach
	if _rng.randf() < 0.35:
		get_tree().create_timer(_rng.randf_range(1.5, 6.0)).timeout.connect(func() -> void: EventBus.fear_spike.emit(0.25))
	print("[Erinnerungen] Nacht: ", kind, " (Gefahr)" if bad else "")
	return true


func _run(dt: float, pl: Player) -> void:
	twist["t"] = float(twist["t"]) + dt
	var t := float(twist["t"])
	match String(twist["kind"]):
		"song":
			var a := twist["audio"] as AudioStreamPlayer3D
			var near := pl.global_position.distance_to(twist["at"]) < 2.9
			if near or t > 55.0 or not a.playing:
				a.queue_free()   # mitten im Takt still
				_end(near)
		"child":
			if t > 5.0 and not twist.has("second"):
				twist["second"] = true
				CreatureSounds.play(_scene(), "child", twist["at"], -13.0, 0.96, 20.0)
			elif t > 40.0 or pl.global_position.distance_to(twist["at"]) < 2.6:
				_end(t <= 40.0)
		"steps":
			twist["next"] = float(twist["next"]) - dt
			if float(twist["next"]) <= 0.0:
				twist["next"] = 0.2
				twist["left"] = int(twist["left"]) - 1
				var at: Vector3 = twist["at"]
				SoundBank.play_at(_scene(), "step_wood", at, -9.0, _rng.randf_range(1.35, 1.5))
				twist["at"] = at + (twist["dir"] as Vector3) * 0.42
				if int(twist["left"]) <= 0:
					SoundBank.play_at(_scene(), "floor_creak", at, -10.0, 1.2)
					_end(true)
		"double":
			var d := twist["node"] as Piece
			if not is_instance_valid(d) or d.is_queued_for_deletion():
				_end(true)
			elif t > 240.0 and not _sees(d.global_position):
				d.queue_free()
				_end(false)
		"outside":
			if String(where.get(twist["id"], "")) != "yard":
				twist = {}
			elif t > 900.0 and not _sees((pieces[twist["id"]] as Piece).global_position):
				put_back(twist["id"])   # stand morgens wieder da, als wäre nichts gewesen
				twist = {}


## met = der Spieler ist der Sache nachgegangen. Nur dann ist manchmal etwas da.
func _end(met: bool) -> void:
	var bad := bool(twist.get("danger", false))
	twist = {}
	if met and bad:
		_house_danger()


func _house_danger() -> void:
	var pl := _player()
	if pl == null or not get_tree().get_nodes_in_group("changeling").is_empty():
		return
	var pool: Array = Changeling.spots("house")
	pool.shuffle()
	for sp: Dictionary in pool:
		var at := Vector3(float(sp["pos"][0]), pl.global_position.y, float(sp["pos"][1]))
		if at.distance_to(pl.global_position) > 3.5 and not _sees(at + Vector3(0, 0.6, 0)):
			Changeling.spawn_spot(_scene(), sp, {"mode": "night", "subtle": true, "approach": true, "echo": true})
			return


## Das Stück aus dem Hof geholt: war es der Köder?
func _yard_taken() -> void:
	var bad := bool(twist.get("danger", false)) and TimeManager.is_night()
	twist = {}
	if bad and get_tree().get_nodes_in_group("scurrier").is_empty() and get_tree().get_nodes_in_group("mauler").is_empty():
		if _rng.randf() < 0.5:
			Scurrier.spawn(_scene())
		else:
			Mauler.spawn_near(_scene(), _player().global_position)


func _far_room(pl: Player) -> Vector3:
	var list := ROOMS.duplicate()
	list.shuffle()
	for r: Vector3 in list:
		if r.distance_to(pl.global_position) > 5.0 and not _sees(r):
			return r
	return Vector3.INF


## Freie Stelle vor dem Haus (auf der Wiese, ungesehen)
func _yard_point() -> Vector3:
	var space := get_world_3d().direct_space_state
	for i in 24:
		var x := _rng.randf_range(-9.0, 4.0)
		var z := _rng.randf_range(9.0, 13.5)
		var y := Terrain.height_at(x, z)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y + 4.0, z), Vector3(x, y - 0.5, z)))
		if hit.is_empty() or absf((hit["position"] as Vector3).y - y) > 0.08 or _sees(Vector3(x, y + 0.2, z)):
			continue
		return Vector3(x, y + 0.01, z)
	return Vector3.INF


func _yard_prints(to: Vector3) -> void:
	_clear_yard_prints()
	if WorldState.snow < WorldState.config.track_min_snow:
		return
	var from := Vector2(-3.0, 7.6)
	var end := Vector2(to.x, to.z)
	var dir := (end - from).normalized()
	var side := Vector2(-dir.y, dir.x)
	var list: Array = []
	var n := int(from.distance_to(end) / 0.42)
	for i in n:
		var left := i % 2 == 0
		list.append([from + dir * (i * 0.42 + 0.1) + side * (0.07 if left else -0.07), atan2(-dir.x, -dir.y), left, 1.0])
	if not list.is_empty():
		SnowTracks.fixed_prints(self, "child", list).name = "ChildPrints"


func _clear_yard_prints() -> void:
	var n := get_node_or_null("ChildPrints")
	if n:
		n.name = "ChildPrintsOld"
		n.queue_free()


# --- Knoten ----------------------------------------------------------------------------------------------

class Spot extends Interactable:
	var owner_node: Keepsakes
	var oven := false
	var size := Vector3.ONE
	var _shape: CollisionShape3D

	func _ready() -> void:
		var a := Area3D.new()
		_shape = CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = size
		_shape.shape = b
		a.add_child(_shape)
		add_child(a)

	func _process(_delta: float) -> void:
		# nur im Weg, solange etwas hinzustellen ist – sonst visiert man die Stücke selbst an
		var off := owner_node.carried(oven).is_empty()
		if _shape.disabled != off:
			_shape.disabled = off

	func get_prompt(_p: Node) -> String:
		var ids := owner_node.carried(oven)
		if ids.is_empty():
			return ""
		var it: Dictionary = Keepsakes.items()[ids[0]]
		return "[E] %s hinstellen" % (String(it["short"]) if ids.size() == 1 else "%d Erinnerungsstücke" % ids.size())

	func interact(_p: Node) -> void:
		owner_node.put_home(oven)


class Piece extends Interactable:
	var id := ""
	var owner_node: Keepsakes
	var twin := false
	var _shape: CollisionShape3D
	var _model: Node3D

	func setup() -> void:
		_model = Node3D.new()
		_model.name = "Model"
		add_child(_model)
		KeepsakeModels.build(_model, id)
		for g in _model.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).visibility_range_end = 45.0
		var a := Area3D.new()
		_shape = CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(0.18, 0.24, 0.2)
		_shape.shape = b
		_shape.position.y = 0.1
		a.add_child(_shape)
		add_child(a)

	## daheim aufgestellt (Heft und Foto lehnen an der Wand), sonst liegt es
	func stand(up: bool) -> void:
		_model.transform = KeepsakeModels.standing(id) if up else Transform3D.IDENTITY

	func enable(on: bool) -> void:
		_shape.set_deferred("disabled", not on)

	func _state() -> String:
		return "moved" if twin else String(owner_node.where.get(id, ""))

	func get_prompt(_p: Node) -> String:
		var n := String(Keepsakes.items()[id]["name"])
		match _state():
			"home": return "%s  [E] ansehen" % n
			"moved": return "%s  [E] zurückstellen" % n
			"carried": return ""
		return "%s  [E] mitnehmen" % n

	func get_secondary_prompt(_p: Node) -> String:
		return "[R] erinnern" if _state() == "home" else ""

	func interact(_p: Node) -> void:
		match _state():
			"home": EventBus.notify(owner_node.look_text(id), 5.0)
			"moved":
				if twin:
					SoundBank.play_at(owner_node, "place", global_position, -8.0)
					queue_free()
				else:
					owner_node.put_back(id)
			"carried": pass
			_: owner_node.take(id)

	func secondary_interact(_p: Node) -> void:
		if _state() == "home" and not owner_node.in_danger():
			owner_node.remember(id, true)
