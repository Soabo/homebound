class_name IntroOffice
extends Node3D
## Das Büro im Intro (Christian 24.12.2026: Regentropfen waren im Gebäude zu sehen, Szene schöner machen, seine Modelle nutzen).
## Erdgeschoss bei ReZort, abends: Christian ist der Letzte. Draußen liegt ein richtiger Parkplatz im Regen – dort steht nur noch sein
## Opel unter der Laterne –, dahinter Straße und Häuser. Der Regen fällt senkrecht und nur jenseits der Scheibe (`RAIN_Z`); auf dem Glas
## laufen Tropfen (shaders/rain_glass.gdshader). Während des Gesprächs fährt hinten ein Sattelzug vorbei (`pass_truck`), ohne Kommentar.
## Wichtig: Alles hinter der Scheibe muss undurchsichtig sein, sonst fehlt es im gebrochenen Bild.

const T := "res://assets/textures/house/"
const X0 := -3.3        ## linke Wand
const X1 := 2.7         ## rechte Wand
const Z0 := -1.4        ## Fensterwand innen
const Z1 := 3.4
const H := 2.75
const WIN := Rect2(-1.75, 0.95, 3.35, 1.35)      ## Fensteröffnung (x, y, Breite, Höhe)
const GLASS_Z := -1.47
const GROUND := -0.12
const RAIN_Z := Vector2(-16.0, -2.4)             ## Regen fällt nur in diesem Bereich (z)
const OPEL := Vector3(6.6, GROUND, -14.4)
const LAMP := Vector3(8.3, GROUND, -15.4)
const ROAD_Z := -25.0
const OUT := 2                                    ## Lichtebene draußen

var phone_pos := Vector3.ZERO
var phone_screen: StandardMaterial3D
var phone_name: Label3D
var phone_state: Label3D
var clock: Label3D
var lamp: OmniLight3D
var rain: Array[CPUParticles3D] = []
var env: Environment
var panes: Array[MeshInstance3D] = []
var _bolt: DirectionalLight3D
var _bolt_in: OmniLight3D
var _truck: Node3D
var _outside: Node3D
var _street: OmniLight3D
var _rng := RandomNumberGenerator.new()


func build(phone_at: Vector3, office_clock: String) -> void:
	phone_pos = phone_at
	_rng.seed = 1842
	_environment()
	_shell()
	_window()
	_yard()
	_houses()
	_rain()
	_desk(office_clock)
	_phone()
	_desk_lamp()
	_room()


# --- Hilfen --------------------------------------------------------------------------------------------

static func _c(c: Color, rough: float = 0.8, metal: float = 0.0) -> StandardMaterial3D:
	return BuildKit.color_mat(c, rough, metal)


func _b(from: Vector3, to: Vector3, mat: Material, parent: Node = self) -> MeshInstance3D:
	return BuildKit.box_mm(parent, from, to, mat, false)


