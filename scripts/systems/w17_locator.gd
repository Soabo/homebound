class_name W17Locator
extends CanvasLayer
## W-17 als Suchgerät: Trägt man es bei sich, summt es in der Nähe fremder Orte (data/world/map.json → w17_sites),
## je näher, desto schneller und höher. Unten in der Mitte eine kleine Anzeige.
## Der Sucher spürt W-17 auch (SeekerConfig.w17_range).

const RANGE := 320.0
## Ab dieser Signalstärke „schlägt W-17 voll aus“: der Ort wird auf der Karte markiert (Tasks-Flag w17_hit_<ort>).
const HIT_AT := 0.8
## Wie lange W-17 getragen sein muss, bevor der erklärende Gedanke kommt (Sekunden)
const HINT_DELAY := 6.0

var _label: Label
var _t: float = 0.0
var _beep: float = 0.0
var _player: Node3D
var _carried_for: float = 0.0


func _ready() -> void:
	name = "W17Locator"
	layer = 5
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 4)
	_label.anchor_left = 0.5
	_label.anchor_right = 0.5
	_label.anchor_top = 1.0
	_label.anchor_bottom = 1.0
	# rechts neben der Schleich-Anzeige, über der Schnellleiste (lag vorher mitten auf den Kästchen)
	_label.offset_left = 50
	_label.offset_right = 330
	_label.offset_top = -196
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_label.visible = false
	add_child(_label)


## 0..1: Signalstärke am Punkt und der Ort, der am stärksten anschlägt.
static func signal_at(p: Vector3) -> Array:
	var best := 0.0
	var best_id := ""
	var q := Vector2(p.x, p.z)
	for id: String in WorldMap.data().get("w17_sites", []):
		var d := WorldMap.place_pos(id).distance_to(q)
		var s := clampf(1.0 - d / RANGE, 0.0, 1.0)
		s = s * s
		if s > best:
			best = s
			best_id = id
	return [best, best_id]


func _process(delta: float) -> void:
	_t += delta
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Node3D
	var carried := Inventory.count("w17") > 0 and _player != null
	_label.visible = carried
	if not carried:
		_carried_for = 0.0
		return
	var sig := signal_at(_player.global_position)
	var s: float = sig[0]
	_carried_for += delta
	# Christian 28.11.: Vor „Dieselbe Handschrift“ ist W-17 noch kein Suchgerät – es knistert nur unruhig und leise.
	if not Research.w17_understood():
		_noise(delta, s)
		return
	if not Tasks.flags.has("w17_carried"):
		Tasks.flag("w17_carried")
	_explain(s)
	if s >= HIT_AT and String(sig[1]) != "":
		_mark_site(String(sig[1]))
	var bars := int(round(s * 6.0))
	_label.text = "W-17 Suchgerät  " + "▮".repeat(bars) + "▯".repeat(6 - bars)
	_label.modulate.a = 0.55 + 0.45 * (0.5 + 0.5 * sin(_t * lerpf(2.0, 14.0, s)))
	_beep -= delta
	if s > 0.02 and _beep <= 0.0:
		_beep = lerpf(3.2, 0.3, s)
		SoundBank.play_ui(self, "signal", lerpf(-26.0, -12.0, s), lerpf(0.7, 1.6, s))


## Unverstanden: kein Balken, keine Markierung – nur unregelmäßiges, leises Knistern (etwas dichter in der Nähe von Fremdem).
func _noise(delta: float, s: float) -> void:
	_label.text = "W-17  · knistert ·"
	_label.modulate.a = 0.4 + 0.2 * sin(_t * 1.3)
	_beep -= delta
	if _beep <= 0.0:
		_beep = randf_range(2.5, 7.0) * lerpf(1.0, 0.6, s)
		SoundBank.play_ui(self, "static", randf_range(-34.0, -28.0), randf_range(0.8, 1.3))
	if _carried_for >= HINT_DELAY and not Tasks.flags.has("w17_hint_noise"):
		Tasks.flag("w17_hint_noise")
		EventBus.notify("W-17 knistert, aber ohne Muster. Ich verstehe es noch nicht. Es gehört in die Fassung am Funkgerät – nur damit kann das Analysegerät ihre Funde lesen.", 7.0)


## Christian 25.11.: Beim ersten Tragen soll klar werden, was W-17 tut und wohin es führt.
func _explain(s: float) -> void:
	if _carried_for < HINT_DELAY or Tasks.flags.has("w17_hint"):
		return
	Tasks.flag("w17_hint")
	if s > 0.02:
		EventBus.notify("W-17 piept. Je näher ich an etwas Fremdes komme, desto schneller – wie ein Suchgerät. Wo es voll ausschlägt, markiere ich die Stelle auf der Karte [M].", 7.0)
	else:
		EventBus.notify("W-17 ist kalt und still. Aber am Funkgerät hat es geknackt, im Takt der Lichter. Vielleicht schlägt es an, wenn ich in die Nähe von etwas Fremdem komme.", 7.0)


## Ort, an dem W-17 voll ausschlägt: einmal melden und auf der Karte markieren.
func _mark_site(id: String) -> void:
	var key := "w17_hit_" + id
	if Tasks.flags.has(key):
		return
	Tasks.flag(key)
	var place: Dictionary = WorldMap.places().get(id, {})
	var nm := String(place.get("name", "hier"))
	EventBus.notify("W-17 schlägt voll aus – %s. Ich markiere die Stelle auf der Karte." % nm, 5.0)
	SoundBank.play_ui(self, "signal", -8.0, 1.9)


## Orte, an denen W-17 schon voll ausgeschlagen hat (für die Karte).
static func hit_sites() -> Array[String]:
	var out: Array[String] = []
	for id: String in WorldMap.data().get("w17_sites", []):
		if Tasks.flags.has("w17_hit_" + id):
			out.append(id)
	return out
