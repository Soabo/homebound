class_name WalkAdventure
extends Node
## Unterwegs im Wald (Kind des ThreatDirectors, Werte data/threat/walks.json). Christian 26.12.2026: „Bisher habe ich immer nur den
## Zerfleischer tagsüber auf Reisen gesehen … Mach aus den Waldspaziergängen ein richtiges Abenteuer, wo man nicht weiß, was passiert.“
## Zählt gegangene Meter weitab der Hütte; alle paar Hundert Schritte geschieht etwas: Schritte, die mitlaufen, eine Spur zu einem Fund,
## ein verlorener Rucksack (oder etwas, das so aussieht), ein verlassenes Lager, Klopfen im Wald, ein stürzender Baum, Nebel, Stille –
## und echte Gegner aus der ganzen Familie, nie zweimal hintereinander derselbe. Kein Kommentar, kein Zeichen, das den Ernstfall verrät.

const PATH := "res://data/threat/walks.json"

static var current: WalkAdventure
static var _data: Dictionary = {}

var td: Node
var auto := true
var history: Array = []          ## zuletzt Geschehenes (neueste hinten)
var dangers: Array = []          ## zuletzt aufgetretene Gegner
var danger_left := 0
var mood := 1.0                  ## Tagesstimmung: < 1 = viel los, > 1 = ruhig
var next_m := 100.0              ## so viele Meter noch
var since_danger := 999.0
var follower: Dictionary = {}
var lure: Dictionary = {}
var tree: Dictionary = {}
var fog: Dictionary = {}
var pack: Dictionary = {}
var props: Array = []            ## [{node, until}] – verschwindet ungesehen und fern
var _alarm: float = -1.0
var _today: Dictionary = {}
var _camp_day := -100
var _day := -1
var _prev := Vector3.INF
var _last_ms := -1000000
var _retry := 0.0
var _n := 0
var _rng := RandomNumberGenerator.new()


static func data() -> Dictionary:
	if _data.is_empty():
		_data = DataDB.load_json(PATH)
	return _data


func _ready() -> void:
	current = self
	_rng.randomize()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night-test") or a.begins_with("--walk-test") or a.begins_with("--screenshot-tour"):
			auto = false


func _exit_tree() -> void:
	DayNightEnvironment.extra_fog = 0.0
	if current == self:
		current = null


func get_state() -> Dictionary:
	return {"history": history.duplicate(), "dangers": dangers.duplicate(), "left": danger_left, "mood": mood, "next": next_m, "day": _day,
		"today": _today.duplicate(), "camp": _camp_day, "since": since_danger}


func set_state(s: Dictionary) -> void:
	history = (s.get("history", []) as Array).duplicate()
	dangers = (s.get("dangers", []) as Array).duplicate()
	danger_left = int(s.get("left", 0))
	mood = float(s.get("mood", 1.0))
	next_m = float(s.get("next", 100.0))
	_day = int(s.get("day", -1))
	_today = (s.get("today", {}) as Dictionary).duplicate()
	_camp_day = int(s.get("camp", -100))
	since_danger = float(s.get("since", 999.0))
	_prev = Vector3.INF


# --- kleine Helfer ----------------------------------------------------------------------------------------

func _f(key: String, def: float) -> float:
	return float(data().get(key, def))


func _range(a: Array) -> float:
	return _rng.randf_range(float(a[0]), float(a[1]))


func _k(kind: String) -> Dictionary:
	return (data().get("kinds", {}) as Dictionary).get(kind, {})


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _scene() -> Node:
	return get_tree().current_scene


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, Terrain.height_at(p.x, p.z), p.z)


func _sees(p: Vector3, far: float = 110.0) -> bool:
	return Unease.current != null and Unease.current.sees(p, far)


func _pick(weights: Dictionary) -> String:
	var total := 0.0
	for k: String in weights:
		total += float(weights[k])
	var r := _rng.randf() * total
	for k: String in weights:
		r -= float(weights[k])
		if r <= 0.0:
			return k
	return "" if weights.is_empty() else String(weights.keys()[0])


static func _flat_len(a: Vector3) -> float:
	return Vector2(a.x, a.z).length()


func far_out(p: Vector3) -> bool:
	return _flat_len(p) > _f("home_m", 90.0)


## Blick- bzw. Laufrichtung
func _heading(pl: Player) -> Vector3:
	var v := Vector3(pl.velocity.x, 0, pl.velocity.z)
	if v.length() < 1.0:
		v = -pl.camera.global_transform.basis.z
		v.y = 0.0
	return v.normalized() if v.length() > 0.05 else Vector3.FORWARD