static func _pic(file: String, glow: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(T + file)
	m.roughness = 0.9
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if glow > 0.0:
		m.albedo_color = Color(0.05, 0.05, 0.05)
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission = Color.WHITE
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission_energy_multiplier = glow
		m.roughness = 0.6
		m.metallic_specular = 0.0
	return m


## Flache Tafel mit Bild, Vorderseite +z
static func _quad(parent: Node, size: Vector2, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	q.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func text3d(parent: Node, text: String, pos: Vector3, height: float, col: Color, rot := Vector3.ZERO) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UiStyle.font("ui_bold")
	l.font_size = 64
	l.pixel_size = height / 64.0
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	l.rotation_degrees = rot
	l.shaded = false
	parent.add_child(l)
	return l


## Viele gleiche Kästchen in einem Zeichenaufruf
static func _many(parent: Node, size: Vector3, at: Array[Vector3], mat: Material, scales: Array = []) -> MultiMeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = bm
	mm.instance_count = at.size()
	for i in at.size():
		var b := Basis() if scales.is_empty() else Basis().scaled(scales[i])
		mm.set_instance_transform(i, Transform3D(b, at[i]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# --- Raum ----------------------------------------------------------------------------------------------

func _environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.022, 0.028, 0.045)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.36, 0.48)
	env.ambient_light_energy = 0.2
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	we.environment = env
	add_child(we)


func _shell() -> void:
	var wall := _c(Color(0.42, 0.42, 0.41), 0.95)
	var ceil_m := _c(Color(0.36, 0.36, 0.36), 0.95)
	var floor_m := BuildKit.tex_mat("fabric", 0.8, Color(0.34, 0.37, 0.42))
	var trim := _c(Color(0.16, 0.17, 0.19), 0.6)
	_b(Vector3(X0, -0.05, Z0), Vector3(X1, 0, Z1), floor_m)
	_b(Vector3(X0, H, Z0 - 0.15), Vector3(X1, H + 0.06, Z1), ceil_m)
	_b(Vector3(X0 - 0.1, 0, Z0 - 0.15), Vector3(X0, H, Z1), wall)
	_b(Vector3(X1, 0, Z0 - 0.15), Vector3(X1 + 0.1, H, Z1), wall)
	_b(Vector3(X0, 0, Z1), Vector3(X1, H, Z1 + 0.1), wall)
	# Fensterwand mit Öffnung
	var w0 := WIN.position.x
	var w1 := WIN.end.x
	_b(Vector3(X0, 0, Z0 - 0.15), Vector3(X1, WIN.position.y, Z0), wall)
	_b(Vector3(X0, WIN.end.y, Z0 - 0.15), Vector3(X1, H, Z0), wall)
	_b(Vector3(X0, WIN.position.y, Z0 - 0.15), Vector3(w0, WIN.end.y, Z0), wall)
	_b(Vector3(w1, WIN.position.y, Z0 - 0.15), Vector3(X1, WIN.end.y, Z0), wall)
	# Sockelleisten
	_b(Vector3(X0, 0, Z0), Vector3(X1, 0.07, Z0 + 0.015), trim)
	_b(Vector3(X0, 0, Z0), Vector3(X0 + 0.015, 0.07, Z1), trim)
	_b(Vector3(X1 - 0.015, 0, Z0), Vector3(X1, 0.07, Z1), trim)
	# Deckenraster und eine ausgeschaltete Leuchte
	for i in 5:
		_b(Vector3(X0, H - 0.008, Z0 + 0.8 * i + 0.4), Vector3(X1, H, Z0 + 0.8 * i + 0.425), trim)
	for i in 7:
		_b(Vector3(X0 + 0.8 * i + 0.5, H - 0.008, Z0), Vector3(X0 + 0.8 * i + 0.525, H, Z1), trim)
	_b(Vector3(-0.9, H - 0.05, 0.3), Vector3(0.5, H - 0.008, 0.55), _c(Color(0.55, 0.56, 0.56), 0.5))


func _window() -> void:
	var frame := _c(Color(0.5, 0.51, 0.52), 0.45)
	var rubber := _c(Color(0.05, 0.05, 0.055), 0.8)
	var a := WIN.position
	var b := WIN.end
	var z0 := GLASS_Z - 0.03
	var z1 := GLASS_Z + 0.035
	var f := 0.055
	_b(Vector3(a.x, a.y, z0), Vector3(b.x, a.y + f, z1), frame)
	_b(Vector3(a.x, b.y - f, z0), Vector3(b.x, b.y, z1), frame)
	# drei Scheiben: schmale Kippflügel außen, große Mitte rechts vom Bildschirm
	var posts := [a.x, a.x + 1.12, a.x + 2.24, b.x - f]
	for i in posts.size():
		var x: float = posts[i]
		_b(Vector3(x, a.y, z0), Vector3(x + f, b.y, z1), frame)
	for i in 3:
		var x0: float = posts[i] + f
		var x1: float = posts[i + 1]
		var y0 := a.y + f
		var y1 := b.y - f
		for r: Array in [[x0, y0, x1, y0 + 0.008], [x0, y1 - 0.008, x1, y1], [x0, y0, x0 + 0.008, y1], [x1 - 0.008, y0, x1, y1]]:
			_b(Vector3(r[0], r[1], GLASS_Z - 0.008), Vector3(r[2], r[3], GLASS_Z + 0.008), rubber)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/rain_glass.gdshader")
		m.set_shader_parameter("size", Vector2(x1 - x0, y1 - y0))
		m.set_shader_parameter("seed", float(i) * 3.1 + 1.0)
		var g := _quad(self, Vector2(x1 - x0, y1 - y0), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, GLASS_Z), m)
		g.name = "Pane%d" % i
		panes.append(g)
	BuildKit.box(self, Vector3(0.02, 0.12, 0.03), Vector3(posts[1] + f * 0.5, 1.55, z1 + 0.015), _c(Color(0.7, 0.71, 0.72), 0.3, 0.7), false)
	# Fensterbank, Heizkörper darunter
	_b(Vector3(a.x - 0.05, a.y - 0.03, Z0 - 0.1), Vector3(b.x + 0.05, a.y, Z0 + 0.12), _c(Color(0.6, 0.6, 0.58), 0.4))
	var rad := _c(Color(0.58, 0.58, 0.56), 0.4)
	for i in 14:
		_b(Vector3(-3.0 + i * 0.085, 0.16, Z0 + 0.03), Vector3(-2.94 + i * 0.085, 0.76, Z0 + 0.1), rad)
	# hochgezogene Jalousie
	var slat := _c(Color(0.5, 0.5, 0.48), 0.5)
	for i in 9:
		BuildKit.box(self, Vector3(WIN.size.x - 0.04, 0.004, 0.045), Vector3((a.x + b.x) * 0.5, b.y - 0.02 - i * 0.012, Z0 + 0.03), slat, false, Vector3(8, 0, 0))
	BuildKit.cylinder(self, 0.0025, 0.95, Vector3(b.x - 0.12, b.y - 0.55, Z0 + 0.05), slat, false)


# --- Draußen -------------------------------------------------------------------------------------------

func _yard() -> void:
	_outside = Node3D.new()
	_outside.name = "Outside"
	add_child(_outside)
	var wet := StandardMaterial3D.new()      # nasser Asphalt: dunkel, spiegelt die Lichter
	wet.albedo_color = Color(0.05, 0.053, 0.06)
	wet.roughness = 0.24
	wet.metallic_specular = 0.75
	if ResourceLoader.exists("res://assets/textures/ground/gravel_normal.jpg"):
		wet.normal_enabled = true
		wet.normal_texture = load("res://assets/textures/ground/gravel_normal.jpg")
		wet.normal_scale = 0.55
		wet.uv1_triplanar = true
		wet.uv1_scale = Vector3.ONE / 2.6
	_b(Vector3(-45, GROUND - 0.1, -48), Vector3(45, GROUND, -1.7), wet, _outside)
	var line := _c(Color(0.42, 0.42, 0.4), 0.7)
	for i in 9:
		var x := -10.4 + i * 2.7
		_b(Vector3(x - 0.05, GROUND, -16.8), Vector3(x + 0.05, GROUND + 0.006, -12.0), line, _outside)
	# Bordstein, Hecke, Straße
	_b(Vector3(-45, GROUND, -17.6), Vector3(45, GROUND + 0.12, -17.3), _c(Color(0.25, 0.25, 0.25), 0.8), _outside)
	var hedge := _c(Color(0.05, 0.075, 0.045), 1.0)
	for i in 16:
		var x := -22.0 + i * 2.9
		if absf(x - 1.0) < 2.6:
			continue        # Ausfahrt
		BuildKit.sphere(_outside, 0.75, Vector3(x, GROUND + 0.35, -18.4 + _rng.randf_range(-0.2, 0.2)), hedge, Vector3(2.1, _rng.randf_range(0.75, 0.95), 0.8), 10)
	for i in 12:
		_b(Vector3(-36 + i * 6.0, GROUND, ROAD_Z - 0.06), Vector3(-33 + i * 6.0, GROUND + 0.006, ROAD_Z + 0.06), line, _outside)
	# sein Opel – das letzte Auto auf dem Platz
	var car := VehicleModel.build(_outside, "opel_insignia", false)
	car.name = "Opel"
	car.position = OPEL
	car.rotation_degrees.y = 52.0
	var glint := OmniLight3D.new()           # Licht aus dem Bürofenster nebenan: man erkennt den Wagen
	glint.light_color = Color(0.8, 0.88, 1.0)
	glint.light_energy = 3.0
	glint.omni_range = 7.0
	glint.position = OPEL + Vector3(0.6, 2.6, 4.6)
	_outside.add_child(glint)
	# Fahrrad am Bügel, Bank am Eingang
	var bike := VehicleModel.build(_outside, "bicycle", false)
	bike.position = Vector3(-4.7, GROUND, -9.0)
	bike.rotation_degrees.y = 12.0
	for sx: float in [-0.35, 0.35]:
		BuildKit.cylinder(_outside, 0.022, 0.8, Vector3(-4.7 + sx, GROUND + 0.4, -9.15), _c(Color(0.45, 0.46, 0.48), 0.3, 0.7), false)
	BuildKit.box(_outside, Vector3(0.74, 0.044, 0.044), Vector3(-4.7, GROUND + 0.8, -9.15), _c(Color(0.45, 0.46, 0.48), 0.3, 0.7), false)
	var bench := VehicleModel.build(_outside, "park_bench", false)
	bench.position = Vector3(-8.0, GROUND, -11.5)
	bench.rotation_degrees.y = 25.0
	# Laternen: eine am Parkplatz (wirft Licht), eine Reihe an der Straße
	_street = _lantern(LAMP, 5.2, -1.0, true)
	for i in 6:
		_lantern(Vector3(-27.0 + i * 10.5, GROUND, ROAD_Z - 4.0), 6.5, 1.0, false)
	var fill := OmniLight3D.new()            # Schein der Straßenlampen
	fill.light_color = Color(1.0, 0.7, 0.42)
	fill.light_energy = 1.6
	fill.omni_range = 26.0
	fill.position = Vector3(-6, 5.0, ROAD_Z - 2.0)
	_outside.add_child(fill)


func _lantern(at: Vector3, h: float, side: float, light: bool) -> OmniLight3D:
	var pole := _c(Color(0.12, 0.125, 0.13), 0.5, 0.4)
	BuildKit.cylinder(_outside, 0.055, h, at + Vector3(0, h * 0.5, 0), pole, false, Vector3.ZERO, 0.04, 8)
	BuildKit.box(_outside, Vector3(1.1, 0.05, 0.05), at + Vector3(side * 0.5, h, 0), pole, false)
	BuildKit.box(_outside, Vector3(0.55, 0.09, 0.22), at + Vector3(side * 1.1, h, 0), pole, false)
	BuildKit.box(_outside, Vector3(0.44, 0.03, 0.16), at + Vector3(side * 1.1, h - 0.055, 0), BuildKit.emissive_mat(Color(1.0, 0.74, 0.42), 5.0 if light else 3.2), false)
	if not light:
		return null
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.46)
	l.light_energy = 13.0
	l.omni_range = 13.0
	l.omni_attenuation = 0.9
	l.position = at + Vector3(side * 1.1, h - 0.25, 0)
	_outside.add_child(l)
	return l


