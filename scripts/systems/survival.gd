extends Node
## Survival-Grundwerte (GDD 6.1): Hunger, Durst, Ausdauer.
## Bewusst sanft: Hunger und Durst werden erst bei längerem Vernachlässigen
## zum Problem (eine Konserve reicht gut einen Spieltag).

signal changed

## Abnahme pro Spielstunde: data/survival/survival.tres (hunger_per_hour, thirst_per_hour)
const STAMINA_MAX := 100.0

var hunger: float = 80.0   ## 100 = satt
var warmth: float = 90.0   ## 100 = warm, 0 = erfroren (Kälte, siehe data/survival/survival.tres)
var wet_until: float = -1.0  ## nass bis (Gesamtstunden)
var cfg: SurvivalConfig
var _warned_cold: bool = false
var _shiver: float = 0.0
var _sleep_from: float = -1.0
var _sleep_rate: float = 0.0
var thirst: float = 75.0   ## 100 = kein Durst
var stamina: float = STAMINA_MAX

var _warned_hunger: bool = false
var _warned_thirst: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	cfg = SurvivalConfig.get_default()
	EventBus.sleep_requested.connect(_on_sleep)
	EventBus.sleep_finished.connect(_on_woke)


func _process(delta: float) -> void:
	if not TimeManager.running:
		return
	var hours := delta * TimeManager.get_hours_per_second() * (TimeManager.config.debug_fast_forward_multiplier if TimeManager.fast_forward else 1.0)
	hunger = maxf(hunger - cfg.hunger_per_hour * hours, 0.0)
	thirst = maxf(thirst - cfg.thirst_per_hour * hours, 0.0)
	if hunger < 20.0 and not _warned_hunger:
		_warned_hunger = true
		EventBus.notify("Du hast Hunger. Im Vorratsraum gibt es Konserven.", 4.0)
	if thirst < 20.0 and not _warned_thirst:
		_warned_thirst = true
		EventBus.notify("Du hast Durst. Trink an der Regentonne, an der Spüle oder am Bach.", 4.0)
	_update_warmth(hours, delta)
	if hunger > 30.0:
		_warned_hunger = false
	if thirst > 30.0:
		_warned_thirst = false
	changed.emit()


