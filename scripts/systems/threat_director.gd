extends Node
## Threat Director (GDD 8.4): plant jede Nacht, was passiert – und wann.
## Er entscheidet nur ÜBER Ereignisse; wie sich die Kreatur verhält,
## entscheidet ihre eigene KI (GDD 17.3).
##
## Drei getrennte Größen (GDD 8.1):
##  - threat_level: steigt langfristig mit den Tagen
##  - night_intensity: Würfelwurf pro Nacht (0 ruhig … 3 Angriff)
##  - Weltveränderung: kommt später mit dem World State Manager

signal night_planned(intensity: int)

const CONFIG_PATH := "res://data/threat/default_threat.tres"
const INTENSITY_NAMES := ["ruhig", "unheimlich", "Erkundung", "Angriff"]

var config: ThreatConfig
var threat_level: float = 1.0
var night_intensity: int = 0
## Geplante Ereignisse: {"at": Gesamtstunde, "type": String, "done": bool}
var events: Array[Dictionary] = []
var creature: Node = null
## Lernverhalten (GDD 9.5): wie oft wurde ein Zugang schon blockiert vorgefunden?
var blocked_memory: Dictionary = {}

## Spannungsbogen (Christians Entscheidung): Die Kreatur zeigt sich selten. Etwa jede dritte Nacht
## ein echter Auftritt, danach 1–2 ruhige Nächte, dazwischen nur Andeutungen und Spuren.
## Die ersten Nächte nur Sichtungen; ab Nacht 4 auch Erkundungen am Haus, ab Nacht 6 echte Angriffe.
## night_kind: quiet | hints | sighting | visit | hunt
var night_kind: String = "hints"
var nights_since_appearance: int = 0
var quiet_left: int = 0
var _appeared_tonight: bool = false
var _arc_day: int = -1
## War in der laufenden Nacht etwas Fremdes los? (für die Veränderungen am Morgen)
var _activity_tonight: bool = false
var _kinds_tonight: Array = []   ## welche Wesen heute Nacht da waren (für AlienDrops)
const ACTIVITY_EVENTS := ["creature", "sighting", "drone", "manipulator", "phantom", "signal", "music_box", "knock_door",
		"rattle", "handprint", "roof", "scratch", "breath_wall", "photo", "attic"]
var _forest_day_done: int = -1
var _forest_check: float = 30.0

var _planned_for_day: int = -1
var _rng := RandomNumberGenerator.new()
## Belagerungsnächte (SiegeNight): wann die letzte war, wie viele es schon gab, welche Nacht schon überstanden ist
var last_siege_day: int = -100
var siege_count: int = 0
var siege_wait: int = 4                ## Nächte bis zur nächsten (nach jeder neu gewürfelt, siege_gap)
var siege_late: int = -1               ## erste Belagerung: 0 = pünktlich, 1 = eine Nacht später, -1 = noch nicht gewürfelt
var debut: Dictionary = {}             ## Art Wesen → Nacht/Tag, an dem man sie zum ersten Mal traf
var siege_last: Dictionary = {}       ## Aufgabe → in welcher Belagerung zuletzt dran
var siege_chosen: Array = []          ## Aufgaben der Belagerung siege_chosen_for
var siege_chosen_for: int = -1
var siege_done_day: int = -1
## Wechselbalg: in wie vielen Nächten er schon da war (bestimmt die Stufe), Tag, an dem man ihn tagsüber geschlagen hat
var changeling_count: int = 0
## Druck 0..1 (Christian 23.11.: unberechenbar): steigt mit jeder ruhigen Nacht, fällt nach einem Auftritt
var menace: float = 0.0
## Verstecke lernen: wie oft (Nächte) man sich in welchem Versteck verkrochen hat (Knotenname → Anzahl)
var hide_uses: Dictionary = {}
## Verstecke, Stille, Tagesvorfälle (scripts/systems/dread.gd)
var dread: Dread
## Schellenbalg (wann er kommt)
var percht: PerchtDirector
var collector: CollectorDirector   ## der Sammler auf langen Märschen (Christian 24.12.)
var glass: GlassDirector           ## der Gläserne: jagt draußen, sobald man ihn freigelassen hat (Christian 25.12.)
var walks: WalkAdventure          ## unterwegs im Wald (Christian 26.12.)
var shine: ShineDirector           ## der Schein: Lichtsäule im Wald, wanderndes Licht im Haus (Christian 25.12.)
var changeling_offended_day: int = -100
var _changeling_tonight := false
var _changeling_day_rolled: int = -1
var _changeling_day_wanted := false
var _changeling_day_check: float = 20.0
var _day_changeling: Node = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	config = load(CONFIG_PATH) as ThreatConfig
	if config == null:
		config = ThreatConfig.new()
	_rng.randomize()
	TimeManager.phase_changed.connect(_on_phase_changed)
	EventBus.sleep_finished.connect(_on_woke_up)
	dread = Dread.new()
	dread.name = "Dread"
	dread.td = self
	add_child(dread)
	percht = PerchtDirector.new()
	percht.name = "PerchtDirector"
	percht.td = self
	add_child(percht)
	collector = CollectorDirector.new()
	collector.name = "CollectorDirector"
	collector.td = self
	add_child(collector)
	glass = GlassDirector.new()
	glass.name = "GlassDirector"
	glass.td = self
	add_child(glass)
	shine = ShineDirector.new()
	shine.name = "ShineDirector"
	shine.td = self
	add_child(shine)
	walks = WalkAdventure.new()
	walks.name = "WalkAdventure"
	walks.td = self
	add_child(walks)
	EventBus.siege_finished.connect(func(_ok: bool) -> void: siege_done_day = _planned_for_day)
	_plan_if_needed.call_deferred()


## Die Nacht, die gerade läuft (nach Mitternacht zählt noch die Nacht des Vortags).
func current_night() -> int:
	var d := TimeManager.day
	if TimeManager.hour < TimeManager.config.day_start_hour:
		d -= 1
	return d


## Spielstand: Spannungsbogen und Lernspeicher (die geplanten Ereignisse werden neu gewürfelt).
func get_state() -> Dictionary:
	return {"night_kind": night_kind, "nights_since": nights_since_appearance, "quiet_left": quiet_left,
		"arc_day": _arc_day, "last_inside_day": _last_inside_day, "forest_day": _forest_day_done,
		"scared_until": scared_until, "last_intruder": last_intruder, "blocked": blocked_memory.duplicate(), "mauler_until": mauler_until,
		"last_siege": last_siege_day, "siege_wait": siege_wait, "siege_late": siege_late, "debut": debut.duplicate(), "peace": peace_night, "shown": shown.duplicate(), "missed": missed.duplicate(), "siege_count": siege_count, "siege_last": siege_last.duplicate(), "siege_chosen": siege_chosen.duplicate(), "siege_chosen_for": siege_chosen_for, "siege_done": siege_done_day,
		"changeling_count": changeling_count, "changeling_offended": changeling_offended_day,
		"menace": menace, "hide_uses": hide_uses.duplicate(), "percht": percht.get_state() if percht else {},
		"collector": collector.get_state() if collector else {}, "shine": shine.get_state() if shine else {}, "glass": glass.get_state() if glass else {},
		"walks": walks.get_state() if walks else {}}


func set_state(s: Dictionary) -> void:
	night_kind = String(s.get("night_kind", "hints"))
	nights_since_appearance = int(s.get("nights_since", 0))
	quiet_left = int(s.get("quiet_left", 0))
	_arc_day = int(s.get("arc_day", -1))
	_last_inside_day = int(s.get("last_inside_day", -10))
	_forest_day_done = int(s.get("forest_day", -1))
	scared_until = float(s.get("scared_until", -1.0))
	mauler_until = float(s.get("mauler_until", -1.0))
	last_siege_day = int(s.get("last_siege", -100))
	siege_wait = int(s.get("siege_wait", 4))
	siege_late = int(s.get("siege_late", -1))
	debut = (s.get("debut", {}) as Dictionary).duplicate()
	peace_night = int(s.get("peace", -1))
	shown = (s.get("shown", {}) as Dictionary).duplicate()
	missed = (s.get("missed", []) as Array).duplicate()
	siege_count = int(s.get("siege_count", 0))
	siege_last = (s.get("siege_last", {"music": siege_count} if siege_count > 0 else {}) as Dictionary).duplicate()   # alte Stände: Spieluhr war immer dran
	siege_chosen = (s.get("siege_chosen", []) as Array).duplicate()
	siege_chosen_for = int(s.get("siege_chosen_for", -1))
	siege_done_day = int(s.get("siege_done", -1))
	changeling_count = int(s.get("changeling_count", 0))
	changeling_offended_day = int(s.get("changeling_offended", -100))
	last_intruder = int(s.get("last_intruder", -100))
	blocked_memory = (s.get("blocked", {}) as Dictionary).duplicate()
	menace = float(s.get("menace", 0.0))
	hide_uses = (s.get("hide_uses", {}) as Dictionary).duplicate()
	if percht:
		percht.set_state(s.get("percht", {}))
	if collector:
		collector.set_state(s.get("collector", {}))
	if shine:
		shine.set_state(s.get("shine", {}))
	if glass:
		glass.set_state(s.get("glass", {}))
	if walks:
		walks.set_state(s.get("walks", {}))


func reset_for_new_scene() -> void:
	creature = null
	_planned_for_day = -1
	events.clear()
	# Was nur für die abgebrochene Nacht galt, vergessen – sonst gäbe es z. B. nach einem Tod
	# in derselben Nacht keine Zeltnacht-Ereignisse mehr.
	_camp_planned_night = -1
	_tired_night = -1
	_tired_at = -1.0
	_activity_tonight = false
	_appeared_tonight = false
	_kinds_tonight.clear()
	_skip_past = true
	_plan_if_needed.call_deferred()
	(func() -> void: _skip_past = false).call_deferred()


