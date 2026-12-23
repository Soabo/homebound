class_name RareSky
extends RefCounted
## Seltene Himmel (Christian 23.12.2026): ganz selten Polarlicht in klaren Nächten, Nebensonnen an eiskalten klaren Tagen.
## Nichts wird gemeldet, nichts hat Folgen. Ob und wann, hängt an WorldState.sky_seed (je Spiel anders, wird gespeichert).
## Werte: data/world/live_world.json „rare_sky“. Zeichnen: shaders/sky.gdshader (aurora, halo) über DayNightEnvironment.

static var force_aurora: float = -1.0   ## nur für Bilder/Tests
static var force_halo: float = -1.0


static func _cfg(key: String, fallback: Variant) -> Variant:
	return (LiveWorld.data().get("rare_sky", {}) as Dictionary).get(key, fallback)


## Zeitfenster [von, bis] in Gesamtstunden für die Nacht (Polarlicht) bzw. den Tag (Nebensonnen) mit dieser Nummer; leer = keins.
static func window(kind: String, index: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s_%d_%d" % [kind, index, WorldState.sky_seed])
	if index + 1 < int(_cfg("from_day", 3)) or rng.randf() >= float(_cfg(kind + "_chance", 0.0)):
		return []
	var at: Array = _cfg(kind + "_start", [20.0, 23.0])
	var dur: Array = _cfg(kind + "_hours", [1.2, 2.4])
	var a := index * 24.0 + rng.randf_range(float(at[0]), float(at[1]))
	return [a, a + rng.randf_range(float(dur[0]), float(dur[1]))]


static func _in(w: Array, h: float) -> float:
	if w.is_empty():
		return 0.0
	return smoothstep(float(w[0]), float(w[0]) + 0.4, h) * (1.0 - smoothstep(float(w[1]) - 0.4, float(w[1]), h))


## Stärke 0..1; clear = Anteil klaren Himmels (Wetterübergang)
static func aurora(clear: float) -> float:
	if force_aurora >= 0.0:
		return force_aurora
	if clear < 0.05:
		return 0.0
	var h := TimeManager.get_total_hours()
	return _in(window("aurora", int(floor((h - 12.0) / 24.0))), h) * clear


static func halo(clear: float) -> float:
	if force_halo >= 0.0:
		return force_halo
	var cold := maxf(smoothstep(0.2, 0.5, WorldState.snow), smoothstep(0.35, 0.7, WorldState.frost))
	if clear < 0.05 or cold <= 0.0:
		return 0.0
	var h := TimeManager.get_total_hours()
	return _in(window("halo", int(floor(h / 24.0))), h) * clear * cold
