class_name TabletMenu
extends CanvasLayer
## Das Tablet, solange man auf der Couch sitzt. Reiter:
##  Posteingang  – Mails und Nachrichten (links Liste, rechts Text)
##  Archiv – vom Analysegerät gesendete Ergebnisse, Verknüpfungen
##  Notizen      – gefundene Notizen
## Die Zeit läuft weiter. [E] legt das Tablet weg und man steht auf.

var _couch: Couch
var _root: Control
var _clock: Label
var _list: VBoxContainer
var _from: Label
var _subject: Label
var _body: Label
var _picture: TextureRect   ## Bild zur Nachricht (tablet.json "image" = Pfad), z. B. Vereinsfoto im Waldkurier
var _hint: Label
var _fixed: Label
var _current: String = ""
var _flicker: float = 0.0
var _screen_bg: ColorRect
var _tab: String = "inbox"
var _beast: String = ""       ## gewählter Steckbrief
var _tabs: Dictionary = {}       ## Reiter-ID -> Button
var _title: Label
var _split: HBoxContainer
var _wide_scroll: ScrollContainer
var _wide: VBoxContainer


func _ready() -> void:
	name = "TabletMenu"
	layer = 7
	add_to_group("tablet_menu")
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)

	# Gehäuse: dunkler Rahmen mit runden Ecken, unten mittig – wie in den Händen gehalten
	var case := PanelContainer.new()
	case.anchor_left = 0.17
	case.anchor_right = 0.83
	case.anchor_top = 0.16
	case.anchor_bottom = 0.97
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.04, 0.04, 0.05)
	cs.set_corner_radius_all(26)
	cs.set_content_margin_all(22)
	cs.border_color = Color(0.16, 0.16, 0.18)
	cs.set_border_width_all(2)
	case.add_theme_stylebox_override("panel", cs)
	_root.add_child(case)

	var screen := Control.new()
	screen.clip_contents = true
	case.add_child(screen)
	_screen_bg = ColorRect.new()
	_screen_bg.color = Color(0.09, 0.1, 0.12)
	_screen_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(_screen_bg)

	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14
	v.offset_right = -14
	v.offset_top = 8
	v.offset_bottom = -10
	v.add_theme_constant_override("separation", 8)
	screen.add_child(v)

	# Statusleiste
	var bar := HBoxContainer.new()
	v.add_child(bar)
	_title = _label("Posteingang", 18, Color(0.75, 0.8, 0.88))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_title)
	_clock = _label("", 18, Color(0.75, 0.8, 0.88))
	bar.add_child(_clock)

	# Reiter
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	v.add_child(tabs)
	for t: Array in [["tasks", "Aufgaben"], ["inbox", "Posteingang"], ["archive", "Archiv"], ["bestiary", "Steckbriefe"], ["cams", "Kameras"], ["tree", "Forschungsbaum"], ["notes", "Notizen"], ["journal", "Tagebuch"]]:
		var tb := Button.new()
		tb.text = t[1]
		tb.toggle_mode = true
		tb.custom_minimum_size = Vector2(136, 36)
		tb.add_theme_font_size_override("font_size", 16)
		tb.pressed.connect(_set_tab.bind(t[0]))
		tabs.add_child(tb)
		_tabs[t[0]] = tb

	var split := HBoxContainer.new()
	_split = split
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	v.add_child(split)
	# breite Seite für Archiv und Notizen
	_wide_scroll = ScrollContainer.new()
	_wide_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wide_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_wide_scroll.visible = false
	# feste Kopfzeile (Forschungsbaum): bleibt stehen, auch wenn man darunter scrollt
	_fixed = _label("", 16, Color(0.75, 0.82, 0.9))
	_fixed.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fixed.custom_minimum_size = Vector2(0, 46)
	_fixed.visible = false
	v.add_child(_fixed)
	v.add_child(_wide_scroll)
	_wide = VBoxContainer.new()
	_wide.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_wide.add_theme_constant_override("separation", 6)
	_wide_scroll.add_child(_wide)

	var ls := ScrollContainer.new()
	ls.custom_minimum_size = Vector2(300, 0)
	ls.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(ls)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	ls.add_child(_list)

	var rs := ScrollContainer.new()
	rs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(rs)
	var read := VBoxContainer.new()
	read.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	read.add_theme_constant_override("separation", 6)
	rs.add_child(read)
	_from = _label("", 17, Color(0.6, 0.66, 0.75))
	read.add_child(_from)
	_subject = _label("", 24, Color(0.92, 0.94, 0.97))
	_subject.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	read.add_child(_subject)
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.custom_minimum_size = Vector2(0, 300)
	_picture.visible = false
	read.add_child(_picture)
	_body = _label("", 19, Color(0.82, 0.84, 0.88))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	read.add_child(_body)

	_hint = _label("Klicke eine Nachricht an.     [E] Tablet weglegen und aufstehen", 16, Color(0.55, 0.6, 0.68))
	v.add_child(_hint)
	Research.changed.connect(func() -> void:
		if _root.visible:
			_refresh())
	Tasks.changed.connect(func() -> void:
		if _root.visible and _tab != "tasks":
			_refresh())


