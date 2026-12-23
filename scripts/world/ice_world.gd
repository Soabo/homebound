class_name IceWorld
extends Node3D
## Eis am Wasser (Christian 23.12.2026). Das Eis selbst zeichnen die Shader (water.gdshader: Ufereis, Schollen; ground.gdshader:
## gefrorene Pfützen) aus WorldState.ice. Hier lebt, was sich dabei bewegt:
##   – Löcher: Wer hineinwatet oder am Bach Wasser holt, bricht das Eis; Schollen treiben, nach ein paar Stunden ist es wieder zu
##   – Pfützen knacken beim Drauftreten und behalten einen Sprung
##   – Singende Seen: in kalten Nächten zwitschert und grollt weit weg das Eis (das gibt es wirklich)
##   – Brechendes Eis hören Gegner (Christian 23.12.): Weite „noise_…“, geduckt leiser, Wind und Regen übertönen
## Sonst ändert sich am Verhalten nichts: gleiche Wassertiefen, der Bach bleibt in der Mitte offen (der Schellenbalg scheut ihn weiter).
## Werte: data/world/live_world.json „ice“, Wachstum: WorldConfig ice_*.

const MAX_HOLES := 24
const MAX_CRACKS := 24

static var current: IceWorld

var holes: Array = []            ## {at: Vector2, r, born (Spielstunde)}
var _cracks: MultiMeshInstance3D
var _crack_at: PackedVector3Array = PackedVector3Array()
var _crack_next: int = 0
var _t: float = 0.0
var _sing_t: float = 40.0
var _rng := RandomNumberGenerator.new()


static func _cfg(key: String, fallback: Variant) -> Variant:
	return (LiveWorld.data().get("ice", {}) as Dictionary).get(key, fallback)


## Reichweite des Eises vom Ufer (m) bei vollem Eis: stream | lake | pool
static func reach(kind: String) -> float:
	return float(_cfg("reach_" + kind, 0.0))


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	name = "IceWorld"
	_rng.randomize()
	_cracks = MultiMeshInstance3D.new()
	_cracks.name = "PuddleCracks"
	var q := PlaneMesh.new()
	q.size = Vector2(0.75, 0.75)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/gen/ice_crack.png")
	m.albedo_color = Color(0.85, 0.9, 0.94, 0.8)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.4
	q.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = MAX_CRACKS
	mm.visible_instance_count = 0
	_cracks.multimesh = mm
	_cracks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cracks.custom_aabb = AABB(Vector3(-1200, -300, -1200), Vector3(2400, 900, 2400))
	add_child(_cracks)
	_connect_player.call_deferred()


func _connect_player() -> void:
	var pl := get_tree().get_first_node_in_group("player")
	if pl and pl.has_signal("stepped") and not pl.is_connected("stepped", _on_step):
		pl.connect("stepped", _on_step)


# --- Wo liegt Eis? ----------------------------------------------------------------------------------------

## Abstand zum Rand der Wasserfläche und Reichweite des Eises (wie UV2 im Netz); (-1, 0) = hier ist kein Wasser.
static func shore_at(x: float, z: float) -> Vector2:
	var q := Vector2(x, z)
	for l: Dictionary in WorldMap.lakes():
		var d := float(l["r"]) * 1.03 - (l["pos"] as Vector2).distance_to(q)
		if d > 0.0:
			return Vector2(d, reach("lake"))
	for b: Dictionary in WorldMap.bogs():
		for pool: Vector3 in b["pools"]:
			var d := pool.z * 0.92 - Vector2(pool.x, pool.y).distance_to(q)
			if d > 0.0:
				return Vector2(d, reach("pool"))
	for l: Dictionary in WorldMap.dam_lakes():
		if z > float(l["z_up"]) and z < float(l["z_dam"]):
			var cx := Terrain.stream_x_at(z)
			var d := minf(x - (cx - WorldMap.dam_half_width(l, z, -1.0) - 0.6), cx + WorldMap.dam_half_width(l, z, 1.0) + 0.6 - x)
			return Vector2(d, reach("lake")) if d > 0.0 else Vector2(-1.0, 0.0)
	var sd := Terrain.WATER_HALF_WIDTH - absf(x - Terrain.stream_x_at(z))
	return Vector2(sd, reach("stream")) if sd > 0.0 and z > Terrain.STREAM_START else Vector2(-1.0, 0.0)


## Trägt das Wasser hier (ungefähr) eine Eisplatte?
static func ice_at(x: float, z: float) -> bool:
	var s := shore_at(x, z)
	return s.x >= 0.0 and s.x < s.y * WorldState.ice


