class_name PlaceHeat
extends Node3D
## Wärmt einen ganzen Raum (Shelter), solange der Ort in Betrieb ist – z. B. die Gaststube im Rasthaus mit Notstrom.

var work_id: String = ""
var strength: float = 0.45


func _ready() -> void:
	add_to_group("heat_source")


func heat_at(pos: Vector3) -> float:
	return strength if PlaceWork.running(work_id) and Shelter.id_at(pos) == work_id else 0.0


func hours_left() -> float:
	return 24.0 if PlaceWork.running(work_id) else 0.0
