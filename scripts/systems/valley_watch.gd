class_name ValleyWatch
extends Node
## Wer im Tal etwas mitbekommt (Christian 23.12.2026, „Orte, die etwas bringen“):
##   Die Bienen – das letzte Volk aus der Imkerei Brandl steht am Haus und summt. Manchmal verstummt es. Oft ist dann etwas unterwegs,
##     aber nicht immer; und manchmal kommt etwas, und sie summen weiter.
##   Ilse – seit der Funkmast läuft, meldet sie sich an manchen Abenden: Da zieht etwas Richtung Hütte. Auch sie irrt sich.
##   Der Ausguck – durch Wendts Spektiv auf dem Hochsitz sieht man abends ins Tal. Stimmt meistens.
## Alle drei schauen auf denselben Nachtplan (ThreatDirector.events), aber jeder mit eigenen Fehlern: nichts davon ist verlässlich, nichts
## ist lernbar. Es gibt nie eine Erklärung. Werte: data/world/place_works.json „volk_daheim“, „funkmast“, „hochsitz“.

const HOSTILE := ["creature", "sighting", "drone", "manipulator", "seeker", "mauler", "scurrier", "changeling", "siege"]
const NEAR_GROUPS := ["creature", "manipulator", "drone", "seeker", "mauler", "scurrier", "changeling"]

static var current: ValleyWatch

var auto: bool = true             ## in Tests aus: `step()` von Hand
var calls_night: int = -1
var calls: int = 0                ## Ilses Meldungen in dieser Nacht
var called: Array = []            ## schon gemeldete Zeitpunkte (gerundet)
var odd_said: Array = []          ## seltsame Sätze, die schon gefallen sind
var last_call: float = -99.0
var _t: float = 0.0
var _near: bool = false
var _near_t: float = 0.0


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	name = "ValleyWatch"
	add_to_group("persistent")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night-test") or a.begins_with("--walk-test") or a.begins_with("--screenshot-tour"):
			auto = false
	GameState.restore(self)


func persist_key() -> String:
	return "valley_watch"


func get_state() -> Dictionary:
	return {"night": calls_night, "calls": calls, "called": called.duplicate(), "odd": odd_said.duplicate(), "last": last_call}


func set_state(s: Dictionary) -> void:
	calls_night = int(s.get("night", -1))
	calls = int(s.get("calls", 0))
	called = (s.get("called", []) as Array).duplicate()
	odd_said = (s.get("odd", []) as Array).duplicate()
	last_call = float(s.get("last", -99.0))


## Fester Zufall 0..1 zu einem Schlüssel (je Spiel anders, überlebt Laden)
static func roll(key: String) -> float:
	# hash() allein mischt ähnliche Schlüssel zu schwach – erst durch den Zufallsgenerator
	var r := rand_from_seed(rand_from_seed(hash("%s_%d" % [key, WorldState.sky_seed]))[1])[0]
	return float(r & 0xFFFFFF) / 16777216.0


## Zeitpunkte (Gesamtstunden) der ernsten Ereignisse im Nachtplan
static func hostile_times() -> Array[float]:
	var out: Array[float] = []
	for e in ThreatDirector.events:
		if String(e["type"]) in HOSTILE:
			out.append(float(e["at"]))
	return out


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or not auto:
		return
	_t = 1.0
	step()


func step() -> void:
	if not GameState.in_game() or GameState.dead or EventBus.sleeping or SiegeNight.current != null:
		return
	_ilse(TimeManager.get_total_hours())


# --- Bienen ----------------------------------------------------------------------------------------------------

## Schweigen die Bienen gerade?
func bees_quiet(now: float) -> bool:
	return _quiet_for_events(now) or _quiet_for_nothing(now) or _quiet_for_near(now)


func _quiet_for_events(now: float) -> bool:
	var c := PlaceWork.data("volk_daheim")
	for at in hostile_times():
		var k := "bee%.2f" % at
		if roll(k) > float(c.get("true_chance", 0.72)):
			continue   # diesmal merken sie nichts
		var lead := lerpf(float(c.get("lead_min", 0.3)), float(c.get("lead_max", 1.2)), roll(k + "l"))
		if now > at - lead and now < at + float(c.get("after", 0.35)):
			return true
	return false


## Schweigen ohne jeden Grund: an manchen Abenden, seltener am Tag
func _quiet_for_nothing(now: float) -> bool:
	var c := PlaceWork.data("volk_daheim")
	var today := int(now / 24.0)
	for d: int in [today - 1, today]:
		for w: Array in [["n1", 17.0, 12.0, float(c.get("false_night", 0.5))], ["n2", 18.0, 11.0, float(c.get("false_night", 0.5)) * 0.6], ["d", 8.0, 8.0, float(c.get("false_day", 0.3))]]:
			var k := "beef%d%s" % [d, w[0]]
			if roll(k) > float(w[3]):
				continue
			var from := float(d) * 24.0 + float(w[1]) + roll(k + "s") * float(w[2])
			if now > from and now < from + lerpf(0.35, 1.3, roll(k + "e")):
				return true
	return false


