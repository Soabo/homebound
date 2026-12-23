class_name Generator
extends Interactable
## Benzin-Generator im Schuppen (GDD 7.4).
## E: starten/abstellen, R: Benzin aus einem Kanister nachfüllen.
## Das Modell baut die Hütte; dieser Knoten liefert Interaktion, Brummen und Statuslampe.

const FUEL_PER_CAN := 40.0

## Mittelpunkt des Generators am Boden (der Knoten selbst liegt im Ursprung der Hütte).
@export var anchor: Vector3 = Vector3.ZERO

var _hum: AudioStreamPlayer3D
var _led_mat: StandardMaterial3D
var _area: StaticBody3D


func _ready() -> void:
	_area = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.4, 0.9, 0.8)
	cs.shape = shape
	cs.position = anchor + Vector3(0, 0.45, 0)
	_area.add_child(cs)
	add_child(_area)
	_led_mat = BuildKit.emissive_mat(Color(0.2, 1.0, 0.3), 3.0)
	BuildKit.sphere(self, 0.03, anchor + Vector3(-0.3, 0.86, 0.33), _led_mat, Vector3.ONE, 6)
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = SoundBank.get_sound("generator")
	_hum.unit_size = 1.6
	_hum.max_distance = 28.0
	_hum.volume_db = -4.0
	_hum.position = anchor + Vector3(0, 0.5, 0)
	add_child(_hum)
	PowerManager.power_changed.connect(_on_power_changed)
	_update()


func get_prompt(_player: Node) -> String:
	Tasks.flag("generator_checked")
	var tank := "Tank %d%%, Zustand %d%%" % [int(PowerManager.fuel), int(Supplies.generator_condition)]
	if PowerManager.generator_running and not PowerManager.outage:
		return "[E] Generator abstellen  (%s)" % tank
	if PowerManager.fuse_needed():
		return "[E] Sicherung eindrehen – Strom vom Wasserrad  (höchstens %d Geräte, an: %d)" % [PowerManager.hydro_cap, PowerManager.consumers()]
	if PowerManager.outage:
		return "[E] Generator neu starten  (%s) – er ist ausgegangen!" % tank
	if PowerManager.hydro_on():
		tank += ", Wasserrad liefert"
	return "[E] Generator starten  (%s)" % tank


## Mit R: bei herausgeflogener Sicherung trotzdem der Generator (wer mehr Licht braucht), sonst nachtanken.
func get_secondary_prompt(_player: Node) -> String:
	if PowerManager.fuse_needed() and PowerManager.fuel > 0.0:
		return "[R] Generator starten"
	if PowerManager.fuel >= 99.0:
		return ""
	var cans := Inventory.count("fuel_can")
	if cans > 0:
		return "[R] Benzin nachfüllen  (%d Kanister)" % cans
	if Supplies.gasifier and Inventory.count("wood") > 0:
		return "[R] Holz in den Vergaser  (%d Holz)" % Inventory.count("wood")
	if Supplies.cell_adapter and Inventory.count("energy_cell") > 0:
		return "[R] Energiezelle einsetzen"
	return ""


func interact(_player: Node) -> void:
	if PowerManager.fuse_needed():
		PowerManager.reset_fuse()
		SoundBank.play_at(self, "switch", to_global(anchor + Vector3(0, 0.6, 0)), 0.0, 0.8)
		_update()
		return
	if PowerManager.generator_running and not PowerManager.outage:
		PowerManager.stop_generator()
	else:
		_start()
	_update()


func _start() -> void:
	if PowerManager.fuel > 0.0 and not Supplies.start_ok():
		SoundBank.play_at(self, "rattle", to_global(anchor + Vector3(0, 0.5, 0)), -4.0, 0.6)
		EventBus.notify("Der Motor orgelt, springt aber nicht an. Er braucht dringend Wartung.", 3.0)
		return
	if PowerManager.start_generator():
		Tasks.flag("generator_started")
		SoundBank.play_at(self, "bang", to_global(anchor + Vector3(0, 0.5, 0)), -8.0, 1.6)
		EventBus.noise_made.emit(to_global(anchor), 14.0)
	_update()


func secondary_interact(_player: Node) -> void:
	if PowerManager.fuse_needed() and PowerManager.fuel > 0.0:
		_start()
		return
	if PowerManager.fuel >= 99.0:
		return
	if Inventory.remove("fuel_can", 1):
		PowerManager.add_fuel(FUEL_PER_CAN)
		SoundBank.play_at(self, "pickup", to_global(anchor), -4.0, 0.5)
		EventBus.notify("Tank aufgefüllt: %d%%" % int(PowerManager.fuel), 2.0)
	elif Supplies.gasifier and Inventory.remove("wood", 1):
		PowerManager.add_fuel(Supplies.config.fuel_per_wood)
		SoundBank.play_at(self, "place", to_global(anchor), -4.0, 0.8)
		EventBus.notify("Holzgas: Tank %d%%" % int(PowerManager.fuel), 1.5)
		Tasks.flag("gasifier_used")
	elif Supplies.cell_adapter and Inventory.remove("energy_cell", 1):
		PowerManager.add_fuel(Supplies.config.fuel_per_cell)
		SoundBank.play_at(self, "signal", to_global(anchor), -6.0, 1.4)
		EventBus.notify("Die Zelle summt. Tank %d%% – und die Anzeige zittert seltsam." % int(PowerManager.fuel), 3.0)
		Tasks.flag("cell_used")


func _on_power_changed(_p: bool) -> void:
	_update()


func _process(_delta: float) -> void:
	var running := PowerManager.generator_on()
	if running != _hum.playing:
		_update()


func _update() -> void:
	var running := PowerManager.generator_on()
	if running and not _hum.playing:
		_hum.play()
	elif not running and _hum.playing:
		_hum.stop()
	_led_mat.albedo_color = Color(0.2, 1.0, 0.3) if running else Color(1.0, 0.15, 0.1)
	_led_mat.emission = _led_mat.albedo_color
	_led_mat.emission_energy_multiplier = 3.0 if running else 1.5
