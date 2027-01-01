class_name RoomDoor
extends Door
## Schlafzimmertür: der letzte Raum (Christian 01.01.2027: „Mach 3“). Steht sonst offen wie eh und je. Zu = man wird nicht gesehen,
## abgeschlossen = sie muss sie einschlagen, dazu die Kommode davor (PushDresser) = es dauert viel länger. Das Fenster gehört auch
## zum Zimmer: Steht es offen, kommt sie dort herum. Verhalten: Creature (In.DOOR), Werte: creature.tres „Letzter Raum“.

const ROOM := Rect2(-6.0, -4.5, 5.0, 3.5)   ## x -6 .. -1, z -4.5 .. -1
const DOORWAY := Vector3(-2.5, 0.45, -1.0)

static var current: RoomDoor

var dresser: PushDresser


static func in_room(p: Vector3) -> bool:
	return ROOM.has_point(Vector2(p.x, p.z)) and absf(p.y - Cabin.FLOOR_Y) < 1.6


## Liegt die geschlossene Tür zwischen den beiden Punkten?
static func between(a: Vector3, b: Vector3) -> bool:
	return is_instance_valid(current) and current.shut() and in_room(a) != in_room(b)


## Sitzt jemand hinter zugesperrter oder zugestellter Tür? Dann spaziert nichts einfach ins Zimmer.
static func shields(p: Vector3) -> bool:
	return is_instance_valid(current) and in_room(p) and current.shut() and (current.is_locked or current.braced())


func _ready() -> void:
	super()
	current = self
	lockable = true
	max_health = CreatureConfig.get_default().room_door_health
	health = max_health
	add_to_group("persistent")
	set_open(true, true)
	GameState.restore(self)


func _exit_tree() -> void:
	if current == self:
		current = null


func shut() -> bool:
	return not is_open and not is_broken()


func braced() -> bool:
	return is_instance_valid(dresser) and dresser.braces()


func is_broken() -> bool:
	return health <= 0.0


## Wo sie davorsteht: vom Flur aus oder (kam sie durchs Schlafzimmerfenster) von innen
static func front_of(from_room: bool) -> Vector3:
	return Vector3(DOORWAY.x, Cabin.FLOOR_Y, -1.62 if from_room else -0.42)


func get_prompt(p: Node) -> String:
	if is_broken():
		return "%s – aufgebrochen! (Bretter in die Hand nehmen)" % door_name
	if not is_open and braced():
		return "%s – die Kommode steht davor" % door_name
	if health < max_health * 0.99 and not is_locked:
		return super(p) + "  – beschädigt %d %%" % int(health / max_health * 100.0)
	return super(p)


func interact(p: Node) -> void:
	if not is_broken() and is_instance_valid(dresser) and dresser.blocks_door():
		EventBus.notify("Die Kommode steht im Weg.", 1.5)
		return
	super(p)


func get_secondary_prompt(p: Node) -> String:
	return "" if is_broken() else super(p)


func secondary_interact(p: Node) -> void:
	if not is_broken():
		super(p)


func board_prompt() -> String:
	if health < max_health * 0.99:
		var cost := board_cost()
		return "Tür auf 100 %% reparieren  (%d Bretter + %d Nägel – du hast %d / %d)" % [cost.x, cost.y, Inventory.count("planks"), Inventory.count("nails")]
	return ""


func board_up() -> bool:
	# geflickt wird sie auch im Offenen, zufallen soll sie dabei nur, wenn nichts im Weg steht
	var was := is_open
	var ok := super()
	if ok and was:
		set_open(true, true)
	return ok


## Ein Schlag gegen die Tür. Gibt true zurück, wenn sie danach offen ist.
func room_hit(damage: float, from_room: bool) -> bool:
	var at := global_position + Vector3(width * 0.5, 1.2, 0)
	var held := braced() and not from_room
	if not is_locked and not held:
		SoundBank.play_at(self, "door_open", at, 2.0, 0.85)
		set_open(true, true)
		return true
	var cfg := CreatureConfig.get_default()
	if held:
		damage *= cfg.room_brace_factor
		dresser.shove(cfg.room_shove_held if dresser.leaning() else cfg.room_shove)
	health = maxf(health - damage, 0.0)
	SoundBank.play_at(self, "knock", at, 3.0, randf_range(0.7, 0.9))
	EventBus.noise_made.emit(at, 12.0)
	_shiver()
	if health > 0.0:
		if health < max_health * 0.5:
			SoundBank.play_at(self, "wood_crack", at, 0.0, randf_range(0.85, 1.05))
		return false
	SoundBank.play_at(self, "door_break", at, 4.0)
	is_locked = false
	if is_instance_valid(dresser) and dresser.blocks_door():
		dresser.slide_to(0.0, 0.5)   # mitsamt der Kommode aufgestoßen
	set_open(true, true)
	return true


func _shiver() -> void:
	if is_open or _hinge == null:
		return
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_hinge, "rotation:y", deg_to_rad(1.6) * open_sign, 0.05)
	_tween.tween_property(_hinge, "rotation:y", 0.0, 0.16)
