class_name Unease
extends Node
## Zweifel (Christian 18.12.2026: „den Spieler immer wieder zweifeln lassen, ob das so sein kann, wie er es sieht“).
## Stille, unkommentierte Abweichungen im Vertrauten – im Haus und gerade draußen bei Tag:
##   Dinge (ein Stuhl zu viel, Tisch für vier gedeckt, eine Tür, die es nicht gibt, ein Fenster, hinter dem Nacht ist,
##   gespiegelte Schrift, eine Tür im Wald, Vögel, die in der Luft stehen, ein Reh, das starrt, Bens Teddy im Wald,
##   ein schwebender Stein, eigene Stiefelspuren, wo man nie war),
##   Töne (alles verstummt, Schritte laufen mit und bleiben einen Schritt zu spät stehen, Geräusche aus dem leeren Haus),
##   die Gestalt in der Ferne (`Watcher`) und der Gast auf dem Foto.
## Regeln: nichts davon wird gemeldet oder kommentiert, nichts greift an, alles erscheint und verschwindet nur ungesehen.
## Werte: data/threat/unease.json. Tests: `Unease.current.force(kind)`.

static var current: Unease

const PATH := "res://data/threat/unease.json"
const BUS := "Ambience"

static var _data: Dictionary = {}

## false = nichts von selbst (Tests, Bilder); gesetzt in _ready aus den Startschaltern
var auto: bool = true
var things: Array = []          ## lebende Abweichungen: {kind, node, point, seen, unseen, born, restore, near}
var _rng := RandomNumberGenerator.new()
var _check_t: float = 20.0
var _tick: float = 0.0
var _route_t: float = 1.0
var _day: int = -1
var left: Dictionary = {}       ## heute noch übrig je Gruppe: things | sounds | watcher
var _last_ms: int = -1000000
var last_kind: String = ""
var photo_guest_day: int = -100
# Töne
var _hush_until: float = 0.0
var _echo_until: float = 0.0
var _echo_last_step: float = 0.0
var _echo_owes: bool = false
var echo_steps_played: int = 0


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_data = d
	return _data


## Wo der Spieler steht und wohin er (waagerecht) schaut – eigene Funktionen, damit die Vorschau sie ersetzen kann.
func player_pos() -> Vector3:
	return _player().global_position


func view_dir() -> Vector3:
	var fwd := -_player().camera.global_transform.basis.z
	fwd.y = 0.0
	return fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD


## Gedächtnis gegen Wiederholungen: wie oft jede Art schon kam und die zuletzt gezeigten (im Spielstand).
var shown: Dictionary = {}
var recent: Array = []


func _remember(kind: String) -> void:
	shown[kind] = int(shown.get(kind, 0)) + 1
	recent.append(kind)
	while recent.size() > int(_f("no_repeat_last", 10.0)):
		recent.pop_front()


func persist_key() -> String:
	return "unease"


func get_state() -> Dictionary:
	return {"shown": shown.duplicate(), "recent": recent.duplicate()}


func set_state(st: Dictionary) -> void:
	shown = (st.get("shown", {}) as Dictionary).duplicate()
	recent = (st.get("recent", []) as Array).duplicate()


func _ready() -> void:
	name = "Unease"
	current = self
	add_to_group("persistent")
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night-test") or a.begins_with("--walk-test") or a.begins_with("--screenshot-tour"):
			auto = false
	GameState.restore(self)
	_ensure_bus()
	_connect_player.call_deferred()


func _exit_tree() -> void:
	if current == self:
		current = null
	var i := AudioServer.get_bus_index(BUS)
	if i >= 0:
		AudioServer.set_bus_volume_db(i, 0.0)


func _connect_player() -> void:
	var pl := _player()
	if pl and not pl.stepped.is_connected(_on_step):
		pl.stepped.connect(_on_step)


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _scene() -> Node:
	return get_tree().current_scene


func _f(key: String, fallback: float) -> float:
	return float(data().get(key, fallback))


# --- Sehen ---------------------------------------------------------------------------------

## Ist dieser Punkt gerade im Bild und nicht verdeckt? (Glas zählt nicht als Sichtschutz.)
func sees(point: Vector3, max_dist: float = 110.0) -> bool:
	var pl := _player()
	if pl == null or pl.camera == null:
		return false
	var cam := pl.camera
	var from := cam.global_position
	var d := from.distance_to(point)
	if d > max_dist or not cam.is_position_in_frustum(point):
		return false
	if d < 0.6:
		return true
	return Stealth.line_clear(pl.get_world_3d(), from, point - (point - from) / d * 0.45, [pl.get_rid()])


func _blocked() -> bool:
	var pl := _player()
	return pl == null or ThreatDirector.peaceful() or GameState.dead or EventBus.sleeping or pl.in_tent != null or SiegeNight.current != null \
			or Tutorial.active() or Story.ending_running or RootChamber.is_inside(pl.global_position)


# --- Takt ----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_update_sound(delta)
	_route_t -= delta
	if _route_t <= 0.0:
		_route_t = 6.0
		_route_ambience()
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.2
		_update_things(0.2)
	if not auto:
		return   # Tests lösen selbst aus (force)
	if TimeManager.day != _day:
		_day = TimeManager.day
		_new_day()
	_update_false_alarm(delta)
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = _f("check_seconds", 35.0) * _rng.randf_range(0.6, 1.5)
	if _blocked() or Time.get_ticks_msec() - _last_ms < int(_f("min_gap_seconds", 100.0) * 1000.0):
		return
	if _rng.randf() >= _f("chance_per_check", 0.3):
		return
	_roll()