## Häuserzeile jenseits der Straße: dunkle Körper mit Satteldach, ein paar Fenster brennen.
func _houses() -> void:
	var cols := [Color(0.1, 0.1, 0.11), Color(0.12, 0.1, 0.09), Color(0.085, 0.09, 0.1)]
	var roof := _c(Color(0.045, 0.04, 0.042), 0.9)
	var lit: Array[Vector3] = []
	var cold: Array[Vector3] = []
	var dark: Array[Vector3] = []
	var x := -40.0
	while x < 40.0:
		var w := _rng.randf_range(7.0, 11.0)
		var h := _rng.randf_range(4.8, 7.6)
		var z := -35.0 - _rng.randf_range(0.0, 3.0)
		_b(Vector3(x, GROUND, z - 7.0), Vector3(x + w, GROUND + h, z), _c(cols[_rng.randi() % 3], 0.95), _outside)
		var pr := PrismMesh.new()
		pr.size = Vector3(w + 0.8, 2.6, 7.8)
		pr.material = roof
		var mi := MeshInstance3D.new()
		mi.mesh = pr
		mi.position = Vector3(x + w * 0.5, GROUND + h + 1.3, z - 3.5)
		_outside.add_child(mi)
		var nx := int(w / 2.2)
		for fl in int(h / 2.5):
			for k in nx:
				var p := Vector3(x + (k + 0.5) * w / nx, GROUND + 1.5 + fl * 2.6, z + 0.03)
				var r := _rng.randf()
				if r < 0.3:
					lit.append(p)
				elif r < 0.36:
					cold.append(p)
				else:
					dark.append(p)
		x += w + _rng.randf_range(0.6, 3.5)
	_many(_outside, Vector3(0.95, 1.15, 0.04), lit, BuildKit.emissive_mat(Color(1.0, 0.72, 0.38), 1.5))
	_many(_outside, Vector3(0.95, 1.15, 0.04), cold, BuildKit.emissive_mat(Color(0.5, 0.66, 1.0), 1.1))
	_many(_outside, Vector3(0.95, 1.15, 0.04), dark, _c(Color(0.02, 0.022, 0.03), 0.2))


