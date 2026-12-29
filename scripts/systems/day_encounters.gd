class_name DayEncounters
extends Node
## Begegnungen am Tag (Christian 18.12.2026). Entscheidet, WANN sich tagsüber etwas zeigt und WAS daraus wird.
## Der Kern: harmlose und gefährliche Begegnungen fangen genau gleich an – was es ist, steht fest, bevor man es sieht,
## aber kein Zeichen verrät es (kein eigener Ton, der Angstindikator springt nur manchmal an).
## Arten: Wesen (DayFigure: crossing, behind_tree, pacing, treetop, at_stream, at_house), fliehende Rehe, frischer Kadaver,
## Ruf aus dem Wald (nur mit Aufnahmen `day_call_NN.ogg`). Werte: data/threat/day_encounters.json.

const PATH := "res://data/threat/day_encounters.json"
const FIGURE_KINDS := ["crossing", "behind_tree", "pacing", "treetop", "at_stream", "back_turned"]

static var current: DayEncounters
static var _data: Dictionary = {}

var auto: bool = true              ## in Tests nichts von selbst
var figure: DayFigure
var attacker: Mauler
var left: int = 0
var last_kind: String = ""
var last_outcome: String = ""
var follow_pending: bool = false
var carcass: Node3D
var _day: int = -1
var _check_t: float = 20.0
var _last_ms: int = -100000
var _follow_at: float = -1.0
var _away_max: float = 0.0
var _house_done_day: int = -1
var _carcass_day: int = -100
var _carcass_until: float = 0.0
var _rng := RandomNumberGenerator.new()


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_data = d
	return _data


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	name = "DayEncounters"
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night-test") or a.begins_with("--walk-test") or a.begins_with("--screenshot-tour"):
			auto = false


func _f(key: String, def: float) -> float:
	return float(data().get(key, def))


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _scene() -> Node:
	return get_tree().current_scene


func _blocked() -> bool:
	var pl := _player()
	if pl == null or GameState.dead or EventBus.sleeping or pl.in_tent != null or TimeManager.is_night() or SiegeNight.current != null:
		return true
	var p := pl.global_position
	if Cabin.is_inside(p) or Shed.is_inside(p) or RootChamber.is_inside(p) or pl.is_hidden():
		return true
	# solange ein echtes Wesen unterwegs ist, kommt nichts dazu
	for g: String in ["mauler", "creature", "seeker", "schellenbalg", "watcher", "collector", "collector_take"]:
		if not get_tree().get_nodes_in_group(g).is_empty():
			return true
	return figure != null and is_instance_valid(figure)


func _process(delta: float) -> void:
	_watch_attacker()
	_watch_carcass()
	if not auto:
		return
	if TimeManager.day != _day:
		_day = TimeManager.day
		_new_day()
	var pl := _player()
	if pl == null:
		return
	_check_house(pl)
	# etwas ist einem gefolgt: es taucht näher wieder auf (zählt nicht gegen die Tageszahl)
	if _follow_at > 0.0 and Time.get_ticks_msec() / 1000.0 >= _follow_at:
		if not _blocked():
			_follow_at = -1.0
			follow_pending = true
			if not _start_random(true):
				follow_pending = false
		elif TimeManager.is_night():
			_follow_at = -1.0
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = _f("check_seconds", 30.0) * _rng.randf_range(0.6, 1.5)
	# weiter draußen entscheidet WalkAdventure, was geschieht (26.12.) – hier nur noch die Nähe der Hütte
	if WalkAdventure.current and WalkAdventure.current.auto and WalkAdventure.current.far_out(pl.global_position):
		return
	if left <= 0 or _blocked() or Time.get_ticks_msec() - _last_ms < int(_f("min_gap_seconds", 160.0) * 1000.0):
		return
	if Vector2(pl.global_position.x, pl.global_position.z).length() < _f("min_cabin_distance", 32.0):
		return
	if _rng.randf() >= _f("chance_per_check", 0.22):
		return
	if _start_random(false):
		left -= 1


func _new_day() -> void:
	left = 0
	if TimeManager.day < int(_f("from_day", 2)):
		return
	var r: Array = data().get("per_day", [1, 3])
	left = _rng.randi_range(int(r[0]), int(r[1])) + int(_f("per_day_stage_bonus", 1.0)) * maxi(WorldState.stage() - 1, 0)


