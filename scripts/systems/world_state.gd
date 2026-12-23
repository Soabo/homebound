extends Node
## World State Manager (GDD 3.6 / 17.2): verwaltet, wie sehr die Aliens das Tal verändern.
##
## Terraforming-Wert wächst mit jedem Tag und mit dem Forschungsfortschritt (Entscheidung Phase 8).
## Daraus ergeben sich Stufen:
##   0 normal · 1 Stille, Pilzringe · 2 fremde Pflanzen, Nebel gegen den Wind, kahle Bäume
##   3 verfärbtes Wasser (Filter nötig) · 4 schwebende Steine, Adern im Boden
## Außerdem: Wucherungen des Organismus (Quelle in der Höhle), Zustand der fremden Struktur.

signal changed
signal stage_changed(stage: int)

const CONFIG_PATH := "res://data/world/world_state.tres"
const STAGE_MESSAGES := {
	1: "Heute Morgen ist es seltsam still im Wald. Kaum ein Vogel ist zu hören.",
	2: "Nebel zieht gegen den Wind durchs Tal. Im Wald wachsen Pflanzen, die du nie gesehen hast.",
	3: "Das Wasser im Bach hat sich verfärbt. Ohne Filter solltest du es nicht mehr trinken.",
	4: "Bei der fremden Struktur schweben Steine in der Luft. Das Tal verändert sich grundlegend.",
}
## Organismus: wächst von der Höhle am Bach Richtung Hütte
const CAVE := Vector3(49.0, 0.0, -72.0)

## Tempo und Wachstum: data/world/world_state.tres
var config: WorldConfig

var structure_off: bool = false
var pylons_off: Array = []
var source_alive: bool = true
var patches: Array = []          ## [{"id": int, "x": float, "z": float}]
var next_patch_id: int = 0
var drone_part_dropped: bool = false
var last_stage: int = 0
var spread_day: int = 0
## Wetter: clear | cloudy | rain | fog | storm | snow (Werte in WorldConfig weather_*), bis wann (Gesamtstunden)
var weather: String = "clear"
var weather_until: float = 20.0
## Wie nass Boden und Pflanzen sind (0..1)
var wetness: float = 0.0
var _weather_rng := RandomNumberGenerator.new()
var _wet_last: float = 0.0
## Spätherbst: Schneedecke und Raureif (0..1), Shader-Globale snow/frost setzt der Wind-Knoten
var snow: float = 0.0
var frost: float = 0.0
var ice: float = 0.0        ## Eis auf dem Wasser 0..1 (IceWorld, Shader-Global ice)
var first_snow_done: bool = false
## Wie viel Schnee seit Spielbeginn gefallen ist (für Spuren, die zugeschneit werden)
var snowfall_total: float = 0.0
signal weather_changed(kind: String)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	config = load(CONFIG_PATH) as WorldConfig
	if config == null:
		config = WorldConfig.new()
	TimeManager.day_changed.connect(_on_day_changed)
	Research.changed.connect(_check_stage)
	_weather_rng.randomize()


func _process(_delta: float) -> void:
	var now := TimeManager.get_total_hours()
	if now >= weather_until:
		_next_weather(now)
	# Nässe: steigt im Regen, trocknet sonst langsam (auch über Schlaf und Zeitsprünge hinweg)
	var hours := clampf(now - _wet_last, 0.0, 12.0)
	_wet_last = now
	if weather in ["rain", "storm"]:
		wetness = minf(1.0, wetness + config.wet_per_hour * hours)
	else:
		wetness = maxf(0.0, wetness - config.dry_per_hour * hours * (0.4 if weather == "fog" else 1.0))
	_update_snow(now, hours)
	_update_ice(now, hours)


## Schneedecke und Raureif fortschreiben (auch über Schlaf und Zeitsprünge hinweg).
func _update_snow(now: float, hours: float) -> void:
	var h := fmod(now, 24.0)
	var day_time := h >= 9.0 and h < 16.0
	# Der erste Schnee kommt sicher am Abend von first_snow_day
	var first_at := float(config.first_snow_day - 1) * 24.0 + config.first_snow_hour
	if not first_snow_done and now >= first_at:
		first_snow_done = true
		# verschlafen? Dann liegt schon Schnee, wenn man aufwacht – und es schneit noch ein wenig
		var late := now - first_at
		if late > 1.0:
			snow = clampf(minf(late, config.first_snow_hours) * config.snow_per_hour, snow, 0.85)
		set_weather("snow", maxf(config.first_snow_hours - late, 2.0))
		EventBus.notify("Es schneit. Der erste Schnee." if late <= 1.0 else "Draußen ist alles weiß. Der erste Schnee.", 4.5)
		Tasks.flag("first_snow")
	match weather:
		"snow":
			snow = minf(1.0, snow + config.snow_per_hour * hours)
			snowfall_total += config.snow_per_hour * hours
			frost = maxf(0.0, frost - config.frost_melt_per_hour * hours)
		"rain", "storm":
			snow = maxf(0.0, snow - config.melt_rain_per_hour * hours)
			frost = 0.0
		_:
			if day_time:
				snow = maxf(0.0, snow - config.melt_day_per_hour * hours * (1.0 if weather == "clear" else 0.4))
	if weather != "snow" and weather != "rain" and weather != "storm":
		var cold_night := TimeManager.is_night()
		if cold_night:
			var clear := 1.0 if weather == "clear" else config.frost_cloud_factor
			frost = minf(1.0, frost + config.frost_per_hour * hours * clear)
		elif h >= config.frost_melt_from_hour:
			frost = maxf(0.0, frost - config.frost_melt_per_hour * hours * (1.0 if weather == "clear" else 0.6))


