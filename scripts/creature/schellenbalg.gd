class_name Schellenbalg
extends Node3D
## Der Schellenbalg (Christian 13./14.12.2026): ein Wechselbalg, der sich in der Gestalt einer Percht wohlfühlt.
## Er hat die Finsterauer Rauhpercht'n beim Probelauf überfallen und ist seitdem „der Sechste“ (Xaver „Xare“ Kandlbinder fehlt).
## Kommt nur bei Schnee (PerchtDirector). Kündigt sich mit Schellen und einer tiefen Glocke an.
## Regeln:
##  - Angesehen (nur wenn er wirklich zu sehen ist: Tag, seine Fackel brennt, Uhr-LED trifft ihn) steht er still.
##  - Ungesehen kommt er schnell näher. Geht man auf ihn zu, während man ihn ansieht, weicht er rückwärts zurück.
##  - Erwischt er dich: Schlag mit der Alienhand unter dem Fell hervor – der erste fast tödlich, der zweite tötet.
##  - Er kommt nicht ins Haus/den Schuppen und findet niemanden im Versteck; ist man drinnen, verschwindet er nach einer Weile.
##  - Draußen loswerden: fließendes Wasser (er bleibt am Ufer), Feuer und geweihte Orte (er bleibt am Rand),
##    Kamerablitz (wahre Gestalt, Schrei, weg – Rest des Tages, mit 30 % kommt er doch wieder).
##  - Am Zelt umrundet er es nur, solange man drinnen ist. Nachts an der Hütte: geht ums Haus, bleibt am Fenster stehen,
##    klopft manchmal an die Haustür (Türspion), kommt nicht hinein. Wer hinausgeht, den jagt er.
## Werte: data/creatures/schellenbalg.tres (SchellenbalgConfig), wann: ThreatConfig percht_*, Texte: schellenbalg.json.

const MODEL := "res://assets/models/schellenbalg/schellenbalg.glb"
const DATA := "res://data/creatures/schellenbalg.json"
const FILE_HEIGHT := 1.0

enum State { STAND, RUSH, BACK, STRIKE, RECOIL, BLOCKED, LEAVE, CIRCLE, STOP, DISTANT, SEARCH }

## hunt (jagt draußen) | house (ums Haus) | tent (ums Zelt) | distant (erste Sichtung von Weitem)
var mode: String = "hunt"
var torch_on: bool = false
var state: int = State.RUSH
var cfg: SchellenbalgConfig
var director: Node   ## PerchtDirector (Schläge pro Tag, Blitz)

var _player: Player
var _rng := RandomNumberGenerator.new()
var _model: Node3D
var _anim: AnimationPlayer
var _skeleton: Skeleton3D
var _hand: Node3D
var _torch: Node3D
var _torch_light: OmniLight3D
var _flame_parts: Array[MeshInstance3D] = []
var _bells: AudioStreamPlayer3D
var _bell_t: float = 0.6       ## bis zur nächsten einzelnen Schelle beim Gehen
var _stop_gap: float = 0.0     ## Sperre für das Klingeln beim Stehenbleiben
var _steps: AudioStreamPlayer3D
var _t := 0.0
var _alive := 0.0
var _state_t := 0.0
var _moving := false
var _was_moving := false
var _seen := false
var _seen_total := 0.0
var _prev_d := -1.0
var _closing := 0.0
var _blocked_t := 0.0
var _blocked_kind := ""
var _stop_point := Vector3.ZERO
var _hit_done := false
var _strike_sure := true   ## trifft dieser Schlag (Gehen = immer, Rennen = Zufall)?
var _tent_seen_t := 0.0
var _recoil_to := Vector3.ZERO
var _house_t := 0.0
var _hide_t := 0.0
var _circle_center := Vector3.ZERO
var _circle_r := 11.0
var _angle := 0.0
var _goal_angle := 0.0
var _stop_kind := ""          ## window | door
var _stop_node: Node3D
var _stop_until := 0.0
var _leave_t := 0.0
var _thought_keys := {}
var _deep_t := 8.0
var _revealing := false


static func data() -> Dictionary:
	return DataDB.load_json(DATA)


static func text(key: String) -> String:
	return String(data().get("texts", {}).get(key, ""))


## Einen Schellenbalg aufstellen. settings: mode, torch_on, director
static func spawn(scene: Node, pos: Vector3, settings: Dictionary = {}) -> Schellenbalg:
	var s := Schellenbalg.new()
	for k: String in settings:
		s.set(k, settings[k])
	s.name = "Schellenbalg_%d" % (Time.get_ticks_usec() % 1000000)
	scene.add_child(s)
	s.global_position = Vector3(pos.x, Terrain.height_at(pos.x, pos.z), pos.z)
	return s


