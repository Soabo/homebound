class_name CrashSite
extends Node3D
## Absturzstelle im Wald nordwestlich der Hütte (GDD 12.3/12.5, Phase 7).
## Ein Krater mit verbrannter Erde, ein zerborstenes fremdes Flugobjekt, umgeknickte,
## verkohlte Bäume, Leuchtpilze – und die ersten Forschungsobjekte: Metallfragmente,
## eine Energiezelle, eine Symbolplatte, das fremde Analysegerät und die Notiz eines Försters.
## Eine Rauchsäule weist tagsüber den Weg.

const SITE := Vector3(-42.0, 0.0, -30.0)

var _rng := RandomNumberGenerator.new()
var _glow_light: OmniLight3D
var _t: float = 0.0
var _hum_timer: float = 3.0
static var _glow: StandardMaterial3D
static var _hull: StandardMaterial3D


static func is_near(x: float, z: float, radius: float) -> bool:
	return Vector2(x - SITE.x, z - SITE.z).length() < radius


## Vor der ersten Nacht ist hier noch nichts (CrashNight): unsichtbar, ohne Körper und Funde
func sync_fallen() -> void:
	var here := not CrashNight.due()
	visible = here
	process_mode = Node.PROCESS_MODE_INHERIT if here else Node.PROCESS_MODE_DISABLED


static func ground(x: float, z: float) -> float:
	return Terrain.height_at(SITE.x + x, SITE.z + z)


static func glow_material() -> StandardMaterial3D:
	if _glow == null:
		_glow = BuildKit.emissive_mat(Color(0.35, 0.95, 1.0), 2.5)
	return _glow


static func hull_material() -> StandardMaterial3D:
	if _hull == null:
		_hull = StandardMaterial3D.new()
		_hull.albedo_texture = TextureFactory.get_texture("metal")
		_hull.albedo_color = Color(0.45, 0.48, 0.55)
		_hull.metallic = 0.85
		_hull.roughness = 0.28
		_hull.texture_filter = Look.tex_filter()
		_hull.uv1_triplanar = true
		_hull.uv1_scale = Vector3(3, 3, 3)
		if Look.dress(_hull, "metal", 0.6):
			_hull.roughness = 0.45   # die Struktur liegt jetzt im Rauheitsbild
	return _hull


## Das fremde Analysegerät: flacher dunkler Körper mit leuchtendem Zeichenfeld und Ring.
static func build_analyzer_model(parent: Node3D, pos: Vector3, scale: float = 1.0) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * scale
	parent.add_child(root)
	# Christians Modell (11.12., fremder Teil des „Analysegeräts“): Untertasse auf drei Füßen, ~0,36 m breit
	var m := Node3D.new()
	m.scale = Vector3.ONE * (0.36 / VehicleModel.size("analyzer_alien").x)
	root.add_child(m)
	VehicleModel.build(m, "analyzer_alien", false)
	return root


func _ready() -> void:
	name = "CrashSite"
	add_to_group("crash_site")
	_rng.seed = 1947
	position = Vector3(SITE.x, 0.0, SITE.z)
	_build_scorch()
	_build_wreck()
	_build_trees()
	_build_finds()
	_build_smoke()
	_build_details()
	_build_impact()
	sync_fallen()


func _p(x: float, z: float, lift: float = 0.0) -> Vector3:
	return Vector3(x, ground(x, z) + rim_lift(x, z) + lift, z)


## Profil des Erdwalls um den Krater: [Abstand, Höhe] (vor dem Wackeln).
const RIM_PROFILE := [[3.4, -0.02], [4.1, 0.35], [4.8, 0.62], [5.6, 0.4], [6.4, 0.12], [7.2, -0.03]]


static func _rim_wob(a: float) -> float:
	return 1.0 + 0.08 * sin(a * 3.0) + 0.05 * sin(a * 7.0 + 1.0)


## Höhe des Erdwalls über dem Gelände an (x, z) – Funde und Deko stehen darauf, nicht darin.
static func rim_lift(x: float, z: float) -> float:
	var a := atan2(z, x)
	var wob := _rim_wob(a)
	var side := 1.0 if sin(a + 0.6) > -0.7 else 0.55
	var r := Vector2(x, z).length() / wob
	for i in RIM_PROFILE.size() - 1:
		var p0: Array = RIM_PROFILE[i]
		var p1: Array = RIM_PROFILE[i + 1]
		if r >= float(p0[0]) and r <= float(p1[0]):
			var t := (r - float(p0[0])) / (float(p1[0]) - float(p0[0]))
			return maxf(0.0, lerpf(float(p0[1]), float(p1[1]), t) * wob * side)
	return 0.0


