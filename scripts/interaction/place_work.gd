class_name PlaceWork
extends Interactable
## Etwas an einem Ort, das man instand setzt und das danach dauerhaft etwas bringt (Christian 23.12.2026: „Jeder Ort bringt
## etwas, das bleibt“ – aber nur etwa die Hälfte der Orte, die anderen bleiben nur unheimlich).
## Schritte, Material, Ausfälle: data/world/place_works.json (Schlüssel = work_id). Hier nur Ablauf und Zustand;
## was man sieht, macht der Ort selbst (Signal `changed`), was es bringt, holen sich die Systeme über `running()`.
## Woran es bei einem Ausfall liegt, sagt das Spiel nie – man sieht es nur (fault = Art).

signal changed

const DATA_PATH := "res://data/world/place_works.json"
const HIT_PAUSE := 0.55          ## Sekunden zwischen zwei Handgriffen

static var all: Dictionary = {}  ## work_id → PlaceWork

var work_id: String = ""
var area_size := Vector3.ONE
var step: int = 0
var hits: int = 0
var looked: bool = false
var fault: String = ""           ## "" = läuft
var fault_at: float = -1.0       ## Gesamtstunde des Ausfalls
var free_from: int = 0           ## ab diesem Tag kann wieder etwas passieren
var seen_kinds: Array = []
var _pause: float = 0.0
var _rng := RandomNumberGenerator.new()


static func data(id: String) -> Dictionary:
	return (DataDB.load_json(DATA_PATH) as Dictionary).get(id, {})


## Ist es fertig gebaut (egal ob es gerade steht)?
static func built(id: String) -> bool:
	return all.has(id) and is_instance_valid(all[id]) and (all[id] as PlaceWork).is_done()


## Fertig und in Betrieb?
static func running(id: String) -> bool:
	return built(id) and (all[id] as PlaceWork).fault == ""


static func add(root: Node3D, node_name: String, id: String, pos: Vector3, size: Vector3) -> PlaceWork:
	var w := PlaceWork.new()
	w.name = node_name
	w.work_id = id
	w.position = pos
	w.area_size = size
	root.add_child(w)
	return w


func _enter_tree() -> void:
	all[work_id] = self


func _exit_tree() -> void:
	if all.get(work_id) == self:
		all.erase(work_id)


func _ready() -> void:
	_rng.randomize()
	add_to_group("persistent")
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = area_size
	cs.shape = shape
	cs.position = Vector3(0, area_size.y * 0.5, 0)
	area.add_child(cs)
	add_child(area)
	# fertig und ohne eigenen Hinweistext: nicht mehr anvisierbar (der Ofen dahinter übernimmt)
	changed.connect(func() -> void: cs.set_deferred("disabled", is_done() and fault == "" and String(cfg().get("done_prompt", "")) == ""))
	TimeManager.day_changed.connect(_on_day)
	GameState.restore(self)
	set_process(false)
	changed.emit()


func cfg() -> Dictionary:
	return data(work_id)


func steps() -> Array:
	return cfg().get("steps", [])


func is_done() -> bool:
	return step >= steps().size()


func _current() -> Dictionary:
	return cfg().get("fix", {}) if is_done() else steps()[step]


func _process(delta: float) -> void:
	_pause -= delta
	if _pause <= 0.0:
		set_process(false)


## Gegenstand, ohne den hier gar nichts zu sehen ist (z. B. der Bienenkasten am Hausplatz)
func _hidden() -> bool:
	var need := String(cfg().get("only_with", ""))
	return need != "" and not is_done() and hits == 0 and Inventory.count(need) <= 0


func get_prompt(_player: Node) -> String:
	var c := cfg()
	if _hidden():
		return ""
	if is_done() and fault == "":
		return String(c.get("done_prompt", ""))
	var s := _current()
	if not looked and not is_done():
		return "[E] Ansehen"
	var text := "[E] " + String(c.get("stopped_prompt", "Freimachen") if is_done() else s.get("prompt", "")) + _count(int(s.get("work", 1)))
	var parts: PackedStringArray = []
	var tool := String(s.get("tool", ""))
	if tool != "" and Inventory.count(tool) <= 0:
		parts.append(Inventory.display_name(tool))
	if hits == 0:
		var needs: Dictionary = s.get("needs", {})
		for id: String in needs:
			parts.append("%s %d/%d" % [Inventory.display_name(id), Inventory.count(id), int(needs[id])])
	return text if parts.is_empty() else "%s   (braucht: %s)" % [text, ", ".join(parts)]


