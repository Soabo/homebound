class_name WallClock
extends Node3D
## Wanduhr in der Stube: zeigt seit 01.01.2027 die echte Spielzeit, der Sekundenzeiger tickt.
## `backwards` = Zweifel (UneaseMore „clock_back“): Sie läuft rückwärts, bis man wieder wegsieht.

static var current: WallClock

var backwards: bool = false:
	set(v):
		if v and not backwards:
			_from = TimeManager.hour
			_back = 0.0
		backwards = v
var _from: float = 0.0
var _back: float = 0.0
var _h: Node3D
var _m: Node3D
var _s: Node3D
var _t: float = 0.0


func _ready() -> void:
	name = "WallClock"
	current = self
	var wood := Look.photo_mat(BuildKit.tex_mat("planks_h", 1.0), "furn_fine", 0.6, Color(0.5, 0.38, 0.28))
	var ink := BuildKit.color_mat(Color(0.05, 0.05, 0.05), 0.6)
	BuildKit.cylinder(self, 0.17, 0.04, Vector3.ZERO, wood, false, Vector3(90, 0, 0), -1.0, 28)
	BuildKit.cylinder(self, 0.142, 0.01, Vector3(0, 0, -0.018), BuildKit.color_mat(Color(0.86, 0.83, 0.74), 0.8), false, Vector3(90, 0, 0), -1.0, 28)
	for k in 12:
		var a := TAU * k / 12.0
		var big := k % 3 == 0
		BuildKit.box(self, Vector3(0.007 if big else 0.004, 0.022 if big else 0.012, 0.002), Vector3(-sin(a), cos(a), 0) * 0.122 + Vector3(0, 0, -0.0235), ink, false, Vector3(0, 0, rad_to_deg(a)))
	_h = _hand("Hour", 0.011, 0.07, -0.026, ink)
	_m = _hand("Minute", 0.007, 0.108, -0.029, ink)
	_s = _hand("Second", 0.003, 0.112, -0.032, BuildKit.color_mat(Color(0.5, 0.06, 0.05), 0.5))
	BuildKit.cylinder(self, 0.008, 0.02, Vector3(0, 0, -0.026), ink, false, Vector3(90, 0, 0), -1.0, 10)
	_show(TimeManager.hour, 0.0)


func _exit_tree() -> void:
	if current == self:
		current = null


func _hand(n: String, w: float, l: float, z: float, m: Material) -> Node3D:
	var p := Node3D.new()
	p.name = n
	p.position.z = z
	add_child(p)
	BuildKit.box(p, Vector3(w, l, 0.002), Vector3(0, l * 0.5 - 0.014, 0), m, false).name = "Blade"
	return p


func shown_hour() -> float:
	return _from - _back if backwards else TimeManager.hour


func _process(delta: float) -> void:
	_t += delta
	if backwards:
		_back += delta * 0.035   # gut zwei Minuten je Sekunde: man muss schon hinsehen
	_show(shown_hour(), floorf(_t) * (-1.0 if backwards else 1.0))


## Uhrzeigersinn für jemanden, der vor der Wand steht (Zifferblatt schaut nach -z)
func _show(hour: float, sec: float) -> void:
	_h.rotation.z = TAU * fposmod(hour, 12.0) / 12.0
	_m.rotation.z = TAU * fposmod(hour, 1.0)
	_s.rotation.z = TAU * fposmod(sec, 60.0) / 60.0
