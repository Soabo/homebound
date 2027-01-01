class_name Radio
extends Interactable
## Altes Batterieradio auf dem Schreibtisch. Läuft auch ohne Strom –
## und schaltet sich manchmal nachts von selbst ein (GDD 13.2, Phase 5).
## Phase 7: An der Werkbank wird es zum improvisierten Analysegerät umgebaut; später
## kommt daneben das fremde Analysegerät von der Absturzstelle (GDD 12.5).
## Der Knoten steht dort, wo das Radio steht (Vorderseite = lokale -x-Achse); anchor = Versatz (meist 0).

@export var anchor: Vector3 = Vector3.ZERO

var is_on: bool = false
var _player3d: AudioStreamPlayer3D
var _dial: StandardMaterial3D
var _tier_shown: int = 0
var _tier1: Node3D
var _tier2: Node3D
var _alien_glow: StandardMaterial3D
var _meter_needle: Node3D
var _t: float = 0.0
var _hint_given: bool = false
## Radio-Nachrichten (data/radio/radio.json): jeden Tag eine neue. Grüne Leuchte = noch nicht gehört.
const DATA_PATH := "res://data/radio/radio.json"
var _data: Dictionary = {}
var heard_day: int = 0
## Meldungen zum Spielfortschritt (radio.json „events“), die schon gespielt wurden
var heard_events: Array = []
var _msg_key := ""
var _song := ""                  ## Lied zur heutigen Ansage (Advent), sonst leer
var _led: StandardMaterial3D
var _led_light: OmniLight3D
var _was_new: bool = false
var _play_id: int = 0


func _ready() -> void:
	add_to_group("radio")
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.4, 0.25, 0.3)
	cs.shape = shape
	cs.position = anchor + Vector3(0, 0.1, 0)
	body.add_child(cs)
	add_child(body)
	_data = DataDB.load_json(DATA_PATH)
	add_to_group("persistent")
	# kleine grüne Leuchte: neue Nachricht
	_led = BuildKit.emissive_mat(Color(0.3, 1.0, 0.35), 0.0)
	BuildKit.sphere(self, 0.008, anchor + Vector3(-0.158, 0.135, 0.07), _led, Vector3.ONE, 8)
	_led_light = OmniLight3D.new()
	_led_light.light_color = Color(0.35, 1.0, 0.4)
	_led_light.omni_range = 0.7
	_led_light.light_energy = 0.0
	# Schatten an: sonst scheint das Grün durch die Wand bis zum Ofen nebenan (Christian 24.11.)
	_led_light.shadow_enabled = true
	_led_light.visible = false
	_led_light.position = anchor + Vector3(-0.2, 0.135, 0.07)
	add_child(_led_light)
	# Leuchten der Anzeige: liegt additiv über dem Display des Modells, aus = unsichtbar
	_dial = BuildKit.emissive_mat(Color(1.0, 0.7, 0.3), 0.0)
	_dial.albedo_color = Color.BLACK
	_dial.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_dial.roughness = 1.0
	_dial.metallic_specular = 0.0
	BuildKit.box(self, Vector3(0.003, 0.018, 0.055), anchor + Vector3(-0.15, 0.136, -0.018), _dial, false)
	_player3d = AudioStreamPlayer3D.new()
	_player3d.stream = SoundBank.get_sound("radio")
	_player3d.position = anchor + Vector3(0, 0.1, 0)
	_player3d.unit_size = 2.5
	_player3d.max_distance = 18.0
	_player3d.volume_db = -6.0
	add_child(_player3d)
	Research.changed.connect(_update_tier)
	_update_tier()
	# Fassung für W-17 seitlich am umgebauten Gerät
	var slot := W17Slot.new()
	slot.name = "W17Slot"
	# Christian 17.12.: W-17 sitzt mittig in der Öffnung oben im Messgerät
	slot.position = anchor + ANALYZER_POS + Vector3(0.008, ANALYZER_WIDTH / 0.30 * 0.049, -0.008)
	add_child(slot)
	GameState.restore(self)


func get_prompt(_player: Node) -> String:
	if Inventory.count("alien_analyzer") > 0 and Research.tier < 1:
		return "[E] Fremdes Analysegerät hier aufstellen"
	var new_msg := "  – neue Nachricht" if has_new_message() else ""
	return "[E] Funkgerät %s%s" % ["ausschalten" if is_on else "einschalten", new_msg]


## Hinweis am Analysegerät (eigenes Ziel `AnalyzerControl`, Christian 17.12.).
func analyzer_prompt() -> String:
	if Inventory.count("alien_analyzer") > 0 and Research.tier < 2:
		return "[E] Fremdes Analysegerät hier aufstellen"
	if Research.tier < 1:
		return ""
	var status := ""
	if Research.slot != "":
		status = "  (%s: %d%%)" % [Research.analysis(Research.slot).get("name", ""), int(Research.progress_of(Research.slot) * 100.0)]
	return "[E] %s%s" % [Research.device_name(), status]


