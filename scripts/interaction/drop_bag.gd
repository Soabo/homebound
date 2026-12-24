class_name DropBag
extends Interactable
## Abgelegtes Bündel (Christian 24.12.2026: „Wenn man etwas ablegt … soll am Boden ein Paket sein, was man dann aufnehmen kann“).
## Ein zugeschnürtes Tuch mit allem, was man hier abgelegt hat. E nimmt alles wieder mit (was nicht mehr passt, bleibt drin).
## Verwaltet und gespeichert von DropBags; wer dicht neben einem Bündel ablegt, legt es dort dazu.

var items: Dictionary = {}
var number: int = 0


func _ready() -> void:
	var look := Node3D.new()
	look.name = "Look"
	add_child(look)
	var cloth := BuildKit.tex_mat("fabric", 0.35, Color(0.95, 0.86, 0.62))
	var rope := BuildKit.color_mat(Color(0.42, 0.33, 0.2), 0.9)
	# prall unten, oben zusammengerafft und mit Strick gebunden, vier Zipfel stehen ab
	var profile := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.235, 0.05), Vector2(0.245, 0.11), Vector2(0.21, 0.18),
			Vector2(0.13, 0.235), Vector2(0.06, 0.265), Vector2(0.045, 0.285), Vector2(0.0, 0.29)])
	BuildKit.lathe(look, profile, Vector3.ZERO, cloth, 14)
	BuildKit.cylinder(look, 0.056, 0.022, Vector3(0, 0.272, 0), rope, false, Vector3(4, 0, 6), -1.0, 10)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		BuildKit.box(look, Vector3(0.035, 0.012, 0.12), Vector3(cos(a) * 0.05, 0.315, sin(a) * 0.05), cloth, false,
				Vector3(-38.0 + k * 5.0, -rad_to_deg(a) + 90.0, 0))
	BuildKit.box(look, Vector3(0.012, 0.012, 0.16), Vector3(0.06, 0.25, 0.05), rope, false, Vector3(48, 35, 0))
	look.rotation_degrees.y = fposmod(position.x * 97.0 + position.z * 53.0, 360.0)
	# Bereich statt festem Körper: man kann es anschauen und aufheben, aber es steht in Tür oder Zelt niemandem im Weg
	var area := Area3D.new()
	area.monitoring = false
	area.position = Vector3(0, 0.17, 0)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.46, 0.34, 0.46)
	cs.shape = shape
	area.add_child(cs)
	add_child(area)


func count() -> int:
	var n := 0
	for id: String in items:
		n += int(items[id])
	return n


func weight() -> float:
	var w := 0.0
	for id: String in items:
		w += Inventory.weight_of(id) * int(items[id])
	return w


func summary() -> String:
	var parts: PackedStringArray = []
	for id: String in items:
		if parts.size() == 4 and items.size() > 5:
			parts.append("und %d weitere" % (items.size() - 4))
			break
		parts.append("%d× %s" % [int(items[id]), Inventory.display_name(id)])
	return ", ".join(parts)


func get_prompt(_player: Node) -> String:
	return ("[E] Bündel aufnehmen  (%s – %.1f kg)" % [summary(), weight()]).replace(".", ",")


func interact(_player: Node) -> void:
	take_all()


## Alles in den Rucksack. Was wegen der Stapelgröße nicht passt, bleibt im Bündel liegen.
func take_all() -> int:
	var got := 0
	for id: String in items.keys():
		var n := Inventory.add(id, int(items[id]))
		got += n
		items[id] = int(items[id]) - n
		if int(items[id]) <= 0:
			items.erase(id)
	if got > 0:
		SoundBank.play_at(get_parent(), "backpack", global_position, 0.0)
		HandGrime.touch("item")
	if items.is_empty():
		queue_free()
	else:
		EventBus.notify("Mehr passt nicht in den Rucksack. Im Bündel bleibt: %s." % summary(), 3.5)
	return got
