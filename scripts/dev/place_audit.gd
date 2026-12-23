class_name PlaceAudit
extends RefCounted
## Orts-Prüfer (Christian 18.12.: „bei jedem Compound passt etwas nicht“). Klopft einen Ort mechanisch ab:
##  1 leuchtende Schrift (Label3D ohne `shaded`)
##  2 Schwebendes: Teile(-gruppen), die weder am Boden noch an etwas Geerdetem hängen
##  3 Teile, die schief über dem Hang stehen (eine Seite am Boden, die andere in der Luft)
##  4 Begehbarkeit: Raster mit dem Spielerkörper – wohin kommt man von außen zu Fuß, wohin nur mit Sprung, wohin gar nicht,
##    aus welchen Stellen kommt man nicht mehr heraus
##  5 Dinge zum Benutzen (Funde, Notizen, Schalter), an die man nicht herankommt
##  6 Durchlässiges: Stellen, an denen man IN einem sichtbaren Teil stehen kann
##  7 unsichtbare Sperren: fester Körper ohne sichtbares Teil in der Nähe
## Start: godot --headless --path . -- --night-test=audit --places=struktur,hochsitz,hoehle [--audit-out=/tmp/audit] [--audit-r=22]
## Ausgabe je Ort: <ort>.txt (Liste), <ort>.png (Draufsicht: grün = zu Fuß, gelb = nur mit Sprung, rot = unerreichbar,
## violett = Falle, dunkel = versperrt; weiße Punkte = Benutzbares, rote Kreuze = nicht erreichbar, blaue Rauten = Schwebendes).
## Vieles ist Absicht (Leiter, schwebende Kiesel der Struktur) – die Liste ist zum Durchsehen, kein Urteil.

const STEP := 0.2            # Rasterweite der Begehbarkeit
const TOUCH := 0.04          # so nah gelten zwei Teile als verbunden
const GROUND_TOL := 0.12     # so weit darf ein Teil über dem Gelände enden und steht trotzdem
const LIP := 0.29            # höhere Kante = zu hoch zum Gehen (Player._step_up steigt seit 22.12. Stufen bis 0,30 m von selbst)
const LIFT := 0.25           # neben einer Stufe darf der Körper die Kante berühren
const JUMP_UP := 0.65        # so hoch kommt man mit einem Sprung
const DROP := 2.6            # so tief lässt man sich fallen
const R_BODY := 0.30         # Spielerkörper (etwas schlanker als echt, damit Streifen an Wänden nicht zählen)
const SKIP_NAMES := ["Glow", "Beam", "Cone", "Halo", "Flare", "Mote", "Smoke", "Steam", "Breath", "Wisp", "Fog", "Dust", "Spark"]
const CLASS_PLACES := {"struktur": "AlienStructure", "hochsitz": "RangerTower", "hoehle": "StreamCave", "absturz": "CrashSite"}


class Part:
	var node: Node3D
	var path: String
	var body: bool = false           # fester Körper statt sichtbares Teil
	var center: Vector3
	var axes: Array = []             # drei Einheitsvektoren
	var half: Vector3
	var lo: Vector3                  # Welt-Kasten
	var hi: Vector3
	var grounded: bool = false
	var gap: float = 0.0             # Unterkante über dem Gelände (kleinster Wert der Proben)
	var tilt_gap: float = 0.0        # größter Wert der Proben (Hang)


static func run(host: Node) -> int:
	var tree := host.get_tree()
	var ids: PackedStringArray = []
	var out := "/tmp/audit"
	var r_arg := 0.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--places="):
			ids = arg.get_slice("=", 1).split(",")
		if arg.begins_with("--audit-out="):
			out = arg.get_slice("=", 1)
		if arg.begins_with("--audit-r="):
			r_arg = float(arg.get_slice("=", 1))
	DirAccess.make_dir_recursive_absolute(out)
	ThreatDirector.set_process(false)
	TimeManager.running = false
	var total := 0
	for id in ids:
		total += await audit(tree, id, out, r_arg)
	print("ORTS-PRÜFER: %d Auffälligkeiten in %d Orten → %s" % [total, ids.size(), out])
	return 0


static func place_root(scene: Node, id: String) -> Node3D:
	if CLASS_PLACES.has(id):
		return scene.get_node_or_null(String(CLASS_PLACES[id])) as Node3D
	return scene.get_node_or_null("Places/" + id) as Node3D