func _count(total: int) -> String:
	return "  (%d/%d)" % [hits, total] if hits > 0 and total > 1 else ""


func interact(_player: Node) -> void:
	var c := cfg()
	if is_done() and fault == "" or _hidden():
		return
	if not looked and not is_done():
		looked = true
		EventBus.notify(String(c.get("look", "")), 7.0)
		return
	if _pause > 0.0:
		return
	var s := _current()
	var tool := String(s.get("tool", ""))
	if tool != "" and Inventory.count(tool) <= 0:
		EventBus.notify("Mit bloßen Händen geht das nicht. (%s)" % Inventory.display_name(tool), 2.5)
		return
	if hits == 0:
		var needs: Dictionary = {}
		for id: String in s.get("needs", {}):
			needs[id] = int(s["needs"][id])
		if not needs.is_empty() and not Inventory.remove_all(needs):
			EventBus.notify("Dafür fehlt mir noch Material.", 2.5)
			return
	hits += 1
	_pause = HIT_PAUSE
	set_process(true)
	var at := global_position + Vector3(0, area_size.y * 0.5, 0)
	SoundBank.play_at(self, String(s.get("sound", "hammer")), at, -3.0, _rng.randf_range(0.92, 1.08))
	EventBus.noise_made.emit(global_position, float(s.get("noise", 10.0)))
	HandGrime.touch("dirt")
	if hits < int(s.get("work", 1)):
		return
	hits = 0
	if is_done():
		clear_fault()
		return
	for id: String in s.get("gives", {}):
		Inventory.add(id, int(s["gives"][id]))
	step += 1
	free_from = TimeManager.day + int((c.get("fail", {}) as Dictionary).get("free_days", 2))
	EventBus.notify(String(s.get("done", "")), 5.0)
	if is_done():
		Tasks.flag("work_" + work_id)
	changed.emit()


func clear_fault() -> void:
	fault = ""
	free_from = TimeManager.day + int((cfg().get("fail", {}) as Dictionary).get("free_days", 2))
	changed.emit()


## Ausfall setzen (täglich gewürfelt, Tests von Hand)
func set_fault(kind: String) -> void:
	fault = kind
	fault_at = TimeManager.get_total_hours()
	hits = 0
	if not seen_kinds.has(kind):
		seen_kinds.append(kind)
	changed.emit()


## Je Tag: fällt es aus? Nie, solange der Spieler danebensteht.
func _on_day(day: int) -> void:
	var f: Dictionary = cfg().get("fail", {})
	if f.is_empty() or not is_done() or fault != "" or day < free_from or not is_inside_tree():
		return
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl and pl.global_position.distance_to(global_position) < 14.0 and not EventBus.sleeping:
		return
	if _rng.randf() < float(f.get("chance", 0.0)) + float(f.get("ice_bonus", 0.0)) * WorldState.ice:
		var k := pick_kind(_rng.randf())
		if k != "":
			set_fault(k)


## Woran liegt es? Gewichtet, nur was gerade möglich ist.
func pick_kind(roll: float) -> String:
	var pool: Array = []
	var total := 0.0
	for k: Dictionary in (cfg().get("fail", {}) as Dictionary).get("kinds", []):
		if WorldState.ice < float(k.get("ice", 0.0)) or WorldState.stage() < int(k.get("stage", 0)):
			continue
		if bool(k.get("once", false)) and seen_kinds.has(String(k["id"])):
			continue
		pool.append(k)
		total += float(k.get("w", 1.0))
	var r := roll * total
	for k: Dictionary in pool:
		r -= float(k.get("w", 1.0))
		if r <= 0.0:
			return String(k["id"])
	return ""


func persist_key() -> String:
	return "work_" + work_id


func get_state() -> Dictionary:
	return {"step": step, "hits": hits, "looked": looked, "fault": fault, "fault_at": fault_at, "free": free_from, "kinds": seen_kinds.duplicate()}


func set_state(s: Dictionary) -> void:
	step = int(s.get("step", 0))
	hits = int(s.get("hits", 0))
	looked = bool(s.get("looked", false))
	fault = String(s.get("fault", ""))
	fault_at = float(s.get("fault_at", -1.0))
	free_from = int(s.get("free", 0))
	seen_kinds = (s.get("kinds", []) as Array).duplicate()
	changed.emit()
