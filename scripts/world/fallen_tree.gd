class_name FallenTree
extends RefCounted
## Umgestürzte Bäume mit Wurzelteller (Christian 09.12.: „Umgefallene Bäume sehen katastrophal aus“).
## Sein Stumpf-Modell (Stamm mit Wurzeln, fallen_tree.glb) wird auf die Seite gelegt – die Wurzeln stehen dann als
## Wurzelteller hoch, aus der Schnittfläche wächst der liegende Stamm weiter. Einzeln stehend = Baumstumpf mit Wurzeln.

const MODEL := "fallen_tree"
## Maße der Modelldatei (Einheiten der Datei): Höhe, Stammradius oben, Wurzelspreizung
const FILE_HEIGHT := 1.655
const FILE_TRUNK_R := 0.42
const FILE_ROOT_R := 0.9


## Zweites Modell: abgebrochener Stamm mit Wurzeln (Datei-Maße: Höhe 1,99, Stammradius 0,14, Stamm z-versetzt)
const SNAG := "fallen_tree_2"
const SNAG_HEIGHT := 1.99
const SNAG_TRUNK_R := 0.14
const SNAG_TRUNK_Z := -0.14
const ROOT := "root_1"
## Liegendes Totholz (Datei: Länge 1,99 entlang z, Radius ~0,19)
const DEADWOOD := "deadwood_1"
## Christians tote Stämme (09.12.): Längsachse der Datei, Länge und Radius in Datei-Einheiten
const DEADWOODS := [
	{"id": "deadwood_1", "axis": "z", "len": 1.99, "r": 0.19},
	{"id": "deadwood_2", "axis": "x", "len": 1.99, "r": 0.12},
	{"id": "deadwood_3", "axis": "x", "len": 1.99, "r": 0.19},
]
const ROOT_LEN := 1.98
## Christian 17.12. (Totholzstellen): umgestürzte tote Fichte mit Wurzelteller – Datei: Wurzelteller bei x -0,8, Stamm nach +x,
## Stammradius 0,07, Stammachse 0,13 über der Unterkante, Länge 2,0.
const DEAD_TREE := "deadwood_tree"
const DEAD_TREE_R := 0.07
const DEAD_TREE_PLATE_X := -0.8
const DEAD_TREE_AXIS_Y := 0.13
## Abgebrochener Stamm, stehend, mit Wurzelanlauf – Datei: Höhe 2,0, Stammradius 0,25.
const BROKEN := "broken_tree"
const BROKEN_R := 0.25
const BROKEN_HEIGHT := 2.0


## Alle Modelle schon beim Start laden (sonst ruckelt das erste nahe Waldstück, das eins braucht).
static var _warm := false
static var _keep: Array = []   ## hält die geladenen Dateien im Speicher
static func warm() -> void:
	if _warm:
		return
	_warm = true
	var ids := [MODEL, SNAG, ROOT, "log_pile", DEAD_TREE, BROKEN]   # log_pile: Holzpolter an den Fahrwegen (WorldTrails)
	for d in DEADWOODS:
		ids.append(String(d["id"]))
	for id in ids:
		if has(id):
			_keep.append(load(String(VehicleModel.cfg(id)["file"])))
			VehicleModel.size(id)   # merkt sich die Maße


static func available() -> bool:
	return has(MODEL)


static func has(id: String) -> bool:
	return ResourceLoader.exists(String(VehicleModel.cfg(id).get("file", "")))


