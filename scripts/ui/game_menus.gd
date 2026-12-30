class_name GameMenus
extends CanvasLayer
## Inventar (I/B) und Werkbank-Menü. Beide lassen die Welt weiterlaufen –
## nachts ist man also auch beim Herumkramen nicht sicher.

var _root: Control
var _title: Label
var _list: VBoxContainer
var _info: Label
var _mode: String = ""  ## "", "inventory", "crafting", "chest"
var _chest: StorageChest
var _slots_row: HBoxContainer
var _slot_boxes: Array[SlotBox] = []


## Schnellplatz im Inventar: Gegenstände hierher ziehen, untereinander tauschen,
## Rechtsklick leert den Platz, Linksklick wählt ihn aus.
class SlotBox extends PanelContainer:
	var index: int = 0
	var _name_label: Label
	var _icon_holder: CenterContainer

	func setup(i: int) -> void:
		index = i
		custom_minimum_size = Vector2(92, 92)
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = "Taste %d – Gegenstand hierher ziehen, Rechtsklick leert den Platz" % (i + 1)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		var num := Label.new()
		num.text = str(i + 1)
		num.add_theme_font_size_override("font_size", 14)
		num.add_theme_color_override("font_color", Color(0.75, 0.7, 0.6))
		v.add_child(num)
		_icon_holder = CenterContainer.new()
		_icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icon_holder.custom_minimum_size = Vector2(0, 36)
		v.add_child(_icon_holder)
		_name_label = Label.new()
		_name_label.add_theme_font_size_override("font_size", 13)
		_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD
		v.add_child(_name_label)
		refresh()

	func refresh() -> void:
		var id: String = Inventory.hotbar[index]
		var has := id != "" and Inventory.count(id) > 0
		_name_label.text = Inventory.display_name(id) if has else "Faust"
		for c in _icon_holder.get_children():
			c.queue_free()
		if has:
			_icon_holder.add_child(ItemIcons.make(id, 34))
		_name_label.add_theme_color_override("font_color", Color(0.95, 0.9, 0.8) if has else Color(0.5, 0.48, 0.44))
		var st := StyleBoxFlat.new()
		var sel := index == Inventory.selected
		st.bg_color = Color(0.14, 0.12, 0.1) if sel else Color(0.1, 0.09, 0.08)
		st.border_color = Color(0.95, 0.85, 0.6) if sel else Color(0.4, 0.33, 0.25)
		st.set_border_width_all(2)
		st.set_content_margin_all(6)
		add_theme_stylebox_override("panel", st)

	func _get_drag_data(_at: Vector2) -> Variant:
		var id: String = Inventory.hotbar[index]
		if id == "":
			return null
		set_drag_preview(GameMenus.drag_preview(Inventory.display_name(id)))
		return {"id": id, "from_slot": index}

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("id") and Inventory.is_holdable(String(data["id"]))

	func _drop_data(_at: Vector2, data: Variant) -> void:
		if data.has("from_slot"):
			Inventory.swap_slots(int(data["from_slot"]), index)
		else:
			Inventory.set_slot(index, String(data["id"]))
		SoundBank.play_ui(self, "menu_click", -6.0)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_RIGHT:
				Inventory.set_slot(index, "")
			elif event.button_index == MOUSE_BUTTON_LEFT and event.double_click:
				Inventory.select(index)


## Gegenstand in der Liste: lässt sich auf einen Schnellplatz ziehen (wenn er in die Hand passt).
class ItemDrag extends Label:
	var id: String = ""

	func _get_drag_data(_at: Vector2) -> Variant:
		if not Inventory.is_holdable(id):
			return null
		set_drag_preview(GameMenus.drag_preview(Inventory.display_name(id)))
		return {"id": id}


## Liste: einen Schnellplatz hierher ziehen = Platz leeren.
class ClearArea extends ScrollContainer:
	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		return data is Dictionary and data.has("from_slot")

	func _drop_data(_at: Vector2, data: Variant) -> void:
		Inventory.set_slot(int(data["from_slot"]), "")


static func drag_preview(text: String) -> Control:
	var p := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.2, 0.16, 0.1, 0.9)
	st.border_color = Color(0.95, 0.85, 0.6)
	st.set_border_width_all(1)
	st.set_content_margin_all(6)
	p.add_theme_stylebox_override("panel", st)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 18)
	p.add_child(l)
	return p


