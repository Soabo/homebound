class_name SnowTracks
extends Node3D
## Spuren im Schnee (Etappe 2, Spätherbst): eigene Stiefelabdrücke und die Abdrücke der Wesen
## (Kreatur, Zerfleischer, Sucher, Wechselbalg). Sie verblassen über track_hours und verschwinden unter Neuschnee
## (track_cover_snow) oder wenn der Schnee taut. Werte: WorldConfig track_*.
## Ein Sammel-Netz je Abdruck mit Ringpuffer – kostet kaum etwas. Bilder von Christian (11.12.):
## assets/textures/tracks/<name>.png (weiß, Deckkraft = Abdruck, Zehen oben = vorn), linke Abdrücke gespiegelt.
## 23.12.: echte Mulden statt flacher Bilder (shaders/snow_print.gdshader), am Hang geneigt; dazu Tierspuren (Hase, Reh, Fuchs,
## Krähe): laufende Tiere hinterlassen sie, und in manchen Waldstücken liegt morgens schon eine Fährte (live_world.json „animal_tracks“).

const MAX := 700
## Schrittweite je Wesen (× 0,85 m)
const CREATURE_GROUPS := {"creature": 1.0, "mauler": 1.35, "seeker": 1.7, "changeling": 0.9, "schellenbalg": 1.25, "scurrier": 0.55, "glassman": 1.15}
## Abdruck je Ring: Bild und Länge in Metern (Breite aus dem Bildformat)
const PRINTS := {"boot": ["boot", 0.31], "creature": ["creature_foot", 0.27], "creature_hand": ["creature_hand", 0.22],
	"mauler": ["mauler_paw", 0.36], "seeker": ["seeker_foot", 0.44], "changeling": ["creature_hand", 0.25],
	"schellenbalg": ["hoof", 0.17], "scurrier": ["creature_hand", 0.16],
	"glassman": ["barefoot", 0.33], "collector": ["seeker_foot", 0.62], "stranger": ["boot", 0.3], "child": ["boot", 0.19]}   # Christian 14.12.: der Schellenbalg hinterlässt Hufe
## Harmlose Tiere: Bild, Länge (m), Schrittweite (m), Abstand links/rechts (m); hare = ein ganzer Sprung mit allen vier Pfoten
const ANIMALS := {"hare": ["hare", 0.42, 1.15, 0.0], "deer": ["deer", 0.085, 0.52, 0.07], "fox": ["paw", 0.06, 0.36, 0.02],
	"wolf": ["paw", 0.105, 0.62, 0.05], "lynx": ["paw", 0.085, 0.5, 0.04], "crow": ["bird", 0.075, 0.13, 0.045]}
const CELL := 40.0               ## Waldstück für fertige Fährten (m)

static var current: SnowTracks

var _boot: Ring
var _rings: Dictionary = {}   ## Wesen-Gruppe (und "creature_hand") -> Ring
var _last_pos: Dictionary = {}   ## Instanz-ID -> [letzte Spurposition, links/rechts]
var _animals: Dictionary = {}    ## Tierart -> Ring
var _cells: Dictionary = {}      ## Waldstück -> Tag, an dem dort schon gewürfelt wurde
var _todo: Array = []            ## noch zu setzende Abdrücke fertiger Fährten: [Ring, Ort, Richtung, gespiegelt, Alter in Std.]
var _cell_t: float = 2.0
var _fade_t: float = 0.0
var _left := false


class Ring:
	extends RefCounted
	var mmi: MultiMeshInstance3D
	var born: PackedFloat32Array = PackedFloat32Array()   ## Spielstunde
	var fallen: PackedFloat32Array = PackedFloat32Array()  ## snowfall_total beim Abdruck
	var alpha: PackedFloat32Array = PackedFloat32Array()   ## aktuelle Deckkraft (auch ohne Grafik lesbar)
	var at: PackedVector3Array = PackedVector3Array()    ## Ort und Richtung (auch ohne Grafik lesbar)
	var yaw: PackedFloat32Array = PackedFloat32Array()
	var look: PackedColorArray = PackedColorArray()   ## Tiefe, Erde, Zufall
	var next: int = 0
	var used: int = 0
	var total: int = 0       ## alle je gesetzten Abdrücke (fortlaufend; für den Sammler, der einer Spur nachgeht)


