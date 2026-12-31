class_name Scurrier
extends Node3D
## Der Huscher (Christian 19.12.2026): flink, auf allen Vieren, hält nie still. Nachts rennt er in Schüben ums Haus,
## über die Gred und übers Dach, rüttelt an allem – und sucht eine Lücke. Wer alles geschlossen hat, hört ihn nur.
## Ist ein Zugang offen (oder eine Tür nicht abgeschlossen, oder selten: der Ofen kalt), ist er in Sekunden im Haus,
## schlägt einmal zu (mittlerer Schaden) und verschwindet wieder nach draußen.
## Kein fester Körper. Körper: Christians Modell (`ScurrierModel`, 20.12.) mit vier daraus geschnittenen Bewegungen;
## fehlt die Datei, die Kreatur auf allen Vieren als Notbehelf.
## Verhalten: data/creatures/scurrier.tres (ScurrierConfig). Wann: ThreatConfig „Huscher“.

enum State { ARRIVE, RUN, STILL, PROBE, ROOF, SWEEP, ENTER, INSIDE, EXIT, LEAVE }

## Laufweg dicht an den Wänden – um Büro-Anbau (Norden) und Kinderzimmer-Anbau (Westen) herum, vorn um die Gred.
const LOOP := [
	Vector3(-10.3, 0, -5.7), Vector3(-3.5, 0, -5.8), Vector3(-3.5, 0, -9.2), Vector3(4.6, 0, -9.2), Vector3(4.6, 0, -5.8),
	Vector3(7.5, 0, -5.8), Vector3(7.6, 0, 0.0), Vector3(7.5, 0, 6.0), Vector3(2.6, 0, 7.9), Vector3(-3.0, 0, 8.7),
	Vector3(-7.3, 0, 7.6), Vector3(-7.4, 0, 2.0), Vector3(-10.3, 0, 1.9),
]

var cfg: ScurrierConfig = ScurrierConfig.get_default()
var state: State = State.ARRIVE
var hits: int = 0
var effect_only: bool = false        ## am Tag: huscht nur einmal durchs Bild (DayEncounters „scurry“)
var entered_by: String = ""          ## door | window | chimney | "" (nie drin gewesen)
var _player: Player
var _rng := RandomNumberGenerator.new()
var _t: float = 0.0
var _life: float = 0.0
var _stay: float = 200.0
var _path: Array[Vector3] = []
var _speed: float = 7.5
var _dir: int = 1
var _loop: Array[Vector3] = []
var _burst: float = 4.0
var _still: float = 8.0
var _entry: Node3D
var _probe_t: float = 0.0
var _looked: float = 0.0
var _step_t: float = 0.0
var _phase: float = 0.0
var _moving: bool = false
var _parts: Dictionary = {}
var _rig: CreatureRig
var _anim: AnimationPlayer           ## vom echten Modell (sonst null → Notbehelf)
var _clip: String = ""
var _pounce_t: float = 0.0
var _pounce_hit: bool = true
var _inside_t: float = 0.0
var _goal_inside := Vector3.INF
var _paths: HousePaths               ## Wege im Haus, beim Hereinkommen abgetastet
var _last_seen := Vector3.INF        ## dorthin läuft er weiter, wenn er den Spieler aus den Augen verliert
var _chase_t: float = 0.0
var _searched: Array[Vector3] = []   ## hier war er schon – kein Hin und Her
var _strike_cd: float = 0.0
var _after_exit: float = -1.0
var _chimney_done: bool = false
var _roof_from := Vector3.ZERO
var _roof_to := Vector3.ZERO
var _dart_cd: float = 0.0
var _voice_cd: float = 3.0
var _prowl: bool = false             ## dieser Schub: kriechen statt rennen
var _brush: AudioStreamPlayer3D      ## Streifen an der Wand, wandert mit ihm
var _beat: int = 0                   ## Vierertakt der Hände
var _listen_t: float = -1.0          ## bis zum Wittern in der Pause
var _spike_cd: float = 0.0
var _garden: Garden
var _feel: int = 0                   ## wie viele Tastgeräusche am Zugang schon waren


static func spawn(scene: Node, at: Vector3 = Vector3.INF) -> Scurrier:
	var s := Scurrier.new()
	if at == Vector3.INF:
		var a := randf() * TAU
		at = Vector3(cos(a), 0, sin(a)) * s.cfg.arrive_distance
	s.position = _ground(at)
	scene.add_child(s)
	return s


## Am Tag nur ein Schatten: rennt einmal von A nach B und ist fort (kein Verhalten, greift nie an).
static func spawn_effect(scene: Node, from: Vector3, to: Vector3) -> Scurrier:
	var s := Scurrier.new()
	s.effect_only = true
	s.position = _ground(from)
	scene.add_child(s)
	s._go([_ground(to)], s.cfg.dart_speed)
	var d := to - from
	s.rotation.y = atan2(d.x, d.z)
	return s


