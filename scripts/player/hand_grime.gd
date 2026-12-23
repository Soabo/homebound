class_name HandGrime
extends Node
## Dreckige Hände (Christian 23.12.2026: „realisier dann bitte dreckige Hände etc.“): Erde, Ruß, Blut, Gewebe, Nässe, Kälte – und Schnee am Ärmel.
## Bleibt hängen, bis man sich wäscht: jede Trink-/Füllstelle (Spüle, Bad, Regentonne, Bach) macht beim Benutzen sauber, Regen nur langsam.
## Unter den Nägeln und in den Falten sitzt der Dreck am längsten (Shader hand_skin). Nur Optik, keine Meldungen, keine Folgen.
## Werte: data/player/hand_grime.json. Anlässe rufen HandGrime.touch(art); Fx.burst meldet Späne, Erde, Staub … von selbst.

static var current: HandGrime
static var _cfg: Dictionary = {}

const KEYS := ["dirt", "soot", "blood", "slime", "wet", "cold", "blood_dry", "sleeve_snow", "sleeve_wet", "sleeve_dirt", "sleeve_blood"]

var v: Dictionary = {}
var _wash: float = 0.0
var _meat: int = -1
var _shown: Dictionary = {}
var _check: float = 0.0
var _outside := false
var _heat := false
var _sleeve_on := false
static var _sleeve_mat: ShaderMaterial


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = DataDB.load_json("res://data/player/hand_grime.json")
	return _cfg


func _f(k: String, d: float) -> float:
	return float(cfg().get(k, d))


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	name = "HandGrime"
	reset()
	Inventory.changed.connect(_on_inventory)
	EventBus.sleep_finished.connect(_on_woke)
	set_state(GameState.pending_hands)


func reset() -> void:
	for k: String in KEYS:
		v[k] = 0.0
	_wash = 0.0


## Etwas angefasst: art aus „touch“, scale = wie viel davon.
static func touch(kind: String, scale: float = 1.0) -> void:
	if current == null:
		return
	var t: Dictionary = (cfg().get("touch", {}) as Dictionary).get(kind, {})
	for k: String in t:
		current.add(k, float(t[k]) * scale)


## Aus Fx.burst: Späne, Erde, Staub fliegen – nur wenn es vor den eigenen Händen passiert.
static func on_burst(kind: String, pos: Vector3, scale: float) -> void:
	if current == null or not (cfg().get("touch", {}) as Dictionary).has(kind):
		return
	var pl := current.get_tree().get_first_node_in_group("player") as Player
	if pl == null or pl.camera == null or pl.camera.global_position.distance_to(pos) > current._f("burst_reach", 2.3):
		return
	touch(kind, clampf(scale, 0.4, 1.5))


func add(k: String, amount: float) -> void:
	# je dreckiger, desto weniger kommt dazu: ganz schwarz wird es nur nach viel Arbeit
	v[k] = clampf(float(v[k]) + amount * (1.0 - float(v[k]) * 0.6), 0.0, 1.0)
	if k == "blood":
		v["blood_dry"] = 0.0
		v["sleeve_blood"] = maxf(float(v["sleeve_blood"]), float(v["blood"]) * 0.7)
	elif k == "dirt":
		v["sleeve_dirt"] = minf(maxf(float(v["sleeve_dirt"]), float(v["dirt"]) * 0.7), 0.7)


static func wash() -> void:
	if current:
		current._wash = current._f("wash_seconds", 2.2)


func hurt(amount: float) -> void:
	add("blood", clampf(amount * _f("hurt_blood_per_damage", 0.011), 0.08, _f("hurt_blood_max", 0.55)))


func bandaged() -> void:
	v["blood"] = float(v["blood"]) * _f("bandage_keeps_blood", 0.3)


func _on_inventory() -> void:
	var n := Inventory.count("meat_raw")
	if _meat >= 0 and n > _meat:
		touch("meat")
	_meat = n


## Zweifel (Christian: Unheimliches wird nicht kommentiert): selten wacht man mit Erde an den Händen auf, obwohl sie sauber waren.
func _on_woke() -> void:
	v["wet"] = 0.0
	v["blood_dry"] = 1.0
	if TimeManager.day >= int(_f("night_dirt_from_day", 6)) and float(v["dirt"]) < 0.25 and randf() < _f("night_dirt_chance", 0.07):
		night_dirt()