## Eis: wächst in jeder kalten Stunde langsam, taut im Regen und an Tagen ohne Schnee.
func _update_ice(now: float, hours: float) -> void:
	var h := fmod(now, 24.0)
	if weather == "rain" or weather == "storm":
		ice -= config.ice_melt_rain_per_hour * hours
	elif TimeManager.is_night() or snow >= config.ice_snow_from:
		ice += config.ice_per_hour * hours
	elif h >= config.frost_melt_from_hour:
		ice -= config.ice_melt_day_per_hour * hours
	ice = clampf(ice, 0.0, 1.0)


## Wie stark es gerade schneit (0..1, für Kälte und Sicht)
func snowing() -> float:
	return 1.0 if weather == "snow" else 0.0


## Das Wetter steht seit 23.12. einige Tage im Voraus fest (weather_plan), damit die Wetterwarte am Rachel ehrlich vorhersagen
## kann: Liste {kind, hours}, was auf das laufende Wetter folgt.
var weather_plan: Array = []


func _next_weather(now: float) -> void:
	var t := weather_until
	# viel zu spät dran (alter Spielstand) oder vorzeitig gerufen: ab jetzt neu würfeln
	if now - t > 72.0 or t > now:
		weather_plan.clear()
		weather_until = now
		t = now
	_fill_plan(now + 1.0)
	var pick := {"kind": weather, "hours": 3.0}
	# verschlafen? Alles überspringen, was inzwischen schon vorbei ist
	while not weather_plan.is_empty():
		pick = weather_plan.pop_front()
		t += float(pick["hours"])
		if t > now:
			break
	set_weather(String(pick["kind"]), maxf(t - now, 0.05))


## Plan so weit füllen, dass er bis zur Stunde `until` reicht.
func _fill_plan(until: float) -> void:
	var t := weather_until
	var prev := weather
	for e: Dictionary in weather_plan:
		t += float(e["hours"])
		prev = String(e["kind"])
	while t < until and weather_plan.size() < 200:
		var e := _roll_weather(t, prev)
		weather_plan.append(e)
		t += float(e["hours"])
		prev = String(e["kind"])


## Was kommt die nächsten Stunden? [{kind, from, to}] in Gesamtstunden, lückenlos ab jetzt.
func forecast(hours: float = 48.0) -> Array:
	var now := TimeManager.get_total_hours()
	var end := now + hours
	_fill_plan(end + 12.0)
	var out: Array = [{"kind": weather, "from": now, "to": maxf(weather_until, now)}]
	var t := maxf(weather_until, now)
	for e: Dictionary in weather_plan:
		if t >= end + 12.0:
			break
		out.append({"kind": String(e["kind"]), "from": t, "to": t + float(e["hours"])})
		t += float(e["hours"])
	# Der erste Schnee schiebt sich dazwischen, alles danach rückt nach hinten (wie in _update_snow)
	var first := float(config.first_snow_day - 1) * 24.0 + config.first_snow_hour
	if not first_snow_done and first > now and first < end:
		var res: Array = []
		var shift := 0.0
		for e: Dictionary in out:
			if shift == 0.0 and float(e["to"]) > first:
				if float(e["from"]) < first:
					res.append({"kind": e["kind"], "from": e["from"], "to": first})
				res.append({"kind": "snow", "from": first, "to": first + config.first_snow_hours})
				shift = first + config.first_snow_hours - float(e["to"])
			else:
				res.append({"kind": e["kind"], "from": float(e["from"]) + shift, "to": float(e["to"]) + shift})
		out = res
	return out.filter(func(e: Dictionary) -> bool: return float(e["to"]) > float(e["from"]) and float(e["from"]) < end)


