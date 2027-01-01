class_name Player
extends CharacterBody3D

## Jeder Schritt (für Echo-Schritte des Wechselbalgs)
signal stepped(gait: String, pos: Vector3)
## First-Person-Steuerung (GDD 18.2): Gehen, Rennen, Ducken, Springen,
## Benutzen (E / R), Smartwatch-Lampe (F), Hände (Linksklick/Rechtsklick, 1–9, Mausrad).

@export var walk_speed: float = 3.0
@export var sprint_speed: float = 5.4
@export var crouch_speed: float = 1.6
@export var jump_velocity: float = 3.9
@export var mouse_sensitivity: float = 0.0022
## Fernglas: 0 = normal, 1 = voll herangezoomt
var _zoom: float = 0.0
## Wasser und Moor
var _last_dry: Vector3 = Vector3.INF
var _bog_time: float = 0.0
var _deep_warned: float = 0.0
## Im Zelt (TentCamp) – fürs Auskühlen und für die Gegner
var in_tent: Node = null
## Woran man gestorben ist (Todes-Bildschirm, data/ui/deaths.json): zuletzt gesetzt beim Schaden
var death_cause: String = ""
@export var interact_distance: float = 2.4

const STAND_HEIGHT := 1.75
const CROUCH_HEIGHT := 1.05
const EYE_OFFSET := 0.13
## Langsames Gehen (Alt): Anteil der normalen Gehgeschwindigkeit
const SLOW_FACTOR := 0.42
const RADIUS := 0.32

var head: Node3D
var camera: Camera3D
var flashlight: SpotLight3D  ## LED der Smartwatch (linke Hand)
var hands: PlayerHands
## Steuerung gesperrt (Menü offen, Schlaf, Sitzen …). Wer tot ist, bleibt gesperrt – auch wenn ein Menü,
## das sich gerade schließt, die Sperre aufheben will.
var _input_locked: bool = false
var input_locked: bool:
	get:
		return _input_locked or GameState.dead
	set(v):
		_input_locked = v
var health: float = 100.0
const MAX_HEALTH := 100.0
var current_interactable: Interactable = null
## Der Kollisionskörper, den das Fadenkreuz gerade trifft
var current_target_body: CollisionObject3D = null

var _ray: RayCast3D
var _shape: CollisionShape3D
var _capsule: CapsuleShape3D
var _height: float = STAND_HEIGHT
var _concealed: bool = false
var _cover_note_msec: int = -100000
var _rustle_msec: int = 0
var _bob_time: float = 0.0
var _last_prompt: String = ""
var _gravity: float = 9.8
var _shake: float = 0.0
## Angst (Christian 23.11.): Herzschlag, Zittern, lauter, weniger Puste – siehe Fear
var fear := Fear.new()
var _breath_fear_t: float = 0.0
var breath_fog: BreathFog         ## sichtbarer Atem in der Kälte
var focus := FocusBlur.new()
var _heart_timer: float = 0.0
var _exhausted: bool = false
## Gefahrenzone (z. B. Wucherung): 1 = stark verlangsamt; wird von außen gesetzt und klingt ab
var hazard: float = 0.0
## Schleichen (Stealth): wie gut man gerade zu sehen ist (0..1), Atem angehalten (Alt), zuletzt gemachtes Geräusch
var visibility: float = 0.3
var holding_breath: bool = false
var breath_held: float = 0.0          ## Sekunden, seit der Atem angehalten wird
var _gasp_block: float = 0.0
var last_noise_radius: float = 0.0
var last_noise_msec: int = -100000
## Wechselbalg hält dich fest und zieht (Changeling.pull_vector) – nur noch umsehen, nicht gehen
var grabbed_by: Node = null


## Hände bleiben bei jedem Sichtfeld gleich groß und am gleichen Fleck im Bild (gebaut sind sie für 75°).
func _fit_hands() -> void:
	var k := tan(deg_to_rad(Settings.fov) * 0.5) / tan(deg_to_rad(Settings.FOV_BASE) * 0.5)
	hands.fit = Vector3(k, k, 1.0)
	hands.scale = hands.fit * hands.squeeze


func _ready() -> void:
	name = "Player"
	add_to_group("player")
	EventBus.fear_spike.connect(fear.add_spike)
	health = Survival.health   # Gesundheit kommt aus dem Spielstand (zuletzt im Bett gespeichert)
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.35

	_capsule = CapsuleShape3D.new()
	_capsule.radius = RADIUS
	_capsule.height = STAND_HEIGHT
	_shape = CollisionShape3D.new()
	_shape.shape = _capsule
	_shape.position.y = STAND_HEIGHT * 0.5
	add_child(_shape)

	head = Node3D.new()
	head.name = "Head"
	head.position.y = STAND_HEIGHT - EYE_OFFSET
	add_child(head)

	camera = Camera3D.new()
	camera.fov = Settings.fov
	camera.near = 0.05
	camera.far = 1500.0
	head.add_child(camera)
	camera.current = true
	# Trugbilder (Ebene 2) sieht nur die Überwachungskamera, nicht der Spieler
	camera.cull_mask = 0xFFFFF & ~(1 << 1)

	_ray = RayCast3D.new()
	_ray.target_position = Vector3(0, 0, -interact_distance)
	_ray.add_exception(self)
	_ray.collide_with_areas = true
	camera.add_child(_ray)

	breath_fog = BreathFog.new()
	breath_fog.player = self
	camera.add_child(breath_fog)

	# Hände im Bild: rechts Faust/Gegenstand, links Smartwatch-Lampe und Bauhammer
	hands = PlayerHands.new()
	hands.player = self
	camera.add_child(hands)
	Settings.changed.connect(_fit_hands)
	_fit_hands()
	flashlight = hands.watch_light

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	EventBus.sleep_requested.connect(_on_sleep_requested)
	EventBus.sleep_finished.connect(_on_sleep_finished)
	EventBus.screen_shake.connect(_on_shake)
	GameState.player_died.connect(_on_died)


