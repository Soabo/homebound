class_name StoryRun
extends Node
## Durchspiel-Roboter für die Geschichte (Christian 18.12.2026): geht die Spur von Anfang bis Ende an den ECHTEN
## Dingen der Welt entlang – Zettel lesen, Funde aufheben, Schalter/Aktionen auslösen, bauen, forschen – und probiert
## am Schluss alle sieben Enden aus. Er läuft nicht, er versetzt sich (ob man hinkommt, prüft der Orts-Prüfer).
##
## Aufruf:  godot --headless --path . -- --night-test=story [--wild] [--story-out=/tmp/story_run.txt]
##   --wild = vorher „kreuz und quer“: versucht am ersten Tag ohne Vorarbeit ALLES anzufassen, was eine Spur abschließt
##            (zeigt, was sich vorziehen lässt und was gesperrt ist), danach muss die Geschichte trotzdem zu Ende gehen.
## Ergebnis: Bericht (Weg je Spur, Auffälligkeiten) + Rückgabewert = Zahl der harten Fehler.

static var instance: StoryRun
## true = nur als Werkzeug benutzen (Rückfall-Prüfungen), der Lauf startet dann nicht von selbst
static var manual: bool = false

const HOME := Vector3(-2.0, 0.6, 1.0)
const FAR_FROM_TARGET := 130.0     ## weiter weg vom genannten Ziel = Auffälligkeit

var wild: bool = false
var out_path: String = "/tmp/story_run.txt"
var lines: PackedStringArray = []
var errors: PackedStringArray = []       ## harte Fehler (Geschichte geht nicht weiter, Ende fehlt)
var findings: PackedStringArray = []     ## Auffälligkeiten (geht, aber seltsam)
var _no_prereq: bool = false             ## wild: nichts vorbereiten, nur anfassen
var _why: String = ""                    ## warum der letzte Versuch scheiterte
var _how: String = ""                    ## wie die letzte Bedingung erfüllt wurde
var _last_pos: Vector3 = Vector3.INF     ## wo die letzte Bedingung erfüllt wurde
var _busy_steps: Array = []
var _part1_done: bool = false

# Verzeichnis der Welt
var _notes: Dictionary = {}      ## note_id -> [ResearchNote]
var _pickups: Dictionary = {}    ## item -> [ItemPickup]
var _inspect_flag: Dictionary = {}   ## done_flag -> [PlaceInspect]
var _inspect_give: Dictionary = {}   ## item -> [PlaceInspect]
var _blueprints: Dictionary = {} ## bp_id -> [Blueprint]
var _resources: Dictionary = {}  ## item -> [ResourceNode | ScrapSpot]
var _special: Dictionary = {}    ## Klassenname -> Node
var _pylons: Array = []


static func start(tree: SceneTree) -> void:
	if instance != null:
		return
	instance = StoryRun.new()
	instance.name = "StoryRun"
	instance.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(instance)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--wild":
			wild = true
		elif arg.begins_with("--story-out="):
			out_path = arg.get_slice("=", 1)
	if not manual:
		_run.call_deferred()


# --- Hilfen -------------------------------------------------------------------

func _scene() -> Node:
	return get_tree().current_scene


func _player() -> Player:
	return get_tree().get_first_node_in_group("player") as Player


func _frames(n: int = 3) -> void:
	for i in n:
		await get_tree().physics_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _log(text: String) -> void:
	lines.append(text)
	print("STORY ", text)


func _error(text: String) -> void:
	errors.append(text)
	_log("  FEHLER: " + text)


func _finding(text: String) -> void:
	if not findings.has(text):
		findings.append(text)
		_log("  AUFFÄLLIG: " + text)


## Der Roboter soll nicht verhungern oder erschlagen werden – darum geht es hier nicht.
func _safe() -> void:
	var p := _player()
	if p:
		p.health = 100.0
	Survival.hunger = 90.0
	Survival.thirst = 90.0
	Survival.warmth = 95.0
	for g: String in ["creature", "mauler", "seeker", "changeling", "schellenbalg"]:
		for n in get_tree().get_nodes_in_group(g):
			if is_instance_valid(n) and not n.is_queued_for_deletion():
				n.queue_free()


func _teleport(pos: Vector3, load_radius: float = 50.0) -> void:
	var p := _player()
	if p == null:
		return
	var terrain := _scene().get_node_or_null("Terrain") as Terrain
	if terrain and load_radius > 0.0 and pos.y > -10.0:
		terrain.load_around(pos, load_radius)
	p.global_position = pos
	p.velocity = Vector3.ZERO
	await _frames(3)
	_safe()


func _goto(n: Node3D) -> void:
	_last_pos = n.global_position
	await _teleport(n.global_position + Vector3(0.6, 0.4, 0.6))


func _close_ui() -> void:
	var menu := _scene().get_node_or_null("ResearchMenu") as ResearchMenu
	if menu and menu.is_open():
		menu.close()
	for d in _dialogs():
		d.call("_pick", "")


func _dialogs() -> Array:
	var out: Array = []
	for root: Node in [get_tree().root, _scene()]:
		for c in root.get_children():
			if c is ChoiceDialog and not c.is_queued_for_deletion():
				out.append(c)
	return out


## „Ort (x | z)“ für den Bericht
func _where(pos: Vector3) -> String:
	if pos == Vector3.INF:
		return "?"
	if RootChamber.is_inside(pos):
		return "Kammer unter dem Brunnen"
	var best := ""
	var best_d := 1e9
	for id: String in WorldMap.places():
		var pp := WorldMap.place_pos(id)
		var d := Vector2(pos.x, pos.z).distance_to(pp)
		if d < best_d:
			best_d = d
			best = id
	if Vector2(pos.x, pos.z).length() < 26.0 and best_d > 12.0:
		return "Hütte/Grundstück (%.0f | %.0f)" % [pos.x, pos.z]
	var nm := String(WorldMap.places().get(best, {}).get("name", best))
	if best_d > 90.0:
		return "im Wald, %.0f m von %s (%.0f | %.0f)" % [best_d, nm, pos.x, pos.z]
	return "%s (%.0f | %.0f)" % [nm, pos.x, pos.z]


