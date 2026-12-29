class_name DayFigure
extends Node3D
## Ein Wesen, das sich am Tag zeigt (Christian 18.12.2026: „Evtl. sieht man die Wesen auch selten mal am Tag … der Spieler
## soll sie nicht lernen können. Sie sollen oft oder meistens nur erschrecken, aber auch zur Gefahr werden können“).
## Nur Aussehen und ein kleines Verhalten – kein fester Körper, keine Gruppe eines echten Gegners. Was aus der Begegnung
## wird (`outcome`), steht von Anfang an fest, ist aber von außen nicht zu erkennen:
##   scare  – verschwindet, sobald man wegsieht (oder läuft davon, wenn man zu lange starrt)
##   stalk  – wie scare; `DayEncounters` lässt es später näher wieder auftauchen
##   bluff  – richtet sich auf, schreit, rennt auf einen zu – und dreht kurz vorher ab
##   attack – beginnt genau wie bluff; beim Aufrichten tauscht `DayEncounters` die Figur gegen einen echten Zerfleischer
## Arten (`mode`): crossing | behind_tree | pacing | treetop | at_stream | back_turned | at_house. Werte: data/threat/day_encounters.json.

signal attack_now(at: Transform3D)
signal done(outcome: String, was_seen: bool)

var what: String = "mauler"        ## mauler | creature | seeker | scurrier (26.12.)
var pounce := false                ## ohne Vorspiel: gleich aufrichten und los
var mode: String = "crossing"
var outcome: String = "scare"
var conf: Dictionary = {}          ## ganze Datei
var move_dir := Vector3.RIGHT      ## crossing: Laufrichtung; pacing: Seite
var anchor := Vector3.ZERO         ## behind_tree/treetop: Stamm

var seen_time: float = 0.0
var ever_seen: bool = false
var state: String = "act"          ## act | warn | charge | veer | flee | gone
var _unseen: float = 0.0
var _stare: float = 0.0
var _t: float = 0.0
var _state_t: float = 0.0
var _player: Player
var _rng := RandomNumberGenerator.new()
var _mauler: Mauler
var _rig: CreatureRig
var _seeker: Seeker
var _hus: AnimationPlayer
var _hus_cfg: ScurrierConfig
var _hit_done := false
var _react_after: float = 2.0
var _stare_max: float = 7.0
var _timeout: float = 200.0
var _fear_amount: float = 0.0
var _fear_delay: float = 3.0
var _fear_done: bool = false
var _walked: float = 0.0
var _pause: float = -1.0
var _paused_once: bool = false
var _life: float = 30.0
var _vel := Vector3.ZERO
var _veer := Vector3.ZERO
var _ended: bool = false


func _fig() -> Dictionary:
	return conf.get("figure", {})


func _kind() -> Dictionary:
	return conf.get("kinds", {}).get(mode, conf.get(mode, {}))


static func _range(d: Dictionary, key: String, a: float, b: float, rng: RandomNumberGenerator) -> float:
	var r: Array = d.get(key, [a, b])
	return rng.randf_range(float(r[0]), float(r[1]))


func _ready() -> void:
	name = "DayFigure"
	add_to_group("day_figure")
	_rng.randomize()
	_player = get_tree().get_first_node_in_group("player") as Player
	_build()
	var f := _fig()
	_react_after = _range(f, "react_after", 1.2, 3.5, _rng)
	_stare_max = _range(f, "stare_max", 5.0, 9.0, _rng)
	_timeout = _range(f, "timeout", 150.0, 260.0, _rng)
	_life = _range(_kind(), "seconds", 18.0, 40.0, _rng)
	# Angstindikator: nur manchmal, und erst kurz nach dem Sehen (sonst wäre er ein Suchgerät)
	var fe: Dictionary = conf.get("fear", {})
	if _rng.randf() < float(fe.get("chance", 0.55)):
		_fear_amount = _range(fe, "amount", 0.25, 0.6, _rng)
		_fear_delay = _range(fe, "delay", 1.5, 5.0, _rng)
	if _rng.randf() < float(fe.get("drain_chance", 0.5)):
		add_to_group("day_presence")   # zieht dem Bild Farbe ab (FearConfig.drain_groups)
	match mode:
		"crossing":
			_clip("run", float(_kind().get("speed", 4.4)))
			SoundBank.play_rec.call_deferred(get_parent(), "figure_run_far", global_position + Vector3(0, 0.5, 0), 0.0, 90.0)
		"pacing":
			_clip("idle")
		"back_turned":
			_clip("idle")
		"treetop", "at_stream", "at_house", "behind_tree":
			_clip("crouch")


