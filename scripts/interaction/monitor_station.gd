class_name MonitorStation
extends Interactable
## Der alte Röhrenmonitor am Schreibtisch: zeigt das aktive Kamerabild
## und öffnet mit E die Monitor-Ansicht (Umschalten mit A/D).
## Der Knoten liegt im Ursprung der Hütte; screen_center/screen_size in Hüttenkoordinaten.

@export var screen_center: Vector3 = Vector3.ZERO
@export var screen_size: Vector2 = Vector2(0.45, 0.3)
## Drehung des Bildschirms (Grad um y) und wo man sitzt / wohin man schaut – für einen zweiten Monitor (Büro)
@export var screen_rot_y: float = -90.0
## Neigung der Bildfläche nach hinten (Grad), passend zur flachen Bildröhre des Modells
@export var screen_tilt: float = 0.0
@export var chair_feet: Vector3 = Vector3(0.92, Cabin.FLOOR_Y, 3.62)
@export var face_dir: Vector3 = Vector3(1, 0, 0)

var _screen: MeshInstance3D
## Füße auf dem Stuhl vor dem Monitor (Hüttenkoordinaten), Blick zum Bildschirm (+x)
const CHAIR_FEET := Vector3(0.92, Cabin.FLOOR_Y, 3.62)
var _seated: bool = false
var _back: Vector3
var _mat: ShaderMaterial
var _black: StandardMaterial3D
var _snow: ShaderMaterial


func _ready() -> void:
	add_to_group("monitor_station")
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.5, 0.45, 0.7)
	cs.shape = shape
	cs.position = screen_center + Basis(Vector3.UP, deg_to_rad(screen_rot_y + 90.0)) * Vector3(0.2, 0, 0)
	body.add_child(cs)
	add_child(body)
	_screen = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = screen_size
	_screen.mesh = q
	_screen.position = screen_center
	_screen.rotation_degrees = Vector3(-screen_tilt, screen_rot_y, 0.0)
	add_child(_screen)
	_black = BuildKit.color_mat(Color(0.02, 0.03, 0.03), 0.1)
	_screen.material_override = _black


func _process(_delta: float) -> void:
	var sv := get_tree().get_first_node_in_group("surveillance") as Surveillance
	if sv == null:
		return
	if _mat == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = sv.viewport.get_texture()
		m.albedo_color = Color(0.75, 1.0, 0.75)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_screen.set_meta("feed", m)
		_mat = ShaderMaterial.new()
	# Christian 25.12.: ohne eingebaute Kamera schwarz-weißes Rauschen (vorher das Bild einer Kamera, die es gar nicht gibt)
	if not PowerManager.has_power():
		_screen.material_override = _black
	elif sv.installed(sv.active_index):
		_screen.material_override = _screen.get_meta("feed")
	else:
		if _snow == null:
			_snow = ShaderMaterial.new()
			_snow.shader = load("res://shaders/crt_static.gdshader")
		_screen.material_override = _snow


func get_prompt(_player: Node) -> String:
	if not PowerManager.has_power():
		return "Überwachungsmonitor – kein Strom"
	return "[E] Überwachungsmonitor ansehen"


func interact(_player: Node) -> void:
	if not PowerManager.has_power():
		EventBus.notify("Kein Strom. Der Generator steht im Schuppen.", 2.5)
		return
	var drops := AlienDrops.get_for(get_tree())
	if drops:
		drops.collect_footage()
	# Auf den Stuhl vor dem Monitor setzen, dann erst das Bild öffnen
	var p := _player as Player
	if p == null or _seated:
		get_tree().call_group("hud", "open_monitor")
		return
	_seated = true
	_back = p.global_position
	var tw := Seat.sit_down(self, p, chair_feet, face_dir, 1.15, false)
	tw.chain().tween_callback(func() -> void: get_tree().call_group("hud", "open_monitor"))


## Vom HUD beim Schließen des Monitors: wieder aufstehen.
func on_monitor_closed() -> void:
	if not _seated:
		return
	_seated = false
	var p := get_tree().get_first_node_in_group("player") as Player
	if p:
		p.input_locked = true
		p.set_physics_process(false)
		Seat.stand_up(self, p, _back)
