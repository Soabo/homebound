class_name HitStop
extends Node
## Winziger Stillstand bei Treffern (Christian 30.12.2026: mehr Wucht). Werte: data/player/hit_feel.json.
## Misst echte Zeit und läuft auch in der Pause weiter, damit die Welt nie in Zeitlupe hängen bleibt.
## Umsehen mit der Maus geht währenddessen normal weiter.

static var current: HitStop
static var _cfg: Dictionary = {}

var count := 0                ## für Prüfungen
var _until := 0               ## µs, 0 = läuft nicht
var _last_end := -10000000


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = DataDB.load_json("res://data/player/hit_feel.json")
	return _cfg


## Treffer melden: „enemy“ oder „solid“.
static func hit(kind: String) -> void:
	if is_instance_valid(current):
		current.stop(float(cfg().get(kind, 0.0)))


## Man wird getroffen: je härter, desto länger.
static func hurt(amount: float) -> void:
	if is_instance_valid(current) and amount >= float(cfg().get("hurt_min", 0.0)):
		var span: Array = cfg().get("hurt", [0.0, 0.0])
		current.stop(lerpf(float(span[0]), float(span[1]), clampf(amount / float(cfg().get("hurt_full", 40.0)), 0.0, 1.0)))


func _ready() -> void:
	name = "HitStop"
	process_mode = Node.PROCESS_MODE_ALWAYS
	current = self
	set_process(false)


func active() -> bool:
	return _until > 0


func stop(seconds: float) -> void:
	if seconds <= 0.0 or get_tree().paused:
		return
	var now := Time.get_ticks_usec()
	if active():
		_until = maxi(_until, now + int(seconds * 1e6))   # der stärkere Treffer gilt
		return
	# läuft die Zeit schon anders (Testläufe), nicht hineinpfuschen
	if now - _last_end < int(float(cfg().get("gap", 0.18)) * 1e6) or not is_equal_approx(Engine.time_scale, 1.0):
		return
	count += 1
	_until = now + int(seconds * 1e6)
	Engine.time_scale = float(cfg().get("speed", 0.04))
	set_process(true)


func _process(_delta: float) -> void:
	if Time.get_ticks_usec() >= _until or get_tree().paused:
		_end()


func _end() -> void:
	if active():
		_until = 0
		_last_end = Time.get_ticks_usec()
		Engine.time_scale = 1.0
	set_process(false)


func _exit_tree() -> void:
	_end()
	if current == self:
		current = null
