class_name ScurrierModel
extends RefCounted
## Christians Huscher-Modell (20.12.2026): `assets/models/scurrier/scurrier.glb`, 40 000 Dreiecke, Vierbeiner-Skelett
## („Authored_*“, Füße/Hände hängen an eigenen Wurzelknochen IK…), Gesicht +z, 1,74 m hoch in der Datei, mit Textur.
## Die Datei bringt EINE Bewegung mit („Gallop_Jump“, 1,75 s, auf der Stelle: ein Satz mit hohem Sprung).
## Daraus schneidet `library()` einmal alle Bewegungen, die der Huscher braucht:
##   run    – der ganze Satz als Schleife, Sprunghöhe gestaucht (flacher, schneller Galopp)
##   lurk   – geduckt auf allen Vieren, atmet, der Kopf ruckt von Seite zu Seite (horcht)
##   scratch– vorn aufgerichtet, die Hände fahren schnell auf und ab (an Tür/Fenster)
##   pounce – tief ducken und Sprung nach vorn (Angriff), einmal
## Werte (Höhe, Stauchung, Zeiten) stehen in ScurrierConfig „Modell“.

const PATH := "res://assets/models/scurrier/scurrier.glb"
const FILE_HEIGHT := 1.74
const SOURCE_CLIP := "Alpaca · Gallop_Jump"
## Wurzelknochen, die beim Sprung gemeinsam steigen
const ROOTS := ["Authored_Body", "Authored_IKFrontLegL", "Authored_IKFrontLegR", "Authored_IKBackLegL", "Authored_IKBackLegR"]
const BODY := "Authored_Body"
const HEAD_CHAIN := ["Authored_Neck2", "Authored_Neck3", "Authored_Head"]
## Zeitpunkte in der Quelle
const T_CROUCH := 1.5      # alle vier am Boden, tief
const T_REAR_A := 0.47     # vorn hoch
const T_REAR_B := 0.56
const T_POUNCE_A := 0.2
const T_POUNCE_B := 0.95

static var _scene: PackedScene
static var _lib: AnimationLibrary
static var _base_y: float = 0.61
static var _foot_y: float = 0.34


static func available() -> bool:
	return ResourceLoader.exists(PATH)


## Baut das Modell unter `holder`. Rückgabe: {model, anim (AnimationPlayer), skeleton} – leer, wenn die Datei fehlt.
static func build(holder: Node3D, cfg: ScurrierConfig) -> Dictionary:
	if _scene == null and available():
		_scene = load(PATH) as PackedScene
	if _scene == null:
		return {}
	var model := _scene.instantiate() as Node3D
	model.name = "Model"
	model.scale = Vector3.ONE * (cfg.model_height / FILE_HEIGHT)
	holder.add_child(model)
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.extra_cull_margin = 2.0   # Sprung und Aufrichten verlassen den Kasten der Ruhehaltung
		var base := mi.mesh.surface_get_material(0) as StandardMaterial3D
		if base:
			var m := base.duplicate() as StandardMaterial3D
			m.metallic = 0.0
			m.metallic_texture = null
			m.roughness = cfg.skin_roughness
			m.rim_enabled = true
			m.rim = 0.35
			m.rim_tint = 0.3
			mi.material_override = m
	for n in model.find_children("*", "PhysicalBoneSimulator3D", true, false):
		n.queue_free()
	var aps := model.find_children("*", "AnimationPlayer", true, false)
	var sks := model.find_children("*", "Skeleton3D", true, false)
	if aps.is_empty() or sks.is_empty():
		return {"model": model}
	var ap := aps[0] as AnimationPlayer
	var lib := library(ap, sks[0] as Skeleton3D, cfg)
	if lib and not ap.has_animation_library("h"):
		ap.add_animation_library("h", lib)
	ap.playback_default_blend_time = 0.12
	return {"model": model, "anim": ap, "skeleton": sks[0]}


static func clip_length(clip: String) -> float:
	return _lib.get_animation(clip).length if _lib and _lib.has_animation(clip) else 1.75


## Alle Spuren der Quelle zu einem Zeitpunkt abtasten und als Schlüssel bei `at` in `dst` schreiben.
static func _key(src: Animation, dst: Animation, t: float, at: float, lift: float) -> void:
	var d := 0.0
	if lift < 1.0:
		var bt := _track(src, BODY)
		if bt >= 0:
			d = (1.0 - lift) * maxf(src.position_track_interpolate(bt, t).y - _base_y, 0.0)
	for i in src.get_track_count():
		match src.track_get_type(i):
			Animation.TYPE_POSITION_3D:
				var p := src.position_track_interpolate(i, t)
				var bone := String(src.track_get_path(i)).get_slice(":", 1)
				if d > 0.0 and bone in ROOTS:
					# Füße, die am Boden stehen, bleiben am Boden
					p.y = p.y - d if bone == BODY else maxf(p.y - d, minf(p.y, _foot_y))
				dst.position_track_insert_key(i, at, p)
			Animation.TYPE_ROTATION_3D:
				dst.rotation_track_insert_key(i, at, src.rotation_track_interpolate(i, t))
			Animation.TYPE_SCALE_3D:
				dst.scale_track_insert_key(i, at, src.scale_track_interpolate(i, t))