## Würfelt, ob etwas Seltsames den Angstindikator auslöst: (Stärke, Verzögerung in Sekunden Hinsehen). Stärke 0 = nein.
## In Tests nur mit `fear_test` (sonst wären die Prüfungen Glückssache).
var fear_test: bool = false


func roll_fear() -> Vector2:
	var c: Dictionary = data().get("fear", {})
	if (not auto and not fear_test) or (not fear_test and _rng.randf() >= float(c.get("thing_chance", 0.4))):
		return Vector2.ZERO
	var a: Array = c.get("amount", [0.2, 0.45])
	var d: Array = c.get("delay", [2.0, 5.0])
	return Vector2(_rng.randf_range(float(a[0]), float(a[1])), _rng.randf_range(float(d[0]), float(d[1])))


## Fehlalarm: der Indikator schlägt aus, obwohl nichts da ist.
var false_alarms: int = 0
var _false_t: float = 60.0


func false_alarm() -> void:
	var c: Dictionary = data().get("fear", {})
	var a: Array = c.get("false_alarm_amount", [0.25, 0.5])
	EventBus.fear_spike.emit(_rng.randf_range(float(a[0]), float(a[1])))
	false_alarms += 1
	print("[Zweifel] Fehlalarm (Tag %d, %.1f Uhr)" % [TimeManager.day, TimeManager.hour])


func _update_false_alarm(delta: float) -> void:
	_false_t -= delta
	if _false_t > 0.0:
		return
	_false_t = 60.0
	var pl := _player()
	if int(left.get("false_alarm", 0)) <= 0 or pl == null or GameState.dead or EventBus.sleeping or SiegeNight.current != null:
		return
	if pl.fear and pl.fear.level > 0.15:
		return   # nur aus der Ruhe heraus – sonst geht er in echter Angst unter
	if _rng.randf() < float(data().get("fear", {}).get("false_alarm_chance_per_minute", 0.06)):
		left["false_alarm"] = int(left["false_alarm"]) - 1
		false_alarm()


func _new_day() -> void:
	left.clear()
	if TimeManager.day < int(_f("from_day", 2)):
		return
	for g: String in ["things", "sounds", "watcher"]:
		var r: Array = data().get("per_day", {}).get(g, [0, 0])
		left[g] = _rng.randi_range(int(r[0]), int(r[1]))
	var fa: Array = data().get("fear", {}).get("false_alarm_per_day", [0, 2])
	left["false_alarm"] = _rng.randi_range(int(fa[0]), int(fa[1]))


func _roll() -> void:
	var pl := _player()
	var inside := Cabin.is_inside(pl.global_position) or Shed.is_inside(pl.global_position)
	var night := TimeManager.is_night()
	var pool := {}
	var groups: Dictionary = data().get("kinds", {})
	for g: String in groups:
		if int(left.get(g, 0)) <= 0:
			continue
		for k: String in groups[g]:
			var def: Dictionary = groups[g][k]
			var where := String(def.get("where", "any"))
			if (where == "inside" and not inside) or (where == "outside" and inside):
				continue
			if TimeManager.day < int(def.get("from_day", 1)):
				continue
			var when := String(def.get("when", "any"))
			if (when == "day" and night) or (when == "night" and not night):
				continue
			if k == last_kind or recent.has(k):
				continue
			# was man schon kennt, kommt seltener – Neues zuerst
			var often := float(def.get("weight", 1.0))
			if k == "wolpertinger" and OddGuests.stuffed_gone():
				often *= float(OddGuests.cfg("wolpertinger").get("loose_factor", 4.0))   # sein Brett im Rasthaus ist leer
			pool[k] = [often / (1.0 + _f("known_penalty", 1.5) * float(shown.get(k, 0))), g]
	var total := 0.0
	for k: String in pool:
		total += float(pool[k][0])
	if total <= 0.0:
		return
	var r := _rng.randf() * total
	for k: String in pool:
		r -= float(pool[k][0])
		if r <= 0.0:
			if force(k):
				left[pool[k][1]] = int(left.get(pool[k][1], 1)) - 1
			return


## Löst eine Abweichung aus (auch für Tests). true = sie ist jetzt da.
func force(kind: String) -> bool:
	var ok := false
	match kind:
		"hush": ok = _hush()
		"echo_steps": ok = _echo_start()
		"house_sound": ok = _house_sound()
		"watcher": ok = Watcher.spawn(self) != null
		"tracks_ahead": ok = _tracks_ahead()
		"tracks_beside": ok = _tracks_beside()
		"tracks_window": ok = _tracks_window()
		_ when kind in UneaseMore.SOUNDS: ok = UneaseMore.sound(self, kind)
		_:
			var t := _make(kind)
			if not t.is_empty():
				t["kind"] = kind
				t["seen"] = 0.0
				t["unseen"] = 0.0
				t["born"] = Time.get_ticks_msec()
				var fr := roll_fear()
				t["fear"] = fr.x
				t["fear_delay"] = fr.y
				things.append(t)
				ok = true
	if ok:
		_last_ms = Time.get_ticks_msec()
		last_kind = kind
		_remember(kind)
		print("[Zweifel] %s (Tag %d, %.1f Uhr)" % [kind, TimeManager.day, TimeManager.hour])
	return ok


func count(kind: String) -> int:
	var n := 0
	for t: Dictionary in things:
		if t["kind"] == kind:
			n += 1
	return n