## Liegender Baum: Wurzelteller bei `pos`, Stamm in Richtung `yaw` (Grad), Radius `r`, Länge `len`.
## Kollision kommt in `body` (Weltkoordinaten, wenn `parent` im Ursprung liegt). Gibt den Knoten zurück.
static func lying(parent: Node3D, body: StaticBody3D, pos: Vector3, yaw: float, r: float, len: float,
		log_mat: Material, moss_mat: Material, rng: RandomNumberGenerator, dead_area: bool = false) -> Node3D:
	# Christian 09.12.: abgebrochener Stamm mit Wurzeln oder liegendes Totholz (seine Modelle) statt Zylinder
	var roll := rng.randf()
	# Christian 17.12.: auf Totholzflächen meist die umgestürzte tote Fichte mit Wurzelteller
	if dead_area and has(DEAD_TREE) and roll < 0.65:
		return dead_tree(parent, body, pos, yaw, r, rng)
	if has(SNAG) and roll < 0.55:
		return _lying_snag(parent, body, pos, yaw, r, rng)
	if has(DEADWOOD):
		return deadwood(parent, body, pos, yaw, r, len, rng.randi())
	var root := Node3D.new()
	root.name = "FallenTree"
	root.position = pos
	root.rotation_degrees.y = yaw
	parent.add_child(root)
	# Wurzelteller größer als der Stamm (echte Teller sind breit und flach)
	var s := r / FILE_TRUNK_R
	var plate := Node3D.new()
	root.add_child(plate)
	var m := VehicleModel.build(plate, MODEL)
	# kurz entlang des Stamms (nur Wurzelansatz), breit quer dazu = großer Wurzelteller
	m.scale = Vector3(s * 1.7, s * 0.45, s * 1.7)
	# Stumpf-Achse (+y der Datei) zeigt in Stammrichtung (+x), Teller steht senkrecht, unten halb im Boden
	plate.rotation_degrees = Vector3(rng.randf_range(-25.0, 25.0), 0.0, -90.0 + rng.randf_range(-8.0, 4.0))
	var axis_y := r * 0.85
	plate.position = Vector3(0.0, axis_y, 0.0)
	var top := FILE_HEIGHT * s * 0.45 * 0.9
	# Stamm aus der Schnittfläche heraus, verjüngt sich
	var lg := BuildKit.cylinder(root, r, len, Vector3(top + len * 0.5, axis_y, 0), log_mat, false, Vector3(0, 0, 90), r * 0.75, 10)
	_chop_meta(root, pos, yaw, top + len * 0.5, len)
	var moss := BuildKit.cylinder(lg, r * 1.02, len * 0.55, Vector3(-r * 0.25, rng.randf_range(-0.2, 0.2) * len, 0), moss_mat, false, Vector3.ZERO, r * 0.8, 10)
	moss.scale = Vector3(1.0, 1.0, 0.6)
	# abgebrochenes Ende statt glatter Kreisfläche: zwei schräge Splitter
	for k in 2:
		BuildKit.cylinder(root, r * (0.35 - k * 0.12), r * (1.6 + k), Vector3(top + len + r * 0.4, axis_y + (k - 0.5) * r * 0.5, (0.5 - k) * r * 0.4),
				log_mat, false, Vector3(rng.randf_range(-20, 20), 0, 70 + k * 25), 0.01, 5)
	if body:
		var b := Basis(Vector3.UP, deg_to_rad(yaw))
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = r
		cyl.height = len
		cs.shape = cyl
		cs.position = pos + b * Vector3(top + len * 0.5, axis_y, 0)
		cs.basis = b * Basis(Vector3.BACK, PI * 0.5)
		body.add_child(cs)
		var pc := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(maxf(top, 0.4), FILE_ROOT_R * 2.0 * s * 1.5, FILE_ROOT_R * 2.0 * s * 1.5)
		pc.shape = box
		pc.position = pos + b * Vector3(top * 0.4, axis_y + FILE_ROOT_R * s * 0.3, 0)
		pc.basis = b
		body.add_child(pc)
	return root


## Stehender Baumstumpf mit Wurzeln (Radius des Stamms `r`, Höhe `h`).
static func stump(parent: Node3D, pos: Vector3, yaw: float, r: float, h: float) -> Node3D:
	var m := VehicleModel.build(parent, MODEL)
	var s := r / FILE_TRUNK_R
	m.scale = Vector3(s, h / FILE_HEIGHT, s)
	m.position = pos + Vector3(0, -0.06, 0)
	m.rotation_degrees.y = yaw
	return m


