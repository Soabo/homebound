class_name ShineTouch
extends Node
## Was der Schein mit einem macht (Christian 25.12.2026: „Passt alles“ zu: Er nimmt dir Zeit). Liegt sein Licht auf einem, werden Ton und
## Farben schwächer und man wird langsam; wer herausgeht, erholt sich. Bleibt man, wird alles weiß – und zwei bis drei Stunden fehlen.
## Draußen steht man danach ein Stück weiter in einem Kreis ohne Schnee. Im Haus steht man an der offenen Haustür, der Ofen ist kalt, das
## Licht ist aus, und im Schnee führen die eigenen Spuren hinaus und nicht zurück. Kein Text dazu. Kein Schaden.
## Kind des ShineDirectors (lebt so lange wie das Spiel).

enum Phase { NONE, RISE, GONE, BACK }

static var current: ShineTouch

var exposure := 0.0
var phase: Phase = Phase.NONE
var where := "out"                  ## out | home
var _t := 0.0
var _hit := 0                       ## Bild, in dem zuletzt Licht auf einem lag
var _layer: CanvasLayer
var _rect: ColorRect
var _lp: AudioEffectLowPassFilter
var _amp: AudioEffectAmplify
var _sound_on := false
var cfg: ShineConfig = ShineConfig.get_default()


func _ready() -> void:
	name = "ShineTouch"
	current = self
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_layer = CanvasLayer.new()
	_layer.layer = 103
	_layer.visible = false
	add_child(_layer)
	_rect = ColorRect.new()
	_rect.color = Color(0.9, 0.95, 1.0, 0.0)
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_rect)
	_lp = AudioEffectLowPassFilter.new()
	_amp = AudioEffectAmplify.new()


func _exit_tree() -> void:
	_mute(0.0)
	if current == self:
		current = null


static func busy() -> bool:
	return current != null and current.phase != Phase.NONE


## Licht liegt auf dem Spieler (amount 0..1). Aufruf in jedem Bild, solange es so ist.
static func expose(amount: float, delta: float, place: String) -> void:
	var c := current
	if c == null or c.phase != Phase.NONE or amount <= 0.0:
		return
	c._hit = Engine.get_process_frames()
	c.where = place
	c.exposure = minf(c.exposure + amount * delta / c.cfg.touch_seconds, 1.0)
	if c.exposure > 0.2:
		Tasks.flag("shine_touched")
		Tasks.flag("shine_seen")


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _process(delta: float) -> void:
	var pl := _player()
	if pl == null or GameState.dead:
		_reset(pl)
		return
	_t += delta
	match phase:
		Phase.NONE:
			if Engine.get_process_frames() - _hit > 2:
				exposure = move_toward(exposure, 0.0, delta / cfg.recover_seconds)
			if exposure > 0.0:
				pl.hazard = maxf(pl.hazard, minf(exposure * cfg.touch_slow, 1.0))
			# Wer sitzt, liest oder in einem Menü ist, den holt es erst, wenn er aufsteht
			if exposure >= 1.0:
				if pl.input_locked or pl.grabbed_by != null or EventBus.sleeping:
					exposure = 0.92
				else:
					take()
			_show(exposure * exposure * 0.5, exposure)
		Phase.RISE:
			var k := clampf(_t / cfg.rise_seconds, 0.0, 1.0)
			pl.input_locked = true
			pl.velocity = Vector3.ZERO
			# man wird leicht
			pl.head.position.y = Player.STAND_HEIGHT - Player.EYE_OFFSET + 0.55 * k * k
			pl.head.rotation.x = lerpf(pl.head.rotation.x, 0.5, clampf(delta * 1.4, 0.0, 1.0))
			_show(lerpf(0.5, 1.0, smoothstep(0.0, 0.85, k)), 1.0)
			if k >= 1.0:
				phase = Phase.GONE
				_t = 0.0
				_jump(pl)
		Phase.GONE:
			_show(1.0, 1.0)
			if _t >= cfg.gone_seconds:
				phase = Phase.BACK
				_t = 0.0
		Phase.BACK:
			var k := clampf(_t / cfg.back_seconds, 0.0, 1.0)
			exposure = 1.0 - k
			_show(1.0 - smoothstep(0.0, 0.8, k), 1.0 - smoothstep(0.25, 1.0, k))
			if k >= 0.45 and pl.input_locked and not pl.is_physics_processing():
				pl.set_physics_process(true)
				pl.input_locked = false
			if k >= 1.0:
				exposure = 0.0
				phase = Phase.NONE
				_show(0.0, 0.0)


func _reset(pl: Player) -> void:
	if exposure <= 0.0 and phase == Phase.NONE:
		return
	if phase != Phase.NONE and pl:
		pl.set_physics_process(true)
		pl.input_locked = false
	phase = Phase.NONE
	exposure = 0.0
	_show(0.0, 0.0)


## white = Weiß im Bild, dull = wie sehr Ton und Farbe fehlen
func _show(white: float, dull: float) -> void:
	_layer.visible = white > 0.003
	_rect.color.a = clampf(white, 0.0, 1.0)
	RetroFilter.shine = clampf(dull, 0.0, 1.0)
	_mute(dull)