# --- Dinge: Lebenslauf -------------------------------------------------------------------------

func _update_things(dt: float) -> void:
	var pl := _player()
	if pl == null:
		return
	var need := _f("seen_needed", 0.7)
	var i := things.size() - 1
	while i >= 0:
		var t: Dictionary = things[i]
		var node := t.get("node") as Node3D
		if node != null and not is_instance_valid(node):
			things.remove_at(i)
			i -= 1
			continue
		var point: Vector3 = t["point"]
		var seen := sees(point)
		if t.has("tick"):
			(t["tick"] as Callable).call(t, seen, dt)
		var age := float(Time.get_ticks_msec() - int(t["born"])) / 1000.0
		var gone := false
		if seen:
			t["seen"] = float(t["seen"]) + dt
			t["unseen"] = 0.0
			# der Angstindikator springt nur manchmal an – und erst kurz, nachdem man es gesehen hat
			if float(t.get("fear", 0.0)) > 0.0 and float(t["seen"]) >= float(t.get("fear_delay", 3.0)):
				EventBus.fear_spike.emit(float(t["fear"]))
				t["fear"] = 0.0
		else:
			t["unseen"] = float(t["unseen"]) + dt
			if float(t["seen"]) >= need and float(t["unseen"]) >= float(t.get("linger", 3.0)):
				gone = true
			elif float(t["seen"]) < need and age > _f("unseen_timeout_seconds", 420.0) and not bool(t.get("patient", false)):
				gone = true
			# wer ganz nah herangeht und sich abwendet: weg
			if float(t["seen"]) >= need and pl.global_position.distance_to(point) < float(t.get("near", 0.0)):
				gone = true
		if gone:
			_remove(t)
			things.remove_at(i)
		i -= 1


func _remove(t: Dictionary) -> void:
	if t.has("restore"):
		(t["restore"] as Callable).call()
	var node := t.get("node") as Node3D
	if node and is_instance_valid(node):
		node.queue_free()


func clear_all() -> void:
	for t: Dictionary in things:
		_remove(t)
	things.clear()
	for w in get_tree().get_nodes_in_group("watcher"):
		w.queue_free()


## Abweichungen haben keinen festen Körper (niemand soll daran hängen bleiben) und werfen kleine Schatten wie alles andere.
static func ghostify(n: Node) -> void:
	for c in n.find_children("*", "CollisionObject3D", true, false):
		c.queue_free()
	for c in n.find_children("*", "Label3D", true, false):
		(c as Label3D).shaded = true


## Blendet etwas langsam ein, das im Blickfeld entstehen muss (weit weg – das fällt nicht auf).
func _fade_in(n: Node3D, seconds: float) -> void:
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		gi.transparency = 1.0
		create_tween().tween_property(gi, "transparency", 0.0, seconds)


# --- Orte suchen -------------------------------------------------------------------------------

## Stelle draußen im Abstand dmin..dmax, bevorzugt in Laufrichtung. Vector3.INF = keine gefunden.
func spot_outside(dmin: float, dmax: float, spread: float = 1.1, unseen_only: bool = false) -> Vector3:
	var pl := _player()
	var fwd := -pl.camera.global_transform.basis.z
	fwd.y = 0.0
	if pl.velocity.length() > 1.0:
		fwd = Vector3(pl.velocity.x, 0, pl.velocity.z)
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	for i in 16:
		var dir := fwd.rotated(Vector3.UP, _rng.randf_range(-spread, spread))
		var p := pl.global_position + dir * _rng.randf_range(dmin, dmax)
		p.y = Terrain.height_at(p.x, p.z)
		if Terrain.water_level_at(p.x, p.z) > p.y - 0.05:
			continue
		if Cabin.in_footprint(p.x, p.z, 2.0) or Shed.is_inside(p + Vector3(0, 1, 0)):
			continue
		if absf(p.x) > 1080.0 or absf(p.z) > 1080.0:
			continue
		var near_place := false
		for id: String in WorldMap.places():
			if WorldMap.place_pos(id).distance_to(Vector2(p.x, p.z)) < 26.0:
				near_place = true
				break
		if near_place:
			continue
		# nicht auf einem Steilhang
		if absf(Terrain.height_at(p.x + 1.0, p.z) - p.y) > 0.7 or absf(Terrain.height_at(p.x, p.z + 1.0) - p.y) > 0.7:
			continue
		if unseen_only and sees(p + Vector3(0, 1.2, 0)):
			continue
		return p
	return Vector3.INF


func _place(n: Node3D, p: Vector3, far: bool) -> void:
	_scene().add_child(n)
	n.global_position = p
	ghostify(n)
	if far and sees(p + Vector3(0, 1.0, 0)):
		_fade_in(n, 5.0)


# --- Dinge: bauen ------------------------------------------------------------------------------

func _make(kind: String) -> Dictionary:
	match kind:
		"extra_chair": return _extra_chair()
		"table_for_four": return _table_for_four()
		"extra_door": return _extra_door()
		"night_window": return _night_window()
		"mirror_text": return _mirror_text()
		"forest_door": return _forest_door()
		"frozen_birds": return _frozen_birds()
		"staring_deer": return _staring_deer()
		"teddy": return _teddy()
		"floating_rock": return _floating_rock()
	return UneaseMore.make(self, kind)   # die vielen weiteren Arten (unease_more.gd)


