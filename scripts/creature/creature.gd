class_name Creature
extends Node3D
## Erste außerirdische Kreatur (GDD 9): ein großer, dünner "Grey".
## Mischt die Archetypen Beobachter, Jäger und Manipulator (GDD 9.3):
##  - observe: steht am Waldrand und starrt das Haus an; flieht vor Licht
##  - probe:   schleicht ums Haus, testet ein Fenster/die Tür, geht wieder
##  - attack:  versucht einzudringen; greift an, wenn der Spieler erreichbar ist
## Wahrnehmung (GDD 9.4): Sicht (abhängig von Licht), Geräusche, Taschenlampe.
## Der Threat Director entscheidet nur, DASS sie kommt – hier entscheidet sie, WIE.

enum State { ARRIVE, OBSERVE, PROWL, GO_ENTRY, HIT_ENTRY, REACH, CHASE, RECOIL, LEAVE, SUSPECT, INVESTIGATE, INSIDE }

## Werte (Tempo, Schaden, Entdecken, Klang) in data/creatures/creature.tres
var _last_rustle_pos := Vector3.ZERO
var cfg: CreatureConfig = CreatureConfig.get_default()

## Beobachtungsplätze am Waldrand (Blick aufs Haus)
const OBSERVE_SPOTS := [
	Vector3(-3.5, 0, 25.0), Vector3(-25.0, 0, 3.0), Vector3(26.0, 0, -6.0),
	Vector3(2.0, 0, -23.0), Vector3(24.0, 0, 21.0), Vector3(-23.0, 0, -18.0),
]
## Ring ums Haus zwischen Hütte und Zaun (für Wege um die Hütte herum)
## Weg rund ums Haus (mit Büro im Norden und Kinderzimmer im Nordwesten)
const RING := [
	Vector3(-10.2, 0, -9.9), Vector3(0.5, 0, -9.9), Vector3(8.5, 0, -7.0), Vector3(9.0, 0, 0.0),
	Vector3(8.5, 0, 8.0), Vector3(0.5, 0, 9.5), Vector3(-8.5, 0, 8.5), Vector3(-10.2, 0, 0.5),
]

var mode: String = "observe"
var state: State = State.ARRIVE
var _path: Array[Vector3] = []
var _speed: float = cfg.walk_speed
var _timer: float = 0.0
var _hit_timer: float = 0.0
var _step_timer: float = 0.0
var _breath_timer: float = 4.0
var _walk_phase: float = 0.0
var _target_entry: Node3D = null
var _spot: Vector3
var _lit_time: float = 0.0
var _lose_sight: float = 0.0
var _rng := RandomNumberGenerator.new()
var _parts: Dictionary = {}
var _attack_cooldown: float = 0.0
var _player: Player
var _voice: AudioStreamPlayer3D  ## gerade laufendes Atmen/Klicken
var _probes_left: int = 1
var _saw_player: bool = false
var _breaking: Structure = null
var _break_timer: float = 0.0
var _head_track: float = 0.0
var _seen_by_player: bool = false
var _unseen_time: float = 0.0
var _crawl: bool = false           ## gerade gebückt auf allen Vieren
const CLIP_SNEAK_SPEED := 0.58   ## m/s je Abspieltempo 1 (gemessen am 1,40-m-Modell, Fuß rutscht dann nicht)
const CLIP_WALK_SPEED := 0.59
const CLIP_RUN_SPEED := 1.0
var _seen_check: float = 0.0
var _strike_until: int = 0         ## bis wann der Schlagarm am Gerüst hängt (ms)
var _crawl_blend: float = 0.0      ## 0 = aufrecht, 1 = auf allen Vieren (weicher Übergang)
var _posture_timer: float = 3.0
## Verdacht in Stufen (Stealth): stutzt → sieht nach → entdeckt
var awareness := Awareness.new()
var _look_pos: Vector3 = Vector3.INF   ## wohin der Kopf beim Stutzen schaut (INF = zum Spieler)
var _see_part: float = 0.0


## Baut das Modell (auch für Trugbilder auf den Kameras verwendet).
static func build_model(root: Node3D) -> Dictionary:
	return CreatureModel.build(root)


func _ready() -> void:
	_rng.randomize()
	_parts = build_model(self)
	add_to_group("creature")
	add_to_group("aware")
	_player = get_tree().get_first_node_in_group("player") as Player
	EventBus.noise_made.connect(_on_noise)


## Wird vom Threat Director aufgerufen.
func begin(m: String) -> void:
	mode = m
	_probes_left = _rng.randi_range(cfg.probe_entries.x, cfg.probe_entries.y) if mode == "probe" else 99
	_spot = _pick_observe_spot()
	# Erscheint tief im Wald und läuft zum Beobachtungsplatz
	var dir := (_spot * Vector3(1, 0, 1)).normalized()
	global_position = _ground(_spot + dir * 22.0)
	# steht dort, wo man vorhin selbst stand – schon da, bevor man hinsieht (PlayerTrail)
	if _haunted:
		global_position = _ground(_spot)
	_go([_spot], cfg.walk_speed)
	state = State.ARRIVE
	# Ruf aus der Ferne, bevor sie kommt (Soundpack 20.12.) – nicht jedes Mal, damit er nichts ankündigt, worauf man sich verlassen kann
	if _rng.randf() < 0.6:
		SoundBank.play_rec.call_deferred(get_parent(), "creature_far_call", global_position + Vector3(0, 1.8, 0), 2.0, 140.0)
	patience = _rng.randf_range(cfg.patience.x, cfg.patience.y)
	_refilled = 0.0


# --- Geduld (Christian 31.12.2026) ----------------------------------------------------------------------
var patience: float = 90.0
var _refilled: float = 0.0
var _light_check: float = 0.0
var _house_lit := false


func _spend(v: float) -> void:
	patience -= v


## Etwas macht sie neugierig: mehr Geduld, aber je Besuch nur begrenzt viel – irgendwann ist immer Schluss.
func _refill(v: float) -> void:
	var add := minf(v, cfg.patience_refill_max - _refilled)
	if add > 0.0:
		_refilled += add
		patience = minf(patience + add, cfg.patience.y)


func _update_patience(delta: float, sees: bool) -> void:
	if mode == "observe" or state in [State.ARRIVE, State.OBSERVE, State.LEAVE]:
		return
	_light_check -= delta
	if _light_check <= 0.0:
		_light_check = 1.0
		_house_lit = HouseGuard.current != null and HouseGuard.current.any_light()
	if sees:
		_refill(cfg.patience_seen * delta)
	_spend(cfg.patience_per_second * (cfg.patience_light_factor if _house_lit else 1.0) * delta)
	if patience <= 0.0 and state not in [State.CHASE, State.REACH, State.RECOIL]:
		leave()


# --- Im Haus (Christian 31.12.2026: „Ja“ zu „selten kommt etwas wirklich ins Haus“) ---------------------------
## Sie steigt durch das, was offen steht, geht leise von Zimmer zu Zimmer, bleibt stehen und horcht. Sieht sie einen, kommt sie.
## Verstecken, Atem anhalten, hinausgehen, Licht ins Gesicht oder ein Hieb helfen. Wann: ThreatConfig intruder_*.
enum In { ENTER, SEARCH, LISTEN, HUNT, SNIFF, EXIT, DOOR }
var in_phase: int = In.ENTER
var _in_path: Array[Vector3] = []
var _in_t := 0.0
var _in_total := 0.0
var _in_hits := 0
var _in_done: Array[Vector3] = []
var _in_ways: HousePaths
var _in_spot: HideSpot
var _in_sniffed := false
var _in_breath := 0.0
var _in_from := Vector3.ZERO
var _in_to := Vector3.ZERO
var _in_chase := false
var _enter_roll := -1
## Vor der Schlafzimmertür (letzter Raum): walk → handle (Klinke) → hit → still
var _door_step := ""
var _door_sure := false      ## sie weiß, dass jemand drin ist
var _door_done := false      ## hat es dort schon versucht
var _round := false          ## geht gleich ums Haus zum Schlafzimmerfenster


func _may_enter() -> bool:
	if mode != "attack" or not Cabin.is_inside(_player.global_position) or not is_instance_valid(_target_entry):
		return false
	if not _target_entry.call("is_breached") or not Cabin.is_inside(_target_entry.call("inside_point")):
		return false
	if _enter_roll < 0:
		_enter_roll = 1 if ThreatDirector.intruder_ok() and _rng.randf() < ThreatDirector.config.intruder_chance else 0
	return _enter_roll == 1


func start_inside() -> void:
	state = State.INSIDE
	in_phase = In.ENTER
	ThreatDirector.note_intruder()
	patience = maxf(patience, cfg.inside_patience)
	_path.clear()
	_frozen = false
	_crawl = _target_entry is CabinWindow
	_in_from = _ground(_target_entry.call("outside_point"))
	_in_to = _target_entry.call("inside_point")
	_in_to.y = Cabin.FLOOR_Y
	_in_t = 0.0
	_in_total = 0.0
	_in_hits = 0
	_in_done.clear()
	_in_sniffed = false
	_in_breath = 0.0
	_door_step = ""
	_door_done = false
	_round = false
	awareness.calm_down(0.3)


## Hinein oder hinaus: durchs Fenster im Bogen über die Brüstung, durch die Tür zu ebener Erde
func _in_cross(delta: float, a: Vector3, b: Vector3) -> bool:
	_in_t += delta / cfg.inside_enter_time
	var k := smoothstep(0.0, 1.0, clampf(_in_t, 0.0, 1.0))
	var p := a.lerp(b, k)
	if _target_entry is CabinWindow:
		p.y += sin(k * PI) * maxf(_target_entry.global_position.y - minf(a.y, b.y) - 0.2, 0.0)
	global_position = p
	_face(p + (b - a))
	_speed = cfg.walk_speed
	_animate(delta, true)
	return _in_t >= 1.0


func _in_reachable() -> bool:
	var p := _player.global_position
	return Cabin.is_inside(p) and absf(p.y - Cabin.FLOOR_Y) < 1.2


