class_name Barrier
extends RefCounted
## Gebautes (Holzzaun, Steinwall, Spieße) als Hindernis für alle Wesen, nicht nur für die Kreatur (Christian 31.12.2026).
## Rechnet mit den Grundflächen statt mit Blickstrahlen: Steinwall (0,9 m) und Spieße (1 m) lagen unter den Strahlen, die Wesen liefen hindurch.


static func all(tree: SceneTree) -> Array:
	return tree.get_nodes_in_group("obstacle")


## Erstes Bauteil auf der Strecke a → b, null = frei. margin = so breit ist, wer da läuft (halbe Breite).
static func between(tree: SceneTree, a: Vector3, b: Vector3, margin: float = 0.3) -> Structure:
	var best: Structure = null
	var best_t := INF
	var reach := a.distance_to(b) + 3.0
	for o in all(tree):
		var s := o as Structure
		if s == null or s.global_position.distance_to(a) > reach:
			continue
		var t := _enter(s.to_local(a), s.to_local(b), s.size.x * 0.5 + margin, s.size.z * 0.5 + margin)
		if t < best_t:
			best_t = t
			best = s
	return best


## Anteil der Strecke, ab dem sie im Rechteck liegt (INF = nie). Wer schon drinsteht, darf hinaus.
static func _enter(a: Vector3, b: Vector3, hx: float, hz: float) -> float:
	if absf(a.x) < hx and absf(a.z) < hz:
		return INF
	var lo := 0.0
	var hi := 1.0
	for q: Array in [[a.x, b.x - a.x, hx], [a.z, b.z - a.z, hz]]:
		var p: float = q[0]
		var d: float = q[1]
		var h: float = q[2]
		if absf(d) < 0.00001:
			if absf(p) >= h:
				return INF
			continue
		var t1 := (-h - p) / d
		var t2 := (h - p) / d
		lo = maxf(lo, minf(t1, t2))
		hi = minf(hi, maxf(t1, t2))
	return lo if lo < hi else INF


static func at(tree: SceneTree, p: Vector3, margin: float = 0.2) -> Structure:
	for o in all(tree):
		if (o as Structure).blocks_point(p, margin):
			return o
	return null


## So hoch muss ein Springer hier sein, um über Gebautes zu kommen (weicher Bogen).
static func lift(tree: SceneTree, p: Vector3) -> float:
	var out := 0.0
	for o in all(tree):
		var s := o as Structure
		var l := s.to_local(p)
		var d := maxf(absf(l.x) - s.size.x * 0.5, absf(l.z) - s.size.z * 0.5)
		if d < 0.9:
			out = maxf(out, (s.size.y + 0.1) * smoothstep(0.9, 0.15, d))
	return out
