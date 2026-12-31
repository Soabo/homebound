class_name GlassStalker
extends Node3D
## Der Gläserne (Christian 25.12.2026): ein Wesen aus klarem Glas, das man selbst in der letzten Glashütte freigelassen hat. Er hat einen
## Körper, aber man sieht nur, was hinter ihm liegt. Er schleicht lange nach und rennt los, wenn man ihm den Rücken zudreht; beim Angriff
## wird er milchig weiß, nach einem Treffer läuft das Blut sichtbar durch ihn. Drei Treffer töten.
## Dagegen: hinschauen (dann zieht er sich zurück), Fackel (kaltes Glas bekommt Sprünge – sie bleiben), Kamerablitz, Dach überm Kopf.
## Verraten tun ihn Abdrücke im Schnee, seine Schritte, Flocken, die auf Schultern liegen bleiben, Nebel und Schneetreiben.
## Man kann ihn nicht loswerden (Christians Entscheidung). Werte: data/creatures/glass.tres, wann: GlassDirector.
## Modell: assets/models/glass/glass.glb (Christian 25.12.2026); fehlt es, der Körper des Suchers.

enum State { LURK, CHARGE, STRIKE, RETREAT, FLEE, LEAVE }

const MODEL_PATH := "res://assets/models/glass/glass.glb"
const FALLBACK_PATH := "res://assets/models/seeker/seeker.glb"
const LOOPS := ["Idle", "Walk", "Walk Forward", "Crouch Idle", "Crouch Forward", "Sprint", "Run", "Jog Forward"]
## Bewegung → erste vorhandene aus der Liste (eigene Datei oder Ersatz)
const CLIPS := {"stand": ["Idle"], "idle": ["Crouch Idle", "Idle"], "sneak": ["Crouch Forward", "Walk"], "walk": ["Walk", "Walk Forward"], "run": ["Sprint", "Run", "Jog Forward", "Walk Forward"],
	"strike": ["Melee Hook", "Overhand Throw", "Sword Attack", "Punch"]}
## So schnell trägt ihn eine Bewegung bei Tempo 1 (m/s, an den Füßen gemessen)
const CLIP_SPEED := {"Crouch Forward": 1.0, "Walk": 1.1, "Walk Forward": 2.6, "Sprint": 8.4, "Run": 6.0, "Jog Forward": 7.0}
## Geduckt schleicht er erst in der Nähe, weiter weg geht er aufrecht (m)
const DUCK_DISTANCE := 17.0

static var _meshes: Dictionary = {}

var cfg: GlassConfig = GlassConfig.get_default()
var state: State = State.LURK
var harmless := false              ## die erste Begegnung: er schaut nur
var hits := 0
var spotted := 0
var milk := 0.0
var blood := 0.0
var stare := 0.0
var _player: Player
var _model: Node3D
var _anim: AnimationPlayer
var _skel: Skeleton3D
var _clip := ""
var _mat: ShaderMaterial
var _t := 0.0
var _life := 0.0
var _lost := 0.0
var _wait := 30.0                  ## Geduld bis zum nächsten Angriff
var _back := 0.0
var _speed_now := 0.0
var _move := 0.0
var _goal := Vector3.ZERO
var _goal_t := 0.0
var _side := 1.0
var _flee_for := 18.0
var _struck := false
var _step_d := 0.0
var _last := Vector3.ZERO
var _still := 0.0
var _flakes: Array[MeshInstance3D] = []
var _crack_wait := 0.0
var _rng := RandomNumberGenerator.new()


static func spawn(parent: Node, player: Player, only_watch: bool) -> GlassStalker:
	var g := GlassStalker.new()
	g.harmless = only_watch
	parent.add_child(g)
	g.place_near(player)
	return g


func _ready() -> void:
	name = "GlassStalker"
	add_to_group("glassman")
	_rng.randomize()
	_player = get_tree().get_first_node_in_group("player") as Player
	_wait = _rng.randf_range(cfg.patience.x, cfg.patience.y)
	_side = 1.0 if _rng.randf() < 0.5 else -1.0
	_build_model()