func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func open(couch: Couch) -> void:
	_couch = couch
	Tasks.flag("tablet_opened")
	_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_current = ""
	_tab = "tasks"   # Christian 23.11.: beim Öffnen immer zuerst die Aufgaben
	_refresh()


func close() -> void:
	BestiaryView.forget_new()
	if not _root.visible:
		return
	_root.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _couch:
		_couch.stand_up()


func is_open() -> bool:
	return _root.visible


func _set_tab(t: String) -> void:
	_tab = t
	SoundBank.play_ui(self, "menu_click", -10.0)
	if t == "inbox" and _current == "" and _couch:
		# im Posteingang gleich die erste ungelesene Nachricht aufschlagen
		for m: Dictionary in _couch.available():
			if _couch.is_unread(m):
				_show(m)
				return
	_refresh()


func _refresh() -> void:
	for id: String in _tabs:
		(_tabs[id] as Button).button_pressed = id == _tab
	var nb := _tabs["archive"] as Button
	nb.text = "Archiv" + ("  ● %d neu" % Research.tablet_new if Research.tablet_new > 0 and _tab != "archive" else "")
	var unread_count := 0
	if _couch:
		for m: Dictionary in _couch.available():
			if _couch.is_unread(m):
				unread_count += 1
	(_tabs["inbox"] as Button).text = "Posteingang" + ("  ● %d neu" % unread_count if unread_count > 0 and _tab != "inbox" else "")
	var bn := Bestiary.unread_count()
	(_tabs["bestiary"] as Button).text = "Steckbriefe" + ("  ● %d" % bn if bn > 0 and _tab != "bestiary" else "")
	var tc := TrailCams.current
	(_tabs["cams"] as Button).visible = tc != null and (not tc.album.is_empty() or tc.has_radio())
	(_tabs["cams"] as Button).text = "Kameras" + ("  ● %d" % tc.radio_new if tc and tc.radio_new > 0 and _tab != "cams" else "")
	var tk := _tabs["tasks"] as Button
	tk.text = "Aufgaben" + ("  ● %d neu" % Tasks.unseen if Tasks.unseen > 0 and _tab != "tasks" else "")
	_split.visible = _tab == "inbox"
	_wide_scroll.visible = _tab != "inbox"
	_wide_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if _tab == "tree" else ScrollContainer.SCROLL_MODE_DISABLED
	_fixed.visible = _tab == "tree"
	if _tab != "inbox":
		for c in _wide.get_children():
			c.queue_free()
		if _tab == "tasks":
			_title.text = "Aufgaben"
			_hint.text = "Neue Aufgaben kommen dazu, je weiter du kommst.     [E] Tablet weglegen und aufstehen"
			_fill_tasks(_wide)
			Tasks.mark_seen.call_deferred()
		elif _tab == "tree":
			_title.text = "Forschungsbaum"
			_hint.text = "Kästchen anklicken für Einzelheiten.  Links: erste Funde, rechts: was darauf aufbaut.     [E] Tablet weglegen und aufstehen"
			_fixed.text = "Fremde Signatur gerade: %s     Laborplätze: %d     Projekte fertig: %d / %d" % [ResearchMenu.signature_bar(Research.signature()),
				Research.lab_stations.size(), Research.done.size(), (Research.data().get("analyses", {}) as Dictionary).size()]
			var tree := ResearchTree.new()
			tree.picked.connect(func(id: String) -> void: _fixed.text = ResearchTree.describe(id))
			_wide.add_child(tree)
		elif _tab == "archive":
			_title.text = "Archiv"
			_hint.text = "Ergebnisse kommen vom Analysegerät in der Werkstatt.     [E] Tablet weglegen und aufstehen"
			ResearchMenu.fill_archive(_wide)
			Research.mark_tablet_seen.call_deferred()
		elif _tab == "bestiary":
			_title.text = "Steckbriefe"
			_hint.text = "Was du über die Wesen weißt. Neues kommt durch Begegnungen, Fotos und Forschung.     [E] Tablet weglegen und aufstehen"
			_beast = BestiaryView.fill(_wide, _beast, func(id: String) -> void:
				_beast = id
				_refresh())
		elif _tab == "cams":
			_title.text = "Wildkameras"
			_hint.text = "Bild anklicken: groß ansehen.     [E] Tablet weglegen und aufstehen"
			_fill_cams(_wide)
		elif _tab == "journal":
			_title.text = "Tagebuch"
			_hint.text = "Was an welchem Tag passiert ist – neueste Tage oben.     [E] Tablet weglegen und aufstehen"
			_fill_journal(_wide)
		else:
			_title.text = "Notizen"
			_hint.text = "[E] Tablet weglegen und aufstehen"
			ResearchMenu.fill_notes(_wide)
		return
	_title.text = "Posteingang"
	_hint.text = "Klicke eine Nachricht an.     [E] Tablet weglegen und aufstehen"
	for c in _list.get_children():
		c.queue_free()
	for m: Dictionary in _couch.available():
		var b := Button.new()
		var unread := _couch.is_unread(m)
		var kind := "✉ " if m.get("type", "mail") == "mail" else "▤ "
		b.text = ("● " if unread else "   ") + kind + String(m.get("from", "")) + "\n      " + String(m.get("subject", ""))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 16)
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size = Vector2(0, 56)
		if m["id"] == _current:
			b.add_theme_color_override("font_color", Color(1.0, 0.85, 0.5))
		b.pressed.connect(_show.bind(m))
		_list.add_child(b)
	if _list.get_child_count() == 0:
		_list.add_child(_label("Keine Nachrichten.", 16, Color(0.6, 0.6, 0.65)))


