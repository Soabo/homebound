class_name Seeker
extends Node3D
## Der Sucher (seit 09.12. echtes Modell assets/models/seeker/seeker.glb): hoch, dürr, vornübergebeugt, statt eines Gesichts ein schmaler Schlitz voller kleiner,
## fahl leuchtender Augen. Er sucht nach Lebenszeichen – Licht, Geräusche, das Signal von W-17.
## Ablauf: erscheinen (Waldrand) → lange beobachten → Umgebung absuchen → bei einem Reiz hingehen →
## wer gefunden wird, wird verletzt (Zelt reißt auf), dann erlöschen seine Augen eins nach dem anderen, und er ist fort (29.12.).
## Seit 29.12. sucht er vor allem LICHT: Wer die Lampe ausmacht und stillhält, wird nicht gesehen, selbst wenn er direkt davorsteht.
## Er tötet nicht. Werte: data/creatures/seeker.tres. Wann er kommt: ThreatConfig seeker_*.

enum State { ARRIVE, WATCH, SEARCH, INVESTIGATE, STRIKE, LEAVE, HOUSE, FADE }

var _scan_snd: float = 4.0
var _last_rustle_pos := Vector3.ZERO
var cfg: SeekerConfig
var target: Vector3          ## Lager oder Hütte
var state: State = State.ARRIVE
var _rng := RandomNumberGenerator.new()
var _path: Array[Vector3] = []
var _hold: float = 0.0
var _life: float = 0.0
var _scan: float = 0.0
var _sense_t: float = 0.0
var _lure: Vector3 = Vector3.INF
var _head: Node3D                  ## hängt am Kopfknochen (Augenlicht)
var _head_yaw := 0.0               ## Kopfdrehen (links/rechts) und Neigen – kommt auf die Bewegung aus der Datei obendrauf
var _head_roll := 0.0
## Echtes Modell (Christian 09.12.): geriggt, Bewegungen aus der Datei
const MODEL_PATH := "res://assets/models/seeker/seeker.glb"
const FILE_HEIGHT := 2.017         ## Größe in der Datei (Fußsohle bis Scheitel, nach dem Import)
const FILE_FOOT := -1.024          ## Höhe der Fußsohle in der Datei
const FILE_HIPS_HEAD := 0.494     ## Hüfte bis Kopfknochen in der Datei
const LOOPS := ["Idle", "Walk", "Walk Forward", "Walk Formal", "Crouch Idle", "Crouch Forward"]
const CLIP_WALK_SPEED := 2.0       ## so schnell (m/s) geht das 2,7-m-Modell im Clip „Walk“ bei Tempo 1
const CLIP_FAST_SPEED := 2.4       ## „Walk Forward“
static var _scene: PackedScene
var _model: Node3D
var _anim: AnimationPlayer
var _skel: Skeleton3D
var _head_bone := -1
var _clip := ""
var _skin: ShaderMaterial
var _eye_mat: StandardMaterial3D   ## nur noch Träger der Leuchtkraft (emission_energy_multiplier → Shader eye_glow)
var _eye_light: OmniLight3D
var _walk_phase: float = 0.0
var _click_t: float = 3.0
var _hum: AudioStreamPlayer3D = null    # eigenes Summen (Schleife), solange er da ist
var _steps: AudioStreamPlayer3D = null  # eigene Schritte (Schleife), nur beim Gehen
var _moving: bool = false
var _player: Player
## Belagerung des Hauses (Christian 23.11.): Lichtstrahl durchs Fenster (Schaden) und lange Arme durch Wand, Boden, Decke
var _beam: SpotLight3D
var _house_window: Node3D
var _house_out := Vector3.ZERO      ## vom Fenster nach draußen
var _house_until := 0.0
var _house_t := 0.0
var _reach_t := 4.0
var _beam_aim := Vector3.ZERO
var _beam_lock := 0.0               ## > 0: hat dich erfasst (Sekunden Nachlauf)
var _beam_dmg := 0.0


## Erscheint in der Nähe eines Ziels (Zelt/Lager oder Hütte).
static func spawn_for(scene: Node, near: Vector3) -> Seeker:
	for s in scene.get_tree().get_nodes_in_group("seeker"):
		return s as Seeker
	var sk := Seeker.new()
	sk.name = "Seeker"
	sk.target = near
	scene.add_child(sk)
	return sk


## Am Tag unterwegs (WalkAdventure): kommt aus `from`, bleibt kürzer, schlägt schwächer zu. Kein Teleporterton – man soll ihn erst sehen.
static func spawn_day(scene: Node, near: Vector3, from: Vector3) -> Seeker:
	for s in scene.get_tree().get_nodes_in_group("seeker"):
		return s as Seeker
	var d: Dictionary = WalkAdventure.data().get("seeker_day", {})
	var sk := Seeker.new()
	sk.name = "SeekerDay"
	sk.target = near
	sk.day_walk = true
	sk.day_from = from
	sk.cfg = SeekerConfig.get_default().duplicate()
	sk.cfg.stay_time = float(d.get("stay_seconds", 95.0))
	sk.cfg.strike_damage *= float(d.get("damage_factor", 0.6))
	var w: Array = d.get("watch_seconds", [5, 11])
	sk.cfg.watch_time = Vector2(float(w[0]), float(w[1]))
	sk.set_meta("day_hunt", true)
	scene.add_child(sk)
	return sk


