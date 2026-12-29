class_name NatureAmbience
extends Node
## Lebendige Natur: Vögel am Tag, Grillen und Frösche in der Nacht (im Spätherbst still, ambience.json season_insects).
## Käuze, Hirsche, Raben, Specht und Glocken spielt ForestVoices.
## Ist etwas Fremdes in der Nähe, verstummen die Tiere (GDD 3.6 / 9.6) –
## Stille ist hier ein Warnsignal.

const CREATURE_SILENCE_RADIUS := 32.0

var _crickets: AudioStreamPlayer
var _birds: AudioStreamPlayer
var _silence: float = 0.0  ## 0 = normal, 1 = völlige Stille
var _forced_silence_until: float = 0.0
var _t: float = 0.0
var _rng := RandomNumberGenerator.new()
var _brook: AudioStreamPlayer3D
var _frogs: AudioStreamPlayer3D
var _dread: AudioStreamPlayer
var _dread_until := -1.0
var _dread_level := 0.0


func _ready() -> void:
	name = "NatureAmbience"
	add_to_group("nature_ambience")
	_rng.randomize()
	_crickets = _loop("crickets")
	_birds = _loop("birds")
	# Bach und Frösche: ein Klang wandert am Bach entlang mit, immer auf Höhe des Spielers
	if SoundBank.has_recording("brook"):
		_brook = _loop3d("brook", 6.0, 60.0)
	if SoundBank.has_recording("frogs"):
		_frogs = _loop3d("frogs", 8.0, 80.0)
	# bedrückende Stille: dunkler Klangteppich, wenn etwas Fremdes nah ist oder das Tal sich verändert
	if SoundBank.has_recording("silence"):
		_dread = _loop("silence")
	TimeManager.phase_changed.connect(_on_phase_changed)


func _loop(id: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = SoundBank.get_sound(id)
	p.volume_db = -80.0
	add_child(p)
	p.play()
	return p


func _loop3d(id: String, unit: float, max_d: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = SoundBank.get_sound(id)
	p.unit_size = unit
	p.max_distance = max_d
	p.volume_db = -80.0
	add_child(p)
	p.play()
	return p


## Dämmerung und Morgengrauen bekommen einen eigenen Klang-Akzent.
func _on_phase_changed(is_night: bool) -> void:
	SoundBank.play_ui(self, "sting_dusk" if is_night else "sting_dawn", -6.0)


## 0 = normal, 1 = völlige Stille (für ForestVoices)
func silence_level() -> float:
	return _silence


## Für Ereignisse: Die Tiere verstummen für einige Sekunden.
## dread = mit dem tiefen Brummton („etwas ist da“). Rascheln im Gebüsch lässt nur die Vögel verstummen,
## damit offen bleibt, ob es der Wind war.
func silence_for(seconds: float, dread: bool = true) -> void:
	_forced_silence_until = maxf(_forced_silence_until, _t + seconds)
	if dread:
		_dread_until = maxf(_dread_until, _t + seconds)


func _process(delta: float) -> void:
	_t += delta
	var night := TimeManager.is_night()
	var hour := TimeManager.hour
	var dawn_dusk := hour > 6.5 and hour < 8.5 or hour > 15.5 and hour < 17.5
	var player := get_tree().get_first_node_in_group("player") as Node3D
	var indoor := player != null and (Cabin.is_inside(player.global_position) or Shed.is_inside(player.global_position))

	var target_silence := 0.0
	var creature: Node3D = ThreatDirector.creature if is_instance_valid(ThreatDirector.creature) else null
	if is_instance_valid(creature) and player and creature.global_position.distance_to(player.global_position) < CREATURE_SILENCE_RADIUS:
		target_silence = 1.0
	if _t < _forced_silence_until:
		target_silence = 1.0
	_silence = move_toward(_silence, target_silence, delta * (0.5 if target_silence > _silence else 0.08))

	var indoor_db := -10.0 if indoor else 0.0
	# Spätherbst/Winter: keine Grillen, keine Frösche, Vogelgesang nur leise (ambience.json)
	var amb := ForestVoices.cfg()
	var insects := bool(amb.get("season_insects", true))
	var cricket_vol := (1.0 if night else (0.4 if dawn_dusk else 0.0)) * (1.0 - _silence) * (1.0 if insects else 0.0)
	var bird_vol := (0.0 if night else (0.5 if dawn_dusk else 1.0)) * (1.0 - _silence)
	_crickets.volume_db = linear_to_db(maxf(cricket_vol, 0.0001)) - 8.0 + indoor_db
	# Terraforming: Tiere verlassen das Tal – erst leiser, ab Stufe 3 fast verstummt
	var st := WorldState.stage()
	var fauna_db := 0.0 if st == 0 else (-7.0 if st < 3 else -22.0)
	fauna_db -= 26.0 * HushedValley.level()
	_crickets.volume_db += fauna_db
	_birds.volume_db = linear_to_db(maxf(bird_vol, 0.0001)) - 18.0 + indoor_db + fauna_db + float(amb.get("winter_birds", {}).get("birds_db", 0.0))

	if player:
		var pz := clampf(player.global_position.z, -100.0, 100.0)
		var sx := Terrain.stream_x_at(pz)
		var at := Vector3(sx, Terrain.stream_bed_height(pz) + 0.3, pz)
		if _brook:
			_brook.global_position = at
			_brook.volume_db = -13.0 + indoor_db
		if _frogs:
			_frogs.global_position = at + Vector3(2.0, 0, 6.0)
			var frog_vol := (1.0 if night and insects else 0.0) * (1.0 - _silence)
			_frogs.volume_db = linear_to_db(maxf(frog_vol, 0.0001)) - 10.0 + indoor_db + fauna_db
	if _dread:
		# Brummton nur, wenn wirklich etwas da ist (Kreatur in der Nähe oder ein Ereignis mit Brummen);
		# die Talverwandlung legt ihn nur nachts leise darunter, tagsüber nie
		var target_dread := 0.0
		if target_silence > 0.5 and (_t < _dread_until or is_instance_valid(creature) and player \
				and creature.global_position.distance_to(player.global_position) < CREATURE_SILENCE_RADIUS):
			target_dread = 1.0
		if night and st > 0:
			target_dread = maxf(target_dread, 0.08 + 0.06 * st)
		_dread_level = move_toward(_dread_level, target_dread, delta * (0.5 if target_dread > _dread_level else 0.12))
		_dread.volume_db = linear_to_db(maxf(_dread_level, 0.0001)) - 10.0