func _on_phase_changed(is_night: bool) -> void:
	var scene := get_tree().current_scene
	if is_night:
		roam_meters = 0.0
		roam_count = 0
		_roam_warned = false
		_roam_last = -99.0
		if scene:
			Traces.clear(scene)
		get_tree().call_group("changeling", "dusk")
		return
	# Morgengrauen: Kreatur verschwindet, Spuren der Nacht bleiben, nächste Nacht wird geplant.
	# Alle Kreaturen und Drohnen ziehen ab (nicht nur die gemerkte) – bei Tag greift keine mehr an.
	get_tree().call_group("creature", "leave")
	get_tree().call_group("drone", "leave")
	get_tree().call_group("mauler", "dawn")
	roam_meters = 0.0
	roam_count = 0
	_roam_warned = false
	_roam_last = -99.0
	get_tree().call_group("seeker", "dawn")
	get_tree().call_group("changeling", "dawn")
	get_tree().call_group("schellenbalg", "dawn")
	# Christian 09.12.: nicht gemütlich abziehen – kurz darauf sind alle weg (Blitz), auch wer gerade beobachtet wird
	get_tree().create_timer(config.dawn_vanish_seconds).timeout.connect(dawn_vanish)
	# Nach einer Nacht mit dem Wechselbalg: ein Stuhl im Schlafzimmer, der zum Bett schaut
	if scene and _changeling_tonight and changeling_count >= 2 and not far_from_home() and _rng.randf() < config.changeling_morning_chance:
		var sp := Changeling.spots("morning")
		if not sp.is_empty():
			Changeling.spawn_spot(scene, sp[_rng.randi() % sp.size()], {"mode": "morning", "vanish_when_unseen": true, "subtle": changeling_count >= config.changeling_subtle_after})
	_changeling_tonight = false
	# Merker für Baupläne: erste unruhige Nacht, erster Besuch der Kreatur am Haus
	if _activity_tonight:
		if not far_from_home():   # nach einer Zeltnacht passt „die Hütte muss sicherer werden“ nicht (Christian 01.01.2027)
			Tasks.flag("unrest_night")
		if _kinds_tonight.has("creature") and night_kind in ["visit", "hunt"] and not far_from_home():
			Tasks.flag("creature_visited")
	# Dinge im Haus stehen anders
	if scene and _activity_tonight and not far_from_home() and _rng.randf() < config.inside_change_chance:
		get_tree().call_group("inside_changes", "morning", _rng.randi_range(config.inside_change_count.x, config.inside_change_count.y))
	if scene and _activity_tonight and _rng.randf() < config.night_change_chance:
		get_tree().call_group("night_changes", "morning", _rng.randi_range(config.night_change_count.x, config.night_change_count.y), config.night_change_days)
		_kinds_tonight.append("change")
	_activity_tonight = false
	if scene and HouseGuard.current:
		HouseGuard.current.morning()
	# Forschung 2.0: was die Wesen heute Nacht hinterlassen haben
	var drops := AlienDrops.get_for(get_tree())
	if drops:
		drops.morning(_kinds_tonight)
	_kinds_tonight.clear()
	if scene and night_kind in ["hints", "visit", "hunt"] and _rng.randf() < (config.traces_after_hints if night_kind == "hints" else config.traces_after_visit):
		Traces.morning(scene, _rng)
	_plan_if_needed()


## Plant die kommende (oder laufende) Nacht, falls noch nicht geschehen.
func _plan_if_needed() -> void:
	var night_day := TimeManager.day
	if TimeManager.hour < TimeManager.config.day_start_hour:
		night_day -= 1  # Wir sind schon in der Nacht nach Mitternacht
	if night_day == _planned_for_day:
		return
	_planned_for_day = night_day
	plan_night(night_day)


## Drei Kerzen im Fenster (CandleVigil): die eine Nacht, in der wirklich nichts kommt
var peace_night: int = -1


## Ruhige Nacht: die ersten Nächte und die nach den Kerzen
func calm_night(night_day: int) -> bool:
	return night_day <= config.calm_first_nights or night_day == peace_night


func peaceful() -> bool:
	return peace_night >= 0 and current_night() == peace_night


func make_peace(night_day: int) -> void:
	peace_night = night_day
	if night_kind == "siege" and siege_done_day != night_day:
		# aufgeschoben: morgen ist sie wieder fällig
		last_siege_day = night_day
		siege_wait = 1
		siege_count = maxi(siege_count - 1, 0)
	night_kind = "quiet"
	events.clear()
	missed.clear()
	if Keepsakes.current:
		Keepsakes.current.plan = {}
	for g in ["creature", "seeker", "mauler", "scurrier", "manipulator", "changeling", "drone", "schellenbalg"]:
		for n in get_tree().get_nodes_in_group(g):
			if n.has_method("_leave_gone"):
				n.call("_leave_gone")
			elif n.has_method("leave"):
				n.call("leave")
			elif n.has_method("dawn"):
				n.call("dawn")


func plan_night(night_day: int) -> void:
	threat_level = config.base_threat + float(night_day - 1) * config.threat_per_day
	# Nach einem Neustart (Tod) dieselbe Nacht nicht neu würfeln – der Bogen läuft weiter wie geplant
	if night_day != _arc_day:
		_arc_day = night_day
		night_kind = _choose_night_kind(night_day)
		# Endspurt (Schacht offen): keine ruhigen Nächte mehr, Belagerungen öfter (Story-Bibel Phase 5)
		var endgame := Story.shaft_open_day >= 0
		if endgame and night_kind in ["quiet", "hints", "sighting"]:
			night_kind = "visit" if _rng.randf() < config.endgame_visit_chance else "hunt"
		var due := days_to_siege(night_day) <= 0
		# Nach einer Belagerung meistens Ruhe (nicht immer, sonst wäre es eine Regel)
		if not endgame and night_day - 1 == last_siege_day and _rng.randf() < config.after_siege_quiet:
			night_kind = "quiet"
		# Belagerungsnacht: ab siege_from_night, frühestens alle siege_every Nächte
		# Christian 09.12.: Wer morgens schon weit weg ist (Mehrtagesmarsch, Zeltnacht), bei dem rutscht die Belagerung
		# auf die nächste Nacht, in der er daheim aufwacht (last_siege_day bleibt, dann ist sie morgen wieder fällig)
		var away_morning := far_from_home()
		if away_morning and due:
			print("[ThreatDirector] Nacht %d: Belagerung verschoben – Spieler ist weit weg" % night_day)
		elif endgame and night_day >= Story.shaft_open_day + Story.endgame_nights():
			pass   # in der letzten Nacht nie belagert: da muss man hinaus zum Brunnen können (29.12.)
		elif due:
			night_kind = "siege"
			last_siege_day = night_day
			siege_wait = _rng.randi_range(config.siege_gap.x, config.siege_gap.y)
			siege_count += 1
		# Die ersten Nächte sind bewusst ganz ruhig: man soll glauben, man kann einfach schlafen (Christian 14.11.)
		if night_day <= config.calm_first_nights:
			night_kind = "quiet"
		_update_menace()
	if night_day == peace_night:
		night_kind = "quiet"
	var calm := calm_night(night_day) or (night_kind == "quiet" and _rng.randf() < config.quiet_silent_chance)
	night_intensity = int({"quiet": 0, "hints": 1, "sighting": 1, "visit": 2, "hunt": 3, "siege": 3}[night_kind])
	_appeared_tonight = false
	events.clear()
	var start := float(night_day - 1) * 24.0 + TimeManager.config.night_start_hour
	var night_len := TimeManager.get_night_length_hours()
	# Kleine, mehrdeutige Ereignisse (GDD 2.3) – in ruhigen Nächten nur ganz wenige
	# Belagerung: nur die Belagerung – keine anderen Wesen, Vorkommnisse oder Kleinigkeiten (Christian 14.11.)
	var n := 0 if night_kind == "siege" or calm else 1 if night_kind == "quiet" else _rng.randi_range(config.ambient_events_per_night.x, config.ambient_events_per_night.y) + mini(night_intensity, 2)
	var pool := _event_pool(night_intensity)
	for i in n:
		var small := _pick_new(pool)
		_add(_small_time(start, 0.6, night_len - 1.0, small), small)
	# Verschlafenes vom letzten Mal: kommt heute Abend, solange man noch wach ist (Christian 29.12.)
	if night_kind != "siege" and not calm:
		for i in mini(missed.size(), config.missed_per_night):
			_add(start + _rng.randf_range(0.5, config.evening_hours), String(missed.pop_front()))
	# Nächtliche Vorkommnisse (NightOmens): Hände, wandernde Dinge, Lichter und Sichtungen im Wald …
	var oc := config.omen_count_quiet if night_kind in ["quiet", "siege"] else config.omen_count_busy
	var omen_n := 0 if night_kind == "siege" or calm else _rng.randi_range(oc.x, oc.y)
	if omen_n > 0 and ForestVoices.is_rauhnacht(night_day):
		omen_n += config.rauhnacht_omen_bonus
	for i in omen_n:
		var kind := _pick_omen(night_day)
		if kind != "":
			_add(_small_time(start, 0.3, night_len - 0.8, "omen:" + kind), "omen:" + kind)
	match night_kind:
		"siege":
			# die ganze Nacht über: Belagerung (SiegeNight), keine anderen Auftritte
			_add(float(night_day - 1) * 24.0 + config.siege_start_hour, "siege")
		"sighting":
			_add(start + _rng.randf_range(1.0, night_len - 2.0), "sighting")
			if _rng.randf() < config.sighting_phantom_chance:
				_add(start + _rng.randf_range(1.0, night_len - 1.0), "phantom")
		"visit", "hunt":
			# Unberechenbar: mal gleich am Abend, mal mitten in der Nacht – und manchmal kommt sie zurück
			var late := _rng.randf() < config.late_arrival_chance
			var first := start + (_rng.randf_range(2.0, maxf(night_len - 2.5, 2.5)) if late else _rng.randf_range(0.6, 3.5))
			_add(first, "creature")
			if _rng.randf() < config.second_wave_chance + menace * 0.3 and first + 2.0 < start + night_len - 1.0:
				_add(_rng.randf_range(first + 2.0, start + night_len - 1.0), "creature")
			# Über das Dach in den Dachboden (zweiter Weg ins Haus, wenn die Leiter unten ist)
			if night_day >= config.attic_from_night and _rng.randf() < config.attic_chance:
				_add(start + _rng.randf_range(2.0, night_len - 1.5), "attic")
			if night_kind == "hunt" and _rng.randf() < config.outage_chance:
				_add(start + _rng.randf_range(2.5, 6.0), "outage")
	# Wechselbalg ab Story-Phase 2 (nicht in Belagerungsnächten – dort ist er eine eigene Aufgabe)
	if Story.phase >= config.changeling_from_phase and night_kind != "siege" and not calm \
			and (_rng.randf() < config.changeling_chance or changeling_offended_day == night_day):
		_add(start + _rng.randf_range(0.8, maxf(night_len - 2.0, 1.0)), "changeling")
	# Phase 8: neue Arten, sobald sich das Tal verändert (oder ab der dritten Nacht) – nicht in ruhigen Nächten
	var st := WorldState.stage()
	# Fremde Dinge machen sichtbar (Forschung 2.0): wer viel davon trägt oder nachts forscht, wird eher gefunden
	var sig := Research.expected_signature()
	if night_kind != "siege" and not calm and (night_kind != "quiet" or sig >= config.signature_wakes_quiet):
		if (st >= 1 or night_day >= config.drone_from_night) and _rng.randf() < config.drone_chance + config.species_chance_per_stage * st + config.signature_drone_bonus * sig:
			_add(start + _rng.randf_range(1.5, night_len - 2.0), "drone")
		if (st >= 1 or night_day >= config.manipulator_from_night) and night_kind == "hints" and _rng.randf() < config.manipulator_chance + config.species_chance_per_stage * st:
			_add(start + _rng.randf_range(2.0, night_len - 2.5), "manipulator")
		if Story.phase >= 2 and _rng.randf() < config.mauler_night_chance + config.mauler_chance_per_stage * st:
			_add(start + _rng.randf_range(0.5, night_len - config.mauler_window_hours), "mauler")
		if night_day >= config.scurrier_from_night and _rng.randf() < config.scurrier_chance + config.scurrier_chance_per_stage * st:
			_add(start + _rng.randf_range(1.0, maxf(night_len - 2.0, 1.5)), "scurrier")
		if night_day >= config.seeker_from_day and _rng.randf() < config.seeker_chance + config.seeker_chance_per_stage * st + config.signature_seeker_bonus * sig:
			_add(start + _rng.randf_range(1.0, night_len - 2.5), "seeker")
	# Der Schein im Haus: auch in ruhigen Nächten (er ist keiner von den anderen), nie zur Belagerung
	if night_kind != "siege" and not calm and shine:
		var sk := shine.roll_house(night_day)
		if sk != "":
			_add(start + _rng.randf_range(1.0, maxf(night_len - 4.5, 1.5)), "shine:" + sk)
	# Etwas geht ums Haus und probiert, wo es hereinkäme (HouseGuard, Christian 31.12.) – auch in sonst ruhigen Nächten
	if night_kind != "siege" and not calm and night_day >= config.house_probe_from_night \
			and _rng.randf() < config.house_probe_chance * (config.house_probe_quiet if night_kind == "quiet" else 1.0):
		_add(_small_time(start, 1.0, night_len - 1.5, "house_probe"), "house_probe")
	_one_debut(night_day)
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
	night_planned.emit(night_intensity)
	print("[ThreatDirector] Nacht %d: %s, Bedrohung %.1f, %d Ereignisse" % [night_day, night_kind, threat_level, events.size()])


