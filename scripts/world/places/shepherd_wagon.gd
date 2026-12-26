class_name ShepherdWagon
extends Node3D
## Der Schäferkarren (Christian 23.12.2026, vorher ein massiver Kasten): betretbar, mit Tür, Fenstern, Pritsche, Klapptisch und Ofen.
## Ist das Ofenrohr gerichtet (PlaceWork „schaefer“), brennt der Ofen mit Holz oder Torf und man kann auf der Pritsche schlafen –
## ein warmer Platz weit draußen. Der Karren schützt vor Wetter wie ein Zelt. Bei geschlossener Tür kommt der Zerfleischer nicht herein (26.12.), er schleicht
## herum und schlägt gegen die Bretter; bei offener Tür erwischt er einen am Eingang.
## Die Herde: 22 Schafe im Kreis, Köpfe nach innen (Tagebuch des Schäfers: „Ich habe mich in die Mitte gestellt“). Nach der ersten Nacht
## im Karren steht der Kreis um den Karren, nach der zweiten enger, nach der dritten noch enger – danach ist die Wiese leer.
## Das passiert nur, während man schläft, und niemand sagt etwas dazu. Werte: place_works.json „schaefer“ (rings, hours_*).

const HX := 1.1
const HZ := 2.1
const H := 2.0
const T := 0.08
const ARCH := 0.52
const SHEEP := 22

static var current: ShepherdWagon

var sleeps: int = 0
var _root: Node3D
var _herd: Array[MultiMeshInstance3D] = []   ## liegend, stehend
var _sleeping_here: bool = false


static func build(root: Node3D) -> void:
	var w := ShepherdWagon.new()
	w.name = "Wagon"
	w._root = root
	w.position = PlaceKit.on_ground(root, 0, -14.0, 0.7)
	w.rotation_degrees.y = 15.0
	root.add_child(w)


static func is_inside(p: Vector3) -> bool:
	if current == null or not current.is_inside_tree() or current.global_position.distance_squared_to(p) > 12.0:
		return false
	var q := current.to_local(p)
	return absf(q.x) < HX and absf(q.z) < HZ and q.y > -0.3 and q.y < H + ARCH


## Steht ein Punkt am Boden im Grundriss des Karrens (mit Treppe)? Für Gegner-Wege: außen herum, nie durch die Bretter (Christian 26.12.).
static func blocks(p: Vector3, margin: float) -> bool:
	if current == null or not current.is_inside_tree() or current.global_position.distance_squared_to(p) > 64.0:
		return false
	var q := current.to_local(p)
	return absf(q.x) < HX + margin and q.z > -HZ - margin and q.z < HZ + 0.4 + margin


static func door_open() -> bool:
	if current == null or not current.is_inside_tree():
		return false
	var d := current.get_node_or_null("WagonDoor") as Door
	return d == null or d.is_open or d.is_breached()


## Drinnen und die Tür zu: so sicher wie in der Hütte – nichts greift durch die Bretter (Christian 26.12.).
static func safe(p: Vector3) -> bool:
	return is_inside(p) and not door_open()


## Platz am Fuß der Treppe
static func door_step() -> Vector3:
	return Mauler._ground(current.to_global(Vector3(-0.48, 0.0, HZ + 1.6)))


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	add_to_group("persistent")
	_body()
	_stairs()
	_inside()
	PlaceKit.note(self, "schaefer_tagebuch", Vector3(0.45, 0.0, HZ + 0.3))
	PlaceKit.loot(self, "Wool", "wool", 3, Vector3(0.75, -0.65, 2.75), "wool")
	PlaceKit.loot(self, "Skin", "sheepskin", 1, Vector3(-1.9, -0.65, 2.3), "sack")
	PlaceKit.loot(self, "Food", "food", 1, Vector3(1.55, -0.65, 0.0), "cans")
	_build_herd()
	TimeManager.time_skipped.connect(_on_skipped)
	GameState.restore(self)
	_place_herd()