var day_walk := false
var day_from := Vector3.INF

## Verdacht in Stufen (Stealth)
var awareness := Awareness.new()

func _ready() -> void:
	add_to_group("seeker")
	add_to_group("aware")
	if cfg == null:
		cfg = SeekerConfig.get_default()
	_rng.randomize()
	_player = get_tree().get_first_node_in_group("player") as Player
	_build_model()
	var a := _rng.randf() * TAU
	var d := _rng.randf_range(cfg.spawn_distance.x, cfg.spawn_distance.y)
	var p := target + Vector3(cos(a) * d, 0, sin(a) * d)
	if day_from != Vector3.INF:
		p = day_from
		d = Vector2(p.x - target.x, p.z - target.z).length()
	p.y = Terrain.height_at(p.x, p.z)
	global_position = p
	_go([_ground(target + (p - target).normalized() * (d * 0.55))])
	EventBus.noise_made.connect(_on_noise)
	_hum = SoundBank.attach_loop(self, "seeker_hum", -8.0, 30.0, 2.3)
	_steps = SoundBank.attach_loop(self, "seeker_steps", -4.0, 35.0, 0.2)
	if not day_walk:
		SoundBank.play_rec.call_deferred(get_parent(), "seeker_teleport", p + Vector3(0, 1.4, 0), -6.0, 50.0)
	Tasks.flag("seeker_seen")
	print("[Seeker] erscheint bei ", global_position)


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, Terrain.height_at(p.x, p.z), p.z)


func _go(points: Array) -> void:
	_path.clear()
	for q: Vector3 in points:
		_path.append(outside(q))


## In Hütte und Schuppen kommt er nicht: Punkte darin werden nach draußen vor die Wand geschoben.
static func outside(p: Vector3) -> Vector3:
	var q := p
	# am Schäferkarren (weit draußen) geht es vom Karren weg, sonst von Hütte und Schuppen
	var centers: Array[Vector3] = [Vector3.ZERO, Shed.ORIGIN]
	var wagon := ShepherdWagon.blocks(q, WALL_MARGIN)
	if wagon:
		centers = [ShepherdWagon.current.global_position]
	for c: Vector3 in centers:
		var guard := 0
		while (Cabin.is_inside(q) or Shed.is_inside(q) or Cabin.blocks_ground(q) or (wagon and _blocked(q))) and guard < 40:
			var dir := Vector3(q.x - c.x, 0, q.z - c.z)
			if dir.length() < 0.1:
				dir = Vector3(0, 0, 1)
			q += dir.normalized() * 0.5
			guard += 1
	if q != p:
		q.y = Terrain.height_at(q.x, q.z)
	return q


## Abstand zu Hütte und Schuppen: er ist 2,7 m groß und vorgebeugt – ohne Abstand ragte sein Kopf durch Dachkante und
## Wand (Christian 23.11.). Geprüft wird deshalb ein Ring um ihn herum.
const WALL_MARGIN := 1.1


static func _blocked(p: Vector3) -> bool:
	if _blocked_at(p):
		return true
	for k in 8:
		var a := k * TAU / 8.0
		if _blocked_at(p + Vector3(cos(a), 0.0, sin(a)) * WALL_MARGIN):
			return true
	return false


static func _blocked_at(p: Vector3) -> bool:
	return Cabin.is_inside(p) or Shed.is_inside(p) or Cabin.blocks_ground(p) or _under_porch(p)


## Unter dem Verandadach ist zu wenig Platz für ihn (Dach bei Wand-Oberkante − 0,5 m).
static func _under_porch(p: Vector3) -> bool:
	return p.x > -5.9 and p.x < 1.5 and p.z > Cabin.HALF_Z and p.z < 7.25


# --- Aussehen ------------------------------------------------------------------

func _build_model() -> void:
	# Christian 09.12.: echtes, geriggtes Modell statt des gebauten Körpers. Verhalten unverändert.
	_eye_mat = StandardMaterial3D.new()
	_eye_mat.emission_energy_multiplier = 1.2
	if _scene == null:
		_scene = load(MODEL_PATH) as PackedScene
	_model = _scene.instantiate() as Node3D
	_model.name = "Body"
	var sc := cfg.model_height / FILE_HEIGHT
	_model.scale = Vector3(sc, sc, sc)
	_model.position.y = -FILE_FOOT * sc
	add_child(_model)
	_skin = skin_material(cfg.skin_tile_m / sc)
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _skin
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var sks := _model.find_children("*", "Skeleton3D", true, false)
	if sks.size() > 0:
		_skel = sks[0] as Skeleton3D
		_head_bone = _skel.find_bone("mixamorigHead")
		# Der Körper wird im Skelettraum gezeichnet (Mixamo: Zentimeter) – Muster auf den Maßstab der Datei bringen
		var hips := _skel.find_bone("mixamorigHips")
		var d := _skel.get_bone_global_rest(_head_bone).origin.distance_to(_skel.get_bone_global_rest(hips).origin)
		if d > 0.0001:
			_skin.set_shader_parameter("pos_scale", FILE_HIPS_HEAD / d)
		var att := BoneAttachment3D.new()
		att.bone_name = "mixamorigHead"
		_skel.add_child(att)
		_head = att
	else:
		_head = Node3D.new()
		_model.add_child(_head)
	_eye_light = OmniLight3D.new()
	_eye_light.light_color = Color(0.55, 0.85, 1.0)
	_eye_light.light_energy = 0.35
	_eye_light.omni_range = 2.5
	_head.add_child(_eye_light)
	_eye_light.position = Vector3(0, 0.1, 0.2) / sc   # vor dem Augenspalt (Kopfknochen liegt im Maßstab der Datei)
	var aps := _model.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		_anim = aps[0] as AnimationPlayer
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for n: String in LOOPS:
			if _anim.has_animation(n):
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_play("Idle", 0.0)


