class_name WorkSpinner
extends Node3D
## Dreht sich, solange ein instand gesetzter Ort in Betrieb ist (PlaceWork): Windmesser am Rachel, Wasserrad an der Klause.
## Läuft weich an und aus.

var work_id: String = ""
var axis := Vector3.RIGHT
var speed: float = 1.0            ## rad/s bei vollem Lauf
var ramp: float = 2.5             ## Sekunden bis voll
var level: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	level = 1.0 if PlaceWork.running(work_id) else 0.0


func _process(delta: float) -> void:
	level = move_toward(level, 1.0 if PlaceWork.running(work_id) else 0.0, delta / ramp)
	if level <= 0.0:
		return
	_t += delta
	rotate_object_local(axis, speed * level * delta * (1.0 + 0.12 * sin(_t * 0.7)))