## Ein dritter Stuhl am Esstisch, ein Stück herausgezogen.
func _extra_chair() -> Dictionary:
	var at := Vector3(0.62, Cabin.FLOOR_Y, 2.05)
	if sees(at + Vector3(0, 0.6, 0)):
		return {}
	var n := PlaceDetail.chair(_scene(), at, -90.0 + _rng.randf_range(-14.0, 14.0), "furn")
	n.name = "DoubtChair"
	ghostify(n)
	return {"node": n, "point": at + Vector3(0, 0.6, 0), "linger": _rng.randf_range(4.0, 30.0), "patient": true}


## Der Tisch ist für vier gedeckt.
func _table_for_four() -> Dictionary:
	var y := Cabin.FLOOR_Y + 0.775
	var at := Vector3(-0.2, y, 2.05)
	if sees(at):
		return {}
	var n := Node3D.new()
	n.name = "DoubtPlates"
	_scene().add_child(n)
	var plate := BuildKit.color_mat(Color(0.86, 0.82, 0.74), 1.0)
	var iron := BuildKit.color_mat(Color(0.3, 0.3, 0.32), 0.5, 0.6)
	var cups := [Color(0.75, 0.3, 0.3), Color(0.3, 0.45, 0.7)]
	var spots := [Vector3(-0.42, y, 2.05), Vector3(0.03, y, 1.78)]
	for i in 2:
		var p: Vector3 = spots[i]
		BuildKit.cylinder(n, 0.1, 0.014, p, plate, false, Vector3.ZERO, -1.0, 12)
		BuildKit.box(n, Vector3(0.012, 0.005, 0.12), p + Vector3(0.0, -0.002, 0.14), iron, false)
		# Kinderbecher
		BuildKit.cylinder(n, 0.03, 0.07, p + Vector3(0.02, 0.035, -0.13), BuildKit.color_mat(cups[i], 0.6), false, Vector3.ZERO, 0.026, 10)
	return {"node": n, "point": at, "linger": _rng.randf_range(6.0, 40.0), "patient": true}


## Eine Tür in einer Außenwand, an einer Stelle, wo draußen keine ist.
func _extra_door() -> Dictionary:
	var pl := _player()
	var space := pl.get_world_3d().direct_space_state
	var y0 := Cabin.FLOOR_Y
	for i in 160:   # Zufallssuche: viele Versuche, jeder kostet nur 7 Strahlen
		var from := Vector3(_rng.randf_range(-Cabin.HALF_X + 0.8, Cabin.HALF_X - 0.8), y0 + 1.0, _rng.randf_range(-Cabin.HALF_Z + 0.8, Cabin.HALF_Z - 0.8))
		var dir: Vector3 = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, -1)][_rng.randi() % 3]
		var side := Vector3(-dir.z, 0, dir.x)
		var hits: Array = []
		var ok := true
		for off: Vector3 in [Vector3(0, 0, 0), side * 0.5, side * -0.5, Vector3(0, 0.85, 0), Vector3(0, -0.8, 0), side * 0.5 + Vector3(0, 0.85, 0), side * -0.5 + Vector3(0, -0.8, 0)]:
			var q := PhysicsRayQueryParameters3D.create(from + off, from + off + dir * 14.0)
			q.exclude = [pl.get_rid()]
			var h := space.intersect_ray(q)
			if h.is_empty() or (h["collider"] as Node).is_in_group("see_through") or (h["normal"] as Vector3).dot(-dir) < 0.98:
				ok = false
				break
			hits.append(h["position"])
		if not ok:
			continue
		var wall: Vector3 = hits[0]
		# alle Strahlen müssen dieselbe Wand treffen – und zwar die Außenwand, nicht ein Möbel davor
		var plane := wall.dot(dir)
		for h: Vector3 in hits:
			if absf(h.dot(dir) - plane) > 0.03:
				ok = false
		var edge := Cabin.HALF_X if absf(dir.x) > 0.5 else Cabin.HALF_Z
		if not ok or absf(absf(plane) - edge) > 0.35:
			continue
		var pos := Vector3(wall.x, y0, wall.z) - dir * 0.035
		if sees(pos + Vector3(0, 1.0, 0)):
			continue
		var rot := rad_to_deg(atan2(-dir.x, -dir.z))
		var n := PlaceDetail.door(_scene(), pos, rot, 0.9, 2.0, "plank", 0.0, false, "wood_old")
		n.name = "DoubtDoor"
		ghostify(n)
		return {"node": n, "point": pos + Vector3(0, 1.1, 0) - dir * 0.1, "linger": _rng.randf_range(2.0, 12.0), "near": 1.3}
	return {}


## Hinter einem Fenster ist Nacht, obwohl draußen Tag ist (oder umgekehrt ein fahler Tag in der Nacht).
func _night_window() -> Dictionary:
	var pl := _player()
	var wins: Array = []
	for w in get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow and not (w as CabinWindow).get("covered"):
			wins.append(w)
	wins.shuffle()
	for w: CabinWindow in wins:
		var c := w.global_position
		if c.distance_to(pl.global_position) < 2.2 or sees(c):
			continue
		var out := (w.outside_point() - w.inside_point()).normalized()
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(w.width + 0.5, w.height + 0.5)
		mi.mesh = qm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(0.006, 0.008, 0.016) if not TimeManager.is_night() else Color(0.42, 0.46, 0.5)
		m.disable_fog = true
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "DoubtWindow"
		_scene().add_child(mi)
		mi.global_position = c + out * (w.wall_thickness * 0.5 + 0.06)
		mi.look_at(mi.global_position + out, Vector3.UP)
		return {"node": mi, "point": c, "linger": _rng.randf_range(1.5, 8.0), "near": 1.5, "tick": _window_tick}
	return {}