# --- Ausgang ---------------------------------------------------------------------------------

## Chance, dass aus einer Begegnung ein echter Angriff wird (0..1). Steigt mit den Tagen und der Talstufe.
func attack_chance(boosted: bool = false) -> float:
	var o: Dictionary = data().get("outcome", {})
	if Story.phase < int(o.get("attack_from_phase", 2)):
		return 0.0
	var c := float(o.get("attack_base", 0.03)) + float(o.get("attack_per_day", 0.004)) * maxf(float(TimeManager.day - int(_f("from_day", 2))), 0.0) \
		+ float(o.get("attack_per_stage", 0.03)) * float(WorldState.stage())
	if boosted:
		c *= float(o.get("follow_boost", 2.5))
	return clampf(c, 0.0, float(o.get("attack_max", 0.15)) * (float(o.get("follow_boost", 2.5)) if boosted else 1.0))


func roll_outcome(boosted: bool = false) -> String:
	var o: Dictionary = data().get("outcome", {})
	var r := _rng.randf()
	var a := attack_chance(boosted)
	if r < a:
		return "attack"
	r -= a
	if r < float(o.get("bluff", 0.14)):
		return "bluff"
	r -= float(o.get("bluff", 0.14))
	if r < float(o.get("stalk", 0.22)) and not boosted:
		return "stalk"
	return "scare"


# --- Auswahl ---------------------------------------------------------------------------------

func _kinds() -> Dictionary:
	return data().get("kinds", {})


func _tree_near(pl: Player, dmin: float, dmax: float, ahead: bool) -> Vector4:
	var pp := pl.global_position
	var fwd := -pl.camera.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var found: Array[Vector4] = []
	for t in Forest.trees:
		var to := Vector3(t.x - pp.x, 0, t.z - pp.z)
		var d := to.length()
		if d < dmin or d > dmax:
			continue
		if ahead and fwd.dot(to / d) < 0.55:
			continue
		if Vector2(t.x, t.z).length() < _f("min_cabin_distance", 32.0):
			continue
		found.append(t)
		if found.size() >= 30:
			break
	# draußen im großen Wald (vorher gab es „hinter dem Baum“ und „oben im Baum“ nur im Tal, 26.12.)
	if found.is_empty():
		for t in WildForest.trees_near(pp, dmax):
			var to2 := Vector3(t.x - pp.x, 0, t.z - pp.z)
			var d2 := to2.length()
			if d2 >= dmin and d2 <= dmax and not (ahead and fwd.dot(to2 / d2) < 0.55):
				found.append(t)
	if found.is_empty():
		return Vector4.ZERO
	return found[_rng.randi() % found.size()]


func available(kind: String) -> bool:
	var pl := _player()
	if pl == null:
		return false
	var k: Dictionary = _kinds().get(kind, {})
	if float(k.get("weight", 0.0)) <= 0.0:
		return false
	var pp := pl.global_position
	match kind:
		"behind_tree", "treetop":
			var d: Array = k.get("distance", [16, 30])
			return _tree_near(pl, float(d[0]), float(d[1]), true) != Vector4.ZERO
		"pacing":
			return Vector2(pl.velocity.x, pl.velocity.z).length() > 1.0
		"at_stream":
			return Terrain.stream_distance(pp.x, pp.z) < float(k.get("stream_within", 55.0))
		"carcass":
			return TimeManager.day - _carcass_day >= int(k.get("every_days", 2)) and carcass == null and AnimalRig.has_model("deer")
		"call":
			return SoundBank.has_recording("day_call")
		"fleeing_deer":
			return WorldState.stage() < 3
	return true


func _start_random(follow: bool) -> bool:
	var pool := {}
	for k: String in _kinds():
		if k == last_kind or not available(k):
			continue
		# wer einem gefolgt ist, zeigt sich selbst – keine Rehe, kein Kadaver
		if follow and not (k in FIGURE_KINDS):
			continue
		pool[k] = float(_kinds()[k].get("weight", 1.0))
	var total := 0.0
	for k: String in pool:
		total += float(pool[k])
	if total <= 0.0:
		return false
	var r := _rng.randf() * total
	for k: String in pool:
		r -= float(pool[k])
		if r <= 0.0:
			return force(k, "", follow)
	return false


