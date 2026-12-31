class_name Mauler
extends Node3D
## Der Zerfleischer: geht auf zwei nach hinten geknickten Beinen, der Oberkörper ragt weit nach vorn,
## lange Klauen an den Händen, große schwarze Augen wie die klassischen „Greys“, darunter ein Maul voller Reißzähne.
## Er setzt nicht auf leise Angst, er jagt: heranschleichen (Warnzeichen: Äste, Hecheln) → kurz aufrichten und
## kreischen → Sprint, so schnell wie du → Klauenhieb → zurückweichen, Halbkreis, erneuter Angriff.
## Mehrere Treffer töten (der Tag beginnt neu). Licht vertreibt ihn zuverlässig: LED-Lampe der Uhr ins Gesicht,
## Feuer, Scheinwerfer, Lichtköder. Ins Haus kommt er nicht; wer drinnen oder versteckt ist, den verliert er.
## Werte: data/creatures/mauler.tres (MaulerConfig). Wann er kommt: ThreatConfig mauler_* (ab Story-Phase 2).

enum State { STALK, WARN, CHARGE, STRIKE, RETREAT, CIRCLE, FLEE, PROWL, LEAVE, LURK }

var _last_rustle_pos := Vector3.ZERO
var _growl: AudioStreamPlayer3D
var cfg: MaulerConfig
var state: State = State.STALK
var hits: int = 0                  ## Treffer in dieser Jagd (für Tests)
var _rng := RandomNumberGenerator.new()
var _player: Player
var _t: float = 0.0                ## Zeit im aktuellen Zustand
var _life: float = 0.0
var _lost: float = 0.0
var _lit: float = 0.0
var _cue_t: float = 2.0
var _bang_t: float = 4.0
var _goal: Vector3
var _circle_center: Vector3
var _circle_angle: float = 0.0
var _circle_left: float = 0.0
var _circle_dir: float = 1.0
var _flee_until: float = 0.0
var _speed_now: float = 0.0
var _steps: AudioStreamPlayer3D = null  # eigene Schritte (Schleife, Lautstärke nach Tempo)
var _swing: float = 0.0
var _model: Node3D
var eye_shine: EyeShine
var _jaw_idx: int = -1
var _jaw_axis: Vector3 = Vector3.RIGHT
var _jaw_skel: Skeleton3D
## aktueller Öffnungswinkel des Unterkiefers (Grad)
var jaw_angle: float = 0.0
var _jaw_voice_until: int = 0
var _jaw_voice_open: float = 0.0
var _jaw_flutter: float = 0.0
var _anim: AnimationPlayer
var _clip: String = ""

const MODEL_PATH := "res://assets/models/mauler/mauler.glb"
## Kopfhöhe des Modells in der Datei (Grundhaltung)
const MODEL_FILE_HEIGHT := 0.592
## Augen in den Höhlen (Datei-Maßstab, Blick nach +z); Größe = Halbachsen
const EYE_CENTER := Vector3(0.039, 0.527, 0.479)
const EYE_SIZE := Vector3(0.014, 0.0075, 0.007)
## Bewegungen aus der Modelldatei (Christian 08.12.: geriggtes KI-Modell) – Schleifen
const LOOPS := ["Idle", "Idle Shield", "Walk", "Walk Backward", "Sprint", "Crouch Forward", "Crouch Idle", "Jog Forward Left"]
## Bei welchem Tempo (m/s) der Clip mit normaler Geschwindigkeit läuft
const CLIP_SPEED := {"Walk": 2.4, "Walk Backward": 2.4, "Sprint": 5.3, "Crouch Forward": 1.8, "Jog Forward Left": 3.6}
static var _scene: PackedScene
## Weg um Wände herum bis zum Spieler (Türen!), siehe _route
var _path: PackedVector3Array = []
var _path_at: int = 0
## Hier stand der Spieler, als es keinen Weg zu ihm gab (INF = es gibt einen), gilt bis zu dieser Zeit
var _no_way_from := Vector3.INF
var _no_way_until: int = 0
const ROUTE_REACH := 15.0     ## ab dieser Nähe wird um Wände herum gesucht
const ROUTE_CELL := 0.42      ## kleiner als eine halbe Türbreite: mindestens eine Linie geht durch jede Tür
const BODY_SIDE := 0.95       ## Platz zur Seite (Schultern und Arme)
const BODY_FRONT := 1.55      ## Platz nach vorn (Kopf und Klauen ragen weit vor)
## Verdacht (Stealth): erst wenn er dich wirklich bemerkt hat, richtet er sich auf und greift an
var awareness := Awareness.new()
## Meute in der Belagerungsnacht (Christian 09.12.): kein Licht, kein Gebüsch, kein Zelt hält sie auf, sie geben nicht auf.
## Nur in Hütte oder Schuppen ist man sicher. Bis zum Morgengrauen.
var relentless := false
## Tritt laut auf wie früher (Aufrichten, Schrei, Halbkreis): Angriff am Tag, der genauso anfängt wie der Scheinangriff
var loud := false

# --- Tarnung (Christian 29.12.: „plump … dass er getarnt ist und man ihn erst auf ein paar Metern sieht“) ---
var camo: float = 0.0              ## 1 = im Wald aufgegangen, 0 = ganz zu sehen
var pulls_needle := true           ## zieht die Kompassnadel an (NeedlePull); nicht bei jedem
var _skin: ShaderMaterial
var _camo_mat: ShaderMaterial
var _meshes: Array = []
var _shadow: Array = []            ## wirft auch getarnt einen Schatten
var _camo_move: float = 0.0
var _in_beam := false
var _stare: float = 0.0
var _spotted: float = 0.0
var _patience: float = 0.0
var _breath_t: float = 2.0
var _seen_flag := false


## Erscheint außer Sicht im Wald rund um den Spieler (nur einer gleichzeitig).
## Meute für Belagerungsnächte, in denen man weit weg ist: n Zerfleischer aus verschiedenen Richtungen.
static func spawn_pack(scene: Node, player_pos: Vector3, n: int, speed: float) -> Array:
	var out: Array = []
	for i in n:
		var m := Mauler.new()
		m.name = "MaulerPack%d" % i
		scene.add_child(m)
		m.relentless = true
		m.cfg = m.cfg.duplicate()
		m.cfg.charge_speed *= speed
		m.cfg.stalk_speed *= speed * 2.0   # schließt schnell auf
		m.cfg.retreat_speed *= speed
		m.cfg.charge_warning *= 0.6
		var a := TAU * float(i) / float(n) + m._rng.randf_range(-0.4, 0.4)
		var q := player_pos + Vector3(cos(a), 0, sin(a)) * m._rng.randf_range(28.0, 40.0)
		# Im Tunnel/Stollen: Rings um den Spieler ist Berg – dort oben kämen sie nie an. Sie kommen durch die Röhre, vom Portal her.
		var cut := WorldMap.cut_at(Vector2(player_pos.x, player_pos.z))
		if not cut.is_empty():
			var along: Vector2 = cut["dir"]
			var dd := 20.0 + 7.0 * float(i)
			q = player_pos + Vector3(along.x, 0, along.y) * dd + Vector3(-along.y, 0, along.x) * m._rng.randf_range(-1.2, 1.2)
		m.global_position = _ground(q)
		m.awareness.value = 1.0   # wissen genau, wo man ist
		m._enter(State.STALK)
		out.append(m)
	return out