func _ready() -> void:
	name = "SnowTracks"
	current = self
	_boot = _make_ring("Boots", "boot")
	for k: String in PRINTS:
		if k != "boot":
			_rings[k] = _make_ring("Prints_" + k, k)
	for k: String in ANIMALS:
		_animals[k] = _make_ring("Animal_" + k, k)
	var pl := get_tree().get_first_node_in_group("player")
	if pl and pl.has_signal("stepped"):
		pl.connect("stepped", _on_player_step)
	else:
		call_deferred("_connect_player")


func _connect_player() -> void:
	var pl := get_tree().get_first_node_in_group("player")
	if pl and pl.has_signal("stepped") and not pl.is_connected("stepped", _on_player_step):
		pl.connect("stepped", _on_player_step)


func _exit_tree() -> void:
	if current == self:
		current = null


func _make_ring(n: String, kind: String) -> Ring:
	var r := Ring.new()
	var def: Array = PRINTS[kind] if PRINTS.has(kind) else ANIMALS[kind]
	var mesh := print_mesh(String(def[0]), float(def[1]), 0.035 if kind == "hare" else -1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	r.mmi = MultiMeshInstance3D.new()
	r.mmi.name = n
	r.mmi.multimesh = mm
	r.mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Abdrücke liegen überall auf der Karte: feste, große Hülle (sonst wird das Netz falsch weggeschnitten)
	r.mmi.custom_aabb = AABB(Vector3(-1200, -300, -1200), Vector3(2400, 900, 2400))
	add_child(r.mmi)
	r.born.resize(MAX)
	r.fallen.resize(MAX)
	r.alpha.resize(MAX)
	r.look.resize(MAX)
	r.at.resize(MAX)
	r.yaw.resize(MAX)
	return r


## Feste Abdrücke, die zu einem Ort gehören (verblassen nicht). list = [[Ort (x, z) lokal, Richtung, gespiegelt, Streckung], …]
static func fixed_prints(root: Node3D, kind: String, list: Array) -> MultiMeshInstance3D:
	var def: Array = PRINTS[kind]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = print_mesh(String(def[0]), float(def[1]))
	mm.instance_count = list.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = list.size()
	var inv := root.global_transform.affine_inverse()
	for i in list.size():
		var e: Array = list[i]
		var g := ground(root.to_global(Vector3((e[0] as Vector2).x, 0, (e[0] as Vector2).y)))
		var w := root.to_global(Vector3((e[0] as Vector2).x, 0, (e[0] as Vector2).y))
		var up: Vector3 = g[1]
		var tilt := Basis(Quaternion(Vector3.UP, up)) if up.y < 0.9999 else Basis()
		var b := tilt * Basis(Vector3.UP, float(e[1]) + root.global_rotation.y) * Basis.from_scale(Vector3(-1.0 if bool(e[2]) else 1.0, 1.0, float(e[3])))
		mm.set_instance_transform(i, inv * Transform3D(b, Vector3(w.x, float(g[0]), w.z) + up * (0.018 + rng.randf() * 0.004)))
		mm.set_instance_color(i, Color(rng.randf_range(0.6, 1.0), rng.randf_range(0.15, 0.6), rng.randf(), rng.randf_range(0.6, 0.9)))
	var mi := MultiMeshInstance3D.new()
	mi.name = "FixedPrints"
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


static func print_mesh(file: String, length: float, depth: float = -1.0) -> PlaneMesh:
	var tex := load("res://assets/textures/tracks/depth/%s.png" % file) as Texture2D
	var mesh := PlaneMesh.new()
	var size := Vector2(length * float(tex.get_width()) / tex.get_height(), length)
	const GROW := 1.6   # wie in tools/tracks_gen.py: das Tiefenbild hat ringsum Platz für den Wulst
	mesh.size = size * GROW
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/snow_print.gdshader")
	m.set_shader_parameter("print_tex", tex)
	m.set_shader_parameter("size_m", size)
	m.set_shader_parameter("grow", GROW)
	m.set_shader_parameter("depth_m", clampf(length * 0.2, 0.012, 0.06) if depth < 0.0 else depth)
	mesh.material = m
	return mesh


## Liegt hier genug Schnee für einen Abdruck? (draußen, nicht im Wasser, nicht auf Veranda/Haus)
static func can_print(p: Vector3) -> bool:
	if WorldState.snow < WorldState.config.track_min_snow:
		return false
	if Cabin.is_inside(p) or Shed.is_inside(p) or Cabin.blocks_ground(p):
		return false
	var g := Terrain.height_at(p.x, p.z)
	if absf(p.y - g) > 0.6 or Terrain.water_level_at(p.x, p.z) > g - 0.05:
		return false
	return true


func _on_player_step(gait: String, pos: Vector3) -> void:
	if not can_print(pos):
		return
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	var yaw := pl.global_rotation.y if pl else 0.0
	_left = not _left
	var side := Vector3(cos(yaw), 0, -sin(yaw)) * (0.12 if _left else -0.12)
	# nicht jeder Schritt gleich: Füße leicht nach außen, mal kürzer, beim Rennen vorn verwischt
	var splay := (0.10 if _left else -0.10) + randf_range(-0.05, 0.05)
	add_print(_boot, pos + side * randf_range(0.85, 1.15), yaw + splay, 1.0, _left, 1.14 if gait == "run" else (0.94 if gait == "sneak" else 1.0))


## Höhe und Neigung des gezeichneten Geländes (1-m-Netz wie in Terrain._make_mesh) – so liegt der Abdruck auch am Hang satt auf.
static func ground(p: Vector3) -> Array:
	var c := Terrain.CELL
	var x0 := floorf(p.x / c) * c
	var z0 := floorf(p.z / c) * c
	var fx := (p.x - x0) / c
	var fz := (p.z - z0) / c
	var h10 := Terrain.height_at(x0 + c, z0)
	var h01 := Terrain.height_at(x0, z0 + c)
	if fx + fz <= 1.0:
		var h00 := Terrain.height_at(x0, z0)
		return [h00 + (h10 - h00) * fx + (h01 - h00) * fz, Vector3(h00 - h10, c, h00 - h01).normalized()]
	var h11 := Terrain.height_at(x0 + c, z0 + c)
	return [h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz), Vector3(h01 - h11, c, h10 - h11).normalized()]