func _ready() -> void:
	name = "Scurrier"
	_rng.randomize()
	_player = get_tree().get_first_node_in_group("player") as Player
	if effect_only:
		name = "ScurrierGlimpse"
		add_to_group("day_figure")
		_build_body()
		return
	add_to_group("scurrier")
	_stay = _rng.randf_range(cfg.stay_seconds.x, cfg.stay_seconds.y)
	_dir = 1 if _rng.randf() < 0.5 else -1
	_build_body()
	_fit_loop()
	Tasks.flag("scurrier_here")
	_enter(State.ARRIVE)
	_go([_loop[_nearest_loop(global_position)]], cfg.run_speed)


func _build_body() -> void:
	var holder := Node3D.new()
	holder.name = "Body"
	add_child(holder)
	var got := ScurrierModel.build(holder, cfg)
	_anim = got.get("anim") as AnimationPlayer
	if _anim:
		_play("lurk", 1.0)
		return
	# Notbehelf ohne Modelldatei: die Kreatur, kleiner, dauerhaft auf allen Vieren
	for c in holder.get_children():
		c.queue_free()
	holder.scale = Vector3.ONE * cfg.body_scale
	_parts = Creature.build_model(holder)
	_rig = _parts.get("rig") as CreatureRig
	if _rig:
		_rig.clip_weight = 0.0
	for c in find_children("*", "CollisionObject3D", true, false):
		c.queue_free()


func _play(clip: String, speed: float) -> void:
	if _anim == null:
		return
	if _clip != clip:
		_clip = clip
		_anim.play("h/" + clip, 0.06 if clip == "pounce" else 0.12)
	_anim.speed_scale = speed


## Laufweg an das anpassen, was im Hof steht: Punkte, an denen etwas im Weg ist, rücken nach außen.
func _fit_loop() -> void:
	_loop.clear()
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	for p: Vector3 in LOOP:
		var q := p
		if space:
			var out := Vector3(p.x, 0, p.z).normalized()
			for k in 6:
				var probe := _ground(q) + Vector3(0, 0.55, 0)
				var sh := SphereShape3D.new()
				sh.radius = 0.32
				var prm := PhysicsShapeQueryParameters3D.new()
				prm.shape = sh
				prm.transform = Transform3D(Basis(), probe)
				if _player:
					prm.exclude = [_player.get_rid()]
				if space.intersect_shape(prm, 1).is_empty():
					break
				q += out * 0.45
		_loop.append(q)


static func _ground(p: Vector3) -> Vector3:
	return Creature._ground(p)


func _nearest_loop(p: Vector3) -> int:
	var best := 0
	var bd := INF
	for i in _loop.size():
		var d := Vector2(_loop[i].x - p.x, _loop[i].z - p.z).length()
		if d < bd:
			bd = d
			best = i
	return best


func _go(points: Array, speed: float) -> void:
	_path.clear()
	for p: Vector3 in points:
		_path.append(p)
	_speed = speed


func _enter(s: State) -> void:
	state = s
	_t = 0.0


func is_inside_house() -> bool:
	return state == State.INSIDE or (state == State.ENTER and Cabin.is_inside(global_position)) or (state == State.EXIT and Cabin.is_inside(global_position))


# --- Ablauf ------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	_t += delta
	_life += delta
	if effect_only:
		_moving = false
		if not _follow(delta) or _t > 8.0:
			queue_free()
			return
		if _player_looks_at_me():
			Tasks.flag("scurrier_seen")
		_animate(delta)
		_sounds(delta)
		return
	_dart_cd = maxf(_dart_cd - delta, 0.0)
	_strike_cd = maxf(_strike_cd - delta, 0.0)
	_moving = false
	if state != State.LEAVE and (not TimeManager.is_night() or GameState.dead):
		leave()
	match state:
		State.ARRIVE:
			if not _follow(delta):
				_start_burst()
		State.RUN:
			_react(delta)
			_burst -= delta
			if not _follow(delta) or _burst <= 0.0:
				_after_burst()
		State.STILL:
			_react(delta)
			_still -= delta
			_face(_player.global_position, delta, 3.0)
			if _still <= 0.0:
				_start_burst()
		State.PROBE:
			_react(delta)
			if not _follow(delta):
				_probe(delta)
		State.ROOF:
			_roof(delta)
		State.SWEEP:
			_react(delta)
			if not _follow(delta):
				_start_burst()
		State.ENTER:
			if not _follow(delta):
				_inside_t = 0.0
				_goal_inside = Vector3.INF
				_enter(State.INSIDE)
		State.INSIDE:
			_inside(delta)
		State.EXIT:
			if not _follow(delta):
				_after_exit = _rng.randf_range(cfg.after_exit_seconds.x, cfg.after_exit_seconds.y)
				_start_burst()
		State.LEAVE:
			if not _follow(delta) or _t > 12.0:
				queue_free()
				return
	if _after_exit >= 0.0 and state in [State.RUN, State.STILL]:
		_after_exit -= delta
		if _after_exit < 0.0:
			leave()
	elif _life > _stay and state in [State.RUN, State.STILL] and entered_by == "":
		leave()
	_animate(delta)
	_sounds(delta)


