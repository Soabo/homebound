class_name SceneStats
extends RefCounted
## Entwickler-Test: Was steht an einem Ort alles in der Szene? Zählt ohne Grafik (headless) je Teil der Welt
## Zeichen-Objekte, Dreiecke (mit MultiMesh-Stückzahl), Schattenwerfer, Lichter und Partikel im Umkreis.
## Start: godot --headless --path . -- --night-test=scene [--scene-at=x,z] [--scene-r=200]

static func run(host: Node) -> int:
	var tree := host.get_tree()
	var scene := tree.current_scene
	var player := tree.get_first_node_in_group("player") as Player
	var terrain := scene.get_node("Terrain") as Terrain
	ThreatDirector.set_process(false)
	TimeManager.running = false
	player.set_physics_process(false)
	var at := Vector3(-3.0, 0.6, 14.0)
	var radius := 200.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scene-at="):
			var p := arg.get_slice("=", 1).split(",")
			at = Vector3(float(p[0]), 0, float(p[1]))
		if arg.begins_with("--scene-r="):
			radius = float(arg.get_slice("=", 1))
	at.y = maxf(at.y, Terrain.height_at(at.x, at.z)) + 0.1
	terrain.load_around(at, 120.0)
	player.global_position = at
	var wild := scene.get_node_or_null("WildForest") as WildForest
	if wild:
		wild.update_around(at, 0.0)
	var waited := 0
	while waited < 3000 and (waited < 60 or terrain.is_loading() or (wild and wild.is_loading())):
		waited += 1
		await tree.process_frame
	if StaticBatcher.current and StaticBatcher.current.enabled:
		var t0 := Time.get_ticks_msec()
		StaticBatcher.current.finish_now()
		if "--batch-why" in OS.get_cmdline_user_args():
			for r: Dictionary in StaticBatcher.current._roots:
				print("SZENE warum %s: %s" % [r["name"], str(StaticBatcher.current.why(r["root"])) if is_instance_valid(r["root"]) else "GELÖSCHT"])
		print("SZENE Zusammengefasst: %s in %d ms" % [str(StaticBatcher.current.stats()), Time.get_ticks_msec() - t0])
	if Undergrowth.current:
		Undergrowth.current.finish_now(at)
		var t1 := Time.get_ticks_usec()
		Undergrowth.current._show()
		print("SZENE Unterholz: ", Undergrowth.current.counts(), " Hochladen %.1f ms" % ((Time.get_ticks_usec() - t1) / 1000.0))
	Wind.current.set_process(false)
	SnowPads.show_all(tree, true)   # Winter mitzählen
	if BushLod.current:
		BushLod.current.update(at, true)
		print("SZENE Büsche: ", BushLod.stats())
	var groups: Dictionary = {}
	var big: Array = []
	var all: Array = tree.root.find_children("*", "GeometryInstance3D", true, false)
	for gi in all:
		var g := gi as GeometryInstance3D
		if not g.is_visible_in_tree() or g.layers == 0:
			continue
		var aabb := g.get_aabb()
		var mid := aabb.get_center()
		# ohne Grafik kennt die Engine Maße und Plätze von Sammel-Netzen nicht – die Felder merken sich ihre Mitte selbst
		if g.has_meta("mid"):
			mid = g.get_meta("mid")
		var d := (g.global_transform * mid).distance_to(at)   # Sichtweiten zählen ab der Mitte des Teils
		var reach := aabb.size.length() * 0.5 * g.global_basis.get_scale().x
		if d - reach > radius:
			continue
		if g.visibility_range_end > 0.0 and d > g.visibility_range_end + g.visibility_range_end_margin:
			continue
		var tris := 0
		var inst := 1
		var mesh: Mesh = null
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			inst = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		var surfaces := 0
		if mesh:
			surfaces = mesh.get_surface_count()
			for s in surfaces:
				tris += _surface_tris(mesh, s)
		tris *= inst
		var key := _key(g, scene)
		if not groups.has(key):
			groups[key] = {"n": 0, "tris": 0, "shadow": 0, "shadow_tris": 0, "draws": 0, "norange": 0}
		var e: Dictionary = groups[key]
		e["n"] += 1
		e["tris"] += tris
		e["draws"] += maxi(surfaces, 1)
		if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			e["shadow"] += 1
			e["shadow_tris"] += tris
		if g.visibility_range_end <= 0.0:
			e["norange"] += 1
		big.append([tris, String(g.get_path()).right(90), inst, d])
	var rows: Array = []
	var tot := {"n": 0, "tris": 0, "shadow": 0, "shadow_tris": 0, "draws": 0, "norange": 0}
	for k: String in groups:
		rows.append([groups[k]["tris"], k])
		for f: String in tot:
			tot[f] += groups[k][f]
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("SZENE bei %s, Umkreis %.0f m" % [str(at), radius])
	print("SZENE %-34s %7s %7s %10s %8s %10s %8s" % ["Teil", "Objekte", "Aufrufe", "Dreiecke", "Schatten", "Sch.-Dreie.", "o.Reichw."])
	for r: Array in rows.slice(0, 40):
		var e: Dictionary = groups[r[1]]
		print("SZENE %-34s %7d %7d %10d %8d %10d %8d" % [r[1], e["n"], e["draws"], e["tris"], e["shadow"], e["shadow_tris"], e["norange"]])
	print("SZENE %-34s %7d %7d %10d %8d %10d %8d" % ["SUMME", tot["n"], tot["draws"], tot["tris"], tot["shadow"], tot["shadow_tris"], tot["norange"]])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return groups[a[1]]["n"] > groups[b[1]]["n"])
	for r: Array in rows.slice(0, 25):
		var e2: Dictionary = groups[r[1]]
		print("SZENE-OBJEKTE %-34s %7d %10d %8d" % [r[1], e2["n"], e2["tris"], e2["shadow"]])
	big.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for b: Array in big.slice(0, 30):
		print("SZENE-GROSS %9d  ×%-5d %5.0f m  %s" % [b[0], b[2], b[3], b[1]])
	# Lichter
	var lights := 0
	var shadow_lights := 0
	var rows_l: Array = []
	for li in tree.root.find_children("*", "Light3D", true, false):
		var l := li as Light3D
		if not l.is_visible_in_tree() or l is DirectionalLight3D:
			continue
		var d := l.global_position.distance_to(at)
		if d > radius:
			continue
		lights += 1
		var rng: float = l.get("omni_range") if l is OmniLight3D else l.get("spot_range")
		if l.shadow_enabled:
			shadow_lights += 1
		rows_l.append([d, "%5.0f m  R %4.1f  E %4.2f  %s %s fade=%s  %s" % [d, rng, l.light_energy, "SCHATTEN" if l.shadow_enabled else "        ",
			"VOL" if l.light_volumetric_fog_energy > 0.0 else "   ", str(l.distance_fade_enabled), String(l.get_path()).right(70)]])
	rows_l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	print("SZENE Lichter im Umkreis: %d, davon mit Schatten %d" % [lights, shadow_lights])
	for r: Array in rows_l.slice(0, 70):
		print("SZENE-LICHT " + r[1])
	var parts := 0
	var amount := 0
	for pi in tree.root.find_children("*", "CPUParticles3D", true, false):
		var p := pi as CPUParticles3D
		if p.is_visible_in_tree() and p.emitting:
			parts += 1
			amount += p.amount
	print("SZENE Partikel aktiv: %d Quellen, %d Teilchen;  Knoten gesamt %d, davon mit _process %d" % [parts, amount, tree.get_node_count(), _processing(tree.root)])
	return 0


