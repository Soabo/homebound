class_name TentModel
extends RefCounted
## Iglu-Wurfzelt (Christian 12.12.: „schöner, wie ein Iglu-Wurfzelt“, grün). Kuppel mit fast quadratischem Grundriss,
## zwei Stangenbögen über die Ecken, dazwischen hängt die Plane leicht durch. D-förmiger Eingang vorn (+z) mit
## Reißverschluss-Saum und seitlich eingerollter Türplane, Lüftung hinten, Wanne (dunkler unterer Rand), Abspannleinen
## mit Heringen. Außen- und Innenhaut getrennt: außen bleibt Schnee liegen, innen ist die Plane heller (durchscheinend).
## Auch vom Wechselbalg benutzt (falsches zweites Zelt): doors = 2 (deutlicher Fehler), poles = false (feiner Fehler).

const GREEN := Color(0.36, 0.5, 0.3)
const N_THETA := 112
const N_T := 32
const DOOR_W := 0.42      ## halbe Breite des Eingangs am Boden
const DOOR_H := 0.98      ## Höhe des Eingangs
const SQUARE := 3.2       ## Grundriss: 2 = Ellipse, größer = eckiger

static var _mats: Dictionary = {}


## Baut das Zelt unter parent. size = Breite (x), Höhe (y), Länge (z). Gibt den Knoten zurück.
static func build(parent: Node3D, size: Vector3, opts: Dictionary = {}) -> Node3D:
	var root := Node3D.new()
	root.name = String(opts.get("name", "Tent"))
	parent.add_child(root)
	var torn := bool(opts.get("torn", false))
	var doors: int = int(opts.get("doors", 1))
	var a := size.x * 0.5
	var b := size.z * 0.5
	var h := size.y
	var outer := _mat("outer")
	var inner := _mat("inner")
	var band := _mat("band")
	_skin(root, a, b, h, torn, doors, outer, band, false)
	_skin(root, a, b, h, torn, doors, inner, inner, true)
	# Boden (Wanne), dunkel
	_floor(root, a, b)
	for d in doors:
		var front := 1.0 if d == 0 else -1.0
		_door_trim(root, a, b, h, front, torn and front > 0.0)
	if bool(opts.get("poles", true)):
		_poles(root, a, b, h, torn)
	_vent(root, a, b, h, torn)
	if bool(opts.get("guys", true)):
		_guy_lines(root, a, b, h)
	if torn:
		_tatters(root, a, b, h)
	return root