func leave() -> void:
	_prowl = false
	if state == State.LEAVE:
		return
	if is_inside_house():
		_start_exit()
		_after_exit = 0.5
		return
	var away := Vector3(global_position.x, 0, global_position.z)
	away = away.normalized() if away.length() > 0.5 else Vector3(1, 0, 0)
	_go([_ground(global_position + away * 40.0)], cfg.dart_speed)
	_enter(State.LEAVE)


func dawn() -> void:
	leave()


func _start_burst() -> void:
	# Christian 24.12.: Sitzt man im Haus, kriecht er meist hörbar rundherum – immer weiter in dieselbe Richtung, mit Pausen dazwischen
	_prowl = Cabin.is_inside(_player.global_position) and _after_exit < 0.0 and not _on_porch() and _rng.randf() < cfg.prowl_share
	if _prowl:
		if _rng.randf() < 0.12:
			_dir = -_dir
		_burst = _rng.randf_range(cfg.prowl_seconds.x, cfg.prowl_seconds.y)
		_run_loop(_loop.size() / 2)
		_enter(State.RUN)
		return
	_burst = _rng.randf_range(cfg.burst_seconds.x, cfg.burst_seconds.y)
	if _rng.randf() < 0.3:
		_dir = -_dir
	var r := _rng.randf()
	# übers Dach nur, wenn man im Haus ist (dann hört man ihn über sich)
	if r < cfg.roof_chance and Cabin.is_inside(_player.global_position):
		_start_roof()
		return
	if r < cfg.roof_chance + cfg.sweep_chance:
		# hinaus zum Zaun und zurück – quer über den Hof
		var out := Vector3(global_position.x, 0, global_position.z).normalized().rotated(Vector3.UP, _rng.randf_range(-0.7, 0.7))
		_go([_ground(global_position + out * _rng.randf_range(7.0, 12.0)), _loop[_nearest_loop(global_position)]], cfg.dart_speed)
		_enter(State.SWEEP)
		return
	_run_loop(_rng.randi_range(2, _loop.size()))
	_enter(State.RUN)


## Punkte auf dem Laufweg von a nach b, kürzere Richtung.
func _along_loop(a: int, b: int) -> Array:
	var n := _loop.size()
	var fwd := posmod(b - a, n)
	var dir := 1 if fwd <= n / 2 else -1
	var pts: Array = [_loop[a]]
	for i in range(1, (fwd if dir == 1 else n - fwd) + 1):
		pts.append(_loop[posmod(a + i * dir, n)])
	return pts


func _on_porch() -> bool:
	return global_position.z > 4.6 and global_position.z < 6.8 and global_position.x > -5.8 and global_position.x < 1.4


func _run_loop(count: int) -> void:
	if _on_porch():
		# von der Gred nur über die Treppe hinunter
		var down: Array = [_ground(Vector3(-3.0, 0, 6.3)), _ground(Vector3(-3.0, 0, 8.4))]
		down.append_array(_along_loop(9, posmod(9 + count * _dir, _loop.size())))
		_go(down, cfg.run_speed)
		return
	var start := _nearest_loop(global_position)
	var pts: Array = []
	for i in range(1, count + 1):
		pts.append(_loop[posmod(start + i * _dir, _loop.size())])
	if _prowl and pts.size() > 1:
		# beim Kriechen nicht zum nächsten Eckpunkt zurück, sondern von hier aus weiter
		var ahead := (pts[0] as Vector3) - global_position
		var seg := (pts[1] as Vector3) - (pts[0] as Vector3)
		if ahead.length() < 1.2 or ahead.dot(seg) < -0.5 * ahead.length() * seg.length():
			pts.pop_front()
	_go(pts, cfg.prowl_speed if _prowl else cfg.run_speed)


func _after_burst() -> void:
	# Ausnahme Kamin: einmal je Besuch, nur bei kaltem Ofen
	if not _chimney_done and _life > 25.0:
		_chimney_done = true
		if _rng.randf() < cfg.chimney_chance and _chimney_open():
			_start_chimney()
			return
	if _rng.randf() < (cfg.prowl_probe_chance if _prowl else cfg.probe_chance):
		_pick_entry()
		if _entry:
			var goal: Vector3 = _entry.call("outside_point")
			# außen herum bis vor den Zugang (nie quer durchs Haus)
			var pts: Array = _along_loop(_nearest_loop(global_position), _nearest_loop(goal))
			# auf die Gred nur über die Treppe
			if goal.z > 4.6 and goal.z < 6.8 and goal.x > -5.8 and goal.x < 1.4:
				pts.append(_ground(Vector3(-3.0, 0, 8.4)))
				pts.append(_ground(Vector3(-3.0, 0, 6.3)))
			pts.append(_ground(goal))
			_go(pts, cfg.prowl_speed * 1.4 if _prowl else cfg.run_speed)
			_probe_t = 0.0
			_feel = 0
			_enter(State.PROBE)
			return
	_pause()


