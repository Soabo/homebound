class_name Xmas
extends Node3D
## Weihnachten (Christian 20.12.2026). Der Advent liegt mitten im Spiel: Kranz, Kalender der Kinder, Christbaum, Geschenke,
## Lichterkette an der Gred, Lichter draußen, Nikolausabend – und stille Abweichungen dazu (nie kommentiert).
## Werte und alle Texte: data/xmas/xmas.json. Stücke zum Anfassen: XmasPiece. Lichter an fremden Orten: XmasGlow.

const DATA_PATH := "res://data/xmas/xmas.json"

static var current: Xmas

var auto: bool = true            ## in Tests aus: nichts passiert von selbst
var out: bool = false            ## Sachen aus der Truhe geholt
var wreath_lit: int = 0          ## vom Spieler angezündete Kerzen
var wreath_extra: int = 0        ## Abweichung: so viele brennen zusätzlich
var wreath_fifth: bool = false   ## Abweichung: eine fünfte Kerze steckt im Kranz
var cal_opened: Array = []       ## geöffnete Türchen (1..24)
var cal_odd: Dictionary = {}     ## Türchen (als Text) → Zusatz („“ = stand nur schon offen)
var tree_stage: int = 0          ## 0 keiner, 1 geschlagen, 2 steht
var ornaments: int = 0
var tree_lit: bool = false
var tree_odd: bool = false       ## Abweichung: eine Kugel mehr
var gifts_opened: Array = []
var boots: int = 0               ## 0 keine, 1 stehen da, 2 geleert
var porch_on: bool = false
var hints: Array = []
var _odd_day: int = -1           ## für diesen Tag steht noch eine Abweichung aus (wird angewandt, wenn keiner hinsieht)
var _niko_done: int = -1
var _pieces: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _check: float = 2.0


static func data() -> Dictionary:
	return DataDB.load_json(DATA_PATH)


## Wie viele Adventssonntage waren schon (0..4)?
static func advent_count(day: int = -1) -> int:
	var d := TimeManager.day if day < 0 else day
	var n := 0
	for a in data().get("advent_days", []):
		if d >= int(a):
			n += 1
	return n


## Türchen, das heute dran ist (0 = noch nicht Dezember, höchstens 24).
static func door_today(day: int = -1) -> int:
	var d := TimeManager.day if day < 0 else day
	return clampi(d - int(data().get("calendar", {}).get("first_day", 16)) + 1, 0, 24)


static func carol_time() -> bool:
	var c: Dictionary = data().get("carolers", {})
	return TimeManager.day >= int(c.get("from_day", 14)) and TimeManager.day <= int(c.get("until_day", 45))


func persist_key() -> String:
	return "xmas"


func get_state() -> Dictionary:
	return {"out": out, "wl": wreath_lit, "we": wreath_extra, "w5": wreath_fifth, "co": cal_opened.duplicate(), "cx": cal_odd.duplicate(),
		"ts": tree_stage, "or": ornaments, "tl": tree_lit, "to": tree_odd, "go": gifts_opened.duplicate(), "bo": boots, "po": porch_on,
		"hi": hints.duplicate(), "od": _odd_day, "nk": _niko_done}


func set_state(s: Dictionary) -> void:
	out = bool(s.get("out", false))
	wreath_lit = int(s.get("wl", 0))
	wreath_extra = int(s.get("we", 0))
	wreath_fifth = bool(s.get("w5", false))
	cal_opened = (s.get("co", []) as Array).map(func(v: Variant) -> int: return int(v))
	cal_odd = (s.get("cx", {}) as Dictionary).duplicate()
	tree_stage = int(s.get("ts", 0))
	ornaments = int(s.get("or", 0))
	tree_lit = bool(s.get("tl", false))
	tree_odd = bool(s.get("to", false))
	gifts_opened = (s.get("go", []) as Array).map(func(v: Variant) -> int: return int(v))
	boots = int(s.get("bo", 0))
	porch_on = bool(s.get("po", false))
	hints = (s.get("hi", []) as Array).duplicate()
	_odd_day = int(s.get("od", -1))
	_niko_done = int(s.get("nk", -1))
	refresh()


