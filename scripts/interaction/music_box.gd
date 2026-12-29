class_name MusicBox
extends Interactable
## Bens Spieluhr im Kinderzimmer (auf der Spielzeugkiste). Sonst: aufziehen = spielt einmal ihr Lied.
## In der Belagerungsnacht (SiegeNight, Aufgabe "music"): Ihr Lied vertreibt, was ins Kinderzimmer gekrochen ist. Einmal aufziehen
## reicht für ein Lied; danach ist sie still, bis wieder etwas kommt (Christian 29.12.).

var _player: AudioStreamPlayer3D
var _crank: Node3D
var _siege := false
var _wind := 0.0


func _ready() -> void:
	add_to_group("music_box")
	# Christians Spieluhr-Modell (11.12.): Deckel offen, Tänzerin, Aufziehschlüssel an der rechten Seite (+x)
	var m := Node3D.new()
	m.name = "Model"
	m.scale = Vector3.ONE * (0.17 / VehicleModel.size("music_box").x)
	add_child(m)
	VehicleModel.build(m, "music_box", false)
	_crank = Node3D.new()   # dreht sich beim Aufziehen (der Schlüssel steckt im Modell)
	_crank.position = Vector3(0.085, 0.04, 0)
	add_child(_crank)
	var body := Area3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.3, 0.25, 0.25)
	cs.shape = sh
	cs.position = Vector3(0, 0.08, 0)
	body.add_child(cs)
	add_child(body)
	_player = AudioStreamPlayer3D.new()
	_player.stream = SoundBank.get_sound("music_box")
	_player.volume_db = -4.0
	_player.unit_size = 3.0
	add_child(_player)
	_player.finished.connect(func() -> void:
		if _siege and _wind > 0.0:
			_player.play())


func get_prompt(_p: Node) -> String:
	if _siege:
		if SiegeNight.current and SiegeNight.current.guest_in and _wind <= 0.0:
			return "Bens Spieluhr  [E] aufziehen – das Lied vertreibt es" if Tasks.flags.has("siege_music_known") else "Bens Spieluhr  [E] schnell aufziehen!"
		return "Bens Spieluhr spielt" if _wind > 0.0 else "Bens Spieluhr  [E] aufziehen"
	if _player.playing:
		return "Bens Spieluhr spielt  [E] anhalten"
	return "Bens Spieluhr  [E] aufziehen"


func interact(_p: Node) -> void:
	# Läuft sie schon (z. B. von allein in der Nacht), hält E sie erst an – sonst spielte sie doppelt
	if not _siege and _player.playing:
		_player.stop()
		SoundBank.play_at(get_parent(), "switch", global_position, -12.0, 1.2)
		return
	var tw := create_tween()
	tw.tween_property(_crank, "rotation:x", _crank.rotation.x + TAU * 2.0, 0.8)
	SoundBank.play_at(get_parent(), "switch", global_position, -12.0, 1.6)
	if _siege and SiegeNight.current:
		SiegeNight.current.wind_music_box()
	if not _player.playing:
		_player.pitch_scale = 1.0
		_player.play()


## Vorkommnis: Die Spieluhr spielt von allein, etwas langsamer.
func play_ghost() -> void:
	if _siege or _player.playing:
		return
	_player.pitch_scale = 0.94
	_player.play()


func is_playing() -> bool:
	return _player.playing


func start_siege() -> void:
	_siege = true
	_wind = 0.0
	_player.stop()


func end_siege() -> void:
	_siege = false
	_player.stop()


func set_wind(w: float) -> void:
	_wind = w
	# läuft langsam ab: tiefer, leiser, langsamer
	_player.pitch_scale = lerpf(0.7, 1.0, clampf(w * 3.0, 0.0, 1.0))
	_player.volume_db = lerpf(-14.0, -2.0, clampf(w * 3.0, 0.0, 1.0))
	if w <= 0.0 and _player.playing:
		_player.stop()
	elif w > 0.0 and not _player.playing and _siege:
		_player.play()
	if w > 0.0:
		_crank.rotation.x += 0.02
