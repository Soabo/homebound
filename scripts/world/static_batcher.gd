class_name StaticBatcher
extends Node
## Kleinteile zusammenfassen (Christian 23.12.2026, Bildrate): Unbewegliche Teile mit gleichem Material werden je Ort und Feld zu
## EINEM Netz verschmolzen – statt tausender Zeichenaufrufe (Rasthaus: 2900) bleiben wenige hundert.
##
## Die Einzelteile bleiben, wie sie sind (Körper, Namen, Sichtbarkeit); sie werden nur aus dem Bild genommen (layers = 0).
## Verschmolzen wird nur, was ganz sicher Kulisse ist: kein Skript, kein eigener Name, deckendes Material ohne Sonder-Shader, wenige
## Dreiecke. Teile unter einem Ding mit Skript (Möbel, Türen) werden nur untereinander verschmolzen und hängen an ihrem direkten
## Elternknoten – so gehen sie mit, wenn er sich bewegt. In reiner Kulisse dürfen auch verschiedene Farbtöne desselben Materials
## zusammen (der Ton steckt dann in den Ecken des Netzes). Bewegt, versteckt oder färbt etwas ein Teil später doch um, merkt es der Aufpasser
## (BatchWatch, Signale, Stichproben in der Nähe) und das Teil wird wieder einzeln gezeichnet.
## Orte kommen erst dran, wenn man sich nähert – in kleinen Häppchen, ohne Ruckler. Abschalten: -- --no-batch

const NEAR := 190.0              ## ab dieser Entfernung zum Ort wird begonnen (m)
const BUDGET_USEC := 1800        ## Rechenzeit je Bild fürs Verschmelzen
const MAX_TRIS := 420            ## größere Modelle bleiben einzeln (haben eigene Detailstufen)
const MIN_GROUP := 3             ## darunter lohnt es nicht
const SETTLE_SEC := 1.5          ## so lange wird beobachtet, ob sich etwas bewegt, bevor verschmolzen wird

static var current: StaticBatcher

var enabled: bool = true
var _roots: Array = []           ## {root, state: 0 wartet | 1 sammeln | 2 beobachten | 3 bauen | 4 fertig, …}
var _chunks: Array = []          ## {node, parts: Array[MeshInstance3D], mat, root, key, xf, dirty}
var _of: Dictionary = {}         ## Teil → Feld
var _by_parent: Dictionary = {}  ## Knoten → [Teile]
var _dirty: Array = []
var worst_usec: int = 0          ## längster Schritt in einem Bild (fürs Zählwerk)
var _probe: int = 0
var _probe_part: int = 0
var _check_t: float = 0.0
static var _look_keys: Dictionary = {}   ## Material → [Schlüssel ohne Farbton, gemeinsames Material] oder []
static var _shared: Dictionary = {}      ## Schlüssel → gemeinsames Material
static var _flat: Dictionary = {}   ## Netz → {v, n, uv, c} ohne Index


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null
		# Zwischenspeicher leeren (neues Spiel / Spielstand geladen baut die Welt neu)
		_flat.clear()
		_look_keys.clear()
		_shared.clear()


func _ready() -> void:
	name = "StaticBatcher"
	if "--no-batch" in OS.get_cmdline_user_args():
		enabled = false


## Einen Ort (oder die Hütte) anmelden. at = Mitte, ab der gemessen wird.
## cell > 0: feste Feldgröße (Hütte: klein, damit Innenräume von draußen verdeckt bleiben).
func add_root(root: Node3D, cell: float = 0.0) -> void:
	if root:
		_roots.append({"root": root, "name": String(root.name), "state": 0, "at": root.global_position, "cell": cell, "list": [], "i": 0})


func _process(delta: float) -> void:
	if not enabled:
		return
	_flush_dirty()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	_spot_check(eye)
	var limit := Time.get_ticks_usec() + BUDGET_USEC
	# der nächste Ort zuerst
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.5
		_roots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (a["at"] as Vector3).distance_squared_to(eye) < (b["at"] as Vector3).distance_squared_to(eye))
	var t0 := Time.get_ticks_usec()
	_advance(eye, limit)
	worst_usec = maxi(worst_usec, Time.get_ticks_usec() - t0)