## Freie, halbwegs ebene Stelle voraus, am liebsten gleich neben dem Weg. Nie im Blick. INF = keine.
func _spot(pl: Player, dmin: float, dmax: float, spread: float = 0.7, unseen: bool = true) -> Vector3:
	var h := _heading(pl)
	var on_trail := WorldMap.trail_info(pl.global_position.x, pl.global_position.z).x < 3.5
	var best := Vector3.INF
	for i in 40:
		var p := _ground(pl.global_position + h.rotated(Vector3.UP, _rng.randf_range(-spread, spread)) * _rng.randf_range(dmin, dmax))
		if Animal._blocked(p) or absf(p.x) > WorldMap.limit() - 12.0 or absf(p.z) > WorldMap.limit() - 12.0 or _flat_len(p) < 60.0:
			continue
		if Terrain.water_level_at(p.x, p.z) > p.y - 0.15 or Terrain.road_distance(p.x, p.z) < 3.0 or not WorldMap.cut_at(Vector2(p.x, p.z)).is_empty():
			continue
		if absf(Terrain.height_at(p.x + 1.2, p.z) - Terrain.height_at(p.x - 1.2, p.z)) > 0.9 or absf(Terrain.height_at(p.x, p.z + 1.2) - Terrain.height_at(p.x, p.z - 1.2)) > 0.9:
			continue
		if unseen and _sees(p + Vector3(0, 0.4, 0)):
			continue
		var t := WorldMap.trail_info(p.x, p.z).x
		if on_trail and (t < 1.3 or t > 5.5):
			if best == Vector3.INF and t >= 1.3:
				best = p
			continue
		return p
	return best


func _blocked(pl: Player) -> bool:
	if GameState.dead or GameState.ending_lock or EventBus.sleeping or Story.ending_running or pl.in_tent != null or pl.input_locked or pl.is_hidden() or pl.grabbed_by != null:
		return true
	if SiegeNight.current != null or bool(td.call("siege_tonight")) or RootChamber.is_inside(pl.global_position) or Collector.under_roof(pl):
		return true
	if CollectorDirector.active(get_tree()) or GlassDirector.active(get_tree()) or ShineDirector.active(get_tree()):
		return true
	for g: String in ["mauler", "creature", "seeker", "schellenbalg", "watcher", "drone", "day_figure"]:
		if not get_tree().get_nodes_in_group(g).is_empty():
			return true
	return busy()


## Läuft gerade etwas von hier?
func busy() -> bool:
	return not follower.is_empty() or not lure.is_empty() or not tree.is_empty() or not pack.is_empty() or _alarm > 0.0


# --- Hauptschleife ----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var pl := _player()
	if pl == null or not pl.is_inside_tree() or _scene() == null:
		return
	_run_follower(delta, pl)
	_run_lure(delta, pl)
	_run_tree(delta, pl)
	_run_fog(delta, pl)
	_run_pack(delta, pl)
	_run_props(pl)
	_run_alarm(delta, pl)
	if not auto or not GameState.in_game():
		return
	if TimeManager.day != _day:
		_day = TimeManager.day
		roll_day()
	var p := pl.global_position
	var step := 0.0 if _prev == Vector3.INF else _flat_len(p - _prev)
	_prev = p
	if step > 5.0 or not far_out(p):
		return
	next_m -= step
	since_danger += step
	_retry -= delta
	if next_m > 0.0 or _retry > 0.0 or TimeManager.day < int(_f("from_day", 2)) or Time.get_ticks_msec() - _last_ms < int(_f("min_gap_seconds", 40.0) * 1000.0):
		return
	_retry = 3.0
	if _blocked(pl):
		return
	happen()


func roll_day() -> void:
	_today.clear()
	mood = _range(data().get("mood", [0.6, 1.9]))
	var after_siege := int(td.get("last_siege_day")) == TimeManager.day - 1
	if after_siege:
		mood *= _f("after_siege_mood", 1.5)   # der Tag nach einer Belagerung ist zum Durchatmen da
	next_m = _range(data().get("first_m", [50, 140])) * mood
	var r: Array = data().get("danger_per_day", [1, 2])
	danger_left = 0 if TimeManager.day < int(_f("danger_from_day", 3)) else _rng.randi_range(int(r[0]), int(r[1])) + (int(_f("danger_stage_bonus", 1.0)) if WorldState.stage() >= 2 else 0)
	if after_siege and _rng.randf() < _f("after_siege_no_danger", 0.65):
		danger_left = 0


## Jetzt geschieht etwas. Gibt zurück, was (leer = gerade nichts möglich).
func happen() -> String:
	if danger_due() and _rng.randf() < _f("danger_share", 0.3):
		var d := danger()
		if d != "":
			return d
	var pool := available()
	while not pool.is_empty():
		var k := _pick(pool)
		if start(k):
			return k
		pool.erase(k)
	return ""


func danger_due() -> bool:
	return danger_left > 0 and since_danger >= _f("danger_gap_m", 280.0) and not TimeManager.is_night()