func _item_name(id: String) -> String:
	return Inventory.display_name(id)


# --- Verzeichnis der Welt ------------------------------------------------------

func _index() -> void:
	_notes.clear(); _pickups.clear(); _inspect_flag.clear(); _inspect_give.clear()
	_blueprints.clear(); _resources.clear(); _special.clear(); _pylons.clear(); _ladders.clear()
	var stack: Array = [_scene()]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is ResearchNote:
			_push(_notes, (n as ResearchNote).note_id, n)
		elif n is ItemPickup:
			_push(_pickups, (n as ItemPickup).item_id, n)
		elif n is PlaceInspect:
			var pi := n as PlaceInspect
			if pi.done_flag != "":
				_push(_inspect_flag, pi.done_flag, n)
			for it: String in pi.gives:
				_push(_inspect_give, it, n)
		elif n is Blueprint:
			_push(_blueprints, (n as Blueprint).bp_id, n)
		elif n is ResourceNode:
			_push(_resources, (n as ResourceNode).item_id, n)
		elif n is ScrapSpot:
			var kind := String((n as ScrapSpot).kind)
			_push(_resources, String(Supplies.config.scrap_kinds.get(kind, {}).get("item", "scrap")), n)
		elif n is StructurePylon:
			_pylons.append(n)
		elif n is TowerLadder or n is AtticHatch or n is CellarHatch:
			_ladders.append(n)
		elif n is MovingBox:
			_special["MovingBox"] = n
		elif n is XmasTrunk:
			_special["XmasTrunk"] = n
		elif n is W17Slot:
			_special["W17Slot"] = n
		elif n is WellShaft:
			_special["WellShaft"] = n
		elif n is EscapeTruck:
			_special["EscapeTruck"] = n
		elif n is OrganismNode and not _special.has("OrganismNode"):
			_special["OrganismNode"] = n
		elif n.name == "NodeSocket":
			_special["NodeSocket"] = n
		elif n.name == "RopeUp":
			_special["RopeUp"] = n


func _push(d: Dictionary, key: String, n: Node) -> void:
	if key == "":
		return
	if not d.has(key):
		d[key] = []
	(d[key] as Array).append(n)


func _alive(list: Variant) -> Array:
	var out: Array = []
	if list is Array:
		for n: Variant in list:
			if is_instance_valid(n) and not (n as Node).is_queued_for_deletion() and (n as Node).is_inside_tree():
				out.append(n)
	out.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.length_squared() < b.global_position.length_squared())
	return out


# --- Kommt man dort überhaupt hin? ----------------------------------------------------------

const CELL := 0.25
const REACH := 2.4          ## so weit reicht der Arm (Player.interact_distance)
const FLOOD_R := 9.0

var _ladders: Array = []    ## Leitern, Luken, Seil – wer daneben steht, kommt weiter


func _floor_at(space: PhysicsDirectSpaceState3D, x: float, z: float, y_ref: float, mask: int, skip: Array) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, y_ref + 0.9, z), Vector3(x, y_ref - 2.2, z), mask, skip)
	var hit := space.intersect_ray(q)
	return float(hit["position"].y) if not hit.is_empty() else NAN


func _fits(space: PhysicsDirectSpaceState3D, pos: Vector3, mask: int, skip: Array) -> bool:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.26
	shape.height = 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(Basis.IDENTITY, pos + Vector3(0, 0.62, 0))
	q.collision_mask = mask
	q.exclude = skip
	return space.intersect_shape(q, 1).is_empty()


## "" = man kann davor stehen und von dort ins Freie gehen (also auch hinein). Sonst der Grund.
## Prüft mit dem geduckten Spielerkörper auf einem 0,5-m-Raster; Leitern, Luken und das Seil zählen als Ausweg.
func _enclosed(n: Node3D) -> String:
	var p := _player()
	var space := p.get_world_3d().direct_space_state
	var mask := p.collision_mask
	var skip: Array = [p.get_rid()]
	var at := n.global_position
	if n is Interactable:
		at = PlaceAudit._target_point(n as Interactable)
	if RootChamber.is_inside(at):
		return ""
	# Stehplätze in Armlänge, von denen der Blick-Strahl des Spielers zuerst dieses Ding trifft
	var seeds: Array = []
	var blocker := ""
	for ix in range(-10, 11, 2):
		for iz in range(-10, 11, 2):
			var x := at.x + ix * CELL
			var z := at.z + iz * CELL
			for y_ref: float in [at.y, at.y - 1.2]:
				var fy := _floor_at(space, x, z, y_ref, mask, skip)
				if is_nan(fy) or fy > at.y + 0.7 or fy < at.y - 2.0:
					continue
				var foot := Vector3(x, fy, z)
				if not _fits(space, foot, mask, skip):
					continue
				var ok := false
				for eye_h: float in [1.6, 0.9]:
					var eye := foot + Vector3(0, eye_h, 0)
					if eye.distance_to(at) > REACH - 0.1:
						continue
					var q := PhysicsRayQueryParameters3D.create(eye, eye + (at - eye).normalized() * REACH, 0xFFFFFFFF, skip)
					q.collide_with_areas = true
					var hit := space.intersect_ray(q)
					if hit.is_empty():
						continue
					var col := hit["collider"] as Node
					if col == n or n.is_ancestor_of(col):
						ok = true
						break
					blocker = str(col.get_path()).trim_prefix("/root/Main/")
				if ok:
					seeds.append(foot)
					break
	if seeds.is_empty():
		return "von keinem Stehplatz aus trifft der Blick das Ding" + (" – davor liegt: " + blocker if blocker != "" else " (keine Stelle zum Stehen in Armlänge)")
	# Von dort ausbreiten: kommt man ins Freie?
	var seen := {}
	var queue: Array = []
	for f: Vector3 in seeds:
		var key := Vector2i(roundi((f.x - at.x) / CELL), roundi((f.z - at.z) / CELL))
		if not seen.has(key):
			seen[key] = f.y
			queue.append(key)
	var head := 0
	while head < queue.size():
		var k: Vector2i = queue[head]
		head += 1
		var fy := float(seen[k])
		var pos := Vector3(at.x + k.x * CELL, fy, at.z + k.y * CELL)
		var flat := Vector2(k.x, k.y).length() * CELL
		if flat >= FLOOD_R - CELL:
			return ""
		if flat >= 2.5:
			var up := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 1.2, 0), pos + Vector3(0, 40.0, 0), mask, skip)
			if space.intersect_ray(up).is_empty():
				return ""
		for l: Node3D in _ladders:
			if is_instance_valid(l) and Vector2(l.global_position.x - pos.x, l.global_position.z - pos.z).length() < 2.6:
				return ""
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nk := k + d
			if seen.has(nk):
				continue
			var nx := at.x + nk.x * CELL
			var nz := at.z + nk.y * CELL
			var ny := _floor_at(space, nx, nz, fy, mask, skip)
			if is_nan(ny) or absf(ny - fy) > 0.6:
				continue
			if not _fits(space, Vector3(nx, ny, nz), mask, skip):
				continue
			seen[nk] = ny
			queue.append(nk)
	return "ringsum zu (%.1f m² Stehfläche, kein Weg ins Freie – Tür/Wand/Durchgang?)" % (seen.size() * CELL * CELL)


