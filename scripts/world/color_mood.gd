class_name ColorMood
extends RefCounted
## Farbstimmung wie im Film (Christian 23.12.2026): Schatten und Lichter bekommen getrennte Farbtöne – je Tageszeit, drinnen und je Ort.
## Rechnet nur die vier Werte aus (data/world/moods.json); gezeichnet wird im Bildfilter (retro_screen.gdshader, RetroFilter.set_tones).
## Unkommentiert und schwach: Man soll beim Näherkommen spüren, dass sich etwas verändert.

static var _data: Dictionary = {}

var shadow := Vector3.ONE
var light := Vector3.ONE
var sat: float = 1.0
var contrast: float = 1.0


static func data() -> Dictionary:
	if _data.is_empty():
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/moods.json"))
		_data = v if v is Dictionary else {"times": {}}
	return _data


static func of(d: Dictionary) -> ColorMood:
	var m := ColorMood.new()
	m.shadow = _vec(d.get("shadow", [1, 1, 1]))
	m.light = _vec(d.get("light", [1, 1, 1]))
	m.sat = float(d.get("sat", 1.0))
	m.contrast = float(d.get("contrast", 1.0))
	return m


static func _vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func mix(o: ColorMood, w: float) -> void:
	shadow = shadow.lerp(o.shadow, w)
	light = light.lerp(o.light, w)
	sat = lerpf(sat, o.sat, w)
	contrast = lerpf(contrast, o.contrast, w)


## Obendrauf (Orte): Töne und Faktoren werden multipliziert statt ersetzt.
func add(o: ColorMood, w: float) -> void:
	shadow *= Vector3.ONE.lerp(o.shadow, w)
	light *= Vector3.ONE.lerp(o.light, w)
	sat *= lerpf(1.0, o.sat, w)
	contrast *= lerpf(1.0, o.contrast, w)


## Zielstimmung: day 0..1, low_sun 0..1 (Sonne steht tief), morning, drinnen 0..1, unter Tage, Ort des Spielers
static func target(day: float, low_sun: float, morning: bool, indoor: float, underground: bool, at: Vector3) -> ColorMood:
	var d := data()
	var t: Dictionary = d.get("times", {})
	var m := of(t.get("night", {}))
	m.mix(of(t.get("day", {})), day)
	m.mix(of(t.get("dawn" if morning else "dusk", {})), low_sun * 0.85)
	m.mix(of(d.get("inside", {})), indoor * 0.9)
	if underground:
		m.mix(of(d.get("underground", {})), 1.0)
	var places: Dictionary = d.get("places", {})
	for id: String in places:
		var p: Dictionary = places[id]
		var dist := WorldMap.place_pos(id).distance_to(Vector2(at.x, at.z))
		var w := 1.0 - smoothstep(float(p.get("full", 15.0)), float(p.get("reach", 50.0)), dist)
		if w > 0.001:
			m.add(of(p), w * (1.0 - indoor))
	return m


## Langsam zur Zielstimmung wandern
func approach(o: ColorMood, delta: float) -> void:
	mix(o, 1.0 - exp(-delta * 3.0 / maxf(float(data().get("fade_seconds", 7.0)), 0.1)))