static func audit(tree: SceneTree, id: String, out: String, r_arg: float = 0.0) -> int:
	var scene := tree.current_scene
	var root := place_root(scene, id)
	if root == null:
		print("ORTS-PRÜFER: Ort %s nicht gefunden" % id)
		return 0
	var player := tree.get_first_node_in_group("player") as Player
	var terrain := scene.get_node("Terrain") as Terrain
	player.set_physics_process(false)
	# Ort laden (Gelände, Wald), Spieler weit nach oben aus dem Weg
	var parts := _collect(scene, root)
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for p: Part in parts:
		if p.half.length() > 60.0:
			continue
		lo = lo.min(p.lo)
		hi = hi.max(p.hi)
	var mid := (lo + hi) * 0.5
	var radius := clampf(Vector2(hi.x - lo.x, hi.z - lo.z).length() * 0.5 + 4.0, 8.0, 70.0)
	if r_arg > 0.0:
		radius = r_arg
	terrain.load_around(mid, radius + 80.0)
	player.global_position = mid + Vector3(0, 400, 0)
	var wild := scene.get_node_or_null("WildForest") as WildForest
	if wild:
		wild.update_around(mid, 0.0)
	var waited := 0
	while waited < 3000 and (waited < 30 or terrain.is_loading() or (wild and wild.is_loading())):
		waited += 1
		await tree.process_frame
	# Richtige Türen (Door) sind für den Prüfer offen – sonst gilt alles dahinter als unerreichbar (Schäferkarren, 23.12.)
	for d in tree.current_scene.find_children("*", "Door", true, false):
		if (tree.current_scene.get_node("Places") as Node).is_ancestor_of(d):
			(d as Door).set_open(true)
	await tree.create_timer(1.2).timeout
	for i in 4:
		await tree.physics_frame
	parts = _collect(scene, root)
	var space := (scene as Node3D).get_world_3d().direct_space_state
	var lines: PackedStringArray = []
	var marks: Array = []      # [art, Weltpunkt] für die Draufsicht
	var count := 0
	lines.append("ORT %s (%s) · Mitte %s · Radius %.0f m · %d Teile" % [id, root.name, _s(mid), radius, parts.size()])

	# 1 Schrift
	var glow: PackedStringArray = []
	for n in root.find_children("*", "Label3D", true, false):
		var l := n as Label3D
		if l.is_visible_in_tree() and not l.shaded:
			glow.append("  %s  „%s“" % [root.get_path_to(l), l.text.left(40).replace("\n", " / ")])
	lines.append("\n1 LEUCHTENDE SCHRIFT: %d" % glow.size())
	lines.append_array(glow)
	count += glow.size()

	# 2 + 3 Schwebendes und Schiefes
	_ground_parts(parts, root, space, player)
	var groups := _clusters(parts)
	var floating: Array = []
	for g: Array in groups:
		var any_ground := false
		var meshes := 0
		for p: Part in g:
			any_ground = any_ground or p.grounded
			meshes += 0 if p.body else 1
		if not any_ground and meshes > 0:
			floating.append(g)
	floating.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
	lines.append("\n2 SCHWEBENDES: %d Gruppen" % floating.size())
	for g: Array in floating:
		var c := Vector3.ZERO
		var low := INF
		var names: PackedStringArray = []
		for p: Part in g:
			c += p.center
			low = minf(low, p.gap)
			if names.size() < 4 and not p.body:
				names.append("%s %s" % [p.path, _dim(p)])
		c /= float(g.size())
		lines.append("  %d Teile, %.2f m über dem Boden, bei %s (lokal %s): %s" % [g.size(), low, _s(c), _s(root.to_local(c)), ", ".join(names)])
		marks.append(["float", c])
	count += floating.size()
	# 2b kleine Teile, unter denen nichts ist (hängen höchstens seitlich an etwas) – Wandschilder u. Ä. sind Absicht
	var hanging: PackedStringArray = []
	for p: Part in parts:
		if p.body or p.grounded or maxf(p.half.x, maxf(p.half.y, p.half.z)) > 0.4 or (p.axes[1] as Vector3).y < 0.9:
			continue
		var probe := Vector3(p.center.x, p.lo.y - 0.03, p.center.z)
		var held := false
		for o: Part in parts:
			if o != p and probe.x > o.lo.x - 0.02 and probe.x < o.hi.x + 0.02 and probe.y > o.lo.y - 0.02 and probe.y < o.hi.y + 0.02 and probe.z > o.lo.z - 0.02 and probe.z < o.hi.z + 0.02:
				held = true
				break
		if not held:
			var q := PhysicsRayQueryParameters3D.create(probe + Vector3(0, 0.08, 0), probe + Vector3(0, -0.05, 0), 1, [player.get_rid()])
			held = not space.intersect_ray(q).is_empty()
		if not held:
			hanging.append("  %s %s bei %s (lokal %s), %.2f m über dem Boden" % [p.path, _dim(p), _s(p.center), _s(root.to_local(p.center)), p.gap])
	lines.append("\n2b OHNE AUFLAGE (nichts direkt darunter): %d" % hanging.size())
	lines.append_array(hanging)
	var tilted: PackedStringArray = []
	for p: Part in parts:
		if not p.body and p.grounded and p.tilt_gap > 0.4 and maxf(p.hi.x - p.lo.x, p.hi.z - p.lo.z) > 0.6 and p.half.length() < 12.0:
			tilted.append("  %s: eine Seite %.2f m über dem Hang, bei %s" % [p.path, p.tilt_gap, _s(p.center)])
	lines.append("\n3 SCHIEF ÜBER DEM HANG: %d" % tilted.size())
	lines.append_array(tilted)
	count += tilted.size()

	# 4 Begehbarkeit
	var grid := _walk_grid(space, player, mid, radius, hi.y)
	_edges(space, player, grid)
	var seeds: Array = []
	for key: Vector2i in grid["cols"]:
		var wp := _col_pos(grid, key)
		if Vector2(wp.x - mid.x, wp.z - mid.z).length() > radius - 1.2:
			for c: Dictionary in grid["cols"][key]:
				if absf(float(c["y"]) - Terrain.height_at(wp.x, wp.z)) < 0.35 and not bool(c["crouch"]):
					seeds.append(c)
	var cells: Array = grid["cells"]
	# Leitern: oben ankommen zählt wie zu Fuß (die Leiter selbst wird unter 5 geprüft)
	for n in root.find_children("*", "", true, false):
		if n is TowerLadder:
			var lt: Vector3 = (n as TowerLadder).to_global((n as TowerLadder).top)
			for c: Dictionary in cells:
				var cp: Vector3 = c["pos"]
				if absf(cp.y - lt.y) < 0.6 and Vector2(cp.x - lt.x, cp.z - lt.z).length() < 1.0:
					seeds.append(c)
	_flood(seeds, "walk", "out", false)       # zu Fuß
	_flood(seeds, "jump", "out_j", false)     # mit Sprüngen
	_flood(seeds, "back", "in_j", true)       # von hier kommt man wieder hinaus (mit Sprüngen)
	var n_walk := 0
	var n_jump := 0
	var n_trap := 0
	var n_none := 0
	for c: Dictionary in cells:
		if c.get("walk", false):
			n_walk += 1
		elif c.get("jump", false):
			n_jump += 1
		else:
			n_none += 1
		if c.get("jump", false) and not c.get("back", false):
			n_trap += 1
	lines.append("\n4 BEGEHBARKEIT: %d Stellen · zu Fuß %d · nur mit Sprung %d · unerreichbar %d · Fallen %d" % [cells.size(), n_walk, n_jump, n_none, n_trap])
	for kind: String in ["jump", "none", "trap"]:
		var isl := _islands(grid, kind)
		var title: String = {"jump": "nur mit Sprung", "none": "unerreichbar", "trap": "Falle (hinein, nicht heraus)"}[kind]
		for g: Dictionary in isl:
			if int(g["n"]) < (10 if kind != "trap" else 4):
				continue
			# Baumstümpfe, Stämme, Felsen des Waldes (nicht Teil des Ortes) sind keine Meldung wert
			var fl := g["floor"] as Node
			if kind != "trap" and (fl == null or not root.is_ancestor_of(fl)) and int(g["n"]) * STEP * STEP < 6.0:
				continue
			lines.append("  %s: %.1f m² bei %s (lokal %s), Höhe über Gelände %.2f" % [title, int(g["n"]) * STEP * STEP, _s(g["c"]), _s(root.to_local(g["c"])),
					float((g["c"] as Vector3).y) - Terrain.height_at(float((g["c"] as Vector3).x), float((g["c"] as Vector3).z))])
			count += 1

	# 5 Benutzbares
	var unreachable: PackedStringArray = []
	var seen_i := 0
	for n in root.find_children("*", "", true, false):
		if not (n is Interactable) or not (n as Node3D).is_visible_in_tree():
			continue
		seen_i += 1
		var it := n as Interactable
		var tp := _target_point(it)
		var res := _reach(space, player, grid, it, tp)
		marks.append(["use" if res == "walk" else "nouse", tp])
		if res != "walk":
			var prompt := String(it.get_prompt(player))
			unreachable.append("  %s (%s) bei %s (lokal %s): %s" % [root.get_path_to(it), prompt.left(40), _s(tp), _s(root.to_local(tp)),
					{"jump": "nur mit Sprung", "none": "nicht erreichbar", "far": "keine begehbare Stelle in Reichweite"}[res]])
	lines.append("\n5 BENUTZBARES: %d, davon auffällig %d" % [seen_i, unreachable.size()])
	lines.append_array(unreachable)
	count += unreachable.size()

	# 6 Durchlässiges
	var inside := _inside_meshes(parts, cells)
	lines.append("\n6 MAN STEHT IN EINEM TEIL: %d" % inside.size())
	for e: Array in inside:
		lines.append("  %s %s: %d Stellen, z. B. %s (lokal %s)" % [(e[0] as Part).path, _dim(e[0]), int(e[1]), _s(e[2]), _s(root.to_local(e[2]))])
	count += inside.size()

	# 7 unsichtbare Sperren
	var ghosts := _ghost_blocks(parts, grid, root)
	lines.append("\n7 UNSICHTBARE SPERREN: %d" % ghosts.size())
	for e: Array in ghosts:
		lines.append("  %s: %d Stellen, z. B. %s" % [String(e[0]), int(e[1]), _s(e[2])])
	count += ghosts.size()

	# Schnitt entlang einer Linie (zum Nachsehen): --audit-line=x0,z0,x1,z1 in Weltkoordinaten
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--audit-line="):
			var v := arg.get_slice("=", 1).split(",")
			var a2 := Vector2(float(v[0]), float(v[1]))
			var b2 := Vector2(float(v[2]), float(v[3]))
			lines.append("\nSCHNITT %s → %s (Höhe:Art, G = Gelände)" % [a2, b2])
			var steps := int(a2.distance_to(b2) / 0.4)
			for i in steps + 1:
				var w := a2.lerp(b2, float(i) / maxf(steps, 1))
				var key := Vector2i(int(round((w.x - mid.x) / STEP)), int(round((w.y - mid.z) / STEP)))
				var txt := "  (%.1f | %.1f) G %.2f:" % [w.x, w.y, Terrain.height_at(w.x, w.y)]
				for c: Dictionary in grid["cols"].get(key, []):
					txt += "  %.2f:%s%s" % [float(c["y"]), _kind(c), "(duck)" if bool(c["crouch"]) else ""]
					for h2: Dictionary in c.get("by", []):
						txt += " [%s]" % str((h2["collider"] as Node).get_path()).right(70)
				lines.append(txt)
	var f := FileAccess.open("%s/%s.txt" % [out, id], FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")
	f.close()
	_draw(grid, marks, mid, radius, "%s/%s.png" % [out, id])
	print("\n".join(lines))
	player.set_physics_process(true)
	return count


# --- Teile -----------------------------------------------------------------------------------------

static func _collect(scene: Node, root: Node3D) -> Array:
	var parts: Array = []
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree() or m.has_meta("batch"):
			continue
		var skip := false
		for s: String in SKIP_NAMES:
			if String(m.name).contains(s):
				skip = true
		if skip:
			continue
		parts.append(_part(root, m, m.mesh.get_aabb(), false))
	for n in root.find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		if cs.shape == null or cs.disabled or not (cs.get_parent() is StaticBody3D):
			continue
		if ((cs.get_parent() as StaticBody3D).collision_layer & 1) == 0:
			continue
		var dm := cs.shape.get_debug_mesh()
		if dm == null:
			continue
		var p := _part(root, cs, dm.get_aabb(), true)
		parts.append(p)
	return parts


static func _part(root: Node3D, n: Node3D, box: AABB, body: bool) -> Part:
	var p := Part.new()
	p.node = n
	p.path = String(root.get_path_to(n))
	if String(n.name).begins_with("@"):
		# namenloses Teil: nächster benannter Vorfahr + Nummer unter den Geschwistern (zum Wiederfinden im Bau-Code)
		var up: Node = n.get_parent()
		while up != root and String(up.name).begins_with("@"):
			up = up.get_parent()
		p.path = "%s#%d" % ["(Ort)" if up == root else String(root.get_path_to(up)), n.get_index()]
	p.body = body
	var t := n.global_transform
	p.center = t * box.get_center()
	var sc := t.basis.get_scale()
	p.axes = [t.basis.x.normalized(), t.basis.y.normalized(), t.basis.z.normalized()]
	p.half = box.size * 0.5 * sc
	p.lo = Vector3(INF, INF, INF)
	p.hi = Vector3(-INF, -INF, -INF)
	for i in 8:
		var c: Vector3 = p.center + (p.axes[0] as Vector3) * p.half.x * (1 if i & 1 else -1) + (p.axes[1] as Vector3) * p.half.y * (1 if i & 2 else -1) + (p.axes[2] as Vector3) * p.half.z * (1 if i & 4 else -1)
		p.lo = p.lo.min(c)
		p.hi = p.hi.max(c)
	return p


## Steht ein Teil auf dem Gelände oder auf etwas, das nicht zum Ort gehört (Hütte, Fels, Baum)?
static func _ground_parts(parts: Array, root: Node3D, space: PhysicsDirectSpaceState3D, player: Player) -> void:
	for p: Part in parts:
		var samples: Array = [Vector2(p.center.x, p.center.z)]
		for sx: float in [-0.8, 0.8]:
			for sz: float in [-0.8, 0.8]:
				samples.append(Vector2(lerpf(p.center.x, p.hi.x if sx > 0 else p.lo.x, absf(sx)), lerpf(p.center.z, p.hi.z if sz > 0 else p.lo.z, absf(sz))))
		p.gap = INF
		p.tilt_gap = -INF
		for s: Vector2 in samples:
			var g := p.lo.y - Terrain.height_at(s.x, s.y)
			p.gap = minf(p.gap, g)
			p.tilt_gap = maxf(p.tilt_gap, g)
		p.grounded = p.gap <= GROUND_TOL
		if not p.grounded:
			# fremder fester Körper direkt darunter?
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.center.x, p.lo.y + 0.06, p.center.z), Vector3(p.center.x, p.lo.y - 0.2, p.center.z), 1, [player.get_rid()])
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty() and not root.is_ancestor_of(hit["collider"] as Node):
				p.grounded = true


