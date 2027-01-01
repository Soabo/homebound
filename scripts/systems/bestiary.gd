extends Node
## Steckbriefe der Wesen (Christian 08.12.): Autoload „Bestiary“. Inhalte data/creatures/bestiary.json.
## Ein Eintrag erscheint erst nach echtem Kontakt (Christian 01.01.2027: ein Blitz am Horizont deckte gleich die Kreatur auf): entweder man
## hat es lange genug angeschaut – nah zählt voll, fern kaum („contact“: seconds, near, far; am Monitor halb) –, oder es ist etwas
## passiert („known_by“: angegriffen, verscheucht, fotografiert, auf der Wildkamera …). Merker known_<id>. Einzelne Erkenntnisse (facts) kommen durch
## Begegnungen, Forschung und Fotos dazu. Gelesene Erkenntnisse merkt sich Tasks.flags („bk_<id>_<n>“, ohne Signal).

signal changed

const DATA_PATH := "res://data/creatures/bestiary.json"
const UNKNOWN_IMAGE := "creature_unknown.jpg"
const IMAGE_DIR := "res://assets/bestiary/"

var _data: Dictionary = {}
var _known: int = -1          ## Zahl freigeschalteter Dinge beim letzten Prüfen
var _pending: bool = false


func _ready() -> void:
	_data = _load()
	EventBus.flag_set.connect(func(_f: String) -> void: _queue_check())
	Research.changed.connect(_queue_check)
	Tasks.changed.connect(_queue_check)


func _load() -> Dictionary:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


func entries() -> Array:
	return _data.get("entries", [])


func entry(id: String) -> Dictionary:
	for e: Dictionary in entries():
		if e["id"] == id:
			return e
	return {}


## Merker setzen, aber nur einmal (für Dinge, die jedes Bild passieren können).
func note(flag: String) -> void:
	if not Tasks.flags.has(flag):
		Tasks.flag(flag)


## Name im Steckbrief – name_when {Bedingung: Name} ersetzt ihn, sobald man mehr weiß (Schellenbalg: „Der Sechste?“)
func display_name(e: Dictionary) -> String:
	var n := String(e.get("name", ""))
	var w: Dictionary = e.get("name_when", {})
	for c: String in w:
		if Tasks.check(c):
			n = String(w[c])
	return n


func is_seen(e: Dictionary) -> bool:
	return Tasks.flags.has("known_" + String(e.get("id", "")))


var watched: Dictionary = {}   ## id → gesammelte Sekunden Hinsehen (× Nähe)
var _watch_t: float = 0.0


func _process(delta: float) -> void:
	_watch_t += delta
	if _watch_t < 0.25:
		return
	var dt := _watch_t
	_watch_t = 0.0
	if get_tree().paused or not GameState.in_game() or GameState.dead or EventBus.sleeping:
		return
	var surv := get_tree().get_first_node_in_group("surveillance") as Surveillance
	for e: Dictionary in entries():
		var id := String(e["id"])
		if is_seen(e):
			continue
		var c: Dictionary = e.get("contact", {})
		var best := 0.0   # mehrere zugleich (Wucherungen) zählen nicht mehrfach
		for g: String in c.get("groups", []):
			for n in get_tree().get_nodes_in_group(g):
				if n is Node3D and (n as Node3D).is_visible_in_tree():
					var at := (n as Node3D).global_position + Vector3(0, 1.1, 0)
					if player_sees(n, at, float(c["far"])):
						var pl := get_tree().get_first_node_in_group("player") as Player
						best = maxf(best, dt * nearness(c, pl.camera.global_position.distance_to(at)))
					elif surv and surv.shows(at):
						best = maxf(best, dt * 0.5 * nearness(c, surv.camera.global_position.distance_to(at)))
		if best > 0.0:
			contact(id, best)


## Wie viel ein Blick aus dieser Entfernung zählt: 1 bis „near“, dann abfallend, an der Grenze 0,08
static func nearness(c: Dictionary, d: float) -> float:
	return lerpf(1.0, 0.08, clampf((d - float(c["near"])) / maxf(float(c["far"]) - float(c["near"]), 0.1), 0.0, 1.0)) if d <= float(c["far"]) else 0.0


func contact(id: String, seconds: float) -> void:
	watched[id] = float(watched.get(id, 0.0)) + seconds
	if float(watched[id]) >= float((entry(id).get("contact", {}) as Dictionary).get("seconds", INF)):
		note("known_" + id)