func _build() -> void:
	if what == "seeker":
		_seeker = Seeker.new()
		_seeker.cfg = SeekerConfig.get_default()
		_seeker.name = "Body"
		_seeker._build_model()   # nur das Modell – nie im Baum als echter Sucher (keine Gruppe, keine Töne)
		_seeker._eye_light.visible = false   # am Tag nur die Gestalt
		var m := _seeker._model
		_seeker.remove_child(m)
		add_child(m)
	elif what == "scurrier":
		var hh := Node3D.new()
		hh.name = "Body"
		add_child(hh)
		_hus_cfg = ScurrierConfig.get_default()
		_hus = ScurrierModel.build(hh, _hus_cfg).get("anim") as AnimationPlayer
	elif what == "mauler":
		_mauler = Mauler.new()
		add_child(_mauler)
		# nur das Aussehen: kein Verhalten, keine Gruppen, hört nichts
		_mauler.set_process(false)
		_mauler.set_physics_process(false)
		for g in _mauler.get_groups():
			_mauler.remove_from_group(g)
		if EventBus.noise_made.is_connected(Callable(_mauler, "_on_noise")):
			EventBus.noise_made.disconnect(Callable(_mauler, "_on_noise"))
		_mauler.position = Vector3.ZERO
		_mauler.rotation = Vector3.ZERO
	else:
		var holder := Node3D.new()
		holder.name = "Body"
		add_child(holder)
		var parts := Creature.build_model(holder)
		_rig = parts.get("rig") as CreatureRig
		if _rig:
			_rig.clip_weight = 1.0
	# Alle Modelle schauen nach +z, hier wird aber überall mit -z als vorn gerechnet: Körper umdrehen. (29.12. entdeckt: Seit dem 18.12.
	# liefen alle Gestalten am Tag rückwärts und zeigten einem beim Anstarren den Rücken.)
	for c in get_children():
		if c is Node3D:
			(c as Node3D).transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * (c as Node3D).transform
	for c in find_children("*", "CollisionObject3D", true, false):
		c.queue_free()


## Bewegung aus der Modelldatei: idle | crouch | walk | run | warn
func _clip(kind: String, speed: float = 0.0) -> void:
	if _mauler:
		match kind:
			"idle": _mauler._play("Idle", 0.35)
			"crouch": _mauler._play("Crouch Idle", 0.35)
			"walk": _mauler._play("Walk", 0.3, clampf(speed / 2.4, 0.6, 1.8))
			"run": _mauler._play("Sprint", 0.2, clampf(speed / 5.3, 0.7, 1.6))
			"warn": _mauler._play("Idle Shield", 0.2)
	elif _seeker:
		match kind:
			"idle": _seeker._play("Idle", 0.4)
			"warn": _seeker._play("Overhand Throw", 0.2, 0.7)
			"crouch": _seeker._play("Crouch Idle", 0.4)
			"walk": _seeker._play("Walk", 0.3, clampf(speed / Seeker.CLIP_WALK_SPEED, 0.5, 2.2))
			"run": _seeker._play("Walk Forward", 0.3, clampf(speed / Seeker.CLIP_FAST_SPEED, 0.7, 2.4))
	elif _hus:
		match kind:
			"idle", "crouch": _hus_play("lurk", 1.0)
			"warn": _hus_play("scratch", 1.0)
			"walk", "run": _hus_play("run", ScurrierModel.clip_length("run") * maxf(speed, 1.0) / maxf(_hus_cfg.run_stride, 0.5))
	elif _rig:
		match kind:
			"idle", "warn": _rig.play_clip("Idle")
			"crouch": _rig.play_clip("Crouch Idle")
			"walk": _rig.play_clip("Walk Forward", clampf(speed / Creature.CLIP_WALK_SPEED, 0.5, 3.2))
			"run": _rig.play_clip("Zombie Run Forward Right", clampf(speed / Creature.CLIP_RUN_SPEED, 0.5, 3.2))


func _hus_play(clip: String, speed: float) -> void:
	if _hus.current_animation != "h/" + clip:
		_hus.play("h/" + clip, 0.12)
	_hus.speed_scale = speed


func _eye() -> Vector3:
	return global_position + Vector3(0, 0.5 if what == "scurrier" else 1.1, 0)


func seen_now() -> bool:
	if Unease.current:
		return Unease.current.sees(_eye(), 95.0)
	return _player != null and _player.camera.is_position_in_frustum(_eye())


func _face_dir(d: Vector3, delta: float, rate: float = 8.0) -> void:
	d.y = 0.0
	if d.length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), clampf(delta * rate, 0.0, 1.0))


func _run(d: Vector3, speed: float, delta: float) -> void:
	d.y = 0.0
	d = d.normalized()
	var p := global_position + d * speed * delta
	p.y = Terrain.height_at(p.x, p.z)
	global_position = p
	_walked += speed * delta
	_face_dir(d, delta)