func _advance(eye: Vector3, limit: int) -> void:
	for r: Dictionary in _roots:
		if int(r["state"]) == 4:
			continue
		if not is_instance_valid(r["root"]):
			r["state"] = 4
			continue
		if (r["at"] as Vector3).distance_to(eye) > NEAR:
			return   # sortiert: alle weiteren sind noch weiter weg
		if not _work(r, limit):
			return


## Alles Angemeldete sofort fertig machen (Tests, Vorschau). settle = Beobachtungszeit überspringen.
func finish_now() -> void:
	for r: Dictionary in _roots:
		while int(r["state"]) != 4:
			if not is_instance_valid(r["root"]):
				r["state"] = 4
				break
			r["since"] = -100000
			_work(r, Time.get_ticks_usec() + 100000000)


## Für die Vorschau-Szenen: wie im Spiel, aber sofort (Vergleich mit --no-batch).
static func preview(host: Node, root: Node3D, cell: float = 0.0) -> void:
	var b := StaticBatcher.new()
	host.add_child(b)
	if b.enabled:
		b.add_root(root, cell)
		b.finish_now()
		print("Zusammengefasst: ", b.stats())


## Einen Ort weiterbearbeiten. true = fertig oder wartet (nächster darf), false = Zeit für dieses Bild verbraucht.
func _work(r: Dictionary, limit: int) -> bool:
	var root: Node3D = r["root"]
	match int(r["state"]):
		0:
			r["list"] = root.find_children("*", "MeshInstance3D", true, false)
			r["i"] = 0
			r["groups"] = {}
			r["anchors"] = {}
			r["state"] = 1
			return Time.get_ticks_usec() < limit
		1:
			var list: Array = r["list"]
			while int(r["i"]) < list.size():
				var n: Variant = list[r["i"]]
				r["i"] = int(r["i"]) + 1
				var anchor: Node3D = _eligible(n, root, r["anchors"]) if is_instance_valid(n) else null
				if anchor:
					_put(r["groups"], _key(n, anchor, anchor == root, float(r["cell"]), 1.0), [n, _rel(anchor, n), anchor])
				if int(r["i"]) % 4 == 0 and Time.get_ticks_usec() > limit:
					return false
			r["list"] = []
			r["since"] = Time.get_ticks_msec()
			r["state"] = 2
			return true
		2:
			if Time.get_ticks_msec() - int(r["since"]) < int(SETTLE_SEC * 1000.0):
				return true
			# Übriggebliebene (zu wenige im Feld) noch einmal über größere Felder sammeln
			var groups: Dictionary = r["groups"]
			if float(r["cell"]) <= 0.0:
				var rest: Array = []
				for k: String in groups.keys():
					if (groups[k] as Array).size() < MIN_GROUP and groups[k][0][2] == root:
						rest.append_array(groups[k])
						groups.erase(k)
				for pair: Array in rest:
					if is_instance_valid(pair[0]) and (pair[0] as Node3D).is_inside_tree():
						_put(groups, "R" + _key(pair[0], root, true, 0.0, 3.0), pair)
			r["keys"] = groups.keys()
			r["i"] = 0
			r["state"] = 3
			return Time.get_ticks_usec() < limit
		3:
			var keys: Array = r["keys"]
			while int(r["i"]) < keys.size():
				var parts: Array[MeshInstance3D] = []
				var anchor3: Variant = null
				for pair: Array in r["groups"][keys[r["i"]]]:
					anchor3 = pair[2]
					if not is_instance_valid(anchor3):
						break
					# was sich inzwischen gerührt hat, ist keine Kulisse
					if is_instance_valid(pair[0]) and (pair[0] as Node3D).is_visible_in_tree() and _rel(anchor3, pair[0]).is_equal_approx(pair[1]) and (pair[0] as MeshInstance3D).layers == 1:
						parts.append(pair[0])
				r["i"] = int(r["i"]) + 1
				if parts.size() >= (MIN_GROUP if anchor3 == root else 2):
					_make_chunk(anchor3, parts, anchor3 == root)
				if Time.get_ticks_usec() > limit:
					return false
			r["groups"] = {}
			r["keys"] = []
			r["anchors"] = {}
			r["state"] = 4
			return Time.get_ticks_usec() < limit
	return true


static func _put(groups: Dictionary, key: String, pair: Array) -> void:
	if not groups.has(key):
		groups[key] = []
	(groups[key] as Array).append(pair)