## Löst eine Begegnung aus (Tests: mit festem Ausgang). Gibt false zurück, wenn gerade kein Platz dafür ist.
func force(kind: String, outcome: String = "", follow: bool = false, who: String = "") -> bool:
	_who = who
	var pl := _player()
	if pl == null:
		return false
	var ok := false
	var out := outcome if outcome != "" else roll_outcome(follow)
	match kind:
		"fleeing_deer": ok = _fleeing_deer(pl)
		"carcass": ok = _carcass(pl)
		"call": ok = _call(pl)
		"scurry": ok = _scurry(pl)
		_:
			# die Stelle wird gewürfelt (Baum, Ufer) – ein paar Versuche, bis eine passt
			for i in 8:
				ok = _spawn_figure(pl, kind, out, follow)
				if ok:
					break
	follow_pending = false
	if ok:
		_last_ms = Time.get_ticks_msec()
		last_kind = kind
		last_outcome = out if (kind in FIGURE_KINDS or kind == "at_house") else "scare"
		print("[Tagbegegnung] %s (Tag %d, %.1f Uhr)" % [kind, TimeManager.day, TimeManager.hour])
	return ok


var _who := ""             ## erzwungene Gestalt
var last_who := ""


## Irgendeine Figur-Art, die hier gerade geht (WalkAdventure). near = dichter dran (im Nebel).
func random_figure(outcome: String = "", who: String = "", near: bool = false) -> bool:
	if figure != null and is_instance_valid(figure):
		return false
	var pool: Array = FIGURE_KINDS.filter(func(k: String) -> bool: return k != last_kind and available(k) and not (outcome == "attack" and k == "treetop"))
	pool.shuffle()
	for k: String in pool:
		if force(k, outcome, near, who):
			return true
	return false


## Etwas zeigt sich in einer Weile noch einmal, näher.
func follow_later(seconds: float = -1.0) -> void:
	var r: Array = data().get("outcome", {}).get("follow_seconds", [30, 90])
	_follow_at = Time.get_ticks_msec() / 1000.0 + (seconds if seconds > 0.0 else _rng.randf_range(float(r[0]), float(r[1])))


## Der Verfolger zeigt sich: hinter einem, schon im Anlauf (WalkAdventure „follower“).
func force_behind(who: String) -> bool:
	var pl := _player()
	if pl == null or (figure != null and is_instance_valid(figure)):
		return false
	var fwd := -pl.camera.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	for i in 8:
		var p := _ground(pl.global_position - fwd.rotated(Vector3.UP, _rng.randf_range(-0.7, 0.7)) * _rng.randf_range(13.0, 18.0))
		if not _free_spot(p):
			continue
		var f := _make(who, "back_turned", "attack", Vector3.RIGHT, Vector3.ZERO)
		f.global_position = p
		f.rotation.y = atan2(-fwd.x, -fwd.z)
		f.pounce = true
		figure = f
		return true
	return false


func _make(who: String, kind: String, outcome: String, dir: Vector3, anchor: Vector3) -> DayFigure:
	var f := DayFigure.new()
	f.what = who
	f.mode = kind
	f.outcome = outcome
	f.conf = data()
	f.move_dir = dir
	f.anchor = anchor
	_scene().add_child(f)
	f.attack_now.connect(_on_attack.bind(who))
	f.done.connect(_on_done)
	last_who = who
	ThreatDirector.note_debut(who)
	return f


## Wer zeigt sich? Vor Phase 2 die Kreatur; danach gemischt (figure.who), selten zweimal derselbe.
func _what(_outcome: String) -> String:
	if _who != "":
		return _who
	var all: Dictionary = data().get("figure", {}).get("who", {})
	var pool := {}
	for k: String in all:
		var d: Dictionary = all[k]
		if Story.phase < int(d.get("phase", 0)) or TimeManager.day < int(d.get("from_day", 1)) or not ThreatDirector.debut_ok(k):
			continue
		pool[k] = float(d.get("weight", 1.0)) * (0.2 if k == last_who else 1.0)
	var total := 0.0
	for k: String in pool:
		total += float(pool[k])
	var r := _rng.randf() * total
	for k: String in pool:
		r -= float(pool[k])
		if r <= 0.0:
			return k
	return "creature"


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, Terrain.height_at(p.x, p.z), p.z)


