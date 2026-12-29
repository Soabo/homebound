class_name GroundPen
extends PlaceInspect
## Bodenschreiber in Messstelle 4-Nord (Christian 29.12.2026: Orte, zu denen man wiederkommt). Mit Papierrolle und Batterie zeichnet er auf, was
## im Tal unterwegs ist: die letzte Nacht (echt, aus dem Threat Director) und – meistens richtig – wie nah die nächste Belagerung ist.
## Texte und Trefferquote: place_works.json „messstelle“. Selten schlägt die Linie wie ein Herz.

var log_night := -1           ## Nacht, die auf dem Streifen steht
var log_hours: Array = []     ## Stunden mit Ausschlag
var _drum: WorkSpinner
var _strip: Node3D
var _paper: Node3D


static func cfg() -> Dictionary:
	return PlaceWork.data("messstelle")


func _ready() -> void:
	prompt = "[E] Streifen ablesen"
	area_size = Vector3(0.62, 0.5, 0.45)
	text_provider = read_strip
	super()
	name = "GroundPen"
	var metal := PlaceDetail.col(Color(0.36, 0.4, 0.36), 0.5, 0.4)
	var dark := PlaceDetail.col(Color(0.08, 0.08, 0.09), 0.5)
	BuildKit.box(self, Vector3(0.5, 0.1, 0.34), Vector3(0, 0.05, 0), metal, false)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(self, Vector3(0.02, 0.2, 0.16), Vector3(sx * 0.2, 0.19, -0.04), metal, false)
	_drum = WorkSpinner.new()
	_drum.work_id = "messstelle"
	_drum.speed = 0.12
	_drum.position = Vector3(0, 0.22, -0.04)
	add_child(_drum)
	_paper = BuildKit.cylinder(_drum, 0.075, 0.37, Vector3.ZERO, PlaceKit.mat("paper"), false, Vector3(0, 0, 90), -1.0, 20)
	BuildKit.cylinder(_drum, 0.055, 0.36, Vector3.ZERO, dark, false, Vector3(0, 0, 90), -1.0, 16)
	BuildKit.cylinder(_drum, 0.02, 0.44, Vector3.ZERO, dark, false, Vector3(0, 0, 90), -1.0, 10)
	for k in 3:
		BuildKit.beam_between(self, Vector3(-0.12 + k * 0.12, 0.11, 0.13), Vector3(-0.12 + k * 0.12, 0.23, 0.04), 0.004, dark)
	_strip = Node3D.new()
	_strip.name = "Strip"
	add_child(_strip)
	TimeManager.day_changed.connect(func(_d: int) -> void: note_night())
	_draw()


func get_prompt(_p: Node) -> String:
	return super(_p) if PlaceWork.running("messstelle") else ""


func interact(p: Node) -> void:
	if PlaceWork.running("messstelle"):
		super(p)


## Papier erst nach dem ersten Schritt, der Streifen erst, wenn er schreibt
func show_work(w: PlaceWork) -> void:
	_paper.visible = w.step >= 1
	_strip.visible = w.is_done()


## Tageswechsel: Was in der Nacht wirklich unterwegs war, steht auf dem Papier.
func note_night() -> void:
	log_night = ThreatDirector.current_night()
	log_hours.clear()
	for e in ThreatDirector.events:
		if ThreatDirector.family(String(e["type"])) != "" or String(e["type"]) == "siege":
			log_hours.append(fposmod(float(e["at"]), 24.0))
	_draw()


func read_strip() -> String:
	var c := cfg()
	var seed_v := hash("pen%d" % TimeManager.day)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	if WorldState.stage() >= int(c.get("heart_from_stage", 2)) and rng.randf() < float(c.get("heart_chance", 0.15)):
		return String(c["heart"])
	var out := ""
	if log_hours.is_empty():
		out = String((c["quiet"] as Array)[rng.randi() % (c["quiet"] as Array).size()])
	else:
		var hs: Array = log_hours.map(func(h: Variant) -> int: return int(round(float(h))) % 24)
		hs.sort_custom(func(a: int, b: int) -> bool: return posmod(a - 12, 24) < posmod(b - 12, 24))
		var names: PackedStringArray = []
		for h: int in hs:
			var n := "%d" % h
			if not names.has(n):
				names.append(n)
		out = String(c["busy"]) % (names[0] if names.size() == 1 else ", ".join(names.slice(0, names.size() - 1)) + " und " + names[names.size() - 1])
	# Wie nah ist die nächste Belagerung? Meistens stimmt es.
	var d := ThreatDirector.days_to_siege(TimeManager.day)
	if ThreatDirector.siege_done_day == TimeManager.day:
		d = maxi(d, 3)
	if rng.randf() > float(c.get("true_chance", 0.8)):
		d = rng.randi_range(0, 4)
	var base: Array = c["base"]
	return out + " " + String(base[clampi(d, 0, base.size() - 1)])


## Ein Stück des Streifens hängt vorn heraus: gezackte Linie, je unruhiger die Nacht, desto höher
func _draw() -> void:
	for ch in _strip.get_children():
		ch.queue_free()
	BuildKit.box(_strip, Vector3(0.36, 0.002, 0.3), Vector3(0, 0.102, 0.17), PlaceKit.mat("paper"), false, Vector3(4, 0, 0))
	var ink := PlaceDetail.col(Color(0.55, 0.06, 0.06), 0.7)
	var amp := 0.004 + minf(log_hours.size() * 0.012, 0.045)
	var rng := RandomNumberGenerator.new()
	rng.seed = log_night + 5
	for row in 3:
		var prev := Vector3(-0.12 + row * 0.12, 0.1125, 0.03)
		for k in 16:
			var q := Vector3(-0.12 + row * 0.12 + rng.randf_range(-amp, amp) * (1.0 if k % 5 < 3 else 0.2), 0.1125 - k * 0.00125, 0.03 + (k + 1) * 0.017)
			BuildKit.beam_between(_strip, prev, q, 0.0022, ink)
			prev = q


func persist_key() -> String:
	return "ground_pen"


func get_state() -> Dictionary:
	return {"night": log_night, "hours": log_hours.duplicate()}


func set_state(s: Dictionary) -> void:
	log_night = int(s.get("night", -1))
	log_hours = (s.get("hours", []) as Array).duplicate()
	if _strip:
		_draw()