func _on_sleep_requested(_h: float) -> void:
	input_locked = true


## Tot (egal woran: Kreatur, Hunger, Kälte, Moor): nichts mehr anfassen, bis der Tag neu beginnt.
func _on_died() -> void:
	input_locked = true
	current_interactable = null
	set_flashlight(false)


func _on_shake(strength: float) -> void:
	_shake = maxf(_shake, strength)


func _on_sleep_finished() -> void:
	input_locked = false
	# Im Schlaf schaltet man die Uhr aus (Christian 14.11.): man wacht immer ohne Licht auf, LED-Modus
	if flashlight.visible:
		set_flashlight(false)
	if hands and hands.screen_mode:
		hands.screen_mode = false


## hidden_in = das Versteck, in dem man ist (HideSpot, auch während der Bewegung hinein/heraus) oder null.
var look_only: bool = false
var hidden_in: Node = null
var _f_down: bool = false
var _f_held: float = 0.0
var _f_used: bool = false
const LIGHT_MODE_HOLD := 0.5  ## Sekunden F halten, um den Licht-Modus zu wechseln
var held_time: float = 0.0  ## Sekunden, die der Spieler festgehalten wird (Bärenfalle)


## Versteckt (ganz im Versteck, nichts aufgerissen)?
func is_hidden() -> bool:
	return hidden_in != null and is_instance_valid(hidden_in) and hidden_in.call("hides_player")


## Getarnt im dichten Gebüsch (Christian): geduckt (oder Gebüsch höher als cover_stand_height), Licht aus, fast still.
## Gegner wittern einen dann erst aus ihrer cover_sniff_range. Wird jedes Physik-Bild neu bestimmt.
func is_concealed() -> bool:
	return _concealed


## Darf ein Gegner an dieser Stelle den Spieler wahrnehmen? (versteckt = nie, getarnt = nur ganz nah)
func detectable_from(from: Vector3, sniff_range: float) -> bool:
	if is_hidden():
		return false
	if _concealed:
		return from.distance_to(global_position) <= sniff_range
	return true


func _update_concealment() -> void:
	var was := _concealed
	_concealed = false
	if GameState.dead or light_shining() or in_tent != null or Cabin.is_inside(global_position):
		pass
	else:
		var h := Cover.at(global_position)
		if h > 0.0:
			var wc := TreeKit.cfg()
			var still := Vector2(velocity.x, velocity.z).length() <= wc.cover_max_speed
			_concealed = still and (_height < STAND_HEIGHT - 0.3 or h >= wc.cover_stand_height)
		elif RangerTower.blind_covers(global_position):
			_concealed = Vector2(velocity.x, velocity.z).length() <= TreeKit.cfg().cover_max_speed   # hinter dem Tuch auf dem Hochsitz
	var now := Time.get_ticks_msec()
	if _concealed and not was and now - _cover_note_msec > 25000 and Cover.at(global_position) > 0.0:
		_cover_note_msec = now
		EventBus.notify("Im dichten Gebüsch – getarnt, solange du still bleibst und kein Licht machst.", 2.5)
	# Wer schnell durchs Gebüsch läuft, raschelt (Gegner hören das)
	if not _concealed and now - _rustle_msec > 900 and Vector2(velocity.x, velocity.z).length() > 2.6 and Cover.at(global_position) > 0.0:
		_rustle_msec = now
		SoundBank.play_at(get_parent(), "twig_snap", global_position, Stealth.cfg().twig_volume_db - 2.0, randf_range(0.9, 1.1))
		make_noise(9.0 * (1.0 - Stealth.mask_at(global_position)))


func _unhandled_input(event: InputEvent) -> void:
	if look_only and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and event is InputEventMouseMotion:
		var ms := mouse_sensitivity * Settings.mouse
		rotate_y(-event.relative.x * ms)
		head.rotation.x = clampf(head.rotation.x - event.relative.y * ms, -1.2, 1.2)
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if input_locked:
			return
		if event is InputEventMouseButton and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		return
	if input_locked:
		return
	if event is InputEventMouseMotion:
		var sens := mouse_sensitivity * Settings.mouse * lerpf(1.0, 0.25, _zoom)
		rotate_y(-event.relative.x * sens)
		head.rotation.x = clampf(head.rotation.x - event.relative.y * sens, -1.45, 1.45)
	elif event.is_action_pressed("interact"):
		use_target(false)
	elif event.is_action_pressed("interact_secondary"):
		use_target(true)
	elif event.is_action_pressed("flashlight") and not event.is_echo():
		# kurz drücken = an/aus (beim Loslassen), gedrückt halten = Licht-Modus wechseln (siehe _process)
		_f_held = 0.0
		_f_down = true
		_f_used = false
	elif event.is_action_released("flashlight") and _f_down:
		_f_down = false
		if not _f_used:
			set_flashlight(not flashlight.visible)
			PlayerSounds.play(self, "flashlight", -6.0, randf_range(0.95, 1.05))