static func spawn_near(scene: Node, player_pos: Vector3) -> Mauler:
	for m in scene.get_tree().get_nodes_in_group("mauler"):
		return m as Mauler
	var m := Mauler.new()
	m.name = "Mauler"
	scene.add_child(m)
	m.place_near(player_pos)
	return m


func _ready() -> void:
	add_to_group("mauler")
	add_to_group("aware")
	EventBus.noise_made.connect(_on_noise)
	cfg = MaulerConfig.get_default()
	_rng.randomize()
	_player = get_tree().get_first_node_in_group("player") as Player
	_build_model()
	_steps = SoundBank.attach_loop(self, "mauler_steps", -2.0, 45.0, 0.2)
	# Knurren, solange er lauert (Soundpack 20.12.); Heulen aus der Ferne, wenn er weit weg auftaucht
	_growl = SoundBank.attach_loop(self, "mauler_growl_idle", -6.0, 26.0, 0.0)
	_howl_far.call_deferred()
	pulls_needle = _rng.randf() < cfg.needle_chance


func place_near(p: Vector3) -> void:
	var best := Vector3.ZERO
	for attempt in 10:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(cfg.spawn_distance.x, cfg.spawn_distance.y)
		var q := _ground(p + Vector3(cos(a), 0, sin(a)) * d)
		best = q
		if not Cabin.is_inside(q) and not Shed.is_inside(q) and not Cabin.blocks_ground(q) and _bright_at(q) == Vector3.INF and not _player_sees(q):
			break
	global_position = best
	print("[Mauler] erscheint bei ", global_position)


static func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, Terrain.height_at(p.x, p.z), p.z)


# --- Aussehen -----------------------------------------------------------------

func _build_model() -> void:
	# Christian 08.12.: echtes, geriggtes Modell statt des gebauten Körpers. Haut weiter „Dark Cracked Skin“ (26.11.).
	if _scene == null:
		_scene = load(MODEL_PATH) as PackedScene
	_model = _scene.instantiate() as Node3D
	_model.name = "Body"
	var s := cfg.model_height / MODEL_FILE_HEIGHT
	_model.scale = Vector3(s, s, s)
	add_child(_model)
	# Christian 08.12.: Körperstellen bemalt (Eckpunktfarben aus tools/bake_body_masks.py): Hörner/Krallen/Zähne,
	# dunkle Furchen, hellerer Bauch, Maul. Muster feiner: eine Kachel = cfg.skin_tile_m in der Welt.
	var skin := skin_material(cfg.skin_tile_m / s)
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = skin
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_meshes.append(mi)
	_skin = skin
	_camo_mat = ShaderMaterial.new()
	_camo_mat.shader = load("res://shaders/mauler_camo.gdshader")
	_camo_mat.render_priority = 2   # nach Nadeln und Laub, die sonst in ihm fehlen
	for k: String in ["skin_color", "skin_normal", "tile"]:
		_camo_mat.set_shader_parameter(k, skin.get_shader_parameter(k))
	_camo_mat.set_shader_parameter("to_m", s)
	_add_eyes()
	_setup_jaw()
	var aps := _model.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		_anim = aps[0] as AnimationPlayer
		for n: String in LOOPS:
			if _anim.has_animation(n):
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_play("Crouch Idle", 0.0)


