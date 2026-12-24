class_name CollectorTake
extends Node
## Der Sammler nimmt einen mit (Christian 24.12.: „Man geht wie automatisch kurz mit, dann wird der Bildschirm langsam dunkel. Danach
## wacht man im Wald auf. Die Gegenstände sind noch da, aber man muss sich orientieren. Und man verliert dabei Leben“).
## Ablauf: er beugt sich herunter → man dreht sich um und geht in der Reihe mit → langsam dunkel → Stunden später, ganz woanders,
## im Schnee liegend. Rucksack unberührt. Der eigene Pfeil auf der Karte fehlt, bis man einen Weg oder Ort gefunden hat.
## Kein Text dazu. Während des Mitgehens ist `Player.grabbed_by` = dieser Knoten.

enum Phase { STOOP, WALK, BLACK, WAKE, DONE }

var collector: Collector
var player: Player
var phase: Phase = Phase.STOOP
var cfg: CollectorConfig = CollectorConfig.get_default()
var _t := 0.0
var _layer: CanvasLayer
var _rect: ColorRect
var _dir := Vector3.FORWARD
var _hand := Vector3.INF
var wake := Vector3.INF
var _wake_yaw := 0.0
var _place_t := 0.0


func _ready() -> void:
	name = "CollectorTake"
	add_to_group("collector_take")
	player.input_locked = true
	player.set_flashlight(false)
	player.velocity = Vector3.ZERO
	player.grabbed_by = self
	player.fear.add_spike(1.0)
	_dir = collector._heading if collector._heading.length() > 0.1 else Vector3.FORWARD
	# Weg weg von hier: ungefähr so, wie er kam – nur nie bergab ins Wasser
	_dir = _free_dir(player.global_position, -_dir)
	_layer = CanvasLayer.new()
	_layer.layer = 104
	add_child(_layer)
	_rect = ColorRect.new()
	_rect.color = Color(0, 0, 0, 0)
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_rect)
	get_tree().call_group("nature_ambience", "silence_for", cfg.take_stoop_seconds + cfg.take_walk_seconds + 6.0, false)
	SoundBank.play_rec(get_parent(), "collector_take", player.global_position + Vector3(0, 2, 0), 0.0, 40.0)


func _exit_tree() -> void:
	if phase != Phase.DONE and is_instance_valid(player):
		if player.grabbed_by == self:
			player.grabbed_by = null
		player.set_physics_process(true)
		player.input_locked = false
		player.mind_extra = 0.0


func _free_dir(from: Vector3, want: Vector3) -> Vector3:
	want.y = 0.0
	want = want.normalized() if want.length() > 0.1 else Vector3.FORWARD
	var space := player.get_world_3d().direct_space_state
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3, 3.1]:
		var d := want.rotated(Vector3.UP, a)
		var e := from + d * 9.0
		if Terrain.water_level_at(e.x, e.z) > Terrain.height_at(e.x, e.z) - 0.05:
			continue
		var q := PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.1, 0), Vector3(e.x, Terrain.height_at(e.x, e.z) + 1.1, e.z))
		q.exclude = [player.get_rid()]
		if space.intersect_ray(q).is_empty():
			return d
	return want


## Player ruft das jedes Bild: so geht man „wie automatisch“ mit.
func pull_vector() -> Vector3:
	if phase != Phase.WALK or not is_instance_valid(collector):
		return Vector3.ZERO
	# hinter ihm her, nicht in ihn hinein
	var to := Collector._flat(collector.global_position - player.global_position)
	var f := clampf((to.length() - 2.6) / 1.0, 0.0, 1.2)
	return to.normalized() * cfg.take_walk_speed * f if to.length() > 0.1 else Vector3.ZERO


## Schlagen und Zappeln hilft nicht (PlayerHands ruft das bei grabbed_by).
func struggle_hit(_kind: String) -> void:
	pass


func _process(delta: float) -> void:
	if not is_instance_valid(player) or (phase in [Phase.STOOP, Phase.WALK] and not is_instance_valid(collector)):
		queue_free()   # sollte nie vorkommen – lieber freigeben als festhängen
		return
	_t += delta
	player.input_locked = true
	match phase:
		Phase.STOOP: _stoop(delta)
		Phase.WALK: _walk(delta)
		Phase.BLACK: _black()
		Phase.WAKE: _wake(delta)


func _next(p: Phase) -> void:
	phase = p
	_t = 0.0


func _look_to(p: Vector3, delta: float, rate: float) -> void:
	var d := p - player.camera.global_position
	player.rotation.y = lerp_angle(player.rotation.y, atan2(-d.x, -d.z), clampf(delta * rate, 0.0, 1.0))
	var pitch := atan2(d.y, Vector2(d.x, d.z).length())
	player.head.rotation.x = lerpf(player.head.rotation.x, clampf(pitch, -1.1, 1.1), clampf(delta * rate, 0.0, 1.0))


func _stoop(delta: float) -> void:
	var m := collector.model
	collector._heading = Collector._flat(player.global_position - collector.global_position).normalized()
	m.bend = move_toward(m.bend, 0.72, delta / cfg.take_stoop_seconds)
	m.ground = move_toward(m.ground, 0.0, delta * 1.5)
	m.reach = collector.to_local(player.global_position + Vector3(0, 1.35, 0) - player.global_basis.z * 0.45)
	m.reach_weight = smoothstep(0.35, 1.0, _t / cfg.take_stoop_seconds)
	_look_to(collector.eye(), delta, 2.2)
	if is_instance_valid(collector.row):
		collector.row.watch = player.global_position
		collector.row.turn = move_toward(collector.row.turn, 1.0, delta * 1.2)
	player.mind_extra = 0.35 * clampf(_t / cfg.take_stoop_seconds, 0.0, 1.0)
	if _t >= cfg.take_stoop_seconds:
		_next(Phase.WALK)


