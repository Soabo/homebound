class_name HousePaths
extends RefCounted
## Wege durchs Erdgeschoss für alles, was nicht durch Möbel laufen soll (Christian 30.12.2026: „Er is festgeglitched und läuft an der
## Couch auf und ab“). Raster über Hütte, Büro und Kinderzimmer, frisch abgetastet (Türen, umgestellte Möbel).
## Unter Tischen kommt etwas auf allen Vieren durch.

const CELL := 0.25
const FROM := Vector2(-9.0, -8.0)
const SIZE := Vector2i(60, 50)   ## bis x 6 / z 4,5
const RADIUS := 0.24

var grid := AStarGrid2D.new()


static func scan(world: World3D, exclude: Array) -> HousePaths:
	var h := HousePaths.new()
	h.grid.region = Rect2i(Vector2i.ZERO, SIZE)
	h.grid.cell_size = Vector2(CELL, CELL)
	h.grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	h.grid.update()
	var sh := SphereShape3D.new()
	sh.radius = RADIUS
	var prm := PhysicsShapeQueryParameters3D.new()
	prm.shape = sh
	prm.exclude = exclude
	var space := world.direct_space_state
	for x in SIZE.x:
		for y in SIZE.y:
			var c := Vector2i(x, y)
			var p := h.at(c)
			var solid := not Cabin.is_inside(p + Vector3(0, 0.3, 0))
			if not solid:
				prm.transform = Transform3D(Basis(), p + Vector3(0, 0.36, 0))
				solid = not space.intersect_shape(prm, 1).is_empty()
			h.grid.set_point_solid(c, solid)
	return h


func at(c: Vector2i) -> Vector3:
	return Vector3(FROM.x + (c.x + 0.5) * CELL, Cabin.FLOOR_Y, FROM.y + (c.y + 0.5) * CELL)


## Nächstes freies Feld (höchstens 1,5 m weit), sonst (-1, -1).
func cell(p: Vector3) -> Vector2i:
	var c := Vector2i(floori((p.x - FROM.x) / CELL), floori((p.z - FROM.y) / CELL))
	var best := Vector2i(-1, -1)
	var bd := INF
	for dx in range(-6, 7):
		for dy in range(-6, 7):
			var q := c + Vector2i(dx, dy)
			if not grid.is_in_boundsv(q) or grid.is_point_solid(q):
				continue
			var d := Vector2(at(q).x - p.x, at(q).z - p.z).length()
			if d < bd:
				bd = d
				best = q
	return best


## Wegpunkte von a nach b. near = auch nur so nah heran, wie es geht. Leer = kein Weg.
func route(a: Vector3, b: Vector3, near: bool = false) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var ca := cell(a)
	var cb := cell(b)
	if ca.x < 0 or cb.x < 0:
		return out
	for c: Vector2i in grid.get_id_path(ca, cb, near):
		out.append(at(c))
	if out.size() > 1 and cell(a) == ca and out[0].distance_to(Vector3(a.x, out[0].y, a.z)) < 0.3:
		out.remove_at(0)   # nicht erst zur Mitte des eigenen Felds zurück
	# Zwischenpunkte auf gerader Strecke weglassen
	var i := 1
	while i < out.size() - 1:
		if (out[i] - out[i - 1]).normalized().is_equal_approx((out[i + 1] - out[i]).normalized()):
			out.remove_at(i)
		else:
			i += 1
	return out
