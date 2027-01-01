class_name TrailCams
extends Node3D
## Wildkameras (Christian 20.12.2026). Eine eigene hängt am Tor, weitere stellt man als Bauteil „trail_cam“ auf.
## Jede Nacht sammeln sie Auslösungen (`shots`): echte Sichtungen vor der Linse, Wild, Leerauslösungen, was am Haus war,
## selten etwas, das nicht sein kann. Erst beim Auslesen wird jedes Bild wirklich aufgenommen: von der Kamera aus, mit dem
## Wesen nur für diese eine Aufnahme hingestellt (Ebene, die allein diese Kamera sieht) – darum stimmt der Hintergrund immer.
## Christian 01.01.2027 (Punkt 3): Morgens hängt manchmal eine verdreht oder zerschlagen da (`faults`), der Blitz lockt an (`_lure`), und die
## Funk-Wildkamera (Bauteil „radio_cam“) schickt ihre Bilder rund um die Hütte gleich aufs Tablet (Reiter „Kameras“).
## Wendts Speicherkarten (an seinen Meldekästen) zeigen ältere Bilder. Werte: data/world/trail_cam.json.

const DATA_PATH := "res://data/world/trail_cam.json"
const CREATURE_GROUPS := ["creature", "mauler", "seeker", "scurrier", "manipulator", "schellenbalg"]

static var current: TrailCams

var auto: bool = true
var shots: Dictionary = {}        ## Kamera-ID → [Auslösung …] (noch nicht ausgelesen)
var album: Array = []             ## ausgelesene Bilder: {file, cam, stamp, kind, label}
var home_taken: bool = false      ## Kamera am Tor abgenommen
var intro_done: bool = false
var cards_read: Array = []
var hinted: bool = false
var _mount: TrailCamMount
var _rng := RandomNumberGenerator.new()
var _sample: float = 1.0
var _cool: Dictionary = {}        ## Kamera-ID → Sekunden bis zur nächsten echten Auslösung
var _night_kinds: Dictionary = {} ## was diese Nacht am Haus war
var _was_night: bool = false
var faults: Dictionary = {}       ## Kamera-ID → {turn: Grad, broken: bool}
var last_fault_day: int = 0
var radio_new: int = 0            ## am Tablet noch nicht angesehene Funkbilder
var buzzes: int = 0
var _waiting: Array = []          ## heute Nacht noch fällige Auslösungen der Funkkameras: {id, at, shot}
var busy: bool = false            ## liest gerade eine Karte


static func data() -> Dictionary:
	return DataDB.load_json(DATA_PATH)


func persist_key() -> String:
	return "trail_cams"


func get_state() -> Dictionary:
	return {"shots": shots.duplicate(true), "album": album.duplicate(true), "home_taken": home_taken, "intro": intro_done,
		"cards": cards_read.duplicate(), "hinted": hinted, "faults": faults.duplicate(true), "fault_day": last_fault_day,
		"radio_new": radio_new, "buzzes": buzzes, "waiting": _waiting.duplicate(true)}


func set_state(s: Dictionary) -> void:
	shots = (s.get("shots", {}) as Dictionary).duplicate(true)
	album = (s.get("album", []) as Array).duplicate(true)
	home_taken = bool(s.get("home_taken", false))
	intro_done = bool(s.get("intro", false))
	cards_read = (s.get("cards", []) as Array).duplicate()
	hinted = bool(s.get("hinted", false))
	faults = (s.get("faults", {}) as Dictionary).duplicate(true)
	last_fault_day = int(s.get("fault_day", 0))
	radio_new = int(s.get("radio_new", 0))
	buzzes = int(s.get("buzzes", 0))
	_waiting = (s.get("waiting", []) as Array).duplicate(true)
	if _mount:
		_mount.rebuild()


func _ready() -> void:
	name = "TrailCams"
	current = self
	add_to_group("persistent")
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night-test") or a.begins_with("--walk-test") or a.begins_with("--screenshot-tour"):
			auto = false
	var h: Dictionary = data()["home"]
	_mount = TrailCamMount.new()
	_mount.name = "TrailCamHome"
	var p := Vector3(h["pos"][0], 0, h["pos"][1])
	_mount.position = Creature._ground(p)
	var to := Vector3(h["look_at"][0], 0, h["look_at"][1]) - p
	_mount.rotation.y = atan2(to.x, to.z)
	add_child(_mount)
	GameState.restore(self)
	_was_night = TimeManager.is_night()
	TimeManager.phase_changed.connect(_on_phase)


# --- Kameras ---------------------------------------------------------------------------------------

## Alle Kameras, die gerade hängen/stehen: [{id, name, xf (Linse, Blick +z), base (unverdreht), node, radio, broken}]
func cams() -> Array:
	var out: Array = []
	if not home_taken and _mount:
		out.append(_cam("home", String(data()["home"].get("name", "Tor")), _mount.lens(), _mount, false))
	var n := 1
	for s in get_tree().get_nodes_in_group("structure"):
		var st := s as Structure
		if st and st.type in ["trail_cam", "radio_cam"] and not st.preview:
			n += 1
			out.append(_cam("s%d" % st.uid, str(n), st.global_transform * Transform3D(Basis(), Vector3(0, 1.05, 0.09)), st, st.type == "radio_cam"))
	return out


