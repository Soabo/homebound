class_name Manipulator
extends Node3D
## Der Manipulator (Phase 8, GDD 9.3): eine sehr große, dünne Gestalt am Waldrand.
## Er greift nicht an – er lockt. Er ahmt Geräusche nach: Spieluhr, Klopfen, menschliche Schritte,
## sogar dein eigenes Atmen. Kommt der Spieler draußen zu nah, ist er weg – und die Kreatur
## steht hinter einem. Wer drinnen bleibt, hört ihn nach einer Weile verschwinden.
## Zu sehen ist er nur kurz: im Lichtkegel oder ganz aus der Nähe.
## Unberechenbar: Er wechselt ungesehen die Stelle, kommt manchmal Stück für Stück näher, schweigt
## manchmal lange, und er ahmt Geräusche deines eigenen Hauses nach (Tür, Lichtschalter, Holzhacken …).

## Werte (Abstände, Zeiten, Lock-Geräusche) in data/creatures/manipulator.tres
var _presence: AudioStreamPlayer3D
var cfg: ManipulatorConfig = ManipulatorConfig.get_default()

var _t: float = 0.0
var _lure_timer: float = 4.0
var _model: Node3D
var _seen: bool = false
var _eye: StandardMaterial3D
var _player: Player
var _gone: bool = false
var _lifetime: float = 100.0
var _move_timer: float = 25.0
var _approach: bool = false
var _silent_until: float = 0.0
var _last_lure: String = ""
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("manipulator")
	_player = get_tree().get_first_node_in_group("player") as Player
	_rng.randomize()
	_lifetime = _rng.randf_range(cfg.lifetime.x, cfg.lifetime.y)
	_approach = _rng.randf() < cfg.approach_chance
	# manchmal steht er erst lange still da, bevor er anfängt
	_silent_until = _rng.randf_range(cfg.silent_start.x, cfg.silent_start.y) if _rng.randf() < cfg.silent_start_chance else 0.0
	# eigener Grundton (Soundpack 20.12.): sehr leise, nur aus der Nähe – wird mit der Nähe lauter
	_presence = SoundBank.attach_loop(self, "manipulator_presence", -10.0, 20.0, 1.0)
	_lure_timer = _rng.randf_range(cfg.first_lure_after.x, cfg.first_lure_after.y)
	_move_timer = _rng.randf_range(cfg.relocate_interval.x, cfg.relocate_interval.y)
	_place(_rng.randf() * TAU, _rng.randf_range(cfg.distance.x, cfg.distance.y))
	_build_model()
	get_tree().call_group("nature_ambience", "silence_for", _lifetime)


func _place(angle: float, dist: float) -> void:
	global_position = Creature._ground(Vector3(cos(angle) * dist, 0, sin(angle) * dist))
	look_at(Vector3(0, global_position.y, 0), Vector3.UP)


## Ungesehen an eine andere Stelle wechseln – beim Annähern jedes Mal ein Stück näher.
func _relocate() -> void:
	# ungesehener Ortswechsel: am alten Platz ein kurzes Verrutschen, am neuen sein Knöchel-Klicken
	SoundBank.play_rec(get_parent(), "manipulator_shift", global_position + Vector3(0, 1.6, 0), -6.0, 30.0)
	_click_soon.call_deferred()
	var a := atan2(global_position.z, global_position.x) + _rng.randf_range(0.6, 1.6) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var d := Vector2(global_position.x, global_position.z).length()
	d = maxf(d - _rng.randf_range(cfg.approach_step.x, cfg.approach_step.y), cfg.approach_min_distance) if _approach else _rng.randf_range(cfg.distance.x, cfg.distance.y)
	_place(a, d)