## Hautmaterial mit Körperstellen (Shader seeker_skin, Eckpunktfarben aus tools/bake_body_masks.py … seeker).
## `tile_file` = Kachelgröße in Einheiten der Modelldatei.
static func skin_material(tile_file: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/seeker_skin.gdshader")
	var base := "res://assets/textures/creatures/seeker_skin_"
	m.set_shader_parameter("skin_color", load(base + "color.jpg"))
	m.set_shader_parameter("skin_normal", load(base + "normal.jpg"))
	m.set_shader_parameter("skin_rough", load(base + "rough.jpg"))
	m.set_shader_parameter("tile", 1.0 / maxf(tile_file, 0.001))
	return m


## Wechselt zum Clip (weich überblendet), falls er nicht schon läuft.
func _play(clip: String, blend: float = 0.3, speed: float = 1.0) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	_anim.speed_scale = speed
	if clip != _clip:
		_clip = clip
		if _anim.current_animation == clip:
			_anim.stop()
		_anim.play(clip, blend)


# --- Verhalten -----------------------------------------------------------------

func _process(delta: float) -> void:
	if state == State.FADE:
		_fade_tick(delta)
		return
	_track_stillness(delta)
	# Wer sich durchs Gebüsch bewegt, bringt es zum Rascheln (Wind-Knoten: Pflanzen wackeln, „ist das nur der Wind?“)
	var _moved := global_position.distance_to(_last_rustle_pos)
	if _moved > 0.02:
		Wind.disturb(global_position + Vector3(0, 0.6, 0), clampf(_moved / maxf(delta, 0.001) / 4.0, 0.0, 1.0) * 0.5)
	_last_rustle_pos = global_position
	_life += delta
	_click_t -= delta
	if _click_t <= 0.0:
		_click_t = _rng.randf_range(4.0, 9.0)
		if not SoundBank.play_rec(get_parent(), "seeker_chitter", global_position + Vector3(0, 2.2, 0), -12.0, 18.0):
			CreatureSounds.play_phrase(self, "click", global_position + Vector3(0, 2.2, 0), -12.0, 1.2, 18.0)
	# Am Morgen oder nach Ablauf der Zeit: abziehen
	if state != State.LEAVE and ((not TimeManager.is_night() and not day_walk) or _life > cfg.stay_time):
		_leave()
	_sense_t -= delta
	if _sense_t <= 0.0:
		_sense_t = 0.5
		if not _house_check() and state in [State.WATCH, State.SEARCH, State.ARRIVE]:
			_sense()
	_moving = false
	match state:
		State.ARRIVE, State.SEARCH, State.INVESTIGATE, State.LEAVE:
			_move(delta)
		State.WATCH:
			_hold -= delta
			_face(_linger_at if _linger_at != Vector3.INF else target, delta)
			_scan_head(delta)
			if _hold <= 0.0:
				_start_search()
		State.STRIKE:
			pass
		State.HOUSE:
			_house_arms(delta)
			if not _path.is_empty():
				_beam_on(false)
				_move(delta)
			else:
				_house_tick(delta)
	if state != State.HOUSE:
		_outside_beam()
	SoundBank.loop_level(_hum, 1.0 if state in [State.WATCH, State.HOUSE] else 0.7, delta, 1.0)
	SoundBank.loop_level(_steps, 1.0 if _moving else 0.0, delta)
	_animate(delta)


func _speed() -> float:
	return cfg.approach_speed if state == State.INVESTIGATE else cfg.walk_speed


func _move(delta: float) -> void:
	if _hold > 0.0:
		_hold -= delta
		_scan_head(delta)
		return
	if _path.is_empty():
		_arrived()
		return
	var goal := _path[0]
	var to := goal - global_position
	to.y = 0.0
	if to.length() < 0.6:
		_path.pop_front()
		if state == State.SEARCH:
			_hold = _rng.randf_range(cfg.search_hold.x, cfg.search_hold.y)
			if _rng.randf() < cfg.rows_chance:
				SeekerRows.lay(get_parent(), global_position, target, cfg.rows_max, _rng.randi())
		return
	var step := to.normalized() * _speed() * delta
	var p := global_position + step
	if _blocked(p):
		# um die Hütte / den Schuppen / den Schäferkarren herum statt hindurch
		var c := Shed.ORIGIN if Shed.is_inside(p) else Vector3.ZERO
		if ShepherdWagon.blocks(p, WALL_MARGIN + 1.0):
			c = ShepherdWagon.current.global_position
		var out := Vector3(global_position.x - c.x, 0, global_position.z - c.z).normalized()
		var tan := Vector3(-out.z, 0, out.x)
		if tan.dot(to) < 0.0:
			tan = -tan
		p = global_position + tan * _speed() * delta
		if _blocked(p):
			p = global_position + out * _speed() * delta
	p.y = Terrain.height_at(p.x, p.z)
	global_position = p
	_face(goal, delta)
	_walk_phase += delta * _speed() * 3.2
	_moving = true


func _face(p: Vector3, delta: float) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() < 0.01:
		return
	var yaw := atan2(d.x, d.z)
	rotation.y = lerp_angle(rotation.y, yaw, clampf(delta * 2.5, 0.0, 1.0))


func _scan_head(delta: float) -> void:
	_scan += delta
	# Abtast-Ton, wenn der Kopf die Richtung wechselt (Soundpack 20.12.), selten
	_scan_snd -= delta
	if _scan_snd <= 0.0:
		_scan_snd = _rng.randf_range(7.0, 16.0)
		SoundBank.play_rec(get_parent(), "seeker_scan", global_position + Vector3(0, 2.3, 0), -6.0, 35.0)
	_head_yaw = sin(_scan * 0.9) * 0.6
	_head_roll = sin(_scan * 0.37) * 0.25


func _arrived() -> void:
	match state:
		State.ARRIVE:
			state = State.WATCH
			_hold = _rng.randf_range(cfg.watch_time.x, cfg.watch_time.y)
		State.SEARCH:
			_start_search()
		State.INVESTIGATE:
			_investigate_done()
		State.HOUSE:
			pass   # am Fenster angekommen: _house_tick übernimmt
		State.LEAVE:
			# weit genug weg: seine Augen erlöschen – manchmal bleibt Asche
			_fade_out(cfg.ash_leave_chance)


func _start_search() -> void:
	state = State.SEARCH
	_linger_at = Vector3.INF
	var pts: Array = []
	for i in _rng.randi_range(cfg.search_points.x, cfg.search_points.y):
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(2.5, cfg.search_radius)
		pts.append(_ground(target + Vector3(cos(a) * r, 0, sin(a) * r)))
	_go(pts)


## Geräusche bringen Verdacht (Stealth): ab „sieht nach“ geht er hin, vorher hält er nur inne.
func _on_noise(pos: Vector3, radius: float) -> void:
	if state in [State.STRIKE, State.LEAVE, State.FADE]:
		return
	if awareness.hear(pos, radius, pos.distance_to(global_position), cfg.hearing, clampf(radius / 8.0, 0.5, 1.6)):
		awareness.tick(0.0)
		# Geräusche allein machen ihn nur neugierig: Er hält inne und dreht den Strahl hin. Erst bei viel Lärm kommt er.
		if awareness.stage() >= Awareness.Stage.ALERT:
			_investigate(pos)
		elif awareness.stage() >= Awareness.Stage.SUSPECT:
			_hold = maxf(_hold, 1.5)
			_beam_look = pos


## Reize: Licht (Uhr, Zelt, Feuer), W-17, den Spieler direkt sehen.
func _sense() -> void:
	if _player == null:
		return
	var pp := _player.global_position
	var d := global_position.distance_to(pp)
	var camp := _player.in_tent as TentCamp
	var lit := _player.light_shining()
	if _player.is_hidden() or (_life < _wagon_until and ShepherdWagon.safe(pp)):
		return
	# Lichtköder (Forschung) zieht ihn an – solange du nicht direkt vor ihm stehst
	if d > 6.0:
		var lure_r := float(Research.gadget("light_lure", "range", 70.0))
		for lure in get_tree().get_nodes_in_group("seeker_lure"):
			var lp := (lure as Node3D).global_position
			if lp.distance_to(global_position) < lure_r and lp.distance_to(target) > 3.0:
				target = lp
				_investigate(lp)
				return
	# Fremdes am Körper (W-17, Funde, Alien-Werkzeuge) ruft ihn – je mehr, desto weiter (W-17 allein: w17_range)
	var sig := Research.carried_signature()
	if sig >= cfg.signature_min and d < cfg.w17_range * clampf(sig / 0.5, 0.0, 2.0):
		_investigate(pp)
		return
	# getarnt im Gebüsch: nur ganz nah gewittert
	if not _player.detectable_from(global_position, cfg.cover_sniff_range):
		return
	if lit and d < cfg.light_range and (camp != null or _sees(pp)):
		_investigate(pp)
		return
	# Ohne Licht und reglos: Er sieht dich nicht, auch wenn sein Strahl über dich streicht – nur berühren darf er dich nicht
	if camp == null and hidden_by_dark():
		awareness.tick(0.5)
		if d < cfg.touch_range:
			_strike(null)
		return
	for f in get_tree().get_nodes_in_group("campfire"):
		var fp := (f as Node3D).global_position
		if f.call("burning") and fp.distance_to(global_position) < cfg.fire_range and fp.distance_to(target) > 3.0:
			target = fp
			_investigate(fp)
			return
	# Sehen und Atem: Verdacht in Stufen (dunkel, im Schatten, hinter einer Kante lehnend sieht er dich später)
	if camp == null:
		var range_m := lerpf(cfg.sight_dark * 0.4, cfg.sight_lit, _player.visibility)
		if d < range_m:
			var part := Stealth.seen_part(get_world_3d(), global_position + Vector3(0, 2.3, 0), _player)
			awareness.see(0.5, pp, part, d, range_m)
	var br := Stealth.breath_radius(_player)
	if br > 0.0 and d < br:
		awareness.hear_breath(0.5, pp)
	awareness.tick(0.5)
	if awareness.stage() >= Awareness.Stage.INVESTIGATE:
		_investigate(awareness.last_pos)


func _sees(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 2.3, 0), p + Vector3(0, _player.body_height() * 0.68, 0))
	q.exclude = [_player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _investigate(pos: Vector3) -> void:
	Bestiary.note("seeker_drawn")
	if state == State.INVESTIGATE and _lure.distance_to(pos) < 2.0:
		return
	state = State.INVESTIGATE
	_lure = pos
	_hold = 0.6
	_eye_mat.emission_energy_multiplier = 3.5
	_eye_light.light_energy = 1.0
	if not SoundBank.play_rec(get_parent(), "seeker_found", global_position + Vector3(0, 2.3, 0), -2.0, 45.0):
		CreatureSounds.play(self, "head_snap", global_position + Vector3(0, 2.3, 0), -4.0, 0.8, 30.0)
	# Er bleibt eine Armlänge davor stehen und beugt sich herunter
	var back := (global_position - pos) * Vector3(1, 0, 1)
	_go([_ground(pos + back.normalized() * 1.0 if back.length() > 1.4 else pos)])


# --- Licht, Stillhalten, Verschwinden (Christian 29.12.2026: „den anderen Wesen das Plumpe nehmen“) ----------------

var _still_t := 0.0
var _last_pp := Vector3.INF
var _linger_at := Vector3.INF      ## hier stand das Licht, das ausging
var _beam_look := Vector3.INF
var _dark_left := -1               ## dunkles Haus: so viele Fenster noch
var _fade := 0.0
var _fade_ash := 0.0
var _fade_over := 0.0


func _track_stillness(delta: float) -> void:
	if _player == null:
		return
	var pp := _player.global_position
	var moved := _last_pp != Vector3.INF and pp.distance_to(_last_pp) > 0.25 * delta + 0.002
	_last_pp = pp
	_still_t = 0.0 if moved or _player.light_shining() else _still_t + delta


## Kein Licht, keine Bewegung, nichts Fremdes am Körper
func hidden_by_dark() -> bool:
	return _player != null and TimeManager.is_night() and _still_t >= cfg.still_seconds and not _player.light_shining() \
			and Research.carried_signature() < cfg.signature_min


func _house_lit() -> bool:
	if _player.light_shining():
		return true
	if not PowerManager.has_power():
		return false
	for sw in get_tree().get_nodes_in_group("light_switch"):
		if sw.is_on and (sw as Node3D).global_position.distance_to(_player.global_position) < 7.0:
			return true
	return false


## Draußen tastet der Strahl langsam über den Boden (ohne Schatten und ohne Nebel: Grafiktreiber).
func _outside_beam() -> void:
	var on: bool = cfg.outside_beam and not day_walk and TimeManager.is_night() and state in [State.WATCH, State.SEARCH, State.INVESTIGATE]
	if on:
		var ahead := global_basis.z * 5.0 + global_basis.x * sin(_life * 0.5) * 3.0
		var goal := global_position + ahead
		if _beam_look != Vector3.INF and _hold > 0.0:
			goal = _beam_look
		elif _linger_at != Vector3.INF:
			goal = _linger_at + global_basis.x * sin(_life * 0.7) * 1.6
		else:
			_beam_look = Vector3.INF
		# nicht durch die Hauswand leuchten (der Strahl hat draußen keinen Schatten)
		if Cabin.in_footprint(goal.x, goal.z, 0.3) or Shed.is_inside(goal):
			on = false
		else:
			goal.y = Terrain.height_at(goal.x, goal.z) + 0.3
			_beam_on(true)
			_beam.shadow_enabled = false
			_beam.light_volumetric_fog_energy = 0.0
			_beam.light_energy = 4.0
			_beam_aim = _beam_aim.lerp(goal, 0.03) if _beam_aim != Vector3.ZERO and _beam_aim.distance_to(goal) < 14.0 else goal
			if _beam.global_position.distance_to(_beam_aim) > 0.3:
				_beam.look_at(_beam_aim, Vector3.UP)
	if not on:
		_beam_on(false)


## Das Licht, das ihn gelockt hat, ist aus: Er steht davor, tastet, horcht – und geht irgendwann.
func _linger(at: Vector3) -> void:
	state = State.WATCH
	_linger_at = at
	_path.clear()
	_hold = _rng.randf_range(cfg.linger.x, cfg.linger.y)
	awareness.calm_down()
	CreatureSounds.play_phrase(self, "breath_click", global_position + Vector3(0, 2.0, 0), -6.0, 3.5, 12.0)


## Die Augen erlöschen eins nach dem anderen. Danach ist er fort, sobald man nicht hinsieht (starrt man, flackert die Lampe aus).
func _fade_out(ash: float) -> void:
	if state == State.FADE:
		return
	_beam_on(false)
	_path.clear()
	state = State.FADE
	_fade = cfg.fade_seconds
	_fade_ash = ash
	_fade_over = 0.0
	remove_from_group("seeker")
	_play("Idle", 0.6)


func _fade_tick(delta: float) -> void:
	_fade -= delta
	var k := clampf(1.0 - _fade / cfg.fade_seconds, 0.0, 1.0)
	_skin.set_shader_parameter("eyes_out", k)
	_eye_light.light_energy = 0.35 * (1.0 - k)
	SoundBank.loop_level(_hum, 1.0 - k, delta, 2.0)
	SoundBank.loop_level(_steps, 0.0, delta)
	if _anim:
		_anim.advance(delta * (1.0 - k))
	if _fade > 0.0:
		return
	_fade_over += delta
	var seen := Unease.current != null and Unease.current.sees(global_position + Vector3(0, 1.6, 0), 60.0)
	if seen and _fade_over < 4.0:
		return
	if seen and _player and _fade_over < 4.5:
		if not has_meta("dark"):
			set_meta("dark", true)
			_player.hands.interfere(0.3, 1.4)   # Lampe fällt kurz aus – danach steht da niemand mehr
		return
	_drop_ash(_fade_ash)
	queue_free()


## Morgengrauen: fort, sobald man wegsieht (ThreatDirector.dawn_vanish)
func _leave_gone(tries: int = 5) -> void:
	if not is_instance_valid(self) or is_queued_for_deletion() or state == State.FADE:
		return
	if tries > 0 and Unease.current and Unease.current.sees(global_position + Vector3(0, 1.6, 0), 80.0):
		get_tree().create_timer(3.0).timeout.connect(_leave_gone.bind(tries - 1))
		return
	queue_free()


## Am Reiz angekommen: Spieler da? Dann zuschlagen (Zelt aufreißen), sonst weitersuchen.
func _investigate_done() -> void:
	_eye_mat.emission_energy_multiplier = 1.2
	_eye_light.light_energy = 0.35
	if _player == null:
		_start_search()
		return
	var camp := _player.in_tent as TentCamp
	var d := global_position.distance_to(_player.global_position)
	if camp and d < 3.5:
		var lured := camp.glowing() or Research.carried_signature() >= 0.4
		if lured or (ThreatDirector.current_night() >= cfg.tear_from_day and _rng.randf() < cfg.tear_chance_dark):
			_strike(camp)
			return
		# Er steht vor dem Zelt, atmet – und geht weiter
		CreatureSounds.play_phrase(self, "breath_click", global_position + Vector3(0, 2.0, 0), -4.0, 4.0, 14.0)
		_hold = 5.0
		_start_search()
		return
	# Schäferkarren: durch die Bretter kommt er nicht; nur bei offener Tür langt er vom Eingang hinein (Christian 26.12.)
	var in_wagon := ShepherdWagon.is_inside(_player.global_position)
	if in_wagon and ShepherdWagon.safe(_player.global_position):
		_scan_wagon()
		return
	if in_wagon and global_position.distance_to(ShepherdWagon.door_step()) > 1.6 and _door_tries < 3:
		_door_tries += 1
		state = State.INVESTIGATE
		_path.clear()
		_path.append(ShepherdWagon.door_step())
		return
	_door_tries = 0
	# Licht aus und reglos: Er steht direkt vor dir und findet dich nicht
	if camp == null and not in_wagon and hidden_by_dark() and d < 6.0 and d > cfg.touch_range:
		_linger(_lure)
		return
	if camp == null and not _player.is_hidden() and ((d < 2.6 and not _blocked_at(_player.global_position)) or (in_wagon and d < 3.6)):
		_strike(null)
		return
	_start_search()


## Steht vor dem geschlossenen Karren: beugt sich an die Bretter, kratzt, horcht – und sucht weiter.
var _door_tries := 0
func _scan_wagon() -> void:
	_face(_player.global_position, 1.0)
	SoundBank.play_at(get_parent(), "scratch", _player.global_position + (global_position - _player.global_position).normalized() * 1.3 + Vector3(0, 1.2, 0), -4.0, 0.9)
	awareness.value = 0.0
	target = global_position
	state = State.WATCH
	_hold = _rng.randf_range(6.0, 12.0)
	_wagon_until = _life + 25.0


## So lange lässt er den Karren nach dem Absuchen in Ruhe
var _wagon_until := -1.0


func _strike(camp: TentCamp) -> void:
	state = State.STRIKE
	_face(_player.global_position, 1.0)
	# ausholen und zuschlagen (Clip aus der Datei)
	_play("Overhand Throw", 0.12, 1.6)
	await get_tree().create_timer(0.45).timeout
	if not is_inside_tree():
		return
	var dmg := cfg.strike_damage
	if camp:
		camp.tear(dmg)
	elif _player:
		var h := _player.health
		_player.health = maxf(h - dmg, minf(h, cfg.min_health))
		EventBus.player_hurt.emit(dmg)
		EventBus.screen_shake.emit(0.7)
		CreatureSounds.play(self, "shriek", global_position + Vector3(0, 2.2, 0), 0.0)
	Tasks.flag("seeker_struck")
	await get_tree().create_timer(0.8).timeout
	if not is_inside_tree():
		return
	if TimeManager.is_night():
		_fade_out(1.0)
	else:
		# am hellen Tag sähe man ihn sonst einfach verschwinden
		Apparition.flash(get_parent(), global_position + Vector3(0, 1.4, 0), true)
		SoundBank.play_rec(get_parent(), "seeker_teleport", global_position + Vector3(0, 1.4, 0), 0.0, 60.0)
		_drop_ash(1.0)
		queue_free()


## Wo er im Blitz verschwindet, bleibt Asche zurück (Forschung).
func _drop_ash(chance: float) -> void:
	var drops := AlienDrops.get_for(get_tree())
	if drops and _rng.randf() < chance:
		drops.spawn("seeker_ash", _ground(global_position) + Vector3(0, 0.02, 0))


## Morgengrauen (ThreatDirector): abziehen.
func dawn() -> void:
	if state not in [State.LEAVE, State.FADE]:
		_leave()


func _leave() -> void:
	_end_house()
	state = State.LEAVE
	_eye_mat.emission_energy_multiplier = 0.8
	var away := (global_position - target)
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3(0, 0, 1)
	_go([_ground(global_position + away * 60.0)])


func _animate(delta: float) -> void:
	var moving := not _path.is_empty() and _hold <= 0.0 and state != State.WATCH
	if state != State.STRIKE:
		if moving:
			var fast := _speed() > cfg.walk_speed * 1.5
			_play("Walk Forward" if fast else "Walk", 0.35, _speed() / (CLIP_FAST_SPEED if fast else CLIP_WALK_SPEED))
		elif state == State.HOUSE:
			_play("Crouch Idle", 0.5)   # am Fenster: gebückt, damit er hineinsehen kann
		else:
			_play("Idle", 0.5)
	if _anim:
		_anim.advance(delta)
	_apply_head()
	if _skin:
		_skin.set_shader_parameter("eye_glow", _eye_mat.emission_energy_multiplier)


## Kopfdrehen auf den Kopfknochen legen (im Modellraum um die Hochachse, dann neigen).
func _apply_head() -> void:
	if _skel == null or _head_bone < 0 or (absf(_head_yaw) < 0.001 and absf(_head_roll) < 0.001):
		return
	var parent := _skel.get_bone_parent(_head_bone)
	var pb := _skel.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	var turn := Basis(Vector3.UP, _head_yaw) * Basis(Vector3.BACK, _head_roll)
	var local := Basis(_skel.get_bone_pose_rotation(_head_bone))
	_skel.set_bone_pose_rotation(_head_bone, (pb.inverse() * turn * pb * local).get_rotation_quaternion())


# --- Im Haus: Lichtstrahl und lange Arme (Christian 23.11.) ----------------------------------

## Verletzt den Spieler, aber nie unter SeekerConfig.min_health (der Sucher tötet nicht).
static func hurt_player(p: Player, amount: float, from: Vector3, cause: String) -> void:
	var c := SeekerConfig.get_default()
	var dmg := minf(amount, maxf(p.health - c.min_health, 0.0))
	if dmg > 0.0:
		p.take_damage(dmg, from, cause, c.min_health)
	EventBus.player_hurt.emit(maxf(dmg, 1.0))


func _player_in_house() -> bool:
	return _player != null and is_instance_valid(_player) and Cabin.is_inside(_player.global_position + Vector3(0, 0.5, 0)) \
			and _player.in_tent == null


## Alle 0,5 s: Ist der Spieler im Haus und der Sucher nah genug? Dann belagert er das Haus. true = Haus-Modus läuft.
func _house_check() -> bool:
	if state in [State.STRIKE, State.LEAVE, State.FADE]:
		return false
	var inside := _player_in_house() and Vector2(global_position.x, global_position.z).length() < cfg.house_range \
			and SiegeNight.current == null
	if inside and state != State.HOUSE:
		Bestiary.note("seeker_house")
		state = State.HOUSE
		_eye_mat.emission_energy_multiplier = 3.0
		_eye_light.light_energy = 0.8
		_reach_t = _rng.randf_range(3.0, cfg.reach_interval.x)
		_dark_left = _rng.randi_range(cfg.dark_windows.x, cfg.dark_windows.y)
		_pick_window()
		return true
	if not inside and state == State.HOUSE:
		_end_house()
		# kommt man hinaus, weiß er, wo man ist
		if _player and not _player_in_house():
			_investigate(_player.global_position)
		else:
			_start_search()
		return false
	return state == State.HOUSE


func _end_house() -> void:
	_beam_on(false)
	_house_window = null
	for a in get_tree().get_nodes_in_group("seeker_arm"):
		(a as SeekerArm).retreat()


## Fenster wählen: meist das dem Spieler nächste, manchmal ein beliebiges – davor stellt er sich.
func _pick_window() -> void:
	var wins: Array = []
	for w in get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow:
			wins.append(w)
	for w in get_tree().get_nodes_in_group("attic_window"):
		wins.append(w)
	if wins.is_empty():
		return
	var best: Node3D = wins[0]
	# Brennt nirgends Licht, weiß er nicht, wo du bist: irgendein Fenster
	if _rng.randf() < cfg.house_random_window or not _house_lit():
		best = wins[_rng.randi() % wins.size()]
	else:
		var bd := INF
		for w: Node3D in wins:
			var d := w.global_position.distance_to(_player.global_position)
			if d < bd:
				bd = d
				best = w
	_house_window = best
	var wp := best.global_position
	_house_out = Vector3.ZERO
	for dir: Vector3 in [best.global_basis.z, -best.global_basis.z, best.global_basis.x, -best.global_basis.x]:
		var dh := Vector3(dir.x, 0.0, dir.z).normalized()
		if dh.length() < 0.5:
			continue
		var probe := wp + dh * 1.0
		if not Cabin.is_inside(probe) and not Cabin.blocks_ground(probe):
			_house_out = dh
			break
	if _house_out == Vector3.ZERO:
		_house_out = Vector3(wp.x, 0.0, wp.z).normalized()
	var stand := wp + _house_out * 1.8
	for k in 12:
		if not _blocked(_ground(stand)):
			break
		stand += _house_out * 0.4   # z. B. vor dem Verandadach: weiter draußen stehen
	_go([_ground(stand)])
	_house_until = _rng.randf_range(cfg.house_window_time.x, cfg.house_window_time.y)
	_house_t = 0.0
	_beam_lock = 0.0
	_beam_aim = wp - _house_out * 2.0


func _beam_on(on: bool) -> void:
	if on and _beam == null:
		_beam = SpotLight3D.new()
		_beam.name = "Beam"
		_beam.light_color = Color(0.55, 0.88, 1.0)
		_beam.light_energy = 7.0
		_beam.spot_range = cfg.beam_range + 4.0
		_beam.spot_angle = cfg.beam_angle
		_beam.spot_attenuation = 0.6
		_beam.shadow_enabled = true
		_beam.light_volumetric_fog_energy = 2.5
		add_child(_beam)
		_beam.position = Vector3(0, cfg.model_height * 0.9, 0.28)
	if _beam:
		_beam.visible = on
		if on and state == State.HOUSE:
			_beam.shadow_enabled = true
			_beam.light_volumetric_fog_energy = 2.5
			_beam.light_energy = 7.0


## Am Fenster: Strahl pendelt durchs Zimmer; erfasst er dich (freie Sicht, Glas zählt nicht), folgt er dir und brennt.
func _house_tick(delta: float) -> void:
	if _house_window == null or not is_instance_valid(_house_window):
		_pick_window()
		return
	_house_t += delta
	_face(_house_window.global_position, delta)
	_beam_on(true)
	var origin := _beam.global_position
	var chest := _player.global_position + Vector3(0, _player.body_height() * 0.6, 0)
	var inward := -_house_out
	var side := inward.cross(Vector3.UP).normalized()
	var wp := _house_window.global_position
	var sweep := wp + inward * 2.6 + side * sin(_house_t * 0.55) * cfg.beam_sweep + Vector3(0, -0.35 + sin(_house_t * 0.9) * 0.45, 0)
	var goal := chest if _beam_lock > 0.0 else sweep
	_beam_aim = _beam_aim.move_toward(goal, delta * (cfg.beam_follow if _beam_lock > 0.0 else 2.5))
	if origin.distance_to(_beam_aim) > 0.1:
		_beam.look_at(_beam_aim, Vector3.UP)
	# trifft der Strahl?
	var to := chest - origin
	var hit := to.length() < cfg.beam_range + 2.5 and rad_to_deg((-_beam.global_basis.z).angle_to(to)) < cfg.beam_angle \
			and not _player.is_hidden() and Stealth.line_clear(get_world_3d(), origin, chest, [_player.get_rid()])
	if hit:
		if _beam_lock <= 0.0:
			SoundBank.play_at(get_parent(), "signal", origin, -4.0, 0.8)
			EventBus.notify("Das Licht aus seinem Gesicht brennt auf der Haut!", 2.0)
		_beam_lock = 1.5
		_beam_dmg += cfg.beam_damage * delta
		if _beam_dmg >= 2.0:
			Seeker.hurt_player(_player, _beam_dmg, origin, "seeker_beam")
			_beam_dmg = 0.0
	else:
		_beam_lock = maxf(_beam_lock - delta, 0.0)
	_head_yaw = 0.0
	if _house_t > _house_until and _beam_lock <= 0.0:
		# Dunkles Haus: ein paar Fenster lang sucht er, dann zieht er weiter (Licht aus hilft)
		if _house_lit():
			_dark_left = maxi(_dark_left, 2)
		else:
			_dark_left -= 1
			if _dark_left <= 0:
				_leave()
				return
		_pick_window()


## Arme durch Wand, Boden, Decke – in unregelmäßigen Abständen, manchmal zwei kurz hintereinander, oft hinter dir.
func _house_arms(delta: float) -> void:
	_reach_t -= delta
	if _reach_t > 0.0:
		return
	_reach_t = _rng.randf_range(cfg.reach_interval.x, cfg.reach_interval.y) * (1.0 if _house_lit() else cfg.dark_reach_factor)
	if get_tree().get_nodes_in_group("seeker_arm").size() >= cfg.reach_max:
		return
	var arm := SeekerArm.spawn(get_parent(), _player, cfg, _rng, _rng.randf() < cfg.reach_behind_chance)
	if arm and _rng.randf() < cfg.reach_double_chance:
		_reach_t = _rng.randf_range(1.5, 3.0)


## Kamerablitz (PhotoCamera): Licht lockt ihn an – er kommt nachsehen.
func on_camera_flash(from: Vector3) -> void:
	_investigate(from)