## Packliste, solange ein Mehrtagesmarsch ansteht (Story.multi_trip_target)
func _fill_packing(box: VBoxContainer) -> void:
	var target := Story.multi_trip_target()
	if target == "":
		return
	var name := String(WorldMap.places()[target]["name"])
	box.add_child(_label("PACKLISTE  –  Mehrtagesmarsch: %s" % name, 17, Color(0.6, 0.9, 1.0)))
	for it: Dictionary in Story.packing_status():
		var mark := "   ✓  " if it["ok"] else ("   ·  " if it["optional"] else "   ○  ")
		var count := "" if int(it["need"]) <= 1 else "  (%d/%d)" % [mini(int(it["have"]), int(it["need"])), int(it["need"])]
		var col := Color(0.55, 0.8, 0.55) if it["ok"] else (Color(0.65, 0.68, 0.75) if it["optional"] else Color(1.0, 0.75, 0.6))
		box.add_child(_label(mark + String(it["label"]) + count + ("  – empfohlen" if it["optional"] and not it["ok"] else ""), 18, col))
	var hint := _label("      Früh aufbrechen. Unterwegs gibt es Rastplätze mit Feuerstelle (△ auf der Wanderkarte).", 15, Color(0.65, 0.7, 0.78))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	box.add_child(_spacer())