func _cam(id: String, cam_name: String, base: Transform3D, node: Node3D, radio: bool) -> Dictionary:
	var f: Dictionary = faults.get(id, {})
	return {"id": id, "name": cam_name, "base": base, "xf": turned(base, float(f.get("turn", 0.0))), "node": node, "radio": radio, "broken": bool(f.get("broken", false))}


func cam(id: String) -> Dictionary:
	for c: Dictionary in cams():
		if String(c["id"]) == id:
			return c
	return {}


## Dieselbe Kamera, am Pfosten um so viel Grad verdreht
static func turned(base: Transform3D, deg: float) -> Transform3D:
	if absf(deg) < 0.01:
		return base
	var pivot := base.origin - base.basis.z.normalized() * 0.1
	var r := Basis(Vector3.UP, deg_to_rad(deg))
	return Transform3D(r * base.basis, pivot + r * (base.origin - pivot))


func pending(id: String) -> int:
	return (shots.get(id, []) as Array).size()


func forget(id: String) -> void:
	shots.erase(id)
	faults.erase(id)
	_waiting = _waiting.filter(func(w: Dictionary) -> bool: return String(w["id"]) != id)


# --- An der Kamera (gleich für die am Tor und die aufgestellten) ------------------------------------

func prompt_for(id: String) -> String:
	var n := pending(id)
	if n > 0:
		return "[E] Wildkamera – Karte auslesen (%d neue%s)" % [n, "s Bild" if n == 1 else " Bilder"]
	var f: Dictionary = faults.get(id, {})
	if bool(f.get("broken", false)):
		return "[E] Wildkamera – zerschlagen  flicken (1 Elektronik – du hast %d)" % Inventory.count("electronics")
	if not f.is_empty():
		return "[E] Wildkamera – gerade drehen"
	return "[E] Wildkamera – Bilder ansehen"


func use(id: String) -> void:
	var c := cam(id)
	if c.is_empty():
		return
	if pending(id) == 0 and faults.has(id):
		fix(id)
		return
	read_cam(id, String(c["name"]), c["base"])


func fix(id: String) -> bool:
	var f: Dictionary = faults.get(id, {})
	var c := cam(id)
	if f.is_empty() or c.is_empty():
		return false
	var at := (c["xf"] as Transform3D).origin
	if bool(f.get("broken", false)):
		if not Inventory.remove("electronics", 1):
			EventBus.notify("Die Linse ist zersplittert. Ohne Elektronikteile wird das nichts.", 3.0)
			return false
		SoundBank.hammer_series(self, at, 2)
	else:
		SoundBank.play_at(self, "place", at, -4.0, 1.3)
	faults.erase(id)
	sync_heads()
	return true


## Gehäuse so zeigen, wie es hängt
func sync_heads() -> void:
	for c: Dictionary in cams():
		var head := (c["node"] as Node).find_child("CamHead", true, false) as Node3D
		if head == null:
			continue
		var f: Dictionary = faults.get(c["id"], {})
		var broken := bool(f.get("broken", false))
		head.rotation = Vector3(0.5 if broken else 0.0, deg_to_rad(float(f.get("turn", 0.0))), 0.45 if broken else 0.0)
		var sh := head.get_node_or_null("Smashed") as Node3D
		if sh:
			sh.visible = broken


## Etwas war an der Kamera: verdreht sie oder schlägt sie ein.
func damage(id: String, broken: bool, turn: float) -> void:
	faults[id] = {"broken": broken, "turn": turn}
	last_fault_day = TimeManager.day
	sync_heads()


func _roll_turn(base: Transform3D) -> float:
	var f: Dictionary = data().get("fault", {})
	# manchmal schaut sie danach genau auf die Hütte
	var to := Vector2(-base.origin.x, -base.origin.z)
	if to.length() > 6.0 and to.length() < 70.0 and _rng.randf() < float(f.get("face_house_chance", 0.4)):
		return rad_to_deg(wrapf(atan2(to.x, to.y) - atan2(base.basis.z.x, base.basis.z.z), -PI, PI))
	var r: Array = f.get("turn_deg", [60, 170])
	return _rng.randf_range(float(r[0]), float(r[1])) * (1.0 if _rng.randf() < 0.5 else -1.0)


