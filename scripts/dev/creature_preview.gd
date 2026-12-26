extends Node
## Schnelle Vorschau einer Gegner-Figur ohne die ganze Welt:
## xvfb-run godot --path . --rendering-driver vulkan --resolution 960x540 res://scenes/dev/creature_preview.tscn -- --out=/pfad/bild.png --pose=warn|charge|stalk --angle=0
## Sucher: --what=seeker  (Abstand --dist=3.6), Kreatur: --what=creature
## Wechselbalg: --changeling=masks (alle Tarnungen, oben deutlicher Fehler, unten feiner) | --changeling=true (wahre Gestalt)

func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/preview.png"
	var pose := "warn"
	var angle := 20.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.get_slice("=", 1)
		if a.begins_with("--pose="): pose = a.get_slice("=", 1)
		if a.begins_with("--angle="): angle = float(a.get_slice("=", 1))
	var world := Node3D.new()
	add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.62, 0.7)
	e.ambient_light_color = Color(0.6, 0.65, 0.7)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 20)
	floor.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.38, 0.25)
	floor.material_override = fm
	world.add_child(floor)
	if "--what=manipulator" in OS.get_cmdline_user_args():
		# Manipulator vor schwarzem Grund (Steckbrief-Bild): nur sein schwaches Leuchten
		e.background_color = Color(0, 0, 0)
		e.ambient_light_energy = 0.05
		sun.light_energy = 0.15
		floor.visible = false
		var mp := Manipulator.new()
		world.add_child(mp)
		mp.set_process(false)
		mp.global_position = Vector3.ZERO
		mp.rotation_degrees.y = angle
		mp._model.visible = true
		mp._eye.emission_energy_multiplier = 3.0
		var cmp := Camera3D.new()
		world.add_child(cmp)
		cmp.position = Vector3(0, 1.55, 6.2)
		cmp.look_at(Vector3(0, 1.5, 0))
		cmp.fov = 34
		for i in 12:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
		return
	if "--what=schellenbalg" in OS.get_cmdline_user_args():
		# Schellenbalg: Stand mit Fackel, Rennen, Rückwärts, Schlag (Clip-Mitte)
		var clips := ["Idle Torch", "Sprint", "Walk Backward", "Overhand Throw"]
		var sbs: Array = []
		for i in clips.size():
			var sb := Schellenbalg.new()
			sb.torch_on = i == 0 or "--torch=1" in OS.get_cmdline_user_args()
			sb.mode = "preview"
			world.add_child(sb)
			sb.set_process(false)
			sb.position = Vector3(-3.3 + i * 2.2, 0, 0)
			sb.rotation_degrees.y = angle
			sb._play(clips[i], 0.0, 0.0)
			sbs.append(sb)
		var cs := Camera3D.new()
		world.add_child(cs)
		cs.position = Vector3(0, 1.4, 7.5)
		cs.look_at(Vector3(0, 1.1, 0))
		if "--close=1" in OS.get_cmdline_user_args():
			cs.position = Vector3(-3.3, 1.5, 3.2)
			cs.look_at(Vector3(-3.3, 1.3, 0))
		if "--close=body" in OS.get_cmdline_user_args():   # ganzer Körper von nah (dritter Arm, 15.12.)
			cs.position = Vector3(-3.3, 0.4, 6.2)
			cs.look_at(Vector3(-3.3, 0.1, 0))
			for sb: Schellenbalg in sbs:
				print("[Vorschau] dritter Arm: ", sb._extra_arm.size(), " Glieder")
		cs.fov = 50
		await get_tree().process_frame
		for sb: Schellenbalg in sbs:
			if sb._anim:
				sb._anim.seek(sb._anim.current_animation_length * 0.45, true)
		for i in 6:
			await get_tree().process_frame
		for sb: Schellenbalg in sbs:
			sb._update_torch(0.0)
		for i in 6:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
		return
	var cl := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--changeling="): cl = a.get_slice("=", 1)
	if cl != "":
		_changeling_lineup(world, cl, angle)
		for i in 12:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
		return
	var what := "mauler"
	var dist := 3.6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--what="): what = a.get_slice("=", 1)
		if a.begins_with("--dist="): dist = float(a.get_slice("=", 1))
	if what == "arm":
		var arm := SeekerArm.new()
		arm.cfg = SeekerConfig.get_default()
		world.add_child(arm)
		arm._out = 1.0
		for i in 4:
			await get_tree().process_frame
		arm._root.position = Vector3(0, -SeekerArm.SINK, 0)
		arm._root.rotation_degrees = Vector3(25, 0, 10)
		arm._j1.rotation_degrees = Vector3(35, 0, -15)
		arm.set_process(false)
		var cam3 := Camera3D.new()
		world.add_child(cam3)
		cam3.position = Vector3(1.3, 1.1, 1.3)
		cam3.look_at(arm._j1.global_position)
		for i in 10:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
		return
	if what == "creature":
		# Kreatur (CreatureModel): --pose=up (aufrecht) | lineup (aufrecht, Schritt, allen Vieren, Hocke, Schlag)
		if pose == "clips":
			# Bewegungen aus der Datei (wie sie die Kreatur aufrecht nutzt), die letzte mit gedrehtem Kopf
			var clips := ["Idle", "Zombie Walk Forward", "Walk Forward", "Zombie Run Forward Right", "Crouch Idle"]
			for i in clips.size():
				var h := Node3D.new()
				world.add_child(h)
				h.position.x = (i - 2) * 1.3
				h.rotation_degrees.y = angle
				var pp := CreatureModel.build(h)
				var rg := pp["rig"] as CreatureRig
				rg.clip_weight = 1.0
				rg.play_clip(clips[i], 1.0, 0.0)
				if i == 0:
					(pp["head"] as Node3D).rotation_degrees.y = 60.0
					(pp["head"] as Node3D).rotation_degrees.z = 18.0
				rg.apply(0.4)
		var poses := ["up"] if pose != "lineup" else ["up", "walk", "crawl", "crouch", "strike"]
		if pose == "clips":
			poses = []
		for i in poses.size():
			var holder := Node3D.new()
			world.add_child(holder)
			holder.position.x = (i - (poses.size() - 1) * 0.5) * 1.3
			holder.rotation_degrees.y = angle
			var parts := CreatureModel.build(holder)
			_creature_pose(parts, poses[i])
		var cam4 := Camera3D.new()
		world.add_child(cam4)
		cam4.position = Vector3(0, 1.1 if poses.size() == 1 else 1.0, dist)
		cam4.look_at(Vector3(0, 0.75 if dist > 2.0 else 1.1, 0))
		cam4.fov = 50
		if pose == "face":
			# Nahaufnahme des Kopfes
			var eh := CreatureModel.eye_height()
			cam4.position = Vector3(0.22, eh + 0.02, 0.7)
			cam4.look_at(Vector3(0, eh - 0.08, 0))
			cam4.fov = 45
		for i in 12:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
		return
	if what == "seeker":
		# Sucher (echtes Modell): --pose=lineup (stehen, gehen, schnell, gebückt am Fenster, Schlag) | face (Kopf nah) | sonst stehend
		var states := ["idle"]
		if pose == "lineup":
			states = ["idle", "walk", "fast", "house", "strike"]
		var cam2 := Camera3D.new()
		world.add_child(cam2)
		for i in states.size():
			var sk := Seeker.new()
			world.add_child(sk)
			sk.set_process(false)
			sk.position = Vector3((i - (states.size() - 1) * 0.5) * 1.6, 0, 0)
			sk.rotation_degrees.y = angle
			match states[i]:
				"walk":
					sk._path = [Vector3(0, 0, 50)]
					sk.state = Seeker.State.SEARCH
				"fast":
					sk._path = [Vector3(0, 0, 50)]
					sk.state = Seeker.State.INVESTIGATE
				"house":
					sk.state = Seeker.State.HOUSE
				"strike":
					sk.state = Seeker.State.STRIKE
					sk._play("Overhand Throw", 0.0, 1.0)
				_:
					sk._head_yaw = 0.5
					sk._head_roll = 0.2
			for k in 20:
				sk._animate(0.03 if states[i] != "strike" else 0.02)
		cam2.position = Vector3(0, 1.6, dist + 1.0 + (states.size() - 1) * 1.2)
		cam2.look_at(Vector3(0, 1.35, 0))
		cam2.fov = 50
		if pose == "face":
			cam2.position = Vector3(0.35, 2.45, 1.1)
			cam2.look_at(Vector3(0, 2.3, 0.1))
			cam2.fov = 40
		for i in 12:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
		return
	if pose == "lineup":
		# Zerfleischer in fünf Zuständen nebeneinander (Bewegungen aus der Modelldatei)
		var list := [["stalk", Mauler.State.STALK, 0.0], ["stalk", Mauler.State.STALK, 2.2], ["warn", Mauler.State.WARN, 0.0],
				["charge", Mauler.State.CHARGE, 5.3], ["strike", Mauler.State.STRIKE, 0.0]]
		for i in list.size():
			var mm := Mauler.new()
			world.add_child(mm)
			mm.set_process(false)
			mm.position.x = (i - 2) * 2.2
			mm.rotation_degrees.y = angle
			mm.state = list[i][1]
			mm._speed_now = list[i][2]
			mm._animate(0.0)
			if mm._anim:
				mm._anim.advance(0.5)
		var cml := Camera3D.new()
		world.add_child(cml)
		cml.position = Vector3(0, 2.2, dist)
		cml.look_at(Vector3(0, 0.9, 0))
		for i in 12:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(out)
		get_tree().quit()
		return
	var m := Mauler.new()
	world.add_child(m)
	m.set_process(false)
	m.rotation_degrees.y = angle
	m.state = {"warn": Mauler.State.WARN, "face": Mauler.State.WARN, "charge": Mauler.State.CHARGE, "strike": Mauler.State.STRIKE}.get(pose, Mauler.State.STALK)
	m._speed_now = m.cfg.charge_speed if pose == "charge" else (0.0 if pose != "stalk" else m.cfg.stalk_speed)
	m._swing = 0.5
	for k in 30:
		m._animate(0.1)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.position = Vector3(0, 1.3, dist)
	cam.look_at(Vector3(0, 1.05, 0))
	cam.fov = 50
	if pose == "face":
		# Nahaufnahme des Kopfes (Augen, Hauer, Zähne)
		for i in 3:
			await get_tree().process_frame
		var em := m.find_child("EyeMount", true, false) as Node3D
		var t := em.global_position if em else Vector3(0, 1.4, 0.5)
		cam.position = t + Vector3(0.3, 0.02, 0.95)
		cam.look_at(t + Vector3(0, -0.1, 0))
		cam.fov = 40
	for i in 12:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out)
	get_tree().quit()