## Verbrannte Erde: eine dunkle Fläche, die dem Gelände folgt und zum Rand hin ausläuft.
func _build_scorch() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := 11.0
	var n := 22
	var step := r * 2.0 / n
	for iz in n + 1:
		for ix in n + 1:
			var x := -r + ix * step
			var z := -r + iz * step
			var d := Vector2(x, z).length()
			var noise := sin(x * 1.7) * cos(z * 1.3) * 0.8
			var a := 1.0 - smoothstep(5.5, 10.5, d + noise)
			st.set_color(Color(0.05, 0.045, 0.04, a * 0.92))
			st.set_uv(Vector2(x, z) * 0.3)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(x, ground(x, z) + 0.04, z))
	var row := n + 1
	for iz in n:
		for ix in n:
			var i := iz * row + ix
			for k: int in [i, i + 1, i + row, i + 1, i + row + 1, i + row]:
				st.add_index(k)
	var mi := MeshInstance3D.new()
	mi.name = "Scorch"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = TextureFactory.get_texture("grass_ground")
	m.texture_filter = Look.tex_filter()
	m.roughness = 1.0
	Look.dress(m, "grass_ground", 1.0)
	m.uv1_scale = Vector3.ONE   # hier über die Bildkoordinaten des Netzes
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_wreck() -> void:
	var hull := hull_material()
	var wreck := Node3D.new()
	wreck.name = "Wreck"
	wreck.position = _p(0.0, 0.0, 0.1)
	# schräg eingeschlagen: eine Kante steckt tief im Boden
	wreck.rotation_degrees = Vector3(-6, 28, 22)
	add_child(wreck)
	# flache Scheibe mit gewölbter Ober- und Unterseite, scharfer Rand, Kuppel
	BuildKit.lathe(wreck, PackedVector2Array([Vector2(0.0, -0.32), Vector2(1.2, -0.26), Vector2(2.3, -0.08), Vector2(2.55, 0.0),
			Vector2(2.3, 0.1), Vector2(1.4, 0.3), Vector2(0.9, 0.38), Vector2(0.0, 0.42)]), Vector3.ZERO, hull, 28)
	BuildKit.lathe(wreck, PackedVector2Array([Vector2(2.56, -0.03), Vector2(2.62, 0.0), Vector2(2.56, 0.03)]), Vector3.ZERO, glow_material(), 28)
	var dome := BuildKit.sphere(wreck, 0.75, Vector3(0, 0.42, 0), hull, Vector3(1.0, 0.5, 1.0), 16)
	dome.name = "Dome"
	# eingedrückter Riss in der Kuppel, dahinter Glühen
	var dark := BuildKit.color_mat(Color(0.02, 0.02, 0.03), 0.4)
	BuildKit.box(wreck, Vector3(0.9, 0.22, 0.08), Vector3(0.25, 0.62, 0.55), dark, false, Vector3(10, -20, 12))
	BuildKit.sphere(wreck, 0.16, Vector3(0.3, 0.6, 0.55), glow_material(), Vector3(1.4, 0.6, 0.6), 10)
	# radiale Nähte und Platten auf der Oberseite
	for k in 12:
		var ang := TAU * k / 12.0
		BuildKit.box(wreck, Vector3(1.2, 0.01, 0.02), Vector3(cos(ang) * 1.75, 0.22, sin(ang) * 1.75), glow_material() if k % 3 == 0 else dark, false,
				Vector3(0, -rad_to_deg(ang), 8.0))
	# abgerissene Randstücke
	BuildKit.box(wreck, Vector3(0.8, 0.06, 0.5), Vector3(2.0, 0.25, -1.2), hull, false, Vector3(20, 30, 35))
	BuildKit.collider_box(wreck, Vector3(5.0, 0.9, 5.0), Vector3.ZERO)
	_glow_light = OmniLight3D.new()
	_glow_light.position = Vector3(0.4, 0.9, 0.9)
	_glow_light.light_color = Color(0.4, 0.95, 1.0)
	_glow_light.light_energy = 1.6
	_glow_light.omni_range = 9.0
	wreck.add_child(_glow_light)
	# abgerissene Rumpfteile, schräg im Boden steckend
	for k in 9:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(2.5, 6.5)
		var x := cos(a) * d
		var z := sin(a) * d
		var shard := BuildKit.box(self, Vector3(_rng.randf_range(0.3, 0.9), 0.03, _rng.randf_range(0.2, 0.6)), _p(x, z, 0.08), hull, false,
				Vector3(_rng.randf_range(-40, 40), _rng.randf() * 360.0, _rng.randf_range(-35, 35)))
		if k % 3 == 0:
			BuildKit.box(shard, Vector3(0.4, 0.035, 0.012), Vector3(0, 0.01, 0), glow_material(), false)
	# Schleifspur in Flugrichtung
	for k in 6:
		BuildKit.box(self, Vector3(0.8, 0.05, 2.2), _p(-2.0 - k * 1.6, 3.0 + k * 1.1, -0.02), BuildKit.color_mat(Color(0.12, 0.09, 0.07)), false, Vector3(0, 55, 0))


