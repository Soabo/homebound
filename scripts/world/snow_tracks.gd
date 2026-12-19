class_name SnowTracks
extends Node3D
## Spuren im Schnee (Etappe 2, Spätherbst): eigene Stiefelabdrücke und die Abdrücke der Wesen
## (Kreatur, Zerfleischer, Sucher, Wechselbalg). Sie verblassen über track_hours und verschwinden unter Neuschnee
## (track_cover_snow) oder wenn der Schnee taut. Werte: WorldConfig track_*.
## Ein Sammel-Netz je Abdruck mit Ringpuffer – kostet kaum etwas. Bilder von Christian (11.12.):
## assets/textures/tracks/<name>.png (weiß, Deckkraft = Abdruck, Zehen oben = vorn), linke Abdrücke gespiegelt.

const MAX := 500
## Schrittweite je Wesen (× 0,85 m)
const CREATURE_GROUPS := {"creature": 1.0, "mauler": 1.35, "seeker": 1.7, "changeling": 0.9, "schellenbalg": 1.25, "scurrier": 0.55}
## Abdruck je Ring: Bild und Länge in Metern (Breite aus dem Bildformat)
const PRINTS := {"boot": ["boot", 0.31], "creature": ["creature_foot", 0.27], "creature_hand": ["creature_hand", 0.22],
	"mauler": ["mauler_paw", 0.36], "seeker": ["seeker_foot", 0.44], "changeling": ["creature_hand", 0.25],
	"schellenbalg": ["hoof", 0.17], "scurrier": ["creature_hand", 0.16]}   # Christian 14.12.: der Schellenbalg hinterlässt Hufe

static var current: SnowTracks

var _boot: Ring
var _rings: Dictionary = {}   ## Wesen-Gruppe (und "creature_hand") -> Ring
var _last_pos: Dictionary = {}   ## Instanz-ID -> [letzte Spurposition, links/rechts]
var _fade_t: float = 0.0
var _left := false


class Ring:
	extends RefCounted
	var mmi: MultiMeshInstance3D
	var born: PackedFloat32Array = PackedFloat32Array()   ## Spielstunde
	var fallen: PackedFloat32Array = PackedFloat32Array()  ## snowfall_total beim Abdruck
	var alpha: PackedFloat32Array = PackedFloat32Array()   ## aktuelle Deckkraft (auch ohne Grafik lesbar)
	var next: int = 0
	var used: int = 0


func _ready() -> void:
	name = "SnowTracks"
	current = self
	_boot = _make_ring("Boots", "boot")
	for k: String in PRINTS:
		if k != "boot":
			_rings[k] = _make_ring("Prints_" + k, k)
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
	var tex := load("res://assets/textures/tracks/%s.png" % PRINTS[kind][0]) as Texture2D
	var length: float = PRINTS[kind][1]
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(length * float(tex.get_width()) / tex.get_height(), length)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.cull_mode = BaseMaterial3D.CULL_DISABLED   # linke Abdrücke sind gespiegelt
	# weich gefiltert mit Mipmaps: kleine Abdrücke verschwinden aus der Ferne nicht einfach zwischen den Pixeln
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	mesh.material = m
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
	return r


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


func _on_player_step(_gait: String, pos: Vector3) -> void:
	if not can_print(pos):
		return
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	var yaw := pl.global_rotation.y if pl else 0.0
	_left = not _left
	var side := Vector3(cos(yaw), 0, -sin(yaw)) * (0.12 if _left else -0.12)
	add_print(_boot, pos + side, yaw, 1.0, _left)


## Abdruck setzen (auch für Tests): ring = Stiefel oder Krallen, yaw = Blickrichtung (wie Node3D.rotation.y).
func add_print(r: Ring, p: Vector3, yaw: float, scale: float, mirror: bool = false) -> void:
	var i := r.next
	r.next = (r.next + 1) % MAX
	r.used = mini(r.used + 1, MAX)
	var g := Terrain.height_at(p.x, p.z)
	var b := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(-scale if mirror else scale, 1.0, scale))
	r.mmi.multimesh.set_instance_transform(i, Transform3D(b, Vector3(p.x, g + 0.06, p.z)))
	r.mmi.multimesh.set_instance_color(i, Color(0.15, 0.17, 0.24, 0.95))
	r.mmi.multimesh.visible_instance_count = r.used
	r.born[i] = TimeManager.get_total_hours()
	r.fallen[i] = WorldState.snowfall_total
	r.alpha[i] = 0.95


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
	# Verblassen (einmal pro Sekunde): Alter, Neuschnee, Tauwetter
	_fade_t -= delta
	if _fade_t > 0.0:
		return
	_fade_t = 1.0
	var cfg := WorldState.config
	var now := TimeManager.get_total_hours()
	var melt := clampf((WorldState.snow - cfg.track_min_snow * 0.6) / (cfg.track_min_snow * 0.4), 0.0, 1.0)
	for r: Ring in [_boot] + _rings.values():
		for i in r.used:
			var age := clampf(1.0 - (now - r.born[i]) / cfg.track_hours, 0.0, 1.0)
			var cover := clampf(1.0 - (WorldState.snowfall_total - r.fallen[i]) / cfg.track_cover_snow, 0.0, 1.0)
			var a := 0.95 * age * cover * melt
			if absf(a - r.alpha[i]) > 0.004:
				r.alpha[i] = a
				r.mmi.multimesh.set_instance_color(i, Color(0.15, 0.17, 0.24, a))
	# alte Namen von Wesen, die es nicht mehr gibt, wegräumen
	for id: int in _last_pos.keys():
		if not is_instance_id_valid(id):
			_last_pos.erase(id)
