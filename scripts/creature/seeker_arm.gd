class_name SeekerArm
extends Node3D
## Ein langer Arm des Suchers, der durch Wand, Boden oder Decke ins Haus bricht (Christian 23.11.:
## „auch von der Decke oder aus dem Boden – ein wenig unberechenbar“). Er tastet nach dir; berührt die Hand dich,
## verletzt sie (nie unter SeekerConfig.min_health) und zieht sich zurück. Uhr-LED drauf oder ein Schlag = zurück.
## Wo und wann: Seeker._house_tick. Werte: data/creatures/seeker.tres (reach_*).

var normal := Vector3.UP          ## zeigt aus der Fläche ins Zimmer
var cfg: SeekerConfig
var _player: Player
var _root: Node3D                 ## Ansatz in der Fläche
var _j1: Node3D
var _hand: Node3D
var _out := 0.0
var _t := 0.0
var _lit_t := 0.0
var _leaving := false
var _hurt := false
var _rng := RandomNumberGenerator.new()
var _wobble := Vector3.ZERO
var _hand_len := 0.4
var _seg1 := SEG1                 ## Oberarmlänge (aus dem Modell)
static var _parts: Dictionary = {}
const SEG1 := 0.62
const SEG2 := 0.58
const SINK := 0.14                ## die abgeschnittene Schulter bleibt so tief in der Fläche


## Sucht eine Stelle nahe beim Spieler (Wand, Boden oder Decke) und lässt dort einen Arm herausbrechen.
## behind = möglichst hinter dem Spieler. null = keine passende Stelle gefunden.
static func spawn(scene: Node, player: Player, c: SeekerConfig, rng: RandomNumberGenerator, behind: bool) -> SeekerArm:
	var space := player.get_world_3d().direct_space_state
	var chest := player.global_position + Vector3(0, 1.1, 0)
	var back := player.camera.global_basis.z
	back.y = 0.0
	back = back.normalized()
	for attempt in 10:
		var w := c.reach_weights
		var roll := rng.randf() * (w.x + w.y + w.z)
		var kind := "wall" if roll < w.x else ("floor" if roll < w.x + w.y else "ceiling")
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0.0, sin(a))
		if behind and back.length() > 0.1:
			dir = back.rotated(Vector3.UP, rng.randf_range(-0.9, 0.9))
		var from := chest
		var to := chest + dir * 4.0
		if kind != "wall":
			var r := rng.randf_range(1.1, 2.3)
			from = chest + dir * r
			to = from + Vector3(0, -3.0 if kind == "floor" else 3.0, 0)
			# der Startpunkt muss frei vom Spieler aus erreichbar sein (nicht hinter einer Wand)
			if not Stealth.line_clear(player.get_world_3d(), chest, from, [player.get_rid()]):
				continue
		var q := PhysicsRayQueryParameters3D.create(from, to)
		q.exclude = [player.get_rid()]
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var p: Vector3 = hit["position"]
		var n: Vector3 = hit["normal"]
		var col := hit["collider"] as Node
		if col and col.is_in_group("see_through"):
			continue   # nicht durch Glas
		if kind == "wall" and (absf(n.y) > 0.35 or p.distance_to(chest) < 0.9):
			continue
		if kind == "floor" and n.y < 0.7:
			continue
		if kind == "ceiling" and n.y > -0.7:
			continue
		if not Cabin.is_inside(p + n * 0.3):
			continue
		var arm := SeekerArm.new()
		arm.normal = n.normalized()
		arm.cfg = c
		scene.add_child(arm)
		arm.global_position = p
		EventBus.fear_spike.emit(0.75)
		return arm
	return null