## Abdruck setzen (auch für Tests): ring = Stiefel oder Krallen, yaw = Blickrichtung (wie Node3D.rotation.y).
## stretch = Länge × (Rennen), age = schon so viele Spielstunden alt.
func add_print(r: Ring, p: Vector3, yaw: float, scale: float, mirror: bool = false, stretch: float = 1.0, age: float = 0.0) -> void:
	var i := r.next
	r.next = (r.next + 1) % MAX
	r.total += 1
	r.used = mini(r.used + 1, MAX)
	var g := ground(p)
	var up: Vector3 = g[1]
	var tilt := Basis(Quaternion(Vector3.UP, up)) if up.y < 0.9999 else Basis()
	var b := tilt * Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(-scale if mirror else scale, 1.0, scale * stretch))
	r.mmi.multimesh.set_instance_transform(i, Transform3D(b, Vector3(p.x, float(g[0]), p.z) + up * 0.018))
	r.at[i] = Vector3(p.x, float(g[0]), p.z)
	r.yaw[i] = yaw
	r.born[i] = TimeManager.get_total_hours() - age
	r.fallen[i] = WorldState.snowfall_total
	r.alpha[i] = _strength(r, i)
	# r = Tiefe (viel Schnee → tief), g = Erde schaut durch (wenig Schnee, ausgetretener Weg), b = Zufall
	var ti := WorldMap.trail_info(p.x, p.z)
	var bare := maxf(1.0 - smoothstep(0.35, 0.75, WorldState.snow), 0.55 if ti.x < 1.0 else 0.0)
	r.look[i] = Color(smoothstep(0.2, 0.9, WorldState.snow), bare, randf())
	_paint(r, i)
	r.mmi.multimesh.visible_instance_count = r.used