## Stehenbleiben. Beim Kriechen kurz und mit einem Wittern an genau dieser Stelle – so weiß man, wo er jetzt hockt.
func _pause() -> void:
	var span := cfg.prowl_pause if _prowl else cfg.still_seconds
	_still = _rng.randf_range(span.x, span.y)
	_listen_t = _rng.randf_range(0.7, 1.6) if _prowl else -1.0
	_enter(State.STILL)


## Zugang aussuchen: Offenes zuerst (er findet die Lücke), sonst irgendeinen.
func _pick_entry() -> void:
	_entry = null
	var all := get_tree().get_nodes_in_group("entry_point")
	var open: Array = []
	var rest: Array = []
	for e in all:
		if not (e is Node3D) or not Cabin.is_inside((e as Node3D).call("inside_point")):
			continue   # nur das Haus
		if bool(e.call("is_breached")):
			open.append(e)
		else:
			rest.append(e)
	if not open.is_empty():
		_entry = open[_rng.randi() % open.size()]
	elif not rest.is_empty():
		if _prowl:
			# beim Kriechen den nächsten in der Reihe, nicht quer ums ganze Haus
			var here := global_position
			rest.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(here) < b.global_position.distance_to(here))
			_entry = rest[_rng.randi() % mini(2, rest.size())]
		else:
			_entry = rest[_rng.randi() % rest.size()]


func open_entries() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("entry_point"):
		if e is Node3D and Cabin.is_inside((e as Node3D).call("inside_point")) and bool(e.call("is_breached")):
			n += 1
	return n


func _probe(delta: float) -> void:
	if _entry == null or not is_instance_valid(_entry):
		_start_burst()
		return
	_face(_entry.global_position, delta, 10.0)
	_probe_t += delta
	if bool(_entry.call("is_breached")):
		_start_enter(_entry, "door" if _entry is Door else "window")
		return
	# Abtasten (Christian 24.12.: „nur Standard Kratz und Klopf Geräusche“): Hände am Rahmen, dann wittert er am Spalt, dann ein Ruck
	var at := _entry.global_position + Vector3(0, 0.7 if _entry is Door else 0.3, 0)
	var beats: Array = [0.15, 0.42, 0.62, 1.15]
	if _feel < beats.size():
		if _probe_t >= float(beats[_feel]):
			if _feel < 3:
				_hear("scurrier_hand", at + Vector3(0, _feel * 0.22, 0), cfg.hand_db + 1.0, _rng.randf_range(0.9, 1.1))
			elif not _own("scurrier_sniff_gap", at, 0.0):
				_hear("creature_sniff", at, -4.0, 1.28)
			_feel += 1
		return
	if _probe_t < 2.9:
		return
	if _entry is Door:
		var d := _entry as Door
		if not _own("scurrier_door_try", d.global_position + Vector3(0, 0.6, 0), 2.0):
			d.rattle()
		if not d.is_locked and _rng.randf() < cfg.unlocked_door_chance:
			# nur zugedrückt: er bekommt sie auf
			d.set_open(true)
			_start_enter(_entry, "door")
			return
	elif not _own("scurrier_window_try", _entry.global_position, 1.0):
		for k in 3:
			get_tree().create_timer(0.09 * k).timeout.connect(_hear.bind("scurrier_hand", at, cfg.hand_db + 3.0, 1.12))
	EventBus.noise_made.emit(global_position, 6.0)
	_still = _rng.randf_range(1.0, 4.0)
	_listen_t = -1.0
	_enter(State.STILL)


func _start_enter(e: Node3D, how: String) -> void:
	entered_by = how
	Tasks.flag("scurrier_inside")
	EventBus.fear_spike.emit(0.7)
	_go([_ground_in(e.call("outside_point")), _ground_in(e.call("inside_point"))], cfg.inside_speed)
	_entry = e
	_enter(State.ENTER)


func _ground_in(p: Vector3) -> Vector3:
	if Cabin.is_inside(p):
		return Vector3(p.x, Cabin.FLOOR_Y, p.z)
	return _ground(p)


## Feuerstelle im Haus, an der er herauskäme (Kamin vor Küchenofen).
func _fireplace() -> Node3D:
	var best: Node3D = null
	for h in get_tree().get_nodes_in_group("heat_source"):
		if h is Node3D and Cabin.is_inside((h as Node3D).global_position):
			if best == null or h.has_method("strength"):
				best = h
	return best