func available() -> Dictionary:
	var out := {}
	var kinds: Dictionary = data().get("kinds", {})
	var recent := history.slice(maxi(history.size() - int(_f("no_repeat", 5.0)), 0))
	for k: String in kinds:
		var d: Dictionary = kinds[k]
		if k in recent or TimeManager.day < int(d.get("from_day", 1)) or Story.phase < int(d.get("phase", 0)) or int(_today.get(k, 0)) >= int(d.get("per_day", 9)):
			continue
		if TimeManager.is_night() and not bool(d.get("night", false)):
			continue
		if bool(d.get("snow", false)) and WorldState.snow < WorldState.config.track_min_snow:
			continue
		if k == "camp" and TimeManager.day - _camp_day < int(d.get("every_days", 2)):
			continue
		if k == "fog" and (not fog.is_empty() or WorldState.weather in ["fog", "storm"]):
			continue
		out[k] = float(d.get("weight", 1.0))
	return out


func _note(kind: String) -> void:
	history.append(kind)
	if history.size() > 12:
		history.pop_front()
	_today[kind] = int(_today.get(kind, 0)) + 1
	_last_ms = Time.get_ticks_msec()
	next_m = _range(data().get("gap_m", [90, 230])) * mood
	print("[Unterwegs] %s (Tag %d, %.1f Uhr)" % [kind, TimeManager.day, TimeManager.hour])


## Ein Ereignis auslösen (auch für Tests). false = gerade kein Platz dafür.
func start(kind: String) -> bool:
	var pl := _player()
	if pl == null:
		return false
	var de := DayEncounters.current
	var ok := false
	match kind:
		"figure": ok = de != null and de.random_figure()
		"deer": ok = de != null and de.available("fleeing_deer") and de.force("fleeing_deer")
		"carcass": ok = de != null and de.available("carcass") and de.force("carcass")
		"scurry": ok = de != null and de.force("scurry")
		"pack": ok = _start_pack()
		"follower": ok = _start_follower()
		"whisper": ok = _whisper(pl)
		"tracks": ok = _tracks(pl)
		"pack_lost": ok = _lost_pack(pl)
		"camp": ok = _camp(pl)
		"lure": ok = _start_lure(pl)
		"tree": ok = _start_tree(pl)
		"fog": ok = _start_fog()
		"hush": ok = _hush(pl)
	if ok:
		_note(kind)
	return ok


# --- Echte Gegner am Tag ----------------------------------------------------------------------------------

func danger_pool() -> Dictionary:
	var out := {}
	var pl := _player()
	var all: Dictionary = data().get("danger", {})
	var recent := dangers.slice(maxi(dangers.size() - 2, 0))
	var c := td.get("config") as ThreatConfig
	for k: String in all:
		var d: Dictionary = all[k]
		if k in recent or TimeManager.day < int(d.get("from_day", 1)) or Story.phase < int(d.get("phase", 0)) or not td.call("debut_ok", k):
			continue
		match k:
			"collector":
				var cd := CollectorDirector.current
				if cd == null or pl == null or TimeManager.day < c.collector_from_day or not cd._far_enough(pl.global_position) \
						or TimeManager.config.night_start_hour - TimeManager.hour < 1.0:
					continue
			"glass":
				var gd := GlassDirector.current
				if gd == null or not gd.awake() or TimeManager.get_total_hours() - gd.last_hunt < c.glass_gap_hours:
					continue
			"shine":
				var sd := ShineDirector.current
				if sd == null or TimeManager.day < c.shine_from_day or not sd._dark_enough():
					continue
		out[k] = float(d.get("weight", 1.0))
	return out


## Einer der Gegner tritt auf – nie derselbe wie bei den letzten zwei Malen. "" = keiner möglich.
func danger(which: String = "") -> String:
	var pool := danger_pool() if which == "" else {which: 1.0}
	while not pool.is_empty():
		var k := _pick(pool)
		if _start_danger(k):
			dangers.append(k)
			if dangers.size() > 6:
				dangers.pop_front()
			danger_left = maxi(danger_left - 1, 0)
			since_danger = 0.0
			_note("!" + k)
			return k
		pool.erase(k)
	return ""


func _start_danger(k: String) -> bool:
	var pl := _player()
	var scene := _scene()
	match k:
		"mauler":
			Mauler.spawn_near(scene, pl.global_position).set_meta("day_hunt", true)
			return true
		"creature":
			# wie jede andere Begegnung: sie kreuzt den Weg, kauert, steht da – nur dass sie diesmal kommt
			var de := DayEncounters.current
			return de != null and de.random_figure("attack", "creature")
		"seeker":
			var at := _spot(pl, 34.0, 52.0, 1.3)
			if at == Vector3.INF:
				return false
			Seeker.spawn_day(scene, pl.global_position, at)
			return true
		"drone":
			var d := AlienDrone.new()
			d.name = "Drone"
			d.walk_center = _ground(pl.global_position + _heading(pl) * 14.0)
			scene.add_child(d)
			return true
		"collector": return CollectorDirector.current.start(CollectorDirector.current.roll_kind())
		"glass": return GlassDirector.current.start() != null
		"shine": return ShineDirector.current.start(ShineDirector.current.roll_kind())
	return false


## Die Drohne hat einen am Tag erfasst: Sie ruft etwas herbei – oder auch nicht.
func on_drone_alarm() -> void:
	_alarm = _range((data()["danger"]["drone"] as Dictionary).get("call_seconds", [5, 10]))