func _inside_tick(delta: float) -> void:
	_in_total += delta
	_update_light(delta)
	_spend(cfg.patience_per_second * delta)
	if in_phase == In.ENTER:
		if _in_cross(delta, _in_from, _in_to):
			_in_ways = HousePaths.scan(get_world_3d(), [_player.get_rid()])
			SoundBank.play_at(get_parent(), "floor_creak", global_position, -4.0, 0.9)
			_in_listen()
		return
	if in_phase == In.EXIT:
		_inside_leave_tick(delta)
		return
	var sees := _in_reachable() and not _player.is_hidden() and _can_see_player()
	if sees:
		awareness.see(delta, _player.global_position, _see_part, _dist(), _sight_range())
	var br := Stealth.breath_radius(_player)
	if br > 0.0 and _dist() < br and not _player.is_hidden():
		awareness.hear_breath(delta, _player.global_position)
	awareness.tick(delta)
	# Licht mitten ins Gesicht: sie hält es nicht aus
	if _lit_time > cfg.inside_light_time and _dist() < 6.0:
		_lit_time = 0.0
		Bestiary.note("creature_repelled")
		CreatureSounds.play(get_parent(), "recoil", global_position + Vector3(0, 1.6, 0), 3.0)
		_inside_exit(true)
		return
	if in_phase == In.DOOR:
		_door_tick(delta)
		return
	if patience <= 0.0 and in_phase != In.HUNT or _in_total > cfg.inside_seconds:
		_inside_exit(false)
		return
	# Solange man sie ansieht und sie noch nicht kommt: reglos
	if in_phase in [In.SEARCH, In.LISTEN] and _watched and _freeze_roll:
		_freeze_left -= delta
		if _freeze_left > 0.0:
			return
		_freeze_roll = false
		if _in_reachable() and not _player.is_hidden():
			_in_hunt()
	if in_phase in [In.SEARCH, In.LISTEN] and (sees and (awareness.alert() or _dist() < 2.6)):
		_in_hunt()
	match in_phase:
		In.LISTEN:
			_animate(delta, false)
			_in_t -= delta
			if _look_pos != Vector3.INF:
				_face(_look_pos)
			if _in_t <= 0.0:
				_in_next()
		In.SEARCH:
			if not _in_walk(delta, cfg.inside_speed):
				if _in_spot != null:
					in_phase = In.SNIFF
					_in_t = _rng.randf_range(cfg.hide_sniff_time.x, cfg.hide_sniff_time.y)
					CreatureSounds.play_phrase(get_parent(), "breath", global_position + Vector3(0, 1.6, 0), 0.0, _in_t, 10.0)
				else:
					_in_listen()
		In.HUNT:
			_in_t -= delta
			if not _in_reachable():
				_inside_exit(false)   # er ist hinaus: hinterher
				_in_chase = _player_outside()
				return
			if RoomDoor.between(global_position, _player.global_position):
				_in_door(true)   # Tür vor der Nase zu
				return
			if _player.is_hidden():
				# vor ihren Augen ins Versteck: sie weiß, wo
				_in_spot = _player.hidden_in as HideSpot
				_in_go(_in_spot.front_point(0.95) if _in_spot else _player.global_position)
				in_phase = In.SEARCH
				return
			if _dist() < 1.45:
				_face(_player.global_position)
				_animate(delta, false)
				if _attack_cooldown <= 0.0:
					_attack()
					_in_hits += 1
					if _in_hits >= cfg.inside_hits:
						_inside_exit(true)
				return
			if _in_t <= 0.0 or _in_path.is_empty():
				_in_t = 0.3
				_in_go(_player.global_position)
			_in_walk(delta, cfg.inside_hunt_speed)
			if not sees and awareness.stage() < Awareness.Stage.INVESTIGATE:
				_in_listen()
		In.SNIFF:
			_animate(delta, false)
			if _in_spot == null or not is_instance_valid(_in_spot):
				_in_listen()
				return
			_face(_in_spot.global_position)
			_in_t -= delta
			if not _player.is_hidden():
				_in_spot = null
				_in_hunt()
				return
			if _player.hidden_in == _in_spot and not _player.holding_breath and Stealth.breath_radius(_player) > 0.5:
				_in_breath += delta
			if _in_breath > cfg.inside_breath_grace:
				_in_breath = 0.0
				_in_spot.force_open()
				_in_spot = null
				_attack()
				_inside_exit(true)
			elif _in_t <= 0.0:
				_in_spot = null
				_in_listen()


func _in_hunt() -> void:
	in_phase = In.HUNT
	_in_t = 0.0
	_in_spot = null
	_crawl = _rng.randf() < 0.5
	CreatureSounds.play(get_parent(), "shriek", global_position + Vector3(0, 1.6, 0), 2.0)


func _in_listen() -> void:
	in_phase = In.LISTEN
	_look_pos = Vector3.INF
	_in_t = _rng.randf_range(cfg.inside_listen.x, cfg.inside_listen.y)


## Wohin als Nächstes: dem Geräusch nach, einmal vielleicht vor das Versteck, sonst von Zimmer zu Zimmer. Überall gewesen = hinaus.
func _in_next() -> void:
	in_phase = In.SEARCH
	if awareness.stage() >= Awareness.Stage.SUSPECT and Cabin.is_inside(awareness.last_pos):
		var at := awareness.last_pos
		awareness.calm_down(0.4)
		if RoomDoor.between(global_position, at) and not _door_done:
			_in_door(true)
			return
		if _in_go(at):
			return
	if not _in_sniffed and _player.is_hidden() and _player.hidden_in is HideSpot and Cabin.is_inside((_player.hidden_in as Node3D).global_position) and _in_done.size() > 0 and _rng.randf() < cfg.inside_sniff_chance:
		_in_sniffed = true
		_in_spot = _player.hidden_in as HideSpot
		if _in_go(_in_spot.front_point(0.95)):
			return
		_in_spot = null
	var spots: Array = IN_ROOMS.duplicate()
	spots.shuffle()
	for s: Vector3 in spots:
		if _in_done.has(s) or s.distance_to(global_position) < 1.0:
			continue
		_in_done.append(s)
		if RoomDoor.between(global_position, s):
			if _door_done:
				continue
			_in_door(false)
			return
		if _in_go(s):
			return
	_inside_exit(false)


## Stube, Küche, Flur, Schlafzimmer, Werkstatt, Büro, Kinderzimmer (was hinter einer geschlossenen Tür liegt, erreicht sie nicht)
const IN_ROOMS := [Vector3(-2.4, 0.45, 0.9), Vector3(0.8, 0.45, 2.7), Vector3(-4.3, 0.45, 2.8), Vector3(4.4, 0.45, 2.2),
	Vector3(-2.7, 0.45, -3.1), Vector3(0.0, 0.45, -5.6), Vector3(-7.2, 0.45, -1.4)]


func _in_go(to: Vector3) -> bool:
	_in_path = _in_ways.route(global_position, Vector3(to.x, Cabin.FLOOR_Y, to.z), true) if _in_ways else []
	return not _in_path.is_empty()


func _in_walk(delta: float, speed: float) -> bool:
	_speed = speed
	if _in_path.is_empty():
		_animate(delta, false)
		return false
	if RoomDoor.between(global_position, _in_path[0]):
		# gerade eben ist die Tür zugefallen
		_in_ways = HousePaths.scan(get_world_3d(), [_player.get_rid()])
		_in_path.clear()
		if in_phase == In.EXIT:
			_in_other_way()
		elif in_phase != In.DOOR:
			_in_door(in_phase == In.HUNT or awareness.stage() >= Awareness.Stage.SUSPECT)
		return true
	var to := _in_path[0] - global_position
	to.y = 0.0
	var step := speed * delta
	if to.length() <= step + 0.04:
		global_position = Vector3(_in_path[0].x, Cabin.FLOOR_Y, _in_path[0].z)
		_in_path.remove_at(0)
	else:
		global_position += to.normalized() * step
		global_position.y = Cabin.FLOOR_Y
		_face(global_position + to)
	_animate(delta, true)
	_step_timer -= delta * speed / cfg.walk_speed
	if _step_timer <= 0.0:
		_step_timer = 0.6
		if _rng.randf() < cfg.inside_step_chance or in_phase == In.HUNT:
			CreatureSounds.play(get_parent(), "step", global_position + Vector3(0, 0.1, 0), -9.0 if in_phase != In.HUNT else -2.0, _rng.randf_range(0.8, 0.95), 16.0)
		if Stealth.creaky_board(global_position) and _rng.randf() < 0.6:
			SoundBank.play_at(get_parent(), "board_creak", global_position, -4.0, 0.85)
	return true


## Hinaus, wo sie hereinkam. fast = vertrieben
func _inside_exit(fast: bool) -> void:
	if in_phase == In.EXIT:
		return
	if in_phase == In.ENTER:
		_in_to = _in_from   # noch auf der Brüstung: gleich wieder zurück
	in_phase = In.EXIT
	_in_chase = false
	_in_t = -1.0
	_in_spot = null
	_round = _round and not fast
	_speed = cfg.inside_hunt_speed if fast else cfg.inside_speed * 1.3
	if _in_to != _in_from and RoomDoor.between(global_position, _in_to):
		_in_other_way()
	elif _in_to == _in_from or not _in_go(_in_to):
		_in_path.clear()


## Der Rückweg ist versperrt: aus der Stube durch die Haustür (die steht danach offen), aus dem Schlafzimmer durchs Fenster
func _in_other_way() -> void:
	var out: Node3D = null
	if RoomDoor.in_room(global_position):
		out = _round_window()
		if out and not bool(out.call("is_breached")):
			out.call("receive_hit", 9999.0)
	else:
		out = get_tree().get_nodes_in_group("entry_point").filter(func(e: Node) -> bool: return e is Door and e.name == "FrontDoor").front()
		if out and not (out as Door).is_open:
			(out as Door).is_locked = false
			(out as Door).set_open(true)
	if out == null:
		_in_path.clear()
		return
	_target_entry = out
	_in_from = _ground(out.call("outside_point"))
	_in_to = out.call("inside_point")
	_in_to.y = Cabin.FLOOR_Y
	if not _in_go(_in_to):
		_in_path.clear()