## Hautmaterial mit Körperstellen (Shader mauler_skin). `tile_file` = Kachelgröße in Einheiten der Modelldatei.
static func skin_material(tile_file: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/mauler_skin.gdshader")
	var base := "res://assets/textures/creatures/mauler_skin_"
	m.set_shader_parameter("skin_color", load(base + "color.jpg"))
	m.set_shader_parameter("skin_normal", load(base + "normal.jpg"))
	m.set_shader_parameter("skin_rough", load(base + "rough.jpg"))
	m.set_shader_parameter("tile", 1.0 / maxf(tile_file, 0.001))
	return m


## Schwarze, glänzende Augen in den Höhlen unter dem Brauenwulst (am Kopf-Knochen, Werte im Datei-Maßstab).
func _add_eyes() -> void:
	var sks := _model.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	var sk := sks[0] as Skeleton3D
	var bi := sk.find_bone("mixamorigHead")
	if bi < 0:
		return
	var eye := StandardMaterial3D.new()
	eye.albedo_color = Color(0.008, 0.008, 0.01)
	eye.roughness = 0.06
	eye.metallic_specular = 1.0
	eye.clearcoat_enabled = true
	eye.clearcoat = 1.0
	eye.clearcoat_roughness = 0.02
	var att := BoneAttachment3D.new()
	att.name = "EyeMount"
	att.bone_name = "mixamorigHead"
	sk.add_child(att)
	var inv := sk.get_bone_global_rest(bi).affine_inverse()
	var eye_nodes: Array = []
	for side: float in [-1.0, 1.0]:
		var e := BuildKit.sphere(att, 1.0, Vector3.ZERO, eye, Vector3.ONE, 14)
		e.name = "Eye_L" if side > 0.0 else "Eye_R"
		var basis := Basis.from_euler(Vector3(deg_to_rad(-6.0), deg_to_rad(side * 25.0), deg_to_rad(side * 20.0))).scaled(EYE_SIZE)
		e.transform = inv * Transform3D(basis, Vector3(EYE_CENTER.x * side, EYE_CENTER.y, EYE_CENTER.z))
		e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye_nodes.append(e)
	# Augenreflex im LED-Licht (Christian 08.12.), bernsteinfarben
	eye_shine = EyeShine.attach(self, eye, eye_nodes, Color(1.0, 0.72, 0.32))


## Unterkiefer (Knochen mixamorigJaw, nachgerüstet mit tools/add_jaw_bone.py). Seine Ruhelage ist wie der Kopf
## ausgerichtet; gedreht wird um die Querachse der Figur.
func _setup_jaw() -> void:
	var sks := _model.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty():
		return
	_jaw_skel = sks[0] as Skeleton3D
	_jaw_idx = _jaw_skel.find_bone("mixamorigJaw")
	if _jaw_idx >= 0:
		_jaw_axis = (_jaw_skel.get_bone_global_rest(_jaw_idx).basis.inverse() * Vector3.RIGHT).normalized()


## Öffnung je Zustand: Warnschrei weit auf, beim Schlag und Ansturm halb, Knurren kurz, sonst fast zu.
func _update_jaw(delta: float) -> void:
	if _jaw_idx < 0 or not is_instance_valid(_jaw_skel):
		return
	var target := cfg.jaw_open_idle
	match state:
		State.WARN:
			target = cfg.jaw_open_roar
		State.STRIKE:
			target = cfg.jaw_open_strike
		State.CHARGE:
			_jaw_flutter += delta * 11.0
			target = cfg.jaw_open_charge * (0.75 + 0.25 * sin(_jaw_flutter))
	if Time.get_ticks_msec() < _jaw_voice_until:
		target = maxf(target, _jaw_voice_open)
	jaw_angle = move_toward(jaw_angle, target, delta * (cfg.jaw_speed if target > jaw_angle else cfg.jaw_speed * 0.5))
	_jaw_skel.set_bone_pose_rotation(_jaw_idx, Quaternion(_jaw_axis, deg_to_rad(jaw_angle)))


## Wechselt zum Clip (weich überblendet), falls er nicht schon läuft.
func _play(clip: String, blend: float = 0.25, speed: float = 1.0) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	_anim.speed_scale = speed
	if clip != _clip:
		_clip = clip
		if _anim.current_animation == clip:
			_anim.stop()   # derselbe Clip von vorn (z. B. nächster Hieb)
		_anim.play(clip, blend)


# --- Verhalten -----------------------------------------------------------------

## Tarnung setzen (0 … 1). Nur solange sie wirkt, läuft der teurere Shader.
func set_camo(v: float, moving: float = 0.0) -> void:
	var was := camo > 0.01
	camo = clampf(v, 0.0, 1.0)
	var on := camo > 0.01
	if on != was:
		if on and _shadow.is_empty():
			for mi: MeshInstance3D in _meshes:
				var sh := mi.duplicate() as MeshInstance3D
				sh.name = "ShadowOnly"
				sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				mi.get_parent().add_child(sh)
				_shadow.append(sh)
		for mi: MeshInstance3D in _meshes:
			mi.material_override = _camo_mat if on else _skin
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for sh: MeshInstance3D in _shadow:
			sh.visible = on
	if on:
		_camo_mat.set_shader_parameter("camo", camo)
		_camo_mat.set_shader_parameter("move", moving)


func _update_camo(delta: float, dist: float) -> void:
	var want := 0.0
	var rate := 2.4
	if not relentless:
		match state:
			State.STALK, State.LURK, State.PROWL, State.CIRCLE:
				want = smoothstep(cfg.reveal_range.x, cfg.reveal_range.y, dist)
			State.RETREAT:
				want = 1.0 if _t > 0.5 else 0.0
			State.FLEE, State.LEAVE:
				want = 1.0 if _t > 1.6 else 0.0
		if loud and state != State.LEAVE and state != State.FLEE:
			want = 0.0
		if _in_beam:   # so schnell kommt die Haut dem Lichtkegel nicht nach
			want = 0.0
			rate = 7.0
		elif want > 0.0:
			# Nebel, Regen und Schneetreiben zeichnen seinen Umriss
			want = minf(want, 0.86 if WorldState.weather in ["fog", "rain", "snow", "storm"] else 1.0)
	_camo_move = move_toward(_camo_move, clampf(_speed_now / 3.0, 0.0, 1.0), delta * 2.0)
	set_camo(move_toward(camo, want, delta * (cfg.camo_speed if want > camo else rate)), _camo_move)
	if not _seen_flag and camo < 0.55 and dist < 30.0 and _looked_at(dist):
		_seen_flag = true
		Tasks.flag("mauler_seen")


## Schaut der Spieler gerade zu ihm hin (freie Sicht, etwa Bildmitte)?
func _looked_at(dist: float) -> bool:
	if dist > 45.0:
		return false
	var cam := _player.camera.global_transform
	var to := (global_position + Vector3(0, 1.1, 0)) - cam.origin
	return rad_to_deg((-cam.basis.z).angle_to(to.normalized())) < cfg.look_cone and _clear_line()


## Heranschleichen: nur, solange man nicht hinsieht; am liebsten von hinten.
func _sneak(delta: float, dist: float) -> void:
	var looked := _looked_at(dist)
	_stare = _stare + delta if looked else maxf(_stare - delta * 2.0, 0.0)
	if _in_beam or (looked and _stare < cfg.freeze_seconds):
		_speed_now = 0.0
		if dist < 12.0:
			_face(_player.global_position, delta, 1.5)
	else:
		var goal := _player.global_position
		if dist > 15.0:
			var fw := _flat(-_player.camera.global_transform.basis.z).normalized()
			goal = _ground(goal - fw * 9.0)
		_move_toward(_route(goal), cfg.close_speed if dist > 18.0 and not looked else cfg.stalk_speed, delta)
	if dist <= cfg.lurk_distance and _clear_line():
		_enter(State.LURK)


## Steht da. Ein paar Meter weg, halb zu erkennen. Entdeckt oder ungeduldig → richtet er sich auf.
func _lurk(delta: float, dist: float) -> void:
	_speed_now = 0.0
	_face(_player.global_position, delta, 2.0)
	if dist > cfg.lurk_distance + 3.5:
		_enter(State.STALK)
		return
	var looked := _looked_at(dist)
	_breath_t -= delta
	if _breath_t <= 0.0 and not looked:
		_breath_t = _rng.randf_range(2.6, 5.5)
		_voice("mauler_snarl", "breath", 1.4, -11.0, 0.72, 12.0)
	_patience -= delta
	if looked:
		_spotted += delta
	if _spotted >= cfg.spot_seconds or dist < 2.2 or (_patience <= 0.0 and awareness.alert()):
		_enter(State.WARN)
		EventBus.fear_spike.emit(0.9)
	elif _patience <= 0.0:
		_enter(State.LEAVE)   # hat einen nicht bemerkt: geht, wie er gekommen ist


func _process(delta: float) -> void:
	# Wer sich durchs Gebüsch bewegt, bringt es zum Rascheln (Wind-Knoten: Pflanzen wackeln, „ist das nur der Wind?“)
	var _moved := global_position.distance_to(_last_rustle_pos)
	if _moved > 0.02:
		Wind.disturb(global_position + Vector3(0, 0.6, 0), clampf(_moved / maxf(delta, 0.001) / 4.0, 0.0, 1.0) * 0.9)
	_last_rustle_pos = global_position
	if _player == null or not is_instance_valid(_player):
		queue_free()
		return
	SoundBank.loop_level(_steps, _speed_now / maxf(cfg.charge_speed, 0.1) * (1.3 if relentless or loud or not state in [State.STALK, State.PROWL] else 0.25), delta)
	if _growl:
		SoundBank.loop_level(_growl, 1.0 if (relentless or loud) and state in [State.STALK, State.PROWL, State.WARN] and _speed_now < 2.5 else 0.0, delta, 1.5)
	_life += delta
	_t += delta
	var to_p := _player.global_position - global_position
	to_p.y = 0.0
	var dist := to_p.length()
	# Am Morgen oder nach der Jagdzeit: weg
	if relentless:
		awareness.value = 1.0
		if (not TimeManager.is_night() or not ThreatDirector.siege_tonight()) and state != State.LEAVE:   # Belagerung vorbei / Morgen
			_enter(State.LEAVE)
	elif state != State.LEAVE and state != State.FLEE and (_life > cfg.hunt_time or (not TimeManager.is_night() and not _day_hunt_ok())):
		_enter(State.LEAVE)
	# Licht vertreibt ihn – immer (außer die Meute in der Belagerungsnacht)
	if not relentless and state in [State.STALK, State.LURK, State.WARN, State.CHARGE, State.RETREAT, State.CIRCLE, State.PROWL]:
		_in_beam = _led_on_me(dist)
		if _in_beam:
			_lit += delta
			if _lit >= (cfg.led_time if state in [State.WARN, State.CHARGE] or loud else cfg.led_time_hidden):   # getarnt: erst sieht man ihn
				_flee("led")
				return
		else:
			_lit = maxf(_lit - delta, 0.0)
		var b := _bright_at(global_position)
		if b != Vector3.INF:
			_flee("bright", b)
			return
	# Wer im Haus, im Versteck oder im Zelt ist, den verliert er
	var reachable := _player_reachable() and not _no_way()
	_perceive(delta, dist, reachable)
	match state:
		State.STALK:
			if not reachable:
				_enter(State.PROWL)
			elif not relentless and not loud:
				_cues(delta, dist)
				_sneak(delta, dist)
			else:
				_cues(delta, dist)
				_move_toward(_route(_player.global_position), cfg.stalk_speed, delta)
				# die Meute braucht keine freie Sicht (Christian 17.12.: im Zelt war man sicher, weil die Plane die Sicht nahm)
				if dist < cfg.charge_distance and (relentless or _clear_line()) and awareness.alert():
					_enter(State.WARN)
					EventBus.fear_spike.emit(0.9)
		State.LURK:
			if not reachable:
				_enter(State.PROWL)
			else:
				_lurk(delta, dist)
		State.WARN:
			# sich aufrichten, Maul auf, kreischen – dann losrennen
			_face(_player.global_position, delta, 6.0)
			_speed_now = 0.0
			if _t < delta * 1.5:
				if relentless or loud:
					_voice("mauler_roar", "shriek", 1.6, 2.0, 0.78, 70.0)
				else:   # kein Schrei mehr: er richtet sich nur auf, ganz nah
					_voice("mauler_snarl", "breath", 1.6, -3.0, 0.6, 30.0)
			if _t >= (cfg.charge_warning if relentless or loud else cfg.rise_seconds):
				_enter(State.CHARGE)
		State.CHARGE:
			if _t > 14.0 and not _in_tent():   # kommt einfach nicht heran (Hochsitz, verstellte Tür): schleicht lauernd herum
				_no_way_from = _player.global_position
				_no_way_until = Time.get_ticks_msec() + 20000
				reachable = false
			if not reachable:
				_enter(State.PROWL)
			elif dist <= cfg.strike_range and not _boards_between():
				_enter(State.STRIKE)
			else:
				_move_toward(ShepherdWagon.door_step() if ShepherdWagon.is_inside(_player.global_position) else _route(_player.global_position), cfg.charge_speed, delta)
				if _rng.randf() < delta * 0.8:
					_voice("mauler_snarl", "breath", 1.4, -2.0, 0.7, 30.0)
		State.STRIKE:
			_face(_player.global_position, delta, 10.0)
			_speed_now = 0.0
			_swing = clampf(_t / 0.35, 0.0, 1.0)
			if _t >= 0.28 and _t - delta < 0.28:
				SoundBank.play_rec(get_parent(), "mauler_swipe", global_position + Vector3(0, 1.3, 0), 0.0, 35.0)
				if dist <= cfg.strike_range + 0.5 and reachable and not _boards_between():
					hits += 1
					if relentless:
						# im Zelt: die Meute reißt die Plane auf
						for t in get_tree().get_nodes_in_group("tent_camp"):
							var tc := t as TentCamp
							if tc and tc.occupied() and not tc.torn:
								tc.tear(0.0)
					_player.take_damage(cfg.hit_damage, global_position, "siege_pack" if relentless else "mauler")
					Bestiary.note("mauler_hit")
					EventBus.screen_shake.emit(0.35)
					_voice("mauler_snarl", "shriek", 1.5, -2.0, 1.15, 40.0)
				elif not SoundBank.has_recording("mauler_swipe"):
					SoundBank.play_at(get_parent(), "gusts", global_position + Vector3(0, 1.3, 0), -10.0, 2.2)
			if _t >= 0.6:
				_start_retreat()
		State.RETREAT:
			var quiet := not relentless and not loud
			_move_toward(_route(_goal), cfg.flee_speed if quiet else cfg.retreat_speed, delta)
			if _flat(_goal - global_position).length() < 1.0 or _t > 5.0:
				if quiet:
					_enter(State.STALK)   # wieder verschwunden
				else:
					_start_circle()
		State.CIRCLE:
			# Halbkreis um dich herum, dann erneuter Angriff
			_circle_center = _player.global_position
			var step := cfg.retreat_speed * delta / maxf(cfg.circle_radius, 1.0)
			_circle_angle += step * _circle_dir
			_circle_left -= step
			var p := _circle_center + Vector3(cos(_circle_angle), 0, sin(_circle_angle)) * cfg.circle_radius
			_move_toward(p, cfg.retreat_speed, delta)
			if _rng.randf() < delta * 0.5:
				_voice("mauler_snarl", "click", 1.5, -8.0, 0.8, 25.0)
			if _circle_left <= 0.0 or _t > 12.0:
				_enter(State.CHARGE if reachable else State.PROWL)
		State.PROWL:
			# um das Versteck / die Hütte herumschleichen, nicht hinein
			_lost += delta
			if _no_way() and _player_reachable() and _break_in(delta):
				_keep_clear(delta)
				_update_camo(delta, dist)
				_animate(delta)
				return
			_smash = null
			var a := _life * 0.25
			var c := _player.global_position + Vector3(cos(a), 0, sin(a)) * (4.2 if ShepherdWagon.is_inside(_player.global_position) else 10.0)
			_move_toward(c, cfg.stalk_speed, delta)
			if _rng.randf() < delta * 0.3:
				_voice("mauler_snarl", "breath", 1.4, -8.0, 0.7, 30.0)
			if ShepherdWagon.is_inside(_player.global_position):
				# dicht um den Karren, ab und zu ein Schlag gegen die Bretter
				_bang_t -= delta
				if _bang_t <= 0.0 and dist < 6.0:
					_bang_t = _rng.randf_range(7.0, 18.0)
					SoundBank.play_at(get_parent(), "knock", global_position + Vector3(0, 1.2, 0), 4.0, _rng.randf_range(0.45, 0.65))
					EventBus.screen_shake.emit(0.12)
					EventBus.fear_spike.emit(0.35)
			if reachable:
				_lost = 0.0
				_enter(State.STALK)
			elif _lost > cfg.lose_time and not relentless:
				_enter(State.LEAVE)
		State.FLEE:
			if _flat(_goal - global_position).length() > 2.0:
				_move_toward(_route(_goal), cfg.flee_speed, delta)
			else:
				_speed_now = 0.0
				visible = false   # im Wald untergetaucht
			if _t >= _flee_until:
				if TimeManager.is_night() and _rng.randf() < cfg.return_chance and _life < cfg.hunt_time:
					place_near(_player.global_position)
					visible = true
					_enter(State.STALK)
				else:
					queue_free()
					return
		State.LEAVE:
			_move_toward(_goal, cfg.flee_speed * 0.8, delta)
			if _flat(_goal - global_position).length() < 2.0 or _t > 20.0:
				queue_free()
				return
	_keep_clear(delta)
	_update_camo(delta, dist)
	_animate(delta)


func _howl_far() -> void:
	if _player and is_inside_tree() and global_position.distance_to(_player.global_position) > 30.0 and _rng.randf() < (0.55 if relentless else cfg.howl_chance):
		SoundBank.play_rec(get_parent(), "mauler_howl_far", global_position + Vector3(0, 1.4, 0), 2.0, 160.0)


func _enter(s: State) -> void:
	if s == State.PROWL:
		Bestiary.note("mauler_prowled")
	if s == State.CHARGE:
		SoundBank.play_rec(get_parent(), "mauler_charge", global_position + Vector3(0, 1.3, 0), 2.0, 60.0)
	elif s == State.CIRCLE and state == State.RETREAT:
		# hechelt nach dem Angriff
		SoundBank.play_rec(get_parent(), "mauler_breath", global_position + Vector3(0, 1.2, 0), -2.0, 28.0)
	_clip = ""   # Clip neu starten (z. B. jeder Hieb von vorn)
	state = s
	_t = 0.0
	if s == State.LURK:
		_spotted = 0.0
		var pr := cfg.patience_after_hit if hits > 0 else cfg.patience
		_patience = _rng.randf_range(pr.x, pr.y)
		_breath_t = _rng.randf_range(1.5, 3.5)
	if s == State.LEAVE:
		_goal = _ground(global_position + _flat(global_position - _player.global_position).normalized() * 60.0)


func _start_retreat() -> void:
	_swing = 0.0
	var away := _flat(global_position - _player.global_position).normalized()
	if away == Vector3.ZERO:
		away = Vector3.FORWARD
	_goal = _ground(_player.global_position + away.rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * _rng.randf_range(cfg.retreat_distance.x, cfg.retreat_distance.y) * (1.0 if relentless or loud else 1.6))
	_enter(State.RETREAT)


func _start_circle() -> void:
	var rel := _flat(global_position - _player.global_position)
	_circle_angle = atan2(rel.z, rel.x)
	_circle_dir = 1.0 if _rng.randf() < 0.5 else -1.0
	_circle_left = deg_to_rad(_rng.randf_range(cfg.circle_degrees.x, cfg.circle_degrees.y))
	_enter(State.CIRCLE)


## Vertrieben: weg vom Licht (bzw. weg von dir), für eine Weile.
func _flee(why: String, from: Vector3 = Vector3.INF) -> void:
	var src := _player.global_position if from == Vector3.INF else from
	var away := _flat(global_position - src).normalized()
	if away == Vector3.ZERO:
		away = Vector3.BACK
	_goal = _ground(global_position + away * 45.0)
	_flee_until = _rng.randf_range(cfg.flee_time.x, cfg.flee_time.y)  # Sekunden
	_lit = 0.0
	_swing = 0.0
	_voice("mauler_roar", "recoil", 1.5, -3.0, 0.85, 50.0)
	if why == "led":
		Tasks.flag("mauler_repelled")
	_drop_find(why)
	_enter(State.FLEE)


## Vom Licht vertrieben lässt er etwas für die Forschung zurück (je einmal pro Tag):
## im LED-Kegel der Uhr reißt die schwarze Augenhaut ab, vor hellem Licht verliert er manchmal einen Reißzahn.
static var _film_day: int = -1
static var _tooth_day: int = -1


func _drop_find(why: String) -> void:
	var drops := AlienDrops.get_for(get_tree())
	if drops == null:
		return
	var at := _ground(global_position) + Vector3(0, 0.02, 0)
	if why == "led" and _film_day != TimeManager.day:
		_film_day = TimeManager.day
		drops.spawn("mauler_film", at)
	elif why == "bright" and _tooth_day != TimeManager.day and _rng.randf() < cfg.tooth_chance:
		_tooth_day = TimeManager.day
		drops.spawn("mauler_tooth", at)


## Morgengrauen (ThreatDirector): zieht ab und verschwindet spätestens nach 20 s.
func dawn() -> void:
	if has_meta("day_hunt"):
		remove_meta("day_hunt")
	if state != State.LEAVE:
		visible = true
		_enter(State.LEAVE)


func _day_hunt_ok() -> bool:
	# tagsüber nur, wenn er ausdrücklich für den Tag gerufen wurde (dichter Wald, weit weg)
	return has_meta("day_hunt")


# --- Wahrnehmung -----------------------------------------------------------------

## Trifft ihn gerade der LED-Kegel der Uhr (nicht das weiße Display)?
func _led_on_me(dist: float) -> bool:
	# Blendaufsatz (Forschung): die LED reicht weiter und streut breiter
	var lens := Inventory.count("glare_lens") > 0
	var reach := cfg.led_range * (float(Research.gadget("glare_lens", "led_range_factor", 1.6)) if lens else 1.0)
	var cone := cfg.led_cone * (float(Research.gadget("glare_lens", "led_cone_factor", 1.5)) if lens else 1.0)
	if dist > reach or not _player.light_shining() or _player.hands.screen_mode:
		return false
	var cam := _player.camera.global_transform
	var to := (global_position + Vector3(0, 1.3, 0)) - cam.origin
	if rad_to_deg((-cam.basis.z).angle_to(to.normalized())) > cone:
		return false
	return _clear_line()


## Helles Licht in der Nähe dieses Punktes? Gibt die Lichtquelle zurück (INF = keine).
func _bright_at(p: Vector3) -> Vector3:
	var r := cfg.bright_radius
	for c in get_tree().get_nodes_in_group("campfire"):
		if c.has_method("burning") and c.call("burning") and (c as Node3D).global_position.distance_to(p) < r:
			return (c as Node3D).global_position
	for s in get_tree().get_nodes_in_group("structure"):
		var st := s as Structure
		if st and st.type in ["motion_light", "strobe_light", "light_lure"] and (st.type == "light_lure" or st.is_lit()) and st.global_position.distance_to(p) < r:
			return st.global_position
	for l in get_tree().get_nodes_in_group("lamp"):
		var lamp := l as Node3D
		var light := lamp.get("light") as Light3D
		if light and light.visible and light.global_position.distance_to(p) < minf(r, 6.0) and not Cabin.is_inside(light.global_position):
			return light.global_position
	return Vector3.INF


func _player_reachable() -> bool:
	if relentless:
		# die Meute findet dich überall – außer in Hütte oder Schuppen
		var p0 := _player.global_position
		return not GameState.dead and not Cabin.is_inside(p0) and not Shed.is_inside(p0) and (not ShepherdWagon.is_inside(p0) or ShepherdWagon.door_open())
	if GameState.dead or not _player.detectable_from(global_position, cfg.cover_sniff_range):
		return false   # versteckt oder getarnt im Gebüsch – er schleicht nur herum
	var pp := _player.global_position
	if Cabin.is_inside(pp) or Shed.is_inside(pp) or (ShepherdWagon.is_inside(pp) and not ShepherdWagon.door_open()):
		return false
	for t in get_tree().get_nodes_in_group("tent_camp"):
		if t.has_method("occupied") and t.call("occupied"):
			return false
		# aufgerissenes Zelt: in dieser Nacht lässt er einen dort liegen (Zeltnacht tötet nicht)
		var tc := t as TentCamp
		if tc and tc.spared_until > TimeManager.get_total_hours() and tc.global_position.distance_to(pp) < 15.0:
			return false
	return _bright_at(pp) == Vector3.INF


func _player_sees(p: Vector3) -> bool:
	if _player == null:
		return false
	var cam := _player.camera.global_transform
	var to := (p + Vector3(0, 1.3, 0)) - cam.origin
	return rad_to_deg((-cam.basis.z).angle_to(to.normalized())) < 50.0 and to.length() < 40.0


## Sehen (Sichtbarkeit, Lehnen) und Hören sammeln Verdacht; Atem hört er aus der Nähe.
func _perceive(delta: float, dist: float, reachable: bool) -> void:
	if reachable:
		var range_m := Stealth.sight_range(_player.visibility, cfg.sight_factor)
		if dist < range_m:
			var part := Stealth.seen_part(get_world_3d(), global_position + Vector3(0, 1.5, 0), _player)
			awareness.see(delta, _player.global_position, part, dist, range_m)
		var br := Stealth.breath_radius(_player)
		if br > 0.0 and dist < br:
			awareness.hear_breath(delta, _player.global_position)
	var ch := awareness.tick(delta)
	if ch >= Awareness.Stage.SUSPECT and ch > awareness.prev_stage and state == State.STALK and (relentless or loud):
		_voice("mauler_snarl", "click", 1.5, -6.0, 0.7, 30.0)


func _on_noise(pos: Vector3, radius: float) -> void:
	if state in [State.STALK, State.LURK, State.PROWL, State.CIRCLE]:
		awareness.hear(pos, radius, pos.distance_to(global_position), cfg.hearing, clampf(radius / 8.0, 0.5, 1.6))


## Liegt etwas Festes zwischen ihm und dem Hieb? Im Schäferkarren zählt jedes Brett, sonst muss Brust UND Kopf verdeckt sein –
## durch Wände trifft er nicht (Christian 27.12., Technikhütte am Funkmast).
func _boards_between() -> bool:
	if _in_tent():
		return false   # Zeltplane hält keine Klaue auf
	var space := get_world_3d().direct_space_state
	var wagon := ShepherdWagon.is_inside(_player.global_position)
	for h: float in ([0.9] if wagon else [0.9, 1.5]):
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.6, 0), _player.global_position + Vector3(0, h, 0))
		q.exclude = [_player.get_rid()]
		if space.intersect_ray(q).is_empty():
			return false
	return true


