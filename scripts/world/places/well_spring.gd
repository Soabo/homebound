class_name WellSpring
extends RefCounted
## Quellfassung am alten Brunnen (Christian 23.12.2026): Laub und Erde ausräumen, Holzrohr zum Granittrog legen – danach läuft dort
## sauberes Trinkwasser, auch wenn Bach und Leitung verfärbt sind (es kommt aus dem Berg). Der Brunnen selbst bleibt zugenagelt:
## darunter ist der Schacht zum Wurzelknoten (WellShaft, Phase 5). Bei starkem Frost friert das Rohr manchmal zu.
## Ab und zu liegt morgens etwas Kleines im Trog. Dazu sagt niemand etwas. Werte: place_works.json „brunnen“.


static func build(root: Node3D, trough: Node3D) -> void:
	var stone := PlaceKit.mat("stone")
	var wood := PlaceKit.mat("wood_old")
	var dirt := PlaceDetail.col(Color(0.16, 0.12, 0.08), 1.0)
	# Quellfassung: gemauerter Kasten im Hang, halb offener Bretterdeckel
	var s := Node3D.new()
	s.name = "Spring"
	s.position = PlaceKit.on_ground(root, 5.0, -1.7)
	s.rotation_degrees.y = 36.0
	root.add_child(s)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(s, Vector3(0.2, 0.75, 1.0), Vector3(sx * 0.5, 0.25, 0), stone, true, Vector3(0, sx * 2.0, 0))
	for sz: float in [-1.0, 1.0]:
		BuildKit.box(s, Vector3(1.2, 0.75 if sz < 0.0 else 0.6, 0.2), Vector3(0, 0.25 if sz < 0.0 else 0.18, sz * 0.45), stone, true, Vector3(0, sz * -1.5, 0))
	BuildKit.box(s, Vector3(0.85, 0.02, 0.75), Vector3(0, 0.1, 0), PlaceDetail.col(Color(0.03, 0.035, 0.035), 0.9), false)
	for k in 3:
		BuildKit.box(s, Vector3(0.3, 0.04, 1.15), Vector3(-0.62 + k * 0.05, 0.68 + k * 0.03, -0.1), wood, false, Vector3(0, 8.0 - k * 9.0, 12.0 + k * 5.0))
	var moss := PlaceDetail.col(Color(0.14, 0.2, 0.08), 1.0)
	for k in 8:
		var a := TAU * k / 8.0 + 0.3
		BuildKit.sphere(s, 0.1, Vector3(cos(a) * 0.62, 0.42, sin(a) * 0.56), moss, Vector3(1.3, 0.35, 1.0), 6)
	# Laub und Erde darin (bis man es ausgeräumt hat)
	var fill := Node3D.new()
	fill.name = "Fill"
	s.add_child(fill)
	BuildKit.sphere(fill, 0.48, Vector3(0, 0.22, 0), dirt, Vector3(0.95, 0.42, 0.85), 10)
	PlaceDetail.litter(fill, Vector3(0, 0, 0), 0.42, 887, 34, ["leaf", "leaf", "twig"], func(x: float, z: float) -> float: return 0.42 - (x * x + z * z) * 0.6)
	# Wasser in der Fassung und im Trog
	var water := BuildKit.color_mat(Color(0.1, 0.16, 0.17, 0.82), 0.04, 0.2)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var pool := BuildKit.box(s, Vector3(0.82, 0.02, 0.72), Vector3(0, 0.36, 0), water, false)
	pool.name = "Pool"
	# Eis im Trog mit eingefrorenem Blatt, Eiszapfen am Rand (wie bisher, solange nichts läuft)
	var ice := PlaceDetail.col(Color(0.55, 0.65, 0.7), 0.08, 0.0)
	var frozen := Node3D.new()
	frozen.name = "TroughIce"
	trough.add_child(frozen)
	BuildKit.box(frozen, Vector3(1.0, 0.02, 0.35), Vector3(0, 0.38, 0), ice, false)
	BuildKit.box(frozen, Vector3(0.18, 0.012, 0.1), Vector3(0.2, 0.392, 0.05), PlaceDetail.col(Color(0.36, 0.26, 0.14), 1.0), false, Vector3(0, 30, 0))
	for k in 5:
		BuildKit.cylinder(frozen, 0.012, 0.07 + (k * 7 % 5) * 0.02, Vector3(-0.45 + k * 0.22, 0.38, 0.29), ice, false, Vector3(180, 0, 0), 0.001, 5)
	var wet := Node3D.new()
	wet.name = "TroughWater"
	trough.add_child(wet)
	BuildKit.box(wet, Vector3(1.0, 0.02, 0.35), Vector3(0, 0.385, 0), water, false).name = "Surface"
	# Holzrohr (ausgehöhlter Stamm) auf zwei Astgabeln
	var out_at := trough.position + trough.basis * Vector3(0.36, 0.72, 0.0)
	var from := s.position + s.basis * Vector3(-0.35, 0.0, 0.5) + Vector3(0, 0.45, 0)
	from.y = maxf(from.y, out_at.y + 0.14)
	var pipe := Node3D.new()
	pipe.name = "WoodPipe"
	root.add_child(pipe)
	HandKit.loft(pipe, PackedVector3Array([from, from.lerp(out_at, 0.5) + Vector3(0, -0.02, 0), out_at]), PackedVector2Array([Vector2(0.075, 0.075), Vector2(0.07, 0.07), Vector2(0.062, 0.062)]), Look.photo_mat(PlaceKit.mat("logs"), "logs", 0.7, Color(0.78, 0.7, 0.6)), 10)
	var dir := (out_at - from).normalized()
	var hole := BuildKit.cylinder(pipe, 0.034, 0.012, out_at + dir * 0.002, PlaceDetail.col(Color(0.02, 0.02, 0.02), 1.0), false, Vector3.ZERO, -1.0, 10)
	hole.basis = Basis(Quaternion(Vector3.UP, dir))
	for t: float in [0.3, 0.78]:
		var p := from.lerp(out_at, t)
		var g := PlaceKit.ground(root, p.x, p.z) - 0.1
		var side := dir.cross(Vector3.UP).normalized()
		for sx: float in [-1.0, 1.0]:
			BuildKit.beam_between(pipe, Vector3(p.x, g, p.z) + side * sx * 0.2, p + side * sx * -0.09 + Vector3(0, 0.1, 0), 0.045, wood)
	# Wasserstrahl, kleine Ringe, Plätschern
	var jet := Node3D.new()
	jet.name = "Jet"
	root.add_child(jet)
	var clear := BuildKit.color_mat(Color(0.78, 0.88, 0.92, 0.5), 0.05)
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var pts := PackedVector3Array()
	var surface := trough.position.y + 0.39
	var fwd := Vector3(dir.x, 0, dir.z).normalized()
	for k in 7:
		var t := k / 6.0
		pts.append(Vector3(out_at.x, lerpf(out_at.y - 0.02, surface, t * t), out_at.z) + fwd * 0.2 * t)
	HandKit.loft(jet, pts, PackedVector2Array([Vector2(0.026, 0.02), Vector2(0.02, 0.018), Vector2(0.018, 0.016), Vector2(0.015, 0.015), Vector2(0.014, 0.014), Vector2(0.014, 0.014), Vector2(0.02, 0.02)]), clear, 7, Vector3.RIGHT)
	var drops := CPUParticles3D.new()
	drops.name = "Drops"
	drops.amount = 12
	drops.lifetime = 0.45
	drops.position = pts[6] + Vector3(0, 0.01, 0)
	drops.direction = Vector3.UP
	drops.spread = 40.0
	drops.gravity = Vector3(0, -5.0, 0)
	drops.initial_velocity_min = 0.4
	drops.initial_velocity_max = 0.9
	var dm := SphereMesh.new()
	dm.radius = 0.006
	dm.height = 0.012
	dm.radial_segments = 5
	dm.rings = 3
	dm.material = clear
	drops.mesh = dm
	jet.add_child(drops)
	var snd := Node3D.new()
	snd.name = "SpringSound"
	snd.position = pts[6]
	root.add_child(snd)
	var loop := SoundBank.attach_loop(snd, "brook", -13.0, 16.0, 0.1)
	# zugefroren: Eiszapfen am Rohr
	var plug := Node3D.new()
	plug.name = "PipeIce"
	root.add_child(plug)
	for k in 6:
		var a := TAU * k / 6.0
		BuildKit.cylinder(plug, 0.022, 0.16 + 0.05 * (k % 3), out_at + Vector3(cos(a) * 0.035, -0.1 - 0.025 * (k % 3), sin(a) * 0.035), ice, false, Vector3(180, 0, 0), 0.002, 6)
	BuildKit.sphere(plug, 0.06, out_at, ice, Vector3(1.0, 0.9, 1.0), 8)
	var gifts := TroughGift.new()
	gifts.name = "TroughGift"
	gifts.position = Vector3(-0.22, 0.362, 0.03)
	trough.add_child(gifts)
	var work := PlaceWork.add(root, "SpringWork", "brunnen", s.position + Vector3(0, 0.05, 0), Vector3(1.3, 0.95, 1.3))
	var apply := func() -> void:
		var built := work.is_done()
		var flows := built and work.fault == ""
		fill.visible = work.step == 0
		pool.visible = work.step > 0
		pipe.visible = built
		plug.visible = built and not flows
		jet.visible = flows
		drops.emitting = flows
		wet.visible = flows
		frozen.visible = not flows
		if loop:
			loop.stream_paused = not flows
		var tap := trough.get_node_or_null("SpringWater")
		if flows and tap == null:
			var w := WaterSource.new()
			w.name = "SpringWater"
			w.label = "Quellwasser"
			w.clean = true
			w.contaminable = false
			w.solid = false
			w.anchor = Vector3(0, 0.1, 0)
			w.collider_size = Vector3(1.3, 0.75, 0.7)
			trough.add_child(w)
		elif not flows and tap:
			trough.remove_child(tap)
			tap.queue_free()
	work.changed.connect(apply)
	apply.call()


