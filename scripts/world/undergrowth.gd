class_name Undergrowth
extends Node3D
## Unterholz (Christian 23.12.2026: „dichterer Waldboden“): Heidelbeersträucher, Fichten-Keimlinge, Moospolster, morsche Stümpfe,
## dürre Zweige und Grasbüschel – nur im Umkreis des Spielers. Ein Sammel-Netz je Art, also sechs bis sieben Zeichenaufrufe insgesamt.
##
## Der Boden ist in 8-m-Kacheln geteilt; jede Kachel würfelt immer dasselbe (fester Zufall je Kachel), darum steht beim Zurückkommen
## alles am alten Platz. Kacheln entstehen in kleinen Häppchen (BUDGET je Bild), am Rand wachsen die Pflanzen weich ein (Shader fade_end).
## Kein Körper, kein Schatten, keine Tarnung. Mengen: data/world/live_world.json „undergrowth“, Regler: Einstellungen → Unterholz.

const TILE := 8.0
const BUDGET_USEC := 900
const KINDS := ["blueberry", "seedling", "moss", "stump", "twigs", "tuft", "bramble"]

static var current: Undergrowth

var radius: float = 34.0
var _mmis: Dictionary = {}      ## Art → MultiMeshInstance3D
var _tiles: Dictionary = {}     ## Kachel → {Art: PackedFloat32Array (16 Zahlen je Pflanze)}
var _queue: Array[Vector2i] = []
var _center := Vector2i(99999, 99999)
var _dirty := false
var _show_t: float = 0.0
var _poll_t: float = 0.0
var _built_sig: int = -1        ## Zahl der gebauten Dinge (Zelt, Zäune …) – ändert sie sich, wird neu gewachsen
var _amount: float = -1.0
var _patch := FastNoiseLite.new()
var _wet := FastNoiseLite.new()


func _enter_tree() -> void:
	current = self


func _exit_tree() -> void:
	if current == self:
		current = null


func _ready() -> void:
	name = "Undergrowth"
	radius = float(_cfg("radius", 34.0))
	_patch.seed = 77
	_patch.frequency = 0.045
	_patch.fractal_octaves = 3
	_wet.seed = 311
	_wet.frequency = 0.07
	for k: String in KINDS:
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Under_" + k
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.material_override = material(k)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh(k)
		mmi.multimesh = mm
		add_child(mmi)
		_mmis[k] = mmi


static func _cfg(key: String, fallback: Variant) -> Variant:
	return (LiveWorld.data().get("undergrowth", {}) as Dictionary).get(key, fallback)


## Menge nach Regler und Grafikstufe (0 = aus)
static func amount() -> float:
	return Settings.undergrowth * {"low": 0.4, "medium": 0.75}.get(Settings.quality, 1.0)


# --- Formen und Materialien ---------------------------------------------------------------------------

static func mesh(kind: String) -> Mesh:
	match kind:
		"blueberry": return _fan_mesh()
		"bramble": return _fan_mesh(0.5)
		"seedling": return _seedling_mesh()
		"moss": return _dome_mesh()
		"stump": return _stump_mesh()
		"twigs": return TreeKit.root_mesh()
	return Forest._cross_quad_mesh()