## E (oder R, secondary) auf das, was im Fadenkreuz ist.
## Der Tastendruck gilt danach als verbraucht: Sonst bekäme ihn im selben Augenblick auch noch die Bank
## oder der Schrank, in den man gerade gestiegen ist – und man stünde sofort wieder draußen.
func use_target(secondary: bool) -> void:
	if not current_interactable:
		return
	# R beim Bauen = drehen; R auf Gebautem = halten zum Abbauen (beides im BuildController)
	if secondary and (_building() or BuildController.can_dismantle(current_interactable)):
		get_viewport().set_input_as_handled()
		return
	if secondary:
		current_interactable.secondary_interact(self)
	else:
		current_interactable.interact(self)
	_update_prompt(true)
	get_viewport().set_input_as_handled()


func _building() -> bool:
	var bc := get_tree().get_first_node_in_group("build_controller") as BuildController
	return bc != null and bc.active


func set_flashlight(on: bool) -> void:
	hands.set_watch(on)   # auch im Schrank/Spind (Christian 12.11.: drinnen alles normal)


## F gedrückt halten: zwischen LED und weißem Display umschalten (nur wenn die Uhr leuchtet).
func _update_light_hold(delta: float) -> void:
	if not _f_down or _f_used:
		return
	if not Input.is_action_pressed("flashlight"):
		_f_down = false
		return
	_f_held += delta
	if _f_held >= LIGHT_MODE_HOLD and flashlight.visible:
		_f_used = true
		hands.toggle_screen_mode()
		PlayerSounds.play(self, "flashlight", -10.0, 1.3)
		EventBus.notify("Uhr: Display-Licht" if hands.screen_mode else "Uhr: LED-Lampe", 1.5)


