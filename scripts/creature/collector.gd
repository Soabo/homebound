class_name Collector
extends Node3D
## Der Sammler (Christian 24.12.2026): sucht einen unterwegs auf, am Tag, weit weg von der Hütte. Gegen ihn hilft kein Licht, keine Axt
## und kein Weglaufen – nur Verstecken und Stillsein. Er sieht schlecht, hört aber alles (das Gehör des „Horchers“) und geht den
## Fußspuren im Schnee nach. Hinter ihm läuft lautlos die Reihe (`CollectorRow`).
##  - HUNT: kommt auf der Spur, bleibt stehen, beugt sich herunter und horcht. Wer im Gebüsch oder Versteck die Luft anhält, ist
##    für ihn nicht da. Hat er einen bemerkt, kommt er mit langen, ruhigen Schritten – und nimmt einen mit (`CollectorTake`).
##  - PASS: zieht nur in der Ferne vorbei (das erste Mal immer).
## Kein fester Körper. Erscheint und verschwindet nur ungesehen. Werte: data/creatures/collector.tres. Wann: `CollectorDirector`.

enum State { PASS, TRACK, LISTEN, SEEK, WAIT, PURSUE, TAKE, LEAVE }

var cfg: CollectorConfig = CollectorConfig.get_default()
var state: State = State.TRACK
var harmless := false                 ## zieht nur vorbei, bemerkt einen nie wirklich
var awareness := Awareness.new()
var row: CollectorRow
var model: CollectorModel
var _rng := RandomNumberGenerator.new()
var _player: Player
var _t := 0.0
var _life := 0.0
var _goal := Vector3.INF
var _speed := 0.0
var _heading := Vector3(0, 0, 1)
var _dur := 5.0
var _rounds := 2
var _after_listen: State = State.TRACK
var _pause_t := 20.0
var _lost := 0.0
var _seq := -1                         ## zuletzt gelesener Abdruck (SnowTracks.Ring.total-Zählung)
var _read: Array[Vector3] = []         ## gelesene Abdrücke (für Überlagerung)
var _seen := false
var _unseen_t := 0.0
var _mimic: Array = []                 ## Schritte des Spielers: [Zeit, Gangart]
var _mimic_at := -1.0
var _foot_w: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _foot_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _foot_to: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _foot_t: Array[float] = [1.0, 1.0]
var _foot_up := Vector2.ZERO
var _last_foot := 0
var _brush_t := 6.0
var _bend_goal := 0.0
var _look_goal := 0.0
var _noted := false
var _take: CollectorTake
var _doubted := false                  ## hat schon einmal in das Versteck hineingehorcht
var _close := false                    ## geht gerade dorthin, um hineinzuhorchen
var _pass_turn := 0.0


static func spawn(scene: Node, at: Vector3, toward: Vector3, harmless_pass: bool = false) -> Collector:
	var c := Collector.new()
	c.harmless = harmless_pass
	c.position = Vector3(at.x, Terrain.height_at(at.x, at.z), at.z)
	var d := toward - at
	d.y = 0.0
	c._heading = d.normalized() if d.length() > 0.1 else Vector3(0, 0, 1)
	c._goal = Vector3(toward.x, 0, toward.z)
	scene.add_child(c)
	return c


func _ready() -> void:
	name = "Collector"
	add_to_group("collector")
	add_to_group("aware")
	_rng.randomize()
	_player = get_tree().get_first_node_in_group("player") as Player
	rotation.y = atan2(_heading.x, _heading.z)
	model = CollectorModel.new()
	add_child(model)
	row = CollectorRow.new()
	get_parent().add_child.call_deferred(row)
	row.ready.connect(func() -> void: row.setup(cfg, global_position, -_heading), CONNECT_ONE_SHOT)
	for i in 2:
		_foot_w[i] = _foot_home(i, 0.0)
	EventBus.noise_made.connect(_on_noise)
	if _player:
		_player.stepped.connect(_on_step)
	_pause_t = _rng.randf_range(cfg.pause_every.x, cfg.pause_every.y)
	_rounds = _rng.randi_range(cfg.rounds.x, cfg.rounds.y)
	_enter(State.PASS if harmless else State.TRACK)
	if not harmless:
		_seq = _start_seq()
		if _seq >= 0:
			_goal = _ring().at[posmod(_seq, SnowTracks.MAX)]
			_read.append(_goal)


