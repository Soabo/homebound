class_name ResearchSparks
extends Node3D
## Christian 17.12.: Solange ein Forschungsplatz arbeitet (Analysegerät, Arbeitsplatte und die übrigen Laborplätze),
## sprühen kleine blaue Funken und ein bläuliches Licht flackert. Steht der Platz still, ist alles aus.

## Name des Platzes in Research.stations ("device", "bench", "microscope" …)
@export var station := "device"
## Höhe/Größe der Funkenwolke
@export var spread := 0.08

var _particles: GPUParticles3D
var _light: OmniLight3D
var _check := 0.0
var _t := 0.0
var _zap := 0.0
var working := false


func _ready() -> void:
	_particles = GPUParticles3D.new()
	_particles.name = "Sparks"
	_particles.amount = 24
	_particles.lifetime = 0.45
	_particles.explosiveness = 0.35
	_particles.randomness = 0.6
	_particles.local_coords = false
	_particles.emitting = false
	_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_particles.visibility_aabb = AABB(Vector3(-0.6, -0.4, -0.6), Vector3(1.2, 1.0, 1.2))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = spread
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 75.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 1.3
	pm.gravity = Vector3(0, -2.6, 0)
	pm.damping_min = 0.5
	pm.damping_max = 1.5
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(0.75, 0.92, 1.0, 1.0))
	fade.set_color(1, Color(0.2, 0.45, 1.0, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = fade
	pm.color_ramp = gt
	_particles.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.012)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.6, 0.85, 1.0)
	q.material = m
	_particles.draw_pass_1 = q
	add_child(_particles)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.45, 0.7, 1.0)
	_light.omni_range = 1.4
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.light_volumetric_fog_energy = 0.0
	_light.visible = false
	add_child(_light)


## Arbeitet der Platz gerade (Projekt drin, nicht fertig, nicht blockiert)?
static func station_working(st: String) -> bool:
	var id := String(Research.stations.get(st, ""))
	if id == "" or Research.done.has(id) or Research.station_blocker(st) != "":
		return false
	return Research.progress_of(id) < 1.0


func _process(delta: float) -> void:
	_check -= delta
	if _check <= 0.0:
		_check = 0.3
		working = station_working(station) and is_visible_in_tree()
		_particles.emitting = working
		_light.visible = working
	if not working:
		return
	_t += delta
	# unruhiges Flackern, ab und zu ein heller Überschlag
	_zap -= delta
	var base := 0.12 + 0.1 * sin(_t * 23.0) * sin(_t * 7.3)
	if _zap <= 0.0:
		_zap = randf_range(0.6, 2.2)
		base += 0.55
		_particles.restart()
		_particles.emitting = true
	_light.light_energy = maxf(base, 0.0)