## Von draußen darf man die Scheibe nie sehen.
func _window_tick(t: Dictionary, _seen: bool, _dt: float) -> void:
	var n := t["node"] as Node3D
	var pl := _player()
	n.visible = Cabin.is_inside(pl.global_position)


## Eine Schrift in der Nähe steht plötzlich spiegelverkehrt da.
func _mirror_text() -> Dictionary:
	var pl := _player()
	var roots: Array = []
	for c in _scene().get_children():
		if c is Cabin or c is Shed or c is WorldTrails or c is StoryProps:
			roots.append(c)
		elif c is Places:
			for pc in c.get_children():
				if pc is Node3D and (pc as Node3D).global_position.distance_to(pl.global_position) < 90.0:
					roots.append(pc)
	var best: Label3D = null
	var best_d := 1e9
	for r: Node in roots:
		for l in r.find_children("*", "Label3D", true, false):
			var lab := l as Label3D
			if lab.text.strip_edges().length() < 4 or not lab.is_visible_in_tree() or lab.has_meta("doubt"):
				continue
			var d := lab.global_position.distance_to(pl.global_position)
			if d < 4.0 or d > 70.0 or sees(lab.global_position):
				continue
			# lieber eine, auf die man zugeht
			var ahead := (-pl.camera.global_transform.basis.z).dot((lab.global_position - pl.global_position).normalized())
			var score := d * (1.0 if ahead > 0.2 else 3.0)
			if score < best_d:
				best_d = score
				best = lab
	if best == null:
		return {}
	best.set_meta("doubt", true)
	best.scale.x = -best.scale.x
	var lab_ref := best
	return {"point": best.global_position, "linger": _rng.randf_range(1.5, 10.0), "restore": func() -> void:
		if is_instance_valid(lab_ref):
			lab_ref.scale.x = -lab_ref.scale.x
			lab_ref.remove_meta("doubt")}


## Eine Tür im Wald. Rahmen, Türblatt, zu. Dahinter nichts.
func _forest_door() -> Dictionary:
	var p := spot_outside(38.0, 70.0)
	if p == Vector3.INF:
		return {}
	var pl := _player()
	var n := Unease.build_forest_door()
	_place(n, p - Vector3(0, 0.03, 0), true)
	var to := pl.global_position - p
	n.rotation.y = atan2(to.x, to.z) + _rng.randf_range(-0.5, 0.5)
	return {"node": n, "point": p + Vector3(0, 1.2, 0), "linger": _rng.randf_range(3.0, 25.0), "near": 4.0}


## Vögel, die mitten im Flug in der Luft stehen.
func _frozen_birds() -> Dictionary:
	var pl := _player()
	var fwd := -pl.camera.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var mid := pl.global_position + fwd.rotated(Vector3.UP, _rng.randf_range(-0.9, 0.9)) * _rng.randf_range(30.0, 55.0)
	mid.y = Terrain.height_at(mid.x, mid.z) + _rng.randf_range(20.0, 30.0)
	var n := Node3D.new()
	n.name = "DoubtBirds"
	var yaw := _rng.randf() * TAU
	for i in _rng.randi_range(3, 6):
		var b := VehicleModel.build(n, "buzzard", false)
		if b == null:
			n.free()
			return {}
		b.position = Vector3(_rng.randf_range(-5.0, 5.0), _rng.randf_range(-2.0, 2.0), _rng.randf_range(-5.0, 5.0))
		b.rotation = Vector3(_rng.randf_range(-0.25, 0.1), yaw + _rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.5, 0.5))
		b.scale *= 1.4
	_scene().add_child(n)
	n.global_position = mid
	ghostify(n)
	if sees(mid):
		_fade_in(n, 4.0)
	return {"node": n, "point": mid, "linger": _rng.randf_range(4.0, 30.0)}


## Ein Reh steht reglos da und sieht dich an. Es flieht nicht.
func _staring_deer() -> Dictionary:
	var p := spot_outside(26.0, 48.0)
	if p == Vector3.INF or not AnimalRig.has_model("deer"):
		return {}
	var n := Node3D.new()
	n.name = "DoubtDeer"
	var model := Node3D.new()
	n.add_child(model)
	if AnimalRig.build(model, "deer") == null:
		n.free()
		return {}
	_place(n, p, true)
	var to := _player().global_position - p
	n.rotation.y = atan2(-to.x, -to.z)   # Vorderseite des Tiers ist -z
	return {"node": n, "point": p + Vector3(0, 1.0, 0), "linger": _rng.randf_range(2.0, 14.0), "near": 7.0, "tick": _deer_tick}


## Es dreht sich nur, wenn man nicht hinsieht – danach schaut es einen wieder genau an.
func _deer_tick(t: Dictionary, seen: bool, _dt: float) -> void:
	if seen:
		return
	var n := t["node"] as Node3D
	var to := _player().global_position - n.global_position
	n.rotation.y = atan2(-to.x, -to.z)


## Bens Teddy sitzt auf einem Baumstumpf im Wald.
func _teddy() -> Dictionary:
	var p := spot_outside(22.0, 45.0)
	if p == Vector3.INF:
		return {}
	var n := Unease.build_teddy()
	if n == null:
		return {}
	_place(n, p - Vector3(0, 0.04, 0), true)
	var to := _player().global_position - p
	n.rotation.y = atan2(to.x, to.z)
	return {"node": n, "point": p + Vector3(0, 0.55, 0), "linger": _rng.randf_range(3.0, 20.0), "near": 2.5}