func _physics_process(delta: float) -> void:
	_update_concealment()
	if hidden_in is HideSpot and is_instance_valid(hidden_in):
		_hide_physics(delta)
		_physics_tail(delta)
		return
	if not is_on_floor():
		velocity.y -= _gravity * delta

	var crouching := not input_locked and Input.is_action_pressed("crouch")
	if not crouching and _height < STAND_HEIGHT and _blocked_above():
		crouching = true
	var target_h := CROUCH_HEIGHT if crouching else STAND_HEIGHT
	_height = move_toward(_height, target_h, delta * 4.0)
	_capsule.height = _height
	_shape.position.y = _height * 0.5

	var input := Vector2.ZERO
	if not input_locked:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		if Input.is_action_just_pressed("jump") and is_on_floor() and not crouching and grabbed_by == null:
			velocity.y = jump_velocity
			Footsteps.play_jump(get_parent(), global_position)
	# Sicherung gegen „hängende“ Shift-Taste: rennen nur, wenn Shift wirklich gerade gedrückt ist
	var shift_down := Input.is_physical_key_pressed(KEY_SHIFT) or Input.is_key_pressed(KEY_SHIFT)
	if Input.is_action_pressed("sprint") and not shift_down:
		Input.action_release("sprint")
	var slow := not input_locked and Input.is_action_pressed("walk_slow")
	var wants_sprint := not crouching and not slow and not Inventory.overloaded() and not Survival.leg_hurt() and shift_down and Input.is_action_pressed("sprint") and input.y < 0.0 and not input_locked
	if Survival.stamina <= 0.0:
		_exhausted = true
	elif Survival.stamina > 30.0:
		_exhausted = false
	var sprinting := wants_sprint and not _exhausted and Survival.use_stamina(20.0 * delta * fear.sprint_drain())
	_update_breathing(sprinting)
	if not sprinting and not holding_breath:
		Survival.regen_stamina((14.0 if input.length() < 0.1 else 9.0) * delta)
	var speed := crouch_speed if crouching else (sprint_speed if sprinting else walk_speed)
	# Alt gedrückt: langsam und leise gehen (und dabei den Atem anhalten, siehe _update_breath_hold)
	if slow and not crouching:
		speed = walk_speed * SLOW_FACTOR
	# Bein verletzt: humpeln (langsamer, siehe Kopfwippen)
	if Survival.leg_hurt():
		speed *= Survival.cfg.leg_speed_factor
	speed *= 1.0 - 0.55 * hazard
	speed *= _wet_factor(delta)
	hazard = move_toward(hazard, 0.0, delta * 3.0)
	# In der Falle: festgehalten, danach humpelt man kurz
	if held_time > 0.0:
		held_time -= delta
		speed = 0.0 if held_time > 0.0 else speed
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var accel := 10.0 if is_on_floor() else 2.0
	velocity.x = lerpf(velocity.x, dir.x * speed, clampf(accel * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, dir.z * speed, clampf(accel * delta, 0.0, 1.0))
	if is_instance_valid(grabbed_by):
		var pv: Vector3 = grabbed_by.call("pull_vector")
		velocity.x = pv.x
		velocity.z = pv.z
	elif grabbed_by != null:
		grabbed_by = null
	var fall_speed := -velocity.y
	var was_airborne := not is_on_floor()
	_step_up(delta)
	move_and_slide()
	# Landung nach Sprung oder Sturz, je nach Untergrund
	if was_airborne and is_on_floor() and fall_speed > 3.0:
		var extra := clampf((fall_speed - 3.0) * 1.5, 0.0, 6.0)
		Footsteps.play_landing(get_parent(), global_position, extra)
		# Harter Sturz (z. B. vom Hochsitz): das Bein
		if fall_speed > 9.5:
			take_damage((fall_speed - 9.5) * 6.0 + 8.0, global_position + Vector3(0, -1, 0), "fall")
			Survival.hurt_leg()

	# Kopfwippen beim Gehen
	var horizontal := Vector2(velocity.x, velocity.z).length()
	var bob := 0.0
	if is_on_floor() and horizontal > 0.3:
		var before := sin(_bob_time)
		_bob_time += delta * horizontal * 2.2
		bob = sin(_bob_time) * 0.046 * clampf(horizontal / walk_speed, 0.0, 1.5)
		# Humpeln: auf dem kranken Bein sackt man tiefer ein
		if Survival.leg_hurt() and sin(_bob_time * 0.5) < 0.0:
			bob = -absf(bob) * 2.6
		# Ein Schritt bei jedem Nulldurchgang der Kopfbewegung (links, rechts)
		if signf(before) != signf(sin(_bob_time)):
			_footstep(horizontal, crouching, slow)
	head.position.y = lerpf(head.position.y, _height - EYE_OFFSET + bob, clampf(delta * 12.0, 0.0, 1.0))
	# Leichtes Wiegen beim Gehen (Kopf neigt sich mit jedem Schritt ein wenig zur Seite)
	var sway := cos(_bob_time * 0.5) * (0.02 if Survival.leg_hurt() else 0.009) * clampf(horizontal / walk_speed, 0.0, 1.5)
	camera.rotation.z = lerpf(camera.rotation.z, sway, clampf(delta * 6.0, 0.0, 1.0))
	_update_lean(delta)

	# Durchgefallen? Zurück auf den Hof – außer in der Kammer des Wurzelknotens (liegt absichtlich tief)
	if global_position.y < Terrain.height_at(global_position.x, global_position.z) - 25.0 and not RootChamber.is_inside(global_position):
		global_position = Vector3(-3.0, 1.0, 11.5)
		velocity = Vector3.ZERO

	_update_interaction()
	_physics_tail(delta)


## Treppenstufen von selbst hinaufgehen (22.12.: an jeder Stufe über 11 cm blieb man hängen und musste springen – Türschwellen,
## Containerstufen, Bordsteine). Nur aus dem Laufen heraus, nur auf festem Boden, nur bis STEP_HEIGHT und nur, wenn oben
## Platz und eine begehbare Fläche ist. Der Kopf gleitet nach (head.position folgt der Höhe weich).
const STEP_HEIGHT := 0.3

func _step_up(delta: float) -> void:
	if not is_on_floor() or velocity.y > 0.01 or grabbed_by != null:
		return
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length() < 0.4:
		return
	var motion := flat * delta
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, motion, hit) or hit.get_normal().angle_to(Vector3.UP) <= floor_max_angle:
		return   # frei oder begehbarer Hang
	var up := global_transform.translated(Vector3(0, STEP_HEIGHT, 0))
	if test_move(global_transform, Vector3(0, STEP_HEIGHT, 0)):
		return   # Decke zu niedrig
	var reach := flat.normalized() * maxf(motion.length(), 0.09)
	if test_move(up, reach):
		return   # oben ist auch zu: Wand, Zaun, Möbel
	var down := KinematicCollision3D.new()
	if not test_move(up.translated(reach), Vector3(0, -STEP_HEIGHT, 0), down):
		return
	var rise := STEP_HEIGHT + down.get_travel().y
	# Kante oder Fläche? Die Mitte des Körpers muss über etwas Begehbarem stehen, sonst klettert man an schrägen Felsen hoch
	if rise < 0.03 or down.get_normal().angle_to(Vector3.UP) > deg_to_rad(62.0):
		return
	global_position += Vector3(0, rise + 0.005, 0)
	head.position.y -= rise   # Augen bleiben, wo sie waren, und gleiten nach oben


## Im Versteck (HideSpot, Christian 24.11.): kein Laufen, keine Schwerkraft. WASD bewegt einen ein wenig im kleinen
## Raum des Verstecks, Strg duckt, Y/X lehnt, E führt hinaus (über current_interactable = das Versteck).
var hide_offset := Vector2.ZERO