# --- Ein neues Wesen nach dem anderen (Christian 29.12.2026: „die ersten zehn Tage straffen“) -----------------------

const FAMILY := {"creature": "creature", "sighting": "creature", "attic": "creature", "drone": "drone", "manipulator": "manipulator",
	"mauler": "mauler", "scurrier": "scurrier", "seeker": "seeker", "changeling": "changeling", "shine": "shine", "collector": "collector"}


static func family(type: String) -> String:
	return String(FAMILY.get(type.get_slice(":", 0), ""))


## Darf diese Art heute (zum ersten Mal) auftauchen? Bekannte immer, neue höchstens eine am Tag.
func debut_ok(type: String, day: int = -1) -> bool:
	var f := family(type)
	var d := current_night() if day < 0 else day
	if f == "" or debut.has(f) or d >= config.debut_until:
		return true
	return debut.values().all(func(x: Variant) -> bool: return int(x) < d)


func note_debut(type: String) -> void:
	var f := family(type)
	if f != "" and not debut.has(f):
		debut[f] = current_night()


## Geplante Nacht: höchstens eine Art, die man noch nicht kennt. Kommt die Kreatur selbst, ist sie es.
func _one_debut(night_day: int) -> void:
	if night_kind == "siege" or night_day >= config.debut_until:
		return
	var fresh: Array = []
	for e in events:
		var f := family(String(e["type"]))
		if f != "" and not debut.has(f) and not fresh.has(f):
			fresh.append(f)
	if fresh.is_empty():
		return
	var keep := ""
	if debut_ok(String(fresh[0]), night_day):
		keep = "creature" if fresh.has("creature") else String(fresh[_rng.randi() % fresh.size()])
	events.assign(events.filter(func(e: Dictionary) -> bool:
		var f := family(String(e["type"]))
		return f == "" or debut.has(f) or f == keep))


## Nächte bis zur nächsten Belagerung, von night_day aus (0 = heute Nacht). Steht fest, sobald die letzte vorbei ist –
## der Bodenschreiber der Messstelle liest es ab (GroundPen).
func days_to_siege(night_day: int) -> int:
	if last_siege_day < 0:
		if siege_late < 0:
			siege_late = 1 if _rng.randf() < config.siege_first_late else 0
		return config.siege_from_night + siege_late - night_day
	var wait := mini(siege_wait, config.endgame_siege_every) if Story.shaft_open_day >= 0 else siege_wait
	return maxi(last_siege_day + wait, config.siege_from_night) - night_day


## Kleines, das niemanden weckt, liegt meist am Abend – mitten in der Nacht verschliefe man es fast immer.
func _small_time(start: float, from: float, to: float, type: String) -> float:
	if not wakes_sleeper(type) and _rng.randf() < config.evening_share:
		to = minf(to, config.evening_hours)
	return start + _rng.randf_range(from, to)


## So oft schon erlebt (wach) – was man kennt, kommt seltener
var shown: Dictionary = {}
var missed: Array = []


func _newness(type: String) -> float:
	return 1.0 / (1.0 + config.known_penalty * float(shown.get(type, 0)))


func _pick_new(pool: Array[String]) -> String:
	var w := PackedFloat32Array()
	for k in pool:
		w.append(_newness(k))
	return pool[_rng.rand_weighted(w)]


## Man schläft von … bis …: Was dazwischen läge, ist vorbei. (Vorher kam alles auf einen Schlag beim Aufwachen, die Wesen sogar am hellen
## Morgen.) Bleibendes geschieht im Schlaf, Wesen zählen für Spuren und Funde, Leises wird für den nächsten Abend gemerkt.
func sleep_through(from_total: float, to_total: float) -> void:
	for e in events:
		var type := String(e["type"])
		if e["done"] or type == "siege" or type.begins_with("camp") or float(e["at"]) < from_total or float(e["at"]) >= to_total:
			continue
		e["done"] = true
		if type in LASTING:
			_fire(type)
			continue
		if type in ACTIVITY_EVENTS or type in ["seeker", "mauler", "scurrier", "changeling"]:
			_activity_tonight = true
		if type in ["creature", "drone", "manipulator", "seeker", "mauler", "scurrier"] and not _kinds_tonight.has(type):
			_kinds_tonight.append(type)
		_remember_missed(type)


## Bleibt sichtbar, auch wenn man es verschläft
const LASTING := ["handprint", "photo", "outage", "house_probe", "omen:deco_move", "omen:drawing", "omen:wardrobe_open"]


func _remember_missed(type: String) -> void:
	if (type.begins_with("omen:") or type.begins_with("shine:") or type in ["music_box", "signal"]) and not wakes_sleeper(type) \
			and missed.size() < 4 and not missed.has(type):
		missed.append(type)


## Spannungsbogen: Wann zeigt sie sich, und wie?
func _choose_night_kind(night_day: int) -> String:
	# Die erwartete Ruhe bricht manchmal einfach (unberechenbar, Christian 23.11.)
	if quiet_left > 0 and night_day >= config.visit_from_night and _rng.randf() < config.break_calm_chance + menace * 0.3:
		quiet_left = 0
	if quiet_left > 0:
		quiet_left -= 1
		nights_since_appearance += 1
		return "quiet"
	var gaps := config.appear_chance_by_gap
	var chance: float = gaps[mini(nights_since_appearance, gaps.size() - 1)] if not gaps.is_empty() else 0.5
	chance = minf(chance + menace * config.menace_appear_bonus, 1.0)
	if night_day == 1:
		chance = config.first_night_appear_chance  # erste Nacht: vielleicht ein flüchtiger Blick am Waldrand
	if _rng.randf() >= chance:
		nights_since_appearance += 1
		return "hints"
	nights_since_appearance = 0
	quiet_left = _rng.randi_range(config.quiet_nights_after.x, config.quiet_nights_after.y)
	if night_day < config.visit_from_night:
		return "sighting"
	if night_day < config.hunt_from_night:
		return "visit" if _rng.randf() < config.early_visit_share else "sighting"
	var hunt := clampf(config.hunt_chance_start + float(night_day - config.hunt_from_night) * config.hunt_chance_per_night, config.hunt_chance_start, config.hunt_chance_max)
	var r := _rng.randf()
	if r < hunt:
		return "hunt"
	return "visit" if r < hunt + config.late_visit_share else "sighting"


## Welche kleinen Ereignisse in einer Nacht dieser Intensität vorkommen können.
## Mehrdeutig mit Absicht: Der Spieler weiß nie, ob wirklich etwas da ist (GDD 2.3, 9.6).
func _event_pool(intensity: int) -> Array[String]:
	var pool: Array[String] = ["twig", "steps", "silence", "camera_glitch", "fence"]
	if intensity >= 1:
		pool.append_array(["breath_wall", "phantom", "scratch", "roof", "flicker", "radio", "signal"])
	if intensity >= 2:
		pool.append_array(["knock_door", "rattle", "music_box", "handprint", "photo", "scratch", "roof"])
	return pool


## Ist heute Nacht Belagerung (und noch nicht überstanden)? Dann gibt es keinen Schlaf.
func siege_tonight() -> bool:
	if night_kind != "siege" or siege_done_day == _planned_for_day:
		return false
	var h := TimeManager.hour
	return h >= 16.0 or h < config.siege_end_hour


## Steht für die kommende Nacht eine Belagerung an (auch schon tagsüber, für Hinweise)?
func siege_planned() -> bool:
	return night_kind == "siege" and siege_done_day != _planned_for_day


## Welches Vorkommnis heute Nacht möglich ist (mit Tagesgrenzen), Draußen-Dinge etwas häufiger.
func _pick_omen(night_day: int) -> String:
	var opts: Array[String] = []
	var weights: Array[float] = []
	for k: String in NightOmens.HOUSE_KINDS + NightOmens.FOREST_KINDS:
		match k:
			"gap_hand":
				if night_day < config.omen_hand_from_night: continue
			"seeker_glimpse":
				if night_day < config.omen_seeker_from_night: continue
			"mauler_glimpse":
				if night_day < config.omen_mauler_from_night: continue
			"sunken_bell":
				if night_day < config.omen_bell_from_night: continue
			"wild_hunt":
				if not (ForestVoices.is_rauhnacht(night_day) or WorldState.weather == "storm"): continue
			"drawing":
				var ic := get_tree().get_first_node_in_group("inside_changes")
				if night_day < config.omen_drawing_from_night or _drawing_planned or (ic and ic.drawing_shown): continue
		opts.append(k)
		weights.append(_newness("omen:" + k) * (config.omen_hunt_weight if k == "wild_hunt" else (config.omen_forest_weight if k in NightOmens.FOREST_KINDS else 1.0)))
	if opts.is_empty():
		return ""
	var total := 0.0
	for w in weights:
		total += w
	var r := _rng.randf() * total
	for i in opts.size():
		r -= weights[i]
		if r <= 0.0:
			if opts[i] == "drawing":
				_drawing_planned = true
			return opts[i]
	return opts[0]


## Ereignis von außen einplanen (z. B. eine ausgebrochene Probe ruft die Drohne).
## Etwas war heute Nacht da (für Funde, Spuren, Baupläne)
func note_activity(kind: String) -> void:
	_activity_tonight = true
	if not _kinds_tonight.has(kind):
		_kinds_tonight.append(kind)


