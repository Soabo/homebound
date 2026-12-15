class_name EscapeTruck
extends Interactable
## Christians eigenes Auto (Opel Insignia Kombi, seit 15.12.; vorher ein Pickup) auf dem Hof (Ende »Flucht«, Story-Bibel). Steht seit dem Umzug: Batterie tot, Keilriemen
## gerissen, Tank leer. Mit Autoteilen, Batterie und Benzin (endings.json truck.needs) reparieren, dann wegfahren –
## das ist ein Ende (Abfrage vorher). Gespeichert: repariert ja/nein.

var repaired: bool = false

const HOME := Vector3(6.5, 0.0, 13.6)
const MODEL := "opel_insignia"


func _ready() -> void:
	name = "EscapeTruck"
	add_to_group("persistent")
	add_to_group("escape_truck")
	_build()
	GameState.restore(self)
	_update_visuals()


func _build() -> void:
	# Christians Opel Insignia als echtes Modell (15.12.2026, ersetzt den Pickup); Front zeigt nach +z (zur Zufahrt)
	VehicleModel.build(self, MODEL)
	var sz := VehicleModel.size(MODEL)
	BuildKit.collider_box(self, Vector3(sz.x * 0.85, sz.y * 0.95, sz.z * 0.97), Vector3(0, sz.y * 0.475, 0))
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.4, 2.2, 5.5)
	cs.shape = shape
	cs.position = Vector3(0, 1.1, 0)
	area.add_child(cs)
	add_child(area)


func _update_visuals() -> void:
	pass   # das Modell sieht kaputt und repariert gleich aus; den Zustand nennt der Hinweis


func needs() -> Dictionary:
	return (Story.endings_data().get("truck", {}).get("needs", {}) as Dictionary)


func get_prompt(_player: Node) -> String:
	if repaired:
		return "[E] Einsteigen und wegfahren"
	var parts: PackedStringArray = []
	var n := needs()
	for id: String in n:
		parts.append("%s %d/%d" % [Inventory.display_name(id), Inventory.count(id), int(n[id])])
	return "[E] Auto reparieren   (braucht: %s)" % ", ".join(parts)


func interact(_player: Node) -> void:
	if not repaired:
		var n := needs()
		if not Inventory.has_all(n):
			EventBus.notify(String(Story.endings_data().get("truck", {}).get("text", "")), 6.0)
			return
		for id: String in n:
			Inventory.remove(id, int(n[id]))
		repaired = true
		Tasks.flag("truck_repaired")
		SoundBank.hammer_series(self, global_position + Vector3(0, 1.0, 1.8), 4)
		EventBus.notify("Neue Batterie, Keilriemen geflickt, Reifen gewechselt, zwei Kanister im Tank. Er würde fahren.", 6.0)
		_update_visuals()
		return
	ChoiceDialog.open(get_tree(), "Wegfahren?",
			"Die Hütte, der Brunnen, alles, was ich über Stefanie herausgefunden habe, bleibt hier.\n" + String(Story.endings_data().get("confirm", "")),
			[{"id": "yes", "label": "Ja – losfahren und nicht zurückschauen", "ok": true}], _confirmed)


func _confirmed(id: String) -> void:
	if id == "yes":
		Story.start_ending("flucht")


func persist_key() -> String:
	return "EscapeTruck"


func get_state() -> Dictionary:
	return {"repaired": repaired}


func set_state(s: Dictionary) -> void:
	repaired = bool(s.get("repaired", false))
	_update_visuals()