func _ready() -> void:
	add_to_group("schellenbalg")
	cfg = SchellenbalgConfig.get_default()
	_rng.randomize()
	_player = get_tree().get_first_node_in_group("player") as Player
	_build_model()
	_bells = SoundBank.attach_loop(self, "perchta_bells", cfg.bells_db, cfg.bells_max_distance, 1.0)
	_steps = SoundBank.attach_loop(self, "perchta_steps", cfg.steps_db, 30.0, 0.1)
	_set_torch(torch_on)
	match mode:
		"distant":
			state = State.DISTANT
			_face(_player.global_position if _player else global_position + Vector3.FORWARD)
			# fern im Wald: mal das Geläut, mal nur ein einzelner Schellenschlag (Soundpack 20.12.)
			if randf() < 0.5 or not SoundBank.play_rec(get_parent(), "perchta_bell_single", global_position + Vector3(0, 1.5, 0), cfg.far_bells_db + 2.0, 160.0):
				SoundBank.play_rec(get_parent(), "perchta_bells_far", global_position + Vector3(0, 1.5, 0), cfg.far_bells_db, 160.0)
		"house":
			_start_house()
		"tent":
			_start_tent()
		"preview":
			pass
		_:
			state = State.RUSH
			_announce()


## Schellen von fern + tiefe Glocke: er kommt
func _announce() -> void:
	SoundBank.play_rec(get_parent(), "perchta_bells_far", global_position + Vector3(0, 1.5, 0), cfg.far_bells_db, 160.0)
	SoundBank.play_rec(get_parent(), "perchta_bell_deep", global_position + Vector3(0, 1.5, 0), 0.0, 160.0)
	_thought("bells")
	EventBus.fear_spike.emit(0.4)


# --- Modell, Fackel ------------------------------------------------------------------------------

func _build_model() -> void:
	var scn: PackedScene = load(MODEL) as PackedScene if ResourceLoader.exists(MODEL) else null
	if scn == null:
		# Rückfall ohne Datei: grobe Gestalt aus Kisten (nur, damit nichts abstürzt)
		_model = Node3D.new()
		add_child(_model)
		BuildKit.box(_model, Vector3(0.7, cfg.model_height, 0.5), Vector3(0, cfg.model_height * 0.5, 0), BuildKit.color_mat(Color(0.2, 0.15, 0.1)), false)
		_hand = Node3D.new()
		_hand.position = Vector3(0.45, 1.3, 0.2)
		_model.add_child(_hand)
		return
	_model = scn.instantiate() as Node3D
	_model.name = "Model"
	_model.scale = Vector3.ONE * (cfg.model_height / FILE_HEIGHT)
	add_child(_model)
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var sks := _model.find_children("*", "Skeleton3D", true, false)
	if sks.size() > 0:
		_skeleton = sks[0] as Skeleton3D
		var att := BoneAttachment3D.new()
		att.name = "TorchHand"
		att.bone_name = "mixamorigLeftHand"   # „Idle Torch“ hebt die linke Hand
		_skeleton.add_child(att)
		_hand = att
		_build_extra_arm()
	var aps := _model.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		_anim = aps[0] as AnimationPlayer
		for c in [cfg.clip_idle, cfg.clip_idle_torch, cfg.clip_rush, cfg.clip_walk, cfg.clip_back]:
			if _anim.has_animation(c):
				_anim.get_animation(c).loop_mode = Animation.LOOP_LINEAR
		_play(cfg.clip_idle_torch if torch_on else cfg.clip_idle, 1.0)


## Christian 15.12.: der Fehler, an dem man sieht, dass kein Mensch unter der Haube steckt – ein dritter Arm.
## Er kommt rechts unter dem Fell hervor, unterhalb des echten Arms: zu dünn, zu lang (bis unters Knie), mit einem
## Gelenk zu viel, bleiche Haut, lange Finger. Er hängt nicht still: zuckt, die Finger tasten (`_twitch_extra_arm`).
var _extra_arm: Array[Node3D] = []   # Schulter, Ellbogen, zweites Gelenk, Hand
var _extra_fingers: Array[Node3D] = []


