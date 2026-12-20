class_name TrailCamView
extends CanvasLayer
## Bilder einer Wildkamera ansehen (Christian 20.12.2026): Schwarzweiß wie eine Nachtaufnahme, unten Datum und Uhrzeit.
## A/D oder Pfeile blättern, E/Esc schließt. Öffnet sich über `TrailCamView.open(...)`.

static var current: TrailCamView

var entries: Array = []
var title: String = ""
var note: String = ""
var index: int = 0
var _pic: TextureRect
var _bar: Label
var _hint: Label
var _note: Label
var _mat: ShaderMaterial


static func open(host: Node, list: Array, title_: String, old: bool = false, note_: String = "") -> TrailCamView:
	if current and is_instance_valid(current):
		current.close()
	var v := TrailCamView.new()
	v.entries = list
	v.title = title_
	v.note = note_ if note_ != "" else ("Keine neuen Bilder." if old and not list.is_empty() else "")
	host.get_tree().current_scene.add_child(v)
	return v


func _ready() -> void:
	current = self
	layer = 60
	var bg := ColorRect.new()
	bg.color = Color(0.01, 0.012, 0.01, 0.96)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	center.add_child(box)
	_note = Label.new()
	_note.add_theme_font_size_override("font_size", 20)
	_note.add_theme_color_override("font_color", Color(0.8, 0.78, 0.7))
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_note)
	_pic = TextureRect.new()
	_pic.custom_minimum_size = Vector2(880, 660)
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_SCALE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/trail_ir.gdshader") as Shader
	_pic.material = _mat
	box.add_child(_pic)
	_bar = Label.new()
	_bar.add_theme_font_size_override("font_size", 22)
	_bar.add_theme_color_override("font_color", Color(0.92, 0.92, 0.88))
	_bar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_bar)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 16)
	_hint.add_theme_color_override("font_color", Color(0.55, 0.55, 0.5))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_hint)
	var p := get_tree().get_first_node_in_group("player") as Player
	if p:
		p.input_locked = true
	_show()


func _show() -> void:
	_note.text = note
	_note.visible = note != ""
	if entries.is_empty():
		_pic.texture = null
		_bar.text = "%s   –   Karte leer" % title
		_hint.text = "[E] schließen"
		return
	index = clampi(index, 0, entries.size() - 1)
	var e: Dictionary = entries[index]
	var img: Image = PhotoCamera.load_photo(String(e.get("file", ""))) if String(e.get("file", "")) != "" else null
	_pic.texture = ImageTexture.create_from_image(img) if img else null
	_mat.set_shader_parameter("seed", float(e.get("seed", 0)))
	_bar.text = "● %s     %s     Bild %d/%d" % [title.to_upper(), String(e.get("stamp", "")), index + 1, entries.size()]
	_hint.text = "[A] [D] blättern     [E] schließen"


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := (event as InputEventKey).physical_keycode
	if k in [KEY_A, KEY_LEFT] and index > 0:
		index -= 1
		SoundBank.play_ui(self, "camera_switch", -8.0)
		_show()
	elif k in [KEY_D, KEY_RIGHT, KEY_SPACE] and index < entries.size() - 1:
		index += 1
		SoundBank.play_ui(self, "camera_switch", -8.0)
		_show()
	elif event.is_action_pressed("interact") or event.is_action_pressed("pause_menu") or k == KEY_ESCAPE:
		close()
	get_viewport().set_input_as_handled()


func close() -> void:
	if current == self:
		current = null
	var p := get_tree().get_first_node_in_group("player") as Player
	if p:
		p.input_locked = false
	queue_free()