## Ein Felsbrocken hängt reglos einen Meter über dem Waldboden.
func _floating_rock() -> Dictionary:
	var p := spot_outside(24.0, 50.0)
	if p == Vector3.INF:
		return {}
	var mi := MeshInstance3D.new()
	mi.name = "DoubtRock"
	mi.mesh = PropMeshes.pebble_mesh()   # Christians Steinchen (22.12.), hier so groß wie ein Brocken
	var s := _rng.randf_range(0.4, 0.75)
	mi.scale = Vector3(s, s, s)
	mi.rotation = Vector3(_rng.randf() * 0.5, _rng.randf() * TAU, _rng.randf() * 0.5)
	var at := p + Vector3(0, _rng.randf_range(1.1, 1.7), 0)
	_place(mi, at, true)
	return {"node": mi, "point": at, "linger": _rng.randf_range(3.0, 20.0), "near": 3.0}


## Im Schnee: Stiefelspuren quer über den Weg, wo man nie gegangen ist. Sie beginnen im Nichts und enden im Nichts.
func _tracks_ahead() -> bool:
	var tracks: SnowTracks = null
	for c in _scene().get_children():
		if c is SnowTracks:
			tracks = c
	var p := spot_outside(22.0, 40.0, 0.5)
	if tracks == null or p == Vector3.INF or not SnowTracks.can_print(p):
		return false
	var pl := _player()
	var across := (p - pl.global_position).normalized().rotated(Vector3.UP, PI * 0.5 + _rng.randf_range(-0.4, 0.4))
	var yaw := atan2(-across.x, -across.z)
	var left_foot := false
	for i in _rng.randi_range(9, 16):
		var q := p + across * (float(i) * 0.68)
		q.y = Terrain.height_at(q.x, q.z)
		if not SnowTracks.can_print(q):
			break
		left_foot = not left_foot
		var side := Vector3(cos(yaw), 0, -sin(yaw)) * (0.12 if left_foot else -0.12)
		tracks.add_print(tracks.boots(), q + side, yaw, 1.0, left_foot)
	return true


## Neben der eigenen Spur, ein Stück zurück, läuft auf einmal eine zweite – gleiche Stiefel, gleicher Schritt. Nur ungesehen.
func _tracks_beside() -> bool:
	var st := SnowTracks.current
	var pl := _player()
	if st == null or pl == null:
		return false
	var boots := st.boots()
	if boots.used < 30:
		return false
	var side := 0.75 if _rng.randf() < 0.5 else -0.75
	var found: Array = []
	var prev := Vector3.INF
	for back in range(10, mini(boots.used, 60)):
		var i := posmod(boots.next - 1 - back, SnowTracks.MAX)
		var q: Vector3 = boots.at[i]
		if boots.alpha[i] < 0.4 or q.distance_to(pl.global_position) < 7.0 or (prev != Vector3.INF and prev.distance_to(q) > 1.6):
			if not found.is_empty():
				break
			continue
		if sees(q + Vector3(0, 0.1, 0), 40.0):
			break
		prev = q
		found.append(i)
		if found.size() >= 18:
			break
	if found.size() < 8:
		return false
	for i: int in found:
		var yaw: float = boots.yaw[i]
		var p: Vector3 = boots.at[i] + Vector3(cos(yaw), 0, -sin(yaw)) * (side + _rng.randf_range(-0.05, 0.05)) + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.22
		p.y = Terrain.height_at(p.x, p.z)
		if SnowTracks.can_print(p):
			st.add_print(boots, p, yaw + _rng.randf_range(-0.05, 0.05), 1.0, i % 2 == 0)
	return true


## Eine Spur kommt aus dem Wald bis unter ein Fenster der Hütte. Dort stehen zwei Abdrücke nebeneinander. Zurück führt keine.
func _tracks_window() -> bool:
	var st := SnowTracks.current
	if st == null or WorldState.snow < 0.5:
		return false
	var wins: Array = []
	for w in get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow:
			var o: Vector3 = (w as CabinWindow).outside_point()
			o.y = Terrain.height_at(o.x, o.z)
			if SnowTracks.can_print(o) and not sees(o + Vector3(0, 0.1, 0), 60.0) and o.distance_to(_player().global_position) > 2.5:
				wins.append(w)
	if wins.is_empty():
		return false
	# Fenster der Reihe nach probieren, bis eines genug freien, ungesehenen Schnee davor hat
	var foot := Vector3.ZERO
	var out := Vector3.ZERO
	var steps: Array = []
	var first := _rng.randi() % wins.size()
	for k in wins.size() * 3:
		var win: CabinWindow = wins[(first + k) % wins.size()]
		foot = win.outside_point()
		out = foot - win.inside_point()
		out.y = 0.0
		out = out.normalized().rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5))
		steps = []
		for i in _rng.randi_range(12, 18):
			var p := foot + out * (0.55 + float(i) * 0.7) + Vector3(-out.z, 0, out.x) * sin(float(i) * 0.35) * 0.35
			p.y = Terrain.height_at(p.x, p.z)
			if not SnowTracks.can_print(p) or sees(p + Vector3(0, 0.1, 0), 60.0):
				break
			steps.append(p)
		if steps.size() >= 6:
			break
	if steps.size() < 6:
		return false
	var yaw := atan2(out.x, out.z)   # Zehen zum Fenster
	for i in range(steps.size() - 1, -1, -1):
		var side := Vector3(cos(yaw), 0, -sin(yaw)) * (0.12 if i % 2 == 0 else -0.12)
		st.add_print(st.boots(), steps[i] + side, yaw + _rng.randf_range(-0.06, 0.06), 1.0, i % 2 == 0)
	for s: float in [-0.13, 0.13]:
		st.add_print(st.boots(), foot + Vector3(cos(yaw), 0, -sin(yaw)) * s, yaw, 1.0, s > 0.0)
	return true