## Wärme pro Stunde an der aktuellen Stelle (positiv = wird wärmer).
func warmth_rate(p: Node3D) -> float:
	var pos := p.global_position
	var night := TimeManager.is_night()
	var heat := 0.0
	var cabin_heated := false
	for n in get_tree().get_nodes_in_group("heat_source"):
		if n.has_method("heats_cabin") and n.call("heats_cabin"):
			cabin_heated = true
		if n.has_method("heat_at"):
			heat = maxf(heat, float(n.call("heat_at", pos)))
	if Cabin.is_inside(pos):
		# direkt am Kamin/Ofen lädt sich die Wärme schnell auf (Christian 14.11.)
		if heat > 0.05:
			return maxf(cfg.cabin_heated_gain, heat * cfg.fire_gain)
		if cabin_heated:
			return cfg.cabin_heated_gain
		# ohne Feuer: bis indoor_cap wie in jedem anderen Haus, darüber nur noch langsam
		return maxf(_indoor_rate(), cfg.cabin_unheated_gain_night if night else cfg.cabin_unheated_gain_day)
	# Christian 25.12.: Am Ziel (Kontrollpunkt, Tunnel, Hütten …) geht kein Wind und es regnet nicht hin – dort wird man wieder warm.
	var tent := p.get("in_tent") as Node
	var sleeps_in_tent := tent != null and is_instance_valid(tent)
	var cover: Protection = Protection.OPEN if sleeps_in_tent else cover_at(p)
	if cover == Protection.INDOORS:
		return heat * cfg.fire_gain + _indoor_rate()
	var loss := cfg.outdoor_loss_night if night else cfg.outdoor_loss_day
	loss += maxf(pos.y, 0.0) / 100.0 * cfg.altitude_loss_per_100m * (1.0 if night else 0.4)
	if TimeManager.get_total_hours() < wet_until:
		loss *= cfg.wet_factor
	# Spätherbst: Schneetreiben, kalter Regen, Schnee am Boden, Reif
	# Im Zelt hält die Plane Schneetreiben und Reif zum Teil ab (Christian 26.11.: Zeltnächte im Schnee milder)
	var in_tent := sleeps_in_tent
	var cold_share := cfg.tent_weather_share if in_tent else (0.0 if cover == Protection.ROOF else 1.0)
	if cover == Protection.ROOF:
		loss *= cfg.roof_only_factor
	match WorldState.weather:
		"snow": loss *= lerpf(1.0, cfg.snowing_factor, cold_share)
		"rain", "storm": loss *= lerpf(1.0, cfg.rain_cold_factor, cold_share)
	loss *= lerpf(1.0, cfg.snow_cover_factor, WorldState.snow * cold_share)
	loss *= lerpf(1.0, cfg.frost_factor, WorldState.frost * cold_share)
	# Christian 24.12.: „Nacht, allein, Schnee – schneller kalt werden. Es soll bestrafen, wenn man unvorbereitet rausgeht.“
	# Zelt, Karren und Feuer schützen (oben/unten), dazu Wärmekristall, brennende Fackel in der Hand und ein Schaffell im Rucksack.
	if night and not in_tent and cover != Protection.ROOF:
		var snowy := maxf(clampf(WorldState.snow / 0.4, 0.0, 1.0), 1.0 if WorldState.weather == "snow" else 0.0)
		loss *= lerpf(1.0, cfg.night_snow_factor, snowy)
	if not in_tent and Inventory.equipped() == "torch" and p is Player and (p as Player).hands.torch_burning():
		loss *= cfg.torch_factor
	if Inventory.count("sheepskin") > 0:
		loss *= cfg.sheepskin_factor
	if Inventory.count("heat_stone") > 0:
		loss *= float(Research.gadget("heat_stone", "loss_factor", 0.55))
	if in_tent:
		loss *= cfg.tent_factor
		if Inventory.count("sleeping_bag") > 0:
			loss *= cfg.sleeping_bag_factor
	return heat * cfg.fire_gain - loss


## Wie geschützt steht man hier? OPEN = im Freien, ROOF = nur ein Dach, INDOORS = Dach und Wände ringsum (Haus, Höhle, Tunnel).
enum Protection { OPEN, ROOF, INDOORS }
var _cover: Protection = Protection.OPEN
var _cover_pos := Vector3.INF
var _cover_at: float = -10.0


## Zweimal pro Sekunde (oder nach einem Schritt) neu nachsehen, dazwischen gilt der letzte Wert.
func cover_at(p: Node3D) -> Protection:
	var pos := p.global_position
	var now := Time.get_ticks_msec() / 1000.0
	if now - _cover_at < 0.5 and pos.distance_squared_to(_cover_pos) < 1.0:
		return _cover
	_cover_at = now
	_cover_pos = pos
	_cover = scan_cover(p, pos)
	return _cover


## Dach: Strahl nach oben; Wände: 8 Strahlen ringsum in Brusthöhe.
func scan_cover(p: Node3D, pos: Vector3) -> Protection:
	if Shelter.covers(pos) or Shed.is_inside(pos) or RootChamber.is_inside(pos) or not WorldMap.cut_at(Vector2(pos.x, pos.z)).is_empty():
		return Protection.INDOORS
	if not p.is_inside_tree():
		return Protection.OPEN
	var space := p.get_world_3d().direct_space_state
	var skip: Array[RID] = []
	if p is CollisionObject3D:
		skip.append((p as CollisionObject3D).get_rid())
	var from := pos + Vector3(0, 1.3, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, cfg.indoor_roof_range, 0), 0xFFFFFFFF, skip)
	if space.intersect_ray(q).is_empty():
		return Protection.OPEN
	var walls := 0
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		q.to = from + Vector3(cos(a), 0, sin(a)) * cfg.indoor_wall_range
		if not space.intersect_ray(q).is_empty():
			walls += 1
	return Protection.INDOORS if walls >= cfg.indoor_walls else Protection.ROOF


