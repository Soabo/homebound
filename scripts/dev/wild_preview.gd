extends Node3D
## Eine Stelle im großen Wald genau so ansehen, wie sie im Fehlerbericht (F8) steht: Gelände, Wald, Bänke, Auto – ohne das ganze Spiel.
## godot --path . --rendering-driver vulkan --resolution 1600x450 res://scenes/dev/wild_preview.tscn -- --out=/tmp/wald.png
##   --eyes="x,y,z:dx,dy,dz;…" (Auge und Blickrichtung aus dem Bericht) [--snow=0.35] [--frost=0.8] [--ice=1] [--fov=62] [--near=opel_insignia]
##   --near=MODELL stellt ein Modell 4 m vor die Kamera (Schnee auf Autos prüfen)

func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=", true, 1)
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Look.set_style("klar")
	Look.patch_shaders()
	WorldState.snow = float(a.get("snow", "0"))
	WorldState.frost = float(a.get("frost", "0"))
	WorldState.ice = float(a.get("ice", "0"))
	RenderingServer.global_shader_parameter_set("snow", WorldState.snow)
	RenderingServer.global_shader_parameter_set("frost", WorldState.frost)
	RenderingServer.global_shader_parameter_set("ice", WorldState.ice)
	RenderingServer.global_shader_parameter_set("snow_load", WorldState.snow)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.6, 0.66, 0.72)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.79, 0.92)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.fog_enabled = true
	e.fog_light_color = e.background_color
	e.fog_density = 0.006
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, 60, 0)
	sun.light_color = Color(1.0, 0.9, 0.78)
	sun.shadow_enabled = true
	add_child(sun)
	if a.has("night"):   # Mondnacht
		TimeManager.hour = 23.0
		e.background_color = Color(0.02, 0.028, 0.045)
		e.ambient_light_color = Color(0.45, 0.55, 0.8)
		e.ambient_light_energy = 0.12
		e.fog_light_color = e.background_color
		sun.light_color = Color(0.6, 0.72, 1.0)
		sun.light_energy = 0.14
	SnowCover.update(WorldState.snow, WorldState.frost)
	var ter := Terrain.new()
	add_child(ter)
	add_child(WorldTrails.new())
	var wf := WildForest.new()
	add_child(wf)
	wf.set_process(false)
	add_child(BushLod.new())
	var cam := Camera3D.new()
	cam.fov = float(a.get("fov", "62"))
	cam.far = 400.0
	add_child(cam)
	var list := String(a.get("eyes", "-2.25,0.09,220.88:-0.17,-0.1,-0.98")).split(";")
	for i in list.size():
		var eye := _v(list[i].get_slice(":", 0))
		var dir := _v(list[i].get_slice(":", 1))
		if a.has("above"):   # Augenhöhe über dem Boden statt Welt-Höhe
			eye.y = Terrain.height_at(eye.x, eye.z) + float(a["above"])
		ter.load_around(eye, 80.0)
		cam.global_position = eye
		cam.look_at(eye + dir * 5.0)
		var span := int(a.get("span", "0"))   # Nachbarstücke (64 m) mitbauen: 0 = nur das eigene (schnell)
		var here := Vector2i(floori(eye.x / WildForest.CHUNK), floori(eye.z / WildForest.CHUNK))
		for cx in range(-span, span + 1):
			for cz in range(-span, span + 1):
				var key := here + Vector2i(cx, cz)
				if not wf._chunks.has(key):
					wf._build_chunk(key, 2)
		if a.has("near"):
			var m := Node3D.new()
			add_child(m)
			var f := Vector3(dir.x, 0, dir.z).normalized()
			var at := eye + f * float(a.get("dist", "4.5"))
			m.position = Vector3(at.x, Terrain.height_at(at.x, at.z), at.z)
			m.rotation.y = atan2(f.x, f.z) + 1.1
			VehicleModel.build(m, String(a["near"]))
		if a.has("shine"):   # der Schein: --shine=Abstand[,Gestalt 0/1[,seitlich]], dazu ein Kreis ohne Schnee links davor
			var sv := String(a["shine"]).split(",")
			var ff := Vector3(dir.x, 0, dir.z).normalized()
			var side := ff.cross(Vector3.UP)
			var sat := eye + ff * float(sv[0]) + side * (float(sv[2]) if sv.size() > 2 else 0.0)
			var sh := ShinePillar.spawn(self, sat, true, false)
			sh.set_process(false)
			sh.glow = 1.0
			if sv.size() > 1 and sv[1] == "1":
				sh.figure = CollectorRow.build_stranger(2)
				sh.figure_at = sh.global_position
				var fn: Node3D = sh.figure["node"]
				sh.add_child(fn)
				fn.rotation.y = atan2(-ff.x, -ff.z) + 0.5
				sh.state = ShinePillar.State.DWELL
				sh.figure["dwell"] = 8.0
				CollectorRow.pose_stranger(sh.figure, 0.0, 0.0, 0.0)
				sh._dwell = 0.4
				sh._update_figure(0.0)
			sh._draw(1.0)
			add_child(ShineDirector.build_patch(eye + ff * 5.0 - side * 2.0, 1.35))
		if a.has("place") and get_node_or_null("PlaceRoot") == null:   # Ort dazu bauen (--place=glashuette)
			var pr := Node3D.new()
			pr.name = "PlaceRoot"
			add_child(pr)
			pr.global_position = WorldMap.place_point(a["place"])
			print("ORT ", pr.global_position)
			var own: Dictionary = {"struktur": AlienStructure, "absturz": CrashSite}   # eigene Klassen, stellen sich selbst hin
			if own.has(a["place"]):
				pr.queue_free()
				pr = (own[a["place"]] as GDScript).new()
				add_child(pr)
			var _b := own.has(a["place"]) or PlacesNear.build(a["place"], pr) or PlacesDay.build(a["place"], pr) or PlacesFar.build(a["place"], pr) or PlacesPercht.build(a["place"], pr) or PlacesGlass.build(a["place"], pr)
			if a.has("open"):   # Glashütte nach dem Freilassen
				var gf := pr.get_node("GlassHut/GlassFurnace") as GlassFurnace
				gf.opened_at = TimeManager.get_total_hours()
				gf.stage = GlassFurnace.Stage.OPEN
				gf._apply()
				gf.set_process(false)
				for t: Array in gf._todo:
					var tp: Vector3 = t[0]
					tp.y = Terrain.height_at(tp.x, tp.z)
					gf._print_mesh(tp, t[1], t[2], t[3])
		if a.has("glass"):   # der Gläserne: --glass=Abstand,seitlich,bewegt,milch,blut,sprünge[,clip]
			var gv := String(a["glass"]).split(",")
			var gd := Vector3(dir.x, 0, dir.z).normalized()
			var gs := GlassStalker.new()
			add_child(gs)
			gs.set_process(false)
			var gp := eye + gd * float(gv[0]) + gd.cross(Vector3.UP) * float(gv[1])
			gs.global_position = Vector3(gp.x, Terrain.height_at(gp.x, gp.z), gp.z)
			gs.rotation.y = atan2(-gd.x, -gd.z) + 0.35
			if gs._anim:
				gs._play(gv[6] if gv.size() > 6 else "sneak", 1.0, 0.0)
				gs._anim.advance(0.42)
			for gi in 4:
				gs._mat.set_shader_parameter(["move", "milk", "blood", "cracks"][gi], float(gv[2 + gi]))
		SnowCover.active = not SnowCover.active
		SnowCover.update(WorldState.snow, WorldState.frost)
		for k in 14:
			await get_tree().process_frame
		var out := String(a.get("out", "/tmp/wald.png"))
		get_viewport().get_texture().get_image().save_png(out if list.size() == 1 else out.replace(".png", "_%d.png" % i))
	get_tree().quit()


func _v(s: String) -> Vector3:
	var p := s.split(",")
	return Vector3(float(p[0]), float(p[1]), float(p[2]))