func analyzer_interact() -> void:
	if Inventory.count("alien_analyzer") > 0 and Research.tier < 2:
		_install_alien()
		return
	if Research.tier >= 1:
		get_tree().call_group("research_menu", "open_station")


func _install_alien() -> void:
	Inventory.remove("alien_analyzer", 1)
	Research.set_tier(2)
	SoundBank.play_at(self, "signal", to_global(anchor), -2.0, 1.2)
	EventBus.notify("Das fremde Gerät summt auf – doppelt so schnell und ohne Strom. Lesen kann es ihre Funde aber auch nur über W-17 in der Fassung.", 4.5)


## Funkgerät: E = an/aus (seit 17.12. auch mit Analysegerät; das hat sein eigenes Ziel). Steht noch keins da und man trägt
## das fremde Gerät, stellt E es auf.
func interact(_player: Node) -> void:
	if Inventory.count("alien_analyzer") > 0 and Research.tier < 2 and (Research.tier < 1 or _analyzer == null):
		_install_alien()
		return
	set_on(not is_on)


## Analysegerät mittig auf dem Funktisch rechts neben dem Funkgerät (lokal: -x = zum Raum, +z = nach rechts)
const ANALYZER_POS := Vector3(-0.13, 0.0, 0.57)
const ANALYZER_WIDTH := 0.30
var _analyzer: AnalyzerControl


## Gerätestufe sichtbar machen: Kabel und Messgerät (umgebaut), fremdes Gerät daneben.
func _update_tier() -> void:
	if Research.tier == _tier_shown:
		return
	_tier_shown = Research.tier
	if Research.tier >= 1 and _tier1 == null:
		_tier1 = Node3D.new()
		add_child(_tier1)
		var case_mat := BuildKit.tex_mat("metal", 0.2, Color(1.1, 1.1, 1.05), 0.4)
		var wire := BuildKit.color_mat(Color(0.7, 0.15, 0.1), 0.6)
		var wire2 := BuildKit.color_mat(Color(0.1, 0.1, 0.1), 0.6)
		var a := anchor
		# Messgerät mit Zeiger, Klemmschale für Funde, Kabel zum Radio
		# Messgerät = Christians Modell (11.12., Teil des „Analysegeräts“), Bedienfeld nach vorn
		var dev := Node3D.new()
		dev.name = "AnalyzerBox"
		dev.position = a + ANALYZER_POS
		dev.rotation_degrees.y = -90.0   # Bedienfeld zum Raum wie das Funkgerät
		dev.scale = Vector3.ONE * (ANALYZER_WIDTH / VehicleModel.size("analyzer_box").x)
		_tier1.add_child(dev)
		VehicleModel.build(dev, "analyzer_box", false)
		_meter_needle = Node3D.new()   # (der Zeiger steckt jetzt im Modell; Knoten bleibt für die Bewegung)
		_tier1.add_child(_meter_needle)
		BuildKit.cylinder(_tier1, 0.07, 0.015, a + Vector3(-0.33, 0.008, 0.12), case_mat, false, Vector3.ZERO, 0.06, 12)
		for k in 3:
			# Kabel vom Funkgerät hinüber zum Messgerät
			BuildKit.box(_tier1, Vector3(0.006, 0.006, 0.16), a + Vector3(-0.06 - k * 0.025, 0.004, 0.36), wire if k == 0 else wire2, false, Vector3(0, k * 8 - 8, 0))
		BuildKit.box(_tier1, Vector3(0.05, 0.03, 0.03), a + Vector3(-0.42, 0.015, 0.12), BuildKit.color_mat(Color(0.2, 0.3, 0.6)), false)
		# Eigenes Ziel fürs Anpeilen (Christian 17.12.)
		_analyzer = AnalyzerControl.new()
		_analyzer.name = "AnalyzerControl"
		_analyzer.radio = self
		_analyzer.position = a + ANALYZER_POS
		_tier1.add_child(_analyzer)
		var ab := StaticBody3D.new()
		var acs := CollisionShape3D.new()
		var ash := BoxShape3D.new()
		ash.size = Vector3(0.33, 0.15, ANALYZER_WIDTH)
		acs.shape = ash
		acs.position = Vector3(0, 0.075, 0)
		ab.add_child(acs)
		_analyzer.add_child(ab)
		# Christian 17.12.: blaue Funken, solange das Analysegerät arbeitet (nur Stufe 1 sichtbar; Stufe 2 hat eigene)
		var sparks := ResearchSparks.new()
		sparks.name = "AnalyzerSparks"
		sparks.station = "device"
		sparks.position = a + ANALYZER_POS + Vector3(0, 0.16, 0)
		_tier1.add_child(sparks)
		PlaceKit.limit_small(_tier1)   # Bildrate: Kleinkram nur aus der Nähe (wie die übrige Hütte)
	if Research.tier >= 2 and _tier2 == null:
		_tier2 = Node3D.new()
		add_child(_tier2)
		CrashSite.build_analyzer_model(_tier2, anchor + Vector3(-0.1, 0.0, 0.93), 0.7)   # Christian 26.11.: weg von der Wand
		_alien_glow = CrashSite.glow_material()
		var sparks2 := ResearchSparks.new()
		sparks2.name = "AnalyzerSparks2"
		sparks2.station = "device"
		sparks2.position = anchor + Vector3(-0.1, 0.25, 0.93)
		_tier2.add_child(sparks2)
		PlaceKit.limit_small(_tier2)