## Gruppen sich berührender Teile (gedrehte Kästen, Trennachsen-Test).
static func _clusters(parts: Array) -> Array:
	var n := parts.size()
	var parent: Array = range(n)
	var order: Array = range(n)
	order.sort_custom(func(a: int, b: int) -> bool: return (parts[a] as Part).lo.x < (parts[b] as Part).lo.x)
	for oi in n:
		var a: Part = parts[order[oi]]
		if a.half.length() > 60.0:
			continue
		for oj in range(oi + 1, n):
			var b: Part = parts[order[oj]]
			if b.lo.x > a.hi.x + TOUCH:
				break
			if b.half.length() > 60.0:
				continue
			if b.lo.y > a.hi.y + TOUCH or b.hi.y < a.lo.y - TOUCH or b.lo.z > a.hi.z + TOUCH or b.hi.z < a.lo.z - TOUCH:
				continue
			var ra := _find(parent, order[oi])
			var rb := _find(parent, order[oj])
			if ra == rb:
				continue
			if _obb_touch(a, b):
				parent[ra] = rb
	var groups: Dictionary = {}
	for i in n:
		var r := _find(parent, i)
		if not groups.has(r):
			groups[r] = []
		(groups[r] as Array).append(parts[i])
	return groups.values()


static func _find(parent: Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


static func _obb_touch(a: Part, b: Part) -> bool:
	var d := b.center - a.center
	var axes: Array = []
	axes.append_array(a.axes)
	axes.append_array(b.axes)
	for i in 3:
		for j in 3:
			var c: Vector3 = (a.axes[i] as Vector3).cross(b.axes[j])
			if c.length_squared() > 0.0001:
				axes.append(c.normalized())
	for ax: Vector3 in axes:
		var ra := absf((a.axes[0] as Vector3).dot(ax)) * a.half.x + absf((a.axes[1] as Vector3).dot(ax)) * a.half.y + absf((a.axes[2] as Vector3).dot(ax)) * a.half.z
		var rb := absf((b.axes[0] as Vector3).dot(ax)) * b.half.x + absf((b.axes[1] as Vector3).dot(ax)) * b.half.y + absf((b.axes[2] as Vector3).dot(ax)) * b.half.z
		if absf(d.dot(ax)) > ra + rb + TOUCH:
			return false
	return true


# --- Begehbarkeit ----------------------------------------------------------------------------------

static func _col_pos(grid: Dictionary, key: Vector2i) -> Vector3:
	var o: Vector3 = grid["origin"]
	return Vector3(o.x + key.x * STEP, 0, o.z + key.y * STEP)


static func _capsule(height: float) -> CapsuleShape3D:
	var c := CapsuleShape3D.new()
	c.radius = R_BODY
	c.height = height
	return c


static func _walk_grid(space: PhysicsDirectSpaceState3D, player: Player, mid: Vector3, radius: float, top: float) -> Dictionary:
	var grid := {"origin": Vector3(mid.x, 0, mid.z), "cols": {}, "cells": [], "blocked": []}
	var stand := _capsule(Player.STAND_HEIGHT)
	var crouch := _capsule(Player.CROUCH_HEIGHT)
	var n := int(ceil(radius / STEP))
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.exclude = [player.get_rid()]
	sq.collision_mask = 1
	sq.margin = 0.0
	for ix in range(-n, n + 1):
		for iz in range(-n, n + 1):
			if ix * ix + iz * iz > n * n:
				continue
			var x := mid.x + ix * STEP
			var z := mid.z + iz * STEP
			var y_from := maxf(top, Terrain.height_at(x, z)) + 3.0
			var y_to := Terrain.height_at(x, z) - 14.0
			var list: Array = []
			var last_y := INF
			for it in 40:   # 22.12.: 10 reichten unter Turm und Giebel nicht bis zum Boden
				var q := PhysicsRayQueryParameters3D.create(Vector3(x, y_from, z), Vector3(x, y_to, z), 1, [player.get_rid()])
				var hit: Dictionary = space.intersect_ray(q)
				if hit.is_empty():
					break
				var hy: float = hit["position"].y
				y_from = hy - 0.05
				if (hit["normal"] as Vector3).y < 0.64 or last_y - hy < 0.3:
					continue
				var cell := {"key": Vector2i(ix, iz), "pos": Vector3(x, hy, z), "y": hy, "ny": (hit["normal"] as Vector3).y, "crouch": false,
						"floor": hit["collider"], "out": [], "out_j": [], "in_j": []}
				sq.shape = stand
				sq.transform = Transform3D(Basis.IDENTITY, Vector3(x, hy + Player.STAND_HEIGHT * 0.5 + 0.07, z))
				var col: Array = space.intersect_shape(sq, 3)
				if not col.is_empty():
					sq.transform.origin.y += LIFT
					if space.intersect_shape(sq, 1).is_empty():
						col = []
				if not col.is_empty():
					sq.shape = crouch
					sq.transform = Transform3D(Basis.IDENTITY, Vector3(x, hy + Player.CROUCH_HEIGHT * 0.5 + 0.07, z))
					if space.intersect_shape(sq, 1).is_empty():
						cell["crouch"] = true
						cell["by"] = col
					else:
						(grid["blocked"] as Array).append({"pos": Vector3(x, hy, z), "by": col})
						continue
				last_y = hy
				list.append(cell)
				(grid["cells"] as Array).append(cell)
			if not list.is_empty():
				grid["cols"][Vector2i(ix, iz)] = list
	return grid


## Übergänge zwischen Nachbarstellen: out = zu Fuß, out_j = mit Sprung/Fallen, in_j = umgekehrt (für „komme ich wieder heraus“).
static func _edges(space: PhysicsDirectSpaceState3D, player: Player, grid: Dictionary) -> void:
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.exclude = [player.get_rid()]
	sq.collision_mask = 1
	var stand := _capsule(Player.STAND_HEIGHT)
	var crouch := _capsule(Player.CROUCH_HEIGHT)
	var cols: Dictionary = grid["cols"]
	for key: Vector2i in cols:
		for a: Dictionary in cols[key]:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if not cols.has(key + d):
					continue
				for b: Dictionary in cols[key + d]:
					var dy: float = float(b["y"]) - float(a["y"])
					if dy > JUMP_UP or dy < -DROP:
						continue
					var low := bool(a["crouch"]) or bool(b["crouch"])
					var h := Player.CROUCH_HEIGHT if low else Player.STAND_HEIGHT
					sq.shape = crouch if low else stand
					var from := Vector3((a["pos"] as Vector3).x, maxf(float(a["y"]), float(b["y"])) + h * 0.5 + 0.07, (a["pos"] as Vector3).z)
					sq.transform = Transform3D(Basis.IDENTITY, from)
					sq.motion = Vector3(d.x * STEP, 0, d.y * STEP)
					var res: PackedFloat32Array = space.cast_motion(sq)
					if res.size() > 0 and res[0] < 0.999:
						sq.transform.origin.y += LIFT
						res = space.cast_motion(sq)
						if res.size() > 0 and res[0] < 0.999:
							continue
					(a["out_j"] as Array).append(b)
					(b["in_j"] as Array).append(a)
					# zu Fuß: kleine Kante oder Hang (bis 50°), Ducken gilt als zu Fuß
					var slope := float(a["ny"]) < 0.985 or float(b["ny"]) < 0.985
					if dy <= LIP or (slope and dy <= STEP * 1.2):
						(a["out"] as Array).append(b)


static func _flood(seeds: Array, flag: String, edge: String, _reverse: bool) -> void:
	var queue: Array = []
	for s: Dictionary in seeds:
		if not s.get(flag, false):
			s[flag] = true
			queue.append(s)
	var i := 0
	while i < queue.size():
		var c: Dictionary = queue[i]
		i += 1
		for nb: Dictionary in c[edge]:
			if not nb.get(flag, false):
				nb[flag] = true
				queue.append(nb)


static func _kind(c: Dictionary) -> String:
	if c.get("jump", false) and not c.get("back", false):
		return "trap"
	if c.get("walk", false):
		return "walk"
	if c.get("jump", false):
		return "jump"
	return "none"


## Zusammenhängende Flächen einer Art.
static func _islands(grid: Dictionary, kind: String) -> Array:
	var out: Array = []
	var cols: Dictionary = grid["cols"]
	for c: Dictionary in grid["cells"]:
		if c.has("isl_" + kind) or _kind(c) != kind:
			continue
		var queue: Array = [c]
		c["isl_" + kind] = true
		var sum := Vector3.ZERO
		var i := 0
		while i < queue.size():
			var q: Dictionary = queue[i]
			i += 1
			sum += q["pos"]
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				for nb: Dictionary in cols.get((q["key"] as Vector2i) + d, []):
					if not nb.has("isl_" + kind) and _kind(nb) == kind and absf(float(nb["y"]) - float(q["y"])) < 0.7:
						nb["isl_" + kind] = true
						queue.append(nb)
		out.append({"n": queue.size(), "c": sum / float(queue.size()), "floor": c["floor"]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["n"]) > int(b["n"]))
	return out


# --- Benutzbares -----------------------------------------------------------------------------------

static func _target_point(it: Interactable) -> Vector3:
	for n in it.find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		if cs.shape:
			var dm := cs.shape.get_debug_mesh()
			if dm:
				return cs.global_transform * dm.get_aabb().get_center()
	return it.global_position


## "walk" | "jump" | "none" (Stelle da, aber Sicht/Griff versperrt bzw. nur von unerreichbaren Stellen) | "far"
static func _reach(space: PhysicsDirectSpaceState3D, player: Player, grid: Dictionary, it: Interactable, tp: Vector3) -> String:
	var best := "far"
	var reach := player.interact_distance
	var o: Vector3 = grid["origin"]
	var kx := int(round((tp.x - o.x) / STEP))
	var kz := int(round((tp.z - o.z) / STEP))
	var span := int(ceil(reach / STEP))
	var cols: Dictionary = grid["cols"]
	for ix in range(kx - span, kx + span + 1):
		for iz in range(kz - span, kz + span + 1):
			for c: Dictionary in cols.get(Vector2i(ix, iz), []):
				for eye_h: float in ([0.85] if bool(c["crouch"]) else [1.6, 0.85]):
					var eye: Vector3 = (c["pos"] as Vector3) + Vector3(0, eye_h, 0)
					if eye.distance_to(tp) > reach - 0.1:
						continue
					var q := PhysicsRayQueryParameters3D.create(eye, eye + (tp - eye).normalized() * reach, 0xFFFFFFFF, [player.get_rid()])
					q.collide_with_areas = true
					var hit: Dictionary = space.intersect_ray(q)
					if hit.is_empty():
						continue
					var col := hit["collider"] as Node
					if col != it and not it.is_ancestor_of(col):
						continue
					if c.get("walk", false):
						return "walk"
					if c.get("jump", false):
						best = "jump"
					elif best == "far":
						best = "none"
	return best


# --- Durchlässiges und Unsichtbares ------------------------------------------------------------------

static func _inside_meshes(parts: Array, cells: Array) -> Array:
	# Teile in ein grobes Raster legen
	var hash: Dictionary = {}
	for p: Part in parts:
		if p.body or maxf(p.half.x, maxf(p.half.y, p.half.z)) < 0.18 or p.half.length() > 30.0:
			continue
		for gx in range(int(floor(p.lo.x / 2.0)), int(floor(p.hi.x / 2.0)) + 1):
			for gz in range(int(floor(p.lo.z / 2.0)), int(floor(p.hi.z / 2.0)) + 1):
				var k := Vector2i(gx, gz)
				if not hash.has(k):
					hash[k] = []
				(hash[k] as Array).append(p)
	var tri: Dictionary = {}
	var found: Dictionary = {}
	for c: Dictionary in cells:
		if not c.get("jump", false):
			continue
		var base: Vector3 = c["pos"]
		for h: float in ([0.5] if bool(c["crouch"]) else [0.5, 1.2]):
			var pt := base + Vector3(0, h, 0)
			for p: Part in hash.get(Vector2i(int(floor(pt.x / 2.0)), int(floor(pt.z / 2.0))), []):
				if pt.x < p.lo.x or pt.x > p.hi.x or pt.y < p.lo.y or pt.y > p.hi.y or pt.z < p.lo.z or pt.z > p.hi.z:
					continue
				var mi := p.node as MeshInstance3D
				if not tri.has(mi.mesh):
					tri[mi.mesh] = mi.mesh.generate_triangle_mesh()
				var tm: TriangleMesh = tri[mi.mesh]
				if tm == null:
					continue
				var inv := mi.global_transform.affine_inverse()
				var lp: Vector3 = inv * pt
				var enclosed := true
				for dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
					if tm.intersect_ray(lp, dir).is_empty():
						enclosed = false
						break
				if enclosed:
					if not found.has(p):
						found[p] = [p, 0, pt]
					found[p][1] = int(found[p][1]) + 1
	var out: Array = found.values()
	out.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
	return out


static func _ghost_blocks(parts: Array, grid: Dictionary, root: Node3D) -> Array:
	var meshes: Array = []
	for p: Part in parts:
		if not p.body:
			meshes.append(p)
	var found: Dictionary = {}
	for b: Dictionary in grid["blocked"]:
		var pos: Vector3 = b["pos"]
		var lo := pos + Vector3(-R_BODY - 0.3, 0.0, -R_BODY - 0.3)
		var hi := pos + Vector3(R_BODY + 0.3, Player.STAND_HEIGHT, R_BODY + 0.3)
		for hit: Dictionary in b["by"]:
			var col := hit["collider"] as Node
			if col == null or not root.is_ancestor_of(col):
				continue
			var near := false
			for p: Part in meshes:
				if p.lo.x <= hi.x and p.hi.x >= lo.x and p.lo.y <= hi.y and p.hi.y >= lo.y and p.lo.z <= hi.z and p.hi.z >= lo.z:
					near = true
					break
			if not near:
				var key := String(root.get_path_to(col))
				if not found.has(key):
					found[key] = [key, 0, pos]
				found[key][1] = int(found[key][1]) + 1
	var out: Array = found.values()
	out.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) > int(b[1]))
	return out


