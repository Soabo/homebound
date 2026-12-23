class_name HouseUse
extends Node3D
## Benutzte Hütte (Christian 23.12.2026): Man sieht, dass hier jemand lebt.
##   – Wer mit nassen Stiefeln hereinkommt, hinterlässt Abdrücke (aus dem Schnee mit Schneeresten), wer stehen bleibt, eine kleine
##     Lache; beides trocknet, ein Hauch Schmutz bleibt bis zum nächsten Tag. Teppiche saugen es auf.
##   – Kocht etwas auf dem Herd, steigt Dampf auf und die Fenster laufen an, zuerst in der Küche (Scheibe: pane.gdshader über HouseMood)
## Nur Optik: kein Körper, kein Schatten. Werte: data/world/live_world.json „house_use“.
## Zweifel hängen sich hier an: nackte Kinderfüße (wet_prints) und eine Hand im Beschlag (pane_hand) – siehe UneaseMore.

const MAX := 110
const MAX_PUDDLES := 10
const GROW := 1.6

static var current: HouseUse

var boots_wet: float = 0.0       ## 0 trocken … 1 tropfnass
var boots_snow: float = 0.0      ## Schnee klebt an den Sohlen
var steam: float = 0.0           ## Dampf im Haus 0..1

var _prints: MultiMeshInstance3D
var _puddles: MultiMeshInstance3D
var _p: Array = []               ## {born, wet, snow, seed, node: 0 Abdruck | 1 Lache, i}
var _next: Array[int] = [0, 0]
var _left := false
var _still: float = 0.0
var _lake: Dictionary = {}       ## Lache, die gerade unter den Stiefeln wächst
var _t: float = 0.0
var _stove: CookStove
var _vapour: CPUParticles3D


static func _cfg(key: String, fallback: float) -> float:
	return float((LiveWorld.data().get("house_use", {}) as Dictionary).get(key, fallback))


static func print_material(kind: String, strength: float = 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/wet_print.gdshader")
	m.render_priority = 1
	m.set_shader_parameter("strength", strength)
	if kind == "puddle":
		m.set_shader_parameter("puddle", true)
	else:
		m.set_shader_parameter("print_tex", load("res://assets/textures/tracks/depth/%s.png" % kind))
	return m


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	name = "HouseUse"
	var boot := load("res://assets/textures/tracks/boot.png") as Texture2D
	_prints = _ring("WetPrints", Vector2(0.31 * float(boot.get_width()) / boot.get_height(), 0.31) * GROW, print_material("boot"), MAX)
	_puddles = _ring("WetPuddles", Vector2(0.62, 0.62), print_material("puddle"), MAX_PUDDLES)
	_connect_player.call_deferred()


func _ring(n: String, size: Vector2, mat: Material, count: int) -> MultiMeshInstance3D:
	var mesh := PlaneMesh.new()
	mesh.size = size
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.name = n
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-14, -4, -12), Vector3(34, 10, 28))   # Hütte, Anbauten, Keller, Dachboden, Schuppen
	mmi.visibility_range_end = 30.0
	add_child(mmi)
	return mmi


func _connect_player() -> void:
	var pl := get_tree().get_first_node_in_group("player")
	if pl and pl.has_signal("stepped") and not pl.is_connected("stepped", _on_step):
		pl.connect("stepped", _on_step)


static func indoors(p: Vector3) -> bool:
	return Cabin.is_inside(p) or Shed.is_inside(p)


# --- Stiefel ----------------------------------------------------------------------------------------------

func _on_step(_gait: String, pos: Vector3) -> void:
	_still = 0.0
	_lake = {}
	if not indoors(pos):
		_soak(pos)
		return
	if boots_wet < 0.06:
		return
	var surface := Footsteps.surface_at(pos)
	if surface != "carpet":   # der Teppich saugt es auf
		_left = not _left
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		var yaw := pl.global_rotation.y if pl else 0.0
		var side := Vector3(cos(yaw), 0, -sin(yaw)) * (0.1 if _left else -0.1)
		add_mark(0, pos + side, yaw + (0.09 if _left else -0.09) + randf_range(-0.05, 0.05), boots_wet, boots_snow, 1.0, _left)
	boots_wet *= _cfg("keep_per_step", 0.87) if surface != "carpet" else 0.6
	boots_snow *= 0.72


## Draußen werden die Stiefel nass – oder laufen sich trocken.
func _soak(pos: Vector3) -> void:
	var g := Terrain.height_at(pos.x, pos.z)
	if Terrain.water_level_at(pos.x, pos.z) > pos.y - 0.02 and pos.y < g + 0.6:
		boots_wet = 1.0
		boots_snow = 0.0
	elif WorldState.snow >= WorldState.config.track_min_snow:
		boots_wet = minf(boots_wet + 0.2, 0.95)
		boots_snow = minf(boots_snow + 0.25, 1.0)
	elif WorldState.wetness > 0.35:
		boots_wet = minf(boots_wet + 0.15, 0.85)
		boots_snow = 0.0
	elif WorldState.frost > 0.4:
		boots_wet = minf(boots_wet + 0.05, 0.4)
		boots_snow = 0.0
	else:
		boots_wet = maxf(boots_wet - 0.05, 0.0)
		boots_snow = 0.0


