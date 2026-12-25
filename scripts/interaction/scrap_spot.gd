class_name ScrapSpot
extends Interactable
## Eine Metall-Fundstelle im Wald. Nur mit der Blechschere in der Hand abbaubar, danach weg.

@export var spot_id: int = 0
@export var kind: String = "exhaust"
var _busy := false


func _ready() -> void:
	var rust := BuildKit.tex_mat("metal", 0.3, Color(0.75, 0.42, 0.26), 0.5)
	var dark := BuildKit.tex_mat("metal", 0.3, Color(0.4, 0.38, 0.36), 0.5)
	var moss := BuildKit.tex_mat("moss", 0.4)
	var size := Vector3(1.2, 0.6, 0.8)
	match kind:
		"exhaust":
			# Christians verrosteter Auspuff (22.12.), etwas ins Laub gesunken, mal so, mal anders herum
			var ex := VehicleModel.build(self, "exhaust")
			ex.rotation_degrees = Vector3(float(spot_id * 71 % 40) - 20.0, float(spot_id * 37 % 50) - 25.0, 2.0)
			ex.position.y = -0.03
			size = Vector3(1.6, 0.4, 0.4)
		"heap":
			# Christians Schrotthaufen (25.12.): geborstenes Fass zwischen Blech und Streben
			var heap := VehicleModel.build(self, "scrap_heap")
			heap.rotation_degrees.y = float(spot_id * 67 % 360)
			heap.position.y = -0.03
			size = Vector3(1.4, 0.55, 1.4)
		"engine":
			# Christians Motorblock (09.12.), leicht schief im Laub
			var eng := VehicleModel.build(self, "engine_block")
			eng.rotation_degrees = Vector3(0, float(spot_id * 37 % 360), 5)
			eng.position.y = -0.04
			size = Vector3(0.9, 0.6, 0.9)
		"silo":
			# gebogenes Stück Silowand, halb im Boden
			for k in 6:
				var a := deg_to_rad(-40.0 + k * 16.0)
				BuildKit.box(self, Vector3(0.36, 1.1, 0.03), Vector3(sin(a) * 1.0, 0.45, cos(a) * 1.0 - 1.0), rust, false, Vector3(0, rad_to_deg(a), 8))
			size = Vector3(1.8, 1.0, 0.8)
		"tractor":
			if ResourceLoader.exists(String(VehicleModel.cfg("tractor_part").get("file", ""))):
				# Christians Traktorrad (17.12.): liegt flach im Laub oder lehnt halb versunken
				var hold := Node3D.new()
				hold.name = "TractorPart"
				add_child(hold)
				var tw := VehicleModel.build(hold, "tractor_part")
				var tsz := VehicleModel.size("tractor_part")
				if spot_id % 2 == 0:
					hold.rotation_degrees = Vector3(-88, float(spot_id * 47 % 360), 0)
					tw.position = Vector3(0, -tsz.y * 0.5, 0)
					hold.position.y = tsz.z * 0.5 - 0.06
					size = Vector3(1.4, 0.6, 1.4)
				else:
					hold.rotation_degrees = Vector3(-14, float(spot_id * 47 % 360), 0)
					hold.position.y = -0.25
					size = Vector3(1.4, 1.1, 0.9)
				BuildKit.box(self, Vector3(0.9, 0.08, 0.2), Vector3(0.75, 0.04, 0.5), rust, false, Vector3(0, 30, 0))
			else:
				BuildKit.cylinder(self, 0.45, 0.25, Vector3(0, 0.2, 0), BuildKit.color_mat(Color(0.08, 0.08, 0.08), 0.9), false, Vector3(70, 0, 0), -1.0, 16)
				BuildKit.cylinder(self, 0.25, 0.27, Vector3(0, 0.2, 0), BuildKit.color_mat(Color(0.7, 0.2, 0.1), 0.6, 0.3), false, Vector3(70, 0, 0), -1.0, 12)
				BuildKit.box(self, Vector3(0.9, 0.08, 0.2), Vector3(0.6, 0.08, 0.3), rust, false, Vector3(0, 30, 0))
				size = Vector3(1.4, 0.6, 1.0)
		"barrel":
			# Christians Ölfass (09.12.): meist umgekippt, manchmal stehend
			PlaceDetail.barrel(self, Vector3.ZERO, "rust", spot_id % 3 != 0, float(spot_id * 53 % 360))
			BuildKit.box(self, Vector3(0.5, 0.01, 0.4), Vector3(0.1, 0.005, 0.5), BuildKit.color_mat(Color(0.05, 0.05, 0.04), 0.1), false)
			size = Vector3(1.0, 0.9 if spot_id % 3 == 0 else 0.6, 1.0)
		"rims":
			# Christians Autofelge (14.12.): zwei, drei rostige Felgen – eine liegt, eine lehnt, manchmal ein Stapel
			for k in 2 + spot_id % 2:
				var rim := VehicleModel.build(self, "rim")
				rim.name = "Rim%d" % k
				if k == 1:
					rim.position = Vector3(0.55, 0.02, 0.15)
					rim.rotation_degrees = Vector3(-20, float(spot_id * 41 % 360), 0)   # lehnt schräg
				else:
					rim.rotation_degrees = Vector3(90, 0, float(spot_id * 29 % 360))   # liegt flach
					rim.position = Vector3(-0.2 + k * 0.1, 0.11 + (0.21 if k == 2 else 0.0), -0.33)
			size = Vector3(1.3, 0.5, 1.0)
		"clothes_bag":
			_clothes_bag()
			size = Vector3(1.1, 0.5, 0.9)
		"tarp":
			_tarp()
			size = Vector3(1.6, 0.5, 1.2)
		"jacket":
			_jacket()
			size = Vector3(0.7, 1.4, 0.6)
	# etwas Moos und Laub darauf
	if not is_cloth() and not kind in ["heap", "exhaust"]:   # auf diesen schwebte das Moos
		BuildKit.box(self, Vector3(0.3, 0.02, 0.2), Vector3(0.05, size.y * 0.9, 0), moss, false, Vector3(0, 30, 5))
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = Vector3(0, size.y * 0.5, 0)
	area.add_child(cs)
	add_child(area)
	# Bei jeder zweiten Fundstelle liegen alte Blechdosen im Laub (Christian 14.11.)
	if spot_id % 2 == 0:
		var cans := ItemPickup.new()
		cans.name = "Cans"
		cans.item_id = "cans"
		cans.amount = 2
		cans.per_take = 2
		var at := Vector3(size.x * 0.5 + 0.35, 0.0, 0.25)
		cans.collider_size = Vector3(0.3, 0.14, 0.25)
		cans.collider_offset = at + Vector3(0, 0.07, 0)
		add_child(cans)
		SupplyProps.empty_cans(cans, at, 2, spot_id)


