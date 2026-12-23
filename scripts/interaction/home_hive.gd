class_name HomeHive
extends Interactable
## Das letzte Volk (Christian 23.12.2026, statt Honig und Wachs): Brandls lebender Bienenkasten steht an der Südwand der Hütte.
## Er summt leise. [E] legt das Ohr ans Holz – dann hört man das ganze Volk. Manchmal schweigt es (ValleyWatch.bees_quiet).
## Dazu gibt es nie ein Wort. Ohne Futter werden sie leiser ([R] ein Glas Honig); sie sterben nie. Werte: place_works.json „volk_daheim“.

const AT := Vector3(2.35, 0.0, 5.12)

static var current: HomeHive

var fed_day: int = 0
var work: PlaceWork
var level: float = 1.0            ## was man gerade hört (0 = still)
var listening: bool = false
var _box: Node3D
var _hum: AudioStreamPlayer3D
var _shape: CollisionShape3D
var _quiet: bool = false
var _check: float = 0.0
var _near: float = 0.0            ## 0 = daneben, 1 = Ohr am Holz


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	name = "HomeHive"
	position = Vector3(AT.x, Terrain.height_at(AT.x, AT.z), AT.z)
	add_to_group("persistent")
	_box = Node3D.new()
	_box.name = "HiveBox"
	add_child(_box)
	PlacesNear._magazine_hive(_box, PlaceBenefits.HIVE_COLOR, false, 3)
	# kleines Brett als Regenschutz, zwei Steine unter den Füßen
	BuildKit.box(_box, Vector3(0.8, 0.03, 0.75), Vector3(0, 1.45, 0.02), PlaceKit.mat("wood_old"), false, Vector3(6, 0, 0))
	for sx: float in [-0.3, 0.3]:
		BuildKit.box(_box, Vector3(0.05, 0.12, 0.6), Vector3(sx, 1.39, 0.0), PlaceKit.mat("wood_old"), false, Vector3(6, 0, 0))
	var area := Area3D.new()
	_shape = CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.75, 1.45, 0.75)
	_shape.shape = sh
	_shape.position = Vector3(0, 0.75, 0)
	area.add_child(_shape)
	add_child(area)
	_hum = SoundBank.attach_loop(self, "bee_hum", -9.0, 7.5, 0.7)
	if _hum:
		_hum.unit_size = 1.2
	work = PlaceWork.add(self, "HiveWork", "volk_daheim", Vector3.ZERO, Vector3(1.1, 1.4, 0.9))
	work.changed.connect(_apply)
	GameState.restore(self)
	_apply()


func _apply() -> void:
	var on := work.is_done()
	if on and fed_day == 0:
		fed_day = TimeManager.day
	PlaceBenefits.set_active(_box, on)
	_shape.set_deferred("disabled", not on)


## Kraft des Volkes 0,25 … 1 (hungrig = leiser)
func strength() -> float:
	var c := work.cfg()
	var late := float(TimeManager.day - fed_day) - float(c.get("feed_days", 6))
	return clampf(1.0 - 0.75 * late / float(c.get("weak_days", 5)), 0.25, 1.0)


func hungry() -> bool:
	return TimeManager.day - fed_day >= int(work.cfg().get("feed_days", 6)) - 1


func get_prompt(_p: Node) -> String:
	return "" if listening else "[E] Ohr anlegen"


func get_secondary_prompt(_p: Node) -> String:
	if listening or not hungry():
		return ""
	return "[R] Glas Honig geben  (%d dabei)" % Inventory.count("honey")


func interact(pl: Node) -> void:
	var p := pl as Player
	if p == null or listening or p.input_locked:
		return
	listening = true
	p.input_locked = true
	p.velocity = Vector3.ZERO
	p.set_physics_process(false)
	var to := global_position - p.global_position
	var yaw := atan2(-to.x, -to.z)
	var h0 := p.head.position.y
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(p, "rotation:y", p.rotation.y + wrapf(yaw + 0.9 - p.rotation.y, -PI, PI), 0.7)
	tw.parallel().tween_property(p.head, "position:y", 0.72, 0.9)
	tw.parallel().tween_property(p.head, "rotation:x", -0.1, 0.7)
	tw.parallel().tween_property(p.head, "rotation:z", -0.32, 0.9)
	tw.parallel().tween_property(self, "_near", 1.0, 1.0)
	tw.tween_interval(5.5)
	tw.tween_property(p.head, "position:y", h0, 0.7)
	tw.parallel().tween_property(p.head, "rotation:z", 0.0, 0.6)
	tw.parallel().tween_property(self, "_near", 0.0, 0.7)
	tw.tween_callback(func() -> void:
		listening = false
		p.head.rotation.z = 0.0
		p.set_physics_process(true)
		p.input_locked = false)


func secondary_interact(_p: Node) -> void:
	if listening or not hungry():
		return
	if not Inventory.remove("honey", 1):
		EventBus.notify("Dafür bräuchte ich ein Glas Honig.", 2.0)
		return
	fed_day = TimeManager.day
	SoundBank.play_at(self, "place", global_position + Vector3(0, 1.1, 0), -10.0, 1.2)


func _process(delta: float) -> void:
	if work == null or not work.is_done():
		if _hum:
			_hum.stream_paused = true
		return
	_check -= delta
	if _check <= 0.0:
		_check = 1.0
		_quiet = ValleyWatch.current != null and ValleyWatch.current.bees_quiet(TimeManager.get_total_hours())
	# verstummen geht schneller als wieder anfangen
	var target := 0.0 if _quiet else strength()
	level = move_toward(level, target, delta * (0.5 if target < level else 0.12))
	if _hum:
		_hum.stream_paused = level < 0.01
		_hum.volume_db = -9.0 + linear_to_db(maxf(level, 0.001)) + 9.0 * _near
		_hum.attenuation_filter_cutoff_hz = lerpf(2600.0, 9000.0, _near)


func persist_key() -> String:
	return "home_hive"


func get_state() -> Dictionary:
	return {"fed": fed_day}


func set_state(s: Dictionary) -> void:
	fed_day = int(s.get("fed", 0))