## Gefrorene Pfütze auf dem Weg? Rechnet die Stelle aus ground.gdshader nach (0..1).
static func puddle_at(x: float, z: float) -> float:
	var frozen := smoothstep(0.25, 0.6, WorldState.ice) * (1.0 - smoothstep(0.25, 0.6, WorldState.wetness))
	if frozen <= 0.01 or WorldMap.trail_info(x, z).x > 1.5 and Terrain.road_distance(x, z) > 3.0:
		return 0.0
	var amount := 1.0 - Terrain.ground_color(x, z, Terrain.height_at(x, z), 1.0).a
	var up: Vector3 = SnowTracks.ground(Vector3(x, 0, z))[1]
	return smoothstep(0.62, 0.645, hollow_at(Vector2(x, z)) * smoothstep(0.94, 0.985, up.y)) * smoothstep(0.55, 0.75, amount) * frozen


## Senken im Weg (wie hollow_at in ground.gdshader, bis auf die letzte Stelle gleich)
static func hollow_at(p: Vector2) -> float:
	return _inoise(p * 0.21) * 0.58 + _inoise(p * 0.63 + Vector2(17, 17)) * 0.30 + _inoise(p * 2.3 + Vector2(5, 5)) * 0.12


static func _ihash(cx: int, cy: int) -> float:
	var h := (((cx & 0xFFFFFFFF) * 374761393) + ((cy & 0xFFFFFFFF) * 668265263)) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 65535) / 65535.0


static func _inoise(p: Vector2) -> float:
	var x := floori(p.x)
	var y := floori(p.y)
	var fx := p.x - x
	var fy := p.y - y
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uy := fy * fy * (3.0 - 2.0 * fy)
	return lerpf(lerpf(_ihash(x, y), _ihash(x + 1, y), ux), lerpf(_ihash(x, y + 1), _ihash(x + 1, y + 1), ux), uy)


# --- Löcher ---------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.12
		_wade()
		_update_holes()
	_sing(delta)


## Watet der Spieler durch eine Eisfläche? Dann bricht sie unter ihm.
func _wade() -> void:
	if WorldState.ice < 0.05:
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null:
		return
	var at := p.global_position
	var wl := Terrain.water_level_at(at.x, at.z)
	if wl > at.y + 0.02 and wl < at.y + 2.5 and ice_at(at.x, at.z):
		if break_at(at):
			_noise("noise_break", (p as Player) != null and (p as Player).crouching())


## Gegner (und die Schleich-Anzeige) hören es.
func _noise(key: String, soft: bool) -> void:
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null:
		return
	var r := float(_cfg(key, 0.0)) * lerpf(0.5, 1.0, WorldState.ice) * (float(_cfg("noise_sneak", 0.5)) if soft else 1.0)
	pl.make_noise(r * (1.0 - Stealth.mask_at(pl.global_position)))


## Am Bach Wasser holen: das Randeis durchstoßen
func fetch_at(at: Vector3) -> void:
	if break_at(at):
		_noise("noise_fetch", false)


## Eis an dieser Stelle brechen (mit Klang). false = hier ist keines oder es ist schon offen.
func break_at(at: Vector3) -> bool:
	if WorldState.ice < 0.05:
		return false
	var q := Vector2(at.x, at.z)
	var r := float(_cfg("hole_radius", 0.62))
	for h: Dictionary in holes:
		if (h["at"] as Vector2).distance_to(q) < r * 0.7 and _open(h) > 0.75:
			return false
	var near_ice := false
	for off: Vector2 in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r), Vector2(r, 0) * 1.6, Vector2(-r, 0) * 1.6]:
		near_ice = near_ice or ice_at(q.x + off.x, q.y + off.y)
	if not near_ice:
		return false
	holes.append({"at": q, "r": r * _rng.randf_range(0.9, 1.25), "born": TimeManager.get_total_hours()})
	if holes.size() > MAX_HOLES:
		holes.pop_front()
	SoundBank.play_rec(get_parent(), "ice_break", at + Vector3(0, 0.2, 0), lerpf(-14.0, -5.0, WorldState.ice), 50.0)
	_update_holes()
	return true


## 1 = frisch gebrochen, 0 = wieder zugefroren
func _open(h: Dictionary) -> float:
	var hours := TimeManager.get_total_hours() - float(h["born"])
	return clampf(1.15 - hours / maxf(float(_cfg("refreeze_hours", 5.0)), 0.1), 0.0, 1.0)


