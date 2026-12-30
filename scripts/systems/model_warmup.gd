class_name ModelWarmup
extends Node
## Lädt Gegner- und Tiermodelle nach dem Spielstart nach und nach im Hintergrund und behält sie im Speicher (29.12.2026).
## Vorher kam jedes erst beim ersten Auftauchen von der Platte: rund 0,2 s Stillstand – das ruckelte und verriet die Gefahr.
## Nur im Windows-Spiel: im Browser fehlen Speicher und Hintergrund-Laden.

const START_AFTER := 4.0   ## Sekunden: erst Gelände und Wald in Ruhe laden lassen
const PAUSE := 0.4         ## zwischen zwei Dateien

static var _keep: Dictionary = {}   ## Pfad → geladene Datei
var queue: Array[String] = []
var _t: float = START_AFTER
var _busy: String = ""


static func paths() -> Array[String]:
	var out: Array[String] = [CreatureModel.MODEL_PATH, Seeker.MODEL_PATH, Mauler.MODEL_PATH, ScurrierModel.PATH, Schellenbalg.MODEL,
		Manipulator.MODEL_PATH, ChangelingModel.TRUE_MODEL, GlassStalker.MODEL_PATH, CollectorRow.STRANGER, CollectorRig.PATH]
	for id: String in ["deer", "fox", "wolf", "lynx", "hare", "hedgehog"]:
		out.append(String(AnimalRig.cfg(id).get("file", "")))
	for skin: String in ["creature_skin", "mauler_skin", "seeker_skin"]:
		for part: String in ["color", "normal", "rough"]:
			out.append("res://assets/textures/creatures/%s_%s.jpg" % [skin, part])
	for k in 4:
		out.append("res://assets/models/people/stranger_%d.jpg" % (k + 1))
	return out.filter(func(p: String) -> bool: return p != "" and ResourceLoader.exists(p))


static func is_ready(path: String) -> bool:
	return _keep.has(path)


func _ready() -> void:
	name = "ModelWarmup"
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.has_feature("web"):
		VehicleModel.release.call_deferred()
		set_process(false)
		return
	for p: String in paths():
		if not _keep.has(p):
			queue.append(p)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	if VehicleModel._hold:
		VehicleModel.release()
	if _busy != "":
		var st := ResourceLoader.load_threaded_get_status(_busy)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			_keep[_busy] = ResourceLoader.load_threaded_get(_busy)
		_busy = ""
		_t = PAUSE
		return
	if queue.is_empty():
		set_process(false)
		return
	var next: String = queue.pop_front()
	if ResourceLoader.load_threaded_request(next) == OK:
		_busy = next


## Beim Verlassen angefangenes Laden abholen, sonst bleibt es hängen.
func _exit_tree() -> void:
	if _busy != "":
		_keep[_busy] = ResourceLoader.load_threaded_get(_busy)
		_busy = ""
