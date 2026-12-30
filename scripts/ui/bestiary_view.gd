class_name BestiaryView
extends RefCounted
## Tablet-Reiter „Steckbriefe“ (Christian 08.12.): oben eine Reihe mit allen Wesen (unbekannte als Schattenriss),
## darunter der gewählte Steckbrief: Bild, Eckdaten, Beschreibung, was hilft, was nicht hilft, was man beobachtet hat.

const COL_TEXT := Color(0.82, 0.84, 0.88)
const COL_DIM := Color(0.5, 0.55, 0.62)
const COL_HELP := Color(0.55, 0.85, 0.6)
const COL_BAD := Color(0.95, 0.5, 0.42)
const COL_INFO := Color(0.75, 0.8, 0.9)
const COL_NEW := Color(1.0, 0.85, 0.5)

## Was beim Aufschlagen noch ungelesen war (Nummern der Erkenntnisse, „photo“) – bleibt markiert, bis man einen anderen Steckbrief
## wählt oder das Tablet weglegt (`forget_new`). Christian 30.12.2026: „auch im Steckbrief selbst die neuen Zeilen markieren“.
static var _new_id := ""
static var _new: Array = []


static func forget_new() -> void:
	_new_id = ""
	_new = []


static func _collect_new(e: Dictionary) -> void:
	var id := String(e["id"])
	if _new_id != id:
		_new_id = id
		_new = []
	for i: int in Bestiary.known_facts(e):
		if not Tasks.flags.has("bk_%s_%d" % [id, i]) and not _new.has(i):
			_new.append(i)
	if Bestiary.has_photo(e) and not Tasks.flags.has("bk_%s_photo" % id) and not _new.has("photo"):
		_new.append("photo")