func _ready() -> void:
	name = "Xmas"
	current = self
	add_to_group("persistent")
	_rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--night-test") or a.begins_with("--walk-test") or a.begins_with("--screenshot-tour"):
			auto = false
	_build()
	GameState.restore(self)
	TimeManager.day_changed.connect(_on_day)
	refresh()


func _build() -> void:
	var d := data()
	var y := Cabin.FLOOR_Y
	var w: Array = d["wreath"]["pos"]
	_add("wreath", Vector3(w[0], y + float(w[1]), w[2]))
	var c: Array = d["calendar"]["pos"]
	_add("calendar", Vector3(c[0], y + float(c[1]), c[2]))
	var t: Dictionary = d["tree"]
	var sp: Array = t["spot"]
	_add("tree", Vector3(sp[0], y, sp[2]))
	var fp: Array = t["fir_pos"]
	_add("fir", Creature._ground(Vector3(fp[0], 0, fp[1])))
	var gl: Array = d["gifts"]["list"]
	for i in gl.size():
		var a := -0.9 + i * 0.9
		# im Bogen vor dem Baum (vorher lagen das erste und das dritte auf demselben Fleck)
		_add("gift", Vector3(float(sp[0]) + sin(a) * 0.62, y, float(sp[2]) - 0.3 - cos(a) * 0.45), i)
	var b: Array = d["nikolaus"]["boots_pos"]
	_add("boots", Vector3(b[0], y, b[2]))
	_add("porch", Vector3(-4.75, y + 1.25, Cabin.HALF_Z + 0.16))


func _add(kind: String, pos: Vector3, index: int = 0) -> void:
	var p := XmasPiece.new()
	p.kind = kind
	p.index = index
	p.name = "Xmas_%s%s" % [kind, ("_%d" % index) if kind == "gift" else ""]
	p.position = pos
	add_child(p)
	_pieces[p.name] = p


func piece(kind: String, index: int = 0) -> XmasPiece:
	return _pieces.get("Xmas_%s%s" % [kind, ("_%d" % index) if kind == "gift" else ""]) as XmasPiece


## Alles neu zeigen (nach Laden, nach jeder Änderung).
func refresh() -> void:
	for p: XmasPiece in _pieces.values():
		p.rebuild()


# --- Truhe ---------------------------------------------------------------------------------------

func can_take_out() -> bool:
	return not out and TimeManager.day >= int(data().get("out_from_day", 12))


## Von der Truhe auf dem Dachboden: Kranz, Kalender, Lichterkette hinuntertragen.
func take_out() -> void:
	out = true
	Tasks.flag("xmas_out")
	EventBus.notify(String(data().get("out_text", "")), 6.0)
	refresh()


# --- Kranz ---------------------------------------------------------------------------------------

func wreath_burning() -> int:
	return wreath_lit + wreath_extra


func wreath_light() -> void:
	if wreath_lit < advent_count():
		wreath_lit += 1
		Tasks.flag("xmas_candle_%d" % wreath_lit)
		SoundBank.play_at(self, "pickup", piece("wreath").global_position, -8.0)
		refresh()


func wreath_blow() -> void:
	wreath_lit = 0
	wreath_extra = 0
	refresh()


# --- Kalender ------------------------------------------------------------------------------------

## Nächstes Türchen, das man öffnen darf (0 = keins).
func next_door() -> int:
	for n in range(1, door_today() + 1):
		if not cal_opened.has(n):
			return n
	return 0


func door_stands_open(n: int) -> bool:
	return cal_opened.has(n) or cal_odd.has(str(n))


func open_door() -> void:
	var n := next_door()
	if n == 0:
		return
	var doors: Array = data()["calendar"]["doors"]
	var e: Dictionary = doors[n - 1]
	cal_opened.append(n)
	Tasks.flag("xmas_door")
	var text := "Türchen %d. %s" % [n, String(e.get("text", ""))]
	var extra := String(cal_odd.get(str(n), ""))
	if extra != "":
		text += "  " + extra
	if e.has("item"):
		var got := Inventory.add(String(e["item"]), int(e.get("count", 1)))
		if got > 0:
			text += "  (%s +%d)" % [DataDB.item(String(e["item"])).get("name", e["item"]), got]
	EventBus.notify(text, 7.0)
	SoundBank.play_at(self, "pickup", piece("calendar").global_position, -8.0)
	refresh()