## Stoff-Fundstelle? (gibt Stofffetzen statt Metall)
func is_cloth() -> bool:
	return String(Supplies.config.scrap_kinds.get(kind, {}).get("item", "scrap")) != "scrap"


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = spot_id * 7919 + 13
	return r


## Altkleidersack, aufgeplatzt, Kleidung quillt heraus
func _clothes_bag() -> void:
	var r := _rng()
	var bag := BuildKit.tex_mat("fabric", 0.4, Color(0.75, 0.95, 1.6), 0.5)   # blauer Kunststoffsack
	BuildKit.sphere(self, 0.32, Vector3(0, 0.2, 0), bag, Vector3(1.0, 0.62, 1.2), 10)
	BuildKit.sphere(self, 0.12, Vector3(0, 0.33, -0.36), bag, Vector3(0.7, 0.5, 1.0), 8)   # zugeknoteter Zipfel
	var cols := [Color(0.55, 0.2, 0.18), Color(0.3, 0.35, 0.3), Color(0.8, 0.75, 0.62), Color(0.25, 0.3, 0.45), Color(0.5, 0.45, 0.35)]
	for k in 6:
		var a := r.randf_range(-1.1, 1.1)
		var d := r.randf_range(0.42, 0.7)
		var c: Color = cols[k % cols.size()]
		BuildKit.box(self, Vector3(r.randf_range(0.22, 0.4), 0.03, r.randf_range(0.18, 0.32)), Vector3(sin(a) * d + 0.1, 0.03 + k * 0.006, cos(a) * d + 0.1),
				BuildKit.tex_mat("fabric", 0.3, c * 1.6, 0.95), false, Vector3(r.randf_range(-8, 8), r.randf() * 180.0, r.randf_range(-8, 8)))