## Umgestürzt, ganz aus Christians zweitem Modell: Wurzelteller hoch, abgebrochene Spitze am anderen Ende.
static func _lying_snag(parent: Node3D, body: StaticBody3D, pos: Vector3, yaw: float, r: float, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "FallenTree"
	root.position = pos
	root.rotation_degrees.y = yaw
	parent.add_child(root)
	var s := r / SNAG_TRUNK_R
	var plate := Node3D.new()
	root.add_child(plate)
	var m := VehicleModel.build(plate, SNAG)
	m.scale = Vector3.ONE * s
	m.position.z = -SNAG_TRUNK_Z * s   # Stamm auf die Achse
	var axis_y := r * 0.85
	plate.position = Vector3(0, axis_y, 0)
	plate.rotation_degrees = Vector3(rng.randf_range(-30.0, 30.0), 0.0, -90.0 + rng.randf_range(-4.0, 2.0))
	var len := SNAG_HEIGHT * s
	_chop_meta(root, pos, yaw, len * 0.55, len * 0.8)
	if body:
		var b := Basis(Vector3.UP, deg_to_rad(yaw))
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = r
		cyl.height = len * 0.85
		cs.shape = cyl
		cs.position = pos + b * Vector3(len * 0.55, axis_y, 0)
		cs.basis = b * Basis(Vector3.BACK, PI * 0.5)
		body.add_child(cs)
		var pc := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.5, 1.4 * s, 1.4 * s)
		pc.shape = box
		pc.position = pos + b * Vector3(0.1, axis_y + 0.3 * s, 0)
		pc.basis = b
		body.add_child(pc)
	return root


## Abgebrochener Stamm, stehend (Totholz): Höhe aus dem Stammradius.
static func snag(parent: Node3D, body: StaticBody3D, pos: Vector3, yaw: float, r: float) -> Node3D:
	var m := VehicleModel.build(parent, SNAG)
	var s := r / SNAG_TRUNK_R
	m.scale = Vector3.ONE * s
	m.rotation_degrees.y = yaw
	m.position = pos + Vector3(0, -0.1, 0)
	if body:
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = r
		cyl.height = SNAG_HEIGHT * s
		cs.shape = cyl
		cs.position = pos + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0, SNAG_HEIGHT * s * 0.5, SNAG_TRUNK_Z * s)
		body.add_child(cs)
	return m


## Umgestürzte tote Fichte (Christians Modell 17.12.): Wurzelteller bei `pos`, Stamm Richtung `yaw`, Stammradius `r`.
static func dead_tree(parent: Node3D, body: StaticBody3D, pos: Vector3, yaw: float, r: float, rng: RandomNumberGenerator) -> Node3D:
	var root := Node3D.new()
	root.name = "FallenTree"
	root.position = pos
	root.rotation_degrees.y = yaw
	parent.add_child(root)
	var s := clampf(r * 0.8, 0.14, 0.3) / DEAD_TREE_R
	var m := VehicleModel.build(root, DEAD_TREE)
	m.scale = Vector3.ONE * s
	m.position = Vector3(-DEAD_TREE_PLATE_X * s, -0.035 * s, 0.0)
	m.rotation_degrees.x = rng.randf_range(-5.0, 5.0)   # etwas um die eigene Achse gedreht
	var axis_y := (DEAD_TREE_AXIS_Y - 0.035) * s
	var len := 1.5 * s
	_chop_meta(root, pos, yaw, 1.05 * s, len)
	if body:
		var b := Basis(Vector3.UP, deg_to_rad(yaw))
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = DEAD_TREE_R * s * 1.1
		cyl.height = len
		cs.shape = cyl
		cs.position = pos + b * Vector3(1.05 * s, axis_y, 0)
		cs.basis = b * Basis(Vector3.BACK, PI * 0.5)
		body.add_child(cs)
		var pc := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.35 * s, 0.5 * s, 0.85 * s)
		pc.shape = box
		pc.position = pos + b * Vector3(0.0, 0.25 * s, 0)
		pc.basis = b
		body.add_child(pc)
	return root


