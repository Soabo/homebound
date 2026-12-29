class_name KnockReply
extends Node
## Klopft man nachts im Haus gegen Wand oder Tür (Faust/Werkzeug), klopft es manchmal zurück – genauso oft. Christian 29.12.2026.
## Meist nur, wenn wirklich etwas draußen steht; ganz selten aber auch, wenn da niemand ist. Und manchmal bleibt es still, obwohl
## etwas da ist: Als Suchgerät taugt es also nicht. Nie eine Meldung. Werte: ThreatConfig „Klopfen“.

static var current: KnockReply

var last_reply := 0                ## wie oft zuletzt zurückgeklopft wurde (Tests)
var _count := 0
var _wait := 0.0
var _at := Vector3.ZERO
var _rng := RandomNumberGenerator.new()
var _next_ok := 0.0
var _clock := 0.0


func _ready() -> void:
	name = "KnockReply"
	current = self
	_rng.randomize()


func _exit_tree() -> void:
	if current == self:
		current = null


## Von PlayerHands bei jedem Schlag gegen etwas Festes.
func struck(at: Vector3, from: Vector3) -> void:
	if not TimeManager.is_night() or SiegeNight.current != null or not Cabin.is_inside(from) or _clock < _next_ok:
		return
	_count += 1
	_at = at
	_wait = 1.5


func _process(delta: float) -> void:
	_clock += delta
	if _count == 0:
		return
	_wait -= delta
	if _wait <= 0.0:
		var n := _count
		_count = 0
		answer(n)


func answer(n: int) -> void:
	var c := ThreatDirector.config
	if n > c.knock_reply_max or ThreatDirector.peaceful():
		return
	var who := ThreatDirector.creature as Creature if is_instance_valid(ThreatDirector.creature) else null
	var there := who != null and who.mode != "observe" and who.state != Creature.State.LEAVE and who.global_position.distance_to(_at) < c.knock_reply_range
	if _rng.randf() >= (c.knock_reply_chance if there else c.knock_reply_ghost_chance if Story.phase >= 2 else 0.0):
		return
	_next_ok = _clock + c.knock_reply_pause
	last_reply = n
	# von draußen, auf derselben Höhe, wo man selbst geklopft hat
	var out := Vector3(_at.x, 0, _at.z).normalized()
	var p := _at + out * 0.5
	if there:
		who.listen_at(_at)
	var gap := _rng.randf_range(0.5, 0.75)
	var t := _rng.randf_range(1.6, 3.4)
	for i in n:
		get_tree().create_timer(t + gap * i + _rng.randf_range(-0.06, 0.06), false).timeout.connect(_knock.bind(p))


func _knock(p: Vector3) -> void:
	SoundBank.play_at(get_tree().current_scene, "knock", p, -1.0, _rng.randf_range(0.7, 0.8))