func _process(delta: float) -> void:
	_t += delta
	# Neue Nachricht: grüne Leuchte blitzt zweimal kurz, dann Pause; dazwischen glimmt sie nach.
	# Ein schwacher grüner Schein fällt auf Tisch und Wand, die Skala pulsiert leise mit.
	if has_new_message():
		var ph := fmod(_t, 1.8)
		var flash := 1.0 if (ph < 0.12 or (ph > 0.3 and ph < 0.42)) else 0.0
		var after := maxf(0.0, 1.0 - (ph - 0.42) / 0.8) * 0.35 if ph > 0.42 else 0.0
		var glow := maxf(flash, after)
		_led.emission_energy_multiplier = 0.3 + glow * 7.0
		_led_light.light_energy = glow * 0.35
		_led_light.visible = glow > 0.01
		if not _player3d.playing:
			_dial.emission_energy_multiplier = 0.25 + (sin(_t * 2.2) * 0.5 + 0.5) * 0.6
		_was_new = true
	else:
		_led.emission_energy_multiplier = 0.0
		_led_light.light_energy = 0.0
		_led_light.visible = false
		if _was_new and not _player3d.playing:
			_dial.emission_energy_multiplier = 0.0
		_was_new = false
	if _meter_needle:
		var active := Research.slot != "" and not Research.done.has(Research.slot) and Research.has_power_for_analysis()
		_meter_needle.rotation.z = (sin(_t * 7.0) * 0.25 + 0.3) if active else -0.6


## Gibt es heute eine Nachricht, die noch niemand gehört hat?
func has_new_message() -> bool:
	return heard_day < TimeManager.day or _pending_event() != {}


## Erste noch nicht gespielte Fortschritts-Meldung, deren Bedingungen erfüllt sind (sonst {}).
func _pending_event() -> Dictionary:
	for e in _data.get("events", []):
		if heard_events.has(String(e.get("id", ""))):
			continue
		var ok := true
		for c in e.get("when", []):
			if not Story.condition(String(c)):
				ok = false
				break
		if ok:
			return e
	return {}


## Die Nachricht des heutigen Tages (Absturz-Hinweis, solange die Absturzstelle unbekannt ist).
func message_for_today() -> String:
	var d := TimeManager.day
	_song = ""
	# Fortschritts-Meldung hat Vorrang (einmalig)
	var ev := _pending_event()
	if not ev.is_empty():
		_msg_key = String(ev["id"])
		return String(ev.get("text", ""))
	var days: Dictionary = _data.get("days", {})
	var hint := d <= 3 and not Research.seen.has("metal_fragment") and _data.has("crash_hint") and not CrashNight.due()
	_msg_key = "day_%d" % d
	if hint and (d == 1 or not days.has(str(d))):
		_msg_key = "crash_hint"
		return String(_data["crash_hint"])
	# Advent (Christian 20.12.): an diesen Tagen kommt eine Ansage dazu, danach ein Lied
	var adv: Dictionary = (_data.get("advent", {}) as Dictionary).get(str(d), {})
	_song = String(adv.get("song", ""))
	var adv_text := ("  " + String(adv["text"])) if adv.has("text") else ""
	if days.has(str(d)):
		return String(days[str(d)]) + adv_text + (("  Dann wieder: " + String(_data["crash_hint"])) if hint else "")
	if adv_text != "":
		_msg_key = "advent_%d" % d
		return adv_text.strip_edges()
	# danach je Story-Phase eine eigene Liste
	var by_phase: Dictionary = _data.get("later_by_phase", {})
	var later: Array = by_phase.get(str(clampi(Story.phase, 1, 5)), _data.get("later", []))
	if later.is_empty():
		return ""
	var i := (d - days.size() - 1) % later.size()
	_msg_key = "later_%d_%d" % [Story.phase, i]
	return String(later[i])