## Ein Wetter für die Gesamtstunde `at` auswürfeln, prev = was davor war.
func _roll_weather(at: float, prev: String) -> Dictionary:
	var h := fmod(at, 24.0)
	var w := {"clear": config.weather_clear, "cloudy": config.weather_cloudy, "rain": config.weather_rain,
		"fog": config.weather_fog * (config.fog_morning_factor if h >= 4.0 and h < 9.0 else 1.0), "storm": config.weather_storm}
	# Spätherbst: ab dem ersten Schnee kann es schneien, Regen und Gewitter werden seltener
	var season := 0.0
	if at >= float(config.first_snow_day - 1) * 24.0 + config.first_snow_hour:
		season = clampf(float(int(at / 24.0) + 1 - config.first_snow_day + 1) / maxf(float(config.snow_ramp_days), 1.0), 0.2, 1.0)
	w["snow"] = config.weather_snow * season * (0.4 if prev == "snow" else 1.0)
	w["rain"] = float(w["rain"]) * lerpf(1.0, config.snow_rain_cut, season)
	w["storm"] = float(w["storm"]) * lerpf(1.0, 0.3, season)
	# nicht zweimal hintereinander dasselbe Unwetter
	# nach Regen/Gewitter eher eine Pause (Christian 14.11.: Regen hörte gefühlt nie auf)
	if prev in ["storm", "rain"]:
		w["storm"] = float(w["storm"]) * 0.3
		w["rain"] = float(w["rain"]) * config.rain_repeat_factor
	var total := 0.0
	for k: String in w:
		total += float(w[k])
	var roll := _weather_rng.randf() * total
	var pick := "clear"
	for k: String in w:
		roll -= float(w[k])
		if roll <= 0.0:
			pick = k
			break
	return {"kind": pick, "hours": _weather_rng.randf_range(config.weather_hours.x, config.weather_hours.y)}


## Wetter setzen (für Tests und Bildschirmfotos auch direkt): kind und Dauer in Spielstunden.
func set_weather(kind: String, hours: float) -> void:
	weather = kind
	weather_until = TimeManager.get_total_hours() + hours
	weather_changed.emit(kind)


## Windstärke und Bewölkung des aktuellen Wetters (0..1).
func weather_wind() -> float:
	return float(config.get("wind_" + weather))


func weather_clouds() -> float:
	return float(config.get("clouds_" + weather))


## Terraforming-Wert: ~0.13 pro Tag (halb so viel, wenn die Struktur abgeschaltet ist) + Forschung.
func level() -> float:
	var days := float(maxi(TimeManager.day - 1, 0)) * config.level_per_day * (config.structure_off_factor if structure_off else 1.0)
	return days + config.level_per_analysis * Research.done.size() + config.level_per_link * Research.links_done.size()


func stage() -> int:
	var l := level()
	var s := 0
	for t: float in config.stage_thresholds:
		if l >= t:
			s += 1
	return s


func water_contaminated() -> bool:
	return stage() >= config.water_stage


func _check_stage() -> void:
	var s := stage()
	if s != last_stage:
		var up := s > last_stage
		last_stage = s
		if up and STAGE_MESSAGES.has(s):
			EventBus.notify(STAGE_MESSAGES[s], 7.0)
		stage_changed.emit(s)
		changed.emit()


func _on_day_changed(_day: int) -> void:
	_check_stage()
	_spread_organism()


## Die Wucherung wächst unberechenbar (ab Stufe 2, solange die Quelle lebt):
##  - mal gar nicht, mal ein, mal zwei Stücke pro Tag
##  - verzweigt sich: wächst von irgendeiner Spitze aus weiter, nicht stur geradeaus
##  - hat wechselnde Ziele: Hütte, Schuppen, Regentonne, Bach, Maisfeld
##  - ab Stufe 3 springt sie manchmal (Sporen): eine neue Stelle taucht weit entfernt auf


func _spread_organism() -> void:
	if not source_alive or stage() < config.spread_from_stage or spread_day == TimeManager.day:
		return
	spread_day = TimeManager.day
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var per_day := config.spread_per_day
	var count: int = (per_day[rng.randi() % per_day.size()] if not per_day.is_empty() else 1) \
			+ (1 if stage() >= 3 and rng.randf() < config.extra_spread_chance else 0)
	var grown := 0
	for i in count:
		for attempt in 5:
			var origin := CAVE
			if not patches.is_empty() and rng.randf() < config.branch_chance:
				var tip: Dictionary = patches[rng.randi() % patches.size()]
				origin = Vector3(float(tip["x"]), 0, float(tip["z"]))
			var goal: Vector3 = config.spread_goals[rng.randi() % config.spread_goals.size()]
			var dir := goal - origin
			dir.y = 0.0
			if dir.length() < 3.0:
				continue
			dir = dir.normalized().rotated(Vector3.UP, rng.randf_range(-config.direction_jitter, config.direction_jitter))
			var p := origin + dir * rng.randf_range(config.step_length.x, config.step_length.y)
			if _patch_ok(p):
				_add_patch(p)
				grown += 1
				break
	# Sporensprung: plötzlich wächst etwas ganz woanders
	if stage() >= config.spore_from_stage and rng.randf() < config.spore_chance:
		for attempt in 5:
			var a := rng.randf() * TAU
			var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(config.spore_distance.x, config.spore_distance.y)
			if _patch_ok(p):
				_add_patch(p)
				grown += 1
				break
	if grown > 0:
		EventBus.notify("Über Nacht hat sich etwas Graues weiter ausgebreitet …", 4.0)
	changed.emit()