## Nach ruhigen wie nach unruhigen Nächten: eine Kamera hat etwas abbekommen. Das letzte Bild davor ist ganz nah.
func roll_fault(force_cam: String = "", force_broken: int = -1) -> String:
	var f: Dictionary = data().get("fault", {})
	var day := TimeManager.day
	if force_cam == "" and (day < int(f.get("from_day", 5)) or day - last_fault_day < int(f.get("gap_days", 2)) or _rng.randf() >= float(f.get("chance", 0.3))):
		return ""
	var list := cams().filter(func(c: Dictionary) -> bool: return not faults.has(c["id"]) and (force_cam == "" or c["id"] == force_cam))
	if list.is_empty():
		return ""
	var c: Dictionary = list[_rng.randi() % list.size()]
	var id := String(c["id"])
	var broken := _rng.randf() < float(f.get("broken_share", 0.3)) if force_broken < 0 else force_broken == 1
	var kind := "lens"
	var around: Array = _night_kinds.keys()
	if not around.is_empty() and _rng.randf() < 0.5:
		kind = String(around[_rng.randi() % around.size()])
	var last := _night_shot(kind, day)
	last.merge({"dist": _rng.randf_range(1.7, 2.5), "side": _rng.randf_range(-0.12, 0.12), "heading": "toward"}, true)
	var at := _order(last)
	var turn := 0.0 if broken else _roll_turn(c["base"])
	var keep: Array = []
	for s: Dictionary in shots.get(id, []):
		if _order(s) > at and int(s.get("day", 0)) >= day - 1:
			if broken:
				continue
			s["turn"] = turn
		keep.append(s)
	keep.append(last)
	if not broken and _rng.randf() < 0.6:
		# und danach noch eine Auslösung in die neue Richtung
		var after := _night_shot("empty", day)
		after.merge({"day": last["day"], "hour": last["hour"], "minute": mini(int(last["minute"]) + _rng.randi_range(1, 9), 59), "turn": turn}, true)
		keep.append(after)
	shots[id] = keep
	damage(id, broken, turn)
	return id


# --- Funk -------------------------------------------------------------------------------------------

func in_radio_range(c: Dictionary) -> bool:
	var o := (c["base"] as Transform3D).origin
	return Vector2(o.x, o.z).length() < float((data().get("radio", {}) as Dictionary).get("range", 110.0))


func has_radio() -> bool:
	return cams().any(func(c: Dictionary) -> bool: return bool(c["radio"]))


## Abends: Wild und Leerauslösungen der Funkkameras auf die Nacht verteilen – sie kommen an, wenn sie passieren.
func plan_night() -> void:
	_waiting.clear()
	for c: Dictionary in cams():
		if bool(c["radio"]) and not bool(c["broken"]) and in_radio_range(c):
			for s: Dictionary in _chance_shots(TimeManager.day + 1):
				_waiting.append({"id": c["id"], "at": _order(s), "shot": s})


func _deliver(all: bool = false) -> void:
	var now := TimeManager.day * 24.0 + TimeManager.hour
	var rest: Array = []
	for w: Dictionary in _waiting:
		if not all and float(w["at"]) > now:
			rest.append(w)
			continue
		var c := cam(String(w["id"]))
		if c.is_empty() or bool(c["broken"]):
			continue
		add_shot(String(w["id"]), w["shot"])
		_transmit(c, not all)
	_waiting = rest


func _transmit(c: Dictionary, loud: bool) -> void:
	if not bool(c["radio"]) or not in_radio_range(c):
		return
	radio_new += 1
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if not loud or EventBus.sleeping or pl == null or not Cabin.is_inside(pl.global_position):
		return
	# das Tablet summt auf dem Couchtisch – mehr nicht
	SoundBank.play_rec(get_tree().current_scene, "tablet_buzz", Couch.TABLET_SPOT, 0.0, 14.0)
	get_tree().call_group("couch", "blink")
	buzzes += 1
	if buzzes <= 2:
		EventBus.notify("Das Tablet summt. Die Funkkamera hat etwas geschickt.", 4.0)


## Am Tablet: alles abholen, was die Funkkameras in Reichweite haben
func fetch_radio() -> void:
	for c: Dictionary in cams():
		if bool(c["radio"]) and in_radio_range(c) and pending(String(c["id"])) > 0 and not busy:
			var id := String(c["id"])
			var list: Array = (shots.get(id, []) as Array).duplicate(true)
			shots.erase(id)
			await _develop(list, c["base"], "Wildkamera " + String(c["name"]), "")
	radio_new = 0


func add_shot(id: String, shot: Dictionary) -> void:
	if not shots.has(id):
		shots[id] = []
	var list: Array = shots[id]
	if list.size() < int(data().get("max_per_night", 6)) * 3:
		list.append(shot)


# --- Die Nacht -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_sample -= delta
	if _sample > 0.0:
		return
	_sample = 0.7
	if not auto or not GameState.in_game():
		return
	if not hinted and TimeManager.day >= int(data().get("home_hint_day", 2)) and not TimeManager.is_night() and not home_taken:
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		if pl and not Cabin.is_inside(pl.global_position) and pl.global_position.distance_to(Vector3(0, 0.5, 6)) < 14.0:
			hinted = true
			EventBus.notify(String(data().get("home_hint_text", "")), 5.0)
	if TimeManager.is_night():
		watch(0.7)
		_deliver()