func force_event(type: String, delay_hours: float) -> void:
	_add(TimeManager.get_total_hours() + delay_hours, type)
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])


## Fehlende Zeit (ShineTouch): was in diesen Stunden geplant war, ist vorbei und holt sich nicht nach.
func skip_events(from_total: float, to_total: float) -> void:
	for e in events:
		if not e["done"] and float(e["at"]) >= from_total and float(e["at"]) <= to_total and String(e["type"]) != "siege":
			e["done"] = true


func _add(at: float, type: String) -> void:
	# Nach dem Laden mitten in der Nacht (Speichern am Bett, Christian 23.11.): Vergangenes nicht nachholen –
	# außer der Belagerung, die die ganze Nacht dauert
	var past := _skip_past and type != "siege" and at < TimeManager.get_total_hours() - 0.05
	events.append({"at": at, "type": type, "done": past})


var _skip_past := false


## Etwas ist auf dem Dachboden: Schritte über der Decke, Kratzen an der Luke. Steht die Leiter unten
## (oder ist sie heruntergelassen worden), kommt es herunter: Gestalt am Leiterfuß, Schlammspur, Weckruf.
func _attic_event(scene: Node, player: Node3D) -> void:
	var hatch_pos := Vector3(AtticHatch.FOOT.x, Cabin.WALL_TOP + 0.4, AtticHatch.HOLE.get_center().y)
	for k in 3:
		get_tree().create_timer(k * 2.2).timeout.connect(func() -> void:
			if is_instance_valid(scene):
				SoundBank.play_at(scene, "roof_steps", hatch_pos + Vector3(_rng.randf_range(-3.0, 1.0), 0.3, _rng.randf_range(-1.0, 1.0)), -2.0, 0.8))
	SoundBank.play_at(scene, "scratch", hatch_pos, 0.0, 0.8)
	var down := AtticHatch.down_now
	if not down or TimeManager.day < config.attic_from_night or _rng.randf() > config.attic_ladder_down_chance:
		# Leiter oben: es kratzt nur an der Luke – morgens Schlamm oben auf dem Dachboden
		get_tree().create_timer(5.0).timeout.connect(func() -> void:
			if is_instance_valid(scene):
				SoundBank.play_at(scene, "knock", hatch_pos, -2.0, 0.7))
		return
	# Leiter unten: es kommt herunter
	SoundBank.play_at(scene, "floor_creak", AtticHatch.FOOT + Vector3(0, 1.5, -0.5), 2.0, 0.7)
	Tasks.flag("creature_visited")
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		if not is_instance_valid(scene):
			return
		Apparition.spawn(scene, "ladder")
		CreatureSounds.play(scene, "breath", AtticHatch.FOOT + Vector3(0, 1.6, 0), -4.0, 0.9)
		var pl := get_tree().get_first_node_in_group("player") as Player
		if pl and TimeManager.day >= config.attic_hurt_from_night and pl.global_position.distance_to(AtticHatch.FOOT) < 3.5:
			pl.take_damage(config.attic_damage, AtticHatch.FOOT + Vector3(0, 1.2, 0), "attic")
			EventBus.screen_shake.emit(0.6))


## Gegen 23–1 Uhr wird der Spieler müde – wenn bis dahin nichts passiert ist, sagt er es.
var _tired_night: int = -1
var _tired_at: float = -1.0


func _check_tired() -> void:
	if not TimeManager.is_night():
		return
	var night := current_night()
	var tc := TimeManager.config
	if _tired_night != night:
		_tired_night = night
		var span := fposmod(tc.tired_until_hour - tc.tired_from_hour, 24.0)
		_tired_at = float(night - 1) * 24.0 + tc.tired_from_hour + _rng.randf() * span
	if _tired_at > 0.0 and TimeManager.get_total_hours() >= _tired_at:
		_tired_at = -1.0
		if not _activity_tonight and not GameState.dead:
			var sitting := get_tree().get_nodes_in_group("couch").any(func(c: Node) -> bool: return c.get("sitting"))
			EventBus.notify("Die Augen fallen dir fast zu. Zeit, ins Bett zu gehen." if sitting else "Du wirst müde. Zeit, ins Bett zu gehen.", 5.0)


var _evening_warned: int = -1


func _process(delta: float) -> void:
	_check_evening()
	_check_siege_morning()
	_check_siege_mark(delta)
	_check_siege_away(delta)
	_check_siege_leaving()
	_check_forest_stalker(delta)
	_check_mauler(delta)
	_check_night_roam(delta)
	_check_tired()
	_check_changeling_day(delta)
	_check_changeling_awake(delta)
	var now := TimeManager.get_total_hours()
	for e in events:
		if not e["done"] and now >= e["at"]:
			e["done"] = true
			# Leise Zeltnacht-Vorfälle, die man verschlafen hat, finden nicht nachträglich statt
			var t := String(e["type"])
			if t.begins_with("camp:") and not CampEvents.wakes(t.substr(5)) and now - float(e["at"]) > 0.25:
				continue
			_fire(t)


## Am Nachmittag (evening_warning_hour): „Der Abend beginnt“ (Zeit-Werte in TimeConfig evening_warning_*).
func _check_evening() -> void:
	var cfg := TimeManager.config
	if _evening_warned == TimeManager.day or get_tree().current_scene == null or not GameState.in_game():
		return
	if TimeManager.hour >= cfg.evening_warning_hour and TimeManager.hour < cfg.night_start_hour:
		_evening_warned = TimeManager.day
		if siege_tonight():
			SoundBank.play_ui(self, "sting_dusk", -4.0)
			if far_from_home():
				EventBus.notify(String(siege_briefing().get("away_evening", "")), 8.0)
				return
			if not brief_siege():
				EventBus.notify(String(siege_briefing().get("evening_again", "")), 7.0)
			return
		EventBus.notify(cfg.evening_warning_text, 4.0)
		SoundBank.play_ui(self, "menu_click", -10.0, 0.7)
	elif TimeManager.hour < cfg.evening_warning_hour and TimeManager.hour > 6.0:
		pass


# --- Belagerung ankündigen (Christian 25.11.) ---------------------------------

var _siege_hint_day: int = -1
var siege_mark_read_day: int = -1   ## an diesem Tag das Brandzeichen im Hof gesehen
var _mark_t: float = 0.0
static var _briefing: Dictionary = {}


static func siege_briefing() -> Dictionary:
	if _briefing.is_empty():
		var f := FileAccess.open("res://data/story/siege_briefing.json", FileAccess.READ)
		if f:
			_briefing = JSON.parse_string(f.get_as_text())
	return _briefing


## Brandzeichen im Hof (SiegeMark): liegt den ganzen Tag vor der Belagerung und die Nacht über da
func _check_siege_mark(delta: float) -> void:
	_mark_t -= delta
	if _mark_t > 0.0 or get_tree().current_scene == null or not GameState.in_game():
		return
	_mark_t = 1.0
	SiegeMark.sync(get_tree().current_scene, siege_planned() or siege_tonight())


## Der Spieler hat das Brandzeichen angesehen: jetzt ist klar, was heute Nacht kommt.
func read_siege_mark(again: bool = false) -> void:
	if siege_mark_read_day == TimeManager.day and not again:
		return
	var first := siege_mark_read_day != TimeManager.day
	siege_mark_read_day = TimeManager.day
	Tasks.flag("siege_mark")
	if not siege_planned():
		EventBus.notify(String(siege_briefing().get("mark_old", "")), 5.0)
		return
	EventBus.notify(String(siege_briefing().get("mark", "")), 9.0)
	if first:
		SoundBank.play_ui(self, "sting_dusk", -4.0, 0.8)
		EventBus.fear_spike.emit(0.45)
		get_tree().create_timer(6.0).timeout.connect(func() -> void:
			if siege_planned() and not GameState.dead:
				brief_siege())


## Morgens nach dem Aufwachen: Zeichen, dass heute Nacht eine Belagerung kommt.
func _check_siege_morning() -> void:
	if _siege_hint_day == TimeManager.day or not GameState.in_game() or EventBus.sleeping or TimeManager.is_night():
		return
	if TimeManager.hour < float(siege_briefing().get("morning_from_hour", 8.0)) or not siege_planned():
		return
	_siege_hint_day = TimeManager.day
	EventBus.notify(String(siege_briefing().get("morning", "")), 8.0)
	SoundBank.play_ui(self, "sting_dusk", -10.0, 0.8)


var _leave_stage: int = 0   ## 0 = daheim, 1 = erste Warnung kam, 2 = zweite (weit weg)


## Christian 20.12.: Wer am Tag einer Belagerung von der Hütte weggeht, wird gleich gewarnt (nicht erst abends, wenn es
## für den Rückweg zu spät ist). Erste Warnung ab `siege_leave_warn_m`, eine zweite ab dem Dreifachen; wer wieder
## näher als die halbe Strecke herankommt, bekommt die Warnung beim nächsten Weggehen erneut.
func _check_siege_leaving() -> void:
	if not GameState.in_game() or GameState.dead or EventBus.sleeping or TimeManager.is_night() or not siege_planned():
		_leave_stage = 0
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var d := Vector2(p.global_position.x, p.global_position.z).length()
	if d < config.siege_leave_warn_m * 0.5:
		_leave_stage = 0
	elif d > config.siege_leave_warn_m and _leave_stage == 0:
		_leave_stage = 1
		EventBus.notify(String(siege_briefing().get("leave_warning", "")), 9.0)
		SoundBank.play_ui(self, "sting_dusk", -6.0, 0.9)
	elif d > config.siege_leave_warn_m * 3.0 and _leave_stage == 1:
		_leave_stage = 2
		EventBus.notify(String(siege_briefing().get("leave_again", "")), 7.0)


## Zeile auf der Uhr-Aufgabenliste (J), solange heute Nacht eine Belagerung ansteht.
## Die Aufgaben der heutigen (oder kommenden) Belagerung – einmal gewürfelt, damit Erklärung und Nacht zusammenpassen.
func siege_picks() -> Array:
	if siege_chosen_for != siege_count or siege_chosen.is_empty():
		siege_chosen_for = siege_count
		siege_chosen = SiegeNight.pick_tasks(maxi(siege_count, 1), SiegeNight.task_pool(get_tree()), siege_last, config, _rng)
		for id: String in siege_chosen:
			siege_last[id] = siege_count
	return siege_chosen


func siege_watch_line() -> String:
	if siege_planned() and not TimeManager.is_night():
		return String(siege_briefing().get("watch_line", ""))
	return ""


