class_name SoundBank
extends RefCounted
## Geräusche des Spiels. Gibt es zu einer ID echte Aufnahmen (assets/audio/sfx/<id>_NN.ogg,
## aufbereitet mit tools/audio/sfx.py), wird zufällig eine davon gespielt. Sonst erzeugt der Code
## einen Ersatzklang (WAV), der einmal berechnet und dann wiederverwendet wird.

const RATE := 22050
const SFX_DIR := "res://assets/audio/sfx"
## Klangflächen, die endlos wiederholt werden
const LOOP_IDS := ["generator", "radio", "crickets", "birds", "frogs", "brook", "wind", "gusts", "silence",
		"drip", "monitor_hum", "fire", "static", "rain", "rain_roof", "rustle_loop", "changeling_drag", "changeling_drag_forest", "changeling_pull",
		"mauler_steps", "seeker_hum", "seeker_steps", "drone_hover", "organism_pulse", "perchta_bells", "perchta_steps",
		"manipulator_presence", "mauler_growl_idle", "organism_breath", "bee_hum", "heli_loop", "scurrier_brush"]
## Lautstärke-Ausgleich der Aufnahmen (dB) – feinjustiert nach Gehör
const GAIN := {"knock": 0.0, "door_open": -6.0, "door_close": -4.0, "door_lock": -4.0, "rattle": -2.0,
		"floor_creak": -4.0, "light_buzz": -8.0, "pickup": -4.0, "place": -2.0, "menu_click": -6.0, "backpack": -4.0,
		"camera_switch": -12.0, "light_switch": -4.0, "clatter": -2.0, "twig": 2.0, "owl": -2.0, "music_box": -2.0,
		"sting_creature": -4.0, "sting_dawn": -8.0, "sting_dusk": -8.0, "faucet": -18.0, "workbench": -4.0, "collect_metal": -9.0}

static var _cache: Dictionary = {}
static var _recorded: Dictionary = {}
static var _last: Dictionary = {}


## Alle Aufnahmen zu einer ID (leer = keine, dann Ersatzklang).
## Klänge, für die es schon passende Aufnahmen an anderer Stelle gibt (Ordner/Dateianfang)
const ALIAS := {"heartbeat": "res://assets/audio/player/heartbeat", "creature_breath": "res://assets/audio/creature/breath",
		"step_grass": "res://assets/audio/steps/grass/walk", "step_wood": "res://assets/audio/steps/wood/walk",
		"step_soil": "res://assets/audio/steps/soil/walk", "step_creature": "res://assets/audio/creature/step"}


static func recorded(id: String) -> Array:
	if _recorded.has(id):
		return _recorded[id]
	var list: Array = []
	for i in range(1, 25):
		var path := "%s/%s_%02d.ogg" % [SFX_DIR, id, i]
		if not ResourceLoader.exists(path) and ALIAS.has(id):
			path = "%s_%02d.ogg" % [ALIAS[id], i]
		if not ResourceLoader.exists(path):
			break
		var st := load(path) as AudioStream
		if id in LOOP_IDS and st is AudioStreamOggVorbis:
			st = st.duplicate()
			(st as AudioStreamOggVorbis).loop = true
		list.append(st)
	_recorded[id] = list
	return list


static func has_recording(id: String) -> bool:
	return not recorded(id).is_empty()


## Ein Klang zur ID: echte Aufnahme (zufällige Variante, nie zweimal dieselbe hintereinander) oder Ersatzklang.
static func get_sound(id: String) -> AudioStream:
	var list := recorded(id)
	if not list.is_empty():
		var idx := randi() % list.size()
		if list.size() > 1 and idx == int(_last.get(id, -1)):
			idx = (idx + 1 + randi() % (list.size() - 1)) % list.size()
		_last[id] = idx
		return list[idx]
	return get_generated(id)


