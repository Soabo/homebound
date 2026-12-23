class_name StuffedWolpertinger
extends Node3D
## Ausgestopfter Wolpertinger auf einem Wandbrett mit Messingschild (Rasthaus Waldblick, über der Schank; Christian 23.12.2026).
## Ursprung = Mitte der Wand auf Bretthöhe, +z zeigt in den Raum. Wohin er schaut, bestimmt `OddGuests`.

var pose: int = 0
var _beast: Node3D


func _ready() -> void:
	add_to_group("stuffed_wolpertinger")
	var wood := PlaceKit.mat("cabinet")
	BuildKit.box(self, Vector3(0.62, 0.035, 0.44), Vector3(0, -0.0175, 0.22), wood, false)
	for s: float in [-0.22, 0.22]:
		BuildKit.box(self, Vector3(0.03, 0.16, 0.05), Vector3(s, -0.11, 0.03), wood, false)
		BuildKit.box(self, Vector3(0.03, 0.05, 0.26), Vector3(s, -0.055, 0.15), wood, false)
	# ovaler Sockel mit Moos, wie beim Präparator
	BuildKit.cylinder(self, 0.21, 0.03, Vector3(0, 0.015, 0.22), PlaceDetail.col(Color(0.24, 0.15, 0.09), 0.5), false, Vector3.ZERO, 0.2, 20)
	BuildKit.cylinder(self, 0.18, 0.012, Vector3(0, 0.035, 0.22), PlaceDetail.col(Color(0.2, 0.25, 0.12), 1.0), false, Vector3.ZERO, 0.16, 16)
	PlaceDetail.sign(self, "WOLPERTINGER\nerlegt am Rachel, 1931", Vector3(0, -0.02, 0.45), Vector2(0.36, 0.1), 0.0,
		Color(0.62, 0.5, 0.24), Color(0.12, 0.09, 0.05), 62)
	_beast = Node3D.new()
	_beast.name = "Beast"
	_beast.position = Vector3(0, 0.035, 0.22)
	add_child(_beast)
	VehicleModel.build(_beast, "wolpertinger", false)
	Unease.ghostify(_beast)
	show_pose(OddGuests.current.pose if OddGuests.current else 0)


func show_pose(p: int) -> void:
	pose = p
	if _beast == null:
		return
	_beast.visible = p != 3
	_beast.rotation.y = [0.35, -0.75, 1.15, 0.0][p]