func _build_trees() -> void:
	var charred := BuildKit.tex_mat("bark", 0.8, Color(0.25, 0.22, 0.2))
	var splinter := BuildKit.tex_mat("planks_v", 0.3, Color(0.55, 0.45, 0.32))
	# abgeknickte, verkohlte Stämme am Kraterrand
	for k in 6:
		var a := TAU * k / 6.0 + _rng.randf_range(-0.3, 0.3)
		var d := _rng.randf_range(7.5, 9.5)
		var x := cos(a) * d
		var z := sin(a) * d
		var h := _rng.randf_range(1.2, 3.2)
		BuildKit.cylinder(self, 0.28, h, _p(x, z, h * 0.5), charred, true, Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6)), 0.22, 9)
		for s in 4:
			BuildKit.box(self, Vector3(0.06, _rng.randf_range(0.25, 0.5), 0.05), _p(x + _rng.randf_range(-0.15, 0.15), z + _rng.randf_range(-0.15, 0.15), h + 0.12),
					splinter, false, Vector3(_rng.randf_range(-25, 25), 0, _rng.randf_range(-25, 25)))
		# der obere Teil liegt umgestürzt, vom Krater weg
		if k % 2 == 0:
			var len := _rng.randf_range(5.0, 8.0)
			var dir := _free_dir(Vector2(x, z), Vector2(cos(a), sin(a)), len + 1.0)
			var tops := get_node_or_null("BrokenTops") as StaticBody3D
			if tops == null:
				tops = StaticBody3D.new()
				tops.name = "BrokenTops"
				add_child(tops)
			PlaceDetail.log_on_slope(self, func(px: float, pz: float) -> float: return _p(px, pz).y, Vector2(x, z) + dir * 0.5, Vector2(x, z) + dir * (len + 0.5), 0.22, 0.12, charred, tops)


## Richtung für einen umgestürzten Stamm, in der kein stehender Baum im Weg ist (Christian 25.12.: einer lag mitten im anderen).
func _free_dir(from: Vector2, dir: Vector2, len: float) -> Vector2:
	var best := dir
	var best_gap := -INF
	for deg: float in [0.0, 12.0, -12.0, 24.0, -24.0, 36.0, -36.0, 50.0, -50.0, 65.0, -65.0]:
		var d := dir.rotated(deg_to_rad(deg))
		var gap := INF
		for t in Forest.trees:
			var p := Vector2(t.x - SITE.x, t.z - SITE.z)
			if p.distance_squared_to(from) > 200.0:
				continue
			gap = minf(gap, p.distance_to(Geometry2D.get_closest_point_to_segment(p, from, from + d * len)) - t.w)
		if gap > 0.55:
			return d
		if gap > best_gap:
			best_gap = gap
			best = d
	return best


func _pickup(n: String, item: String, amount: int, at: Vector3, size: Vector3) -> ItemPickup:
	var p := ItemPickup.new()
	p.name = n
	p.item_id = item
	p.amount = amount
	p.per_take = amount
	p.collider_size = size
	p.collider_offset = at + Vector3(0, size.y * 0.5, 0)
	add_child(p)
	return p


