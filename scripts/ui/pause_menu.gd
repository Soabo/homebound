class_name PauseMenu
extends CanvasLayer
## Pausenmenü (Esc): Weiter, Einstellungen, Speichern + Hauptmenü, Speichern + Beenden.

var _root: Control
var _info: Label
var _settings: SettingsPanel
var _list: VBoxContainer
var _back: Button
var _keys: Control
var _skip_tut: Button
var _bugs: Button
var _bugs_clear: Button


func _ready() -> void:
	name = "PauseMenu"
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)

	var title := UiStyle.label(box, "type", 52, UiStyle.INK, "Pause")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# Knöpfe in einer eigenen Liste: Einstellungen und Steuerung ersetzen sie, statt darunter aus dem Bild zu laufen (23.12.)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 18)
	box.add_child(_list)
	var resume := _button(_list, "Weiter")
	resume.pressed.connect(func() -> void: set_paused(false))
	var keys := _button(_list, "Steuerung")
	keys.pressed.connect(_toggle_keys)
	var settings := _button(_list, "Einstellungen")
	settings.pressed.connect(_toggle_settings)
	# nur während der Einführung am ersten Tag
	_skip_tut = _button(_list, "Einführung überspringen")
	_skip_tut.pressed.connect(func() -> void:
		Tutorial.skip()
		_skip_tut.visible = false)
	# Fehlerberichte (F8): Ordner öffnen bzw. leeren – nicht im Browser (dort gibt es keinen Ordner)
	if OS.get_name() != "Web":
		_bugs = _button(_list, "Fehlerberichte")
		_bugs.pressed.connect(func() -> void:
			if BugMarker.count() > 0:
				BugMarker.open_folder())
		_bugs_clear = _button(_list, "Fehlerberichte leeren")
		_bugs_clear.custom_minimum_size = Vector2(320, 40)
		_bugs_clear.add_theme_font_size_override("font_size", 18)
		_bugs_clear.pressed.connect(func() -> void:
			BugMarker.clear()
			_update_bugs())
	var menu := _button(_list, "Zum Hauptmenü")
	menu.pressed.connect(func() -> void: GameState.to_menu())
	if OS.get_name() != "Web":
		var quit := _button(_list, "Beenden")
		quit.pressed.connect(func() -> void: GameState.quit_game())
	_info = Label.new()
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.add_theme_font_size_override("font_size", 15)
	_info.add_theme_color_override("font_color", Color(0.65, 0.65, 0.6))
	box.add_child(_info)
	_settings = SettingsPanel.new()
	_settings.visible = false
	box.add_child(_settings)
	_keys = KeyCard.build_grid(17)
	_keys.visible = false
	box.add_child(_keys)
	_back = _button(box, "Zurück")
	_back.pressed.connect(_show_list)
	_back.visible = false

	visible = false


func _button(parent: Control, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 56)
	b.add_theme_font_size_override("font_size", 25)
	b.add_theme_font_override("font", UiStyle.font("ui_bold"))
	parent.add_child(b)
	return b


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu"):
		get_viewport().set_input_as_handled()
		# Während eines Endes oder eines Auswahlfensters kein Pausenmenü
		if Story.ending_running or not get_tree().get_nodes_in_group("choice_dialog").is_empty():
			return
		# Monitor, Türspion …: Esc schließt erst diese Ansicht
		if not get_tree().paused:
			for n in get_tree().get_nodes_in_group("esc_close"):
				if n.has_method("esc_close") and bool(n.call("esc_close")):
					return
		# offene Karte: Esc schließt erst die Karte
		var map := get_tree().get_first_node_in_group("map_screen")
		if not get_tree().paused and map and map.call("is_open"):
			map.call("close")
			return
		set_paused(not get_tree().paused)


func _toggle_settings() -> void:
	_show_list()
	_settings.visible = true
	_list.visible = false
	_info.visible = false
	_back.visible = true


func _toggle_keys() -> void:
	_show_list()
	_keys.visible = true
	_list.visible = false
	_info.visible = false
	_back.visible = true


func _show_list() -> void:
	_settings.visible = false
	_keys.visible = false
	_back.visible = false
	_list.visible = true
	_info.visible = true


func set_paused(value: bool) -> void:
	get_tree().paused = value
	visible = value
	if value and _info:
		_show_list()
		_skip_tut.visible = Tutorial.active()
		_update_bugs()
		_info.text = ("Speicherplatz %d – gespeichert wird bei jedem Schlaf (Bett, Zelt) und jeden Morgen.\nZuletzt: Tag %d (%s), %02d:%02d Uhr. Was seitdem geschah, geht beim Beenden verloren." % [GameState.slot + 1, GameState.bed_day, TimeManager.date_text(GameState.bed_day), int(GameState.bed_hour), int(fmod(GameState.bed_hour, 1.0) * 60.0)]) if GameState.slot >= 0 else "Kein Speicherplatz (Testlauf)."
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value or _menu_needs_mouse() else Input.MOUSE_MODE_CAPTURED


func _update_bugs() -> void:
	if _bugs == null:
		return
	var n := BugMarker.count()
	_bugs.visible = n > 0
	_bugs_clear.visible = n > 0
	_bugs.text = "Fehlerberichte (%d) – Ordner öffnen" % n


## Ist hinter der Pause noch ein Menü offen, das den Mauszeiger braucht (Inventar, Forschung, Tablet)?
func _menu_needs_mouse() -> bool:
	for g in ["game_menus", "research_menu", "tablet_menu"]:
		var m := get_tree().get_first_node_in_group(g)
		if m and m.has_method("is_open") and m.call("is_open"):
			return true
	return false


## TEST: Sprung zu einem späteren Tag (7 Uhr morgens). Spannungsbogen, Talverwandlung und Wucherungen
## laufen für die übersprungenen Tage mit; Hunger, Durst, Ausdauer und Gesundheit voll.
## Ressourcen werden nicht mitgenommen/ergänzt. Der Knopf im Pausenmenü ist entfernt (Christian, 14.11.) –
## nur noch die automatischen Tests (--night-test=changes) benutzen den Sprung.
func _test_jump_to_day(target: int) -> void:
	set_paused(false)
	if TimeManager.day >= target:
		EventBus.notify("TEST: Du bist schon an Tag %d." % TimeManager.day, 3.0)
		return
	for d in range(TimeManager.day, target):
		ThreatDirector.plan_night(d)  # Bogen der übersprungenen Nächte fortschreiben
		TimeManager.set_time(d + 1, 8.0)
		WorldState._on_day_changed(d + 1)
	TimeManager.set_time(target, TimeManager.config.wake_up_hour)
	ThreatDirector._planned_for_day = -1
	ThreatDirector._activity_tonight = true
	ThreatDirector._on_phase_changed(false)  # Morgen: Spuren, Veränderungen draußen, Nacht planen
	Survival.hunger = 100.0
	Survival.thirst = 100.0
	Survival.stamina = Survival.STAMINA_MAX
	var player := get_tree().get_first_node_in_group("player") as Player
	if player:
		player.health = Player.MAX_HEALTH
		player.mind = 0.0
	GameState.take_snapshot()
	EventBus.notify("TEST: Tag %d, %s. Heute Nacht: %s." % [target, TimeManager.get_clock_text(),
			{"quiet": "ruhig", "hints": "Andeutungen", "sighting": "Sichtung", "visit": "Erkundung", "hunt": "Angriff"}.get(ThreatDirector.night_kind, "?")], 6.0)