func place_near(pl: Player) -> void:
	var fwd := -pl.global_basis.z
	var best := pl.global_position - fwd * cfg.spawn_distance.x
	for i in 24:
		var d := (-fwd).rotated(Vector3.UP, _rng.randf_range(-0.9, 0.9)) * _rng.randf_range(cfg.spawn_distance.x, cfg.spawn_distance.y)
		var p := Mauler._ground(pl.global_position + d)
		if Cabin.is_inside(p) or Shed.is_inside(p) or Cabin.blocks_ground(p) or Terrain.water_level_at(p.x, p.z) > p.y - 0.2:
			continue
		best = p
		if not pl.camera.is_position_in_frustum(p + Vector3(0, 1.0, 0)):
			break
	global_position = Mauler._ground(best)
	_last = global_position


# --- Körper ---------------------------------------------------------------------------------------------------

static func model_file() -> String:
	return MODEL_PATH if ResourceLoader.exists(MODEL_PATH) else FALLBACK_PATH


## Netz mit Ruhe-Koordinaten (CUSTOM0): Rippen, Adern und Sprünge kleben am Körper, statt bei Bewegung zu schwimmen.
static func glass_mesh(src: Mesh) -> ArrayMesh:
	if _meshes.has(src):
		return _meshes[src]
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var a := src.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		a[Mesh.ARRAY_CUSTOM0] = v.to_byte_array().to_float32_array()
		var flags := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		if a[Mesh.ARRAY_BONES] != null and (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() == v.size() * 8:
			flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
	_meshes[src] = out
	return out


func _build_model() -> void:
	_model = (load(model_file()) as PackedScene).instantiate() as Node3D
	_model.name = "Body"
	add_child(_model)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/glass_body.gdshader")
	_mat.render_priority = 1
	var sks := _model.find_children("*", "Skeleton3D", true, false)
	_skel = sks[0] as Skeleton3D if not sks.is_empty() else null
	# Größe aus dem Skelett: Fuß bis Kopf in Metern des Modells
	var h := 2.0
	var foot := 0.0
	var head := _skel.find_bone("mixamorigHead") if _skel else -1
	if head >= 0:
		var to_model := _model.global_transform.affine_inverse() * _skel.global_transform
		var lo := 1e9
		var hi := -1e9
		for b in _skel.get_bone_count():
			var y := (to_model * _skel.get_bone_global_rest(b).origin).y
			lo = minf(lo, y)
			hi = maxf(hi, y)
		foot = lo
		h = maxf(hi - lo, 0.01)
	var sc := cfg.model_height / h
	_model.scale = Vector3.ONE * sc
	_model.position.y = -foot * sc
	var lo_v := 1e9
	var hi_v := -1e9
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		var bb := mi.mesh.get_aabb()
		lo_v = minf(lo_v, bb.position.y)
		hi_v = maxf(hi_v, bb.end.y)
		mi.mesh = glass_mesh(mi.mesh)
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 1.0
	_mat.set_shader_parameter("pos_scale", 2.0 / maxf(hi_v - lo_v, 0.001))
	_mat.set_shader_parameter("ribs_on", 0.0 if model_file() == MODEL_PATH else 1.0)
	_mat.set_shader_parameter("cracks", 0.0)
	var aps := _model.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		_anim = aps[0] as AnimationPlayer
		_anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		for n: String in LOOPS:
			if _anim.has_animation(n):
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_play("idle")
	_build_flakes(sc)


## Schneeflocken, die in der Luft auf Kopf und Schultern liegen bleiben.
func _build_flakes(sc: float) -> void:
	if _skel == null:
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.9, 0.93, 0.97)
	m.roughness = 1.0
	var top := "mixamorigHeadTop_End" if _skel.find_bone("mixamorigHeadTop_End") >= 0 else "mixamorigHead"
	for bn: String in [top, "mixamorigLeftShoulder", "mixamorigRightShoulder", "mixamorigLeftArm", "mixamorigRightArm"]:
		if _skel.find_bone(bn) < 0:
			continue
		var att := BoneAttachment3D.new()
		att.bone_name = bn
		_skel.add_child(att)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ball := SphereMesh.new()
		ball.radius = 0.011
		ball.height = 0.014
		ball.radial_segments = 5
		ball.rings = 2
		for k in 13:
			var o := Vector3(_rng.randf_range(-0.09, 0.09), _rng.randf_range(-0.03, 0.015) if bn == top else _rng.randf_range(0.05, 0.085), _rng.randf_range(-0.07, 0.07))
			st.append_from(ball, 0, Transform3D(Basis.from_scale(Vector3.ONE * _rng.randf_range(0.6, 1.3)), o))
		var mi := MeshInstance3D.new()
		mi.name = "Flakes"
		mi.mesh = st.commit()
		mi.material_override = m
		mi.top_level = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		att.add_child(mi)
		_flakes.append(mi)


