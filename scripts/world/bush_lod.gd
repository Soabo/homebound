class_name BushLod
extends Node3D
## Büsche in zwei Feinheiten (Christian 23.12.2026, Bildrate): Die Felder im Wald zeichnen alle Büsche mit einer einfachen Form
## (`bush_N_far.glb`, ~450 Dreiecke, eigenes kleines Bild). Nur die Büsche nah um den Spieler gibt es zusätzlich fein
## (`bush_N.glb`, 2500 Dreiecke) – jeder Busch wird einzeln umgeschaltet: fein dazu, im Feld auf null geschrumpft.
## Vorher standen alle Büsche im Umkreis von 125 m fein im Bild und noch einmal in jedem Schattenausschnitt (zusammen über 7 Mio. Dreiecke).
## Entfernungen: data/world/live_world.json „bushes“.

const TINY := 0.0005             ## so klein ist ein Busch im Feld, solange er fein gezeichnet wird

static var current: BushLod
static var _fields: Array = []   ## {node, v, xf, cols, mid, r, near: {Nummer: true}}

var near_in: float = 22.0
var near_out: float = 25.0
var _near: Array[MultiMeshInstance3D] = []
var _last := Vector3(0, -9999, 0)
var _known: int = 0
var _t: float = 0.0


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	name = "BushLod"
	var c: Dictionary = LiveWorld.data().get("bushes", {})
	near_in = float(c.get("near_in", near_in))
	near_out = maxf(float(c.get("near_out", near_out)), near_in + 1.0)
	for v in PropMeshes.BUSHES.size():
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Near%d" % v
		add_child(mmi)
		_near.append(mmi)


## Ein Feld Büsche anmelden (Stellen im Raum des Knotens). Ab dann einfache Form; ohne die einfachen Modelle bleibt alles wie bisher.
static func adopt(mmi: MultiMeshInstance3D, variant: int, transforms: Array[Transform3D], colors: Array[Color]) -> void:
	var far := PropMeshes.bush(variant, true)
	if far == null or transforms.is_empty():
		return
	mmi.multimesh.mesh = far
	var box := AABB(transforms[0].origin, Vector3.ZERO)
	for t in transforms:
		box = box.expand(t.origin)
	_fields.append({"node": mmi, "v": variant % PropMeshes.BUSHES.size(), "xf": transforms, "cols": colors,
		"mid": box.get_center(), "r": box.size.length() * 0.5, "near": {}})


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.12
	var cam := get_viewport().get_camera_3d()
	if cam:
		update(cam.global_position)


## Umschalten, was die Grenze überschritten hat. Rechnet nur, wenn man sich bewegt hat oder Felder dazukamen/verschwanden.
func update(eye: Vector3, force: bool = false) -> void:
	if not force and _known == _fields.size() and eye.distance_squared_to(_last) < 1.0:
		return
	_last = eye
	var gone := false
	var changed := {}
	for f: Dictionary in _fields:
		if not is_instance_valid(f["node"]) or (f["node"] as Node).is_queued_for_deletion():
			gone = true
			if not (f["near"] as Dictionary).is_empty():
				changed[f["v"]] = true
			continue
		var node: MultiMeshInstance3D = f["node"]
		if not node.is_inside_tree():
			continue
		var near: Dictionary = f["near"]
		var base := node.global_transform
		if (base * (f["mid"] as Vector3)).distance_to(eye) > float(f["r"]) + near_out:
			if near.is_empty():
				continue
		var xf: Array[Transform3D] = f["xf"]
		for i in xf.size():
			var d := (base * xf[i].origin).distance_to(eye)
			var is_near := near.has(i)
			if is_near and d > near_out:
				near.erase(i)
				node.multimesh.set_instance_transform(i, xf[i])
				changed[f["v"]] = true
			elif not is_near and d < near_in:
				near[i] = true
				node.multimesh.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * TINY), xf[i].origin))
				changed[f["v"]] = true
	if gone:
		_fields = _fields.filter(func(f: Dictionary) -> bool: return is_instance_valid(f["node"]) and not (f["node"] as Node).is_queued_for_deletion())
	_known = _fields.size()
	for v: int in changed:
		_rebuild(v)


func _rebuild(v: int) -> void:
	var xf: Array[Transform3D] = []
	var cols: Array[Color] = []
	for f: Dictionary in _fields:
		if int(f["v"]) != v or not is_instance_valid(f["node"]):
			continue
		var base := (f["node"] as Node3D).global_transform
		for i: int in f["near"]:
			xf.append(base * (f["xf"] as Array[Transform3D])[i])
			cols.append((f["cols"] as Array[Color])[i])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = PropMeshes.bush(v)
	mm.instance_count = xf.size()
	var mid := Vector3.ZERO
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_color(i, cols[i])
		mid += xf[i].origin / float(xf.size())
	_near[v].multimesh = mm
	_near[v].set_meta("mid", mid)   # fürs Zählwerk (--night-test=scene)


## Für Tests: {fields, all, near}
static func stats() -> Dictionary:
	var out := {"fields": 0, "all": 0, "near": 0}
	for f: Dictionary in _fields:
		if is_instance_valid(f["node"]):
			out["fields"] += 1
			out["all"] += (f["xf"] as Array).size()
			out["near"] += (f["near"] as Dictionary).size()
	return out