## Echte Sichtungen: ein Wesen im Blickfeld einer Kamera löst aus.
func watch(step: float) -> int:
	var d := data()
	var rng_m := float(d.get("range", 15.0))
	var cone := cos(deg_to_rad(float(d.get("cone_deg", 34.0))))
	var made := 0
	for g: String in CREATURE_GROUPS:
		if not get_tree().get_nodes_in_group(g).is_empty():
			_night_kinds[g] = true
	for c: Dictionary in cams():
		var id := String(c["id"])
		_cool[id] = float(_cool.get(id, 0.0)) - step
		if float(_cool[id]) > 0.0 or bool(c["broken"]):
			continue
		var xf: Transform3D = c["xf"]
		for g: String in CREATURE_GROUPS:
			for n in get_tree().get_nodes_in_group(g):
				var to := (n as Node3D).global_position + Vector3(0, 0.6, 0) - xf.origin
				var dist := to.length()
				if dist > rng_m or dist < 0.8 or xf.basis.z.normalized().dot(to / dist) < cone:
					continue
				var side := xf.basis.x.normalized().dot(to) / maxf(dist, 0.1)
				add_shot(id, {"kind": g, "day": TimeManager.day, "hour": TimeManager.get_hour_int(), "minute": TimeManager.get_minute(),
					"dist": snappedf(dist, 0.1), "side": snappedf(-side, 0.01), "heading": ["cross", "toward", "away"][_rng.randi() % 3], "real": true, "turn": float((faults.get(id, {}) as Dictionary).get("turn", 0.0))})
				_transmit(c, true)
				_lure(c, g)
				_cool[id] = float(d.get("live_cooldown_seconds", 35.0))
				made += 1
				break
			if float(_cool[id]) > 0.0:
				break
	return made


## Den Blitz sieht man nicht. Manche Wesen schon: Dann kommen sie nachsehen.
func _lure(c: Dictionary, group: String) -> void:
	var l: Dictionary = data().get("lure", {})
	if group in l.get("groups", []) and _rng.randf() < float(l.get("chance", 0.35)):
		var xf: Transform3D = c["xf"]
		EventBus.noise_made.emit(xf.origin + xf.basis.z.normalized() * 0.7, float(l.get("radius", 17.0)))


func _on_phase(is_night: bool) -> void:
	if is_night:
		_night_kinds.clear()
		if auto:
			plan_night()
		return
	if auto:
		morning()


## Was zufällig vor eine Linse läuft: Wild, nichts, ganz selten etwas, das nicht sein kann
func _chance_shots(day: int) -> Array:
	var out: Array = []
	var an: Dictionary = data().get("animals", {})
	var odd: Dictionary = data().get("odd", {})
	if WorldState.stage() < int(an.get("until_stage", 3)) and _rng.randf() < float(an.get("chance", 0.6)):
		var kinds: Array = an.get("kinds", ["deer"])
		out.append(_night_shot(String(kinds[_rng.randi() % kinds.size()]), day))
	if _rng.randf() < float(data().get("empty_chance", 0.22)):
		out.append(_night_shot("empty", day))
	if day >= int(odd.get("from_day", 6)) and _rng.randf() < float(odd.get("chance", 0.08)):
		var ok: Array = odd.get("kinds", ["figure"])
		out.append(_night_shot(String(ok[_rng.randi() % ok.size()]), day))
	return out


## Am Morgen: was die Kameras in der Nacht sonst noch aufgenommen haben.
func morning() -> void:
	_deliver(true)
	var d := data()
	var day := TimeManager.day
	if not intro_done and not home_taken:
		intro_done = true
		for s: Dictionary in d.get("intro", []):
			add_shot("home", s.duplicate())
	for c: Dictionary in cams():
		var id := String(c["id"])
		if bool(c["broken"]):
			continue
		var xf: Transform3D = c["xf"]
		var turn := float((faults.get(id, {}) as Dictionary).get("turn", 0.0))
		if not bool(c["radio"]) or not in_radio_range(c):   # die der Funkkameras sind nachts schon angekommen
			for s: Dictionary in _chance_shots(day):
				s["turn"] = turn
				add_shot(id, s)
		# was nachts am Haus war, kam vielleicht auch hier vorbei
		if Vector2(xf.origin.x, xf.origin.z).length() < float(d.get("house_radius", 60.0)):
			for k: String in _night_kinds:
				var has_real := false
				for s: Dictionary in shots.get(id, []):
					has_real = has_real or (String(s.get("kind", "")) == k and int(s.get("day", 0)) >= day - 1)
				if not has_real and _rng.randf() < float(d.get("house_kind_chance", 0.5)):
					var hs := _night_shot(k, day)
					hs["turn"] = turn
					add_shot(id, hs)
					_transmit(c, false)
		# nach Uhrzeit ordnen (roll_fault ordnet danach noch einmal)
		(shots.get(id, []) as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _order(a) < _order(b))
	var hit := roll_fault()
	if hit != "":
		(shots[hit] as Array).sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _order(a) < _order(b))


func _order(s: Dictionary) -> float:
	var h := float(s.get("hour", 0))
	return float(s.get("day", 0)) * 24.0 + h + float(s.get("minute", 0)) / 60.0


func _night_shot(kind: String, day: int) -> Dictionary:
	# Nacht = Abend des Vortags bis früh
	var late := _rng.randf() < 0.35
	var s := {"kind": kind, "day": day - 1 if late else day, "hour": _rng.randi_range(20, 23) if late else _rng.randi_range(0, 5),
		"minute": _rng.randi_range(0, 59), "dist": _rng.randf_range(4.0, 11.0), "side": _rng.randf_range(-0.45, 0.45),
		"heading": ["cross", "cross", "toward", "away"][_rng.randi() % 4]}
	match kind:
		"self": s.merge({"dist": _rng.randf_range(5.0, 8.0), "heading": "away", "hour": _rng.randi_range(1, 4)}, true)
		"figure": s.merge({"dist": _rng.randf_range(9.0, 13.0), "heading": "toward"}, true)
		"wolpertinger": s.merge({"dist": _rng.randf_range(2.6, 4.5), "heading": ["toward", "cross"][_rng.randi() % 2]}, true)
		"figure_close": s.merge({"dist": 2.2, "side": 0.1, "heading": "toward"}, true)
	return s


