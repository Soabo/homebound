class_name AlienStructure
extends Node3D
## Fremde Struktur im Westen – einer der drei Vermessungspunkte (GDD 3.6, 11.2, Phase 8).
## Drei gebogene Beine tragen einen schwebenden Kristall, der ins Erdreich sendet und das
## Terraforming antreibt. Ringsum drei Säulen: Sie leuchten in einer festen Reihenfolge nacheinander
## auf. Wer sie in genau dieser Reihenfolge abschaltet, legt die Struktur still (falsch = Schlag).
## Danach bleibt ein Kristallsplitter zurück.

const SITE := Vector3(-78.0, 0.0, 40.0)
const PYLON_RADIUS := 7.0
## So weit ist das Gelände um die Struktur eben (Christian 25.12.: der Hang verdeckte den Boden der Anlage); außen läuft es bis FLAT_BLEND aus
const FLAT_RADIUS := 8.5
const FLAT_BLEND := 14.5
## Reihenfolge, in der die Säulen aufleuchten und abgeschaltet werden müssen (Index der Säule)
const ORDER := [2, 0, 1]

var _crystal: Node3D
var _crystal_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _core_light: OmniLight3D
var _pylons: Array[StructurePylon] = []
var _t: float = 0.0
var _hum_timer: float = 2.0


static func is_near(x: float, z: float, radius: float) -> bool:
	return Vector2(x - SITE.x, z - SITE.z).length() < radius


func _ready() -> void:
	name = "AlienStructure"
	position = Vector3(SITE.x, Terrain.height_at(SITE.x, SITE.z), SITE.z)
	var hull := CrashSite.hull_material()
	# Bodenring mit Zeichen
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_texture = TextureFactory.get_texture("glyphs")
	_ring_mat.emission_enabled = true
	_ring_mat.emission_texture = TextureFactory.get_texture("glyphs")
	_ring_mat.emission = Color(0.5, 1.0, 1.0)
	_ring_mat.emission_energy_multiplier = 1.2
	_ring_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	BuildKit.lathe(self, PackedVector2Array([Vector2(3.0, 0.02), Vector2(3.6, 0.03), Vector2(3.6, 0.0)]), Vector3.ZERO, _ring_mat, 32)
	BuildKit.cylinder(self, 3.0, 0.02, Vector3(0, 0.01, 0), BuildKit.color_mat(Color(0.05, 0.05, 0.06), 0.4, 0.4), false, Vector3.ZERO, -1.0, 32)
	# drei gebogene Beine (je zwei Segmente), oben zusammenlaufend
	for k in 3:
		var a := TAU * k / 3.0
		var foot := Vector3(cos(a) * 3.2, 0.0, sin(a) * 3.2)
		var knee := Vector3(cos(a) * 2.6, 4.5, sin(a) * 2.6)
		var top := Vector3(cos(a) * 0.6, 8.2, sin(a) * 0.6)
		_beam(foot, knee, 0.22, hull)
		_beam(knee, top, 0.16, hull)
		BuildKit.sphere(self, 0.28, knee, hull, Vector3.ONE, 10)
		# leuchtende Naht am Knie
		BuildKit.lathe(self, PackedVector2Array([Vector2(0.29, -0.03), Vector2(0.31, 0.0), Vector2(0.29, 0.03)]), knee, CrashSite.glow_material(), 12)
		var col := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.3
		sh.height = 4.6
		cs.shape = sh
		cs.position = (foot + knee) * 0.5
		col.add_child(cs)
		add_child(col)
	BuildKit.sphere(self, 0.5, Vector3(0, 8.2, 0), hull, Vector3(1.0, 0.6, 1.0), 12)
	# schwebender Kristall
	_crystal = Node3D.new()
	_crystal.position = Vector3(0, 5.2, 0)
	add_child(_crystal)
	_crystal_mat = BuildKit.emissive_mat(Color(0.55, 1.0, 1.0), 3.0)
	_crystal_mat.metallic = 0.3
	var c := BuildKit.sphere(_crystal, 0.6, Vector3.ZERO, _crystal_mat, Vector3(0.7, 1.4, 0.7), 4)
	c.rotation_degrees.y = 45.0
	_core_light = OmniLight3D.new()
	_core_light.light_color = Color(0.5, 1.0, 1.0)
	_core_light.light_energy = 3.0
	_core_light.omni_range = 16.0
	_crystal.add_child(_core_light)
	# Säulen
	for i in 3:
		var a := TAU * i / 3.0 + PI / 3.0
		var pyl := StructurePylon.new()
		pyl.name = "Pylon_%d" % i
		pyl.index = i
		pyl.structure = self
		pyl.position = Vector3(cos(a) * PYLON_RADIUS, 0.0, sin(a) * PYLON_RADIUS)
		pyl.position.y = Terrain.height_at(SITE.x + pyl.position.x, SITE.z + pyl.position.z) - position.y
		add_child(pyl)
		_pylons.append(pyl)
	# Kristallsplitter, sobald abgeschaltet
	_spawn_shard()
	WorldState.changed.connect(_on_world_changed)
	_on_world_changed()
	_details()
	_details_love()


