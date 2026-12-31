class_name YardWatch
extends Node
## Der Gartenzaun verrät jeden, der hinübersteigt (Christian 31.12.2026: „Fahre dann auch mit den anderen Wesen fort“).
## Schaut zehnmal in der Sekunde, wer die Zaunlinie an einem heilen Feld kreuzt, und lässt sie je nach Gewicht ächzen, knacken oder brechen.
## Die Kreatur meldet sich beim Klettern selbst (Creature._update_climb), hier zählt sie nur auf der Jagd. Werte: house_guard.json „others“.

static var current: YardWatch
var _last: Dictionary = {}   ## Kennung → letzte Stelle
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "YardWatch"
	current = self
	_rng.randomize()


func _exit_tree() -> void:
	if current == self:
		current = null


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.1
	look()


func look() -> void:
	var g := Garden.current(get_tree())
	if g == null:
		return
	var kinds: Dictionary = HouseGuard.data().get("others", {})
	var seen := {}
	for group: String in kinds:
		if group.begins_with("_"):
			continue
		for n in get_tree().get_nodes_in_group(group):
			var b := n as Node3D
			if b == null or not b.is_inside_tree():
				continue
			var id := b.get_instance_id()
			var p := b.global_position
			seen[id] = p
			if _last.has(id) and (_last[id] as Vector3).distance_to(p) < 4.0:   # weiter = versetzt, nicht gelaufen
				_check(g, b, group, _last[id], p, kinds[group])
	_last = seen


func _check(g: Garden, b: Node3D, group: String, a: Vector3, p: Vector3, c: Dictionary) -> void:
	if Garden.in_yard(a) == Garden.in_yard(p) or p.y > 3.0:
		return
	if group == "creature" and (b as Creature).state != Creature.State.CHASE:
		return
	var x := g.crossing(a, p, 0.0) if Garden.in_yard(p) else g.crossing(p, a, 0.0)
	var seg := String(x.get("seg", ""))
	if seg == "" or not g.intact(seg):
		return
	var at: Vector3 = x["at"]
	if String(c.get("sound", "")) != "":
		SoundBank.play_at(g, String(c["sound"]), Vector3(at.x, Terrain.height_at(at.x, at.z) + 0.8, at.z), float(c.get("db", 0.0)), 1.05, 8.0)
		return
	g.groan(at, 0, float(c.get("db", 0.0)))
	if _rng.randf() < float(c.get("crack", 0.3)):
		get_tree().create_timer(_rng.randf_range(0.25, 0.7)).timeout.connect(func() -> void:
			if is_instance_valid(g) and g.is_inside_tree():
				g.groan(at, 1, float(c.get("db", 0.0))))
	var fast := b.has_method("in_rush") and bool(b.call("in_rush"))
	if _rng.randf() < float(c.get("break_rush" if fast else "break", 0.0)):
		SoundBank.play_at(g, "fence_break", at + Vector3(0, 0.6, 0), 3.0, 0.95, 10.0)
		g.break_segment(seg)
	if b.has_method("on_fence"):
		b.call("on_fence")