# --- Wege um Wände (Christian 27.12.: „kommt optisch rein, aber er erreicht mich nicht“) -------------------------

func _in_tent() -> bool:
	for t in get_tree().get_nodes_in_group("tent_camp"):
		if (t as Node3D).global_position.distance_to(_player.global_position) < 3.0:
			return true
	return false


func _ray_free(a: Vector3, b: Vector3) -> bool:
	if Barrier.between(get_tree(), a, b, 0.3) != null:
		return false
	var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 1.08, 0), b + Vector3(0, 1.08, 0))   # knapp über dem Gartenzaun: über den springt er
	q.exclude = [_player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Kommt er geradeaus von a nach b? Zwei Strahlen nebeneinander, damit er nicht an Türpfosten hängen bleibt.
func _walk_free(a: Vector3, b: Vector3) -> bool:
	var d := _flat(b - a)
	if d.length() < 0.05:
		return true
	var s := d.normalized().cross(Vector3.UP) * 0.24
	return _ray_free(a + s, b + s) and _ray_free(a - s, b - s)


## Nächster Punkt auf dem Weg zu `goal`: geradeaus, wenn frei – sonst durch die Tür. Gibt es keinen Weg, merkt er sich das.
func _route(goal: Vector3) -> Vector3:
	var far := _flat(goal - global_position).length()
	if _flat(_player.global_position - global_position).length() > ROUTE_REACH or _in_tent():
		_path.clear()
		return goal
	var aim := _ground(goal)
	if goal.distance_to(_player.global_position) < 0.1:
		aim.y = goal.y
	if far > ROUTE_REACH:
		aim = _ground(global_position + _flat(goal - global_position).normalized() * 9.0)
	if _walk_free(global_position, aim):
		_path.clear()
		_search = {}
		return goal
	var now := Time.get_ticks_msec()
	if now >= _path_at and _search.is_empty():
		_path_at = now + 900 + _rng.randi() % 300
		_start_search(aim, goal.distance_to(_player.global_position) < 0.1)
	_advance_search()
	while not _path.is_empty():
		var near := _flat(_path[0] - global_position).length()
		# an Hausecken drückt ihn die Wand etwas vom Weg ab: dann genügt freie Sicht zum nächsten Punkt
		if near < 0.3 or (near < 0.75 and _path.size() > 1 and _ray_free(global_position, _path[1])):
			_path.remove_at(0)
		else:
			break
	if _path.is_empty():
		return goal
	for i in range(mini(_path.size(), 12) - 1, 0, -1):
		if _walk_free(global_position, _path[i]):
			_path = _path.slice(i)   # was dahinter liegt, ist geschafft
			break
	return _path[0]


func _no_way() -> bool:
	if _no_way_from == Vector3.INF:
		return false
	if Time.get_ticks_msec() > _no_way_until or _flat(_no_way_from - _player.global_position).length() > 1.2:
		_no_way_from = Vector3.INF
		return false
	return true


## Breitensuche auf einem feinen Raster vom Ziel zu ihm, in Häppchen über mehrere Bilder (kein Ruckler). Fertig = _path steht; leer = kein Weg.
var _search: Dictionary = {}
const SEARCH_USEC := 1500
const SEARCH_CELLS := 6000


func _start_search(to: Vector3, player_goal: bool) -> void:
	_search = {"to": to, "came": {Vector2i.ZERO: Vector2i.ZERO}, "at": {Vector2i.ZERO: to}, "open": [Vector2i.ZERO], "i": 0, "player": player_goal}


func _advance_search() -> void:
	if _search.is_empty():
		return
	var stop := Time.get_ticks_usec() + SEARCH_USEC
	var to: Vector3 = _search["to"]
	var came: Dictionary = _search["came"]
	var at: Dictionary = _search["at"]
	var open: Array = _search["open"]
	var i: int = _search["i"]
	var rel := _flat(global_position - to) / ROUTE_CELL
	var want := Vector2i(roundi(rel.x), roundi(rel.z))
	var limit := int(ROUTE_REACH / ROUTE_CELL) + 8
	# ist er inzwischen an einer schon untersuchten Stelle? (Er bewegt sich ja weiter)
	var found := Vector2i(9999, 9999)
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var c := want + Vector2i(dx, dy)
			if found.x == 9999 and at.has(c) and _ray_free(at[c], global_position):
				found = c
	while found.x == 9999 and i < open.size() and i < SEARCH_CELLS and Time.get_ticks_usec() < stop:
		var c: Vector2i = open[i]
		i += 1
		if absi(c.x - want.x) <= 1 and absi(c.y - want.y) <= 1 and _ray_free(at[c], global_position):
			found = c
			break
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if came.has(n) or absi(n.x) > limit or absi(n.y) > limit:
				continue
			var p := to + Vector3(n.x * ROUTE_CELL, 0, n.y * ROUTE_CELL)
			p.y = Terrain.height_at(p.x, p.z)
			if not _may_stand(p) or not _ray_free(at[c], p):
				continue
			came[n] = c
			at[n] = p
			open.append(n)
	_search["i"] = i
	if found.x != 9999:
		_path.clear()
		var k := found
		while true:
			_path.append(at[k])
			if k == Vector2i.ZERO:
				break
			k = came[k]
		_search = {}
	elif i >= open.size() or i >= SEARCH_CELLS:
		_path.clear()
		if bool(_search["player"]) and state in [State.STALK, State.CHARGE]:
			_no_way_from = _player.global_position
			_no_way_until = Time.get_ticks_msec() + 20000
		_search = {}


static func _may_stand(p: Vector3) -> bool:
	return not Cabin.is_inside(p) and not Shed.is_inside(p) and not Cabin.blocks_ground(p, 0.2)


## Hält Schultern, Arme und Kopf aus den Wänden: rückt weg, wenn seitlich oder vorn zu wenig Platz ist. In einer Türöffnung drücken
## beide Seiten gleich stark – er steht dann mitten darin.
func _keep_clear(delta: float) -> void:
	if not visible or _flat(_player.global_position - global_position).length() > 45.0:
		return
	if state in [State.CHARGE, State.STRIKE] and (_in_tent() or ShepherdWagon.is_inside(_player.global_position)):
		return
	var space := get_world_3d().direct_space_state
	var push := Vector3.ZERO
	var f := Vector3(sin(rotation.y), 0, cos(rotation.y))
	var s := Vector3(f.z, 0, -f.x)
	for r: Array in [[f, BODY_FRONT], [s, BODY_SIDE], [-s, BODY_SIDE], [(f + s).normalized(), 1.15], [(f - s).normalized(), 1.15]]:
		var d: Vector3 = r[0]
		var want: float = float(r[1]) * (0.5 if not _path.is_empty() else 1.0)   # auf dem Weg um Ecken und durch Türen macht er sich schmal
		var from := global_position + Vector3(0, 1.1, 0)
		var q := PhysicsRayQueryParameters3D.create(from, from + d * want)
		q.exclude = [_player.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			push -= d * (want - from.distance_to(hit["position"]))
	if push.length() < 0.03:
		return
	var p := global_position + push.limit_length(maxf(_speed_now, 2.5) * 0.8 * delta)
	if _may_stand(p):
		global_position = _ground(p)


func _clear_line() -> bool:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.4, 0), _player.global_position + Vector3(0, 1.4, 0))
	q.exclude = [_player.get_rid()]
	var hit := space.intersect_ray(q)
	return hit.is_empty()