## Abgebrochener stehender Stamm mit Wurzelanlauf (Christians Modell 17.12.), Stammradius `r`.
static func broken(parent: Node3D, body: StaticBody3D, pos: Vector3, yaw: float, r: float) -> Node3D:
	var m := VehicleModel.build(parent, BROKEN)
	var s := r / BROKEN_R
	m.scale = Vector3.ONE * s
	m.rotation_degrees.y = yaw
	m.position = pos + Vector3(0, -0.06 * s, 0)   # Bodenplatte etwas ins Laub
	if body:
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = r
		cyl.height = BROKEN_HEIGHT * s
		cs.shape = cyl
		cs.position = pos + Vector3(0, BROKEN_HEIGHT * s * 0.5, 0)
		body.add_child(cs)
	return m


## Lose Wurzel am Boden (Länge `len` in m), ohne Kollision – man stolpert nicht darüber.
static func root_piece(parent: Node3D, pos: Vector3, yaw: float, len: float, tilt: float = 0.0) -> Node3D:
	var m := VehicleModel.build(parent, ROOT)
	m.scale = Vector3.ONE * (len / ROOT_LEN)
	m.rotation_degrees = Vector3(tilt, yaw, 0)
	m.position = pos + Vector3(0, -0.08 * len, 0)
	return m


## Liegendes Totholz (Christians Modell), Stamm von `pos` in Richtung `yaw` (Grad), Radius `r`, Länge `len`.
static func deadwood(parent: Node3D, body: StaticBody3D, pos: Vector3, yaw: float, r: float, len: float, pick: int = 0) -> Node3D:
	# eine der vorhandenen Stammformen, gleichmäßig verteilt
	var avail: Array = DEADWOODS.filter(func(d): return has(String(d["id"])))
	var d: Dictionary = avail[absi(pick) % avail.size()]
	var root := Node3D.new()
	root.name = "FallenTree"
	root.position = pos
	root.rotation_degrees.y = yaw
	parent.add_child(root)
	var holder := Node3D.new()
	# Modell-Länge (z oder x der Datei) → Stammrichtung (+x)
	holder.rotation_degrees.y = 90.0 if String(d["axis"]) == "z" else 0.0
	holder.position = Vector3(len * 0.5, -r * 0.15, 0)
	root.add_child(holder)
	var m := VehicleModel.build(holder, String(d["id"]))
	var k := r / float(d["r"])
	var kl := len / float(d["len"])
	m.scale = Vector3(k, k, kl) if String(d["axis"]) == "z" else Vector3(kl, k, k)
	_chop_meta(root, pos, yaw, len * 0.5, len)
	if body:
		var b := Basis(Vector3.UP, deg_to_rad(yaw))
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = r * 0.9
		cyl.height = len * 0.9
		cs.shape = cyl
		cs.position = pos + b * Vector3(len * 0.5, r * 0.75, 0)
		cs.basis = b * Basis(Vector3.BACK, PI * 0.5)
		body.add_child(cs)
	return root


## Wo man an einem liegenden Stamm Holz hackt (Christian 10.12.: in der Mitte des Stamms, nicht am Wurzelteller).
## Meta „chop_at“ = Mitte des Stamms in den Koordinaten von pos, „chop_len“ = Stammlänge, „chop_yaw“ = Richtung.
static func _chop_meta(root: Node3D, pos: Vector3, yaw: float, along: float, len: float) -> void:
	root.set_meta("chop_at", pos + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(along, 0.0, 0.0))
	root.set_meta("chop_len", len)
	root.set_meta("chop_yaw", yaw)


## Hackstelle an den liegenden Stamm legen: Mitte, längs ausgerichtet (Feld so lang wie der Stamm).
static func place_chop(wood: ResourceNode, tree: Node3D, r: float) -> void:
	if tree == null or not tree.has_meta("chop_at"):
		return
	var at: Vector3 = tree.get_meta("chop_at")
	var len := float(tree.get_meta("chop_len"))
	wood.position = Vector3(at.x, 0.0, at.z)
	wood.rotation_degrees.y = float(tree.get_meta("chop_yaw"))
	wood.anchor = Vector3(0.0, at.y - 0.1, 0.0)
	wood.collider_size = Vector3(maxf(len * 0.9, 1.4), r * 2.0 + 0.5, 1.4)