func _build_extra_arm() -> void:
	if _skeleton == null or _skeleton.find_bone("mixamorigSpine1") < 0:
		return
	var att := BoneAttachment3D.new()
	att.name = "ExtraArmMount"
	att.bone_name = "mixamorigSpine1"
	_skeleton.add_child(att)
	# im Knochenraum stehen wir im Dateimaßstab – darunter wieder in Metern arbeiten
	var holder := Node3D.new()
	holder.name = "ExtraArm"
	holder.scale = Vector3.ONE / maxf(_model.scale.x, 0.001)
	att.add_child(holder)
	var skin := FleshKit.skin(Color(0.72, 0.66, 0.6), 0.55, 0.2)
	var nail := BuildKit.color_mat(Color(0.18, 0.15, 0.13), 0.4)
	var shoulder := Node3D.new()
	shoulder.position = Vector3(-cfg.extra_arm_side, cfg.extra_arm_drop, cfg.extra_arm_forward)
	shoulder.rotation_degrees = Vector3(8, 0, -22)
	holder.add_child(shoulder)
	var lens: Array[float] = [0.36, 0.32, 0.27]
	var radii := [[0.05, 0.036], [0.036, 0.028], [0.028, 0.022]]
	var parent: Node3D = shoulder
	_extra_arm = [shoulder]
	for i in lens.size():
		var seg := Node3D.new()
		parent.add_child(seg)
		FleshKit.limb(seg, [Vector3.ZERO, Vector3(0.008, -lens[i] * 0.5, 0.01), Vector3(0, -lens[i], 0)], [radii[i][0], (float(radii[i][0]) + float(radii[i][1])) * 0.45, radii[i][1]], skin, 8, 3)
		BuildKit.sphere(seg, float(radii[i][1]) * 1.25, Vector3(0, -lens[i], 0), skin, Vector3.ONE, 8)   # knotiges Gelenk
		var nxt := Node3D.new()
		nxt.position = Vector3(0, -lens[i], 0)
		nxt.rotation_degrees = [Vector3(14, 0, 18), Vector3(-26, 0, 8), Vector3(10, 0, 0)][i]   # nach dem Abspreizen wieder nach unten; das zweite Gelenk knickt falsch herum
		seg.add_child(nxt)
		parent = nxt
		_extra_arm.append(nxt)
	# Hand: schmal, fünf zu lange Finger, leicht gekrümmt
	BuildKit.sphere(parent, 0.035, Vector3(0, -0.04, 0), skin, Vector3(1.0, 1.6, 0.55), 8)
	for f in 5:
		var fx := -0.03 + f * 0.015
		var fn := Node3D.new()
		fn.position = Vector3(fx, -0.09, 0.0)
		fn.rotation_degrees = Vector3(12, 0, (f - 2) * 5.0)
		parent.add_child(fn)
		var fl := 0.15 if f > 0 else 0.1
		FleshKit.limb(fn, [Vector3.ZERO, Vector3(0, -fl * 0.5, 0.012), Vector3(0, -fl, 0.03)], [0.007, 0.006, 0.0035], skin, 6, 2)
		BuildKit.sphere(fn, 0.004, Vector3(0, -fl, 0.031), nail, Vector3(1, 1.6, 0.6), 5)
		_extra_fingers.append(fn)


func _twitch_extra_arm(delta: float) -> void:
	if _extra_arm.is_empty():
		return
	var t := _t
	# langsames Pendeln, dazwischen kurze Zuckungen
	var jerk := 0.0
	if fmod(t * 0.7, 3.1) < 0.12:
		jerk = sin(t * 60.0) * 9.0
	_extra_arm[0].rotation_degrees.x = 8.0 + sin(t * 0.9) * 6.0 + jerk
	_extra_arm[0].rotation_degrees.z = -22.0 + sin(t * 0.63 + 1.0) * 5.0
	_extra_arm[2].rotation_degrees.x = -26.0 + sin(t * 1.3) * 10.0 - jerk * 0.6
	for i in _extra_fingers.size():
		var f := _extra_fingers[i]
		f.rotation_degrees.x = lerpf(f.rotation_degrees.x, 12.0 + (sin(t * 3.1 + i * 1.3) * 0.5 + 0.5) * 38.0, minf(delta * 6.0, 1.0))


func _play(clip: String, speed: float = 1.0, blend: float = 0.2) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	if _anim.current_animation != clip:
		_anim.play(clip, blend)
	_anim.speed_scale = speed


## Fackel in der rechten Hand: Stiel, Stoffwickel, Flamme, Licht ohne Schatten (Grafiktreiber, siehe Absturz 27.11./10.12.)
func _set_torch(on: bool) -> void:
	torch_on = on
	if on and _torch == null and _hand != null:
		_torch = Node3D.new()
		_torch.name = "Torch"
		_torch.top_level = true
		add_child(_torch)
		var stick := HandItems.build(_torch, "torch")
		stick.scale = Vector3.ONE * 1.7
		var tip := Node3D.new()
		tip.position = Vector3(0, 0.72, 0)
		_torch.add_child(tip)
		var specs := [[Color(1.0, 0.4, 0.08, 0.6), 0.09, 2.2], [Color(1.0, 0.62, 0.2, 0.7), 0.06, 2.4], [Color(1.0, 0.9, 0.55, 0.9), 0.03, 2.0]]
		for sp: Array in specs:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.albedo_color = sp[0]
			var mi := BuildKit.sphere(tip, float(sp[1]), Vector3(0, float(sp[1]) * 0.8, 0), m, Vector3(1, float(sp[2]), 1), 10)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_flame_parts.append(mi)
		_torch_light = OmniLight3D.new()
		_torch_light.light_color = Color(1.0, 0.58, 0.26)
		_torch_light.omni_range = 13.0
		_torch_light.light_energy = 2.2
		_torch_light.shadow_enabled = false
		_torch_light.light_volumetric_fog_energy = 0.0
		_torch_light.position = Vector3(0, 0.15, 0)
		tip.add_child(_torch_light)
		var crackle := FireCrackle.new()
		tip.add_child(crackle)
	if _torch:
		_torch.visible = on