func _inside_leave_tick(delta: float) -> void:
	if _in_t < 0.0:
		if _in_walk(delta, _speed):
			return
		_in_t = 0.0
		_in_to = global_position
		_crawl = _target_entry is CabinWindow
	if not _in_cross(delta, _in_to, _in_from):
		return
	global_position = _ground(_in_from)
	_in_ways = null
	state = State.PROWL
	if _in_chase and _player_outside() and TimeManager.is_night():
		_start_chase()
	elif _round and TimeManager.is_night() and RoomDoor.in_room(_player.global_position):
		_go_round()
	else:
		leave()


# --- Der letzte Raum (Christian 01.01.2027) ---------------------------------------------------------------
## Die Schlafzimmertür ist zu. sure = sie weiß, dass jemand dahinter ist.
func _in_door(sure: bool) -> void:
	in_phase = In.DOOR
	_door_sure = sure
	_door_step = "walk"
	_in_spot = null
	if not _in_go(RoomDoor.front_of(RoomDoor.in_room(global_position))):
		_door_done = true
		_in_listen()


func _door_tick(delta: float) -> void:
	var door := RoomDoor.current
	if door == null or (not door.shut() and _door_step != "walk"):
		_door_opened()
		return
	var inner := RoomDoor.in_room(global_position)
	# Er ist herausgekommen oder auf ihrer Seite: kein Grund mehr für die Tür
	if _in_reachable() and not _player.is_hidden() and RoomDoor.in_room(_player.global_position) == inner and _can_see_player():
		_in_hunt()
		return
	match _door_step:
		"walk":
			if _in_walk(delta, cfg.inside_hunt_speed if _door_sure else cfg.inside_speed):
				return
			_door_step = "handle"
			_in_t = _rng.randf_range(cfg.room_handle_time.x, cfg.room_handle_time.y)
			if door.shut() and _rng.randf() < 0.7:
				door.rattle()
			return
		"handle":
			_in_t -= delta
			if _in_t <= 0.0:
				# nicht abgeschlossen, nichts davor: sie drückt einfach die Klinke
				if not door.is_locked and (not door.braced() or inner):
					door.room_hit(0.0, inner)
					_door_opened()
					return
				if awareness.stage() >= Awareness.Stage.SUSPECT and RoomDoor.in_room(awareness.last_pos):
					_door_sure = true
				if _door_sure or _rng.randf() < cfg.room_unaware_force:
					_door_step = "hit"
					_in_t = 0.0
				else:
					_door_rest()
		"hit":
			_in_t -= delta
			if patience <= 0.0 or _in_total > cfg.inside_seconds:
				_door_rest()
			elif _in_t <= 0.0:
				_in_t = _rng.randf_range(cfg.room_hit_gap.x, cfg.room_hit_gap.y)
				_strike()
				_spend(cfg.patience_entry_hit)
				if RoomDoor.in_room(_player.global_position) != inner and _player.global_position.distance_to(global_position) < 6.0:
					EventBus.screen_shake.emit(0.3)
				if door.room_hit(cfg.room_hit, inner):
					_door_opened()
					return
		"still":
			# Stille. Ist sie fort? Sie steht noch da.
			_in_t -= delta
			if _in_t <= 0.0:
				_door_done = true
				if patience <= 0.0 or _in_total > cfg.inside_seconds:
					var w := _round_window()
					if w != null and RoomDoor.in_room(_player.global_position) and not inner:
						_round = _rng.randf() < (cfg.room_round_chance if bool(w.call("is_breached")) else cfg.room_round_chance_shut)
					Tasks.flag("room_held")
					_inside_exit(false)
				else:
					_in_listen()
				return
	_face(RoomDoor.DOORWAY + Vector3(0, 0, 1.0 if inner else -1.0))
	_animate(delta, false)


func _door_rest() -> void:
	_door_step = "still"
	_in_t = _rng.randf_range(cfg.room_still.x, cfg.room_still.y)
	if _rng.randf() < 0.5:
		CreatureSounds.play_phrase(get_parent(), "breath", global_position + Vector3(0, 1.0, 0), -6.0, 3.0, 7.0)


## Tür auf (eingeschlagen, aufgedrückt oder von innen geöffnet): hinein und weitersuchen
func _door_opened() -> void:
	if _door_step != "open":
		_door_step = "open"   # das Türblatt muss erst aufschwingen, sonst findet sie den Weg nicht
		_in_t = 0.9
		_animate(0.0, false)
		return
	_in_t -= get_physics_process_delta_time()
	if _in_t > 0.0:
		return
	_door_done = true
	_in_ways = HousePaths.scan(get_world_3d(), [_player.get_rid()])
	patience = maxf(patience, 12.0)
	if _door_sure:
		awareness.last_pos = _player.global_position
		in_phase = In.SEARCH
		_in_spot = null
		if not _in_go(Vector3(-2.5, Cabin.FLOOR_Y, -2.4) if not RoomDoor.in_room(global_position) else Vector3(-2.5, Cabin.FLOOR_Y, 0.2)):
			_in_listen()
	else:
		_in_done.erase(IN_ROOMS[4])
		_in_listen()


func _round_window() -> Node3D:
	for e in get_tree().get_nodes_in_group("entry_point"):
		if e is CabinWindow and RoomDoor.in_room(e.call("inside_point")):
			return e
	return null


## Ums Haus: Das Zimmer ist nur so sicher wie sein Fenster.
func _go_round() -> void:
	_round = false
	_enter_roll = 1
	patience = cfg.room_round_patience
	_approach_entry(_round_window())


# --- Über den Zaun ----------------------------------------------------------------------------------------
## Der Zaun hält sie nicht auf, aber er verrät sie: Sie muss hinüber (Ächzen, Knacken) – oder findet eine Lücke und kommt leise.
var _climb_at := Vector3.INF     ## hier geht es hinüber (Punkt draußen auf dem Weg)
var _climb_from := Vector3.INF
var _climb_to := Vector3.INF
var _climb_seg := ""
var _climb_t := -1.0             ## >= 0: steigt gerade
var _climb_len := 3.0
var _climb_cracked := false


## Weg über die Zaunlinie: durch die Lücke oder mit Überklettern
func _via_fence(points: Array) -> Array:
	_climb_at = Vector3.INF
	var g := Garden.current(get_tree())
	if g == null or state in [State.LEAVE, State.RECOIL]:
		return points
	var out: Array = []
	var prev := global_position
	var done := false
	for p: Vector3 in points:
		if not done:
			var c := g.crossing(prev, p, cfg.gap_detour if _rng.randf() < cfg.gap_chance else 0.0)
			if not c.is_empty():
				done = true
				var at: Vector3 = c["at"]
				var o: Vector3 = c["out"]
				out.append(at + o * 0.55)
				if not c["gap"] and String(c["seg"]) != "":
					_climb_at = _ground(at + o * 0.55)
					_climb_to = _ground(at - o * 0.6)
					_climb_seg = c["seg"]
				out.append(at - o * 0.6)
		out.append(p)
		prev = p
	return out


func _start_climb() -> void:
	_climb_t = 0.0
	_climb_from = _climb_at
	_climb_at = Vector3.INF
	_climb_len = _rng.randf_range(cfg.climb_time.x, cfg.climb_time.y)
	_climb_cracked = false
	_spend(cfg.patience_fence)
	var g := Garden.current(get_tree())
	if g:
		g.groan(_climb_from)


## true = sie ist noch auf dem Zaun
func _update_climb(delta: float) -> bool:
	if _climb_t < 0.0:
		return false
	_climb_t += delta
	_crawl = true   # auf allen Vieren über die Stangen, nicht aufrecht in der Luft
	_posture_timer = maxf(_posture_timer, 1.0)
	var k := _climb_t / _climb_len
	# erst fasst sie an und wiegt sich, dann schiebt sie sich hinüber
	var m := smoothstep(0.35, 1.0, k)
	var p := _climb_from.lerp(_climb_to, m)
	p.y += sin(m * PI) * 0.95
	global_position = p
	_face(_climb_to)
	if not _climb_cracked and k > 0.55:
		_climb_cracked = true
		var g := Garden.current(get_tree())
		if g:
			g.groan(_climb_from, 1)
			if _rng.randf() < cfg.fence_break_chance:
				SoundBank.play_at(g, "fence_break", _climb_from + Vector3(0, 0.6, 0), 2.0, 0.95, 9.0)
				g.break_segment(_climb_seg)
	if k < 1.0:
		return true
	_climb_t = -1.0
	global_position = _climb_to
	return false


## Kein Blitz mehr (29.12.): Sie ist fort, sobald man nicht hinsieht – spätestens nach ein paar Anläufen.
func _leave_gone(tries: int = 5) -> void:
	if not is_instance_valid(self) or is_queued_for_deletion():
		return
	if tries > 0 and _watched_now():
		get_tree().create_timer(3.0).timeout.connect(_leave_gone.bind(tries - 1))
		return
	queue_free()


func leave() -> void:
	if state == State.LEAVE:
		return
	if state == State.INSIDE:
		_inside_exit(false)   # erst wieder hinaus
		return
	state = State.LEAVE
	_end_hang()
	_frozen = false
	# Sicherheitsnetz: Wer nach `leave_timeout` Sekunden noch da ist, verschwindet, sobald man wegsieht.
	get_tree().create_timer(cfg.leave_timeout).timeout.connect(_leave_gone)
	var away := (global_position * Vector3(1, 0, 1)).normalized()
	if away.length() < 0.1:
		away = Vector3(0, 0, -1)
	_go(_ring_path_to(_nearest_ring(global_position)) + [_nearest_observe_spot() + away * 25.0], cfg.prowl_speed)


# --- Hauptschleife ------------------------------------------------------