func _beam(a: Vector3, b: Vector3, r: float, mat: Material) -> void:
	var mi := BuildKit.lathe(self, PackedVector2Array([Vector2(0.0, 0.0), Vector2(r, 0.0), Vector2(r * 0.8, a.distance_to(b)), Vector2(0.0, a.distance_to(b))]), a, mat, 10)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x, y, x.cross(y))


func _spawn_shard() -> void:
	if not WorldState.structure_off or has_node("CrystalShard"):
		return
	var at := Vector3(0.8, 0.0, 0.5)
	at.y = Terrain.height_at(SITE.x + at.x, SITE.z + at.z) - position.y
	var p := ItemPickup.new()
	p.name = "CrystalShard"
	p.item_id = "crystal_shard"
	p.amount = 2
	p.per_take = 1
	p.collider_size = Vector3(0.6, 0.4, 0.6)
	p.collider_offset = at + Vector3(0, 0.2, 0)
	add_child(p)
	for k in 2:
		var v := Node3D.new()
		p.add_child(v)
		var s := BuildKit.sphere(v, 0.12, at + Vector3(k * 0.2, 0.1, k * 0.1), _crystal_mat, Vector3(0.6, 1.4, 0.6), 4)
		s.rotation_degrees = Vector3(30 + k * 40, 45, 20)
		p.visuals.append(v)


func _on_world_changed() -> void:
	var off := WorldState.structure_off
	_crystal_mat.emission_energy_multiplier = 0.4 if off else 3.0
	_core_light.visible = not off
	_ring_mat.emission_energy_multiplier = 0.15 if off else 1.2
	for p in _pylons:
		p.refresh()
	_spawn_shard()


## Eine Säule wurde berührt: richtige Reihenfolge? Falsch = Schlag und alles von vorn.
func pylon_pressed(index: int, player: Node) -> void:
	if WorldState.structure_off or WorldState.pylons_off.has(index):
		return
	if not Story.shutdown_allowed():
		# noch zu früh: die Säule wehrt sich, ohne Schaden
		EventBus.screen_shake.emit(0.25)
		SoundBank.play_at(get_parent(), "static", _pylons[index].global_position + Vector3(0, 1.2, 0), -2.0, 0.5)
		EventBus.notify(Story.shutdown_text("pylon_locked"), 7.0)
		return
	var expected: int = ORDER[WorldState.pylons_off.size()]
	if index != expected:
		WorldState.reset_pylons()
		var p := player as Player
		if p:
			p.health = maxf(p.health - 10.0, 1.0)
			EventBus.player_hurt.emit(10.0)
			EventBus.screen_shake.emit(0.5)
		SoundBank.play_at(get_parent(), "static", global_position + Vector3(0, 2, 0), 4.0, 0.6)
		EventBus.noise_made.emit(global_position, 40.0)
		EventBus.notify("Ein Schlag fährt dir durch den Arm – alle Säulen leuchten wieder. Achte auf die Reihenfolge.", 4.0)
		return
	WorldState.set_pylon_off(index)
	SoundBank.play_at(get_parent(), "switch", _pylons[index].global_position + Vector3(0, 1.2, 0), 0.0, 0.5)
	if WorldState.pylons_off.size() >= 3:
		SoundBank.play_at(get_parent(), "signal", global_position + Vector3(0, 5, 0), 4.0, 0.4)
		WorldState.shut_down_structure()