func _update_torch(delta: float) -> void:
	if _torch == null or not torch_on or _hand == null:
		return
	# Stiel steckt in der Hand, steht aber immer etwa senkrecht (die Flamme lodert nach oben)
	_torch.global_position = _hand.global_position + Vector3(0, -0.05, 0)
	_torch.global_basis = Basis(Vector3.UP, rotation.y) * Basis(Vector3.RIGHT, deg_to_rad(-8.0))
	var f := 0.85 + 0.1 * sin(_t * 17.0) + 0.07 * sin(_t * 29.0 + 1.1)
	_torch_light.light_energy = 2.2 * f
	for i in _flame_parts.size():
		var k := 0.85 + 0.22 * sin(_t * (9.0 + i * 2.7) + i)
		_flame_parts[i].scale = Vector3(1.0 / sqrt(k), k * 2.2, 1.0 / sqrt(k))
	if delta < 0.0:
		pass


# --- Wahrnehmung -------------------------------------------------------------------------------

func _center() -> Vector3:
	return global_position + Vector3(0, cfg.model_height * 0.6, 0)


func dist() -> float:
	if _player == null:
		return INF
	var d := global_position - _player.global_position
	d.y = 0.0
	return d.length()


func _dark() -> bool:
	return TimeManager.is_night()


## Trifft ihn die Uhr-LED gerade?
func _led_on_me() -> bool:
	if not _player.light_shining():
		return false
	var cam := _player.camera.global_transform
	var to := _center() - cam.origin
	if to.length() > cfg.led_range:
		return false
	if (-cam.basis.z).dot(to.normalized()) < cos(deg_to_rad(cfg.led_cone)):
		return false
	return Stealth.line_clear(get_world_3d(), cam.origin, _center(), [_player.get_rid()])


## Sieht der Spieler ihn gerade wirklich? (Christian 13.12.: nur bei Tag, mit brennender Fackel oder im LED-Licht)
func is_seen() -> bool:
	if _player == null or _revealing:
		return false
	var cam := _player.camera.global_transform
	var to := _center() - cam.origin
	var d := to.length()
	var lit_range := 0.0
	if not _dark():
		lit_range = cfg.look_range_day
	if torch_on:
		lit_range = maxf(lit_range, cfg.look_range_torch)
	if d > lit_range:
		return _led_on_me()
	if (-cam.basis.z).dot(to / maxf(d, 0.01)) < cos(deg_to_rad(cfg.look_cone)):
		return false
	for h: float in [0.92, 0.55, 0.2]:
		if Stealth.line_clear(get_world_3d(), cam.origin, global_position + Vector3(0, cfg.model_height * h, 0), [_player.get_rid()]):
			return true
	return false


func _player_inside() -> bool:
	var p := _player.global_position
	return Cabin.is_inside(p) or Shed.is_inside(p)


func _player_tent() -> Node3D:
	for t in get_tree().get_nodes_in_group("tent_camp"):
		if t.has_method("occupied") and t.call("occupied") and (t as Node3D).global_position.distance_to(_player.global_position) < 6.0:
			return t as Node3D
	return null


# --- Ablauf ------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	_alive += delta
	_state_t += delta
	_update_torch(delta)
	_twitch_extra_arm(delta)
	if _player == null or not is_instance_valid(_player):
		queue_free()
		return
	if _revealing:
		return
	if GameState.dead and state != State.LEAVE:
		_vanish()
		return
	_seen = is_seen()
	if _seen:
		_seen_total += delta
		Bestiary.note("percht_seen")
	var d := dist()
	if _prev_d >= 0.0 and delta > 0.0:
		_closing = lerpf(_closing, (_prev_d - d) / delta, clampf(delta * 4.0, 0.0, 1.0))
	_prev_d = d
	_moving = false
	match state:
		State.DISTANT: _do_distant(delta)
		State.STRIKE: _do_strike(delta)
		State.RECOIL: _do_recoil(delta)
		State.LEAVE: _do_leave(delta)
		_:
			match mode:
				"house": _do_house(delta)
				"tent": _do_tent(delta)
				_: _do_hunt(delta, d)
	_update_sounds(delta)
	_was_moving = _moving


