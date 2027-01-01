class_name CrashNight
extends Node
## Die erste Nacht (Christian 01.01.2027): Im Morgengrauen reißt einen etwas aus dem Schlaf – Grollen, Licht über dem Wald. Man geht ans
## Schlafzimmerfenster und sieht es hinter den Bäumen einschlagen. Erst danach gibt es die Absturzstelle und die Spur „Was heute Nacht herunterkam“.
## Wer in der ersten Nacht nicht schläft, sieht es gegen halb sechs selbst am Himmel. Merker: crash_waits (neues Spiel) → crash_seen.

const WAITS := "crash_waits"
const WAKE := 5.6                                    ## Uhrzeit des Einschlags
const STAND := Vector3(-3.15, Cabin.FLOOR_Y, -3.98)  ## am Fenster, schräg davor: von hier sieht man nach Nordwesten
const LEAN := 0.24                                   ## so weit beugt man sich zur Scheibe vor …
const LEAN_EYE := 1.38                               ## … und so tief, damit man unter dem Dachrand hinauf in den Himmel sieht
const FLIGHT := 5.4

static var current: CrashNight

var _ball: Node3D
var _light: OmniLight3D
var _glow: OmniLight3D
var _halo: StandardMaterial3D   ## Feuerschein hinter den Bäumen
var _tail: Array[MeshInstance3D] = []
var _flash: ColorRect
var _black: ColorRect
var _fly := -1.0
var _after := -1.0
var _check := 2.0
var _scene_on := false


static func due() -> bool:
	return Tasks.flags.has(WAITS) and not Tasks.flags.has("crash_seen")


## Schläft man jetzt ein – weckt einen der Absturz? (nur daheim im Bett, höchstens in der ersten Nacht)
static func wake_hour(normal: float) -> float:
	var left := 24.0 + WAKE - TimeManager.get_total_hours()
	return WAKE if due() and left > 0.2 else normal


func _ready() -> void:
	name = "CrashNight"
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _process(delta: float) -> void:
	if _fly >= 0.0 and is_instance_valid(_ball):
		_update_flight(delta)
	if _after >= 0.0:
		_update_glow(delta)
	_check -= delta
	if _check > 0.0 or _scene_on or not due():
		return
	_check = 0.5
	if EventBus.sleeping or not GameState.in_game() or get_tree().paused:
		return
	var h := TimeManager.get_total_hours()
	if h >= 24.0 + WAKE + 0.05:
		_awake()


# --- Wach geblieben (oder nach dem Laden): kein Film, es geschieht einfach ------------------------------

func _awake() -> void:
	_scene_on = true
	if TimeManager.get_total_hours() > 24.0 + WAKE + 3.0:
		_land()   # längst vorbei
		return
	_start_flight()
	await get_tree().create_timer(FLIGHT + 0.2).timeout
	_land()


func _land() -> void:
	Tasks.flags.erase(WAITS)
	Tasks.flag("crash_seen")
	get_tree().call_group("crash_site", "sync_fallen")


# --- Geweckt ------------------------------------------------------------------------------------------------