const MODEL_PATH := "res://assets/models/manipulator/manipulator.glb"
const FILE_HEIGHT := 1.0                               ## Größe in der Datei (Fußsohle bis Scheitel)
const FILE_HEAD := Vector3(0.002, 0.893, 0.018)        ## Kopfknochen in der Datei
const FILE_EYES := [Vector3(-0.022, 0.928, 0.074), Vector3(0.022, 0.928, 0.074)]   ## Augen (Datei)
static var _scene: PackedScene
var _anim: AnimationPlayer
var _lure_pose_t := 0.0


## Christians geriggtes Modell (09.12.2026): bleich, dürr, Fühler am Rücken. Leuchtet ganz schwach von sich aus –
## ein blasser Umriss in der Dunkelheit; die Augen glimmen, im Licht der Uhr heller.
func _build_model() -> void:
	_eye = BuildKit.emissive_mat(Color(0.95, 0.9, 0.75), 0.0)
	if _scene == null and ResourceLoader.exists(MODEL_PATH):
		_scene = load(MODEL_PATH) as PackedScene
	if _scene == null:
		_build_model_built()
		return
	_model = _scene.instantiate() as Node3D
	_model.name = "Model"
	var sc := cfg.model_height / FILE_HEIGHT
	_model.scale = Vector3.ONE * sc
	_model.rotation_degrees.y = 180.0   # Gesicht der Datei (+z) zur Hütte (look_at in _place richtet -z dorthin)
	add_child(_model)
	for mi in _model.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		var base := g.mesh.surface_get_material(0) as StandardMaterial3D
		if base:
			var m := base.duplicate() as StandardMaterial3D
			m.emission_enabled = true
			m.emission = Color(0.42, 0.5, 0.46)
			m.emission_texture = base.albedo_texture
			m.emission_energy_multiplier = cfg.glow_energy
			m.rim_enabled = true
			m.rim = 0.4
			m.rim_tint = 0.2
			g.material_override = m
	var sks := _model.find_children("*", "Skeleton3D", true, false)
	if sks.size() > 0:
		var sk := sks[0] as Skeleton3D
		var att := BoneAttachment3D.new()
		att.bone_name = "mixamorigHead"
		sk.add_child(att)
		var hb := sk.get_bone_global_rest(sk.find_bone("mixamorigHead")).basis
		for e: Vector3 in FILE_EYES:
			BuildKit.sphere(att, 0.008, hb.inverse() * (e - FILE_HEAD), _eye, Vector3(1.0, 1.6, 0.6), 8)
	var aps := _model.find_children("*", "AnimationPlayer", true, false)
	if aps.size() > 0:
		_anim = aps[0] as AnimationPlayer
		for c: String in [cfg.clip_idle, cfg.clip_lure]:
			if _anim.has_animation(c):
				_anim.get_animation(c).loop_mode = Animation.LOOP_LINEAR
		_pose(cfg.clip_idle)
		_anim.seek(_rng.randf() * maxf(_anim.current_animation_length, 0.1), true)
	_model.visible = false


func _pose(clip: String) -> void:
	if _anim and _anim.has_animation(clip) and _anim.current_animation != clip:
		_anim.play(clip, 0.6)