## Was den Steckbrief ohne langes Hinsehen öffnet; ältere Spielstände: schon gelesene bleiben offen
func _learn() -> void:
	for e: Dictionary in entries():
		if is_seen(e):
			continue
		var id := String(e["id"])
		if Tasks.flags.has("bk_%s_seen" % id) or (e.get("known_by", []) as Array).any(func(c: String) -> bool: return Tasks.check(c)):
			note("known_" + id)


func has_photo(e: Dictionary) -> bool:
	return Tasks.flags.has("photo_" + String(e["id"]))


## Freigeschaltete Erkenntnisse eines Eintrags (Indizes in facts).
func known_facts(e: Dictionary) -> Array:
	var out := []
	if not is_seen(e):
		return out
	var facts: Array = e.get("facts", [])
	for i in facts.size():
		if Tasks.check_all((facts[i] as Dictionary).get("when", [])):
			out.append(i)
	return out


func image(e: Dictionary) -> Texture2D:
	# Unbekannte Wesen zeigen alle denselben Umriss (der Kreatur), damit man nichts vorab erahnt (Christian 09.12.)
	var file := IMAGE_DIR + (String(e.get("image", e["id"])) + ".jpg" if is_seen(e) else UNKNOWN_IMAGE)
	return load(file) as Texture2D if ResourceLoader.exists(file) else null


## Noch nicht gelesene Erkenntnisse (für „● neu“ am Reiter).
func unread_count() -> int:
	var n := 0
	for e: Dictionary in entries():
		if is_seen(e) and not Tasks.flags.has("bk_%s_seen" % e["id"]):
			n += 1
		for i: int in known_facts(e):
			if not Tasks.flags.has("bk_%s_%d" % [e["id"], i]):
				n += 1
		if has_photo(e) and not Tasks.flags.has("bk_%s_photo" % e["id"]):
			n += 1
	return n


## Eintrag als gelesen merken (ohne Tasks.changed auszulösen).
func mark_read(e: Dictionary) -> void:
	if not is_seen(e):
		return
	var day := TimeManager.day if "day" in TimeManager else 0
	Tasks.flags["bk_%s_seen" % e["id"]] = day
	for i: int in known_facts(e):
		Tasks.flags["bk_%s_%d" % [e["id"], i]] = day
	if has_photo(e):
		Tasks.flags["bk_%s_photo" % e["id"]] = day


func progress(e: Dictionary) -> String:
	return "%d / %d" % [known_facts(e).size(), (e.get("facts", []) as Array).size()]


func _count() -> int:
	var n := 0
	for e: Dictionary in entries():
		if is_seen(e):
			n += 1 + known_facts(e).size() + (1 if has_photo(e) else 0)
	return n


func _queue_check() -> void:
	if _pending:
		return
	_pending = true
	_check.call_deferred()


## Neue Erkenntnis? Dann ein stiller Eintrag auf der Uhr (ZULETZT) und „● neu“ auf dem Tablet.
func _check() -> void:
	_pending = false
	_learn()
	var n := _count()
	if _known >= 0 and n > _known:
		EventBus.notify("Steckbrief ergänzt – auf dem Tablet nachlesen.", 3.0)
	_known = n
	changed.emit()


## Schaut der Spieler gerade auf diesen Punkt (Blickkegel, freie Sicht, Fensterglas zählt nicht)?
static func player_sees(node: Node3D, point: Vector3, max_dist: float = 40.0, cone_cos: float = 0.88) -> bool:
	var p := node.get_tree().get_first_node_in_group("player") as Player
	if p == null or not node.is_inside_tree():
		return false
	var cam := p.camera.global_transform
	var to := point - cam.origin
	var d := to.length()
	if d > max_dist or d < 0.2 or (-cam.basis.z).dot(to / d) < cone_cos:
		return false
	var ex: Array = [p.get_rid()]
	var n: Node = node
	while n:
		if n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
		n = n.get_parent()
	for c in node.get_children():   # eigener Körper als Kind (Knoten der Wucherung) verdeckt sich nicht selbst
		if c is CollisionObject3D:
			ex.append((c as CollisionObject3D).get_rid())
	return Stealth.line_clear(node.get_world_3d(), cam.origin, point - to / d * 0.4, ex)