func _play(what: String, speed: float = 1.0, blend: float = 0.3) -> void:
	if _anim == null:
		return
	for c: String in CLIPS[what]:
		if _anim.has_animation(c):
			_anim.speed_scale = speed
			if _clip != c:
				_clip = c
				_anim.play(c, blend)
			return


## Bewegung so schnell abspielen, dass die Füße zum Tempo passen.
func _play_speed(what: String, moved: float, lo: float, hi: float, blend: float) -> void:
	_play(what, 1.0, blend)
	if _anim:
		_anim.speed_scale = clampf(moved / float(CLIP_SPEED.get(_clip, 2.0)), lo, hi)


# --- Ablauf ------------------------------------------------------------------------------------------------------

func _dist() -> float:
	return Mauler._flat(_player.global_position - global_position).length()


func _process(delta: float) -> void:
	_t += delta
	_life += delta
	if _player == null or not is_instance_valid(_player) or GameState.dead or EventBus.sleeping or SiegeNight.current != null or GameState.ending_lock:
		queue_free()
		return
	var dist := _dist()
	_speed_now = 0.0
	_heat(delta, dist)
	_look(delta, dist)
	match state:
		State.LURK: _lurk(delta, dist)
		State.CHARGE: _charge(delta, dist)
		State.STRIKE: _strike(dist)
		State.RETREAT, State.FLEE, State.LEAVE: _away(delta, dist)
	if is_queued_for_deletion():
		return
	_draw(delta, dist)
	_steps(dist)


func _enter(s: State) -> void:
	state = s
	_t = 0.0
	_back = 0.0
	stare = 0.0
	_struck = false


## Ist der Spieler für ihn unerreichbar (Haus, Dach, Versteck, Zelt)?
func sheltered() -> bool:
	var p := _player.global_position
	return Cabin.is_inside(p) or Shed.is_inside(p) or _player.in_tent != null or _player.is_hidden() or Collector.under_roof(_player)


func _lurk(delta: float, dist: float) -> void:
	_wait -= delta
	var safe := sheltered()
	_lost = _lost + delta if safe or _player.is_concealed() else maxf(_lost - delta * 2.0, 0.0)
	if _life > cfg.hunt_time or (_lost > cfg.lose_time and _player.in_tent == null) or dist > 110.0:
		_enter(State.LEAVE)
		return
	if harmless and _life > 75.0:
		_enter(State.LEAVE)
		return
	# hinter dem Rücken bleiben, langsam näher
	_goal_t -= delta
	if _goal_t <= 0.0:
		_goal_t = _rng.randf_range(1.2, 2.6)
		var fwd := -_player.global_basis.z
		var k := clampf(1.0 - _wait / cfg.patience.y, 0.0, 1.0)
		var keep := lerpf(cfg.lurk_far, cfg.lurk_near, k)
		if safe:
			keep = 5.5 if _player.in_tent != null else 15.0
			_side = -_side if _rng.randf() < 0.1 else _side
			_goal = _player.global_position + Mauler._flat(global_position - _player.global_position).normalized().rotated(Vector3.UP, 0.5 * _side) * keep
		else:
			_goal = _player.global_position + (-fwd).rotated(Vector3.UP, _rng.randf_range(-0.7, 0.7)) * keep
		if _torch():
			_goal = _player.global_position + Mauler._flat(global_position - _player.global_position).normalized() * maxf(keep, cfg.torch_keep + 2.0)
	# wird er angesehen, steht er still
	if stare > 0.12:
		return
	if Mauler._flat(_goal - global_position).length() > 1.4:
		var sp := cfg.lurk_speed * (1.35 if dist > cfg.lurk_far + 8.0 else 1.0)
		_walk(_goal, sp, delta)
	if harmless or safe or _wait > 0.0 or _torch() or _near_fire(_player.global_position):
		_back = 0.0
		return
	var to := Mauler._flat(global_position - _player.global_position).normalized()
	_back = _back + delta if (-_player.global_basis.z).dot(to) < 0.1 else 0.0
	if _back > cfg.back_seconds and dist < cfg.lurk_far + 6.0 and Stealth.line_clear(get_world_3d(), global_position + Vector3(0, 1.4, 0), _player.global_position + Vector3(0, 1.2, 0), [_player.get_rid()]):
		_enter(State.CHARGE)