## Die frühere, aus Teilen gebaute Gestalt (Rückfall ohne Modelldatei).
func _build_model_built() -> void:
	_model = Node3D.new()
	add_child(_model)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.03, 0.03, 0.035)
	dark.roughness = 0.9
	dark.rim_enabled = true
	dark.rim = 0.4
	dark.rim_tint = 0.2
	# leuchtet ganz schwach von sich aus – ein blasser Umriss in der Dunkelheit
	dark.emission_enabled = true
	dark.emission = Color(0.42, 0.5, 0.46)
	dark.emission_energy_multiplier = cfg.glow_energy
	# sehr lange Beine, schmaler Rumpf leicht gebeugt, Arme bis unter die Knie
	for s: float in [-1.0, 1.0]:
		BuildKit.cylinder(_model, 0.05, 1.6, Vector3(s * 0.1, 0.8, 0), dark, false, Vector3.ZERO, 0.035, 6)
		BuildKit.cylinder(_model, 0.035, 1.9, Vector3(s * 0.27, 1.55, -0.05), dark, false, Vector3(-4, 0, s * 4), 0.02, 6)
		BuildKit.cylinder(_model, 0.012, 0.25, Vector3(s * 0.33, 0.48, -0.06), dark, false, Vector3(0, 0, s * 8), 0.004, 4)
	BuildKit.lathe(_model, PackedVector2Array([Vector2(0.0, 1.55), Vector2(0.12, 1.6), Vector2(0.09, 2.0), Vector2(0.17, 2.4), Vector2(0.06, 2.55), Vector2(0.0, 2.56)]),
			Vector3.ZERO, dark, 8, Vector3(-6, 0, 0))
	BuildKit.cylinder(_model, 0.03, 0.22, Vector3(0, 2.65, -0.05), dark, false, Vector3(-10, 0, 0), -1.0, 6)
	BuildKit.sphere(_model, 0.11, Vector3(0, 2.86, -0.07), dark, Vector3(0.85, 1.35, 0.9), 10)
	# senkrechter, schwach leuchtender Schlitz statt Gesicht
	_eye = BuildKit.emissive_mat(Color(0.95, 0.9, 0.75), 0.0)
	BuildKit.box(_model, Vector3(0.012, 0.13, 0.01), Vector3(0, 2.87, 0.025), _eye, false)
	_model.visible = false


func _process(delta: float) -> void:
	if _gone:
		return
	_t += delta
	if _lure_pose_t > 0.0:
		_lure_pose_t -= delta
		if _lure_pose_t <= 0.0:
			_pose(cfg.clip_idle)
	# Christian 17.12.: stand um halb neun noch am Waldrand – bei Tag ist er weg (auch wenn er gerade angesehen wird)
	if _t > _lifetime or (not TimeManager.is_night() and _t > 2.0):
		_vanish(false)
		return
	_update_visibility()
	_move_timer -= delta
	if _move_timer <= 0.0 and not _seen:
		_move_timer = _rng.randf_range(cfg.relocate_interval.x, cfg.relocate_interval.y)
		_relocate()
	_lure_timer -= delta
	if _lure_timer <= 0.0 and _t > _silent_until:
		_lure_timer = _rng.randf_range(cfg.lure_interval.x, cfg.lure_interval.y)
		_lure()
		# ab und zu zwei Geräusche kurz hintereinander
		if _rng.randf() < cfg.double_lure_chance:
			_lure_timer = _rng.randf_range(1.5, 3.0)
	# zu nah draußen: Falle schnappt zu
	if _player and not GameState.dead:
		var p := _player.global_position
		var outside := not Cabin.is_inside(p) and not Shed.is_inside(p) and not ShepherdWagon.is_inside(p)
		if outside and p.distance_to(global_position) < cfg.vanish_distance:
			_vanish(true)


## Nur im Lichtkegel der Uhr oder aus der Nähe sichtbar – meist ein flüchtiger Schatten.
func _update_visibility() -> void:
	if _player == null:
		return
	var cam := _player.camera.global_transform
	var to := (global_position + Vector3(0, 2.0, 0)) - cam.origin
	var d := to.length()
	var lit := _player.light_shining() and d < cfg.flashlight_distance and (-cam.basis.z).dot(to.normalized()) > 0.93
	# "gesehen" (für den Ortswechsel): angeleuchtet, nah oder man schaut gerade in seine Richtung
	_seen = lit or d < cfg.visible_distance or (d < cfg.glow_distance and (-cam.basis.z).dot(to.normalized()) > 0.75)
	_model.visible = lit or d < cfg.glow_distance
	if _seen and _model.visible and (-cam.basis.z).dot(to.normalized()) > 0.85:
		Bestiary.note("manipulator_seen")
	_eye.emission_energy_multiplier = 2.5 if lit else 1.0