## Immer der per Code erzeugte Klang (z. B. für das Summen der Drohne).
static func get_generated(id: String) -> AudioStreamWAV:
	if _cache.has(id):
		return _cache[id]
	var s: PackedFloat32Array
	var loop := false
	match id:
		"knock", "thud": s = _knock()
		"door_break", "fence_break": s = _bang()
		"plank_break", "chop": s = _wood_crack()
		"door_open", "door_close", "door_lock", "light_switch", "menu_click", "camera_switch", "motion_click": s = _click()
		"place", "workbench", "collect_metal", "collect_stone": s = _hammer()
		"backpack": s = _click(0.6)
		"bang", "trap_snap": s = _bang()
		"glass_crack": s = _glass(0.25, 0.4)
		"glass_break": s = _glass(0.9, 1.0)
		"wood_crack": s = _wood_crack()
		"hammer": s = _hammer()
		"step_wood": s = _step(0.06, 0.25, 900.0)
		"step_grass": s = _step(0.09, 0.6, 2600.0)
		"step_creature": s = _step(0.14, 0.45, 1500.0)
		"twig": s = _twig()
		"generator":
			s = _generator()
			loop = true
		"static":
			s = _static()
			loop = true
		"creature_breath": s = _breath()
		"creature_shriek": s = _shriek()
		"switch": s = _click()
		"pickup": s = _click(0.6)
		"heartbeat": s = _heartbeat()
		"hurt": s = _hurt()
		"crickets":
			s = _crickets()
			loop = true
		"birds":
			s = _birds()
			loop = true
		"owl": s = _owl()
		"church_bell": s = _bell(5.5, 1.0, false)
		"sunken_bell": s = _bell(7.0, 0.62, true)
		"owl_kuwitt": s = _kuwitt()
		"owl_boreal": s = _boreal()
		"deer_bark": s = _deer_bark()
		"crow": s = _crow()
		"woodpecker": s = _woodpecker()
		"wild_hunt": s = _wild_hunt()
		"scratch": s = _scratch()
		"roof_steps": s = _roof_steps()
		"rattle": s = _rattle()
		"signal": s = _signal()
		"music_box": s = _music_box()
		"radio":
			s = _radio()
			loop = true
		"clatter": s = _clatter()
		"rustle":
			s = _rustle()
			loop = true
		"rain":
			s = _rain(false)
			loop = true
		"rain_roof":
			s = _rain(true)
			loop = true
		"thunder": s = _thunder()
		# Wechselbalg (Ersatz, bis Christians Aufnahmen da sind)
		"changeling_drag", "changeling_drag_forest":
			s = _cl_drag(id == "changeling_drag_forest")
			loop = true
		"changeling_pull":
			s = _cl_drag(true, 0.5)
			loop = true
		"changeling_joints": s = _cl_joints()
		"changeling_breath": s = _cl_breath()
		"changeling_sit": s = _cl_sit()
		"changeling_unfold": s = _cl_unfold()
		"changeling_shriek": s = _cl_shriek()
		_: s = PackedFloat32Array([0.0])
	var wav := _to_wav(s, loop)
	_cache[id] = wav
	return wav


## Spielt einen Klang an einer Position in der Welt ab.
## Bei echten Aufnahmen wird die Tonhöhe nur leicht verändert (die Werte waren für die Ersatzklänge gedacht).
## unit = Entfernung, bis zu der es voll laut ist (größer = trägt weiter, z. B. Rufe aus dem Wald).
static func play_at(parent: Node, id: String, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0, unit: float = 4.0) -> void:
	if has_recording(id):
		play_stream_at(parent, get_sound(id), pos, volume_db + float(GAIN.get(id, 0.0)), clampf(pitch, 0.9, 1.1), unit)
	else:
		play_stream_at(parent, get_sound(id), pos, volume_db, pitch, unit)


## Mehrere Hammerschläge hintereinander (Bretter annageln), leicht unregelmäßig.
static func hammer_series(parent: Node, pos: Vector3, hits: int = 4) -> void:
	var t := 0.0
	for i in hits:
		var pitch := randf_range(0.9, 1.12)
		var vol := -2.0 + randf_range(-2.0, 1.0)
		if i == 0:
			play_at(parent, "hammer", pos, vol, pitch)
		else:
			parent.get_tree().create_timer(t).timeout.connect(func() -> void:
				if is_instance_valid(parent) and parent.is_inside_tree():
					play_at(parent, "hammer", pos, vol, pitch))
		t += randf_range(0.28, 0.45)


## Wie play_at, aber mit einer fertigen Tondatei (z. B. echte Aufnahmen).
static func play_stream_at(parent: Node, stream: AudioStream, pos: Vector3, volume_db: float = 0.0, pitch: float = 1.0, unit: float = 4.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.unit_size = unit
	p.max_distance = 60.0 if unit <= 4.0 else 90.0
	p.attenuation_filter_cutoff_hz = 6000.0
	parent.add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)
	# Klangflächen (Schleifen) an einer Stelle nur kurz anspielen, sonst laufen sie endlos
	var loops := (stream is AudioStreamWAV and (stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED) \
			or (stream is AudioStreamOggVorbis and (stream as AudioStreamOggVorbis).loop)
	if loops:
		# direkt an den Spieler gebunden: ist er schon weg (Szene neu geladen), passiert einfach nichts
		p.get_tree().create_timer(1.2).timeout.connect(p.queue_free)


## Spielt eine echte Aufnahme, falls vorhanden (für eigene Gegner-Stimmen). false = keine Aufnahme da,
## dann spielt der Aufrufer seinen bisherigen Ersatzklang.
static func play_rec(parent: Node, id: String, pos: Vector3, volume_db: float = 0.0, max_distance: float = 60.0) -> bool:
	if parent == null or not has_recording(id):
		return false
	var p := AudioStreamPlayer3D.new()
	p.stream = get_sound(id)
	p.volume_db = volume_db + float(GAIN.get(id, 0.0))
	p.pitch_scale = randf_range(0.95, 1.05)
	p.unit_size = 4.0
	p.max_distance = max_distance
	p.attenuation_filter_cutoff_hz = 6000.0
	parent.add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)
	return true


