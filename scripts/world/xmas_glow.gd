class_name XmasGlow
extends Node3D
## Weihnachtslichter an fremden Orten (Christian 20.12.2026): Wer sie anzündet, sieht man nie.
## kind "advent": vier Kerzen in einer Reihe (Waldkapelle) – an jedem Adventssonntag brennt eine mehr.
## kind "star": Papierstern im Fenster/an der Wand (Imkerei) – leuchtet, bis das Tal zu weit verwandelt ist.
## kind "grave": rotes Grablicht (an den Marterln) – brennt im Advent, bis das Tal zu weit verwandelt ist; das Glas steht immer da.
## Werte: data/xmas/xmas.json „valley“. Wechselt nur, wenn der Spieler weit weg ist (nie vor seinen Augen).

var kind: String = "advent"
var until_stage: int = 4
var _vis: Node3D
var _shown: String = ""
var _check: float = 1.0


static func add(parent: Node3D, kind_: String, pos: Vector3, until_stage_: int, yaw: float = 0.0) -> XmasGlow:
	var g := XmasGlow.new()
	g.kind = kind_
	g.until_stage = until_stage_
	g.name = "XmasGlow_" + kind_
	g.position = pos
	g.rotation_degrees.y = yaw
	parent.add_child(g)
	return g


func _ready() -> void:
	_apply()


## Was jetzt zu sehen wäre (als Text, damit man Wechsel erkennt).
func wanted() -> String:
	var v: Dictionary = Xmas.data().get("valley", {})
	if TimeManager.day < int(v.get("from_day", 12)):
		return "none" if kind != "grave" else "grave_off"
	var on := WorldState.stage() < until_stage
	if kind == "advent":
		return "advent_%d" % (Xmas.advent_count() if on else 0)
	if kind == "grave":
		return "grave_on" if on else "grave_off"
	return "star_on" if on else "star_off"


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = 5.0
	if wanted() == _shown:
		return
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null or pl.global_position.distance_to(global_position) > 45.0:
		_apply()


func _apply() -> void:
	_shown = wanted()
	if _vis:
		_vis.queue_free()
	_vis = Node3D.new()
	add_child(_vis)
	if kind == "grave":
		# rotes Glas mit Blechdeckel; im Advent brennt es
		var lit := _shown == "grave_on"
		var glass := BuildKit.emissive_mat(Color(0.9, 0.12, 0.06), 1.8) if lit else BuildKit.color_mat(Color(0.45, 0.05, 0.04), 0.3)
		BuildKit.cylinder(_vis, 0.045, 0.13, Vector3(0, 0.065, 0), glass, false, Vector3.ZERO, -1.0, 8)
		BuildKit.cylinder(_vis, 0.05, 0.02, Vector3(0, 0.14, 0), BuildKit.color_mat(Color(0.5, 0.42, 0.2), 0.4, 0.7), false, Vector3.ZERO, 0.03, 8)
		if lit:
			var gl := OmniLight3D.new()
			gl.light_color = Color(1.0, 0.25, 0.12)
			gl.light_energy = 0.45
			gl.omni_range = 3.5
			gl.shadow_enabled = false
			gl.position = Vector3(0, 0.2, 0.05)
			_vis.add_child(gl)
		return
	if _shown == "none":
		return
	if kind == "advent":
		var lit := int(_shown.get_slice("_", 1))
		for i in 4:
			var p := Vector3(-0.21 + i * 0.14, 0, 0)
			var h := 0.2 - 0.03 * float(maxi(lit - i, 0))
			BuildKit.cylinder(_vis, 0.016, h, p + Vector3(0, h * 0.5, 0), BuildKit.color_mat(Color(0.6, 0.1, 0.1), 0.6), false, Vector3.ZERO, -1.0, 8)
			if i < lit:
				BuildKit.sphere(_vis, 0.008, p + Vector3(0, h + 0.012, 0), BuildKit.emissive_mat(Color(1.0, 0.7, 0.3), 4.0), Vector3(1, 2.2, 1), 6)
		if lit > 0:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.7, 0.42)
			l.light_energy = 0.25 + 0.1 * lit
			l.omni_range = 4.0
			l.shadow_enabled = false
			l.position = Vector3(0, 0.3, 0.1)
			_vis.add_child(l)
		# Tannenzweige darum
		for i in 6:
			BuildKit.sphere(_vis, 0.04, Vector3(-0.3 + i * 0.12, 0.012, 0.05 * (1 if i % 2 == 0 else -1)), BuildKit.color_mat(Color(0.08, 0.2, 0.11), 1.0), Vector3(1.6, 0.4, 1), 6)
	else:
		var on := _shown == "star_on"
		var paper := BuildKit.emissive_mat(Color(1.0, 0.82, 0.45), 1.6) if on else BuildKit.color_mat(Color(0.55, 0.5, 0.4), 0.9)
		# Stern aus gekreuzten Zacken
		BuildKit.sphere(_vis, 0.07, Vector3.ZERO, paper, Vector3(1, 1, 0.5), 8)
		for i in 8:
			var a := TAU * i / 8.0
			BuildKit.cylinder(_vis, 0.001, 0.16, Vector3(cos(a) * 0.12, sin(a) * 0.12, 0), paper, false, Vector3(0, 0, rad_to_deg(a) - 90.0), 0.035, 4)
		if on:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.8, 0.5)
			l.light_energy = 0.5
			l.omni_range = 5.0
			l.shadow_enabled = false
			l.position = Vector3(0, 0, 0.25)
			_vis.add_child(l)