# --- Karren ------------------------------------------------------------------------------------------------------

func _body() -> void:
	var wood := PlaceKit.mat("wood")
	var old := PlaceKit.mat("wood_old")
	var rust := PlaceKit.mat("rust")
	BuildKit.box(self, Vector3(HX * 2.0, 0.1, HZ * 2.0), Vector3(0, -0.05, 0), PlaceKit.mat("wood_h"), true)
	var fr := [Vector4(0.62, 0.9, 0.0, 1.9), Vector4(1.68, 0.6, 1.1, 1.65)]
	var sd_l := [Vector4(2.55, 0.6, 1.05, 1.65)]
	var sd_r := [Vector4(1.65, 0.6, 1.05, 1.65)]
	var walls := [
		[BuildKit.wall(self, Vector2(-HX, HZ), Vector2(HX, HZ), 0.0, H, T, wood, fr, "Front"), fr],
		[BuildKit.wall(self, Vector2(HX, -HZ), Vector2(-HX, -HZ), 0.0, H, T, wood, [], "Back"), []],
		[BuildKit.wall(self, Vector2(-HX, -HZ), Vector2(-HX, HZ), 0.0, H, T, wood, sd_l, "Left"), sd_l],
		[BuildKit.wall(self, Vector2(HX, HZ), Vector2(HX, -HZ), 0.0, H, T, wood, sd_r, "Right"), sd_r],
	]
	var green := PlaceDetail.col(Color(0.2, 0.35, 0.22), 0.8)
	for w: Array in walls:
		for o: Vector4 in w[1]:
			if o.z < 0.01:
				continue
			PlaceDetail.window(w[0], Vector3(o.x, o.z, 0), 0.0, o.y, o.w - o.z, T, "rect", Color(0.42, 0.48, 0.5, 0.4), "wood_old", 1, false, "wood_old")
			if w[0].name != "Front":
				BuildKit.box(w[0], Vector3(0.3, 0.62, 0.03), Vector3(o.x + 0.47, (o.z + o.w) * 0.5, T * 0.5 + 0.025), green, false)
	# Eckleisten, Türstock
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			BuildKit.box(self, Vector3(0.1, H, 0.1), Vector3(sx * HX, H * 0.5, sz * HZ), old, false)
	for x: float in [-0.97, 0.01]:
		BuildKit.box(self, Vector3(0.07, 1.95, 0.12), Vector3(x, 0.975, HZ), old, false)
	BuildKit.box(self, Vector3(1.05, 0.07, 0.12), Vector3(-0.48, 1.94, HZ), old, false)
	var door := Door.new()
	door.name = "WagonDoor"
	door.door_name = "Tür"
	door.width = 0.9
	door.height = 1.88
	door.thickness = 0.045
	door.open_sign = -1.0
	door.color = Color(0.3, 0.24, 0.18)
	door.position = Vector3(-0.93, 0.01, HZ)
	add_child(door)
	# Tonnendach aus Blechstreifen (innen Bretter), Giebelbögen
	var tin := PlaceKit.mat("tin")
	var n := 10
	var a := HX + 0.14
	for k in n:
		var t0 := PI * k / n
		var t1 := PI * (k + 1) / n
		var p0 := Vector3(-cos(t0) * a, H - 0.02 + sin(t0) * ARCH, 0)
		var p1 := Vector3(-cos(t1) * a, H - 0.02 + sin(t1) * ARCH, 0)
		var len := p0.distance_to(p1)
		var ang := rad_to_deg(atan2(p1.y - p0.y, p1.x - p0.x))
		BuildKit.box(self, Vector3(len + 0.02, 0.03, HZ * 2.0 + 0.4), (p0 + p1) * 0.5 + Vector3(0, 0.02, 0), tin, true, Vector3(0, 0, ang))
		BuildKit.box(self, Vector3(len + 0.01, 0.02, HZ * 2.0 - 0.05), (p0 + p1) * 0.5 - Vector3(0, 0.012, 0), PlaceKit.mat("wood_h"), false, Vector3(0, 0, ang))
	for sz: float in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for k in 13:
			var t := PI * k / 12.0
			pts.append(Vector2(cos(t) * a, sin(t) * ARCH))
		var g := HandKit.extrude(self, pts, T * 0.5, wood)
		g.position = Vector3(0, H - 0.03, sz * HZ)
	# Fries zwischen Seitenwand und Dach
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(self, Vector3(T, 0.26, HZ * 2.0), Vector3(sx * HX, H + 0.11, 0), old, false)
	# Fahrgestell: Räder mit Speichen, Achsen, Längsträger, Deichsel
	for sx: float in [-1.15, 1.15]:
		for sz: float in [-1.4, 1.4]:
			var hub := Vector3(sx, -0.25, sz)
			HandKit.tube(self, HandKit.arc(hub, 0.42, 0, 360, 22, Vector3.BACK, Vector3.UP), 0.045, old, 6, Vector3.RIGHT)
			HandKit.tube(self, HandKit.arc(hub, 0.455, 0, 360, 22, Vector3.BACK, Vector3.UP), 0.018, rust, 5, Vector3.RIGHT)
			for k in 4:
				BuildKit.box(self, Vector3(0.05, 0.82, 0.06), hub, old, false, Vector3(k * 45.0, 0, 0))
			BuildKit.cylinder(self, 0.09, 0.18, hub, rust, false, Vector3(0, 0, 90), -1.0, 10)
	for sz: float in [-1.4, 1.4]:
		BuildKit.box(self, Vector3(2.2, 0.1, 0.1), Vector3(0, -0.25, sz), rust, false)
		BuildKit.box(self, Vector3(1.4, 0.14, 0.12), Vector3(0, -0.17, sz), old, false)
	for sx: float in [-0.6, 0.6]:
		BuildKit.box(self, Vector3(0.12, 0.1, 4.0), Vector3(sx, -0.14, 0), old, false)
	BuildKit.beam_between(self, Vector3(0, -0.2, -2.1), Vector3(0, -0.6, -3.6), 0.07, old)
	# unter dem Kasten kommt man nicht durch
	BuildKit.collider_box(self, Vector3(2.2, 0.6, 3.6), Vector3(0, -0.4, 0))