func _build_finds() -> void:
	var hull := hull_material()
	# Metallfragmente
	for k in 2:
		var at := _p(-3.2 + k * 6.5, 2.4 - k * 4.5, 0.0)
		var p := _pickup("Fragment_%d" % k, "metal_fragment", 1, at, Vector3(0.5, 0.3, 0.5))
		var v := Node3D.new()
		p.add_child(v)
		BuildKit.box(v, Vector3(0.28, 0.025, 0.16), at + Vector3(0, 0.05, 0), hull, false, Vector3(18, k * 70.0, -12))
		BuildKit.box(v, Vector3(0.2, 0.012, 0.01), at + Vector3(0, 0.065, 0), glow_material(), false, Vector3(18, k * 70.0, -12))
		p.visuals.append(v)
	# Energiezelle in einer Halterung
	var cell_at := _p(2.6, 2.2, 0.0)
	var cell := _pickup("EnergyCell", "energy_cell", 1, cell_at, Vector3(0.4, 0.35, 0.4))
	var cv := Node3D.new()
	cell.add_child(cv)
	BuildKit.cylinder(cv, 0.07, 0.24, cell_at + Vector3(0, 0.14, 0), glow_material(), false, Vector3(0, 0, 70), -1.0, 10)
	for s: float in [-1.0, 1.0]:
		BuildKit.cylinder(cv, 0.085, 0.04, cell_at + Vector3(s * 0.12, 0.1, 0), hull, false, Vector3(0, 0, 70), -1.0, 10)
	cell.visuals.append(cv)
	# Symbolplatte
	var plate_at := _p(-1.8, -3.0, 0.0)
	var plate := _pickup("GlyphPlate", "glyph_plate", 1, plate_at, Vector3(0.6, 0.3, 0.5))
	var pv := Node3D.new()
	plate.add_child(pv)
	var glyph := StandardMaterial3D.new()
	glyph.albedo_texture = TextureFactory.get_texture("glyphs")
	glyph.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	glyph.metallic = 0.6
	glyph.roughness = 0.35
	BuildKit.box(pv, Vector3(0.45, 0.03, 0.32), plate_at + Vector3(0, 0.08, 0), glyph, false, Vector3(-25, 40, 8))
	plate.visuals.append(pv)
	# Das fremde Analysegerät
	var dev_at := _p(3.4, -1.6, 0.0)
	var dev := _pickup("AlienAnalyzer", "alien_analyzer", 1, dev_at, Vector3(0.6, 0.4, 0.6))
	# Christian 17.12.: erst das selbst gebaute Analysegerät – das fremde löst sich erst nach „Dieselbe Handschrift“
	dev.locked_until = "link:link_w17"
	dev.locked_text = "Ein Gerät, halb im Rumpf verwachsen. Es lässt sich nicht lösen – Fäden aus dem Metall halten es fest. Solange ich nicht verstehe, wie ihre Technik zusammengehört, bekomme ich es nicht frei."
	# Wer noch gar kein eigenes Gerät hat, erfährt, was zuerst dran ist (Christian 28.12.: „Was muss ich machen, um forschen zu können?“)
	dev.locked_text_early = "Ein Gerät, halb im Rumpf verwachsen. Fäden aus dem Metall halten es fest. So komme ich nicht weiter – ich brauche erst ein eigenes Messgerät. An der Werkbank ließe sich das alte Funkgerät umbauen: 2 Elektronik, 1 Batterie, 2 Metallschrott und W-17."
	var dv := Node3D.new()
	dev.add_child(dv)
	build_analyzer_model(dv, dev_at + Vector3(0, 0.02, 0))
	dev.visuals.append(dv)
	# Leuchtpilze auf zwei verkohlten Stümpfen am Rand
	for k in 2:
		var a := 1.2 + k * 2.4
		var at := _p(cos(a) * 6.8, sin(a) * 6.8, 0.0)
		var f := _pickup("GlowFungus_%d" % k, "glow_fungus", 3, at, Vector3(0.7, 0.5, 0.7))
		f.per_take = 1
		for i in 3:
			var cap := Node3D.new()
			f.add_child(cap)
			var c := at + Vector3(_rng.randf_range(-0.25, 0.25), 0.05, _rng.randf_range(-0.25, 0.25))
			BuildKit.cylinder(cap, 0.012, 0.07, c + Vector3(0, 0.035, 0), BuildKit.color_mat(Color(0.75, 0.8, 0.8)), false, Vector3.ZERO, -1.0, 5)
			BuildKit.sphere(cap, 0.045, c + Vector3(0, 0.075, 0), glow_material(), Vector3(1.0, 0.45, 1.0), 8)
			f.visuals.append(cap)
		var fl := OmniLight3D.new()
		fl.position = at + Vector3(0, 0.25, 0)
		fl.light_color = Color(0.4, 1.0, 0.95)
		fl.light_energy = 0.5
		fl.omni_range = 2.5
		f.add_child(fl)
	# Notiz des Försters, mit einem Stein beschwert
	# Christian 25.12.: „soll besser da liegen“ – lag schräg halb im Erdwall. Jetzt auf einem Baumstumpf außen am Wall.
	const STUMP_H := 0.46
	var stump_at := _p(-7.6, -1.7, 0.0)
	FallenTree.stump(self, stump_at, 40.0, 0.27, STUMP_H)
	BuildKit.cylinder(self, 0.235, 0.012, stump_at + Vector3(0, STUMP_H - 0.062, 0), BuildKit.log_end_mat(0.48), false, Vector3.ZERO, -1.0, 14)
	BuildKit.collider_box(self, Vector3(0.42, STUMP_H - 0.06, 0.42), stump_at + Vector3(0, (STUMP_H - 0.06) * 0.5, 0))
	var note_at := stump_at + Vector3(0, STUMP_H - 0.075, 0)
	var note := ResearchNote.new()
	note.name = "RangerNote"
	note.note_id = "ranger_note"
	note.anchor = note_at
	add_child(note)