## Eigene Stimme (Sound_Paket_III); fehlt die Aufnahme, klingt er wie bisher nach der Kreatur.
func _voice(id: String, fallback: String, height: float, db: float, pitch: float, max_d: float) -> void:
	var pos := global_position + Vector3(0, height, 0)
	# Maul geht zur Stimme auf: Schrei weit, Knurren halb
	var roar := id == "mauler_roar"
	_jaw_voice_open = cfg.jaw_open_roar if roar else cfg.jaw_open_snarl
	_jaw_voice_until = Time.get_ticks_msec() + (1300 if roar else 700)
	if not SoundBank.play_rec(get_parent(), id, pos, db, max_d):
		CreatureSounds.play(self, fallback, pos, db, pitch, max_d)


## Warnzeichen beim Heranschleichen: Äste knacken, Hecheln, leises Klicken.
func _cues(delta: float, dist: float) -> void:
	_cue_t -= delta
	if _cue_t > 0.0:
		return
	_cue_t = _rng.randf_range(cfg.cue_interval.x, cfg.cue_interval.y) * (0.6 if dist < 30.0 else 1.0)
	if not relentless and not loud:
		# fast lautlos: nur selten knackt ein Ast, wie überall im Wald
		_cue_t *= 3.0
		if _speed_now > 0.5 and _rng.randf() < 0.5:
			SoundBank.play_at(get_parent(), "twig", global_position + Vector3(0, 0.3, 0), -5.0, _rng.randf_range(0.8, 1.0))
		return
	match _rng.randi() % 3:
		0: SoundBank.play_at(get_parent(), "twig", global_position + Vector3(0, 0.3, 0), 0.0, _rng.randf_range(0.7, 0.9))
		1: _voice("mauler_snarl", "breath", 1.4, -6.0, 0.72, 40.0)
		2: _voice("mauler_snarl", "click", 1.5, -10.0, 0.75, 30.0)