func _stairs() -> void:
	var old := PlaceKit.mat("wood_old")
	BuildKit.box(self, Vector3(1.9, 0.06, 0.62), Vector3(-0.1, -0.03, HZ + 0.35), old, true)
	for x: float in [-0.95, 0.75]:
		BuildKit.box(self, Vector3(0.07, 0.8, 0.07), Vector3(x, -0.45, HZ + 0.58), old, false)
	var z := HZ + 0.66
	var y := -0.03
	for k in 5:
		z += 0.27
		y -= 0.21
		var w := to_global(Vector3(-0.48, y, z))
		BuildKit.box(self, Vector3(0.95, 0.05, 0.3), Vector3(-0.48, y, z - 0.13), old, true)
		if Terrain.height_at(w.x, w.z) > w.y - 0.2:
			break
	for sx: float in [-0.93, -0.03]:
		BuildKit.beam_between(self, Vector3(sx, -0.08, HZ + 0.62), Vector3(sx, y - 0.03, z - 0.1), 0.06, old)


func _inside() -> void:
	var old := PlaceKit.mat("wood_old")
	var iron := PlaceDetail.col(Color(0.1, 0.1, 0.1), 0.5, 0.5)
	# Pritsche quer an der Rückwand, Strohsack, Schaffell, Decke, Kissen
	BuildKit.box(self, Vector3(2.02, 0.4, 0.78), Vector3(0, 0.2, -1.63), PlaceKit.mat("wood_h"), true)
	BuildKit.box(self, Vector3(2.02, 0.12, 0.04), Vector3(0, 0.46, -1.25), old, false)
	BuildKit.box(self, Vector3(1.94, 0.12, 0.7), Vector3(0, 0.46, -1.64), PlaceKit.mat("sackcloth"), false)
	BuildKit.box(self, Vector3(1.15, 0.05, 0.68), Vector3(0.36, 0.54, -1.63), BuildKit.tex_mat("blanket", 0.6), false, Vector3(0, 1.5, 0))
	BuildKit.box(self, Vector3(0.4, 0.1, 0.5), Vector3(-0.76, 0.56, -1.63), PlaceKit.mat("cloth"), false, Vector3(0, 6, 3))
	# Klapptisch rechts unter dem Fenster, Becher, Teller; Truhe links
	BuildKit.box(self, Vector3(0.42, 0.035, 0.8), Vector3(0.84, 0.74, 0.5), PlaceKit.mat("wood_h"), true)
	BuildKit.beam_between(self, Vector3(0.68, 0.72, 0.5), Vector3(1.05, 0.35, 0.5), 0.04, old)
	BuildKit.cylinder(self, 0.035, 0.08, Vector3(0.78, 0.8, 0.3), PlaceDetail.col(Color(0.75, 0.78, 0.8), 0.4, 0.3), false, Vector3.ZERO, 0.04, 12)
	BuildKit.cylinder(self, 0.09, 0.012, Vector3(0.86, 0.765, 0.62), PlaceDetail.col(Color(0.75, 0.78, 0.8), 0.4, 0.3), false, Vector3.ZERO, 0.1, 14)
	BuildKit.box(self, Vector3(0.34, 0.4, 0.9), Vector3(-0.88, 0.2, -0.1), PlaceKit.mat("wood_h"), true)
	BuildKit.box(self, Vector3(0.38, 0.03, 0.94), Vector3(-0.88, 0.415, -0.1), old, false)
	# Wandbrett mit Dosen, Hirtenmantel und Glocke am Haken
	BuildKit.box(self, Vector3(0.18, 0.025, 1.0), Vector3(-0.95, 1.45, -0.6), old, false)
	PlaceDetail.clutter(self, Vector3(-0.95, 1.465, -0.6), Vector2(0.12, 0.8), 2209, 5, ["jars", "boxes"])
	var coat := BuildKit.tex_mat("fabric", 0.35, Color(0.36, 0.38, 0.28), 1.0)
	HandKit.loft(self, PackedVector3Array([Vector3(-1.0, 1.62, 1.3), Vector3(-0.98, 1.56, 1.3), Vector3(-0.96, 1.42, 1.3), Vector3(-0.95, 1.0, 1.31), Vector3(-0.94, 0.6, 1.3), Vector3(-0.94, 0.56, 1.3)]),
			PackedVector2Array([Vector2(0.03, 0.02), Vector2(0.12, 0.04), Vector2(0.2, 0.07), Vector2(0.21, 0.085), Vector2(0.26, 0.1), Vector2(0.24, 0.08)]), coat, 14, Vector3.RIGHT)
	for dz: float in [-1.0, 1.0]:
		HandKit.loft(self, PackedVector3Array([Vector3(-0.96, 1.46, 1.3 + dz * 0.15), Vector3(-0.94, 1.2, 1.3 + dz * 0.25), Vector3(-0.92, 0.88, 1.3 + dz * 0.24)]), PackedVector2Array([Vector2(0.07, 0.06), Vector2(0.06, 0.055), Vector2(0.055, 0.05)]), coat, 8, Vector3.RIGHT)
	HandKit.tube(self, HandKit.arc(Vector3(-0.93, 1.56, 1.02), 0.03, 0, 360, 8, Vector3.BACK, Vector3.UP), 0.005, iron, 4, Vector3.RIGHT)
	BuildKit.lathe(self, PackedVector2Array([Vector2(0.05, 0), Vector2(0.042, 0.03), Vector2(0.03, 0.07), Vector2(0.0, 0.08)]), Vector3(-0.93, 1.44, 1.02), PlaceDetail.col(Color(0.5, 0.38, 0.16), 0.4, 0.8), 12)
	PlaceDetail.cobweb(self, Vector3(HX - 0.06, H - 0.02, -HZ + 0.06), Vector3(-1, 0, 0), Vector3(0, 0, 1), 0.3)
	var stove := WagonStove.new()
	stove.name = "Stove"
	stove.position = Vector3(0.72, 0, -0.68)
	add_child(stove)
	var bunk := Bunk.new()
	bunk.name = "Bunk"
	bunk.wagon = self
	add_child(bunk)


