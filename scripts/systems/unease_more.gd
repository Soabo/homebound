class_name UneaseMore
extends RefCounted
## Noch viel mehr Dinge, die nicht sein können (Christian 18.12.2026: „Schier die Masse soll ihn immer wieder erneut zum
## Staunen bringen … nicht das Gefühl, dass man irgendwann alles kennt“). Gehört zu `Unease` (gleiche Regeln: kein Kommentar,
## kein fester Körper, entsteht und verschwindet ungesehen). Jede Art würfelt Anzahl, Größe und Anordnung neu, damit auch
## eine Wiederholung anders aussieht. Eintragen: hier bauen + Zeile in data/threat/unease.json („kinds“).

const THINGS := ["forest_chair", "forest_table", "upside_tree", "stone_tower", "stone_ring", "hanging_coats", "bike_in_tree",
	"ground_shadow", "scarecrows", "crt_forest", "door_row", "stairs_nowhere", "lit_window", "lantern_row", "snow_up",
	"hanging_stones", "stick_signs", "antler_ring", "candle_ring", "log_arrow", "deer_line", "bird_ring", "second_moon",
	"bench_coat", "music_box_stump", "chair_stack", "candle_table", "wet_prints", "pane_hand", "toy_blocks", "ceiling_chair",
	"corner_chair", "kids_shoes", "rock_on_table", "many_teddies", "second_opel", "marterl_lost",
	"wendt_wrong", "stefanie_far", "suit_watch", "gift_lost", "wolpertinger", "fir_balls", "door_sign", "clock_back", "door_light", "wall_shadow", "palm_inside"]
const SOUNDS := ["chop_far", "hammer_far", "twig_circle", "knock_below", "owl_day", "bell_thirteen", "glass_far", "crow_burst",
	"roof_walk", "deer_bark_close", "child_far", "carol_far"]


static func make(u: Unease, kind: String) -> Dictionary:
	match kind:
		"forest_chair": return _forest_chair(u)
		"forest_table": return _forest_table(u)
		"upside_tree": return _model_thing(u, "broken_tree", 30.0, 60.0, "upside")
		"stone_tower": return _stone_tower(u)
		"stone_ring": return _stone_ring(u)
		"hanging_coats": return _hanging(u, "coats")
		"hanging_stones": return _hanging(u, "stones")
		"stick_signs": return _hanging(u, "sticks")
		"bike_in_tree": return _model_thing(u, "bicycle", 22.0, 45.0, "high")
		"ground_shadow": return _ground_shadow(u)
		"door_sign": return _door_sign(u)
		"scarecrows": return _scarecrows(u)
		"crt_forest": return _crt_forest(u)
		"door_row": return _door_row(u)
		"stairs_nowhere": return _stairs(u)
		"lit_window": return _lit_window(u)
		"lantern_row": return _lantern_row(u)
		"snow_up": return _snow_up(u)
		"antler_ring": return _ring_of(u, "antler")
		"candle_ring": return _ring_of(u, "candle")
		"many_teddies": return _ring_of(u, "teddy")
		"log_arrow": return _log_arrow(u)
		"deer_line": return _deer_line(u)
		"bird_ring": return _bird_ring(u)
		"second_moon": return _second_moon(u)
		"bench_coat": return _bench(u)
		"music_box_stump": return _music_box(u)
		"chair_stack": return _chair_stack(u)
		"candle_table": return _candle_table(u)
		"wet_prints": return _wet_prints(u)
		"pane_hand": return _pane_hand(u)
		"clock_back": return _clock_back(u)
		"door_light": return _door_light(u)
		"wall_shadow": return _wall_shadow(u)
		"palm_inside": return _palm_inside(u)
		"toy_blocks": return _floor_thing(u, "blocks")
		"corner_chair": return _floor_thing(u, "chair")
		"kids_shoes": return _floor_thing(u, "shoes")
		"ceiling_chair": return _ceiling_chair(u)
		"rock_on_table": return _rock_on_table(u)
		"second_opel": return _second_opel(u)
		"wendt_wrong":
			# Wendt steht zwischen den Stämmen, den Rücken zu einem – und sieht einen trotzdem an (Christian 20.12.)
			var wd := _model_thing(u, "person_wendt", 28.0, 55.0, "")
			if not wd.is_empty():
				var wn := wd["node"] as Node3D
				wn.rotation.y = _face_player(u, wn.global_position) + PI
				Unease.disfigure(wn, float(VehicleModel.cfg("person_wendt").get("neck", 0.66)), u._rng.randf_range(2.5, 3.1) * (1.0 if u._rng.randf() < 0.5 else -1.0))
			return wd
		"stefanie_far":
			# Stefanie, weit weg am Waldrand, abgewandt
			var sd := _model_thing(u, "person_stefanie", 38.0, 62.0, "")
			if not sd.is_empty():
				(sd["node"] as Node3D).rotation.y = _face_player(u, (sd["node"] as Node3D).global_position) + PI + u._rng.randf_range(-0.4, 0.4)
			return sd
		"suit_watch":
			# ein Mann im Schutzanzug steht im Wald und schaut her
			var zd := _model_thing(u, "person_suit", 30.0, 55.0, "")
			if not zd.is_empty():
				(zd["node"] as Node3D).rotation.y = _face_player(u, (zd["node"] as Node3D).global_position)
			return zd
		"gift_lost":
			# ein eingepacktes Geschenk liegt im Wald
			return _model_thing(u, ["gift_red", "gift_blue", "gift_yellow", "gift_green", "gift_purple"][u._rng.randi() % 5], 9.0, 22.0, "")
		"wolpertinger": return _wolpertinger(u)
		"fir_balls":
			# ein geschmücktes Bäumchen, wo eben noch keins war – oft nur mit schwarzen Kugeln (Christian 23.12.)
			var fp := u.spot_outside(13.0, 32.0)
			if fp == Vector3.INF:
				return {}
			var ft := WildXmas.build(u._scene(), u._rng.randf() < 0.45, u._rng.randi(), u._rng.randf_range(1.4, 2.2))
			var fy := ft.rotation.y
			ft.get_parent().remove_child(ft)
			u._place(ft, fp, true)
			ft.rotation.y = fy
			return _thing(ft, fp + Vector3(0, 0.9, 0), u, 5.0, 40.0, 3.5)
		"marterl_lost":
			# ein Marterl, wo keins hingehört: mitten im Wald, schaut zu einem her (Christian 20.12.)
			var md := _model_thing(u, "marterl_%d" % u._rng.randi_range(1, 3), 16.0, 38.0, "")
			if not md.is_empty():
				(md["node"] as Node3D).rotation.y = _face_player(u, (md["node"] as Node3D).global_position)
			return md
	return {}