func _physics_process(delta: float) -> void:
	# Wer sich durchs Gebüsch bewegt, bringt es zum Rascheln (Wind-Knoten: Pflanzen wackeln, „ist das nur der Wind?“)
	var _moved := global_position.distance_to(_last_rustle_pos)
	if _moved > 0.02:
		Wind.disturb(global_position + Vector3(0, 0.6, 0), clampf(_moved / maxf(delta, 0.001) / 4.0, 0.0, 1.0) * 0.7)
	_last_rustle_pos = global_position
	if _player == null or GameState.dead:
		return
	# Bei Tag jagt sie nicht: abziehen (außer Belagerung läuft noch)
	if state != State.LEAVE and not TimeManager.is_night() and SiegeNight.current == null and _stare < 0.0:
		leave()
	_timer -= delta
	_attack_cooldown -= delta
	_update_posture(delta)
	_seen_check -= delta
	if _seen_check <= 0.0:
		_seen_check = 0.4
		if Bestiary.player_sees(self, global_position + Vector3(0, body_height(1.7), 0), 45.0):
			Bestiary.note("creature_seen")
	_update_watched(delta)
	if state == State.INSIDE:
		_inside_tick(delta)
		return
	if _update_hang(delta) or _update_frozen(delta):
		return
	if _update_climb(delta):
		_animate(delta, true)
		return
	var moving := false if is_instance_valid(_breaking) else _follow_path(delta)
	_animate(delta, moving)
	_sounds(delta, moving)
	var sees := _can_see_player()
	_update_light(delta)
	_perceive(delta, sees)
	_saw_player = sees
	_head_track -= delta
	_check_vanish(delta)
	_update_patience(delta, sees)
	_mind_and_light(delta)
	var eye := _parts.get("eye_mat") as StandardMaterial3D
	if eye:
		eye.emission_energy_multiplier = lerpf(eye.emission_energy_multiplier, 3.5 if _lit_time > 0.0 else 0.25, clampf(delta * 6.0, 0.0, 1.0))

	# Ein Bauwerk versperrt den Weg: erst zerlegen (GDD 7.3)
	if is_instance_valid(_breaking):
		_face(_breaking.global_position)
		_break_timer -= delta
		if _break_timer <= 0.0:
			_break_timer = _rng.randf_range(1.2, 1.7)
			_strike()
			_spend(cfg.patience_structure_hit)
			_breaking.receive_hit(22.0)
			if is_instance_valid(_breaking) and _breaking.hurts():
				# Spieße: tut weh – die Kreatur weicht zurück
				CreatureSounds.play(get_parent(), "pain", global_position + Vector3(0, 1.8, 0), 2.0, _rng.randf_range(0.9, 1.05))
				var spike_pos := _breaking.global_position
				_breaking.bloody()
				_breaking.receive_hit(15.0)
				_breaking = null
				_recoil_from(spike_pos, cfg.patience_pain)
		return
	_breaking = null

	if _stare >= 0.0:
		_face(_player.global_position)
		_path.clear()
		_stare += delta
		# Schaut man weg, ist sie fort. Schaut man weiter hin, tritt sie langsam hinter einen Stamm.
		if _stare > 0.8 and not _watched:
			if _rng.randf() < 0.5:
				SoundBank.play_at(get_parent(), "twig", global_position, -6.0)
			queue_free()
		elif _stare > cfg.stare_time * 2.0:
			_stare = -1.0
			_step_behind_tree()
		return
	match state:
		State.ARRIVE:
			if not moving:
				state = State.OBSERVE
				_timer = _rng.randf_range(25.0, 50.0) if mode == "observe" else _rng.randf_range(12.0, 25.0)
		State.OBSERVE:
			_face(_player.global_position)
			if _player_outside() and sees and awareness.alert() and mode != "observe" and _dist() < cfg.spot_distance_observe:
				_spotted()
			elif _timer <= 0.0:
				if mode == "observe":
					leave()
				else:
					_start_prowl()
		State.PROWL:
			# streicht an der Hauswand entlang (Soundpack 20.12.)
			if moving and _rng.randf() < delta * 0.12 and Vector2(global_position.x, global_position.z).length() < 13.0:
				SoundBank.play_rec(get_parent(), "creature_wall_drag", global_position + Vector3(0, 1.2, 0), -2.0, 22.0)
			if _player_outside() and sees and awareness.alert() and _dist() < cfg.spot_distance_prowl:
				_spotted()
			elif not moving:
				_choose_entry()
		State.GO_ENTRY:
			if _player_outside() and sees and awareness.alert() and _dist() < cfg.spot_distance_entry:
				_spotted()
			elif not moving:
				state = State.HIT_ENTRY
				_hit_timer = 0.8
				_timer = _rng.randf_range(cfg.probe_time.x, cfg.probe_time.y) if mode == "probe" else 60.0
				if _wants_hang():
					_start_hang()
					return
				if not is_instance_valid(_target_entry) or _target_entry.call("is_breached"):
					state = State.REACH
					_timer = 25.0
		State.HIT_ENTRY:
			if not is_instance_valid(_target_entry):
				leave()
				return
			_face(_target_entry.call("outside_point") - _forward_of_entry())
			_hit_timer -= delta
			if _hit_timer <= 0.0 and mode == "probe":
				# Erkundung: sie testet, statt einzubrechen – rüttelt an der Klinke, tastet am Fenster
				_hit_timer = _rng.randf_range(cfg.probe_interval.x, cfg.probe_interval.y)
				var ep: Vector3 = (_target_entry as Node3D).global_position
				if _rng.randf() < 0.4 and SoundBank.play_rec(get_parent(), "creature_sniff", ep + Vector3(0, 0.3, 0), 0.0, 14.0):
					pass   # sie wittert nur an der Ritze
				elif _target_entry is Door:
					_target_entry.call("rattle")
				else:
					# an die Scheibe klopfen (eigene Aufnahme), sonst Kratzen/Klopfen wie bisher
					if _rng.randf() < 0.5 or not SoundBank.play_rec(get_parent(), "creature_window_tap", ep, 0.0, 25.0):
						SoundBank.play_at(get_parent(), "scratch" if _rng.randf() < 0.5 else "knock", ep, -2.0)
					_target_entry.call("add_handprint")
			elif _hit_timer <= 0.0:
				_hit_timer = _rng.randf_range(1.3, 2.0)
				_strike()
				var dmg := cfg.entry_hit
				_spend(cfg.patience_entry_hit)
				_target_entry.call("receive_hit", dmg)
				if _dist() < 10.0:
					EventBus.screen_shake.emit(0.35)
			if _target_entry.call("is_breached"):
				state = State.REACH
				_timer = 30.0
				CreatureSounds.play(get_parent(), "shriek", global_position + Vector3(0, 1.8, 0), 0.0, 0.85)
			elif _timer <= 0.0:
				if mode == "probe":
					_probes_left -= 1
					ThreatDirector.remember_blocked(_target_entry.call("entry_name"))
					if _probes_left <= 0:
						leave()
					else:
						_choose_entry()
				else:
					# Zu stark – anderen Zugang versuchen (Lernverhalten)
					ThreatDirector.remember_blocked(_target_entry.call("entry_name"))
					_choose_entry()
		State.REACH:
			# Greift durch die Öffnung – und ganz selten kommt sie herein (Christian 31.12.)
			if _may_enter():
				start_inside()
				return
			var inside: Vector3 = _target_entry.call("inside_point")
			_face(inside)
			var reach_dist := 1.4 if mode == "probe" else 2.6
			if _player.global_position.distance_to(inside) < reach_dist and _attack_cooldown <= 0.0 and _reach_clear():
				_attack()
			if mode == "probe" and _timer > 6.0:
				_timer = 6.0  # In der Erkundungsnacht nur kurz hineinstarren
			if _timer <= 0.0:
				if mode == "probe":
					leave()
					return
				if mode == "attack" and _player_outside():
					_start_chase()
				else:
					_start_prowl()
		State.CHASE:
			_lose_sight = _lose_sight - delta if not sees else 6.0
			if _player_outside():
				_path = [_ground(_player.global_position)]
				_speed = cfg.chase_speed
			if _dist() < 1.5 and _attack_cooldown <= 0.0:
				_attack()
			if _lose_sight <= 0.0 or not _player_outside():
				if mode == "observe":
					leave()
				else:
					_choose_entry()
		State.RECOIL:
			if not moving and _timer <= 0.0:
				if mode == "observe":
					leave()
				else:
					_start_prowl()
		State.SUSPECT:
			# hält inne und lauscht/schaut dorthin, wo etwas war
			if _look_pos != Vector3.INF:
				_face(_look_pos)
			if _player_outside() and sees and awareness.alert() and _dist() < cfg.spot_distance_prowl:
				_spotted()
			elif _timer <= 0.0:
				if awareness.stage() >= Awareness.Stage.INVESTIGATE:
					_start_investigate()
				else:
					_look_pos = Vector3.INF
					_start_prowl()
		State.INVESTIGATE:
			if _player_outside() and sees and awareness.alert() and _dist() < cfg.spot_distance_prowl:
				_spotted()
			elif not moving:
				# am Verdachtsort: umsehen, dann weiter
				if _look_pos != Vector3.INF:
					_face(_look_pos)
				if _timer <= 0.0:
					awareness.calm_down()
					_look_pos = Vector3.INF
					_start_prowl()
		State.LEAVE:
			if not moving or (_hiding and not _watched and _dist() > 5.0):
				queue_free()


## Sie entdeckt den Spieler draußen. Auf der Jagd: Verfolgung. Bei einer Erkundung: Sie starrt ihn
## einen Moment an – und ist mit einem Teleporterblitz weg (noch keine direkte Bedrohung).
var _stare: float = -1.0


func _spotted() -> void:
	EventBus.fear_spike.emit(0.85)
	if mode == "attack":
		_start_chase()
		return
	if _stare < 0.0:
		_stare = 0.0
		_head_track = 4.0
		CreatureSounds.play(get_parent(), "head_snap", global_position + Vector3(0, 1.9, 0), -1.0)


# --- Nie beim Bewegen erwischt (Christian 29.12.2026: „den anderen Wesen das Plumpe nehmen“) ------------------

const SNEAK_STATES := [State.ARRIVE, State.OBSERVE, State.PROWL, State.GO_ENTRY, State.SUSPECT, State.INVESTIGATE]
var _haunted := false       ## Beobachtungsplatz = wo der Spieler vorhin stand
var _watched := false       ## gerade wirklich zu sehen und im Blick
var _watch_t := 0.0
var _frozen := false
var _freeze_roll := false   ## bei diesem Blick hält sie still
var _freeze_left := 0.0
var _hiding := false
var _hang := -1.0           ## >= 0: hängt kopfüber am Fenster (Restzeit)
var _hang_look := 0.0
var _hang_up := false       ## zieht sich hoch
var _hang_drop := 0.0       ## 0 = oben außer Sicht, 1 = ganz herunten