func _exit_tree() -> void:
	if is_instance_valid(row):
		row.queue_free()


func _enter(s: State) -> void:
	state = s
	_t = 0.0


func aware_value() -> float:
	return awareness.value


# --- Spuren lesen --------------------------------------------------------------------------------------

func _ring() -> SnowTracks.Ring:
	return SnowTracks.current.boots() if SnowTracks.current else null


## Ist dieser Abdruck für ihn lesbar? (noch zu sehen, nicht auf einem ausgetretenen Weg)
func readable(r: SnowTracks.Ring, seq: int) -> bool:
	var i := posmod(seq, SnowTracks.MAX)
	if seq < 0 or seq >= r.total or r.total - seq > SnowTracks.MAX or r.alpha[i] < 0.15:
		return false
	return WorldMap.trail_info(r.at[i].x, r.at[i].z).x > cfg.trail_margin and Terrain.road_distance(r.at[i].x, r.at[i].z) > 0.5


## Mit welchem Abdruck fängt er an? Mit dem, der ihm am nächsten ist.
func _start_seq() -> int:
	var r := _ring()
	if r == null:
		return -1
	var best := -1
	var bd := 40.0
	for s in range(maxi(r.total - SnowTracks.MAX, 0), r.total):
		var d := _flat(r.at[posmod(s, SnowTracks.MAX)] - global_position).length()
		if d < bd and readable(r, s):
			bd = d
			best = s
	return best


## Nächster Abdruck auf der Spur: der früheste neuere, der nah genug liegt und nicht über einer schon gelesenen Spur.
## INF = Spur zu Ende (Bach, Weg, Sprung zur Seite, auf der eigenen Spur zurückgelaufen).
func next_print() -> Vector3:
	var r := _ring()
	if r == null or _seq < 0:
		return Vector3.INF
	var from: Vector3 = _read[-1] if not _read.is_empty() else r.at[posmod(_seq, SnowTracks.MAX)]
	for s in range(_seq + 1, r.total):
		if not readable(r, s):
			continue
		var p := r.at[posmod(s, SnowTracks.MAX)]
		if _overlaps(p):
			continue
		if _flat(p - from).length() > cfg.track_gap:
			continue
		_seq = s
		return p
	return Vector3.INF


func _overlaps(p: Vector3) -> bool:
	for i in _read.size():
		# die letzten drei sind einfach die vorigen Schritte – da zählt nur, was fast genau darauf liegt (Umkehren)
		if _flat(_read[i] - p).length() < (cfg.overlap if i < _read.size() - 3 else cfg.overlap * 0.45):
			return true
	return false


func _refind() -> bool:
	var r := _ring()
	if r == null or _seq < 0:
		return false
	for s in range(_seq + 1, r.total):
		var p := r.at[posmod(s, SnowTracks.MAX)]
		if readable(r, s) and not _overlaps(p) and _flat(p - global_position).length() < cfg.find_radius:
			_seq = s
			_read.append(p)
			_goal = p
			return true
	return false


# --- Wahrnehmen ----------------------------------------------------------------------------------------

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


## Steht der Spieler unter einem Dach (zu niedrig für ihn)?
static func under_roof(pl: Player) -> bool:
	var p := pl.global_position
	if Cabin.is_inside(p) or Shed.is_inside(p) or RootChamber.is_inside(p) or not WorldMap.cut_at(Vector2(p.x, p.z)).is_empty() or Shelter.covers(p):
		return true
	var from := p + Vector3(0, 1.2, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 3.2, 0))
	q.exclude = [pl.get_rid()]
	return not pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _covered() -> bool:
	return _player.is_hidden() or _player.is_concealed()


## Atem, wie er ihn hört: außer Puste nach dem Rennen laut, sonst leise. Angst macht ihn etwas lauter – aber nicht so viel wie bei den
## anderen (vor ihm hat man immer Angst; sonst könnte man sich nie verstecken).
func _breath() -> float:
	if _player.holding_breath:
		return 0.0
	var sc := Stealth.cfg()
	return (sc.breath_radius_panting if _player.panting() else sc.breath_radius) * (1.0 + cfg.breath_fear * _player.fear.level)


