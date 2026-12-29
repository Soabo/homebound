class_name PerchtDirector
extends Node
## Wann der Schellenbalg kommt (Kind des ThreatDirectors, Werte ThreatConfig percht_*). Christian 13.12.2026:
## nur bei Schnee, dann etwa jede zweite Tageshälfte; frühestens ab Tag percht_from_day und erst, wenn man mindestens
## percht_min_clues Hinweise auf die verschwundene Perchtengruppe kennt (schellenbalg.json „clues“).
## Das erste Mal nur von Weitem (Fackel am Hang, Schellen), danach echt:
##  - tagsüber nur, wenn man weg von der Hütte ist (> percht_away_distance)
##  - nachts: ums Zelt (wenn man drin liegt), ums Haus (nicht in Belagerungsnächten) oder unterwegs
## Kamerablitz: Rest des Tages Ruhe, mit SchellenbalgConfig.flash_return_chance kommt er doch wieder.

var td: Node   ## ThreatDirector
var current: Schellenbalg = null
var _rng := RandomNumberGenerator.new()
var _check := 3.0
var _rolled_key := -1
var _wanted := false
var _delay := 0.0
## Spielstand
var flash_day: int = -100
var return_at: float = -1.0
var hit_day: int = -100
var hits: int = 0
var fur_day: int = -100


func _ready() -> void:
	_rng.randomize()
	process_mode = Node.PROCESS_MODE_PAUSABLE


func cfg() -> ThreatConfig:
	return td.get("config") as ThreatConfig


func get_state() -> Dictionary:
	return {"flash_day": flash_day, "return_at": return_at, "hit_day": hit_day, "hits": hits, "fur_day": fur_day}


func set_state(s: Dictionary) -> void:
	flash_day = int(s.get("flash_day", -100))
	return_at = float(s.get("return_at", -1.0))
	hit_day = int(s.get("hit_day", -100))
	hits = int(s.get("hits", 0))
	fur_day = int(s.get("fur_day", -100))
	_rolled_key = -1


## Schläge heute (der zweite tötet)
func hits_today() -> int:
	return hits if hit_day == TimeManager.day else 0


func note_hit() -> void:
	if hit_day != TimeManager.day:
		hit_day = TimeManager.day
		hits = 0
	hits += 1


## Kamerablitz: heute nicht mehr – außer der Würfel will es anders
func note_flash() -> void:
	flash_day = TimeManager.day
	return_at = -1.0
	var c := SchellenbalgConfig.get_default()
	if _rng.randf() < c.flash_return_chance:
		return_at = TimeManager.get_total_hours() + _rng.randf_range(c.flash_return_hours.x, c.flash_return_hours.y)


func drop_fur(at: Vector3) -> void:
	if fur_day == TimeManager.day:
		return
	var drops := AlienDrops.get_for(get_tree())
	if drops:
		fur_day = TimeManager.day
		var p := at + Vector3(0.4, 0, 0.3)
		p.y = Terrain.height_at(p.x, p.z) + 0.02
		drops.spawn("perchten_fur", p)


## Wie viele Hinweise kennt der Spieler schon? (schellenbalg.json „clues“: Bedingungen wie tasks.json)
static func clues_known() -> int:
	var n := 0
	for c in Schellenbalg.data().get("clues", []):
		if Story.condition(String(c)):
			n += 1
	return n


## Darf er überhaupt kommen (Tag, Schnee, Hinweise)?
func allowed() -> bool:
	var c := cfg()
	if TimeManager.day < c.percht_from_day or WorldState.snow < c.percht_snow_min:
		return false
	if clues_known() < c.percht_min_clues:
		return false
	if GameState.ending_lock:
		return false
	return true


func far_away() -> bool:
	var p := get_tree().get_first_node_in_group("player") as Node3D
	return p != null and Vector2(p.global_position.x, p.global_position.z).length() > cfg().percht_away_distance


