class_name NoteReader
extends Control
## Ein Fund, groß auf dem Bildschirm (Christian 02.01.2027: „erscheint immer nur als Text, ohne Bedeutung“): das Blatt in der
## Handschrift dessen, der es geschrieben hat, ein leiser Ton, der wichtige Satz wird angestrichen. Was Christian dazu denkt, steht
## darunter. Lebt im ResearchMenu (Maus, Steuerung, Schließen). Wie welches Blatt aussieht: data/story/pinboard.json „papers“.

signal finished

var id := ""
var page := 0
var sheet: PaperSheet
var _pages: Array = []
var _t := 0.0
var _mark_t := 0.0
var _dim: ColorRect
var _holder: Control
var _hint: Label


static func data() -> Dictionary:
	return DataDB.load_json("res://data/story/pinboard.json")


## Hat diese Notiz ein Blatt? (Merkzettel und Schilder bleiben beim einfachen Text.)
static func has_paper(note_id: String) -> bool:
	return data().get("papers", {}).has(note_id)


## Die Blätter einer Notiz: [{style, key, art, paper, thought}]
static func pages(note_id: String) -> Array:
	var d: Dictionary = data().get("papers", {}).get(note_id, {})
	var full := String(Research.data().get("notes", {}).get(note_id, {}).get("text", ""))
	var out: Array = []
	for p: Dictionary in d.get("pages", [d]):
		var style := String(p.get("style", "hand"))
		var paper := full
		var thought := ""
		if p.has("paper"):
			paper = String(p["paper"])
			thought = String(p.get("thought", ""))
		elif style == "ding":
			paper = ""
			thought = full
		elif p.has("cut"):
			var at := full.find(String(p["cut"]))
			paper = full.substr(0, at).strip_edges()
			thought = full.substr(at).strip_edges()
		elif (style not in ["firma", "eigen"] or p.get("split", false)) and full.contains("»"):
			var s := split(full)
			paper = s[0]
			thought = s[1]
		out.append({"style": style, "key": String(p.get("key", "")), "art": String(p.get("art", "")), "paper": paper, "thought": thought})
	return out


## Trennt Geschriebenes (zwischen » und «) von dem, was Christian dazu sagt. Zitate im Zitat bleiben stehen.
static func split(t: String) -> Array:
	var depth := 0
	var inside: PackedStringArray = []
	var outside: PackedStringArray = []
	var cur := ""
	for i in t.length():
		var ch := t[i]
		if ch == "»":
			depth += 1
			if depth == 1:
				_keep(outside, cur)
				cur = ""
				continue
		elif ch == "«":
			depth -= 1
			if depth == 0:
				inside.append(cur.strip_edges())
				cur = ""
				continue
		cur += ch
	_keep(outside, cur)
	return ["\n\n".join(inside), " ".join(outside)]


## Nur ganze Sätze, keine übrig gebliebenen Gedankenstriche; die Unterschrift („– G. W.“) gehört zum Blatt und wird weggelassen
static func _keep(list: PackedStringArray, s: String) -> void:
	s = s.replace("\n", " ").strip_edges().trim_prefix("–").trim_suffix(":").strip_edges()
	if s.length() > 12:
		list.append(s if s[-1] in ".!?…)" else s + ".")


## Blatt für die kleine Karte an der Pinnwand
static func card_page(note_id: String) -> Dictionary:
	var all := pages(note_id)
	return all[clampi(int(data()["papers"][note_id].get("card", 0)), 0, all.size() - 1)]


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


func _ready() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0.015, 0.012, 0.01, 0.86)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dim)
	_holder = Control.new()
	_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_holder)
	_hint = UiStyle.label(self, "ui", 20, Color(1, 0.95, 0.85, 0.5))
	_hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -44
	_hint.offset_bottom = -16
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func open(note_id: String) -> void:
	id = note_id
	_pages = pages(note_id)
	visible = true
	_dim.modulate.a = 0.0
	create_tween().tween_property(_dim, "modulate:a", 1.0, 0.4)
	_show(0)