static func _mat(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var m: StandardMaterial3D
	match kind:
		"outer":
			m = BuildKit.tex_mat("fabric", 0.35, GREEN, 0.75).duplicate() as StandardMaterial3D
			SnowCover.register(m)
		"inner":
			# innen heller und leicht durchscheinend wirkend (Tageslicht durch die Plane)
			m = BuildKit.tex_mat("fabric", 0.35, Color(0.55, 0.68, 0.45), 0.9).duplicate() as StandardMaterial3D
			m.emission_enabled = true
			m.emission = Color(0.06, 0.09, 0.05)
		"band":
			m = BuildKit.tex_mat("fabric", 0.3, Color(0.17, 0.2, 0.16), 0.6).duplicate() as StandardMaterial3D
			SnowCover.register(m)
		"pole":
			m = BuildKit.color_mat(Color(0.16, 0.17, 0.18), 0.35, 0.5)
		"zip":
			m = BuildKit.color_mat(Color(0.12, 0.13, 0.12), 0.5, 0.2)
		"rope":
			m = BuildKit.color_mat(Color(0.78, 0.72, 0.5), 0.9)
		"peg":
			m = BuildKit.color_mat(Color(0.62, 0.62, 0.6), 0.35, 0.8)
		"mesh":
			m = BuildKit.color_mat(Color(0.08, 0.09, 0.08, 0.8), 0.9)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"floor":
			m = BuildKit.tex_mat("fabric", 0.3, Color(0.2, 0.23, 0.2), 0.7).duplicate() as StandardMaterial3D
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[kind] = m
	return m


# --- Form -----------------------------------------------------------------------

## Punkt auf der Kuppel: theta = Winkel im Grundriss (0 = +x, PI/2 = +z vorn), t = 0 Boden … 1 Scheitel.
static func surface(a: float, b: float, h: float, theta: float, t: float) -> Vector3:
	var c := cos(theta)
	var s := sin(theta)
	var r := 1.0 / pow(pow(absf(c), SQUARE) + pow(absf(s), SQUARE), 1.0 / SQUARE)
	var lift := t * PI * 0.5
	var spread := pow(cos(lift), 0.72)
	# zwischen den Stangen (die über die Ecken laufen) hängt die Plane etwas durch
	var sag := 1.0 - 0.06 * pow(cos(2.0 * theta), 2.0) * sin(t * PI)
	var top := 1.0 - 0.05 * pow(cos(2.0 * theta), 2.0) * pow(t, 3.0)
	return Vector3(a * r * c * spread * sag, h * sin(lift) * top, b * r * s * spread * sag)


## Liegt (x, y) im D-förmigen Eingang? front = +1 vorn (+z), -1 hinten.
static func in_door(p: Vector3, front: float) -> bool:
	if p.z * front <= 0.05:
		return false
	if p.y >= DOOR_H:
		return false
	var hw := DOOR_W * sqrt(maxf(0.0, 1.0 - pow(p.y / DOOR_H, 2.4)))
	return absf(p.x) < hw


## Punkt auf der Vorderseite der Kuppel bei x, y (für den Saum des Eingangs).
static func front_point(a: float, b: float, h: float, x: float, y: float, front: float) -> Vector3:
	var t := asin(clampf(y / h, 0.0, 0.999)) / (PI * 0.5)
	var lo := 0.05
	var hi := PI - 0.05
	for i in 24:
		var mid := (lo + hi) * 0.5
		var px := surface(a, b, h, mid if front > 0.0 else -mid, t).x
		if px > x:
			lo = mid
		else:
			hi = mid
	var th := (lo + hi) * 0.5
	var p := surface(a, b, h, th if front > 0.0 else -th, t)
	return Vector3(x, y, p.z)


## Eingeknickte Seite (zerrissen): rechts sackt die Kuppel zusammen.
static func _collapse(p: Vector3, a: float) -> Vector3:
	var k := smoothstep(-0.2 * a, 0.6 * a, p.x)
	return Vector3(p.x + k * 0.12, p.y * (1.0 - 0.5 * k), p.z)


static func _skin(root: Node3D, a: float, b: float, h: float, torn: bool, doors: int, mat: Material, band_mat: Material, inside: bool) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sb := SurfaceTool.new()
	sb.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array = []
	for j in N_T + 1:
		var row: Array[Vector3] = []
		var t := float(j) / N_T
		for i in N_THETA:
			var p := surface(a, b, h, TAU * float(i) / N_THETA, t)
			if inside:
				p = Vector3(p.x * 0.985, p.y - 0.012, p.z * 0.985)
			if torn:
				p = _collapse(p, a)
			row.append(p)
		grid.append(row)
	var band_h := 0.13
	for j in N_T:
		for i in N_THETA:
			var i2 := (i + 1) % N_THETA
			var p00: Vector3 = grid[j][i]
			var p01: Vector3 = grid[j][i2]
			var p10: Vector3 = grid[j + 1][i]
			var p11: Vector3 = grid[j + 1][i2]
			var c := (p00 + p01 + p10 + p11) * 0.25
			# Eingang (Vorder- und ggf. Rückseite) frei lassen – vor dem Einknicken prüfen
			var raw := surface(a, b, h, TAU * (float(i) + 0.5) / N_THETA, (float(j) + 0.5) / N_T)
			if in_door(raw, 1.0) or (doors > 1 and in_door(raw, -1.0)):
				continue
			# Riss auf der rechten Seite
			if torn and raw.x > 0.35 * a and absf(raw.z) < 0.45 * b and raw.y > 0.25 * h and raw.y < 0.85 * h:
				continue
			var tool := sb if c.y < band_h and not inside else st
			var tri := [p00, p11, p10, p00, p01, p11] if not inside else [p00, p10, p11, p00, p11, p01]
			for k in 6:
				tool.add_vertex(tri[k])
	for pair: Array in [[st, mat, "Canvas"], [sb, band_mat, "Band"]]:
		var tool: SurfaceTool = pair[0]
		tool.generate_normals()
		var mesh := tool.commit()
		if mesh.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.name = String(pair[2]) + ("In" if inside else "")
		mi.mesh = mesh
		mi.material_override = pair[1]
		if inside:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		root.add_child(mi)


static func _floor(root: Node3D, a: float, b: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 48
	for i in n:
		var p0 := surface(a, b, 1.0, TAU * i / n, 0.0) * Vector3(0.99, 0, 0.99)
		var p1 := surface(a, b, 1.0, TAU * (i + 1) / n, 0.0) * Vector3(0.99, 0, 0.99)
		for p: Vector3 in [Vector3.ZERO, p0, p1]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p + Vector3(0, 0.012, 0))
	var mi := MeshInstance3D.new()
	mi.name = "Floor"
	mi.mesh = st.commit()
	mi.material_override = _mat("floor")
	root.add_child(mi)


## Saum um den Eingang (Reißverschluss), eingerollte Türplane links, zwei Bändel; hinten nur Saum.
static func _door_trim(root: Node3D, a: float, b: float, h: float, front: float, torn: bool) -> void:
	var pts := PackedVector3Array()
	var n := 22
	for k in n + 1:
		var u := -1.0 + 2.0 * float(k) / n
		var y := DOOR_H * (1.0 - pow(absf(u), 1.6)) if absf(u) < 1.0 else 0.0
		y = maxf(y, 0.02)
		var x := DOOR_W * sqrt(maxf(0.0, 1.0 - pow(y / DOOR_H, 2.4))) * signf(u)
		if absf(u) > 0.999:
			x = DOOR_W * signf(u)
			y = 0.02
		var p := front_point(a, b, h, x, y, front)
		pts.append(p + Vector3(0, 0, front * 0.008))
	if torn:
		for k in pts.size():
			pts[k] = _collapse(pts[k], a)
	HandKit.tube(root, pts, 0.026, _mat("band"), 6)
	HandKit.tube(root, pts, 0.012, _mat("zip"), 5)
	# Saum auch innen (deckt die Kante der Innenhaut ab)
	var inner_pts := PackedVector3Array()
	for p in pts:
		inner_pts.append(p - Vector3(0, 0, front * 0.03))
	HandKit.tube(root, inner_pts, 0.03, _mat("band"), 6)
	if front < 0.0:
		return
	# eingerollte Türplane an der linken Seite des Eingangs
	var roll := PackedVector3Array()
	for k in 9:
		var y := 0.05 + float(k) / 8.0 * DOOR_H * 0.8
		var x := -DOOR_W * sqrt(maxf(0.0, 1.0 - pow(y / DOOR_H, 2.4))) - 0.07
		roll.append(front_point(a, b, h, x, y, front) + Vector3(0, 0, 0.05))
	HandKit.tube(root, roll, 0.055, _mat("outer"), 8)
	for y: float in [0.3, 0.65]:
		var x := -DOOR_W * sqrt(maxf(0.0, 1.0 - pow(y / DOOR_H, 2.4))) - 0.07
		var c := front_point(a, b, h, x, y, front) + Vector3(0, 0, 0.05)
		BuildKit.box(root, Vector3(0.13, 0.02, 0.13), c, _mat("zip"), false)
	# kleines Regendach über dem Eingang
	var top := front_point(a, b, h, 0.0, DOOR_H + 0.06, front)
	if torn:
		top = _collapse(top, a) - Vector3(0, 0.03, 0)
	BuildKit.box(root, Vector3(DOOR_W * 1.5, 0.015, 0.22), top + Vector3(0, 0.02, 0.1), _mat("outer"), false, Vector3(16, 0, -14 if torn else 0))   # fällt nach vorn ab


## Zwei Stangenbögen über die Ecken, mit Clips; Füße in Ösen.
static func _poles(root: Node3D, a: float, b: float, h: float, torn: bool) -> void:
	for d: float in [PI * 0.25, PI * 0.75]:
		var pts := PackedVector3Array()
		var n := 24
		for k in n + 1:
			var u := float(k) / n
			var th := d if u <= 0.5 else d + PI
			var t := u * 2.0 if u <= 0.5 else (1.0 - u) * 2.0
			var p := surface(a, b, h, th, t)
			p = Vector3(p.x * 1.012, p.y + 0.012, p.z * 1.012)
			if torn:
				p = _collapse(p, a)
			pts.append(p)
		HandKit.tube(root, pts, 0.011, _mat("pole"), 6)
		for k in range(2, n - 1, 3):
			var out := Vector3(pts[k].x, 0.0, pts[k].z).normalized() * 0.012 + Vector3(0, 0.008, 0)
			BuildKit.box(root, Vector3(0.03, 0.018, 0.03), pts[k] + out, _mat("zip"), false)
		for p: Vector3 in [pts[0], pts[n]]:
			BuildKit.cylinder(root, 0.02, 0.05, p + Vector3(0, 0.02, 0), _mat("pole"), false, Vector3.ZERO, -1.0, 8)
	# Kreuzung der Stangen am Scheitel (Klemme), deckt die Spitze ab
	var apex := surface(a, b, h, 0.0, 1.0) + Vector3(0, 0.014, 0)
	if torn:
		apex = _collapse(apex, a)
	BuildKit.cylinder(root, 0.045, 0.025, apex, _mat("band"), false, Vector3.ZERO, -1.0, 10)


## Lüftungsfenster hinten oben (dunkles Netz mit Saum).
static func _vent(root: Node3D, a: float, b: float, h: float, torn := false) -> void:
	var p := surface(a, b, h, -PI * 0.5, 0.62)
	var d := surface(a, b, h, -PI * 0.5, 0.66) - surface(a, b, h, -PI * 0.5, 0.58)
	var out := Vector3(0, d.z, -d.y).normalized()   # senkrecht zur Plane, nach außen (hinten)
	var holder := Node3D.new()
	holder.position = p + out * 0.012
	holder.basis = Basis.looking_at(out, Vector3.UP)
	if torn:
		# der eingeknickten Plane folgen (22.12.: die Lüftung stand frei über dem zusammengefallenen Zelt)
		var c := _collapse(p, a)
		var ex := (_collapse(p + Vector3(0.2, 0, 0), a) - _collapse(p - Vector3(0.2, 0, 0), a)).normalized()
		var up2 := (_collapse(p + d, a) - _collapse(p - d, a)).normalized()
		var nrm := up2.cross(ex).normalized()
		if nrm.dot(out) < 0.0:
			nrm = -nrm
		holder.position = c + nrm * 0.012
		holder.basis = Basis.looking_at(nrm, up2)
	root.add_child(holder)
	BuildKit.box(holder, Vector3(0.42, 0.2, 0.01), Vector3.ZERO, _mat("mesh"), false)
	BuildKit.box(holder, Vector3(0.46, 0.24, 0.006), Vector3(0, 0, 0.004), _mat("band"), false)


## Abspannleinen von halber Höhe an den Ecken schräg zu Heringen.
static func _guy_lines(root: Node3D, a: float, b: float, h: float) -> void:
	for d: float in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
		var from := surface(a, b, h, d, 0.5) * Vector3(1.01, 1.0, 1.01)
		var base := surface(a, b, h, d, 0.0)
		var peg := base + Vector3(base.x, 0, base.z).normalized() * 0.75
		HandKit.tube(root, PackedVector3Array([from, peg + Vector3(0, 0.06, 0)]), 0.004, _mat("rope"), 4)
		BuildKit.cylinder(root, 0.008, 0.16, peg + Vector3(0, 0.03, 0), _mat("peg"), false, Vector3(0, 0, 18), -1.0, 6)
		# Hering an der Ecke
		BuildKit.cylinder(root, 0.007, 0.12, base * Vector3(1.04, 0, 1.04) + Vector3(0, 0.03, 0), _mat("peg"), false, Vector3(0, 0, -12), -1.0, 6)


## Zerrissen: Fetzen hängen am Riss herunter.
static func _tatters(root: Node3D, a: float, b: float, h: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1212
	for k in 7:
		var z := rng.randf_range(-0.4, 0.4) * b
		var y := rng.randf_range(0.3, 0.8) * h
		var th := atan2(z / b, 1.0)
		var p := _collapse(surface(a, b, h, th, asin(clampf(y / h, 0.0, 0.99)) / (PI * 0.5)), a)
		BuildKit.box(root, Vector3(0.015, rng.randf_range(0.25, 0.5), rng.randf_range(0.08, 0.18)), p + Vector3(0.03, -0.12, 0), _mat("outer"), false,
				Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-35, 10)))
