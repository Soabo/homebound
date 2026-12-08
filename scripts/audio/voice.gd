class_name Voice
extends RefCounted
## Gesprochene Sätze (Christian 08.12.: er vertont Ilse und Wendt auf Bairisch mit einer KI).
## Liegt assets/audio/voice/<id>.ogg (oder .mp3/.wav) vor, wird der Satz abgespielt – sonst bleibt es beim Text.
##   radio = über Funk (Bandpass, leichtes Knistern, Rauschen darunter) – Ilse, Wendts Funkspruch
##   note  = Stimme beim Lesen eines Zettels (trocken, leicht gedämpft) – Wendts Meldungen
##   plain = ohne Effekt (Abspann)
## Notizen: Datei „note_<notiz-id>“ spielt beim ersten Fund und über ▶ auf dem Tablet.

const DIR := "res://assets/audio/voice/"
const BUS_RADIO := "VoiceRadio"
const BUS_NOTE := "VoiceNote"

static var _player: AudioStreamPlayer
static var _noise: AudioStreamPlayer


static func path(id: String) -> String:
	for ext in [".ogg", ".mp3", ".wav"]:
		if ResourceLoader.exists(DIR + id + ext):
			return DIR + id + ext
	return ""


static func has(id: String) -> bool:
	return path(id) != ""


static func is_playing() -> bool:
	return _player != null and is_instance_valid(_player) and _player.playing


## Spielt den Satz ab (falls vorhanden). Ein laufender Satz wird abgelöst. Rückgabe: Länge in Sekunden (0 = nichts).
static func say(id: String, kind: String = "radio") -> float:
	var p := path(id)
	if p == "":
		return 0.0
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return 0.0
	_ensure_buses()
	if _player == null or not is_instance_valid(_player):
		_player = AudioStreamPlayer.new()
		_player.name = "VoicePlayer"
		tree.root.add_child(_player)
		_noise = AudioStreamPlayer.new()
		_noise.name = "VoiceNoise"
		tree.root.add_child(_noise)
	var stream := load(p) as AudioStream
	_player.stop()
	_player.stream = stream
	_player.bus = BUS_RADIO if kind == "radio" else (BUS_NOTE if kind == "note" else "Master")
	_player.volume_db = 2.0 if kind == "radio" else 0.0
	_player.play()
	# leises Funkrauschen unter Ilse
	_noise.stop()
	if kind == "radio":
		var st := SoundBank.get_sound("static")
		if st:
			_noise.stream = st
			_noise.volume_db = -24.0
			_noise.bus = BUS_RADIO
			_noise.play()
			var len := stream.get_length() if stream else 3.0
			tree.create_timer(len + 0.4).timeout.connect(func() -> void:
				if is_instance_valid(_noise):
					_noise.stop())
	return stream.get_length() if stream else 0.0


static func stop() -> void:
	if _player and is_instance_valid(_player):
		_player.stop()
	if _noise and is_instance_valid(_noise):
		_noise.stop()


## Effekt-Busse einmal anlegen: Funk = schmaler Frequenzbereich + etwas Verzerrung, Zettel = leicht dumpf + kleiner Raum.
static func _ensure_buses() -> void:
	if AudioServer.get_bus_index(BUS_RADIO) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, BUS_RADIO)
		AudioServer.set_bus_send(i, "Master")
		var hp := AudioEffectHighPassFilter.new()
		hp.cutoff_hz = 380.0
		AudioServer.add_bus_effect(i, hp)
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 3200.0
		AudioServer.add_bus_effect(i, lp)
		var dist := AudioEffectDistortion.new()
		dist.mode = AudioEffectDistortion.MODE_OVERDRIVE
		dist.drive = 0.25
		dist.post_gain = -3.0
		AudioServer.add_bus_effect(i, dist)
	if AudioServer.get_bus_index(BUS_NOTE) < 0:
		AudioServer.add_bus()
		var j := AudioServer.bus_count - 1
		AudioServer.set_bus_name(j, BUS_NOTE)
		AudioServer.set_bus_send(j, "Master")
		var lp2 := AudioEffectLowPassFilter.new()
		lp2.cutoff_hz = 6500.0
		AudioServer.add_bus_effect(j, lp2)
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.25
		rv.wet = 0.12
		rv.dry = 0.95
		AudioServer.add_bus_effect(j, rv)
