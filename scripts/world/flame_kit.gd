class_name FlameKit
extends RefCounted
## Feuer (Christian 23.12.2026): lodernde Flamme statt Kegel, dazu aufsteigende Funken. Mitte der Flamme = Mitte der Fläche.

static var _seed: int = 0


static func flame(parent: Node, width: float, height: float, pos: Vector3, energy: float = 3.0, tongues: float = 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Flame"
	var q := QuadMesh.new()
	q.size = Vector2(width, height)
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/flame.gdshader")
	_seed += 1
	m.set_shader_parameter("seed", fmod(_seed * 0.618, 1.0))
	m.set_shader_parameter("energy", energy)
	m.set_shader_parameter("tongues", tongues)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)
	return mi


## Glühende Fünkchen, die hochtanzen und verlöschen. rise = wie hoch sie etwa steigen (m).
static func sparks(parent: Node, radius: float, rise: float, pos: Vector3, amount: int = 14) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Sparks"
	p.amount = amount
	p.lifetime = 1.6
	p.randomness = 0.8
	p.lifetime_randomness = 0.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius
	p.direction = Vector3.UP
	p.spread = 24.0
	p.gravity = Vector3(0, 0.25, 0)
	p.initial_velocity_min = rise * 0.35
	p.initial_velocity_max = rise * 0.9
	p.tangential_accel_min = -0.5
	p.tangential_accel_max = 0.5
	var q := QuadMesh.new()
	q.size = Vector2(0.011, 0.011)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(3.0, 1.5, 0.5)
	q.material = m
	p.mesh = q
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.1, 0.6, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 0.6, 0.4, 0.9), Color(0.8, 0.2, 0.1, 0)])
	p.color_ramp = ramp
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = pos
	parent.add_child(p)
	return p