## Vor der ersten Belagerung: Spiel anhalten und erklären, was zu tun ist. true = Erklärung gezeigt.
func brief_siege(force: bool = false) -> bool:
	if Tasks.flags.has("siege_briefed") and not force:
		return false
	if get_tree().get_first_node_in_group("choice_dialog") != null:
		return false
	Tasks.flag("siege_briefed")
	var b := siege_briefing()
	var txt := String(b.get("intro", "")) + "\n\n" + String(b.get("tasks_head", ""))
	for id in siege_picks():
		txt += "\n•  " + String((b.get("tasks", {}) as Dictionary).get(id, id))
	txt += "\n\n" + String(b.get("rules_head", ""))
	for r in b.get("rules", []):
		txt += "\n•  " + String(r)
	txt += "\n\n(Das steht auch auf dem Tablet unter Notizen.)"
	if String(b.get("note", "")) != "":
		Research.read_note(String(b["note"]))
	if GameState.slot < 0:
		EventBus.notify(String(b.get("title", "")), 4.0)   # automatische Tests: nicht anhalten
		return true
	var d := ChoiceDialog.new()
	d.title = String(b.get("title", "Belagerung"))
	d.text = txt
	d.options = [{"id": "ok", "label": String(b.get("ok", "OK"))}]
	d.show_cancel = false
	d.pause_game = true
	get_tree().root.add_child(d)
	return true


## Zerfleischer (ab Story-Phase 2): nachts im Zeitfenster eines „mauler“-Ereignisses, sobald du draußen bist
## (am Haus, im Wald, beim Zelt – dort schleicht er nur herum); selten auch tagsüber weit weg im dichten Wald.
var mauler_until: float = -1.0
var _drawing_planned := false
var _mauler_check: float = 0.0
var _mauler_last_hour: float = -1.0


func _check_mauler(delta: float) -> void:
	_mauler_check -= delta
	if _mauler_check > 0.0:
		return
	_mauler_check = 3.0
	if Story.phase < 2 or GameState.dead or not get_tree().get_nodes_in_group("mauler").is_empty() or CollectorDirector.active(get_tree()) or ShineTouch.busy() or GlassDirector.active(get_tree()):
		return
	var scene := get_tree().current_scene
	var player := get_tree().get_first_node_in_group("player") as Player
	if scene == null or player == null:
		return
	var p := player.global_position
	if Cabin.is_inside(p) or Shed.is_inside(p) or player.is_hidden():
		return
	var now := TimeManager.get_total_hours()
	if TimeManager.is_night():
		if now < mauler_until:
			mauler_until = -1.0
			Mauler.spawn_near(scene, p)
			_activity_tonight = true
			if not _kinds_tonight.has("mauler"):
				_kinds_tonight.append("mauler")
		return
	# Tag: nur weit weg und im dichten Wald, je Spielstunde eine kleine Chance
	if _mauler_last_hour < 0.0 or now < _mauler_last_hour:
		_mauler_last_hour = now
		return
	var dh := now - _mauler_last_hour
	_mauler_last_hour = now
	var near_tent := false
	for t in get_tree().get_nodes_in_group("tent_camp"):
		if (t as Node3D).global_position.distance_to(p) < config.roam_camp_radius:
			near_tent = true
	if TimeManager.hour < config.mauler_day_from_hour or near_tent:
		return
	if far_from_home() and WorldMap.tree_density(p.x, p.z, p.y) >= config.mauler_day_density and _rng.randf() < config.mauler_day_chance_per_hour * dh:
		# 26.12.: nicht mehr immer der Zerfleischer – wer kommt, entscheidet die Regie für unterwegs (nie zweimal derselbe)
		if walks and walks.auto:
			if walks.danger_due() and not walks._blocked(player):
				walks.danger()
			return
		var m := Mauler.spawn_near(scene, p)
		m.set_meta("day_hunt", true)


## Nachts weit draußen unterwegs: je mehr man läuft (und je lauter), desto eher stellt sich einem etwas in den Weg.
## Erst eine Warnung (Schritte, Ast), dann Zerfleischer (ab Phase 2), Sucher oder Kreatur. Werte: ThreatConfig roam_*.
var roam_meters: float = 0.0
var roam_count: int = 0
var _roam_warned := false
var _roam_last: float = -99.0
var _roam_check: float = 0.0
var _roam_prev := Vector3.INF


func _check_night_roam(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	var scene := get_tree().current_scene
	if player == null or scene == null or GameState.dead or not GameState.in_game():
		_roam_prev = Vector3.INF
		return
	var p := player.global_position
	var outside := not (Cabin.is_inside(p) or Shed.is_inside(p) or player.is_hidden() or player.in_tent != null)
	if outside and _roam_prev != Vector3.INF:
		var step := Vector2(p.x - _roam_prev.x, p.z - _roam_prev.z).length()
		if step < 5.0:   # Teleports (Aufwachen, Laden) zählen nicht
			roam_meters += step
	_roam_prev = p
	_roam_check -= delta
	if _roam_check > 0.0:
		return
	_roam_check = config.roam_check_seconds
	var chance := roam_chance()
	if chance <= 0.0 or _rng.randf() >= chance:
		return
	_roam_encounter(scene, player)


## Chance für den nächsten Wurf (0 = gerade sicher). Auch für Tests.
func roam_chance() -> float:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or siege_tonight() or TimeManager.day <= config.calm_first_nights:
		return 0.0
	var p := player.global_position
	var day := not TimeManager.is_night()
	# Tagsüber (Christian 15.11.: „die müssen mich holen“): nur weit draußen, erst ab mauler_day_from_hour, schwächer
	if day and (not far_from_home() or TimeManager.hour < config.mauler_day_from_hour):
		return 0.0
	if Vector2(p.x, p.z).length() < config.roam_min_distance or Cabin.is_inside(p) or Shed.is_inside(p) or player.is_hidden() or player.in_tent != null:
		return 0.0
	for t in get_tree().get_nodes_in_group("tent_camp"):
		if (t as Node3D).global_position.distance_to(p) < config.roam_camp_radius:
			return 0.0
	if roam_count >= config.roam_max_per_night or TimeManager.get_total_hours() - _roam_last < config.roam_cooldown_hours:
		return 0.0
	var c := config.roam_base_chance + config.roam_chance_per_100m * roam_meters / 100.0
	if player.is_concealed():
		return 0.0   # wer still im Gebüsch hockt, wird nicht gefunden
	if Vector2(player.velocity.x, player.velocity.z).length() > player.walk_speed * 1.2:
		c *= config.roam_run_factor
	if day:
		c *= config.roam_day_factor
	elif PlaceWork.running("raststation") and WorldMap.place_point("raststation").distance_to(p) < config.roam_lit_radius:
		c *= config.roam_lit_factor
	return minf(c, config.roam_max_chance)


func _roam_encounter(scene: Node, player: Player) -> void:
	var p := player.global_position
	_activity_tonight = true
	if config.roam_warn_first and not _roam_warned:
		_roam_warned = true
		_play_phantom_steps(scene)
		if TimeManager.is_night():
			EventBus.notify("Da war etwas. Hinter mir, zwischen den Bäumen.", 3.5)
		return
	_roam_warned = false   # nach einer Begegnung warnt es wieder erst
	_roam_last = TimeManager.get_total_hours()
	roam_count += 1
	var options: Array[String] = []
	var by_day := not TimeManager.is_night()
	if Story.phase >= 2 and get_tree().get_nodes_in_group("mauler").is_empty():
		options.append("mauler")
	if by_day:
		# Christian 26.12.: „immer nur den Zerfleischer tagsüber“ – jetzt wählt WalkAdventure aus allen Gegnern
		if walks and walks.auto:
			if walks.danger_due() and not walks._blocked(player):
				walks.danger()
			return
		if options.is_empty():
			_play_phantom_steps(scene)
			return
		var dm := Mauler.spawn_near(scene, p)
		dm.set_meta("day_hunt", true)
		if not _kinds_tonight.has("mauler"):
			_kinds_tonight.append("mauler")
		return
	if get_tree().get_nodes_in_group("seeker").is_empty():
		options.append("seeker")
	if not is_instance_valid(creature) and TimeManager.day >= config.hunt_from_night:
		options.append("creature")
	if options.is_empty():
		_play_phantom_steps(scene)
		return
	var pick := options[_rng.randi() % options.size()]
	if not _kinds_tonight.has(pick):
		_kinds_tonight.append(pick)
	match pick:
		"mauler":
			Mauler.spawn_near(scene, p)
		"seeker":
			Seeker.spawn_for(scene, p)
		"creature":
			var away := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized()
			spawn_ambush(p + away * 26.0)


## Nach dem Hochschrecken mindestens eine Spielstunde wach bleiben (Gesamtstunde, bis wann).
var scared_until: float = -1.0


## Warum gerade nicht geschlafen werden kann ("" = Schlafen erlaubt).
func sleep_blocker() -> String:
	if siege_tonight():
		return "Heute Nacht kann ich nicht schlafen. Sie kommen."
	if TimeManager.get_total_hours() < scared_until:
		return "Du bist viel zu aufgewühlt, um wieder einzuschlafen."
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if is_instance_valid(creature) and player and (creature as Node3D).global_position.distance_to(player.global_position) < config.no_sleep_creature_distance:
		return "Da draußen ist etwas. An Schlaf ist nicht zu denken."
	for g in ["manipulator", "drone", "apparition", "seeker", "mauler", "scurrier"]:
		if not get_tree().get_nodes_in_group(g).is_empty():
			return "Da draußen ist etwas. An Schlaf ist nicht zu denken."
	return ""


## Zeltnacht läuft (heute geplant)?
func camp_night_now() -> bool:
	return _camp_planned_night >= 0 and _camp_planned_night == current_night()


## Hud meldet: der Schlafende ist aufgeschreckt. Jede Nacht (Zelt UND Haus) zählt das mit, und es folgt gleich eine
## Kette von 1–2 weiteren Vorfällen (Christian 10.12.: seltener wecken, dafür heftiger – „auch im Haus“).
func note_wake() -> void:
	_sync_wake_night()
	night_wakes += 1
	var now := TimeManager.get_total_hours()
	if camp_night_now():
		camp_wakes += 1
		var extra := CampEvents.plan(_rng.randi_range(config.camp_wake_followups.x, config.camp_wake_followups.y) + 4, current_night(), 99, _rng)
		var t := now
		var added := 0
		for id in extra:
			if added >= config.camp_wake_followups.y or _camp_used.has(id):
				continue
			t += _rng.randf_range(config.camp_followup_gap.x, config.camp_followup_gap.y)
			_add(t, "camp:" + String(id))
			_camp_used.append(id)
			added += 1
			if added >= config.camp_wake_followups.x and _rng.randf() < 0.5:
				break
	elif not far_from_home() and SiegeNight.current == null:
		# Im Haus: gleich danach geht es weiter (Klopfen, Kratzen, Rütteln …), keine Art doppelt
		var pool: Array = []
		for k in config.wake_followup_kinds:
			if not _planned_types_tonight().has(String(k)):
				pool.append(String(k))
		if pool.is_empty():
			pool = config.wake_followup_kinds.duplicate()
		var n := _rng.randi_range(config.wake_followups.x, config.wake_followups.y)
		var t := now
		for i in mini(n, pool.size()):
			var k := String(pool.pop_at(_rng.randi() % pool.size()))
			t += _rng.randf_range(config.wake_followup_gap.x, config.wake_followup_gap.y)
			_add(t, k)
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])


