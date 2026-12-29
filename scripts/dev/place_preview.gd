extends Node3D
## Schnelle Ansicht EINES Ortes ohne die ganze Welt (Sekunden statt Minuten, wenig Speicher):
## xvfb-run -a godot --path . --rendering-driver vulkan --resolution 1280x720 res://scenes/dev/place_preview.tscn --
##   --place=kapelle --out=BILD.png --cam=x,y,z --look=x,y,z [--fov=70] [--night] [--radius=45]
## cam/look sind ORTS-Koordinaten (wie in den Bauanleitungen, Boden in der Ortsmitte = 0). Mehrere Bilder:
##   --shots="cx,cy,cz:lx,ly,lz;cx,cy,cz:lx,ly,lz" (Ausgabe BILD_0.png, BILD_1.png …)
## Was steht im Weg? --probe="x,z;x,z" (Orts-Koordinaten, geht auch --headless): Böden und Körper an dieser Stelle.
## Rundgang: --survey=12 [--survey-r=14] sucht selbst 12 Stehplätze (auch in Räumen und auf Etagen), schaut dorthin, wo am meisten
##   steht, und legt alles als einen Bogen BILD.png ab; Kamera + Blickziel je Bild stehen als SURVEY-Zeile in der Ausgabe.


func _ready() -> void:
	var out := "/tmp/place.png"
	var id := "kapelle"
	var cam_p := Vector3(10, 3, 10)
	var look := Vector3(0, 1.5, 0)
	var fov := 70.0
	var night := false
	var radius := 45.0
	var shots := ""
	var survey := 0
	var survey_r := 14.0
	var flare := Vector3(0.5, 0.2, 0.0)
	var mood := Vector3(-1, -1, -1)   # --mood=rand,farbe,korn: Bild-Effekte der Angst zeigen (0..1)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mood="): mood = _v(a.get_slice("=", 1))
		if a.begins_with("--flare="): flare = _v(a.get_slice("=", 1))   # u,v,stärke: Gegenlicht zeigen
		if a.begins_with("--out="): out = a.get_slice("=", 1)
		if a.begins_with("--place="): id = a.get_slice("=", 1)
		if a.begins_with("--cam="): cam_p = _v(a.get_slice("=", 1))
		if a.begins_with("--look="): look = _v(a.get_slice("=", 1))
		if a.begins_with("--fov="): fov = float(a.get_slice("=", 1))
		if a.begins_with("--radius="): radius = float(a.get_slice("=", 1))
		if a.begins_with("--shots="): shots = a.get_slice("=", 1)
		if a.begins_with("--survey="): survey = int(a.get_slice("=", 1))
		if a.begins_with("--survey-r="): survey_r = float(a.get_slice("=", 1))
		if a == "--night": night = true
	Look.set_style("klar")
	Look.patch_shaders()
	if mood.x >= 0.0:
		var rf := RetroFilter.new()
		add_child(rf)
		rf.mood_force = mood
		rf.set_flare(Vector2(flare.x, flare.y), flare.z, 0.35, Color(1.0, 0.88, 0.7))
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.03, 0.035, 0.05) if night else Color(0.62, 0.68, 0.74)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.5, 0.55, 0.7) if night else Color(0.85, 0.85, 0.82)
	e.ambient_light_energy = 0.12 if night else 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.fog_enabled = true
	e.fog_light_color = e.background_color
	e.fog_density = 0.008
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_energy = 0.08 if night else 1.3
	sun.shadow_enabled = true
	add_child(sun)
	var root: Node3D
	# Einzelne Orte mit eigener Klasse (bauen sich selbst an ihren festen Platz)
	var cls: Node3D = null
	if id.begins_with("rest:"):   # ein Rastplatz: --place=rest:wal_50
		cls = RestSpot.make(id.trim_prefix("rest:"))
	match id:
		"hochsitz": cls = RangerTower.new()
		"hoehle": cls = StreamCave.new()
		"absturz": cls = CrashSite.new()
		"struktur": cls = AlienStructure.new()
	if cls != null:
		add_child(cls)
		root = cls
	else:
		root = Node3D.new()
		root.name = id
		add_child(root)
		root.global_position = WorldMap.place_point(id)
		var built := PlacesNear.build(id, root) or PlacesDay.build(id, root) or PlacesFar.build(id, root) or PlacesPercht.build(id, root) or PlacesGlass.build(id, root)
		if not built:
			push_error("Ort unbekannt: " + id)
	_ground(root, radius)
	_water(root, radius)
	for i in 5:
		await get_tree().process_frame
	# Instand gesetzte Orte zeigen: --work=klause (fertig), --work=klause:ice (steht), --work=brunnen@1 (nach Schritt 1);
	# --sleeps=2 (Herde am Schäferkarren), --fire (Ofen an), mehrere mit Komma
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--work="):
			for q: String in a.get_slice("=", 1).split(","):
				var w := PlaceWork.all.get(q.get_slice(":", 0).get_slice("@", 0)) as PlaceWork
				if w:
					w.step = int(q.get_slice("@", 1)) if q.contains("@") else w.steps().size()
					w.fault = q.get_slice(":", 1) if q.contains(":") else ""
					w.changed.emit()
		if a.begins_with("--sleeps=") and ShepherdWagon.current:
			ShepherdWagon.current.set_state({"sleeps": int(a.get_slice("=", 1))})
		if a == "--fire" and ShepherdWagon.current:
			(ShepherdWagon.current.get_node("Stove") as Interactable).set("burn_until", TimeManager.get_total_hours() + 8.0)
		# Wetter: --snow=0.6 --frost=0.8 (Schneedecke, Raureif, wie die Werte im Fehlerbericht)
		if a.begins_with("--snow="):
			WorldState.snow = float(a.get_slice("=", 1))
		if a.begins_with("--frost="):
			WorldState.frost = float(a.get_slice("=", 1))
	RenderingServer.global_shader_parameter_set("snow", WorldState.snow)
	RenderingServer.global_shader_parameter_set("frost", WorldState.frost)
	SnowCover.update(WorldState.snow, WorldState.frost)
	StaticBatcher.preview(self, root)
	for kid: String in Keepsakes.items():   # Erinnerungsstück dieses Ortes an seiner Fundstelle
		if String(Keepsakes.items()[kid]["where"]) == id:
			for i in 3:
				await get_tree().physics_frame
			var kn := Node3D.new()
			add_child(kn)
			var from := Keepsakes.on_place(root, Keepsakes.items()[kid])
			var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 3.5, 0)))
			kn.position = (hit["position"] if not hit.is_empty() else from) + Vector3(0, float(Keepsakes.items()[kid].get("lift", 0.0)), 0)
			kn.rotation_degrees.y = float(absi(kid.hash()) % 360)
			KeepsakeModels.build(kn, kid)
			print("ERINNERUNG ", kid, " von ", from, " auf ", kn.position, " lokal ", root.to_local(kn.position), " Blick --shots=%.2f,%.2f,%.2f:%.2f,%.2f,%.2f " % [root.to_local(kn.position).x + 0.9, root.to_local(kn.position).y + 0.9, root.to_local(kn.position).z + 0.9, root.to_local(kn.position).x, root.to_local(kn.position).y, root.to_local(kn.position).z], " ", hit.get("collider"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--probe="):
			for i in 3:
				await get_tree().physics_frame
			for q: String in a.get_slice("=", 1).split(";"):
				_probe(root, float(q.get_slice(",", 0)), float(q.get_slice(",", 1)))
			get_tree().quit()
			return
	var cam := Camera3D.new()
	cam.fov = fov
	cam.far = 600.0
	add_child(cam)
	var list: Array = []
	if survey > 0:
		await _survey(root, cam, survey, survey_r, out)
		get_tree().quit()
		return
	if shots != "":
		for s in shots.split(";"):
			list.append([_v(s.get_slice(":", 0)), _v(s.get_slice(":", 1))])
	else:
		list.append([cam_p, look])
	# --eyes="x,y,z:dx,dy,dz;…": Auge und Blickrichtung in WELT-Koordinaten, wie sie im Fehlerbericht (F8) stehen
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--eyes="):
			list.clear()
			for q in a.get_slice("=", 1).split(";"):
				var eye := _v(q.get_slice(":", 0))
				list.append([root.to_local(eye), root.to_local(eye + _v(q.get_slice(":", 1)) * 5.0)])
	# --node=FishTrap:1.2,1.0,1.4;…: Blick auf einen Knoten, Kamera um diesen Abstand (Ort-Achsen) versetzt
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--node="):
			list.clear()
			for q in a.get_slice("=", 1).split(";"):
				var nd := root.find_child(q.get_slice(":", 0), true, false) as Node3D
				if nd:
					var np := root.to_local(nd.global_position) + Vector3(0, 0.25, 0)
					list.append([np + _v(q.get_slice(":", 1)), np])
	# --change=laid,tally: was PlaceMemory hier verändern würde (Kamera sucht sich selbst eine Seite)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--change="):
			list.clear()
			var pm := PlaceMemory.new()
			pm.auto = false
			add_child(pm)
			WorldState.snow = 0.7
			for kind in a.get_slice("=", 1).split(","):
				pm.active[id] = {"kind": kind, "seed": 3, "days": 13, "seen": false, "taken": false}
				pm._build(id, root)
				var info: Dictionary = pm.nodes.get(id, {})
				if info.is_empty():
					print("CHANGE %s: nichts" % kind)
					continue
				var pt: Vector3 = info["point"]
				if kind == "wall_chairs":
					pt = (info["root"].get_child(0) as Node3D).global_position + Vector3(0, 0.5, 0)
				pm.nodes.erase(id)
				var dist := 1.3 if PlaceMemory.data()["kinds"][kind]["need"] == "table" else (2.6 if kind in ["wall_chairs", "guest"] else 5.0)
				var best := Vector3.INF
				await get_tree().physics_frame
				for k in 24:
					var c := pt + Vector3(cos(k * 0.785 + 0.4), 0.55 if k < 16 else 0.9, sin(k * 0.785 + 0.4)) * dist * (1.0 if k < 8 else 0.7)
					if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c, pt + Vector3(0, 0.25, 0))).is_empty():
						best = c
						break
				if best != Vector3.INF:
					list.append([root.to_local(best), root.to_local(pt - Vector3(0, 0.3, 0)), info["root"]])
	for i in list.size():
		# Orte, die selbst auf y = 0 stehen (Absturzstelle): Blick über dem Gelände
		var lift := Vector3.ZERO
		if absf(root.global_position.y) < 0.01:
			lift.y = Terrain.height_at(root.global_position.x, root.global_position.z)
		for k in list.size():
			if list[k].size() > 2:
				(list[k][2] as Node3D).visible = k == i
		cam.global_position = root.to_global(list[i][0] + lift)
		cam.look_at(root.to_global(list[i][1] + lift))
		for k in 12:
			await get_tree().process_frame
		var path := out if list.size() == 1 else out.replace(".png", "_%d.png" % i)
		get_viewport().get_texture().get_image().save_png(path)
	get_tree().quit()