## Regen: fällt genau senkrecht (keine Streuung), damit kein Tropfen durch die Wand nach drinnen kommt.
func _rain() -> void:
	var streak := BoxMesh.new()
	streak.size = Vector3(0.005, 0.42, 0.005)
	streak.material = BuildKit.emissive_mat(Color(0.3, 0.35, 0.44), 0.32)
	_rain_box(700, streak, Vector3(0, 6.5, (RAIN_Z.x + RAIN_Z.y) * 0.5), Vector3(11.0, 0.3, (RAIN_Z.y - RAIN_Z.x) * 0.5))
	# im Schein der Laterne leuchten die Tropfen
	var warm := BoxMesh.new()
	warm.size = Vector3(0.008, 0.36, 0.008)
	warm.material = BuildKit.emissive_mat(Color(1.0, 0.78, 0.5), 0.7)
	_rain_box(170, warm, Vector3(LAMP.x - 1.1, 5.0, LAMP.z), Vector3(2.0, 0.2, 1.6))
	# Aufschlag auf dem Asphalt
	var drop := SphereMesh.new()
	drop.radius = 0.022
	drop.height = 0.03
	drop.radial_segments = 5
	drop.rings = 3
	drop.material = BuildKit.emissive_mat(Color(0.75, 0.66, 0.55), 0.35)
	var s := CPUParticles3D.new()
	s.name = "Splashes"
	s.amount = 150
	s.lifetime = 0.22
	s.preprocess = 1.0
	s.mesh = drop
	s.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	s.emission_box_extents = Vector3(9.0, 0.01, 4.0)
	s.direction = Vector3.UP
	s.spread = 30.0
	s.initial_velocity_min = 0.6
	s.initial_velocity_max = 1.3
	s.gravity = Vector3(0, -9, 0)
	s.position = Vector3(2.0, GROUND + 0.02, -10.5)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outside.add_child(s)