# --- Bewegung -----------------------------------------------------------------

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)


func _face(p: Vector3, delta: float, rate: float = 5.0) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() < 0.01:
		return
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), clampf(delta * rate, 0.0, 1.0))


var _garden: Garden
var _fence_pause := 0.0
var _smash: Structure            ## daran arbeitet er sich gerade ab
var _smash_t := 0.0


func in_rush() -> bool:
	return state == State.CHARGE


## Über den Gartenzaun: kommt kurz aus dem Tritt (YardWatch)
func on_fence() -> void:
	_fence_pause = 0.7 if state == State.CHARGE else 0.35


## Bärenfalle: er reißt sich los und verschwindet
func on_trap(at: Vector3) -> void:
	_flee("trap", at)


## Hat man sich eingemauert, bricht er durch: Holz schnell, Stein langsam, an Spießen tut er sich weh und lässt ab.
func _break_in(delta: float) -> bool:
	if not is_instance_valid(_smash):
		_smash = Barrier.between(get_tree(), _ground(global_position), _ground(_player.global_position), 0.0)
		_smash_t = 0.6
	if _smash == null or _flat(_smash.global_position - global_position).length() > 14.0:
		_smash = null
		return false
	var l := _smash.to_local(global_position)
	var gap := maxf(absf(l.x) - _smash.size.x * 0.5, absf(l.z) - _smash.size.z * 0.5)
	if gap > 1.5:
		_move_toward(_smash.global_position, cfg.stalk_speed * 1.6, delta)
		return true
	_face(_smash.global_position, delta, 8.0)
	_speed_now = 0.0
	_swing = clampf(1.0 - _smash_t / 0.35, 0.0, 1.0)
	_smash_t -= delta
	if _smash_t > 0.0:
		return true
	_smash_t = _rng.randf_range(cfg.smash_interval.x, cfg.smash_interval.y)
	var hurt := _smash.hurts()
	var from := _smash.global_position
	SoundBank.play_rec(get_parent(), "mauler_swipe", global_position + Vector3(0, 1.3, 0), 0.0, 35.0)
	if hurt:
		_smash.bloody()
	_smash.receive_hit(cfg.smash_damage)
	_lost = 0.0
	if hurt:
		_smash = null
		_flee("spikes", from)
	elif not is_instance_valid(_smash) or _smash.is_queued_for_deletion():
		_smash = null
		_no_way_from = Vector3.INF   # jetzt ist der Weg frei
	return true