## Töne: true = ausgelöst.
static func sound(u: Unease, kind: String) -> bool:
	var pl := u._player()
	var pp := pl.global_position
	var inside := Cabin.is_inside(pp) or Shed.is_inside(pp)
	var a := u._rng.randf() * TAU
	var far := pp + Vector3(cos(a), 1.2, sin(a)) * u._rng.randf_range(55.0, 95.0)
	match kind:
		"chop_far":
			# jemand hackt Holz, weit im Wald – und hört mitten im Schlag auf
			if inside or TimeManager.is_night():
				return false
			_seq(u, "chop", far, u._rng.randi_range(5, 11), u._rng.randf_range(1.0, 1.4), 6.0, 40.0)
		"hammer_far":
			if TimeManager.is_night():
				return false
			# es hämmert – im eigenen Schuppen, wenn man draußen unterwegs ist
			var at := Vector3(14.0, 1.4, 6.5) if not inside and Vector2(pp.x - 14.0, pp.z - 6.5).length() > 18.0 else far
			_seq(u, "hammer", at, u._rng.randi_range(3, 7), u._rng.randf_range(0.5, 0.8), 6.0, 30.0)
		"twig_circle":
			if inside:
				return false
			# Zweige knacken reihum, einmal um einen herum
			var r := u._rng.randf_range(9.0, 15.0)
			var n := u._rng.randi_range(5, 8)
			var dir := 1.0 if u._rng.randf() < 0.5 else -1.0
			for i in n:
				var ang := a + dir * TAU * float(i) / float(n)
				_later(u, float(i) * u._rng.randf_range(0.7, 1.1), "twig", pp + Vector3(cos(ang) * r, 0.3, sin(ang) * r), 2.0, 12.0)
		"knock_below":
			# dreimal, von unter den Füßen
			for i in 3:
				_later(u, float(i) * 0.45, "knock", pp + Vector3(0, -1.6, 0), 3.0, 6.0)
		"owl_day":
			if inside or TimeManager.is_night():
				return false
			SoundBank.play_at(u._scene(), ["owl", "owl_boreal", "owl_kuwitt"][u._rng.randi() % 3], pp + Vector3(cos(a) * 14.0, 7.0, sin(a) * 14.0), 2.0, 1.0, 16.0)
		"bell_thirteen":
			if inside:
				return false
			_seq(u, "church_bell", far + Vector3(cos(a), 0, sin(a)) * 120.0, 13, 2.4, 4.0, 160.0)
		"glass_far":
			if inside:
				return false
			SoundBank.play_at(u._scene(), "glass_break", far, 6.0, 0.9, 40.0)
		"crow_burst":
			if inside or TimeManager.is_night():
				return false
			# viele Krähen auf einmal, dicht über einem – am Himmel ist keine
			for i in u._rng.randi_range(5, 9):
				_later(u, u._rng.randf_range(0.0, 1.6), "crow", pp + Vector3(u._rng.randf_range(-6, 6), u._rng.randf_range(6, 10), u._rng.randf_range(-6, 6)), 3.0, 14.0)
		"roof_walk":
			if not Cabin.is_inside(pp) or TimeManager.is_night():
				return false
			# am helllichten Tag geht jemand übers Dach
			for i in u._rng.randi_range(3, 6):
				_later(u, float(i) * 0.7, "roof_steps", Vector3(-4.0 + float(i) * 1.6, Cabin.WALL_TOP + 1.2, 0.0), 2.0, 10.0)
		"carol_far":
			# Advent (Christian 20.12.): nachts singt jemand weit weg im Wald Weihnachtslieder, wo kein Dorf ist
			if not Xmas.carol_time() or not TimeManager.is_night():
				return false
			var cp := pp + Vector3(cos(a), 0.0, sin(a)) * u._rng.randf_range(70.0, 120.0)
			cp.y = Terrain.height_at(cp.x, cp.z) + 1.4
			SoundBank.play_at(u._scene(), "carol_far", cp, 4.0 if not inside else 8.0, 1.0, 28.0)
		"child_far":
			# Kinderlachen, weit weg zwischen den Bäumen (Christian 18.12.: „bau beides ein“) – ohne Text, ohne Gedanken
			if inside or TimeManager.is_night():
				return false
			var kid := pp + Vector3(cos(a), 0.0, sin(a)) * u._rng.randf_range(38.0, 70.0)
			kid.y = Terrain.height_at(kid.x, kid.z) + 1.1
			CreatureSounds.play(u._scene(), "child", kid, -2.0, u._rng.randf_range(0.95, 1.05), 110.0)
			if u._rng.randf() < 0.4:
				var second := kid + Vector3(u._rng.randf_range(-6, 6), 0, u._rng.randf_range(-6, 6))
				u.get_tree().create_timer(u._rng.randf_range(1.5, 4.0)).timeout.connect(func() -> void:
					if is_instance_valid(u) and u._scene() != null:
						CreatureSounds.play(u._scene(), "child", second, -3.0, 1.08, 110.0))
		"deer_bark_close":
			if inside:
				return false
			SoundBank.play_at(u._scene(), "deer_bark", pp + Vector3(cos(a) * 5.0, 1.0, sin(a) * 5.0), 3.0, 0.8, 10.0)
		_:
			return false
	return true


static func _later(u: Unease, delay: float, id: String, pos: Vector3, db: float, unit: float) -> void:
	if delay <= 0.01:
		SoundBank.play_at(u._scene(), id, pos, db, u._rng.randf_range(0.9, 1.05), unit)
		return
	var pitch := u._rng.randf_range(0.9, 1.05)
	u.get_tree().create_timer(delay).timeout.connect(func() -> void:
		if is_instance_valid(u) and u._scene() != null:
			SoundBank.play_at(u._scene(), id, pos, db, pitch, unit))


static func _seq(u: Unease, id: String, pos: Vector3, count: int, gap: float, db: float, unit: float) -> void:
	for i in count:
		_later(u, float(i) * gap, id, pos, db, unit)


# --- Hilfen ------------------------------------------------------------------------------------

static func _thing(n: Node3D, point: Vector3, u: Unease, lmin: float, lmax: float, near: float = 3.0) -> Dictionary:
	return {"node": n, "point": point, "linger": u._rng.randf_range(lmin, lmax), "near": near}


static func _face_player(u: Unease, p: Vector3) -> float:
	var to := u.player_pos() - p
	return atan2(to.x, to.z)


static func _g(x: float, z: float) -> float:
	return Terrain.height_at(x, z)