func _run_alarm(delta: float, pl: Player) -> void:
	if _alarm <= 0.0:
		return
	_alarm -= delta
	if _alarm > 0.0:
		return
	var who := _pick((data()["danger"]["drone"] as Dictionary).get("calls", {"nothing": 1.0}))
	if who in ["mauler", "creature"] and Story.phase < 2:
		who = "seeker"
	if who != "nothing" and not GameState.dead and not pl.is_hidden() and not Collector.under_roof(pl):
		_start_danger(who)


# --- Schritte, die mitlaufen ----------------------------------------------------------------------------------

## Jemand geht hinter einem her. Bleibt man stehen, kommen noch ein, zwei Schritte – dann ist es still. Jedes Mal näher.
func _start_follower() -> bool:
	var k := _k("follower")
	follower = {"left": _range(k.get("meters", [45, 110])), "gap": float(k.get("start_m", 11.0)), "t": 0.6, "extra": 0, "walking": false,
		"prev": _player().global_position, "side": false, "dir": _heading(_player()), "out": _pick(k.get("outcome", {"nothing": 1.0})), "life": 0.0}
	return true


func _run_follower(delta: float, pl: Player) -> void:
	if follower.is_empty():
		return
	var p := pl.global_position
	var step := _flat_len(p - (follower["prev"] as Vector3))
	follower["prev"] = p
	follower["life"] += delta
	if step > 5.0 or GameState.dead or pl.is_hidden() or pl.in_tent != null or not far_out(p) or float(follower["life"]) > 240.0 or Collector.under_roof(pl):
		follower.clear()
		return
	follower["left"] -= step
	var v := _flat_len(pl.velocity)
	if v > 0.8:
		follower["walking"] = true
		follower["dir"] = _heading(pl)
	elif follower["walking"]:
		follower["walking"] = false
		follower["extra"] = _rng.randi_range(1, 3)
		var k := _k("follower")
		follower["gap"] = maxf(float(follower["gap"]) - float(k.get("closer_m", 1.6)), float(k.get("end_m", 4.0)))
	follower["t"] -= delta
	if float(follower["t"]) > 0.0:
		return
	if not follower["walking"]:
		if int(follower["extra"]) <= 0:
			if float(follower["left"]) <= 0.0:
				_end_follower(pl)
			return
		follower["extra"] -= 1
	follower["t"] = clampf(1.15 / maxf(v, 1.8), 0.24, 0.62) * _rng.randf_range(0.92, 1.12)
	var dir: Vector3 = follower["dir"]
	var at := _ground(p - dir * float(follower["gap"]))
	# schaut man gerade genau dorthin, ist da nichts – auch kein Schritt
	if _sees(at + Vector3(0, 0.9, 0), 30.0):
		follower["extra"] = 0
		return
	CreatureSounds.play(_scene(), "step", at + Vector3(0, 0.1, 0), -2.0, _rng.randf_range(0.9, 1.05), 34.0)
	# neben der eigenen Spur liegt nachher eine zweite
	follower["side"] = not follower["side"]
	var st := SnowTracks.current
	var ring := st.ring_for("creature") if st else null
	if ring != null and SnowTracks.can_print(at):
		var off := Vector3(-dir.z, 0, dir.x) * (0.75 + (0.16 if follower["side"] else -0.16))
		st.add_print(ring, _ground(at + off), atan2(-dir.x, -dir.z), 1.0, follower["side"])
	if float(follower["left"]) <= -25.0:
		_end_follower(pl)


func _end_follower(_pl: Player) -> void:
	var out := String(follower.get("out", "nothing"))
	follower.clear()
	if out == "strike" and Story.phase < 2:
		out = "figure"
	var de := DayEncounters.current
	if de == null or TimeManager.is_night():
		return
	match out:
		"figure": de.random_figure("scare")
		"strike": de.force_behind("creature")


# --- Flüstern -----------------------------------------------------------------------------------------------

func _whisper(pl: Player) -> bool:
	var side := pl.global_transform.basis.x * (1.0 if _rng.randf() < 0.5 else -1.0)
	return SoundBank.play_rec(_scene(), "creature_whisper", pl.global_position + Vector3(0, 1.6, 0) + side * 1.6 - _heading(pl) * 1.4, -6.0, 14.0)


# --- Rudel ----------------------------------------------------------------------------------------------------

## Mehrere Huscher ziehen durch: ein Schatten links, einer rechts, einer dicht vorn. Sie greifen am Tag nie an.
func _start_pack() -> bool:
	var r: Array = _k("pack").get("count", [3, 5])
	pack = {"left": _rng.randi_range(int(r[0]), int(r[1])), "t": 0.4}
	return true