## Hängt eine Klangschleife (z. B. Schritte, Summen) an einen Gegner – sie wandert mit ihm.
## null = keine Aufnahme da. Lautstärke steuert der Gegner selbst (`loop_level`).
static func attach_loop(owner: Node3D, id: String, volume_db: float = 0.0, max_distance: float = 40.0,
		height: float = 1.0) -> AudioStreamPlayer3D:
	if not has_recording(id):
		return null
	var p := AudioStreamPlayer3D.new()
	p.name = "Loop_" + id
	p.stream = get_sound(id)
	p.volume_db = volume_db + float(GAIN.get(id, 0.0))
	p.set_meta("base_db", p.volume_db)
	p.unit_size = 4.0
	p.max_distance = max_distance
	p.attenuation_filter_cutoff_hz = 6000.0
	p.position = Vector3(0, height, 0)
	owner.add_child(p)
	p.play(randf() * 4.0)
	return p


## Lautstärke einer angehängten Schleife weich nachführen (level 0..1; 0 = stumm).
static func loop_level(p: AudioStreamPlayer3D, level: float, delta: float, speed: float = 4.0) -> void:
	if p == null:
		return
	var cur := float(p.get_meta("level", 0.0))
	cur = move_toward(cur, clampf(level, 0.0, 1.0), delta * speed)
	p.set_meta("level", cur)
	p.volume_db = float(p.get_meta("base_db", 0.0)) + linear_to_db(maxf(cur, 0.0001))
	p.stream_paused = cur < 0.01