## Punkte eines Kreises auf dem Gelände (lokal zum Mittelpunkt c).
static func _ring_points(c: Vector3, r: float, n: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in n:
		var a := TAU * float(i) / float(n)
		var x := c.x + cos(a) * r
		var z := c.z + sin(a) * r
		out.append(Vector3(cos(a) * r, _g(x, z) - c.y, sin(a) * r))
	return out


static func _unshaded(c: Color, glow: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = glow
	else:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if c.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Modelle ohne Maßangabe (Spieluhr, Teddy, Totholz) auf eine Höhe bringen.
static func _fit(holder: Node3D, id: String, height: float) -> float:
	var sz := VehicleModel.size(id)
	var k := height / maxf(sz.y, 0.001)
	holder.scale = Vector3.ONE * k
	return k


static func _no_shadow(n: Node) -> void:
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- Draußen: Möbel und Dinge, die nicht in den Wald gehören ----------------------------------------------

## Ein Küchenstuhl steht allein im Wald, dem Spieler zugewandt. Manchmal sind es zwei, einander gegenüber.
static func _forest_chair(u: Unease) -> Dictionary:
	var p := u.spot_outside(24.0, 50.0)
	if p == Vector3.INF:
		return {}
	var n := Node3D.new()
	n.name = "DoubtForestChair"
	if u._rng.randf() < 0.35:
		PlaceDetail.chair(n, Vector3(0, 0, -0.7), 180.0)
		PlaceDetail.chair(n, Vector3(0, 0, 0.7), 0.0)
	else:
		PlaceDetail.chair(n, Vector3.ZERO, 180.0, "furn", u._rng.randf() < 0.2)
	u._place(n, p, true)
	n.rotation.y = _face_player(u, p)
	return _thing(n, p + Vector3(0, 0.6, 0), u, 3.0, 25.0, 2.5)


## Ein gedeckter Tisch mit brennender Kerze mitten im Wald.
static func _forest_table(u: Unease) -> Dictionary:
	var p := u.spot_outside(26.0, 52.0)
	if p == Vector3.INF:
		return {}
	var n := Node3D.new()
	n.name = "DoubtForestTable"
	PlaceDetail.table(n, Vector3.ZERO, Vector3(1.3, 0.77, 0.8))
	var plate := BuildKit.color_mat(Color(0.86, 0.82, 0.74), 1.0)
	var seats := u._rng.randi_range(1, 4)
	var spots := [Vector3(-0.35, 0.775, 0.2), Vector3(0.35, 0.775, 0.2), Vector3(-0.35, 0.775, -0.2), Vector3(0.35, 0.775, -0.2)]
	for i in seats:
		var s: Vector3 = spots[i]
		BuildKit.cylinder(n, 0.1, 0.014, s, plate, false, Vector3.ZERO, -1.0, 12)
		PlaceDetail.chair(n, Vector3(s.x, 0, 0.75 if s.z > 0.0 else -0.75), 0.0 if s.z > 0.0 else 180.0)
	PlaceDetail.candle(n, Vector3(0, 0.77, 0), 0.18, true, false)
	for c in n.find_children("*", "CollisionObject3D", true, false):
		c.queue_free()
	u._place(n, p, true)
	n.rotation.y = u._rng.randf() * TAU
	return _thing(n, p + Vector3(0, 0.8, 0), u, 4.0, 28.0, 3.0)


## Ein Modell an einem Ort, wo es nicht sein kann: kopfüber stehender Baum, Fahrrad hoch im Geäst.
static func _model_thing(u: Unease, id: String, dmin: float, dmax: float, how: String) -> Dictionary:
	var p := u.spot_outside(dmin, dmax)
	if p == Vector3.INF:
		return {}
	var n := Node3D.new()
	n.name = "Doubt_" + id
	var holder := Node3D.new()
	n.add_child(holder)
	if VehicleModel.build(holder, id, true) == null:
		n.free()
		return {}
	var sz := VehicleModel.size(id)
	var at := p
	match how:
		"upside":
			# Wurzeln in der Luft, Krone im Boden
			var th := u._rng.randf_range(3.5, 6.5)
			_fit(holder, id, th)
			holder.rotation.x = PI
			holder.position.y = th * 0.97
			sz = Vector3(sz.x, th, sz.z)
		"high":
			at = p + Vector3(0, u._rng.randf_range(4.5, 7.5), 0)
			holder.rotation = Vector3(u._rng.randf_range(-0.6, 0.6), u._rng.randf() * TAU, u._rng.randf_range(0.4, 1.3))
			# nur unter Bäumen – sonst hinge es am Himmel
			if Stealth.canopy(p) < 0.3:
				n.free()
				return {}
	u._place(n, at, true)
	n.rotation.y = u._rng.randf() * TAU
	return _thing(n, at + Vector3(0, 1.5 if how == "upside" else 0.0, 0), u, 4.0, 30.0, 3.5)


## Steine, unmöglich hoch und schief aufeinandergestapelt.
static func _stone_tower(u: Unease) -> Dictionary:
	var p := u.spot_outside(20.0, 46.0)
	if p == Vector3.INF:
		return {}
	var n := Node3D.new()
	n.name = "DoubtStoneTower"
	var y := 0.0
	var count := u._rng.randi_range(5, 11)
	var lean := Vector3(u._rng.randf_range(-0.06, 0.06), 0, u._rng.randf_range(-0.06, 0.06))
	for i in count:
		var s := lerpf(0.34, 0.1, float(i) / float(count)) * u._rng.randf_range(0.85, 1.2)
		# manchmal liegt der größte Stein ganz oben
		if i == count - 1 and u._rng.randf() < 0.4:
			s = 0.42
		var mi := MeshInstance3D.new()
		mi.mesh = PropMeshes.pebble_mesh()   # Christians Steinchen (22.12.)
		mi.scale = Vector3(s, s * 0.67, s)
		y += s * 0.44
		mi.position = Vector3(lean.x * float(i) * float(i) * 0.15, y, lean.z * float(i) * float(i) * 0.15)
		mi.rotation.y = u._rng.randf() * TAU
		y += s * 0.44
		n.add_child(mi)
	u._place(n, p, true)
	return _thing(n, p + Vector3(0, y * 0.6, 0), u, 4.0, 30.0, 2.0)


## Ein Kranz kleiner Steine schwebt in Hüfthöhe und dreht sich langsam.
static func _stone_ring(u: Unease) -> Dictionary:
	var p := u.spot_outside(20.0, 44.0)
	if p == Vector3.INF:
		return {}
	var n := Node3D.new()
	n.name = "DoubtStoneRing"
	var count := u._rng.randi_range(7, 16)
	var r := u._rng.randf_range(0.9, 2.2)
	for i in count:
		var a := TAU * float(i) / float(count)
		var mi := MeshInstance3D.new()
		mi.mesh = PropMeshes.pebble_mesh()
		var s := u._rng.randf_range(0.07, 0.16)
		mi.scale = Vector3(s, s, s)
		mi.rotation = Vector3(u._rng.randf() * TAU, u._rng.randf() * TAU, 0)
		mi.position = Vector3(cos(a) * r, u._rng.randf_range(-0.05, 0.05), sin(a) * r)
		n.add_child(mi)
	var at := p + Vector3(0, u._rng.randf_range(0.9, 1.6), 0)
	u._place(n, at, true)
	var speed := u._rng.randf_range(0.15, 0.5) * (1.0 if u._rng.randf() < 0.5 else -1.0)
	var t := _thing(n, at, u, 4.0, 26.0, r + 1.2)
	t["tick"] = func(tt: Dictionary, _seen: bool, dt: float) -> void:
		(tt["node"] as Node3D).rotation.y += speed * dt
	return t


## Etwas hängt an langen Fäden von den Ästen: Jacken in einer Reihe, Steine, Bündel aus Zweigen.
static func _hanging(u: Unease, what: String) -> Dictionary:
	var p := u.spot_outside(18.0, 42.0)
	if p == Vector3.INF or Stealth.canopy(p) < 0.3:
		return {}
	var n := Node3D.new()
	n.name = "DoubtHanging_" + what
	var cord := BuildKit.color_mat(Color(0.12, 0.1, 0.08), 1.0)
	var bark := PlaceKit.mat("wood_old")
	var count := u._rng.randi_range(3, 6) if what == "coats" else u._rng.randi_range(5, 13)
	var row := what == "coats" or u._rng.randf() < 0.3
	var top := 7.5
	for i in count:
		var off := Vector3((float(i) - float(count - 1) * 0.5) * 1.1, 0, u._rng.randf_range(-0.2, 0.2)) if row \
			else Vector3(u._rng.randf_range(-3.5, 3.5), 0, u._rng.randf_range(-3.5, 3.5))
		var gy := _g(p.x + off.x, p.z + off.z) - p.y
		var h := gy + (u._rng.randf_range(1.9, 2.3) if what == "coats" else u._rng.randf_range(1.2, 2.6))
		BuildKit.box(n, Vector3(0.006, top - h, 0.006), off + Vector3(0, (top + h) * 0.5, 0), cord, false)
		match what:
			"coats":
				var holder := Node3D.new()
				holder.position = off + Vector3(0, h - 0.75, 0)
				holder.rotation.y = u._rng.randf_range(-0.4, 0.4)
				n.add_child(holder)
				if VehicleModel.build(holder, "anorak", true) == null:
					n.free()
					return {}
			"stones":
				var mi := MeshInstance3D.new()
				mi.mesh = PropMeshes.pebble_mesh()
				var s := u._rng.randf_range(0.06, 0.14)
				mi.scale = Vector3(s, s, s)
				mi.position = off + Vector3(0, h - s * 0.6, 0)
				n.add_child(mi)
			"sticks":
				# Dreieck oder Kreuz aus Zweigen
				var sign_n := Node3D.new()
				sign_n.position = off + Vector3(0, h - 0.2, 0)
				sign_n.rotation.y = u._rng.randf() * TAU
				n.add_child(sign_n)
				var l := u._rng.randf_range(0.28, 0.5)
				if u._rng.randf() < 0.5:
					for k in 3:
						var a := TAU * float(k) / 3.0 + PI * 0.5
						var b := TAU * float(k + 1) / 3.0 + PI * 0.5
						BuildKit.beam_between(sign_n, Vector3(cos(a), sin(a), 0) * l * 0.58, Vector3(cos(b), sin(b), 0) * l * 0.58, 0.014, bark)
				else:
					BuildKit.beam_between(sign_n, Vector3(0, -l * 0.6, 0), Vector3(0, l * 0.4, 0), 0.014, bark)
					BuildKit.beam_between(sign_n, Vector3(-l * 0.35, 0.05, 0), Vector3(l * 0.35, 0.05, 0), 0.014, bark)
					BuildKit.beam_between(sign_n, Vector3(-l * 0.3, -l * 0.6, 0), Vector3(0, -l * 0.15, 0), 0.012, bark)
					BuildKit.beam_between(sign_n, Vector3(l * 0.3, -l * 0.6, 0), Vector3(0, -l * 0.15, 0), 0.012, bark)
	u._place(n, p, true)
	n.rotation.y = _face_player(u, p) + PI * 0.5 if row else u._rng.randf() * TAU
	return _thing(n, p + Vector3(0, 1.8, 0), u, 4.0, 30.0, 2.5)


## Über der Haustür steht etwas anderes als sonst (Christian 27.12.): falsche Kreide oder ein anderes Zeichen, manchmal beides.
## Wer es ansieht, liest denselben Satz wie immer – die Spielfigur merkt nichts.
const DOOR_CHALK := ["20 * C + M + B * 62", "20 * S + L + B * 26", "19 * C + M + B * 83", "20 * C + M + * 26", "20 * B + E + N * 26", "20 * C + C + C * 26",
	"02 * C + M + B * 62", "20 * C + M + B * 27", "20 * W + 1 + 7 * 26", "20 * K + O + M * 26", "", "20 + + + + + 26"]
const DOOR_MARKS := ["flip", "six", "seven", "ring", "eye", "none", "spiral", "tally"]


static func _door_sign(u: Unease) -> Dictionary:
	var cab: Node3D = null
	for c in u._scene().get_children():
		if c is Cabin:
			cab = c
	var sign_n := (cab.get_node_or_null("Drudenfuss") if cab else null) as Node3D
	if sign_n == null or sign_n.has_meta("doubt"):
		return {}
	var at := sign_n.global_position
	if u.sees(at) or at.distance_to(u.player_pos()) > 60.0:
		return {}
	var both := u._rng.randf() < 0.25
	var chalk_first := u._rng.randf() < 0.5
	var chalk := DOOR_CHALK[u._rng.randi() % DOOR_CHALK.size()] as String if both or chalk_first else "-"
	var mark := DOOR_MARKS[u._rng.randi() % DOOR_MARKS.size()] as String if both or not chalk_first else ""
	var restore := alter_door_sign(sign_n, chalk, mark)
	return {"point": at, "linger": u._rng.randf_range(4.0, 40.0), "patient": true, "restore": restore}


## Ändert Kreide („-“ = bleibt) und Zeichen („“ = bleibt). Zurück kommt, was alles wieder herstellt.
static func alter_door_sign(sign_n: Node3D, chalk: String, mark: String) -> Callable:
	sign_n.set_meta("doubt", true)
	var lab := sign_n.get_node("Chalk") as Label3D
	var star := sign_n.get_node("Star") as Node3D
	var old := lab.text
	if chalk != "-":
		lab.text = chalk
	var extra: Node3D = null
	if mark == "flip":
		star.rotation.z = PI
	elif mark != "":
		star.visible = false
		extra = Node3D.new()
		extra.name = "OddMark"
		extra.position = star.position
		sign_n.add_child(extra)
		_door_mark(extra, mark)
	return func() -> void:
		if not is_instance_valid(sign_n):
			return
		lab.text = old
		star.rotation.z = 0.0
		star.visible = true
		if extra and is_instance_valid(extra):
			extra.queue_free()
		sign_n.remove_meta("doubt")


static func _door_mark(n: Node3D, mark: String) -> void:
	var m := BuildKit.color_mat(Color(0.12, 0.07, 0.04))
	const R := 0.072
	const T := 0.011
	var line := func(pts: Array) -> void:
		for i in pts.size() - 1:
			BuildKit.beam_between(n, pts[i], pts[i + 1], T, m)
	var on := func(a: float, r: float) -> Vector3: return Vector3(sin(a) * r, cos(a) * r, 0)
	match mark:
		"six":
			for off: float in [0.0, PI]:
				line.call([on.call(off, R), on.call(off + TAU / 3.0, R), on.call(off + TAU * 2.0 / 3.0, R), on.call(off, R)])
		"seven":
			for k in 7:
				line.call([on.call(TAU * k / 7.0, R), on.call(TAU * ((k + 3) % 7) / 7.0, R)])
		"ring":
			var pts := []
			for k in 17:
				pts.append(on.call(TAU * k / 16.0, R * 0.9))
			line.call(pts)
		"eye":
			for s: float in [1.0, -1.0]:
				var pts := []
				for k in 9:
					var t := float(k) / 8.0
					pts.append(Vector3((t - 0.5) * 0.2, s * sin(t * PI) * 0.05, 0))
				line.call(pts)
			BuildKit.sphere(n, 0.021, Vector3.ZERO, m, Vector3(1, 1, 0.3), 10)
		"spiral":
			var pts := []
			for k in 30:
				pts.append(on.call(TAU * k / 11.0, 0.008 + 0.0023 * k))
			line.call(pts)
		"tally":
			# vier Striche, der fünfte quer
			for k in 4:
				line.call([Vector3(-0.045 + k * 0.03, -0.055, 0), Vector3(-0.04 + k * 0.03, 0.055, 0)])
			line.call([Vector3(-0.075, -0.04, 0), Vector3(0.075, 0.04, 0)])


## Ein Schatten liegt auf dem Boden. Niemand steht da, der ihn werfen könnte.
static func _ground_shadow(u: Unease) -> Dictionary:
	var p := u.spot_outside(7.0, 16.0, 0.6)
	if p == Vector3.INF or TimeManager.is_night():
		return {}
	# in Richtung des Sonnenschattens
	var dn := DayNightEnvironment.current
	var yaw := u._rng.randf() * TAU
	if dn and dn.sun:
		var d := -dn.sun.global_transform.basis.z
		yaw = atan2(d.x, d.z)
	var n := shadow_on_ground(p, yaw, u._rng.randf_range(3.0, 4.6), u._rng.randf_range(0.42, 0.6))
	u._place(n, p, false)
	return _thing(n, p + Vector3(0, 0.1, 0), u, 1.5, 9.0, 2.0)


static var _shadow_tex: Texture2D


## Umriss einer Gestalt von oben gesehen, weich auslaufend (Füße unten im Bild scharf, Kopf verschwommen – wie ein echter langer Schatten).
static func _shadow_texture() -> Texture2D:
	if _shadow_tex:
		return _shadow_tex
	const W := 96
	const H := 192
	# [von, bis, Halbmesser] in Metern, x quer, y vom Fuß zum Kopf (Gestalt ~1,85 m)
	var parts := [[Vector2(-0.13, 0.02), Vector2(-0.09, 0.9), 0.07], [Vector2(0.13, 0.02), Vector2(0.09, 0.9), 0.07],
		[Vector2(0, 0.95), Vector2(0, 1.36), 0.16], [Vector2(-0.2, 1.42), Vector2(0.2, 1.42), 0.07],
		[Vector2(-0.3, 0.55), Vector2(-0.23, 1.4), 0.045], [Vector2(0.3, 0.55), Vector2(0.23, 1.4), 0.045],
		[Vector2(0, 1.45), Vector2(0.02, 1.62), 0.05], [Vector2(0.03, 1.72), Vector2(0.03, 1.76), 0.105]]
	var img := Image.create(W, H, true, Image.FORMAT_RGBA8)
	for y in H:
		for x in W:
			var q := Vector2((float(x) + 0.5) / W - 0.5, 1.0 - (float(y) + 0.5) / H) * Vector2(1.0, 2.0) - Vector2(0, 0.06)
			var d := 9.0
			for pt: Array in parts:
				d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, pt[0], pt[1])) - float(pt[2]))
			var soft := lerpf(0.02, 0.075, clampf(q.y / 1.85, 0.0, 1.0))
			img.set_pixel(x, y, Color(1, 1, 1, 1.0 - smoothstep(-soft, soft, d)))
	img.generate_mipmaps()
	_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex


## Schattenfläche, die dem Boden folgt (Christian 27.12.: der alte lag als starre Platte in der Luft). p = Füße, yaw = Richtung zum Kopf.
static func shadow_on_ground(p: Vector3, yaw: float, length: float, alpha: float) -> Node3D:
	var n := Node3D.new()
	n.name = "DoubtShadow"
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var side := Vector3(f.z, 0, -f.x)
	const NX := 10
	const NZ := 40
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in NZ + 1:
		for ix in NX + 1:
			var tx := float(ix) / NX
			var tz := float(iz) / NZ
			var o := side * (tx - 0.5) * 1.25 + f * tz * length
			o.y = _g(p.x + o.x, p.z + o.z) + 0.035 - p.y
			st.set_uv(Vector2(tx, 1.0 - tz))
			st.set_normal(Vector3.UP)
			st.add_vertex(o)
	for iz in NZ:
		for ix in NX:
			var a := iz * (NX + 1) + ix
			for i: int in [a, a + 1, a + NX + 1, a + 1, a + NX + 2, a + NX + 1]:
				st.add_index(i)
	var mi := MeshInstance3D.new()
	mi.name = "Shade"
	mi.mesh = st.commit()
	var m := _unshaded(Color(0.01, 0.012, 0.02, alpha))
	m.albedo_texture = _shadow_texture()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return n


## Vogelscheuchen im Wald. Sie drehen sich nach einem um – nur, wenn man nicht hinsieht.
static func _scarecrows(u: Unease) -> Dictionary:
	var p := u.spot_outside(26.0, 52.0)
	if p == Vector3.INF:
		return {}
	var n := Node3D.new()
	n.name = "DoubtScarecrows"
	var count := u._rng.randi_range(1, 4)
	for i in count:
		var holder := Node3D.new()
		holder.name = "Crow%d" % i
		var off := Vector3(float(i) * u._rng.randf_range(2.5, 4.0), 0, u._rng.randf_range(-2.0, 2.0))
		off.y = _g(p.x + off.x, p.z + off.z) - p.y
		holder.position = off
		n.add_child(holder)
		if VehicleModel.build(holder, "scarecrow_scary" if u._rng.randf() < 0.4 else "scarecrow", true) == null:
			n.free()
			return {}
	u._place(n, p, true)
	var t := _thing(n, p + Vector3(0, 1.4, 0), u, 3.0, 25.0, 3.0)
	t["tick"] = func(tt: Dictionary, seen: bool, _dt: float) -> void:
		if seen:
			return
		var root := tt["node"] as Node3D
		for c in root.get_children():
			var to := u.player_pos() - (c as Node3D).global_position
			(c as Node3D).rotation.y = atan2(to.x, to.z)
	return t


## Ein alter Röhrenmonitor steht im Wald und läuft. Kein Kabel.
static func _crt_forest(u: Unease) -> Dictionary:
	var p := u.spot_outside(16.0, 38.0)
	if p == Vector3.INF:
		return {}
	var n := Node3D.new()
	n.name = "DoubtCrt"
	var holder := Node3D.new()
	n.add_child(holder)
	if VehicleModel.build(holder, "crt_monitor", true) == null:
		n.free()
		return {}
	var sz := VehicleModel.size("crt_monitor")
	var glow := _unshaded(Color(0.75, 0.85, 0.9), 1.6)
	var screen := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(maxf(sz.x, 0.3) * 0.62, maxf(sz.y, 0.3) * 0.5)
	screen.mesh = q
	screen.material_override = glow
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# vor allen vier Seiten ein Schein – so stimmt es, egal wohin das Modell schaut
	screen.position = Vector3(0, maxf(sz.y, 0.3) * 0.55, maxf(sz.z, 0.3) * 0.5 + 0.01)
	n.add_child(screen)
	u._place(n, p, true)
	n.rotation.y = _face_player(u, p)
	var t := _thing(n, p + Vector3(0, 0.3, 0), u, 3.0, 22.0, 2.0)
	t["tick"] = func(_tt: Dictionary, _seen: bool, _dt: float) -> void:
		glow.emission_energy_multiplier = 0.9 + 1.4 * absf(sin(Time.get_ticks_msec() * 0.021)) * (0.4 if randf() < 0.2 else 1.0)
	return t