## Reiter „Kameras“: alle ausgelesenen Bilder, neueste oben. Funkkameras liefern beim Öffnen nach (Christian 01.01.2027).
var _pics: Dictionary = {}   ## Datei → Textur

func _fill_cams(box: VBoxContainer) -> void:
	var t := TrailCams.current
	if t == null:
		return
	if t.cams().any(func(c: Dictionary) -> bool: return bool(c["radio"]) and t.in_radio_range(c) and t.pending(String(c["id"])) > 0) and not t.busy:
		box.add_child(_label("   Empfange Bilder …", 18, Color(0.6, 0.9, 1.0)))
		await t.fetch_radio()
		if is_open() and _tab == "cams":
			_refresh()
		return
	t.radio_new = 0
	var list := t.album.slice(maxi(t.album.size() - 24, 0))
	list.reverse()
	if list.is_empty():
		box.add_child(_label("   Noch keine Bilder.", 17, Color(0.6, 0.6, 0.65)))
		return
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 12)
	box.add_child(grid)
	for e: Dictionary in list:
		var cell := VBoxContainer.new()
		grid.add_child(cell)
		var pic := TextureRect.new()
		pic.custom_minimum_size = Vector2(286, 214)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_SCALE
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/trail_ir.gdshader") as Shader
		m.set_shader_parameter("seed", float(e.get("seed", 0)))
		pic.material = m
		pic.texture = _cam_pic(String(e.get("file", "")))
		pic.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pic.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and pic.texture:
				ResearchMenu.show_big_picture(pic, pic.texture, "%s     %s" % [String(e.get("cam", "")), String(e.get("stamp", ""))], m))
		cell.add_child(pic)
		cell.add_child(_label("%s   %s" % [String(e.get("cam", "")), String(e.get("stamp", ""))], 14, Color(0.78, 0.8, 0.84)))


func _cam_pic(file: String) -> Texture2D:
	if file == "":
		return null
	if not _pics.has(file):
		var img := PhotoCamera.load_photo(file)
		_pics[file] = ImageTexture.create_from_image(img) if img else null
	return _pics[file]


## Reiter „Tagebuch“: Einträge nach Tagen (Journal)
func _fill_journal(box: VBoxContainer) -> void:
	var days := Journal.by_day()
	if days.is_empty():
		box.add_child(_label("   Noch keine Einträge.", 17, Color(0.6, 0.6, 0.65)))
	for d: Array in days:
		box.add_child(_label("TAG %d" % int(d[0]), 17, Color(1.0, 0.82, 0.45)))
		for t: String in d[1]:
			var l := _label("   ·  " + t, 18, Color(0.88, 0.9, 0.94))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(l)
		box.add_child(_spacer())


