class_name SnowPads
extends RefCounted
## Schneepolster auf Fichten (Christian 23.12.2026): ein zweites Sammel-Netz mit denselben Stellen wie die Nadeln, nur aus der Nähe,
## ohne Schatten. Wie viel liegt, sagt Wind.snow_load (wächst beim Schneien, Wind schüttelt ab) – siehe shaders/snow_pad.gdshader.

static var _mesh: ArrayMesh
static var _mat: ShaderMaterial


static func on() -> bool:
	return Forest.fir_cards()


static func view() -> float:
	return float((LiveWorld.data().get("branch_load", {}) as Dictionary).get("view", 42.0))


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/snow_pad.gdshader")
		_mat.set_shader_parameter("pad_tex", load("res://assets/textures/gen/snow_pad.png"))
		_mat.set_shader_parameter("view", view())
	return _mat


## Je Ast der Nadel-Ebene (Forest._fir_card_mesh mit 11 Ästen, gleicher Zufall!) ein gewölbtes Polster: zwei Stücke längs, zwei quer.
static func mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	const BRANCHES := 11
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = BRANCHES * 31
	for i in BRANCHES:
		var a := TAU * float(i) / float(BRANCHES) + r.randf_range(-0.12, 0.12)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a))
		var long := r.randf_range(0.92, 1.12) if i % 2 == 0 else r.randf_range(0.74, 0.92)
		var w := r.randf_range(0.36, 0.44)
		var lift := r.randf_range(-0.03, 0.05) + (0.0 if i % 2 == 0 else 0.16)
		var spine := [Vector3(0, 0.62 + lift, 0) + out * 0.02, Vector3(0, 0.24 + lift, 0) + out * long * 0.56, Vector3(0, 0.02 + lift, 0) + out * long]
		var at: Array = [(spine[0] as Vector3).lerp(spine[1], 0.42), spine[1], (spine[1] as Vector3).lerp(spine[2], 0.9)]
		var half := [w * 0.62, w * 0.72, w * 0.5]
		var tall := [0.035, 0.05, 0.03]
		var us := [0.03, 0.5, 0.97]
		for s in 2:
			for sd: float in [-1.0, 1.0]:
				var quad := [[s, 0.0], [s + 1, 0.0], [s + 1, sd], [s, sd]]
				var order := [0, 1, 2, 0, 2, 3] if sd > 0.0 else [0, 2, 1, 0, 3, 2]
				for o: int in order:
					var k: int = quad[o][0]
					var e: float = quad[o][1]
					var p: Vector3 = (at[k] as Vector3) + side * e * float(half[k]) + Vector3(0, -0.066 + (float(tall[k]) if e == 0.0 else 0.004), 0)
					st.set_color(Color(float(i) / BRANCHES, 0, 0))
					st.set_normal((Vector3.UP + side * e * 0.75 + out * (0.15 + 0.2 * k)).normalized())
					st.set_uv(Vector2(float(us[k]), 0.5 + e * 0.47))
					st.add_vertex(p)
	_mesh = st.commit()
	return _mesh


## Polster für ein Stück des großen Waldes: in kleinen Feldern, damit nur gezeichnet wird, was wirklich nah ist (ein 64-m-Stück am
## Rand der Sichtweite kostete sonst 100 000 Dreiecke für nichts).
const FIELD := 21.34


static func add_fields(root: Node3D, transforms: Array[Transform3D]) -> void:
	if not on() or transforms.is_empty():
		return
	var cells := {}
	for t in transforms:
		var k := Vector2i(floori(t.origin.x / FIELD), floori(t.origin.z / FIELD))
		if not cells.has(k):
			cells[k] = PackedFloat32Array()
		var b := t.basis
		cells[k].append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z]))
	for k: Vector2i in cells:
		var buf: PackedFloat32Array = cells[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh()
		mm.instance_count = buf.size() / 12
		mm.buffer = buf
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "WildSnowPads_%d_%d" % [k.x, k.y]
		mmi.multimesh = mm
		mmi.material_override = material()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = view() + FIELD * 0.72
		mmi.set_meta("mid", Vector3((k.x + 0.5) * FIELD, buf[7], (k.y + 0.5) * FIELD))
		prepare(mmi)
		root.add_child(mmi)


static var _shown := true


## Ohne Schneelast wird nichts gezeichnet (Wind schaltet um, neue Felder übernehmen den Stand).
static func prepare(mmi: MultiMeshInstance3D) -> void:
	mmi.add_to_group("snow_pads")
	mmi.visible = _shown


static func show_all(tree: SceneTree, yes: bool) -> void:
	if yes != _shown:
		_shown = yes
		tree.set_group("snow_pads", "visible", yes)
