class_name OrganismNode
extends Interactable
## Der Knoten des Organismus in der Höhle – die Quelle der Wucherungen (Phase 8, GDD 11.2).
## Mit der Axt zerschlagen (6 Hiebe): danach wächst nichts mehr nach, und es bleiben Proben zurück.

const MAX_HP := 6

var hp: int = MAX_HP
var _mass: Node3D
var _mat: StandardMaterial3D
var _light: OmniLight3D
var _t: float = 0.0
var _pulse: AudioStreamPlayer3D = null  # Pochen des Knotens (Sound_Paket_III)
var _breath: AudioStreamPlayer3D = null  # der Knoten atmet (Soundpack 20.12.)


func _ready() -> void:
	add_to_group("axe_target")
	add_to_group("organism_core")
	_mass = Node3D.new()
	add_child(_mass)
	_mat = StandardMaterial3D.new()
	_mat.albedo_texture = TextureFactory.get_texture("alien_skin")
	_mat.albedo_color = Color(0.55, 0.48, 0.6)
	_mat.roughness = 0.25
	_mat.emission_enabled = true
	_mat.emission = Color(0.6, 0.35, 0.9)
	_mat.emission_energy_multiplier = 0.4
	_mat.uv1_triplanar = true
	if Look.dress(_mat, "alien_skin", 0.8):
		_mat.roughness = 0.6
	if Patch.has_model():
		# Christian 09.12.: sein Wucherungs-Modell, hier groß und hoch aufgewölbt
		var big := VehicleModel.build(_mass, "growth")
		big.scale = Vector3(1.5, 3.2, 1.5)
	else:
		BuildKit.sphere(_mass, 0.8, Vector3(0, 0.6, 0), _mat, Vector3(1.2, 0.85, 1.0), 14)
		for k in 5:
			var a := TAU * k / 5.0
			BuildKit.sphere(_mass, 0.3, Vector3(cos(a) * 0.75, 0.35 + (k % 2) * 0.3, sin(a) * 0.6), _mat, Vector3(1.0, 0.8, 1.0), 8)
	# Ranken zu Boden und Wänden
	var vein := BuildKit.color_mat(Color(0.32, 0.3, 0.33), 0.35, 0.1)
	for k in 10:
		var a := TAU * k / 10.0
		var mi := BuildKit.cylinder(self, 0.05, 2.4, Vector3(cos(a) * 1.4, 0.15, sin(a) * 1.4), vein, false, Vector3(0, -rad_to_deg(a), 82), 0.02, 6)
		mi.name = "Tendril_%d" % k
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 1.2, 0)
	_light.light_color = Color(0.7, 0.45, 1.0)
	_light.omni_range = 7.0
	_light.light_energy = 1.2
	add_child(_light)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 1.0
	cs.shape = sh
	cs.position = Vector3(0, 0.6, 0)
	body.add_child(cs)
	add_child(body)
	_pulse = SoundBank.attach_loop(self, "organism_pulse", -6.0, 18.0, 0.6)
	_breath = SoundBank.attach_loop(self, "organism_breath", -8.0, 14.0, 0.5)   # der Knoten atmet (Soundpack 20.12.)
	_apply_alive()
	WorldState.changed.connect(_apply_alive)


func _apply_alive() -> void:
	var alive := WorldState.source_alive
	_mass.scale = Vector3.ONE if alive else Vector3(1.0, 0.25, 1.0)
	_light.visible = alive
	_mat.emission_energy_multiplier = 0.4 if alive else 0.0
	if _pulse:
		SoundBank.loop_level(_pulse, 1.0 if alive else 0.0, 10.0)
	if _breath:
		SoundBank.loop_level(_breath, 0.8 if alive else 0.0, 10.0)


func _process(delta: float) -> void:
	if not WorldState.source_alive:
		return
	_t += delta
	if fmod(_t, 0.5) < delta:
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		if pl and pl.global_position.distance_to(global_position) < 14.0:
			Bestiary.note("organism_seen")
	var beat := 1.0 + sin(_t * 2.2) * 0.04 + maxf(sin(_t * 4.4), 0.0) * 0.03
	_mass.scale = Vector3(beat, beat * 0.97, beat)
	_light.light_energy = 0.9 + sin(_t * 2.2) * 0.3