## Der Kamin ist nur frei, wenn im Haus nichts brennt (auch keine Restglut).
func _chimney_open() -> bool:
	if _fireplace() == null:
		return false
	for h in get_tree().get_nodes_in_group("heat_source"):
		if not (h is Node3D) or not Cabin.is_inside((h as Node3D).global_position):
			continue
		if h.has_method("strength") and float(h.call("strength")) > 0.0:
			return false
		if h.has_method("stored_heat") and float(h.call("stored_heat")) > 0.05:
			return false
		if h.has_method("lit") and bool(h.call("lit")):
			return false
	return true


## Durch den Kamin: Kratzen im Schacht, dann steht er vor dem Ofen.
func _start_chimney() -> void:
	var f := _fireplace()
	if f == null:
		_start_burst()
		return
	entered_by = "chimney"
	Tasks.flag("scurrier_inside")
	Tasks.flag("scurrier_chimney")
	var top := Vector3(f.global_position.x, Cabin.WALL_TOP + Cabin.ROOF_RISE, f.global_position.z)
	if not _own("scurrier_chimney", f.global_position + Vector3(0, 2.0, 0), 3.0):
		SoundBank.play_at(get_parent(), "roof_steps", top, 2.0, 1.5, 12.0)
		SoundBank.play_at(get_parent(), "scratch", f.global_position + Vector3(0, 2.0, 0), 3.0, 0.8, 10.0)
	EventBus.fear_spike.emit(0.7)
	# erscheint vor dem Ofen (ein Schritt zur Raummitte)
	var to_mid := Vector3(-f.global_position.x, 0, -f.global_position.z).normalized()
	visible = false
	global_position = Vector3(f.global_position.x, Cabin.FLOOR_Y, f.global_position.z) + to_mid * 0.9
	_path.clear()
	_inside_t = -1.6   # so lange kratzt es im Schacht, bevor er herauskommt
	_goal_inside = Vector3.INF
	_enter(State.INSIDE)


# --- Im Haus ------------------------------------------------------------------------------------

func _chest() -> Vector3:
	return global_position + Vector3(0, 0.5, 0)


func _sees_player() -> bool:
	var chest := _player.global_position + Vector3(0, _player.body_height() * 0.6, 0)
	return Stealth.line_clear(get_world_3d(), _chest(), chest, [_player.get_rid()])


func _inside(delta: float) -> void:
	_inside_t += delta
	if _inside_t < 0.0:
		return
	if _paths == null:
		_paths = HousePaths.scan(get_world_3d(), [_player.get_rid()])
		_path.clear()
		_last_seen = Vector3.INF
		_searched.clear()
	if not visible:
		visible = true
		SoundBank.play_at(get_parent(), "thud", global_position, 0.0, 1.3, 8.0)
	var pp := _player.global_position
	if _pounce_t > 0.0:
		_pounce_t -= delta
		_face(pp, delta, 14.0)
		# im Sprung ein Stück auf den Spieler zu
		var gap := pp - global_position
		gap.y = 0.0
		if gap.length() > 0.7:
			global_position += gap.normalized() * minf(2.5 * delta, gap.length() - 0.7)
		if not _pounce_hit and _pounce_t <= cfg.pounce_seconds * 0.4:
			_land_hit()
		return
	var here := Cabin.is_inside(pp) and not _player.is_hidden()
	if _inside_t > cfg.inside_seconds or hits >= cfg.hits:
		_start_exit()
		return
	if here and _sees_player():
		var to := pp - global_position
		to.y = 0.0
		if to.length() <= cfg.strike_distance:
			_face(pp, delta, 14.0)
			_path.clear()
			if _strike_cd <= 0.0:
				_strike()
			return
		_last_seen = pp
		_goal_inside = Vector3.INF
		_chase_t -= delta
		if _path.is_empty() or _chase_t <= 0.0:
			_chase_t = 0.25
			_go(_paths.route(global_position, pp, true), cfg.inside_speed)
		_follow(delta)
		return
	# eben noch gesehen: erst dorthin, um die Möbel herum (vorher pendelte er hinter der Couch, Christian 30.12.)
	if _last_seen != Vector3.INF:
		_goal_inside = _last_seen
		_last_seen = Vector3.INF
		_go(_paths.route(global_position, _goal_inside, true), cfg.inside_speed)
	# sucht: von Stelle zu Stelle, jede nur einmal; ist er überall gewesen, geht er
	if _goal_inside == Vector3.INF or _path.is_empty():
		_goal_inside = Vector3.INF
		var spots: Array = Apparition.INSIDE_SPOTS.duplicate()
		spots.shuffle()
		for s: Vector3 in spots:
			var g := Vector3(s.x, Cabin.FLOOR_Y, s.z)
			if _searched.has(s) or g.distance_to(global_position) < 1.0:
				continue
			var way := _paths.route(global_position, g)
			if way.is_empty():
				continue
			_searched.append(s)
			_goal_inside = g
			_go(way, cfg.inside_speed)
			break
		if _goal_inside == Vector3.INF:
			_start_exit()
			return
		if _rng.randf() < 0.4:
			if not _own("scurrier_rummage", global_position, 0.0):
				SoundBank.play_at(get_parent(), "clatter", global_position, -2.0, _rng.randf_range(0.9, 1.2), 8.0)
	_follow(delta)