func play(p: Player, back: Vector3) -> void:
	if _scene_on:
		return
	_scene_on = true
	p.input_locked = true
	p.set_physics_process(false)
	p.velocity = Vector3.ZERO
	var layer := CanvasLayer.new()
	layer.name = "CrashFade"
	layer.layer = 104
	add_child(layer)
	_flash = _rect(layer, Color(1.0, 0.93, 0.82, 0.0))
	_black = _rect(layer, Color(0, 0, 0, 0))
	SoundBank.play_ui(self, "thunder", -12.0, 0.45)
	EventBus.screen_shake.emit(0.25)
	# erst lauschen, dann hoch und ans Fenster
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_interval(0.5)
	tw.tween_property(p.head, "rotation:x", 0.1, 0.7)
	tw.parallel().tween_property(p.head, "position:y", 0.62, 0.7)
	tw.tween_callback(_start_flight)
	var stand_y := Player.STAND_HEIGHT - Player.EYE_OFFSET
	# um das Fußende herum: das Bett steht an der Westwand
	tw.tween_property(p, "global_position", Vector3(-3.75, Cabin.FLOOR_Y + 0.02, -2.9), 0.9)
	tw.parallel().tween_property(p.head, "position:y", stand_y, 0.8)
	tw.parallel().tween_property(p, "rotation:y", p.rotation.y + wrapf(0.1 - p.rotation.y, -PI, PI), 0.9)
	tw.tween_property(p, "global_position", STAND + Vector3(0, 0.02, -LEAN), 1.1)
	tw.parallel().tween_property(p.head, "position:y", LEAN_EYE, 1.1)
	tw.parallel().tween_property(p, "rotation:y", p.rotation.y + wrapf(0.1 - p.rotation.y, -PI, PI) + 0.25, 1.1)
	tw.parallel().tween_property(p.head, "rotation:x", 0.3, 1.1)
	await tw.finished
	while _fly >= 0.0 and is_instance_valid(p):
		_look(p, _ball.global_position, get_process_delta_time())
		await get_tree().process_frame
	var t := 0.0
	var told := false
	while t < 6.0 and is_instance_valid(p):
		t += get_process_delta_time()
		_look(p, CrashSite.SITE + Vector3(0, 13.0, 0), get_process_delta_time() * 0.4)
		if t > 2.4 and not told:
			told = true
			EventBus.notify("Was … war das?", 3.0)
		await get_tree().process_frame
	# bis zum Morgen am Fenster
	var out := create_tween()
	out.tween_property(_black, "color:a", 1.0, 1.6)
	await out.finished
	var to := floorf((TimeManager.get_total_hours() - WAKE + 0.01) / 24.0) * 24.0 + TimeManager.config.wake_up_hour
	var from := TimeManager.get_total_hours()
	if to > from:
		ThreatDirector.sleep_through(from, to)
		TimeManager.skip_to_total(to)
	_after = -1.0
	if _glow:
		_glow.queue_free()
		_glow = null
	_land()
	await get_tree().create_timer(0.9).timeout
	get_tree().call_group("hud", "show_day_card")
	p.global_position = STAND + Vector3(0, 0.05, 0)
	p.head.position.y = stand_y
	p.head.rotation.x = 0.0
	if p.has_meta("stand_from"):
		p.remove_meta("stand_from")
	if p.hands:
		p.hands.visible = true
	p.set_physics_process(true)
	p.input_locked = false
	var back_in := create_tween()
	back_in.tween_property(_black, "color:a", 0.0, 2.0)
	back_in.tween_callback(layer.queue_free)
	GameState.take_snapshot()


func _rect(layer: CanvasLayer, c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(r)
	return r


func _look(p: Player, at: Vector3, delta: float) -> void:
	var to := at - p.camera.global_position
	var yaw := atan2(-to.x, -to.z)
	p.rotation.y += clampf(wrapf(yaw - p.rotation.y, -PI, PI), -1.0, 1.0) * clampf(delta * 3.0, 0.0, 1.0)
	p.head.rotation.x = lerpf(p.head.rotation.x, clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.3, 0.75), clampf(delta * 3.0, 0.0, 1.0))


# --- Das Ding am Himmel -----------------------------------------------------------------------------------

static func path_at(k: float) -> Vector3:
	# vom Schlafzimmerfenster aus: hoch im Norden, dann über den Wipfeln nach Westen herunter
	var a := Vector3(-16.0, 136.0, -152.0)
	var b := Vector3(-55.0, 85.0, -105.0)
	var c := CrashSite.SITE + Vector3(0, 1.0, 0)
	return a.lerp(b, k).lerp(b.lerp(c, k), k)


func _start_flight() -> void:
	_ball = Node3D.new()
	_ball.name = "Fireball"
	get_tree().current_scene.add_child(_ball)
	_ball.global_position = path_at(0.0)
	var hot := BuildKit.emissive_mat(Color(0.75, 0.95, 1.0), 9.0)
	hot.disable_fog = true
	BuildKit.sphere(_ball, 1.5, Vector3.ZERO, hot, Vector3(1.0, 0.55, 1.0), 14)
	for i in 14:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.disable_fog = true
		var f := i / 13.0
		m.albedo_color = Color(0.9, 0.95, 1.0).lerp(Color(1.0, 0.32, 0.06), minf(f * 1.8, 1.0)) * (1.0 - f * 0.75)
		m.albedo_color.a = (1.0 - f) * 0.8
		var s := BuildKit.sphere(_ball, lerpf(1.5, 3.4, f), Vector3.ZERO, m, Vector3.ONE, 10)
		s.top_level = true
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tail.append(s)
	# ohne Schatten und ohne Volumennebel (Grafiktreiber, siehe CLAUDE.md)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.8, 0.92, 1.0)
	_light.omni_range = 170.0
	_light.omni_attenuation = 0.6
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.light_volumetric_fog_energy = 0.0
	_ball.add_child(_light)
	_fly = 0.0
	SoundBank.play_ui(self, "thunder", -6.0, 0.38)