func _walk(delta: float) -> void:
	var m := collector.model
	m.reach_weight = move_toward(m.reach_weight, 0.0, delta * 0.6)
	m.bend = move_toward(m.bend, 0.0, delta * 0.4)
	collector._walk(collector.global_position + _dir * 8.0, cfg.take_walk_speed * 1.02, delta)
	if is_instance_valid(collector.row):
		collector.row.turn = move_toward(collector.row.turn, 0.0, delta * 0.5)
	# der Blick folgt ihm, sinkt aber langsam zu Boden – wie bei den anderen
	var low := smoothstep(2.0, 9.0, _t)
	_look_to(collector.global_position + Vector3(0, lerpf(3.0, 0.2, low), 0), delta, 1.3)
	_rect.color.a = smoothstep(cfg.take_dark_from, cfg.take_walk_seconds, _t)
	player.mind_extra = 0.35 * (1.0 - _rect.color.a)
	if _t >= cfg.take_walk_seconds:
		_next(Phase.BLACK)
		player.grabbed_by = null
		player.velocity = Vector3.ZERO
		player.set_physics_process(false)
		player.mind_extra = 0.0


func _black() -> void:
	_rect.color.a = 1.0
	if wake == Vector3.INF:
		var from := player.global_position
		wake = wake_point(from, cfg)
		if is_instance_valid(collector):
			collector.queue_free()
		_pass_time()
		var terrain := get_tree().current_scene.get_node_or_null("Terrain")
		if terrain and terrain.has_method("load_around"):
			terrain.call("load_around", wake, 70.0)
		player.global_position = wake
		_wake_yaw = randf() * TAU
		player.rotation.y = _wake_yaw
		player.head.position = Vector3(0, 0.24, 0)
		player.head.rotation = Vector3(0.55, 0, 1.15)     # liegt auf der Seite, Blick schräg nach oben in die Kronen
		player.health = maxf(player.health - cfg.take_damage, minf(player.health, cfg.take_min_health))
		CollectorDirector.note_taken()
	if _t >= cfg.take_black_seconds:
		EventBus.player_hurt.emit(cfg.take_damage)
		PlayerSounds.play_phrase(player, "breath", -12.0, 3.0)
		_next(Phase.WAKE)


## Es fehlen ein paar Stunden – aber nie bis in die Nacht hinein.
func _pass_time() -> void:
	if TimeManager.is_night():
		return
	var left := fposmod(TimeManager.config.night_start_hour - TimeManager.hour, 24.0) - 1.0
	var h := minf(randf_range(cfg.take_hours.x, cfg.take_hours.y), left)
	if h > 0.1:
		TimeManager.skip_to_total(TimeManager.get_total_hours() + h)


## Augen auf, noch einmal zu, dann langsam hochkommen.
func _wake(delta: float) -> void:
	var a := 1.0 - smoothstep(0.2, 1.6, _t)
	if _t > 1.8:
		a = maxf(smoothstep(1.8, 2.3, _t) * (1.0 - smoothstep(2.6, 4.0, _t)), 0.0)
	_rect.color.a = a
	var up := smoothstep(4.2, 7.4, _t)
	var stand := Player.STAND_HEIGHT - Player.EYE_OFFSET
	var knee := smoothstep(4.2, 5.8, _t) * 0.75
	player.head.position = Vector3(0, lerpf(0.24, stand, maxf(knee * 0.62, smoothstep(5.6, 7.4, _t))), 0)
	player.head.rotation = Vector3(lerpf(0.55, 0.0, up) - sin(up * PI) * 0.5, 0, lerpf(1.15, 0.0, smoothstep(4.0, 6.2, _t)))
	if _t < 7.5:
		return
	_next(Phase.DONE)
	player.head.position = Vector3(0, stand, 0)
	player.head.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	player.set_physics_process(true)
	player.input_locked = false
	queue_free()


## Aufwachort: im Wald, weit von dort und von der Hütte, abseits der Wege und Orte, nicht im Wasser oder Moor, nicht am Steilhang.
static func wake_point(from: Vector3, c: CollectorConfig) -> Vector3:
	var best := Vector3.INF
	for i in 160:
		var a := randf() * TAU
		var r := randf_range(c.wake_distance.x, c.wake_distance.y)
		var x := from.x + cos(a) * r
		var z := from.z + sin(a) * r
		var lim := WorldMap.limit() - 60.0
		if absf(x) > lim or absf(z) > lim or Vector2(x, z).length() < c.wake_home:
			continue
		var h := Terrain.height_at(x, z)
		if Terrain.water_level_at(x, z) > h - 0.3 or WorldMap.bog_factor(x, z) > 0.05 or Terrain.road_distance(x, z) < 25.0:
			continue
		var steep := maxf(absf(Terrain.height_at(x + 3.0, z) - h), absf(Terrain.height_at(x, z + 3.0) - h))
		if steep > 1.3 or WorldMap.tree_density(x, z, h) < 0.35:
			continue
		var ok := WorldMap.trail_info(x, z).x > 12.0
		for id: String in WorldMap.places():
			if (WorldMap.places()[id]["pos"] as Vector2).distance_to(Vector2(x, z)) < 75.0:
				ok = false
				break
		var p := Vector3(x, h + 0.1, z)
		if ok:
			return p
		if best == Vector3.INF:
			best = p
	return best if best != Vector3.INF else Changeling.wake_point(RandomNumberGenerator.new(), ChangelingConfig.get_default())