static func _track(a: Animation, bone: String) -> int:
	for i in a.get_track_count():
		if a.track_get_type(i) == Animation.TYPE_POSITION_3D and String(a.track_get_path(i)).ends_with(":" + bone):
			return i
	return -1


static func _rot_track(a: Animation, bone: String) -> int:
	for i in a.get_track_count():
		if a.track_get_type(i) == Animation.TYPE_ROTATION_3D and String(a.track_get_path(i)).ends_with(":" + bone):
			return i
	return -1


static func _empty_like(src: Animation, length: float, loop: bool) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for i in src.get_track_count():
		var t := a.add_track(src.track_get_type(i))
		a.track_set_path(t, src.track_get_path(i))
		a.track_set_interpolation_type(t, Animation.INTERPOLATION_LINEAR)
	return a


static func library(ap: AnimationPlayer, sk: Skeleton3D, cfg: ScurrierConfig) -> AnimationLibrary:
	if _lib != null:
		return _lib
	if not ap.has_animation(SOURCE_CLIP):
		return null
	var src := ap.get_animation(SOURCE_CLIP)
	var bt := _track(src, BODY)
	if bt >= 0:
		_base_y = src.position_track_interpolate(bt, 0.0).y
	_lib = AnimationLibrary.new()
	# --- run: ganzer Satz, Sprung gestaucht
	var run := _empty_like(src, src.length, true)
	var n := int(src.length * 30.0)
	for k in n:
		_key(src, run, src.length * k / float(n), src.length * k / float(n), cfg.run_lift)
	_lib.add_animation("run", run)
	# --- lurk: geduckt, atmet, Kopf ruckt
	var lurk_len := cfg.lurk_seconds
	var lurk := _empty_like(src, lurk_len, true)
	var steps := 16
	for k in steps:
		var u := k / float(steps)
		# winziges Pendeln um die Duck-Haltung = Atmen
		_key(src, lurk, T_CROUCH + sin(u * TAU) * 0.035, lurk_len * u, 1.0)
	_head_snaps(src, lurk, sk, lurk_len, cfg.lurk_head_deg)
	_lib.add_animation("lurk", lurk)
	# --- scratch: vorn hoch, schnelles Auf und Ab
	var sc_len := 0.24
	var scratch := _empty_like(src, sc_len, true)
	_key(src, scratch, T_REAR_A, 0.0, 1.0)
	_key(src, scratch, T_REAR_B, sc_len * 0.5, 1.0)
	_lib.add_animation("scratch", scratch)
	# --- pounce: ducken, Sprung
	var po_len := cfg.pounce_seconds
	var pounce := _empty_like(src, po_len, false)
	var pn := 14
	for k in pn + 1:
		var u := k / float(pn)
		_key(src, pounce, lerpf(T_POUNCE_A, T_POUNCE_B, u), po_len * u, cfg.pounce_lift)
	_lib.add_animation("pounce", pounce)
	return _lib


## Kopf ruckt nach links, hält, ruckt nach rechts, hält (Drehung um die Hochachse der Welt, verteilt auf Hals und Kopf).
static func _head_snaps(src: Animation, dst: Animation, sk: Skeleton3D, length: float, deg: float) -> void:
	# Ausrichtung der Elternknochen in der Duck-Haltung bestimmen: Kette von der Wurzel her aufmultiplizieren
	var yaw_keys := [[0.0, 0.0], [0.18, 0.0], [0.21, 1.0], [0.47, 1.0], [0.5, -1.0], [0.72, -1.0], [0.76, 0.2], [0.97, 0.2], [1.0, 0.0]]
	for bone: String in HEAD_CHAIN:
		var ti := _rot_track(dst, bone)
		var bi := sk.find_bone(bone)
		if ti < 0 or bi < 0:
			continue
		# Weltdrehung des Elternknochens in der Haltung
		var pb := Basis()
		var chain: Array[int] = []
		var p := sk.get_bone_parent(bi)
		while p >= 0:
			chain.push_front(p)
			p = sk.get_bone_parent(p)
		for c in chain:
			var rt := _rot_track(src, sk.get_bone_name(c))
			pb = pb * Basis(src.rotation_track_interpolate(rt, T_CROUCH) if rt >= 0 else sk.get_bone_rest(c).basis.get_rotation_quaternion())
		var local := src.rotation_track_interpolate(_rot_track(src, bone), T_CROUCH)
		# vorhandene Schlüssel dieser Spur ersetzen
		while dst.track_get_key_count(ti) > 0:
			dst.track_remove_key(ti, 0)
		var share := deg_to_rad(deg) / float(HEAD_CHAIN.size())
		for yk: Array in yaw_keys:
			var world_yaw := Basis(Vector3.UP, share * float(yk[1]))
			var q := (pb.inverse() * world_yaw * pb).get_rotation_quaternion() * local
			dst.rotation_track_insert_key(ti, length * float(yk[0]), q)