func _build_smoke() -> void:
	var smoke := ParticlesKit.smoke()
	smoke.amount = 48
	smoke.lifetime = 16.0
	smoke.preprocess = 16.0
	smoke.emission_sphere_radius = 0.8
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 1.6
	smoke.scale_amount_min = 1.5
	smoke.scale_amount_max = 2.4
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.25, 0.25, 0.25, 0.0))
	ramp.add_point(0.1, Color(0.3, 0.3, 0.3, 0.5))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.5, 0.5, 0.52, 0.0))
	smoke.color_ramp = ramp
	smoke.position = _p(0.6, 0.6, 0.6)
	add_child(smoke)


func _process(delta: float) -> void:
	_t += delta
	if _glow_light:
		_glow_light.light_energy = 1.4 + sin(_t * 0.9) * 0.4 + (randf() * 0.6 if randf() < 0.02 else 0.0)
	# leises Summen, wenn der Spieler in der Nähe ist
	_hum_timer -= delta
	if _hum_timer <= 0.0:
		_hum_timer = randf_range(6.0, 11.0)
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p and p.global_position.distance_to(global_position) < 28.0:
			SoundBank.play_at(self, "signal", global_position + Vector3(0, 1.0, 0), -14.0, randf_range(0.55, 0.7))


## Gewebeprobe: fällt, wenn die Kreatur mit der Axt getroffen wird (einmal pro Tag).
static var _tissue_count: int = 0
static var _tissue_day: int = -1


## always = true: ohne Tagesgrenze (z. B. aus der Bärenfalle)
static func drop_tissue(scene: Node, at: Vector3, always: bool = false) -> void:
	if TimeManager.day == _tissue_day and not always:
		return
	if not always:
		_tissue_day = TimeManager.day
	_tissue_count += 1
	var p := ItemPickup.new()
	p.name = "TissueSample_d%d_%d" % [TimeManager.day, _tissue_count]
	p.item_id = "alien_tissue"
	p.amount = 1
	p.collider_size = Vector3(0.5, 0.25, 0.5)
	p.collider_offset = Vector3(0, 0.12, 0)
	p.position = Creature._ground(at)
	scene.add_child(p)
	var v := Node3D.new()
	p.add_child(v)
	var goo := BuildKit.color_mat(Color(0.25, 0.3, 0.27), 0.15, 0.2)
	BuildKit.sphere(v, 0.07, Vector3(0, 0.03, 0), goo, Vector3(1.4, 0.4, 1.0), 8)
	BuildKit.cylinder(v, 0.18, 0.004, Vector3(0.05, 0.004, 0.03), BuildKit.color_mat(Color(0.12, 0.16, 0.14), 0.1, 0.3), false, Vector3.ZERO, -1.0, 10)
	p.visuals.append(v)
	EventBus.notify("Etwas Graues ist am Boden zurückgeblieben …", 3.0)