static var _tri_cache: Dictionary = {}


static func _surface_tris(mesh: Mesh, s: int) -> int:
	var key := "%d_%d" % [mesh.get_instance_id(), s]
	if _tri_cache.has(key):
		return _tri_cache[key]
	var n := 0
	if mesh is ArrayMesh:
		var am := mesh as ArrayMesh
		n = am.surface_get_array_index_len(s)
		if n == 0:
			n = am.surface_get_array_len(s)
	else:
		var a: Array = mesh.surface_get_arrays(s)
		if a[Mesh.ARRAY_INDEX] != null:
			n = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
		else:
			n = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	_tri_cache[key] = n / 3
	return n / 3


static func _processing(n: Node) -> int:
	var c := 1 if n.is_processing() or n.is_physics_processing() else 0
	for ch in n.get_children():
		c += _processing(ch)
	return c


static func _key(g: Node, scene: Node) -> String:
	var path: Array = []
	var n: Node = g
	while n and n != scene and n != scene.get_parent():
		path.push_front(String(n.name))
		n = n.get_parent()
	if path.is_empty():
		return "?"
	var k: String = path[0]
	if path.size() > 2 and (k == "Places" or k == "Cabin" or k == "WildForest" or k == "Forest" or k == "Garden"):
		k += "/" + path[1]
		if path[0] == "WildForest" and path.size() > 2:
			k = "WildForest/*/" + path[2]
	return k