func _ready() -> void:
	name = "GameMenus"
	layer = 8
	add_to_group("game_menus")
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.visible = false
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.2
	panel.anchor_right = 0.8
	panel.anchor_top = 0.1
	panel.anchor_bottom = 0.9
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.06, 0.05, 0.95)
	style.border_color = Color(0.45, 0.35, 0.25)
	style.set_border_width_all(2)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	_root.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 34)
	_title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	v.add_child(_title)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 18)
	_info.add_theme_color_override("font_color", Color(0.8, 0.78, 0.72))
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(_info)
	# Schnellplätze 1–9 ganz oben im Inventar
	_slots_row = HBoxContainer.new()
	_slots_row.add_theme_constant_override("separation", 6)
	v.add_child(_slots_row)
	for i in Inventory.SLOTS:
		var box := SlotBox.new()
		box.setup(i)
		_slots_row.add_child(box)
		_slot_boxes.append(box)
	var scroll := ClearArea.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)
	var hint := Label.new()
	hint.text = "I / B / Esc  schließen"
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(0.6, 0.58, 0.52))
	v.add_child(hint)
	Inventory.changed.connect(_refresh)
	Inventory.hotbar_changed.connect(_refresh_slots)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		if _mode == "":
			if _player_free():
				open_inventory()
		else:
			close()
		get_viewport().set_input_as_handled()
	elif _mode != "" and event.is_action_pressed("pause_menu"):
		close()
		get_viewport().set_input_as_handled()


func _player_free() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Player
	return p != null and not p.input_locked and not get_tree().paused


func open_inventory() -> void:
	_open("inventory")


func open_chest(chest: StorageChest) -> void:
	_chest = chest
	_open("chest")


var _station: String = "workbench"


var _cooker: Node = null   ## Ofen oder Kamin, an dem gekocht wird (start_cooking / pot / take_pot)


## station: "workbench" (Werkbank) oder "stove" (Kochen am Ofen/Kamin – cooker = der Ofen bzw. Kamin)
func open_crafting(station: String = "workbench", cooker: Node = null) -> void:
	_station = station
	_cooker = cooker
	_open("crafting")


func _open(m: String) -> void:
	_mode = m
	_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var p := get_tree().get_first_node_in_group("player") as Player
	if p:
		p.input_locked = true
	SoundBank.play_ui(self, "backpack" if m == "inventory" else "menu_click", -4.0)
	_refresh()


func close() -> void:
	if _mode == "":
		return
	if _mode == "chest" and is_instance_valid(_chest):
		_chest.closed()
	_mode = ""
	_root.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var p := get_tree().get_first_node_in_group("player") as Player
	if p:
		p.input_locked = false


func is_open() -> bool:
	return _mode != ""


func _refresh_slots() -> void:
	for b in _slot_boxes:
		b.refresh()


func _refresh() -> void:
	_refresh_slots()
	_slots_row.visible = _mode == "inventory"
	if _mode == "":
		return
	for c in _list.get_children():
		c.queue_free()
	if _mode == "inventory":
		_fill_inventory()
	elif _mode == "chest":
		_fill_chest()
	else:
		_fill_crafting()