## Drinnen ohne Feuer: man wird wieder warm, aber nur bis indoor_cap; darüber hält sich die Wärme.
func _indoor_rate() -> float:
	if warmth >= cfg.indoor_cap:
		return 0.0
	return cfg.indoor_gain * (cfg.indoor_wet_share if TimeManager.get_total_hours() < wet_until else 1.0)


## Schauer beim Frieren (0..1): schwillt an und ab, dauert SHIVER_LONG Sekunden – Hände und Blick zittern mit (Player.shiver_wave)
var shiver: float = 0.0
var _shiver_age: float = 99.0
const SHIVER_LONG := 1.3


func _update_warmth(hours: float, delta: float) -> void:
	_shiver_age += delta
	shiver = pow(sin(PI * _shiver_age / SHIVER_LONG), 2.0) * lerpf(1.0, 0.45, clampf(warmth / cfg.cold_warn, 0.0, 1.0)) if _shiver_age < SHIVER_LONG and warmth < cfg.cold_warn else 0.0
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or hours <= 0.0:
		return
	warmth = clampf(warmth + warmth_rate(p) * hours, 0.0, 100.0)
	if warmth < cfg.cold_warn:
		if not _warned_cold:
			_warned_cold = true
			EventBus.notify("Mir ist kalt. Ich brauche ein Feuer – oder ein Dach über dem Kopf.", 4.0)
		# Zittern
		_shiver -= delta
		if _shiver <= 0.0:
			_shiver = lerpf(2.6, 6.0, warmth / cfg.cold_warn)
			_shiver_age = 0.0
	elif warmth > cfg.cold_warn + 10.0:
		_warned_cold = false


func set_wet() -> void:
	wet_until = TimeManager.get_total_hours() + cfg.wet_hours


## Schlaf: Wärme über die geschlafenen Stunden (Hütte ohne Verlust, Zelt je nach Schlafsack und Feuer).
func _on_sleep(_wake: float) -> void:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	_sleep_from = TimeManager.get_total_hours()
	_sleep_rate = 0.0
	if p and not Cabin.is_inside(p.global_position):
		_sleep_rate = minf(warmth_rate(p), 0.0)
		# ein Lagerfeuer brennt nur ein paar Stunden – danach zählt nur noch die Kälte
		var fire := 0.0
		for n in get_tree().get_nodes_in_group("heat_source"):
			if n.has_method("heat_at") and n.has_method("hours_left"):
				if float(n.call("heat_at", p.global_position)) > 0.1:
					fire = maxf(fire, float(n.call("hours_left")))
		_sleep_fire_hours = fire
	_sleep_tent = p != null and is_instance_valid(p.get("in_tent") as Node) if p else false


var _sleep_fire_hours: float = 0.0
var _sleep_tent: bool = false


func _on_woke() -> void:
	if _sleep_from < 0.0:
		return
	var hours := maxf(TimeManager.get_total_hours() - _sleep_from, 0.0)
	_sleep_from = -1.0
	# Schlaf heilt (Christian 14.11.): pro geschlafener Stunde, nicht mit leerem Magen/Durst
	var pl := get_tree().get_first_node_in_group("player")
	if pl and hunger > 0.0 and thirst > 0.0:
		pl.set("health", minf(float(pl.get("health")) + hours * cfg.sleep_heal_per_hour, Player.MAX_HEALTH))
	if _sleep_rate >= 0.0:
		warmth = maxf(warmth, 70.0)
		return
	var cold_hours := maxf(hours - _sleep_fire_hours, 0.0)
	warmth = clampf(warmth + _sleep_rate * cold_hours, 0.0, 100.0)
	if warmth < cfg.freeze_below:
		var p := get_tree().get_first_node_in_group("player")
		if p:
			var h := float(p.get("health"))
			var outside_tent := _sleep_tent
			p.set("health", maxf(h - (cfg.tent_freeze_damage if outside_tent else cfg.sleep_freeze_damage), minf(h, cfg.sleep_min_health)))
		# Gnadenfrist: durchgefroren, aber nicht gleich weiter erfrieren – Zeit für Feuer, Bewegung, Heimweg
		# (Christian: Zeltnacht verletzt, tötet aber nicht)
		warmth = maxf(warmth, cfg.freeze_below + cfg.wake_grace)
		EventBus.notify("Durchgefroren aufgewacht. Ich spüre meine Finger kaum. (Schlafsack? Feuer?)", 5.0)
	elif warmth < cfg.cold_warn:
		EventBus.notify("Kalt geschlafen. Ein Schlafsack wäre gut.", 3.5)