## Draußen hinter dem Spieler her.
func _do_hunt(delta: float, d: float) -> void:
	if _player_inside():
		_thought("house_safe")
		_start_house()
		return
	var tent := _player_tent()
	if tent:
		_start_tent()
		return
	if _alive > cfg.hunt_max_seconds:
		leave()
		return
	if _player.is_hidden():
		# im Versteck findet er niemanden: er steht da, wartet, geht
		_hide_t += delta
		state = State.SEARCH
		_hold()
		if _hide_t > cfg.hide_leave_seconds:
			leave()
		return
	_hide_t = 0.0
	var barrier := _barrier()
	if _seen:
		# angesehen: steht still – kommt man auf ihn zu, weicht er rückwärts zurück
		# Christian 14.12.: Er hält immer Abstand – weicht mindestens so schnell zurück, wie man auf ihn zugeht.
		var away := global_position - _player.global_position
		away.y = 0.0
		var toward := maxf(maxf(_player.velocity.dot(away.normalized()), _closing), 0.0)   # wie schnell der Spieler auf ihn zugeht
		if d < cfg.keep_distance and (toward > cfg.approach_speed or d < cfg.keep_distance * 0.7):
			state = State.BACK
			var spd := maxf(cfg.back_speed, toward * cfg.back_margin + (cfg.keep_distance - d) * 0.4)
			var before := global_position
			_move_dir(away.normalized(), spd, delta, false)
			_face(_player.global_position)
			_play(cfg.clip_back, spd / cfg.clip_back_speed)
			# kommt er nicht weg (Wasser, Hütte) und man ist schon nah: Blitz, weg – erreichen kann man ihn nie
			if global_position.distance_to(before) < spd * delta * 0.3 and d < cfg.cornered_vanish:
				flash_away()
		else:
			state = State.STAND
			_hold()
		return
	if not barrier.is_empty():
		# Wasser, Feuer oder geweihter Ort dazwischen: bis an die Grenze, dort stehen bleiben
		state = State.BLOCKED
		if _blocked_kind != String(barrier["kind"]):
			_blocked_kind = String(barrier["kind"])
			_thought("blocked_" + _blocked_kind)
		_blocked_t += delta
		var to: Vector3 = barrier["point"]
		if _flat_dist(to) > 1.0:
			_move_to(to, cfg.rush_speed * 0.6, delta)
			_play(cfg.clip_walk, cfg.rush_speed * 0.6 / cfg.clip_walk_speed)
		else:
			_face(_player.global_position)
			_play(cfg.clip_idle_torch if torch_on else cfg.clip_idle, 1.0)
		if _blocked_t > cfg.blocked_leave_seconds:
			leave()
		return
	_blocked_kind = ""
	_blocked_t = maxf(_blocked_t - delta * 0.5, 0.0)
	state = State.RUSH
	if d <= cfg.strike_range:
		_start_strike()
		return
	_move_to(_player.global_position, cfg.rush_speed, delta)
	_play(cfg.clip_rush, cfg.rush_speed / cfg.clip_rush_speed)


## Angesehen: keine Regung – die Bewegung friert mitten im Schritt ein.
func _hold() -> void:
	if _anim:
		_anim.speed_scale = 0.0


func _start_strike() -> void:
	state = State.STRIKE
	_state_t = 0.0
	_hit_done = false
	_strike_sure = not player_running() or randf() < cfg.run_hit_chance
	_face(_player.global_position)
	_play(cfg.clip_strike, 1.6, 0.08)
	SoundBank.play_rec(get_parent(), "perchta_hand", _center(), 2.0, 30.0)


## Rennt der Spieler gerade (schneller als normales Gehen)?
func player_running() -> bool:
	var v: Vector3 = _player.velocity
	v.y = 0.0
	return v.length() > _player.walk_speed + 0.5


func _do_strike(delta: float) -> void:
	_face(_player.global_position)
	if not _hit_done and dist() > cfg.strike_range * 0.7:
		_moving = true
		_move_to(_player.global_position, cfg.strike_lunge_speed, delta)   # holt aus und setzt nach
	if not _hit_done and _state_t >= cfg.strike_delay:
		_hit_done = true
		if _strike_sure and dist() <= cfg.strike_range + cfg.strike_follow and not _player.is_hidden() and not _player_inside():
			_hit_player()
	if _state_t >= cfg.strike_delay + 0.5:
		var away := global_position - _player.global_position
		away.y = 0.0
		_recoil_to = global_position + away.normalized() * cfg.recoil_distance
		state = State.RECOIL
		_state_t = 0.0


func _hit_player() -> void:
	SoundBank.play_rec(get_parent(), "perchta_hit", _player.global_position + Vector3(0, 1.4, 0), 4.0, 30.0)
	EventBus.screen_shake.emit(0.6)
	var first := director == null or int(director.call("hits_today")) == 0
	if director:
		director.call("note_hit")
	if first:
		_player.take_damage(cfg.hit_damage, global_position, "schellenbalg")
		if not GameState.dead:
			_thought("hit1", true)
	else:
		_player.take_damage(cfg.kill_damage, global_position, "schellenbalg")
	Bestiary.note("percht_hit")


func _do_recoil(delta: float) -> void:
	_moving = true
	_move_to(_recoil_to, cfg.back_speed * 1.2, delta, false)
	_face(_player.global_position)
	_play(cfg.clip_back, cfg.back_speed * 1.2 / cfg.clip_back_speed)
	if _flat_dist(_recoil_to) < 0.8 or _state_t > 3.0:
		state = State.STAND
		_state_t = 0.0


