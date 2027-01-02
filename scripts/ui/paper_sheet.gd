class_name PaperSheet
extends Control
## Ein Blatt Papier mit Handschrift oder Schreibmaschine (Christian 02.01.2027: Funde groß lesen, Pinnwand).
## Setzt die Wörter selbst, damit der wichtige Satz (key) von Hand angestrichen werden kann. Groß für NoteReader,
## klein als Karte und Klebezettel für PinBoardView.

const STYLES := {
	"stefanie": {"font": "res://assets/fonts/NothingYouCouldDo.ttf", "size": 35, "line": 1.5, "bold": 0.5, "ink": Color(0.13, 0.16, 0.36), "paper": Color(0.98, 0.94, 0.84), "mark": Color(0.87, 0.42, 0.14), "sound": "note_warm"},
	"kind": {"font": "res://assets/fonts/SwankyandMooMoo.ttf", "size": 46, "line": 1.25, "bold": 0.9, "ink": Color(0.18, 0.3, 0.62), "paper": Color(1.0, 0.98, 0.93), "mark": Color(0.85, 0.3, 0.2), "sound": "note_warm"},
	"wendt": {"font": "res://assets/fonts/ReenieBeanie.ttf", "size": 50, "line": 1.05, "bold": 0.5, "ink": Color(0.2, 0.19, 0.18), "paper": Color(0.86, 0.85, 0.74), "mark": Color(0.72, 0.16, 0.12), "sound": "note_cold"},
	"hand": {"font": "res://assets/fonts/Kalam-Regular.ttf", "size": 33, "line": 1.35, "bold": 0.0, "ink": Color(0.14, 0.14, 0.2), "paper": Color(0.93, 0.89, 0.77), "mark": Color(0.72, 0.16, 0.12), "sound": "note_cold"},
	"firma": {"font": "res://assets/fonts/SpecialElite-Regular.ttf", "size": 29, "line": 1.5, "bold": 0.0, "ink": Color(0.1, 0.1, 0.1), "paper": Color(0.9, 0.9, 0.86), "mark": Color(0.72, 0.16, 0.12), "sound": "note_cold"},
	"eigen": {"font": "res://assets/fonts/Caveat.ttf", "size": 40, "line": 1.2, "bold": 0.5, "ink": Color(0.1, 0.1, 0.12), "paper": Color(0.95, 0.93, 0.87), "mark": Color(0.72, 0.16, 0.12), "sound": "note_cold"},
	"ding": {"font": "res://assets/fonts/Caveat.ttf", "size": 40, "line": 1.2, "bold": 0.5, "ink": Color(0.1, 0.1, 0.12), "paper": Color(0.9, 0.87, 0.78), "mark": Color(0.72, 0.16, 0.12), "sound": "note_warm"},
	"gelb": {"font": "res://assets/fonts/Caveat.ttf", "size": 34, "line": 1.12, "bold": 0.5, "ink": Color(0.13, 0.11, 0.06), "paper": Color(1.0, 0.86, 0.36), "mark": Color(0.72, 0.16, 0.12)},
	"gruen": {"font": "res://assets/fonts/Caveat.ttf", "size": 32, "line": 1.12, "bold": 0.5, "ink": Color(0.08, 0.14, 0.07), "paper": Color(0.7, 0.86, 0.55), "mark": Color(0.72, 0.16, 0.12)},
	"grau": {"font": "res://assets/fonts/Caveat.ttf", "size": 38, "line": 1.12, "bold": 0.5, "ink": Color(0.16, 0.16, 0.18), "paper": Color(0.78, 0.78, 0.77), "mark": Color(0.72, 0.16, 0.12)},
}

var style := "hand"
var text := ""
var key := ""
var art := ""
var head := ""                 ## kleine Überschrift (Klebezettel)
var struck: Array = []         ## Zeilen (Nummern), die durchgestrichen sind
var pad := Vector2(64, 56)
var font_size := 32
var mark := 1.0:               ## wie weit der Strich unter dem wichtigen Satz schon gezogen ist (0..1)
	set(v):
		mark = v
		queue_redraw()
var art_h := 0.0