# --- Herde -------------------------------------------------------------------------------------------------------

func _build_herd() -> void:
	# Christians Schafe (25.12.2026): liegend und stehend
	for id: String in ["sheep_lying", "sheep_standing"]:
		var m := VehicleModel.model_mesh(id)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m[0]
		mm.instance_count = SHEEP
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.name = "Herd" if id == "sheep_lying" else "HerdUp"
		mi.multimesh = mm
		mi.material_override = VehicleModel.prop_material(id)
		SnowCover.register(mi.material_override)
		mi.set_meta("model", m[1])
		_herd.append(mi)
		_root.add_child.call_deferred(mi)


## Wie viele stehen (place_works.json „standing“): auf der Wiese liegen fast alle, mit jeder Nacht stehen mehr. Niemand sagt etwas dazu.
func standing() -> int:
	var st: Array = PlaceWork.data("schaefer").get("standing", [3])
	return int(st[mini(sleeps, st.size() - 1)])


## Plätze der Herde (Orts-Koordinaten): 0 = Kreis auf der Wiese, 1–3 = um den Karren, danach leer.
func herd_places() -> Array:
	var out: Array = []
	var rings: Array = PlaceWork.data("schaefer").get("rings", [9.0])
	if sleeps > rings.size():
		return out
	var c := Vector2.ZERO if sleeps == 0 else Vector2(position.x, position.z)
	var r: float = rings[0] if sleeps == 0 else float(rings[mini(sleeps, rings.size()) - 1])
	# Was auf der Wiese steht (Heu, Tränke, Hundehütte, Leine) und der Weg zur Tür bleiben frei
	var busy := [Vector3(5.7, -16.5, 1.7), Vector3(3.0, -20.0, 1.5), Vector3(-3.5, -13.0, 1.2), Vector3(-2.0, -17.5, 0.6), Vector3(-6.0, -16.0, 0.6)]
	var face := rotation.y
	for i in SHEEP:
		var a := TAU * i / SHEEP
		var p := c + Vector2(cos(a), sin(a)) * r
		if sleeps > 0:
			if absf(wrapf(atan2(p.x - c.x, p.y - c.y) - face + 0.13, -PI, PI)) < 0.75 / r + 0.08:
				continue
			if busy.any(func(b: Vector3) -> bool: return Vector2(b.x, b.y).distance_to(p) < b.z):
				continue
		out.append(Vector3(p.x, atan2(c.x - p.x, c.y - p.y) + PI, p.y))   # x, Drehung (Kopf zur Mitte), z
	return out