## Wasser/Feuer/geweihter Ort zwischen ihm und dem Spieler? {} = freie Bahn, sonst {kind, point}
func _barrier() -> Dictionary:
	var pp := _player.global_position
	# fließendes Wasser: der Bach zwischen uns (oder man steht auf dem Steg)
	if _crosses_stream(global_position, pp):
		return {"kind": "water", "point": global_position}
	for f in get_tree().get_nodes_in_group("campfire"):
		if f is TorchFlame or not (f is Node3D):
			continue   # die eigene Fackel in der Hand zählt nicht
		if f.has_method("burning") and not f.call("burning"):
			continue
		var fp := (f as Node3D).global_position
		if _flat(pp - fp).length() < cfg.fire_radius:
			return {"kind": "fire", "point": _edge_point(fp, cfg.fire_radius + 1.5)}
	for h in get_tree().get_nodes_in_group("holy_place"):
		var hp := (h as Node3D).global_position
		var r := float(h.get_meta("holy_radius", cfg.holy_radius))
		if _flat(pp - hp).length() < r:
			return {"kind": "holy", "point": _edge_point(hp, r + 1.5)}
	return {}


func _edge_point(center: Vector3, r: float) -> Vector3:
	var dir := _flat(global_position - center)
	if dir.length() < 0.1:
		dir = Vector3.FORWARD
	var p := center + dir.normalized() * r
	return Vector3(p.x, Terrain.height_at(p.x, p.z), p.z)


static func crosses_stream(a: Vector3, b: Vector3, step: float = 1.0) -> bool:
	var n := maxi(int(_flat(b - a).length() / step), 1)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if Terrain.stream_distance(p.x, p.z) < Terrain.WATER_HALF_WIDTH + 0.2:
			return true
	return false


func _crosses_stream(a: Vector3, b: Vector3) -> bool:
	return crosses_stream(a, b, cfg.water_check_step)


# --- Haus und Zelt -----------------------------------------------------------------------------

func _start_house() -> void:
	mode = "house"
	state = State.CIRCLE
	_house_t = 0.0
	_circle_center = Vector3(0, 0, -1.5)
	_circle_r = cfg.house_radius
	var rel := global_position - _circle_center
	_angle = atan2(rel.z, rel.x)
	_pick_house_stop()


func _pick_house_stop() -> void:
	var stops: Array = []
	for n in get_tree().get_nodes_in_group("entry_point"):
		if n is CabinWindow:
			stops.append(["window", n])
		elif n is Door and String((n as Node).name) == "FrontDoor":
			stops.append(["door", n])
	if stops.is_empty():
		_stop_node = null
		_goal_angle = _angle + PI
		return
	var pick: Array = stops[_rng.randi() % stops.size()]
	if _rng.randf() < cfg.knock_chance:
		for s: Array in stops:
			if s[0] == "door":
				pick = s
	_stop_kind = String(pick[0])
	_stop_node = pick[1] as Node3D
	var sp := _stop_point_of(_stop_node)
	var rel := sp - _circle_center
	_goal_angle = atan2(rel.z, rel.x)


func _stop_point_of(n: Node3D) -> Vector3:
	var p: Vector3 = n.call("outside_point") if n.has_method("outside_point") else n.global_position
	if n is CabinWindow:
		p = (n as CabinWindow).to_global(Vector3(0, 0, 1.1))
	return Vector3(p.x, Terrain.height_at(p.x, p.z), p.z)


func _do_house(delta: float) -> void:
	_house_t += delta
	if not TimeManager.is_night() or _house_t > cfg.house_stay_seconds:
		leave()
		return
	if not _player_inside() and not _player.is_hidden() and _player_tent() == null and not Cabin.blocks_ground(_player.global_position, 0.0):
		# draußen: jetzt jagt er
		_thought("hunt_out", true)
		mode = "hunt"
		state = State.RUSH
		_alive = 0.0
		return
	if _seen:
		_hold()
		return
	match state:
		State.STOP:
			_face(_stop_node.global_position if is_instance_valid(_stop_node) else _circle_center)
			_play(cfg.clip_idle_torch if torch_on else cfg.clip_idle, 1.0)
			if _house_t >= _stop_until:
				state = State.CIRCLE
				_pick_house_stop()
		_:
			state = State.CIRCLE
			var diff := wrapf(_goal_angle - _angle, -PI, PI)
			if absf(diff) > 0.05:
				_angle += signf(diff) * minf(absf(diff), cfg.clip_walk_speed * 1.1 / _circle_r * delta)
				var p := _circle_center + Vector3(cos(_angle) * _circle_r, 0, sin(_angle) * _circle_r)
				_move_to(p, cfg.clip_walk_speed * 1.6, delta)
				_play(cfg.clip_walk, 1.1)
			elif is_instance_valid(_stop_node):
				var sp := _stop_point_of(_stop_node)
				if _flat_dist(sp) > 0.5:
					_move_to(sp, cfg.clip_walk_speed * 1.1, delta)
					_play(cfg.clip_walk, 1.1)
				else:
					state = State.STOP
					_stop_until = _house_t + (cfg.knock_stand_seconds if _stop_kind == "door" else _rng.randf_range(cfg.window_stop_seconds.x, cfg.window_stop_seconds.y))
					if _stop_kind == "door":
						_knock()
			else:
				_pick_house_stop()