func _mute(dull: float) -> void:
	if dull > 0.01 and not _sound_on:
		_sound_on = true
		AudioServer.add_bus_effect(0, _lp)
		AudioServer.add_bus_effect(0, _amp)
	elif dull <= 0.01 and _sound_on:
		_sound_on = false
		for e: AudioEffect in [_lp, _amp]:
			for i in range(AudioServer.get_bus_effect_count(0) - 1, -1, -1):
				if AudioServer.get_bus_effect(0, i) == e:
					AudioServer.remove_bus_effect(0, i)
	if _sound_on:
		_lp.cutoff_hz = 16000.0 * pow(0.018, clampf(dull, 0.0, 1.0))
		_amp.volume_db = -26.0 * dull * dull


# --- Fehlende Zeit --------------------------------------------------------------------------------------------

func take() -> void:
	var pl := _player()
	phase = Phase.RISE
	_t = 0.0
	pl.set_flashlight(false)
	pl.input_locked = true
	pl.velocity = Vector3.ZERO
	pl.set_physics_process(false)


## Wie viel Zeit fehlt: nie bis in den Morgen hinein (die Nacht soll man danach noch vor sich haben).
func hours_to_take() -> float:
	var h := randf_range(cfg.missing_hours.x, cfg.missing_hours.y)
	if TimeManager.is_night():
		var left := fposmod(TimeManager.config.day_start_hour - TimeManager.hour, 24.0)
		h = minf(h, maxf(left - 1.0, 0.25))
	return h


func _jump(pl: Player) -> void:
	var h := hours_to_take()
	var from := TimeManager.get_total_hours()
	ThreatDirector.skip_events(from, from + h)
	Survival.drain(Survival.cfg.hunger_per_hour * h, Survival.cfg.thirst_per_hour * h)
	TimeManager.skip_to_total(from + h)
	pl.velocity = Vector3.ZERO
	if where == "home":
		_wake_home(pl)
	else:
		_wake_out(pl)
	pl.head.position.y = Player.STAND_HEIGHT - Player.EYE_OFFSET
	pl.head.rotation = Vector3(0.12, 0, 0)
	get_tree().call_group("shine", "queue_free")
	get_tree().call_group("scurrier", "queue_free")
	ShineDirector.note_taken()
	print("[Schein] nimmt %.1f Stunden (%s)" % [h, where])


func _wake_out(pl: Player) -> void:
	var at := pl.global_position
	ShineDirector.mark(at)
	for i in 24:
		var p := at + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(5.0, 13.0)
		p.y = Terrain.height_at(p.x, p.z) + 0.05
		if Terrain.water_level_at(p.x, p.z) > p.y - 0.1 or absf(p.y - at.y) > 3.0 or ShinePillar.crowns_at(p) >= 2:
			continue
		var q := PhysicsShapeQueryParameters3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.5
		cap.height = 1.6
		q.shape = cap
		q.transform = Transform3D(Basis(), p + Vector3(0, 1.15, 0))
		q.exclude = [pl.get_rid()]
		if pl.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			at = p
			ShineDirector.mark(p)
			break
	pl.global_position = at
	pl.rotation.y = randf() * TAU
	Survival.warmth = minf(Survival.warmth, cfg.warmth_after_out)


## Zuhause: man steht innen an der offenen Haustür und schaut hinaus.
func _wake_home(pl: Player) -> void:
	var cabin := get_tree().current_scene.get_node_or_null("Cabin") as Cabin
	var x := Cabin.front_door_x() + Cabin.FRONT_DOOR_W * 0.5
	if cabin and cabin.front_door:
		cabin.front_door.is_locked = false
		cabin.front_door.set_open(true, true)
	pl.global_position = Vector3(x, Cabin.FLOOR_Y + 0.05, Cabin.HALF_Z - 1.25)
	pl.rotation.y = PI            # Blick nach Süden, hinaus
	for f in get_tree().get_nodes_in_group("heat_source"):
		if f is Fireplace:
			var cold := TimeManager.get_total_hours() - float((f as Fireplace)._cfg.get("stored_heat_hours", 0.0)) - 0.1
			(f as Fireplace).burn_until = minf((f as Fireplace).burn_until, cold)
	for sw in get_tree().get_nodes_in_group("light_switch"):
		if sw is LightSwitch and (sw as LightSwitch).is_on and Cabin.is_inside((sw as Node3D).global_position):
			(sw as LightSwitch).switch_to(false)
	Survival.warmth = minf(Survival.warmth, cfg.warmth_after_home)
	# die eigenen Stiefel: hinaus in den Schnee, in einen Kreis – und nicht zurück
	var st := SnowTracks.current
	var end := Vector3(x + randf_range(-2.0, 2.0), 0, 15.5)
	if st:
		var start := Vector3(x, 0, 8.6)
		var d := (end - start).normalized()
		var n := int(start.distance_to(end) / 0.66)
		for i in n:
			var p := start + d * 0.66 * i
			p.y = Terrain.height_at(p.x, p.z)
			var yaw := atan2(-d.x, -d.z)
			if SnowTracks.can_print(p):
				st.add_print(st.boots(), p + Vector3(cos(yaw), 0, -sin(yaw)) * (0.12 if i % 2 == 0 else -0.12), yaw, 1.0, i % 2 == 0, 1.0, 1.0)
	ShineDirector.mark(end)
	if randf() < cfg.open_door_visitor and TimeManager.is_night():
		ThreatDirector.force_event("scurrier", randf_range(0.15, 0.5))