## Zerfetzte blaue Plane, über einen Stein und ein paar Äste gezogen, Ecken flattern
func _tarp() -> void:
	var r := _rng()
	var tarp := BuildKit.tex_mat("fabric", 0.5, Color(0.45, 0.6, 0.95), 0.6).duplicate() as StandardMaterial3D
	tarp.cull_mode = BaseMaterial3D.CULL_DISABLED
	BuildKit.sphere(self, 0.25, Vector3(0.1, 0.1, 0), BuildKit.tex_mat("stone", 0.4), Vector3(1.3, 0.8, 1.0), 6)
	BuildKit.box(self, Vector3(0.9, 0.02, 0.8), Vector3(0.1, 0.27, 0.0), tarp, false, Vector3(0, 10, 6))
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		BuildKit.box(self, Vector3(0.45, 0.02, r.randf_range(0.3, 0.5)), Vector3(cos(a) * 0.55 + 0.1, 0.12, sin(a) * 0.45),
				tarp, false, Vector3(r.randf_range(-25, 25), rad_to_deg(-a), 25.0 * (1.0 if k % 2 == 0 else -1.0)))
	BuildKit.cylinder(self, 0.025, 1.2, Vector3(-0.3, 0.08, 0.2), BuildKit.tex_mat("bark", 0.3), false, Vector3(84, 30, 0), -1.0, 6)
	# Ösen
	for k in 3:
		BuildKit.cylinder(self, 0.015, 0.01, Vector3(-0.3 + k * 0.4, 0.29, 0.38), BuildKit.color_mat(Color(0.7, 0.7, 0.7), 0.4, 0.8), false, Vector3(90, 0, 0), -1.0, 8)


## Wanderjacke hängt an einem abgebrochenen Ast, der schräg im Boden steckt. Wem gehörte die?
func _jacket() -> void:
	var r := _rng()
	var bark := BuildKit.tex_mat("bark", 0.3)
	if ResourceLoader.exists(String(VehicleModel.cfg("anorak").get("file", ""))):
		# Christian 17.12.: sein Anorak, aufgehängt an zwei zusammengebundenen Holzstäben (Pfahl + Querstab durch die Ärmel)
		var lean := r.randf_range(-6.0, 6.0)
		BuildKit.cylinder(self, 0.035, 1.75, Vector3(0, 0.75, 0), bark, false, Vector3(0, 0, lean), 0.022, 6)
		BuildKit.cylinder(self, 0.018, 0.95, Vector3(0, 1.32, 0.02), bark, false, Vector3(0, 0, 88), 0.014, 5)
		BuildKit.cylinder(self, 0.012, 0.06, Vector3(0, 1.32, 0.03), BuildKit.color_mat(Color(0.55, 0.5, 0.35), 0.9), false, Vector3(90, 0, 0), -1.0, 6)   # Schnur
		var hold := Node3D.new()
		hold.name = "Anorak"
		hold.rotation_degrees = Vector3(r.randf_range(-4, 4), r.randf_range(-20, 20), lean * 0.5)
		add_child(hold)
		var a := VehicleModel.build(hold, "anorak")
		a.position = Vector3(0, 1.52 - VehicleModel.size("anorak").y, 0.02)
		return
	BuildKit.cylinder(self, 0.04, 1.5, Vector3(0, 0.7, 0), bark, false, Vector3(0, 0, 6), 0.025, 6)
	BuildKit.cylinder(self, 0.02, 0.35, Vector3(0.08, 1.25, 0), bark, false, Vector3(0, 0, -60), 0.012, 5)
	var cols := [Color(0.75, 0.25, 0.15), Color(0.2, 0.35, 0.55), Color(0.35, 0.45, 0.25)]
	var jm := BuildKit.tex_mat("fabric", 0.3, (cols[spot_id % cols.size()] as Color) * 1.5, 0.8)
	var j := Node3D.new()
	j.position = Vector3(0.12, 1.28, 0)
	j.rotation_degrees = Vector3(0, r.randf_range(-30, 30), -4)
	add_child(j)
	BuildKit.box(j, Vector3(0.42, 0.55, 0.16), Vector3(0, -0.32, 0), jm, false)            # Rumpf
	BuildKit.box(j, Vector3(0.24, 0.08, 0.16), Vector3(0, -0.02, 0), jm, false)            # Kragen/Kapuze
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(j, Vector3(0.1, 0.5, 0.11), Vector3(sx * 0.26, -0.34, 0), jm, false, Vector3(0, 0, sx * 8.0))   # Ärmel
	BuildKit.box(j, Vector3(0.012, 0.5, 0.005), Vector3(0, -0.32, 0.082), BuildKit.color_mat(Color(0.1, 0.1, 0.1), 0.4, 0.5), false)   # Reißverschluss
	BuildKit.box(j, Vector3(0.14, 0.18, 0.02), Vector3(0.05, -0.45, 0.09), jm, false, Vector3(0, 0, 15))   # aufgerissener Lappen