## kind 0 = Abdruck, 1 = Lache
func add_mark(kind: int, pos: Vector3, yaw: float, wet: float, snow: float, scale: float, mirror: bool = false) -> Dictionary:
	var most := MAX if kind == 0 else MAX_PUDDLES
	var i := _next[kind]
	_next[kind] = (i + 1) % most
	_p = _p.filter(func(e: Dictionary) -> bool: return e["kind"] != kind or e["i"] != i)
	var e := {"kind": kind, "i": i, "born": TimeManager.get_total_hours(), "wet": wet, "snow": snow, "seed": randf(), "at": pos}
	_p.append(e)
	var mm := (_prints if kind == 0 else _puddles).multimesh
	mm.visible_instance_count = maxi(mm.visible_instance_count, i + 1)
	mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(-scale if mirror else scale, 1.0, scale)), pos + Vector3(0, 0.004 + 0.0004 * float(i % 8), 0)))
	_paint(e)
	return e


## Wie nass ist es noch? (trocknet über dry_hours Spielstunden)
func wet_of(e: Dictionary) -> float:
	var hours := TimeManager.get_total_hours() - float(e["born"])
	var dry := _cfg("dry_hours", 2.2) * (1.0 if e["kind"] == 0 else 1.8)
	return float(e["wet"]) * clampf(1.0 - hours / dry, 0.0, 1.0)


func _paint(e: Dictionary) -> Color:
	var hours := TimeManager.get_total_hours() - float(e["born"])
	var melt := clampf(1.0 - hours / 0.5, 0.0, 1.0)
	var dirt := (0.22 if e["kind"] == 0 else 0.0) * float(e["wet"]) * clampf(1.0 - hours / _cfg("dirt_hours", 16.0), 0.0, 1.0)
	var mm := (_prints if e["kind"] == 0 else _puddles).multimesh
	var c := Color(float(e["snow"]) * melt, float(e["seed"]), dirt, wet_of(e))
	mm.set_instance_color(int(e["i"]), c)
	return c


func marks(kind: int) -> int:
	return _p.filter(func(e: Dictionary) -> bool: return e["kind"] == kind and wet_of(e) > 0.02).size()


# --- Takt ----------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_stand(delta)
	_update_steam(delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.8
	for e: Dictionary in _p:
		_paint(e)
	var gone := _cfg("dirt_hours", 16.0)
	_p = _p.filter(func(e: Dictionary) -> bool: return TimeManager.get_total_hours() - float(e["born"]) < gone)


## Tropfnass stehen geblieben: unter den Stiefeln wächst eine kleine Lache.
func _stand(delta: float) -> void:
	_still += delta
	if _still < 2.5 or boots_wet < 0.4 and _lake.is_empty():
		return
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null or not pl.is_on_floor() or not indoors(pl.global_position) or Footsteps.surface_at(pl.global_position) == "carpet":
		return
	if _lake.is_empty():
		_lake = add_mark(1, pl.global_position, randf() * TAU, 0.05, 0.0, randf_range(0.75, 1.1))
	if float(_lake["wet"]) < 0.9 and boots_wet > 0.12:
		_lake["wet"] = float(_lake["wet"]) + delta * 0.09
		_lake["born"] = TimeManager.get_total_hours()
		boots_wet -= delta * 0.07
		boots_snow = maxf(boots_snow - delta * 0.15, 0.0)
		_paint(_lake)


# --- Dampf und Beschlag ------------------------------------------------------------------------------------------

func stove() -> CookStove:
	if not is_instance_valid(_stove):
		_stove = get_tree().get_first_node_in_group("cook_stove") as CookStove
	return _stove


func cooking() -> bool:
	var s := stove()
	return s != null and s.lit() and s.pot != null


func _update_steam(delta: float) -> void:
	var on := cooking()
	steam = move_toward(steam, 1.0 if on else 0.0, delta / (_cfg("fog_rise_seconds", 50.0) if on else _cfg("fog_fall_seconds", 150.0)))
	var s := stove()
	if s and _vapour == null:
		_vapour = _build_vapour()
		add_child(_vapour)
		_vapour.global_position = s.to_global(s.anchor) + Vector3(0, 0.12, 0)
	if _vapour and _vapour.emitting != on:
		_vapour.emitting = on


static func _build_vapour() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "StoveVapour"
	p.amount = 16
	p.lifetime = 2.6
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.06
	p.direction = Vector3.UP
	p.spread = 9.0
	p.gravity = Vector3(0.02, 0.08, 0.02)
	p.initial_velocity_min = 0.22
	p.initial_velocity_max = 0.38
	p.angle_max = 360.0
	p.angular_velocity_max = 25.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.3))
	grow.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])
	p.color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(0.42, 0.42)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = ParticlesKit._soft_dot()
	m.albedo_color = Color(0.85, 0.88, 0.9)
	m.vertex_color_use_as_albedo = true
	m.proximity_fade_enabled = true
	m.proximity_fade_distance = 0.2
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Beschlag an einem Fenster 0..1: Dampf (nah am Herd zuerst) oder, wenn drinnen geheizt wird und es draußen kalt ist, ein schmaler Rand.
func fog_at(at: Vector3) -> float:
	var s := stove()
	var f := 0.0
	if s and steam > 0.0:
		var d := s.to_global(s.anchor).distance_to(at)
		f = steam * lerpf(1.0, _cfg("fog_far", 0.4), smoothstep(2.5, 9.0, d))
	if WorldState.snow > 0.2 or WorldState.frost > 0.3:
		for h in get_tree().get_nodes_in_group("heat_source"):
			if h.has_method("heats_cabin") and bool(h.call("heats_cabin")) and Cabin.is_inside((h as Node3D).global_position + Vector3(0, 1, 0)):
				f = maxf(f, _cfg("fog_heated", 0.24))
				break
	return f
