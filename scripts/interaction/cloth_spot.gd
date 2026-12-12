class_name ClothSpot
extends Interactable
## Stoff im Haus, den man zerreißen kann (Christian 12.12.): Vorhänge, Kinderbettwäsche. Eine oder mehrere
## Anvisier-Flächen (areas: [Vector3 Mitte, Vector3 Größe] in lokalen Koordinaten). Danach verschwinden hide_nodes.
## Inhalte und Texte: data/house/house.json „cloth_sources“, Logik: Cloth.harvest.

var source: String = ""
var areas: Array = []
var hide_nodes: Array[Node3D] = []


func _ready() -> void:
	for a: Array in areas:
		var area := Area3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = a[1]
		cs.shape = sh
		cs.position = a[0]
		area.add_child(cs)
		add_child(area)
	Supplies.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var gone := Cloth.taken(source)
	for n in hide_nodes:
		if is_instance_valid(n):
			n.visible = not gone
	for c in get_children():
		if c is Area3D:
			for s in c.get_children():
				(s as CollisionShape3D).set_deferred("disabled", gone)


func get_prompt(_p: Node) -> String:
	var s := Cloth.source(source)
	if Cloth.taken(source):
		return ""
	return "%s  %s" % [String(s.get("label", "")), Cloth.source_prompt(source)]


func interact(_p: Node) -> void:
	Cloth.harvest(get_tree(), source)