func _paint(r: Ring, i: int) -> void:
	var c := r.look[i]
	r.mmi.multimesh.set_instance_color(i, Color(c.r, c.g, c.b, r.alpha[i]))


## Wie deutlich ist der Abdruck noch? Alter, Neuschnee, Tauwetter.
func _strength(r: Ring, i: int) -> float:
	var cfg := WorldState.config
	var melt := clampf((WorldState.snow - cfg.track_min_snow * 0.6) / (cfg.track_min_snow * 0.4), 0.0, 1.0)
	var age := clampf(1.0 - (TimeManager.get_total_hours() - r.born[i]) / cfg.track_hours, 0.0, 1.0)
	var cover := clampf(1.0 - (WorldState.snowfall_total - r.fallen[i]) / cfg.track_cover_snow, 0.0, 1.0)
	return 0.95 * age * cover * melt


func animal_ring(kind: String) -> Ring:
	return _animals.get(kind)


func boots() -> Ring:
	return _boot


## Ring der Abdrücke eines Wesens (Gruppe), z. B. "mauler".
func ring_for(grp: String) -> Ring:
	return _rings.get(grp)


## Alle Wesen-Abdrücke zusammen sichtbar
func creature_count() -> int:
	var n := 0
	for r: Ring in _rings.values():
		n += visible_count(r)
	return n


## Abdrücke der Kreatur (für Bilder/Tests)
func claws() -> Ring:
	return _rings["creature"]


## Wie viele Abdrücke gerade zu sehen sind (Tests)
func visible_count(r: Ring) -> int:
	var n := 0
	for i in r.used:
		if r.alpha[i] > 0.02:
			n += 1
	return n


func _process(delta: float) -> void:
	# Wesen: alle paar Schritte ein Abdruck
	for grp: String in CREATURE_GROUPS:
		var stride: float = 0.85 * float(CREATURE_GROUPS[grp])
		for n in get_tree().get_nodes_in_group(grp):
			var c := n as Node3D
			if c == null or not c.visible:
				continue
			var id := c.get_instance_id()
			var p := c.global_position
			if not _last_pos.has(id):
				_last_pos[id] = [p, false]
				continue
			var e: Array = _last_pos[id]
			var last: Vector3 = e[0]
			var d := Vector2(p.x - last.x, p.z - last.z)
			if d.length() < stride:
				continue
			e[0] = p
			if d.length() > 6.0:
				continue   # Teleporterblitz / versetzt: keine Spur dazwischen
			e[1] = not bool(e[1])
			if can_print(p):
				var yaw := atan2(-d.x, -d.y)
				var side := Vector3(cos(yaw), 0, -sin(yaw)) * (0.2 if bool(e[1]) else -0.2) * float(CREATURE_GROUPS[grp])
				var ring: Ring = _rings[grp]
				# Kreatur auf allen Vieren: abwechselnd Hand und Fuß
				if grp == "creature" and bool(c.get("_crawl")) and bool(e[1]):
					ring = _rings["creature_hand"]
				add_print(ring, p + side, yaw, 1.0, bool(e[1]))
	_animal_steps()
	_old_trails(delta)
	# Verblassen (einmal pro Sekunde): Alter, Neuschnee, Tauwetter
	_fade_t -= delta
	if _fade_t > 0.0:
		return
	_fade_t = 1.0
	for r: Ring in [_boot] + _rings.values() + _animals.values():
		for i in r.used:
			var a := _strength(r, i)
			if absf(a - r.alpha[i]) > 0.004:
				r.alpha[i] = a
				_paint(r, i)
	# alte Namen von Wesen, die es nicht mehr gibt, wegräumen
	for id: int in _last_pos.keys():
		if not is_instance_id_valid(id):
			_last_pos.erase(id)


# --- Harmlose Tiere ------------------------------------------------------------------------------------