func _charge(delta: float, dist: float) -> void:
	if sheltered() or _t > 9.0 or (_torch() and dist < cfg.torch_keep and dist > cfg.stop_distance):
		_flee(false)
		return
	_walk(_player.global_position, cfg.charge_speed, delta)
	if dist < cfg.strike_range * 0.9:
		_enter(State.STRIKE)
		SoundBank.play_at(get_tree().current_scene, "ice_sing", global_position + Vector3(0, 1.6, 0), 2.0, 1.7)
		_player.fear.add_spike(0.7)
		Tasks.flag("glass_seen")


func _strike(dist: float) -> void:
	_face(_player.global_position, get_process_delta_time(), 10.0)
	# der Haken sitzt nach 0,28 s der Aufnahme – so fällt er mit dem Treffer zusammen
	_play("strike", 0.3 / cfg.strike_windup if _anim and _anim.has_animation("Melee Hook") else 2.2, 0.08)
	if not _struck and _t >= cfg.strike_windup:
		_struck = true
		if dist < cfg.strike_range + 0.4 and not sheltered():
			hits += 1
			blood = 1.0
			Tasks.flag("glass_hit")
			SoundBank.play_at(get_tree().current_scene, "mauler_swipe", global_position + Vector3(0, 1.4, 0), 0.0, 1.25)
			SoundBank.play_at(get_tree().current_scene, "glass_crack", global_position + Vector3(0, 1.4, 0), -4.0, 1.4)
			_player.take_damage(cfg.hit_damage, global_position, "glass")
	if _t > cfg.strike_windup + 0.35:
		_enter(State.RETREAT)
		_wait = _rng.randf_range(cfg.patience_after_hit.x, cfg.patience_after_hit.y)
		_pick_away(_rng.randf_range(cfg.retreat_distance.x, cfg.retreat_distance.y))


func _pick_away(d: float) -> void:
	var out := Mauler._flat(global_position - _player.global_position).normalized()
	_goal = _player.global_position + out.rotated(Vector3.UP, _rng.randf_range(-0.7, 0.7)) * d


## Er lässt ab und verschwindet zwischen den Bäumen. for_good = für heute genug.
func _flee(for_good: bool) -> void:
	_enter(State.LEAVE if for_good else State.FLEE)
	_flee_for = _rng.randf_range(cfg.flee_seconds.x, cfg.flee_seconds.y)
	_wait = _rng.randf_range(cfg.patience.x, cfg.patience.y) * 0.7
	_pick_away(60.0 if for_good else _rng.randf_range(28.0, 38.0))


func _away(delta: float, dist: float) -> void:
	if state == State.LEAVE and (_t > 7.0 or dist > 55.0) and (dist > 30.0 or not _in_view()):
		queue_free()
		return
	if state == State.LEAVE and _t > 25.0:
		queue_free()
		return
	if Mauler._flat(_goal - global_position).length() > 1.2:
		_walk(_goal, cfg.retreat_speed if _t < 6.0 else cfg.lurk_speed, delta)
	elif state == State.LEAVE:
		_pick_away(dist + 25.0)
	if state == State.RETREAT and (_t > 9.0 or Mauler._flat(_goal - global_position).length() < 1.5):
		_enter(State.LURK)
	elif state == State.FLEE and _t > _flee_for:
		_enter(State.LURK)