# --- Auslesen ----------------------------------------------------------------------------------------

static func stamp(s: Dictionary) -> String:
	if s.has("date"):
		return "%s   %02d:%02d" % [String(s["date"]), int(s.get("hour", 0)), int(s.get("minute", 0))]
	var dt := TimeManager.date_of(int(s.get("day", 1)))
	return "%02d.%02d.%d   %02d:%02d" % [int(dt["day"]), int(dt["month"]), int(dt["year"]), int(s.get("hour", 0)), int(s.get("minute", 0))]


## Karte einer Kamera auslesen: neue Bilder aufnehmen und zeigen. Ohne neue Bilder: die alten dieser Kamera.
func read_cam(id: String, cam_name: String, xf: Transform3D) -> void:
	if busy:
		return
	var list: Array = (shots.get(id, []) as Array).duplicate(true)
	shots.erase(id)
	var fresh := await _develop(list, xf, "Wildkamera " + cam_name, "")
	Tasks.flag("trail_read")
	var show: Array = fresh
	if show.is_empty():
		show = album.filter(func(e: Dictionary) -> bool: return String(e.get("cam", "")) == "Wildkamera " + cam_name)
		if show.size() > 12:
			show = show.slice(show.size() - 12)
	TrailCamView.open(self, show, "Wildkamera " + cam_name, fresh.is_empty())
	if _mount:
		_mount.rebuild()


## Wendts Speicherkarte Nr. n (liegt am Meldekasten): Bilder von dort aufnehmen und zeigen.
func read_card(nr: int, xf: Transform3D) -> void:
	if busy:
		return
	var c: Dictionary = (data().get("cards", {}) as Dictionary).get(str(nr), {})
	if c.is_empty():
		return
	var label := String(c.get("label", ""))
	var title := "Wendts Karte %d" % nr
	var show: Array = []
	if cards_read.has(nr):
		show = album.filter(func(e: Dictionary) -> bool: return String(e.get("cam", "")) == title)
	else:
		show = await _develop((c.get("shots", []) as Array).duplicate(true), xf, title, label)
		cards_read.append(nr)
		Tasks.flag("wendt_card")
		Tasks.flag("wendt_card_%d" % nr)
	TrailCamView.open(self, show, title, false, label)


func _develop(list: Array, xf: Transform3D, cam_title: String, label: String) -> Array:
	busy = true
	var out: Array = []
	var bk: Array = data().get("bestiary_kinds", [])
	for s: Dictionary in list:
		var img := await render(turned(xf, float(s.get("turn", 0.0))), s)
		var file := ""
		if img:
			DirAccess.make_dir_recursive_absolute(PhotoCamera.photo_dir())
			file = PhotoCamera.photo_dir() + "wild_%d_%d.jpg" % [Time.get_ticks_msec(), album.size()]
			img.save_jpg(file, 0.8)
		var kind := String(s.get("kind", ""))
		var e := {"file": file, "cam": cam_title, "stamp": stamp(s), "kind": kind, "label": label, "seed": _rng.randi() % 1000}
		album.append(e)
		out.append(e)
		Tasks.flag("trail_" + kind)
		if kind in bk:
			Tasks.flag("trail_any_creature")
			# ein Bild zählt als Sichtung: der Steckbrief des Wesens wird bekannt
			Bestiary.note(kind + "_seen")
	while album.size() > int(data().get("album_max", 60)):
		album.pop_front()
	busy = false
	if not out.is_empty():
		Bestiary.changed.emit()
	return out


## Ein Bild aufnehmen: von der Linse aus, das Wesen nur für diese Aufnahme hingestellt. Ohne Grafik (Tests) → null.
func render(xf: Transform3D, shot: Dictionary) -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var d := data()
	var vp := SubViewport.new()
	var sz: Array = d.get("photo_size", [640, 480])
	vp.size = Vector2i(sz[0], sz[1])
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.world_3d = get_world_3d()
	var cam := Camera3D.new()
	var phantom := 1 << (Surveillance.PHANTOM_LAYER - 1)
	cam.cull_mask = (0xFFFFF & ~PlayerHands.HANDS_LAYER & ~Changeling.MASK_LAYER) | phantom
	cam.fov = float(d.get("fov", 58.0))
	cam.near = 0.08
	cam.far = 70.0
	cam.environment = ir_environment()
	vp.add_child(cam)
	add_child(vp)
	# Linse blickt nach +z der Kamera; Camera3D blickt nach -z
	cam.global_transform = Transform3D(xf.basis.orthonormalized() * Basis(Vector3.UP, PI), xf.origin)
	cam.current = true
	var staged := stage(xf, shot, phantom)
	await RenderingServer.frame_post_draw
	for n in staged:
		if is_instance_valid(n):
			n.queue_free()
	if not is_instance_valid(vp):
		return null
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img:
		img.convert(Image.FORMAT_RGB8)
	return img