func _hearing() -> float:
	return cfg.hearing * (cfg.listen_factor if state == State.LISTEN else 1.0)


func _perceive(delta: float, dist: float) -> void:
	var covered := _covered()
	if not covered or (not _player.is_hidden() and dist < cfg.cover_touch):
		var range_m := Stealth.sight_range(_player.visibility, cfg.sight_factor)
		if dist < range_m:
			var moving := Vector2(_player.velocity.x, _player.velocity.z).length() > 0.4 or _player.light_shining()
			var part := Stealth.seen_part(get_world_3d(), eye(), _player) * (1.0 if moving else cfg.still_factor)
			awareness.see(delta, _player.global_position, part, dist, range_m)
	var br := _breath() * cfg.breath_factor * (cfg.breath_hidden_factor if _player.is_hidden() else 1.0) * (cfg.listen_factor if state == State.LISTEN else 1.0)
	if br > 0.0 and dist < br:
		awareness.hear_breath(delta, _player.global_position)
	awareness.tick(delta)
	if harmless:
		awareness.value = minf(awareness.value, 0.75)


func _on_noise(pos: Vector3, radius: float) -> void:
	if state in [State.TAKE, State.LEAVE]:
		return
	var before := awareness.value
	if awareness.hear(pos, radius, pos.distance_to(global_position), _hearing(), clampf(radius / 8.0, 0.5, 1.6)) and before < 0.3 and awareness.value >= 0.3:
		_pass_turn = 3.5


func _on_step(gait: String, _pos: Vector3) -> void:
	_mimic.append([Time.get_ticks_msec() / 1000.0, gait])
	if _mimic.size() > 9:
		_mimic.pop_front()


func eye() -> Vector3:
	return to_global(model.head_pos)


func seen_now() -> bool:
	if _player == null:
		return false
	for h: float in [4.2, 2.6]:
		var at := global_position + Vector3(0, h, 0)
		if Unease.current:
			if Unease.current.sees(at, 130.0):
				return true
		elif _player.camera.is_position_in_frustum(at):
			return true
	return false


## Kamerablitz: Er sieht schlecht – aber das sieht er.
func on_camera_flash(from: Vector3) -> void:
	if state in [State.TAKE, State.LEAVE] or harmless:
		return
	awareness.value = 1.0
	awareness.last_pos = from


# --- Ablauf --------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_t += delta
	_life += delta
	var to := _flat(_player.global_position - global_position)
	var dist := to.length()
	if state != State.TAKE:
		if state != State.LEAVE:
			_perceive(delta, dist)
			if GameState.dead or TimeManager.is_night() or _player.in_tent != null or SiegeNight.current != null \
					or _life > cfg.max_seconds or Vector2(_player.global_position.x, _player.global_position.z).length() < cfg.home_distance:
				leave()
		_note(dist)
	_bend_goal = 0.0
	_look_goal = 0.0
	model.ground = move_toward(model.ground, 1.0, delta)
	match state:
		State.PASS: _pass(delta, to, dist)
		State.TRACK: _track(delta, dist)
		State.SEEK: _seek(delta)
		State.LISTEN: _listen(delta, to, dist)
		State.WAIT: _wait()
		State.PURSUE: _pursue(delta, to, dist)
		State.LEAVE: _leave(delta, dist)
	if state in [State.TRACK, State.SEEK, State.LISTEN, State.WAIT] and awareness.alert():
		if _covered() and not _doubted:
			# In einem Versteck gibt es eine zweite Chance: Er weiß, dass da etwas ist, kommt ganz nah heran und horcht hinein
			_doubted = true
			awareness.calm_down(0.5)
			_goal = _player.global_position
			_close = true
			_enter(State.SEEK)
		elif under_roof(_player) and not _player.is_hidden():
			awareness.calm_down(0.55)
			_start_listen(State.SEEK)
		else:
			_enter(State.PURSUE)
			_lost = 0.0
			SoundBank.play_rec(get_parent(), "collector_found", eye(), 0.0, 70.0)
			Tasks.flag("collector_noticed")
	_move_body(delta)
	if is_instance_valid(row) and not row.members.is_empty():
		row.advance(global_position, delta)
	_ambient(delta, dist)