func _fill_inventory() -> void:
	_title.text = "Inventar"
	_info.text = "Traglast %.1f / %.0f kg%s      Hunger %d%%   Durst %d%%   Ausdauer %d%%\nGegenstände für die Hand (✋) auf einen Platz 1–9 ziehen. Leerer Platz = Faust." % [
		Inventory.total_weight(), Inventory.MAX_WEIGHT, "  – ÜBERLADEN, nur noch gehen" if Inventory.overloaded() else "",
		int(Survival.hunger), int(Survival.thirst), int(Survival.stamina)]
	if Inventory.items.is_empty():
		_list.add_child(_text("Du trägst nichts bei dir."))
		return
	for id in Inventory.items:
		var def := DataDB.item(id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		row.add_child(ItemIcons.make(id, 44))
		var l := ItemDrag.new()
		l.id = id
		var hand := Inventory.is_holdable(id)
		var slot := Inventory.slot_of(id)
		l.text = "%s%s  ×%d%s" % ["✋ " if hand else "", def.get("name", id), Inventory.count(id), ("   [Platz %d]" % (slot + 1)) if slot >= 0 else ""]
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", Color(0.95, 0.88, 0.7) if hand else Color(0.9, 0.88, 0.82))
		if hand:
			l.mouse_filter = Control.MOUSE_FILTER_STOP
			l.mouse_default_cursor_shape = Control.CURSOR_DRAG
			l.tooltip_text = "Auf einen Platz 1–9 ziehen"
		l.custom_minimum_size.x = 420   # Christian 17.12.: feste Breite wie die anderen Menüs, Knöpfe direkt daneben
		row.add_child(l)
		var wl := _text("%s · %.1f kg" % [def.get("category", ""), Inventory.weight_of(id) * Inventory.count(id)], 16, Color(0.6, 0.58, 0.5))
		wl.custom_minimum_size.x = 170
		row.add_child(wl)
		if def.has("use"):
			var b := _button("Essen" if def["use"].has("hunger") else ("Trinken" if def["use"].has("thirst") else "Benutzen"))
			b.pressed.connect(_on_use.bind(id))
			row.add_child(b)
		if def.has("build") or def.has("camera"):
			var b := _button("In die Hand")
			b.pressed.connect(_on_build.bind(id))
			row.add_child(b)
		# Christian 24.12.: einzeln ablegen; es liegt dann als Bündel am Boden. Wichtiges nur in die Truhe.
		if DropBags.can_drop(id):
			var many := Inventory.count(id) > 1
			var one := _button("1 ablegen" if many else "Ablegen")
			one.pressed.connect(_on_drop.bind(id, 1))
			row.add_child(one)
			if many:
				var all := _button("Alle")
				all.custom_minimum_size.x = 80
				all.pressed.connect(_on_drop.bind(id, 9999))
				row.add_child(all)
		else:
			row.add_child(_text("wichtig – nur in die Truhe", 15, Color(0.55, 0.52, 0.45)))
		_list.add_child(row)


## Truhe: links der Rucksack, rechts die Truhe. „1“ bewegt ein Stück, „Alle“ den ganzen Stapel.
func _fill_chest() -> void:
	_title.text = "Truhe"
	_info.text = "Traglast %.1f / %.0f kg  –  Was in der Truhe liegt, musst du nicht tragen." % [Inventory.total_weight(), Inventory.MAX_WEIGHT]
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 60)
	_list.add_child(cols)
	for side in ["bag", "chest"]:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 6)
		cols.add_child(col)
		var src: Dictionary = Inventory.items if side == "bag" else _chest.items
		var sum := 0.0
		for k in src:
			sum += Inventory.weight_of(k) * int(src[k])
		col.add_child(_text(("%s  %.1f kg" % ["Rucksack" if side == "bag" else "Truhe", sum]).replace(".", ","), 24, Color(0.95, 0.85, 0.65)))
		if src.is_empty():
			col.add_child(_text("leer", 18, Color(0.6, 0.58, 0.5)))
		for id in src.keys():
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			row.add_child(ItemIcons.make(id, 36))
			var l := _text("%s  ×%d" % [Inventory.display_name(id), int(src[id])], 18)
			l.custom_minimum_size.x = 250   # feste Breite: Knöpfe gleich daneben (Christian 17.12.)
			row.add_child(l)
			# Gewicht des Stapels (bei mehreren auch je Stück) – Christian 25.11.
			var each := Inventory.weight_of(id)
			var wt := "%.1f kg" % (each * int(src[id]))
			if int(src[id]) > 1:
				wt += "  (je %.2f)" % each
			var wl := _text(wt.replace(".", ","), 16, Color(0.6, 0.58, 0.5))
			wl.custom_minimum_size.x = 150
			wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(wl)
			for amount in [1, 9999]:
				var b := _button(("1 →" if amount == 1 else "Alle →") if side == "bag" else ("← 1" if amount == 1 else "← Alle"))
				b.custom_minimum_size = Vector2(80, 34)
				b.pressed.connect(_chest_move.bind(side, String(id), amount))
				row.add_child(b)
			col.add_child(row)


func _chest_move(side: String, id: String, amount: int) -> void:
	if not is_instance_valid(_chest):
		return
	var moved := _chest.put(id, amount) if side == "bag" else _chest.take(id, amount)
	if moved <= 0 and side == "chest":
		EventBus.notify("Das kannst du nicht mehr tragen.", 2.0)
	SoundBank.play_ui(self, "pickup" if side == "chest" else "place", -8.0)
	_refresh()