func _ready() -> void:
	add_to_group("seeker_arm")
	_rng.randomize()
	_wobble = Vector3(_rng.randf() * 10.0, _rng.randf() * 10.0, _rng.randf() * 10.0)
	_player = get_tree().get_first_node_in_group("player") as Player
	# Ausrichtung: lokales +y = aus der Fläche heraus
	var y := normal
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	basis = Basis(x, y, x.cross(y).normalized())
	var hole := BuildKit.color_mat(Color(0.02, 0.015, 0.015), 1.0)
	# Loch mit splittrigem Rand
	var disc := BuildKit.cylinder(self, 0.16, 0.012, Vector3(0, 0.004, 0), hole, false, Vector3.ZERO, -1.0, 9)
	disc.name = "Hole"
	for k in 7:
		var aa := k * TAU / 7.0 + _rng.randf() * 0.3
		BuildKit.box(self, Vector3(0.025, 0.012, _rng.randf_range(0.08, 0.16)), Vector3(cos(aa) * 0.17, 0.008, sin(aa) * 0.17),
				BuildKit.tex_mat("planks_h", 0.6, Color(0.6, 0.5, 0.42)), false, Vector3(_rng.randf_range(-25, 25), -rad_to_deg(aa) + 90.0, 0))
	# Christian 09.12.: Arm und Hand aus dem echten Sucher-Modell (rechter Arm, aus dem Körper herausgelöst)
	var parts := arm_parts()
	_root = Node3D.new()
	add_child(_root)
	_j1 = Node3D.new()
	_j1.position = Vector3(0, SEG1, 0)
	_root.add_child(_j1)
	_hand = Node3D.new()
	_hand.position = Vector3(0, SEG2, 0)
	_j1.add_child(_hand)
	if parts.is_empty():
		return
	# ein Maßstab für alle Teile: Unterarm = SEG2, die übrigen Längen wie am Modell
	var k_lo: float = SEG2 / float(parts["len_fore"])
	var k_up := k_lo
	_seg1 = float(parts["len_up"]) * k_lo
	_j1.position.y = _seg1
	var mat := Seeker.skin_material(cfg.skin_tile_m / k_lo)
	for pair in [[_root, "upper", k_up], [_j1, "fore", k_lo], [_hand, "hand", k_lo]]:
		var mi := MeshInstance3D.new()
		mi.mesh = parts[pair[1]]
		mi.material_override = mat
		mi.scale = Vector3.ONE * float(pair[2])
		(pair[0] as Node3D).add_child(mi)
	_hand_len = float(parts["len_hand"]) * k_lo
	_root.position = Vector3(0, -(_seg1 + SEG2 + _hand_len + 0.3), 0)   # steckt noch in der Fläche
	# Treffer mit Axt/Faust: Bereich um die Hand
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.25
	cs.shape = sh
	area.add_child(cs)
	_hand.add_child(area)
	Fx.burst(get_parent(), global_position + normal * 0.05, "wood", normal, 1.2)
	SoundBank.play_at(get_parent(), "wood_crack", global_position, 0.0, 0.85)
	# der Arm kommt durch die Wand, dann streckt er sich (Soundpack 20.12.)
	if not SoundBank.play_rec(get_parent(), "seeker_wall_pass", global_position, 0.0, 28.0):
		SoundBank.play_rec(get_parent(), "seeker_chitter", global_position, -6.0, 18.0)
	get_tree().create_timer(1.1).timeout.connect(func() -> void:
		if is_inside_tree():
			SoundBank.play_rec(get_parent(), "seeker_arm_reach", hand_position(), -2.0, 22.0))
	EventBus.screen_shake.emit(0.12)


## Wo die Hand gerade ist (Spitze der Finger ungefähr).
func hand_position() -> Vector3:
	return _hand.global_position + _hand.global_basis.y * _hand_len * 0.6