## Lage im Ankerknoten (bleibt gleich, wenn der ganze Anker bewegt wird)
static func _rel(anchor: Node3D, m: Node3D) -> Transform3D:
	return anchor.global_transform.affine_inverse() * m.global_transform


# --- Was darf zusammen? ----------------------------------------------------------------------------

static func _mat_of(m: MeshInstance3D) -> Material:
	return m.material_override if m.material_override else (m.get_surface_override_material(0) if m.get_surface_override_material(0) else m.mesh.surface_get_material(0))


## Knoten, an den das Teil angehängt werden darf (Ort oder direkter Elternknoten in einem Ding mit Skript); null = bleibt einzeln.
static func _eligible(m: MeshInstance3D, root: Node3D, anchors: Dictionary) -> Node3D:
	if m.get_script() != null or not String(m.name).begins_with("@") or m.mesh == null or m.mesh.get_surface_count() != 1:
		return null
	if m.layers != 1 or m.transparency > 0.0 or m.material_overlay != null or m.skin != null or m.extra_cull_margin > 0.0 or not m.is_visible_in_tree():
		return null
	if m.has_meta("no_batch") or not m.get_groups().is_empty() or not _mat_ok(_mat_of(m), m.mesh):
		return null
	if m.mesh is ArrayMesh and (m.mesh as ArrayMesh).get_blend_shape_count() > 0:
		return null
	if m.global_basis.determinant() <= 0.000000001:
		return null
	var f := _flatten(m.mesh)
	if f.is_empty() or (f["v"] as PackedVector3Array).size() > MAX_TRIS * 3:
		return null
	match _parent_kind(m.get_parent(), root, anchors):
		1: return root
		2: return m.get_parent() as Node3D
	return null


## 1 = reine Kulisse bis zum Ort, 2 = gehört zu etwas mit Skript (nur untereinander), 0 = Finger weg (Physik, Animation, Figuren).
static func _parent_kind(n: Node, root: Node3D, seen: Dictionary) -> int:
	if n == root:
		return 1
	if n == null or not n is Node3D:
		return 0
	if seen.has(n):
		return seen[n]
	var c := n.get_class()
	var kind := 1
	if n.has_meta("no_batch") or n is Skeleton3D or n is CharacterBody3D or n is RigidBody3D or n is Camera3D \
			or not n.find_children("*", "AnimationPlayer", false, false).is_empty():
		kind = 0
	elif n.get_script() != null or not n.get_groups().is_empty() or not (c == "Node3D" or c == "MeshInstance3D" or c == "StaticBody3D"):
		kind = 2
	var up := _parent_kind(n.get_parent(), root, seen)
	kind = 0 if up == 0 or kind == 0 else maxi(kind, up)
	seen[n] = kind
	return kind


static func _mat_ok(mat: Material, _mesh: Mesh) -> bool:
	var m := mat as BaseMaterial3D
	if m == null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED \
			or m.grow or m.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED:
		return false
	# Muster, das am einzelnen Teil festgemacht ist (Stirnholz mit Ringen, bewegliche Dinge), ginge beim Verschmelzen verloren.
	# Das leichte Schmutzbild (Look.grime) hat keine Mitte – dem ist es gleich.
	if m.uv1_triplanar and not m.uv1_world_triplanar and m.albedo_texture != null and not m.albedo_texture.resource_path.ends_with("grime.jpg"):
		return false
	# Relief über Bildkoordinaten braucht Tangenten – solche Modelle bleiben einzeln
	return m.uv1_triplanar or not m.normal_enabled