## Spielt einen Klang ohne Position (z. B. Herzschlag, Benutzeroberfläche).
static func play_ui(parent: Node, id: String, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = get_sound(id)
	p.volume_db = volume_db
	p.pitch_scale = pitch
	if has_recording(id):
		p.volume_db += float(GAIN.get(id, 0.0))
		p.pitch_scale = clampf(pitch, 0.9, 1.1)
	parent.add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	# Christian 23.11.: Schleifen (z. B. Rauschen) nie endlos laufen lassen – nur kurz anspielen und ausblenden
	if _is_loop(p.stream):
		_cut_loop(p, 1.2)


## Ist der Klang eine Schleife (würde ohne Stopp endlos laufen)?
static func _is_loop(stream: AudioStream) -> bool:
	return (stream is AudioStreamWAV and (stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED) \
			or (stream is AudioStreamOggVorbis and (stream as AudioStreamOggVorbis).loop)


## Eine kurz angespielte Schleife nach `seconds` ausblenden und entfernen.
static func _cut_loop(p: Node, seconds: float) -> void:
	var tw := p.create_tween()
	tw.tween_interval(maxf(seconds - 0.3, 0.0))
	tw.tween_property(p, "volume_db", -60.0, 0.3)
	tw.tween_callback(p.queue_free)


# --- Klang-Rezepte ------------------------------------------------------

## Laubrascheln: gefiltertes Rauschen in unregelmäßigen Stößen, dazwischen kleine Knackser (Schleife, 3 s).
static func _rustle() -> PackedFloat32Array:
	var b := _buf(3.0)
	var r := RandomNumberGenerator.new()
	r.seed = 404
	var lp := 0.0
	var hp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var n := r.randf() * 2.0 - 1.0
		lp += (n - lp) * 0.35
		hp = lp - hp * 0.2
		var env := 0.35 + 0.65 * pow(absf(sin(t * 5.3) * sin(t * 2.1 + 1.0)), 1.5)
		b[i] = hp * env * 0.55
		if r.randf() < 0.0006:
			for k in 60:
				if i + k < b.size():
					b[i + k] += (r.randf() * 2.0 - 1.0) * 0.5 * exp(-k * 0.08)
	# weiche Naht am Schleifenende
	for k in 600:
		var f := float(k) / 600.0
		b[k] *= f
		b[b.size() - 1 - k] *= f
	return b


## Regen: dichtes Rauschen mit vielen kleinen Tropfen (auf dem Dach dumpfer und mit Prasseln). Schleife, 4 s.
static func _rain(roof: bool) -> PackedFloat32Array:
	var b := _buf(8.6)
	var r := RandomNumberGenerator.new()
	r.seed = 909 if roof else 808
	var lp := 0.0
	var k := 0.12 if roof else 0.45
	for i in b.size():
		var n := r.randf() * 2.0 - 1.0
		lp += (n - lp) * k
		b[i] = lp * (0.5 if roof else 0.32)
		if r.randf() < (0.004 if roof else 0.002):
			var f := r.randf_range(1800.0, 4200.0) * (0.5 if roof else 1.0)
			for j in 180:
				if i + j < b.size():
					b[i + j] += sin(TAU * f * float(j) / RATE) * 0.25 * exp(-j * 0.04)
	# nahtlos: das Ende wird in den Anfang überblendet (vorher: Ausblenden an beiden Enden = hörbare Lücke)
	return _seamless(b, int(0.6 * RATE))


## Schleife ohne Lücke: die letzten n Werte werden über den Anfang geblendet und abgeschnitten.
static func _seamless(b: PackedFloat32Array, n: int) -> PackedFloat32Array:
	var size := b.size() - n
	var out := b.slice(0, size)
	for j in n:
		var f := float(j) / float(n)
		out[j] = b[j] * sqrt(f) + b[size + j] * sqrt(1.0 - f)
	return out


## Donner: tiefes, rollendes Grollen mit einem Krachen am Anfang (6 s).
static func _thunder() -> PackedFloat32Array:
	var b := _buf(6.0)
	var r := RandomNumberGenerator.new()
	r.seed = 1212
	var lp := 0.0
	var lp2 := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var n := r.randf() * 2.0 - 1.0
		lp += (n - lp) * 0.04
		lp2 += (lp - lp2) * 0.08
		var crack := exp(-t * 9.0) * (r.randf() * 2.0 - 1.0) * 0.6
		var roll := lp2 * 6.0 * (exp(-t * 0.55) * (0.6 + 0.4 * sin(t * 3.1) * sin(t * 1.3)))
		b[i] = clampf(roll + crack, -1.0, 1.0)
	return b


static func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


static func _knock() -> PackedFloat32Array:
	# Drei dumpfe Schläge auf Holz
	var b := _buf(1.1)
	var r := RandomNumberGenerator.new()
	r.seed = 1
	for hit in 3:
		var start := int((0.05 + hit * 0.32) * RATE)
		var lp := 0.0
		for i in int(0.25 * RATE):
			var t := float(i) / RATE
			var env := exp(-t * 28.0)
			var tone := sin(TAU * 95.0 * t) * 0.8 + sin(TAU * 190.0 * t) * 0.3
			lp += ((r.randf() * 2.0 - 1.0) - lp) * 0.15
			b[start + i] += (tone + lp * 1.5) * env * 0.9
	return b


static func _bang() -> PackedFloat32Array:
	var b := _buf(0.6)
	var r := RandomNumberGenerator.new()
	r.seed = 2
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var env := exp(-t * 14.0)
		lp += ((r.randf() * 2.0 - 1.0) - lp) * 0.25
		b[i] = (sin(TAU * 70.0 * t) * 0.9 + lp * 1.6) * env
	return b


static func _glass(strength: float, length: float) -> PackedFloat32Array:
	var b := _buf(length)
	var r := RandomNumberGenerator.new()
	r.seed = int(strength * 100)
	var prev := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var env := exp(-t * (9.0 / strength))
		var n := r.randf() * 2.0 - 1.0
		var hp := n - prev
		prev = n
		var ring := sin(TAU * (2400.0 + r.randf() * 30.0) * t) * 0.25 + sin(TAU * 3700.0 * t) * 0.15
		b[i] = (hp * 0.6 + ring) * env * strength
	# Nachrieselnde Splitter
	for k in int(18 * strength):
		var start := int(r.randf_range(0.05, length * 0.85) * RATE)
		for i in 300:
			if start + i < b.size():
				b[start + i] += (r.randf() * 2.0 - 1.0) * exp(-float(i) / 60.0) * 0.4
	return b


static func _wood_crack() -> PackedFloat32Array:
	var b := _buf(0.5)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in b.size():
		var t := float(i) / RATE
		var env := exp(-t * 10.0)
		var crackle := (r.randf() * 2.0 - 1.0) if r.randf() < 0.35 else 0.0
		b[i] = (crackle * 0.9 + sin(TAU * 140.0 * t) * 0.4) * env
	return b


static func _hammer() -> PackedFloat32Array:
	var b := _buf(0.9)
	for hit in 3:
		var start := int((0.05 + hit * 0.28) * RATE)
		for i in int(0.12 * RATE):
			var t := float(i) / RATE
			b[start + i] += (sin(TAU * 1800.0 * t) * 0.4 + sin(TAU * 240.0 * t) * 0.6) * exp(-t * 45.0)
	return b


static func _step(length: float, noise_amt: float, cutoff: float) -> PackedFloat32Array:
	var b := _buf(length)
	var r := RandomNumberGenerator.new()
	r.seed = int(cutoff)
	var lp := 0.0
	var k := clampf(cutoff / RATE * 6.0, 0.02, 0.9)
	for i in b.size():
		var t := float(i) / RATE
		var env := sin(PI * t / length) * exp(-t * 12.0)
		lp += ((r.randf() * 2.0 - 1.0) - lp) * k
		b[i] = (lp * noise_amt * 2.0 + sin(TAU * 80.0 * t) * 0.3) * env
	return b


static func _twig() -> PackedFloat32Array:
	var b := _buf(0.25)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in b.size():
		var t := float(i) / RATE
		var c := (r.randf() * 2.0 - 1.0) if (r.randf() < 0.5 and t < 0.03) or (t > 0.06 and t < 0.08) else 0.0
		b[i] = c * exp(-t * 20.0)
	return b


static func _generator() -> PackedFloat32Array:
	# Nahtlos wiederholbares Motorbrummen (Länge = ganze Zahl an Perioden)
	var b := _buf(1.0)
	for i in b.size():
		var t := float(i) / RATE
		var s := sin(TAU * 30.0 * t) * 0.5 + sin(TAU * 60.0 * t) * 0.3 + sin(TAU * 90.0 * t) * 0.15
		var chug := 0.7 + 0.3 * sin(TAU * 6.0 * t)
		b[i] = s * chug * 0.6
	return b


static func _static() -> PackedFloat32Array:
	var b := _buf(1.0)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var lp := 0.0
	for i in b.size():
		lp += ((r.randf() * 2.0 - 1.0) - lp) * 0.6
		b[i] = lp * 0.25
	return b


static func _breath() -> PackedFloat32Array:
	# Tiefes, ungleichmäßiges Ein- und Ausatmen mit schwebendem Brummen
	var b := _buf(2.6)
	var r := RandomNumberGenerator.new()
	r.seed = 6
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var env := pow(sin(PI * fmod(t, 1.3) / 1.3), 2.0)
		lp += ((r.randf() * 2.0 - 1.0) - lp) * 0.05
		var hum := sin(TAU * (55.0 + sin(t * 7.0) * 4.0) * t) * 0.25
		b[i] = (lp * 2.5 + hum) * env * 0.8
	return b


static func _shriek() -> PackedFloat32Array:
	var b := _buf(1.4)
	var r := RandomNumberGenerator.new()
	r.seed = 8
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := 520.0 + sin(t * 30.0) * 90.0 + t * 380.0
		phase += TAU * f / RATE
		var env := minf(t * 8.0, 1.0) * exp(-t * 1.6)
		var rough := 1.0 + (r.randf() - 0.5) * 0.6
		b[i] = (sin(phase) * 0.5 + sin(phase * 1.5) * 0.3 + sin(phase * 2.01) * 0.2) * env * rough * 0.7
	return b


static func _click(pitch: float = 1.0) -> PackedFloat32Array:
	var b := _buf(0.06)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = sin(TAU * 1600.0 * pitch * t) * exp(-t * 120.0) * 0.6
	return b


static func _heartbeat() -> PackedFloat32Array:
	var b := _buf(0.9)
	for beat in 2:
		var start := int((0.02 + beat * 0.22) * RATE)
		for i in int(0.18 * RATE):
			var t := float(i) / RATE
			b[start + i] += sin(TAU * 52.0 * t) * exp(-t * 22.0) * (1.0 if beat == 0 else 0.7)
	return b


static func _hurt() -> PackedFloat32Array:
	var b := _buf(0.5)
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += ((r.randf() * 2.0 - 1.0) - lp) * 0.3
		b[i] = (sin(TAU * 110.0 * t) * 0.6 + lp) * exp(-t * 7.0)
	return b


## Grillenzirpen (nahtlose Schleife)
static func _crickets() -> PackedFloat32Array:
	var b := _buf(2.0)
	var r := RandomNumberGenerator.new()
	r.seed = 21
	for c in 5:
		var f := r.randf_range(4200.0, 5600.0)
		var rate := r.randf_range(13.0, 19.0)
		var off := r.randf()
		var vol := r.randf_range(0.04, 0.09)
		for i in b.size():
			var t := float(i) / RATE
			var chirp := fmod(t * rate + off, 1.0)
			var env := 1.0 if chirp < 0.35 else 0.0
			var burst := 1.0 if fmod(t + off * 2.0, 1.0) < 0.6 else 0.0
			b[i] += sin(TAU * f * t) * env * burst * vol
	return b


## Vogelgezwitscher am Tag (Schleife)
static func _birds() -> PackedFloat32Array:
	var b := _buf(5.0)
	var r := RandomNumberGenerator.new()
	r.seed = 33
	for k in 14:
		var start := r.randf_range(0.0, 4.6)
		var base := r.randf_range(2200.0, 4200.0)
		var notes := r.randi_range(2, 5)
		var vol := r.randf_range(0.05, 0.12)
		for n in notes:
			var ns := int((start + n * 0.09) * RATE)
			var phase := 0.0
			for i in int(0.07 * RATE):
				if ns + i >= b.size():
					break
				var t := float(i) / RATE
				var f := base + sin(t * 90.0) * 400.0 + (n % 2) * 300.0
				phase += TAU * f / RATE
				b[ns + i] += sin(phase) * sin(PI * t / 0.07) * vol
	return b


static func _owl() -> PackedFloat32Array:
	var b := _buf(1.8)
	for hoot in 3:
		var start := int((0.05 + hoot * (0.5 if hoot < 2 else 0.4)) * RATE)
		var len := 0.42 if hoot != 1 else 0.25
		for i in int(len * RATE):
			var t := float(i) / RATE
			var f := 380.0 - t * 60.0
			b[start + i] += sin(TAU * f * t) * sin(PI * t / len) * 0.5
	return b


## Glockenschlag: unharmonische Teiltöne (wie eine echte Glocke), langer Nachhall. muffled = unter Wasser (dumpf, schwebend).
static func _bell(seconds: float, base_scale: float, muffled: bool) -> PackedFloat32Array:
	var b := _buf(seconds)
	var base := 220.0 * base_scale
	var partials := [[0.5, 0.35, 0.6], [1.0, 0.5, 1.0], [1.19, 0.35, 1.4], [1.5, 0.25, 1.8], [2.0, 0.2, 2.4], [2.52, 0.12, 3.2], [3.0, 0.08, 4.0]]
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var v := 0.0
		for pr: Array in partials:
			var f: float = base * float(pr[0])
			var wob := 1.0 + (sin(t * 3.0) * 0.004 if muffled else 0.0)
			v += sin(TAU * f * wob * t) * float(pr[1]) * exp(-t * float(pr[2]) * (0.55 if muffled else 0.35))
		var strike := exp(-t * 40.0) * sin(TAU * base * 4.2 * t) * 0.3
		v += strike
		if muffled:
			lp += (v - lp) * 0.08
			v = lp * 1.6
		b[i] = clampf(v * 0.45, -1.0, 1.0)
	return b


## Waldkauz-Weibchen: scharfes „ku-witt“ (Volksglaube: der Totenvogel ruft „komm mit“)
static func _kuwitt() -> PackedFloat32Array:
	var b := _buf(0.9)
	for part in 2:
		var start := int((0.02 + part * 0.2) * RATE)
		var len := 0.14 if part == 0 else 0.3
		for i in int(len * RATE):
			var t := float(i) / RATE
			var f := (900.0 + t * 400.0) if part == 0 else (1100.0 + sin(PI * t / len) * 500.0)
			b[start + i] += sin(TAU * f * t) * sin(PI * t / len) * 0.45 + sin(TAU * f * 2.0 * t) * sin(PI * t / len) * 0.12
	return b


## Rauhfußkauz: Reihe weicher „pu-pu-pu“, leicht ansteigend
static func _boreal() -> PackedFloat32Array:
	var b := _buf(2.2)
	for k in 7:
		var start := int((0.05 + k * 0.26) * RATE)
		var len := 0.13
		for i in int(len * RATE):
			var t := float(i) / RATE
			var f := 640.0 + k * 12.0
			b[start + i] += sin(TAU * f * t) * sin(PI * t / len) * (0.3 + k * 0.03)
	return b


## Hirsch/Reh schreckt: kurzes, raues Bellen
static func _deer_bark() -> PackedFloat32Array:
	var b := _buf(0.6)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var env := minf(t / 0.02, 1.0) * exp(-t * 7.0)
		lp += ((r.randf() * 2.0 - 1.0) - lp) * 0.35
		var voice := sin(TAU * (190.0 - t * 120.0) * t) * 0.6 + sin(TAU * 380.0 * t) * 0.25
		b[i] = clampf((voice * 0.7 + lp * 0.5) * env * 0.7, -1.0, 1.0)
	return b


## Kolkrabe/Krähe: zwei, drei raue „kraa“
static func _crow() -> PackedFloat32Array:
	var b := _buf(1.6)
	var r := RandomNumberGenerator.new()
	r.seed = 88
	for k in 3:
		var start := int((0.05 + k * 0.45) * RATE)
		var len := 0.3
		var phase := 0.0
		for i in int(len * RATE):
			var t := float(i) / RATE
			var f := 520.0 - t * 180.0
			phase += f / RATE
			var saw := fmod(phase, 1.0) * 2.0 - 1.0
			var env := sin(PI * t / len)
			b[start + i] += (saw * 0.35 + (r.randf() * 2.0 - 1.0) * 0.12) * env * (1.0 - k * 0.2)
	return b


## Schwarzspecht trommelt: schnelle Folge harter Schläge, gegen Ende leiser
static func _woodpecker() -> PackedFloat32Array:
	var b := _buf(2.0)
	for k in 22:
		var start := int((0.05 + k * 0.055) * RATE)
		for i in int(0.03 * RATE):
			var t := float(i) / RATE
			b[start + i] += sin(TAU * 900.0 * t) * exp(-t * 160.0) * (0.6 - k * 0.02)
	return b


## Wilde Jagd: anschwellender Sturm, fernes Heulen (wie Hunde), ein dumpfes Horn
static func _wild_hunt() -> PackedFloat32Array:
	var b := _buf(10.0)
	var r := RandomNumberGenerator.new()
	r.seed = 1312
	var lp := 0.0
	var lp2 := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var swell := sin(PI * clampf(t / 10.0, 0.0, 1.0))
		lp += ((r.randf() * 2.0 - 1.0) - lp) * (0.04 + swell * 0.06)
		lp2 += (lp - lp2) * 0.2
		var wind := lp2 * 3.5 * swell
		var howl := 0.0
		for k in 4:
			var h0 := 1.5 + k * 1.9
			if t > h0 and t < h0 + 1.6:
				var ht := t - h0
				howl += sin(TAU * (420.0 + k * 60.0 + sin(ht * 2.0) * 120.0) * ht) * sin(PI * ht / 1.6) * 0.18
		var horn := 0.0
		if t > 4.0 and t < 6.2:
			var ht2 := t - 4.0
			horn = (sin(TAU * 146.0 * ht2) * 0.25 + sin(TAU * 292.0 * ht2) * 0.1) * sin(PI * ht2 / 2.2)
		b[i] = clampf(wind + howl + horn * 0.8, -1.0, 1.0)
	return b


## Krallen kratzen über Holz
static func _scratch() -> PackedFloat32Array:
	var b := _buf(1.6)
	var r := RandomNumberGenerator.new()
	r.seed = 41
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var stroke := fmod(t, 0.55)
		var env := sin(PI * clampf(stroke / 0.45, 0.0, 1.0)) if stroke < 0.45 else 0.0
		lp += ((r.randf() * 2.0 - 1.0) - lp) * 0.5
		var grit := 1.0 + sin(TAU * 38.0 * t) * 0.6
		b[i] = lp * env * grit * 0.5
	return b


## Knarrende Schritte auf dem Dach
static func _roof_steps() -> PackedFloat32Array:
	var b := _buf(3.2)
	var r := RandomNumberGenerator.new()
	r.seed = 52
	for st in 5:
		var start := int((0.1 + st * 0.6) * RATE)
		var lp := 0.0
		for i in int(0.35 * RATE):
			var t := float(i) / RATE
			lp += ((r.randf() * 2.0 - 1.0) - lp) * 0.08
			var creak := sin(TAU * (180.0 + sin(t * 40.0) * 30.0) * t) * 0.3 * exp(-t * 6.0)
			b[start + i] += (lp * 2.0 * exp(-t * 18.0) + creak) * 0.8
	return b


## Türklinke wird gerüttelt
static func _rattle() -> PackedFloat32Array:
	var b := _buf(1.0)
	var r := RandomNumberGenerator.new()
	r.seed = 61
	for k in 9:
		var start := int((0.04 + k * 0.1 + r.randf() * 0.03) * RATE)
		for i in int(0.05 * RATE):
			var t := float(i) / RATE
			b[start + i] += (sin(TAU * 2100.0 * t) * 0.3 + sin(TAU * 900.0 * t) * 0.3 + (r.randf() - 0.5) * 0.4) * exp(-t * 80.0)
	return b


## Fremdartiges elektronisches Signal
static func _signal() -> PackedFloat32Array:
	var b := _buf(2.4)
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var step := floorf(t * 5.0)
		var f := 1800.0 - step * 140.0 + sin(t * 70.0) * 20.0
		phase += TAU * f / RATE
		var gate := 1.0 if fmod(t * 5.0, 1.0) < 0.7 else 0.0
		b[i] = sin(phase) * gate * 0.35 * (1.0 - t / 2.6)
	return b


## Spieluhr-Melodie (leicht verstimmt) – lockt in den Wald
static func _music_box() -> PackedFloat32Array:
	var melody := [76, 74, 72, 74, 76, 76, 76, -1, 74, 74, 74, -1, 76, 79, 79, -1]
	var step := 0.42
	var b := _buf(melody.size() * step + 1.5)
	for n in melody.size():
		if melody[n] < 0:
			continue
		var f := 440.0 * pow(2.0, (float(melody[n]) - 69.0) / 12.0) * (1.0 - 0.012 * sin(n * 1.3))
		var start := int(n * step * RATE)
		for i in int(1.4 * RATE):
			if start + i >= b.size():
				break
			var t := float(i) / RATE
			var env := exp(-t * 3.5)
			b[start + i] += (sin(TAU * f * t) + sin(TAU * f * 2.0 * t) * 0.3 + sin(TAU * f * 3.01 * t) * 0.1) * env * 0.22
	return b


## Radiorauschen mit einem einzelnen, wiederkehrenden Ton
static func _radio() -> PackedFloat32Array:
	var b := _buf(2.0)
	var r := RandomNumberGenerator.new()
	r.seed = 71
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		lp += ((r.randf() * 2.0 - 1.0) - lp) * 0.35
		var tone := sin(TAU * 880.0 * t) * 0.12 if fmod(t, 1.0) < 0.12 else 0.0
		b[i] = lp * 0.22 + tone
	return b


## Etwas fällt um (kleiner Gegenstand)
static func _clatter() -> PackedFloat32Array:
	var b := _buf(0.6)
	var r := RandomNumberGenerator.new()
	r.seed = 81
	for k in 4:
		var start := int((0.0 + k * 0.08 * (1.0 + k * 0.4)) * RATE)
		for i in int(0.06 * RATE):
			var t := float(i) / RATE
			b[start + i] += (sin(TAU * 700.0 * t) * 0.5 + (r.randf() - 0.5) * 0.6) * exp(-t * 60.0) * (1.0 - k * 0.2)
	return b


static func _to_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32000.0)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


# --- Wechselbalg -------------------------------------------------------------------

## Schleifen: Holz über Holz (oder Laub), ruckelig mit kleinen Pausen – Haften und Rutschen.
static func _cl_drag(leaves: bool, speed: float = 1.0) -> PackedFloat32Array:
	var b := _buf(2.4)
	var r := RandomNumberGenerator.new()
	r.seed = 71 if leaves else 70
	var lp := 0.0
	var hp := 0.0
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		# Ruckeln: Haften und Rutschen mit unregelmäßigen Pausen
		var jerk := pow(maxf(sin(TAU * (1.7 * speed) * t + sin(t * 2.3) * 1.5), 0.0), 3.0)
		var n := r.randf() * 2.0 - 1.0
		lp += (n - lp) * (0.35 if leaves else 0.08)
		hp = n - lp
		phase += TAU * (95.0 + jerk * 60.0 + sin(t * 31.0) * 12.0) / RATE
		var grind := sin(phase) * 0.35 * jerk if not leaves else 0.0
		var body := (hp * 0.5 if leaves else lp * 2.2) * (0.25 + jerk)
		var crackle := ((r.randf() - 0.5) * (0.8 if leaves else 0.4)) if r.randf() < 0.004 * (1.0 + jerk * 3.0) else 0.0
		b[i] = (body + grind + crackle) * 0.55
	return b


## Gelenke: Knacken und Knirschen (wie gebrochene Selleriestangen).
static func _cl_joints() -> PackedFloat32Array:
	var b := _buf(0.9)
	var r := RandomNumberGenerator.new()
	r.seed = 72
	for k in 6:
		var start := int(r.randf_range(0.0, 0.75) * RATE)
		var lp := 0.0
		for i in int(0.06 * RATE):
			var t := float(i) / RATE
			lp += ((r.randf() * 2.0 - 1.0) - lp) * 0.6
			if start + i < b.size():
				b[start + i] += lp * exp(-t * 70.0) * 0.9
	return b


## Ganz leises, flaches Atmen durch die Nase.
static func _cl_breath() -> PackedFloat32Array:
	var b := _buf(3.0)
	var r := RandomNumberGenerator.new()
	r.seed = 73
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var env := pow(maxf(sin(PI * t / 1.5), 0.0), 3.0) * (1.0 if t < 1.5 else 0.7)
		lp += ((r.randf() * 2.0 - 1.0) - lp) * 0.25
		b[i] = lp * env * 0.35
	return b


## Ein alter Holzstuhl knarrt, als setze sich jemand.
static func _cl_sit() -> PackedFloat32Array:
	var b := _buf(1.1)
	var r := RandomNumberGenerator.new()
	r.seed = 74
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := 210.0 + sin(t * 9.0) * 40.0 - t * 60.0
		phase += TAU * f / RATE
		var env := minf(t * 12.0, 1.0) * exp(-t * 2.6)
		var stick := 0.6 + 0.4 * sin(TAU * 23.0 * t)
		b[i] = (sin(phase) * 0.5 + sin(phase * 2.7) * 0.2 + (r.randf() - 0.5) * 0.15) * env * stick * 0.6
	return b


## Entfalten: nasses Leder, ausgewrungen, dazu Knacken.
static func _cl_unfold() -> PackedFloat32Array:
	var b := _buf(1.3)
	var r := RandomNumberGenerator.new()
	r.seed = 75
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var squelch := pow(maxf(sin(TAU * 3.1 * t + sin(t * 11.0)), 0.0), 2.0)
		lp += ((r.randf() * 2.0 - 1.0) - lp) * 0.12
		var crack := ((r.randf() - 0.5) * 1.2) if r.randf() < 0.006 else 0.0
		b[i] = (lp * 1.8 * squelch + crack) * minf(t * 6.0, 1.0) * exp(-t * 0.9) * 0.7
	return b


## Kurzer, hoher, gepresster Laut – nicht ganz menschlich.
static func _cl_shriek() -> PackedFloat32Array:
	var b := _buf(0.9)
	var r := RandomNumberGenerator.new()
	r.seed = 76
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := 880.0 + sin(t * 47.0) * 140.0 - t * 300.0
		phase += TAU * f / RATE
		var env := minf(t * 20.0, 1.0) * exp(-t * 3.0)
		var grit := 1.0 + (r.randf() - 0.5) * 0.9
		b[i] = (sin(phase) * 0.4 + sin(phase * 1.49) * 0.35 + sin(phase * 3.03) * 0.15) * env * grit * 0.7
	return b