static func ir_environment() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	# viel Umgebungslicht, wenig Belichtung: Sonne und Schatten des Tages fallen kaum noch auf
	e.ambient_light_energy = 4.0
	e.tonemap_exposure = 0.26
	e.fog_enabled = true
	e.fog_light_color = Color.BLACK
	e.fog_density = 0.13
	e.fog_sky_affect = 1.0
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	return e


# --- Aufstellen für die Aufnahme ---------------------------------------------------------------------

func _spot(xf: Transform3D, dist: float, side: float) -> Vector3:
	var fwd := xf.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var right := Vector3(-fwd.z, 0, fwd.x)
	var p := xf.origin + fwd * dist + right * side * dist
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3.0, 0), p - Vector3(0, 8.0, 0))
	var pl := get_tree().get_first_node_in_group("player") as CollisionObject3D
	if pl:
		q.exclude = [pl.get_rid()]
	var hit := space.intersect_ray(q)
	p.y = (hit["position"] as Vector3).y if not hit.is_empty() else Terrain.height_at(p.x, p.z)
	return p


func _yaw(xf: Transform3D, at: Vector3, heading: String, side: float) -> float:
	var to_cam := xf.origin - at
	var base := atan2(to_cam.x, to_cam.z)
	match heading:
		"toward": return base
		"away": return base + PI
	return base + (PI * 0.5 if side <= 0.0 else -PI * 0.5)


static func _layers(n: Node, mask: int, transparency: float = 0.0) -> void:
	for v in n.find_children("*", "VisualInstance3D", true, false):
		(v as VisualInstance3D).layers = mask
		if transparency > 0.0 and v is GeometryInstance3D:
			(v as GeometryInstance3D).transparency = transparency
	for c in n.find_children("*", "CollisionObject3D", true, false):
		c.queue_free()