## Vor dem Anfassen: hinstellen und prüfen. Liefert false, wenn man nicht hinkommt (kreuz und quer: gesperrt;
## im geordneten Lauf: Auffälligkeit, es geht trotzdem weiter).
func _approach(n: Node3D, what: String) -> bool:
	await _goto(n)
	await _frames(2)
	var why := _enclosed(n)
	if why == "":
		return true
	if _no_prereq:
		_why = "nicht zugänglich: %s – %s" % [why, _where(n.global_position)]
		return false
	_finding("%s bei %s: %s [%s]" % [what, _where(n.global_position), why, str(n.get_path()).trim_prefix("/root/Main/")])
	return true


# --- Dinge beschaffen ----------------------------------------------------------

## Besorgt n Stück – aus der Welt (Funde, Aktionen), über die Werkbank oder von einer Abbaustelle.
func _obtain(item: String, n: int, depth: int = 0) -> bool:
	if Inventory.count(item) >= n:
		return true
	if item == "w17":
		return await _take_w17()
	var p := _player()
	var locked := ""
	for ip: ItemPickup in _alive(_pickups.get(item, [])):
		if ip.amount <= 0:
			continue
		if ip.is_locked():
			locked = "%s ist gesperrt bis „%s“ (%s)" % [_item_name(item), ip.locked_until, _where(ip.global_position)]
			continue
		if not await _approach(ip, "Fund „%s“" % _item_name(item)):
			locked = _why
			continue
		var guard := 0
		while Inventory.count(item) < n and ip.amount > 0 and guard < 60:
			guard += 1
			var before := ip.amount
			ip.interact(p)
			if ip.amount == before:
				break
		_how = "%s aufgehoben: %s" % [_item_name(item), _where(_last_pos)]
		if Inventory.count(item) >= n:
			return true
	if not _no_prereq:
		for pi: PlaceInspect in _alive(_inspect_give.get(item, [])):
			if pi.done:
				continue
			if await _use_inspect(pi, depth):
				_how = "%s bekommen an: %s" % [_item_name(item), _where(_last_pos)]
				if Inventory.count(item) >= n:
					return true
		if depth < 4:
			for r: Dictionary in DataDB.recipes():
				if not (r.get("gives", {}) as Dictionary).has(item):
					continue
				if not await _unlock_recipe(r):
					continue
				var tries := 0
				var ok := true
				while Inventory.count(item) < n and ok and tries < 8:
					tries += 1
					for need: String in r.get("needs", {}):
						if not await _obtain(need, int(r["needs"][need]), depth + 1):
							ok = false
					if ok:
						var msg := Workbench.craft(r, get_tree())
						if msg != "":
							_why = "Werkbank sagt bei „%s“: %s" % [r.get("name", r["id"]), msg]
							ok = false
				if Inventory.count(item) >= n:
					_how = "%s gebaut (%s)" % [_item_name(item), r.get("name", r["id"])]
					return true
		var res := _alive(_resources.get(item, []))
		if not res.is_empty():
			# Abbauen dauert (Hiebe, Werkzeug in der Hand) – hier abgekürzt, die Stelle gibt es aber
			var node := res[0] as Node3D
			var tool := String(node.get("tool")) if node is ResourceNode else "tin_snips"
			Inventory.add(item, n - Inventory.count(item))
			_how = "%s abgebaut (abgekürzt%s): %s" % [_item_name(item), ", Werkzeug: " + _item_name(tool) if tool != "" else "", _where(node.global_position)]
			return Inventory.count(item) >= n
	if locked != "":
		_why = locked
	elif _why == "":
		_why = "für „%s“ gibt es keine Quelle in der Welt (kein Fund, kein Rezept, keine Abbaustelle)" % _item_name(item)
	if _no_prereq:
		return false
	# Damit der Lauf weitergeht, bekommt der Roboter es geschenkt – das ist aber ein Befund
	_finding("%s (×%d) musste ich mir schenken: %s" % [_item_name(item), n, _why])
	Inventory.add(item, n - Inventory.count(item))
	return Inventory.count(item) >= n


func _unlock_recipe(r: Dictionary) -> bool:
	if Research.recipe_unlocked(r):
		return true
	var bp := String(r.get("blueprint", ""))
	if bp != "" and not Research.blueprints.has(bp):
		var list := _alive(_blueprints.get(bp, []))
		if list.is_empty():
			Research.check_unlocks()
			if not Research.blueprints.has(bp):
				_why = "Bauplan „%s“ liegt nirgends und ist nicht freigeschaltet" % bp
				return false
		else:
			if not await _approach(list[0], "Bauplan %s" % bp):
				return false
			(list[0] as Blueprint).interact(_player())
			_log("      Bauplan %s geholt: %s" % [bp, _where(_last_pos)])
	var req := String(r.get("requires", ""))
	if req != "" and not Research.links_done.has(req):
		if not await _solve("link:" + req, 1):
			return false
	return Research.recipe_unlocked(r)