func _run_pack(delta: float, pl: Player) -> void:
	if pack.is_empty():
		return
	pack["t"] -= delta
	if float(pack["t"]) > 0.0:
		return
	pack["left"] -= 1
	pack["t"] = _range(_k("pack").get("gap_seconds", [1.2, 4.0]))
	var de := DayEncounters.current
	if de and not TimeManager.is_night():
		de._scurry(pl)
	if int(pack["left"]) <= 0:
		pack.clear()
		if de and _rng.randf() < float(_k("pack").get("follow_chance", 0.35)):
			de.follow_later()


# --- Dinge am Weg ----------------------------------------------------------------------------------------------

func _keep(n: Node3D) -> void:
	props.append({"node": n, "until": TimeManager.get_total_hours() + _f("keep_hours", 3.0)})


func _run_props(pl: Player) -> void:
	for i in range(props.size() - 1, -1, -1):
		var d: Dictionary = props[i]
		if not is_instance_valid(d["node"]):
			props.remove_at(i)
			continue
		var n := d["node"] as Node3D
		var dist := n.global_position.distance_to(pl.global_position)
		if n is Changeling and n.has_meta("snap") and not n.get("_fleeing") and dist < float((data()["snap"] as Dictionary).get("range", 2.4)):
			_snap(n as Changeling, pl)
			continue
		var old := TimeManager.get_total_hours() > float(d["until"])
		if (dist > _f("keep_m", 130.0) or (old and dist > 35.0)) and not _sees(n.global_position + Vector3(0, 0.6, 0), 140.0):
			n.queue_free()
			props.remove_at(i)


## Der falsche Rucksack: schnellt hoch, schreit, erwischt einen – und ist mit langen Sätzen fort.
func _snap(ch: Changeling, pl: Player) -> void:
	ch.remove_meta("snap")
	var s: Dictionary = data()["snap"]
	SoundBank.play_at(_scene(), "changeling_shriek", ch.global_position + Vector3(0, 0.8, 0), 0.0, 1.0)
	EventBus.fear_spike.emit(1.0)
	EventBus.screen_shake.emit(0.5)
	pl.take_damage(float(s.get("damage", 9.0)), ch.global_position, "changeling", float(s.get("floor", 15.0)))
	Tasks.flag("changeling_revealed")
	ch._recoil()


func _loot_item() -> Array:
	var w := {}
	var all: Array = data().get("loot", [["food", 1, 1.0]])
	for i in all.size():
		w[str(i)] = float(all[i][2])
	return all[int(_pick(w))]


## Etwas zum Mitnehmen, unsichtbar in einem Ding (Rucksack, Sack). Wird nicht gespeichert.
func _loot(root: Node3D, at: Vector3, size: Vector3) -> ItemPickup:
	var it := _loot_item()
	var p := ItemPickup.new()
	_n += 1
	p.name = "WalkLoot_%d_%d" % [Time.get_ticks_msec(), _n]
	p.item_id = String(it[0])
	p.amount = int(it[1])
	p.position = at
	p.collider_size = size
	p.collider_offset = Vector3(0, size.y * 0.5, 0)
	root.add_child(p)
	p.remove_from_group("persistent")
	return p


func _holder(n: String, at: Vector3, yaw: float) -> Node3D:
	var r := Node3D.new()
	_n += 1
	r.name = "%s_%d" % [n, _n]
	r.position = _ground(at)
	r.rotation.y = yaw
	_scene().add_child(r)
	_keep(r)
	return r


func _fake(kind: String, at: Vector3, face: Vector3, snap: bool) -> Changeling:
	var ch := Changeling.spawn(_scene(), kind, _ground(at), {"mode": "day", "subtle": _rng.randf() < 0.6})
	ch.face_dir(face)
	if snap:
		ch.set_meta("snap", true)
	_keep(ch)
	return ch


func _changeling_ok() -> bool:
	return Story.phase >= (td.get("config") as ThreatConfig).changeling_from_phase and get_tree().get_nodes_in_group("changeling").size() < 2


## Ein Rucksack lehnt neben dem Weg. Meistens hat ihn jemand verloren.
func _lost_pack(pl: Player, fake: int = -1) -> bool:
	var r: Array = _k("pack_lost").get("distance", [18, 34])
	var at := _spot(pl, float(r[0]), float(r[1]))
	if at == Vector3.INF:
		return false
	var to := pl.global_position - at
	if (fake == 1) or (fake < 0 and _changeling_ok() and _rng.randf() < float(_k("pack_lost").get("changeling_share", 0.4))):
		_fake("backpack", at, to, true)
		return true
	_real_pack(at, to)
	return true


func _real_pack(at: Vector3, to: Vector3) -> Node3D:
	var h := _holder("LostPack", at, atan2(to.x, to.z))
	ChangelingModel.real_backpack(h)
	_loot(h, Vector3.ZERO, Vector3(0.42, 0.6, 0.34))
	return h


## Ein Sack mit etwas darin (Christians Altkleidersack)
func _sack(at: Vector3) -> Node3D:
	var h := _holder("LostSack", at, _rng.randf() * TAU)
	VehicleModel.build(h, "clothes_sack", false)
	_loot(h, Vector3.ZERO, Vector3(0.6, 0.55, 0.6))
	return h