func get_prompt(_player: Node) -> String:
	if not WorldState.source_alive:
		return "Der Knoten – zerfallen"
	if not Story.shutdown_allowed():
		return Story.shutdown_text("node_prompt")
	if Inventory.equipped() == "axe":
		return "[Linksklick] Knoten zerschlagen  (%d/%d)" % [MAX_HP - hp, MAX_HP]
	return "Ein pulsierender Knoten. Mit der Axt in der Hand ließe er sich zerschlagen."


## Von den Händen aufgerufen, wenn mit der Axt zugeschlagen wird.
func axe_hit(_player: Node) -> void:
	if not WorldState.source_alive:
		return
	Bestiary.note("known_organism")
	if not Story.shutdown_allowed():
		# noch zu früh: Fetzen fliegen, aber die Wunde schließt sich sofort
		var early := hit_point(self, _player, 0.8)
		CreatureSounds.play(get_parent(), "pain", global_position + Vector3(0, 0.8, 0), -4.0, randf_range(0.5, 0.65))
		Fx.burst(get_parent(), early, "growth", early - global_position, 0.8)
		hp = MAX_HP
		EventBus.notify(Story.shutdown_text("node_locked"), 7.0)
		return
	hp -= 1
	CreatureSounds.play(get_parent(), "pain", global_position + Vector3(0, 0.8, 0), 0.0, randf_range(0.45, 0.6))
	EventBus.screen_shake.emit(0.1)
	_mass.scale *= 0.92
	# Fetzen, leuchtende Tropfen, Sporen bei jedem Schlag (Christian 12.12.)
	var at := hit_point(self, _player, 0.8)
	Fx.burst(get_parent(), at, "growth", at - global_position, 1.4)
	Fx.burst(get_parent(), at, "growth_glow", at - global_position)
	Fx.burst(get_parent(), at, "spores", Vector3.UP)
	if hp <= 0:
		WorldState.kill_source()
		Fx.lumps(get_parent(), global_position + Vector3(0, 0.6, 0), _mat, 9, 0.3, 3.5)
		Fx.burst(get_parent(), global_position + Vector3(0, 0.8, 0), "spores", Vector3.UP, 2.5)
		_drop_samples()


func _drop_samples() -> void:
	var p := ItemPickup.new()
	p.name = "OrganismSamples"
	p.item_id = "organism_sample"
	p.amount = 2
	p.per_take = 2
	p.collider_size = Vector3(0.6, 0.3, 0.6)
	p.collider_offset = Vector3(-1.2, 0.15, 0.4)
	add_child(p)
	var v := Node3D.new()
	p.add_child(v)
	BuildKit.sphere(v, 0.1, Vector3(-1.2, 0.06, 0.4), _mat, Vector3(1.3, 0.5, 1.0), 8)
	p.visuals.append(v)