## Schaden pro Sekunde, wenn man verhungert/verdurstet (sehr langsam) oder erfriert.
func starvation_damage() -> float:
	var d := 0.0
	if warmth < cfg.freeze_below:
		d += cfg.freeze_damage * (2.0 if warmth <= 0.0 else 1.0)
	if hunger <= 0.0:
		d += 0.4
	if thirst <= 0.0:
		d += 0.6
	return d


## Maximale Ausdauer sinkt bei Hunger/Durst.
func stamina_cap() -> float:
	var cap := STAMINA_MAX
	if hunger < 20.0:
		cap -= 30.0
	if thirst < 20.0:
		cap -= 30.0
	if warmth < cfg.cold_warn:
		cap -= cfg.cold_stamina_cut
	return cap


## Rennen kostet Ausdauer; gibt zurück, ob noch gerannt werden kann.
func use_stamina(amount: float) -> bool:
	if stamina <= 0.0:
		return false
	stamina = maxf(stamina - amount * (cfg.stamina_drain_factor if cfg else 1.0), 0.0)
	return true


func regen_stamina(amount: float) -> void:
	stamina = minf(stamina + amount, stamina_cap())


func apply(effect: Dictionary) -> void:
	if effect.has("hunger"):
		hunger = minf(hunger + float(effect["hunger"]), 100.0)
		EventBus.notify("Gegessen.", 1.5)
		PlayerSounds.play_phrase(self, "eat", -6.0, 2.6)
	if effect.has("thirst"):
		thirst = minf(thirst + float(effect["thirst"]), 100.0)
		EventBus.notify("Getrunken.", 1.5)
		PlayerSounds.play_phrase(self, "drink", -4.0, 2.4, true)
	changed.emit()


## Still abziehen (z. B. Übelkeit), ohne Ess-/Trinkgeräusch.
func drain(h: float, t: float) -> void:
	hunger = maxf(hunger - h, 0.0)
	thirst = maxf(thirst - t, 0.0)
	changed.emit()


## Gesundheit und verletztes Bein gehören zum Spielstand (Christian 23.11.: man soll etwas verlieren können)
var health: float = 100.0
var leg_until: float = -1.0


## Nach einem Tod wacht man im Bett auf – nie so, dass man sofort wieder stirbt (durchgefroren, verhungert, halbtot).
func make_survivable() -> void:
	health = maxf(health, cfg.restore_min_health)
	warmth = maxf(warmth, cfg.restore_min_warmth)
	hunger = maxf(hunger, cfg.restore_min_food)
	thirst = maxf(thirst, cfg.restore_min_food)


## Verletztes Bein ist seit 25.11. abgeschaltet (Christian: zu wenige Verbandskästen) – die Aufrufe bleiben, tun aber nichts.
func leg_hurt() -> bool:
	return false


func hurt_leg() -> void:
	pass


func heal_leg() -> void:
	if leg_hurt():
		EventBus.notify("Das Bein ist verbunden. Es trägt wieder.", 3.0)
	leg_until = -1.0


func get_state() -> Dictionary:
	var pl := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	if pl:
		health = maxf(float(pl.get("health")), 0.0)
	return {"hunger": hunger, "thirst": thirst, "warmth": warmth, "health": health, "leg_until": leg_until}


func set_state(s: Dictionary) -> void:
	hunger = float(s.get("hunger", 80.0))
	thirst = float(s.get("thirst", 75.0))
	warmth = float(s.get("warmth", 90.0))
	health = float(s.get("health", 100.0))
	leg_until = -1.0   # Bein-Verletzung gibt es nicht mehr (alte Spielstände)
	stamina = STAMINA_MAX
	# Reste des abgebrochenen Tages: nasse Kleidung, laufender Schlaf, Warnungen
	wet_until = -1.0
	_sleep_from = -1.0
	_warned_hunger = false
	_warned_thirst = false
	_warned_cold = false
	changed.emit()