func _note(dist: float) -> void:
	_seen = seen_now()
	_unseen_t = 0.0 if _seen else _unseen_t + get_physics_process_delta_time()
	if not _noted and _seen and dist < 75.0 and _t > 1.0:
		_noted = true
		Tasks.flag("collector_seen")
		if CollectorDirector.current:
			CollectorDirector.current.met += 1   # erst wer ihn wirklich gesehen hat, kann gesucht werden


## Schritt auf ein Ziel zu; weicht Stämmen und Wänden aus. true = angekommen.
func _walk(goal: Vector3, speed: float, delta: float, near: float = 0.4) -> bool:
	var to := _flat(goal - global_position)
	if to.length() < near:
		_speed = move_toward(_speed, 0.0, delta * 3.0)
		return true
	var dir := to.normalized()
	var space := get_world_3d().direct_space_state
	var chosen := dir
	for ang: float in [0.0, 0.45, -0.45, 0.9, -0.9, 1.4, -1.4]:
		var d := dir.rotated(Vector3.UP, ang)
		var from := global_position + Vector3(0, 1.6, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + d * 1.6)
		q.exclude = [_player.get_rid()]
		var next := global_position + d * 1.6
		if space.intersect_ray(q).is_empty() and not Cabin.blocks_ground(next, 1.0) and Barrier.between(get_tree(), global_position, next, 0.5) == null and Terrain.water_level_at(next.x, next.z) - Terrain.height_at(next.x, next.z) < 1.4:
			chosen = d
			break
	_speed = move_toward(_speed, speed, delta * 2.2)
	_heading = _heading.slerp(chosen, clampf(delta * 2.6, 0.0, 1.0)).normalized()
	_heading.y = 0.0
	var step := chosen.lerp(_heading, 0.5).normalized() * _speed * delta
	var p := global_position + step
	p.y = global_position.y
	global_position = p
	return false


func _stand(delta: float) -> void:
	_speed = move_toward(_speed, 0.0, delta * 3.0)


func _face(p: Vector3, delta: float, rate: float = 1.2) -> void:
	var d := _flat(p - global_position)
	if d.length() > 0.1:
		_heading = _heading.slerp(d.normalized(), clampf(delta * rate, 0.0, 1.0)).normalized()


## Zieht vorbei. Hört er etwas, bleibt er stehen und dreht den Kopf – und mit ihm die ganze Reihe.
func _pass(delta: float, to: Vector3, dist: float) -> void:
	_pass_turn = maxf(_pass_turn - delta, 0.0)
	if _pass_turn > 0.0 and _seen:
		_stand(delta)
		_look_goal = clampf(wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI), -1.5, 1.5)
		_turn_row(1.0, delta)
		return
	_turn_row(0.0, delta)
	if _walk(_goal, cfg.walk_speed, delta, 2.0):
		leave()
	if (_unseen_t > 1.5 and (_life > 90.0 or dist > 120.0)) or (_unseen_t > 0.4 and dist < 16.0):
		queue_free()   # ungesehen fort – von Nahem steht dort nur Wald


func _track(delta: float, dist: float) -> void:
	_turn_row(0.0, delta)
	var speed := cfg.far_speed if dist > cfg.far_distance else cfg.track_speed
	if awareness.stage() >= Awareness.Stage.INVESTIGATE and awareness.last_pos != Vector3.INF:
		_goal = awareness.last_pos
		_enter(State.SEEK)
		return
	if awareness.stage() == Awareness.Stage.SUSPECT and _t > 2.0:
		awareness.calm_down(0.29)
		_start_listen(State.TRACK, cfg.pause_seconds)
		return
	_pause_t -= delta
	if _pause_t <= 0.0:
		_pause_t = _rng.randf_range(cfg.pause_every.x, cfg.pause_every.y)
		_start_listen(State.TRACK, cfg.pause_seconds)
		return
	if not _walk(_goal, speed, delta, 0.9):
		return
	# am Abdruck angekommen: weiter zum nächsten (mehrere überspringen, damit er flüssig geht)
	var n := next_print()
	for k in 2:
		if n == Vector3.INF:
			break
		_read.append(n)
		_goal = n
		n = next_print()
	if n != Vector3.INF:
		_read.append(n)
		_goal = n
	elif _flat(_goal - global_position).length() < 0.9:
		if _seq >= 0 and WorldMap.trail_info(global_position.x, global_position.z).x < 4.0 and _rounds > 0:
			# auf einem Weg verloren: noch ein Stück in derselben Richtung
			_goal = global_position + _heading * _rng.randf_range(cfg.overshoot.x, cfg.overshoot.y)
			_seq = -1 if _rng.randf() < 0.6 else _seq
			_enter(State.SEEK)
			return
		_start_listen(State.SEEK)