func _update_holes() -> void:
	holes = holes.filter(func(h: Dictionary) -> bool: return _open(h) > 0.0)
	var ter := get_parent().get_node_or_null("Terrain") as Terrain
	if ter == null:
		return
	var arr := PackedVector4Array()
	for h: Dictionary in holes:
		arr.append(Vector4((h["at"] as Vector2).x, (h["at"] as Vector2).y, float(h["r"]), _open(h)))
	var n := arr.size()
	arr.resize(MAX_HOLES)
	for m in ter.water_mats():
		m.set_shader_parameter("holes", arr)
		m.set_shader_parameter("hole_count", n)


# --- Pfützen ---------------------------------------------------------------------------------------------------

func _on_step(gait: String, pos: Vector3) -> void:
	if WorldState.ice < 0.3 or Cabin.is_inside(pos) or absf(pos.y - Terrain.height_at(pos.x, pos.z)) > 0.5:
		return
	if puddle_at(pos.x, pos.z) < 0.5:
		return
	var old := false
	for i in _crack_at.size():
		old = old or _crack_at[i].distance_to(pos) < 0.45
	SoundBank.play_rec(get_parent(), "ice_tick", pos, (-22.0 if gait == "sneak" else -15.0) - (6.0 if old else 0.0), 30.0)
	if not old:
		_add_crack(pos)
		_noise("noise_puddle", gait == "sneak")


func _add_crack(pos: Vector3) -> void:
	var g := SnowTracks.ground(pos)
	var up: Vector3 = g[1]
	var tilt := Basis(Quaternion(Vector3.UP, up)) if up.y < 0.9999 else Basis()
	var s := _rng.randf_range(0.7, 1.25)
	var mm := _cracks.multimesh
	mm.set_instance_transform(_crack_next, Transform3D(tilt * Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(s, 1, s)), Vector3(pos.x, float(g[0]), pos.z) + up * 0.015))
	mm.set_instance_color(_crack_next, Color.WHITE)
	if _crack_at.size() <= _crack_next:
		_crack_at.append(pos)
	else:
		_crack_at[_crack_next] = pos
	mm.visible_instance_count = _crack_at.size()
	_crack_next = (_crack_next + 1) % MAX_CRACKS


# --- Singende Seen -----------------------------------------------------------------------------------------------

func _sing(delta: float) -> void:
	# getaut: Sprünge verschwinden mit dem Eis
	if WorldState.ice < 0.2 and not _crack_at.is_empty():
		_crack_at.clear()
		_crack_next = 0
		_cracks.multimesh.visible_instance_count = 0
	_sing_t -= delta
	if _sing_t > 0.0:
		return
	var ev: Array = _cfg("sing_every_seconds", [45, 170])
	_sing_t = _rng.randf_range(float(ev[0]), float(ev[1]))
	if GameState.slot < 0 or not TimeManager.is_night():
		return
	sing()


## Der nächste größere See singt einmal. false = zu warm oder keiner in Hörweite.
func sing() -> bool:
	if WorldState.ice < float(_cfg("sing_from", 0.55)) or WorldState.weather == "storm" or WorldState.weather == "rain":
		return false
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p == null or Cabin.is_inside(p.global_position):
		return false
	var dist: Array = _cfg("sing_distance", [30, 420])
	var here := Vector2(p.global_position.x, p.global_position.z)
	var spots: Array[Vector2] = []
	for l: Dictionary in WorldMap.lakes():
		spots.append(l["pos"])
	for l: Dictionary in WorldMap.dam_lakes():
		var z := lerpf(float(l["z_up"]), float(l["z_dam"]), 0.7)
		spots.append(Vector2(Terrain.stream_x_at(z), z))
	spots.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(here) < b.distance_to(here))
	if spots.is_empty() or spots[0].distance_to(here) > float(dist[1]):
		return false
	# von weit weg kommt es aus der Richtung des Sees, aber so nah am Ohr, dass man es gerade noch hört
	var d := spots[0].distance_to(here)
	var far := inverse_lerp(float(dist[0]), float(dist[1]), clampf(d, float(dist[0]), float(dist[1])))
	var to := (spots[0] - here).normalized() if d > 1.0 else Vector2.RIGHT
	var at := Vector3(here.x + to.x * minf(d, 26.0), p.global_position.y + 1.0, here.y + to.y * minf(d, 26.0))
	return SoundBank.play_rec(get_parent(), "ice_sing", at, lerpf(-6.0, -20.0, far), 90.0)