## Nachtfetzen: Grundliste + je erreichter Phase mehr (night_by_phase).
func _night_lines() -> Array:
	var out: Array = (_data.get("night", []) as Array).duplicate()
	var by_phase: Dictionary = _data.get("night_by_phase", {})
	for k in by_phase.keys():
		if Story.phase >= int(k):
			out.append_array(by_phase[k])
	return out


## Einschalten: Nachricht des Tages (oder bei Nacht ein unheimlicher Fetzen), nach ~20 s blendet es aus.
## night_event = das Radio schaltet sich nachts von selbst ein.
func set_on(v: bool, night_event: bool = false) -> void:
	is_on = v
	_play_id += 1
	_dial.emission_energy_multiplier = 2.5 if v else 0.0
	if v:
		_voice_len = 0.0
		_player3d.volume_db = -6.0
		# jedes Mal eine andere Aufnahme (nie zweimal dieselbe hintereinander)
		_player3d.stream = SoundBank.get_sound("radio")
		_player3d.play()
		if night_event:
			var night := _night_lines()
			if not night.is_empty():
				var n := randi() % night.size()
				EventBus.notify(String(night[n]), 6.0)
				_voice_len = Voice.say("radio_night_%d" % n, "radio")
		else:
			var was_new := has_new_message()
			var msg := message_for_today()
			if msg != "":
				var again := "" if was_new else "(Wiederholung) "
				var voice := "radio_" + _msg_key
				if _msg_key.begins_with("ev_"):
					if not heard_events.has(_msg_key):
						heard_events.append(_msg_key)
					Tasks.flag("heard_" + _msg_key)   # z. B. Hinweise zum Schellenbalg
					for e in _data.get("events", []):
						if String(e.get("id", "")) == _msg_key and e.has("voice"):
							voice = String(e["voice"])   # eigener Dateiname (radio_perchten_1, ilse_perchten …)
				_voice_len = Voice.say(voice, "radio")   # vertont, falls Christian eine Aufnahme liefert
				EventBus.notify("Am Funkgerät: " + again + msg, 8.0)
				message_until_msec = Time.get_ticks_msec() + int(float(_data.get("play_seconds", 20.0)) * 1000.0)
				if not _msg_key.begins_with("ev_"):   # nach einer Fortschritts-Meldung bleibt die Tagesnachricht neu
					heard_day = TimeManager.day
					Tasks.flag("radio_day_%d" % TimeManager.day)   # z. B. Bauplan Wasserfilter nach der Wasser-Warnung (Tag 7)
				if msg == String(_data.get("crash_hint", "")):
					_hint_given = true
		# Christian 14.12.: Kommt eine echte Ansage, schweigt das allgemeine Funkrauschen.
		if _voice_len > 0.0:
			_player3d.stop()
		elif _song != "" and not night_event and SoundBank.has_recording(_song):
			# Weihnachtslied nach der Ansage (ohne Sprachaufnahme läuft es gleich unter dem Text)
			var st := SoundBank.get_sound(_song)
			_player3d.stream = st
			_player3d.volume_db = -3.0
			_player3d.play()
			_voice_len = minf(st.get_length(), float(_data.get("song_seconds", 40.0)))
			Tasks.flag("radio_carol")
		_fade_out_later(_play_id)
	else:
		_player3d.stop()
		Voice.stop()
	SoundBank.play_at(self, "switch", to_global(anchor), -6.0, 0.7)


## Bis wann gerade eine Nachricht läuft (für das Diktiergerät: Funkspruch mitschneiden).
static var message_until_msec: int = -1


## Länge der gerade gesprochenen Ansage (0 = keine Aufnahme, dann läuft das Funkrauschen).
var _voice_len: float = 0.0


func _fade_out_later(id: int) -> void:
	await get_tree().create_timer(maxf(float(_data.get("play_seconds", 20.0)), _voice_len + 0.5)).timeout
	if id != _play_id or not is_on:
		return
	var tw := create_tween()
	tw.tween_property(_player3d, "volume_db", -40.0, float(_data.get("fade_seconds", 4.0)))
	await tw.finished
	if id == _play_id and is_on:
		is_on = false
		_player3d.stop()
		_dial.emission_energy_multiplier = 0.0


func persist_key() -> String:
	return str(get_path())


func get_state() -> Dictionary:
	return {"heard_day": heard_day, "hint": _hint_given, "events": heard_events.duplicate()}


func set_state(st: Dictionary) -> void:
	heard_day = int(st.get("heard_day", 0))
	_hint_given = bool(st.get("hint", false))
	heard_events = (st.get("events", []) as Array).duplicate()