func _fill_crafting() -> void:
	var cooking := _station == "stove"
	_title.text = "Kochen" if cooking else "Werkbank"
	_info.text = ("Zutaten kommen in den Topf und garen, solange das Feuer brennt.   Roh wird einem leicht übel – abkochen und braten hilft." if cooking else
		"Traglast %.1f / %.0f kg   –   Bauteile auf die Schnellleiste legen und anwählen: Linksklick baut, R dreht." % [Inventory.total_weight(), Inventory.MAX_WEIGHT])
	_info.add_theme_color_override("font_color", Color(0.8, 0.78, 0.72))
	var busy := false
	if cooking and is_instance_valid(_cooker):
		var pot := _cooker.get("pot") as CookPot
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if pot:
			busy = true
			col.add_child(_text("IM TOPF:  " + pot.status_text(), 22, Color(1.0, 0.82, 0.45)))
			col.add_child(_text("fertig – herausnehmen" if pot.finished() else "gart, solange das Feuer brennt – unfertig herausnehmen gibt die Zutaten zurück", 15, Color(0.6, 0.65, 0.7)))
			var tb := _button("Herausnehmen")
			tb.pressed.connect(func() -> void:
				_cooker.call("take_pot")
				_refresh()
				# passte nicht in den Rucksack: Meldung hier im Menü zeigen (die Hinweiszeile liegt hinter dem Menü)
				if _cooker.get("pot") != null:
					_info.text = "Davon kannst du nicht mehr tragen – erst etwas trinken, ablegen oder in die Truhe legen."
					_info.add_theme_color_override("font_color", Color(1.0, 0.5, 0.4)))
			row.add_child(col)
			row.add_child(tb)
		else:
			col.add_child(_text("Der Topf ist leer.", 20, Color(0.6, 0.65, 0.7)))
			row.add_child(col)
		_list.add_child(row)
	var locked := 0
	var hints_shown := {}   # gleicher Bauplan für mehrere Rezepte (z. B. Steine) nur einmal grau zeigen
	for r: Dictionary in DataDB.recipes():
		if String(r.get("station", "workbench")) != _station:
			continue
		if not Research.recipe_unlocked(r):
			var hint := Research.blueprint_hint(r)
			if hint == "":
				locked += 1
			elif not hints_shown.has(hint):
				hints_shown[hint] = true
				var grow := HBoxContainer.new()
				grow.add_theme_constant_override("separation", 16)
				var gap := Control.new()
				gap.custom_minimum_size = Vector2(48, 48)   # bündig mit den Bildchen der übrigen Zeilen
				grow.add_child(gap)
				var grey := VBoxContainer.new()
				grey.custom_minimum_size.x = 560
				grey.add_child(_text("Unbekannter Bauplan", 22, Color(0.45, 0.45, 0.47)))
				grey.add_child(_text(hint, 16, Color(0.52, 0.52, 0.55)))
				grow.add_child(grey)
				_list.add_child(grow)
			continue
		if r.get("special", "") == "build_analyzer" and Research.tier >= 1:
			continue
		var gives: Dictionary = r.get("gives", {})
		var label: String = r.get("name", "")
		if label == "":
			var parts: PackedStringArray = []
			for id in gives:
				parts.append("%d× %s" % [int(gives[id]), Inventory.display_name(id)])
			label = ", ".join(parts)
		var needs: Dictionary = r.get("needs", {})
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		# Christian 17.12.: Bildchen davor, Knopf gleich daneben statt ganz rechts
		var icon_id := String(gives.keys()[0]) if not gives.is_empty() else (String(needs.keys()[0]) if not needs.is_empty() else "")
		row.add_child(ItemIcons.make(icon_id, 48))
		var col := VBoxContainer.new()
		col.custom_minimum_size.x = 560
		col.add_child(_text(label, 22))
		var ok := Inventory.has_all(needs)
		col.add_child(_needs_line(needs))
		row.add_child(col)
		if r.has("minutes"):
			col.add_child(_text("dauert %d Min." % int(r["minutes"]), 15, Color(0.6, 0.65, 0.7)))
		var b := _button("In den Topf" if cooking else "Herstellen")
		b.disabled = not ok or busy
		b.pressed.connect(_on_craft.bind(r))
		row.add_child(b)
		_list.add_child(row)
	if locked > 0:
		_list.add_child(_text("%d unbekannte(r) Bauplan/Baupläne – entstehen durch Forschung (Archiv auf dem Tablet) oder liegen irgendwo draußen" % locked, 18, Color(0.55, 0.7, 0.8)))


func _on_use(id: String) -> void:
	Inventory.use(id)


