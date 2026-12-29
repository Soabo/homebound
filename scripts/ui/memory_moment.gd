class_name MemoryMoment
extends CanvasLayer
## Ein kurzer Augenblick von früher (Christian 29.12.2026). Das Spiel hält so lange an – in dieser Zeit kann nichts passieren.
## Zeilen kommen einzeln; [E]/Leertaste = weiter, Esc = beenden. Gesprochen, falls memory_<id>_<n> in assets/audio/voice liegt.

signal finished

var id := ""
var lines: Array = []
var sound := ""
var turned := false          ## letzte Zeile stammt nicht aus der Erinnerung: das Licht wird fahl, der Klang bricht ab

static var current: MemoryMoment

var _haze: ShaderMaterial
var _box: VBoxContainer
var _hint: Label
var _audio: AudioStreamPlayer
var _index := -1
var _left := 0.0
var _t := 0.0
var _amount := 0.0
var _cold := 0.0
var _closing := false
var _was_paused := false
var _locked_before := false


static func play(tree: SceneTree, p_id: String, p_lines: Array, p_sound: String, p_turned: bool = false) -> MemoryMoment:
	if current and is_instance_valid(current):
		return current
	var m := MemoryMoment.new()
	m.id = p_id
	m.lines = p_lines
	m.sound = p_sound
	m.turned = p_turned
	current = m
	tree.root.add_child(m)
	return m


func _ready() -> void:
	layer = 108
	process_mode = Node.PROCESS_MODE_ALWAYS
	_was_paused = get_tree().paused
	get_tree().paused = true
	var rect := ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_haze = ShaderMaterial.new()
	_haze.shader = load("res://shaders/memory_haze.gdshader")
	rect.material = _haze
	add_child(rect)
	_box = VBoxContainer.new()
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.offset_left = 120
	_box.offset_right = -120
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 14)
	add_child(_box)
	_hint = UiStyle.label(self, "ui", 18, Color(1, 0.95, 0.85, 0.55), "[E] weiter     [Esc] beenden")
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -56
	_hint.offset_bottom = -26
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if sound != "":
		_audio = AudioStreamPlayer.new()
		_audio.stream = SoundBank.get_sound(sound)
		_audio.volume_db = -40.0
		add_child(_audio)
		_audio.play()
		_audio.finished.connect(func() -> void:
			if not _closing and _cold <= 0.0:
				_audio.play())
	_left = 0.9


func _exit_tree() -> void:
	if current == self:
		current = null
	if not _was_paused and get_tree():
		get_tree().paused = false


func _process(delta: float) -> void:
	_t += delta
	var last_turned := turned and _index >= lines.size() - 1
	_amount = move_toward(_amount, 0.0 if _closing else 1.0, delta * (1.3 if _closing else 0.9))
	_cold = move_toward(_cold, 1.0 if last_turned else 0.0, delta * 1.6)
	var vs := get_viewport().get_visible_rect().size
	_haze.set_shader_parameter("amount", smoothstep(0.0, 1.0, _amount))
	_haze.set_shader_parameter("cold", _cold)
	_haze.set_shader_parameter("t", _t)
	_haze.set_shader_parameter("aspect", vs.x / maxf(vs.y, 1.0))
	if _audio:
		_audio.volume_db = -60.0 if last_turned else lerpf(-40.0, -13.0, _amount)
	if _closing:
		_box.modulate.a = _amount
		if _amount <= 0.0:
			finished.emit()
			queue_free()
		return
	_left -= delta
	if _left <= 0.0:
		next()


## Nächste Zeile (oder Schluss). Auch für Tests.
func next() -> void:
	if _closing:
		return
	_index += 1
	if _index >= lines.size():
		close()
		return
	var l: Dictionary = lines[_index]
	for c in _box.get_children():
		(c as Control).modulate.a *= 0.62   # ältere Zeilen treten zurück
	if _box.get_child_count() > 5:
		_box.get_child(0).free()
	var who := String(l.get("who", ""))
	var text := String(l.get("text", ""))
	var lab := UiStyle.label(_box, "thought", 40 if who != "" else 34, Color(1.0, 0.96, 0.86) if who != "" else Color(0.96, 0.87, 0.72),
			("%s:  „%s“" % [who, text]) if who != "" else text)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.custom_minimum_size.x = maxf(_box.size.x, 400.0)   # Breite zuerst, sonst rechnet der Umbruch mit einem schmalen Streifen
	lab.size.x = lab.custom_minimum_size.x
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var tw := create_tween()
	lab.modulate.a = 0.0
	tw.tween_property(lab, "modulate:a", 1.0, 0.7)
	_left = maxf(2.2 + text.length() * 0.055, Voice.say("memory_%s_%s" % [id, "x" if turned and _index == lines.size() - 1 else str(_index + 1)], "note") + 0.6)


func close() -> void:
	_closing = true
	_hint.visible = false


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
		return
	if event.is_pressed() and not event.is_echo() and not _closing and _t > 0.4:
		if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
			Voice.stop()
			close()
		elif event.is_action("interact") or event.is_action("jump") or event is InputEventMouseButton:
			next()
	get_viewport().set_input_as_handled()