func _hide_physics(delta: float) -> void:
	var spot := hidden_in as HideSpot
	velocity = Vector3.ZERO
	if not holding_breath:
		Survival.regen_stamina(14.0 * delta)   # im Versteck kommt man wieder zu Atem
	if not spot.settled:
		return   # die Bewegung hinein/heraus läuft gerade (Tween)
	# Hat einen etwas anderes woandershin versetzt (Teleport, Entführung, Test)? Dann ist man nicht mehr im Versteck.
	if global_position.distance_to(spot.anchor_global(hide_offset)) > 1.5:
		spot.exit(self, true)
		return
	var input := Vector2.ZERO
	if not input_locked:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	# Eingabe in Blickrichtung → in die Lage des Verstecks umrechnen
	var world := global_transform.basis * Vector3(input.x, 0, input.y)
	var local := spot.global_basis.inverse() * world
	hide_offset += Vector2(local.x, local.z) * 0.5 * delta
	hide_offset = Vector2(clampf(hide_offset.x, -spot.move.x, spot.move.x), clampf(hide_offset.y, -spot.move.y, spot.move.y))
	global_position = spot.anchor_global(hide_offset)
	var crouch := not input_locked and Input.is_action_pressed("crouch")
	var eye_h := spot.eye - (spot.crouch_drop if crouch else 0.0)
	head.position.y = lerpf(head.position.y, eye_h, clampf(delta * 8.0, 0.0, 1.0))
	_update_lean(delta)
	current_interactable = spot
	current_target_body = null
	_update_prompt(false)


func _physics_tail(delta: float) -> void:
	_update_mind(delta)
	var starve := Survival.starvation_damage()
	if starve > 0.0:
		health -= starve * delta
		if health <= 0.0 and not GameState.dead:
			death_cause = "cold" if Survival.warmth < Survival.cfg.freeze_below else ("thirst" if Survival.thirst <= 0.0 else "hunger")
			GameState.kill_player()
	elif Survival.hunger > 30.0 and Survival.thirst > 30.0 and health < Survival.cfg.passive_heal_cap:
		# Von selbst heilt man nur langsam und nicht ganz (Christian 23.11.)
		health = minf(health + Survival.cfg.passive_heal_per_hour * TimeManager.get_hours_per_second() * delta, Survival.cfg.passive_heal_cap)


## Um die Ecke lehnen: Y = links, X = rechts. Vor einer Wand lehnt man nur so weit, wie Platz ist.
var _lean: float = 0.0
const LEAN_OFFSET := 0.42
const LEAN_ROLL := 11.0


func _update_lean(delta: float) -> void:
	var want := 0.0
	if not input_locked and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if Input.is_key_pressed(KEY_Y):
			want -= 1.0
		if Input.is_key_pressed(KEY_X):
			want += 1.0
	_lean = move_toward(_lean, want, delta * 4.5)
	var room := LEAN_OFFSET
	if absf(_lean) > 0.01:
		var origin := global_position + Vector3(0, head.position.y, 0)
		var side := global_transform.basis.x * signf(_lean)
		var q := PhysicsRayQueryParameters3D.create(origin, origin + side * (LEAN_OFFSET + 0.2))
		q.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			room = clampf(origin.distance_to(hit["position"]) - 0.2, 0.0, LEAN_OFFSET)
	head.position.x = _lean * room
	head.rotation.z = -_lean * deg_to_rad(LEAN_ROLL) * (0.4 + 0.6 * room / LEAN_OFFSET)


var _shake_t: float = 0.0


## Frieren (Survival.shiver 0..1): ein Schauer von gut einer Sekunde, der den Körper schüttelt – etwa 3 Mal je Sekunde (26.12., vorher 7).
func shiver_wave() -> Vector2:
	var k := Survival.shiver
	if k <= 0.001:
		return Vector2.ZERO
	return Vector2(sin(_shake_t * 19.0) + sin(_shake_t * 13.0 + 0.9) * 0.5, sin(_shake_t * 16.0 + 1.7)) * k * 0.8


func _process(delta: float) -> void:
	# Schleichen: Atem anhalten und Sichtbarkeit laufen auch im Sitzen, auf der Couch oder am Monitor weiter
	_update_breath_hold(delta)
	# F halten = LED ↔ Display – auch im Zelt, im Sitzen, im Schrank (dort ruht _physics_process)
	_update_light_hold(delta)
	visibility = Stealth.visibility(self)
	# Kamerawackeln
	_shake = move_toward(_shake, 0.0, delta * 1.5)
	# dazu die ganz leichte Kopfbewegung im Stehen (LiveWorld: Atem + Schwanken)
	# (als winzige Drehung, nicht als Bildversatz: der Versatz ließ die nahen Hände stark zittern, die ferne Welt
	# aber gar nicht – Christians Fehler vom 18.12.)
	# Christian 24.12.: „Ich zittere auf 90.000 BPM“ – das Wackeln sprang in jedem Bild an eine neue Zufallsstelle (bei 70–120 Bildern/s ein
	# Flimmern). Jetzt schwingt der Kopf in wenigen festen Takten. Christian 26.12.: immer noch zu schnell – Tempo und Ausschlag stehen
	# in FearConfig (shake_speed ≈ Schwingungen je Sekunde, shake_deg).
	_shake_t += delta
	var sh := _shake * deg_to_rad(Fear.cfg().shake_deg)
	var st := _shake_t * Fear.cfg().shake_speed * TAU / 50.0   # Grundtakte unten sind rund 50 rad/s
	var sv := shiver_wave()
	camera.rotation.y = LiveWorld.head.x + (sin(st * 47.0) + sin(st * 67.0 + 1.3) * 0.6) * sh + sv.x * deg_to_rad(0.16)
	camera.rotation.x = LiveWorld.head.y + (sin(st * 53.0 + 0.7) + sin(st * 38.0 + 2.1) * 0.6) * sh + sv.y * deg_to_rad(0.12)
	camera.rotation.z = sin(st * 41.0) * sh * 0.5
	# Angst (Fear): Wesen gesehen/gehört, Dunkelheit, Treffer, Schreck – Herzschlag wird schneller und lauter
	fear.update(self, delta)
	var fl := fear.level
	if fl > Fear.cfg().heart_from:
		_heart_timer -= delta
		if _heart_timer <= 0.0:
			_heart_timer = lerpf(1.1, 0.38, fl)
			PlayerSounds.play(self, "heartbeat", lerpf(Fear.cfg().heart_db.x, Fear.cfg().heart_db.y, fl), lerpf(0.95, 1.15, fl))
			fear.beat = 1.0
	# Große Angst: der Atem geht schwer und hörbar (Alt hält ihn an)
	if fear.betrays_breath() and not holding_breath and not _out_of_breath and not GameState.dead and not EventBus.sleeping:
		_breath_fear_t -= delta
		if _breath_fear_t <= 0.0:
			_breath_fear_t = randf_range(2.6, 4.0)
			PlayerSounds.play_phrase(self, "breath", lerpf(-24.0, -13.0, fl), randf_range(1.6, 2.4))
	EventBus.fear_changed.emit(fl)