# --- Töne ----------------------------------------------------------------------------------

func _ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS)
		AudioServer.set_bus_send(i, "Master")


## Umgebungsklänge (Natur, Wind, Wetter, Ofen) auf einen eigenen Kanal – nur so lassen sie sich gemeinsam abdrehen.
func _route_ambience() -> void:
	var sc := _scene()
	if sc == null:
		return
	for c in sc.get_children():
		if c is NatureAmbience or c is WindAmbience or c is ForestVoices or c is WeatherFx or c is Wind:
			_route(c)
	for h in get_tree().get_nodes_in_group("heat_source"):
		_route(h)


func _route(n: Node) -> void:
	for a in n.find_children("*", "", true, false):
		if a is AudioStreamPlayer or a is AudioStreamPlayer3D:
			a.set("bus", BUS)
	if n is AudioStreamPlayer or n is AudioStreamPlayer3D:
		n.set("bus", BUS)


func ambience_db() -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(BUS))


## Alles um einen herum verstummt auf einen Schlag – Wind, Vögel, Bach, Ofen. Die eigenen Schritte bleiben.
func _hush() -> bool:
	var r: Array = data().get("hush_seconds", [6.0, 14.0])
	_hush_until = _now() + _rng.randf_range(float(r[0]), float(r[1]))
	return true


func _now() -> float:
	return float(Time.get_ticks_msec()) / 1000.0


func _update_sound(delta: float) -> void:
	var i := AudioServer.get_bus_index(BUS)
	if i >= 0:
		var db := AudioServer.get_bus_volume_db(i)
		if _now() < _hush_until:
			db = move_toward(db, -70.0, delta * 500.0)    # schlagartig
		else:
			db = move_toward(db, 0.0, delta * 14.0)       # kommt langsam wieder
		AudioServer.set_bus_volume_db(i, db)
	# Der eine Schritt zu viel: man bleibt stehen, hinter einem tritt noch jemand auf
	if _echo_owes and _now() - _echo_last_step > 0.62:
		_echo_owes = false
		_play_echo(2.1, -2.0)
		_echo_until = 0.0


## Schritte laufen mit. Bleibt man stehen, kommt einer zu viel.
func _echo_start() -> bool:
	var pl := _player()
	if pl == null or pl.velocity.length() < 1.0:
		return false
	var r: Array = data().get("echo_seconds", [18.0, 40.0])
	_echo_until = _now() + _rng.randf_range(float(r[0]), float(r[1]))
	_echo_owes = false
	return true


func echo_active() -> bool:
	return _now() < _echo_until


func _on_step(_gait: String, _pos: Vector3) -> void:
	if not echo_active():
		return
	_echo_last_step = _now()
	_echo_owes = true
	get_tree().create_timer(_f("echo_delay", 0.3)).timeout.connect(func() -> void:
		if echo_active():
			_play_echo(_f("echo_distance", 3.6), -6.0))


func _play_echo(dist: float, db: float) -> void:
	var pl := _player()
	if pl == null:
		return
	var back := pl.camera.global_transform.basis.z
	back.y = 0.0
	var at := pl.global_position + back.normalized() * dist
	at.y = pl.global_position.y
	if Footsteps.play(_scene(), at, "walk", db):
		echo_steps_played += 1


## Man ist draußen – und im leeren Haus geht eine Tür, spielt die Spieluhr, klopft es von innen.
func _house_sound() -> bool:
	var pl := _player()
	var d := Vector2(pl.global_position.x, pl.global_position.z).length()
	if Cabin.is_inside(pl.global_position) or d < 9.0 or d > 75.0:
		return false
	var kinds: Array = data().get("house_sounds", ["door_creak", "knock", "bed_creak"])
	var id := String(kinds[_rng.randi() % kinds.size()])
	if id == "music_box":
		for m in _scene().find_children("*", "MusicBox", true, false):
			m.call("play_ghost")
			return true
		id = "door_creak"
	var at := Vector3(_rng.randf_range(-4.0, 4.0), Cabin.FLOOR_Y + 1.2, _rng.randf_range(-3.0, 3.0))
	SoundBank.play_at(_scene(), id, at, 5.0, _rng.randf_range(0.85, 1.0), 14.0)
	return true


# --- Der Gast auf dem Foto -------------------------------------------------------------------------

## Eine Figur entstellen (Christian 20.12.: Wendt für Zweifel-Momente „ein wenig entstellen“): Kopf verdreht auf dem Hals,
## blass, Hals gelängt. neck = Halshöhe im Datei-Maß des Modells (vehicles.json „neck“).
static func disfigure(n: Node3D, neck: float, twist: float = 2.6) -> void:
	var sh := load("res://shaders/doubt_figure.gdshader") as Shader
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		var base := g.mesh.surface_get_material(0) as BaseMaterial3D
		if base == null or sh == null:
			continue
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("albedo_tex", base.albedo_texture)
		m.set_shader_parameter("neck_y", neck)
		m.set_shader_parameter("twist", twist)
		g.material_override = m
		g.extra_cull_margin = 1.0