func _changeling_lineup(world: Node3D, what: String, angle: float) -> void:
	var cam := Camera3D.new()
	world.add_child(cam)
	if what == "true":
		for i in 2:
			var r := Node3D.new()
			world.add_child(r)
			r.position = Vector3(-0.9 + i * 1.8, 0, 0)
			r.rotation_degrees.y = angle - 20.0 + i * 40.0
			ChangelingModel.build_true(r, "crouch" if i == 0 else "stand")
		cam.position = Vector3(0, 1.3, 4.2)
		cam.look_at(Vector3(0, 0.95, 0))
		cam.fov = 50
		return
	if what in ["bench", "signpost", "backpack"]:   # echt (nur Bank) | fein | deutlich nebeneinander
		if what == "bench":
			VehicleModel.build(world, "park_bench", false)
		for i in 2:
			var r := Node3D.new()
			world.add_child(r)
			r.position = Vector3(2.15 * (i + 1), 0, 0)
			ChangelingModel.build(r, what, i == 0)
		cam.position = Vector3(2.15, 1.6, 4.6)
		cam.look_at(Vector3(2.15, 0.7 if what == "bench" else 1.0, 0))
		cam.fov = 60
		return
	var kinds := ChangelingModel.KINDS
	for row in 2:
		for i in kinds.size():
			var r := Node3D.new()
			world.add_child(r)
			r.position = Vector3(-6.75 + i * 1.5, 0, -row * 2.6)
			r.rotation_degrees.y = angle
			ChangelingModel.build(r, kinds[i], row == 1)
	cam.position = Vector3(0, 3.2, 8.5)
	cam.look_at(Vector3(0, 0.6, -1.3))
	cam.fov = 58


