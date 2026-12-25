class_name IntroScene
extends Node3D
## Spielbares Intro (Christian 26.11.): Christian sitzt abends im Büro, draußen Regen. Das Handy klingelt – Stefanie.
## Man nimmt selbst ab [E], wählt zweimal eine Antwort (1/2), hört im Dunkeln den Unfall, die Uhr springt,
## das Handy vibriert: die Polizei. Danach Zeilen auf Schwarz in Schreibmaschine (Unfall, Beerdigung, Rückzug,
## die Hütte). Texte: data/story/intro.json. Esc halten = überspringen. Am Ende GameState.finish_intro().

enum Step { WAIT, RING, CALL, AFTER, CRASH, RING2, POLICE, EPILOGUE, DONE }

const SEAT := Vector3(0.0, 1.18, 0.38)
const PHONE_POS := Vector3(0.36, 0.79, -0.42)
const SKIP_HOLD := 1.2

static var preview_step := -1   ## Vorschaubilder: direkt in einen Abschnitt springen

var data: Dictionary
var step: int = Step.WAIT
var _cam: Camera3D
var _yaw := 0.0
var _pitch := -0.18
var _t := 0.0
var _phone_screen: StandardMaterial3D
var _clock3d: Label3D
var office: IntroOffice
var _caller := ""

# Bildschirm
var _ui: CanvasLayer
var _fade: ColorRect
var _prompt: Label
var _who: Label
var _line: Label
var _thought: Label
var _choices: VBoxContainer
var _epi: Label
var _skip: Label
var _skip_t := 0.0

# Ton
var _rain: AudioStreamPlayer
var _ring: AudioStreamPlayer
var _buzz: AudioStreamPlayer

var _lines: Array = []
var _li := -1
var _line_t := 0.0
var _choice_wait := false
var _flash_t := 6.0


func _ready() -> void:
	Music.set_override("")   # Büro/Telefon ohne Musik, erst der Nachspann
	data = DataDB.load_json("res://data/story/intro.json")
	_caller = String(data.get("caller", ""))
	_build_room()
	_build_ui()
	_build_sound()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().paused = false
	_fade.color.a = 1.0
	create_tween().tween_property(_fade, "color:a", 0.0, 2.5)
	if preview_step >= 0:
		_fade.color.a = 0.0
		_set_step(preview_step)


# --- Raum ---------------------------------------------------------------------------------

func _build_room() -> void:
	office = IntroOffice.new()
	office.name = "Office"
	add_child(office)
	office.build(PHONE_POS, String(data.get("office_clock", "18:39")))
	_phone_screen = office.phone_screen
	_clock3d = office.clock
	_cam = Camera3D.new()
	_cam.fov = 62
	_cam.position = SEAT
	add_child(_cam)
	_apply_look()


## Anzeige auf dem Handy: Name groß, darunter der Zustand; Knöpfe nur beim Klingeln
func _phone(who: String, state: String, ringing: bool = false) -> void:
	office.phone_name.text = who
	office.phone_name.pixel_size = minf(0.0185, 0.17 / maxf(who.length(), 1.0)) / 64.0   # lange Namen passen aufs Display
	office.phone_state.text = state
	office.show_buttons(ringing)


# --- Bildschirm und Ton ------------------------------------------------------------------

func _build_ui() -> void:
	_ui = CanvasLayer.new()
	add_child(_ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root)
	_prompt = UiStyle.label(root, "ui_bold", 26, UiStyle.INK)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.anchor_right = 1.0
	_prompt.anchor_top = 0.56
	_prompt.anchor_bottom = 0.56
	var sub := VBoxContainer.new()
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.anchor_left = 0.18
	sub.anchor_right = 0.82
	sub.anchor_top = 0.74
	sub.anchor_bottom = 0.74
	sub.add_theme_constant_override("separation", 4)
	root.add_child(sub)
	_who = UiStyle.label(sub, "ui_bold", 20, UiStyle.EMBER)
	_who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line = UiStyle.label(sub, "ui", 32, UiStyle.INK)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_thought = UiStyle.label(root, "thought", 40, UiStyle.INK)
	_thought.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_thought.anchor_right = 1.0
	_thought.anchor_top = 0.68
	_thought.anchor_bottom = 0.68
	_choices = VBoxContainer.new()
	_choices.anchor_left = 0.25
	_choices.anchor_right = 0.75
	_choices.anchor_top = 0.72
	_choices.anchor_bottom = 0.72
	_choices.add_theme_constant_override("separation", 10)
	root.add_child(_choices)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_fade)
	_epi = UiStyle.label(root, "type", 34, UiStyle.INK, "")
	_epi.add_theme_constant_override("outline_size", 0)
	_epi.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_epi.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_epi.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_epi.anchor_left = 0.2
	_epi.anchor_right = 0.8
	_epi.anchor_top = 0.3
	_epi.anchor_bottom = 0.7
	_epi.visible_ratio = 0.0
	_skip = UiStyle.label(root, "ui", 16, UiStyle.INK_DIM, String(data.get("skip_hint", "")))
	_skip.anchor_left = 1.0
	_skip.anchor_right = 1.0
	_skip.anchor_top = 1.0
	_skip.anchor_bottom = 1.0
	_skip.offset_left = -380
	_skip.offset_right = -30
	_skip.offset_top = -46
	_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _build_sound() -> void:
	_rain = _player(SoundBank.get_sound("rain"), -15.0)
	_rain.play()
	var hum := _player(SoundBank.get_sound("light_buzz"), -32.0)
	hum.play()
	_ring = _player(_ringtone(), -8.0)
	_buzz = _player(_vibrate(), -10.0)