## Läuft auf ein Ziel zu, weicht Bäumen und Wänden aus und betritt nie Hütte oder Schuppen.
func _move_toward(goal: Vector3, speed: float, delta: float) -> void:
	if _fence_pause > 0.0:
		_fence_pause -= delta
		speed *= 0.25
	var to := _flat(goal - global_position)
	if to.length() < 0.2:
		_speed_now = 0.0
		return
	var dir := to.normalized()
	var space := get_world_3d().direct_space_state
	var chosen := Vector3.ZERO
	for ang: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
		var d := dir.rotated(Vector3.UP, ang)
		var foot := _ground(global_position)
		var from := foot + Vector3(0, 1.08, 0)
		# nicht weiter tasten, als er gehen will (Wegpunkt in einer Tür, Wand gleich dahinter)
		var q := PhysicsRayQueryParameters3D.create(from, from + d * minf(1.3, to.length() + 0.25))
		q.exclude = [_player.get_rid()]
		var next := global_position + d * maxf(speed * delta, 0.05) * 6.0
		if space.intersect_ray(q).is_empty() and Barrier.between(get_tree(), foot, foot + d * minf(1.0, to.length()), 0.3) == null and not Cabin.is_inside(next) and not Shed.is_inside(next) and not Cabin.blocks_ground(next, 0.2):
			chosen = d
			break
	if chosen == Vector3.ZERO:
		_speed_now = 0.0
		return
	var p := global_position + chosen * speed * delta
	p.y = Terrain.height_at(p.x, p.z)
	if _garden == null:
		_garden = Garden.current(get_tree())
	if _garden:
		p.y += _garden.rail_lift(p)   # setzt über die Stangen
	global_position = p
	_speed_now = speed
	_face(global_position + chosen, delta, 8.0)


