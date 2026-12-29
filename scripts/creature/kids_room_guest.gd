class_name KidsRoomGuest
extends Node3D
## Belagerungsnacht, Kinderzimmer (Christian 29.12.2026: „es sollte klar sein, dass die Spieluhrmusik Eindringlinge im Kinderzimmer
## vertreibt“): Etwas kommt durchs Fenster und kriecht zur Tür – so weit, wie der Druck der Aufgabe ist (`progress`). Spielt Bens
## Spieluhr (`flee`), kauert es sich zusammen und kriecht rückwärts wieder hinaus. Nur Aussehen und Geräusche, SiegeNight rechnet.

const PATH_POINTS := [Vector3(-8.45, Cabin.FLOOR_Y, -1.62), Vector3(-7.75, Cabin.FLOOR_Y, -1.6), Vector3(-7.0, Cabin.FLOOR_Y, -1.35), Vector3(-6.55, Cabin.FLOOR_Y, -0.8)]

var progress := 0.0
var flee := false
var _shown := 0.0
var _anim: AnimationPlayer
var _body: Node3D
var _step := 0.0
var _t := 0.0


func _ready() -> void:
	name = "KidsRoomGuest"
	_body = Node3D.new()
	_body.name = "Body"
	_body.scale = Vector3.ONE * 0.86
	add_child(_body)
	_anim = ScurrierModel.build(_body, ScurrierConfig.get_default()).get("anim") as AnimationPlayer
	if _anim:
		_anim.play("h/lurk")
	_place()


static func point(k: float) -> Vector3:
	var f := clampf(k, 0.0, 1.0) * (PATH_POINTS.size() - 1)
	var i := mini(int(f), PATH_POINTS.size() - 2)
	return (PATH_POINTS[i] as Vector3).lerp(PATH_POINTS[i + 1], f - i)


func _place() -> void:
	position = point(_shown)
	var d := point(_shown + 0.05) - point(_shown - 0.05)
	rotation.y = lerp_angle(rotation.y, atan2(d.x, d.z), 0.2 if _t > 0.0 else 1.0)


func _process(delta: float) -> void:
	_t += delta
	var before := _shown
	_shown = move_toward(_shown, progress, delta * (0.5 if flee else 0.12))
	_place()
	# kriecht in Rucken; vor der Musik zittert es am Boden
	var moved := absf(_shown - before) > 0.0001
	if _anim:
		_anim.speed_scale = 3.2 if flee else (1.5 if moved else 0.8)
	_body.position.x = sin(_t * 46.0) * 0.012 if flee else 0.0
	_body.scale.y = lerpf(_body.scale.y, 0.62 if flee else 0.86, clampf(delta * 6.0, 0.0, 1.0))
	if moved:
		_step -= delta
		if _step <= 0.0:
			_step = 0.16 if flee else randf_range(0.5, 0.9)
			if not SoundBank.play_rec(get_parent(), "scurrier_hand", global_position, -4.0, 14.0):
				SoundBank.play_at(get_parent(), "scratch", global_position, -9.0, 1.4)