# --- Christbaum ----------------------------------------------------------------------------------

func fir_available() -> bool:
	return out and tree_stage == 0 and TimeManager.day >= int(data()["tree"].get("from_day", 28))


func cut_fir() -> void:
	var t: Dictionary = data()["tree"]
	if Inventory.count("axe") <= 0:
		EventBus.notify(String(t.get("need_axe_text", "")), 2.5)
		return
	tree_stage = 1
	Tasks.flag("xmas_tree_cut")
	SoundBank.play_at(self, "wood_crack", piece("fir").global_position + Vector3(0, 0.4, 0), 0.0)
	EventBus.notify(String(t.get("cut_text", "")), 4.0)
	refresh()


func tree_step() -> void:
	var t: Dictionary = data()["tree"]
	var steps: Array = t.get("ornament_steps", [])
	if tree_stage == 1:
		tree_stage = 2
		Tasks.flag("xmas_tree")
		EventBus.notify(String(t.get("place_text", "")), 3.5)
	elif tree_stage == 2 and ornaments < steps.size():
		EventBus.notify(String(steps[ornaments]), 5.0)
		ornaments += 1
		if ornaments >= steps.size():
			Tasks.flag("xmas_tree_done")
	elif tree_stage == 2:
		tree_lit = not tree_lit
		SoundBank.play_at(self, "pickup", piece("tree").global_position + Vector3(0, 1.0, 0), -8.0)
	refresh()


func tree_decorated() -> bool:
	return tree_stage == 2 and ornaments >= (data()["tree"].get("ornament_steps", []) as Array).size()


# --- Geschenke -----------------------------------------------------------------------------------

func gifts_there() -> bool:
	return tree_stage == 2 and TimeManager.day >= int(data()["gifts"].get("day", 39))


func open_gift(i: int) -> void:
	if gifts_opened.has(i):
		return
	var g: Dictionary = (data()["gifts"]["list"] as Array)[i]
	gifts_opened.append(i)
	Tasks.flag("xmas_gift")
	var text := String(g.get("text", ""))
	if g.has("item"):
		var got := Inventory.add(String(g["item"]), int(g.get("count", 1)))
		if got > 0:
			text += "  (%s +%d)" % [DataDB.item(String(g["item"])).get("name", g["item"]), got]
	EventBus.notify(text, 7.0)
	SoundBank.play_at(self, "pickup", piece("gift", i).global_position, -6.0)
	refresh()


# --- Lichterkette, Stiefel -------------------------------------------------------------------------

func porch_burning() -> bool:
	return out and porch_on and PowerManager.has_power()


func toggle_porch() -> void:
	porch_on = not porch_on
	SoundBank.play_at(self, "switch", piece("porch").global_position, -6.0)
	if porch_on and not PowerManager.has_power():
		EventBus.notify("Kein Strom.", 2.0)
	refresh()


func take_boots() -> void:
	if boots != 1:
		return
	var n: Dictionary = data()["nikolaus"]
	boots = 2
	Tasks.flag("xmas_boots")
	for it: Array in n.get("items", []):
		Inventory.add(String(it[0]), int(it[1]))
	var text := String(n.get("take_text", ""))
	if Inventory.count("perchten_bell") <= 0 and _rng.randf() < float(n.get("bell_chance", 0.5)):
		if Inventory.add("perchten_bell", 1) > 0:
			text += "  " + String(n.get("bell_text", ""))
	EventBus.notify(text, 7.0)
	refresh()


# --- Ablauf über die Tage ---------------------------------------------------------------------------

func _on_day(_d: int) -> void:
	# Kerzen brennen über Nacht herunter
	wreath_lit = 0
	wreath_extra = 0
	tree_lit = false
	_odd_day = TimeManager.day
	refresh()