## Eine Wucherung im Wald: verlangsamt und verletzt, wer hindurchläuft. Mit der Axt entfernbar.
class Patch extends Interactable:
	static var _next_hurt_msec: int = 0
	var patch_id: int = 0
	var hp: int = 3
	var fresh: bool = false   ## gerade erst gewachsen (nicht beim Laden) → Wachstumsgeräusch
	var _player: Player

	func _ready() -> void:
		add_to_group("axe_target")
		add_to_group("organism_patch")
		var vein := BuildKit.color_mat(Color(0.3, 0.28, 0.31), 0.3, 0.1)
		var glow := BuildKit.emissive_mat(Color(0.75, 0.55, 1.0), 1.2)
		var r := RandomNumberGenerator.new()
		r.seed = patch_id * 31 + 7
		if has_model():
			_build_model(r)
		else:
			_build_strands(r, vein, glow)
		# nur für das Anvisieren (Area), man soll hindurchlaufen können
		_finish_ready()

	static func has_model() -> bool:
		return ResourceLoader.exists(String(VehicleModel.cfg("growth").get("file", "")))

	## Christian 09.12.: sein Wucherungs-Modell, jede etwas anders gedreht/groß, an den Hang gekippt
	static var _snow_mats: Dictionary = {}

	func _build_model(r: RandomNumberGenerator) -> void:
		var m := VehicleModel.build(self, "growth")
		# draußen schneit sie ein (Christian 18.12.). Eigene Materialkopie: dasselbe Modell wächst auch in der Stube
		# (HomeIntrusion), und Schnee darf nur auf Materialien, die es nur draußen gibt.
		if not Cabin.is_inside(global_position) and not Shed.is_inside(global_position):
			for g in m.find_children("*", "MeshInstance3D", true, false):
				var mi := g as MeshInstance3D
				for si in mi.mesh.get_surface_count():
					var src := mi.get_active_material(si)
					if src is BaseMaterial3D:
						var key := "growth_snow_%d" % src.get_instance_id()
						if not _snow_mats.has(key):
							_snow_mats[key] = SnowCover.register(src.duplicate())
						mi.set_surface_override_material(si, _snow_mats[key])
		var k := r.randf_range(0.8, 1.2)
		m.scale = Vector3(k, k * r.randf_range(0.8, 1.25), k)
		m.rotation.y = r.randf() * TAU
		var gx := Terrain.height_at(global_position.x + 0.8, global_position.z) - Terrain.height_at(global_position.x - 0.8, global_position.z)
		var gz := Terrain.height_at(global_position.x, global_position.z + 0.8) - Terrain.height_at(global_position.x, global_position.z - 0.8)
		m.rotation.x = atan2(gz, 1.6)
		m.rotation.z = -atan2(gx, 1.6)
		m.position.y = Terrain.height_at(global_position.x, global_position.z) - global_position.y - 0.04

	func _build_strands(r: RandomNumberGenerator, vein: Material, glow: Material) -> void:
		# Geflecht aus Fäden mit Knoten, flach am Boden
		for k in 14:
			var a := r.randf() * TAU
			var len := r.randf_range(0.8, 2.2)
			var mid := Vector3(cos(a), 0, sin(a)) * len * 0.45
			var g := Terrain.height_at(global_position.x + mid.x, global_position.z + mid.z) - global_position.y
			BuildKit.box(self, Vector3(len, 0.04, 0.05), mid + Vector3(0, g + 0.03, 0), vein, false, Vector3(0, -rad_to_deg(a), 0))
		for k in 5:
			var p := Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1))
			var g := Terrain.height_at(global_position.x + p.x, global_position.z + p.z) - global_position.y
			BuildKit.sphere(self, r.randf_range(0.08, 0.16), p + Vector3(0, g + 0.05, 0), glow if k % 2 == 0 else vein, Vector3(1.0, 0.6, 1.0), 8)

	func _finish_ready() -> void:
		var sh := BoxShape3D.new()
		sh.size = Vector3(2.2, 0.6, 2.2)
		var area := Area3D.new()
		var acs := CollisionShape3D.new()
		acs.shape = sh
		acs.position = Vector3(0, 0.3, 0)
		area.add_child(acs)
		add_child(area)
		if fresh:
			var pl := get_tree().get_first_node_in_group("player") as Node3D
			if pl and pl.global_position.distance_to(global_position) < 35.0:
				SoundBank.play_rec(get_parent(), "organism_growth", global_position + Vector3(0, 0.3, 0), -4.0, 35.0)

	func get_prompt(_p: Node) -> String:
		if Inventory.count("root_salt") > 0:
			return "[E] Wurzelsalz streuen (tötet auch Wucherungen in der Nähe)"
		if Inventory.equipped() == "axe":
			return "[Linksklick] Wucherung weghacken"
		return "Wucherung – mit der Axt entfernen"

	## Wurzelsalz (Forschung): diese und alle Wucherungen im Umkreis sterben ab.
	func interact(_p: Node) -> void:
		if not Inventory.remove("root_salt", 1):
			return
		var r := float(Research.gadget("root_salt", "radius", 5.0))
		var n := 0
		for q in get_tree().get_nodes_in_group("organism_patch"):
			var pp := q as Node3D
			if pp == self or pp.global_position.distance_to(global_position) < r:
				WorldState.remove_patch(int(pp.get("patch_id")))
				pp.queue_free()
				n += 1
		SoundBank.play_at(get_parent(), "static", global_position + Vector3(0, 0.3, 0), -6.0, 0.5)
		EventBus.notify("Das Geflecht zischt, wird schwarz und zerfällt (%d)." % n, 3.0)
		Tasks.flag("root_salt_used")

	func axe_hit(_p: Node) -> void:
		hp -= 1
		Bestiary.note("known_organism")
		if not SoundBank.play_rec(_fx_parent(), "organism_cut", global_position + Vector3(0, 0.3, 0), 0.0, 30.0):
			SoundBank.play_at(_fx_parent(), "chop", global_position + Vector3(0, 0.3, 0), -4.0)
		# Partikel bei jedem Schlag, Modell zuckt und schrumpft ein Stück (Christian 12.12.)
		var at := OrganismNode.hit_point(self, _p, 0.25)
		Fx.burst(_fx_parent(), at, "growth", at - global_position + Vector3(0, 0.5, 0))
		Fx.burst(_fx_parent(), at, "growth_glow", Vector3.UP)
		Fx.burst(_fx_parent(), at, "spores", Vector3.UP, 0.6)
		_flinch()
		if hp <= 0:
			# zerfällt in Klumpen, die liegen bleiben, einschrumpfen und verschwinden
			Fx.lumps(_fx_parent(), _ground_point() + Vector3(0, 0.25, 0), _lump_material(), randi_range(5, 7), 0.2, 2.6)
			Fx.burst(_fx_parent(), _ground_point() + Vector3(0, 0.3, 0), "growth", Vector3.UP, 2.0)
			Fx.burst(_fx_parent(), _ground_point() + Vector3(0, 0.4, 0), "spores", Vector3.UP, 2.0)
			if Research.seen.find("organism_sample") < 0 or randf() < 0.3:
				Inventory.add("organism_sample", 1)
			elif randf() < 0.25:
				Inventory.add("organism_node", 1)  # Knotenherz (Forschung 2.0)
			WorldState.remove_patch(patch_id)
			queue_free()

	## Effekte nicht in die Wucherungs-Ebene hängen (die wird beim Entfernen aufgeräumt), sondern eine Ebene höher.
	func _fx_parent() -> Node:
		var p := get_parent()
		if p and p.get_parent() and p.name == "Patches":
			return p.get_parent()
		return p

	func _ground_point() -> Vector3:
		return Vector3(global_position.x, Terrain.height_at(global_position.x, global_position.z), global_position.z)

	## Material des Modells (für die Klumpen), sonst ein dunkles Fleisch-Material.
	func _lump_material() -> Material:
		var stack: Array[Node] = [self]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is MeshInstance3D and (n as MeshInstance3D).mesh:
				var m := (n as MeshInstance3D).get_active_material(0)
				if m:
					return m
			stack.append_array(n.get_children())
		return BuildKit.color_mat(Color(0.3, 0.25, 0.32), 0.3, 0.1)

	## Kurz zusammenzucken und etwas kleiner werden.
	func _flinch() -> void:
		var target := 0.78 + 0.07 * float(maxi(hp, 0))
		var tw := create_tween()
		tw.tween_property(self, "scale", Vector3(target * 1.12, target * 0.8, target * 1.12), 0.07)
		tw.tween_property(self, "scale", Vector3.ONE * target, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _physics_process(delta: float) -> void:
		if _player == null:
			_player = get_tree().get_first_node_in_group("player") as Player
			return
		var d := Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z).length()
		if d < 1.5 and not GameState.dead:
			_player.hazard = 1.0
			if Inventory.count("spore_mask") <= 0:
				_player.health = maxf(_player.health - 3.0 * delta, 1.0)
				# sichtbar und hörbar machen: rotes Aufblitzen + Stöhnen, höchstens alle 1,4 s
				var now := Time.get_ticks_msec()
				if now >= Patch._next_hurt_msec:
					Patch._next_hurt_msec = now + 1400
					EventBus.player_hurt.emit(4.0)
					Bestiary.note("organism_hurt")
					SoundBank.play_ui(_player, "hurt", -6.0, randf_range(0.72, 0.82))
					SoundBank.play_rec(get_parent(), "organism_squelch", _player.global_position, -4.0, 16.0)


## Wo der Schlag trifft: Punkt auf der Seite zum Spieler, etwas über dem Boden.
static func hit_point(n: Node3D, player: Node, height: float) -> Vector3:
	var c := n.global_position
	var g := Terrain.height_at(c.x, c.z)
	var p := player as Node3D
	var dir := Vector3.ZERO
	if p:
		dir = p.global_position - c
		dir.y = 0.0
	if dir.length() > 0.01:
		dir = dir.normalized() * 0.4
	return Vector3(c.x, g, c.z) + dir + Vector3(0, height, 0)