func _process(delta: float) -> void:
	_t += delta
	if _crystal:
		_crystal.position.y = 5.2 + sin(_t * 0.8) * 0.15
		_crystal.rotation.y += delta * (0.1 if WorldState.structure_off else 0.6)
	# Säulen leuchten nacheinander in der Abschalt-Reihenfolge auf (Hinweis für den Spieler)
	if not WorldState.structure_off:
		var cycle := fmod(_t, 6.0)
		var lit := int(cycle / 1.2)
		for i in 3:
			_pylons[ORDER[i]].pulse(lit == i)
	_hum_timer -= delta
	if _hum_timer <= 0.0 and not WorldState.structure_off:
		_hum_timer = randf_range(5.0, 9.0)
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		if pl and pl.global_position.distance_to(global_position) < 40.0:
			SoundBank.play_at(self, "signal", global_position + Vector3(0, 5, 0), -8.0, randf_range(0.35, 0.45))


## Lebendige Orte: Kreis aus totem, grauem Gras und Asche um die Struktur, schwebende Kiesel unter dem Kristall,
## tote Vögel, ein Hochstand-Stativ mit Kamera der Firma (Linse auf die Struktur), Messpflöcke, Glasadern im Boden.
func _details() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7840
	var gnd := func(x: float, z: float) -> float:
		return Terrain.height_at(SITE.x + x, SITE.z + z) - position.y
	var dead := PlaceDetail.col(Color(0.42, 0.42, 0.4), 1.0)
	for k in 90:
		var a := rng.randf() * TAU
		var d := rng.randf_range(3.8, 11.0)
		var x := cos(a) * d
		var z := sin(a) * d
		BuildKit.box(self, Vector3(0.015, rng.randf_range(0.1, 0.25), 0.015), Vector3(x, float(gnd.call(x, z)) + 0.06, z), dead, false,
				Vector3(rng.randf_range(-40, 40), rng.randf() * 360.0, 0))
	var vein := BuildKit.emissive_mat(Color(0.3, 0.9, 1.0), 0.6)
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		for s in 5:
			var d := 3.7 + s * 0.9
			var x := cos(a + s * 0.08) * d
			var z := sin(a + s * 0.08) * d
			BuildKit.box(self, Vector3(0.95, 0.012, 0.03), Vector3(x, float(gnd.call(x, z)) + 0.015, z), vein, false, Vector3(0, -rad_to_deg(a + s * 0.08), 0))
	# Kiesel schweben im Feld unter dem Kristall
	for k in 9:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.3, 1.6)
		PropMeshes.pebble(self, rng.randf_range(0.05, 0.12), Vector3(cos(a) * d, rng.randf_range(0.4, 2.2), sin(a) * d), Vector3(k * 47.0, k * 83.0, k * 31.0))
	# tote Vögel
	var feather := PlaceDetail.col(Color(0.12, 0.11, 0.1), 0.9)
	for k in 3:
		var a := rng.randf() * TAU
		var d := rng.randf_range(4.0, 8.0)
		var x := cos(a) * d
		var z := sin(a) * d
		var at := Vector3(x, float(gnd.call(x, z)) + 0.04, z)
		BuildKit.sphere(self, 0.06, at, feather, Vector3(1.0, 0.6, 1.6), 7)
		BuildKit.box(self, Vector3(0.18, 0.005, 0.07), at + Vector3(0.06, -0.02, 0), feather, false, Vector3(0, rng.randf() * 360.0, 10))
	# Stativ mit Kamera der Firma am Waldrand, Linse zur Struktur
	var tri := Node3D.new()
	tri.name = "ObserverCam"
	var tx := 12.5
	var tz := -4.0
	tri.position = Vector3(tx, float(gnd.call(tx, tz)), tz)
	add_child(tri)
	tri.look_at(global_position + Vector3(0, 1.2, 0), Vector3.UP)
	var metal := PlaceDetail.col(Color(0.15, 0.15, 0.16), 0.5, 0.6)
	for k in 3:
		var a := TAU * k / 3.0
		HandKit.tube(tri, PackedVector3Array([Vector3(0, 1.25, 0), Vector3(cos(a) * 0.45, 0.0, sin(a) * 0.45)]), 0.015, metal, 5)
	BuildKit.box(tri, Vector3(0.16, 0.12, 0.22), Vector3(0, 1.33, 0), PlaceDetail.col(Color(0.82, 0.8, 0.74), 0.6), false)
	BuildKit.cylinder(tri, 0.045, 0.1, Vector3(0, 1.33, -0.15), metal, false, Vector3(90, 0, 0), -1.0, 10)
	BuildKit.sphere(tri, 0.012, Vector3(0.04, 1.391, -0.05), BuildKit.emissive_mat(Color(1.0, 0.1, 0.05), 2.0), Vector3.ONE, 5)
	BuildKit.box(tri, Vector3(0.2, 0.25, 0.08), Vector3(0, 0.55, 0.05), PlaceDetail.col(Color(0.25, 0.27, 0.22), 0.8), false)
	PlaceDetail.sign(tri, "ReZort · WW-Beob. 3", Vector3(0, 1.33, 0.115), Vector2(0.14, 0.05), 0.0, Color(0.9, 0.9, 0.88), Color(0.1, 0.1, 0.1), 12)
	# Messpflöcke im Viereck
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		var x := cos(a) * 10.0
		var z := sin(a) * 10.0
		BuildKit.box(self, Vector3(0.05, 0.8, 0.05), Vector3(x, float(gnd.call(x, z)) + 0.4, z), PlaceDetail.col(Color(0.95, 0.45, 0.05), 0.6), false)