## Haltungen wie in Creature._animate (Schritt, allen Vieren) bzw. CreatureModel.pose_crouch / Creature._strike.
func _creature_pose(p: Dictionary, pose: String) -> void:
	match pose:
		"walk":
			for side: int in [-1, 1]:
				(p["leg_%d" % side] as Node3D).rotation_degrees.x = 28.0 * side
				(p["knee_%d" % side] as Node3D).rotation_degrees.x = maxf(0.0, -28.0 * side) * 1.2 + 6.0
				(p["arm_%d" % side] as Node3D).rotation_degrees.x = -28.0 * side * 0.6 - 4.0
				(p["forearm_%d" % side] as Node3D).rotation_degrees.x = -10.0
		"crawl":
			(p["hips"] as Node3D).position.y = 0.74
			(p["torso"] as Node3D).rotation_degrees.x = 75.0
			(p["neck"] as Node3D).rotation_degrees.x = -58.0
			for side: int in [-1, 1]:
				(p["leg_%d" % side] as Node3D).rotation_degrees.x = -50.0 + 20.0 * side
				(p["knee_%d" % side] as Node3D).rotation_degrees.x = 95.0
				(p["arm_%d" % side] as Node3D).rotation_degrees.x = -95.0 - 20.0 * side
				(p["forearm_%d" % side] as Node3D).rotation_degrees.x = 35.0
		"crouch":
			CreatureModel.pose_crouch(p)
		"strike":
			(p["arm_1"] as Node3D).rotation_degrees.x = -110.0
			(p["torso"] as Node3D).rotation_degrees.x = 22.0
