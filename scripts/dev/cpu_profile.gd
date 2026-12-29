class_name CpuProfile
extends RefCounted
## Welches Skript kostet wie viel Rechenzeit? Nimmt der Engine alle _process/_physics_process ab, ruft sie selbst auf und stoppt die Zeit.
## Start: godot --headless --path . -- --night-test=cpu [--cpu-at=x,z;x,z] [--cpu-night] [--cpu-inside]
## Ausgabe je Platz: Klasse, ms je Bild (Mittel), längster Aufruf, Zahl der Knoten.

static func run(host: Node) -> int:
	var tree := host.get_tree()
	var scene := tree.current_scene
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	ThreatDirector.set_process(false)
	var night := "--cpu-night" in OS.get_cmdline_user_args()
	TimeManager.set_time(6, 22.0 if night else 13.0)
	TimeManager.running = false
	var player := tree.get_first_node_in_group("player") as Player
	player.set_physics_process(false)
	var spots: Array = [["Stube", Vector3(-1, 0.6, 1)], ["Hof", Vector3(-3, 0.2, 14)], ["Talwald", Vector3(-60, 0, 60)], ["Wald draußen", Vector3(300, 0, -300)],
			["Rasthaus", WorldMap.place_point("raststation") + Vector3(0, 0, 14)]]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cpu-at="):
			spots.clear()
			for q in a.get_slice("=", 1).split(";"):
				spots.append([q, Vector3(float(q.get_slice(",", 0)), 0, float(q.get_slice(",", 1)))])
	if "--cpu-walk" in OS.get_cmdline_user_args():
		await _walk(tree, scene, player)
		return 0
	for s: Array in spots:
		await _spot(tree, scene, player, s[0], s[1])
	return 0


static func _spot(tree: SceneTree, scene: Node, player: Player, title: String, pos: Vector3) -> void:
	var terrain := scene.get_node("Terrain") as Terrain
	pos.y = maxf(pos.y, Terrain.height_at(pos.x, pos.z)) + 0.1
	terrain.load_around(pos, 120.0)
	player.global_position = pos
	var wild := scene.get_node_or_null("WildForest") as WildForest
	var n := 0
	while n < 3000 and (n < 200 or terrain.is_loading() or (wild and wild.is_loading())):
		n += 1
		await tree.process_frame
	if StaticBatcher.current and StaticBatcher.current.enabled:
		StaticBatcher.current.finish_now()
	for i in 300:
		await tree.process_frame
	var proc: Array = []
	var phys: Array = []
	for node: Node in tree.root.find_children("*", "", true, false):
		if node.get_script() == null or not node.can_process():
			continue
		if node.is_processing() and node.has_method("_process"):
			proc.append(node)
			node.set_process(false)
		if node.is_physics_processing() and node.has_method("_physics_process"):
			phys.append(node)
			node.set_physics_process(false)
	var sum := {}
	var peak := {}
	var count := {}
	const FRAMES := 240
	for f in FRAMES:
		await tree.process_frame
		for pass_i in 2:
			for node: Variant in ([proc, phys][pass_i] as Array):
				if not is_instance_valid(node):
					continue
				var key := String((node as Node).get_script().get_global_name())
				if key == "":
					key = String((node as Node).get_script().resource_path.get_file())
				key += "" if pass_i == 0 else " (Physik)"
				var t0 := Time.get_ticks_usec()
				if pass_i == 0:
					node._process(1.0 / 60.0)
				else:
					node._physics_process(1.0 / 60.0)
				var us := Time.get_ticks_usec() - t0
				sum[key] = float(sum.get(key, 0.0)) + us
				peak[key] = maxi(int(peak.get(key, 0)), us)
				if f == 0:
					count[key] = int(count.get(key, 0)) + 1
	for node: Variant in proc:
		if is_instance_valid(node):
			node.set_process(true)
	for node: Variant in phys:
		if is_instance_valid(node):
			node.set_physics_process(true)
	var keys := sum.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return float(sum[a]) > float(sum[b]))
	var total := 0.0
	for k: String in keys:
		total += float(sum[k])
	print("RECHNEN %s: %.2f ms je Bild in %d Skripten (%d + %d Knoten)" % [title, total / FRAMES / 1000.0, keys.size(), proc.size(), phys.size()])
	for k: String in keys.slice(0, 16):
		print("RECHNEN    %-30s %7.3f ms   längster %6.2f ms   %d Knoten" % [k, float(sum[k]) / FRAMES / 1000.0, float(peak[k]) / 1000.0, int(count.get(k, 0))])


## Rennen quer durch den Wald (wie FpsTest): Welches Skript steckt hinter jedem Ruckler? --cpu-walk
static func _walk(tree: SceneTree, scene: Node, player: Player) -> void:
	var terrain := scene.get_node("Terrain") as Terrain
	var wild := scene.get_node("WildForest") as WildForest
	for route: Array in [[Vector3(20, 0, -90), Vector3(0.35, 0, -1)], [Vector3(-90, 0, 30), Vector3(-1, 0, 0.25)], [Vector3(-3, 0, 120), Vector3(0.05, 0, 1)], [Vector3(100, 0, 60), Vector3(1, 0, 0.6)]]:
		var from: Vector3 = route[0]
		var dir: Vector3 = (route[1] as Vector3).normalized()
		player.global_position = Vector3(from.x, Terrain.height_at(from.x, from.z) + 0.2, from.z)
		terrain.load_around(player.global_position, 120.0)
		var n := 0
		while n < 3000 and (n < 200 or terrain.is_loading() or wild.is_loading()):
			n += 1
			await tree.process_frame
		var proc: Array = []
		for node: Node in tree.root.find_children("*", "", true, false):
			if node.get_script() != null and node.can_process() and node.is_processing() and node.has_method("_process"):
				proc.append(node)
				node.set_process(false)
		var t := 0.0
		var frames := 0
		var over := {8: 0, 16: 0, 33: 0}
		var last := Time.get_ticks_usec()
		var lines: Array = []
		while t < 30.0:
			await tree.process_frame
			var now := Time.get_ticks_usec()
			var other := (now - last) / 1000.0     # Engine, Physik, Aufgeschobenes
			var top := ""
			var top_ms := 0.0
			var all := 0.0
			for node: Variant in proc:
				if not is_instance_valid(node):
					continue
				var t0 := Time.get_ticks_usec()
				node._process(1.0 / 60.0)
				var ms := (Time.get_ticks_usec() - t0) / 1000.0
				all += ms
				if ms > top_ms:
					top_ms = ms
					top = String((node as Node).name)
			last = Time.get_ticks_usec()
			t += 1.0 / 60.0
			frames += 1
			var p := from + dir * player.sprint_speed * t
			player.global_position = Vector3(p.x, Terrain.height_at(p.x, p.z) + 0.2, p.z)
			for k: int in over:
				if all + other > k:
					over[k] += 1
			if all + other > 12.0:
				lines.append("RUCKLER %.1f s bei (%.0f | %.0f): Skripte %.1f ms (am meisten %s %.1f), Rest %.1f ms" % [t, p.x, p.z, all, top, top_ms, other])
		for node: Variant in proc:
			if is_instance_valid(node):
				node.set_process(true)
		print("RUCKLER Strecke ab %s: %d Bilder, über 8/16/33 ms: %d/%d/%d" % [from, frames, over[8], over[16], over[33]])
		for l: String in lines.slice(0, 25):
			print(l)