## Darf das Material mit anderen Farbtönen zusammen? → [Schlüssel, gemeinsames Material], sonst [].
static func _look_key(mat: BaseMaterial3D) -> Array:
	var c := mat.albedo_color
	if mat.emission_enabled or mat.vertex_color_use_as_albedo or mat.next_pass != null or SnowCover.has(mat) or maxf(c.r, maxf(c.g, c.b)) > 1.0:
		return []
	var id := mat.get_instance_id()
	if _look_keys.has(id):
		return _look_keys[id][0]
	var key := PackedStringArray([mat.get_class()])
	for p: Dictionary in mat.get_property_list():
		var n: String = p["name"]
		if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE) or n == "albedo_color" or n.begins_with("resource_") or n == "script":
			continue
		var v: Variant = mat.get(n)
		if v is Object:
			key.append(str((v as Object).get_instance_id()))
		elif n == "roughness" or n == "metallic":
			key.append("%.1f" % float(v))   # kleinere Unterschiede sieht niemand
		else:
			key.append(var_to_str(v))
	var k := "|".join(key)
	if not _shared.has(k):
		var s := mat.duplicate() as BaseMaterial3D
		s.albedo_color = Color.WHITE
		s.vertex_color_use_as_albedo = true
		s.vertex_color_is_srgb = true
		_shared[k] = s
	var out := [k.md5_text(), _shared[k]]
	_look_keys[id] = [out, mat]   # Material festhalten, damit die Nummer gültig bleibt
	return out


static func _key(m: MeshInstance3D, anchor: Node3D, tint: bool, fixed: float, grow: float) -> String:
	var mat := _mat_of(m) as BaseMaterial3D
	var lk := _look_key(mat) if tint else []
	var look: String = lk[0] if not lk.is_empty() else str(mat.get_instance_id())
	if not tint:
		return "%d|%s|%d|%.0f" % [anchor.get_instance_id(), look, m.cast_shadow, m.visibility_range_end]
	var c := anchor.global_transform.affine_inverse() * (m.global_transform * m.get_aabb().get_center())
	var view := m.visibility_range_end
	var cell := 10.0 if view > 0.0 and view <= 60.0 else (14.0 if view > 0.0 and view <= 140.0 else 22.0)
	cell = (fixed if fixed > 0.0 else cell) * grow
	var high := 2.6 if fixed > 0.0 else 6.0 * grow
	return "%s|%d|%.0f|%d|%d|%d" % [look, m.cast_shadow, view, floori(c.x / cell), floori(c.y / high), floori(c.z / cell)]


# --- Verschmelzen ------------------------------------------------------------------------------------

