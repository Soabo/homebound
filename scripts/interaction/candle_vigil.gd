class_name CandleVigil
extends Interactable
## „Der Abend danach“ (Christian 29.12.2026: Phase 4/5 ausbauen). Wer die Wahrheit kennt (Maßnahme 11), kann abends drei Kerzen aus der
## Weihnachtskiste ins Stubenfenster stellen: Stefanie, Lena, Ben. Die Nacht danach ist wirklich ruhig – die einzige, auf die man
## sich verlassen kann (ThreatDirector.make_peace). Am Morgen stehen vier Stummel da. Dazu sagt niemand etwas (außer Ilse im Funk).

const LINES := ["Für Stefanie. Sie hat sie immer angezündet, nie ich.",
	"Für Lena. Sie hätte gefragt, ob sie sie auspusten darf.",
	"Für Ben. Er wäre längst neben mir eingeschlafen."]
const GAP := 0.2

var lit := 0                 ## 0..3
var night := -1              ## Nacht, in der sie brannten
var fourth := false
var _vis: Node3D
var _light: OmniLight3D
var _shown := ""
var _t := 0.0
var _phase := 0.0


func _ready() -> void:
	name = "CandleVigil"
	add_to_group("persistent")
	add_to_group("cozy_light")
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.75, 0.34, 0.2)
	cs.shape = b
	cs.position = Vector3(0, 0.16, 0)
	area.add_child(cs)
	add_child(area)
	refresh()


func persist_key() -> String:
	return "candle_vigil"


func get_state() -> Dictionary:
	return {"lit": lit, "night": night, "fourth": fourth}


func set_state(s: Dictionary) -> void:
	lit = int(s.get("lit", 0))
	night = int(s.get("night", -1))
	fourth = bool(s.get("fourth", false))
	refresh()


## Stehen sie schon da?
static func ready_now() -> bool:
	return Tasks.check("note:tunnel_massnahme11")


func evening() -> bool:
	return TimeManager.hour >= 16.0 or TimeManager.hour < 3.0


func burning() -> bool:
	return lit > 0 and (night < 0 or ThreatDirector.current_night() == night and (TimeManager.is_night() or evening()))


func burnt() -> bool:
	return lit >= 3 and not burning()


func get_prompt(_p: Node) -> String:
	if not ready_now() or lit >= 3 or SiegeNight.current != null:
		return ""
	return "[E] Kerze anzünden" if evening() else "Drei Kerzen aus der Weihnachtskiste. Heute Abend."


func interact(_p: Node) -> void:
	if get_prompt(_p) == "" or not evening():
		return
	EventBus.notify(LINES[lit], 5.0)
	Voice.say("vigil_%d" % (lit + 1), "player")
	lit += 1
	SoundBank.play_at(get_parent(), "match", global_position, -8.0) if SoundBank.has_recording("match") else null
	if lit == 3:
		night = ThreatDirector.current_night()
		Tasks.flag("vigil_done")
		ThreatDirector.make_peace(night)
		get_tree().call_group("nature_ambience", "silence_for", 6.0, false)
	refresh()


func _process(delta: float) -> void:
	_phase += delta
	if _light and _light.visible:
		_light.light_energy = 0.32 * lit * (0.92 + 0.08 * sin(_phase * 5.1) * sin(_phase * 2.3))
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	if burnt() and not fourth and not (Unease.current and Unease.current.sees(global_position + Vector3(0, 0.15, 0), 40.0)):
		fourth = true
		Tasks.flag("vigil_morning")
	# Nur ungesehen niederbrennen bzw. hinstellen
	if _key() != _shown and (burning() or not (Unease.current and Unease.current.sees(global_position + Vector3(0, 0.15, 0), 40.0))):
		refresh()


func _key() -> String:
	return "%s %d %s %s" % [ready_now(), lit, burnt(), fourth]


func refresh() -> void:
	if not is_inside_tree():
		return
	_shown = _key()
	if _vis:
		_vis.queue_free()
	_vis = Node3D.new()
	add_child(_vis)
	_light = null
	if not ready_now():
		return
	var n := 4 if burnt() and fourth else 3
	for i in n:
		var h: float = [0.17, 0.14, 0.11, 0.1][i]
		if burnt():
			h = [0.035, 0.03, 0.026, 0.032][i]
		var at := Vector3((float(i) - 1.0) * GAP, 0, 0.0)
		# kleiner Blechteller
		BuildKit.cylinder(_vis, 0.042, 0.008, at + Vector3(0, 0.004, 0), BuildKit.color_mat(Color(0.35, 0.33, 0.3), 0.45), false, Vector3.ZERO, -1.0, 12)
		PlaceDetail.candle(_vis, at + Vector3(0, 0.008, 0), h, burning() and i < lit, false, 0.021)
	if burning():
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.7, 0.42)
		_light.omni_range = 5.5
		_light.shadow_enabled = false
		_light.position = Vector3(0, 0.3, -0.12)
		_vis.add_child(_light)