## Arten, die in dieser Nacht noch anstehen oder schon kamen
func _planned_types_tonight() -> Array:
	var out: Array = []
	var start := float(current_night()) * 24.0 + TimeManager.config.night_start_hour
	for e in events:
		if e["at"] >= start:
			out.append(String(e["type"]))
	return out


## Zähler der Weckungen gilt je Nacht
func _sync_wake_night() -> void:
	var night := current_night()
	if _wake_night != night:
		_wake_night = night
		night_wakes = 0


## Höchstens so oft wird man heute Nacht aus dem Schlaf gerissen
func wake_cap() -> int:
	return config.camp_wake_max if camp_night_now() else config.night_wake_max


## Reißt dieses Ereignis einen Schlafenden aus dem Bett?
static func wakes_sleeper(t: String) -> bool:
	return t in ["creature", "sighting", "outage", "drone", "manipulator", "seeker", "mauler", "camp", "steps", "breath_wall", "knock_door", "rattle", "scratch", "roof", "radio", "photo", "attic",
			"omen:gap_hand", "omen:knock_walk", "omen:music_box", "omen:tap_run", "siege"] or (t.begins_with("camp:") and CampEvents.wakes(t.substr(5)))


## Schläft man früh ein, rückt alles Weckende auf frühestens wake_earliest_hour (23:30) – Reihenfolge bleibt, dicht hintereinander.
## Das verschobene Ereignis fällt nicht aus: Es kommt dann eben um 23:30 oder etwas später.
func _delay_wakers(from_total: float, to_total: float) -> void:
	var hour := fposmod(from_total, 24.0)
	var earliest := from_total - hour + config.wake_earliest_hour
	if hour < 12.0 or from_total >= earliest:
		return
	var at := earliest
	var moved := false
	for e in events:
		if e["done"] or float(e["at"]) <= from_total or float(e["at"]) >= minf(earliest, to_total) or not wakes_sleeper(String(e["type"])):
			continue
		at += _rng.randf_range(0.0, 0.5) if not moved else _rng.randf_range(0.2, 0.6)
		e["at"] = at
		moved = true
	if moved:
		events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])


## Für das Schlafsystem (GDD 4.4): erstes störendes Ereignis zwischen jetzt und Aufwachzeit.
func first_disturbance(from_total: float, to_total: float) -> float:
	_delay_wakers(from_total, to_total)
	# Nach wake_cap() Mal Aufschrecken schläft man durch – im Zelt wie im Haus (Belagerung/Meute weckt trotzdem)
	_sync_wake_night()
	if night_wakes >= wake_cap():
		for e in events:
			if not e["done"] and String(e["type"]) == "siege" and e["at"] > from_total and e["at"] < to_total:
				return e["at"]
		return -1.0
	for e in events:
		if e["done"]:
			continue
		var t := String(e["type"])
		if wakes_sleeper(t) and e["at"] > from_total and e["at"] < to_total:
			return e["at"]
	return -1.0


func _fire(type: String) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if not EventBus.sleeping:
		shown[type] = int(shown.get(type, 0)) + 1
		note_debut(type)
	if type == "siege":
		_kinds_tonight.append_array(["creature", "manipulator"])
		_activity_tonight = true
		_siege_started_day = _planned_for_day
		if SiegeNight.current != null:
			return
		if far_from_home():
			_siege_away_warn()   # Christian 09.12.: wer weit weg ist, wird gewarnt – und dann gejagt
			return
		_start_siege_night()
		return
	if type == "changeling":
		if not _changeling_tonight:   # war er heute schon da (weil man wach war), kommt er nicht noch einmal
			_spawn_changeling(scene, player as Player)
		return
	if type.begins_with("shine:"):
		# nicht wach daheim oder gerade etwas anderes los: später noch einmal, bis kurz vor dem Morgen
		if shine and shine.auto and not shine.start_house(type.substr(6)):
			var left := fposmod(TimeManager.config.day_start_hour - TimeManager.hour, 24.0)
			if TimeManager.is_night() and left > 2.5:
				_add(TimeManager.get_total_hours() + 0.6, type)
		return
	if type.begins_with("omen:"):
		var kind := type.substr(5)
		# Dinge am Haus nur, wenn man zuhause ist; Wald-Dinge überall um einen herum
		if kind in NightOmens.HOUSE_KINDS and far_from_home():
			return
		if kind in ["gap_hand", "knock_walk", "music_box", "tap_run"]:
			_activity_tonight = true
		NightOmens.fire(kind, scene, player as Player, config, _rng)
		return
	if type == "house_probe":
		var pl_in := player != null and Cabin.is_inside(player.global_position)
		if HouseGuard.current == null:
			return
		if EventBus.sleeping or far_from_home():
			HouseGuard.current.probe(false)
		elif not pl_in or is_instance_valid(creature) or not get_tree().get_nodes_in_group("scurrier").is_empty():
			# man steht im Hof oder es ist schon jemand da: später noch einmal, solange Nacht ist
			if TimeManager.is_night() and fposmod(TimeManager.config.day_start_hour - TimeManager.hour, 24.0) > 1.5:
				_add(TimeManager.get_total_hours() + 0.7, type)
		else:
			HouseGuard.current.probe(true)
		return
	# Weit weg von der Hütte (Ausflug, Zelt): Ereignisse am Haus werden zu Ereignissen im Wald um dich herum
	if far_from_home():
		type = _far_variant(type)
		if type == "":
			return
	# Christian 24.12.: Schleicht der Huscher ums Haus, soll man ihm folgen können – kein fremdes Kratzen, Klopfen oder Poltern dazwischen
	if type in ["scratch", "roof", "attic", "knock_door", "rattle", "breath_wall", "steps"] and player and Cabin.is_inside(player.global_position) \
			and not get_tree().get_nodes_in_group("scurrier").is_empty():
		_add(TimeManager.get_total_hours() + 0.8, type)
		return
	if type in ["creature", "drone", "manipulator", "seeker"] and not _kinds_tonight.has(type):
		_kinds_tonight.append(type)
	if type in ACTIVITY_EVENTS:
		_activity_tonight = true
		# Tablet flackert nur nachts – ein Hinweis, dass draußen etwas ist
		if TimeManager.is_night():
			get_tree().call_group("tablet_menu", "flicker")
	match type:
		"twig":
			SoundBank.play_at(scene, "twig", _random_forest_point(18.0, 30.0), -2.0, _rng.randf_range(0.8, 1.2))
		"steps":
			# Im Haus: eine Diele knarrt in einem anderen Zimmer. Draußen: Schritte im Wald.
			if player and Cabin.is_inside(player.global_position) and SoundBank.has_recording("floor_creak") and _rng.randf() < 0.6:
				var p := Vector3(_rng.randf_range(-5.0, 5.0), 0.6, _rng.randf_range(-3.5, 3.5))
				if p.distance_to(player.global_position) < 3.0:
					p = -p
				SoundBank.play_at(scene, "floor_creak", p, 0.0)
			else:
				_play_phantom_steps(scene)
		"fence":
			# Der Gartenzaun ächzt – klingt genauso, wie wenn wirklich etwas hinübersteigt (Creature._update_climb)
			var g := scene.get_node_or_null("Garden") as Garden
			if g:
				var at := g.random_spot(_rng)
				g.groan(at)
				get_tree().create_timer(_rng.randf_range(1.0, 2.4)).timeout.connect(func() -> void:
					if is_instance_valid(g) and g.is_inside_tree() and _rng.randf() < 0.6:
						g.groan(at, 1))
		"breath_wall":
			var p := Vector3(_rng.randf_range(-6.5, 6.5), 1.4, -4.9 if _rng.randf() < 0.5 else 4.9)
			CreatureSounds.play_phrase(scene, "breath", p, -5.0, _rng.randf_range(4.0, 6.0), 14.0)
		"camera_glitch":
			EventBus.camera_glitch.emit(_rng.randi_range(0, 2), _rng.randf_range(2.0, 5.0))
		"phantom":
			EventBus.camera_phantom.emit(_rng.randi_range(0, 2), _rng.randf_range(4.0, 9.0))
		"silence":
			get_tree().call_group("nature_ambience", "silence_for", _rng.randf_range(20.0, 45.0))
		"scratch":
			SoundBank.play_at(scene, "scratch", _random_wall_point(), 0.0, _rng.randf_range(0.85, 1.1))
		"attic":
			_attic_event(scene, player)
		"roof":
			# Schritte auf dem Dach – wenn du drin bist, genau über dir
			var rp := Vector3(_rng.randf_range(-5.0, 5.0), Cabin.WALL_TOP + 1.2, _rng.randf_range(-3.0, 3.0))
			if player and Cabin.is_inside(player.global_position):
				rp = Vector3(player.global_position.x, Cabin.WALL_TOP + 1.2, player.global_position.z)
			SoundBank.play_at(scene, "roof_steps", rp, 0.0)
		"flicker":
			for lamp in get_tree().get_nodes_in_group("lamp"):
				lamp.call("flicker", _rng.randf_range(1.5, 4.0))
		"radio":
			for r in get_tree().get_nodes_in_group("radio"):
				if not r.is_on:
					r.call("set_on", true, true)
		"signal":
			SoundBank.play_at(scene, "signal", _random_forest_point(15.0, 25.0) + Vector3(0, 2, 0), 2.0)
			for i in 3:
				EventBus.camera_glitch.emit(i, 3.0)
			for lamp in get_tree().get_nodes_in_group("lamp"):
				lamp.call("flicker", 2.5)
		"knock_door":
			# Klopfen an der Haustür – aber auf der Kamera ist niemand zu sehen.
			SoundBank.play_at(scene, "knock", Vector3(-3.0, 1.4, 4.75), 4.0, _rng.randf_range(0.9, 1.0))
		"rattle":
			var door := scene.get_node_or_null("Cabin/FrontDoor")
			if door:
				door.call("rattle")
		"music_box":
			# Der Manipulator lockt: eine Spieluhr irgendwo im dunklen Wald (GDD 9.3)
			SoundBank.play_at(scene, "music_box", _random_forest_point(20.0, 30.0) + Vector3(0, 1, 0), 0.0)
		"handprint":
			var windows := get_tree().get_nodes_in_group("entry_point").filter(func(e: Node) -> bool: return e is CabinWindow)
			if not windows.is_empty():
				windows[_rng.randi() % windows.size()].call("add_handprint")
		"photo":
			for ph in get_tree().get_nodes_in_group("family_photo"):
				if ph.rotation_degrees.x > -40.0:
					ph.rotation_degrees.x = -82.0
					SoundBank.play_at(scene, "picture_fall", ph.global_position, 0.0)
		"outage":
			if PowerManager.has_power():
				PowerManager.trigger_outage()
				if player:
					SoundBank.play_at(scene, "bang", Vector3(4.6, 1.0, -3.8), -4.0, 0.6)
		"creature":
			_spawn_creature(scene)
		"sighting":
			_sighting(scene, player)
		"forest_sighting":
			_appeared_tonight = true
			Apparition.spawn(scene, "forest")
			CreatureSounds.play_phrase(scene, "breath", _random_forest_point(14.0, 20.0) + Vector3(0, 1.2, 0), -4.0, _rng.randf_range(3.0, 5.0), 30.0)
		"seeker":
			Seeker.spawn_for(scene, _seeker_target(player))
		"scurrier":
			# der Huscher kommt ans Haus – auch wenn man gerade nicht daheim ist (dann findet er vielleicht eine offene Tür)
			if get_tree().get_nodes_in_group("scurrier").is_empty():
				Scurrier.spawn(scene)
				note_activity("scurrier")
		"mauler":
			# Er ist jetzt draußen unterwegs – sobald du hinausgehst, jagt er dich
			mauler_until = TimeManager.get_total_hours() + config.mauler_window_hours
		"camp":
			var camps := get_tree().get_nodes_in_group("tent_camp").filter(func(c: Node) -> bool: return c.call("occupied"))
			if not camps.is_empty():
				camps[0].call("camp_event", "")
			elif far_from_home():
				_play_phantom_steps(scene)
		_ when type.begins_with("camp:"):
			var camps2 := get_tree().get_nodes_in_group("tent_camp").filter(func(c: Node) -> bool: return c.call("occupied"))
			if not camps2.is_empty():
				camps2[0].call("camp_event", type.substr(5))
			elif far_from_home():
				_play_phantom_steps(scene)
		"drone":
			if get_tree().get_nodes_in_group("drone").is_empty():
				var d := AlienDrone.new()
				d.name = "Drone"
				scene.add_child(d)
		"manipulator":
			if get_tree().get_nodes_in_group("manipulator").is_empty():
				var m := Manipulator.new()
				m.name = "Manipulator"
				scene.add_child(m)