func _place_herd() -> void:
	var at := herd_places()
	var up := standing()
	var n := [0, 0]
	for i in at.size():
		var p: Vector3 = at[i]
		var k := 1 if (i * 7) % SHEEP < up else 0
		# Kopf der Modelle schaut nach -x; ein paar Grad Unordnung, damit sie nicht wie gestempelt dastehen
		var yaw := p.y - PI * 0.5 + sin(i * 2.4) * 0.16
		var big := 1.0 + sin(i * 5.1) * 0.07
		var t := Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3.ONE * big), PlaceKit.on_ground(_root, p.x, p.z, -0.02))
		_herd[k].multimesh.set_instance_transform(n[k], t * (_herd[k].get_meta("model") as Transform3D))
		n[k] += 1
	for k in 2:
		_herd[k].multimesh.visible_instance_count = n[k]


func _on_skipped(from: float, to: float) -> void:
	if _sleeping_here and to - from > 2.0:
		sleeps += 1
		_place_herd()


func persist_key() -> String:
	return "shepherd_wagon"


func get_state() -> Dictionary:
	return {"sleeps": sleeps}


func set_state(s: Dictionary) -> void:
	sleeps = int(s.get("sleeps", 0))
	if not _herd.is_empty():
		_place_herd()


# --- Ofen --------------------------------------------------------------------------------------------------------