## Türen im Wald, mehrere in einer Reihe oder im Kreis. Dahinter nichts.
static func _door_row(u: Unease) -> Dictionary:
	var p := u.spot_outside(34.0, 64.0)
	if p == Vector3.INF:
		return {}
	var n := Node3D.new()
	n.name = "DoubtDoors"
	var count := u._rng.randi_range(3, 7)
	var circle := u._rng.randf() < 0.4
	for i in count:
		var d := Unease.build_forest_door()
		var off := Vector3((float(i) - float(count - 1) * 0.5) * 2.2, 0, 0)
		if circle:
			var a := TAU * float(i) / float(count)
			off = Vector3(cos(a), 0, sin(a)) * 3.2
			d.rotation.y = -a + PI * 0.5
		off.y = _g(p.x + off.x, p.z + off.z) - p.y - 0.03
		d.position = off
		n.add_child(d)
	u._place(n, p, true)
	if not circle:
		n.rotation.y = _face_player(u, p)
	return _thing(n, p + Vector3(0, 1.2, 0), u, 4.0, 28.0, 4.5)


## Eine Treppe, die mitten im Wald beginnt und in der Luft endet.
static func _stairs(u: Unease) -> Dictionary:
	var p := u.spot_outside(30.0, 60.0)
	if p == Vector3.INF:
		return {}
	var n := Node3D.new()
	n.name = "DoubtStairs"
	var wood := PlaceKit.mat("wood_old")
	var steps := u._rng.randi_range(8, 18)
	for i in steps:
		BuildKit.box(n, Vector3(1.0, 0.04, 0.27), Vector3(0, 0.18 * float(i + 1), -0.27 * float(i)), wood, false)
		BuildKit.box(n, Vector3(1.0, 0.18, 0.02), Vector3(0, 0.18 * float(i) + 0.09, -0.27 * float(i) + 0.125), wood, false)
	for sx: float in [-0.5, 0.5]:
		BuildKit.beam_between(n, Vector3(sx, 0.0, 0.14), Vector3(sx, 0.18 * float(steps), -0.27 * float(steps) + 0.14), 0.05, wood)
	if u._rng.randf() < 0.5:
		BuildKit.beam_between(n, Vector3(0.5, 0.9, 0.14), Vector3(0.5, 0.18 * float(steps) + 0.9, -0.27 * float(steps) + 0.14), 0.04, wood)
	u._place(n, p, true)
	n.rotation.y = _face_player(u, p) + PI + u._rng.randf_range(-0.6, 0.6)
	return _thing(n, p + Vector3(0, 0.18 * float(steps) * 0.5, 0), u, 4.0, 30.0, 4.0)


## Nachts: ein erleuchtetes Fenster zwischen den Bäumen. Kein Haus drumherum.
static func _lit_window(u: Unease) -> Dictionary:
	var p := u.spot_outside(40.0, 80.0)
	if p == Vector3.INF or not TimeManager.is_night():
		return {}
	var n := Node3D.new()
	n.name = "DoubtLitWindow"
	var pane := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 1.1)
	pane.mesh = q
	pane.material_override = _unshaded(Color(1.0, 0.72, 0.38), 1.3)
	n.add_child(pane)
	var frame := BuildKit.color_mat(Color(0.05, 0.04, 0.03), 1.0)
	BuildKit.box(n, Vector3(0.04, 1.1, 0.03), Vector3(0, 0, 0.01), frame, false)
	BuildKit.box(n, Vector3(0.9, 0.04, 0.03), Vector3(0, 0, 0.01), frame, false)
	_no_shadow(n)
	var at := p + Vector3(0, u._rng.randf_range(1.5, 4.5), 0)
	u._place(n, at, true)
	n.rotation.y = _face_player(u, p)
	return _thing(n, at, u, 2.0, 14.0, 9.0)


## Nachts: eine Reihe Laternen führt in den Wald hinein. Tags: dieselben Laternen, aus.
static func _lantern_row(u: Unease) -> Dictionary:
	var p := u.spot_outside(22.0, 40.0, 0.5)
	if p == Vector3.INF:
		return {}
	var n := Node3D.new()
	n.name = "DoubtLanterns"
	var night := TimeManager.is_night()
	var iron := BuildKit.color_mat(Color(0.08, 0.08, 0.09), 0.7, 0.5)
	var glow := _unshaded(Color(1.0, 0.75, 0.4), 2.2) if night else BuildKit.color_mat(Color(0.5, 0.5, 0.45), 0.3)
	var dir := (p - u.player_pos())
	dir.y = 0.0
	dir = dir.normalized().rotated(Vector3.UP, u._rng.randf_range(-0.5, 0.5))
	var count := u._rng.randi_range(4, 9)
	for i in count:
		var off := dir * float(i) * 6.0
		off.y = _g(p.x + off.x, p.z + off.z) - p.y
		BuildKit.box(n, Vector3(0.03, 1.5, 0.03), off + Vector3(0, 0.75, 0), iron, false)
		BuildKit.box(n, Vector3(0.14, 0.2, 0.14), off + Vector3(0, 1.6, 0), glow, false)
		BuildKit.box(n, Vector3(0.18, 0.02, 0.18), off + Vector3(0, 1.72, 0), iron, false)
	_no_shadow(n)
	u._place(n, p, true)
	return _thing(n, p + Vector3(0, 1.6, 0), u, 3.0, 20.0, 5.0)


## An einer Stelle fällt der Schnee nach oben.
static func _snow_up(u: Unease) -> Dictionary:
	var p := u.spot_outside(14.0, 30.0, 0.6)
	if p == Vector3.INF or WorldState.snow < 0.15:
		return {}
	var cp := CPUParticles3D.new()
	cp.name = "DoubtSnowUp"
	cp.amount = 90
	cp.lifetime = 7.0
	cp.preprocess = 7.0
	cp.local_coords = false
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var r := u._rng.randf_range(1.5, 4.0)
	cp.emission_box_extents = Vector3(r, 0.05, r)
	cp.direction = Vector3(0, 1, 0)
	cp.spread = 4.0
	cp.gravity = Vector3.ZERO
	cp.initial_velocity_min = 0.7
	cp.initial_velocity_max = 1.3
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var m := _unshaded(Color(0.96, 0.97, 1.0, 0.9))
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	cp.mesh = q
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	u._place(cp, p + Vector3(0, 0.1, 0), false)
	return _thing(cp, p + Vector3(0, 2.5, 0), u, 4.0, 25.0, 0.0)


## Ein Kreis im Schnee: Geweihe, brennende Grablichter oder lauter Teddys, alle zur Mitte gewandt.
static func _ring_of(u: Unease, what: String) -> Dictionary:
	var p := u.spot_outside(18.0, 42.0)
	if p == Vector3.INF:
		return {}
	var n := Node3D.new()
	n.name = "DoubtRing_" + what
	var count := u._rng.randi_range(6, 14) if what != "teddy" else u._rng.randi_range(4, 9)
	var r := u._rng.randf_range(1.2, 2.8)
	var i := 0
	for q: Vector3 in _ring_points(p, r, count):
		var a := TAU * float(i) / float(count)
		i += 1
		match what:
			"candle":
				PlaceDetail.votive(n, q, true)
			_:
				var holder := Node3D.new()
				holder.position = q
				holder.rotation.y = -a - PI * 0.5   # Blick zur Mitte
				n.add_child(holder)
				if VehicleModel.build(holder, what, true) == null:
					n.free()
					return {}
				if what == "teddy":
					var sz := VehicleModel.size("teddy")
					if sz.y > 0.01:
						holder.scale = Vector3.ONE * (0.3 / sz.y)
	u._place(n, p, true)
	return _thing(n, p + Vector3(0, 0.3, 0), u, 3.0, 25.0, r + 1.0)


## Ein Wolpertinger sitzt auf einem Baumstumpf und schaut her (Christian 23.12.). Er bewegt sich nur, wenn man wegsieht.
static func _wolpertinger(u: Unease) -> Dictionary:
	var p := u.spot_outside(11.0, 22.0)
	if p == Vector3.INF:
		return {}
	var n := build_wolpertinger()
	u._place(n, p - Vector3(0, 0.05, 0), true)
	n.rotation.y = _face_player(u, p) + u._rng.randf_range(-0.9, 0.9)
	var t := _thing(n, p + Vector3(0, 0.75, 0), u, 5.0, 25.0, 5.0)
	t["tick"] = func(d: Dictionary, seen: bool, _dt: float) -> void:
		if not seen and float(d["seen"]) > 0.0:
			n.rotation.y = _face_player(u, n.global_position)
	return t


static func build_wolpertinger() -> Node3D:
	var n := Node3D.new()
	n.name = "DoubtWolpertinger"
	BuildKit.cylinder(n, 0.3, 0.42, Vector3(0, 0.2, 0), PlaceKit.mat("wood_old"), false, Vector3.ZERO, 0.27, 12)
	BuildKit.cylinder(n, 0.265, 0.02, Vector3(0, 0.42, 0), BuildKit.color_mat(Color(0.62, 0.5, 0.34), 1.0), false, Vector3.ZERO, -1.0, 12)
	var beast := Node3D.new()
	beast.position = Vector3(0, 0.43, 0)
	n.add_child(beast)
	VehicleModel.build(beast, "wolpertinger", false)
	return n