## Angriff: erst duckt er sich und springt, der Treffer fällt mitten im Sprung.
func _strike() -> void:
	_last_seen = Vector3.INF
	_strike_cd = 1.4
	_pounce_t = cfg.pounce_seconds
	_pounce_hit = false
	_clip = ""
	_play("pounce", 1.0)


func _land_hit() -> void:
	_pounce_hit = true
	hits += 1
	Tasks.flag("scurrier_struck")
	_player.take_damage(cfg.hit_damage, global_position, "scurrier")
	EventBus.screen_shake.emit(0.5)
	EventBus.fear_spike.emit(1.0)
	if not _own("scurrier_attack", _chest(), 3.0):
		CreatureSounds.play(get_parent(), "shriek", _chest(), 0.0, 1.5)


func _start_exit() -> void:
	var pts: Array = []
	var door := _entry if entered_by != "chimney" and _entry != null and is_instance_valid(_entry) else null
	if door == null or not bool(door.call("is_breached")):
		# Weg versperrt oder durch den Kamin gekommen: er nimmt die Haustür und macht sie sich selbst auf
		for e in get_tree().get_nodes_in_group("entry_point"):
			if e is Door and Cabin.is_inside((e as Door).inside_point()):
				door = e
				break
		if door is Door:
			(door as Door).is_locked = false
			(door as Door).set_open(true)
	if door:
		# innen um die Möbel herum zum Ausgang
		if _paths and Cabin.is_inside(global_position):
			pts.append_array(_paths.route(global_position, door.call("inside_point"), true))
		pts.append(_ground_in(door.call("inside_point")))
		pts.append(_ground_in(door.call("outside_point")))
	pts.append(_ground(Vector3(-3.0, 0, 8.4)))
	pts.append(_loop[9])
	_paths = null
	_go(pts, cfg.dart_speed)
	_enter(State.EXIT)


# --- Dach -------------------------------------------------------------------------------------

func _start_roof() -> void:
	var y := Cabin.WALL_TOP + Cabin.ROOF_RISE - 0.1
	var s := 1.0 if _rng.randf() < 0.5 else -1.0
	_roof_from = Vector3(-Cabin.HALF_X * s, y, _rng.randf_range(-1.0, 1.0))
	_roof_to = Vector3(Cabin.HALF_X * s, y, _rng.randf_range(-1.0, 1.0))
	global_position = _roof_from
	_path.clear()
	if not _own("scurrier_run_roof", (_roof_from + _roof_to) * 0.5, 3.0):
		SoundBank.play_at(get_parent(), "roof_steps", (_roof_from + _roof_to) * 0.5, 2.0, 1.5, 12.0)
	Tasks.flag("scurrier_roof")
	_enter(State.ROOF)


func _roof(delta: float) -> void:
	var dur := _roof_from.distance_to(_roof_to) / cfg.run_speed
	var u := clampf(_t / dur, 0.0, 1.0)
	var p := _roof_from.lerp(_roof_to, u)
	_face_dir(_roof_to - _roof_from, delta, 20.0)
	global_position = p
	_moving = true
	if u >= 1.0:
		# springt hinunter und läuft weiter
		global_position = _loop[_nearest_loop(p)]
		_start_burst()


# --- Reaktionen -----------------------------------------------------------------------------------

func _react(delta: float) -> void:
	if _dart_cd > 0.0:
		return
	var seen := _player_looks_at_me()
	_looked = _looked + delta if seen else maxf(_looked - delta * 2.0, 0.0)
	if _looked > 0.2:
		Tasks.flag("scurrier_seen")
	if _led_on_me() or _looked >= cfg.look_seconds:
		if _led_on_me():
			Tasks.flag("scurrier_lit")
		_dart_away()


func _player_looks_at_me() -> bool:
	var cam := _player.camera.global_transform
	var to := _chest() - cam.origin
	var d := to.length()
	if d > 40.0 or d < 0.2 or (-cam.basis.z).dot(to / d) < 0.82:
		return false
	return Stealth.line_clear(get_world_3d(), cam.origin, _chest(), [_player.get_rid()])


