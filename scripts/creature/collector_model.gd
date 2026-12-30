class_name CollectorModel
extends Node3D
## Gestalt des Sammlers (24.12.2026), ganz aus Code: fast fünf Meter hoch, dürr, Haut wie tote Rinde – zwischen Stämmen kaum zu
## sehen. Kein Gesicht: an seiner Stelle ein tiefer, gefalteter Trichter – der ganze Kopf ist ein Ohr. Knie nach hinten, Hände bis unter die Knie.
## Ein durchgehendes Netz auf einem Skelett ohne Elternknochen: `pose()` rechnet jedes Bild die Lage aller Knochen im Modellraum aus
## (Füße stehen fest auf dem Boden, Beine und Arme über Zwei-Glieder-Rechnung). Blick nach +z, Füße auf y = 0.
## Seit 30.12.2026 trägt Christians Modell die Haltung (`CollectorRig`); das Netz aus Code ist nur noch Ersatz, falls die Datei fehlt.

const THIGH := 1.22
const SHIN := 1.3
const UPPER := 1.12
const FORE := 1.2
const HIP_Y := 2.42
const SP1 := 0.42      ## Becken → Lende
const SP2 := 0.62      ## Lende → Brust (Schulterhöhe)
const NK1 := 0.38
const NK2 := 0.36
const HEAD := 0.5
const HIP_X := 0.15
const SHO_X := 0.27
const STAND := HIP_Y + SP1 + SP2 + NK1 + NK2 + HEAD   ## 4,70

const BONES := ["hips", "lumbar", "chest", "neck1", "neck2", "head", "thigh_l", "shin_l", "foot_l", "thigh_r", "shin_r", "foot_r",
	"upper_l", "fore_l", "hand_l", "upper_r", "fore_r", "hand_r"]

var skel: Skeleton3D
var mesh: MeshInstance3D
var rig: CollectorRig
var hip_x := HIP_X * 1.25      ## halber Abstand der Füße im Stehen
var _rest: Dictionary = {}
var _id: Dictionary = {}

## Haltung (0..1 / Grad) – setzt der Sammler, hier wird nur gerechnet
var bend: float = 0.0           ## 0 = aufrecht, 1 = tief heruntergebeugt (Kopf auf etwa 1,3 m)
var look: float = 0.0           ## Kopf zur Seite (rad)
var ground: float = 1.0         ## beim Bücken: 1 = Ohr zum Boden, 0 = Ohr nach vorn (in ein Versteck hinein)
var tilt: float = 0.0           ## Kopf schief – ein Ohr nach unten (rad)
var sway: float = 0.0           ## Schwanken
var arm_swing: float = 0.0      ## -1..1, gegengleich
var reach: Vector3 = Vector3.INF   ## Ziel der rechten Hand (Modellraum)
var reach_weight: float = 0.0
var feet: Array[Vector3] = [Vector3(HIP_X, 0, 0), Vector3(-HIP_X, 0, 0)]     ## links (+x), rechts (Modellraum, Knöchel ~ Boden)
var head_pos := Vector3(0, 4.4, 0)     ## nach pose(): Kopfmitte im Modellraum


func _ready() -> void:
	if CollectorRig.available():
		rig = CollectorRig.new()
		add_child(rig)
		rig.setup(CollectorConfig.get_default().height)
		hip_x = rig.hip_x * 1.15
	else:
		_build()
	pose()


static func _joints() -> Dictionary:
	var y := HIP_Y
	var j := {"hips": Vector3(0, y, 0), "lumbar": Vector3(0, y + SP1, 0), "chest": Vector3(0, y + SP1 + SP2, 0)}
	j["neck1"] = j["chest"] + Vector3(0, 0.02, 0)
	j["neck2"] = j["neck1"] + Vector3(0, NK1, 0)
	j["head"] = j["neck2"] + Vector3(0, NK2, 0)
	for s: Array in [["l", 1.0], ["r", -1.0]]:
		var n: String = s[0]
		var x: float = s[1]
		j["thigh_" + n] = Vector3(x * HIP_X, y, 0)
		j["shin_" + n] = Vector3(x * HIP_X, y - THIGH, 0)
		j["foot_" + n] = Vector3(x * HIP_X, y - THIGH - SHIN + 0.22, 0)
		j["upper_" + n] = Vector3(x * SHO_X, y + SP1 + SP2 - 0.06, 0)
		j["fore_" + n] = j["upper_" + n] - Vector3(0, UPPER, 0)
		j["hand_" + n] = j["fore_" + n] - Vector3(0, FORE, 0)
	return j