func _probe(root: Node3D, lx: float, lz: float) -> void:
	var w := root.to_global(Vector3(lx, 0, lz))
	var ground := Terrain.height_at(w.x, w.z)
	print("PROBE (%.2f | %.2f) Gelände lokal %.2f" % [lx, lz, ground - root.global_position.y])
	var space := get_world_3d().direct_space_state
	var top := ground + 14.0
	for k in 12:
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(w.x, top, w.z), Vector3(w.x, ground - 6.0, w.z)))
		if h.is_empty():
			break
		var y: float = (h["position"] as Vector3).y
		top = y - 0.05
		var body := CapsuleShape3D.new()
		body.radius = 0.32
		body.height = Player.STAND_HEIGHT
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = body
		q.transform.origin = Vector3(w.x, y + 0.07 + Player.STAND_HEIGHT * 0.5, w.z)
		var by := ""
		for c: Dictionary in space.intersect_shape(q, 5):
			var n := c["collider"] as Node3D
			by += "  [%s @ %s]" % [str(root.get_path_to(n)), str(root.to_local(n.global_position).snappedf(0.01))]
		print("   Boden %.2f %s %s" % [y - root.global_position.y, str(root.get_path_to(h["collider"])), "frei" if by == "" else "BLOCKIERT" + by])