func _seek(delta: float) -> void:
	_turn_row(0.0, delta)
	if not _close and awareness.stage() >= Awareness.Stage.INVESTIGATE and awareness.last_pos != Vector3.INF and awareness._quiet < 0.2:
		_goal = awareness.last_pos
	var near := 1.7 if _covered() else 1.1
	if _walk(_goal, cfg.track_speed, delta, near) or _t > 25.0:
		_close = false
		_start_listen(State.SEEK)


func _start_listen(then: State, secs: Vector2 = Vector2.ZERO) -> void:
	var r := cfg.listen_seconds if secs == Vector2.ZERO else secs
	_dur = _rng.randf_range(r.x, r.y)
	_after_listen = then
	_mimic_at = -1.0
	if secs == Vector2.ZERO and _rng.randf() < cfg.mimic_chance and _mimic.size() >= 4:
		_mimic_at = _dur * 0.35
	_enter(State.LISTEN)
	SoundBank.play_rec(get_parent(), "collector_bend", global_position + Vector3(0, 2.5, 0), -4.0, 40.0)


## Er steht, beugt sich herunter und horcht. Ist jemand nah, kommt der Kopf bis dicht heran.
func _listen(delta: float, to: Vector3, dist: float) -> void:
	_stand(delta)
	var short := _dur <= cfg.pause_seconds.y
	_bend_goal = (0.35 if short else 1.0) if _t < _dur - 1.2 else 0.0
	model.tilt = lerpf(model.tilt, sin(_t * 0.9) * 0.55, clampf(delta * 2.0, 0.0, 1.0))
	if dist < 5.0 and not short:
		model.ground = move_toward(model.ground, 0.0, delta * 2.0)
		if _covered():
			_face(_player.global_position, delta, 0.8)
	_look_goal = sin(_t * 0.7 + 1.0) * 0.7
	if _mimic_at > 0.0 and _t > _mimic_at:
		_mimic_at = -1.0
		_play_mimic()
	if _t < _dur:
		return
	if _after_listen == State.TRACK:
		_enter(State.TRACK)
		return
	_rounds -= 1
	if _rounds > 0:
		if _rng.randf() < cfg.refind_chance and _refind():
			_enter(State.TRACK)
			return
		var c := awareness.last_pos if awareness.last_pos != Vector3.INF and awareness.value > 0.2 else global_position
		var a := _rng.randf() * TAU
		_goal = c + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(cfg.search_radius.x, cfg.search_radius.y)
		if dist < 4.0 and _covered():
			# hier war nichts: als Nächstes sucht er ein Stück weiter weg – Zeit zum Durchatmen
			awareness.calm_down(0.1)
			_goal = global_position - to.normalized().rotated(Vector3.UP, _rng.randf_range(-0.9, 0.9)) * cfg.search_radius.y
		_enter(State.SEEK)
	elif _rounds == 0 and _rng.randf() < cfg.wait_chance:
		_dur = _rng.randf_range(cfg.wait_seconds.x, cfg.wait_seconds.y)
		_enter(State.WAIT)
	else:
		leave()


## Steht reglos wie ein toter Baum. Wer jetzt aufsteht, hat verloren.
func _wait() -> void:
	_speed = 0.0
	if awareness.stage() >= Awareness.Stage.INVESTIGATE and awareness.last_pos != Vector3.INF:
		_goal = awareness.last_pos
		_rounds = 1
		_enter(State.SEEK)
	elif _t > _dur:
		leave()