func _process(delta: float) -> void:
	_t += delta
	if _leaving:
		_out = maxf(_out - delta * 2.4, 0.0)
	else:
		_out = minf(_out + delta * 1.1, 1.0)
	var e := smoothstep(0.0, 1.0, _out)
	_root.position = Vector3(0, -SINK - (_seg1 + SEG2 + _hand_len + 0.3) * (1.0 - e), 0)
	if _leaving and _out <= 0.0:
		_leave_hole()
		queue_free()
		return
	if _player == null or not is_instance_valid(_player):
		return
	# zum Spieler tasten: Oberarm zielt grob hin, Unterarm und Hand schlängeln und greifen
	var target := _player.global_position + Vector3(0, 1.0, 0)
	var local_t := global_basis.inverse() * (target - global_position)
	var aim := local_t.normalized() if local_t.length() > 0.01 else Vector3.UP
	aim = Vector3.UP.lerp(aim, 0.75 * e).normalized()
	var wav := Vector3(sin(_t * 1.7 + _wobble.x), 0.0, sin(_t * 1.3 + _wobble.z)) * 0.18
	_root.basis = Basis(Quaternion(Vector3.UP, (aim + wav).normalized()))
	var in_root := (_root.global_basis.inverse() * (target - _j1.global_position)).normalized()
	_j1.basis = Basis(Quaternion(Vector3.UP, Vector3.UP.lerp(in_root, 0.7 * e).normalized() + Vector3(sin(_t * 2.3 + _wobble.y), 0, cos(_t * 1.9)) * 0.15).normalized())
	_hand.rotation = Vector3(sin(_t * 3.1) * 0.35 - 0.2, sin(_t * 2.2) * 0.3, sin(_t * 2.7) * 0.25)
	if _leaving:
		return
	if _t > cfg.reach_time:
		retreat()
		return
	# Uhr-LED auf die Hand: zuckt zurück
	if _player.light_shining() and not _player.hands.screen_mode:
		var to := hand_position() - _player.camera.global_position
		if to.length() < 9.0 and (-_player.camera.global_basis.z).dot(to.normalized()) > 0.93:
			_lit_t += delta
			if _lit_t >= cfg.reach_led_time:
				CreatureSounds.play(get_parent(), "recoil", hand_position(), -4.0, 1.3)
				retreat()
				return
	# Berührung: verletzt und zieht sich zurück
	if not _hurt and e > 0.7:
		var hp := hand_position()
		var d := minf(hp.distance_to(_player.global_position + Vector3(0, 1.0, 0)), hp.distance_to(_player.camera.global_position))
		if d < 0.5 and not _player.is_hidden():
			_hurt = true
			Seeker.hurt_player(_player, cfg.reach_damage, hp, "seeker_arm")
			EventBus.screen_shake.emit(0.4)
			SoundBank.play_rec(get_parent(), "seeker_chitter", hp, 0.0, 20.0)
			retreat()


