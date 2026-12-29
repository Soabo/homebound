class_name PlayerTrail
extends Node
## Merkt sich, wo der Spieler draußen eine Weile stand (Hackklotz, Brunnen, Vogelhaus …). Christian 29.12.2026 („den anderen Wesen das
## Plumpe nehmen“): Dort steht später die Kreatur – sie war also schon da. Wird nicht gespeichert.

static var spots: Array = []       ## [{pos: Vector3, at: Stunde gesamt}], neueste hinten

const MAX_SPOTS := 14
const STAND_SECONDS := 7.0
const STAND_RADIUS := 1.6

var _at := Vector3.INF
var _stood := 0.0
var _t := 0.0


func _ready() -> void:
	name = "PlayerTrail"
	spots.clear()


func _process(delta: float) -> void:
	_t += delta
	if _t < 1.0:
		return
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl:
		tick(pl.global_position, _t)
	_t = 0.0


func tick(p: Vector3, seconds: float) -> void:
	if Cabin.is_inside(p) or Shed.is_inside(p) or Cabin.blocks_ground(p):
		_at = Vector3.INF
		return
	if _at == Vector3.INF or _at.distance_to(p) > STAND_RADIUS:
		_at = p
		_stood = 0.0
		return
	var before := _stood
	_stood += seconds
	if before < STAND_SECONDS and _stood >= STAND_SECONDS:
		spots = spots.filter(func(s: Dictionary) -> bool: return (s["pos"] as Vector3).distance_to(_at) > 3.0)
		spots.append({"pos": _at, "at": TimeManager.get_total_hours()})
		if spots.size() > MAX_SPOTS:
			spots.pop_front()


## Ein Platz, an dem man vor Kurzem stand: `near` = Umkreis ums Haus, `clear` = Abstand zum Spieler jetzt. INF = keiner.
static func recent(rng: RandomNumberGenerator, near: float, clear: float, hours: float, from: Vector3) -> Vector3:
	var ok: Array = []
	for s: Dictionary in spots:
		var p: Vector3 = s["pos"]
		if Vector2(p.x, p.z).length() > near or p.distance_to(from) < clear or TimeManager.get_total_hours() - float(s["at"]) > hours:
			continue
		if Unease.current and Unease.current.sees(p + Vector3(0, 1.0, 0), 90.0):
			continue
		ok.append(p)
	return Vector3.INF if ok.is_empty() else ok[rng.randi() % ok.size()]