# --- Bewegung der Glieder -----------------------------------------------------------

func _animate(_delta: float) -> void:
	_update_jaw(_delta)
	# Bewegungen aus der Modelldatei, passend zu Zustand und Tempo
	var v := _speed_now
	match state:
		State.WARN:
			_play("Idle Shield", 0.2 if relentless or loud else 0.6)        # aufgerichtet, Arme breit – dazu der Schrei
		State.STRIKE:
			_play("Overhand Throw", 0.08, 2.4)   # weit ausholender Hieb (Treffer bei 0,28 s)
		State.RETREAT:
			if relentless or loud:
				_play("Walk Backward", 0.2, clampf(v / CLIP_SPEED["Walk Backward"], 0.6, 2.0))
			else:   # reißt sich los und ist weg
				_play("Sprint", 0.15, clampf(v / CLIP_SPEED["Sprint"], 0.7, 1.6))
		_:
			if v < 0.25:
				_play("Crouch Idle" if state in [State.STALK, State.LURK, State.PROWL] else "Idle", 0.35)
			elif state in [State.STALK, State.PROWL, State.CIRCLE] and v < 3.0:
				_play("Crouch Forward", 0.3, clampf(v / CLIP_SPEED["Crouch Forward"], 0.6, 2.0))
			elif v < 4.0:
				_play("Walk", 0.3, clampf(v / CLIP_SPEED["Walk"], 0.6, 1.8))
			else:
				_play("Sprint", 0.2, clampf(v / CLIP_SPEED["Sprint"], 0.7, 1.6))


## Kamerablitz (PhotoCamera): helles Licht – er flieht wie vor dem LED-Kegel (zählt als „Licht“, nicht als LED).
func on_camera_flash(from: Vector3) -> void:
	if state in [State.FLEE, State.LEAVE]:
		return
	Bestiary.note("mauler_repelled")
	_flee("light", from)
