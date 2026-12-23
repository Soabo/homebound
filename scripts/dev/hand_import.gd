extends SceneTree
## Baut aus /tmp/hand/hand.json (tools/hand/hand_build.py) die Netze der rechten und linken Hand.
## godot --headless --path . --script res://scripts/dev/hand_import.gd

func _init() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("/tmp/hand/hand.json"))
	for side: float in [1.0, -1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n: int = d["v"].size() / 3
		for i in n:
			st.set_normal(Vector3(d["n"][i * 3] * side, d["n"][i * 3 + 1], d["n"][i * 3 + 2]))
			st.set_uv(Vector2(d["uv"][i * 2], d["uv"][i * 2 + 1]))
			st.set_color(Color(float(d["cold"][i]), 0, 0, 1))   # r = Röte bei Kälte
			st.set_bones(PackedInt32Array([int(d["bones"][i * 4]), int(d["bones"][i * 4 + 1]), int(d["bones"][i * 4 + 2]), int(d["bones"][i * 4 + 3])]))
			st.set_weights(PackedFloat32Array([d["weights"][i * 4], d["weights"][i * 4 + 1], d["weights"][i * 4 + 2], d["weights"][i * 4 + 3]]))
			st.add_vertex(Vector3(d["v"][i * 3] * side, d["v"][i * 3 + 1], d["v"][i * 3 + 2]))
		var ix: Array = d["idx"]
		for t in range(0, ix.size(), 3):   # Godot zeichnet im Uhrzeigersinn
			for k: int in ([0, 2, 1] if side > 0.0 else [0, 1, 2]):
				st.add_index(int(ix[t + k]))
		st.generate_tangents()
		var m := st.commit()
		m.set_meta("rest", {"f": [d["rest_f"], d["rest_f"], d["rest_f"], d["rest_f"]], "s": d["rest_s"], "t": d["rest_t"]})
		print(ResourceSaver.save(m, "res://assets/models/hand/hand_%s.res" % ("r" if side > 0.0 else "l")), " Punkte ", n)
	quit()