func _free_spot(p: Vector3) -> bool:
	return not Animal._blocked(p) and absf(p.x) < WorldMap.limit() - 8.0 and absf(p.z) < WorldMap.limit() - 8.0


func _spawn_figure(pl: Player, kind: String, outcome: String, follow: bool) -> bool:
	if figure != null and is_instance_valid(figure):
		return false
	var k: Dictionary = _kinds().get(kind, data().get(kind, {}))
	var closer := float(data().get("outcome", {}).get("follow_closer", 0.65)) if follow else 1.0
	var pp := pl.global_position
	var fwd := -pl.camera.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.05 else Vector3.FORWARD
	var side := Vector3(-fwd.z, 0, fwd.x)
	var pos := Vector3.INF
	var yaw := 0.0
	var dir := Vector3.RIGHT
	var anchor := Vector3.ZERO
	var dr: Array = k.get("distance", [20, 40])
	match kind:
		"crossing":
			# weit voraus quer über den Weg: startet seitlich außerhalb des Blicks
			var d := _rng.randf_range(float(dr[0]), float(dr[1])) * closer
			var s := 1.0 if _rng.randf() < 0.5 else -1.0
			dir = -side * s
			pos = pp + fwd * d + side * s * float(k.get("length", 42.0)) * 0.5
		"behind_tree":
			var t := _tree_near(pl, float(dr[0]) * closer, float(dr[1]) * closer, true)
			if t == Vector4.ZERO:
				return false
			anchor = Vector3(t.x, t.y, t.z)
			var from := (anchor - pp)
			from.y = 0.0
			from = from.normalized()
			# hinter dem Stamm, eine Schulter schaut hervor
			pos = anchor + from * (t.w + 0.45) + Vector3(-from.z, 0, from.x) * (t.w + 0.2) * (1.0 if _rng.randf() < 0.5 else -1.0)
			yaw = atan2(from.x, from.z)   # Gesicht zum Spieler
		"pacing":
			var sr: Array = k.get("side", [20, 28])
			var s2 := 1.0 if _rng.randf() < 0.5 else -1.0
			pos = pp + side * s2 * _rng.randf_range(float(sr[0]), float(sr[1])) * closer - fwd * 4.0
			yaw = atan2(-fwd.x, -fwd.z)
		"treetop":
			var t2 := _tree_near(pl, float(dr[0]), float(dr[1]), true)
			if t2 == Vector4.ZERO:
				return false
			anchor = Vector3(t2.x, t2.y, t2.z)
			var hr: Array = k.get("height", [5.5, 8.0])
			var to_me := (pp - anchor)
			to_me.y = 0.0
			to_me = to_me.normalized()
			pos = anchor + to_me * (t2.w + 0.25) + Vector3(0, _rng.randf_range(float(hr[0]), float(hr[1])), 0)
			yaw = atan2(-to_me.x, -to_me.z)
		"at_stream":
			for i in 10:
				var z := pp.z + _rng.randf_range(-float(dr[1]), float(dr[1]))
				var sx := Terrain.stream_x_at(z) + (2.2 if _rng.randf() < 0.5 else -2.2)
				var c := Vector3(sx, 0, z)
				var dd := Vector2(sx - pp.x, z - pp.z).length()
				if dd >= float(dr[0]) * closer and dd <= float(dr[1]) and Terrain.water_level_at(sx, z) < Terrain.height_at(sx, z) - 0.05:
					pos = c
					var away := c - pp
					yaw = atan2(-away.x, -away.z)   # Rücken zum Spieler
					break
		"back_turned":
			# steht mitten im Weg, den Rücken zu einem – reglos
			var d2 := _rng.randf_range(float(dr[0]), float(dr[1])) * closer
			pos = pp + fwd.rotated(Vector3.UP, _rng.randf_range(-0.25, 0.25)) * d2
			yaw = atan2(-fwd.x, -fwd.z)
		"at_house":
			# auf dem First oder an der Hauswand, von dort, wo man herkommt, zu sehen
			var to_pl := Vector3(pp.x, 0, pp.z).normalized()
			if _rng.randf() < 0.5:
				pos = Vector3(_rng.randf_range(-2.5, 2.5), Cabin.WALL_TOP + Cabin.ROOF_RISE - 0.05, 0.0)
			else:
				pos = Vector3(to_pl.x * (Cabin.HALF_X + 0.9), 0, to_pl.z * (Cabin.HALF_Z + 0.9))
				pos.x = clampf(pos.x, -Cabin.HALF_X - 0.9, Cabin.HALF_X + 0.9)
				pos.z = clampf(pos.z, -Cabin.HALF_Z - 0.9, Cabin.HALF_Z + 0.9)
				if absf(pos.x) < Cabin.HALF_X + 0.5 and absf(pos.z) < Cabin.HALF_Z + 0.5:
					pos.z = (Cabin.HALF_Z + 0.9) * signf(to_pl.z if absf(to_pl.z) > 0.01 else 1.0)
				pos.y = Terrain.height_at(pos.x, pos.z)
			yaw = atan2(-to_pl.x, -to_pl.z)
		_:
			return false
	if pos == Vector3.INF:
		return false
	if kind != "treetop" and kind != "at_house":
		if not _free_spot(pos):
			return false
		pos = _ground(pos)
	# nichts entsteht im Blick: nah und sichtbar → lieber gar nicht
	if kind != "crossing" and kind != "back_turned" and Unease.current and Unease.current.sees(pos + Vector3(0, 1.1, 0), 22.0):
		return false
	var who := _what(outcome)
	# vom Baum und vom Dach herab greift nichts an
	var out := "scare" if (kind in ["treetop", "at_house"] and outcome in ["bluff", "attack"]) else outcome
	var forced := _who != "" and outcome == "attack"   # WalkAdventure hat sich für einen echten Gegner entschieden
	if out == "attack" and (not get_tree().get_nodes_in_group("mauler").is_empty() or who == "scurrier"
			or (not forced and Story.phase < int(data().get("outcome", {}).get("attack_from_phase", 2)))):
		out = "bluff"   # der Huscher ist am Tag nur ein Schatten (Christian 19.12.)
	var f := _make(who, kind, out, dir, anchor)
	f.global_position = pos
	f.rotation.y = yaw
	if kind == "back_turned" and Unease.current and Unease.current.sees(pos + Vector3(0, 1.1, 0)):
		Unease.current._fade_in(f, 5.0)   # steht weit voraus im Blick: langsam aus dem Dunst
	figure = f
	return true