func _knock() -> void:
	var at := (_stop_node.global_position if is_instance_valid(_stop_node) else global_position) + Vector3(0, 1.4, 0)
	if not SoundBank.play_rec(get_parent(), "perchta_knock", at, 2.0, 40.0):
		SoundBank.play_at(get_parent(), "knock", at, 0.0)
	_thought("knock")
	EventBus.fear_spike.emit(0.5)


func _start_tent() -> void:
	mode = "tent"
	state = State.CIRCLE
	_house_t = 0.0
	_tent_seen_t = 0.0
	var tent := _player_tent()
	_circle_center = tent.global_position if tent else _player.global_position
	_circle_r = cfg.tent_radius
	var rel := global_position - _circle_center
	_angle = atan2(rel.z, rel.x)
	_thought("tent")


func _do_tent(delta: float) -> void:
	_house_t += delta
	if _player_tent() == null:
		_thought("hunt_out", true)
		mode = "hunt"
		state = State.RUSH
		_alive = 0.0
		return
	if not TimeManager.is_night():
		flash_away()
		return
	if _house_t > cfg.tent_stay_seconds:
		leave()
		return
	if _seen:
		_hold()
		# Christian 14.12.: steht er angesehen vor dem Zelt, bleibt er nicht bis zum Morgen – Blitz, weg
		_tent_seen_t += delta
		if _tent_seen_t > cfg.tent_seen_vanish:
			flash_away()
		return
	var target := _circle_center + Vector3(cos(_angle) * _circle_r, 0, sin(_angle) * _circle_r)
	if _flat_dist(target) > 2.0:
		_move_to(target, cfg.clip_walk_speed * 1.6, delta)
	else:
		_angle += cfg.clip_walk_speed * 0.9 / _circle_r * delta
		_move_to(target, cfg.clip_walk_speed, delta)
	_play(cfg.clip_walk, 1.0)


# --- Erste Sichtung, Abgang ---------------------------------------------------------------------

func _do_distant(delta: float) -> void:
	_face(_player.global_position)
	_play(cfg.clip_idle_torch if torch_on else cfg.clip_idle, 1.0)
	if _seen:
		if _seen_total >= cfg.distant_seen_seconds and not Tasks.flags.has("percht_distant"):
			Tasks.flag("percht_distant")
			Bestiary.note("percht_distant")
			_thought("distant", true)
			EventBus.fear_spike.emit(0.5)
	elif Tasks.flags.has("percht_distant") and _seen_total > 0.0:
		_vanish()
		return
	if _alive > cfg.distant_max_seconds and not _seen:
		_vanish()


## Er geht: Schellen verklingen in der Ferne.
func leave() -> void:
	if state == State.LEAVE:
		return
	state = State.LEAVE
	_leave_t = 0.0
	SoundBank.play_rec(get_parent(), "perchta_bells_far", global_position + Vector3(0, 1.5, 0), cfg.far_bells_db - 4.0, 160.0)
	_thought("leave")


func _do_leave(delta: float) -> void:
	_leave_t += delta
	if _seen:
		_hold()
		if _leave_t > cfg.tent_seen_vanish:
			flash_away()   # angesehen geht er nicht – er verschwindet
		return
	var away := _flat(global_position - _player.global_position)
	_move_dir(away.normalized() if away.length() > 0.1 else Vector3.FORWARD, cfg.clip_walk_speed * 1.5, delta, true)
	_play(cfg.clip_walk, 1.3)
	if (not _seen and _leave_t > 5.0) or _leave_t > 30.0:
		queue_free()


## Weg, ohne Aufhebens (ungesehen oder Tod/Spielende).
func _vanish() -> void:
	queue_free()


func dawn() -> void:
	if mode in ["house", "tent"]:
		flash_away()


## Teleporterblitz wie bei den anderen Wesen, Schellen verklingen, weg.
func flash_away() -> void:
	if is_queued_for_deletion():
		return
	Apparition.flash(get_parent(), global_position + Vector3(0, cfg.model_height * 0.6, 0), false)
	SoundBank.play_rec(get_parent(), "perchta_bells_far", global_position + Vector3(0, 1.5, 0), cfg.far_bells_db - 6.0, 160.0)
	queue_free()


# --- Treffer und Kamerablitz ---------------------------------------------------------------------

## Kamerablitz: wahre Gestalt, Schrei, weg (PerchtDirector: Rest des Tages, mit 30 % kommt er doch wieder).
func on_camera_flash(_from: Vector3) -> void:
	if _revealing:
		return
	_revealing = true
	Bestiary.note("percht_flashed")
	if director:
		director.call("note_flash")
	_model.visible = false
	if _torch:
		_torch.visible = false
	var true_form := Node3D.new()
	true_form.name = "TrueForm"
	add_child(true_form)
	ChangelingModel.build_true(true_form, "stand")
	_face(_player.global_position)
	if not SoundBank.play_rec(get_parent(), "perchta_shriek", _center(), 4.0, 80.0):
		SoundBank.play_at(get_parent(), "changeling_shriek", _center(), 2.0)
	EventBus.fear_spike.emit(0.9)
	_thought("flash", true)
	get_tree().create_timer(cfg.reveal_seconds).timeout.connect(func() -> void:
		if is_instance_valid(self):
			Apparition.flash(get_parent(), _center(), false)
			queue_free())