## Reiter „Aufgaben“: Spur (roter Faden der Story), Tagesroutine, offene Ziele, erledigte Ziele.
func _fill_tasks(box: VBoxContainer) -> void:
	_fill_story(box)
	box.add_child(_label("HEUTE  (Tag %d)" % TimeManager.day, 17, Color(1.0, 0.82, 0.45)))
	var routine := Tasks.daily()
	if routine.is_empty():
		box.add_child(_label("   Noch keine festen Routinen.", 17, Color(0.6, 0.6, 0.65)))
	for d: Dictionary in routine:
		var l := _label(("   ✓  " if d["done"] else "   ○  ") + String(d["title"]), 19,
				Color(0.55, 0.8, 0.55) if d["done"] else Color(0.9, 0.92, 0.95))
		box.add_child(l)
	# Erkenntnis „Ihr Rhythmus“: Vorhersage für die kommende Nacht
	if Research.has_grant("forecast"):
		var f: String = {"quiet": "ruhig", "hints": "unruhig – Geräusche, Spuren", "sighting": "sie zeigt sich vielleicht",
			"visit": "Besuch wahrscheinlich", "hunt": "gefährlich – bleib drinnen"}.get(ThreatDirector.night_kind, "unklar")
		box.add_child(_label("   ◆  Vorhersage für die Nacht: " + f, 18, Color(1.0, 0.8, 0.55)))
	box.add_child(_spacer())
	# Instand gesetzte Orte (Christian 23.12.): Wetterbericht vom Rachel, Wasserrad an der Klause
	var weather := WeatherReport.lines()
	if not weather.is_empty():
		box.add_child(_label("WETTERWARTE RACHEL", 17, Color(1.0, 0.82, 0.45)))
		for w: String in weather:
			var l := _label("   " + w, 18, Color(0.82, 0.88, 0.95))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(l)
		box.add_child(_spacer())
	if PlaceWork.built("klause"):
		box.add_child(_label("STROM", 17, Color(1.0, 0.82, 0.45)))
		var on := PlaceWork.running("klause")
		box.add_child(_label("   Wasserrad Reschbachklause: " + (("Sicherung am Generator ist heraus (höchstens %d Geräte)" if PowerManager.fuse_out else "liefert Strom für %d Geräte") % PowerManager.hydro_cap if on else "kein Strom"), 18,
				Color(0.55, 0.8, 0.55) if on and not PowerManager.fuse_out else Color(1.0, 0.7, 0.55)))
		box.add_child(_spacer())
	box.add_child(_label("ZIELE", 17, Color(1.0, 0.82, 0.45)))
	var open_g := Tasks.open_goals()
	if open_g.is_empty():
		box.add_child(_label("   Im Moment nichts Neues.", 17, Color(0.6, 0.6, 0.65)))
	for g: Dictionary in open_g:
		box.add_child(_label("   ○  " + String(g.get("title", "")), 20, Color(0.92, 0.94, 0.97)))
		var t := _label("        " + String(g.get("text", "")), 16, Color(0.68, 0.72, 0.8))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(t)
	var done_g := Tasks.done_goals()
	if not done_g.is_empty():
		box.add_child(_spacer())
		box.add_child(_label("ERLEDIGT", 17, Color(0.6, 0.66, 0.75)))
		for g: Dictionary in done_g:
			box.add_child(_label("   ✓  " + String(g.get("title", "")), 17, Color(0.5, 0.68, 0.5)))


## Oben im Reiter „Aufgaben“: Hauptspur(en), Nebenspuren, zuletzt erledigte Spuren.
func _fill_story(box: VBoxContainer) -> void:
	var active := Story.active_steps()
	_fill_packing(box)
	box.add_child(_label("SPUR  –  %s" % String(Story.phase_def(Story.phase).get("name", "")), 17, Color(1.0, 0.55, 0.4)))
	if active.is_empty():
		box.add_child(_label("   Im Moment keine offene Spur.", 17, Color(0.6, 0.6, 0.65)))
	var side_header := false
	for s: Dictionary in active:
		var main := bool(s.get("main", false))
		if not main and not side_header:
			side_header = true
			box.add_child(_label("   Nebenspuren", 16, Color(0.7, 0.72, 0.8)))
		var prog := Story.step_progress(s)
		var title := "   ○  " + String(s.get("title", "")) + ("   (%s)" % prog if prog != "" else "")
		box.add_child(_label(title, 21 if main else 18, Color(1.0, 0.86, 0.7) if main else Color(0.85, 0.87, 0.92)))
		var t := _label("        " + String(s.get("text", "")), 16 if main else 15, Color(0.75, 0.76, 0.82) if main else Color(0.62, 0.65, 0.72))
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(t)
		if Story.hint_shown(String(s.get("id", ""))) and String(s.get("hint", "")) != "":
			var h := _label("        Hinweis: " + String(s["hint"]), 15, Color(0.95, 0.75, 0.45))
			h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			box.add_child(h)
	if Inventory.count("work_map") + Inventory.count("hiking_map") > 0 and not Story.map_targets().is_empty():
		box.add_child(_label("        Die Orte sind auf der Karte eingekreist [M].", 15, Color(0.6, 0.66, 0.75)))
	# Erinnerungsstücke der Familie (29.12.): erst sichtbar, wenn man das erste gefunden hat
	if Keepsakes.current and not Keepsakes.current.found.is_empty():
		var names_k: PackedStringArray = []
		for kid: String in Keepsakes.current.found:
			names_k.append(String(Keepsakes.items()[kid]["name"]) + (" (im Rucksack)" if Keepsakes.current.where.get(kid, "") == "carried" else ""))
		box.add_child(_label("   Erinnerungen   (%d / %d)" % [names_k.size(), Keepsakes.items().size()], 16, Color(0.95, 0.78, 0.5)))
		var kl := _label("        " + ", ".join(names_k), 15, Color(0.75, 0.68, 0.58))
		kl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(kl)
	var done := Story.done_step_defs()
	if not done.is_empty():
		box.add_child(_label("   Bisheriger Weg:", 15, Color(0.6, 0.66, 0.75)))
		var names: Array = []
		for s: Dictionary in done:
			names.append(String(s.get("title", "")))
		var l := _label("        " + "  ›  ".join(names), 15, Color(0.5, 0.62, 0.5))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)
	box.add_child(_spacer())