## Ein Mensch aus einfachen Formen, mit Knien und Ellbogen (für körnige Nachtbilder reicht das).
## look: wendt (Jacke, Hut, Rucksack) | stefanie (langer Mantel, Haar) | suit (Schutzanzug, Haube) | plain
## pose: stand | walk | run. Blick nach +z.
static func person(mask: int, look: String, pose: String) -> Node3D:
	# Christians Figuren (20.12.): Wendt, Stefanie, Mann im Schutzanzug – stehen fest in ihrer Haltung, darum beim Gehen/Rennen
	# nur vorgeneigt (das Verwischen macht `stage`)
	var mid := String({"wendt": "person_wendt", "stefanie": "person_stefanie", "suit": "person_suit"}.get(look, ""))
	if mid != "" and ResourceLoader.exists(String(VehicleModel.cfg(mid).get("file", ""))):
		var mroot := Node3D.new()
		var lean := Node3D.new()
		mroot.add_child(lean)
		VehicleModel.build(lean, mid, false)
		lean.rotation_degrees.x = {"stand": 0.0, "walk": 3.0, "run": 13.0}.get(pose, 0.0) as float
		_layers(mroot, mask)
		return mroot
	var root := Node3D.new()
	var tone := {"wendt": 0.3, "stefanie": 0.6, "suit": 0.78, "plain": 0.34}.get(look, 0.3) as float
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(tone, tone, tone)
	cloth.roughness = 1.0
	var dark := cloth.duplicate() as StandardMaterial3D
	dark.albedo_color = Color(tone * 0.45, tone * 0.45, tone * 0.45)
	var skin := cloth.duplicate() as StandardMaterial3D
	skin.albedo_color = Color(0.82, 0.82, 0.82)
	var slim := 0.88 if look == "stefanie" else (1.12 if look == "suit" else 1.0)
	var body := Node3D.new()
	root.add_child(body)
	body.rotation_degrees.x = {"stand": 0.0, "walk": 5.0, "run": 15.0}.get(pose, 0.0) as float
	body.position.y = 0.93 if pose != "run" else 0.88
	# Rumpf (Hüfte = Ursprung von body), Kopf
	BuildKit.cylinder(body, 0.16 * slim, 0.58, Vector3(0, 0.3, 0), cloth, false, Vector3.ZERO, 0.19 * slim, 10)
	BuildKit.sphere(body, 0.19 * slim, Vector3(0, 0.56, 0), cloth, Vector3(1, 0.5, 0.75), 8)
	BuildKit.cylinder(body, 0.05, 0.1, Vector3(0, 0.66, 0.01), skin, false, Vector3.ZERO, -1.0, 6)
	BuildKit.sphere(body, 0.105, Vector3(0, 0.8, 0.015), skin if look != "suit" else cloth, Vector3(0.92, 1.1, 1.0), 10)
	match look:
		"wendt":
			BuildKit.cylinder(body, 0.19, 0.015, Vector3(0, 0.87, 0.02), dark, false, Vector3.ZERO, -1.0, 12)
			BuildKit.cylinder(body, 0.105, 0.1, Vector3(0, 0.92, 0.015), dark, false, Vector3.ZERO, 0.095, 10)
			BuildKit.box(body, Vector3(0.3, 0.42, 0.16), Vector3(0, 0.32, -0.2), dark, false)
		"stefanie":
			BuildKit.cylinder(body, 0.18, 0.62, Vector3(0, -0.2, 0), cloth, false, Vector3.ZERO, 0.27, 10)
			BuildKit.sphere(body, 0.12, Vector3(0, 0.8, -0.03), dark, Vector3(1.0, 1.15, 1.0), 8)
			BuildKit.sphere(body, 0.1, Vector3(0, 0.62, -0.08), dark, Vector3(1.0, 1.6, 0.6), 8)
		"suit":
			BuildKit.sphere(body, 0.15, Vector3(0, 0.8, 0.0), cloth, Vector3(1, 1.1, 1.05), 10)
			BuildKit.box(body, Vector3(0.17, 0.09, 0.02), Vector3(0, 0.81, 0.145), dark, false)
			BuildKit.box(body, Vector3(0.24, 0.3, 0.12), Vector3(0, 0.34, -0.2), cloth, false)
	# Gliedmaßen: [Ansatz, Winkel oben, Winkel unten] je Seite; Winkel in Grad, + = nach vorn
	var legs := {"stand": [[2.0, 2.0], [-2.0, 2.0]], "walk": [[24.0, 8.0], [-20.0, 28.0]], "run": [[58.0, 75.0], [-28.0, 85.0]]}.get(pose, []) as Array
	var arms := {"stand": [[3.0, 8.0], [-3.0, 8.0]], "walk": [[-20.0, 18.0], [22.0, 22.0]], "run": [[-45.0, 85.0], [50.0, 95.0]]}.get(pose, []) as Array
	for i in 2:
		var sx := -1.0 if i == 0 else 1.0
		# Bein: Oberschenkel 0,46, Unterschenkel 0,46 (Knie beugt nach hinten)
		var hip := Node3D.new()
		hip.position = Vector3(sx * 0.095 * slim, 0.0, 0)
		hip.rotation_degrees.x = -float(legs[i][0])
		body.add_child(hip)
		BuildKit.cylinder(hip, 0.075 * slim, 0.46, Vector3(0, -0.23, 0), cloth if look != "stefanie" else dark, false, Vector3.ZERO, 0.085 * slim, 8)
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.46, 0)
		knee.rotation_degrees.x = float(legs[i][1])
		hip.add_child(knee)
		BuildKit.cylinder(knee, 0.055 * slim, 0.44, Vector3(0, -0.22, 0), cloth if look != "stefanie" else dark, false, Vector3.ZERO, 0.07 * slim, 8)
		BuildKit.box(knee, Vector3(0.09, 0.08, 0.24), Vector3(0, -0.44, 0.05), dark, false)
		# Arm: Oberarm 0,3, Unterarm 0,28 (Ellbogen beugt nach vorn)
		var sh := Node3D.new()
		sh.position = Vector3(sx * 0.22 * slim, 0.52, 0)
		sh.rotation_degrees.x = -float(arms[i][0])
		sh.rotation_degrees.z = sx * 5.0
		body.add_child(sh)
		BuildKit.cylinder(sh, 0.05 * slim, 0.3, Vector3(0, -0.15, 0), cloth, false, Vector3.ZERO, 0.06 * slim, 8)
		var el := Node3D.new()
		el.position = Vector3(0, -0.3, 0)
		el.rotation_degrees.x = -float(arms[i][1])
		sh.add_child(el)
		BuildKit.cylinder(el, 0.04 * slim, 0.27, Vector3(0, -0.135, 0), cloth, false, Vector3.ZERO, 0.048 * slim, 8)
		BuildKit.sphere(el, 0.045, Vector3(0, -0.3, 0), skin if look != "suit" else dark, Vector3(0.8, 1.2, 1.0), 6)
	_layers(root, mask)
	return root


## Modell so hinstellen, dass die Füße am Boden sind und die Höhe stimmt (nach Knochen gemessen, in der gezeigten Haltung).
static func _fit(holder: Node3D, h: float) -> void:
	var inner := holder.get_child(0) as Node3D
	var lo := INF
	var hi := -INF
	for sk in holder.find_children("*", "Skeleton3D", true, false):
		var s := sk as Skeleton3D
		var rel := holder.global_transform.affine_inverse() * s.global_transform
		for i in s.get_bone_count():
			var y := (rel * s.get_bone_global_pose(i).origin).y
			lo = minf(lo, y)
			hi = maxf(hi, y)
	if hi - lo < 0.01:
		for mi in holder.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var bb := (holder.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
			lo = minf(lo, bb.position.y)
			hi = maxf(hi, bb.end.y)
		if hi - lo < 0.01:
			return
		inner.scale *= h / (hi - lo)
		inner.position.y -= lo * h / (hi - lo)
		return
	# Knochen reichen von den Knöcheln bis in den Kopf: etwa 90 % der Körperhöhe
	var k := h * 0.9 / (hi - lo)
	inner.scale *= k
	inner.position.y += h * 0.05 - lo * k


func _model(kind: String, mask: int) -> Node3D:
	var d := data()
	var path := String((d.get("models", {}) as Dictionary).get(kind, ""))
	if path == "" or not ResourceLoader.exists(path):
		return null
	var n := (load(path) as PackedScene).instantiate() as Node3D
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).extra_cull_margin = 3.0
	var holder := Node3D.new()
	holder.set_meta("height", float((d.get("heights", {}) as Dictionary).get(kind, 1.0)))
	holder.add_child(n)
	for ap in n.find_children("*", "AnimationPlayer", true, false):
		var p := ap as AnimationPlayer
		var list := p.get_animation_list()
		var pick := ""
		for want: String in ["Walk Forward", "Walk", "walk", "Idle"]:
			if p.has_animation(want):
				pick = want
				break
		if pick == "" and not list.is_empty():
			pick = list[0]
		if pick != "":
			p.play(pick)
			p.seek(_rng.randf() * p.get_animation(pick).length, true)
			p.pause()
	_layers(holder, mask)
	return holder


