extends Node
## Musik-Regisseur (Autoload „Music“). Christian liefert die Stücke per KI nach (Liste: data/audio/music.json).
## Fehlt eine Datei unter assets/audio/music/<id>.ogg, bleibt es still – das Spiel funktioniert ohne Musik.
## Wahl der Ebene (jede Sekunde): Vorgabe (Menü/Intro/Abspann) > Belagerung > unter der Erde > Jagd > Gefahr > Nacht > Tag.

const DIR := "res://assets/audio/music/"

var cfg: Dictionary = {}
var current: String = ""          ## gerade gewählte Ebene ("" = Stille)
var override: String = ""         ## von außen gesetzt (menu, intro, credits)
var _players: Dictionary = {}     ## id -> AudioStreamPlayer
var _t: float = 0.0
var _day_next: float = 0.0        ## Tagesmusik: nächste Gelegenheit (Sekunden Laufzeit)
var _day_on: bool = false
var _last_stinger: float = -999.0
var _clock: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var f := FileAccess.open("res://data/audio/music.json", FileAccess.READ)
	if f:
		cfg = JSON.parse_string(f.get_as_text())
	EventBus.fear_spike.connect(_on_spike)


static func path(id: String) -> String:
	for ext in [".ogg", ".mp3", ".wav"]:
		if ResourceLoader.exists(DIR + id + ext):
			return DIR + id + ext
	return ""


func has_track(id: String) -> bool:
	return path(id) != ""


## Menü, Intro, Abspann setzen ihre Musik selbst; "" = wieder automatisch.
func set_override(id: String) -> void:
	override = id
	_apply(choose())


func _process(delta: float) -> void:
	_clock += delta
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	_apply(choose())


## Welche Ebene jetzt passt (ohne Rücksicht darauf, ob die Datei da ist).
func choose() -> String:
	if override != "":
		return override
	var p := get_tree().get_first_node_in_group("player") if get_tree() else null
	if p == null:
		return ""
	if SiegeNight.current != null and is_instance_valid(SiegeNight.current):
		return "siege"
	if (p as Node3D).global_position.y < -20.0:
		return "underground"
	var fear: float = p.fear.level if p.get("fear") != null else 0.0
	if fear >= float(cfg.get("chase_fear", 0.85)):
		return "chase"
	if fear >= float(cfg.get("danger_fear", 0.55)):
		return "danger"
	if TimeManager.is_night():
		_day_on = false
		return "night"
	return "day" if _day_wants() else ""


## Tagesmusik nur ab und zu: Stück läuft durch, dann Pause.
func _day_wants() -> bool:
	if _day_on:
		var pl: AudioStreamPlayer = _players.get("day")
		if pl and not pl.playing and current == "day":
			_day_on = false
			var pause: Array = cfg.get("day_pause", [90.0, 240.0])
			_day_next = _clock + randf_range(float(pause[0]), float(pause[1]))
		return _day_on
	if _clock >= _day_next:
		_day_next = _clock + 60.0
		_day_on = randf() < float(cfg.get("day_chance", 0.5))
	return _day_on


func _apply(id: String) -> void:
	if id == current:
		return
	var fade := float(cfg.get("fade", 3.0))
	if current != "" and _players.has(current):
		var old: AudioStreamPlayer = _players[current]
		var tw := create_tween()
		tw.tween_property(old, "volume_db", -60.0, fade)
		tw.tween_callback(old.stop)
	current = id
	if id == "" or not has_track(id):
		return
	var pl := _player(id)
	var db := float(cfg.get("tracks", {}).get(id, {}).get("db", -12.0))
	pl.volume_db = -60.0
	pl.play()
	create_tween().tween_property(pl, "volume_db", db, fade)


func _player(id: String) -> AudioStreamPlayer:
	if _players.has(id):
		return _players[id]
	var pl := AudioStreamPlayer.new()
	pl.name = "Music_" + id
	var s := load(path(id)) as AudioStream
	var loop := bool(cfg.get("tracks", {}).get(id, {}).get("loop", true)) and id != "day"
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = loop
	elif s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = loop
	pl.stream = s
	add_child(pl)
	_players[id] = pl
	return pl


## Kurzer Schreck-Akzent bei starken Schreckmomenten.
func _on_spike(amount: float) -> void:
	if amount < float(cfg.get("stinger_from", 0.6)) or _clock - _last_stinger < float(cfg.get("stinger_gap", 25.0)):
		return
	var ids: Array = (cfg.get("stingers", []) as Array).filter(func(x: String) -> bool: return has_track(x))
	if ids.is_empty():
		return
	_last_stinger = _clock
	var pl := AudioStreamPlayer.new()
	pl.stream = load(path(String(ids.pick_random())))
	pl.volume_db = -6.0
	add_child(pl)
	pl.play()
	pl.finished.connect(pl.queue_free)