# --- Ausgabe ---------------------------------------------------------------------------------------

static func _dim(p: Part) -> String:
	return "[%.2f×%.2f×%.2f]" % [p.half.x * 2.0, p.half.y * 2.0, p.half.z * 2.0]


static func _s(v: Vector3) -> String:
	return "(%.1f | %.1f | %.1f)" % [v.x, v.y, v.z]


static func _draw(grid: Dictionary, marks: Array, mid: Vector3, radius: float, file: String) -> void:
	var n := int(ceil(radius / STEP))
	var px := 4
	var size := (2 * n + 1) * px
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	img.fill(Color(0.07, 0.07, 0.08))
	var colors := {"walk": Color(0.25, 0.62, 0.3), "jump": Color(0.9, 0.8, 0.2), "none": Color(0.85, 0.2, 0.2), "trap": Color(0.7, 0.3, 0.9)}
	# oberste Ebene gewinnt (Draufsicht)
	for key: Vector2i in grid["cols"]:
		var top: Dictionary = (grid["cols"][key] as Array)[0]
		var col: Color = colors[_kind(top)]
		if (grid["cols"][key] as Array).size() > 1:
			col = col.lightened(0.25)
		img.fill_rect(Rect2i((key.x + n) * px, (key.y + n) * px, px, px), col)
	for b: Dictionary in grid["blocked"]:
		var p: Vector3 = b["pos"]
		var kx := int(round((p.x - mid.x) / STEP)) + n
		var kz := int(round((p.z - mid.z) / STEP)) + n
		if img.get_pixel(clampi(kx * px, 0, size - 1), clampi(kz * px, 0, size - 1)).r < 0.1:
			img.fill_rect(Rect2i(kx * px, kz * px, px, px), Color(0.22, 0.22, 0.25))
	for m: Array in marks:
		var p: Vector3 = m[1]
		var cx := int(round((p.x - mid.x) / STEP) + n) * px
		var cz := int(round((p.z - mid.z) / STEP) + n) * px
		var col := Color.WHITE
		match String(m[0]):
			"nouse": col = Color(1, 0.1, 0.5)
			"float": col = Color(0.3, 0.6, 1.0)
		for k in range(-5, 6):
			for t in range(-1, 2):
				if String(m[0]) == "use":
					if absi(k) <= 2:
						_px(img, cx + k, cz + t * 2, col)
				else:
					_px(img, cx + k, cz + k + t, col)
					_px(img, cx + k, cz - k + t, col)
	# Norden oben: kleiner Strich oben in der Mitte
	img.fill_rect(Rect2i(size / 2 - 1, 0, 3, 12), Color.WHITE)
	img.save_png(file)


static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)