func _take_w17() -> bool:
	var p := _player()
	if Research.w17_in_device:
		_why = "W-17 steckt im Analysegerät"
		return false
	var box := _special.get("MovingBox") as MovingBox
	if box == null:
		_why = "Umzugskarton fehlt"
		return false
	await _goto(box)
	if not box.opened and not box.can_open():
		_why = "Umzugskarton lässt sich noch nicht öffnen („%s“)" % box.get_prompt(p)
		return false
	box.interact(p)
	box.interact(p)
	_close_ui()
	_how = "W-17 aus dem Umzugskarton: %s" % _where(_last_pos)
	return Inventory.count("w17") > 0


func _use_inspect(pi: PlaceInspect, depth: int = 0) -> bool:
	var p := _player()
	for need: String in pi.needs:
		if _no_prereq:
			if Inventory.count(need) < int(pi.needs[need]):
				_why = "braucht %s ×%d" % [_item_name(need), int(pi.needs[need])]
				return false
		elif not await _obtain(need, int(pi.needs[need]), depth + 1):
			return false
	if not await _approach(pi, "Aktion „%s“" % pi.prompt):
		return false
	var was := pi.done
	pi.interact(p)
	_close_ui()
	if not pi.needs.is_empty() and not pi.done and not was:
		_why = "Aktion „%s“ ging nicht" % pi.get_prompt(p)
		return false
	return true


# --- Forschung -------------------------------------------------------------------

func _analyse(id: String) -> bool:
	if Research.sent.has(id):
		return true
	var a: Dictionary = Research.analysis(id)
	if a.is_empty():
		_why = "Analyse %s gibt es nicht" % id
		return false
	var st := String(a.get("station", "device"))
	if Research.tier < 1:
		var rec := {}
		for r: Dictionary in DataDB.recipes():
			if r["id"] == "analyzer_improvised":
				rec = r
		for need: String in rec.get("needs", {}):
			if not await _obtain(need, int(rec["needs"][need]), 1):
				return false
			_log("      fürs Analysegerät: " + _how)
		var msg := Workbench.craft(rec, get_tree())
		if msg != "" or Research.tier < 1:
			_why = "Analysegerät ließ sich nicht bauen: " + msg
			return false
		_log("      Analysegerät gebaut (W-17 steckt jetzt im Funkgerät)")
	if not Research.station_built(st):
		_why = "Platz „%s“ ist noch nicht gebaut" % Research.station_name(st)
		return false
	if not PowerManager.has_power():
		if not PowerManager.start_generator():
			PowerManager.add_fuel(30.0)
			_finding("Für die Forschung war kein Benzin mehr im Generator – nachgefüllt (geschenkt)")
			PowerManager.start_generator()
		_log("      Generator gestartet")
	if not Research.done.has(id):
		if String(Research.stations.get(st, "")) != id:
			if not await _obtain(String(a.get("find", "")), 1, 1):
				return false
			_log("      Fund: " + _how)
			if not Research.available_projects(st).has(id):
				_why = "„%s“ wird am Platz %s nicht angeboten (Voraussetzung fehlt: %s)" % [a.get("name", id), st, str(a.get("requires", "–"))]
				return false
			if not Research.insert_project(st, id):
				_why = "„%s“ ließ sich nicht einlegen (%s)" % [a.get("name", id), Research.station_blocker(st)]
				return false
		if TimeManager.hour > 10.0 or TimeManager.hour < 8.0:
			TimeManager.hour = 8.5
			await _frames(2)
		var guard := 0
		while Research.progress_of(id) < 1.0 and guard < 300:
			guard += 1
			TimeManager.advance_hours(0.25)
			await get_tree().process_frame
			if Research.station_blocker(st) != "":
				_why = "Analyse steht: " + Research.station_blocker(st)
				return false
		for e: Dictionary in a.get("experiments", []):
			var eid := String(e.get("id", ""))
			if Research.experiment_done(id, eid):
				continue
			var need := String(e.get("needs", ""))
			if need.begins_with("item:"):
				await _obtain(need.substr(5), 1, 2)
			var block := Research.experiment_blocker(e, st)
			if block != "":
				_why = "Experiment „%s“ geht nicht: %s" % [e.get("name", eid), block]
				return false
			Research.run_experiment(eid, st)
		await _frames(2)
		if not Research.done.has(id):
			_why = "Analyse „%s“ wird nicht fertig" % a.get("name", id)
			return false
		_log("      Analyse fertig: %s (%.1f Std.)" % [a.get("name", id), Research.hours_needed(id)])
	Research.send_results()
	_safe()
	return Research.sent.has(id)


func _carry_w17() -> bool:
	var slot := _special.get("W17Slot") as W17Slot
	if Inventory.count("w17") > 0 and Research.links_done.has("link_w17"):
		# getragen setzt das Suchgerät den Merker selbst
		await _frames(30)
		if Tasks.flags.has("w17_carried"):
			_how = "W-17 getragen"
			return true
	if _no_prereq and not Research.links_done.has("link_w17"):
		_why = "W-17 ist noch nicht verstanden (Verknüpfung „Dieselbe Handschrift“ fehlt)"
		return false
	if not await _solve("link:link_w17", 1):
		return false
	if slot == null:
		_why = "Fassung für W-17 fehlt"
		return false
	await _goto(slot)
	slot.interact(_player())
	_how = "W-17 aus der Fassung am Analysegerät ausgebaut"
	return Tasks.flags.has("w17_carried")


# --- Bedingungen erfüllen ----------------------------------------------------------