static func _label(t: String, size: int, col: Color, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## Baut den Reiter in `box`. `selected` = id des gewählten Wesens ("" = erstes bekanntes), `pick` = Callable(id).
static func fill(box: VBoxContainer, selected: String, pick: Callable) -> String:
	var list := Bestiary.entries()
	if list.is_empty():
		box.add_child(_label("Keine Steckbriefe.", 18, COL_DIM))
		return ""
	if selected == "" or Bestiary.entry(selected).is_empty():
		selected = String(list[0]["id"])
		for e: Dictionary in list:
			if Bestiary.is_seen(e):
				selected = String(e["id"])
				break
	# Reihe mit allen Wesen
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	# so schmal, dass alle Wesen nebeneinander passen (1206 px breit)
	var cw := minf(118.0, floorf((1206.0 - 6.0 * (Bestiary.entries().size() - 1)) / maxf(Bestiary.entries().size(), 1.0)))
	box.add_child(row)
	for e: Dictionary in list:
		var seen := Bestiary.is_seen(e)
		var b := Button.new()
		b.toggle_mode = true
		b.button_pressed = e["id"] == selected
		b.custom_minimum_size = Vector2(cw, 186)
		b.tooltip_text = Bestiary.display_name(e) if seen else "Unbekannt"
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 4
		v.offset_right = -4
		v.offset_top = 4
		v.offset_bottom = -4
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var tr := TextureRect.new()
		tr.texture = Bestiary.image(e)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(cw - 10.0, (cw - 10.0) * 142.0 / 108.0)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(tr)
		var unread := _unread(e)
		var name := (Bestiary.display_name(e).replace("Die ", "").replace("Der ", "") if seen else "???") + (" ●" if unread else "")
		var nl := _label(name, 15, Color(1.0, 0.85, 0.5) if unread else (COL_TEXT if seen else COL_DIM))
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(nl)
		b.pressed.connect(pick.bind(String(e["id"])))
		row.add_child(b)
	box.add_child(HSeparator.new())
	_collect_new(Bestiary.entry(selected))
	_detail(box, Bestiary.entry(selected))
	Bestiary.mark_read.call_deferred(Bestiary.entry(selected))
	return selected


static func _unread(e: Dictionary) -> bool:
	if not Bestiary.is_seen(e):
		return false
	if not Tasks.flags.has("bk_%s_seen" % e["id"]):
		return true
	for i: int in Bestiary.known_facts(e):
		if not Tasks.flags.has("bk_%s_%d" % [e["id"], i]):
			return true
	return Bestiary.has_photo(e) and not Tasks.flags.has("bk_%s_photo" % e["id"])


static func _detail(box: VBoxContainer, e: Dictionary) -> void:
	var seen := Bestiary.is_seen(e)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	box.add_child(h)
	var tr := TextureRect.new()
	tr.texture = Bestiary.image(e)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = Vector2(330, 440)
	h.add_child(tr)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	h.add_child(v)
	if not seen:
		v.add_child(_label("Unbekannt", 30, COL_DIM))
		v.add_child(_label("Du bist diesem Wesen noch nicht begegnet. Was du über es herausfindest – durch Begegnungen, Fotos und Forschung –, steht dann hier.", 18, COL_DIM, true))
		return
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := _label(Bestiary.display_name(e), 30, Color(0.95, 0.96, 0.98))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_label("Erkenntnisse " + Bestiary.progress(e) + ("   ·   📷 Foto" if Bestiary.has_photo(e) else ""), 16, COL_DIM))
	var stats := GridContainer.new()
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", 16)
	v.add_child(stats)
	var st: Dictionary = e.get("stats", {})
	for k: String in st:
		stats.add_child(_label(k, 16, COL_DIM))
		stats.add_child(_label(String(st[k]), 16, COL_TEXT))
	v.add_child(_label(String(e.get("intro", "")), 18, COL_TEXT, true))
	var facts: Array = e.get("facts", [])
	var known := Bestiary.known_facts(e)
	for group: Array in [["help", "WAS HILFT", COL_HELP, "✓ "], ["bad", "WAS NICHT HILFT · VORSICHT", COL_BAD, "✗ "], ["info", "BEOBACHTET", COL_INFO, "• "]]:
		var lines := []
		var hidden := 0
		for i in facts.size():
			var f: Dictionary = facts[i]
			if f.get("kind", "info") != group[0]:
				continue
			if known.has(i):
				lines.append([f["text"], _new.has(i)])
			else:
				hidden += 1
		if lines.is_empty() and hidden == 0:
			continue
		v.add_child(_label(group[1], 15, group[2]))
		for t: Array in lines:
			v.add_child(_label(group[3] + String(t[0]) + ("  ●" if t[1] else ""), 17, COL_NEW if t[1] else COL_TEXT, true))
		if hidden > 0:
			v.add_child(_label("?  %d noch unbekannt" % hidden, 15, COL_DIM))
	if Bestiary.has_photo(e):
		v.add_child(_label("EIGENES FOTO" + ("  ●" if _new.has("photo") else ""), 15, Color(0.95, 0.8, 0.45)))
		var file := PhotoCamera.photo_of(String(e["id"]))
		var img := PhotoCamera.load_photo(file)
		if img:
			var frame := PanelContainer.new()
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.92, 0.9, 0.85)
			sb.set_content_margin_all(6)
			frame.add_theme_stylebox_override("panel", sb)
			frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			v.add_child(frame)
			var pic := TextureRect.new()
			pic.texture = ImageTexture.create_from_image(img)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
			pic.custom_minimum_size = Vector2(320, 240)
			frame.add_child(pic)
			# Datumsstempel wie bei alten Digitalkameras
			var pday := PhotoCamera.photo_day_of(String(e["id"]))
			if pday > 0:
				var stp := _label(PhotoCamera.stamp(pday), 18, Color(1.0, 0.55, 0.12))
				stp.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
				stp.position = Vector2(210, 208)
				pic.add_child(stp)
		v.add_child(_label(String(e.get("photo", "")), 17, COL_TEXT, true))
	else:
		v.add_child(_label("Noch kein Foto. Mit der alten Digitalkamera ließe sich eins machen – wenn man sich traut.", 15, COL_DIM, true))