func _rain_box(n: int, mesh: Mesh, at: Vector3, ext: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.name = "Rain%d" % rain.size()
	p.amount = n
	p.lifetime = 0.72
	p.preprocess = 2.0
	p.mesh = mesh
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = ext
	p.direction = Vector3.DOWN
	p.spread = 0.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 9.2
	p.initial_velocity_max = 10.6
	p.position = at
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outside.add_child(p)
	rain.append(p)


## Sattelzug auf der Straße: nur ein Schatten mit Lichtern, der einmal durch das Bild zieht.
func pass_truck(seconds: float = 9.0) -> void:
	if _truck:
		return
	_truck = Node3D.new()
	_truck.name = "PassingTruck"
	_outside.add_child(_truck)
	var m := VehicleModel.build(_truck, "semi_truck", false)
	m.rotation_degrees.y = 90.0      # Front nach +x
	var head := BuildKit.emissive_mat(Color(1.0, 0.95, 0.82), 9.0)
	var tail := BuildKit.emissive_mat(Color(1.0, 0.1, 0.06), 3.0)
	var side := BuildKit.emissive_mat(Color(1.0, 0.55, 0.15), 2.5)
	for z: float in [-1.0, 1.0]:
		BuildKit.box(_truck, Vector3(0.05, 0.18, 0.34), Vector3(8.3, 0.95, z), head, false)
		BuildKit.box(_truck, Vector3(0.05, 0.14, 0.3), Vector3(-8.3, 0.95, z), tail, false)
	for i in 5:
		BuildKit.box(_truck, Vector3(0.12, 0.06, 0.03), Vector3(-7.0 + i * 2.6, 1.05, 1.53), side, false)
	var beam := OmniLight3D.new()
	beam.light_color = Color(1.0, 0.94, 0.8)
	beam.light_energy = 5.0
	beam.omni_range = 12.0
	beam.position = Vector3(11.5, 1.0, 0.8)
	_truck.add_child(beam)
	_truck.position = Vector3(-46.0, GROUND, ROAD_Z + 1.6)
	var tw := create_tween()
	tw.tween_property(_truck, "position:x", 48.0, seconds)
	tw.tween_callback(func() -> void: _truck.visible = false)


## Wetterleuchten: der Himmel und der Platz draußen werden kurz hell, drinnen nur ein Schimmer am Fenster.
func flash() -> void:
	if _bolt == null:
		_bolt = DirectionalLight3D.new()
		_bolt.light_color = Color(0.7, 0.8, 1.0)
		_bolt.rotation_degrees = Vector3(-50, 160, 0)     # von hinten auf die Häuser: Umrisse und nasser Boden
		_bolt.light_energy = 0.0
		_bolt.light_cull_mask = 1 << (OUT - 1)
		add_child(_bolt)
		for n in _outside.find_children("*", "GeometryInstance3D", true, false):
			(n as GeometryInstance3D).layers |= 1 << (OUT - 1)
		_bolt_in = OmniLight3D.new()
		_bolt_in.light_color = Color(0.7, 0.8, 1.0)
		_bolt_in.light_energy = 0.0
		_bolt_in.omni_range = 4.0
		_bolt_in.position = Vector3(-0.1, 1.9, GLASS_Z + 0.35)
		add_child(_bolt_in)
	var tw := create_tween()
	for k: Array in [[1.0, 0.04], [0.15, 0.09], [0.7, 0.04], [0.0, 0.55]]:
		var v: float = k[0]
		tw.tween_property(env, "background_color", Color(0.022, 0.028, 0.045).lerp(Color(0.3, 0.36, 0.5), v), k[1])
		tw.parallel().tween_property(_bolt, "light_energy", v * 1.5, k[1])
		tw.parallel().tween_property(_bolt_in, "light_energy", v * 0.8, k[1])


# --- Schreibtisch --------------------------------------------------------------------------------------

func _desk(office_clock: String) -> void:
	var top := BuildKit.tex_mat("planks_h", 0.9, Color(0.95, 0.85, 0.72))
	var steel := _c(Color(0.1, 0.105, 0.115), 0.5, 0.4)
	var black := _c(Color(0.035, 0.035, 0.04), 0.45)
	_b(Vector3(-1.0, 0.745, -1.14), Vector3(1.0, 0.78, -0.2), top)
	for x: float in [-0.95, 0.95]:
		_b(Vector3(x - 0.025, 0, -1.1), Vector3(x + 0.025, 0.745, -1.05), steel)
		_b(Vector3(x - 0.025, 0, -0.3), Vector3(x + 0.025, 0.745, -0.25), steel)
		_b(Vector3(x - 0.025, 0, -1.1), Vector3(x + 0.025, 0.04, -0.25), steel)
	_b(Vector3(0.5, 0.18, -1.05), Vector3(0.93, 0.74, -0.32), _c(Color(0.3, 0.31, 0.33), 0.6))      # Rollcontainer
	# Bildschirm mit dem Prüfprotokoll
	var mon := Node3D.new()
	mon.name = "Monitor"
	mon.position = Vector3(-0.2, 0.78, -0.86)
	mon.rotation_degrees.y = 4.0
	add_child(mon)
	BuildKit.box(mon, Vector3(0.24, 0.012, 0.17), Vector3(0, 0.006, 0), black, false)
	BuildKit.box(mon, Vector3(0.045, 0.2, 0.025), Vector3(0, 0.1, -0.03), black, false)
	BuildKit.box(mon, Vector3(0.6, 0.37, 0.028), Vector3(0, 0.3, 0), black, false)
	_quad(mon, Vector2(0.575, 0.345), Vector3(0, 0.302, 0.0155), _pic("intro_screen.png", 0.75))
	clock = text3d(mon, office_clock, Vector3(0.248, 0.1405, 0.0165), 0.0155, Color(0.86, 0.9, 1.0))
	BuildKit.box(mon, Vector3(0.006, 0.004, 0.003), Vector3(0.28, 0.122, 0.0145), BuildKit.emissive_mat(Color(0.4, 0.8, 1.0), 2.0), false)
	var note := _c(Color(0.85, 0.76, 0.3), 0.95)
	BuildKit.box(mon, Vector3(0.05, 0.05, 0.001), Vector3(-0.262, 0.465, 0.0155), note, false, Vector3(-6, 0, 4))
	var ml := OmniLight3D.new()
	ml.light_color = Color(0.62, 0.74, 0.98)
	ml.light_energy = 0.5
	ml.omni_range = 1.7
	ml.light_specular = 0.0
	ml.position = Vector3(-0.2, 1.1, -0.6)
	add_child(ml)
	# Tastatur mit einzelnen Tasten, Maus auf Unterlage
	var kb := Node3D.new()
	kb.position = Vector3(-0.2, 0.78, -0.46)
	kb.rotation_degrees.y = 2.0
	add_child(kb)
	BuildKit.box(kb, Vector3(0.44, 0.014, 0.135), Vector3(0, 0.008, 0), black, false, Vector3(3, 0, 0))
	var keys: Array[Vector3] = []
	for r in 5:
		for c in 21:
			if c == 15 or (r == 4 and c > 3 and c < 10):
				continue
			keys.append(Vector3(-0.206 + c * 0.0206, 0.0175 + (2 - r) * 0.0013, -0.05 + r * 0.0245))
	_many(kb, Vector3(0.0175, 0.007, 0.0205), keys, _c(Color(0.1, 0.105, 0.115), 0.55))
	BuildKit.box(kb, Vector3(0.118, 0.007, 0.0205), Vector3(-0.071, 0.0149, 0.048), _c(Color(0.1, 0.105, 0.115), 0.55), false)
	BuildKit.box(self, Vector3(0.2, 0.003, 0.18), Vector3(0.13, 0.7815, -0.46), _c(Color(0.07, 0.08, 0.1), 0.95), false)
	BuildKit.sphere(self, 0.03, Vector3(0.13, 0.79, -0.46), black, Vector3(1.0, 0.62, 1.75), 14)
	_mug(Vector3(-0.68, 0.78, -0.52))
	VehicleModel.prop(self, "water_glass", Vector3(-0.8, 0.78, -0.72))
	# Papierstapel mit Laufzettel, Stift
	var paper := _c(Color(0.62, 0.61, 0.57), 0.95)
	for i in 9:
		BuildKit.box(self, Vector3(0.21, 0.0035, 0.297), Vector3(0.62 + _rng.randf_range(-0.012, 0.012), 0.782 + i * 0.0036, -0.76), paper, false, Vector3(0, _rng.randf_range(-7, 7), 0))
	_quad(self, Vector2(0.21, 0.297), Vector3(0.62, 0.8145, -0.76), _pic("intro_sheet.png"), Vector3(-90, 5, 0))
	BuildKit.cylinder(self, 0.0045, 0.14, Vector3(0.66, 0.8195, -0.7), _c(Color(0.08, 0.12, 0.3), 0.35), false, Vector3(90, 35, 0), -1.0, 8)
	# Kinderzeichnung, an die Fensterbank gelehnt: Hütte, Sonne, vier Leute – „PAPA“
	var dr := Node3D.new()
	dr.name = "KidsDrawing"
	dr.position = Vector3(0.36, 0.9, -1.1)
	dr.rotation_degrees = Vector3(-14, -8, 1.5)
	add_child(dr)
	BuildKit.box(dr, Vector3(0.3, 0.216, 0.0012), Vector3.ZERO, paper, false)
	_quad(dr, Vector2(0.3, 0.216), Vector3(0, 0, 0.0012), _pic("intro_drawing.jpg"))


func _mug(at: Vector3) -> void:
	var red := _c(Color(0.42, 0.08, 0.07), 0.35)
	BuildKit.lathe(self, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.034, 0.0), Vector2(0.038, 0.006), Vector2(0.04, 0.03), Vector2(0.04, 0.094), Vector2(0.0385, 0.097), Vector2(0.0365, 0.094), Vector2(0.036, 0.012), Vector2(0.0, 0.01)]), at, red, 26)
	BuildKit.cylinder(self, 0.0362, 0.002, at + Vector3(0, 0.066, 0), _c(Color(0.05, 0.028, 0.015), 0.12), false, Vector3.ZERO, -1.0, 22)
	var pts: Array[Vector3] = []
	for i in 7:
		var a := lerpf(-1.25, 1.25, i / 6.0)
		pts.append(at + Vector3(-0.037 - cos(a) * 0.026, 0.05 + sin(a) * 0.028, 0.012))
	for i in 6:
		BuildKit.beam_between(self, pts[i], pts[i + 1], 0.008, red)