func _enter(s: String) -> void:
	state = s
	_state_t = 0.0


func _end(how: String) -> void:
	if _ended:
		return
	_ended = true
	state = "gone"
	if mode == "behind_tree" or mode == "at_stream":
		_leave_tracks()
	done.emit(how, ever_seen)
	queue_free()


## Abdrücke im Schnee, die von der Stelle wegführen – das Einzige, was bleibt.
func _leave_tracks() -> void:
	var st := SnowTracks.current
	if st == null or _player == null:
		return
	var ring: Variant = st.ring_for("mauler" if what == "mauler" else "creature")
	if ring == null:
		return
	var away := global_position - _player.global_position
	away.y = 0.0
	away = away.normalized().rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5))
	var yaw := atan2(-away.x, -away.z)
	for i in 7:
		var p := global_position + away * (0.3 + float(i) * 0.75) + Vector3(-away.z, 0, away.x) * (0.16 if i % 2 == 0 else -0.16)
		if SnowTracks.can_print(Vector3(p.x, Terrain.height_at(p.x, p.z), p.z)):
			st.add_print(ring, p, yaw, 1.0, i % 2 == 0)


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or _ended:
		return
	_t += delta
	_state_t += delta
	if _seeker and _seeker._anim:
		_seeker._anim.advance(delta)   # sein Player läuft von Hand (Kopfbewegung im echten Sucher)
	if pounce and state == "act" and _t > 0.5:
		pounce = false
		_start_warn()
		return
	var pp := _player.global_position
	var to_p := pp - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	var seen := seen_now()
	if seen:
		seen_time += delta
		_stare += delta
		_unseen = 0.0
		ever_seen = seen_time > 0.35
	else:
		_unseen += delta
		_stare = maxf(_stare - delta * 2.0, 0.0)
	if _fear_amount > 0.0 and not _fear_done and seen_time >= _fear_delay:
		_fear_done = true
		EventBus.fear_spike.emit(_fear_amount)
	# Nacht, Hütte, Tod: einfach weg
	if TimeManager.is_night() or GameState.dead or dist > 170.0 or (_t > _timeout and not seen):
		_end("timeout")
		return
	if _mauler:
		# Zerfleischer (29.12.): sieht man hin, geht er vor den Augen im Wald auf; erst wenn er losrennt, ist er wieder da
		var hide := state == "act" and seen_time > 0.9 and not pounce
		var was := _mauler.camo
		_mauler.set_camo(move_toward(was, 0.94 if hide else 0.0, delta * (0.45 if hide else 2.4)), 0.0 if _pause > 0.0 else 0.6)
	match state:
		"act": _act(delta, pp, to_p, dist, seen)
		"warn": _warn(delta, to_p)
		"charge": _charge(delta, to_p, dist)
		"veer", "flee": _flee(delta, seen)


func _wants_fight() -> bool:
	return outcome == "bluff" or outcome == "attack"


func _act(delta: float, pp: Vector3, to_p: Vector3, dist: float, seen: bool) -> void:
	var k := _kind()
	var f := _fig()
	# Der Moment, in dem sich entscheidet, was es ist: erst wenn man es wirklich gesehen hat
	if _wants_fight() and seen_time >= _react_after and dist <= float(f.get("max_react_distance", 45.0)) and mode != "treetop" and mode != "at_house":
		_start_warn()
		return
	match mode:
		"crossing":
			var speed := float(k.get("speed", 4.4))
			if _pause > 0.0:
				# bleibt mitten auf dem Weg stehen und sieht herüber
				_pause -= delta
				_face_dir(to_p, delta, 5.0)
				if _pause <= 0.0:
					_clip("run", speed)
			else:
				_run(move_dir, speed, delta)
				if not _paused_once and seen and _walked > float(k.get("length", 42.0)) * 0.4:
					_paused_once = true
					if _rng.randf() < float(k.get("pause_chance", 0.4)):
						_pause = _rng.randf_range(0.8, 2.2)
						_clip("idle")
			if _walked > float(k.get("length", 42.0)) and (not seen or _walked > float(k.get("length", 42.0)) * 1.7):
				_end(outcome)
		"pacing":
			# geht im gleichen Tempo nebenher; bleibt man stehen, bleibt es stehen
			var pv := _player.velocity
			pv.y = 0.0
			_vel = _vel.lerp(pv, clampf(delta * 3.0, 0.0, 1.0))
			var sp := _vel.length()
			if sp > 0.3:
				_run(_vel, sp, delta)
				_clip("run" if sp > 3.4 else "walk", sp)
			else:
				_clip("idle")
				if not seen:
					_face_dir(to_p, delta, 2.0)
			if dist < float(k.get("near", 13.0)) or _t > _life:
				_leave(seen, to_p)
		"behind_tree", "at_stream", "back_turned":
			if mode != "behind_tree" and seen_time > _react_after * 0.6:
				_face_dir(to_p, delta, 1.2)   # dreht sich langsam um
			if dist < float(k.get("near", 9.0)) or _stare > _stare_max or (ever_seen and _unseen > 0.3):
				_leave(seen, to_p)
		"treetop":
			if not seen:
				_face_dir(to_p, delta, 3.0)
			if (ever_seen and _unseen > 0.4) or dist < 4.0:
				_end(outcome)
		"at_house":
			if not seen:
				_face_dir(to_p, delta, 3.0)
			var hd := Vector2(pp.x, pp.z).length()
			if (ever_seen and _unseen > 0.4) or (hd < float(conf.get("at_house", {}).get("vanish_m", 26.0)) and not seen):
				_end(outcome)
			elif hd < float(conf.get("at_house", {}).get("vanish_m", 26.0)) * 0.6:
				_end(outcome)   # zu nah: lieber weg als aus der Nähe als Puppe erkannt