## Versucht, eine Bedingung (wie in tasks.json/story.json) mit den Dingen der Welt zu erfüllen.
func _solve(c: String, depth: int = 0) -> bool:
	_how = ""
	_why = ""
	if Tasks.check(c):
		_how = "schon erfüllt"
		_last_pos = Vector3.INF
		return true
	var p := _player()
	if c.begins_with("flag:visit_"):
		var key := c.substr(5)
		var pos := Vector3.ZERO
		if Tasks.PLACES.has(key):
			pos = Tasks.PLACES[key][0]
			pos.y = Terrain.height_at(pos.x, pos.z)
		elif WorldMap.places().has(key.substr(6)):
			pos = WorldMap.place_point(key.substr(6))
		else:
			_why = "Besuchs-Merker %s gehört zu keinem Ort" % key
			return false
		_last_pos = pos
		await _teleport(pos + Vector3(1.5, 1.0, 1.5), 70.0)
		var t0 := Time.get_ticks_msec()
		while not Tasks.check(c) and Time.get_ticks_msec() - t0 < 5000:
			await get_tree().process_frame
		_how = "hingegangen: %s" % _where(pos)
		if not Tasks.check(c):
			_why = "Besuch wird nicht gezählt"
		return Tasks.check(c)
	if c == "flag:vigil_done":   # Drei Kerzen im Stubenfenster (29.12.)
		var vig := get_tree().current_scene.get_node("Cabin/CandleVigil") as CandleVigil
		var kh := TimeManager.hour
		await _goto(vig)
		TimeManager.hour = 20.0
		for i in 3:
			vig.interact(p)
		TimeManager.hour = kh
		_how = "Kerzen angezündet"
		return Tasks.check(c)
	if c == "flag:w17_carried":
		return await _carry_w17()
	if c == "flag:truck_repaired":
		var truck := _special.get("EscapeTruck") as EscapeTruck
		if truck == null:
			_why = "Auto fehlt"
			return false
		for need: String in truck.needs():
			if _no_prereq:
				if Inventory.count(need) < int(truck.needs()[need]):
					_why = "braucht " + truck.get_prompt(p)
					return false
			elif not await _obtain(need, int(truck.needs()[need]), 1):
				return false
			else:
				_log("      fürs Auto: " + _how)
		await _goto(truck)
		truck.interact(p)
		_how = "Auto repariert"
		return Tasks.check(c)
	if c == "flag:well_descended":
		return await _descend()
	if c.begins_with("flag:"):
		var list := _alive(_inspect_flag.get(c.substr(5), []))
		if list.is_empty():
			_why = "für den Merker „%s“ finde ich nichts zum Auslösen" % c.substr(5)
			return false
		var pi := list[0] as PlaceInspect
		var needs_text := ""
		for need: String in pi.needs:
			needs_text += " %s×%d" % [_item_name(need), int(pi.needs[need])]
		if not await _use_inspect(pi, depth):
			if _why == "":
				_why = "Aktion ging nicht"
			_why += " – „%s“ bei %s" % [pi.get_prompt(p), _where(pi.global_position)]
			return false
		_how = "ausgelöst: „%s“%s – %s" % [pi.prompt, " (verbraucht:" + needs_text + ")" if needs_text != "" else "", _where(_last_pos)]
		return Tasks.check(c)
	if c.begins_with("note:"):
		var id := c.substr(5)
		if id == "stef_mappe":
			var trunk := _special.get("XmasTrunk") as XmasTrunk
			if trunk == null:
				_why = "Weihnachtstruhe fehlt"
				return false
			await _goto(trunk)
			trunk.interact(p)
			_how = "Truhe auf dem Dachboden geöffnet"
			if not Tasks.check(c):
				_why = "die Truhe gibt die Mappe erst ab Story-Phase 4 her (jetzt Phase %d)" % Story.phase
			return Tasks.check(c)
		if id in ["karton_ausweis", "karton_mappe", "w17_info"]:
			return await _take_w17() and Tasks.check(c)
		var list := _alive(_notes.get(id, []))
		if list.is_empty():
			if not (Research.data().get("notes", {}) as Dictionary).has(id):
				_why = "Notiz „%s“ gibt es gar nicht (research.json)" % id
			else:
				_why = "Notiz „%s“ liegt nirgends in der Welt" % id
			return false
		if not await _approach(list[0], "Zettel „%s“" % Research.data().get("notes", {}).get(id, {}).get("name", id)):
			return false
		(list[0] as ResearchNote).interact(p)
		await _frames(2)
		_close_ui()
		_how = "gelesen: „%s“ – %s" % [Research.data().get("notes", {}).get(id, {}).get("name", id), _where(_last_pos)]
		return Tasks.check(c)
	if c.begins_with("got:"):
		var ok := await _obtain(c.substr(4), 1, depth)
		await _frames(2)
		return ok and Tasks.check(c)
	if c == "ws:structure_off":
		if _pylons.size() < 3:
			_why = "Säulen fehlen"
			return false
		if not Story.shutdown_allowed():
			(_pylons[0] as StructurePylon).interact(p)
			_why = "die Säulen wehren sich, solange die Abschaltfolge nicht bekannt ist"
			return Tasks.check(c)
		for k: int in AlienStructure.ORDER:
			for py: StructurePylon in _pylons:
				if py.index == k:
					await _goto(py)
					py.interact(p)
					await _frames(4)
		_how = "Säulen in der Reihenfolge %s berührt" % str(AlienStructure.ORDER.map(func(i: int) -> int: return i + 1))
		return Tasks.check(c)
	if c == "ws:source_dead":
		var src := _special.get("OrganismNode") as OrganismNode
		if src == null:
			_why = "Knoten in der Höhle fehlt"
			return false
		if not await _obtain("axe", 1, 1):
			return false
		var axe_how := _how
		var slot := Inventory.slot_of("axe")
		if slot >= 0:
			Inventory.select(slot)
		await _goto(src)
		if Inventory.equipped() != "axe":
			_why = "Axt lässt sich nicht in die Hand nehmen"
			return false
		for i in OrganismNode.MAX_HP + 2:
			src.axe_hit(p)
		await _frames(4)
		if not Tasks.check(c) and not Story.shutdown_allowed():
			_why = "der Knoten wächst sofort nach, solange die Abschaltfolge nicht bekannt ist"
		_how = "Knoten mit der Axt zerschlagen (%s) – %s" % [axe_how, _where(_last_pos)]
		return Tasks.check(c)
	if c.begins_with("link:"):
		var id := c.substr(5)
		if _no_prereq:
			_why = "Verknüpfung fehlt"
			return false
		for a: String in Research.link_def(id).get("needs", []):
			if not await _analyse(a):
				return false
		if not Research.can_link(id) or not Research.link(id):
			_why = "Verknüpfung „%s“ geht nicht" % Research.link_def(id).get("name", id)
			return false
		_log("      Verknüpft: „%s“" % Research.link_def(id).get("name", id))
		_how = "erforscht und verknüpft"
		return true
	if _no_prereq:
		_why = "hängt an der Reihenfolge (%s)" % c
		return false
	if c.begins_with("step:"):
		var ok := await _do_step(c.substr(5))
		_how = "Spur %s erledigt" % c.substr(5)
		return ok
	if c.begins_with("phase>="):
		var want := int(c.substr(7))
		while Story.phase < want:
			var next: Dictionary = Story.phase_def(Story.phase + 1)
			for cc: String in next.get("begins_all", []):
				if not await _solve(cc, depth + 1):
					_why = "Phase %d beginnt nicht: %s (%s)" % [Story.phase + 1, cc, _why]
					return false
			var before := Story.phase
			Story.update(false)
			if Story.phase == before:
				_why = "Phase %d beginnt nicht, obwohl alles erfüllt ist" % (before + 1)
				return false
			_log("  ── Phase %d beginnt: %s" % [Story.phase, Story.phase_def(Story.phase).get("name", "")])
		_how = "Phase %d erreicht" % want
		return true
	_why = "mit dieser Bedingung kann ich nichts anfangen: " + c
	return false