## Holzscheite liegen als Pfeil im Schnee. Er zeigt auf den Spieler – oder zurück zum Haus.
static func _log_arrow(u: Unease) -> Dictionary:
	var p := u.spot_outside(10.0, 22.0, 0.5)
	if p == Vector3.INF:
		return {}
	var n := Node3D.new()
	n.name = "DoubtLogArrow"
	for i in 5:
		PropMeshes.firewood(n, Vector3(0, 0.06, -0.9 + float(i) * 0.42), 0.36, 0.05, u._rng.randf() * 360.0, 0.0)
	for s: float in [-1.0, 1.0]:
		for i in 3:
			PropMeshes.firewood(n, Vector3(s * (0.14 + float(i) * 0.2), 0.06, -0.95 + float(i) * 0.22), 0.3, 0.05, 0.0, s * -42.0)
	for c in n.find_children("*", "CollisionObject3D", true, false):
		c.queue_free()
	u._place(n, p, false)
	var target := u.player_pos() if u._rng.randf() < 0.5 else Vector3.ZERO
	var to := target - p
	n.rotation.y = atan2(-to.x, -to.z)   # Spitze liegt bei -z
	return _thing(n, p + Vector3(0, 0.1, 0), u, 2.0, 18.0, 1.5)


## Rehe stehen in einer schnurgeraden Reihe und starren.
static func _deer_line(u: Unease) -> Dictionary:
	var p := u.spot_outside(30.0, 55.0)
	if p == Vector3.INF or not AnimalRig.has_model("deer"):
		return {}
	var n := Node3D.new()
	n.name = "DoubtDeerLine"
	var count := u._rng.randi_range(3, 7)
	var across := (p - u.player_pos()).normalized().rotated(Vector3.UP, PI * 0.5)
	across.y = 0.0
	for i in count:
		var off := across * (float(i) - float(count - 1) * 0.5) * 2.4
		off.y = _g(p.x + off.x, p.z + off.z) - p.y
		var model := Node3D.new()
		model.position = off
		n.add_child(model)
		if AnimalRig.build(model, "deer") == null:
			n.free()
			return {}
		var to := u.player_pos() - (p + off)
		model.rotation.y = atan2(-to.x, -to.z)
	u._place(n, p, true)
	return _thing(n, p + Vector3(0, 1.0, 0), u, 2.0, 14.0, 9.0)


## Bussarde stehen als vollkommener Kreis in der Luft, alle zur Mitte gewandt.
static func _bird_ring(u: Unease) -> Dictionary:
	if TimeManager.is_night():
		return {}
	var fwd := u.view_dir()
	var mid := u.player_pos() + fwd.rotated(Vector3.UP, u._rng.randf_range(-0.8, 0.8)) * u._rng.randf_range(20.0, 45.0)
	mid.y = _g(mid.x, mid.z) + u._rng.randf_range(16.0, 26.0)
	var n := Node3D.new()
	n.name = "DoubtBirdRing"
	var count := u._rng.randi_range(6, 12)
	var r := u._rng.randf_range(4.0, 9.0)
	for i in count:
		var a := TAU * float(i) / float(count)
		var b := VehicleModel.build(n, "buzzard", false)
		if b == null:
			n.free()
			return {}
		b.position = Vector3(cos(a) * r, 0, sin(a) * r)
		b.rotation.y = -a + PI * 0.5
		b.scale *= 1.4
	u._scene().add_child(n)
	n.global_position = mid
	Unease.ghostify(n)
	if u.sees(mid):
		u._fade_in(n, 4.0)
	return _thing(n, mid, u, 4.0, 28.0, 0.0)


## Nachts steht ein zweiter Mond am Himmel.
static func _second_moon(u: Unease) -> Dictionary:
	var dn := DayNightEnvironment.current
	if not TimeManager.is_night() or dn == null or dn.moon == null or not dn.moon.visible or WorldState.weather != "clear":
		return {}
	var real := dn.moon.global_transform.basis.z
	var dir := real.rotated(Vector3.UP, u._rng.randf_range(0.5, 1.3) * (1.0 if u._rng.randf() < 0.5 else -1.0))
	dir.y = clampf(dir.y + u._rng.randf_range(-0.1, 0.2), 0.25, 0.8)
	dir = dir.normalized()
	var mi := MeshInstance3D.new()
	mi.name = "DoubtMoon"
	var s := SphereMesh.new()
	s.radius = 16.0
	s.height = 32.0
	s.radial_segments = 20
	s.rings = 10
	mi.mesh = s
	var m := _unshaded(Color(0.86, 0.88, 0.92))
	m.disable_fog = true
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var at := u.player_pos() + dir * 950.0
	u._scene().add_child(mi)
	mi.global_position = at
	mi.scale = Vector3.ONE * u._rng.randf_range(0.6, 1.5)
	if u.sees(at, 2000.0):
		u._fade_in(mi, 8.0)
	var t := _thing(mi, at, u, 6.0, 40.0, 0.0)
	# hängt am Himmel, nicht an der Welt
	t["tick"] = func(tt: Dictionary, _seen: bool, _dt: float) -> void:
		var node := tt["node"] as Node3D
		node.global_position = u.player_pos() + dir * 950.0
		tt["point"] = node.global_position
	return t


## Eine Parkbank im Wald, eine Jacke liegt darauf.
static func _bench(u: Unease) -> Dictionary:
	var p := u.spot_outside(22.0, 46.0)
	if p == Vector3.INF:
		return {}
	var n := Node3D.new()
	n.name = "DoubtBench"
	var holder := Node3D.new()
	n.add_child(holder)
	if VehicleModel.build(holder, "park_bench", true) == null:
		n.free()
		return {}
	if u._rng.randf() < 0.6:
		var coat := Node3D.new()
		coat.position = Vector3(u._rng.randf_range(-0.4, 0.4), 0.48, 0.0)
		coat.rotation = Vector3(-1.3, u._rng.randf_range(-0.5, 0.5), 0)
		n.add_child(coat)
		VehicleModel.build(coat, "anorak", true)
	u._place(n, p, true)
	n.rotation.y = _face_player(u, p) + (PI if u._rng.randf() < 0.5 else 0.0)
	return _thing(n, p + Vector3(0, 0.6, 0), u, 4.0, 30.0, 3.0)


## Eine Spieluhr steht auf einem Baumstumpf.
static func _music_box(u: Unease) -> Dictionary:
	var p := u.spot_outside(16.0, 36.0)
	if p == Vector3.INF:
		return {}
	var n := Node3D.new()
	n.name = "DoubtMusicBox"
	BuildKit.cylinder(n, 0.24, 0.42, Vector3(0, 0.2, 0), PlaceKit.mat("wood_old"), false, Vector3.ZERO, 0.21, 12)
	BuildKit.cylinder(n, 0.21, 0.02, Vector3(0, 0.42, 0), BuildKit.color_mat(Color(0.62, 0.5, 0.34), 1.0), false, Vector3.ZERO, -1.0, 12)
	var holder := Node3D.new()
	holder.position = Vector3(0, 0.43, 0)
	n.add_child(holder)
	if VehicleModel.build(holder, "music_box", false) == null:
		n.free()
		return {}
	_fit(holder, "music_box", 0.13)
	u._place(n, p - Vector3(0, 0.04, 0), true)
	n.rotation.y = _face_player(u, p)
	return _thing(n, p + Vector3(0, 0.5, 0), u, 3.0, 20.0, 2.0)


## Der eigene Opel steht mitten im Wald zwischen den Bäumen – derselbe, der daheim am Tor steht (Christian 18.12.).
static func _second_opel(u: Unease) -> Dictionary:
	var p := u.spot_outside(38.0, 70.0)
	# nur weit weg von daheim: man darf den echten nicht gleichzeitig sehen können
	if p == Vector3.INF or Vector2(p.x, p.z).length() < 120.0:
		return {}
	var n := Node3D.new()
	n.name = "DoubtOpel"
	var holder := Node3D.new()
	n.add_child(holder)
	if VehicleModel.build(holder, "opel_insignia", true) == null:
		n.free()
		return {}
	u._place(n, p, true)
	n.rotation.y = u._rng.randf() * TAU
	# liegt wie geparkt auf dem Gelände (Neigung nach dem Hang)
	var f := Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))
	n.rotation.x = -atan2(_g(p.x + f.x * 2.0, p.z + f.z * 2.0) - _g(p.x - f.x * 2.0, p.z - f.z * 2.0), 4.0)
	return _thing(n, p + Vector3(0, 0.9, 0), u, 4.0, 30.0, 6.0)


# --- Im Haus (entstehen, während man draußen ist) ---------------------------------------------------------

const TABLE := Vector3(-0.2, 0.0, 2.05)   ## Esstisch (wie extra_chair/table_for_four)
const TABLE_TOP := 0.775


static func _inside_ok(u: Unease, at: Vector3) -> bool:
	return not Cabin.is_inside(u.player_pos()) and not u.sees(at)


