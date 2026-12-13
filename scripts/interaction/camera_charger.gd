class_name CameraCharger
extends Interactable
## Ladegerät für Stefanies alte Digitalkamera auf ihrem Schreibtisch (Christian 13.12.).
## Der Akku ist defekt (2–3 Fotos pro Ladung) und lädt nur hier: [E] Kamera hineinstecken / herausnehmen.
## Zum Spielstart steckt sie hier und lädt. Ladestand und Zustand liegen in PhotoCamera (Spielstand von Supplies).
## Werte: data/player/camera.tres (charge_hours, start_battery …).

const FIRST_TAKE := "Stefanies alte Kamera. Der Akku ist hinüber – reicht nur noch für zwei, drei Fotos. Laden geht nur hier am Ladegerät. Und der Speicher fasst auch nur noch zwölf Bilder."

var _cam_view: Node3D
var _led_mat: StandardMaterial3D
var _blink: float = 0.0


func _ready() -> void:
	add_to_group("camera_charger")
	var dark := BuildKit.color_mat(Color(0.08, 0.08, 0.09), 0.6, 0.1)
	# Ladeschale (flach, schwarz) mit Kabel zur Wand
	BuildKit.box(self, Vector3(0.12, 0.018, 0.085), Vector3(0, 0.009, 0), dark, false)
	BuildKit.box(self, Vector3(0.104, 0.006, 0.07), Vector3(0, 0.021, 0), BuildKit.color_mat(Color(0.14, 0.14, 0.15), 0.5, 0.2), false)
	HandKit.tube(self, PackedVector3Array([Vector3(0.06, 0.006, -0.02), Vector3(0.1, 0.005, -0.08), Vector3(0.085, 0.005, -0.2),
			Vector3(0.14, 0.005, -0.32), Vector3(0.155, 0.004, -0.43), Vector3(0.16, -0.06, -0.47), Vector3(0.16, -0.3, -0.48)]), 0.0038, dark, 6, Vector3.UP)
	_led_mat = BuildKit.emissive_mat(Color(1.0, 0.25, 0.1), 2.0)
	BuildKit.box(self, Vector3(0.008, 0.004, 0.003), Vector3(0.042, 0.012, 0.0435), _led_mat, false)
	# Die Kamera in der Schale (nur sichtbar, wenn sie steckt)
	_cam_view = HandItems.place(self, "digicam", Vector3(-0.004, 0.024, 0.0), 0.0, true)
	# Anvisierfläche
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.2, 0.1, 0.16)
	cs.shape = sh
	cs.position = Vector3(0, 0.05, 0)
	body.add_child(cs)
	add_child(body)
	_fix_duplicate.call_deferred()
	_refresh()


## Alte Spielstände/Tests: steckt sie angeblich hier, ist aber im Rucksack, dann gilt der Rucksack.
func _fix_duplicate() -> void:
	if PhotoCamera.docked and Inventory.count("digicam") > 0:
		PhotoCamera.undock()
	_refresh()


func _process(delta: float) -> void:
	_blink += delta
	_refresh()


func _refresh() -> void:
	if _cam_view:
		_cam_view.visible = PhotoCamera.docked
	if _led_mat == null:
		return
	if not PhotoCamera.docked:
		_led_mat.emission_energy_multiplier = 0.0
		_led_mat.albedo_color = Color(0.15, 0.1, 0.08)
	elif PhotoCamera.battery_now() >= 100.0:
		_led_mat.emission = Color(0.2, 1.0, 0.3)
		_led_mat.albedo_color = Color(0.2, 1.0, 0.3)
		_led_mat.emission_energy_multiplier = 2.0
	else:
		_led_mat.emission = Color(1.0, 0.3, 0.1)
		_led_mat.albedo_color = Color(1.0, 0.3, 0.1)
		_led_mat.emission_energy_multiplier = 2.0 if fmod(_blink, 1.2) < 0.7 else 0.3


func get_prompt(_p: Node) -> String:
	if PhotoCamera.docked:
		var state := "voll" if PhotoCamera.battery_now() >= 100.0 else "lädt"
		return "[E] Kamera nehmen  (Akku %s, %s)" % [PhotoCamera.battery_text(), state]
	if Inventory.count("digicam") > 0:
		return "[E] Kamera ans Ladegerät  (Akku %s)" % PhotoCamera.battery_text()
	return "Ladegerät der Kamera – leer"


func interact(_p: Node) -> void:
	if PhotoCamera.docked:
		if Inventory.add("digicam", 1) <= 0:
			EventBus.notify("Kein Platz für die Kamera.", 2.0)
			return
		PhotoCamera.undock()
		SoundBank.play_ui(self, "pickup", -6.0)
		if not Tasks.flags.has("camera_found"):
			Tasks.flag("camera_found")
			EventBus.notify(FIRST_TAKE, 6.0)
		else:
			EventBus.notify("Kamera: Akku %s · Speicher %s" % [PhotoCamera.battery_text(), PhotoCamera.storage_text()], 2.0)
	elif Inventory.count("digicam") > 0:
		if not Inventory.remove("digicam", 1):
			return
		PhotoCamera.dock()
		SoundBank.play_ui(self, "switch", -8.0, 1.1)
		var hours := (100.0 - PhotoCamera.battery_now()) / 100.0 * PhotoCamera.cfg().charge_hours
		EventBus.notify("Kamera lädt (Akku %s) – in etwa %s voll." % [PhotoCamera.battery_text(), _hours_text(hours)], 2.5)
	_refresh()


static func _hours_text(h: float) -> String:
	if h <= 0.05:
		return "sofort"
	var mins := int(round(h * 60.0))
	if mins < 60:
		return "%d Minuten" % mins
	return "%d Std. %02d Min." % [mins / 60, mins % 60]