func _phone() -> void:
	var n := Node3D.new()
	n.name = "Phone"
	n.position = phone_pos
	n.rotation_degrees.y = -9.0
	add_child(n)
	BuildKit.box(n, Vector3(0.078, 0.009, 0.16), Vector3.ZERO, _c(Color(0.03, 0.03, 0.035), 0.25, 0.3), false)
	phone_screen = BuildKit.emissive_mat(Color(0.02, 0.02, 0.025), 0.0)
	phone_screen.roughness = 0.12
	BuildKit.box(n, Vector3(0.072, 0.002, 0.153), Vector3(0, 0.0048, 0), phone_screen, false)
	phone_name = text3d(n, "", Vector3(0, 0.0068, -0.04), 0.0195, Color(0.97, 0.97, 0.97), Vector3(-90, 0, 0))
	phone_state = text3d(n, "", Vector3(0, 0.0068, -0.016), 0.0145, Color(0.8, 0.84, 0.88), Vector3(-90, 0, 0))
	for s: Array in [[-0.018, Color(0.85, 0.16, 0.13)], [0.018, Color(0.16, 0.72, 0.3)]]:
		var c := BuildKit.cylinder(n, 0.0085, 0.0006, Vector3(s[0], 0.0063, 0.05), BuildKit.emissive_mat(s[1], 1.4), false, Vector3.ZERO, -1.0, 20)
		c.add_to_group("intro_call_buttons")
		c.visible = false