func _on_done(outcome: String, was_seen: bool) -> void:
	figure = null
	if outcome == "stalk" and was_seen:
		var o: Dictionary = data().get("outcome", {})
		var r: Array = o.get("follow_seconds", [30, 90])
		_follow_at = Time.get_ticks_msec() / 1000.0 + _rng.randf_range(float(r[0]), float(r[1]))


## Zeit bis zum Wiederauftauchen abkürzen (Tests).
func follow_due() -> bool:
	return _follow_at > 0.0


# --- Echter Angriff am Tag: schwächer als nachts -----------------------------------------------------------

func _on_attack(at: Transform3D, who: String = "mauler") -> void:
	if who == "seeker":
		var pl := _player()
		var sk := Seeker.spawn_day(_scene(), pl.global_position, at.origin)
		sk.rotation.y = at.basis.get_euler().y + PI
		sk._investigate(pl.global_position)
		return
	var d: Dictionary = data().get("day_attack", {})
	var m := Mauler.new()
	m.name = "MaulerDay"
	_scene().add_child(m)
	m.cfg = m.cfg.duplicate()
	m.cfg.hit_damage *= float(d.get("damage_factor", 0.5))
	m.cfg.hunt_time = float(d.get("hunt_seconds", 60.0))
	m.cfg.lose_time = float(d.get("lose_seconds", 12.0))
	m.cfg.return_chance = 0.0
	m.set_meta("day_hunt", true)
	m.loud = true   # fängt genauso an wie der Scheinangriff
	m.global_transform = Transform3D(Basis(Vector3.UP, at.basis.get_euler().y + PI), at.origin)   # der echte schaut nach +z
	m.awareness.value = 1.0
	m._enter(Mauler.State.WARN)
	attacker = m