## Oberarm, Unterarm und Hand aus dem Sucher-Modell herauslösen (einmal, dann gemerkt). Jedes Teil beginnt am
## Gelenk im Ursprung und zeigt nach +y (Maßstab der Modelldatei); Längen len_up / len_fore / len_hand.
static func arm_parts() -> Dictionary:
	if not _parts.is_empty():
		return _parts
	var sc := load(Seeker.MODEL_PATH) as PackedScene
	if sc == null:
		return {}
	var inst := sc.instantiate()
	var mis := inst.find_children("*", "MeshInstance3D", true, false)
	if mis.is_empty():
		inst.free()
		return {}
	var mi := mis[0] as MeshInstance3D
	var skel := mi.get_node_or_null(mi.skeleton) as Skeleton3D
	var skin := mi.skin
	var arr := mi.mesh.surface_get_arrays(0)
	# Gelenke (Ruhehaltung im Raum des Netzes) und welche Bindungen zu welchem Teil gehören
	var bind := {}
	for b in skin.get_bind_count():
		var nm := String(skin.get_bind_name(b))
		if nm == "" and skel:
			nm = skel.get_bone_name(skin.get_bind_bone(b))
		bind[nm] = b
	var pos := func(n: String) -> Vector3:
		return skin.get_bind_pose(int(bind[n])).affine_inverse().origin
	var sh: Vector3 = pos.call("mixamorigRightArm")
	var el: Vector3 = pos.call("mixamorigRightForeArm")
	var wr: Vector3 = pos.call("mixamorigRightHand")
	var groups := {"upper": [int(bind["mixamorigRightArm"])], "fore": [int(bind["mixamorigRightForeArm"])], "hand": [int(bind["mixamorigRightHand"])]}
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var per := bones.size() / verts.size()
	# Hand-Ende: weitester Handpunkt entlang der Handrichtung
	var hand_dir := (wr - el).normalized()
	var hand_len := 0.0
	var own := PackedInt32Array()
	own.resize(verts.size())
	for v in verts.size():
		# stärkstes der drei Armgelenke – sofern der Punkt überhaupt überwiegend zum Arm gehört
		var best := -1
		var best_w := 0.0
		var total := 0.0
		for g: String in groups:
			var w := 0.0
			for k in per:
				if (groups[g] as Array).has(bones[v * per + k]):
					w += weights[v * per + k]
			total += w
			if w > best_w:
				best_w = w
				best = ["upper", "fore", "hand"].find(g)
		if total < 0.5:
			best = -1
		own[v] = best
		if best == 2:
			hand_len = maxf(hand_len, (verts[v] - wr).dot(hand_dir))
	var out := {"len_up": sh.distance_to(el), "len_fore": el.distance_to(wr), "len_hand": hand_len}
	var specs := [["upper", sh, el], ["fore", el, wr], ["hand", wr, wr + hand_dir]]
	for gi in 3:
		var origin: Vector3 = specs[gi][1]
		var y: Vector3 = (Vector3(specs[gi][2]) - origin).normalized()
		var z := (Vector3.BACK - y * y.dot(Vector3.BACK)).normalized()
		var bas := Basis(y.cross(z), y, z).inverse()   # Teil-Richtung → +y, Körper-Vorderseite → +z
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var remap := {}
		var n_out := 0
		for t in range(0, idx.size(), 3):
			# Dreieck gehört dem Teil, wenn eine seiner Ecken dazugehört
			# (eine Ecke genügt: die Teile überlappen am Gelenk ein wenig, so bleibt beim Abwinkeln keine Lücke)
			var c := int(own[idx[t]] == gi) + int(own[idx[t + 1]] == gi) + int(own[idx[t + 2]] == gi)
			if c < 1 or (gi == 0 and c < 2 and (own[idx[t]] < 0 or own[idx[t + 1]] < 0 or own[idx[t + 2]] < 0)):
				continue
			for q in 3:
				var v := idx[t + q]
				if not remap.has(v):
					remap[v] = n_out
					n_out += 1
					st.set_normal(bas * norms[v])
					if not cols.is_empty():
						st.set_color(cols[v])
					st.add_vertex(bas * (verts[v] - origin))
				st.add_index(int(remap[v]))
		out[specs[gi][0]] = st.commit()
	inst.free()
	_parts = out
	return _parts


## Axt oder Faust: die Hand zuckt zurück.
func on_melee_hit(_kind: String) -> void:
	CreatureSounds.play(get_parent(), "recoil", hand_position(), 0.0, 1.2)
	retreat()


func retreat() -> void:
	Bestiary.note("seeker_arm_repelled")
	if _leaving:
		return
	_leaving = true
	SoundBank.play_at(get_parent(), "scratch", global_position, -6.0, 0.8)


## Zurück bleibt eine Weile ein dunkles, splittriges Loch.
func _leave_hole() -> void:
	var h := Node3D.new()
	h.name = "SeekerHole"
	get_parent().add_child(h)
	h.global_transform = global_transform
	for c in get_children():
		if c != _root and c is MeshInstance3D:
			c.reparent(h)
	h.create_tween().tween_interval(90.0).finished.connect(h.queue_free)
