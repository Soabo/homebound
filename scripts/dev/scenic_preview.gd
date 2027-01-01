extends Node3D
## Schönheits-Vorschau (Christian 25.12.2026: „unglaublich schön und trotzdem FPS-stabil“): echte Tageszeit, echtes Wetter, echter Bildfilter –
## eine Welt, viele Aufnahmen. godot --path . --rendering-driver vulkan --resolution 1600x450 res://scenes/dev/scenic_preview.tscn --
##   --out=/tmp/s --shots="name,stunde,wetter,schnee,auge x,z,blickrichtung°,neigung°[,höhe];…" [--cabin] [--wild] [--fov=75] [--cfg=…]
## Ergebnis: /tmp/s_name.png. Schalter --set=eigenschaft:wert;… setzt Werte am Environment (Vergleiche).

func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		var kv := s.trim_prefix("--").split("=", true, 1)
		a[kv[0]] = kv[1] if kv.size() > 1 else "1"
	Look.set_style("klar")
	Look.patch_shaders()
	TimeManager.running = false
	WorldState.set_process(false)
	Settings.quality = String(a.get("quality", "high"))
	var me := Marker.new()
	me.add_to_group("player")
	add_child(me)
	var dn := DayNightEnvironment.new()
	add_child(dn)
	var ter := Terrain.new()
	add_child(ter)
	if not a.has("noforest"):   # Hütte und Wald zusammen sprengen den Speicher
		add_child(Forest.new())
	var wf: WildForest = null
	if a.has("wild"):
		wf = WildForest.new()
		add_child(wf)
	add_child(WorldTrails.new())
	if a.has("cabin") or a.has("garden"):
		add_child(Garden.new())
	if a.has("cabin"):
		add_child(Cabin.new())
		add_child(Shed.new())
	if a.has("place"):
		var own: Dictionary = {"struktur": AlienStructure, "absturz": CrashSite, "hochsitz": RangerTower}
		add_child((own[a["place"]] as GDScript).new())
	var wind := Wind.new()
	add_child(wind)
	add_child(Undergrowth.new())
	add_child(BushLod.new())
	add_child(RetroFilter.new())
	Settings.apply()
	if a.has("scale"):
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		get_viewport().scaling_3d_scale = float(a["scale"])
	var start: Array = []   # Ausgangswerte für --set
	for pr: Dictionary in dn.env.get_property_list():
		if pr["type"] in [TYPE_FLOAT, TYPE_BOOL, TYPE_COLOR, TYPE_INT] and int(pr["usage"]) & PROPERTY_USAGE_STORAGE:
			start.append([pr["name"], dn.env.get(pr["name"])])
	var cam := Camera3D.new()
	cam.fov = float(a.get("fov", "75"))
	cam.far = 1500.0
	add_child(cam)
	cam.current = true
	for s: String in String(a.get("shots", "mittag,12,clear,0,-3,14,0,0")).split(";", false):
		var q := s.split(",")
		TimeManager.set_time(5, float(q[1]))
		WorldState.weather = q[2]
		WorldState.snow = float(q[3])
		WorldState.frost = 0.0
		WorldState.wetness = 0.7 if q[2] in ["rain", "storm"] else 0.0
		for g: Array in [["snow", WorldState.snow], ["snow_load", WorldState.snow], ["wetness", WorldState.wetness], ["frost", 0.0]]:
			RenderingServer.global_shader_parameter_set(g[0], g[1])
		SnowCover.update(WorldState.snow, 0.0)
		var x := float(q[4])
		var z := float(q[5])
		if absf(x) > 100.0 or absf(z) > 100.0:
			ter.load_around(Vector3(x, 0, z), 90.0)
			if wf:
				var here := Vector2i(floori(x / WildForest.CHUNK), floori(z / WildForest.CHUNK))
				for cx in range(-1, 2):
					for cz in range(-1, 2):
						if not wf._chunks.has(here + Vector2i(cx, cz)):
							wf._build_chunk(here + Vector2i(cx, cz), 2)
		var foot := Vector3(x, Terrain.height_at(x, z) + (float(q[8]) if q.size() > 8 else 0.0), z)
		me.global_position = foot
		cam.global_position = foot + Vector3(0, 1.62, 0)
		cam.rotation_degrees = Vector3(float(q[7]), -float(q[6]), 0)
		dn._weather_mix.clear()
		dn._fog_base = -9999.0
		dn._apply(TimeManager.hour, 0.0)
		dn._indoor = 0.0
		dn._apply(TimeManager.hour, 0.0)
		# 10. Feld: Dinge von unterwegs (WalkAdventure) vor die Kamera stellen: camp | pack | sack | tree (steht) | log (liegt) | fog | seeker | creature | scurrier
		var act := q[9] if q.size() > 9 else ""
		if act != "":
			var wa := WalkAdventure.new()
			wa.auto = false
			add_child(wa)
			var fw := Vector3(0, 0, -1).rotated(Vector3.UP, cam.rotation.y)
			var at := foot + fw * (7.0 if act in ["camp", "tree", "log"] else 4.0)
			if act.begins_with("mauler"):   # mauler/Tarnung/Abstand/Bewegung[/Clip], z. B. mauler/0.5/5.5/0
				var mq := act.split("/")
				var ma := Mauler.new()
				add_child(ma)
				ma.set_process(false)
				ma.global_position = wa._ground(foot + fw * float(mq[2]) + fw.cross(Vector3.UP) * 0.6)
				ma.rotation.y = cam.rotation.y + 0.25
				ma._play(mq[4] if mq.size() > 4 else "Crouch Idle", 0.0)
				ma.set_camo(float(mq[1]), float(mq[3]))
			if act.begins_with("crash"):   # erste Nacht: crash/0.7 = im Flug, crash/1 = Einschlag
				var cn := CrashNight.new()
				add_child(cn)
				cn.set_process(false)
				cn._start_flight()
				cn._fly = float(act.get_slice("/", 1))
				cn._update_flight(0.0001)
				if cn._after >= 0.0:
					cn._update_glow(0.9)
			if act == "mark":
				SiegeMark.sync(self, true)
			if act.begins_with("watchers"):   # Endspurt: Wesen um den Brunnen
				var ln := LastNights.new()
				ln.auto = false
				add_child(ln)
				for wp: Vector2 in [Vector2(4, -26), Vector2(9, -31), Vector2(17, -29), Vector2(22, -24), Vector2(25, -17)]:
					ln.add_watcher(Vector3(wp.x, Terrain.height_at(wp.x, wp.y), wp.y))
			if act.begins_with("airdrop"):   # Abwurf: airdrop = gelandet mit Rauch, airdrop/fly = Hubschrauber und Schirm
				var oc := DayOccasions.new()
				oc.auto = false
				add_child(oc)
				oc.crate_at = wa._ground(foot + fw * (9.0 if act == "airdrop" else 80.0))
				if act == "airdrop":
					oc.made["airdrop"] = TimeManager.day
					oc._show("airdrop")
				else:
					var af := AirdropFlight.new()
					af.goal = oc.crate_at
					oc.add_child(af)
					af._heli.position = foot + fw * 24.0 + Vector3(-7, 11, 0)
					af._heli.rotation.y = 0.7
					af._drop()
					af._chute.position = foot + fw * 20.0 + Vector3(6, 5, 0)
					af.set_process(false)
			if act == "rows":   # Was der Sucher geordnet hat (SeekerRows)
				SeekerRows.lay(self, foot + fw * 3.2, foot + fw * 20.0, 99, 7)
			if act.begins_with("seeker_dark"):   # Sucher mit Strahl; seeker_dark/0.5 = Augen halb erloschen
				var sd := Seeker.new()
				sd.target = foot
				add_child(sd)
				sd.set_process(false)
				sd.global_position = wa._ground(foot + fw * 5.5)
				sd.rotation.y = cam.rotation.y   # Modelle schauen nach +z = zur Kamera
				if act.contains("/"):
					sd._skin.set_shader_parameter("eyes_out", float(act.get_slice("/", 1)))
					sd._skin.set_shader_parameter("eye_glow", 3.0)
				else:
					sd._beam_on(true)
					sd._beam.shadow_enabled = false
					sd._beam.light_volumetric_fog_energy = 0.0
					sd._beam.light_energy = 4.0
					sd._skin.set_shader_parameter("eye_glow", 3.0)
					sd._beam.look_at(wa._ground(foot + fw * 2.0 + fw.cross(Vector3.UP) * 1.2), Vector3.UP)
			if act == "glassman":
				var gs := GlassStalker.new()
				add_child(gs)
				gs.set_process(false)
				gs.global_position = wa._ground(foot + fw * 5.0 + fw.cross(Vector3.UP) * 0.6)
				gs.rotation.y = cam.rotation.y + 0.25
				gs._play("stand")
				gs._mat.set_shader_parameter("move", 0.4)
			match act:
				"camp": wa._build_camp(at, foot - at, false)
				"pack": wa._real_pack(at, foot - at)
				"sack": wa._sack(at)
				"tree", "log":
					var pv := Node3D.new()
					add_child(pv)
					pv.global_position = wa._ground(at + fw.cross(Vector3.UP) * 3.0)
					FallenTree.dead_tree(pv, null, Vector3.ZERO, 0.0, 0.3, wa._rng, 11.0)
					var d := -fw.cross(Vector3.UP)
					wa.tree = {"node": pv, "yaw": atan2(-d.z, d.x), "slope": 0.0}
					wa._pose_tree(0.0 if act == "tree" else 1.0)
					wa.tree = {}
				"shadow":
					var shp := foot + fw * 3.0
					shp.y = Terrain.height_at(shp.x, shp.z)
					var shn := UneaseMore.shadow_on_ground(shp, cam.rotation.y + PI + 0.6, 4.0, 0.52)
					add_child(shn)
					shn.global_position = shp
				"siege":   # Wesen vor dem Fenster in der Belagerungsnacht
					for sk in 4:
						var sf := SiegeExtras.deco_figure(self, ["creature", "seeker", "mauler", "scurrier"][sk])
						sf.global_position = wa._ground(foot + fw * (6.0 + sk * 2.5) + fw.cross(Vector3.UP) * (float(sk) * 3.0 - 4.5))
						sf.rotation.y = cam.rotation.y + PI * (0.5 if sk % 2 == 0 else 0.8)
						sf._clip("walk", 1.6)
				"hide":   # vor den Eingang des Verstecks in diesem Waldstück
					var hk := Vector2i(floori(x / WildForest.CHUNK), floori(z / WildForest.CHUNK))
					var hp: Dictionary = WildHides._settled.get(hk, {})
					if not hp.is_empty():
						var hy := float(hp["yaw"]) + 0.12
						var hc: Vector3 = (hp["pos"] as Vector3) + Vector3(sin(hy), 0, cos(hy)) * 3.6
						cam.global_position = Vector3(hc.x, Terrain.height_at(hc.x, hc.z) + 1.5, hc.z)
						cam.rotation = Vector3(deg_to_rad(-20.0), hy, 0)
				"fog":
					DayNightEnvironment.extra_fog = 0.95
					dn._apply(TimeManager.hour, 0.0)
				"seeker", "creature", "scurrier":
					var f := DayFigure.new()
					f.what = act
					f.mode = "back_turned"
					f.conf = DayEncounters.data()
					add_child(f)
					f.set_process(false)
					f.global_position = wa._ground(at)
					f.rotation.y = cam.rotation.y + PI
					if f._seeker:
						f._seeker._anim.advance(0.5)
		for i in int(a.get("frames", "14")):
			await get_tree().process_frame
		for lv: String in String(a.get("levels", "")).split(",", false):   # Nachtlicht-Stufen vergleichen (FearConfig.night_level), Augen gewöhnt
			FearConfig.get_default().night_level = float(lv)
			FearConfig.get_default().night_level_snow = float(lv)
			dn.set_process(false)
			dn.dark_adapt = float(a.get("adapt", "1"))
			dn._apply(TimeManager.hour, 0.0)
			for i in 10:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s_L%s.png" % [a.get("out", "/tmp/s"), q[0], lv])
		var sets: PackedStringArray = String(a.get("set", "")).split("~")
		for k in sets.size():
			if sets[k] != "":
				for r: Array in start:
					dn.env.set(r[0], r[1])
				dn._apply(TimeManager.hour, 0.0)
				for kv: String in sets[k].split("|", false):
					var v: Variant = str_to_var(kv.get_slice(":", 1))
					if v is String and (v as String).begins_with("*"):   # „*1.5“ = mal 1,5
						v = dn.env.get(kv.get_slice(":", 0)) * float((v as String).substr(1))
					elif v is String and (v as String).begins_with("="):   # „=fog_light_color“ = Wert einer anderen Eigenschaft
						v = dn.env.get((v as String).substr(1))
					dn.env.set(kv.get_slice(":", 0), v)
				dn.set_process(false)
				for i in 8:
					await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s%s.png" % [a.get("out", "/tmp/s"), q[0], "" if sets.size() < 2 else "_%d" % k])
			dn.set_process(true)
		var vr := get_viewport().get_viewport_rid()
		var info := PackedInt64Array()
		for t: int in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
			for w: int in [RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME]:
				info.append(RenderingServer.viewport_get_render_info(vr, t, w))
		print("BILD %s  sichtbar: %d Objekte %.2f Mio Dreiecke %d Aufrufe | Schatten: %d Objekte %.2f Mio Dreiecke %d Aufrufe" % [q[0], info[0], info[1] / 1e6, info[2], info[3], info[4] / 1e6, info[5]])
	OS.kill(OS.get_process_id())


## Steht für den Spieler (Gruppe „player“)
class Marker extends Node3D:
	var health := 100.0
