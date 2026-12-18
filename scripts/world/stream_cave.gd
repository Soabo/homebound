class_name StreamCave
extends Node3D
## Höhle am Bach im Nordosten (Phase 8). Ein Felshügel mit niedrigem Gang nach Osten und einer
## Kammer am Ende. Drinnen ist es stockdunkel – ohne Licht sieht man nichts.
## In der Kammer sitzt der Knoten des Organismus, von dem aus die Wucherungen zur Hütte wachsen.
## Daneben: der Rucksack des Försters mit seiner letzten Notiz.

## Eingang (Boden), der Gang verläuft nach +x
const SITE := Vector3(46.0, 0.0, -72.0)
const LENGTH := 12.0
const WIDTH := 3.0
const HEIGHT := 2.5

static var _floor_h: float = INF


## Bodenhöhe der Höhle = Geländehöhe vor dem Eingang (ohne Höhlen-Einschnitt).
static func floor_height() -> float:
	if _floor_h == INF:
		_floor_h = Terrain._raw_height_core(SITE.x - 2.0, SITE.z)
	return _floor_h


static func is_near(x: float, z: float, radius: float) -> bool:
	return Vector2(x - (SITE.x + 8.0), z - SITE.z).length() < radius


func _ready() -> void:
	name = "StreamCave"
	position = Vector3(SITE.x, floor_height(), SITE.z)
	var rock := BuildKit.tex_mat("rock", 2.0, Color(0.6, 0.58, 0.56))
	var rock_out := BuildKit.tex_mat("rock", 3.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 66
	# Christian 14.12.: „eine echte Höhle“ – Gang und Kammer als ein geschlossener Felsleib (innen + außen + Felsstirn am
	# Eingang), Kollision exakt aus dem Netz. Kein Spalt mehr, nur der Eingang im Westen ist offen.
	_build_rock(rock, rock_out, rng)
	_entrance_ramp(rock)
	# Fäden der Wucherung an Wänden und Decke, zur Kammer hin dichter
	var vein := BuildKit.color_mat(Color(0.32, 0.3, 0.33), 0.35, 0.1)
	var glow := BuildKit.emissive_mat(Color(0.75, 0.55, 1.0), 1.5)
	for k in 48:
		var vx := pow(rng.randf(), 0.6) * (CHAMBER_END - 4.5) + 4.0
		var th := rng.randf_range(0.2, PI - 0.2)
		var p0 := inner_point(vx, th) * Vector3(1.0, 0.985, 0.985)
		var p1 := inner_point(vx + rng.randf_range(-0.6, 0.6), th + rng.randf_range(-0.35, 0.35)) * Vector3(1.0, 0.985, 0.985)
		HandKit.tube(self, PackedVector3Array([p0, (p0 + p1) * 0.5 * Vector3(1.0, 0.99, 0.99), p1]), 0.02, vein, 4)
		if k % 3 == 0:
			BuildKit.sphere(self, 0.05, p0, glow, Vector3.ONE, 6)
	var cx := LENGTH + 3.0
	# der Knoten
	var node := OrganismNode.new()
	node.name = "OrganismSource"
	node.position = Vector3(cx + 0.5, 0.0, 0.0)
	add_child(node)
	# Rucksack des Försters mit letzter Notiz
	var bag := BuildKit.tex_mat("fabric", 0.3, Color(0.75, 0.85, 0.6))
	BuildKit.box(self, Vector3(0.4, 0.5, 0.25), Vector3(cx - 1.8, 0.25, 2.2), bag, false, Vector3(-15, 20, 8))
	BuildKit.box(self, Vector3(0.3, 0.2, 0.08), Vector3(cx - 1.8, 0.2, 2.06), bag, false, Vector3(-15, 20, 8))
	var note := ResearchNote.new()
	note.name = "RangerNote3"
	note.note_id = "ranger_note3"
	note.anchor = Vector3(cx - 1.4, 0.0, 1.7)
	add_child(note)
	# Wendts Funkgerät der Firma (Kanal 4) – führt zur Messstelle Nord
	var radio_mat := BuildKit.color_mat(Color(0.12, 0.12, 0.13), 0.6)
	BuildKit.box(self, Vector3(0.07, 0.2, 0.04), Vector3(cx - 2.25, 0.04, 1.95), radio_mat, false, Vector3(0, 30, 70))
	BuildKit.box(self, Vector3(0.012, 0.012, 0.12), Vector3(cx - 2.3, 0.04, 2.05), radio_mat, false, Vector3(0, 30, 0))
	BuildKit.box(self, Vector3(0.04, 0.02, 0.005), Vector3(cx - 2.25, 0.08, 1.97), BuildKit.color_mat(Color(0.9, 0.5, 0.1)), false, Vector3(0, 30, 70))
	var radio := ResearchNote.new()
	radio.name = "RangerRadio"
	radio.note_id = "hoehle_funkgeraet"
	radio.anchor = Vector3(cx - 2.25, 0.0, 1.95)
	radio.hide_paper = true
	add_child(radio)
	_details(cx, rng)
	_entrance()
	# Boden darunter (falls das Gelände tiefer liegt)
	# 18.12.: nur noch unter dem Hohlraum und innerhalb der Felshaut – der alte große Kasten ragte dort, wo das Gelände
	# tiefer liegt, als unsichtbare Stufe rund um die Höhle heraus (man stieß an Luft und konnte darauf laufen)
	BuildKit.collider_box(self, Vector3(12.8, 2.7, 4.6), Vector3(X0 + 6.4, -1.65, 0))
	BuildKit.collider_box(self, Vector3(5.4, 2.7, 7.8), Vector3(14.9, -1.65, 0))
	BuildKit.collider_box(self, Vector3(1.8, 2.7, 5.0), Vector3(18.5, -1.65, 0))


## Geländehöhe (lokal), um Dinge vor dem Eingang auf den Boden zu stellen
func _ground(x: float, z: float) -> float:
	return Terrain.height_at(SITE.x + x, SITE.z + z) - floor_height()


# --- Felsleib --------------------------------------------------------------------------------------

const X0 := -0.6               ## Eingang
const CHAMBER_START := 13.4
const CHAMBER_END := 18.6      ## hinterstes Ende der Kammer (Kuppel)
const RIM := 1.7               ## Felsdicke seitlich


## Halbe Breite und Höhe des Hohlraums bei x (ohne Unebenheit).
static func profile(x: float) -> Vector2:
	var t := smoothstep(10.0, CHAMBER_START, x)
	var w := lerpf(WIDTH * 0.52, 3.1, t)
	var h := lerpf(HEIGHT, 3.6, t)
	if x < 0.9:
		var e := 1.0 - smoothstep(X0, 0.9, x)
		w *= 1.0 + 0.22 * e
		h *= 1.0 + 0.12 * e
	if x > 17.2:
		var f := sqrt(maxf(0.0, 1.0 - pow((x - 17.2) / (CHAMBER_END - 17.2), 2.0)))
		w *= f
		h *= f
	return Vector2(w, h)


static func _bump(x: float, th: float) -> float:
	return 0.08 * sin(x * 1.9 + th * 3.3) + 0.05 * sin(x * 4.7 - th * 6.1) + 0.03 * sin(x * 9.3 + th * 11.0)


## Punkt auf der Innenwand: th 0 = Boden rechts (+z), PI/2 = Decke, PI = Boden links.
static func inner_point(x: float, th: float) -> Vector3:
	var p := profile(x)
	var n := 1.0 + _bump(x, th)
	var s := sin(th)
	return Vector3(x, p.y * pow(maxf(s, 0.0), 0.8) * n, p.x * cos(th) * n)


## Punkt auf der Außenhaut (geht unten unter das Gelände).
static func outer_point(x: float, th: float) -> Vector3:
	var xi := minf(x, 17.2)
	var p := profile(xi)
	var w := p.x + RIM + 0.5 * sin(x * 0.7 + th * 2.0)
	var h := p.y + 1.5 + 0.4 * sin(x * 0.9 + 1.0)
	if x > 17.2:
		var f := sqrt(maxf(0.0, 1.0 - pow((x - 17.2) / (CHAMBER_END + RIM - 17.2), 2.0)))
		w *= f
		h *= f
	var n := 1.0 + 0.6 * _bump(x * 0.6, th)
	return Vector3(x, h * sin(th) * n - 0.2, w * cos(th) * n)


## Fügt ein Viereck so hinzu, dass die Vorderseite in Richtung „toward“ zeigt.
static func _quad(st: SurfaceTool, faces: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3, toward: Vector3) -> void:
	# In Godot zeigt (v1 - v0) × (v2 - v0) bei Vorderseiten vom Betrachter weg
	var tri := [a, b, c, b, d, c]
	if (b - a).cross(c - a).dot(toward) > 0.0:
		tri = [a, c, b, b, c, d]
	for v: Vector3 in tri:
		st.add_vertex(v)
		faces.append(v)


func _build_rock(rock: Material, rock_out: Material, rng: RandomNumberGenerator) -> void:
	var nth := 22
	var xs: Array[float] = []
	var x := X0
	while x < CHAMBER_END:
		xs.append(x)
		x += 0.45 if x < 17.0 else 0.2
	xs.append(CHAMBER_END)
	var faces := PackedVector3Array()
	# innen (Wände + Decke) und Boden
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in xs.size() - 1:
		var xa: float = xs[i]
		var xb: float = xs[i + 1]
		for j in nth:
			var ta := PI * j / nth
			var tb := PI * (j + 1) / nth
			var pa := inner_point(xa, ta)
			var pb := inner_point(xb, ta)
			var pc := inner_point(xa, tb)
			var pd := inner_point(xb, tb)
			var mid := (pa + pd) * 0.5
			_quad(st, faces, pa, pb, pc, pd, Vector3(0, 0.6, 0) - Vector3(0, mid.y, mid.z))
		# Boden: zwischen den beiden Fußpunkten, leicht uneben
		var fa0 := inner_point(xa, PI)
		var fa1 := inner_point(xa, 0.0)
		var fb0 := inner_point(xb, PI)
		var fb1 := inner_point(xb, 0.0)
		var steps := 6
		for k in steps:
			var u0 := float(k) / steps
			var u1 := float(k + 1) / steps
			var a := fa0.lerp(fa1, u0) + Vector3(0, _floor_bump(xa, u0), 0)
			var b := fb0.lerp(fb1, u0) + Vector3(0, _floor_bump(xb, u0), 0)
			var c := fa0.lerp(fa1, u1) + Vector3(0, _floor_bump(xa, u1), 0)
			var d := fb0.lerp(fb1, u1) + Vector3(0, _floor_bump(xb, u1), 0)
			_quad(st, faces, a, b, c, d, Vector3.UP)
	st.generate_normals()
	var inner := MeshInstance3D.new()
	inner.name = "CaveInner"
	inner.mesh = st.commit()
	inner.material_override = rock
	add_child(inner)
	# außen: Felsleib, vorn die Felsstirn um den Eingang
	var so := SurfaceTool.new()
	so.begin(Mesh.PRIMITIVE_TRIANGLES)
	var xo: Array[float] = []
	x = X0
	while x < CHAMBER_END + RIM:
		xo.append(x)
		x += 0.6 if x < 17.0 else 0.25
	xo.append(CHAMBER_END + RIM)
	var lo := -0.45
	var hi := PI + 0.45
	for i in xo.size() - 1:
		for j in nth:
			var ta := lerpf(lo, hi, float(j) / nth)
			var tb := lerpf(lo, hi, float(j + 1) / nth)
			var pa := outer_point(xo[i], ta)
			var pb := outer_point(xo[i + 1], ta)
			var pc := outer_point(xo[i], tb)
			var pd := outer_point(xo[i + 1], tb)
			var mid := (pa + pd) * 0.5
			_quad(so, faces, pa, pb, pc, pd, Vector3(0, mid.y, mid.z) - Vector3(0, -1.0, 0))
	# Sockel (18.12.): Wo das Gelände tiefer liegt als der Höhlenboden (zum Bach hin über 1,5 m), endete die Felshaut
	# in der Luft – man sah unter den Fels. Von der Unterkante ein Stück nach außen und bis unter das Gelände.
	for i in xo.size() - 1:
		for edge: float in [lo, hi]:
			var ea := outer_point(xo[i], edge)
			var eb := outer_point(xo[i + 1], edge)
			var sgn := signf(ea.z + eb.z) if absf(ea.z + eb.z) > 0.01 else (1.0 if edge == lo else -1.0)
			var fa := Vector3(ea.x, minf(_ground(ea.x, ea.z + sgn * 0.5), ea.y) - 1.2, ea.z + sgn * 0.5)
			var fb := Vector3(eb.x, minf(_ground(eb.x, eb.z + sgn * 0.5), eb.y) - 1.2, eb.z + sgn * 0.5)
			if i == xo.size() - 2:
				fb = Vector3(eb.x + 0.5, minf(_ground(eb.x + 0.5, 0.0), eb.y) - 1.2, 0.0)
			_quad(so, faces, ea, eb, fa, fb, Vector3(0, 0, sgn) + (Vector3(1, 0, 0) if i > xo.size() - 8 else Vector3.ZERO))
	so.set_smooth_group(1)   # Felsstirn eigene Normalen (sonst Streifen in der dreiseitigen Textur)
	for j in nth:
		var a := inner_point(X0, PI * j / nth)
		var b := outer_point(X0, lerpf(lo, hi, float(j) / nth))
		var c := inner_point(X0, PI * (j + 1) / nth)
		var d := outer_point(X0, lerpf(lo, hi, float(j + 1) / nth))
		_quad(so, faces, a, b, c, d, Vector3(-1, 0, 0))
	so.generate_normals()
	var outer := MeshInstance3D.new()
	outer.name = "CaveOuter"
	outer.mesh = so.commit()
	outer.material_override = rock_out
	add_child(outer)
	# Kollision genau aus beiden Netzen (beidseitig)
	var body := StaticBody3D.new()
	body.name = "CaveBody"
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	body.add_child(cs)
	add_child(body)
	# Felsbrocken obenauf (nur außen, sitzen auf der Haut)
	for k in 14:
		var bx := rng.randf_range(0.5, CHAMBER_END)
		var th := rng.randf_range(0.25, PI - 0.25)
		var q := outer_point(bx, th)
		var nrm := Vector3(0, q.y + 0.2, q.z).normalized()
		var r := rng.randf_range(0.6, 1.4)
		BuildKit.sphere(self, r, q + nrm * r * 0.15, rock_out, Vector3(1.2, 0.7, 1.0), 9)
		# 18.12.: fest (vorher lief man durch die Brocken an der Flanke hindurch)
		BuildKit.collider_ellipsoid(self, Vector3(1.2, 0.7, 1.0) * r * 0.94, q + nrm * r * 0.15, "TopRockBody_%d" % k)
	# Felsen neben dem Eingang
	for side: float in [-1.0, 1.0]:
		BuildKit.sphere(self, 1.0, Vector3(X0 - 0.4, 0.5, side * 2.6), rock_out, Vector3(0.9, 1.3, 0.9), 8)
		BuildKit.collider_ellipsoid(self, Vector3(0.9, 1.3, 0.9) * 0.94, Vector3(X0 - 0.4, 0.5, side * 2.6), "EntranceRockBody_%d" % int(side))


static func _floor_bump(x: float, u: float) -> float:
	return 0.035 * sin(x * 2.3 + u * 5.0) + 0.02 * sin(x * 5.1 - u * 9.0)


## Wand bei x in Höhe y (z, auf der Seite side), für Dinge an der Wand.
static func wall_point(x: float, y: float, side: float) -> Vector3:
	var best := inner_point(x, 0.0 if side > 0.0 else PI)
	var best_d := INF
	for k in 41:
		var th := PI * 0.5 * k / 40.0
		th = th if side > 0.0 else PI - th
		var p := inner_point(x, th)
		if absf(p.y - y) < best_d:
			best_d = absf(p.y - y)
			best = p
	return best


## Lebendige Orte: Tropfsteinzapfen, Pfützen, Wendts Lager im Gang (Isomatte, Kocher, Dosen, Kerzenstummel),
## Kreidemarken an der Wand, Knochen kleiner Tiere vor der Kammer, Warnschild und Feuerstelle vor dem Eingang.
func _details(cx: float, rng: RandomNumberGenerator) -> void:
	var drip := BuildKit.tex_mat("rock", 1.0, Color(0.55, 0.53, 0.5))
	var wet := PlaceDetail.col(Color(0.3, 0.3, 0.3), 0.15, 0.0)
	for k in 30:
		var dx := rng.randf_range(1.0, CHAMBER_END - 1.2)
		var top := inner_point(dx, PI * 0.5 + rng.randf_range(-0.6, 0.6))
		var ln := rng.randf_range(0.08, 0.35)
		BuildKit.cylinder(self, 0.035, ln, top + Vector3(0, -ln * 0.5 + 0.03, 0), drip, false, Vector3(180, 0, 0), 0.004, 6)
	for k in 5:
		var px := rng.randf_range(2.0, LENGTH + 4.0)
		BuildKit.cylinder(self, rng.randf_range(0.2, 0.45), 0.004, Vector3(px, 0.07, rng.randf_range(-0.8, 0.8)), wet, false, Vector3.ZERO, -1.0, 14)
	# Wendts Lager auf halbem Weg (gegen die Südwand)
	var camp := Vector3(5.5, 0.04, 0.75)
	BuildKit.box(self, Vector3(1.8, 0.02, 0.55), camp + Vector3(0, 0.01, 0), PlaceDetail.col(Color(0.18, 0.32, 0.22), 0.9), false, Vector3(0, 4, 0))
	BuildKit.cylinder(self, 0.08, 0.1, camp + Vector3(1.2, 0.05, -0.4), PlaceDetail.col(Color(0.5, 0.5, 0.52), 0.4, 0.7), false, Vector3.ZERO, -1.0, 10)
	BuildKit.cylinder(self, 0.06, 0.06, camp + Vector3(1.2, 0.13, -0.4), PlaceDetail.col(Color(0.25, 0.25, 0.27), 0.5, 0.6), false, Vector3.ZERO, -1.0, 10)
	for k in 3:
		var cp := camp + Vector3(0.9 + k * 0.14, 0.0, -0.75 + (k % 2) * 0.1)
		if k > 0:
			HandItems.can_body(self, cp, 0.035, 0.1, "empty")
		else:
			# die volle Dose kann man mitnehmen (Christian 18.12.: „Warum kann man die nicht nehmen?“)
			var can := ItemPickup.new()
			can.name = "WendtCan"
			can.item_id = "food"
			can.amount = 1
			can.per_take = 1
			can.collider_size = Vector3(0.16, 0.16, 0.16)
			can.collider_offset = cp + Vector3(0, 0.06, 0)
			add_child(can)
			var cv := Node3D.new()
			can.add_child(cv)
			HandItems.can_body(cv, cp, 0.035, 0.1, "closed")
			can.visuals.append(cv)
	PlaceDetail.candle(self, camp + Vector3(-1.1, 0.0, -0.55), 0.05)
	PlaceDetail.litter(self, camp + Vector3(0, 0.02, -0.4), 1.0, 44, 4, ["paper"])
	# Kreidemarken: Striche zum Zählen der Nächte und Pfeile zur Kammer – seit 15.12. auf den Fels gemalt (Decal),
	# vorher kleine Kisten, die vor der unebenen Wand schwebten
	_chalk(wall_point(4.6, 1.38, 1.0), 1.0, "tally", Vector2(0.7, 0.32))
	for k in 3:
		_chalk(wall_point(2.0 + k * 3.5, 1.6, -1.0), -1.0, "arrow", Vector2(0.6, 0.3))
	# Knochen vor der Kammer
	var bone := PlaceDetail.col(Color(0.8, 0.77, 0.68), 0.7)
	for k in 9:
		BuildKit.cylinder(self, 0.012, rng.randf_range(0.06, 0.18), Vector3(LENGTH + rng.randf_range(-1.0, 1.5), 0.04, rng.randf_range(-1.0, 1.0)), bone, false,
				Vector3(90, rng.randf() * 360.0, 0), -1.0, 5)
	BuildKit.sphere(self, 0.05, Vector3(LENGTH + 0.6, 0.06, -0.7), bone, Vector3(1.0, 0.8, 1.4), 7)
	# vor dem Eingang: Warnschild am Pflock, alte Feuerstelle, Laub
	# Christian 10.12.: Feuerstelle schwebte – alles vor dem Eingang steht jetzt auf dem echten Gelände
	var sp := Vector3(-2.6, _ground(-2.6, -2.8), -2.8)
	BuildKit.box(self, Vector3(0.07, 1.2, 0.07), sp + Vector3(0, 0.6, 0), PlaceKit.mat("wood_old"), true)
	PlaceDetail.sign(self, "Höhle – Betreten auf\neigene Gefahr!\nSteinschlag · Fledermäuse", sp + Vector3(-0.05, 1.05, 0), Vector2(0.46, 0.28), -90.0,
			Color(0.9, 0.85, 0.55), Color(0.1, 0.08, 0.05), 22)
	var fire := Vector3(-3.5, _ground(-3.5, 1.8), 1.8)
	for k in 9:
		var a := TAU * k / 9.0
		var sx := fire.x + cos(a) * 0.45
		var sz := fire.z + sin(a) * 0.45
		BuildKit.sphere(self, 0.12, Vector3(sx, _ground(sx, sz) + 0.04, sz), PlaceKit.mat("stone"), Vector3(1.2, 0.7, 1.0), 6)
	BuildKit.cylinder(self, 0.32, 0.02, fire + Vector3(0, 0.01, 0), PlaceDetail.col(Color(0.06, 0.05, 0.05), 1.0), false, Vector3.ZERO, -1.0, 12)
	for k in 3:
		BuildKit.cylinder(self, 0.04, 0.45, fire + Vector3(0, 0.05, 0), PlaceDetail.col(Color(0.1, 0.08, 0.07), 1.0), false, Vector3(90, k * 60.0, 0), 0.03, 6)
	var log_y := minf(_ground(fire.x - 0.7, fire.z + 1.0), _ground(fire.x + 0.7, fire.z + 1.0))
	BuildKit.cylinder(self, 0.18, 1.6, Vector3(fire.x, log_y + 0.14, fire.z + 1.0), PlaceKit.mat("bark"), true, Vector3(0, 0, 90), 0.16, 9)
	PlaceDetail.litter(self, Vector3(-3.0, 0.0, 0.0), 3.5, 46, 30, ["leaf", "twig", "stone"], func(x: float, z: float) -> float:
		return Terrain.height_at(SITE.x + x, SITE.z + z) - position.y + 0.01)



## Christian 14.12. („mit Liebe“): der Eingang. Eiszapfen hängen von der Felsstirn, Wurzeln und Moosbärte vom Rand,
## ein umgestürzter Stamm liegt quer am Hang darüber, Farnreste und Steine zu beiden Seiten, Tropfwasser.
func _entrance() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 67
	var ice := PlaceDetail.col(Color(0.7, 0.8, 0.86), 0.06, 0.0)
	var root_mat := PlaceDetail.col(Color(0.24, 0.18, 0.13), 1.0)
	var moss := PlaceDetail.col(Color(0.16, 0.22, 0.1), 1.0)
	for j in 15:
		var th := lerpf(0.35, PI - 0.35, j / 14.0)
		var p := inner_point(X0 + 0.05, th)
		if p.y < 0.6:
			continue
		var len := rng.randf_range(0.12, 0.55)
		BuildKit.cylinder(self, rng.randf_range(0.015, 0.035), len, p + Vector3(-0.05, -len * 0.5, 0), ice, false, Vector3.ZERO, 0.002, 6)
		# Wurzeln und Moosbärte
		if j % 2 == 0:
			var q := outer_point(X0 + 0.1, lerpf(-0.2, PI + 0.2, j / 14.0))
			var dl := rng.randf_range(0.5, 1.2)
			HandKit.tube(self, PackedVector3Array([q, q + Vector3(-0.15, -dl * 0.5, rng.randf_range(-0.1, 0.1)), q + Vector3(-0.1, -dl, rng.randf_range(-0.2, 0.2))]),
					0.012, root_mat, 4)
		else:
			var q := inner_point(X0 + 0.2, th)
			for f in 3:
				var dl := rng.randf_range(0.15, 0.4)
				var o := Vector3(-0.15, 0, (f - 1) * 0.04)
				HandKit.tube(self, PackedVector3Array([q + o, q + o + Vector3(-0.02, -dl, 0.01)]), 0.006, moss, 3)
	# Steine und vertrocknete Farne beidseits des Eingangs
	var fern := PlaceDetail.col(Color(0.42, 0.28, 0.14), 1.0)
	for k in 14:
		var side := -1.0 if k % 2 == 0 else 1.0
		var x := rng.randf_range(-2.5, 0.2)
		var z := side * rng.randf_range(2.0, 3.6)
		var g := _ground(x, z)
		if k % 3 == 0:
			BuildKit.sphere(self, rng.randf_range(0.15, 0.4), Vector3(x, g + 0.08, z), PlaceKit.mat("rock"), Vector3(1.2, 0.7, 1.0), 7)
		else:
			for f in 5:
				var a := f * TAU / 5.0 + rng.randf()
				BuildKit.box(self, Vector3(0.04, 0.01, 0.45), Vector3(x + cos(a) * 0.18, g + 0.2, z + sin(a) * 0.18), fern, false,
						Vector3(-35, -rad_to_deg(a) + 90.0, 0))
	# Tropfwasser am Eingang
	var drip := ParticlesKit.smoke()
	drip.name = "Drip"
	drip.amount = 4
	drip.lifetime = 0.9
	drip.preprocess = 1.0
	drip.initial_velocity_min = 0.0
	drip.initial_velocity_max = 0.02
	drip.gravity = Vector3(0, -9.0, 0)
	drip.scale_amount_min = 0.02
	drip.scale_amount_max = 0.03
	var dr := Gradient.new()
	dr.set_color(0, Color(0.8, 0.9, 1.0, 0.8))
	dr.set_color(dr.get_point_count() - 1, Color(0.8, 0.9, 1.0, 0.0))
	drip.color_ramp = dr
	drip.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drip.emission_box_extents = Vector3(0.1, 0.02, 0.8)
	drip.position = inner_point(X0 + 0.1, PI * 0.5) + Vector3(0, -0.1, 0)
	add_child(drip)



## Kreide auf den Fels malen: Decal, das von innen auf die Höhlenwand projiziert (side +1 = Wand bei +z, -1 = bei -z).
func _chalk(at: Vector3, side: float, kind: String, size: Vector2) -> void:
	var d := Decal.new()
	d.name = "Chalk_" + kind
	d.texture_albedo = _chalk_texture(kind)
	d.size = Vector3(size.x, 0.9, size.y)
	d.position = at - Vector3(0, 0, side * 0.25)
	d.rotation_degrees.x = -90.0 if side > 0.0 else 90.0
	d.modulate = Color(0.92, 0.92, 0.88, 0.85)
	d.upper_fade = 0.05
	d.lower_fade = 0.05
	add_child(d)


static var _chalk_cache := {}


static func _chalk_texture(kind: String) -> Texture2D:
	if _chalk_cache.has(kind):
		return _chalk_cache[kind]
	var w := 256
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var line := func(a: Vector2, b: Vector2, th: float) -> void:
		var n := int(a.distance_to(b) * 1.5) + 1
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			for dx in range(-int(th), int(th) + 1):
				for dy in range(-int(th), int(th) + 1):
					if dx * dx + dy * dy > th * th:
						continue
					var q := Vector2i(int(p.x) + dx, int(p.y) + dy)
					if q.x < 0 or q.y < 0 or q.x >= w or q.y >= h:
						continue
					# Kreide ist körnig: nicht jeder Punkt deckt
					if rng.randf() < 0.75:
						img.set_pixelv(q, Color(1, 1, 1, rng.randf_range(0.6, 1.0)))
	if kind == "tally":
		for g in 2:
			var x0 := 24 + g * 110
			for k in (4 if g == 0 else 3):
				line.call(Vector2(x0 + k * 16, 30 + rng.randi_range(-3, 3)), Vector2(x0 + k * 16 + rng.randi_range(-4, 4), 100), 2.5)
			if g == 0:
				line.call(Vector2(x0 - 8, 88), Vector2(x0 + 66, 40), 2.5)
	else:
		line.call(Vector2(20, 64), Vector2(220, 60), 4.0)
		line.call(Vector2(220, 60), Vector2(175, 25), 4.0)
		line.call(Vector2(220, 60), Vector2(178, 100), 4.0)
	var tex := ImageTexture.create_from_image(img)
	_chalk_cache[kind] = tex
	return tex



## Christian 15.12.: Am Eingang blieb man an der Bodenkante hängen und sah unter die Höhle. Eine Rampe aus Fels und Erde
## führt jetzt vom Gelände sanft auf den Höhlenboden (y = 0 bei X0), mit Schürze nach unten und eigener Kollision.
func _entrance_ramp(rock: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var len := 3.2
	var nx := 8
	var nz := 8
	var half_w := profile(X0).x * 1.15 + 0.4
	var grid: Array = []
	for i in nx + 1:
		var t := float(i) / nx                       # 0 = draußen, 1 = an der Bodenkante
		var x := X0 + 0.35 - len * (1.0 - t)
		var row: Array = []
		for j in nz + 1:
			var z := lerpf(-half_w, half_w, float(j) / nz)
			var g := _ground(x, z)
			var edge := 1.0 - pow(absf(z) / half_w, 4.0)   # zu den Seiten hin auf das Gelände zurück
			var y := lerpf(g, 0.0, smoothstep(0.0, 1.0, t) * edge) + 0.02
			y = maxf(y, g + 0.02)
			row.append(Vector3(x, y, z))
		grid.append(row)
	for i in nx:
		for j in nz:
			var a: Vector3 = grid[i][j]
			var b: Vector3 = grid[i + 1][j]
			var c: Vector3 = grid[i][j + 1]
			var d: Vector3 = grid[i + 1][j + 1]
			_quad(st, faces, a, b, c, d, Vector3.UP)
	# Schürze an der Vorderkante und den Seiten (verdeckt den Blick unter den Boden)
	for j in nz:
		var a: Vector3 = grid[nx][j]
		var c: Vector3 = grid[nx][j + 1]
		_quad(st, faces, a, a - Vector3(0, 1.5, 0), c, c - Vector3(0, 1.5, 0), Vector3(1, 0, 0))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "EntranceRamp"
	mi.mesh = st.commit()
	mi.material_override = rock
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "EntranceRampBody"
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	cs.shape = shape
	body.add_child(cs)
	add_child(body)