func _footstep(speed: float, crouching: bool = false, slow: bool = false) -> void:
	var gait := "sneak" if crouching or speed < crouch_speed + 0.4 else ("run" if speed > walk_speed + 0.5 else "walk")
	Footsteps.play(get_parent(), global_position, gait)
	stepped.emit(gait, global_position)
	# Wie laut war der Schritt? Gangart × Untergrund, Wind und Regen übertönen (Stealth)
	var noise_gait := "slow" if slow and gait == "sneak" and not crouching else gait
	var surface := Footsteps.surface_at(global_position)
	var r := Stealth.step_radius(global_position, noise_gait, surface)
	var sc := Stealth.cfg()
	# Knarrende Diele im Haus: beim normalen Gehen immer, leise nur manchmal
	if Stealth.creaky_board(global_position):
		var soft := noise_gait in ["sneak", "slow"]
		if not soft or randf() < sc.creak_soft_chance:
			SoundBank.play_at(get_parent(), "board_creak", global_position, -10.0 if soft else -2.0, randf_range(0.9, 1.08))   # kurzes Knarzen
			r = maxf(r, sc.creak_soft_radius if soft else sc.creak_radius)
	# Im Wald knackt manchmal ein Ast
	elif surface == "forest" and noise_gait in ["walk", "run"] and randf() < sc.twig_chance:
		SoundBank.play_at(get_parent(), "twig_snap", global_position, sc.twig_volume_db, randf_range(0.9, 1.1))   # knackt sofort (Christian 10.12.: leiser)
		r *= sc.twig_factor
	if r >= 1.0:
		make_noise(r)


## Geräusch des Spielers: Gegner hören es (EventBus.noise_made); die Schleich-Anzeige zeigt es.
func make_noise(radius: float) -> void:
	if radius <= 0.0:
		return
	radius *= fear.noise_factor()   # Angst macht fahrig und laut
	last_noise_radius = radius
	last_noise_msec = Time.get_ticks_msec()
	EventBus.noise_made.emit(global_position, radius)


## Atem anhalten (Christian: Alt = langsam gehen und Atem anhalten zugleich). Kostet Ausdauer, das Herz schlägt
## lauter; ist die Puste weg, schnappt man hörbar nach Luft und kann eine Weile nicht mehr anhalten.
func _update_breath_hold(delta: float) -> void:
	var sc := Stealth.cfg()
	_gasp_block = maxf(_gasp_block - delta, 0.0)
	var want := Input.is_action_pressed("walk_slow") and not GameState.dead and not EventBus.sleeping \
			and not get_tree().paused and _gasp_block <= 0.0
	if want and Survival.stamina <= sc.breath_gasp_at:
		_gasp()
		want = false
	if want:
		Survival.use_stamina(sc.breath_drain * delta * fear.breath_drain())
		breath_held += delta
	elif holding_breath and breath_held > 1.5 and _gasp_block <= 0.0:
		PlayerSounds.play_phrase(self, "breath", -24.0, 1.2)   # leise ausatmen
	if not want:
		breath_held = 0.0
	holding_breath = want


func _gasp() -> void:
	var sc := Stealth.cfg()
	_gasp_block = sc.breath_recover
	breath_held = 0.0
	PlayerSounds.play_phrase(self, "breath", -6.0, 2.2)
	make_noise(sc.gasp_radius * (1.0 - Stealth.mask_at(global_position)))
	EventBus.notify("Keine Luft mehr – du schnappst laut nach Atem.", 2.0)


## Außer Atem (nach dem Rennen): man atmet hörbar
func panting() -> bool:
	return _out_of_breath


func crouching() -> bool:
	return _height < STAND_HEIGHT - 0.3


func body_height() -> float:
	return _height


## Lehnt man gerade deutlich zur Seite (Y/X)?
func leaning() -> bool:
	return absf(_lean) > 0.4