func _spacer() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 10)
	return c


func _show(m: Dictionary) -> void:
	_current = String(m["id"])
	_couch.mark_read(_current)
	var kind := "E-Mail von " if m.get("type", "mail") == "mail" else "Nachrichten – "
	_from.text = kind + String(m.get("from", ""))
	_subject.text = String(m.get("subject", ""))
	_body.text = String(m.get("body", ""))
	var img := String(m.get("image", ""))
	_picture.texture = load(img) as Texture2D if img != "" and ResourceLoader.exists(img) else null
	_picture.visible = _picture.texture != null
	Tasks.flag("read_" + _current)   # z. B. Spur-Hinweise (Schellenbalg: Vereinsfoto im Waldkurier)
	SoundBank.play_ui(self, "menu_click", -10.0)
	_refresh()


func _process(delta: float) -> void:
	if not _root.visible:
		return
	_clock.text = "Tag %d   %s" % [TimeManager.day, TimeManager.get_clock_text()]
	if not get_tree().paused and Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# kurzes Flackern des Bildschirms, wenn draußen etwas Seltsames passiert
	if _flicker > 0.0:
		_flicker -= delta
		_screen_bg.color = Color(0.09, 0.1, 0.12) if randf() < 0.5 else Color(0.25, 0.27, 0.3)
		_body.modulate.a = randf_range(0.3, 1.0)
	else:
		_screen_bg.color = Color(0.09, 0.1, 0.12)
		_body.modulate.a = 1.0
	if GameState.dead:
		close()


## Flackern nur, wenn wirklich etwas da ist (nachts mit Aktivität oder ein Wesen in der Nähe).
func flicker(seconds: float = 1.2) -> void:
	# Christian 14.11.: nur, wenn wirklich ein Wesen da ist – nicht schon, weil irgendwann in der Nacht etwas war
	var threat := TimeManager.is_night() and (is_instance_valid(ThreatDirector.creature) or SiegeNight.current != null)
	for g: String in ["drone", "mauler", "seeker", "manipulator", "changeling", "scurrier"]:
		if threat:
			break
		threat = TimeManager.is_night() and not get_tree().get_nodes_in_group(g).is_empty()
	if threat:
		_flicker = seconds


func _input(event: InputEvent) -> void:
	if not _root.visible:
		return
	if (event.is_action_pressed("interact") or event.is_action_pressed("pause_menu")) and not event.is_echo():
		# erst ein groß geöffnetes Bild schließen
		var big := _root.get_parent().get_node_or_null("BigPicture") if _root.get_parent() else null
		if big:
			big.queue_free()
		else:
			close()
		get_viewport().set_input_as_handled()