## Ablegen: kommt in ein Bündel am Boden vor einem (DropBags). Mehreres hintereinander landet im selben Bündel.
func _on_drop(id: String, amount: int = 1) -> void:
	if not DropBags.can_drop(id):
		EventBus.notify("%s lasse ich nicht hier draußen liegen. (In der Truhe in der Werkstatt ist Platz.)" % Inventory.display_name(id), 3.0)
		return
	var bags := DropBags.get_for(get_tree())
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if bags == null or p == null:
		return
	var n := bags.drop(p, id, amount)
	if n > 0:
		SoundBank.play_ui(self, "place", -8.0)
		EventBus.notify("Abgelegt: %d× %s." % [n, Inventory.display_name(id)], 1.5)


## Kann der Gegenstand verloren gehen (z. B. verschleppt, Changeling.scatter_items)? Nicht: Einzelstücke (Stapelgröße 1) aus Werkzeug, Kamera, Fund, Bauteil.
static func can_discard(id: String) -> bool:
	var def := DataDB.item(id)
	return not (int(def.get("stack", 99)) <= 1 and String(def.get("category", "")) in ["Werkzeug", "Kamera", "Fund", "Bauteil"])


## Bauteil auf die Schnellleiste legen und anwählen (Bauen geht aus der Hand, Christian 25.11.).
func _on_build(id: String) -> void:
	var slot := Inventory.slot_of(id)
	if slot < 0:
		slot = Inventory.hotbar.find("")
		if slot < 0:
			slot = Inventory.selected
		Inventory.set_slot(slot, id)
	Inventory.select(slot)
	close()


func _on_craft(r: Dictionary) -> void:
	if r.has("minutes") and is_instance_valid(_cooker) and _cooker.has_method("start_cooking"):
		# Kochen: Zutaten wandern in den Topf, garen in Echtzeit (nur mit Feuer) – Christian 23.11.
		var why := String(_cooker.call("start_cooking", r))
		if why == "":
			SoundBank.play_ui(self, "fire", -10.0)
			EventBus.notify("Im Topf: %s. Gart, solange das Feuer brennt." % (_cooker.get("pot") as CookPot).title(), 2.5)
		else:
			EventBus.notify(why, 2.5)
		_refresh()
		return
	var msg := Workbench.craft(r, get_tree())
	if msg == "":
		if r.has("minutes"):
			# Kochen braucht Zeit
			TimeManager.advance_hours(float(r["minutes"]) / 60.0)
			SoundBank.play_ui(self, "fire", -10.0)
			EventBus.notify("Fertig zubereitet (%d Min.)." % int(r["minutes"]), 2.0)
			Tasks.flag("cooked_" + String(r.get("id", "")))
			if not String(r.get("id", "")).begins_with("boil"):
				Tasks.flag("cooked_meal")
		else:
			SoundBank.play_ui(self, "workbench", -2.0)
			EventBus.notify("Hergestellt.", 1.5)
	else:
		EventBus.notify(msg, 2.5)
	_refresh()


## Zutaten einzeln gefärbt: grün = reicht, rot = fehlt noch (Christian 30.12.2026).
func _needs_line(needs: Dictionary) -> Control:
	var line := HFlowContainer.new()
	line.name = "Needs"
	line.add_theme_constant_override("h_separation", 6)
	line.add_theme_constant_override("v_separation", 0)
	line.add_child(_text("braucht:", 16, Color(0.62, 0.61, 0.58)))
	var left := needs.size()
	for id: String in needs:
		left -= 1
		var enough := Inventory.count(id) >= int(needs[id])
		line.add_child(_text("%s %d/%d%s" % [Inventory.display_name(id), Inventory.count(id), int(needs[id]), "," if left > 0 else ""], 16,
				Color(0.55, 0.85, 0.5) if enough else Color(0.95, 0.5, 0.4)))
	return line


func _text(t: String, size: int = 20, color: Color = Color(0.9, 0.88, 0.82)) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _button(t: String) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(130, 40)
	b.add_theme_font_size_override("font_size", 18)
	return b


## Beim Kochen den Fortschritt im Topf laufend nachführen (einmal pro Sekunde).
var _cook_refresh := 0.0


func _process(delta: float) -> void:
	if _mode != "crafting" or _station != "stove" or not is_instance_valid(_cooker) or _cooker.get("pot") == null:
		return
	_cook_refresh -= delta
	if _cook_refresh <= 0.0:
		_cook_refresh = 1.0
		_refresh()