## Strauch: fünf Karten, die wie Blütenblätter aus der Mitte nach außen kippen – von der Seite buschig, von oben kein Kartenkreuz
## top = oberer Bildrand, der benutzt wird (die Brombeere füllt nur die untere Hälfte)
static func _fan_mesh(top_v: float = 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var a := TAU * float(k) / 5.0 + 0.2
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * 0.42
		var foot := out * -0.06
		var top := out * (0.52 if k % 2 == 0 else 0.34) + Vector3.UP * (0.78 if k % 2 == 0 else 1.0)
		var pts := [foot - side * 0.8, foot + side * 0.8, top + side, top - side]
		var uvs := [Vector2(0.05, 1), Vector2(0.95, 1), Vector2(1, top_v), Vector2(0, top_v)]
		for idx: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(Color(1, 1, 1) * (0.5 if idx < 2 else 1.05))
			st.set_normal((Vector3.UP + out * 0.35).normalized())
			st.set_uv(uvs[idx])
			st.add_vertex(pts[idx])
	return st.commit()


## Kleine Fichte: drei Astebenen aus denselben Ast-Karten wie die großen
static func _seedling_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	var layer := Forest._fir_layer_mesh(5)
	for i in 3:
		var f := float(i) / 2.0
		var r := lerpf(0.42, 0.17, f)
		st.append_from(layer, 0, Transform3D(Basis(Vector3.UP, i * 0.9).scaled_local(Vector3(r, 0.42, r)), Vector3(0, lerpf(0.02, 0.6, f), 0)))
	return st.commit()


## Moospolster: flache, unregelmäßige Kuppel
static func _dome_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	const N := 9
	var rings: Array = []
	for ring: Vector2 in [Vector2(1.0, -0.12), Vector2(0.86, 0.5), Vector2(0.48, 0.92)]:
		var row: Array[Vector3] = []
		for i in N:
			var a := TAU * i / N
			var w := ring.x * rng.randf_range(0.82, 1.12)
			row.append(Vector3(cos(a) * w, ring.y * rng.randf_range(0.85, 1.1), sin(a) * w))
		rings.append(row)
	st.set_smooth_group(0)
	for k in 2:
		for i in N:
			var a0: Vector3 = rings[k][i]
			var a1: Vector3 = rings[k][(i + 1) % N]
			var b0: Vector3 = rings[k + 1][i]
			var b1: Vector3 = rings[k + 1][(i + 1) % N]
			for p: Vector3 in [a0, a1, b0, a1, b1, b0]:
				st.set_color(Color(1, 1, 1) * lerpf(0.6, 1.0, clampf(p.y, 0.0, 1.0)))
				st.add_vertex(p)
	for i in N:
		for p: Vector3 in [rings[2][i], rings[2][(i + 1) % N], Vector3(0.03, 1.0, -0.02)]:
			st.set_color(Color.WHITE)
			st.add_vertex(p)
	st.index()
	st.generate_normals()
	return st.commit()


## Morscher Stumpf: unten ausgestellt, oben ausgefranst abgebrochen
static func _stump_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	const N := 10
	var rows: Array = []
	for lvl: Vector2 in [Vector2(1.45, -0.15), Vector2(1.08, 0.28), Vector2(0.95, 1.0)]:
		var row: Array[Vector3] = []
		for i in N:
			var a := TAU * i / N
			var w := lvl.x * (rng.randf_range(0.85, 1.25) if lvl.y < 0.0 else rng.randf_range(0.95, 1.05))
			row.append(Vector3(cos(a) * w, lvl.y * (rng.randf_range(0.62, 1.15) if lvl.y > 0.9 else 1.0), sin(a) * w))
		rows.append(row)
	st.set_smooth_group(0)
	for k in 2:
		for i in N:
			var a0: Vector3 = rows[k][i]
			var a1: Vector3 = rows[k][(i + 1) % N]
			var b0: Vector3 = rows[k + 1][i]
			var b1: Vector3 = rows[k + 1][(i + 1) % N]
			for p: Vector3 in [a0, a1, b0, a1, b1, b0]:
				st.add_vertex(p)
	st.set_smooth_group(1)
	for i in N:
		for p: Vector3 in [rows[2][i], rows[2][(i + 1) % N], Vector3(0, 0.62, 0)]:
			st.add_vertex(p)
	st.index()
	st.generate_normals()
	return st.commit()


static func material(kind: String) -> Material:
	var m: ShaderMaterial
	match kind:
		"blueberry":
			m = BuildKit.foliage_mat("blueberry", 0.05, 1.0, 0.0, true, false, 1.0, 0.018).duplicate()
			m.set_shader_parameter("dabs", 1.0)
			m.set_shader_parameter("snow_hold", 0.95)
			m.set_shader_parameter("snow_bury", 0.3)
			m.set_shader_parameter("tint", Color(1.75, 1.7, 1.45))
		"bramble":
			# Brombeere bleibt im Winter grün: dunkle, dreizählige Blätter (Christians Fotos 01.01.2027)
			m = BuildKit.foliage_mat("bramble", 0.05, 1.0, 0.0, true, false, 1.0, 0.02).duplicate()
			m.set_shader_parameter("dabs", 1.0)
			m.set_shader_parameter("snow_hold", 0.95)
			m.set_shader_parameter("snow_bury", 0.25)
			m.set_shader_parameter("tint", Color(0.85, 0.9, 0.85))
		"seedling":
			m = Forest.plant_mat("needles_small").duplicate()
			m.set_shader_parameter("sway", 0.05)
			m.set_shader_parameter("dabs", 1.0)
			m.set_shader_parameter("dabs_height", 1.0)
			m.set_shader_parameter("snow_hold", 0.95)
		"moss":
			m = BuildKit.foliage_mat("moss", 0.0, 1.0, 0.0, false, true, 1.3, 0.0).duplicate()
			m.set_shader_parameter("tint", Color(0.95, 1.05, 0.72))
			m.set_shader_parameter("snow_bury", 0.7)   # unter der Decke nur noch sanfte Buckel
		"stump", "twigs":
			m = TreeKit.bark_mat("dead" if kind == "stump" else "bark").duplicate()
			m.set_shader_parameter("tint", Color(0.62, 0.56, 0.5) if kind == "stump" else Color(0.5, 0.43, 0.37))
			SnowCover.register(m)
		_:
			m = Forest.plant_mat("grass").duplicate()
			m.set_shader_parameter("tint", Color(1.3, 1.08, 0.7))
			m.set_shader_parameter("snow_bury", 0.45)
	m.set_shader_parameter("fade_end", float(_cfg("radius", 34.0)))
	m.set_shader_parameter("fade_len", 9.0)
	return m


# --- Kacheln --------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_poll_t -= delta
	if _poll_t <= 0.0:
		_poll_t = 1.0
		_check_changes()
	if _amount <= 0.0:
		return
	focus(cam.global_position)
	var limit := Time.get_ticks_usec() + BUDGET_USEC
	while not _queue.is_empty() and Time.get_ticks_usec() < limit:
		# je Bild nur eine Pflanzenart einer Kachel (Christian 01.01.2027: im Graben ist das Ausrechnen teurer)
		if _build(_queue[0], 1):
			_queue.pop_front()
	_show_t -= delta
	if _dirty and (_show_t <= 0.0 or _queue.is_empty()):
		_show_t = 0.35
		_show()


## Regler/Grafikstufe verstellt oder etwas gebaut (Zelt, Zaun)? Dann alles neu wachsen lassen.
func _check_changes() -> void:
	var a := amount()
	var sig := get_tree().get_node_count_in_group("structure") * 100 + get_tree().get_node_count_in_group("tent_camp")
	if not is_equal_approx(a, _amount) or sig != _built_sig:
		_amount = a
		_built_sig = sig
		reset()


func reset() -> void:
	_tiles.clear()
	_queue.clear()
	_center = Vector2i(99999, 99999)
	_dirty = true
	_show()


func focus(eye: Vector3) -> void:
	var c := Vector2i(floori(eye.x / TILE), floori(eye.z / TILE))
	if c == _center:
		return
	_center = c
	var reach := ceili(radius / TILE)
	var near := func(k: Vector2i) -> float: return (Vector2(k) + Vector2(0.5, 0.5)).distance_to(Vector2(eye.x, eye.z) / TILE) * TILE
	for k: Vector2i in _tiles.keys():
		if float(near.call(k)) > radius + TILE * 1.6:
			_tiles.erase(k)
			_dirty = true
	# angefangene Kachel verwerfen, sonst gälte sie als fertig
	if _work.has("k") and int(_work["next"]) < KINDS.size():
		_tiles.erase(_work["k"])
		_work = {}
	_queue.clear()
	for x in range(c.x - reach, c.x + reach + 1):
		for z in range(c.y - reach, c.y + reach + 1):
			var k := Vector2i(x, z)
			if not _tiles.has(k) and float(near.call(k)) < radius + TILE * 0.75:
				_queue.append(k)
	_queue.sort_custom(func(p: Vector2i, q: Vector2i) -> bool: return float(near.call(p)) < float(near.call(q)))


## Alles sofort (Vorschau, Tests)
func finish_now(eye: Vector3) -> void:
	_amount = amount()
	_built_sig = get_tree().get_node_count_in_group("structure") * 100 + get_tree().get_node_count_in_group("tent_camp")
	focus(eye)
	while not _queue.is_empty():
		_build(_queue.pop_front())
	_show()


## Darf hier etwas wachsen? (Wald, nicht auf Weg, Wasser, Hof, in Orten oder unter Gebautem)
func allowed(x: float, z: float) -> bool:
	if Terrain.yard_distance(x, z) < 2.5 or WorldMap.trail_info(x, z).x < 0.45:
		return false
	if maxf(absf(x), absf(z)) < WildForest.INNER and Forest._blocked_for_plants(x, z):
		return false
	var g := Terrain.height_at(x, z)
	if Terrain.water_level_at(x, z) > g - 0.12 or Terrain.road_distance(x, z) < 3.2 and z > 14.0:
		return false
	return WorldMap.tree_density(x, z, g, false) > 0.3


var _work: Dictionary = {}   ## angefangene Kachel: Zufall, nächste Art


## Kachel wachsen lassen, höchstens `kinds` Arten auf einmal; true = fertig
func _build(k: Vector2i, kinds: int = 99) -> bool:
	if _work.get("k") != k or not _tiles.has(k):
		var fresh := RandomNumberGenerator.new()
		fresh.seed = hash(k) + 9137
		_work = {"k": k, "rng": fresh, "next": 0}
		var empty := {}
		for kind: String in KINDS:
			empty[kind] = PackedFloat32Array()
		_tiles[k] = empty
	var rng: RandomNumberGenerator = _work["rng"]
	var out: Dictionary = _tiles[k]
	_dirty = true
	var x0 := k.x * TILE
	var z0 := k.y * TILE
	var share := TILE * TILE / 100.0 * _amount
	var keep_off: Array[Vector3] = []
	for g: String in ["structure", "tent_camp"]:
		for n in get_tree().get_nodes_in_group(g):
			var q := (n as Node3D).global_position if n is Node3D else Vector3.INF
			if absf(q.x - x0) < 16.0 and absf(q.z - z0) < 16.0:
				keep_off.append(Vector3(q.x, 4.0 if g == "tent_camp" else 1.8, q.z))
	var from: int = _work["next"]
	var to := mini(from + kinds, KINDS.size())
	for kind: String in KINDS.slice(from, to):
		var want := float(_cfg(kind, 0.0)) * share
		var n := int(want) + (1 if rng.randf() < fmod(want, 1.0) else 0)
		for i in n:
			var x := x0 + rng.randf() * TILE
			var z := z0 + rng.randf() * TILE
			var roll := rng.randf()
			var yaw := rng.randf() * TAU
			var s := rng.randf()
			var tone := rng.randf_range(0.8, 1.15)
			# Teppiche statt gleichmäßiger Streuung: Heidelbeere auf trockenen Flecken, Moos in feuchten, Gras dazwischen
			var berry := smoothstep(-0.18, 0.22, _patch.get_noise_2d(x, z))
			var damp := smoothstep(-0.25, 0.3, _wet.get_noise_2d(x, z))
			var chance: float = {"blueberry": berry, "moss": damp, "tuft": 1.0 - berry * 0.8, "seedling": 0.35 + 0.65 * (1.0 - berry)}.get(kind, 1.0)
			if roll > chance:
				continue
			# Waldrand, Gräben und Lücken gehören der Brombeere und dem dürren Gras, im Buchenlaub wächst sonst wenig
			var li := Vector2.ZERO
			var verge := 0.0
			if kind in ["bramble", "tuft", "blueberry", "moss"]:
				li = Terrain.leaf_info(x, z, 0.0)
				verge = maxf(li.y, 1.0 - smoothstep(1.5, 6.0, minf(WorldMap.trail_info(x, z).x, Terrain.road_distance(x, z) - Terrain.ROAD_HALF if z > 14.0 else INF)))
			var again := rng.randf()
			match kind:
				"bramble":
					if again > maxf(0.1 * berry, 0.95 * verge):
						continue
				"tuft":
					if again > maxf(1.0 - li.x * 0.75, verge):
						continue
				"blueberry", "moss":
					if again < li.x * 0.85:
						continue
			if not allowed(x, z):
				continue
			var off := false
			for q in keep_off:
				off = off or Vector2(q.x - x, q.z - z).length() < q.y
			if off:
				continue
			_put(out, kind, x, z, yaw, s, tone, rng)
	_work["next"] = to
	return to >= KINDS.size()


func _put(out: Dictionary, kind: String, x: float, z: float, yaw: float, s: float, tone: float, rng: RandomNumberGenerator) -> void:
	var gr := SnowTracks.ground(Vector3(x, 0, z))
	var y: float = gr[0]   # wirkliche Bodenfläche (im Graben weicht das 1-m-Netz ab)
	var b := Basis(Vector3.UP, yaw)
	match kind:
		"blueberry":
			var w := lerpf(0.55, 1.0, s)
			_add(out, kind, b.scaled_local(Vector3(w, lerpf(0.26, 0.46, rng.randf()), w)), Vector3(x, y - 0.03, z), Color(tone, tone, tone * 0.95))
		"seedling":
			var h := lerpf(0.3, 1.0, s * s)
			var green := Color(0.10, 0.17, 0.09).lerp(Color(0.15, 0.22, 0.11), rng.randf()) * tone
			_add(out, kind, b.scaled_local(Vector3(h, h, h)), Vector3(x, y - 0.03, z), green)
		"bramble":
			var w := lerpf(0.5, 1.05, s)
			_add(out, kind, _on_slope(gr[1]) * b.scaled_local(Vector3(w, lerpf(0.28, 0.55, rng.randf()), w)), Vector3(x, y - 0.04, z), Color(tone, tone, tone))
		"moss":
			var r := lerpf(0.22, 0.7, s * s)
			_add(out, kind, _on_slope(gr[1]) * b.scaled_local(Vector3(r, lerpf(0.05, 0.13, s), r * rng.randf_range(0.7, 1.2))), Vector3(x, y, z), Color(tone, tone, tone))
		"stump":
			var r := lerpf(0.13, 0.24, s)
			var h := lerpf(0.16, 0.30, rng.randf())
			_add(out, kind, b.scaled_local(Vector3(r, h, r)), Vector3(x, y, z), Color(tone, tone, tone))
			# immer mit Moos: auf der Krone und an einer Seite am Fuß
			_add(out, "moss", b.scaled_local(Vector3(r * 0.92, 0.06, r * 0.86)), Vector3(x, y + h * 0.78, z), Color(tone, tone, tone))
			_add(out, "moss", b.scaled_local(Vector3(r * 1.3, 0.09, r)), Vector3(x, y, z) + b * Vector3(r * 1.1, 0, 0), Color(tone, tone, tone))
		"twigs":
			var len := lerpf(0.4, 1.7, s)
			var lie := _on_slope(gr[1]) * b * Basis(Vector3.RIGHT, PI * 0.5 + rng.randf_range(-0.12, 0.12))
			var th := lerpf(0.008, 0.022, s)
			_add(out, kind, lie.scaled_local(Vector3(th, len, th)), Vector3(x, y + 0.025, z), Color(tone, tone, tone))
		_:
			var w := lerpf(0.3, 0.65, s)
			_add(out, kind, b.scaled_local(Vector3(w, w * 0.75, w)), Vector3(x, y - 0.02, z), Color(tone, tone, tone * 0.9))


static func _on_slope(up: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, up)) if up.y < 0.9999 else Basis()


