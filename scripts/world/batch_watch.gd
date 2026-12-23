class_name BatchWatch
extends Node3D
## Unsichtbarer Aufpasser für StaticBatcher: hängt als internes Kind an einem Knoten, dessen Kleinteile zusammengefasst sind,
## und meldet sofort, wenn der Knoten bewegt, aus- oder eingeblendet wird (dann werden die Teile wieder einzeln gezeichnet).

var on_change: Callable


func _ready() -> void:
	set_notify_transform(true)


func _notification(what: int) -> void:
	if (what == NOTIFICATION_TRANSFORM_CHANGED or what == NOTIFICATION_VISIBILITY_CHANGED) and on_change.is_valid():
		on_change.call(get_parent())
