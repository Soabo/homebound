class_name FenceHole
extends Interactable
## Herausgebrochenes Feld im Gartenzaun: Stangen im Gras, mit Brettern in der Hand wieder zu schließen (Christian 31.12.2026).
## Ein Loch ist mehr als hässlich: Was in den Hof will, nimmt es, statt laut über die Stangen zu steigen (Garden.crossing).

var garden: Garden
var seg: Node3D


func _ready() -> void:
	var c: Vector3 = seg.get_meta("center")
	var along_x: bool = seg.get_meta("along_x", true)
	position = Vector3(c.x, Terrain.height_at(c.x, c.z), c.z)
	rotation.y = 0.0 if along_x else PI * 0.5
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(String(seg.name))
	# die Stangen liegen davor oder dahinter, eine hängt noch am Pfosten
	for k in 2:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		_rail(Vector3(rng.randf_range(-0.3, 0.3), 0.05, side * (0.6 + k * 0.5)), 1.5 + k * 0.5, Vector3(90, 90.0 + rng.randf_range(-35, 35), 0))
	_rail(Vector3(1.02, 0.3, 0.12), 0.9, Vector3(52, 70, 0))
	for k in 6:
		var p := _at(Vector3(rng.randf_range(-1.1, 1.1), 0.02, rng.randf_range(-0.5, 0.5)))
		BuildKit.box(self, Vector3(0.18, 0.02, 0.04), p, garden.m_rail, false, Vector3(0, rng.randf() * 180.0, 0))
	# zum Anschauen
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.3, 1.1, 0.35)
	cs.shape = sh
	cs.position = Vector3(0, 0.55, 0)
	area.add_child(cs)
	add_child(area)


func _at(p: Vector3) -> Vector3:
	var w := position + basis * p
	return Vector3(p.x, Terrain.height_at(w.x, w.z) - position.y + p.y, p.z)


func _rail(p: Vector3, length: float, rot: Vector3) -> void:
	BuildKit.cylinder(self, 0.05, length, _at(p), garden.m_rail, false, rot, -1.0, 6)


func get_prompt(_player: Node) -> String:
	return "Gartenzaun – ein Feld ist herausgebrochen"


func cost() -> Vector2i:
	var c: Dictionary = HouseGuard.data().get("fence", {})
	return Vector2i(int(c.get("repair_planks", 1)), int(c.get("repair_nails", 2)))


## Bretter in der Hand + Linksklick (BuildController), wie an Fenster und Haustür
func board_prompt() -> String:
	var c := cost()
	return "Zaunfeld ausbessern  (%d Bretter + %d Nägel – du hast %d / %d)" % [c.x, c.y, Inventory.count("planks"), Inventory.count("nails")]


func board_up() -> bool:
	var c := cost()
	if not Inventory.remove_all({"planks": c.x, "nails": c.y}):
		EventBus.notify("Du brauchst %d Bretter und %d Nägel. Nägel gibt es an der Werkbank." % [c.x, c.y], 3.0)
		return false
	SoundBank.hammer_series(get_parent(), global_position + Vector3(0, 0.7, 0), 3)
	EventBus.noise_made.emit(global_position, 12.0)
	garden.mend(String(seg.name))
	return true