func close() -> void:
	visible = false
	for c in _holder.get_children():
		c.queue_free()
	sheet = null


func last_page() -> bool:
	return page >= _pages.size() - 1


## [E]: nächstes Blatt oder fertig. Zu früh gedrückt (gerade erst geöffnet) zählt nicht.
func next() -> void:
	if _t < 0.35:
		return
	if last_page():
		finished.emit()
	else:
		_show(page + 1)


func _show(n: int) -> void:
	page = n
	_t = 0.0
	_mark_t = 0.0
	for c in _holder.get_children():
		c.queue_free()
	var p: Dictionary = _pages[n]
	var vs := get_viewport_rect().size
	var thought := String(p["thought"])
	var room := vs.y - 120.0
	var lab: Label = null
	if thought != "":
		lab = UiStyle.label(_holder, "thought", 34 if thought.length() < 260 else 29, UiStyle.INK, thought)
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var lw := minf(1120.0, vs.x - 160.0)
		lab.custom_minimum_size.x = lw
		lab.size.x = lw
		lab.reset_size()
		lab.size.x = lw
		room -= lab.get_minimum_size().y + 44.0
	sheet = PaperSheet.new()
	sheet.style = p["style"]
	sheet.text = p["paper"]
	sheet.key = p["key"]
	sheet.art = p["art"]
	sheet.mark = 0.0
	# kurze Zettel groß, lange so, dass alles auf ein Blatt passt
	var n_ch := String(p["paper"]).length()
	var w := 1000.0
	var big := 1.35 if n_ch < 350 else 1.15
	sheet.pad = Vector2(84, 76)
	if sheet.art != "":
		w = 860.0
		sheet.pad = Vector2(40, 48)
		sheet.art_h = minf(PaperArt.height(sheet.art, w - 80.0), room * 0.72)
	elif n_ch < 90:
		w = 880.0
		big = 1.6
	elif n_ch > 700:
		big = 1.0
	_holder.add_child(sheet)
	sheet.setup(w, room, big)
	var total := sheet.size.y + (lab.get_minimum_size().y + 44.0 if lab else 0.0)
	var top := maxf((vs.y - 50.0 - total) * 0.5, 24.0)
	sheet.position = Vector2((vs.x - w) * 0.5, top)
	sheet.rotation_degrees = float(absi((id + str(n)).hash()) % 24) / 10.0 - 1.2
	if lab:
		lab.position = Vector2((vs.x - lab.size.x) * 0.5, top + sheet.size.y + 44.0)
		lab.modulate.a = 0.0
		lab.create_tween().tween_property(lab, "modulate:a", 1.0, 0.8).set_delay(0.7)
	sheet.modulate.a = 0.0
	var y := sheet.position.y
	sheet.position.y = y + 46.0
	var tw := sheet.create_tween().set_parallel()
	tw.tween_property(sheet, "modulate:a", 1.0, 0.35)
	tw.tween_property(sheet, "position:y", y, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_hint.text = "[E] weiter     [Esc] schließen" if not last_page() else "[E] weglegen"
	SoundBank.play_ui(self, "paper_open", -10.0)
	# der leise Ton nur einmal je Fund und nicht, wenn jemand den Zettel vorliest
	if n == 0 and not Voice.is_playing():
		SoundBank.play_ui(self, String(PaperSheet.STYLES[_pages[int(data()["papers"][id].get("card", 0))]["style"]].get("sound", "note_cold")), -15.0)


func _process(delta: float) -> void:
	if not visible or sheet == null:
		return
	_t += delta
	# erst lesen lassen, dann anstreichen
	var wait := clampf(String(_pages[page]["paper"]).length() * 0.006, 0.9, 2.6)
	if _t > wait and sheet.mark < 1.0:
		_mark_t += delta
		sheet.mark = minf(_mark_t / 0.9, 1.0)