## Faust/Axt (selten – man kommt kaum an ihn heran): Schrei, zurückweichen, Fellfetzen (einmal am Tag).
func on_melee_hit(_kind: String) -> void:
	if not SoundBank.play_rec(get_parent(), "perchta_shriek", _center(), 2.0, 80.0):
		SoundBank.play_at(get_parent(), "changeling_shriek", _center(), 0.0)
	Bestiary.note("percht_struck")
	if director:
		director.call("drop_fur", global_position)
	var away := _flat(global_position - _player.global_position)
	_recoil_to = global_position + away.normalized() * cfg.recoil_distance * 1.3
	state = State.RECOIL
	_state_t = 0.0


# --- Bewegung --------------------------------------------------------------------------------

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _flat_dist(p: Vector3) -> float:
	return _flat(p - global_position).length()


func _face(p: Vector3) -> void:
	var d := _flat(p - global_position)
	if d.length() > 0.05:
		rotation.y = atan2(d.x, d.z)


func _move_to(target: Vector3, speed: float, delta: float, face := true) -> void:
	var d := _flat(target - global_position)
	if d.length() < 0.05:
		return
	_move_dir(d.normalized(), minf(speed, d.length() / maxf(delta, 0.001)), delta, face)


## Ein Schritt in Richtung dir – nicht durch Hütte/Schuppen, nicht ins fließende Wasser.
func _move_dir(dir: Vector3, speed: float, delta: float, face := true) -> void:
	var step := dir * speed * delta
	var next := global_position + step
	if Cabin.blocks_ground(next, 0.6) or Shed.is_inside(next):
		# um das Gebäude herum: seitlich ausweichen
		var side := Vector3(-dir.z, 0, dir.x)
		if Cabin.blocks_ground(global_position + side * speed * delta, 0.6):
			side = -side
		next = global_position + side * speed * delta
		if Cabin.blocks_ground(next, 0.6):
			return
	if Terrain.stream_distance(next.x, next.z) < Terrain.WATER_HALF_WIDTH + 0.4:
		return   # fließendes Wasser überquert er nicht
	next.y = Terrain.height_at(next.x, next.z)
	global_position = next
	_moving = true
	if face:
		rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 8.0, 0.0, 1.0))


# --- Töne, Gedanken -------------------------------------------------------------------------

func _update_sounds(delta: float) -> void:
	var on := 1.0 if _moving else 0.0
	# Christian 20.12.: Ums Haus klang das Dauergeläut „wie ein Maschinengewehr“ und überlappte mit den Schluss-Klingeln.
	# Jetzt sparsam: das Dauergeläut ist (fast) aus, stattdessen fällt beim Gehen nur alle paar Schritte EINE Schelle;
	# das Klingeln beim Stehenbleiben kommt höchstens alle `bells_stop_gap` Sekunden.
	SoundBank.loop_level(_bells, on * cfg.bells_loop_level, delta, 6.0)
	SoundBank.loop_level(_steps, on if WorldState.snow > 0.05 else 0.0, delta, 6.0)
	_stop_gap -= delta
	if _moving:
		_bell_t -= delta
		if _bell_t <= 0.0:
			_bell_t = _rng.randf_range(cfg.bells_step_seconds.x, cfg.bells_step_seconds.y)
			SoundBank.play_rec(get_parent(), "perchta_bell_single", _center(), cfg.bells_db - 6.0, cfg.bells_max_distance)
	# bleibt er plötzlich stehen, verstummen die Schellen mit einem letzten Klingeln
	if _was_moving and not _moving and state != State.LEAVE and _stop_gap <= 0.0:
		_stop_gap = cfg.bells_stop_gap
		_bell_t = cfg.bells_step_seconds.x
		SoundBank.play_rec(get_parent(), "perchta_bells_stop", _center(), cfg.bells_db - 4.0, 60.0)
	_deep_t -= delta
	if _deep_t <= 0.0:
		_deep_t = _rng.randf_range(14.0, 30.0)
		if not _moving and state != State.LEAVE:
			SoundBank.play_rec(get_parent(), "perchta_bell_deep", _center(), -6.0, 120.0)


func _thought(key: String, force := false) -> void:
	if _thought_keys.has(key):
		return
	_thought_keys[key] = true
	var flag := "percht_thought_" + key
	if not force and Tasks.flags.has(flag):
		return
	var t := text(key)
	if t == "":
		return
	Tasks.flag(flag)
	EventBus.notify(t, 5.0)
