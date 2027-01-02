class_name PinBoardView
extends Control
## Zeichnet die Pinnwand (Christian 02.01.2027): Karten der wichtigen Funde, roter Faden, drei Klebezettel (als Nächstes, daheim,
## offene Frage). Groß auf dem Bildschirm und – dieselbe Zeichnung – als Bild auf dem Brett in der Stube (PinBoard).

signal picked(note_id: String)

const SIZE := Vector2(1760, 1000)
const CARD := Vector2(212, 128)
const THREAD := Color(0.72, 0.09, 0.07)

var interactive := false
var cards := {}                ## Notiz -> PaperSheet
var notes_sheets := {}         ## gelb | gruen | grau -> PaperSheet
var threads: Array = []        ## {from, to, tag, part, open}
var _under: Control            ## Fäden, die nach unten laufen: hinter den Karten, sonst streichen sie die Schrift durch
var _over: Control             ## waagrechte Fäden, Nadeln und Zettelchen über den Karten

static var _cork: Texture2D


static func cfg() -> Dictionary:
	return NoteReader.data()


func _init() -> void:
	size = SIZE
	custom_minimum_size = SIZE
	clip_contents = true


## Brett aufbauen. pinned = angeheftete Notizen, fresh = davon neu (kommen einzeln mit reveal()).
func build(pinned: Array, fresh: Array = []) -> void:
	for c in get_children():
		c.queue_free()
	cards.clear()
	notes_sheets.clear()
	threads.clear()
	_under = Control.new()
	_under.size = SIZE
	_under.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_under)
	_under.draw.connect(_draw_threads.bind(false))
	var pins: Dictionary = cfg().get("pins", {})
	for id: String in pins:
		if pinned.has(id):
			_card(id, pins[id], not fresh.has(id))
	_sticky()
	for l: Array in cfg().get("links", []):
		if cards.has(l[0]) and cards.has(l[1]):
			threads.append({"from": _pin_of(cards[l[0]]), "to": _pin_of(cards[l[1]]), "tag": String(l[2]), "ids": [l[0], l[1]],
				"part": 0.0 if fresh.has(l[0]) or fresh.has(l[1]) else 1.0, "open": false})
	_question_thread(fresh)
	_over = Control.new()
	_over.size = SIZE
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.z_index = 5
	add_child(_over)
	_over.draw.connect(_draw_over)
	queue_redraw()


func _card(id: String, pin: Dictionary, shown: bool) -> void:
	var p := NoteReader.card_page(id)
	var s := PaperSheet.new()
	s.style = p["style"]
	s.key = p["key"]
	s.art = p["art"]
	s.pad = Vector2(13, 30)
	s.text = p["key"]
	if s.art != "":
		s.pad = Vector2(9, 14)
		s.text = s.text if p["paper"] != "" else ""
		s.art_h = 72.0 if s.text != "" else 100.0
	add_child(s)
	s.setup(CARD.x, CARD.y, 0.72 if s.style == "firma" else 0.78, 11, true)
	s.mark = 1.0 if s.art == "" and s.style != "eigen" else 0.0
	s.position = Vector2(pin["at"][0], pin["at"][1]) - s.size * 0.5
	s.rotation_degrees = float(pin.get("turn", 0.0))
	s.visible = shown
	cards[id] = s
	if interactive:
		s.mouse_filter = Control.MOUSE_FILTER_STOP
		s.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		s.mouse_entered.connect(func() -> void:
			s.z_index = 3
			s.create_tween().tween_property(s, "scale", Vector2.ONE * 1.1, 0.1))
		s.mouse_exited.connect(func() -> void:
			s.z_index = 0
			s.create_tween().tween_property(s, "scale", Vector2.ONE, 0.12))
		s.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				s.accept_event()
				picked.emit(id))


## Die Spur, um die es gerade geht: erste Hauptspur, sonst erste Nebenspur
static func lead() -> Dictionary:
	var a := Story.active_steps()
	return a[0] if not a.is_empty() else {}


static func place_of(step: Dictionary) -> String:
	var t := String(step.get("target", ""))
	if t == "" or t == "hut":
		return "daheim" if t == "hut" else ""
	return String(WorldMap.places()[t]["name"]) if WorldMap.places().has(t) else ""