## Dunkle Gestalt: menschlich, aber die Arme zu lang, der Kopf zu schief. layer_mask = Sichtebenen (0 = normal).
static func figure(layer_mask: int = 0) -> Node3D:
	var n := Node3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.012, 0.012, 0.014)
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var parts := [
		# [Radius, Höhe, Ort, Neigung z]
		[0.085, 0.92, Vector3(-0.1, 0.46, 0), 0.0], [0.085, 0.92, Vector3(0.1, 0.46, 0), 0.0],
		[0.15, 0.66, Vector3(0, 1.2, 0), 0.0],
		[0.05, 1.02, Vector3(-0.27, 0.99, 0), 3.0], [0.05, 1.02, Vector3(0.27, 0.99, 0), -3.0],
		[0.06, 0.16, Vector3(0, 1.58, 0), 0.0],
		[0.08, 0.6, Vector3(0, 1.47, 0), 90.0],    # Schultern
		[0.1, 0.36, Vector3(0, 0.9, 0), 90.0],     # Becken
	]
	for p: Array in parts:
		var mi := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = p[0]
		cm.height = p[1]
		cm.radial_segments = 10
		cm.rings = 4
		mi.mesh = cm
		mi.position = p[2]
		mi.rotation_degrees.z = p[3]
		mi.material_override = m
		n.add_child(mi)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.115
	sm.height = 0.27
	sm.radial_segments = 12
	sm.rings = 6
	head.mesh = sm
	head.position = Vector3(0.035, 1.75, 0)
	head.rotation_degrees.z = -14.0
	head.material_override = m
	n.add_child(head)
	if layer_mask != 0:
		for c in n.get_children():
			(c as VisualInstance3D).layers = layer_mask
	return n


static func build_forest_door() -> Node3D:
	var n := Node3D.new()
	n.name = "DoubtForestDoor"
	var wood := PlaceKit.mat("wood_old")
	BuildKit.box(n, Vector3(0.12, 2.15, 0.14), Vector3(-0.52, 1.07, 0), wood, false)
	BuildKit.box(n, Vector3(0.12, 2.15, 0.14), Vector3(0.52, 1.07, 0), wood, false)
	BuildKit.box(n, Vector3(1.16, 0.12, 0.14), Vector3(0, 2.2, 0), wood, false)
	BuildKit.box(n, Vector3(1.16, 0.06, 0.2), Vector3(0, 0.03, 0), wood, false)
	PlaceDetail.door(n, Vector3(0, 0.06, 0), 0.0, 0.9, 2.05, "plank", 0.0, false, "wood_old")
	return n


static func build_teddy() -> Node3D:
	var n := Node3D.new()
	n.name = "DoubtTeddy"
	var bark := PlaceKit.mat("wood_old")
	BuildKit.cylinder(n, 0.24, 0.42, Vector3(0, 0.2, 0), bark, false, Vector3.ZERO, 0.21, 12)
	BuildKit.cylinder(n, 0.21, 0.02, Vector3(0, 0.42, 0), BuildKit.color_mat(Color(0.62, 0.5, 0.34), 1.0), false, Vector3.ZERO, -1.0, 12)
	var holder := Node3D.new()
	holder.position = Vector3(0, 0.43, 0)
	n.add_child(holder)
	var teddy := VehicleModel.build(holder, "teddy", false)
	if teddy == null:
		n.free()
		return null
	var sz := VehicleModel.size("teddy")
	if sz.y > 0.01:
		holder.scale = Vector3.ONE * (0.3 / sz.y)
	return n


## Für die Kamera: stellt für die eine Aufnahme jemanden ins Bild, der nicht da ist. Nur die Fotokamera sieht ihn.
## Gibt den Knoten zurück (der Aufrufer räumt ihn nach der Aufnahme weg) oder null.
func photo_guest(cam: Camera3D, subjects: Array, forced: bool = false) -> Node3D:
	if not forced:
		if not subjects.is_empty() or TimeManager.day < int(_f("photo_from_day", 4)) or TimeManager.day == photo_guest_day \
				or _rng.randf() >= _f("photo_chance", 0.14) or _blocked():
			return null
	var pl := _player()
	var space := pl.get_world_3d().direct_space_state
	var basis := cam.global_transform.basis
	for i in 12:
		var side := _rng.randf_range(0.16, 0.42) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var dir := (-basis.z + basis.x * side).normalized()
		dir.y = 0.0
		var d := _rng.randf_range(5.0, 13.0)
		var from := cam.global_position
		var q := PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * (d + 0.6))
		q.exclude = [pl.get_rid()]
		if not space.intersect_ray(q).is_empty():
			continue
		var top := from + dir.normalized() * d
		var down := PhysicsRayQueryParameters3D.create(top + Vector3(0, 0.5, 0), top - Vector3(0, 4.0, 0))
		down.exclude = [pl.get_rid()]
		var h := space.intersect_ray(down)
		if h.is_empty():
			continue
		var g := Unease.figure(1 << (Surveillance.PHANTOM_LAYER - 1))
		g.name = "PhotoGuest"
		_scene().add_child(g)
		g.global_position = h["position"]
		var to := from - g.global_position
		g.rotation.y = atan2(to.x, to.z)
		photo_guest_day = TimeManager.day
		print("[Zweifel] Gast auf dem Foto (Tag %d)" % TimeManager.day)
		return g
	return null