func night_dirt() -> void:
	v["dirt"] = randf_range(0.6, 0.8)
	v["sleeve_dirt"] = 0.5


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null:
		return
	_check -= delta
	if _check <= 0.0:
		_check = 0.6
		var pp := pl.global_position
		_outside = not Cabin.is_inside(pp) and not Shed.is_inside(pp) and not RootChamber.is_inside(pp) and pl.get("in_tent") == null and not _roof(pl)
		_heat = false
		for n in get_tree().get_nodes_in_group("heat_source"):
			_heat = _heat or (n.has_method("heat_at") and float(n.call("heat_at", pp)) > 0.05)
	var rain := _outside and WorldState.weather in ["rain", "storm"]
	var snowing := _outside and WorldState.weather == "snow"
	# Waschen: Wasser läuft über die Hände
	if _wash > 0.0:
		_wash = maxf(_wash - delta, 0.0)
		v["wet"] = move_toward(float(v["wet"]), 1.0, delta * 2.0)
		for k: String in ["dirt", "soot", "blood", "slime"]:
			var keep := minf(float(v[k]), _f("wash_keeps", 0.03) if k != "slime" else 0.0)
			v[k] = maxf(move_toward(float(v[k]), keep, delta / _f("wash_seconds", 2.2)), keep) if _wash > 0.0 else keep
	elif rain:
		v["wet"] = move_toward(float(v["wet"]), 0.9, delta / _f("rain_wet_seconds", 25.0))
		for k: String in ["dirt", "soot", "blood", "slime"]:
			v[k] = maxf(float(v[k]) - delta / _f("rain_clean_seconds", 420.0), 0.0)
	else:
		v["wet"] = maxf(float(v["wet"]) - delta / _f("dry_fire_seconds" if _heat else "dry_seconds", 110.0), 0.0)
	if float(v["blood"]) > 0.0:
		v["blood_dry"] = minf(float(v["blood_dry"]) + delta / _f("blood_dry_seconds", 150.0), 1.0)
	# Ärmel
	if rain:
		v["sleeve_wet"] = move_toward(float(v["sleeve_wet"]), 1.0, delta / (_f("rain_wet_seconds", 25.0) * 1.6))
	else:
		v["sleeve_wet"] = maxf(float(v["sleeve_wet"]) - delta / _f("sleeve_dry_seconds", 260.0) * (3.0 if _heat else 1.0), 0.0)
	if snowing:
		v["sleeve_snow"] = move_toward(float(v["sleeve_snow"]), 1.0, delta / _f("sleeve_snow_seconds", 70.0))
	elif float(v["sleeve_snow"]) > 0.0 and (not _outside or rain):
		var melt := minf(delta / _f("sleeve_melt_seconds", 30.0), float(v["sleeve_snow"]))
		v["sleeve_snow"] = float(v["sleeve_snow"]) - melt
		v["sleeve_wet"] = minf(float(v["sleeve_wet"]) + melt * 0.6, 1.0)
	elif float(v["sleeve_snow"]) > 0.0:
		v["sleeve_snow"] = maxf(float(v["sleeve_snow"]) - delta / 400.0, 0.0)
	v["cold"] = move_toward(float(v["cold"]), clampf((_f("cold_from_warmth", 72.0) - Survival.warmth) / 50.0, 0.0, 1.0), delta * 0.05)
	if pl.hands and pl.hands.torch_flame and pl.hands.torch_flame.lit:
		add("soot", delta / 60.0 * _f("torch_soot_per_minute", 0.05))
	show_now()


## Dach überm Kopf (Orte, Hochsitz, Vordach)?
func _roof(pl: Player) -> bool:
	if not pl.is_inside_tree() or pl.camera == null:
		return false
	var from := pl.camera.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 14.0, 0))
	q.exclude = [pl.get_rid()]
	return not pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Werte an die Shader geben (nur bei spürbarer Änderung).
func show_now() -> void:
	var m := HandRig.skin_material()
	for k: String in ["dirt", "soot", "blood", "blood_dry", "slime", "wet", "cold"]:
		if absf(float(v[k]) - float(_shown.get(k, -1.0))) > 0.004 or (float(v[k]) == 0.0 and float(_shown.get(k, -1.0)) != 0.0):
			_shown[k] = v[k]
			m.set_shader_parameter(k, v[k])
	var on := maxf(maxf(float(v["sleeve_snow"]), float(v["sleeve_wet"])), maxf(float(v["sleeve_dirt"]), float(v["sleeve_blood"]))) > 0.02
	var sm := sleeve_material()
	if on:
		for k: String in ["snow", "wet", "dirt", "blood"]:
			sm.set_shader_parameter(k, v["sleeve_" + k])
	if on != _sleeve_on:
		_sleeve_on = on
		for n in get_tree().get_nodes_in_group("sleeve_mesh"):
			(n as MeshInstance3D).material_overlay = sm if on else null


static func sleeve_material() -> ShaderMaterial:
	if _sleeve_mat == null:
		_sleeve_mat = ShaderMaterial.new()
		_sleeve_mat.shader = load("res://shaders/sleeve_overlay.gdshader")
	return _sleeve_mat


## Neuer Arm (Gegenstand gewechselt): Ärmelteile anmelden.
static func register_sleeve(mi: MeshInstance3D) -> void:
	mi.add_to_group("sleeve_mesh")
	if current and current._sleeve_on:
		mi.material_overlay = sleeve_material()


func get_state() -> Dictionary:
	return v.duplicate()


func set_state(s: Dictionary) -> void:
	for k: String in KEYS:
		v[k] = clampf(float(s.get(k, 0.0)), 0.0, 1.0)