func _descend() -> bool:
	var shaft := _special.get("WellShaft") as WellShaft
	var p := _player()
	if shaft == null:
		_why = "Brunnen fehlt"
		return false
	await _goto(shaft)
	if not shaft.is_open():
		if Story.phase < 5:
			_why = "der Brunnen ist bis Phase 5 nur zum Ansehen („%s“)" % shaft.get_prompt(p)
			return false
		if _no_prereq and Inventory.count("shaft_winch") <= 0:
			_why = "braucht die Schachtwinde"
			return false
		if not await _obtain("shaft_winch", 1, 1):
			return false
		_log("      Schachtwinde: " + _how)
		await _goto(shaft)
		shaft.interact(p)
		var d := _dialogs()
		if d.is_empty():
			_why = "am Brunnen kommt keine Nachfrage „Den Schacht öffnen?“"
			return false
		d[0].call("_pick", "open")
		await _frames(3)
		if not shaft.is_open():
			_why = "Schacht ist nach dem Öffnen nicht offen"
			return false
		_log("      Schacht geöffnet – Frist: %d Nächte" % Story.nights_left())
	shaft.interact(p)
	var t0 := Time.get_ticks_msec()
	while not RootChamber.is_inside(p.global_position) and Time.get_ticks_msec() - t0 < 6000:
		await get_tree().process_frame
	await _wait(1.0)
	if not RootChamber.is_inside(p.global_position):
		_why = "unten nicht angekommen (%s)" % str(p.global_position)
		return false
	_how = "am Seil in den Brunnen hinab"
	_last_pos = shaft.global_position
	return Tasks.check("flag:well_descended")


func _climb_up() -> void:
	var rope := _special.get("RopeUp") as Interactable
	var p := _player()
	if rope and RootChamber.is_inside(p.global_position):
		rope.interact(p)
		var t0 := Time.get_ticks_msec()
		while RootChamber.is_inside(p.global_position) and Time.get_ticks_msec() - t0 < 6000:
			await get_tree().process_frame
		await _wait(1.0)
		if RootChamber.is_inside(p.global_position):
			_error("Am Seil komme ich nicht wieder hinauf")


# --- Spuren ------------------------------------------------------------------------

func _target_pos(s: Dictionary) -> Vector3:
	var t := String(s.get("target", "")) if s.get("target") is String else ""
	if t == "hut":
		return Vector3.ZERO
	if t != "" and WorldMap.places().has(t):
		return WorldMap.place_point(t)
	return Vector3.INF


func _do_step(id: String) -> bool:
	if Story.steps_done.has(id):
		return true
	if _busy_steps.has(id):
		_why = "Spur %s hängt von sich selbst ab" % id
		return false
	var s: Dictionary = Story.step_def(id)
	if s.is_empty():
		_why = "Spur %s gibt es nicht" % id
		return false
	_busy_steps.append(id)
	var ok := await _do_step_inner(id, s)
	_busy_steps.erase(id)
	return ok


func _do_step_inner(id: String, s: Dictionary) -> bool:
	var main := bool(s.get("main", false))
	# Erst muss die Spur überhaupt beginnen
	for c: String in s.get("start", []):
		if not Tasks.check(c):
			if not await _solve(c, 1):
				var why := _why
				_why = "Spur „%s“ beginnt nicht: %s – %s" % [s.get("title", id), c, why]
				return false
			if not (c.begins_with("step:") or c.begins_with("phase")):
				_log("    (Auslöser %s: %s)" % [c, _how])
	Story.update(false)
	_log("  %s %s – „%s“" % ["●" if main else "○", id, s.get("title", "")])
	if id == "p5_saeulen" and not _part1_done and not wild_phase:
		await _endings_before_shutdown()
	if not Story.steps_active.has(id) and not Story.steps_done.has(id):
		_why = "Spur „%s“ wird nicht aktiv, obwohl die Auslöser erfüllt sind" % s.get("title", id)
		return false
	var target := _target_pos(s)
	var conds: Array = s.get("done", [])
	var need := conds.size()
	if s.has("done_count"):
		conds = s["done_count"].get("of", [])
		need = int(s["done_count"].get("need", 1))
	var got := 0
	var last_fail := ""
	for c: String in conds:
		if s.has("done_count") and got >= need:
			break
		var had := Tasks.check(c)
		if await _solve(c, 1):
			got += 1
			_log("      %s → %s" % [c, "war schon erfüllt" if had else _how])
			if not had and target != Vector3.INF and _last_pos != Vector3.INF and not RootChamber.is_inside(_last_pos):
				var d := Vector2(_last_pos.x - target.x, _last_pos.z - target.z).length()
				if d > FAR_FROM_TARGET:
					_finding("Spur „%s“ nennt als Ziel „%s“, erfüllt wird %s aber %.0f m davon entfernt (%s)" % [s.get("title", id), s.get("target", ""), c, d, _where(_last_pos)])
		else:
			last_fail = "%s: %s" % [c, _why]
			_log("      %s → GEHT NICHT: %s" % [c, _why])
	Story.update(false)
	_safe()
	if not Story.steps_done.has(id):
		_why = "Spur „%s“ lässt sich nicht abschließen (%d von %d) – %s" % [s.get("title", id), got, need, last_fail]
		return false
	return true


