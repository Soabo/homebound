class_name WindReed
extends Node3D
## Der Wind spielt auf Stefanies Mundharmonika (Christian 01.01.2027: „besser in Szene setzen, damit man sie findet“): ab und zu ein
## leiser, hingehauchter Akkord von dort, wo sie liegt – solange sie noch keiner mitgenommen hat.

const RANGE := 20.0
var id := "harmonica"
var _t := 3.0
var _rng := RandomNumberGenerator.new()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl == null or pl.global_position.distance_to(global_position) > RANGE or Keepsakes.current == null or Keepsakes.current.where.has(id):
		return
	_t = _rng.randf_range(9.0, 17.0)
	SoundBank.play_rec(get_tree().current_scene, "harmonica_wind", global_position, -5.0, RANGE + 6.0)
