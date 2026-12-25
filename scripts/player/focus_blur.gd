class_name FocusBlur
extends RefCounted
## Unschärfe (Christian 23.12.2026): Wer etwas liest, die Uhr hebt oder sich etwas ganz aus der Nähe ansieht, dem verschwimmt der
## Hintergrund weich. Beim Fernglas umgekehrt: Nahes verschwimmt. Aus = kostet nichts. Schalter: Einstellungen → „Unschärfe“.

const READ_GROUPS := ["research_menu", "game_menus", "map_screen", "tablet_menu"]

var level: float = 0.0         ## 0 = scharf … 1 = Hintergrund weich
var _dist: float = 1.0
var _look_t: float = 0.0


## [Stärke, ab dieser Entfernung in m weich]
func wanted(p: Player, delta: float) -> Array:
	if not Settings.focus_blur or GameState.dead:
		return [0.0, _dist]
	if p.input_locked:
		for g: String in READ_GROUPS:
			for n in p.get_tree().get_nodes_in_group(g):
				if n.has_method("is_open") and bool(n.call("is_open")):
					return [1.0, 0.9]
		return [0.0, _dist]
	if p.hands and p.hands.log_raise > 0.25:
		return [p.hands.log_raise, 0.8]
	# ganz nah vor etwas, das man benutzen/lesen kann, und dabei still
	var close := p.current_target_body != null and p._ray.is_colliding() and p.velocity.length() < 0.4
	# Durchs Fenster schaut man hinaus: Unschärfe richtet sich nach dem, was HINTER der Scheibe liegt – der Reif wäre vor dem Fensterbrett
	# scharf und vor dem Wald verschwommen (Christian 25.12.). Am Fenster bleibt darum alles scharf.
	if close and p.current_interactable is CabinWindow:
		close = false
	var d := p._ray.global_position.distance_to(p._ray.get_collision_point()) if close else 9.0
	_look_t = _look_t + delta if d < 0.85 else 0.0
	if _look_t > 0.35:
		return [0.55, d + 0.7]
	return [0.0, _dist]


func update(p: Player, delta: float, zoom: float) -> void:
	var w := wanted(p, delta)
	level = move_toward(level, float(w[0]), delta * (3.0 if float(w[0]) > level else 5.0))
	if float(w[0]) > 0.0:
		_dist = float(w[1]) if level < 0.05 else lerpf(_dist, float(w[1]), clampf(delta * 5.0, 0.0, 1.0))
	var ca := p.camera.attributes as CameraAttributesPractical
	if level <= 0.01 and zoom <= 0.05 and (ca == null or not (ca.dof_blur_near_enabled or ca.dof_blur_far_enabled)):
		return
	if ca == null:
		ca = CameraAttributesPractical.new()
		p.camera.attributes = ca
	ca.dof_blur_near_enabled = zoom > 0.05
	ca.dof_blur_near_distance = 18.0
	ca.dof_blur_near_transition = 10.0
	ca.dof_blur_far_enabled = level > 0.01 and zoom <= 0.05
	ca.dof_blur_far_distance = _dist
	ca.dof_blur_far_transition = 1.6
	ca.dof_blur_amount = maxf(0.12 * zoom, 0.09 * smoothstep(0.0, 1.0, level))