func _watch_attacker() -> void:
	if attacker == null:
		return
	if not is_instance_valid(attacker):
		attacker = null
		return
	var need := int(data().get("day_attack", {}).get("flee_after_hits", 1))
	if attacker.hits >= need and not (attacker.state in [Mauler.State.FLEE, Mauler.State.LEAVE]):
		attacker._flee("day")
		attacker._flee_until = 6.0
	elif attacker.hits >= need and attacker.state == Mauler.State.FLEE and attacker._t > 6.0:
		attacker._enter(Mauler.State.LEAVE)


# --- Rückkehr zur Hütte: etwas ist am Haus ---------------------------------------------------------------

func _check_house(pl: Player) -> void:
	var h: Dictionary = data().get("at_house", {})
	var d := Vector2(pl.global_position.x, pl.global_position.z).length()
	_away_max = maxf(_away_max, d)
	var tr: Array = h.get("trigger_m", [45, 75])
	if d < float(tr[0]) * 0.6:
		_away_max = 0.0   # wieder daheim
		return
	if _away_max < float(h.get("away_m", 110.0)) or d > float(tr[1]) or d < float(tr[0]):
		return
	_away_max = 0.0
	if _house_done_day == TimeManager.day or TimeManager.day < int(_f("from_day", 2)) or _blocked():
		return
	if _rng.randf() < float(h.get("chance", 0.3)):
		_house_done_day = TimeManager.day
		force("at_house", "scare")


# --- Tiere als Vorboten --------------------------------------------------------------------------------

func _wildlife() -> Wildlife:
	for n in _scene().get_children():
		if n is Wildlife:
			return n
	return null


func _maybe_follow(kind: String) -> void:
	if _rng.randf() < float(_kinds().get(kind, {}).get("follow_chance", 0.3)):
		var r: Array = data().get("outcome", {}).get("follow_seconds", [30, 90])
		_follow_at = Time.get_ticks_msec() / 1000.0 + _rng.randf_range(float(r[0]), float(r[1]))


## Rehe rennen einem entgegen und vorbei – weg von dort, wo man gerade hinwill.
func _fleeing_deer(pl: Player) -> bool:
	var wl := _wildlife()
	if wl == null:
		return false
	var k: Dictionary = _kinds().get("fleeing_deer", {})
	var pp := pl.global_position
	var fwd := -pl.camera.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.05 else Vector3.FORWARD
	var c := _ground(pp + fwd * _rng.randf_range(26.0, 40.0))
	if not _free_spot(c):
		return false
	var src := c + fwd * 12.0
	var cr: Array = k.get("count", [3, 5])
	var made := 0
	for i in _rng.randi_range(int(cr[0]), int(cr[1])):
		var a := wl.spawn_test("deer", c + Vector3(_rng.randf_range(-4.0, 4.0), 0, _rng.randf_range(-3.0, 3.0)))
		if a:
			a._flee_from(src + Vector3(_rng.randf_range(-3.0, 3.0), 0, 0), 7.5)
			made += 1
	if made == 0:
		return false
	SoundBank.play_at(_scene(), "twig", src + Vector3(0, 1, 0), 0.0, 0.8)
	SoundBank.play_rec(_scene(), "deer_panic", c + Vector3(0, 1, 0), 2.0, 80.0)
	_maybe_follow("fleeing_deer")
	return true


## Ein frisch gerissenes Reh, noch dampfend. Kein Kommentar, kein Fund.
static func build_carcass() -> Node3D:
	var n := Node3D.new()
	n.name = "DayCarcass"
	var model := Node3D.new()
	model.name = "Model"
	n.add_child(model)
	if AnimalRig.build(model, "deer") == null:
		n.free()
		return null
	# liegt auf der Seite
	model.rotation = Vector3(0, 0, deg_to_rad(88.0))
	model.position = Vector3(0, 0.22, 0)
	for ap in model.find_children("*", "AnimationPlayer", true, false):
		(ap as AnimationPlayer).stop()
	var blood := StandardMaterial3D.new()
	blood.albedo_color = Color(0.22, 0.015, 0.02)
	blood.roughness = 0.35
	for i in 4:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.35 + 0.22 * float(i % 3)
		c.bottom_radius = c.top_radius
		c.height = 0.012
		c.radial_segments = 14
		mi.mesh = c
		mi.material_override = blood
		mi.position = Vector3(-0.3 + 0.35 * float(i), 0.03 + 0.002 * float(i), 0.25 - 0.3 * float(i % 2))
		mi.scale = Vector3(1.0, 1.0, 0.6 + 0.2 * float(i % 2))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
	var steam := ParticlesKit.plume(12, 4.0)
	steam.name = "Steam"
	steam.scale_amount_min = 0.25
	steam.scale_amount_max = 0.5
	steam.initial_velocity_min = 0.15
	steam.initial_velocity_max = 0.35
	steam.position = Vector3(0, 0.45, 0)
	steam.color = Color(1.6, 1.6, 1.6, 0.5)
	n.add_child(steam)
	for c in n.find_children("*", "CollisionObject3D", true, false):
		c.queue_free()
	return n