## Christian 14.12. („mit Liebe“): Die Beine tragen Segmentringe und krallen sich mit wurzelartigen Zehen in den
## Boden; leuchtende Leitungen laufen am Boden von der Mitte zu den drei Säulen. Unter dem Kristall ist der Boden zu
## dunklem, gesprungenem Glas geschmolzen. Fremde Pflanzen wachsen im Kreis, Lichtpünktchen schweben um den Kristall.
## Am Waldrand ein Tarnnetz-Unterstand der Firma (Klappstuhl, Thermoskanne, Beobachtungsbuch).
func _details_love() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7841
	var gnd := func(x: float, z: float) -> float:
		return Terrain.height_at(SITE.x + x, SITE.z + z) - position.y
	var hull := CrashSite.hull_material()
	var dark := PlaceDetail.col(Color(0.1, 0.1, 0.12), 0.3, 0.7)
	for k in 3:
		var a := TAU * k / 3.0
		var foot := Vector3(cos(a) * 3.2, 0.0, sin(a) * 3.2)
		var knee := Vector3(cos(a) * 2.6, 4.5, sin(a) * 2.6)
		var top := Vector3(cos(a) * 0.6, 8.2, sin(a) * 0.6)
		for i in 5:
			var t := (i + 1) / 6.0
			var p := foot.lerp(knee, t)
			var ring := BuildKit.lathe(self, PackedVector2Array([Vector2(0.23, -0.05), Vector2(0.27, 0.0), Vector2(0.23, 0.05)]), Vector3.ZERO, dark, 12)
			ring.basis = _axis_basis((knee - foot).normalized())
			ring.position = p
		for i in 4:
			var t := (i + 1) / 5.0
			var ring := BuildKit.lathe(self, PackedVector2Array([Vector2(0.17, -0.04), Vector2(0.2, 0.0), Vector2(0.17, 0.04)]), Vector3.ZERO, dark, 12)
			ring.basis = _axis_basis((top - knee).normalized())
			ring.position = knee.lerp(top, t)
		# Zehen: vier gebogene Krallen in den Boden
		for z in 4:
			var za := a + (z - 1.5) * 0.55
			var d := Vector3(cos(za), 0, sin(za))
			var e := foot + d * rng.randf_range(0.9, 1.4)
			e.y = float(gnd.call(e.x, e.z)) - 0.12
			var m := foot + d * 0.5 + Vector3(0, 0.45, 0)
			HandKit.loft(self, PackedVector3Array([foot + Vector3(0, 0.25, 0), m, e]), PackedVector2Array([Vector2(0.11, 0.11), Vector2(0.07, 0.07), Vector2(0.02, 0.02)]),
					hull, 7)
	# Geschmolzener Boden: dunkles Glas mit Sprüngen
	var glass := PlaceDetail.col(Color(0.05, 0.08, 0.09), 0.05, 0.3)
	BuildKit.cylinder(self, 2.95, 0.015, Vector3(0, 0.025, 0), glass, false, Vector3.ZERO, -1.0, 32)
	var crack := BuildKit.emissive_mat(Color(0.35, 0.95, 1.0), 0.9)
	for k in 14:
		var a := rng.randf() * TAU
		var p0 := Vector3(cos(a) * rng.randf_range(0.2, 0.9), 0.035, sin(a) * rng.randf_range(0.2, 0.9))
		var p1 := p0 + Vector3(cos(a + rng.randf_range(-0.4, 0.4)), 0, sin(a + rng.randf_range(-0.4, 0.4))) * rng.randf_range(0.8, 1.8)
		p1 = p1.limit_length(2.85)
		p1.y = 0.035
		HandKit.tube(self, PackedVector3Array([p0, p1]), 0.008, crack, 4)
	# Leitungen zu den Säulen
	var cable := BuildKit.emissive_mat(Color(0.35, 0.9, 1.0), 0.7)
	for i in 3:
		var a := TAU * i / 3.0 + PI / 3.0
		var pts := PackedVector3Array()
		for s in 13:
			var t := s / 12.0
			var r := lerpf(3.3, PYLON_RADIUS - 0.35, t)
			var aa := a + sin(t * PI * 2.0) * 0.06
			var x := cos(aa) * r
			var z := sin(aa) * r
			pts.append(Vector3(x, float(gnd.call(x, z)) + 0.04, z))
		HandKit.tube(self, pts, 0.05, hull, 6)
		HandKit.tube(self, pts, 0.02, cable, 4).position.y = 0.04
	# fremde Pflanzen im Kreis
	for k in 9:
		var a := TAU * k / 9.0 + rng.randf_range(-0.2, 0.2)
		var r := rng.randf_range(4.5, 9.5)
		var pl := Node3D.new()
		pl.position = Vector3(cos(a) * r, float(gnd.call(cos(a) * r, sin(a) * r)), sin(a) * r)
		pl.rotation.y = rng.randf() * TAU
		pl.scale = Vector3.ONE * rng.randf_range(0.6, 1.3)
		add_child(pl)
		VehicleModel.build(pl, "alien_plant", false)
		# Christian 25.12.: auch diese Fremdpflanzen lassen sich mitnehmen
		var pick := ItemPickup.new()
		pick.name = "StructPlant_%d" % k
		pick.item_id = "alien_plant"
		pick.amount = 1
		pick.per_take = 1
		pick.collider_size = Vector3(0.7, 0.9, 0.7)
		pick.collider_offset = pl.position + Vector3(0, 0.45, 0)
		add_child(pick)
		pick.visuals.append(pl)
	# schwebende Lichtpünktchen
	var motes := CPUParticles3D.new()
	motes.name = "Motes"
	motes.amount = 40
	motes.lifetime = 6.0
	motes.preprocess = 6.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = 3.0
	motes.gravity = Vector3(0, 0.08, 0)
	motes.initial_velocity_min = 0.02
	motes.initial_velocity_max = 0.1
	motes.spread = 180.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.04, 0.04)
	var mm := BuildKit.emissive_mat(Color(0.6, 1.0, 1.0), 3.0)
	mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = mm
	motes.mesh = qm
	motes.position = Vector3(0, 3.5, 0)
	add_child(motes)
	# Tarnnetz-Unterstand der Firma beim Stativ
	var hide := Node3D.new()
	hide.name = "ObserverHide"
	var hx := 14.2
	var hz := -6.0
	hide.position = Vector3(hx, float(gnd.call(hx, hz)), hz)
	add_child(hide)
	hide.look_at(global_position, Vector3.UP)
	# Christian 15.12.: Dach höher, Tarnflecken liegen auf dem Netz (vorher schwebten sie), Stuhl blickt zur Struktur
	var pole := PlaceDetail.col(Color(0.25, 0.25, 0.22), 0.6, 0.5)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var ph := 2.25 if sz < 0 else 1.95
			BuildKit.cylinder(hide, 0.02, ph, Vector3(sx * 1.05, ph * 0.5, sz * 0.95), pole, false, Vector3.ZERO, -1.0, 6)
	var net := PlaceDetail.col(Color(0.22, 0.26, 0.16), 1.0)
	net.cull_mode = BaseMaterial3D.CULL_DISABLED
	var roof := Node3D.new()
	roof.position = Vector3(0, 2.1, 0)
	roof.rotation_degrees.x = -rad_to_deg(atan2(0.3, 1.9))
	hide.add_child(roof)
	BuildKit.box(roof, Vector3(2.4, 0.02, 2.2), Vector3.ZERO, net, false)
	for k in 18:
		BuildKit.box(roof, Vector3(rng.randf_range(0.2, 0.4), 0.015, rng.randf_range(0.1, 0.25)), Vector3(rng.randf_range(-1.05, 1.05), 0.018, rng.randf_range(-0.95, 0.95)),
				PlaceDetail.col(Color(0.3, 0.28, 0.15) if k % 2 else Color(0.15, 0.2, 0.1)), false, Vector3(0, rng.randf() * 180.0, 0))
	# Netz hängt an den Seiten ein Stück herab
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(hide, Vector3(0.02, 0.6, 2.0), Vector3(sx * 1.2, 1.75, 0), net, false, Vector3(0, 0, sx * 8.0))
	PlaceDetail.chair(hide, Vector3(0.2, 0, 0.0), 0.0, "furn", false)
	BuildKit.cylinder(hide, 0.04, 0.26, Vector3(-0.4, 0.13, 0.2), PlaceDetail.col(Color(0.15, 0.35, 0.2), 0.4, 0.6), false, Vector3.ZERO, -1.0, 10)
	BuildKit.box(hide, Vector3(0.2, 0.025, 0.28), Vector3(0.2, 0.47, 0.05), PlaceDetail.col(Color(0.1, 0.12, 0.2)), false, Vector3(0, 10, 0))
	PlaceKit.inspect(self, "ObserverLog", "[E] Beobachtungsbuch ansehen",
			"Ein Notizbuch der Firma, feucht geworden. Spalten: Uhrzeit, Leuchtfolge, „Takt“. Die letzte Zeile: „Säulen 3 – 1 – 2, immer gleich. Ablösung kommt nicht.“",
			hide.position + Vector3(0, 0.5, 0), Vector3(1.6, 1.2, 1.6))


static func _axis_basis(y: Vector3) -> Basis:
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))