func _patch_ok(p: Vector3) -> bool:
	if absf(p.x) < 7.5 and absf(p.z) < 6.0:
		return false  # nicht in der Hütte
	if Shed.is_inside(p) or Vector2(p.x, p.z).length() > 100.0 or _blocked_by_barrier(p):
		return false
	for q: Dictionary in patches:
		if Vector2(float(q["x"]) - p.x, float(q["z"]) - p.z).length() < config.patch_spacing:
			return false
	return true


## Neue Wucherung in der Nähe eines Punktes (z. B. Ausbruch im Labor). true = hat geklappt.
func spawn_patch_near(center: Vector3) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in 16:
		var p := center + Vector3(rng.randf_range(-3.0, 3.0), 0, rng.randf_range(-2.5, 2.5)) * (1.0 + i * 0.15)
		if _patch_ok(p):
			_add_patch(p)
			changed.emit()
			return true
	return false


func _add_patch(p: Vector3) -> void:
	patches.append({"id": next_patch_id, "x": p.x, "z": p.z})
	next_patch_id += 1


func _blocked_by_barrier(p: Vector3) -> bool:
	for b in get_tree().get_nodes_in_group("growth_barrier"):
		if (b as Node3D).global_position.distance_to(Vector3(p.x, (b as Node3D).global_position.y, p.z)) < config.barrier_range:
			return true
	return false


func remove_patch(id: int) -> void:
	for i in patches.size():
		if int(patches[i]["id"]) == id:
			patches.remove_at(i)
			changed.emit()
			return


func kill_source() -> void:
	if not source_alive:
		return
	source_alive = false
	EventBus.notify("Der Knoten fällt in sich zusammen. Die Wucherungen werden nicht weiter wachsen.", 5.0)
	changed.emit()


func set_pylon_off(index: int) -> void:
	if not pylons_off.has(index):
		pylons_off.append(index)
		changed.emit()


func reset_pylons() -> void:
	pylons_off.clear()
	changed.emit()


func shut_down_structure() -> void:
	if structure_off:
		return
	structure_off = true
	EventBus.notify("Die Struktur verstummt. Das Summen im Boden wird schwächer – das Tal verändert sich langsamer.", 6.0)
	_check_stage()
	changed.emit()


## Zufall für seltene Himmel (RareSky) – je Spiel anders, wird gespeichert
var sky_seed: int = randi() % 1000000


func get_state() -> Dictionary:
	return {"structure_off": structure_off, "pylons_off": pylons_off.duplicate(), "source_alive": source_alive,
		"patches": patches.duplicate(true), "next_patch_id": next_patch_id, "drone_part": drone_part_dropped,
		"last_stage": last_stage, "spread_day": spread_day, "weather": weather, "weather_until": weather_until, "wetness": wetness,
		"snow": snow, "frost": frost, "ice": ice, "sky_seed": sky_seed, "first_snow": first_snow_done,
		"weather_plan": weather_plan.duplicate(true)}


func set_state(s: Dictionary) -> void:
	structure_off = bool(s.get("structure_off", false))
	pylons_off = (s.get("pylons_off", []) as Array).duplicate()
	source_alive = bool(s.get("source_alive", true))
	patches = (s.get("patches", []) as Array).duplicate(true)
	next_patch_id = int(s.get("next_patch_id", 0))
	drone_part_dropped = bool(s.get("drone_part", false))
	last_stage = int(s.get("last_stage", 0))
	spread_day = int(s.get("spread_day", 0))
	weather = String(s.get("weather", "clear"))
	weather_until = float(s.get("weather_until", TimeManager.get_total_hours() + 4.0))
	wetness = float(s.get("wetness", 0.0))
	snow = float(s.get("snow", 0.0))
	frost = float(s.get("frost", 0.0))
	ice = float(s.get("ice", clampf(snow * 1.1, 0.0, 1.0)))   # alte Spielstände: nach der Schneedecke
	sky_seed = int(s.get("sky_seed", sky_seed))
	first_snow_done = bool(s.get("first_snow", false))
	weather_plan = (s.get("weather_plan", []) as Array).duplicate(true)
	_wet_last = TimeManager.get_total_hours()
	changed.emit()