func _quiet_for_near(now: float) -> bool:
	var ms := Time.get_ticks_msec() / 1000.0
	if ms > _near_t or _near_t > ms + 5.0:
		_near_t = ms + 2.0
		_near = false
		for g: String in NEAR_GROUPS:
			for n in get_tree().get_nodes_in_group(g):
				if n is Node3D and (n as Node3D).is_inside_tree() and Vector2((n as Node3D).global_position.x, (n as Node3D).global_position.z).length() < 55.0:
					_near = true
	return _near and roll("beenear%d" % int(now / 3.0)) < 0.7


# --- Ilse ------------------------------------------------------------------------------------------------------

func _ilse(now: float) -> void:
	if not Tasks.flags.has("mast_repaired"):
		return
	var text := ilse_call(now)
	if text == "":
		return
	SoundBank.play_ui(self, "static", -20.0)
	EventBus.notify("Ilse über Funk: »%s«" % text, clampf(text.length() / 14.0, 4.0, 8.0))
	Voice.say(voice_id(text), "radio")


## Dateiname der Aufnahme zu einer Meldung: ilse_warn_1 … / ilse_warn_odd_1 … (Reihenfolge wie in place_works.json)
static func voice_id(text: String) -> String:
	var c := PlaceWork.data("funkmast")
	for k: String in ["warn", "odd"]:
		var i := (c.get(k, []) as Array).find(text)
		if i >= 0:
			return "ilse_warn_%s%d" % ["" if k == "warn" else "odd_", i + 1]
	return ""


## Meldet sich Ilse gerade? Liefert den Satz oder "". Höchstens max_calls je Nacht, nie dicht hintereinander, nur wenn man daheim ist.
func ilse_call(now: float) -> String:
	var c := PlaceWork.data("funkmast")
	var h := fmod(now, 24.0)
	if h > 5.5 and h < 16.5 or ThreatDirector.far_from_home():
		return ""
	var night := int((now + 8.0) / 24.0)
	if night != calls_night:
		calls_night = night
		calls = 0
		called.clear()
	if calls >= int(c.get("max_calls", 2)) or now - last_call < float(c.get("pause", 2.5)):
		return ""
	var times: Array[float] = []
	for at in hostile_times():
		if roll("ilse%.2f" % at) < float(c.get("true_chance", 0.62)):
			times.append(at)
	# Fehlalarm: an manchen Abenden sieht sie etwas, wo nichts ist
	if roll("ilsef%d" % night) < float(c.get("false_chance", 0.4)):
		times.append(float(night) * 24.0 - 8.0 + 2.0 + roll("ilseft%d" % night) * 9.0)
	for at in times:
		var key := "%.2f" % at
		if called.has(key):
			continue
		var lead := lerpf(0.25, 0.75, roll("ilsel" + key))
		if now >= at - lead and now < at:
			called.append(key)
			calls += 1
			last_call = now
			return _ilse_line(key)
	return ""


func _ilse_line(key: String) -> String:
	var c := PlaceWork.data("funkmast")
	var odd: Array = (c.get("odd", []) as Array).filter(func(s: Variant) -> bool: return not odd_said.has(s))
	if WorldState.stage() >= int(c.get("odd_from_stage", 2)) and not odd.is_empty() and roll("ilseo" + key) < float(c.get("odd_chance", 0.12)):
		var o: String = odd[int(roll("ilseoo" + key) * odd.size()) % odd.size()]
		odd_said.append(o)
		return o
	var lines: Array = c.get("warn", ["…"])
	return lines[int(roll("ilsew" + key) * lines.size()) % lines.size()]


# --- Ausguck ---------------------------------------------------------------------------------------------------

## Was sieht man gerade durchs Spektiv? Abends geht es um die kommende Nacht – meistens richtig.
func lookout(now: float) -> String:
	var c := PlaceWork.data("hochsitz")
	var h := fmod(now, 24.0)
	var day := int(now / 24.0)
	if h > 6.5 and h < 15.5:
		return _pick(c.get("day", []), "look_d%d_%d" % [day, int(h)])
	if WorldState.weather in ["fog", "storm", "snow"] and roll("look_w%d" % int(now / 2.0)) < 0.7:
		return _pick(c.get("blind", []), "look_b%d" % int(now / 2.0))
	var busy := false
	for at in hostile_times():
		busy = busy or (at > now - 0.2 and at < now + 12.0)
	var night := int((now + 8.0) / 24.0)
	if roll("look_ok%d" % night) > float(c.get("true_chance", 0.75)):
		busy = not busy
	return _pick(c.get("busy" if busy else "quiet", []), "look_%s%d_%d" % ["b" if busy else "q", night, int(now)])


static func _pick(lines: Array, key: String) -> String:
	return "" if lines.is_empty() else String(lines[int(roll(key) * lines.size()) % lines.size()])