## Bei jedem Schnitt zuckt das Teil und sinkt ein Stück zusammen (Christian 17.12.).
func _shudder(i: int) -> void:
	var target := Vector3(1, 1, 1) * (1.0 - 0.07 * float(i + 1))
	var tw := create_tween()
	tw.tween_property(self, "scale", target * 1.04, 0.06)
	tw.tween_property(self, "scale", target, 0.12)


## Zum Schluss zerfällt das Teil in kleine Stücke (Funken/Rost bzw. Fasern), die liegen bleiben und dann ins Laub sinken.
## Gibt die Bruchstücke zurück (Tests).
func break_apart() -> Array:
	var holder := get_parent() if get_parent() else get_tree().current_scene
	var center := global_position + Vector3(0, 0.25, 0)
	var mats := Fx.materials_of(self)
	visible = false
	if is_cloth():
		Fx.burst(holder, center, "dust", Vector3.UP, 1.2)
		SoundBank.play_at(self, "rustle", center, -6.0, 0.8)
		return Fx.debris(holder, center, mats, 9, 0.16, 2.6, true)
	Fx.burst(holder, center, "metal", Vector3.UP, 1.4)
	Fx.burst(holder, center, "dust", Vector3.UP, 1.0)
	Fx.burst(holder, center, "dirt", Vector3.UP, 0.8)
	SoundBank.play_at(self, "collect_metal", center, 0.0, 0.75)
	return Fx.debris(holder, center, mats, 12, 0.13, 3.0, false)


func _title() -> String:
	return String(Supplies.config.scrap_kinds.get(kind, {}).get("name", "Altmetall"))


func get_prompt(_p: Node) -> String:
	var what := "Stoff" if is_cloth() else "Metall"
	if Inventory.count("tin_snips") <= 0:
		return "%s – mit einer Blechschere ließe sich %s abtrennen" % [_title(), what]
	if Inventory.equipped() != "tin_snips":
		var slot := Inventory.slot_of("tin_snips")
		return "%s – Blechschere in die Hand nehmen%s" % [_title(), (" (Taste %d)" % (slot + 1)) if slot >= 0 else ""]
	return "%s  [Linksklick / E] %s abschneiden" % [_title(), what]


func interact(player: Node) -> void:
	if _busy or Inventory.equipped() != "tin_snips":
		return
	_busy = true
	var p := player as Player
	if p:
		p.input_locked = true
		p.hands.working = true
	for i in 4:
		if p:
			p.hands.tool_swing(0.5)
		await get_tree().create_timer(0.25).timeout
		if is_cloth():
			# Stoff schneiden: leises Rascheln statt Blechlärm
			SoundBank.play_at(self, "rustle", global_position + Vector3(0, 0.4, 0), -8.0, randf_range(1.1, 1.4))
			Fx.burst(get_parent(), global_position + Vector3(randf_range(-0.2, 0.2), 0.4, randf_range(-0.2, 0.2)), "dust", Vector3.UP, 0.5)
			EventBus.noise_made.emit(global_position, 4.0)
		else:
			SoundBank.play_at(self, "collect_metal", global_position + Vector3(0, 0.4, 0), -2.0, randf_range(0.9, 1.15))
			Fx.burst(get_parent(), global_position + Vector3(randf_range(-0.2, 0.2), 0.4, randf_range(-0.2, 0.2)), "metal", Vector3.UP)
			EventBus.noise_made.emit(global_position, 12.0)
		_shudder(i)
		await get_tree().create_timer(0.3).timeout
	if p and is_instance_valid(p):
		p.input_locked = false
		p.hands.working = false
	break_apart()
	var msg := Supplies.harvest_spot(spot_id)
	if msg != "":
		EventBus.notify(msg, 3.0)
	_busy = false