func _in_view() -> bool:
	return _player.camera.is_position_in_frustum(global_position + Vector3(0, 1.2, 0))


# --- Was ihn aufhält ----------------------------------------------------------------------------------------------

func _torch() -> bool:
	return _player.hands.torch_burning()


func _near_fire(p: Vector3) -> bool:
	for f in get_tree().get_nodes_in_group("campfire"):
		if f.has_method("burning") and f.call("burning") and (f as Node3D).global_position.distance_to(p) < cfg.fire_keep:
			return true
	return false


func _heat(delta: float, dist: float) -> void:
	_crack_wait -= delta
	if _crack_wait > 0.0 or state in [State.LEAVE, State.FLEE]:
		return
	var to := Mauler._flat(global_position - _player.global_position).normalized()
	if _torch() and dist < cfg.torch_range and (-_player.global_basis.z).dot(to) > 0.25:
		crack()
	elif _near_fire(global_position) and state != State.STRIKE:
		_flee(false)


## Kaltes Glas und Feuer: Es springt. Die Sprünge bleiben für immer (GlassDirector).
func crack() -> void:
	_crack_wait = 4.0
	SoundBank.play_at(get_tree().current_scene, "glass_crack", global_position + Vector3(0, 1.5, 0), 4.0, 0.8, 7.0)
	SoundBank.play_at(get_tree().current_scene, "ice_break", global_position + Vector3(0, 1.2, 0), -6.0, 1.5)
	Tasks.flag("glass_cracked")
	Tasks.flag("glass_seen")
	if GlassDirector.current:
		GlassDirector.current.add_crack()
	_flee(true)


## Kamerablitz: einen Moment lang sieht man ihn ganz.
func on_camera_flash(_from: Vector3) -> void:
	milk = 1.0
	Tasks.flag("glass_seen")
	Tasks.flag("glass_flash")
	if state in [State.LURK, State.CHARGE, State.STRIKE]:
		_flee(false)


func on_melee_hit(kind: String) -> void:
	milk = maxf(milk, 0.8)
	SoundBank.play_at(get_tree().current_scene, "glass_crack", global_position + Vector3(0, 1.3, 0), 0.0, 1.1)
	if kind == "axe" and GlassDirector.current:
		GlassDirector.current.add_crack(0.5)
	if state != State.LEAVE:
		_flee(false)


## Blick: Hält der Spieler ihn fest im Auge, weiß er, dass er entdeckt ist.
func _look(delta: float, dist: float) -> void:
	if state in [State.RETREAT, State.FLEE, State.LEAVE, State.STRIKE]:
		return
	var cam := _player.camera
	var at := global_position + Vector3(0, 0.85 if _clip.begins_with("Crouch") else 1.4, 0)
	var ang := rad_to_deg((-cam.global_basis.z).angle_to(at - cam.global_position))
	# nah nimmt er mehr vom Bild ein
	var cone := maxf(cfg.stare_cone, rad_to_deg(atan2(0.7, maxf(dist, 0.5))))
	var on := dist < cfg.stare_range and ang < cone and not sheltered() and Stealth.line_clear(get_world_3d(), cam.global_position, at, [_player.get_rid()])
	# im Dunkeln nur, wenn Licht auf ihn fällt oder er ganz nah ist
	if on and Stealth.daylight() < 0.2 and not _player.light_shining() and dist > 9.0:
		on = false
	stare = stare + delta if on else maxf(stare - delta * 1.5, 0.0)
	var need := cfg.stare_seconds
	if state == State.CHARGE:
		if dist < cfg.stop_distance:
			return
		need = cfg.stare_charge_seconds
	if stare < need:
		return
	spotted += 1
	Tasks.flag("glass_seen")
	Tasks.flag("glass_spotted")
	_flee(harmless or spotted >= cfg.spotted_max)


# --- Bewegung und Bild ------------------------------------------------------------------------------------------------

func _face(p: Vector3, delta: float, rate: float = 6.0) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() > 0.02:
		rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), clampf(delta * rate, 0.0, 1.0))