# --- Eine Spur im Schnee --------------------------------------------------------------------------------------------

## Fremde Abdrücke beginnen neben dem Weg und führen in den Wald: zu einem Fund, zu etwas, das nur so aussieht – oder sie hören auf.
func _tracks(pl: Player, end: String = "") -> bool:
	var st := SnowTracks.current
	if st == null:
		return false
	var k := _k("tracks")
	var from := _spot(pl, 7.0, 13.0, 0.5, false)
	if from == Vector3.INF:
		return false
	var h := _heading(pl)
	var dir := h.rotated(Vector3.UP, _rng.randf_range(0.5, 1.2) * (1.0 if _rng.randf() < 0.5 else -1.0))
	var length := _range(k.get("length", [24, 42]))
	var p := from
	var pts: Array[Vector3] = []
	var left := false
	while _flat_len(p - from) < length and pts.size() < 90:
		dir = dir.rotated(Vector3.UP, _rng.randf_range(-0.09, 0.09))
		p = _ground(p + dir * 0.72)
		if Animal._blocked(p) or not SnowTracks.can_print(p):
			break
		pts.append(p)
	if pts.size() < 22:
		return false
	var ring: Variant = st.ring_for("creature")
	if ring == null or _rng.randf() < 0.45:
		ring = st.boots()   # manchmal sind es Stiefel
	for i in pts.size() - 1:
		var d := pts[i + 1] - pts[i]
		left = not left
		var side := Vector3(-d.z, 0, d.x).normalized() * (0.13 if left else -0.13)
		st.add_print(ring, _ground(pts[i] + side), atan2(-d.x, -d.z), 1.0, left, 1.0, 0.4)
	var what := end if end != "" else _pick(k.get("end", {"nothing": 1.0}))
	var last := pts[pts.size() - 1]
	if what == "changeling" and not _changeling_ok():
		what = "loot"
	match what:
		"loot":
			if _rng.randf() < 0.5:
				_real_pack(last, from - last)
			else:
				_sack(last)
		"changeling": _fake("backpack" if _rng.randf() < 0.5 else "stump", last, from - last, true)
	return true


# --- Verlassenes Lager -----------------------------------------------------------------------------------------------

func _camp(pl: Player, fake: int = -1) -> bool:
	var k := _k("camp")
	var r: Array = k.get("distance", [26, 44])
	var at := _spot(pl, float(r[0]), float(r[1]), 0.8)
	if at == Vector3.INF or RestSpot.near(at, 25.0, get_tree()):
		return false
	_build_camp(at, pl.global_position - at, fake == 1 or (fake < 0 and _changeling_ok() and _rng.randf() < float(k.get("changeling_share", 0.3))))
	_camp_day = TimeManager.day
	if DayEncounters.current and _rng.randf() < float(k.get("figure_share", 0.35)):
		DayEncounters.current.follow_later(45.0)
	return true


func _build_camp(at: Vector3, to: Vector3, fake: bool) -> Node3D:
	to.y = 0.0
	to = to.normalized()
	var h := _holder("LostCamp", at, atan2(to.x, to.z))
	# Feuerstelle vor dem Zelt, noch warm
	var fp := PlaceKit.on_ground(h, 0.3, 2.6)
	for i in 8:
		var a := TAU * i / 8.0
		PropMeshes.pebble(h, 0.11 + 0.03 * sin(i * 2.1), fp + Vector3(cos(a) * 0.4, 0.03, sin(a) * 0.4), Vector3(i * 31.0, i * 57.0, 0)).material_override = PlaceKit.mat("stone")
	BuildKit.cylinder(h, 0.33, 0.03, fp + Vector3(0, 0.012, 0), BuildKit.color_mat(Color(0.05, 0.045, 0.04), 1.0), false, Vector3.ZERO, -1.0, 12)
	PropMeshes.firewood(h, fp + Vector3(0, 0.09, 0), 0.5, 0.05, 0.0, 25.0)
	var smoke := ParticlesKit.plume(14, 5.0)
	smoke.position = fp + Vector3(0, 0.15, 0)
	smoke.scale_amount_min = 0.3
	smoke.scale_amount_max = 0.7
	smoke.color = Color(0.75, 0.75, 0.78, 0.45)
	h.add_child(smoke)
	VehicleModel.build(_child(h, PlaceKit.on_ground(h, 1.5, 2.1), 40.0), "clothes_sack", false)
	_loot(h, PlaceKit.on_ground(h, 1.5, 2.1), Vector3(0.6, 0.55, 0.6))
	if fake:
		_fake("tent", h.to_global(Vector3.ZERO), to, false)
	else:
		TentModel.build(h, Vector3(2.15, 1.3, 2.2), {"name": "LostTent", "doors": 1})
		BuildKit.collider_box(h, Vector3(2.0, 1.2, 2.0), Vector3(0, 0.6, 0))
	return h


