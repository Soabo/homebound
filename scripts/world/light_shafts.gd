class_name LightShafts
extends RefCounted
## Sichtbare Lichtbahnen (Christian 23.12.2026: „voluminöser“). Ein Netz aus dünnen Scheiben, das der Shader
## shaders/light_shaft.gdshader in Lichtrichtung auszieht. Sehr billig: 20 Flächen, kein eigenes Licht.

static var _meshes: Dictionary = {}


## Öffnung w × h (lokale x/y-Ebene, Mitte im Ursprung).
static func mesh(w: float, h: float) -> ArrayMesh:
	var key := Vector2(w, h).snapped(Vector2.ONE * 0.01)
	if _meshes.has(key):
		return _meshes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sheet := func(a: Vector3, b: Vector3) -> void:
		# a–b = Kante in der Öffnung; UV.x zieht der Shader in die Länge (drei Abschnitte)
		for s in 3:
			var u0 := s / 3.0
			var u1 := (s + 1) / 3.0
			for v: Array in [[a, u0, 0.0], [b, u0, 1.0], [b, u1, 1.0], [a, u0, 0.0], [b, u1, 1.0], [a, u1, 0.0]]:
				st.set_uv(Vector2(v[1], v[2]))
				st.set_normal(Vector3.UP)
				st.add_vertex(v[0])
	for i in 6:
		var x := lerpf(-w * 0.46, w * 0.46, i / 5.0)
		sheet.call(Vector3(x, -h * 0.5, 0), Vector3(x, h * 0.5, 0))
	for i in 4:
		var y := lerpf(-h * 0.44, h * 0.44, i / 3.0)
		sheet.call(Vector3(-w * 0.5, y, 0), Vector3(w * 0.5, y, 0))
	var m := st.commit()
	_meshes[key] = m
	return m


static func build(parent: Node, w: float, h: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "LightShaft"
	mi.mesh = mesh(w, h)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/light_shaft.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-8, -8, -8), Vector3(16, 16, 16))   # der Shader zieht das Netz weit hinaus
	mi.visible = false
	parent.add_child(mi)
	return mi


static func set_shaft(mi: MeshInstance3D, dir_world: Vector3, length: float, color: Color, strength: float) -> void:
	mi.visible = strength > 0.002
	if not mi.visible:
		return
	var m := mi.material_override as ShaderMaterial
	m.set_shader_parameter("shaft_dir", (mi.global_basis.orthonormalized().inverse() * dir_world).normalized())
	m.set_shader_parameter("shaft_len", length)
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("strength", strength)