static func _add(out: Dictionary, kind: String, b: Basis, o: Vector3, c: Color) -> void:
	# ohne „as“: der Umweg über einen Typ macht eine Kopie, und das Angehängte wäre weg
	out[kind].append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, c.r, c.g, c.b, 1.0]))


func _show() -> void:
	_dirty = false
	var mid := Vector3((_center.x + 0.5) * TILE, 0, (_center.y + 0.5) * TILE)
	for kind: String in KINDS:
		var buf := PackedFloat32Array()
		for t: Dictionary in _tiles.values():
			buf.append_array(t[kind])
		var mmi: MultiMeshInstance3D = _mmis[kind]
		var mm := mmi.multimesh
		var n := buf.size() / 16
		if mm.instance_count != n:
			mm.instance_count = n
		if n > 0:
			mm.buffer = buf
		mmi.visible = n > 0
		mmi.set_meta("mid", mid)   # fürs Zählwerk
		mmi.custom_aabb = AABB(mid - Vector3(radius + 12.0, 250.0, radius + 12.0), Vector3(radius * 2.0 + 24.0, 700.0, radius * 2.0 + 24.0))


## Für Tests: Zahl je Art
func counts() -> Dictionary:
	var c := {}
	for kind: String in KINDS:
		var n := 0
		for t: Dictionary in _tiles.values():
			n += (t[kind] as PackedFloat32Array).size() / 16
		c[kind] = n
	return c