## Kleiner Eisenofen: E anzünden/löschen, R nachlegen. Wärmt nur im Karren. Vorher muss das Rohr gerichtet sein.
class WagonStove extends Interactable:
	var burn_until: float = 0.0
	var work: PlaceWork
	var _shape: CollisionShape3D
	var _glow: StandardMaterial3D
	var _light: OmniLight3D
	var _smoke: CPUParticles3D
	var _broken: Node3D
	var _fixed: Node3D
	var _snd: AudioStreamPlayer3D
	var _t: float = 0.0

	func _ready() -> void:
		add_to_group("heat_source")
		add_to_group("persistent")
		var iron := PlaceDetail.col(Color(0.1, 0.1, 0.1), 0.45, 0.5)
		var rust := PlaceKit.mat("rust")
		var body := BuildKit.collider_box(self, Vector3(0.46, 0.75, 0.46), Vector3(0, 0.375, 0))
		body.name = "StoveBody"
		BuildKit.box(self, Vector3(0.62, 0.02, 0.62), Vector3(0, 0.012, 0), PlaceKit.mat("tin"), false)
		BuildKit.box(self, Vector3(0.4, 0.46, 0.4), Vector3(0, 0.4, 0), iron, false)
		BuildKit.box(self, Vector3(0.46, 0.03, 0.46), Vector3(0, 0.645, 0), iron, false)
		for sx: float in [-0.16, 0.16]:
			for sz: float in [-0.16, 0.16]:
				BuildKit.cylinder(self, 0.018, 0.17, Vector3(sx, 0.09, sz), iron, false, Vector3(sz * 40.0, 0, -sx * 40.0), -1.0, 6)
		# Ofentür zur Mitte des Karrens (-x) mit Schlitzen, dahinter die Glut
		_glow = BuildKit.emissive_mat(Color(1.0, 0.42, 0.1), 0.0)
		_glow.albedo_color = Color(0.05, 0.03, 0.02)
		BuildKit.box(self, Vector3(0.02, 0.22, 0.24), Vector3(-0.2, 0.4, 0), _glow, false).name = "Ember"
		for k in 5:
			BuildKit.box(self, Vector3(0.02, 0.24, 0.024), Vector3(-0.214, 0.4, -0.1 + k * 0.05), iron, false)
		BuildKit.box(self, Vector3(0.022, 0.03, 0.28), Vector3(-0.215, 0.53, 0), iron, false)
		BuildKit.box(self, Vector3(0.022, 0.03, 0.28), Vector3(-0.215, 0.275, 0), iron, false)
		# Kessel obenauf
		BuildKit.lathe(self, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.09, 0.0), Vector2(0.1, 0.04), Vector2(0.085, 0.11), Vector2(0.03, 0.14), Vector2(0.0, 0.14)]), Vector3(-0.08, 0.66, 0.1), PlaceDetail.col(Color(0.2, 0.28, 0.4), 0.35, 0.2), 14)
		# Rohr: abgerissen (liegt am Boden, Loch im Dach) oder wieder gerade
		_broken = Node3D.new()
		_broken.name = "PipeBroken"
		add_child(_broken)
		BuildKit.cylinder(_broken, 0.055, 0.22, Vector3(0.06, 0.75, -0.08), rust, false, Vector3(6, 0, -9), -1.0, 12)
		BuildKit.cylinder(_broken, 0.055, 0.95, Vector3(-0.55, 0.06, 0.5), rust, false, Vector3(90, 32, 0), -1.0, 12)
		BuildKit.cylinder(_broken, 0.055, 0.5, Vector3(0.1, 2.33, -0.08), rust, false, Vector3(0, 0, 14), -1.0, 12)
		_fixed = Node3D.new()
		_fixed.name = "PipeFixed"
		add_child(_fixed)
		BuildKit.cylinder(_fixed, 0.055, 2.35, Vector3(0.06, 1.83, -0.08), iron, false, Vector3.ZERO, -1.0, 12)
		for y: float in [1.1, 1.75]:
			BuildKit.cylinder(_fixed, 0.062, 0.03, Vector3(0.06, y, -0.08), PlaceKit.mat("metal"), false, Vector3.ZERO, -1.0, 12)
		BuildKit.cylinder(_fixed, 0.1, 0.02, Vector3(0.06, 3.06, -0.08), rust, false, Vector3.ZERO, 0.02, 12)
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.55, 0.22)
		_light.omni_range = 4.0
		_light.light_energy = 0.0
		_light.shadow_enabled = true   # sonst leuchtet der Ofen durch den Boden auf die Wiese; flackert nur sanft, bewegt sich nicht
		_light.distance_fade_enabled = true
		_light.distance_fade_begin = 45.0
		_light.distance_fade_length = 10.0
		_light.light_volumetric_fog_energy = 0.0
		_light.position = Vector3(-0.4, 0.45, 0)
		add_child(_light)
		_smoke = ParticlesKit.smoke()
		_smoke.name = "ChimneySmoke"
		_smoke.amount = 14
		_smoke.lifetime = 6.0
		_smoke.emission_sphere_radius = 0.04
		_smoke.scale_amount_min = 0.3
		_smoke.scale_amount_max = 0.55
		_smoke.position = Vector3(0.06, 3.1, -0.08)
		_smoke.emitting = false
		add_child(_smoke)
		_snd = SoundBank.attach_loop(self, "fire", -12.0, 9.0, 0.4)
		var area := Area3D.new()
		_shape = CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.62, 0.95, 0.62)
		_shape.shape = sh
		_shape.position = Vector3(0, 0.475, 0)
		area.add_child(_shape)
		add_child(area)
		work = PlaceWork.add(self, "Pipe", "schaefer", Vector3(0, 0, 0), Vector3(0.62, 0.95, 0.62))
		work.changed.connect(_apply)
		GameState.restore(self)
		_apply()

	func _apply() -> void:
		_broken.visible = not work.is_done()
		_fixed.visible = work.is_done()
		_shape.set_deferred("disabled", not work.is_done())

	func hours_left() -> float:
		return maxf(burn_until - TimeManager.get_total_hours(), 0.0)

	func burning() -> bool:
		return hours_left() > 0.0

	func heat_at(pos: Vector3) -> float:
		return 1.0 if burning() and ShepherdWagon.is_inside(pos) else 0.0

	func get_prompt(_p: Node) -> String:
		if burning():
			return "Ofen (brennt noch ca. %s)  [E] Löschen" % _time()
		return "Ofen  [E] Anzünden (1 Holz oder Torf)"

	func get_secondary_prompt(_p: Node) -> String:
		return "[R] Nachlegen (%d dabei)" % Inventory.count_fuel() if burning() else ""

	func _time() -> String:
		var h := hours_left()
		return "%d Min." % int(h * 60.0) if h < 1.0 else "%d Std." % int(round(h))

	func interact(_p: Node) -> void:
		if burning():
			burn_until = TimeManager.get_total_hours()
			return
		if not Inventory.remove_fuel(1):
			EventBus.notify("Ich brauche Holz oder Torf.", 2.0)
			return
		burn_until = TimeManager.get_total_hours() + float(work.cfg().get("hours_per_wood", 2.5))
		SoundBank.play_at(self, "place", global_position + Vector3(0, 0.4, 0), -8.0, 1.2)

	func secondary_interact(_p: Node) -> void:
		if not burning():
			return
		var c := work.cfg()
		if hours_left() > float(c.get("hours_max", 10.0)) - float(c.get("hours_per_wood", 2.5)) * 0.5:
			EventBus.notify("Mehr passt nicht hinein.", 2.0)
			return
		if not Inventory.remove_fuel(1):
			EventBus.notify("Ich brauche Holz oder Torf.", 2.0)
			return
		burn_until = minf(burn_until + float(c.get("hours_per_wood", 2.5)), TimeManager.get_total_hours() + float(c.get("hours_max", 10.0)))
		EventBus.notify("Nachgelegt – brennt noch ca. %s" % _time(), 2.0)

	func _process(delta: float) -> void:
		_t += delta
		var s := clampf(hours_left() / 0.5, 0.0, 1.0)
		_smoke.emitting = s > 0.05
		_light.visible = s > 0.02
		var f := s * (0.85 + 0.1 * sin(_t * 9.0) + 0.08 * sin(_t * 23.0))
		_light.light_energy = f * 1.1
		_glow.emission_energy_multiplier = f * 3.2
		if _snd:
			SoundBank.loop_level(_snd, s, delta)

	func persist_key() -> String:
		return "wagon_stove"

	func get_state() -> Dictionary:
		return {"burn_until": burn_until}

	func set_state(st: Dictionary) -> void:
		burn_until = float(st.get("burn_until", 0.0))


