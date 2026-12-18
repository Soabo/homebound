class_name ResourceNode
extends Interactable
## Eine Stelle zum Sammeln (GDD 5.1/6.2): Holz hacken, Steine sammeln,
## Schrott vom Autowrack abmontieren … Braucht evtl. ein Werkzeug, dauert
## einen Moment und wächst über Nacht teilweise nach.
## Der Knoten kann im Ursprung des Erbauers liegen; anchor = Position der Stelle.

@export var item_id: String = "wood"
@export var per_action: int = 1
@export var amount: int = 5
@export var max_amount: int = 5
@export var regrow_per_day: int = 0
## Alle so viele Tage wieder ganz voll (0 = nie), z. B. Holzstapel am Schuppen jeden zweiten Tag
@export var refill_days: int = 0
@export var tool: String = ""
@export var action_label: String = "Sammeln"
@export var action_time: float = 1.2
@export var sound: String = "wood_crack"
@export var anchor: Vector3 = Vector3.ZERO
@export var collider_size: Vector3 = Vector3(1, 1, 1)
## Text, wenn nichts mehr zu holen ist (statt „leer“), z. B. „Unbrauchbar, die Scheite sind nass“
@export var empty_text: String = ""

var _busy: bool = false
## Stellen im großen Wald kommen und gehen mit ihrem Waldstück: ihr Stand liegt dann in Supplies.wild
## (Schlüssel wild_key) statt im Spielstand der Welt.
var wild_key: String = ""
## false = man kann hindurchlaufen (Steinhaufen am Bach), anvisieren geht trotzdem
var solid: bool = true


func _ready() -> void:
	add_to_group("persistent")
	var body: CollisionObject3D = StaticBody3D.new() if solid else Area3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = collider_size
	cs.shape = shape
	cs.position = anchor + Vector3(0, collider_size.y * 0.5, 0)
	body.add_child(cs)
	add_child(body)
	TimeManager.day_changed.connect(_on_day_changed)
	if wild_key != "":
		remove_from_group("persistent")
		amount = Supplies.wild_amount(wild_key, max_amount, regrow_per_day)
		return
	GameState.restore(self)


func _on_day_changed(day: int) -> void:
	if wild_key != "":
		amount = Supplies.wild_amount(wild_key, max_amount, regrow_per_day)
		return
	amount = mini(amount + regrow_per_day, max_amount)
	if refill_days > 0 and day % refill_days == 0:
		amount = max_amount


func get_prompt(_player: Node) -> String:
	if amount <= 0 and empty_text != "":
		return empty_text
	if amount <= 0:
		return "%s – leer%s" % [Inventory.display_name(item_id), "" if regrow_per_day <= 0 else " (wächst nach)"]
	if tool != "" and Inventory.count(tool) <= 0:
		return "%s – dafür brauchst du: %s" % [action_label, Inventory.display_name(tool)]
	if tool != "" and Inventory.equipped() != tool:
		var slot := Inventory.slot_of(tool)
		var how := ("Taste %d" % (slot + 1)) if slot >= 0 else "Inventar (Tab), auf einen Platz 1–9 ziehen"
		return "%s – %s in die Hand nehmen (%s)" % [action_label, Inventory.display_name(tool), how]
	if tool != "":
		return "[Linksklick / E] %s  (%s, noch %d)" % [action_label, Inventory.display_name(item_id), amount]
	return "[E] %s  (%s, noch %d)" % [action_label, Inventory.display_name(item_id), amount]


func interact(player: Node) -> void:
	if amount <= 0 and empty_text != "":
		return   # der Text steht schon am Fadenkreuz – nicht noch einmal unten (Christian 18.12.)
	if _busy or amount <= 0:
		return
	if tool != "" and Inventory.count(tool) <= 0:
		EventBus.notify("Dafür brauchst du: %s." % Inventory.display_name(tool), 2.5)
		return
	if tool != "" and Inventory.equipped() != tool:
		EventBus.notify("Nimm erst %s in die Hand." % Inventory.display_name(tool), 2.5)
		return
	_busy = true
	var p := player as Player
	if p:
		p.input_locked = true
	var with_tool := tool != "" and p != null and p.hands != null
	if with_tool:
		p.hands.working = true
	var steps := maxi(1, int(round(action_time / 0.6)))
	var step_time := action_time / steps
	for i in steps:
		if with_tool:
			# sichtbarer Hieb – der Klang kommt erst, wenn die Axt auftrifft
			p.hands.tool_swing(step_time * 0.95)
			await get_tree().create_timer(step_time * 0.48).timeout
		# mit Werkzeug ein Klang pro Hieb, ohne Werkzeug (Steine, Schrott …) nur einmal
		if with_tool or i == 0:
			SoundBank.play_at(self, sound, to_global(anchor) + Vector3(0, 0.5, 0), -4.0, randf_range(0.9, 1.1))
			EventBus.noise_made.emit(to_global(anchor), 10.0)
			# Späne, Splitter, Funken an der Stelle, auf die man schaut
			var hit := to_global(anchor) + Vector3(0, 0.5, 0)
			var nrm := Vector3.UP
			if p and p.has_method("aim_point"):
				var ap: Dictionary = p.aim_point()
				if not ap.is_empty():
					hit = ap["position"]
					nrm = ap["normal"]
			Fx.burst(get_tree().current_scene, hit, Fx.kind_for_item(item_id), nrm + Vector3(0, 0.6, 0), 1.0 if with_tool else 0.7)
		await get_tree().create_timer(step_time * (0.52 if with_tool else 1.0)).timeout
	if p and is_instance_valid(p):
		p.input_locked = false
		if p.hands:
			p.hands.working = false
	_busy = false
	var take := mini(1, amount)   # Christian 17.12.: immer nur eins pro Griff (per_action bleibt nur als Angabe)
	var got := Inventory.add(item_id, take)
	amount -= got
	if wild_key != "":
		Supplies.wild_store(wild_key, amount, max_amount)
	if got > 0:
		EventBus.notify("%s +%d" % [Inventory.display_name(item_id), got], 2.0)
	else:
		EventBus.notify("Mehr %s kannst du nicht tragen." % Inventory.display_name(item_id), 2.0)


func persist_key() -> String:
	return str(get_path())


func get_state() -> Dictionary:
	return {"amount": amount}


func set_state(s: Dictionary) -> void:
	amount = int(s.get("amount", amount))