## Zeilen für „Daheim“: offene Aufgaben des Tages und die ersten Ziele; Erledigtes durchgestrichen
static func home_lines() -> Array:
	var open: Array = []
	var done: Array = []
	for d: Dictionary in Tasks.daily():
		(done if d["done"] else open).append({"t": String(d["title"]), "done": bool(d["done"])})
	var goals: Array = []
	for g: Dictionary in Tasks.open_goals():
		goals.append({"t": String(g.get("title", "")), "done": false})
	var out := goals.slice(0, 2) + open
	return out.slice(0, 5) + done.slice(0, maxi(0, 6 - mini(out.size(), 5)))


static func question() -> Array:
	return cfg().get("questions", {}).get(String(lead().get("id", "")), [])


func _sticky() -> void:
	var l := lead()
	if not l.is_empty():
		var t := String(l.get("title", "")) + "\n\n" + String(l.get("text", ""))
		if Story.hint_shown(String(l["id"])) and l.has("hint"):
			t += "\n\n" + String(l["hint"])
		var where := place_of(l)
		if where != "":
			t += "\n\nWo: " + where
		_note("gelb", "Als Nächstes", t, String(l.get("title", "")), Vector2(212, 786), Vector2(366, 372), -1.6)
	var lines := home_lines()
	if not lines.is_empty():
		var txt: PackedStringArray = []
		var struck: Array = []
		for i in lines.size():
			txt.append("– " + String(lines[i]["t"]))
			if lines[i]["done"]:
				struck.append(i)
		_note("gruen", "Daheim", "\n".join(txt), "", Vector2(566, 862), Vector2(290, 236), 1.8, struck)
	var q := question()
	if not q.is_empty():
		_note("grau", "", String(q[0]), "", Vector2(566, 668), Vector2(262, 108), -1.2)


func _note(style: String, head: String, text: String, key: String, at: Vector2, box: Vector2, turn: float, struck: Array = []) -> void:
	var s := PaperSheet.new()
	s.style = style
	s.head = head
	s.text = text
	s.key = key
	s.struck = struck
	s.pad = Vector2(18, 22)
	add_child(s)
	s.setup(box.x, box.y, 0.86, 13, true)
	s.position = at - box * 0.5
	s.rotation_degrees = turn
	notes_sheets[style] = s


func _pin_of(s: PaperSheet) -> Vector2:
	return s.position + s.size * 0.5 + Vector2(0, -s.size.y * 0.5 + 10.0).rotated(s.rotation)


func _question_thread(fresh: Array) -> void:
	var q := question()
	if q.is_empty() or not notes_sheets.has("grau") or not cards.has(String(q[1])):
		return
	threads.append({"from": _pin_of(cards[q[1]]), "to": _pin_of(notes_sheets["grau"]), "tag": "", "ids": [q[1]],
		"part": 0.0 if fresh.has(q[1]) else 1.0, "open": true})


## Neue Funde einzeln anheften, danach die Fäden ziehen
func reveal(fresh: Array) -> void:
	var todo := fresh.filter(func(id: String) -> bool: return cards.has(id))
	if todo.is_empty():
		return
	var gap := minf(0.55, 4.0 / todo.size())
	var tw := create_tween()
	tw.tween_interval(0.5)
	for id: String in todo:
		tw.tween_callback(_pin_card.bind(id))
		tw.tween_interval(gap)
	for t: Dictionary in threads:
		if float(t["part"]) < 1.0:
			tw.tween_method(func(v: float) -> void:
				t["part"] = v
				_under.queue_redraw()
				_over.queue_redraw(), 0.0, 1.0, minf(0.5, gap * 1.2))