func _pursue(delta: float, to: Vector3, dist: float) -> void:
	_turn_row(0.0, delta)
	var hidden := _player.is_hidden()
	var known := awareness._quiet < 0.6
	_lost = 0.0 if known else _lost + delta
	if under_roof(_player) and not hidden:
		_goal = global_position if dist < 5.0 else _player.global_position
		_walk(_goal, cfg.track_speed, delta, 4.0)
		if _t > 6.0:
			awareness.calm_down(0.5)
			_rounds = maxi(_rounds, 1)
			_start_listen(State.SEEK)
		return
	var goal := _player.global_position if known else awareness.last_pos
	if goal == Vector3.INF:
		goal = _player.global_position
	_look_goal = clampf(wrapf(atan2(to.x, to.z) - rotation.y, -PI, PI), -1.2, 1.2)
	var there := _walk(goal, cfg.pursue_speed, delta, cfg.take_distance * 0.8)
	if known and dist <= cfg.take_distance and not harmless:
		take()
		return
	if _lost > cfg.lose_seconds or (there and not known):
		awareness.calm_down(0.55)
		_rounds = maxi(_rounds, 2)
		_start_listen(State.SEEK)


## Er hat einen: ab hier läuft `CollectorTake`.
func take() -> void:
	if state == State.TAKE or GameState.dead:
		return
	_enter(State.TAKE)
	_speed = 0.0
	if _player.hidden_in is HideSpot:
		(_player.hidden_in as HideSpot).exit(_player, false, true)
	_take = CollectorTake.new()
	_take.collector = self
	_take.player = _player
	get_parent().add_child(_take)


func leave() -> void:
	if state == State.LEAVE or state == State.TAKE:
		return
	_enter(State.LEAVE)
	var away := _flat(global_position - _player.global_position)
	away = away.normalized() if away.length() > 0.5 else -_heading
	# nicht rückwärts durch die eigene Reihe: seitlich weg
	var side := Vector3(-away.z, 0, away.x) * (1.0 if _heading.dot(Vector3(-away.z, 0, away.x)) >= 0.0 else -1.0)
	_goal = global_position + (away * 0.7 + side).normalized() * 160.0


func _leave(delta: float, dist: float) -> void:
	_turn_row(0.0, delta)
	_walk(_goal, cfg.walk_speed * 1.3, delta, 3.0)
	if (_unseen_t > 1.0 and dist > 45.0) or (_unseen_t > 6.0 and dist > 22.0) or dist > 150.0:
		queue_free()


func _turn_row(to: float, delta: float) -> void:
	if is_instance_valid(row):
		row.turn = move_toward(row.turn, to, delta * 0.9)
		if to > 0.0:
			row.watch = _player.global_position


## Macht leise die letzten Schritte des Spielers nach.
func _play_mimic() -> void:
	Tasks.flag("collector_mimic")
	var t0 := float(_mimic[0][0])
	var at := eye()
	for m: Array in _mimic:
		var gait: String = m[1]
		get_tree().create_timer(clampf(float(m[0]) - t0, 0.0, 7.0)).timeout.connect(func() -> void:
			if is_inside_tree():
				Footsteps.play(get_parent(), Vector3(at.x, Terrain.height_at(at.x, at.z), at.z), gait, -5.0))


# --- Gestalt -------------------------------------------------------------------------------------------

func _foot_home(i: int, lead: float) -> Vector3:
	var x := model.hip_x * (1.0 if i == 0 else -1.0)
	var side := Vector3(_heading.z, 0, -_heading.x)
	var p := global_position + side * x + _heading * lead
	p.y = Terrain.height_at(p.x, p.z)
	return p


