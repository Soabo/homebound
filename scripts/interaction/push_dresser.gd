class_name PushDresser
extends Interactable
## Kommode im Schlafzimmer, die man vor die Tür schieben kann (letzter Raum, Christian 01.01.2027).
## [E halten] schiebt sie zur Tür, [R halten] zurück; losgelassen bleibt sie stehen, wo sie ist. Steht sie davor und jemand schlägt
## gegen die Tür, rutscht sie Stück für Stück weg – mit [E halten] stemmt man sich dagegen.

const SIZE := Vector3(1.0, 0.86, 0.44)
const REST := Vector3(-3.8, 0.45, -1.32)   ## Mitte der Unterkante in Ruhe; die Rückseite zeigt zur Wand (+z)
const WAY := 1.3                           ## so weit nach +x, dann steht sie mitten vor der Tür
const FREE := 0.3                          ## bis hierher kann die Tür noch auf und zu
const BRACE := 0.85                        ## ab hier hält sie die Tür zu

var door: RoomDoor
var offset := 0.0
var _push := 0             ## +1 zur Tür, -1 zurück, 0 = niemand schiebt
var _by: Player
var _lean_t := -1.0
var _loop: AudioStreamPlayer3D
var _noise_t := 0.0
var _slide: Tween


func _ready() -> void:
	add_to_group("persistent")
	_build()
	_loop = SoundBank.attach_loop(self, "changeling_drag", 0.0, 24.0, 0.1)
	_apply()
	GameState.restore(self)


func _build() -> void:
	var wood := Look.photo_mat(BuildKit.tex_mat("planks_h", 0.5, Color(0.95, 0.78, 0.6)), "furn_cabinet", 1.0)
	var dark := Look.photo_mat(BuildKit.tex_mat("planks_h", 0.5, Color(0.6, 0.45, 0.33)), "furn_cabinet", 1.0, Color(0.6, 0.52, 0.48))
	var brass := BuildKit.color_mat(Color(0.75, 0.6, 0.3), 0.35, 0.8)
	var hx := SIZE.x * 0.5
	var hz := SIZE.z * 0.5
	BuildKit.collider_box(self, SIZE, Vector3(0, SIZE.y * 0.5, 0))
	BuildKit.box_mm(self, Vector3(-hx + 0.02, 0.09, -hz + 0.02), Vector3(hx - 0.02, SIZE.y - 0.04, hz), wood, false, "Body")
	BuildKit.box_mm(self, Vector3(-hx, SIZE.y - 0.04, -hz - 0.01), Vector3(hx, SIZE.y, hz), dark, false, "Top")
	BuildKit.box_mm(self, Vector3(-hx, 0.06, -hz), Vector3(hx, 0.13, hz), dark, false, "Base")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			BuildKit.cylinder(self, 0.035, 0.07, Vector3(sx * (hx - 0.06), 0.035, sz * (hz - 0.06)), dark, false, Vector3.ZERO, 0.028, 8)
	# drei Schubladen, die oberste geteilt; Vorderseite zeigt ins Zimmer (-z)
	var rows := [[0.16, 0.37], [0.40, 0.59], [0.62, 0.79]]
	for i in rows.size():
		var parts := 2 if i == 2 else 1
		var w := (SIZE.x - 0.1 - 0.03 * (parts - 1)) / parts
		for k in parts:
			var x0 := -hx + 0.05 + k * (w + 0.03)
			var y0: float = rows[i][0]
			var y1: float = rows[i][1]
			BuildKit.box_mm(self, Vector3(x0, y0, -hz - 0.004), Vector3(x0 + w, y1, -hz + 0.03), dark, false)
			BuildKit.box_mm(self, Vector3(x0 + 0.018, y0 + 0.018, -hz - 0.012), Vector3(x0 + w - 0.018, y1 - 0.018, -hz + 0.02), wood, false)
			for s: float in ([0.5] if parts == 2 else [0.22, 0.78]):
				BuildKit.sphere(self, 0.017, Vector3(x0 + w * s, (y0 + y1) * 0.5, -hz - 0.032), brass, Vector3.ONE, 8)
	# Häkeldeckchen
	BuildKit.box_mm(self, Vector3(-0.3, SIZE.y, -0.14), Vector3(0.3, SIZE.y + 0.004, 0.14), BuildKit.tex_mat("fabric", 0.3, Color(1.7, 1.66, 1.55)), false, "Cloth")
	BuildKit.localize_materials.call_deferred(self)