## Rundgang aus Augenhöhe: Stehplätze suchen, gut verteilen, Bogen zeichnen.
func _survey(root: Node3D, cam: Camera3D, count: int, r: float, out: String) -> void:
	for i in 3:
		await get_tree().physics_frame
	var c := root.global_position
	if absf(c.y) < 0.01:
		c.y = Terrain.height_at(c.x, c.z)
	var space := get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.3
	body.height = 1.6
	var parts: Array = []   # Mitte und Größe aller Teile
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if gi.is_visible_in_tree():
			var bx := gi.global_transform * gi.get_aabb()
			if bx.size.length() < 14.0:
				parts.append(bx.get_center())
	var spots: Array = []
	var x := -r
	while x <= r:
		var z := -r
		while z <= r:
			var px := c.x + x
			var pz := c.z + z
			var ground := Terrain.height_at(px, pz)
			var floors: Array = [ground]
			var top := ground + 14.0
			for k in 8:
				var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(px, top, pz), Vector3(px, ground - 6.0, pz)))
				if h.is_empty():
					break
				if (h["normal"] as Vector3).y > 0.8:
					floors.append((h["position"] as Vector3).y)
				top = (h["position"] as Vector3).y - 0.15
			for fy: float in floors:
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = body
				q.transform.origin = Vector3(px, fy + 0.95, pz)
				if not space.intersect_shape(q, 1).is_empty():
					continue
				var eye := Vector3(px, fy + 1.62, pz)
				var roof := not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + Vector3(0, 5, 0))).is_empty()
				var near := 0
				for m: Vector3 in parts:
					if m.distance_to(eye) < 6.0:
						near += 1
				if near >= 3 and fy < ground + 2.6:   # Dachböden und Dächer kommen nicht dran
					spots.append({"eye": eye, "w": sqrt(float(near)) * (1.6 if roof else 1.0)})
			z += 0.7
		x += 0.7
	# weit auseinander, aber bevorzugt dort, wo viel steht
	var picked: Array = []
	while picked.size() < count and not spots.is_empty():
		var best := -1.0
		var bi := 0
		for i in spots.size():
			var d := 9.0
			for p: Dictionary in picked:
				d = minf(d, (p["eye"] as Vector3).distance_to(spots[i]["eye"]))
			var v := d * float(spots[i]["w"])
			if v > best:
				best = v
				bi = i
		picked.append(spots[bi])
		spots.remove_at(bi)
	await get_tree().process_frame
	var vp := get_viewport().get_texture().get_size()
	var cols := 3
	var sheet := Image.create(int(vp.x) * cols, int(vp.y) * int(ceil(picked.size() / float(cols))), false, Image.FORMAT_RGB8)
	for i in picked.size():
		var eye: Vector3 = picked[i]["eye"]
		var best_yaw := 0.0
		var best_n := -1.0
		for k in 16:
			var yaw := TAU * k / 16.0
			var dir := Vector3(sin(yaw), -0.18, cos(yaw)).normalized()
			var n := 0.0
			for m: Vector3 in parts:
				var to := m - eye
				var dd := to.length()
				if dd > 0.7 and dd < 9.0 and dir.dot(to / dd) > 0.78:
					n += 1.0 / (1.0 + dd * 0.4)
			var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + dir * 5.0))
			if not wall.is_empty() and (wall["position"] as Vector3).distance_to(eye) < 1.2:
				n *= 0.3
			if n > best_n:
				best_n = n
				best_yaw = yaw
		cam.global_position = eye
		cam.look_at(eye + Vector3(sin(best_yaw), -0.22, cos(best_yaw)))
		for k in 6:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((i % cols) * int(vp.x), (i / cols) * int(vp.y)))
		print("SURVEY %d  cam %s  yaw %.0f" % [i, str(root.to_local(eye).snappedf(0.1)), rad_to_deg(best_yaw)])
	sheet.save_png(out)