func _led_on_me() -> bool:
	if not _player.light_shining() or _player.hands.screen_mode:
		return false
	var cam := _player.camera.global_transform
	var to := _chest() - cam.origin
	var d := to.length()
	if d > cfg.led_range or rad_to_deg((-cam.basis.z).angle_to(to.normalized())) > cfg.led_cone:
		return false
	return Stealth.line_clear(get_world_3d(), cam.origin, _chest(), [_player.get_rid()])


## Schießt auf die andere Seite des Hauses – weg ist er nicht.
func _dart_away() -> void:
	_prowl = false
	_looked = 0.0
	_dart_cd = 3.5
	var far := _nearest_loop(Vector3(-global_position.x, 0, -global_position.z))
	var pts: Array = _along_loop(_nearest_loop(global_position), far)
	_go(pts, cfg.dart_speed)
	_burst = 6.0
	_enter(State.RUN)
	CreatureSounds.play(get_parent(), "click_short", _chest(), -4.0, 1.5)


## An den Spießen gestochen: zuckt zurück, hockt sich hin und läuft dann andersherum. Kurz danach springt er darüber.
func _shy_from(sp: Structure) -> void:
	_spike_cd = 9.0
	_prowl = false
	_dir = -_dir
	sp.bloody()
	if not _own("scurrier_hurt", _chest(), -2.0):
		CreatureSounds.play(get_parent(), "pain", _chest(), -4.0, 1.6)
	_path.clear()
	_pause()


## Bärenfalle: humpelt davon und kommt heute nicht wieder
func on_trap(_at: Vector3) -> void:
	if not _own("scurrier_hurt", _chest(), 2.0):
		CreatureSounds.play(get_parent(), "pain", _chest(), 0.0, 1.5)
	leave()


## Faust oder Axt: er lässt ab und flieht aus dem Haus.
func on_melee_hit(_kind: String = "fist") -> void:
	Tasks.flag("scurrier_repelled")
	if not _own("scurrier_hurt", _chest(), 2.0):
		CreatureSounds.play(get_parent(), "pain", _chest(), 0.0, 1.5)
	hits = cfg.hits
	if is_inside_house():
		_start_exit()
	else:
		_dart_away()


func on_camera_flash(_from: Vector3) -> void:
	if not is_inside_house():
		_dart_away()


# --- Bewegung, Körper, Töne -------------------------------------------------------------------------

func _follow(delta: float) -> bool:
	if _path.is_empty():
		return false
	var target := _path[0]
	var to := target - global_position
	to.y = 0.0
	var step := _speed * delta
	if to.length() <= step + 0.05:
		global_position = target
		_path.remove_at(0)
		_moving = true
		return not _path.is_empty()
	var dir := to.normalized()
	var p := global_position + dir * step
	var up := 0.0
	if not Cabin.is_inside(p) and not effect_only:
		_spike_cd = maxf(_spike_cd - delta, 0.0)
		var sp := Barrier.at(get_tree(), global_position + dir * 0.6, 0.25)
		if sp and sp.hurts() and _spike_cd <= 0.0 and state in [State.RUN, State.PROBE, State.SWEEP]:
			_shy_from(sp)
			return true
		if _garden == null:
			_garden = Garden.current(get_tree())
		up = maxf(Barrier.lift(get_tree(), p), _garden.rail_lift(p) if _garden else 0.0)
	p.y = lerpf(global_position.y, (_ground_in(p) if Cabin.is_inside(p) else _ground(p)).y + up, clampf(delta * 14.0, 0.0, 1.0))
	global_position = p
	_face_dir(dir, delta, 14.0)
	_moving = true
	return true


func _face(target: Vector3, delta: float, rate: float) -> void:
	_face_dir(target - global_position, delta, rate)


func _face_dir(d: Vector3, delta: float, rate: float) -> void:
	d.y = 0.0
	if d.length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), clampf(delta * rate, 0.0, 1.0))