# --- Netz ----------------------------------------------------------------------------------------------

var _st: SurfaceTool
var _rng := RandomNumberGenerator.new()


## Schlauch entlang gerader oder gebogener Stützpunkte. ctrl: [Punkt, Radius (Vector2 breit/tief)], bones: [[Name, ab Länge (m)], …],
## blend = weicher Übergang um jedes Gelenk (m). ridge = Tiefe der Rindenfurchen (Anteil des Radius).
func _tube(ctrl: Array, bones: Array, sides: int, blend: float, ridge: float, step: float = 0.05, cap: bool = true) -> void:
	var pts: Array = []
	for c: Array in ctrl:
		pts.append(c[0])
	var fine := FleshKit.smooth(pts, 10)
	# Länge entlang der Kurve und Radius je Punkt
	var lens := PackedFloat32Array([0.0])
	for i in range(1, fine.size()):
		lens.append(lens[i - 1] + fine[i].distance_to(fine[i - 1]))
	var total := lens[lens.size() - 1]
	var n := maxi(int(total / step), 3)
	var rings: Array = []
	var phase := _rng.randf() * TAU
	var up := Vector3(0, 0, 1)
	var k := 0
	for i in n + 1:
		var l := total * i / n
		while k < lens.size() - 2 and lens[k + 1] < l:
			k += 1
		var f := clampf((l - lens[k]) / maxf(lens[k + 1] - lens[k], 0.0001), 0.0, 1.0)
		var p := fine[k].lerp(fine[k + 1], f)
		var t := (fine[k + 1] - fine[k]).normalized()
		var u := (up - t * up.dot(t))
		if u.length() < 0.05:
			u = Vector3(0, 1, 0) - t * t.y
		u = u.normalized()
		var side := t.cross(u).normalized()
		var g := (float(k) + f) / 10.0
		var a := mini(int(g), ctrl.size() - 1)
		var b := mini(a + 1, ctrl.size() - 1)
		var r: Vector2 = (ctrl[a][1] as Vector2).lerp(ctrl[b][1], smoothstep(0.0, 1.0, g - a))
		# Gewichte
		var bi := 0
		for q in bones.size():
			if l >= float(bones[q][1]):
				bi = q
		var w := {}
		w[bones[bi][0]] = 1.0
		if bi > 0 and l - float(bones[bi][1]) < blend:
			var e := 0.5 + 0.5 * (l - float(bones[bi][1])) / blend
			w = {bones[bi][0]: e, bones[bi - 1][0]: 1.0 - e}
		elif bi < bones.size() - 1 and float(bones[bi + 1][1]) - l < blend:
			var e := 0.5 + 0.5 * (float(bones[bi + 1][1]) - l) / blend
			w = {bones[bi][0]: e, bones[bi + 1][0]: 1.0 - e}
		var ring := {"p": p, "w": w, "l": l, "v": [], "c": []}
		for s in sides:
			var an := TAU * s / sides
			# Furchen längs, dazu Knoten und Narben
			var gr := sin(an * 5.0 + phase + sin(l * 3.1 + phase) * 1.4) * 0.6 + sin(an * 9.0 - phase * 2.0 + l * 2.3) * 0.4
			var kn := maxf(0.0, sin(l * 7.3 + phase * 3.0 + an) * sin(l * 3.7 - phase + an * 2.0) - 0.55) * 1.3
			var m := 1.0 + ridge * (gr + kn)
			var q := p + (side * cos(an) * r.x + u * sin(an) * r.y) * m
			var col := Color.WHITE
			if _pit_on:
				var hit := _pit(q, p)
				q = hit[0]
				col = hit[1]
			(ring["v"] as Array).append(q)
			(ring["c"] as Array).append(col)
		rings.append(ring)
	for i in n:
		for s in sides:
			var s1 := (s + 1) % sides
			_quad(rings, i, s, s1, sides)
	if cap:
		for e: int in [0, n]:
			var o: int = 1 if e == 0 else n - 1
			var c: Vector3 = rings[e]["p"] + (rings[e]["p"] - rings[o]["p"]).normalized() * 0.02
			for s in sides:
				var s1 := (s + 1) % sides
				var tri := [[c, rings[e], 0.5], [rings[e]["v"][s1 if e == 0 else s], rings[e], 0.0], [rings[e]["v"][s if e == 0 else s1], rings[e], 1.0]]
				for q: Array in tri:
					_vert(q[0], q[1]["w"], Vector2(q[2] * 0.1, q[1]["l"]))