## Netz ohne Index (je Dreieck drei Ecken), einmal je Netz gerechnet.
static func _flatten(mesh: Mesh) -> Dictionary:
	var id := mesh.get_instance_id()
	if _flat.has(id):
		return _flat[id]
	var out := {}
	var a: Array = mesh.surface_get_arrays(0)
	var prim := (mesh as ArrayMesh).surface_get_primitive_type(0) if mesh is ArrayMesh else Mesh.PRIMITIVE_TRIANGLES
	if prim == Mesh.PRIMITIVE_TRIANGLES and a.size() == Mesh.ARRAY_MAX and a[Mesh.ARRAY_NORMAL] != null and a[Mesh.ARRAY_BONES] == null:
		var n_idx: int = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] != null else 0
		if maxi(n_idx, (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) > MAX_TRIS * 3:
			out = {"v": _too_big()}
		else:
			if n_idx > 0:
				var st := SurfaceTool.new()
				st.create_from_arrays(a)
				st.deindex()
				a = st.commit_to_arrays()
			out = {"v": a[Mesh.ARRAY_VERTEX], "n": a[Mesh.ARRAY_NORMAL], "uv": a[Mesh.ARRAY_TEX_UV], "c": a[Mesh.ARRAY_COLOR]}
	_flat[id] = out
	# Netz festhalten, solange es im Zwischenspeicher steht (sonst könnte die Nummer neu vergeben werden)
	out["mesh"] = mesh
	return out if out.has("v") else {}


static func _too_big() -> PackedVector3Array:
	var v := PackedVector3Array()
	v.resize(MAX_TRIS * 3 + 3)
	return v


static func _merge(parts: Array[MeshInstance3D], inv: Transform3D, mat: BaseMaterial3D, tint: bool) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var use_uv := not mat.uv1_triplanar and (mat.albedo_texture != null or mat.emission_texture != null or mat.roughness_texture != null)
	var use_col := tint or mat.vertex_color_use_as_albedo
	for m in parts:
		var f := _flatten(m.mesh)
		var t := inv * m.global_transform
		var fv: PackedVector3Array = f["v"]
		v.append_array(t * fv)
		n.append_array(Transform3D(t.basis.inverse().transposed(), Vector3.ZERO) * (f["n"] as PackedVector3Array))
		if use_uv:
			if f["uv"] != null:
				uv.append_array(f["uv"])
			else:
				uv.resize(v.size())
		if use_col:
			if tint:
				var tc := PackedColorArray()
				tc.resize(fv.size())
				tc.fill((_mat_of(m) as BaseMaterial3D).albedo_color)
				col.append_array(tc)
			elif f["c"] != null:
				col.append_array(f["c"])
			else:
				var w := PackedColorArray()
				w.resize(fv.size())
				w.fill(Color.WHITE)
				col.append_array(w)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	if use_uv:
		a[Mesh.ARRAY_TEX_UV] = uv
	if use_col:
		a[Mesh.ARRAY_COLOR] = col
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return am


func _make_chunk(anchor: Node3D, parts: Array[MeshInstance3D], scenery: bool) -> void:
	var first := parts[0]
	var mat := _mat_of(first) as BaseMaterial3D
	var lk := _look_key(mat) if scenery else []
	var tint := false
	if not lk.is_empty():
		for m in parts:
			tint = tint or _mat_of(m) != mat
	var mid := Vector3.ZERO
	for m in parts:
		mid += m.global_position / float(parts.size())
	# Ursprung in die Mitte des Feldes (Genauigkeit, Sichtweite)
	var xf := Transform3D(anchor.global_basis.orthonormalized() if not scenery else Basis(), mid)
	var mi := MeshInstance3D.new()
	mi.name = "Batch"
	mi.set_meta("batch", true)
	mi.mesh = _merge(parts, xf.affine_inverse(), mat, tint)
	mi.material_override = lk[1] if tint else mat
	mi.cast_shadow = first.cast_shadow
	mi.gi_mode = first.gi_mode
	if first.visibility_range_end > 0.0:
		mi.visibility_range_end = first.visibility_range_end + minf(mi.mesh.get_aabb().size.length() * 0.5, 22.0)
		mi.visibility_range_end_margin = first.visibility_range_end_margin
		mi.visibility_range_fade_mode = first.visibility_range_fade_mode
	# intern: get_children() sieht es nicht (find_children schon – Prüfungen überspringen es am Meta „batch“)
	anchor.add_child(mi, false, Node.INTERNAL_MODE_BACK)
	mi.global_transform = xf
	var chunk := {"node": mi, "parts": parts, "mat": mat, "tint": tint, "root": anchor, "scenery": scenery, "dirty": false, "look": [], "mats": []}
	for m in parts:
		m.layers = 0
		_of[m] = chunk
		(chunk["look"] as Array).append(_rel(anchor, m))
		(chunk["mats"] as Array).append(_mat_state(_mat_of(m)))
		m.visibility_changed.connect(_on_part.bind(m))
		m.tree_exiting.connect(_drop.bind(m))
		# Kulisse: Elternknoten bewachen. Dinge mit Skript: jedes Teil selbst (Hebel, Klappen, Zeiger)
		var par: Node = m.get_parent() if scenery else m
		if par != anchor:
			if not _by_parent.has(par):
				_by_parent[par] = []
				var w := BatchWatch.new()
				w.on_change = _on_parent
				par.add_child(w, false, Node.INTERNAL_MODE_BACK)
			(_by_parent[par] as Array).append(m)
	_chunks.append(chunk)


## Woran man merkt, dass ein Material umgestellt wurde (Lampe an, Farbe geändert)
static func _mat_state(mat: Material) -> Array:
	var b := mat as BaseMaterial3D
	return [mat.get_instance_id(), b.albedo_color, b.emission_enabled] if b else [0, Color.BLACK, false]


# --- Doch bewegt? -----------------------------------------------------------------------------------

func _on_part(m: MeshInstance3D) -> void:
	if not _of.has(m):
		return
	# wird der ganze Ort ausgeblendet, verschwindet das Feld ohnehin mit
	var root: Node3D = _of[m]["root"]
	if is_instance_valid(root) and root.is_visible_in_tree() and not m.is_visible_in_tree():
		_drop(m)


func _on_parent(par: Node) -> void:
	if not _by_parent.has(par):
		return
	for m: Variant in (_by_parent[par] as Array).duplicate():
		if not is_instance_valid(m) or not _of.has(m):
			continue
		var c: Dictionary = _of[m]
		var i := (c["parts"] as Array).find(m)
		if i >= 0 and is_instance_valid(c["root"]) and not _rel(c["root"], m).is_equal_approx(c["look"][i]):
			_drop(m)
		else:
			_on_part(m)


## Ein Teil wieder einzeln zeichnen; das Feld wird im selben Bild ohne es neu gebaut.
func _drop(m: MeshInstance3D) -> void:
	if not _of.has(m):
		return
	var c: Dictionary = _of[m]
	_of.erase(m)
	if m.layers == 0:
		m.layers = 1
	var i := (c["parts"] as Array).find(m)
	if i >= 0:
		(c["parts"] as Array).remove_at(i)
		(c["look"] as Array).remove_at(i)
		(c["mats"] as Array).remove_at(i)
	if not c["dirty"]:
		c["dirty"] = true
		_dirty.append(c)
		if _dirty.size() == 1:
			_flush_dirty.call_deferred()


func _flush_dirty() -> void:
	if _dirty.is_empty():
		return
	var list := _dirty
	_dirty = []
	for c: Dictionary in list:
		c["dirty"] = false
		if not is_instance_valid(c["node"]) or (c["node"] as Node).is_queued_for_deletion() or not (c["node"] as Node).is_inside_tree():
			_chunks.erase(c)
			continue
		var parts: Array[MeshInstance3D] = c["parts"]
		if parts.is_empty():
			(c["node"] as Node).queue_free()
			_chunks.erase(c)
		else:
			(c["node"] as MeshInstance3D).mesh = _merge(parts, (c["node"] as Node3D).global_transform.affine_inverse(), c["mat"], c["tint"])


## Stichproben: je Bild ein paar Teile aus Feldern in der Nähe – wurde eins allein bewegt oder umgefärbt?
func _spot_check(eye: Vector3) -> void:
	if _chunks.is_empty():
		return
	var budget := 30
	var tries := 0
	while budget > 0 and tries < 40:
		tries += 1
		if _probe >= _chunks.size():
			_probe = 0
			_probe_part = 0
		var c: Dictionary = _chunks[_probe]
		if not is_instance_valid(c["node"]) or not (c["node"] as Node).is_inside_tree() \
				or (c["node"] as Node3D).global_position.distance_squared_to(eye) > (20.0 * 20.0 if not c["scenery"] else 35.0 * 35.0):
			_probe += 1
			_probe_part = 0
			continue
		var parts: Array = c["parts"]
		var n := mini(parts.size(), _probe_part + budget)
		while _probe_part < n:
			var m: MeshInstance3D = parts[_probe_part]
			budget -= 1
			if m.layers != 0 or _mat_state(_mat_of(m)) != c["mats"][_probe_part] or not _rel(c["root"], m).is_equal_approx(c["look"][_probe_part]):
				_drop(m)
				break
			_probe_part += 1
		if _probe_part >= parts.size():
			_probe += 1
			_probe_part = 0


# --- Für Tests und Zählwerk -------------------------------------------------------------------------------

func stats() -> Dictionary:
	return {"chunks": _chunks.size(), "parts": _of.size(), "open": _roots.filter(func(r: Dictionary) -> bool: return int(r["state"]) != 4).size()}


## Warum bleibt etwas einzeln? (nur Fehlersuche: --batch-why)
func why(root: Node3D) -> Dictionary:
	var out := {}
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.layers == 0 or m.has_meta("batch") or not m.is_visible_in_tree() or m.mesh == null:
			continue
		var r := "gruppe zu klein"
		var mat := _mat_of(m)
		if m.get_script() != null or not String(m.name).begins_with("@"): r = "name/skript"
		elif m.mesh.get_surface_count() != 1: r = "mehrere flächen"
		elif not m.get_groups().is_empty() or m.has_meta("no_batch"): r = "gruppe/meta"
		elif not mat is BaseMaterial3D: r = "shader"
		elif (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: r = "durchsichtig"
		elif not _mat_ok(mat, m.mesh): r = "material (lokal/normal)"
		elif _parent_kind(m.get_parent(), root, {}) == 0: r = "elternknoten"
		elif _parent_kind(m.get_parent(), root, {}) == 2: r = "einzeln in Ding mit Skript"
		elif _eligible(m, root, {}) == null: r = "sonst (groß?)"
		out[r] = int(out.get(r, 0)) + 1
	return out


func chunk_of(m: MeshInstance3D) -> Node:
	return _of[m]["node"] if _of.has(m) else null