func _pin_card(id: String) -> void:
	var s: PaperSheet = cards[id]
	s.visible = true
	s.scale = Vector2.ONE * 1.5
	s.modulate.a = 0.0
	var tw := s.create_tween().set_parallel()
	tw.tween_property(s, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(s, "modulate:a", 1.0, 0.12)
	SoundBank.play_ui(self, "pin_push", -8.0, randf_range(0.93, 1.07))
	_over.queue_redraw()


func _draw() -> void:
	if _cork == null:
		_cork = load("res://assets/ui/cork.jpg")
	draw_texture_rect(_cork, Rect2(Vector2.ZERO, SIZE), true)
	for i in 10:   # zum Rahmen hin dunkler
		draw_rect(Rect2(Vector2.ZERO, SIZE).grow(-i * 4.0), Color(0.1, 0.05, 0.02, 0.16 * (1.0 - i / 10.0)), false, 4.0)


static func _curve(a: Vector2, b: Vector2, part: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var sag := 6.0 + a.distance_to(b) * 0.045
	var n := 24
	for i in n + 1:
		var t := float(i) / n
		if t > part + 0.001:
			break
		pts.append(a.lerp(b, t) + Vector2(0, sin(t * PI) * sag))
	return pts


static func _flat(t: Dictionary) -> bool:
	return absf((t["from"] as Vector2).y - (t["to"] as Vector2).y) < 70.0


func _draw_threads(flat: bool) -> void:
	var on := _over if flat else _under
	for t: Dictionary in threads:
		if (_flat(t) and absf((t["from"] as Vector2).x - (t["to"] as Vector2).x) < 300.0) != flat:
			continue
		var pts := _curve(t["from"], t["to"], float(t["part"]))
		if float(t["part"]) <= 0.0 or pts.size() < 2:
			continue
		var sh := PackedVector2Array()
		for p in pts:
			sh.append(p + Vector2(3, 6))
		if t["open"]:
			for i in range(0, pts.size() - 1, 2):
				on.draw_line(pts[i], pts[i + 1], THREAD, 3.6, true)
		else:
			on.draw_polyline(sh, Color(0, 0, 0, 0.3), 3.5, true)
			on.draw_polyline(pts, THREAD, 3.8, true)
			on.draw_polyline(pts, Color(0.95, 0.35, 0.28, 0.45), 1.2, true)


func _draw_over() -> void:
	_draw_threads(true)
	for t: Dictionary in threads:
		if t["tag"] != "" and float(t["part"]) >= 1.0:
			var f := PaperSheet.sheet_font("eigen")
			var w := f.get_string_size(t["tag"], HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
			var pts := _curve(t["from"], t["to"], 1.0)
			var m := pts[pts.size() / 2]
			if not _flat(t):   # in die Lücke über der unteren Karte, nicht auf die Schrift
				var low: Vector2 = t["from"] if (t["from"] as Vector2).y > (t["to"] as Vector2).y else t["to"]
				var high: Vector2 = t["to"] if low == t["from"] else t["from"]
				m = low + (high - low) * (36.0 / maxf(low.y - high.y, 1.0))
			else:   # am oberen Kartenrand, zwischen zwei Karten
				var a: Vector2 = t["from"]
				var b: Vector2 = t["to"]
				m = a.lerp(b, 0.5 if absf(a.x - b.x) < 300.0 else 122.0 / absf(a.x - b.x)) + Vector2(0, -4)
			_over.draw_rect(Rect2(m + Vector2(-w * 0.5 - 5, -9), Vector2(w + 14, 26)), Color(0, 0, 0, 0.3))
			_over.draw_rect(Rect2(m + Vector2(-w * 0.5 - 7, -12), Vector2(w + 14, 26)), Color(0.97, 0.95, 0.9))
			_over.draw_string(f, m + Vector2(-w * 0.5, 7), t["tag"], HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(0.15, 0.1, 0.1))
	for id: String in cards:
		if (cards[id] as PaperSheet).visible:
			_pin(_pin_of(cards[id]), Color(0.78, 0.12, 0.1))
	for k: String in notes_sheets:
		_pin(_pin_of(notes_sheets[k]), {"gelb": Color(0.85, 0.15, 0.1), "gruen": Color(0.9, 0.9, 0.88), "grau": Color(0.25, 0.3, 0.55)}[k])


func _pin(p: Vector2, c: Color) -> void:
	_over.draw_circle(p + Vector2(4, 7), 8.0, Color(0, 0, 0, 0.3))
	_over.draw_circle(p, 8.5, c.darkened(0.35))
	_over.draw_circle(p + Vector2(-0.8, -1.2), 7.0, c)
	_over.draw_circle(p + Vector2(-2.6, -3.2), 2.2, Color(1, 1, 1, 0.65))