func blocks_door() -> bool:
	return offset > FREE + 0.02


func braces() -> bool:
	return offset >= BRACE and is_instance_valid(door) and not door.is_open


func leaning() -> bool:
	return _lean_t > 0.0


func get_prompt(_p: Node) -> String:
	if _door_open():
		return "Kommode – erst die Tür schließen" if offset >= FREE - 0.02 else "[E halten] Kommode zur Tür schieben"
	if offset >= WAY - 0.01:
		return "[E halten] gegen die Kommode stemmen"
	return "[E halten] Kommode vor die Tür schieben"


func get_secondary_prompt(_p: Node) -> String:
	return "[R halten] zurückschieben" if offset > 0.01 else ""


func interact(p: Node) -> void:
	_start(p, 1)


func secondary_interact(p: Node) -> void:
	_start(p, -1)


func _start(p: Node, dir: int) -> void:
	_by = p as Player
	_push = dir


func _door_open() -> bool:
	return is_instance_valid(door) and (door.is_open or door.is_broken())


func _process(delta: float) -> void:
	_lean_t -= delta
	var moved := false
	if _push != 0:
		var key := "interact" if _push > 0 else "interact_secondary"
		if _by == null or not is_instance_valid(_by) or GameState.dead or _by.input_locked or not Input.is_action_pressed(key) \
				or _by.global_position.distance_to(global_position) > 2.1:
			_push = 0
		else:
			moved = push(_push, delta)
	SoundBank.loop_level(_loop, 1.0 if moved else 0.0, delta, 8.0)


## Schieben für `delta` Sekunden. true = sie hat sich bewegt (oder man stemmt sich dagegen: dann false, aber leaning()).
func push(dir: int, delta: float) -> bool:
	var cfg := CreatureConfig.get_default()
	var hi := FREE if _door_open() else WAY
	var before := offset
	if _slide and _slide.is_running():
		_slide.kill()
	offset = move_toward(offset, 0.0 if dir < 0 else maxf(hi, offset), cfg.room_push_speed * delta)
	if dir > 0:
		_lean_t = 0.25
	if is_equal_approx(before, offset):
		return false
	_noise_t -= delta
	if _noise_t <= 0.0:
		_noise_t = 0.8
		EventBus.noise_made.emit(global_position, cfg.room_push_noise)   # leise geht das nicht
	_apply()
	if braces():
		Tasks.flag("room_braced")
	return true


## Ein Schlag von draußen: rutscht ein Stück ins Zimmer zurück
func shove(by: float) -> void:
	slide_to(maxf(offset - by, 0.0), 0.12)
	SoundBank.play_at(self, "thud", global_position + Vector3(0, 0.3, 0), 0.0, 0.8)
	if leaning():
		EventBus.screen_shake.emit(0.35)


func slide_to(to: float, seconds: float) -> void:
	if _slide:
		_slide.kill()
	_slide = create_tween()
	_slide.tween_method(func(v: float) -> void:
		offset = v
		_apply(), offset, to, seconds)


func _apply() -> void:
	position = REST + Vector3(offset, 0, 0)
	# Wer in der Bahn steht, wird ins Zimmer geschoben, nicht eingeklemmt
	var pl := get_tree().get_first_node_in_group("player") as Player if is_inside_tree() else null
	if pl == null or not RoomDoor.in_room(pl.global_position):
		return
	var d := pl.global_position - global_position
	var edge := SIZE.z * 0.5 + 0.34
	if absf(d.x) < SIZE.x * 0.5 + 0.3 and absf(d.z) < edge and d.y < 0.5:
		pl.global_position.z = global_position.z - edge


func persist_key() -> String:
	return "bedroom_dresser"


func get_state() -> Dictionary:
	return {"offset": offset}


func set_state(s: Dictionary) -> void:
	if _slide:
		_slide.kill()
	offset = clampf(float(s.get("offset", 0.0)), 0.0, WAY)
	_apply()