func _carcass(pl: Player) -> bool:
	var k: Dictionary = _kinds().get("carcass", {})
	var dr: Array = k.get("distance", [14, 26])
	var pp := pl.global_position
	var fwd := -pl.camera.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.05 else Vector3.FORWARD
	for i in 8:
		var p := _ground(pp + fwd.rotated(Vector3.UP, _rng.randf_range(-0.45, 0.45)) * _rng.randf_range(float(dr[0]), float(dr[1])))
		if not _free_spot(p) or (Unease.current and Unease.current.sees(p + Vector3(0, 0.4, 0), 18.0)):
			continue
		var n := build_carcass()
		if n == null:
			return false
		_scene().add_child(n)
		n.global_position = p
		n.rotation.y = _rng.randf() * TAU
		carcass = n
		_carcass_day = TimeManager.day
		_carcass_until = TimeManager.get_total_hours() + float(k.get("hours", 3.0))
		_maybe_follow("carcass")
		return true
	return false


func _watch_carcass() -> void:
	if carcass == null:
		return
	if not is_instance_valid(carcass):
		carcass = null
		return
	var pl := _player()
	# weg, wenn man weit fort ist oder die Zeit um ist – aber nie vor den Augen
	var far := pl == null or pl.global_position.distance_to(carcass.global_position) > 130.0
	var old := TimeManager.get_total_hours() > _carcass_until
	if far or (old and not (Unease.current and Unease.current.sees(carcass.global_position + Vector3(0, 0.4, 0), 130.0))):
		carcass.queue_free()
		carcass = null


## Der Huscher am Tag: nur ein Schatten, der einmal zwischen den Bäumen durchs Bild schießt (Christian 19.12.:
## „eher als Effekt … man kann ihn ab und zu huschen sehen und bekommt Angst. Wohldosiert“).
func _scurry(pl: Player) -> bool:
	var k: Dictionary = _kinds().get("scurry", {})
	var dr: Array = k.get("distance", [14, 28])
	var pp := pl.global_position
	var fwd := -pl.camera.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.05 else Vector3.FORWARD
	var side := Vector3(-fwd.z, 0, fwd.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
	for i in 8:
		var d := _rng.randf_range(float(dr[0]), float(dr[1]))
		var mid := pp + fwd.rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5)) * d
		var half := float(k.get("length", 14.0)) * 0.5
		var from := mid - side * half
		var to := mid + side * half
		if not _free_spot(from) or not _free_spot(to) or not _free_spot(mid):
			continue
		Scurrier.spawn_effect(_scene(), from, to)
		var fe: Dictionary = data().get("fear", {})
		if _rng.randf() < float(k.get("fear_chance", fe.get("chance", 0.55))):
			var a: Array = fe.get("amount", [0.25, 0.6])
			var amt := _rng.randf_range(float(a[0]), float(a[1]))
			get_tree().create_timer(_rng.randf_range(0.6, 1.4)).timeout.connect(func() -> void: EventBus.fear_spike.emit(amt))
		return true
	return false


## Jemand ruft aus dem Wald – klar und freundlich. Nur mit Aufnahmen (assets/audio/sfx/day_call_01.ogg …).
func _call(pl: Player) -> bool:
	if not SoundBank.has_recording("day_call"):
		return false
	var k: Dictionary = _kinds().get("call", {})
	var dr: Array = k.get("distance", [40, 75])
	var a := _rng.randf() * TAU
	var p := _ground(pl.global_position + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(float(dr[0]), float(dr[1])))
	SoundBank.play_rec(_scene(), "day_call", p + Vector3(0, 1.6, 0), float(k.get("db", 0.0)), float(dr[1]) * 2.0)
	_maybe_follow("call")
	return true