func _quad(rings: Array, i: int, s: int, s1: int, sides: int) -> void:
	var a: Dictionary = rings[i]
	var b: Dictionary = rings[i + 1]
	var u0 := float(s) / sides
	var u1 := float(s + 1) / sides
	var corners := [[a, s, u0], [a, s1, u1], [b, s1, u1], [a, s, u0], [b, s1, u1], [b, s, u0]]
	for q: Array in corners:
		_vert(q[0]["v"][q[1]], q[0]["w"], Vector2(q[2] * _u_scale, float(q[0]["l"]) * 0.8), q[0]["c"][q[1]])


var _u_scale := 1.0
var _pit_on := false


## Der Trichter vorn am Kopf: Punkte in einem hohen Oval rücken nach innen, in Falten wie bei einem Ohr, und werden dunkel.
func _pit(q: Vector3, axis: Vector3) -> Array:
	var c: Vector3 = _rest["head"] + Vector3(0, 0.25, 0)
	if q.z < axis.z:
		return [q, Color.WHITE]
	var e := Vector2((q.x - 0.004) / 0.1, (q.y - c.y) / 0.205)
	e.x += sin(e.y * 2.6) * 0.12      # etwas verzogen
	var d := e.length()
	if d > 1.25:
		return [q, Color.WHITE]
	var rim := exp(-pow((d - 0.98) / 0.13, 2.0)) * 0.026
	var deep := smoothstep(0.95, 0.12, d)
	var fold := sin(d * 17.0 + e.y * 2.2 + e.x * 1.5) * 0.011 * smoothstep(0.12, 0.5, d) * smoothstep(1.0, 0.8, d)
	var z := q.z + rim + fold - deep * 0.21
	var dark := 1.0 - 0.93 * smoothstep(1.0, 0.45, d)
	return [Vector3(q.x * (1.0 + rim * 1.5), q.y, z), Color(dark, dark * 0.95, dark * 0.93)]


func _vert(p: Vector3, w: Dictionary, uv: Vector2, col: Color = Color.WHITE) -> void:
	var bi := PackedInt32Array([0, 0, 0, 0])
	var bw := PackedFloat32Array([0, 0, 0, 0])
	var n := 0
	for b: String in w:
		bi[n] = _id[b]
		bw[n] = w[b]
		n += 1
	_st.set_bones(bi)
	_st.set_weights(bw)
	_st.set_uv(uv)
	_st.set_color(col)
	_st.add_vertex(p)


func _build() -> void:
	_rng.seed = 2412
	skel = Skeleton3D.new()
	skel.name = "Skeleton"
	add_child(skel)
	_rest = _joints()
	for b: String in BONES:
		_id[b] = skel.add_bone(b)
		skel.set_bone_rest(_id[b], Transform3D(Basis(), _rest[b]))
	skel.reset_bone_poses()
	_st = SurfaceTool.new()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS)
	_body()
	_st.index()
	_st.generate_normals()
	_st.generate_tangents()
	var am := _st.commit()
	am.surface_set_material(0, _skin_mat())
	mesh = MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = am
	skel.add_child(mesh)
	mesh.skeleton = NodePath("..")
	mesh.skin = skel.create_skin_from_rest_transforms()
	mesh.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 7, 8))


