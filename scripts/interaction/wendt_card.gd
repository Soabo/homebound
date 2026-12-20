class_name WendtCard
extends Interactable
## Speicherkarte aus Wendts Wildkamera (Christian 20.12.2026): klebt in einem Tütchen seitlich an seinem Meldekasten.
## E = ins Tablet stecken und ansehen. Die Bilder werden von hier aus aufgenommen (TrailCams.read_card), Texte/Motive:
## data/world/trail_cam.json „cards“.

var nr: int = 1


func _ready() -> void:
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.14, 0.16, 0.16)
	cs.shape = sh
	area.add_child(cs)
	add_child(area)
	# Tütchen mit Karte, Klebeband
	var bag := BuildKit.glass_mat().duplicate() as StandardMaterial3D
	bag.albedo_color = Color(0.8, 0.85, 0.85, 0.45)
	BuildKit.box(self, Vector3(0.006, 0.09, 0.07), Vector3.ZERO, bag, false)
	BuildKit.box(self, Vector3(0.008, 0.032, 0.024), Vector3(0, -0.015, 0), BuildKit.color_mat(Color(0.05, 0.08, 0.3), 0.4), false)
	BuildKit.box(self, Vector3(0.009, 0.02, 0.09), Vector3(0, 0.04, 0), BuildKit.color_mat(Color(0.55, 0.5, 0.36), 0.8), false)


func get_prompt(_p: Node) -> String:
	var t := TrailCams.current
	if t == null:
		return ""
	return "[E] Speicherkarte ansehen" if t.cards_read.has(nr) else "[E] Speicherkarte – ins Tablet stecken"


func interact(_p: Node) -> void:
	var t := TrailCams.current
	if t == null:
		return
	# Aufnahmeort: neben dem Pfosten, Blick über den Weg (Kasten schaut mit +z zum Weg)
	var root := get_parent() as Node3D
	t.read_card(nr, root.global_transform * Transform3D(Basis(), Vector3(0.3, 1.25, 0.25)))