func _move_body(delta: float) -> void:
	var yaw := atan2(_heading.x, _heading.z)
	rotation.y = lerp_angle(rotation.y, yaw, clampf(delta * 4.0, 0.0, 1.0))
	# Füße: bleiben stehen, bis der Körper weit genug voraus ist, dann ein langer Schritt
	var k := clampf(_speed / maxf(cfg.walk_speed, 0.1), 0.0, 3.5)
	var stride := cfg.stride * lerpf(0.75, 1.15, clampf(k / 3.0, 0.0, 1.0))
	var dur := cfg.step_seconds / maxf(lerpf(0.9, 0.95, k), 0.3) if k <= 1.0 else minf(cfg.step_seconds, stride * 0.92 / maxf(_speed, 0.1))
	for i in 2:
		if _foot_t[i] < 1.0:
			_foot_t[i] = minf(_foot_t[i] + delta / dur, 1.0)
			var f := smoothstep(0.0, 1.0, _foot_t[i])
			_foot_to[i] = _foot_to[i].lerp(_foot_home(i, stride * 0.5 * clampf(k, 0.0, 1.0)), delta * 3.0)
			var p := _foot_from[i].lerp(_foot_to[i], f)
			p.y = lerpf(_foot_from[i].y, Terrain.height_at(_foot_to[i].x, _foot_to[i].z), f) + sin(_foot_t[i] * PI) * cfg.step_lift
			_foot_w[i] = p
			if _foot_t[i] >= 1.0:
				_foot_w[i].y = Terrain.height_at(p.x, p.z)
				_step_sound(i)
	var other := 1 - _last_foot
	if _foot_t[0] >= 1.0 and _foot_t[1] >= 1.0:
		var off := _flat(_foot_w[other] - _foot_home(other, 0.0)).length()
		if off > (stride * 0.46 if k > 0.15 else 0.3):
			_foot_from[other] = _foot_w[other]
			_foot_to[other] = _foot_home(other, stride * 0.5 * clampf(k, 0.0, 1.0))
			_foot_t[other] = 0.0
			_last_foot = other
		elif k <= 0.15 and _flat(_foot_w[_last_foot] - _foot_home(_last_foot, 0.0)).length() > 0.3:
			_last_foot = other   # im Stehen auch den anderen Fuß heranholen
	# Höhe des Körpers folgt den Füßen weich
	var g := (_foot_w[0].y + _foot_w[1].y) * 0.5 if _foot_t[0] >= 1.0 and _foot_t[1] >= 1.0 else Terrain.height_at(global_position.x, global_position.z)
	global_position.y = lerpf(global_position.y, g, clampf(delta * 3.0, 0.0, 1.0))
	for i in 2:
		model.feet[i] = to_local(_foot_w[i])
	if state != State.LISTEN:
		model.tilt = lerpf(model.tilt, 0.0, clampf(delta, 0.0, 1.0))
	model.bend = move_toward(model.bend, _bend_goal, delta * 0.5) if state != State.TAKE else model.bend
	model.look = lerpf(model.look, _look_goal, clampf(delta * 1.6, 0.0, 1.0))
	var phase := (_foot_t[0] - _foot_t[1]) * (1.0 if _last_foot == 0 else 1.0)
	model.sway = lerpf(model.sway, clampf(phase, -1.0, 1.0) * clampf(k, 0.0, 1.0) + sin(_life * 0.8) * 0.25, clampf(delta * 2.5, 0.0, 1.0))
	model.arm_swing = lerpf(model.arm_swing, clampf(phase, -1.0, 1.0) * clampf(k, 0.0, 1.0), clampf(delta * 2.0, 0.0, 1.0))
	model.pose()


func _step_sound(i: int) -> void:
	var p := _foot_w[i]
	if _player.global_position.distance_to(p) > 70.0:
		return
	if not SoundBank.play_rec(get_parent(), "collector_step", p, 0.0, 70.0):
		Footsteps.play(get_parent(), p, "sneak", 4.0)
		if _speed > 2.5:
			SoundBank.play_at(get_parent(), "thud", p, -20.0, 0.6)
	var st := SnowTracks.current
	if st and SnowTracks.can_print(p):
		st.add_print(st.ring_for("collector"), p, rotation.y + PI, 1.0, i == 0)


## Unterwegs streift er Äste: Es knarrt, Schnee rieselt aus den Kronen, Zweige bewegen sich.
func _ambient(delta: float, _dist: float) -> void:
	if _speed > 0.4:
		Wind.disturb(global_position + Vector3(0, 0.6, 0), clampf(_speed / 3.0, 0.3, 1.0))
	_brush_t -= delta * (1.0 if _speed > 0.4 else 0.25)
	if _brush_t <= 0.0:
		_brush_t = _rng.randf_range(5.0, 11.0)
		CollectorDirector.crown_snow(get_parent(), global_position, _rng)