## Im Blick UND hell oder nah genug, um sie wirklich zu erkennen.
func _watched_now() -> bool:
	if _player == null or _dist() > cfg.freeze_range:
		return false
	var visible_now := _dist() < 7.0 or _lit_time > 0.0 or not TimeManager.is_night() \
			or (_player.light_shining() and _dist() < 24.0) or _near_lamp()
	return visible_now and _player_looks_at_me()


## Steht sie im Schein einer brennenden Lampe (Hof, Fenster)?
func _near_lamp() -> bool:
	if not PowerManager.has_power():
		return false
	for sw in get_tree().get_nodes_in_group("light_switch"):
		if sw.is_on and (sw as Node3D).global_position.distance_to(global_position) < 7.0:
			return true
	return false


func _update_watched(delta: float) -> void:
	_watch_t -= delta
	if _watch_t > 0.0:
		return
	_watch_t = 0.1
	var was := _watched
	_watched = _watched_now()
	if _watched and not was:
		_freeze_roll = _rng.randf() < cfg.freeze_chance
		if _freeze_left <= 0.0:
			_freeze_left = _rng.randf_range(cfg.freeze_patience.x, cfg.freeze_patience.y)


## Angesehen: mitten im Schritt erstarrt, ohne einen Laut. Sieht man zu lange hin, reicht es ihr.
func _update_frozen(delta: float) -> bool:
	_frozen = _watched and _freeze_roll and state in SNEAK_STATES and _stare < 0.0 and mode != "observe"
	if not _frozen:
		if not _watched:
			_freeze_left = minf(_freeze_left + delta * 0.5, cfg.freeze_patience.y)
		return false
	_update_light(delta)
	_perceive(delta, _can_see_player())
	_mind_and_light(delta)
	_freeze_left -= delta
	if _freeze_left <= 0.0:
		_freeze_left = 0.0
		_freeze_roll = false
		if mode == "attack" and _player_outside():
			_start_chase()
		else:
			_step_behind_tree()
	return true


## Tritt rückwärts aus dem Blick: hinter den nächsten Stamm vom Spieler weg – und ist dann nicht mehr da.
func _step_behind_tree() -> void:
	var away := (global_position - _player.global_position) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.1 else Vector3(0, 0, 1)
	var best := Vector3.INF
	var bd := 16.0
	for t: Vector4 in Forest.trees:
		var tp := Vector3(t.x, t.y, t.z)
		var d := Vector2(tp.x - global_position.x, tp.z - global_position.z).length()
		if d < bd and (tp - global_position).normalized().dot(away) > 0.1:
			bd = d
			best = tp
	leave()
	_hiding = true
	if best != Vector3.INF:
		var behind := (best - _player.global_position) * Vector3(1, 0, 1)
		_go([best + behind.normalized() * 0.7, best + behind.normalized() * 14.0], cfg.walk_speed)


## Es wurde an die Wand geklopft: Sie kommt an diese Stelle und lauscht (KnockReply antwortet).
func listen_at(p: Vector3) -> void:
	if state not in SNEAK_STATES or _hang >= 0.0:
		return
	state = State.INVESTIGATE
	_look_pos = p
	_timer = _rng.randf_range(6.0, 11.0)
	_go([_ground(p + (p * Vector3(1, 0, 1)).normalized() * 1.0)], cfg.prowl_speed)


# --- Kopfüber am Fenster ---------------------------------------------------------------------------------

func _wants_hang() -> bool:
	return mode == "probe" and _target_entry is CabinWindow and not _target_entry.call("is_breached") and not _player_outside() \
			and not _watched and _rng.randf() < cfg.hang_chance


func _start_hang() -> void:
	_hang = _rng.randf_range(cfg.hang_seconds.x, cfg.hang_seconds.y)
	_hang_look = _rng.randf_range(cfg.hang_look.x, cfg.hang_look.y)
	_hang_up = false
	_hang_drop = 0.0
	_path.clear()
	_crawl = false
	_crawl_blend = 0.0
	var w := _target_entry as CabinWindow
	var out := _forward_of_entry()
	var at := w.global_position + out * 0.42
	global_position = Vector3(at.x, global_position.y, at.z)
	global_basis = Basis(Vector3.UP, atan2(-out.x, -out.z))
	_pose_hang()


## Der ganze Körper hängt an der Wand, Kopf unten, Gesicht zum Zimmer. drop 0 = über dem Fenster, 1 = Gesicht mitten in der Scheibe.
func _pose_hang() -> void:
	var w := _target_entry as CabinWindow
	var h := cfg.model_height
	var face_y := w.global_position.y + w.height * 0.62
	var top := face_y + h * 0.88 + (1.0 - smoothstep(0.0, 1.0, _hang_drop)) * (w.height + 0.5) - global_position.y
	for c in get_children():
		if c is Node3D and not c is AudioStreamPlayer3D:
			if not c.has_meta("rest"):
				c.set_meta("rest", (c as Node3D).transform)
			(c as Node3D).transform = Transform3D(Basis(Vector3.BACK, PI), Vector3(0, top, 0)) * (c.get_meta("rest") as Transform3D)


func _end_hang() -> void:
	if _hang < 0.0:
		return
	_hang = -1.0
	for c in get_children():
		if c.has_meta("rest"):
			(c as Node3D).transform = c.get_meta("rest")
			c.remove_meta("rest")


func _update_hang(delta: float) -> bool:
	if _hang < 0.0:
		return false
	if not is_instance_valid(_target_entry) or _player_outside():
		_end_hang()
		leave()
		return false
	_hang -= delta
	if _watched:
		_hang_look -= delta
	if (_hang <= 0.0 or _hang_look <= 0.0) and not _hang_up:
		_hang_up = true
		if _hang_look <= 0.0:
			EventBus.fear_spike.emit(0.7)
	_hang_drop = move_toward(_hang_drop, 0.0 if _hang_up else 1.0, delta * (2.6 if _hang_up else 0.35))
	_head_track = 1.0
	_animate(delta, false)
	_mind_and_light(delta)
	_pose_hang()
	if not _hang_up and _rng.randf() < delta * 0.12:
		SoundBank.play_rec(get_parent(), "creature_window_tap", (_target_entry as Node3D).global_position, -4.0, 18.0)
	if _hang_up and _hang_drop <= 0.0:
		_hang = 0.0
		_end_hang()
		ThreatDirector.remember_blocked(_target_entry.call("entry_name"))
		_probes_left -= 1
		if _probes_left <= 0 or _hang_look <= 0.0:
			# oben übers Dach davon: ein paar Schritte, dann nichts mehr
			SoundBank.play_at(get_parent(), "scratch", global_position + Vector3(0, 3.6, 0), -6.0, 0.7)
			queue_free()
		else:
			_choose_entry()
	return true


func _start_prowl() -> void:
	state = State.PROWL
	var start := _nearest_ring(global_position)
	var lap: Array[Vector3] = []
	var steps := _rng.randi_range(3, 6)
	var dirn := 1 if _rng.randf() < 0.5 else -1
	for i in steps:
		lap.append(_ground(RING[posmod(start + i * dirn, RING.size())]))
	_go(lap, cfg.prowl_speed)


static var _sting_at: int = -999999

var _interfere_check: float = 1.0
var _interfere_cooldown: float = 8.0