## Lebendige Orte: Glutnester mit Glimmen, Glasperlen aus geschmolzenem Sand, verbrannte Zapfen und Nadeln,
## hängende abgerissene Äste, Absperrpflöcke mit Flatterband (die Firma war schon da), Fußabdruck-Platten,
## ein vergessener Einweghandschuh und ein Messpflock mit Etikett „MP-4 / W“.
func _build_details() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1948
	var ember := BuildKit.emissive_mat(Color(1.0, 0.35, 0.08), 1.2)
	var ash := PlaceDetail.col(Color(0.18, 0.17, 0.16), 1.0)
	for k in 7:
		var a := rng.randf() * TAU
		var d := rng.randf_range(1.5, 6.0)
		var p := _p(cos(a) * d, sin(a) * d, 0.02)
		BuildKit.cylinder(self, rng.randf_range(0.25, 0.5), 0.03, p, ash, false, Vector3.ZERO, -1.0, 10)
		for e in 3:
			BuildKit.sphere(self, 0.03, p + Vector3(rng.randf_range(-0.2, 0.2), 0.03, rng.randf_range(-0.2, 0.2)), ember, Vector3(1.4, 0.5, 1.0), 5)
	var glass := PlaceDetail.col(Color(0.2, 0.45, 0.4), 0.1, 0.0)
	for k in 22:
		var a := rng.randf() * TAU
		var d := rng.randf_range(2.0, 7.0)
		BuildKit.sphere(self, rng.randf_range(0.015, 0.04), _p(cos(a) * d, sin(a) * d, 0.02), glass, Vector3(1.0, 0.6, 1.0), 5)
	var charred := PlaceDetail.col(Color(0.09, 0.08, 0.07), 1.0)
	for k in 30:
		var a := rng.randf() * TAU
		var d := rng.randf_range(3.0, 10.0)
		var p := _p(cos(a) * d, sin(a) * d, 0.02)
		if k % 3 == 0:
			BuildKit.sphere(self, 0.035, p + Vector3(0, 0.02, 0), charred, Vector3(0.8, 1.4, 0.8), 5)
		else:
			BuildKit.cylinder(self, 0.01, rng.randf_range(0.2, 0.6), p, charred, false, Vector3(90, rng.randf() * 360.0, 0), 0.005, 5)
	# Absperrung der Firma: Pflöcke mit rot-weißem Flatterband, an einer Stelle gerissen
	var stake_mat := PlaceKit.mat("wood")
	var tape_a := PlaceDetail.col(Color(0.85, 0.1, 0.08), 0.6)
	var posts: Array[Vector3] = []
	for k in 10:
		var a := TAU * k / 10.0 + 0.2
		var p := _p(cos(a) * 12.5, sin(a) * 12.5, 0.0)
		BuildKit.box(self, Vector3(0.05, 1.0, 0.05), p + Vector3(0, 0.5, 0), stake_mat, false)
		posts.append(p + Vector3(0, 0.85, 0))
	for k in 10:
		if k == 6:
			continue
		var a := posts[k]
		var b := posts[(k + 1) % 10]
		PlaceDetail.cable(self, a, b, 0.25, 0.012, Color(0.85, 0.12, 0.08) if k % 2 == 0 else Color(0.92, 0.9, 0.88))
	BuildKit.box(self, Vector3(0.03, 0.6, 0.01), posts[6] + Vector3(0.05, -0.32, 0), tape_a, false, Vector3(0, 0, 8))
	BuildKit.box(self, Vector3(0.03, 0.55, 0.01), posts[7] + Vector3(-0.05, -0.3, 0), tape_a, false, Vector3(0, 0, -12))
	# Messpflock mit Etikett
	var mp := _p(4.5, -4.0)
	BuildKit.box(self, Vector3(0.04, 0.7, 0.04), mp + Vector3(0, 0.35, 0), PlaceDetail.col(Color(0.95, 0.45, 0.05), 0.6), false)
	PlaceDetail.sign(self, "MP-4 / W\n11.17", mp + Vector3(0, 0.6, 0.03), Vector2(0.12, 0.08), 0.0, Color(0.95, 0.95, 0.9), Color(0.1, 0.1, 0.1), 14)
	# Einweghandschuh (blau) und Stiefelabdrücke im Ruß
	BuildKit.box(self, Vector3(0.09, 0.015, 0.2), _p(-5.0, 1.5, 0.02), PlaceDetail.col(Color(0.2, 0.4, 0.85), 0.4), false, Vector3(0, 40, 0))
	var print_mat := PlaceDetail.col(Color(0.03, 0.03, 0.03), 1.0)
	for k in 8:
		var t := float(k)
		BuildKit.box(self, Vector3(0.11, 0.004, 0.29), _p(-10.5 + t * 0.9, -6.0 + t * 0.55 + (0.12 if k % 2 == 0 else -0.12), 0.05), print_mat, false, Vector3(0, -58, 0))