## Stühle stehen aufeinandergestapelt auf dem Esstisch.
static func _chair_stack(u: Unease) -> Dictionary:
	var at := Vector3(TABLE.x, Cabin.FLOOR_Y + TABLE_TOP, TABLE.z)
	if not _inside_ok(u, at):
		return {}
	var n := Node3D.new()
	n.name = "DoubtChairStack"
	u._scene().add_child(n)
	n.global_position = at
	var count := u._rng.randi_range(2, 4)
	for i in count:
		PlaceDetail.chair(n, Vector3(0, float(i) * 0.47, 0), u._rng.randf_range(-25.0, 25.0) + (180.0 if i % 2 == 1 else 0.0))
	Unease.ghostify(n)
	var t := _thing(n, at + Vector3(0, 0.6, 0), u, 5.0, 35.0, 0.0)
	t["patient"] = true
	return t


## Auf dem Esstisch brennt eine Kerze, die niemand angezündet hat.
static func _candle_table(u: Unease) -> Dictionary:
	var at := Vector3(TABLE.x + 0.15, Cabin.FLOOR_Y + TABLE_TOP, TABLE.z - 0.05)
	if not _inside_ok(u, at):
		return {}
	var n := Node3D.new()
	n.name = "DoubtCandle"
	u._scene().add_child(n)
	n.global_position = at
	var count := 1 if u._rng.randf() < 0.6 else u._rng.randi_range(3, 7)
	for i in count:
		var off := Vector3.ZERO if count == 1 else Vector3(cos(TAU * float(i) / float(count)), 0, sin(TAU * float(i) / float(count))) * 0.16
		PlaceDetail.candle(n, off, u._rng.randf_range(0.06, 0.2), true, false)
	var t := _thing(n, at + Vector3(0, 0.1, 0), u, 5.0, 35.0, 0.0)
	t["patient"] = true
	return t


## Nasse Abdrücke kleiner nackter Füße führen von der Haustür ins Haus und enden mitten im Raum.
static func _wet_prints(u: Unease) -> Dictionary:
	var from := Vector3(0.0, Cabin.FLOOR_Y + 0.012, Cabin.HALF_Z - 0.6)
	var to: Vector3 = Apparition.INSIDE_SPOTS[u._rng.randi() % Apparition.INSIDE_SPOTS.size()]
	to.y = from.y
	if not _inside_ok(u, from.lerp(to, 0.5)):
		return {}
	var n := Node3D.new()
	n.name = "DoubtWetPrints"
	u._scene().add_child(n)
	# 23.12.: gleiches Bild wie die eigenen nassen Stiefel (HouseUse) – nur eben klein und barfuß
	var m := HouseUse.print_material("barefoot", 0.8)
	var dir := (to - from).normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var steps := int(from.distance_to(to) / 0.36)
	for i in steps:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.096, 0.16) * 1.6
		q.orientation = PlaneMesh.FACE_Y
		mi.mesh = q
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
		mi.global_position = from + dir * float(i) * 0.36 + side * (0.07 if i % 2 == 0 else -0.07)
		mi.rotation.y = atan2(-dir.x, -dir.z)
		if i % 2 == 0:
			mi.scale.x = -1.0
	var t := _thing(n, from.lerp(to, 0.5) + Vector3(0, 0.05, 0), u, 5.0, 40.0, 0.0)
	t["patient"] = true
	return t


## Ein Fenster ist beschlagen (Kochen) – und auf einmal ist innen eine kleine Hand darin abgedrückt. Sie verschwindet mit dem Beschlag.
static func _pane_hand(u: Unease) -> Dictionary:
	var hm := HouseMood.current
	if hm == null:
		return {}
	var list: Array = hm.misty().filter(func(d: Dictionary) -> bool:
		var p: Vector3 = (d["pane"] as Node3D).global_position
		return not u.sees(p) and p.distance_to(u.player_pos()) > 1.6)
	if list.is_empty():
		return {}
	var d: Dictionary = list[u._rng.randi() % list.size()]
	var pane: MeshInstance3D = d["pane"]
	var win: CabinWindow = d["win"]
	var n := Node3D.new()
	n.name = "DoubtPaneHand"
	u._scene().add_child(n)
	n.global_position = pane.global_position
	HouseMood.press_hand(pane, Vector2(u._rng.randf_range(0.3, 0.7), u._rng.randf_range(0.60, 0.74)), 0.066 / win.height, 1.0)
	n.tree_exiting.connect(func() -> void: HouseMood.press_hand(pane, Vector2.ZERO, 1.0, 0.0))
	var t := _thing(n, pane.global_position, u, 6.0, 40.0, 0.0)
	t["patient"] = true
	return t


## Etwas steht auf dem Boden, das nicht dorthin gehört: Bauklötze-Turm, ein Stuhl mit dem Gesicht zur Wand, Kinderschuhe.
static func _floor_thing(u: Unease, what: String) -> Dictionary:
	var at: Vector3 = Apparition.INSIDE_SPOTS[u._rng.randi() % Apparition.INSIDE_SPOTS.size()]
	if not _inside_ok(u, at + Vector3(0, 0.4, 0)):
		return {}
	var n := Node3D.new()
	n.name = "DoubtFloor_" + what
	u._scene().add_child(n)
	n.global_position = at
	match what:
		"blocks":
			var cols := [Color(0.75, 0.2, 0.18), Color(0.2, 0.4, 0.7), Color(0.85, 0.7, 0.2), Color(0.25, 0.55, 0.3)]
			var h := u._rng.randi_range(5, 14)
			for i in h:
				BuildKit.box(n, Vector3(0.05, 0.05, 0.05), Vector3(u._rng.randf_range(-0.004, 0.004), 0.025 + 0.05 * float(i), u._rng.randf_range(-0.004, 0.004)),
					BuildKit.color_mat(cols[u._rng.randi() % cols.size()], 0.7), false, Vector3(0, u._rng.randf_range(-20.0, 20.0), 0))
		"chair":
			# dreht der Mitte den Rücken zu
			PlaceDetail.chair(n, Vector3.ZERO, rad_to_deg(atan2(at.x, at.z)))
		"shoes":
			var cols2 := [Color(0.7, 0.25, 0.3), Color(0.25, 0.4, 0.65)]
			for k in 2:
				var mat := BuildKit.color_mat(cols2[k], 0.6)
				for s: float in [-1.0, 1.0]:
					BuildKit.box(n, Vector3(0.06, 0.05, 0.15), Vector3(float(k) * 0.3 + s * 0.045, 0.025, 0), mat, false)
					BuildKit.box(n, Vector3(0.06, 0.05, 0.06), Vector3(float(k) * 0.3 + s * 0.045, 0.07, 0.045), mat, false)
			n.rotation.y = u._rng.randf() * TAU
	Unease.ghostify(n)
	var t := _thing(n, at + Vector3(0, 0.3, 0), u, 5.0, 35.0, 0.0)
	t["patient"] = true
	return t


## Ein Stuhl steht an der Decke.
static func _ceiling_chair(u: Unease) -> Dictionary:
	var spot: Vector3 = Apparition.INSIDE_SPOTS[u._rng.randi() % Apparition.INSIDE_SPOTS.size()]
	var pl := u._player()
	# Decke über der Stelle suchen
	var q := PhysicsRayQueryParameters3D.create(spot + Vector3(0, 1.0, 0), spot + Vector3(0, 6.0, 0))
	q.exclude = [pl.get_rid()]
	var hit := pl.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return {}
	var at: Vector3 = hit["position"]
	if not _inside_ok(u, at - Vector3(0, 0.4, 0)):
		return {}
	var n := Node3D.new()
	n.name = "DoubtCeilingChair"
	u._scene().add_child(n)
	n.global_position = at - Vector3(0, 0.01, 0)
	n.rotation = Vector3(PI, u._rng.randf() * TAU, 0)
	PlaceDetail.chair(n, Vector3.ZERO, 0.0)
	Unease.ghostify(n)
	var t := _thing(n, at - Vector3(0, 0.5, 0), u, 4.0, 30.0, 0.0)
	t["patient"] = true
	return t


## Ein Feldstein liegt mitten auf dem Esstisch. Schnee daran taut noch.
static func _rock_on_table(u: Unease) -> Dictionary:
	var at := Vector3(TABLE.x, Cabin.FLOOR_Y + TABLE_TOP, TABLE.z)
	if not _inside_ok(u, at):
		return {}
	var mi := MeshInstance3D.new()
	mi.name = "DoubtTableRock"
	mi.mesh = PropMeshes.pebble_mesh()
	var s := u._rng.randf_range(0.13, 0.22)
	mi.scale = Vector3(s, s, s)
	u._scene().add_child(mi)
	mi.global_position = at + Vector3(0, s * 0.62, 0)
	var t := _thing(mi, at + Vector3(0, 0.15, 0), u, 5.0, 35.0, 0.0)
	t["patient"] = true
	return t


# --- 01.01.2027 (Christian: „Mach … 4“) -------------------------------------------------------------------

## Die Wanduhr läuft rückwärts. Sieht man weg, geht sie wieder richtig.
static func _clock_back(u: Unease) -> Dictionary:
	var c := WallClock.current
	if c == null or c.backwards or not Cabin.is_inside(u.player_pos()) or u.sees(c.global_position):
		return {}
	var n := Node3D.new()
	n.name = "DoubtClock"
	u._scene().add_child(n)
	n.global_position = c.global_position
	c.backwards = true
	n.tree_exiting.connect(func() -> void:
		if is_instance_valid(c):
			c.backwards = false)
	var t := _thing(n, c.global_position + Vector3(0, 0, -0.05), u, 1.0, 12.0, 0.0)
	t["patient"] = true
	return t