func _lure() -> void:
	Bestiary.note("manipulator_heard")
	_pose(cfg.clip_lure)
	_lure_pose_t = cfg.lure_pose_seconds
	var at := global_position + Vector3(0, 1.5, 0)
	var scene := get_parent()
	var lures := cfg.lures
	if lures.is_empty():
		return
	var kind: String = lures[_rng.randi() % lures.size()]
	if kind == _last_lure and lures.size() > 1:
		kind = lures[(lures.find(kind) + 1 + _rng.randi() % (lures.size() - 1)) % lures.size()]
	_last_lure = kind
	_listen(at)
	match kind:
		"music_box":
			SoundBank.play_at(scene, "music_box", at, 0.0, 1.0, cfg.lure_unit_size)
		"knock":
			SoundBank.play_at(scene, "knock", at, 2.0, 1.0, cfg.lure_unit_size)
		"steps":
			# menschliche Schritte im Laub
			for i in _rng.randi_range(3, 7):
				get_tree().create_timer(i * 0.5).timeout.connect(func() -> void:
					if is_instance_valid(self):
						Footsteps.play(scene, global_position, "walk", 8.0))
		"breath":
			# ahmt dein eigenes Atmen nach – aus dem Wald
			var p := AudioStreamPlayer3D.new()
			p.stream = PlayerSounds.pick("breath")
			p.volume_db = 0.0
			p.unit_size = cfg.lure_unit_size
			p.max_distance = 90.0
			scene.add_child(p)
			p.global_position = at
			p.play(randf() * 2.0)
			get_tree().create_timer(3.5).timeout.connect(p.queue_free)
		"radio":
			SoundBank.play_at(scene, "radio", at, -2.0, 1.0, cfg.lure_unit_size)
		_:
			# Geräusche aus deinem eigenen Haus – nur kommen sie aus dem Wald
			SoundBank.play_at(scene, kind, at, 2.0, 1.0, cfg.lure_unit_size)


## Forschung 2.0: Diktiergerät schneidet mit, Stimmfilter verrät die falsche Stimme.
static var last_call_msec: int = -100000
static var last_call_pos: Vector3 = Vector3.ZERO


func _listen(at: Vector3) -> void:
	if _player == null:
		return
	var d := _player.global_position.distance_to(at)
	# Für das Diktiergerät: wann und wo zuletzt gerufen wurde (aufgenommen wird nur, wenn man es in der Hand hält
	# und Linksklick gedrückt hält – PlayerHands.recording)
	last_call_msec = Time.get_ticks_msec()
	last_call_pos = at
	if Inventory.count("voice_filter") > 0 and d < float(Research.gadget("voice_filter", "range", 70.0)):
		EventBus.notify("Der Stimmfilter knistert: Das war kein echtes Geräusch.", 3.0)
		SoundBank.play_ui(self, "static", -14.0, 1.8)


func _click_soon() -> void:
	if is_inside_tree() and _rng.randf() < 0.6:
		SoundBank.play_rec(get_parent(), "manipulator_click", global_position + Vector3(0, 2.2, 0), -6.0, 35.0)


func _vanish(ambush: bool) -> void:
	_gone = true
	_model.visible = false
	if _presence:
		_presence.stop()
	# ertappt (Falle schnappt zu) klingt anders als stilles Verschwinden
	if not SoundBank.play_rec(get_parent(), "manipulator_caught" if ambush else "manipulator_click", global_position + Vector3(0, 2.2, 0), 0.0 if ambush else -4.0, 40.0):
		CreatureSounds.play_phrase(get_parent(), "click", global_position + Vector3(0, 2.5, 0), -4.0, 1.5)
	if ambush and _player:
		# hinter dem Spieler, Richtung Haus abgeschnitten
		var back := _player.global_transform.basis.z
		back.y = 0.0
		ThreatDirector.spawn_ambush(_player.global_position + back.normalized() * 11.0)
	get_tree().create_timer(2.0).timeout.connect(queue_free)
