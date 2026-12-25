extends SceneTree
func _init() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261225
	var n := 64
	var imgs: Array[Image] = []
	for z in n:
		var b := PackedByteArray(); b.resize(n * n)
		for i in n * n: b[i] = rng.randi() & 255
		imgs.append(Image.create_from_data(n, n, false, Image.FORMAT_R8, b))
	var t := ImageTexture3D.new()
	t.create(Image.FORMAT_R8, n, n, n, false, imgs)
	print(ResourceSaver.save(t, "res://assets/textures/gen/lattice3.res", ResourceSaver.FLAG_COMPRESS))
	var m := 256
	var b2 := PackedByteArray(); b2.resize(m * m)
	for i in m * m: b2[i] = rng.randi() & 255
	var t2 := ImageTexture.create_from_image(Image.create_from_data(m, m, false, Image.FORMAT_R8, b2))
	print(ResourceSaver.save(t2, "res://assets/textures/gen/lattice2.res", ResourceSaver.FLAG_COMPRESS))
	quit()
