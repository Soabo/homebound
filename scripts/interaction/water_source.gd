class_name WaterSource
extends Interactable
## Trinkstelle: Regentonne, Spüle oder Bach (GDD 6.1).
## E: direkt trinken. Liegt im Ursprung des Erbauers; anchor = Position.

@export var label: String = "Regentonne"
@export var anchor: Vector3 = Vector3.ZERO
@export var collider_size: Vector3 = Vector3(0.8, 1.0, 0.8)
@export var thirst_gain: float = 30.0
## Kann durch das Terraforming verunreinigt werden (Bach, Leitungswasser). Regenwasser bleibt sauber.
@export var contaminable: bool = false
## Leitungswasser ist sauber (Flasche = Trinkwasser), Regentonne/Bach geben Rohwasser zum Abkochen
@export var clean: bool = false
## Geräusch beim Trinken (Wasserhahn: echtes Rauschen)
@export var sound: String = "step_grass"


## Becken, in dem man das Wasser laufen sieht
var effect: SinkBasin

## false = man kann hindurchlaufen (z. B. Trinkstellen im Bach), anvisieren geht trotzdem
@export var solid: bool = true


func _ready() -> void:
	var body: CollisionObject3D = StaticBody3D.new() if solid else Area3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = collider_size
	cs.shape = shape
	cs.position = anchor + Vector3(0, collider_size.y * 0.5, 0)
	body.add_child(cs)
	add_child(body)


func _dirty() -> bool:
	return contaminable and WorldState.water_contaminated()


## Läuft hier gerade das Wasser von selbst (nächtliches Vorkommnis)? Dann dreht E es zu.
func running_ghost() -> Node3D:
	if not is_inside_tree():
		return null
	for g in get_tree().get_nodes_in_group("tap_ghost"):
		var n := g as Node3D
		if n and not n.is_queued_for_deletion() and n.global_position.distance_to(to_global(anchor)) < 1.5:
			return n
	return null


func get_prompt(_player: Node) -> String:
	if running_ghost():
		return "Das Wasser läuft  [E] zudrehen"
	if _dirty():
		var how := "mit Filter" if Inventory.count("water_filter") > 0 else "VERFÄRBT – ohne Filter gefährlich"
		return "[E] %s – trinken (%s)  (Durst %d%%)" % [label, how, int(Survival.thirst)]
	return "[E] %s – trinken  (Durst %d%%)" % [label, int(Survival.thirst)]


## [Rechtsklick] (oder R) Gießkanne füllen (wenn nicht voll), [R] eine leere Flasche abfüllen.
## Gießkanne zuerst, wenn sie leer ist (oder keine leere Flasche dabei); sonst Flaschen.
func _fill_can_first() -> bool:
	# nur mit der Gießkanne in der Hand (Christian)
	return Inventory.equipped() == "watering_can" and Supplies.can_water < Supplies.config.watering_can_charges


func get_secondary_prompt(_player: Node) -> String:
	if _fill_can_first():
		return "[Rechtsklick] Gießkanne füllen"
	var n := Inventory.count("bottle_empty")
	if n > 0:
		return "[R] Flasche füllen (%d leer)" % n
	return ""


func secondary_interact(_player: Node) -> void:
	if _fill_can_first():
		Supplies.fill_can(_dirty())
		_splash()
		# die Hand taucht die Kanne ins Wasser
		var pl := _player as Player
		if pl and pl.hands:
			pl.hands.start_fill()
		EventBus.notify("Gießkanne gefüllt.", 1.5)
		return
	if Inventory.count("bottle_empty") <= 0:
		return
	var what := "water" if clean else "water_raw"
	if _dirty():
		what = "water_raw" if Inventory.count("water_filter") > 0 else "water_tainted"
	if Inventory.count("comb_filter") > 0:
		what = "water"  # Wabenfilter (Forschung): alles wird trinkbar
	# Erst prüfen, ob die volle Flasche noch Platz hat – sonst wäre die leere Flasche einfach weg.
	if Inventory.count(what) >= int(DataDB.item(what).get("stack", 99)):
		EventBus.notify("Mehr %s kannst du nicht tragen." % Inventory.display_name(what), 2.0)
		return
	Inventory.remove("bottle_empty", 1)
	Inventory.add(what, 1)
	_splash()
	EventBus.notify("%s abgefüllt." % Inventory.display_name(what), 2.0)
	Tasks.flag("filled_bottle")


func interact(player: Node) -> void:
	var ghost := running_ghost()
	if ghost:
		ghost.call("interact", player)
		return
	if _dirty() and Inventory.count("water_filter") <= 0 and Inventory.count("comb_filter") <= 0:
		# verunreinigt: löscht nur halb den Durst und schadet
		Survival.apply({"thirst": thirst_gain * 0.5})
		var p := player as Player
		if p:
			p.health = maxf(p.health - 12.0, 1.0)
			EventBus.player_hurt.emit(12.0)
		EventBus.notify("Das Wasser schmeckt metallisch und brennt im Hals. Bau dir einen Wasserfilter (Werkbank).", 4.0)
		_splash()
		return
	Survival.apply({"thirst": thirst_gain})
	_splash()


func _splash() -> void:
	if effect:
		effect.run(3.2, _dirty())
	HandGrime.wash()
	if IceWorld.current:
		IceWorld.current.fetch_at(to_global(anchor))   # am Bach: erst das Randeis durchstoßen
	if sound == "step_grass":
		SoundBank.play_at(self, "step_grass", to_global(anchor) + Vector3(0, 0.5, 0), -6.0, 1.6)
	else:
		SoundBank.play_at(self, sound, to_global(anchor) + Vector3(0, 0.3, 0), 0.0)