func _player(s: AudioStream, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	add_child(p)
	return p


## Klingelton: kleine Marimba-Melodie, dann Pause (Schleife).
static func _ringtone() -> AudioStreamWAV:
	var rate := SoundBank.RATE
	var notes := [659.3, 830.6, 987.8, 1318.5, 987.8, 1318.5]
	var b := PackedFloat32Array()
	b.resize(int(rate * 2.4))
	for n in notes.size():
		var start := int(rate * 0.17 * n)
		for i in int(rate * 0.5):
			if start + i >= b.size():
				break
			var t := float(i) / rate
			var f: float = notes[n]
			b[start + i] += (sin(TAU * f * t) + 0.35 * sin(TAU * f * 4.0 * t) * exp(-t * 30.0)) * exp(-t * 9.0) * 0.32
	return SoundBank._to_wav(b, true)


## Vibrieren auf der Tischplatte: tiefes Brummen in Stößen.
static func _vibrate() -> AudioStreamWAV:
	var rate := SoundBank.RATE
	var b := PackedFloat32Array()
	b.resize(int(rate * 2.0))
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for i in b.size():
		var t := float(i) / rate
		var on := 1.0 if fmod(t, 1.0) < 0.45 else 0.0
		b[i] = on * (signf(sin(TAU * 165.0 * t)) * 0.25 + (r.randf() - 0.5) * 0.15) * (0.6 + 0.4 * sin(TAU * 31.0 * t))
	return SoundBank._to_wav(b, true)


## Reifen auf nasser Straße: rauschendes Kreischen, das ansteigt und abreißt.
static func _skid() -> AudioStreamWAV:
	var rate := SoundBank.RATE
	var b := PackedFloat32Array()
	b.resize(int(rate * 1.4))
	var r := RandomNumberGenerator.new()
	r.seed = 99
	var lp := 0.0
	for i in b.size():
		var t := float(i) / rate
		var k := t / 1.4
		lp = lerpf(lp, r.randf() - 0.5, 0.35)
		var tone := sin(TAU * (900.0 + 500.0 * k) * t + 3.0 * sin(TAU * 7.0 * t))
		b[i] = (lp * 0.5 + tone * 0.18) * smoothstep(0.0, 0.25, k) * (1.0 - smoothstep(0.85, 1.0, k))
	return SoundBank._to_wav(b, false)


# --- Ablauf ------------------------------------------------------------------------------

func _set_step(s: int) -> void:
	step = s
	_t = 0.0
	match s:
		Step.RING:
			_caller = String(data.get("caller", ""))
			_phone(_caller, "ruft an", true)
			_ring.play()
		Step.CALL:
			_ring.stop()
			SoundBank.play_ui(self, "switch", -12.0)
			_phone(_caller, "0:00")
			_start_lines(Array(data.get("call", [])))
			# hinten auf der Straße fährt ein Sattelzug vorbei – kein Wort dazu
			get_tree().create_timer(11.0).timeout.connect(func() -> void:
				if step == Step.CALL:
					office.pass_truck())
		Step.AFTER:
			_phone(_caller, "Anruf beendet")
			_show_thought(String(data.get("after_call", "")))
		Step.CRASH:
			var tw := create_tween()
			tw.tween_property(_fade, "color:a", 1.0, 1.5)
			tw.tween_interval(1.2)
			tw.tween_callback(func() -> void:
				var p := _player(_skid(), -6.0)
				p.play())
			tw.tween_interval(1.25)
			tw.tween_callback(func() -> void:
				SoundBank.play_ui(self, "bang", 0.0)
				SoundBank.play_ui(self, "glass_break", -3.0)
				_rain.volume_db = -60.0)
			tw.tween_interval(0.25)
			tw.tween_callback(func() -> void: SoundBank.play_ui(self, "thud", -2.0))
			tw.tween_interval(3.2)
			tw.tween_callback(func() -> void:
				_rain.volume_db = -15.0
				_clock3d.text = String(data.get("later_clock", "19:58"))
				_caller = String(data.get("police_caller", ""))
				_phone(_caller, "ruft an", true)
				_set_step(Step.RING2))
			tw.tween_property(_fade, "color:a", 0.0, 1.5)
		Step.RING2:
			_buzz.play()
		Step.POLICE:
			_buzz.stop()
			_phone(_caller, "0:00")
			_start_lines(Array(data.get("police", [])))
		Step.EPILOGUE:
			_who.text = ""
			_line.text = ""
			_prompt.text = ""
			_epilogue()


func _process(delta: float) -> void:
	_t += delta
	_update_skip(delta)
	if step == Step.EPILOGUE or step == Step.DONE:
		return
	_flash(delta)
	_apply_look()
	match step:
		Step.WAIT:
			if _t > 3.0:
				_set_step(Step.RING)
		Step.RING, Step.RING2:
			var pulse := 0.5 + 0.5 * sin(_t * 7.0)
			_phone_screen.emission = Color(0.07, 0.26, 0.2) if step == Step.RING else Color(0.16, 0.18, 0.24)
			_phone_screen.emission_energy_multiplier = 0.6 + 1.4 * pulse
			var looking := _looking_at_phone()
			_prompt.text = "[E] Abnehmen" if looking or _t > 14.0 else ""
			if _t > 9.0 and _t - delta <= 9.0:
				_show_thought("Das Handy.")
		Step.CALL, Step.POLICE:
			_phone_screen.emission_energy_multiplier = 0.5
			_update_lines(delta)
		Step.AFTER:
			_phone_screen.emission_energy_multiplier = maxf(0.0, 0.5 - _t * 0.2)
			if _t > 3.5:
				_set_step(Step.CRASH)


func _looking_at_phone() -> bool:
	var to := (PHONE_POS - _cam.global_position).normalized()
	return (-_cam.global_transform.basis.z).dot(to) > cos(deg_to_rad(16.0))


func _flash(delta: float) -> void:
	_flash_t -= delta
	if _flash_t <= 0.0:
		_flash_t = randf_range(9.0, 16.0)
		office.flash()
		get_tree().create_timer(randf_range(1.0, 2.5)).timeout.connect(func() -> void: SoundBank.play_ui(self, "thunder", -14.0))


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and step != Step.EPILOGUE:
		var mm := event as InputEventMouseMotion
		var sens := 0.0025 * Settings.mouse
		_yaw = clampf(_yaw - mm.relative.x * sens, -1.2, 1.2)
		_pitch = clampf(_pitch - mm.relative.y * sens, -0.7, 0.5)
		_apply_look()
		return
	var pressed := event.is_action_pressed("interact") or event.is_action_pressed("jump") \
			or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
	if (step == Step.RING or step == Step.RING2) and pressed and (_looking_at_phone() or _t > 14.0):
		_set_step(Step.CALL if step == Step.RING else Step.POLICE)
		get_viewport().set_input_as_handled()
		return
	if (step == Step.CALL or step == Step.POLICE) and not _choice_wait and pressed and _line_t > 0.6:
		_next_line()   # Zeile weiterklicken
		return
	if _choice_wait and event is InputEventKey and (event as InputEventKey).pressed:
		var k := (event as InputEventKey).physical_keycode
		if k == KEY_1 or k == KEY_2:
			_pick(0 if k == KEY_1 else 1)


func _apply_look() -> void:
	# er sitzt nicht starr: ganz leichtes Atmen
	var t := Time.get_ticks_msec() / 1000.0
	_cam.rotation = Vector3(_pitch + sin(t * 1.1) * 0.0022, _yaw + sin(t * 0.47) * 0.003, sin(t * 0.6) * 0.0015)


func _show_thought(text: String) -> void:
	_thought.text = text
	var tw := create_tween()
	_thought.modulate.a = 0.0
	tw.tween_property(_thought, "modulate:a", 1.0, 0.6)
	tw.tween_interval(2.6)
	tw.tween_property(_thought, "modulate:a", 0.0, 0.8)


# --- Gespräch ----------------------------------------------------------------------------

func _start_lines(lines: Array) -> void:
	_lines = lines
	_li = -1
	_next_line()


func _next_line() -> void:
	_li += 1
	_line_t = 0.0
	if _li >= _lines.size():
		_who.text = ""
		_line.text = ""
		_set_step(Step.AFTER if step == Step.CALL else Step.EPILOGUE)
		return
	var ln: Dictionary = _lines[_li]
	if ln.has("choice"):
		_ask(Array(ln["choice"]))
		return
	_who.text = String(ln.get("who", "")).to_upper()
	_line.text = String(ln.get("text", ""))
	_who.add_theme_color_override("font_color", UiStyle.INK_DIM if _who.text == "CHRISTIAN" else UiStyle.EMBER)
	UiStyle.fade_in(_line, 0.3, 4.0)


func _update_lines(delta: float) -> void:
	if _choice_wait or _li < 0 or _li >= _lines.size():
		return
	_line_t += delta
	office.phone_state.text = "0:%02d" % mini(59, int(_t))
	var text := _line.text
	if _line_t > 1.6 + text.length() / 15.0:
		_next_line()


func _ask(options: Array) -> void:
	_choice_wait = true
	_who.text = ""
	_line.text = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for i in options.size():
		var b := Button.new()
		b.text = "%d   %s" % [i + 1, String(options[i])]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", UiStyle.font("thought"))
		b.add_theme_font_size_override("font_size", 32)
		b.add_theme_stylebox_override("normal", UiStyle.paper(0.7, 6, 12))
		var hov := UiStyle.paper(0.9, 6, 12)
		hov.border_color = UiStyle.EMBER
		b.add_theme_stylebox_override("hover", hov)
		b.add_theme_stylebox_override("focus", hov)
		b.add_theme_stylebox_override("pressed", hov)
		var idx := i
		b.pressed.connect(func() -> void: _pick(idx))
		_choices.add_child(b)
		UiStyle.fade_in(b, 0.35 + 0.15 * i, 0.0)   # im Container: nur einblenden, nicht verschieben


func _pick(i: int) -> void:
	if not _choice_wait:
		return
	var b := _choices.get_child(i) as Button
	var said := b.text.substr(4)
	for c in _choices.get_children():
		_choices.remove_child(c)
		c.queue_free()
	_choice_wait = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_who.text = "CHRISTIAN"
	_who.add_theme_color_override("font_color", UiStyle.INK_DIM)
	_line.text = said
	_line_t = 0.0
	UiStyle.fade_in(_line, 0.3, 4.0)


# --- Nachspann: Zeilen auf Schwarz -------------------------------------------------------

func _epilogue() -> void:
	Music.set_override("intro")
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 2.0)
	tw.tween_callback(func() -> void:
		_rain.volume_db = -26.0
		_thought.text = "")
	for e: Dictionary in Array(data.get("epilogue", [])):
		var text := String(e.get("text", ""))
		var snd := String(e.get("sound", ""))
		tw.tween_callback(func() -> void:
			_epi.text = text
			_epi.visible_ratio = 0.0
			_epi.modulate.a = 1.0
			if snd == "wind":
				_rain.stop()
			if snd != "":
				SoundBank.play_ui(self, snd, -8.0)
			SoundBank.play_ui(self, "switch", -30.0))
		# Schreibmaschine: Buchstabe für Buchstabe
		tw.tween_property(_epi, "visible_ratio", 1.0, maxf(1.0, text.length() / 28.0))
		tw.tween_interval(float(e.get("hold", 4.0)))
		tw.tween_property(_epi, "modulate:a", 0.0, 0.9)
		tw.tween_interval(0.5)
	# Titel (Christian 25.12.2026): erst „HEIM GESUCHT“, dann kurz dunkel – und die Lücke ist weg. Kein Ton, kein Kommentar.
	var t: Dictionary = data.get("title", {})
	tw.tween_callback(func() -> void:
		_epi.text = String(t.get("apart", UiStyle.game_title()))
		_epi.add_theme_font_size_override("font_size", 76)
		_epi.visible_ratio = 1.0)
	tw.tween_property(_epi, "modulate:a", 1.0, 2.0)
	tw.tween_interval(float(t.get("hold", 2.8)))
	tw.tween_callback(func() -> void:
		_epi.modulate.a = 0.0
		_epi.text = UiStyle.game_title())
	tw.tween_interval(float(t.get("dark", 0.45)))
	tw.tween_callback(func() -> void: _epi.modulate.a = 1.0)
	tw.tween_interval(float(t.get("hold_after", 3.2)))
	tw.tween_property(_epi, "modulate:a", 0.0, 1.5)
	tw.tween_callback(_finish)


func _update_skip(delta: float) -> void:
	if Input.is_action_pressed("pause_menu"):
		_skip_t += delta
		_skip.modulate.a = 1.0
		_skip.text = "Überspringen …  %d %%" % int(minf(100.0, _skip_t / SKIP_HOLD * 100.0))
		if _skip_t >= SKIP_HOLD and step != Step.DONE:
			_finish()
	else:
		_skip_t = 0.0
		_skip.text = String(data.get("skip_hint", ""))
		_skip.modulate.a = 0.55 if _t < 8.0 or step == Step.EPILOGUE else 0.3


func _finish() -> void:
	if step == Step.DONE:
		return
	step = Step.DONE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if preview_step >= 0:
		return
	GameState.finish_intro()