## Etwas Kleines im Wasser, das gestern nicht da war: eine Murmel, ein Knopf, ein Zahn. Kommt und geht nur ungesehen (Tageswechsel,
## Spieler weg), hat keinen Körper und keinen Text.
class TroughGift extends Node3D:
	var kinds: Array[Node3D] = []

	func _ready() -> void:
		var marble := Node3D.new()
		BuildKit.sphere(marble, 0.013, Vector3.ZERO, BuildKit.color_mat(Color(0.12, 0.35, 0.7), 0.03, 0.2), Vector3.ONE, 14)
		var button := Node3D.new()
		var bm := BuildKit.color_mat(Color(0.75, 0.12, 0.1), 0.35)
		BuildKit.cylinder(button, 0.015, 0.004, Vector3.ZERO, bm, false, Vector3(8, 0, 5), -1.0, 16)
		for k in 4:
			BuildKit.cylinder(button, 0.0018, 0.006, Vector3(0.004 if k < 2 else -0.004, 0, 0.004 if k % 2 == 0 else -0.004), BuildKit.color_mat(Color(0.05, 0.02, 0.02)), false, Vector3(8, 0, 5), -1.0, 6)
		var tooth := Node3D.new()
		var tm := BuildKit.color_mat(Color(0.93, 0.9, 0.8), 0.25)
		BuildKit.sphere(tooth, 0.007, Vector3.ZERO, tm, Vector3(1.0, 0.9, 0.8), 10)
		for sx: float in [-1.0, 1.0]:
			BuildKit.cylinder(tooth, 0.003, 0.009, Vector3(0.006, 0, sx * 0.0025), tm, false, Vector3(0, 0, -90), 0.001, 6)
		for n: Node3D in [marble, button, tooth]:
			n.visible = false
			add_child(n)
			kinds.append(n)
		TimeManager.day_changed.connect(_on_day)

	func _on_day(_day: int) -> void:
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		if pl and pl.global_position.distance_to(global_position) < 9.0 and not EventBus.sleeping:
			return
		roll(randf(), randi() % 3)

	func roll(chance: float, which: int) -> void:
		for n in kinds:
			n.visible = false
		if PlaceWork.running("brunnen") and chance < float(PlaceWork.data("brunnen").get("gift_chance", 0.1)):
			kinds[which].visible = true