func show_buttons(on: bool) -> void:
	for n in get_tree().get_nodes_in_group("intro_call_buttons"):
		(n as Node3D).visible = on


func _desk_lamp() -> void:
	var green := _c(Color(0.06, 0.14, 0.11), 0.35, 0.3)
	var brass := _c(Color(0.45, 0.34, 0.16), 0.35, 0.8)
	var foot := Vector3(0.84, 0.78, -0.42)
	BuildKit.lathe(self, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.075, 0.0), Vector2(0.075, 0.008), Vector2(0.06, 0.018), Vector2(0.012, 0.024), Vector2(0.0, 0.026)]), foot, green, 26)
	var elbow := foot + Vector3(0.06, 0.24, -0.1)
	var tip := foot + Vector3(-0.09, 0.4, -0.16)
	BuildKit.beam_between(self, foot + Vector3(0, 0.02, 0), elbow, 0.009, brass)
	BuildKit.beam_between(self, elbow, tip, 0.009, brass)
	BuildKit.sphere(self, 0.011, elbow, brass, Vector3.ONE, 10)
	# Schirm: innen hell
	var tilt := Vector3(14, 0, -24)
	var prof := PackedVector2Array([Vector2(0.074, -0.075), Vector2(0.05, -0.02), Vector2(0.022, 0.018), Vector2(0.02, 0.045), Vector2(0.0, 0.05)])
	BuildKit.lathe(self, prof, tip, green, 26, tilt)
	var inner := BuildKit.emissive_mat(Color(1.0, 0.8, 0.52), 1.3)
	inner.cull_mode = BaseMaterial3D.CULL_FRONT
	BuildKit.lathe(self, PackedVector2Array([Vector2(0.071, -0.0745), Vector2(0.047, -0.02), Vector2(0.018, 0.014)]), tip, inner, 26, tilt)
	var b := Basis.from_euler(Vector3(deg_to_rad(tilt.x), 0, deg_to_rad(tilt.z)))
	BuildKit.sphere(self, 0.021, tip + b * Vector3(0, -0.035, 0), BuildKit.emissive_mat(Color(1.0, 0.84, 0.6), 4.0), Vector3.ONE, 12)
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.78, 0.5)
	lamp.light_energy = 0.75
	lamp.omni_range = 3.2
	lamp.shadow_enabled = true
	lamp.position = tip + b * Vector3(0, -0.13, 0)
	add_child(lamp)


