class_name BreathFog
extends CPUParticles3D
## Atem in der Kälte (Christian 23.12.2026): draußen, unter Tage und in der ungeheizten Hütte sieht man den eigenen Hauch.
## In Ruhe selten und dünn, nach dem Rennen dicht und schnell, bei Angst flacher und schneller; wer den Atem anhält, sieht nichts –
## und stößt danach eine große Wolke aus. Nur Optik: Gegner richten sich weiter nach dem Hören (Stealth.breath_radius).
## Werte: data/world/live_world.json „breath“. Hängt an der Kamera, die Schwaden bleiben in der Welt stehen.

var player: Player
var cold: float = 0.0          ## 0 = warm … 1 = eisig
var exhaling := false
var breaths: int = 0
var _t: float = 1.0            ## bis zum nächsten Wechsel ein/aus
var _held: float = 0.0
var _check: float = 0.0
var _big := false


static func _cfg(key: String, fallback: float) -> float:
	return float((LiveWorld.data().get("breath", {}) as Dictionary).get(key, fallback))


func _ready() -> void:
	name = "BreathFog"
	position = Vector3(0, -0.13, -0.14)
	amount = 30
	lifetime = 1.9
	local_coords = false
	emitting = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emission_sphere_radius = 0.02
	direction = Vector3(0, -0.22, -1)
	gravity = Vector3(0, 0.16, 0)
	spread = 11.0
	initial_velocity_min = 0.75
	initial_velocity_max = 1.2
	damping_min = 0.5
	damping_max = 0.8
	angle_max = 360.0
	angular_velocity_min = -25.0
	angular_velocity_max = 25.0
	scale_amount_min = 0.7
	scale_amount_max = 1.35
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.16))
	grow.add_point(Vector2(0.4, 0.62))
	grow.add_point(Vector2(1, 1.0))
	scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.12, 0.45, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	color_ramp = ramp
	var q := QuadMesh.new()
	q.size = Vector2(0.34, 0.34)
	var m := mist_mat(_wisp_tex(), Color(0.9, 0.93, 0.97))
	m.set_shader_parameter("keep_scale", true)
	q.material = m
	mesh = q


static var _wisp: ImageTexture


## Material für Dunst aller Art (Atem, Schwaden, Nebelbänke): wird im Lampenlicht nicht grell (shaders/mist.gdshader).
## near = ab wo er vor der Kamera zu sehen ist (von, bis), soft = weicher Übergang in Boden und Wände (m).
static func mist_mat(tex: Texture2D, tint: Color, near: Vector2 = Vector2(0.1, 0.34), soft: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/mist.gdshader")
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("near_from", near.x)
	m.set_shader_parameter("near_to", near.y)
	m.set_shader_parameter("soft", soft)
	return m


## Weicher Fleck mit Schlieren – als runder Punkt sah der Hauch wie ein Lichtball aus.
static func _wisp_tex() -> ImageTexture:
	if _wisp:
		return _wisp
	var n := FastNoiseLite.new()
	n.seed = 23
	n.frequency = 0.045
	n.fractal_octaves = 4
	n.domain_warp_enabled = true
	n.domain_warp_amplitude = 22.0
	var img := Image.create(96, 96, true, Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var r := Vector2(x - 47.5, y - 47.5).length() / 47.5
			var a := pow(clampf(1.0 - r, 0.0, 1.0), 1.2) * smoothstep(-0.25, 0.45, n.get_noise_2d(x, y))
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	img.generate_mipmaps()
	_wisp = ImageTexture.create_from_image(img)
	return _wisp


## Wie kalt ist die Luft vor dem Mund?
static func cold_at(p: Player) -> float:
	var pos := p.global_position
	var out := clampf(_cfg("base", 0.35) + WorldState.snow * 0.35 + WorldState.frost * 0.3 + (0.22 if TimeManager.is_night() else 0.0), 0.0, 1.0)
	if RootChamber.is_inside(pos):
		return 0.3
	var heat := 0.0
	var heated := false
	for n in p.get_tree().get_nodes_in_group("heat_source"):
		if n.has_method("heats_cabin") and bool(n.call("heats_cabin")):
			heated = true
		if n.has_method("heat_at"):
			heat = maxf(heat, float(n.call("heat_at", pos)))
	if Cabin.is_inside(pos):
		return 0.0 if heated or heat > 0.05 else maxf(out - 0.5, 0.0)
	return out * (1.0 - clampf(heat, 0.0, 1.0) * 0.8)


func effort() -> float:
	var e := 0.0
	if player.panting():
		e = 0.35 + 0.65 * (1.0 - clampf(Survival.stamina / 85.0, 0.0, 1.0))
	elif Vector2(player.velocity.x, player.velocity.z).length() > 1.0:
		e = 0.2
	return clampf(maxf(e, player.fear.level * 0.55), 0.0, 1.0)


func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if player == null:
		return
	_check -= delta
	if _check <= 0.0:
		_check = 0.7
		cold = cold_at(player)
	if cold < 0.08 or GameState.dead or EventBus.sleeping:
		exhaling = false
		emitting = false
		return
	if player.holding_breath:
		_held += delta
		exhaling = false
		emitting = false
		_t = 0.05
		_big = _held > 1.5
		return
	_held = 0.0
	_t -= delta
	if _t > 0.0:
		return
	exhaling = not exhaling
	var e := effort()
	var period := lerpf(_cfg("rest_seconds", 3.9), _cfg("run_seconds", 1.15), e) * randf_range(0.92, 1.1)
	if exhaling:
		breaths += 1
		var k := _cfg("strength", 0.065) * lerpf(0.55, 1.0, cold) * lerpf(0.6, 1.0, e) * (1.5 if _big else 1.0)
		color = Color(1, 1, 1, k)
		initial_velocity_min = lerpf(0.7, 1.1, e)
		initial_velocity_max = lerpf(1.05, 1.8, e)
		_t = 1.5 if _big else period * 0.36
		_big = false
		var w := Wind.current
		if w:
			var s := w.at(player.global_position) * (0.0 if Cabin.is_inside(player.global_position) else 0.5)
			gravity = Vector3(w.dir.x * s, 0.16, w.dir.y * s)
	else:
		_t = period * 0.64
	emitting = exhaling