# --- Pritsche ----------------------------------------------------------------------------------------------------

## Schlafen im Karren (gleiche Regeln wie im Bett: Uhrzeit, Belagerung, Aufgewühltheit).
class Bunk extends Interactable:
	var wagon: ShepherdWagon
	var _back := Vector3.ZERO
	var _busy: bool = false

	func _ready() -> void:
		var area := Area3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(1.96, 0.5, 0.74)
		cs.shape = sh
		cs.position = Vector3(0, 0.42, -1.62)
		area.add_child(cs)
		add_child(area)

	func get_prompt(_p: Node) -> String:
		if _busy:
			return ""
		if not TimeManager.can_sleep():
			return "Pritsche – noch zu früh zum Schlafen"
		var why := ThreatDirector.sleep_blocker()
		return "Pritsche – " + why if why != "" else "[E] Schlafen (bis %02d:00)" % int(TimeManager.config.wake_up_hour)

	func interact(pl: Node) -> void:
		var p := pl as Player
		if _busy or EventBus.sleeping or p == null:
			return
		if not TimeManager.can_sleep():
			EventBus.notify("Ich bin noch nicht müde.", 2.0)
			return
		var why := ThreatDirector.sleep_blocker()
		if why != "":
			EventBus.notify(why, 2.5)
			return
		_busy = true
		_back = p.global_position
		if p.flashlight.visible:
			p.set_flashlight(false)
		var tw := Seat.sit_down(self, p, to_global(Vector3(-0.2, 0.1, -1.55)), (global_transform.basis * Vector3(1, 0, 0)).normalized(), 0.55, false)
		SoundBank.play_at(get_parent(), "bed_creak", to_global(Vector3(0, 0.5, -1.6)), -10.0, 0.9)
		tw.chain().tween_callback(func() -> void:
			wagon._sleeping_here = true
			EventBus.sleep_finished.connect(_on_woke, CONNECT_ONE_SHOT)
			Tasks.flag("slept_wagon")
			if not EventBus.request_sleep(TimeManager.config.wake_up_hour):
				EventBus.sleep_finished.disconnect(_on_woke)
				_on_woke())

	func _on_woke() -> void:
		wagon._sleeping_here = false
		_busy = false
		var p := get_tree().get_first_node_in_group("player") as Player
		if p and not GameState.dead:
			Seat.stand_up(self, p, _back)