## Auf allen Vieren (wie die Kreatur im Kriechgang, nur viel schneller); im Stand geduckt und zuckend.
func _animate(delta: float) -> void:
	if _anim:
		if _pounce_t > 0.0:
			return
		if _moving:
			var v := _speed if state != State.INSIDE else cfg.inside_speed
			_play("run", ScurrierModel.clip_length("run") * v / maxf(cfg.run_stride * (0.5 if _prowl and state in [State.RUN, State.PROBE] else 1.0), 0.5))
		elif state == State.PROBE:
			_play("scratch", 1.0)
		else:
			_play("lurk", 1.0)
		return
	if _moving:
		_phase += delta * 17.0
	var swing := sin(_phase) * (30.0 if _moving else 0.0)
	var twitch := sin(Time.get_ticks_msec() * 0.011) * 2.0 if not _moving else 0.0
	for side: int in [-1, 1]:
		var leg := _parts.get("leg_%d" % side) as Node3D
		var knee := _parts.get("knee_%d" % side) as Node3D
		var arm := _parts.get("arm_%d" % side) as Node3D
		var fore := _parts.get("forearm_%d" % side) as Node3D
		if leg:
			leg.rotation_degrees.x = -50.0 + swing * side * 0.8
		if knee:
			knee.rotation_degrees.x = 95.0 + maxf(0.0, swing * side) * 0.6
		if arm:
			arm.rotation_degrees.x = -95.0 - swing * side * 0.9
		if fore:
			fore.rotation_degrees.x = 35.0 + maxf(0.0, -swing * side) * 0.5
	var hips := _parts.get("hips") as Node3D
	if hips:
		hips.position.y = (0.74 if _moving else 0.6) + absf(sin(_phase)) * 0.03
	var torso := _parts.get("torso") as Node3D
	if torso:
		torso.rotation_degrees.x = 78.0 + sin(_phase * 2.0) * 3.0 * float(_moving) + twitch
	var neck := _parts.get("neck") as Node3D
	if neck:
		neck.rotation_degrees.x = -58.0
	var head := _parts.get("head") as Node3D
	if head:
		# im Stand ruckt der Kopf von Seite zu Seite – er horcht
		head.rotation_degrees.y = 0.0 if _moving else roundf(sin(Time.get_ticks_msec() * 0.0021) * 2.0) * 32.0
		head.rotation_degrees.z = sin(_phase * 0.5) * 8.0 if _moving else 0.0


## Man soll ihm mit dem Ohr folgen können: Jede Hand hört man genau dort, wo er gerade ist, dazu streift er an den Balken entlang.
## Beim Kriechen ein ungleicher Vierertakt, beim Rennen ein schnelles Trappeln. Steht er, ist es still – bis auf ein Wittern.
func _sounds(delta: float) -> void:
	var crawling := _moving and _prowl and state in [State.RUN, State.PROBE]
	if _brush == null and not effect_only:
		_brush = SoundBank.attach_loop(self, "scurrier_brush", cfg.brush_db, 40.0, 0.5)
		if _brush:
			_brush.unit_size = cfg.sound_unit
			_brush.panning_strength = cfg.sound_pan
	SoundBank.loop_level(_brush, 1.0 if crawling and visible else 0.0, delta, 5.0)
	if _moving and visible:
		_step_t -= delta
		if _step_t <= 0.0:
			_beat = (_beat + 1) % 4
			_step_t = float([0.17, 0.14, 0.17, 0.34][_beat]) * _rng.randf_range(0.92, 1.1) if crawling else 0.085
			var on_wood := Cabin.is_inside(global_position) or (global_position.z > 4.6 and global_position.z < 6.8 and global_position.x > -5.8 and global_position.x < 1.4) or state == State.ROOF
			# Untergrund (Schnee, Kies, Dielen) leise darunter, die Hände obenauf
			if on_wood:
				Footsteps.play_surface(get_parent(), global_position, "wood", "sneak", 1.0 if crawling else 3.0)
			else:
				Footsteps.play(get_parent(), global_position, "sneak", 1.0 if crawling else 2.0)
			if crawling or _beat % 2 == 0:
				_hear("scurrier_hand", global_position + Vector3(0, 0.25, 0), cfg.hand_db - (0.0 if crawling else 3.0), _rng.randf_range(0.93, 1.08))
	if state == State.STILL and _listen_t > 0.0:
		_listen_t -= delta
		if _listen_t <= 0.0 and not _own("scurrier_sniff_gap", _chest(), 0.0):
			_hear("creature_sniff", _chest(), -5.0, 1.28)
	_voice_cd -= delta
	if _voice_cd <= 0.0:
		_voice_cd = _rng.randf_range(5.0, 16.0)
		if state == State.STILL and _rng.randf() < 0.5:
			if not _own("scurrier_chitter", _chest(), -3.0):
				CreatureSounds.play(get_parent(), "click_short", _chest(), -8.0, 1.6)


## Klang genau an einer Stelle, mit deutlichem Links/Rechts (damit man weiß, an welcher Wand er ist).
func _hear(id: String, pos: Vector3, db: float, pitch: float = 1.0) -> void:
	if not is_inside_tree() or not SoundBank.has_recording(id):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = SoundBank.get_sound(id)
	p.volume_db = db
	p.pitch_scale = pitch
	p.unit_size = cfg.sound_unit
	p.panning_strength = cfg.sound_pan
	p.max_distance = 45.0
	p.attenuation_filter_cutoff_hz = 7000.0
	get_parent().add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)


## Eigene Aufnahme des Huschers spielen, wenn Christian sie geliefert hat (Liste „Huscher“ in tools/audio/wishlist_2026_12.py).
## Gibt false zurück, solange es sie nicht gibt – dann spielt der Aufrufer den Ersatzklang.
func _own(id: String, pos: Vector3, db: float) -> bool:
	return SoundBank.play_rec(get_parent(), id, pos, db, 45.0)