## Hinterhalt / Alarm (Drohne, Manipulator): Kreatur greift an, nahe einer Stelle.
func spawn_ambush(at: Vector3) -> void:
	var scene := get_tree().current_scene
	if not TimeManager.is_night():
		return   # bei Tag kein Hinterhalt mehr (Drohnen-Alarm im Morgengrauen)
	# In den ersten Nächten noch keine Jagd: Sie zeigt sich nur – starrend am Waldrand.
	if TimeManager.day < config.hunt_from_night and not is_instance_valid(creature):
		Apparition.spawn(scene, "edge")
		return
	if is_instance_valid(creature):
		creature.call("_start_chase")
		return
	var c := Creature.new()
	c.name = "Creature"
	scene.add_child(c)
	creature = c
	c.call("begin", "attack")
	c.global_position = Creature._ground(at)
	c.call("_start_chase")


## Ein echter Auftritt ohne Angriff: am Fenster, wenn du drin bist – sonst am Waldrand.
func _sighting(scene: Node, player: Node3D) -> void:
	_appeared_tonight = true
	var inside := player != null and Cabin.is_inside(player.global_position)
	var a: Apparition = null
	if inside and _rng.randf() < config.sighting_window_share:
		a = Apparition.spawn(scene, "window")
	if a == null:
		a = Apparition.spawn(scene, "edge")
	if a == null:
		EventBus.camera_phantom.emit(_rng.randi_range(0, 2), _rng.randf_range(5.0, 9.0))


## Nach dem Aufstehen steht sie manchmal im Haus (nicht in den ersten Nächten, nie zweimal hintereinander).
var _last_inside_day: int = -10


func _on_woke_up() -> void:
	var scene := get_tree().current_scene
	if scene == null or TimeManager.is_night() or TimeManager.day < config.inside_from_day or TimeManager.day - _last_inside_day < config.inside_min_gap_days:
		return
	var chance := config.inside_chance_after_appearance if night_kind in ["sighting", "visit", "hunt"] else config.inside_chance_otherwise
	if _rng.randf() < chance:
		_last_inside_day = TimeManager.day
		Apparition.spawn(scene, "inside")


## Tagsüber, weit weg vom Haus: ganz selten eine Gestalt zwischen den Bäumen, die dir folgt.
func _check_forest_stalker(delta: float) -> void:
	_forest_check -= delta
	if _forest_check > 0.0:
		return
	_forest_check = 30.0
	if TimeManager.is_night() or TimeManager.day < config.forest_from_day or _forest_day_done == TimeManager.day:
		return
	var scene := get_tree().current_scene
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if scene == null or player == null or not get_tree().get_nodes_in_group("apparition").is_empty():
		return
	if Vector2(player.global_position.x, player.global_position.z).length() < config.forest_min_distance:
		return
	if _rng.randf() < config.forest_chance_per_check:
		_forest_day_done = TimeManager.day
		Apparition.spawn(scene, "forest")


# --- Selten kommt sie herein (Christian 31.12.2026) ---------------------------------------------------------
var last_intruder: int = -100   ## Nacht, in der zuletzt jemand im Haus war


func intruder_ok() -> bool:
	return config != null and current_night() >= config.intruder_from_night and current_night() - last_intruder >= config.intruder_gap \
			and SiegeNight.current == null and not peaceful()


func note_intruder() -> void:
	last_intruder = current_night()
	note_activity("creature")
	print("[ThreatDirector] Nacht %d: Sie ist im Haus" % last_intruder)


## Beim nächtlichen Prüfen (HouseGuard) stand etwas offen: Manchmal steigt sie dort leise ein, ohne Schrei und Schlag.
func quiet_intruder(entry: Node3D) -> bool:
	var pl := get_tree().get_first_node_in_group("player") as Player
	var scene := get_tree().current_scene
	if pl == null or scene == null or is_instance_valid(creature) or not intruder_ok() or not Cabin.is_inside(pl.global_position) \
			or not bool(entry.call("is_breached")) or pl.global_position.distance_to(entry.global_position) < 4.0 or _rng.randf() >= config.intruder_quiet_chance:
		return false
	var c := Creature.new()
	c.name = "Creature"
	scene.add_child(c)
	c.begin("attack")
	c.global_position = Creature._ground(entry.call("outside_point"))
	if c._player_looks_at_me():
		c.queue_free()   # nie vor den Augen erscheinen
		return false
	creature = c
	_appeared_tonight = true
	c._target_entry = entry
	c.start_inside()
	return true


func _spawn_creature(scene: Node) -> void:
	if is_instance_valid(creature):
		return
	var c := Creature.new()
	c.name = "Creature"
	scene.add_child(c)
	creature = c
	_appeared_tonight = true
	c.call("begin", "attack" if night_kind == "hunt" else "probe")


func _play_phantom_steps(scene: Node) -> void:
	# Schritte im Laub – ohne Kreatur. Der Spieler weiß nicht, ob da etwas ist.
	var start := _random_forest_point(10.0, 16.0)
	var dir := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized()
	for i in 6:
		var p := start + dir * i * 0.7
		p.y = Terrain.height_at(p.x, p.z) + 0.1
		CreatureSounds.play(scene, "step", p, -3.0, _rng.randf_range(0.9, 1.05), 40.0)
		await get_tree().create_timer(0.6).timeout
		# Szene inzwischen neu geladen (Tod, Tagesneustart)? Dann gibt es den alten Wald nicht mehr.
		if not is_instance_valid(scene) or not scene.is_inside_tree():
			return


## Wo sucht der Sucher: am Zelt, um den Spieler draußen oder an der Hütte.
func _seeker_target(player: Node3D) -> Vector3:
	if player and player.get("in_tent"):
		return (player.get("in_tent") as Node3D).global_position
	if player and far_from_home():
		return player.global_position
	return Vector3.ZERO


## Zeltnacht: ein bis drei Ereignisse zwischen jetzt und dem Morgen (einmal pro Nacht).
var _camp_planned_night: int = -1
## So oft wurde man in dieser Zeltnacht schon geweckt (höchstens camp_wake_max)
var camp_wakes: int = 0
## So oft wurde man in dieser Nacht (Haus oder Zelt) schon geweckt
var night_wakes: int = 0
var _wake_night: int = -1
var _camp_used: Array = []


func plan_camp_night(camp: Node) -> void:
	var night := current_night()
	if _camp_planned_night == night or camp == null:
		return
	_camp_planned_night = night
	var now := TimeManager.get_total_hours()
	var night_end := float(night) * 24.0 + TimeManager.config.day_start_hour
	if night_end <= now + 1.0:
		return
	var n := _rng.randi_range(config.camp_events.x, config.camp_events.y)
	# Zelt an einem Rastplatz: ruhigere Nacht
	if camp is Node3D and RestSpot.near((camp as Node3D).global_position, config.camp_rest_radius, get_tree()):
		n = maxi(1, int(round(float(n) * config.camp_rest_factor)))
	# Vorfälle aus data/threat/camp_events.json; höchstens camp_wake_max wecken den Schlafenden
	var kinds := CampEvents.plan(n, night, config.camp_wake_max, _rng)
	camp_wakes = 0
	_sync_wake_night()
	night_wakes = 0
	_camp_used = kinds.duplicate()
	var times: Array[float] = []
	for i in kinds.size():
		times.append(_rng.randf_range(now + config.camp_first_after, night_end - 0.8))
	times.sort()
	for i in kinds.size():
		_add(times[i], "camp:" + String(kinds[i]))
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["at"] < b["at"])
	n = kinds.size()
	print("[ThreatDirector] Zeltnacht: %d Ereignisse" % n)


## Ist der Spieler weit weg von der Hütte (Ausflug, Nacht im Zelt)?
const FAR_FROM_HOME := 150.0


func far_from_home() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	return p != null and Vector2(p.global_position.x, p.global_position.z).length() > FAR_FROM_HOME


## Ersatz für Ereignisse, die nur an der Hütte Sinn ergeben. "" = entfällt.
func _far_variant(type: String) -> String:
	match type:
		"scratch", "roof", "knock_door", "rattle", "breath_wall", "attic":
			return "steps" if _rng.randf() < 0.6 else "twig"
		"handprint", "photo", "flicker", "radio", "outage", "fence":
			return ""
		"creature", "sighting":
			return "forest_sighting"
	return type


func _random_forest_point(min_d: float, max_d: float) -> Vector3:
	var a := _rng.randf() * TAU
	var d := _rng.randf_range(min_d, max_d)
	var c := Vector3.ZERO
	if far_from_home():
		c = (get_tree().get_first_node_in_group("player") as Node3D).global_position
	var x := c.x + cos(a) * d
	var z := c.z + sin(a) * d
	return Vector3(x, Terrain.height_at(x, z) + 0.3, z)


func _random_wall_point() -> Vector3:
	var side := _rng.randi() % 4
	match side:
		0: return Vector3(_rng.randf_range(-5.5, 5.5), 1.2, 4.75)
		1: return Vector3(_rng.randf_range(-5.5, 5.5), 1.2, -4.75)
		2: return Vector3(-6.25, 1.2, _rng.randf_range(-4.0, 4.0))
	return Vector3(6.25, 1.2, _rng.randf_range(-4.0, 4.0))