var wild_phase: bool = false


# --- Kreuz und quer ------------------------------------------------------------------

func _wild_probe() -> void:
	_log("")
	_log("== Kreuz und quer: Was geht schon am ersten Tag, ohne irgendetwas vorzubereiten? ==")
	_no_prereq = true
	wild_phase = true
	var early: PackedStringArray = []
	var gated: PackedStringArray = []
	for s: Dictionary in Story.data().get("steps", []):
		var conds: Array = s.get("done", [])
		if s.has("done_count"):
			conds = s["done_count"].get("of", [])
		for c: String in conds:
			if Tasks.check(c):
				continue
			if await _solve(c, 1):
				early.append("%s (Phase %d) – %s → %s" % [s["id"], int(s.get("phase", 1)), c, _how])
			else:
				gated.append("%s – %s: %s" % [s["id"], c, _why])
	_no_prereq = false
	wild_phase = false
	for i in 8:
		Story.update(false)
	_log("  Geht sofort (%d):" % early.size())
	for t in early:
		_log("    + " + t)
	_log("  Gesperrt oder braucht Vorarbeit (%d):" % gated.size())
	for t in gated:
		_log("    – " + t)
	_log("  Danach: Story-Phase %d, erledigte Spuren: %s" % [Story.phase, ", ".join(PackedStringArray(Story.steps_done))])
	if Story.phase >= 4:
		_finding("Wer am ersten Tag alle Orte abläuft, steht ohne Forschung und ohne Werkzeug schon in Story-Phase %d" % Story.phase)


# --- Enden -----------------------------------------------------------------------------

func _run_ending_screen(expect: String) -> bool:
	await get_tree().process_frame
	var screen := get_tree().get_first_node_in_group("ending_screen") as EndingScreen
	if screen == null:
		_error("Ende „%s“: es erscheint keine Schlussszene" % expect)
		Story.ending_running = false
		GameState.ending_lock = false
		return false
	var right := screen.ending_id == expect
	var waited := 0.0
	while is_instance_valid(screen) and not screen.finished and waited < 40.0:
		await _wait(0.25)
		waited += 0.25
	var finished := not is_instance_valid(screen) or screen.finished
	await _frames(3)
	Story.ending_running = false
	GameState.ending_lock = false
	get_tree().paused = false
	var d: Dictionary = Story.endings_data().get("endings", {}).get(expect, {})
	var ok := right and finished and Settings.endings_seen.has(expect) and (d.get("lines", []) as Array).size() >= 3
	if ok:
		_log("    ✔ Ende „%s“ (%s): Schlussszene mit %d Zeilen läuft bis zum Abspann" % [d.get("title", expect), d.get("kind", ""), (d.get("lines", []) as Array).size()])
	else:
		_error("Ende „%s“: richtig=%s, zu Ende gelaufen=%s, als gesehen vermerkt=%s" % [expect, right, finished, Settings.endings_seen.has(expect)])
	return ok


func _socket_ending(option: String, expect: String) -> void:
	var socket := _special.get("NodeSocket") as Interactable
	var p := _player()
	if socket == null:
		_error("Fassung im Wurzelknoten fehlt")
		return
	if not RootChamber.is_inside(p.global_position):
		if not await _descend():
			_error("Ende „%s“: ich komme nicht in die Kammer (%s)" % [expect, _why])
			return
	await _goto(socket)
	socket.interact(p)
	await _frames(2)
	if _dialogs().is_empty():
		_error("Fassung: es öffnet sich keine Auswahl (%s)" % socket.get_prompt(p))
		return
	_close_ui()
	var opts: Array = Story.socket_options()
	var found := {}
	for o: Dictionary in opts:
		if o["id"] == option:
			found = o
	if found.is_empty():
		_error("Ende „%s“: die Möglichkeit „%s“ wird an der Fassung nicht angeboten" % [expect, option])
		return
	if not bool(found["ok"]):
		_error("Ende „%s“: „%s“ ist gesperrt – %s" % [expect, found["label"], found["why"]])
		return
	if String(found["ending"]) != expect:
		_error("„%s“ führt zu „%s“ statt zu „%s“" % [found["label"], found["ending"], expect])
		return
	socket.call("_picked", option, opts)
	await _frames(2)
	if _dialogs().is_empty():
		_error("Ende „%s“: die Nachfrage „Bist du sicher?“ fehlt" % expect)
	_close_ui()
	socket.call("_confirmed", "yes", expect)
	_log("    Fassung: „%s“" % found["label"])
	await _run_ending_screen(expect)


## Unten in der Kammer, BEVOR Säulen und Höhle erledigt sind: Abschalten muss gesperrt sein, die drei schlechten Wege offen.
func _endings_before_shutdown() -> void:
	_part1_done = true
	_log("")
	_log("== Enden, Teil 1: in der Kammer, bevor Säulen und Höhle abgeschaltet sind ==")
	if not await _descend():
		_error("Ich komme nicht in den Brunnen: " + _why)
		return
	Story.update(false)
	var by_id := {}
	for o: Dictionary in Story.socket_options():
		by_id[o["id"]] = o
	if Inventory.count("w17") <= 0:
		_error("In der Kammer trage ich kein W-17 – ohne es ist die Fassung nutzlos (wo ist es geblieben?)")
	if Tasks.check("ws:structure_off") and Tasks.check("ws:source_dead"):
		_log("    (Säulen und Höhle sind schon abgeschaltet – die Sperre lässt sich hier nicht prüfen)")
	elif by_id.has("shutdown") and bool(by_id["shutdown"]["ok"]):
		_error("Abschalten ist schon möglich, obwohl Säulen und Höhle noch laufen")
	elif by_id.has("shutdown"):
		_log("    ✔ Abschalten ist noch gesperrt: „%s“" % by_id["shutdown"]["why"])
	else:
		_error("„Den Knoten abschalten“ wird gar nicht angezeigt, obwohl beide Abschaltfolgen bekannt sind")
	await _socket_ending("send", "abgeholt")
	if not Tasks.check("note:ast_schutzstatus"):
		if await _solve("note:ast_schutzstatus", 1):
			_log("    (Schutzstatus-Blatt: %s)" % _how)
	await _socket_ending("code", "schutzstatus")
	# Glut: Überlastungsmodul + Sprengladung
	await _climb_up()
	var ok := true
	for it: String in ["overload_module", "blast_charge"]:
		if await _obtain(it, 1):
			_log("    %s" % _how)
		else:
			ok = false
			_error("Für das Ende „Glut“ bekomme ich %s nicht: %s" % [_item_name(it), _why])
	if ok:
		await _socket_ending("overload", "glut")
	await _climb_up()