# --- Übriger Raum --------------------------------------------------------------------------------------

func _room() -> void:
	var top := BuildKit.tex_mat("planks_h", 0.9, Color(0.95, 0.85, 0.72))
	var steel := _c(Color(0.1, 0.105, 0.115), 0.5, 0.4)
	# Platz des Kollegen links: aufgeräumt, dunkel, Stuhl herangeschoben
	_b(Vector3(-3.2, 0.745, -1.14), Vector3(-1.5, 0.78, -0.35), top)
	for x: float in [-3.12, -1.58]:
		_b(Vector3(x - 0.025, 0, -1.1), Vector3(x + 0.025, 0.745, -0.4), steel)
	var crt := Node3D.new()
	crt.position = Vector3(-2.45, 0.78, -0.86)
	crt.rotation_degrees.y = 18.0
	crt.scale = Vector3.ONE * 0.84
	add_child(crt)
	VehicleModel.build(crt, "crt_monitor", false)
	PlaceDetail.office_chair(self, Vector3(-2.3, 0, 0.12), 24.0)
	PlaceDetail.clutter(self, Vector3(-1.8, 0.78, -0.95), Vector2(0.42, 0.24), 7, 3, ["binders"])
	VehicleModel.prop(self, "beer_mug", Vector3(-2.98, 0.78, -0.62), 0.6)
	# Tafel an der linken Wand
	PropMeshes.whiteboard(self, Vector3(X0 + 0.01, 1.5, 0.9), 90.0, 1.7, false, 0.8)
	# rechts: Regal mit Ordnern, daneben die Jacke am Haken
	var sh := PlaceDetail.shelf(self, Vector3(X1 - 0.01, 0, -0.35), -90.0, Vector3(1.3, 1.95, 0.32), 5, "furn")
	for i in 4:
		PlaceDetail.clutter(sh, Vector3(0, 0.0725 + (1.95 - 0.08) * i / 4.0, 0.16), Vector2(1.18, 0.24), 30 + i, 4, ["binders", "books", "binders", "boxes"])
	var hook := Node3D.new()
	hook.position = Vector3(X1 - 0.13, 0.86, 0.95)
	hook.rotation_degrees.y = -90.0
	add_child(hook)
	VehicleModel.build(hook, "anorak", false)
	_b(Vector3(X1 - 0.03, 1.72, 0.55), Vector3(X1, 1.8, 1.4), top)
	for i in 3:
		BuildKit.cylinder(self, 0.008, 0.07, Vector3(X1 - 0.05, 1.75, 0.68 + i * 0.27), steel, false, Vector3(0, 0, 75), -1.0, 8)
	# Kalenderblatt neben dem Fenster
	_b(Vector3(1.95, 1.45, Z0), Vector3(2.3, 1.95, Z0 + 0.006), _c(Color(0.6, 0.59, 0.55), 0.95))
	_b(Vector3(1.95, 1.8, Z0 + 0.006), Vector3(2.3, 1.95, Z0 + 0.009), _c(Color(0.25, 0.32, 0.4), 0.9))
	var cells: Array[Vector3] = []
	for r in 5:
		for c in 7:
			cells.append(Vector3(1.985 + c * 0.047, 1.755 - r * 0.062, Z0 + 0.007))
	_many(self, Vector3(0.036, 0.046, 0.002), cells, _c(Color(0.45, 0.44, 0.41), 0.95))
	# schwacher Schein vom Flur (Türspalt hinter ihm), damit der Raum nicht absäuft
	var hall := OmniLight3D.new()
	hall.light_color = Color(0.75, 0.85, 0.9)
	hall.light_energy = 0.35
	hall.omni_range = 5.5
	hall.position = Vector3(0.6, 2.2, 2.6)
	add_child(hall)