static func _skin_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var base := "res://assets/textures/ground/bark_dead_"
	if ResourceLoader.exists(base + "color.jpg"):
		m.albedo_texture = load(base + "color.jpg")
		m.normal_enabled = true
		m.normal_texture = load(base + "normal.jpg")
		m.normal_scale = 1.1
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.5, 0.52, 0.52)
	m.roughness = 0.82
	m.metallic_specular = 0.35
	m.uv1_scale = Vector3(1.0, 1.0, 1.0)
	m.rim_enabled = true
	m.rim = 0.1
	m.rim_tint = 0.6
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _v(x: float, y: float) -> Vector2:
	return Vector2(x, y)


func _body() -> void:
	var j := _rest
	# Rumpf: schmales Becken, eingefallener Bauch, langer Brustkorb, Hals, Kopf ohne Gesicht
	var h: Vector3 = j["hips"]
	var hd: Vector3 = j["head"]
	_u_scale = 1.0
	_tube([
		[h + Vector3(0, -0.2, 0), _v(0.07, 0.06)], [h + Vector3(0, -0.04, -0.01), _v(0.17, 0.12)], [h + Vector3(0, 0.12, -0.02), _v(0.13, 0.1)],
		[h + Vector3(0, 0.36, -0.03), _v(0.085, 0.075)], [h + Vector3(0, 0.6, -0.03), _v(0.15, 0.12)], [h + Vector3(0, 0.86, -0.04), _v(0.2, 0.15)],
		[h + Vector3(0, 1.02, -0.03), _v(0.19, 0.12)], [h + Vector3(0, 1.12, -0.01), _v(0.09, 0.08)],
		[h + Vector3(0, 1.3, 0.0), _v(0.062, 0.062)], [h + Vector3(0, 1.55, 0.0), _v(0.055, 0.058)], [hd + Vector3(0, -0.05, 0.0), _v(0.06, 0.065)],
		[hd + Vector3(0, 0.03, 0.0), _v(0.05, 0.055)],
	], [["hips", 0.0], ["lumbar", 0.2 + SP1], ["chest", 0.2 + SP1 + SP2 * 0.75], ["neck1", 0.2 + SP1 + SP2 + 0.05], ["neck2", 0.2 + SP1 + SP2 + NK1], ["head", 0.2 + SP1 + SP2 + NK1 + NK2 + 0.02]],
		18, 0.16, 0.07, 0.035)
	_pit_on = true
	_tube([[hd + Vector3(0, -0.1, -0.005), _v(0.055, 0.058)], [hd + Vector3(0, 0.0, 0.0), _v(0.078, 0.088)], [hd + Vector3(0, 0.12, 0.012), _v(0.114, 0.13)], [hd + Vector3(0, 0.27, 0.015), _v(0.122, 0.148)],
		[hd + Vector3(0, 0.41, 0.0), _v(0.1, 0.125)], [hd + Vector3(0, 0.5, -0.03), _v(0.055, 0.07)], [hd + Vector3(0, 0.535, -0.045), _v(0.012, 0.014)]], [["head", 0.0]], 44, 0.05, 0.045, 0.014)
	_pit_on = false
	# Rippen und Wirbel, die durch die Haut drücken
	_u_scale = 0.3
	for i in 6:
		var y := h.y + 0.62 + i * 0.075
		var w := 0.142 + 0.045 * sin(PI * (i + 1) / 7.0)
		for sx: float in [-1.0, 1.0]:
			_tube([[Vector3(sx * 0.03, y + 0.05, -0.17), _v(0.01, 0.01)], [Vector3(sx * w, y + 0.02, -0.07), _v(0.017, 0.017)],
				[Vector3(sx * w * 0.95, y - 0.02, 0.05), _v(0.017, 0.017)], [Vector3(sx * 0.05, y - 0.05, 0.095), _v(0.008, 0.008)]], [["chest" if i > 1 else "lumbar", 0.0]], 6, 0.1, 0.0, 0.05)
	for i in 13:
		var y := h.y + 0.05 + i * 0.085
		var bn := "hips" if i < 4 else ("lumbar" if i < 9 else "chest")
		var t := y - h.y
		var bz := -0.025 - lerpf(lerpf(0.11, 0.075, smoothstep(0.05, 0.36, t)), 0.15, smoothstep(0.36, 0.86, t)) * 0.97   # Rückenfläche
		_tube([[Vector3(0, y - 0.035, bz + 0.012), _v(0.014, 0.012)], [Vector3(0, y, bz - 0.012), _v(0.026, 0.022)], [Vector3(0, y + 0.04, bz + 0.012), _v(0.012, 0.01)]],
			[[bn, 0.0]], 6, 0.05, 0.0, 0.03)
	for s: Array in [["l", 1.0], ["r", -1.0]]:
		var n: String = s[0]
		var x: float = s[1]
		_u_scale = 0.8
		# Bein: Hüfte → Knie → Knöchel, unten auslaufend wie eine Wurzel
		var t: Vector3 = j["thigh_" + n]
		_tube([[t + Vector3(-x * 0.05, 0.1, 0), _v(0.035, 0.045)], [t + Vector3(0, -0.06, 0), _v(0.082, 0.1)], [t + Vector3(0, -0.6, 0), _v(0.062, 0.075)],
			[t + Vector3(0, -THIGH + 0.1, 0), _v(0.05, 0.055)], [t + Vector3(0, -THIGH, -0.01), _v(0.066, 0.078)], [t + Vector3(0, -THIGH - 0.12, 0), _v(0.05, 0.06)],
			[t + Vector3(0, -THIGH - 0.45, 0), _v(0.05, 0.066)], [t + Vector3(0, -THIGH - 0.85, 0), _v(0.036, 0.04)], [j["foot_" + n] + Vector3(0, 0.0, 0), _v(0.042, 0.046)],
			[j["foot_" + n] + Vector3(0, -0.12, 0.02), _v(0.05, 0.07)]],
			[["thigh_" + n, 0.0], ["shin_" + n, 0.1 + THIGH], ["foot_" + n, 0.1 + THIGH + SHIN - 0.24]], 14, 0.13, 0.09, 0.04)
		# Zehen: vier lange, wurzelartig gespreizt
		_u_scale = 0.3
		var f: Vector3 = j["foot_" + n] + Vector3(0, -0.12, 0.02)
		for q in 5:
			var an := deg_to_rad([-38.0, -12.0, 14.0, 42.0, 178.0][q])
			var d := Vector3(sin(an) * (1.0 if x > 0 else -1.0), 0, cos(an))
			var ln: float = [0.26, 0.34, 0.33, 0.25, 0.17][q]
			_tube([[f, _v(0.034, 0.034)], [f + d * ln * 0.4 + Vector3(0, -0.015, 0), _v(0.026, 0.024)], [f + d * ln * 0.75 + Vector3(0, -0.06, 0), _v(0.018, 0.016)], [f + d * ln + Vector3(0, -0.09, 0), _v(0.006, 0.006)]],
				[["foot_" + n, 0.0]], 7, 0.05, 0.05, 0.05)
		# Arm
		_u_scale = 0.7
		var a: Vector3 = j["upper_" + n]
		_tube([[a + Vector3(-x * 0.12, 0.05, -0.01), _v(0.05, 0.05)], [a, _v(0.07, 0.07)], [a + Vector3(0, -0.2, 0), _v(0.052, 0.058)], [a + Vector3(0, -0.7, 0), _v(0.036, 0.04)],
			[a + Vector3(0, -UPPER, 0), _v(0.047, 0.05)], [a + Vector3(0, -UPPER - 0.25, 0), _v(0.043, 0.048)], [a + Vector3(0, -UPPER - 0.8, 0), _v(0.028, 0.03)],
			[j["hand_" + n], _v(0.032, 0.026)], [j["hand_" + n] + Vector3(0, -0.12, 0), _v(0.052, 0.024)]],
			[["upper_" + n, 0.0], ["fore_" + n, 0.13 + UPPER], ["hand_" + n, 0.13 + UPPER + FORE - 0.02]], 12, 0.11, 0.08, 0.04)
		# Finger: fünf, jeder fast einen halben Meter
		_u_scale = 0.25
		var hp: Vector3 = j["hand_" + n] + Vector3(0, -0.1, 0)
		for q in 5:
			var off := (q - 1.5) * 0.026 if q < 4 else -0.036
			var ln: float = [0.44, 0.5, 0.48, 0.38, 0.27][q]
			var sp := off * 1.1
			var z0 := 0.0 if q < 4 else 0.03
			var b := hp + Vector3(off * x, 0.0 if q < 4 else 0.05, z0 * 0.3)
			_tube([[b, _v(0.017, 0.017)], [b + Vector3(sp * x, -ln * 0.36, 0.012 + z0), _v(0.0155, 0.0155)], [b + Vector3(sp * 1.6 * x, -ln * 0.68, 0.045 + z0), _v(0.0125, 0.0125)], [b + Vector3(sp * 1.8 * x, -ln, 0.105 + z0), _v(0.004, 0.004)]],
				[["hand_" + n, 0.0]], 7, 0.05, 0.05, 0.04)