func _period_key() -> int:
	if TimeManager.is_night():
		return int(td.call("current_night")) * 2 + 1
	return TimeManager.day * 2


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	var c := cfg()
	_check = c.percht_check_seconds
	if not GameState.in_game() or GameState.dead:
		return
	if is_instance_valid(current):
		if current.mode in ["house", "tent"] and not TimeManager.is_night():
			current.leave()
		return
	current = null
	if not allowed() or td.call("peaceful") or CollectorDirector.active(get_tree()) or ShineDirector.active(get_tree()) or GlassDirector.active(get_tree()):
		return
	var night := TimeManager.is_night()
	if night and td.call("siege_tonight"):
		return   # Belagerungsnacht: nur „siege“
	# Kamerablitz: Rest des Tages weg – außer er kommt doch wieder
	if flash_day == TimeManager.day:
		if return_at > 0.0 and TimeManager.get_total_hours() >= return_at:
			return_at = -1.0
			if _place_for_now() != "":
				spawn_now()
		return
	var key := _period_key()
	if key != _rolled_key:
		_rolled_key = key
		_wanted = _rng.randf() < c.percht_chance
		_delay = _rng.randf_range(c.percht_delay_seconds.x, c.percht_delay_seconds.y)
	if not _wanted:
		return
	if _place_for_now() == "":
		return   # z. B. tagsüber daheim: vielleicht geht er später noch los
	_delay -= c.percht_check_seconds
	if _delay > 0.0:
		return
	_wanted = false
	spawn_now()


## Wo/wie er jetzt käme: "" = gar nicht, sonst distant | hunt | house | tent
func _place_for_now() -> String:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		return ""
	if not Tasks.flags.has("percht_distant"):
		return "distant"
	var night := TimeManager.is_night()
	for t in get_tree().get_nodes_in_group("tent_camp"):
		if t.call("occupied") and (t as Node3D).global_position.distance_to(player.global_position) < 4.0:
			return "tent" if night else ""
	if far_away():
		return "hunt"
	if night and not td.call("siege_tonight"):
		return "house"
	return ""


## Sofort einen Auftritt passend zur Lage (auch für Tests). mode leer = selbst wählen.
func spawn_now(mode: String = "") -> Schellenbalg:
	var player := get_tree().get_first_node_in_group("player") as Player
	var scene := get_tree().current_scene
	if player == null or scene == null:
		return null
	if mode == "":
		mode = _place_for_now()
	if mode == "":
		return null
	var c := SchellenbalgConfig.get_default()
	var h := TimeManager.hour
	var dusk := h >= c.torch_from_hour or h < c.torch_until_hour
	var torch := dusk
	if mode == "house":
		torch = _rng.randf() < cfg().percht_house_torch_chance
	var pos := Vector3.ZERO
	match mode:
		"distant": pos = _spot_around(player, c.distant_range, true)
		"house":
			var a := _rng.randf() * TAU
			pos = Vector3(cos(a) * 28.0, 0, sin(a) * 28.0 - 1.5)
		"tent": pos = _spot_around(player, Vector2(16.0, 24.0), false)
		_: pos = _spot_around(player, c.spawn_distance, false)
	current = Schellenbalg.spawn(scene, pos, {"mode": mode, "torch_on": torch, "director": self})
	print("[Schellenbalg] ", mode, " bei ", pos.round(), " Fackel ", torch)
	return current


## Ein Platz in diesem Abstand – bei der Jagd außerhalb des Blicks (hinter/neben dem Spieler), bei der ersten Sichtung
## vor ihm, mit freier Sicht. Nie im Bach, nie in Gebäuden, nicht jenseits des Bachs.
func _spot_around(player: Player, rng_d: Vector2, in_view: bool) -> Vector3:
	var cam := player.camera.global_transform
	var fwd := -cam.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var best := player.global_position + (-fwd) * rng_d.x
	for i in 24:
		var a := _rng.randf_range(-0.6, 0.6) if in_view else _rng.randf_range(PI * 0.55, PI * 1.45)
		var d := _rng.randf_range(rng_d.x, rng_d.y)
		var dir := fwd.rotated(Vector3.UP, a)
		var p := player.global_position + dir * d
		p.y = Terrain.height_at(p.x, p.z)
		if Cabin.blocks_ground(p, 1.0) or Shed.is_inside(p) or Terrain.water_level_at(p.x, p.z) > p.y - 0.1:
			continue
		if Schellenbalg.crosses_stream(player.global_position, p, 2.0):
			continue
		if in_view and not Stealth.line_clear(player.get_world_3d(), cam.origin, p + Vector3(0, 1.6, 0), [player.get_rid()]):
			best = p
			continue
		return p
	return best