## Schaut der Spieler sie an? (im Blickfeld, freie Sicht – egal ob sie ihn sieht)
func _player_looks_at_me() -> bool:
	var cam := _player.camera.global_transform
	var chest := global_position + Vector3(0, body_height(1.5), 0)
	var to := chest - cam.origin
	if (-cam.basis.z).dot(to.normalized()) < cos(deg_to_rad(30.0)):
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.origin, chest)
	q.exclude = [_player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return true
	var n := hit["collider"] as Node
	while n:
		if n == self or n is CabinWindow:
			return true
		n = n.get_parent()
	return false


## Höhe eines Körperpunkts – auf allen Vieren ist sie nur gut halb so hoch.
## Höhen beziehen sich aufs frühere 2,2-m-Modell und werden auf die echte Größe umgerechnet (CreatureModel.size_factor).
func body_height(upright: float) -> float:
	var h := upright * CreatureModel.size_factor()
	return lerpf(h, h * 0.55, _crawl_blend)


## Ab einer bestimmten Nacht: Wer sie ansieht, dem dringt sie ins Hirn (Verzerrung + Schaden).
## Außerdem stört sie die Uhr-Lampe, wann es ihr passt: wenn sie sich anschleicht, jagt
## oder angeleuchtet wird.
func _mind_and_light(delta: float) -> void:
	if state == State.LEAVE or _player == null:
		return
	var night := ThreatDirector.current_night()
	# Nur wenn man sie auch wirklich sehen kann: nah, angeleuchtet oder bei Tageslicht
	var visible_now := _dist() < 12.0 or _lit_time > 0.0 or not TimeManager.is_night() \
			or (_player.light_shining() and _dist() < 24.0) or _player_near_light()
	if night >= cfg.mind_from_night and _dist() < cfg.mind_distance and visible_now and _player_looks_at_me():
		_player.mind_gaze()
	if night < cfg.flicker_from_night or not _player.flashlight.visible:
		return
	_interfere_cooldown -= delta
	_interfere_check -= delta
	if _interfere_check > 0.0 or _interfere_cooldown > 0.0:
		return
	_interfere_check = 1.0
	if _dist() > cfg.flicker_distance:
		return
	var wants := state in [State.ARRIVE, State.PROWL, State.GO_ENTRY, State.CHASE, State.HIT_ENTRY] or _lit_time > 0.0
	if wants and _rng.randf() < cfg.flicker_chance:
		_interfere_cooldown = _rng.randf_range(cfg.flicker_cooldown.x, cfg.flicker_cooldown.y)
		var black := _rng.randf_range(cfg.blackout_time.x, cfg.blackout_time.y) if _rng.randf() < cfg.blackout_chance else 0.0
		_player.hands.interfere(_rng.randf_range(cfg.flicker_time.x, cfg.flicker_time.y), black)
		# manchmal flüstert es dabei im Kopf (ohne Richtung)
		if _rng.randf() < 0.35 and SoundBank.has_recording("creature_whisper"):
			SoundBank.play_ui(get_parent(), "creature_whisper", -10.0, _rng.randf_range(0.92, 1.06))


func _start_chase() -> void:
	if mode == "observe":
		return
	if state != State.CHASE:
		CreatureSounds.play(get_parent(), "shriek", global_position + Vector3(0, 1.8, 0), 2.0)
		# Schreck-Akzent, höchstens alle 45 s
		var now := Time.get_ticks_msec()
		if now - _sting_at > 45000:
			_sting_at = now
			SoundBank.play_ui(get_parent(), "sting_creature", -2.0)
	state = State.CHASE
	_lose_sight = 6.0


## Wählt einen Zugang: schwächere Stellen und solche, die noch nicht blockiert waren, bevorzugt.
func _choose_entry(near: Vector3 = Vector3.INF) -> void:
	var entries := get_tree().get_nodes_in_group("entry_point")
	if entries.is_empty():
		leave()
		return
	var best: Node3D = null
	var best_score := INF
	for e in entries:
		var s: float = e.call("strength")
		s += float(ThreatDirector.blocked_memory.get(e.call("entry_name"), 0)) * 60.0
		s += _rng.randf_range(0.0, 40.0)
		if HouseGuard.current and HouseGuard.current.lit(e):
			s -= 35.0   # Licht zieht sie an
		if near != Vector3.INF:
			s += (e as Node3D).global_position.distance_to(near) * 25.0
		if e == _target_entry and state == State.HIT_ENTRY:
			s += 80.0
		if s < best_score:
			best_score = s
			best = e
	_approach_entry(best)


func _approach_entry(best: Node3D) -> void:
	_target_entry = best
	var goal := _ground(best.call("outside_point"))
	var route: Array = _ring_path_to(_nearest_ring(goal))
	# Auf die Veranda nur über die Treppe
	if goal.z > 4.6 and goal.z < 6.8 and goal.x > -5.8 and goal.x < 1.4:
		route.append(Vector3(-3.0, 0, 8.4))
		route.append(Vector3(-3.0, 0, 6.2))
	route.append(goal)
	_go(route, cfg.prowl_speed)
	state = State.GO_ENTRY


## Kommt sie durch die Öffnung an den Spieler heran? Wer seitlich neben dem Fenster an der Wand steht, nicht.
func _reach_clear() -> bool:
	if not is_instance_valid(_target_entry):
		return false
	var chest := _player.global_position + Vector3(0, _player.body_height() * 0.6, 0)
	# waagrecht durch die Öffnung in Brusthöhe: wer geduckt unter dem Fenster sitzt, ist auch nicht zu greifen
	var from: Vector3 = _target_entry.call("outside_point")
	from.y = chest.y
	return Stealth.line_clear(get_world_3d(), from, chest, [_player.get_rid()])


func _strike() -> void:
	_strike_until = Time.get_ticks_msec() + 650
	var arm := _parts.get("arm_1") as Node3D
	if arm:
		var tw := create_tween()
		tw.tween_property(arm, "rotation_degrees:x", -110.0, 0.15)
		tw.tween_property(arm, "rotation_degrees:x", -20.0, 0.4)


func _attack() -> void:
	_attack_cooldown = 2.2
	_strike()
	CreatureSounds.play(get_parent(), "shriek", global_position + Vector3(0, 1.8, 0), 3.0, 1.1)
	_player.take_damage(cfg.hit_damage, global_position, "creature")
	EventBus.screen_shake.emit(0.8)


# --- Wahrnehmung --------------------------------------------------------

func _dist() -> float:
	return global_position.distance_to(_player.global_position)


func _player_outside() -> bool:
	return not Cabin.is_inside(_player.global_position) and not Shed.is_inside(_player.global_position) and not ShepherdWagon.safe(_player.global_position)


## Sicht: Reichweite hängt davon ab, ob der Spieler Licht macht.
func _can_see_player() -> bool:
	if not _player.detectable_from(global_position, cfg.cover_sniff_range):
		return false   # versteckt oder getarnt im Gebüsch
	var d := _dist()
	if d > _sight_range():
		_see_part = 0.0
		return false
	# Freie Sicht? Glas lässt durch; lehnt man um eine Kante, sieht sie nur den Kopf (Stealth.seen_part)
	_see_part = Stealth.seen_part(get_world_3d(), global_position + Vector3(0, body_height(2.0), 0), _player)
	return _see_part > 0.0


## Wie weit sie gerade sieht: hängt davon ab, wie sichtbar der Spieler ist (Dunkelheit, Mond, Licht, Schatten …).
func _sight_range() -> float:
	var f := 1.0
	if Research.buff_active("scent"):
		f = float(Research.gadget("scent_mask", "sight_factor", 0.5))
	return Stealth.sight_range(_player.visibility, f)


## Verdacht sammeln (Sehen, Atem) und je nach Stufe reagieren: stutzen, nachsehen, zuschlagen.
func _perceive(delta: float, sees: bool) -> void:
	if sees:
		awareness.see(delta, _player.global_position, _see_part, _dist(), _sight_range())
	var br := Stealth.breath_radius(_player)
	if br > 0.0 and _dist() < br and not _player.is_hidden():
		awareness.hear_breath(delta, _player.global_position)
	var changed := awareness.tick(delta)
	if changed < 0 or changed <= awareness.prev_stage or state in [State.LEAVE, State.CHASE, State.HIT_ENTRY, State.REACH, State.RECOIL] or _stare >= 0.0:
		return
	if changed >= Awareness.Stage.SUSPECT:
		# Kopf ruckt herum – zum Spieler, wenn sie ihn sieht, sonst zum Geräusch
		_head_track = 3.0
		_look_pos = awareness.last_pos
		CreatureSounds.play(get_parent(), "head_snap", global_position + Vector3(0, 1.9, 0), -1.0 if changed >= Awareness.Stage.ALERT else -6.0, _rng.randf_range(0.9, 1.1))
	if mode == "observe":
		return   # Beobachter schauen nur
	if changed == Awareness.Stage.ALERT and not _player_outside():
		# Durchs Fenster gesehen oder gehört, wo du im Haus bist: sie geht zum Zugang, der dir am nächsten ist
		awareness.calm_down(0.55)
		_choose_entry(_player.global_position)
		return
	if state not in [State.ARRIVE, State.PROWL, State.GO_ENTRY, State.SUSPECT, State.INVESTIGATE, State.OBSERVE]:
		return
	if changed == Awareness.Stage.SUSPECT and state != State.SUSPECT and state != State.INVESTIGATE:
		state = State.SUSPECT
		_path.clear()
		_timer = _rng.randf_range(2.5, 4.5)
	elif changed >= Awareness.Stage.INVESTIGATE and state != State.INVESTIGATE and not (changed == Awareness.Stage.ALERT and sees):
		_start_investigate()


## Nachsehen: zum letzten Reiz gehen (liegt er im Haus, zum nächsten Zugang).
func _start_investigate() -> void:
	var pos := awareness.last_pos
	if pos == Vector3.INF:
		_start_prowl()
		return
	_look_pos = pos
	if Cabin.is_inside(pos) or Cabin.in_footprint(pos.x, pos.z, 1.0):
		_choose_entry(pos)
		return
	var c := Stealth.cfg()
	_timer = _rng.randf_range(c.investigate_time.x, c.investigate_time.y)
	_go([_ground(pos + (global_position - pos).normalized() * 1.5)], cfg.prowl_speed)
	state = State.INVESTIGATE


func _player_near_light() -> bool:
	if not PowerManager.has_power():
		return false
	for sw in get_tree().get_nodes_in_group("light_switch"):
		if sw.is_on and sw.global_position.distance_to(_player.global_position) < 6.0:
			return true
	return false


## Taschenlampe: trifft der Lichtkegel die Kreatur?
func _update_light(delta: float) -> void:
	if not _player.light_shining():
		_lit_time = 0.0
		return
	var cam := _player.camera.global_transform
	var to_me := (global_position + Vector3(0, body_height(1.6), 0)) - cam.origin
	var d := to_me.length()
	if d > 30.0:
		_lit_time = 0.0
		return
	var fwd := -cam.basis.z
	if fwd.dot(to_me.normalized()) < cos(deg_to_rad(14.0)) or not _can_see_player():
		_lit_time = 0.0
		return
	_lit_time += delta
	if _lit_time > 0.6 and state in [State.OBSERVE, State.ARRIVE, State.PROWL]:
		# Beobachter wollen nicht gesehen werden
		if mode == "observe":
			_lit_time = 0.0
			SoundBank.play_at(get_parent(), "twig", global_position, 0.0)
			leave()
	if _lit_time > 0.4 and d < 9.0 and state in [State.REACH, State.CHASE, State.HIT_ENTRY]:
		# Aus nächster Nähe geblendet: weicht zurück (Licht gezielt einsetzen, GDD 2.4)
		_lit_time = 0.0
		CreatureSounds.play(get_parent(), "recoil", global_position + Vector3(0, 1.8, 0), 3.0)
		Bestiary.note("creature_repelled")
		state = State.RECOIL
		_timer = _rng.randf_range(12.0, 22.0)
		var away := (global_position - _player.global_position)
		away.y = 0
		_go([_ground(global_position + away.normalized() * 14.0)], cfg.chase_speed)


## Ist die Kreatur gerade im Blickfeld des Spielers (und nicht verdeckt)?
func is_in_player_view() -> bool:
	var cam := _player.camera.global_transform
	var to_me := (global_position + Vector3(0, body_height(1.4), 0)) - cam.origin
	if to_me.length() > 45.0:
		return false
	if (-cam.basis.z).dot(to_me.normalized()) < cos(deg_to_rad(38.0)):
		return false
	return _can_see_player()


## Beobachter: Wer wegschaut, findet beim erneuten Hinsehen nur noch leeren Wald (GDD 2.3).
func _check_vanish(delta: float) -> void:
	if mode != "observe" or state != State.OBSERVE:
		return
	if is_in_player_view():
		_seen_by_player = true
		_unseen_time = 0.0
	elif _seen_by_player:
		_unseen_time += delta
		if _unseen_time > 2.5:
			queue_free()


## Ein Geräusch: je näher und lauter, desto mehr Verdacht (die Stufen in _perceive entscheiden, was sie tut).
func _on_noise(pos: Vector3, radius: float) -> void:
	if state in [State.LEAVE, State.CHASE, State.HIT_ENTRY, State.REACH, State.RECOIL]:
		return
	if state == State.INSIDE and in_phase == In.DOOR and _door_step == "hit":
		return   # ihre eigenen Schläge machen sie nicht neugierig
	if not is_instance_valid(_breaking) and global_position.distance_to(pos) < radius * 2.0:
		_refill(radius * cfg.patience_noise)
	awareness.hear(pos, radius, global_position.distance_to(pos), 1.5, clampf(radius / 8.0, 0.5, 1.6))


# --- Bewegung -----------------------------------------------------------

func _go(points: Array, speed: float) -> void:
	_path.clear()
	for p in _via_fence(points):
		_path.append(_ground(_outside_house(p)))
	_speed = speed


## Die Kreatur betritt das Haus nicht: Ziele im Grundriss werden nach draußen geschoben.
static func _outside_house(p: Vector3) -> Vector3:
	# Veranda ist erlaubt (dort stehen Tür und Wohnzimmerfenster)
	if p.z > Cabin.HALF_Z + 0.1 and p.x > -5.8 and p.x < 1.4:
		return p
	var main := Rect2(-Cabin.HALF_X, -Cabin.HALF_Z, Cabin.HALF_X * 2.0, Cabin.HALF_Z * 2.0)
	for _i in 3:
		var moved := false
		for r: Rect2 in [main, Cabin.OFFICE, Cabin.KIDS]:
			var g := r.grow(0.9)
			var q := Vector2(p.x, p.z)
			if not g.has_point(q):
				continue
			# zur nächsten Kante dieses Rechtecks hinausschieben
			var d_l := q.x - g.position.x
			var d_r := g.end.x - q.x
			var d_t := q.y - g.position.y
			var d_b := g.end.y - q.y
			var m := minf(minf(d_l, d_r), minf(d_t, d_b))
			if m == d_l:
				p.x = g.position.x - 0.01
			elif m == d_r:
				p.x = g.end.x + 0.01
			elif m == d_t:
				p.z = g.position.y - 0.01
			else:
				p.z = g.end.y + 0.01
			moved = true
		if not moved:
			break
	return p


func _follow_path(delta: float) -> bool:
	if _path.is_empty():
		return false
	var target := _path[0]
	var to := target - global_position
	to.y = 0.0
	var step := _speed * lerpf(1.0, cfg.crawl_speed_factor, _crawl_blend) * delta
	if not _watched and state in SNEAK_STATES and _dist() < cfg.freeze_range:
		step *= cfg.unseen_speed
	if to.length() <= step + 0.05:
		global_position = target
		_path.remove_at(0)
		if _climb_at != Vector3.INF and target.distance_to(_climb_at) < 0.05:
			_start_climb()
		return not _path.is_empty()
	var dir := to.normalized()
	var next := global_position + dir * step
	var ob := _obstacle_at(global_position + dir * 0.6)
	if ob:
		if _breaking != ob:
			_breaking = ob
			_break_timer = 0.5
		return false
	global_position = _ground(next)
	if state in [State.CHASE, State.LEAVE, State.RECOIL]:
		var g := Garden.current(get_tree())
		if g:
			global_position.y += g.rail_lift(global_position)   # setzt ohne Halt über den Zaun
	var look := global_position + dir
	look.y = global_position.y
	if look.distance_to(global_position) > 0.01:
		var t := global_transform.looking_at(look, Vector3.UP)
		global_transform.basis = global_transform.basis.slerp(t.basis.rotated(Vector3.UP, PI).orthonormalized(), clampf(delta * 6.0, 0.0, 1.0))
	return true


func _obstacle_at(p: Vector3) -> Structure:
	for o in get_tree().get_nodes_in_group("obstacle"):
		if (o as Structure).blocks_point(p, 0.35):
			return o
	return null


## Grelles Licht (Bewegungsmelder): Beobachter fliehen, andere weichen kurz zurück.
func on_bright_light(source: Vector3) -> void:
	if state == State.LEAVE:
		return
	_lit_time = 0.5
	if mode == "observe":
		leave()
	elif _rng.randf() < 0.6:
		CreatureSounds.play(get_parent(), "recoil", global_position + Vector3(0, 1.8, 0), 1.0)
		_recoil_from(source)


## Stroboskop (Forschung): flackerndes Licht verkrampft ihr Gewebe – sie flieht deutlich länger.
func on_strobe(source: Vector3) -> void:
	if state == State.LEAVE:
		return
	CreatureSounds.play(get_parent(), "recoil", global_position + Vector3(0, 1.8, 0), 3.0, 0.9)
	if mode == "observe":
		leave()
		return
	_recoil_from(source)
	_timer = _rng.randf_range(25.0, 40.0)


## Faustschlag oder Axthieb des Spielers: tut weh und verscheucht die Kreatur eine Weile.
## (Töten kann man sie damit nicht.) strength 0..1 – die Axt wirkt länger als die Faust.
## damage: "blunt" (Faust), "chop" (Axt, Hieb), "stab" (Blechschere, Stich)
func on_melee_hit(strength: float, from: Vector3, damage: String = "blunt") -> void:
	Bestiary.note("creature_hit")
	if state == State.LEAVE:
		return
	CreatureSounds.play(get_parent(), "pain", global_position + Vector3(0, 1.8, 0), 2.0, _rng.randf_range(0.95, 1.1))
	_head_track = 2.0
	# Ein Axthieb hinterlässt eine Gewebeprobe für die Forschung
	if damage == "chop":
		CrashSite.drop_tissue(get_parent(), global_position + Vector3(0.3, 0, 0.3))
	if mode == "observe":
		leave()
		return
	_recoil_from(from)
	_timer = lerpf(5.0, 14.0, strength)


## In eine Bärenfalle getreten: Schmerz, ein Stück Gewebe bleibt in den Zähnen hängen, sie flieht.
func on_trap(at: Vector3) -> void:
	CreatureSounds.play(get_parent(), "pain", global_position + Vector3(0, 1.8, 0), 4.0, _rng.randf_range(0.85, 1.0))
	_head_track = 2.0
	CrashSite.drop_tissue(get_parent(), at + Vector3(0.25, 0, 0.15), true)
	# manchmal bricht eine Kralle ab (Forschung 2.0)
	var drops := AlienDrops.get_for(get_tree())
	if drops and _rng.randf() < 0.5:
		drops.spawn("creature_claw", Creature._ground(at + Vector3(-0.3, 0, 0.2)) + Vector3(0, 0.02, 0))
	EventBus.screen_shake.emit(0.05)
	if state == State.LEAVE:
		return
	if mode == "observe":
		leave()
		return
	_recoil_from(at, cfg.patience_pain)
	_timer = _rng.randf_range(12.0, 20.0)


func _recoil_from(source: Vector3, cost: float = -1.0) -> void:
	if state == State.INSIDE:
		_inside_exit(true)
		return
	_spend(cost if cost >= 0.0 else cfg.patience_scared)
	_climb_t = -1.0
	state = State.RECOIL
	_timer = _rng.randf_range(10.0, 18.0)
	var away := global_position - source
	away.y = 0.0
	if away.length() < 0.1:
		away = global_position * Vector3(1, 0, 1)
	_go([_ground(global_position + away.normalized() * 10.0)], cfg.chase_speed)


func _face(p: Vector3) -> void:
	var look := p
	look.y = global_position.y
	if look.distance_to(global_position) < 0.05:
		return
	var t := global_transform.looking_at(look, Vector3.UP)
	global_transform.basis = global_transform.basis.slerp(t.basis.rotated(Vector3.UP, PI).orthonormalized(), 0.05)


func _forward_of_entry() -> Vector3:
	if not is_instance_valid(_target_entry):
		return Vector3.ZERO
	var o: Vector3 = _target_entry.call("outside_point")
	var i: Vector3 = _target_entry.call("inside_point")
	return (o - i).normalized()


## Bodenhöhe: Gelände, auf der Veranda die Dielen.
static func _ground(p: Vector3) -> Vector3:
	var y := Terrain.height_at(p.x, p.z)
	if p.x > -5.6 and p.x < 1.2 and p.z > 4.6 and p.z < 6.6:
		y = Cabin.FLOOR_Y
	return Vector3(p.x, y, p.z)


func _nearest_ring(p: Vector3) -> int:
	var best := 0
	var bd := INF
	for i in RING.size():
		var d: float = (RING[i] as Vector3).distance_to(Vector3(p.x, 0, p.z))
		if d < bd:
			bd = d
			best = i
	return best


## Weg entlang des Rings vom nächsten Ringpunkt bis zum Ziel-Ringpunkt (kürzere Richtung).
func _ring_path_to(target_index: int) -> Array[Vector3]:
	var start := _nearest_ring(global_position)
	var n := RING.size()
	var fwd := posmod(target_index - start, n)
	var dirn := 1 if fwd <= n / 2 else -1
	var steps := fwd if dirn == 1 else n - fwd
	var out: Array[Vector3] = []
	for i in steps + 1:
		out.append(RING[posmod(start + i * dirn, n)])
	return out


func _pick_observe_spot() -> Vector3:
	_haunted = false
	if _player and _rng.randf() < cfg.haunt_chance:
		for i in 6:
			var p := PlayerTrail.recent(_rng, 45.0, 9.0, cfg.haunt_hours, _player.global_position)
			if p == Vector3.INF:
				break
			# Will sie ans Haus, steht sie nicht schon im Hof – sonst wäre der Zaun umsonst (31.12.)
			if mode == "observe" or not Garden.in_yard(p):
				_haunted = true
				return p
	return OBSERVE_SPOTS[_rng.randi() % OBSERVE_SPOTS.size()]


func _nearest_observe_spot() -> Vector3:
	var best: Vector3 = OBSERVE_SPOTS[0]
	for s in OBSERVE_SPOTS:
		if (s as Vector3).distance_to(global_position) < best.distance_to(global_position):
			best = s
	return best


# --- Animation und Geräusche -------------------------------------------

## Wechselt ab und zu zwischen aufrechtem Gang und Laufen auf allen Vieren (wie ein Tier).
## Zum Schlagen gegen Tür/Fenster, Hineingreifen und Angreifen richtet sie sich immer auf.
func _update_posture(delta: float) -> void:
	var must_stand := state in [State.HIT_ENTRY, State.REACH] or is_instance_valid(_breaking) or _stare >= 0.0
	if must_stand:
		_crawl = false
	else:
		_posture_timer -= delta
		if _posture_timer <= 0.0:
			_posture_timer = _rng.randf_range(cfg.posture_interval.x, cfg.posture_interval.y)
			var chance := cfg.crawl_chance_chase if state == State.CHASE else cfg.crawl_chance
			var was := _crawl
			_crawl = _rng.randf() < chance
			if _crawl and not was and _dist() < 25.0:
				# beim Niedergehen ein trockenes Knacken der Gelenke
				CreatureSounds.play(get_parent(), "head_snap", global_position + Vector3(0, 1.0, 0), -6.0, _rng.randf_range(0.7, 0.85))
	_crawl_blend = move_toward(_crawl_blend, 1.0 if _crawl else 0.0, delta * cfg.posture_blend_speed)


func _animate(delta: float, moving: bool) -> void:
	var speed_factor := _speed / cfg.walk_speed if moving else 0.0
	var c := smoothstep(0.0, 1.0, _crawl_blend)
	_animate_clips(delta, moving, c)
	if moving:
		_walk_phase += delta * (2.4 + speed_factor * 1.6) * lerpf(1.0, 1.35, c)
	var swing := sin(_walk_phase) * (28.0 if moving else 0.0) * clampf(speed_factor, 0.6, 1.6)
	var k := clampf(delta * 8.0, 0.0, 1.0)
	for side: int in [-1, 1]:
		var leg := _parts.get("leg_%d" % side) as Node3D
		var knee := _parts.get("knee_%d" % side) as Node3D
		var arm := _parts.get("arm_%d" % side) as Node3D
		var fore := _parts.get("forearm_%d" % side) as Node3D
		if leg:
			# aufrecht: Beine pendeln; auf allen Vieren: Knie vorne angewinkelt, Unterschenkel nach hinten
			var up_leg := swing * side
			var up_knee := maxf(0.0, -swing * side) * 1.2 + (6.0 if moving else 2.0)
			var cr_leg := -50.0 + swing * side * 0.8
			var cr_knee := 95.0 + maxf(0.0, swing * side) * 0.6
			leg.rotation_degrees.x = lerpf(up_leg, cr_leg, c)
			knee.rotation_degrees.x = lerpf(up_knee, cr_knee, c)
		if arm and not (side == 1 and state == State.HIT_ENTRY):
			var up_arm := -swing * side * 0.6 - (25.0 if state == State.CHASE else 4.0)
			var up_fore := -10.0 - (30.0 if state == State.CHASE else 0.0)
			# auf allen Vieren: Arme sind Vorderbeine, Ellbogen knicken unnatürlich nach hinten; diagonal zum Bein
			var cr_arm := -95.0 - swing * side * 0.9
			var cr_fore := 35.0 + maxf(0.0, -swing * side) * 0.5
			arm.rotation_degrees.x = lerpf(arm.rotation_degrees.x, lerpf(up_arm, cr_arm, c), k)
			fore.rotation_degrees.x = lerpf(up_fore, cr_fore, c)
	var hips := _parts.get("hips") as Node3D
	if hips:
		hips.position.y = lerpf(1.05, 0.74, c) + absf(sin(_walk_phase)) * lerpf(0.04, 0.03, c)
	var torso := _parts.get("torso") as Node3D
	if torso:
		torso.rotation_degrees.x = lerpf(22.0 if state == State.CHASE else 8.0, 75.0 + sin(_walk_phase * 2.0) * 3.0 * float(moving), c)
	var neck := _parts.get("neck") as Node3D
	if neck:
		# Kopf bleibt nach vorn gerichtet, auch wenn der Rücken waagrecht ist
		neck.rotation_degrees.x = lerpf(14.0, -58.0, c)
	var head := _parts.get("head") as Node3D
	if head:
		# Unheimliches, langsames Neigen des Kopfes beim Stillstehen
		var t := Time.get_ticks_msec() / 1000.0
		head.rotation_degrees.z = (sin(t * 0.4) * 18.0) if not moving else sin(_walk_phase * 0.5) * lerpf(4.0, 9.0, c)
		head.rotation_degrees.x = -8.0 if state == State.OBSERVE else 0.0
		if _head_track > 0.0 and _player:
			# Kopf blickt direkt in die Kamera des Spielers
			var local := to_local(_look_pos if _look_pos != Vector3.INF and not _saw_player else _player.camera.global_position)
			var yaw := clampf(rad_to_deg(atan2(local.x, local.z)), -80.0, 80.0)
			head.rotation_degrees.y = lerpf(head.rotation_degrees.y, yaw, clampf(delta * 14.0, 0.0, 1.0))
			head.rotation_degrees.z *= 0.2
		else:
			head.rotation_degrees.y = lerpf(head.rotation_degrees.y, 0.0, clampf(delta * 2.0, 0.0, 1.0))


## Christian 08.12.: Aufrecht laufen die echten Bewegungen aus der Modelldatei (Gehen, Schleichen, Rennen,
## Stehen). Auf allen Vieren bleibt das Gerüst (dafür gibt es keinen Clip). Der Schlagarm und das Hineingreifen
## laufen weiter übers Gerüst, Kopfdrehen kommt obendrauf (CreatureRig).
func _animate_clips(delta: float, moving: bool, c: float) -> void:
	var rig := _parts.get("rig") as CreatureRig
	if rig == null or rig.anim == null:
		return
	rig.clip_weight = 1.0 - c
	var clip := "Idle"
	var speed := 1.0
	var sf := cfg.model_height / 1.4
	if moving and _speed > 0.05:
		if _speed > cfg.prowl_speed + 0.3:
			clip = "Zombie Run Forward Right"
			speed = _speed / (CLIP_RUN_SPEED * sf)
		elif _speed > cfg.walk_speed + 0.2:
			clip = "Walk Forward"
			speed = _speed / (CLIP_WALK_SPEED * sf)
		else:
			clip = "Zombie Walk Forward"
			speed = _speed / (CLIP_SNEAK_SPEED * sf)
	elif state in [State.SUSPECT, State.INVESTIGATE]:
		clip = "Crouch Idle"
	rig.play_clip(clip, clampf(speed, 0.5, 3.2))
	var k := delta * 6.0
	var strike := Time.get_ticks_msec() < _strike_until or state == State.HIT_ENTRY
	rig.arm_proc[1] = move_toward(float(rig.arm_proc[1]), 1.0 if strike or state == State.REACH else 0.0, k)
	rig.arm_proc[-1] = move_toward(float(rig.arm_proc[-1]), 1.0 if state == State.REACH else 0.0, k)


func _sounds(delta: float, moving: bool) -> void:
	if moving:
		_step_timer -= delta * (_speed / cfg.walk_speed)
		if _step_timer <= 0.0:
			_step_timer = 0.55
			# Nur ab und zu ein Schritt, tief und dumpf – meist bewegt sie sich lautlos.
			# Auf der Jagd hört man sie deutlicher.
			var chance := cfg.step_chance_chase if state == State.CHASE else cfg.step_chance
			if _rng.randf() < chance:
				CreatureSounds.play(get_parent(), "step", global_position + Vector3(0, 0.1, 0), cfg.step_volume_db if _speed <= cfg.walk_speed else cfg.step_volume_chase_db, _rng.randf_range(cfg.step_pitch.x, cfg.step_pitch.y), 30.0)
			if _rng.randf() < 0.05:
				SoundBank.play_at(get_parent(), "twig", global_position, -2.0)
	# Atmen und Klicken: beim Beobachten eher Klicken, beim Herumschleichen gemischt,
	# ganz nah (am Fenster, auf der Jagd) schweres Atmen
	_breath_timer -= delta
	if _breath_timer <= 0.0 and _dist() < 22.0 and not is_instance_valid(_voice) and state != State.LEAVE:
		# Meist Stille. Klicken nur selten und nur, wenn sie nah ist – dann bedeutet es etwas.
		var close := _dist() < cfg.close_distance or state in [State.REACH, State.CHASE, State.HIT_ENTRY]
		if not close and _rng.randf() < cfg.far_silence_chance:
			_breath_timer = _rng.randf_range(cfg.far_silence_pause.x, cfg.far_silence_pause.y)
			return
		var kind := "breath"
		var vol := -6.0
		if close:
			kind = "breath" if _rng.randf() < 0.7 else ("click" if _rng.randf() < 0.5 else "breath_click")
			vol = -2.0
		var dur := _rng.randf_range(2.5, 5.5)
		_voice = CreatureSounds.play_phrase(self, kind, global_position + Vector3(0, 1.8, 0), vol, dur)
		# Pausen dazwischen – Stille macht es unheimlicher
		_breath_timer = dur + _rng.randf_range(2.0, 7.0)


## Kamerablitz (PhotoCamera): blendet wie die LED aus nächster Nähe – sie weicht zurück; wer nur beobachtet, verschwindet.
func on_camera_flash(from: Vector3) -> void:
	if state in [State.LEAVE, State.RECOIL]:
		return
	if state == State.INSIDE:
		CreatureSounds.play(get_parent(), "recoil", global_position + Vector3(0, 1.8, 0), 3.0)
		_inside_exit(true)
	elif state in [State.REACH, State.CHASE, State.HIT_ENTRY, State.INVESTIGATE, State.SUSPECT]:
		Bestiary.note("creature_repelled")
		CreatureSounds.play(get_parent(), "recoil", global_position + Vector3(0, 1.8, 0), 3.0)
		state = State.RECOIL
		_timer = _rng.randf_range(10.0, 18.0)
		var away := global_position - from
		away.y = 0
		_go([_ground(global_position + away.normalized() * 14.0)], cfg.chase_speed)
	elif mode == "observe":
		SoundBank.play_at(get_parent(), "twig", global_position, 0.0)
		leave()