## Gelände um den Ort (echte Höhen, Bodenfarbe aus Terrain.ground_color, Foto-Kies darüber).
func _ground(root: Node3D, radius: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := root.global_position
	var step := 1.0
	var n := int(radius * 2.0 / step)
	var pts: Array = []
	for j in n + 1:
		var row: Array = []
		for i in n + 1:
			var x := c.x - radius + i * step
			var z := c.z - radius + j * step
			row.append(Vector3(x, Terrain.height_at(x, z), z))
		pts.append(row)
	for j in n:
		for i in n:
			var q := [pts[j][i], pts[j][i + 1], pts[j + 1][i + 1], pts[j + 1][i]]
			for idx: int in [0, 1, 2, 0, 2, 3]:
				var p: Vector3 = q[idx]
				var col := Terrain.ground_color(p.x, p.z, p.y, 1.0)
				col.a = 1.0
				st.set_color(col)
				st.set_uv(Vector2(p.x, p.z) * 0.5)
				st.add_vertex(p)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = load("res://assets/textures/ground/gravel_color.jpg")
	m.albedo_color = Color(1.3, 1.25, 1.15)
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	add_child(mi)


func _v(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


## Wasser (Bach, Seen, Stausee) als einfache Flächen auf dem Wasserspiegel – nur zur Ansicht.
func _water(root: Node3D, radius: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := root.global_position
	var step := 0.5
	var n := int(radius * 2.0 / step)
	var any := false
	for j in n:
		for i in n:
			var x := c.x - radius + (i + 0.5) * step
			var z := c.z - radius + (j + 0.5) * step
			var wl := Terrain.water_level_at(x, z)
			if wl == -INF or wl < Terrain.height_at(x, z) - 0.05:
				continue
			any = true
			var h := step * 0.5
			for v: Vector3 in [Vector3(x - h, wl, z - h), Vector3(x + h, wl, z - h), Vector3(x + h, wl, z + h), Vector3(x - h, wl, z - h), Vector3(x + h, wl, z + h), Vector3(x - h, wl, z + h)]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
	if not any:
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.4, 0.45, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.1
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	add_child(mi)