## Stellt hin, was auf dem Bild sein soll. Rückgabe: die Knoten (werden nach der Aufnahme entfernt).
func stage(xf: Transform3D, shot: Dictionary, mask: int) -> Array:
	var kind := String(shot.get("kind", "empty"))
	var dist := float(shot.get("dist", 7.0))
	var side := float(shot.get("side", 0.0))
	var heading := String(shot.get("heading", "cross"))
	var out: Array = []
	var at := _spot(xf, dist, side)
	var yaw := _yaw(xf, at, heading, side)

	var put := func(n: Node3D, pos: Vector3, y: float) -> void:
		if n == null:
			return
		add_child(n)
		n.global_position = pos
		n.rotation.y = y
		if n.has_meta("height"):
			_fit(n, float(n.get_meta("height")))
		out.append(n)
	match kind:
		"empty":
			pass
		"lens":
			# etwas hängt direkt vor der Linse: dunkel, unscharf, füllt das halbe Bild
			var blob := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.16
			sm.height = 0.34
			blob.mesh = sm
			var bm := StandardMaterial3D.new()
			bm.albedo_color = Color(0.05, 0.05, 0.05)
			bm.roughness = 0.3
			blob.material_override = bm
			blob.layers = mask
			var eye := MeshInstance3D.new()
			var em := SphereMesh.new()
			em.radius = 0.028
			em.height = 0.056
			eye.mesh = em
			eye.material_override = BuildKit.emissive_mat(Color.WHITE, 3.0)
			eye.position = Vector3(0.03, 0.02, -0.15)
			eye.layers = mask
			blob.add_child(eye)
			put.call(blob, xf.origin + xf.basis.z.normalized() * 0.3 + xf.basis.x.normalized() * 0.12 + Vector3(0, 0.04, 0), atan2(-xf.basis.z.x, -xf.basis.z.z) + PI)
		"wendt", "wendt_walk":
			put.call(person(mask, "wendt", "run" if kind == "wendt" else "walk"), at, yaw)
			if kind == "wendt":
				# er rennt: zwei blasse Nachbilder hinter ihm
				for i in 2:
					var ghost := person(mask, "wendt", "run")
					_layers(ghost, mask, 0.6 + 0.2 * i)
					put.call(ghost, at - Vector3(sin(yaw), 0, cos(yaw)) * (0.16 * (i + 1)), yaw)
		"stefanie":
			put.call(person(mask, "stefanie", "walk"), at, yaw)
		"self":
			put.call(person(mask, "plain", "stand"), at, yaw)
		"figure", "figure_close":
			# lang, schmal, ganz schwarz – steht nur da
			var fig := Unease.figure(mask)
			fig.scale = Vector3(1.0, 1.08, 1.0)
			put.call(fig, at, yaw)
		"company":
			for i in 3:
				var p := _spot(xf, dist + i * 0.5, side + (i - 1) * 0.2)
				put.call(person(mask, "suit", "walk"), p, yaw)
				# Stirnlampen: kleine, grelle Punkte
				var lamp := MeshInstance3D.new()
				var lm := SphereMesh.new()
				lm.radius = 0.035
				lm.height = 0.07
				lamp.mesh = lm
				lamp.material_override = BuildKit.emissive_mat(Color.WHITE, 6.0)
				lamp.layers = mask
				put.call(lamp, p + Vector3(0, 1.84, 0) + Vector3(sin(yaw), 0, cos(yaw)) * 0.14, 0.0)
				if i == 1 and bool(shot.get("crate", true)):
					# lange Kiste, zu zweit getragen
					var crate := BuildKit.box(self, Vector3(0.4, 0.3, 1.5), Vector3.ZERO, BuildKit.color_mat(Color(0.5, 0.5, 0.5), 0.6), false)
					crate.layers = mask
					crate.global_position = p + Vector3(0, 0.75, 0) + Vector3(cos(yaw), 0, -sin(yaw)) * 0.45
					crate.rotation.y = yaw
					out.append(crate)
		"unknown":
			# groß, am Bildrand, verwischt – man erkennt nicht, was es ist; ein Wolf ist es nicht
			for i in 5:
				var m := _model("mauler", mask)
				if m == null:
					break
				_layers(m, mask, 0.45 + 0.1 * i)
				var off := (xf.basis.x.normalized() * (0.4 * i)) * (-1.0 if side > 0.0 else 1.0)
				m.set_meta("height", float((data().get("heights", {}) as Dictionary).get("mauler", 1.55)) * 1.3)
				put.call(m, at + off, yaw)
		_:
			var m := _model(kind, mask)
			if m == null:
				m = Unease.figure(mask)
			put.call(m, at, yaw)
	return out