func _walk(goal: Vector3, speed: float, delta: float) -> void:
	var to := Mauler._flat(goal - global_position)
	if to.length() < 0.15:
		return
	var dir := to.normalized()
	var space := get_world_3d().direct_space_state
	for ang: float in [0.0, 0.45, -0.45, 0.95, -0.95, 1.6, -1.6, 2.3, -2.3]:
		var d := dir.rotated(Vector3.UP, ang * _side)
		var foot := Vector3(global_position.x, Terrain.height_at(global_position.x, global_position.z), global_position.z)
		var from := foot + Vector3(0, 1.08, 0)
		if Barrier.between(get_tree(), foot, foot + d * minf(1.0, to.length()), 0.25) != null:
			continue   # um Gebautes geht er herum – kaputt macht er nichts
		var q := PhysicsRayQueryParameters3D.create(from, from + d * 1.3)
		q.exclude = [_player.get_rid()]
		var next := global_position + d * maxf(speed * delta, 0.05) * 5.0
		if not space.intersect_ray(q).is_empty() or Cabin.is_inside(next) or Shed.is_inside(next) or Cabin.blocks_ground(next, 0.2):
			continue
		var gy := Terrain.height_at(next.x, next.z)
		if Terrain.water_level_at(next.x, next.z) > gy + 0.25:
			continue
		var p := global_position + d * minf(speed * delta, to.length())
		p.y = Terrain.height_at(p.x, p.z)
		var g := Garden.current(get_tree())
		if g:
			p.y += g.rail_lift(p)
		global_position = p
		_speed_now = speed
		_face(p + d, delta, 8.0)
		return


func _draw(delta: float, dist: float) -> void:
	var moved := _speed_now
	_move = move_toward(_move, clampf(moved / 3.2, 0.0, 1.0), delta * 1.6)
	_still = _still + delta if moved < 0.05 else 0.0
	# Angriff: milchig, je näher, desto mehr
	var want := 0.0
	if state == State.CHARGE:
		want = 1.0 - smoothstep(cfg.milk_distance * 0.35, cfg.milk_distance, dist)
	elif state == State.STRIKE:
		want = 1.0
	milk = move_toward(milk, want, delta * (3.5 if want > milk else 0.22))
	blood = move_toward(blood, 0.0, delta / 150.0)
	var haze := 0.0
	match WorldState.weather:
		"fog": haze = 0.75
		"snow": haze = 0.5
		"rain", "storm": haze = 0.4
	_mat.set_shader_parameter("move", _move)
	_mat.set_shader_parameter("haze", haze)
	_mat.set_shader_parameter("milk", milk)
	_mat.set_shader_parameter("blood", blood)
	_mat.set_shader_parameter("cracks", GlassDirector.current.cracks if GlassDirector.current else 0.0)
	if state != State.STRIKE:
		if moved < 0.2:
			# angesehen richtet er sich langsam auf und steht still da
			if stare > 0.12 or dist > DUCK_DISTANCE + 2.0:
				_play("stand", 0.5, 0.9)
			else:
				_play("idle", 0.6, 0.6)
		elif moved < 4.0:
			var low := dist < DUCK_DISTANCE + (2.0 if _clip.begins_with("Crouch") else 0.0) and state == State.LURK
			_play_speed("sneak" if low else "walk", moved, 0.6, 2.4, 0.5)
		else:
			_play_speed("run", moved, 0.6, 1.6, 0.2)
	if _anim:
		_anim.advance(delta)
	var snowing := WorldState.weather == "snow"
	for f in _flakes:
		f.visible = snowing and (f.visible or _still > 5.0) and milk < 0.4
		if f.visible:
			f.global_transform = Transform3D(Basis(), (f.get_parent() as Node3D).global_position)


## Abdrücke macht SnowTracks (Gruppe „glassman“). Hörbar sind nur Schritte – dieselben wie die eigenen.
func _steps(dist: float) -> void:
	_step_d += Mauler._flat(global_position - _last).length()
	_last = global_position
	var run := _speed_now > 3.5
	if _step_d < (1.5 if run else 0.95):
		return
	_step_d = 0.0
	if dist < 30.0:
		Footsteps.play(get_tree().current_scene, global_position, "run" if run else "sneak", 0.0 if run else 3.0)
