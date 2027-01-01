class_name SiegeMark
extends Interactable
## Brandzeichen im Hof (Christian 01.01.2027: „Die Belagerungsnacht sollte sich eindeutiger andeuten … eine Markierung im Garten“).
## Liegt am Morgen vor einer Belagerung da, mitten auf dem Weg vom Tor zur Tür: Ring und drei Striche in den Boden gebrannt, darin ein
## schwarzer Dorn. Ansehen oder [E] = eindeutiger Hinweis (ThreatDirector.read_siege_mark). Erscheint und verschwindet ungesehen.

const SPOT := Vector3(-3.0, 0.0, 11.6)
const SIZE := 3.9

var _look_t := 0.0
var _glow: StandardMaterial3D
var _t := 0.0


## Alle paar Augenblicke vom ThreatDirector: soll es gerade da liegen?
static func sync(scene: Node, want: bool) -> void:
	var m := scene.get_node_or_null("SiegeMark") as SiegeMark
	if want == (m != null):
		return
	if Unease.current != null and Unease.current.sees(SPOT + Vector3(0, 0.3, 0), 45.0):
		return
	var pl := scene.get_tree().get_first_node_in_group("player") as Node3D
	if pl and pl.global_position.distance_to(SPOT) < 4.0:
		return
	if want:
		m = SiegeMark.new()
		m.name = "SiegeMark"
		scene.add_child(m)
	else:
		m.queue_free()


func _ready() -> void:
	position = Vector3(SPOT.x, Terrain.height_at(SPOT.x, SPOT.z), SPOT.z)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/textures/gen/siege_mark.png")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.render_priority = 1
	# Netz folgt dem Boden
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 10
	for i in n:
		for k in n:
			for c: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var u := Vector2(float(i + c.x) / n, float(k + c.y) / n)
				var x := (u.x - 0.5) * SIZE
				var z := (u.y - 0.5) * SIZE
				st.set_uv(u)
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(x, Terrain.height_at(SPOT.x + x, SPOT.z + z) - position.y + 0.035, z))
	var mi := MeshInstance3D.new()
	mi.name = "Burn"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# der Dorn: dunkles fremdes Metall, leicht schräg, mit einer Kerbe, die schwach pulsiert
	var thorn := Node3D.new()
	thorn.name = "Thorn"
	thorn.rotation_degrees = Vector3(4, 20, -6)
	add_child(thorn)
	var hull := CrashSite.hull_material().duplicate() as StandardMaterial3D
	hull.albedo_color = Color(0.1, 0.11, 0.13)
	BuildKit.cylinder(thorn, 0.055, 0.95, Vector3(0, 0.42, 0), hull, false, Vector3.ZERO, 0.004, 5)
	for k in 3:
		BuildKit.cylinder(thorn, 0.02, 0.34, Vector3(cos(k * 2.1) * 0.07, 0.1, sin(k * 2.1) * 0.07), hull, false, Vector3(rad_to_deg(sin(k * 2.1) * 0.5), 0, rad_to_deg(-cos(k * 2.1) * 0.5)), 0.003, 5)
	_glow = BuildKit.emissive_mat(Color(0.35, 0.8, 1.0), 1.0).duplicate() as StandardMaterial3D
	BuildKit.cylinder(thorn, 0.036, 0.018, Vector3(0, 0.5, 0), _glow, false, Vector3.ZERO, -1.0, 5)
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.9, 1.0, 0.9)
	cs.shape = sh
	cs.position = Vector3(0, 0.5, 0)
	area.add_child(cs)
	add_child(area)


func _process(delta: float) -> void:
	_t += delta
	_glow.emission_energy_multiplier = 0.35 + 1.1 * pow(maxf(sin(_t * 1.1), 0.0), 6.0)
	# einfach nur hinschauen genügt
	if ThreatDirector.siege_mark_read_day == TimeManager.day:
		return
	_look_t = _look_t + delta if Bestiary.player_sees(self, global_position + Vector3(0, 0.3, 0), 8.0, 0.86) else 0.0
	if _look_t > 1.0:
		ThreatDirector.read_siege_mark()


func get_prompt(_p: Node) -> String:
	return "[E] Brandzeichen ansehen"


func interact(_p: Node) -> void:
	ThreatDirector.read_siege_mark(true)