func _child(p: Node3D, at: Vector3, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation_degrees.y = yaw
	p.add_child(n)
	return n


# --- Ein Geräusch im Wald, das aufhört, wenn man kommt ---------------------------------------------------------------------

func _start_lure(pl: Player, end: String = "") -> bool:
	var k := _k("lure")
	var r: Array = k.get("distance", [48, 75])
	var at := _spot(pl, float(r[0]), float(r[1]), 1.5)
	if at == Vector3.INF:
		return false
	var sounds: Dictionary = k.get("sounds", {})
	var ids: Array = sounds.keys().filter(func(id: String) -> bool: return SoundBank.has_recording(id))
	if ids.is_empty():
		return false
	var id: String = ids[_rng.randi() % ids.size()]
	lure = {"at": at, "id": id, "every": sounds[id], "t": 0.0, "life": 0.0, "end": end if end != "" else _pick(k.get("end", {"nothing": 1.0})), "burst": 0}
	if lure["end"] == "loot":
		_sack(at)
	return true


func _run_lure(delta: float, pl: Player) -> void:
	if lure.is_empty():
		return
	var k := _k("lure")
	lure["life"] += delta
	var at: Vector3 = lure["at"]
	var d := _flat_len(at - pl.global_position)
	if float(lure["life"]) > float(k.get("seconds", 150.0)) or d > 150.0 or GameState.dead:
		lure.clear()
		return
	if d < float(k.get("stop_m", 21.0)):
		var end := String(lure["end"])
		lure.clear()
		get_tree().call_group("nature_ambience", "silence_for", _rng.randf_range(14.0, 26.0))
		if end == "figure" and DayEncounters.current and not TimeManager.is_night():
			DayEncounters.current.follow_later(_rng.randf_range(6.0, 16.0))
		return
	lure["t"] -= delta
	if float(lure["t"]) > 0.0:
		return
	# Arbeitsgeräusche kommen in Schüben mit Pausen
	lure["burst"] += 1
	var wait := _range(lure["every"])
	if wait < 3.0 and int(lure["burst"]) % 7 == 0:
		wait += _rng.randf_range(4.0, 9.0)
	lure["t"] = wait
	SoundBank.play_rec(_scene(), String(lure["id"]), at + Vector3(0, 1.3, 0), 2.0, 130.0)


# --- Ein Baum stürzt -----------------------------------------------------------------------------------------------------

## Ein toter Baum steht neben dem Weg. Kommt man heran, knarrt er – und fällt quer vor einem nieder.
func _start_tree(pl: Player) -> bool:
	if not FallenTree.has(FallenTree.DEAD_TREE):
		return false
	var k := _k("tree")
	var a: Array = k.get("ahead", [36, 56])
	var h := _heading(pl)
	var length := _range(k.get("length", [9.0, 12.0]))
	for i in 14:
		var side := Vector3(-h.z, 0, h.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var aim := pl.global_position + h * (_rng.randf_range(float(a[0]), float(a[1])))
		var base := _ground(aim + side * _rng.randf_range(4.0, 5.5))
		var tip := _ground(base - side * length * 0.82)
		if Animal._blocked(base) or Animal._blocked(aim) or _flat_len(base) < 60.0 or Terrain.road_distance(base.x, base.z) < 4.0 or RestSpot.near(base, 16.0, get_tree()):
			continue
		if WorldMap.trail_info(base.x, base.z).x < 1.6 or absf(tip.y - base.y) > length * 0.35:
			continue
		var pivot := Node3D.new()
		_n += 1
		pivot.name = "FallingTree_%d" % _n
		_scene().add_child(pivot)
		FallenTree.dead_tree(pivot, null, Vector3.ZERO, 0.0, 0.3, _rng, length)
		var d := -side
		var slope := atan2(tip.y - base.y, length * 0.82)
		tree = {"node": pivot, "yaw": atan2(-d.z, d.x), "slope": slope, "dir": d, "len": length * 0.86, "t": -1.0, "life": 0.0, "crack": false}
		pivot.global_position = base
		_pose_tree(0.0)
		# so weit vorn ist er meist zu sehen: langsam aus dem Dunst, ein Stamm unter vielen
		if Unease.current and (_sees(base + Vector3(0, 2.0, 0)) or _sees(base + Vector3(0, 6.0, 0))):
			Unease.current._fade_in(pivot, 9.0)
		return true
	return false


func _pose_tree(k: float) -> void:
	var ang := lerpf(deg_to_rad(89.0), float(tree["slope"]), k)
	(tree["node"] as Node3D).basis = Basis(Vector3.UP, float(tree["yaw"])) * Basis(Vector3.BACK, ang)


func _run_tree(delta: float, pl: Player) -> void:
	if tree.is_empty():
		return
	var n := tree["node"] as Node3D
	if not is_instance_valid(n):
		tree.clear()
		return
	var k := _k("tree")
	tree["life"] += delta
	var d := _flat_len(n.global_position - pl.global_position)
	if float(tree["t"]) < 0.0:
		if d < float(k.get("start_m", 17.0)):
			tree["t"] = 0.0
			SoundBank.play_rec(_scene(), "tree_creak", n.global_position + Vector3(0, 4, 0), 4.0, 90.0)
		elif d > 90.0 or float(tree["life"]) > 150.0:
			# nie herangekommen: ungesehen wieder fort (sonst bleibt er einfach ein toter Baum)
			if not _sees(n.global_position + Vector3(0, 4, 0), 140.0):
				n.queue_free()
				tree.clear()
		return
	tree["t"] += delta
	var warn := 1.5
	var t := float(tree["t"])
	if t < warn:
		return
	if not tree["crack"]:
		tree["crack"] = true
		SoundBank.play_rec(_scene(), "wood_crack", n.global_position + Vector3(0, 1, 0), 6.0, 110.0)
		CollectorDirector.crown_snow(_scene(), n.global_position, _rng)
	var f := clampf((t - warn) / float(k.get("fall_seconds", 2.3)), 0.0, 1.0)
	_pose_tree(pow(f, 2.7))
	if f >= 1.0:
		_tree_lands(pl)


func _tree_lands(pl: Player) -> void:
	var n := tree["node"] as Node3D
	var dir: Vector3 = tree["dir"]
	var length := float(tree["len"])
	var a := n.global_position
	var mid := a + dir * length * 0.6
	SoundBank.play_at(_scene(), "thud", mid, 8.0, 0.9, 14.0)
	SoundBank.play_rec(_scene(), "wood_crack", mid, 2.0, 90.0)
	CollectorDirector.crown_snow(_scene(), mid, _rng)
	var d := mid.distance_to(pl.global_position)
	EventBus.screen_shake.emit(clampf(1.0 - d / 30.0, 0.0, 0.7))
	EventBus.noise_made.emit(mid, 30.0)
	# wer genau darunter steht, wird getroffen (tötet nie)
	var rel := pl.global_position - a
	rel.y = 0.0
	var along := rel.dot(dir)
	if along > 0.5 and along < length and (rel - dir * along).length() < 0.9 and pl.in_tent == null and not Collector.under_roof(pl):
		pl.take_damage(float(_k("tree").get("damage", 26.0)), a, "", 15.0)
	var body := StaticBody3D.new()
	body.name = "TrunkBody"
	var cs := CollisionShape3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.2
	c.height = length
	cs.shape = c
	cs.position = Vector3(length * 0.5, 0.25, 0)
	cs.rotation_degrees.z = 90.0
	body.add_child(cs)
	n.add_child(body)
	_keep(n)
	tree.clear()


# --- Nebel ------------------------------------------------------------------------------------------------------------------

## In einer halben Minute sieht man die Hand nicht mehr vor Augen. Darin geht manchmal etwas vorbei.
func _start_fog() -> bool:
	var k := _k("fog")
	fog = {"t": 0.0, "hold": _range(k.get("seconds", [70, 120])), "fig": _rng.randf() < float(k.get("figure_chance", 0.7))}
	get_tree().call_group("nature_ambience", "silence_for", 40.0)
	return true


func _run_fog(delta: float, pl: Player) -> void:
	if fog.is_empty():
		return
	var k := _k("fog")
	var rise := float(k.get("rise_seconds", 28.0))
	var hold := float(fog["hold"])
	var fall := float(k.get("fall_seconds", 45.0))
	if (not far_out(pl.global_position) or GameState.dead) and float(fog["t"]) < rise + hold:
		fog["t"] = rise + hold + fall * (1.0 - clampf(DayNightEnvironment.extra_fog, 0.0, 1.0))
	fog["t"] += delta
	var t := float(fog["t"])
	var amount := smoothstep(0.0, rise, t) * (1.0 - smoothstep(rise + hold, rise + hold + fall, t))
	DayNightEnvironment.extra_fog = amount * float(k.get("amount", 0.95))
	if bool(fog["fig"]) and t > rise + hold * 0.45:
		fog["fig"] = false
		if DayEncounters.current and not _blocked(pl):
			DayEncounters.current.random_figure("", "", true)
	if t >= rise + hold + fall:
		DayNightEnvironment.extra_fog = 0.0
		fog.clear()


# --- Stille ----------------------------------------------------------------------------------------------------------------------

## Der Wald verstummt. Manchmal geschieht gleich darauf etwas, manchmal gar nichts.
func _hush(pl: Player) -> bool:
	get_tree().call_group("nature_ambience", "silence_for", _rng.randf_range(35.0, 60.0))
	var at := _ground(pl.global_position + _heading(pl).rotated(Vector3.UP, _rng.randf_range(-2.0, 2.0)) * _rng.randf_range(25.0, 45.0))
	CollectorDirector.crown_snow(_scene(), at, _rng)
	if _rng.randf() < float(_k("hush").get("soon_chance", 0.5)):
		_soon.call_deferred()
	return true


func _soon() -> void:
	next_m = _rng.randf_range(12.0, 35.0)
	_last_ms = Time.get_ticks_msec() - int(_f("min_gap_seconds", 40.0) * 1000.0) + 12000