## Außer Atem: nach langem Rennen schweres Atmen, bis die Ausdauer wieder da ist.
var _out_of_breath: bool = false
var _breath_player: AudioStreamPlayer = null


func _update_breathing(sprinting: bool) -> void:
	# setzt früh ein, bleibt aber zunächst leise und wird mit der Erschöpfung lauter
	if sprinting and Survival.stamina < 65.0:
		_out_of_breath = true
	elif Survival.stamina > 85.0 or GameState.dead:
		_out_of_breath = false
	if _out_of_breath and not is_instance_valid(_breath_player):
		var strength := 1.0 - clampf(Survival.stamina / 85.0, 0.0, 1.0)
		_breath_player = PlayerSounds.play_phrase(self, "breath", lerpf(-26.0, -10.0, strength), randf_range(3.0, 4.5))


## --- Blick der Kreatur ins Hirn -------------------------------------------
## Die Kreatur ruft mind_gaze() in jedem Physik-Schritt, solange der Spieler sie ansieht.
var mind: float = 0.0
## Zusätzliche Verzerrung ohne Schaden (z. B. Kinderstimmen in der Belagerungsnacht)
var mind_extra: float = 0.0
var _gazed: bool = false
var _mind_audio: AudioStreamPlayer
var _mind_shown: float = -1.0


func mind_gaze() -> void:
	Bestiary.note("creature_mind")
	_gazed = true


func _update_mind(delta: float) -> void:
	var cfg := CreatureConfig.get_default()
	if _gazed and not GameState.dead:
		mind = minf(mind + delta / maxf(cfg.mind_rise_time, 0.1), 1.0)
	else:
		mind = maxf(mind - delta / maxf(cfg.mind_fall_time, 0.1), 0.0)
	_gazed = false
	if mind > 0.02 and not GameState.dead:
		var damp := float(Research.gadget("mind_dampener", "damage_factor", 0.45)) if Inventory.count("mind_dampener") > 0 else 1.0
		health -= cfg.mind_damage_per_second * mind * delta * damp
		_shake = maxf(_shake, mind * 0.25)
		if health <= 0.0:
			death_cause = "mind"
			input_locked = true
			set_flashlight(false)
			GameState.kill_player()
	# Sichtfeld pumpt leicht mit; Fernglas (Q halten) zoomt heran
	var zooming := not input_locked and Input.is_action_pressed("zoom") and Inventory.count("binoculars") > 0
	_zoom = move_toward(_zoom, 1.0 if zooming else 0.0, delta * 4.0)
	var shown := maxf(mind, mind_extra)
	camera.fov = lerpf(Settings.fov, 16.0, _zoom * _zoom * (3.0 - 2.0 * _zoom)) + sin(Time.get_ticks_msec() * 0.007) * 5.0 * shown
	# Fernglas: Nahes verschwimmt; beim Lesen und nahen Hinsehen verschwimmt der Hintergrund (Christian 23.12.)
	focus.update(self, delta, _zoom)
	# Christian 20.12.: Das Bild blieb nach einer Begegnung dauerhaft „verschoben“ (Farbsäume). Der letzte kleine Rest
	# (unter 0,005) wurde nie an den Bildfilter gemeldet – der Filter blieb dann auf z. B. 0,004 stehen. Null wird jetzt immer gemeldet.
	if absf(shown - _mind_shown) > 0.005 or (shown <= 0.0 and _mind_shown != 0.0):
		_mind_shown = shown
		get_tree().call_group("retro_filter", "set_mind", shown)
	if _mind_audio == null:
		var st := CreatureSounds.pick("mind")
		if st == null:
			return
		if st is AudioStreamOggVorbis:
			st = st.duplicate()
			(st as AudioStreamOggVorbis).loop = true
		_mind_audio = AudioStreamPlayer.new()
		_mind_audio.stream = st
		_mind_audio.volume_db = -60.0
		add_child(_mind_audio)
	if shown > 0.01:
		if not _mind_audio.playing:
			_mind_audio.play()
		_mind_audio.volume_db = linear_to_db(clampf(shown * 1.2, 0.001, 1.0)) + 2.0
	elif _mind_audio.playing:
		_mind_audio.stop()


## Leuchtet die Uhr-Lampe gerade wirklich (nicht nur eingeschaltet, sondern nicht gestört)?
func light_shining() -> bool:
	return flashlight.visible and hands.light_shining()


## floor_health: nie unter diesen Wert (Sucher/Zelt töten nicht – gilt auch nach SurvivalConfig.damage_factor)
func take_damage(amount: float, from: Vector3, cause: String = "", floor_health: float = -INF) -> void:
	if GameState.dead:
		return
	if cause != "":
		death_cause = cause
	amount *= Survival.cfg.damage_factor   # härtere Treffer (SurvivalConfig)
	var f := hands.block_factor(from)
	if f < 1.0:
		amount *= f
		SoundBank.play_ui(self, "thud", -4.0, 0.8)
	if floor_health > -INF:
		amount = minf(amount, maxf(health - floor_health, 0.0))
	health -= amount
	if HandGrime.current and cause != "":
		HandGrime.current.hurt(amount)
	fear.add_spike(clampf(amount / Fear.cfg().hurt_scale, 0.3, 1.0))
	if cause == "trap" or (amount >= Survival.cfg.leg_hit_min and randf() < Survival.cfg.leg_chance):
		Survival.hurt_leg()
	EventBus.player_hurt.emit(amount)
	SoundBank.play_ui(self, "hurt", -2.0, randf_range(0.9, 1.1))
	var push := global_position - from
	push.y = 0.0
	velocity += push.normalized() * 4.0 + Vector3(0, 2.0, 0)
	if health > 0.0:
		HitStop.hurt(amount)
	if health <= 0.0:
		input_locked = true
		set_flashlight(false)
		GameState.kill_player()