static var _fonts := {}
static var _paper: Texture2D   ## festgehalten: ein Bild, das nur beim Zeichnen geladen wird, ist danach wieder weg (weiß)

var _words: Array = []         ## {t, x, y, w, key, line}
var _marks: Array = []         ## Striche unter dem wichtigen Satz: [von, bis]
var _height := 0.0


static func sheet_font(s: String) -> Font:
	if not _fonts.has(s):
		var d: Dictionary = STYLES[s]
		var v := FontVariation.new()
		v.base_font = load(String(d["font"]))
		if String(d["font"]).ends_with("Caveat.ttf"):
			v.variation_opentype = {"wght": 600}
		else:
			v.variation_embolden = float(d["bold"])
		_fonts[s] = v
	return _fonts[s]


## Blatt mit fester Breite; die Schrift wird kleiner, bis alles in max_h passt. Gibt die Größe zurück.
func setup(width: float, max_h: float, size_factor: float = 1.0, min_size: int = 15, fixed_h: bool = false) -> Vector2:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	font_size = int(float(STYLES[style]["size"]) * size_factor)
	var h := _layout(width)
	while h > max_h and font_size > min_size:
		font_size -= 1
		h = _layout(width)
	_height = h
	size = Vector2(width, max_h if fixed_h else h)
	custom_minimum_size = size
	pivot_offset = size * 0.5
	queue_redraw()
	return size


## Passt alles auf das Blatt? (für Tests)
func fits() -> bool:
	return _height <= size.y + 1.0


func _layout(width: float) -> float:
	_words.clear()
	_marks.clear()
	var f := sheet_font(style)
	var lh := font_size * float(STYLES[style]["line"])
	var y := pad.y + (art_h + minf(18.0, art_h * 0.07) if art != "" else 0.0)
	if head != "":
		y += font_size * 1.25
	var kf := text.find(key) if key != "" else -1
	var kt := kf + key.length()
	var space := f.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at := 0
	var line := 0
	var wmax := width - pad.x * 2.0
	for para: String in text.split("\n"):
		if para.strip_edges() == "":
			y += lh * 0.55
			at += para.length() + 1
			line += 1
			continue
		var x := 0.0
		for w: String in para.split(" "):
			var ww := f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x if w != "✓" else font_size * 0.6
			if x > 0.0 and x + ww > wmax:
				x = 0.0
				y += lh
			_words.append({"t": w, "x": pad.x + x, "y": y, "w": ww, "key": kf >= 0 and at + w.length() > kf and at < kt and w != "", "line": line})
			x += ww + space
			at += w.length() + 1
		y += lh
		line += 1
	# Striche: je Zeile vom ersten bis zum letzten Wort des Satzes
	for w: Dictionary in _words:
		if not w["key"]:
			continue
		if not _marks.is_empty() and absf(float(_marks[-1][0].y) - float(w["y"])) < 1.0:
			_marks[-1][1] = Vector2(float(w["x"]) + float(w["w"]), w["y"])
		else:
			_marks.append([Vector2(w["x"], w["y"]), Vector2(float(w["x"]) + float(w["w"]), w["y"])])
	if text == "":
		y -= 12.0
	return y + pad.y * 0.75


func has_key() -> bool:
	return not _marks.is_empty()


