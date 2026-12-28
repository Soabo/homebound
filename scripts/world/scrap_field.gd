class_name ScrapField
extends Node3D
## Metall-Fundstellen im Wald (Versorgungs-Manager: Supplies.scrap_spots).
## Alte Auspuffe, Motorblöcke, Silo-Teile, Traktorteile, Ölfässer – einmal mit der Blechschere abbauen,
## dann verschwinden sie. Neue tauchen jeden Tag zufällig auf, rund um das Autowrack häufiger.

var _nodes: Dictionary = {}   ## Fundstellen-ID -> Knoten


func _ready() -> void:
	name = "ScrapField"
	add_to_group("scrap_field")
	Supplies.changed.connect(sync)
	sync()


## Knoten an die Liste im Versorgungs-Manager angleichen.
func sync() -> void:
	var ids := {}
	for s: Dictionary in Supplies.scrap_spots:
		ids[int(s["id"])] = s
	for id: int in _nodes.keys():
		if not ids.has(id):
			(_nodes[id] as Node).queue_free()
			_nodes.erase(id)
	for id: int in ids:
		if not _nodes.has(id):
			_nodes[id] = _make(ids[id])


## Nicht in einem Felsen (Christian 27.12.: der Motorblock steckte in einem): kleinste Verschiebung zu einer freien Stelle.
## Der Ort im Spielstand bleibt, das Ergebnis ist bei jedem Laden gleich.
static func _free_of_rocks(p: Vector3) -> Vector3:
	for ring in 7:
		for k in (1 if ring == 0 else 10):
			var a := TAU * float(k) / 10.0
			var q := p + Vector3(cos(a), 0, sin(a)) * float(ring) * 0.6
			if not Forest.near_rock(q.x, q.z, 0.85) and not Forest.on_trail(q.x, q.z, 0.3):
				q.y = Terrain.height_at(q.x, q.z)
				return q
	p.y = Terrain.height_at(p.x, p.z)
	return p


func _make(s: Dictionary) -> Node3D:
	var spot := ScrapSpot.new()
	spot.spot_id = int(s["id"])
	spot.kind = String(s["kind"])
	spot.name = "ScrapSpot_%d" % spot.spot_id
	var p := Vector3(float(s["x"]), 0, float(s["z"]))
	p = _free_of_rocks(p)
	# folgt dem Hang, statt waagerecht halb in der Luft zu hängen
	var seat := Terrain.seat(p.x, p.z, 0.45)
	spot.transform = Transform3D(seat.basis * Basis(Vector3.UP, float(s.get("yaw", 0.0))), seat.origin)
	add_child(spot)
	PlaceKit.limit_visibility(spot, 260.0, 900.0, 0.6)   # Bildrate 17.12.: Kleinteile nur aus der Nähe
	return spot