## Harmloser Abgang: ungesehen einfach fort; unter Beobachtung läuft es in den Wald davon.
func _leave(seen: bool, to_p: Vector3) -> void:
	if not seen:
		_end(outcome)
		return
	_veer = (-to_p).normalized().rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6))
	_clip("run", float(_fig().get("charge_speed", 5.3)))
	_enter("flee")


func _start_warn() -> void:
	EventBus.fear_spike.emit(0.9)
	if outcome == "attack" and what != "creature":
		# ab hier übernimmt ein echter Zerfleischer an derselben Stelle (er richtet sich selbst auf und schreit)
		rotation.y = atan2(-(_player.global_position.x - global_position.x), -(_player.global_position.z - global_position.z))
		_ended = true
		state = "gone"
		attack_now.emit(global_transform)
		done.emit("attack", ever_seen)
		queue_free()
		return
	add_to_group("apparition")   # macht ab jetzt Angst wie ein echtes Wesen – sonst verriete der Indikator den Scheinangriff
	if what == "creature":
		add_to_group("day_striker")   # man kann sie treffen (PlayerHands._melee_hit)
		CreatureSounds.play(get_parent(), "shriek", global_position + Vector3(0, 1.6, 0), 0.0, 1.0)
	_clip("warn")
	if _mauler:
		_mauler._voice("mauler_roar", "shriek", 1.6, 2.0, 0.78, 70.0)
	_enter("warn")


func _warn(delta: float, to_p: Vector3) -> void:
	_face_dir(to_p, delta, 6.0)
	if _state_t >= float(_fig().get("warn_seconds", 1.4)):
		_clip("run", float(_fig().get("charge_speed", 5.3)))
		_enter("charge")


func _charge(delta: float, to_p: Vector3, dist: float) -> void:
	var speed := float(_fig().get("charge_speed", 5.3))
	_run(to_p, speed, delta)
	# echter Angriff der Kreatur: sie dreht nicht ab, sie schlägt einmal zu (Scheinangriff sieht bis 6 m davor genauso aus)
	if outcome == "attack" and not _player.is_hidden() and _player.in_tent == null and not Collector.under_roof(_player):
		var st: Dictionary = _fig().get("strike", {})
		if dist <= float(st.get("range", 1.7)):
			_hit_done = true
			CreatureSounds.play(get_parent(), "shriek", global_position + Vector3(0, 1.6, 0), 2.0, 1.1)
			_player.take_damage(float(st.get("damage", 17.0)), global_position, "creature", float(st.get("floor", 15.0)))
			EventBus.screen_shake.emit(0.5)
		elif _state_t < 14.0:
			return
	if dist <= float(_fig().get("veer_distance", 6.0)) or _state_t > 14.0:
		# dreht ab und rennt an einem vorbei in den Wald
		_veer = to_p.normalized().rotated(Vector3.UP, (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(0.9, 1.3))
		_enter("veer")


## Getroffen (Faust, Axt): sie schreit und rennt davon.
func on_melee_hit(_kind: String) -> void:
	if state in ["flee", "veer", "gone"]:
		return
	remove_from_group("day_striker")
	CreatureSounds.play(get_parent(), "shriek", global_position + Vector3(0, 1.6, 0), 0.0, 0.9)
	var to := _player.global_position - global_position
	to.y = 0.0
	_leave(true, to)


func _exit_tree() -> void:
	if _seeker and is_instance_valid(_seeker):
		_seeker.free()
		_seeker = null


func _flee(delta: float, seen: bool) -> void:
	_run(_veer, float(_fig().get("charge_speed", 5.3)) * 1.1, delta)
	if (_state_t > 1.2 and not seen) or _state_t > 9.0:
		_end(outcome)
