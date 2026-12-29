class_name NeedlePull
extends RefCounted
## Die Kompassnadel der Uhr verlässt Norden und zeigt auf den getarnten Zerfleischer (Christian 29.12.2026). Damit man sich nie darauf
## verlassen kann, zieht es sie manchmal auch dorthin, wo nichts ist – und manchmal bleibt sie brav auf Norden, obwohl er da ist.
## Werte: data/creatures/mauler.tres, Gruppe „Kompassnadel“.

static var weight := 0.0            ## 0 = Norden, 1 = ganz dorthin
static var dir := Vector3(0, 0, -1)
static var phantom := Vector3.INF   ## Punkt, an dem nichts ist
static var phantom_until := -1.0    ## Spielstunde
static var next_phantom := -1.0
static var _side := 1.0


static func reset() -> void:
	weight = 0.0
	phantom = Vector3.INF
	phantom_until = -1.0
	next_phantom = -1.0


static func update(p: Player, delta: float) -> void:
	var cfg := MaulerConfig.get_default()
	var want := 0.0
	var at := p.global_position
	var to := Vector3.ZERO
	for n in p.get_tree().get_nodes_in_group("mauler"):
		var m := n as Mauler
		if m == null or not m.pulls_needle or m.relentless or m.state in [Mauler.State.FLEE, Mauler.State.LEAVE]:
			continue
		var d := Mauler._flat(m.global_position - at)
		var w := 1.0 - smoothstep(cfg.needle_range.x, cfg.needle_range.y, d.length())
		if w > want:
			want = w
			to = d
	var now := TimeManager.get_total_hours()
	if next_phantom < 0.0 or next_phantom > now + cfg.needle_false_hours.y + 1.0:   # neues Spiel, anderer Spielstand
		next_phantom = now + randf_range(cfg.needle_false_hours.x, cfg.needle_false_hours.y)
		phantom = Vector3.INF
	if want <= 0.0:
		if phantom == Vector3.INF and now >= next_phantom and not Cabin.is_inside(at):
			var a := randf() * TAU
			phantom = at + Vector3(cos(a), 0, sin(a)) * randf_range(16.0, 38.0)
			phantom_until = now + randf_range(cfg.needle_false_minutes.x, cfg.needle_false_minutes.y) / 60.0
			_side = 1.0 if randf() < 0.5 else -1.0
		elif phantom != Vector3.INF:
			# zieht langsam herum, als ginge dort etwas
			to = Mauler._flat(phantom - at)
			phantom += to.normalized().cross(Vector3.UP) * _side * delta * 1.3 - to.normalized() * delta * 0.4
			want = 0.95 if to.length() > 3.0 else 0.0
			if now > phantom_until or to.length() > 70.0:
				phantom = Vector3.INF
				next_phantom = now + randf_range(cfg.needle_false_hours.x, cfg.needle_false_hours.y)
	elif phantom != Vector3.INF:
		phantom = Vector3.INF
		next_phantom = now + randf_range(cfg.needle_false_hours.x, cfg.needle_false_hours.y)
	weight = move_toward(weight, want, delta * 0.35)
	if to.length() > 0.5:
		dir = to.normalized()
