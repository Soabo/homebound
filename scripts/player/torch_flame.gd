class_name TorchFlame
extends Node3D
## Flamme der Fackel in der rechten Hand (Christian 12.12.). Hängt an der Spitze des Handmodells.
## Linksklick zündet an / löscht. Brennt, solange sie in der Hand ist; weglegen löscht sie (die angebrannte Fackel
## behält ihre Restzeit, Supplies.torch_left). Ist sie heruntergebrannt, ist eine Fackel verbraucht.
## Zählt als helles Feuer (Gruppe „campfire“): der Zerfleischer weicht zurück, aber Sucher und Drohne finden einen,
## und man ist selbst gut zu sehen. Werte: SupplyConfig torch_*.

var lit: bool = false
var _light: OmniLight3D
var _hand_light: OmniLight3D
var _flame: Node3D
var _parts: Array[MeshInstance3D] = []
var _base_pos: Array[Vector3] = []
var _base_scale: Array[Vector3] = []
var _crackle: FireCrackle
var _t: float = 0.0
var _last_hours: float = -1.0


func _ready() -> void:
	add_to_group("campfire")
	_flame = Node3D.new()
	add_child(_flame)
	# Flamme aus weichen, leuchtenden Tropfen (additiv), innen hell-gelb, außen orange, oben dünner
	var specs := [
		[Color(1.0, 0.38, 0.08, 0.55), 0.045, Vector3(1.0, 2.0, 1.0), Vector3(0, 0.06, 0)],
		[Color(1.0, 0.5, 0.12, 0.6), 0.034, Vector3(1.0, 2.4, 1.0), Vector3(0.008, 0.08, 0.004)],
		[Color(1.0, 0.75, 0.3, 0.75), 0.022, Vector3(1.0, 2.2, 1.0), Vector3(0, 0.05, 0)],
		[Color(1.0, 0.92, 0.6, 0.9), 0.012, Vector3(1.0, 2.0, 1.0), Vector3(0, 0.035, 0)],
		[Color(1.0, 0.45, 0.1, 0.45), 0.02, Vector3(1.0, 2.6, 1.0), Vector3(-0.012, 0.12, 0.006)],
	]
	for sp: Array in specs:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = sp[0]
		m.disable_receive_shadows = true
		var mi := BuildKit.sphere(_flame, float(sp[1]), sp[3], m, sp[2], 10)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_parts.append(mi)
		_base_pos.append(mi.position)
		_base_scale.append(mi.scale)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.6, 0.28)
	_light.omni_range = Supplies.config.torch_light_range
	_light.light_energy = Supplies.config.torch_light_energy
	_light.shadow_enabled = true
	_light.position = Vector3(0, 0.08, 0)
	# Die Hände liegen auf ihrer eigenen Sichtebene (PlayerHands.HANDS_LAYER): das große Licht lässt sie aus (sonst grell
	# überstrahlt, so nah an der Flamme), ein kleines warmes Licht beleuchtet nur Hand und Fackel.
	_light.light_cull_mask = 0xFFFFFFFF & ~PlayerHands.HANDS_LAYER
	add_child(_light)
	_hand_light = OmniLight3D.new()
	_hand_light.light_color = Color(1.0, 0.62, 0.3)
	_hand_light.omni_range = 0.9
	_hand_light.light_energy = 0.7
	_hand_light.light_cull_mask = PlayerHands.HANDS_LAYER
	_hand_light.position = Vector3(0, 0.05, 0.05)
	add_child(_hand_light)
	_crackle = FireCrackle.new()
	add_child(_crackle)
	_apply()


## Für den Zerfleischer, den Sucher, die Zeltnacht (alle Feuer in der Gruppe „campfire“)
func burning() -> bool:
	return lit


## Ausgehen (Ereignis „Feuer geht aus“ oder Löschen per Linksklick)
func put_out() -> void:
	if not lit:
		return
	lit = false
	SoundBank.play_at(get_tree().current_scene, "drip", global_position, -6.0, 0.7)
	_apply()


func light_up() -> bool:
	if Inventory.count("torch") <= 0:
		return false
	if Supplies.torch_left <= 0.0:
		Supplies.torch_left = Supplies.config.torch_hours
	lit = true
	_last_hours = TimeManager.get_total_hours()
	SoundBank.play_at(get_tree().current_scene, "rustle", global_position, -6.0, 0.6)
	Tasks.flag("torch_lit")
	_apply()
	return true


func toggle() -> void:
	if lit:
		put_out()
	elif not light_up():
		EventBus.notify("Keine Fackel mehr.", 2.0)


func hours_left() -> float:
	return maxf(Supplies.torch_left, 0.0)


func _apply() -> void:
	if _flame == null:
		return
	_flame.visible = lit
	_light.visible = lit
	_hand_light.visible = lit
	_crackle.set_strength(0.7 if lit else 0.0)


func _process(delta: float) -> void:
	if not lit:
		return
	_t += delta
	# flackern
	var f := 0.82 + 0.12 * sin(_t * 17.0) + 0.08 * sin(_t * 31.0 + 1.3) + randf_range(-0.04, 0.04)
	_light.light_energy = Supplies.config.torch_light_energy * f
	for i in _parts.size():
		var p := _parts[i]
		var k := 0.85 + 0.25 * sin(_t * (9.0 + i * 2.3) + i) + randf_range(-0.05, 0.05)
		p.scale = _base_scale[i] * Vector3(1.0 / sqrt(k), k, 1.0 / sqrt(k))
		p.position = _base_pos[i] + Vector3(sin(_t * 6.0 + i) * 0.004, (k - 1.0) * 0.02, cos(_t * 5.0 + i * 2.0) * 0.004)
	# Flamme steht immer senkrecht, egal wie die Hand die Fackel hält
	_flame.global_basis = Basis.IDENTITY
	# Brenndauer in Spielzeit
	var now := TimeManager.get_total_hours()
	if _last_hours >= 0.0 and now > _last_hours:
		Supplies.torch_left -= now - _last_hours
	_last_hours = now
	if Supplies.torch_left <= 0.0:
		lit = false
		Supplies.torch_left = -1.0
		Inventory.remove("torch", 1)
		EventBus.notify("Die Fackel ist heruntergebrannt.", 2.5)
		_apply()