func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0:
		return
	_check = 2.0
	if not auto or not GameState.in_game() or GameState.dead:
		return
	var d := data()
	var day := TimeManager.day
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null:
		return
	var home := Cabin.is_inside(pl.global_position)
	# Hinweise (einmal, daheim, am Tag)
	if home and not TimeManager.is_night():
		if not out and day >= int(d.get("hint_day", 14)) and not hints.has("out"):
			hints.append("out")
			EventBus.notify(String(d.get("hint_text", "")), 5.0)
		var t: Dictionary = d["tree"]
		if out and tree_stage == 0 and day >= int(t.get("from_day", 28)) and not hints.has("tree") and t.has("hint_text"):
			hints.append("tree")
			EventBus.notify(String(t["hint_text"]), 6.0)
	# Abweichungen: nur, wenn keiner hinsieht (Spieler schläft oder ist nicht in der Stube)
	if _odd_day == day and out and (EventBus.sleeping or not _in_stube(pl)):
		_odd_day = -1
		roll_odd()
	_nikolaus(pl)


func _in_stube(pl: Player) -> bool:
	var p := pl.global_position
	return absf(p.x) < Cabin.HALF_X and absf(p.z) < Cabin.HALF_Z and p.y > Cabin.FLOOR_Y - 0.3 and p.y < Cabin.WALL_TOP


## Stille Abweichungen für heute würfeln (Kranz, Kalender, Baum). force = bestimmte Art erzwingen (Tests/Vorschau).
func roll_odd(force: String = "") -> void:
	var d := data()
	var day := TimeManager.day
	var w: Dictionary = d["wreath"]
	if force == "wreath_extra" or (force == "" and day >= int(w.get("odd_from_day", 16)) and advent_count() >= 1 and _rng.randf() < float(w.get("odd_extra_chance", 0.16))):
		# morgens brennt eine Kerze, die keiner angezündet hat – manchmal eine mehr, als es Sonntage waren
		wreath_extra = 1 if force != "" or _rng.randf() < 0.7 else mini(advent_count() + 1, 4) - wreath_lit
	if force == "wreath_fifth" or (force == "" and not wreath_fifth and advent_count() >= 2 and _rng.randf() < float(w.get("odd_fifth_chance", 0.05))):
		wreath_fifth = true
	elif force == "" and wreath_fifth and _rng.randf() < 0.5:
		wreath_fifth = false
	var c: Dictionary = d["calendar"]
	var n := door_today()
	if force == "door" or (force == "" and n >= int(c.get("odd_from_door", 4)) and not cal_opened.has(n) and _rng.randf() < float(c.get("odd_open_chance", 0.2))):
		var extra := ""
		var pool: Array = c.get("odd_extra", [])
		if not pool.is_empty() and (force != "" or _rng.randf() < float(c.get("odd_extra_chance", 0.35))):
			extra = String(pool[_rng.randi() % pool.size()])
		if n > 0:
			cal_odd[str(n)] = extra
	var t: Dictionary = d["tree"]
	if tree_decorated():
		if force == "ornament" or (force == "" and not tree_odd and day >= int(t.get("odd_from_day", 30)) and _rng.randf() < float(t.get("odd_ornament_chance", 0.14))):
			tree_odd = true
		elif force == "" and tree_odd and _rng.randf() < 0.4:
			tree_odd = false
		if force == "tree_lit" or (force == "" and _rng.randf() < float(t.get("odd_lights_chance", 0.1))):
			tree_lit = true
	refresh()


## Nikolausabend (5. auf 6.12.): der Schellenbalg kommt ans Haus; am Morgen stehen Stiefel vor der Tür.
func _nikolaus(pl: Player) -> void:
	var n: Dictionary = data()["nikolaus"]
	var nd := int(n.get("day", 20))
	var day := TimeManager.day
	if day == nd and TimeManager.hour >= 22.0 and _niko_done < 0:
		_niko_done = 0
		var pd: Node = ThreatDirector.get("percht")
		if pd and Vector2(pl.global_position.x, pl.global_position.z).length() < 120.0 and not is_instance_valid(pd.get("current")):
			pd.call("spawn_now", "house")
	if day == nd + 1 and boots == 0 and not TimeManager.is_night() and (EventBus.sleeping or Cabin.is_inside(pl.global_position)) \
			and pl.global_position.distance_to(piece("boots").global_position) > 4.0:
		boots = 1
		refresh()