func _endings_after_shutdown() -> void:
	_log("")
	_log("== Enden, Teil 2: Säulen aus, Leitung in der Höhle getrennt ==")
	await _socket_ending("shutdown", "stille")
	await _socket_ending("shutdown_send", "gehoert")
	await _climb_up()
	_log("")
	_log("== Enden, Teil 3: Flucht und Zu spät ==")
	var truck := _special.get("EscapeTruck") as EscapeTruck
	if truck == null:
		_error("Auto fehlt")
	else:
		if not truck.repaired and not await _solve("flag:truck_repaired", 1):
			_error("Das Auto lässt sich nicht reparieren: " + _why)
		if truck.repaired:
			await _goto(truck)
			truck.interact(_player())
			await _frames(2)
			if _dialogs().is_empty():
				_error("Auto: die Nachfrage „Wegfahren?“ fehlt")
			_close_ui()
			truck.call("_confirmed", "yes")
			await _run_ending_screen("flucht")
	# Frist: Warnungen je Nacht, am letzten Abend „Zu spät“
	if Story.shaft_open_day < 0:
		_error("Die Frist läuft nicht, obwohl der Schacht offen ist")
		return
	var eg: Dictionary = Story.endings_data().get("endgame", {})
	TimeManager.day = Story.shaft_open_day + Story.endgame_nights() - 1
	TimeManager.hour = 9.0
	Story._check_deadline()
	if Story.ending_running:
		_error("„Zu spät“ kommt eine Nacht zu früh")
		await _run_ending_screen("zu_spaet")
	TimeManager.day = Story.shaft_open_day + Story.endgame_nights()
	TimeManager.hour = float(eg.get("late_hour", 23.0)) - 1.0
	Story._check_deadline()
	if Story.ending_running:
		_error("„Zu spät“ kommt vor der angekündigten Stunde")
		await _run_ending_screen("zu_spaet")
	TimeManager.hour = float(eg.get("late_hour", 23.0)) + 0.2
	Story._check_deadline()
	await _run_ending_screen("zu_spaet")


# --- Ablauf ----------------------------------------------------------------------------

func _run() -> void:
	for i in 600:
		await get_tree().process_frame
		if _scene() != null and _player() != null and _player().is_inside_tree():
			break
	await _frames(12)
	var keep_seen: Dictionary = Settings.endings_seen.duplicate()
	Settings.endings_seen = {}
	EndingScreen.speed = 60.0
	TimeManager.running = false
	TimeManager.hour = 9.0
	_safe()
	_index()
	_log("DURCHLAUF DER GESCHICHTE%s – Stand %s" % [" (kreuz und quer)" if wild else "", BugMarker.build_text()])
	_log("Welt: %d Zettel, %d Fund-Arten, %d Aktionen mit Merker, %d Baupläne" % [_notes.size(), _pickups.size(), _inspect_flag.size(), _blueprints.size()])
	# Jede Notiz, an der eine Spur hängt, muss es geben
	if wild:
		await _wild_probe()
	_log("")
	_log("== Die Spur von Anfang bis Ende ==")
	var phase_seen := Story.phase
	for s: Dictionary in Story.data().get("steps", []):
		var id := String(s["id"])
		if not await _do_step(id):
			if bool(s.get("main", false)):
				_error(_why)
			else:
				_finding("Nebenspur: " + _why)
		Story.update(false)
		if Story.phase != phase_seen:
			phase_seen = Story.phase
			_log("  ── Story-Phase %d: %s" % [Story.phase, Story.phase_def(Story.phase).get("name", "")])
	for i in 6:
		Story.update(false)
	var open: PackedStringArray = []
	for s: Dictionary in Story.data().get("steps", []):
		if not Story.steps_done.has(s["id"]):
			open.append(String(s["id"]))
	_log("")
	_log("Erledigt: %d von %d Spuren, Story-Phase %d%s" % [Story.steps_done.size(), (Story.data().get("steps", []) as Array).size(), Story.phase,
			"" if open.is_empty() else " – offen: " + ", ".join(open)])
	if Story.phase < 5:
		_error("Die Geschichte erreicht Phase 5 nicht (steht in Phase %d)" % Story.phase)
	else:
		if not _part1_done:
			await _endings_before_shutdown()
		await _endings_after_shutdown()
	var seen := 0
	for e: Dictionary in Settings.endings():
		if Settings.endings_seen.has(e["id"]):
			seen += 1
	_log("")
	_log("Gesehene Enden in diesem Lauf: %d von %d" % [seen, Settings.endings().size()])
	# Die „gesehenen Enden“ des Rechners nicht verändern
	Settings.endings_seen = keep_seen
	Settings.save()
	_log("")
	_log("== Ergebnis: %d Fehler, %d Auffälligkeiten ==" % [errors.size(), findings.size()])
	for t in errors:
		_log("FEHLER: " + t)
	for t in findings:
		_log("AUFFÄLLIG: " + t)
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(lines) + "\n")
		f.close()
	print("STORY Bericht: ", out_path)
	get_tree().quit(mini(errors.size(), 100))