func _animal_steps() -> void:
	for n in get_tree().get_nodes_in_group("animal"):
		var a := n as Animal
		if a == null or not _animals.has(a.kind):
			continue
		var id := a.get_instance_id()
		var p := a.global_position
		if not _last_pos.has(id):
			_last_pos[id] = [p, false]
			continue
		var e: Array = _last_pos[id]
		var d := p - (e[0] as Vector3)
		d.y = 0.0
		var def: Array = ANIMALS[a.kind]
		if d.length() < float(def[2]):
			continue
		e[0] = p
		if d.length() > 6.0 or not can_print(p):
			continue
		e[1] = not bool(e[1])
		_animal_print(a.kind, p, atan2(-d.x, -d.z), bool(e[1]), 0.0)


func _animal_print(kind: String, p: Vector3, yaw: float, left: bool, age: float) -> void:
	var side := Vector3(cos(yaw), 0, -sin(yaw)) * float(ANIMALS[kind][3]) * (1.0 if left else -1.0)
	add_print(_animals[kind], p + side, yaw + randf_range(-0.08, 0.08), randf_range(0.92, 1.08), left, 1.0, age)


## Fertige Fährten: je Waldstück und Tag wird einmal gewürfelt, solange es noch außer Sicht ist. So liegen überall harmlose Spuren –
## und niemand kann aus „da sind Spuren“ schon schließen, dass etwas Böses da war.
func _old_trails(delta: float) -> void:
	for k in mini(_todo.size(), 3):
		var t: Array = _todo.pop_back()
		if can_print(t[1]):
			_animal_print(t[0], t[1], t[2], t[3], t[4])
	_cell_t -= delta
	if _cell_t > 0.0 or not _todo.is_empty() or GameState.slot < 0:
		return
	_cell_t = 1.0
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	var c: Dictionary = LiveWorld.data().get("animal_tracks", {})
	if pl == null or c.is_empty() or WorldState.snow < WorldState.config.track_min_snow + 0.05:
		return
	var here := Vector2i(floori(pl.global_position.x / CELL), floori(pl.global_position.z / CELL))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var key := here + Vector2i(dx, dz)
			if int(_cells.get(key, -1)) == TimeManager.day:
				continue
			_cells[key] = TimeManager.day
			if (dx != 0 or dz != 0) and randf() < float(c.get("chance", 0.45)):
				if plan_trail(key, c, pl.global_position, float(c.get("min_distance", 16.0))):
					return


## Eine geschwungene Fährte durch ein Waldstück legen (die Abdrücke kommen in Häppchen). true = es wird eine.
func plan_trail(key: Vector2i, c: Dictionary, away_from: Vector3, min_d: float) -> bool:
	var weights: Dictionary = c.get("kinds", {"hare": 3.0, "deer": 3.0, "fox": 2.0, "crow": 1.0})
	var sum := 0.0
	for k: String in weights:
		sum += float(weights[k])
	var roll := randf() * sum
	var kind := "hare"
	for k: String in weights:
		roll -= float(weights[k])
		if roll <= 0.0:
			kind = k
			break
	var p := Vector3((key.x + randf()) * CELL, 0, (key.y + randf()) * CELL)
	var yaw := randf() * TAU
	var step: float = ANIMALS[kind][2]
	var steps := randi_range(14, 30) if kind == "crow" else int(randf_range(14.0, 34.0) / step)
	var age := randf_range(0.5, 14.0)
	var turn := 0.0
	var left := false
	var out: Array = []
	for i in steps:
		p.y = Terrain.height_at(p.x, p.z)
		if Vector2(p.x - away_from.x, p.z - away_from.z).length() < min_d or not can_print(p):
			break
		left = not left
		out.append([kind, p, yaw, left, age])
		turn = clampf(turn + randf_range(-0.05, 0.05), -0.12, 0.12)
		yaw += turn * (0.5 if kind != "crow" else 1.6)
		p += Vector3(-sin(yaw), 0, -cos(yaw)) * step * randf_range(0.9, 1.12)
	if out.size() < 8:
		return false
	_todo.append_array(out)
	return true