## Christian 14.12. („mit Liebe“): Der Einschlag. Ein aufgeworfener Erdwall rund um den Krater, vom Druck
## umgelegte Bäume mit den Wurzeltellern zum Krater (Spitzen nach außen), im Rumpf freiliegende Rippen und
## herabhängende, leuchtende Stränge, aus denen es tropft. Drei Glutnester rauchen noch dünn.
## Die Firma hat ein Probenlager aufgebaut: offener Koffer mit Schaumstoff, Probenfähnchen, Plane über einem Haufen.
func _build_impact() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1949
	# Erdwall: Ring, der dem Gelände folgt (innen 3,6 m, Kamm 4,8 m, außen 7 m)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 48
	var prof := RIM_PROFILE
	var rows: Array = []
	for i in segs + 1:
		var a := TAU * i / segs
		var wob := _rim_wob(a)
		var row: Array = []
		for pr: Array in prof:
			var r: float = pr[0] * wob
			var x := cos(a) * r
			var z := sin(a) * r
			row.append(Vector3(x, ground(x, z) + float(pr[1]) * wob * (1.0 if sin(a + 0.6) > -0.7 else 0.55), z))
		rows.append(row)
	for i in segs:
		for j in prof.size() - 1:
			var a: Vector3 = rows[i][j]
			var b: Vector3 = rows[i + 1][j]
			var c: Vector3 = rows[i][j + 1]
			var d: Vector3 = rows[i + 1][j + 1]
			for v: Vector3 in [a, c, b, b, c, d]:
				st.set_uv(Vector2(v.x, v.z) * 0.4)
				st.add_vertex(v)
	st.generate_normals()
	var wall := MeshInstance3D.new()
	wall.name = "CraterRim"
	wall.mesh = st.commit()
	var dirt := StandardMaterial3D.new()
	dirt.albedo_color = Color(0.2, 0.16, 0.12)
	dirt.albedo_texture = TextureFactory.get_texture("grass_ground")
	dirt.texture_filter = Look.tex_filter()
	dirt.roughness = 1.0
	dirt.cull_mode = BaseMaterial3D.CULL_DISABLED
	Look.dress(dirt, "grass_ground", 1.0)
	dirt.uv1_scale = Vector3.ONE
	wall.material_override = dirt
	add_child(wall)
	# Erdbrocken und Steine auf dem Wall
	for k in 26:
		var a := rng.randf() * TAU
		var r := rng.randf_range(4.0, 6.5)
		var br := rng.randf_range(0.08, 0.25)
		BuildKit.sphere(self, br, _p(cos(a) * r, sin(a) * r, br * 0.35), PlaceDetail.col(Color(0.18, 0.14, 0.1)) if k % 3 else PlaceKit.mat("stone"),
				Vector3(1.2, 0.7, 1.0), 6)
	# umgelegte Bäume: Wurzelteller zum Krater, Stamm nach außen
	var body := StaticBody3D.new()
	body.name = "BlownTrees"
	add_child(body)
	var log_mat := BuildKit.tex_mat("bark", 0.8, Color(0.35, 0.3, 0.27))
	var moss := PlaceDetail.col(Color(0.15, 0.18, 0.1))
	for k in 5:
		var a := TAU * k / 5.0 + 0.5 + rng.randf_range(-0.2, 0.2)
		var r := rng.randf_range(9.0, 10.5)
		var pos := _p(cos(a) * r, sin(a) * r)
		# 22.12.: lagen quer zum Krater statt mit der Spitze nach außen
		FallenTree.lying(self, body, pos, -rad_to_deg(a), 0.25, 5.0, log_mat, moss, rng, false, position)
	# freiliegende Rippen und Stränge im aufgerissenen Teil des Rumpfs
	var wreck := get_node("Wreck") as Node3D
	var rib := PlaceDetail.col(Color(0.2, 0.21, 0.24), 0.35, 0.8)
	for k in 5:
		var ang := deg_to_rad(-40.0 + k * 18.0)
		var c := Vector3(cos(ang) * 1.6, 0.2, sin(ang) * 1.6)
		HandKit.tube(wreck, HandKit.arc(c, 0.45, 0, 180, 10, Vector3(cos(ang), 0, sin(ang)), Vector3.UP), 0.035, rib, 6)
	var strand := BuildKit.emissive_mat(Color(0.3, 0.9, 0.95), 1.4)
	for k in 7:
		var ang := deg_to_rad(-50.0 + k * 14.0)
		var top := Vector3(cos(ang) * 2.0, 0.35, sin(ang) * 2.0)
		var low := top + Vector3(cos(ang) * 0.3, -rng.randf_range(0.5, 1.1), sin(ang) * 0.3)
		HandKit.tube(wreck, PackedVector3Array([top, top.lerp(low, 0.5) + Vector3(cos(ang) * 0.12, 0, sin(ang) * 0.12), low]), 0.012, strand, 4)
		BuildKit.sphere(wreck, 0.025, low, strand, Vector3(1, 1.6, 1), 5)
	var drip := ParticlesKit.smoke()
	drip.name = "Drip"
	drip.amount = 6
	drip.lifetime = 1.2
	drip.preprocess = 1.0
	drip.initial_velocity_min = 0.0
	drip.initial_velocity_max = 0.05
	drip.gravity = Vector3(0, -6.0, 0)
	drip.scale_amount_min = 0.03
	drip.scale_amount_max = 0.05
	var dramp := Gradient.new()
	dramp.set_color(0, Color(0.4, 1.0, 1.0, 0.9))
	dramp.set_color(dramp.get_point_count() - 1, Color(0.4, 1.0, 1.0, 0.0))
	drip.color_ramp = dramp
	drip.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drip.emission_box_extents = Vector3(0.4, 0.05, 0.4)
	drip.position = Vector3(1.8, -0.4, -0.3)
	wreck.add_child(drip)
	# dünner Rauch aus drei Glutnestern
	for k in 3:
		var a := 0.8 + k * 2.1
		var sm := ParticlesKit.smoke()
		sm.amount = 10
		sm.scale_amount_min = 0.4
		sm.scale_amount_max = 0.7
		sm.initial_velocity_min = 0.3
		sm.initial_velocity_max = 0.5
		sm.position = _p(cos(a) * 3.0, sin(a) * 3.0, 0.1)
		add_child(sm)
	# Probenlager der Firma
	var camp := _p(-7.5, 6.5)
	var case := Node3D.new()
	case.position = camp
	case.rotation_degrees.y = 35.0
	add_child(case)
	var black := PlaceDetail.col(Color(0.06, 0.06, 0.07), 0.5)
	BuildKit.box(case, Vector3(0.6, 0.18, 0.42), Vector3(0, 0.09, 0), black, true)
	BuildKit.box(case, Vector3(0.6, 0.05, 0.42), Vector3(0, 0.3, -0.24), black, false, Vector3(-80, 0, 0))
	BuildKit.box(case, Vector3(0.56, 0.03, 0.38), Vector3(0, 0.18, 0), PlaceDetail.col(Color(0.2, 0.2, 0.22), 1.0), false)
	for k in 4:
		BuildKit.cylinder(case, 0.035, 0.01, Vector3(-0.2 + k * 0.13, 0.196, 0.05), PlaceDetail.col(Color(0.02, 0.02, 0.02)), false, Vector3.ZERO, -1.0, 10)
	BuildKit.cylinder(case, 0.03, 0.14, Vector3(-0.2, 0.22, -0.08), BuildKit.emissive_mat(Color(0.3, 0.9, 0.95), 0.8), false, Vector3.ZERO, -1.0, 8)
	PlaceDetail.sign(case, "ReZort · PROBEN\nKAT. W", Vector3(0, 0.12, 0.215), Vector2(0.24, 0.08), 0.0, Color(0.95, 0.75, 0.1), Color(0.05, 0.05, 0.05), 12)
	var tarp := PlaceDetail.col(Color(0.15, 0.25, 0.4), 0.7)
	var tp := _p(-9.0, 4.2, 0.0)
	BuildKit.sphere(self, 0.9, tp + Vector3(0, 0.05, 0), tarp, Vector3(1.4, 0.45, 1.0), 10)
	for k in 4:
		PropMeshes.pebble(self, 0.13, tp + Vector3(cos(k * 1.6) * 1.1, 0.1, sin(k * 1.6) * 0.75), Vector3(0, k * 77.0, 0))
	var flag := PlaceDetail.col(Color(1.0, 0.4, 0.05), 0.7)
	for k in 12:
		var a := rng.randf() * TAU
		var r := rng.randf_range(2.0, 7.5)
		var fp := _p(cos(a) * r, sin(a) * r)
		BuildKit.cylinder(self, 0.004, 0.45, fp + Vector3(0, 0.22, 0), PlaceDetail.col(Color(0.7, 0.7, 0.7), 0.4, 0.6), false, Vector3.ZERO, -1.0, 4)
		BuildKit.box(self, Vector3(0.09, 0.06, 0.003), fp + Vector3(0.045, 0.41, 0), flag, false, Vector3(0, rng.randf() * 360.0, 0))