## Nachts: unter einer geschlossenen Tür ist Licht, und ab und zu gehen zwei Füße daran vorbei. Kommt man näher oder macht auf: dunkel.
static func _door_light(u: Unease) -> Dictionary:
	var pp := u.player_pos()
	if not Cabin.is_inside(pp) or not TimeManager.is_night():
		return {}
	var doors: Array[Door] = []
	if RoomDoor.current and RoomDoor.current.shut() and not RoomDoor.in_room(pp):
		doors.append(RoomDoor.current)
	var fd := u._scene().find_child("FrontDoor", true, false) as Door
	if fd and not fd.is_open and not fd.is_broken():
		doors.append(fd)
	doors.shuffle()
	for d in doors:
		var mid := d.global_transform * Vector3(d.width * 0.5, 0.0, 0.0)
		if mid.distance_to(pp) < 2.4 or u.sees(mid + Vector3(0, 0.1, 0)):
			continue
		var side := 1.0 if (d.global_transform.affine_inverse() * pp).z > 0.0 else -1.0
		var n := Node3D.new()
		n.name = "DoubtDoorLight"
		u._scene().add_child(n)
		n.global_transform = d.global_transform * Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI), Vector3(d.width * 0.5, 0.0, side * (d.thickness * 0.5 + 0.012)))
		var w := d.width - 0.05
		var warm := Color(1.0, 0.66, 0.32)
		BuildKit.box(n, Vector3(w, 0.014, 0.002), Vector3(0, 0.011, 0), _unshaded(warm, 1.6), false).name = "Gap"
		# Schein auf den Dielen, läuft nach vorn aus
		var spill := MeshInstance3D.new()
		spill.name = "Spill"
		var q := QuadMesh.new()
		q.size = Vector2(w * 1.7, 1.5)
		q.orientation = PlaneMesh.FACE_Y
		spill.mesh = q
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.3))
		g.set_color(1, Color(1, 1, 1, 0.0))
		g.add_point(0.45, Color(1, 1, 1, 0.1))
		g.add_point(0.9, Color(1, 1, 1, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL   # läuft nach allen Seiten weich aus; die hintere Hälfte liegt hinter der Tür
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		var m := _unshaded(Color(warm.r, warm.g, warm.b, 0.45))
		m.albedo_texture = gt
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		spill.material_override = m
		m.texture_repeat = false
		spill.position = Vector3(0, 0.006, 0.0)
		n.add_child(spill)
		for k in 2:
			var foot := BuildKit.box(n, Vector3(0.1, 0.02, 0.004), Vector3(9.0, 0.011, 0.002), _unshaded(Color(0.01, 0.008, 0.006)), false)
			foot.name = "Foot%d" % k
		_no_shadow(n)
		var t := _thing(n, mid + Vector3(0, 0.03, 0), u, 2.0, 14.0, 0.0)
		t["clock"] = -u._rng.randf_range(2.0, 6.0)
		t["tick"] = func(tt: Dictionary, _seen: bool, dt: float) -> void:
			if not n.visible:
				return
			if d.is_open or u.player_pos().distance_to(mid) < 1.5:
				n.visible = false   # wie ausgeknipst
				return
			tt["clock"] = float(tt["clock"]) + dt
			var c := float(tt["clock"])
			if c > 9.0:
				tt["clock"] = -u._rng.randf_range(6.0, 15.0)
			for k in 2:
				# gehen langsam herein, bleiben in der Mitte stehen, gehen weiter
				var x := lerpf(-w * 0.75, 0.0, smoothstep(0.0, 2.2, c)) if c < 6.5 else lerpf(0.0, w * 0.75, smoothstep(6.5, 9.0, c))
				var f := n.get_node("Foot%d" % k) as Node3D
				f.position.x = x + (float(k) - 0.5) * 0.2
				f.visible = c > 0.0 and absf(f.position.x) < w * 0.5 - 0.05
		return t
	return {}


## Ein Schatten zu viel an der Wand – zu groß, und niemand steht dort, der ihn wirft.
static func _wall_shadow(u: Unease) -> Dictionary:
	var pp := u.player_pos()
	if not Cabin.is_inside(pp):
		return {}
	var spots: Array = Apparition.INSIDE_SPOTS.duplicate()
	spots.shuffle()
	var space := (u._scene() as Node3D).get_world_3d().direct_space_state
	var skip: Array[RID] = []
	if u._player():
		skip.append(u._player().get_rid())
	for s: Vector3 in spots:
		for k in 4:
			var dir := Vector3(0, 0, 1).rotated(Vector3.UP, PI * 0.5 * float(k))
			var right := Vector3(dir.z, 0, -dir.x)
			var at := Vector3.INF
			var ok := true
			# freie Wand: Füße, Brust und Kopf, links und rechts treffen dieselbe Ebene
			for off: Vector2 in [Vector2(0, 0.25), Vector2(-0.34, 1.1), Vector2(0.34, 1.1), Vector2(-0.3, 0.3), Vector2(0.3, 0.3), Vector2(0, 1.95)]:
				var from := Vector3(s.x, Cabin.FLOOR_Y + off.y, s.z) + right * off.x
				var q := PhysicsRayQueryParameters3D.create(from, from + dir * 5.0)
				q.exclude = skip
				var hit := space.intersect_ray(q)
				if hit.is_empty() or (hit["normal"] as Vector3).dot(-dir) < 0.99 or _in_door(hit["collider"]):
					ok = false
					break
				var wall: Vector3 = (hit["position"] as Vector3) - right * off.x
				if at != Vector3.INF and absf((wall - at).dot(dir)) > 0.03:
					ok = false
					break
				at = wall
			if not ok:
				continue
			at.y = Cabin.FLOOR_Y
			var mid := at - dir * 0.05 + Vector3(0, 1.2, 0)
			if u.sees(mid) or pp.distance_to(at) < 1.6 or not Stealth.near_light(u.get_tree(), mid, 4.5):
				continue
			var n := Node3D.new()
			n.name = "DoubtWallShadow"
			u._scene().add_child(n)
			n.global_position = at - dir * 0.014
			n.rotation.y = atan2(-dir.x, -dir.z)
			var mi := MeshInstance3D.new()
			mi.name = "Shade"
			var qm := QuadMesh.new()
			qm.size = Vector2(1.16, 2.45)
			mi.mesh = qm
			var m := _unshaded(Color(0.012, 0.01, 0.012, 0.5))
			m.albedo_texture = _shadow_texture()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mi.material_override = m
			mi.position = Vector3(0, 1.225, 0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(mi)
			var t := _thing(n, mid, u, 0.5, 5.0, 0.0)
			t["tick"] = func(_tt: Dictionary, _seen: bool, _dt: float) -> void:
				# ohne Licht kein Schatten; er atmet kaum merklich
				n.visible = Stealth.near_light(u.get_tree(), mid, 4.5)
				mi.scale = Vector3(1.0 + 0.012 * sin(Time.get_ticks_msec() * 0.0011), 1.0, 1.0)
			return t
	return {}


static func _in_door(c: Object) -> bool:
	var n := c as Node
	while n:
		if n is Door or n is CabinWindow:
			return true
		n = n.get_parent()
	return false


## Auf einer trockenen Scheibe ist eine Hand abgedrückt, mit viel zu langen Fingern – innen.
static func _palm_inside(u: Unease) -> Dictionary:
	if not Cabin.is_inside(u.player_pos()):
		return {}
	var wins: Array = []
	for w in u.get_tree().get_nodes_in_group("entry_point"):
		if w is CabinWindow and not (w as CabinWindow).covered and (w as CabinWindow).health > 0.0 and (w as CabinWindow).barricade <= 0.0:
			wins.append(w)
	wins.shuffle()
	for w: CabinWindow in wins:
		var c := w.global_position + Vector3(0, w.height * 0.5, 0)
		if u.sees(c) or c.distance_to(u.player_pos()) < 2.0:
			continue
		var inward := (w.inside_point() - w.outside_point()) * Vector3(1, 0, 1)
		inward = inward.normalized()
		var n := Node3D.new()
		n.name = "DoubtPalm"
		u._scene().add_child(n)
		var side := -1.0 if u._rng.randf() < 0.5 else 1.0
		var right := Vector3(inward.z, 0, -inward.x)
		n.global_position = c + right * side * w.width * 0.2 + Vector3(0, w.height * u._rng.randf_range(0.02, 0.16), 0) + inward * 0.018
		n.rotation.y = atan2(inward.x, inward.z)
		n.rotation.z = u._rng.randf_range(-0.2, 0.2)
		var mi := MeshInstance3D.new()
		mi.name = "Print"
		var q := QuadMesh.new()
		q.size = Vector2(0.15, 0.34)
		mi.mesh = q
		mi.material_override = CabinWindow.hand_material()
		mi.scale.x = side
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
		var t := _thing(n, n.global_position, u, 4.0, 40.0, 0.0)
		t["patient"] = true
		return t
	return {}