# --- Haltung ------------------------------------------------------------------------------------------

func _put(b: String, origin: Vector3, basis: Basis) -> void:
	skel.set_bone_pose_position(_id[b], origin)
	skel.set_bone_pose_rotation(_id[b], basis.get_rotation_quaternion())


## Kürzeste Drehung von a nach b
static func _arc(a: Vector3, b: Vector3) -> Basis:
	var c := a.cross(b)
	if c.length() < 0.0001:
		return Basis() if a.dot(b) > 0.0 else Basis(Vector3.RIGHT, PI)
	return Basis(c.normalized(), a.angle_to(b))


## Mittelgelenk für zwei Glieder l1, l2 von a nach c, gebeugt in Richtung `pole`.
static func _mid(a: Vector3, c: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := c - a
	var len := clampf(d.length(), absf(l1 - l2) + 0.02, l1 + l2 - 0.005)
	var n := d.normalized()
	var x := (l1 * l1 - l2 * l2 + len * len) / (2.0 * len)
	var h := sqrt(maxf(l1 * l1 - x * x, 0.0))
	var p := (pole - n * pole.dot(n))
	p = p.normalized() if p.length() > 0.001 else Vector3(0, 0, -1)
	return a + n * x + p * h


## Glied von a nach b (Ruhe zeigt nach unten), Vorderseite möglichst nach `front`.
static func _limb_basis(a: Vector3, b: Vector3, front: Vector3) -> Basis:
	var y := (a - b).normalized()
	var z := front - y * front.dot(y)
	z = z.normalized() if z.length() > 0.01 else Vector3(0, 0, 1)
	return Basis(y.cross(z).normalized(), y, z)


func pose() -> void:
	if rig:
		rig.apply(self)
		return
	if skel == null:
		return
	var b := smoothstep(0.0, 1.0, bend)
	# Becken: über den Füßen, beim Bücken tiefer und zurück
	var mid := (feet[0] + feet[1]) * 0.5
	var lo := minf(feet[0].y, feet[1].y)
	var spread := Vector2(feet[0].x - feet[1].x, feet[0].z - feet[1].z).length()
	var reach_y := sqrt(maxf(pow(THIGH + SHIN - 0.12, 2.0) - pow(spread * 0.5, 2.0), 1.0))
	var hip_y := minf(lo + minf(HIP_Y - 0.06, reach_y) - b * 0.62, lo + HIP_Y)
	var hips := Vector3(mid.x * 0.5 + sway * 0.05, hip_y, mid.z * 0.5 - b * 0.34)
	var p := lerpf(0.1, 1.12, b)          # Vorneigung des Rumpfs (rad)
	var roll := sway * 0.05
	var hb := Basis(Vector3.RIGHT, p * 0.35) * Basis(Vector3.BACK, roll)
	_put("hips", hips, hb)
	var lum := hips + hb * Vector3(0, SP1, 0)
	var lb := Basis(Vector3.RIGHT, p * 0.8) * Basis(Vector3.BACK, -roll * 0.6)
	_put("lumbar", lum, lb)
	var ch := lum + lb * Vector3(0, SP2, 0)
	var cb := Basis(Vector3.RIGHT, p * 1.1) * Basis(Vector3.BACK, -roll)
	_put("chest", ch, cb)
	# Hals: im Stehen leicht vorgereckt, beim Bücken hängt er nach unten – der Kopf bleibt waagrecht auf einer Höhe
	var n1 := ch + cb * Vector3(0, 0.02, 0)
	var nb1 := Basis(Vector3.UP, look * 0.3) * Basis(Vector3.RIGHT, lerpf(0.34, 1.75, b)) * Basis(Vector3.BACK, tilt * 0.2)
	_put("neck1", n1, nb1)
	var n2 := n1 + nb1 * Vector3(0, NK1, 0)
	var nb2 := Basis(Vector3.UP, look * 0.65) * Basis(Vector3.RIGHT, lerpf(0.2, 2.1, b)) * Basis(Vector3.BACK, tilt * 0.55)
	_put("neck2", n2, nb2)
	var hp := n2 + nb2 * Vector3(0, NK2, 0)
	var hdb := Basis(Vector3.UP, look) * Basis(Vector3.RIGHT, lerpf(0.12, lerpf(0.05, 1.5, ground), b)) * Basis(Vector3.BACK, tilt)
	_put("head", hp, hdb)
	head_pos = hp + hdb * Vector3(0, 0.25, 0)
	# Beine: Knie nach hinten
	for i in 2:
		var n: String = ["l", "r"][i]
		var x := 1.0 if i == 0 else -1.0
		var a := hips + hb * Vector3(x * HIP_X, 0, 0)
		var ankle := feet[i] + Vector3(0, 0.22, 0)
		var full := THIGH + SHIN - 0.22
		if a.distance_to(ankle) > full - 0.01:
			ankle = a + (ankle - a).normalized() * (full - 0.01)
		var kn := _mid(a, ankle, THIGH, SHIN - 0.22, Vector3(x * 0.12, 0, -1))
		_put("thigh_" + n, a, _limb_basis(a, kn, Vector3(0, 0, 1)))
		_put("shin_" + n, kn, _limb_basis(kn, ankle, Vector3(0, 0, 1)))
		_put("foot_" + n, ankle, Basis())
		# Arme: hängen, pendeln schwach; gebeugt berühren die Finger fast den Boden
		var s := ch + cb * Vector3(x * SHO_X, -0.06, 0)
		var sw := arm_swing * x * 0.16
		var ud := Vector3(x * lerpf(0.05, 0.2, b), -1.0, sw + lerpf(0.02, -0.28, b)).normalized()
		var el := s + ud * UPPER
		var fd := Vector3(x * lerpf(0.0, -0.05, b), -1.0, sw * 1.5 + lerpf(0.16, 0.55, b)).normalized()
		var wr := el + fd * FORE
		if i == 1 and reach_weight > 0.0 and reach != Vector3.INF:
			var goal := wr.lerp(reach, smoothstep(0.0, 1.0, reach_weight))
			var dd := goal - s
			if dd.length() > UPPER + FORE - 0.02:
				goal = s + dd.normalized() * (UPPER + FORE - 0.02)
			el = _mid(s, goal, UPPER, FORE, Vector3(x * 0.8, 0.4, -0.6))
			wr = goal
		if not (i == 1 and reach_weight > 0.0) and wr.y < 0.62 + lo:
			# nicht in den Boden greifen: Ellbogen beugt sich nach hinten
			wr.y = 0.62 + lo
			el = _mid(s, wr, UPPER, FORE, Vector3(x * 0.5, 0, -1))
		_put("upper_" + n, s, _limb_basis(s, el, Vector3(0, 0, 1)))
		_put("fore_" + n, el, _limb_basis(el, wr, Vector3(0, 0, 1)))
		var hbas := _limb_basis(el, wr, Vector3(0, 0, 1))
		if i == 1 and reach_weight > 0.0:
			hbas = hbas * Basis(Vector3.RIGHT, -0.5 * reach_weight)
		_put("hand_" + n, wr, hbas)