func _draw() -> void:
	var d: Dictionary = STYLES[style]
	var col: Color = d["paper"]
	var ink: Color = d["ink"]
	var f := sheet_font(style)
	var k := size.x / 900.0
	# weicher Schatten
	for i in 7:
		var g := float(7 - i) * 3.0 * maxf(k, 0.35)
		draw_rect(Rect2(Vector2(5, 9) * maxf(k, 0.4) - Vector2(g, g) * 0.6, size + Vector2(g, g) * 1.2), Color(0, 0, 0, 0.055))
	# Papier: kleine Karten zeigen nur einen Ausschnitt, damit Fasern und Knicke nicht zu fein werden
	var h := absi((text + art).hash())
	if _paper == null:
		_paper = load("res://assets/ui/paper_sheet.jpg")
	var tex := _paper
	if size.x < 500.0:
		var part := size * 1.4
		var o := Vector2(float(h % 500), float((h / 500) % 600)).min(tex.get_size() - part)
		draw_texture_rect_region(tex, Rect2(Vector2.ZERO, size), Rect2(o, part), col)
	else:
		draw_texture_rect(tex, Rect2(Vector2.ZERO, size), false, col)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.2, 0.15, 0.08, 0.22), false, 1.0)
	if style == "firma" and art == "" and size.x > 500.0:
		# Firmenkopf: nur eine Linie und ein Eingangsstempel, der Name steht im Text
		draw_line(Vector2(pad.x, pad.y * 0.62), Vector2(size.x - pad.x, pad.y * 0.62), Color(ink, 0.5), 2.0)
		draw_line(Vector2(pad.x, pad.y * 0.62 + 5), Vector2(size.x - pad.x, pad.y * 0.62 + 5), Color(ink, 0.25), 1.0)
	if art != "":
		PaperArt.draw(self, art, Rect2(pad.x, pad.y * 0.75, size.x - pad.x * 2.0, art_h))
	if head != "":
		draw_string(f, Vector2(pad.x, pad.y + font_size * 0.8), head, HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size * 1.15), Color(ink, 0.95))
		draw_line(Vector2(pad.x, pad.y + font_size * 1.02), Vector2(pad.x + f.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, int(font_size * 1.15)).x, pad.y + font_size * 0.98), Color(ink, 0.5), 2.0)
	var hand: bool = style != "firma"
	var asc := font_size * 0.86
	for i in _words.size():
		var w: Dictionary = _words[i]
		var p := Vector2(w["x"], float(w["y"]) + asc)
		if hand:
			p.y += float((h + i * 7919) % 100) / 100.0 * font_size * 0.07   # Hand hält die Linie nicht ganz
		if w["t"] == "✓":
			draw_polyline(PackedVector2Array([p + Vector2(0.05, -0.3) * font_size, p + Vector2(0.2, -0.08) * font_size, p + Vector2(0.5, -0.62) * font_size]), ink, font_size * 0.07, true)
			continue
		draw_string(f, p, w["t"], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
	# durchgestrichene Zeilen (erledigt)
	var done := {}
	for w: Dictionary in _words:
		if struck.has(w["line"]):
			var id := "%d_%d" % [w["line"], int(w["y"])]
			var e: Array = done.get(id, [Vector2(w["x"], w["y"]), Vector2.ZERO])
			e[1] = Vector2(float(w["x"]) + float(w["w"]), w["y"])
			done[id] = e
	for e: Array in done.values():
		_stroke(e[0] + Vector2(-4, asc * 0.72), e[1] + Vector2(6, asc * 0.66), Color(ink, 0.75), maxf(font_size * 0.06, 1.5), 1.0)
	# der Strich unter dem wichtigen Satz, Zeile für Zeile
	var total := 0.0
	for m: Array in _marks:
		total += (m[1] as Vector2).x - (m[0] as Vector2).x
	var left := total * clampf(mark, 0.0, 1.0)
	for m: Array in _marks:
		if left <= 0.0:
			break
		var length := (m[1] as Vector2).x - (m[0] as Vector2).x
		var dy := asc + font_size * 0.2
		_stroke((m[0] as Vector2) + Vector2(-4, dy), (m[1] as Vector2) + Vector2(5, dy), Color(d["mark"], 0.88), maxf(font_size * 0.1, 2.0), clampf(left / length, 0.0, 1.0))
		left -= length


## Von Hand gezogener Strich, bis zum Anteil part
func _stroke(a: Vector2, b: Vector2, c: Color, width: float, part: float) -> void:
	var pts := PackedVector2Array()
	var n := maxi(3, int(a.distance_to(b) / 14.0))
	var s := float(absi(text.hash()) % 100)
	for i in n + 1:
		var t := float(i) / n
		if t > part:
			break
		pts.append(a.lerp(b, t) + Vector2(0, sin(t * 5.0 + s) * width * 0.35 + sin(t * 17.0 + s) * width * 0.12))
	if pts.size() > 1:
		draw_polyline(pts, c, width, true)