func _blocked_above() -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3(0, _height, 0)
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, STAND_HEIGHT - _height + 0.05, 0))
	query.exclude = [get_rid()]
	return not space.intersect_ray(query).is_empty()


func _update_interaction() -> void:
	var found: Interactable = null
	var body: CollisionObject3D = null
	if not input_locked and _ray.is_colliding():
		body = _ray.get_collider() as CollisionObject3D
		var node: Node = body
		while node != null and not (node is Interactable):
			node = node.get_parent()
		found = node as Interactable
	if found != current_interactable:
		current_interactable = found
	current_target_body = body if found else null
	_update_prompt(false)


## Ziel und Hinweis sofort löschen (Hinlegen: danach läuft `_physics_process` nicht mehr und der alte Hinweis bliebe stehen).
func clear_target() -> void:
	current_interactable = null
	current_target_body = null
	_last_prompt = ""
	EventBus.interaction_prompt_changed.emit("")


## Wohin schaut der Spieler gerade? {"position", "normal"} oder leer.
func aim_point() -> Dictionary:
	if _ray and _ray.is_colliding():
		return {"position": _ray.get_collision_point(), "normal": _ray.get_collision_normal()}
	return {}


## Gibt es gerade etwas Benutzbares im Fadenkreuz? (für den feinen Rahmen im HUD)
func has_usable_target() -> bool:
	return current_interactable != null and is_instance_valid(current_target_body) and _last_prompt != ""


func _update_prompt(force: bool) -> void:
	if _building():
		return
	var text := ""
	if in_tent != null and is_instance_valid(in_tent) and in_tent.has_method("inside_prompt"):
		if bool(in_tent.call("asks")) or EventBus.sleeping or input_locked:
			return
		text = String(in_tent.call("inside_prompt"))
	elif current_interactable:
		text = current_interactable.get_prompt(self)
		var second := current_interactable.get_secondary_prompt(self)
		if second != "":
			text += "\n" + second
	if force or text != _last_prompt:
		_last_prompt = text
		EventBus.interaction_prompt_changed.emit(text)


## Für den späteren Save Manager.
func get_state() -> Dictionary:
	# Gespeichert wird auch im Bett, im Zelt, im Sitzen oder im Versteck (Speichern bei jedem Schlaf + morgens):
	# dann zählt die Stelle, an der man danach wieder steht – nicht die Liegestelle im Bett oder im Zelt.
	var pos := global_position
	if hidden_in != null and is_instance_valid(hidden_in) and hidden_in.has_method("front_point"):
		pos = hidden_in.front_point(float(hidden_in.get("exit_dist")))
	elif in_tent != null and is_instance_valid(in_tent) and in_tent.has_method("exit_point"):
		pos = in_tent.exit_point()
	elif has_meta("stand_from"):
		pos = get_meta("stand_from")
	return {"position": pos, "yaw": rotation.y, "pitch": head.rotation.x, "flashlight": flashlight.visible}


## Wasser und Moor: waten macht langsam, tiefes Wasser lässt einen nicht hinein (kein Schwimmen),
## abseits der Moorstege sinkt man ein.
func _wet_factor(delta: float) -> float:
	var p := global_position
	var ground := Terrain.height_at(p.x, p.z)
	var depth := Terrain.water_level_at(p.x, p.z) - p.y
	var f := 1.0
	if depth > 0.3:
		f *= lerpf(1.0, 0.45, smoothstep(0.3, 1.1, depth))
		Survival.set_wet()
	if depth > 1.2 and _last_dry != Vector3.INF:
		global_position = _last_dry
		velocity = Vector3.ZERO
		_deep_warned -= delta
		if _deep_warned <= 0.0:
			_deep_warned = 4.0
			EventBus.notify("Zu tief – hier kann ich nicht weiter.", 2.0)
	elif depth < 0.9 and is_on_floor():
		_last_dry = p
	# Moor: nur, wer wirklich im Schlamm steht (nicht auf dem Steg)
	var bog := WorldMap.bog_factor(p.x, p.z)
	if bog > 0.35 and is_on_floor() and p.y < ground + 0.15:
		f *= 0.4
		_bog_time += delta
		if _bog_time > 4.0:
			health -= 5.0 * delta
			if int(_bog_time * 2.0) % 6 == 0:
				EventBus.notify("Ich sinke ein! Zurück auf den Steg!", 1.0)
			if health <= 0.0 and not GameState.dead:
				death_cause = "bog"
				input_locked = true
				GameState.kill_player()
	else:
		_bog_time = maxf(_bog_time - delta * 2.0, 0.0)
	return f