func _update_flight(delta: float) -> void:
	_fly += delta / FLIGHT
	if _fly >= 1.0:
		_fly = -1.0
		_impact()
		return
	var k := pow(_fly, 1.15)
	_ball.global_position = path_at(k)
	for i in _tail.size():
		_tail[i].global_position = path_at(maxf(k - 0.012 * (i + 1) * (0.6 + k), 0.0))
	_light.light_energy = lerpf(0.5, 5.0, _fly) * (0.85 + 0.15 * sin(_fly * 90.0))
	if fmod(_fly, 0.16) < delta / FLIGHT:
		EventBus.screen_shake.emit(0.1 + 0.25 * _fly)
	if _fly > 0.45 and _fly - delta / FLIGHT <= 0.45:
		SoundBank.play_ui(self, "gusts", 0.0, 0.7)
		SoundBank.play_at(get_tree().current_scene, "rattle", Vector3(-3.5, 1.8, -4.4), 0.0)


func _impact() -> void:
	var at := CrashSite.SITE
	_ball.queue_free()
	_tail.clear()
	if _flash:
		_flash.color.a = 0.85
		create_tween().tween_property(_flash, "color:a", 0.0, 1.5)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.5, 0.18)
	_glow.omni_range = 75.0
	_glow.omni_attenuation = 0.9
	_glow.light_energy = 14.0
	_glow.shadow_enabled = false
	_glow.light_volumetric_fog_energy = 0.0
	get_tree().current_scene.add_child(_glow)
	_glow.global_position = at + Vector3(0, 9.0, 0)
	# Feuerschein: weiche Scheibe hinter den Stämmen, davor stehen die Bäume als Scherenschnitt
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gr.add_point(0.35, Color(1, 1, 1, 0.45))
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	_halo = StandardMaterial3D.new()
	_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo.disable_fog = true
	_halo.albedo_texture = gt
	_halo.albedo_color = Color(0, 0, 0)
	var q := QuadMesh.new()
	q.size = Vector2(95.0, 75.0)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = _halo
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.add_child(mi)
	_after = 0.0
	EventBus.screen_shake.emit(1.0)
	SoundBank.play_ui(self, "bang", 4.0, 0.42)
	SoundBank.play_ui(self, "thunder", 2.0, 0.6)
	SoundBank.play_at(get_tree().current_scene, "glass_crack", Vector3(-3.5, 1.9, -4.4), -6.0, 1.2)
	SoundBank.play_at(get_tree().current_scene, "rattle", Vector3(-1.6, 1.0, -3.9), 0.0, 0.8)
	Fx.burst(get_tree().current_scene, Vector3(-3.2, 3.0, -3.2), "dust", Vector3.DOWN, 1.4)
	get_tree().create_timer(2.2).timeout.connect(func() -> void:
		if is_instance_valid(self):
			SoundBank.play_at(get_tree().current_scene, "tree_creak", at * 0.5 + Vector3(0, 3, 0), 4.0, 0.7)
			get_tree().call_group("nature_ambience", "silence_for", 40.0))


func _update_glow(delta: float) -> void:
	_after += delta
	if _glow == null:
		_after = -1.0
		return
	var fade := exp(-_after * 1.1) * 12.0 + 2.2 * clampf(1.0 - (_after - 50.0) / 40.0, 0.0, 1.0)
	_glow.light_energy = fade * (0.8 + 0.2 * sin(_after * 7.0) * sin(_after * 3.1))
	var hk := clampf(_glow.light_energy / 9.0, 0.0, 1.3)
	_halo.albedo_color = Color(1.0, 0.36 + 0.25 * minf(hk, 1.0), 0.1 + 0.25 * minf(hk, 1.0)) * hk
	if _after > 90.0:
		_glow.queue_free()
		_glow = null
		_after = -1.0