## Lernverhalten: Zugang wurde verstärkt vorgefunden.
func remember_blocked(entry_name: String) -> void:
	blocked_memory[entry_name] = int(blocked_memory.get(entry_name, 0)) + 1


# --- Wechselbalg ------------------------------------------------------------------

## Stufe: 1 = nur „ein Ding zu viel“ auf dem Hof, 2 = im Haus mit deutlichem Fehler, rückt langsam,
## 3 = feine Fehler, rückt bei jedem Wegsehen, Echo-Schritte.
func changeling_stage() -> int:
	if changeling_count <= 0:
		return 1
	if changeling_count < config.changeling_subtle_after:
		return 2
	return 3


## Tagsüber geschlagen: in der nächsten Nacht kommt er sicher (und schneller).
func changeling_offended() -> void:
	changeling_offended_day = TimeManager.day
	if _planned_for_day == TimeManager.day and not events.any(func(e: Dictionary) -> bool: return e["type"] == "changeling" and not e["done"]):
		var start := float(TimeManager.day - 1) * 24.0 + TimeManager.config.night_start_hour
		_add(start + _rng.randf_range(1.0, 3.0), "changeling")


func _spawn_changeling(scene: Node, player: Player) -> void:
	if far_from_home() or player == null:
		return   # draußen im Zelt: eigene Zeltnacht-Vorfälle
	var stage := changeling_stage()
	var night := current_night()
	changeling_count += 1
	_changeling_tonight = true
	_activity_tonight = true
	if not _kinds_tonight.has("changeling"):
		_kinds_tonight.append("changeling")
	var offended := changeling_offended_day == night
	if stage == 1:
		var yard := Changeling.spots("yard")
		Changeling.spawn_spot(scene, yard[_rng.randi() % yard.size()], {"mode": "yard", "vanish_when_unseen": true})
		return
	var inside := Cabin.is_inside(player.global_position)
	var pool: Array = Changeling.spots("house" if inside else "yard")
	pool.shuffle()
	var n := config.changeling_multi if Story.shaft_open_day >= 0 else 1
	for i in mini(n, pool.size()):
		var sp: Dictionary = pool[i]
		var at := Vector3(float(sp["pos"][0]), player.global_position.y, float(sp["pos"][1]))
		if at.distance_to(player.global_position) < 3.0 and pool.size() > n:
			continue
		Changeling.spawn_spot(scene, sp, {"mode": "night", "subtle": stage >= 3, "approach": true,
			"fast": stage >= 3 or offended, "echo": stage >= 3,
			"can_grab": stage >= 3 and night >= config.changeling_abduct_from_night})
	print("[Changeling] Nacht %d, Stufe %d, %d Stück" % [night, stage, mini(n, pool.size())])


## Nachts wach (nicht im Bett/Zelt eingeschlafen): ab und zu kommt er von selbst, einmal pro Nacht.
var _changeling_awake_t := 0.0


func _check_changeling_awake(delta: float) -> void:
	_changeling_awake_t -= delta
	if _changeling_awake_t > 0.0:
		return
	_changeling_awake_t = config.changeling_awake_check
	if not changeling_awake_possible():
		return
	if _rng.randf() < config.changeling_awake_chance:
		var scene := get_tree().current_scene
		_spawn_changeling(scene, get_tree().get_first_node_in_group("player") as Player)


## Kann er gerade kommen, weil man wach ist? (auch für Tests)
func changeling_awake_possible() -> bool:
	if not GameState.in_game() or GameState.dead or not TimeManager.is_night() or EventBus.sleeping:
		return false
	if Story.phase < config.changeling_from_phase or night_kind == "siege" or _changeling_tonight:
		return false
	if calm_night(current_night()) or far_from_home():
		return false
	return get_tree().get_nodes_in_group("changeling").is_empty()


## Tagsüber: harmlos maskiert als zweite Bank oder falscher Wegweiser – und er folgt dir zum nächsten Ort.
func _check_changeling_day(delta: float) -> void:
	_changeling_day_check -= delta
	if _changeling_day_check > 0.0:
		return
	_changeling_day_check = 15.0
	if TimeManager.is_night() or Story.phase < config.changeling_from_phase or not GameState.in_game():
		return
	var scene := get_tree().current_scene
	var player := get_tree().get_first_node_in_group("player") as Player
	if scene == null or player == null:
		return
	if _changeling_day_rolled != TimeManager.day:
		_changeling_day_rolled = TimeManager.day
		_changeling_day_wanted = _rng.randf() < config.changeling_day_chance
	if not _changeling_day_wanted:
		return
	var ch := _day_changeling as Changeling if is_instance_valid(_day_changeling) else null
	if ch:
		# Folgen: gesehen und weit hinter dir? Dann steht er beim nächsten Ort wieder da.
		if ch.was_seen and ch.dist() > config.changeling_day_distance.y and not ch.is_seen():
			ch.queue_free()
			ch = null
		else:
			return
	var spot := changeling_day_spot(player.global_position, _rng)
	if spot.is_empty():
		return
	_day_changeling = Changeling.spawn(scene, String(spot["disguise"]), spot["pos"], {"mode": "day", "subtle": _rng.randf() < 0.5})
	(_day_changeling as Changeling).face_dir(spot["face"])


## Ort für die Tagestarnung: neben einer Wanderbank (zweite Bank) oder einem Wegweiser (falsches Schild),
## in changeling_day_distance vom Spieler und nicht gerade in seinem Blick.
func changeling_day_spot(at: Vector3, rng: RandomNumberGenerator) -> Dictionary:
	var cands: Array = []
	for b: Vector3 in WorldTrails.benches:
		# genau neben der echten, fast in derselben Flucht – so fällt der Unterschied der Maße auf (Christian 26.12.)
		var by := Basis(Vector3.UP, float(WorldTrails.bench_yaw.get(b, 0.0)))
		cands.append({"disguise": "bench", "pos": b + by * Vector3(2.15, 0, 0.12), "face": by * Vector3(0, 0, 1)})
	for sg: Dictionary in WorldMap.data().get("signs", []):
		var p := Vector3(float(sg["pos"][0]), 0, float(sg["pos"][1]))
		cands.append({"disguise": "signpost", "pos": p + Vector3(1.2, 0, 0.8), "face": at - p})
	for r in get_tree().get_nodes_in_group("rest_spot"):
		var bt := (r as RestSpot).bench_transform()
		cands.append({"disguise": "bench", "pos": bt * Vector3(1.75, 0, -0.1), "face": bt.basis.z})
	cands.shuffle()
	var player := get_tree().get_first_node_in_group("player") as Player
	for c: Dictionary in cands:
		var p: Vector3 = c["pos"]
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d < config.changeling_day_distance.x or d > config.changeling_day_distance.y:
			continue
		if player:
			var to := p - player.camera.global_position
			to.y = 0.0
			var f := -player.camera.global_transform.basis.z
			f.y = 0.0
			if f.normalized().dot(to.normalized()) > 0.6:
				continue
		p.y = Terrain.height_at(p.x, p.z)
		c["pos"] = p
		return c
	return {}


## Druck nach der Nachtart: ruhige Nächte laden auf, Auftritte entladen (Christian 23.11.)
func _update_menace() -> void:
	match night_kind:
		"quiet", "hints":
			menace = minf(menace + _rng.randf_range(config.menace_rise.x, config.menace_rise.y), 1.0)
		"sighting":
			menace = maxf(menace - config.menace_drop_sighting, 0.0)
		_:
			menace = maxf(menace - config.menace_drop_visit, 0.0)


## Morgengrauen: Kreatur, Zerfleischer und Sucher, die noch da sind, verschwinden im Teleporterblitz.
func dawn_vanish() -> void:
	if not is_inside_tree() or TimeManager.is_night():
		return
	for g in ["creature", "mauler", "seeker", "manipulator", "scurrier"]:
		for n in get_tree().get_nodes_in_group(g):
			if not (n is Node3D) or n.is_queued_for_deletion():
				continue
			var at: Vector3 = n.global_position + Vector3(0, 1.4, 0)
			# Kreatur und Sucher gehen ohne Blitz (29.12.): fort, sobald man nicht hinsieht
			if g in ["creature", "seeker"]:
				if n.has_method("_leave_gone"):
					n.call("_leave_gone")
				continue
			Apparition.flash(n.get_parent(), at, true)
			n.queue_free()



# --- Belagerung, aber man ist weit weg (Christian 09.12.) --------------------------------------------------

var _siege_started_day: int = -1
var _siege_pack_day: int = -1
var _siege_away_left: float = -1.0   ## Sekunden bis die Meute losgeht (-1 = läuft nicht)


func _start_siege_night() -> void:
	var scene := get_tree().current_scene
	if scene == null or SiegeNight.current != null:
		return
	var s := SiegeNight.new()
	s.cfg = config
	s.index = siege_count
	s.end_total = float(_planned_for_day) * 24.0 + config.siege_end_hour
	scene.add_child(s)


func _siege_away_warn() -> void:
	if _siege_away_left >= 0.0 or _siege_pack_day == _planned_for_day:
		return
	_siege_away_left = config.siege_away_grace
	EventBus.notify(String(siege_briefing().get("away_warning", "")).replace("%d", str(int(config.siege_away_grace))), 8.0)
	SoundBank.play_ui(self, "sting_dusk", 0.0, 0.8)
	EventBus.fear_spike.emit(0.8)


## Läuft in der Belagerungsnacht: weit weg → Warnung + Frist → Meute. Wer heimkommt, für den beginnt die normale Belagerung.
func _check_siege_away(delta: float) -> void:
	if not siege_tonight() or _siege_started_day != _planned_for_day or not GameState.in_game():
		_siege_away_left = -1.0
		return
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or GameState.dead:
		return
	var far := far_from_home()
	if _siege_away_left >= 0.0:
		if not far:
			# noch rechtzeitig zurück: die Belagerung beginnt ganz normal
			_siege_away_left = -1.0
			_start_siege_night()
			return
		_siege_away_left -= delta
		if _siege_away_left <= 0.0:
			_siege_away_left = -1.0
			_siege_pack_day = _planned_for_day
			Mauler.spawn_pack(get_tree().current_scene, player.global_position, config.siege_away_maulers, config.siege_away_speed)
			EventBus.notify(String(siege_briefing().get("away_pack", "")), 6.0)
			EventBus.fear_spike.emit(1.0)
		return
	if far and _siege_pack_day != _planned_for_day:
		# mitten in der Belagerung weggelaufen
		_siege_away_warn()
	elif _siege_pack_day == _planned_for_day and not far and SiegeNight.current == null and Cabin.is_inside(player.global_position):
		# vor der Meute heimgerettet: drinnen geht die Belagerung weiter
		EventBus.notify(String(siege_briefing().get("away_home", "")), 6.0)
		_start_siege_night()
