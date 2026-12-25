class_name BugMarker
extends CanvasLayer
## Fehler-Taste (F8, Christian 18.12.): merkt sich, was gerade nicht stimmt – Bild, Ort, Blickrichtung und das Teil,
## auf das man schaut – in `user://fehler/` (Windows: %APPDATA%\Godot\app_userdata\Homebound\fehler – der Ordner behält den alten Namen).
## Ablauf: F8 → Bild wird sofort gemacht, das Spiel hält an, eine Zeile „Was stimmt nicht?“ (Enter = speichern,
## Esc = ohne Text speichern). Pause-Menü: Knopf packt alles in `fehler.zip` und öffnet den Ordner.
## Jeder Bericht = `fehler_NNN.jpg` + ein Block in `fehler.txt` (letzte Zeile des Blocks = dieselben Angaben als JSON).

const DIR := "user://fehler"
const LOG := "user://fehler/fehler.txt"
const ZIP := "user://fehler/fehler.zip"
## Bilder höchstens so breit (Christians Bildschirm hat 5120 Punkte – das wären riesige Dateien)
const MAX_WIDTH := 2560
## So weit reicht die Suche nach dem angeschauten Teil
const LOOK_RANGE := 80.0
## So viele sichtbare Teile entlang des Blicks werden notiert (nächstes zuerst)
const LOOK_HITS := 5
## Teile, die größer sind (Gelände, Himmel, Wasserflächen), zählen nicht als „angeschaut“
const BIG_PART := 70.0

static var current: BugMarker

var _box: PanelContainer
var _edit: LineEdit
var _pending: Dictionary = {}
var _pending_image: Image
var _mouse_before: int = Input.MOUSE_MODE_CAPTURED
var _was_paused: bool = false


func _ready() -> void:
	name = "BugMarker"
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	current = self
	_box = PanelContainer.new()
	_box.add_theme_stylebox_override("panel", UiStyle.paper(0.92, 6, 18))
	_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_box.position = Vector2(-360, -190)
	_box.custom_minimum_size = Vector2(720, 0)
	_box.visible = false
	add_child(_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_box.add_child(v)
	UiStyle.label(v, "ui_bold", 22, UiStyle.EMBER, "Fehler gemerkt – was stimmt hier nicht?")
	_edit = LineEdit.new()
	_edit.placeholder_text = "z. B. „Schild leuchtet“, „Kiste schwebt“, „komme nicht durch die Tür“"
	_edit.add_theme_font_size_override("font_size", 20)
	_edit.text_submitted.connect(func(_t: String) -> void: _finish(true))
	v.add_child(_edit)
	UiStyle.label(v, "ui", 16, UiStyle.INK, "Enter = speichern  ·  Esc = ohne Text speichern  ·  Schau dabei direkt auf das Teil.")


func _exit_tree() -> void:
	if current == self:
		current = null


func _input(event: InputEvent) -> void:
	if _box.visible:
		if event.is_action_pressed("pause_menu"):
			get_viewport().set_input_as_handled()
			_finish(false)
		return
	if event.is_action_pressed("bug_mark"):
		get_viewport().set_input_as_handled()
		_begin()


func _begin() -> void:
	# erst das Bild (ohne das Eingabefeld), dann die Angaben – beides vom selben Augenblick
	_pending_image = get_viewport().get_texture().get_image() if DisplayServer.get_name() != "headless" else null
	_pending = gather(get_tree())
	_was_paused = get_tree().paused
	_mouse_before = Input.mouse_mode
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_edit.text = ""
	_box.visible = true
	_edit.grab_focus()


func _finish(with_text: bool) -> void:
	_box.visible = false
	var nr := save_report(_pending, _edit.text.strip_edges() if with_text else "", _pending_image)
	_pending_image = null
	get_tree().paused = _was_paused
	Input.mouse_mode = _mouse_before as Input.MouseMode
	EventBus.notify("Fehler %d gemerkt. (Pause → „Fehlerberichte“ öffnet den Ordner.)" % nr, 4.0)


# --- Angaben sammeln -------------------------------------------------------------------------------

## Alles, was ich zum Finden der Stelle brauche. Läuft auch ohne Bild (Tests).
static func gather(tree: SceneTree) -> Dictionary:
	var d: Dictionary = {}
	d["zeit"] = Time.get_datetime_string_from_system(false, true)
	d["build"] = build_text()
	d["tag"] = TimeManager.day
	d["uhr"] = "%02d:%02d" % [int(TimeManager.hour), int(fmod(TimeManager.hour, 1.0) * 60.0)]
	d["wetter"] = String(WorldState.weather)
	d["schnee"] = snappedf(float(WorldState.snow), 0.01)
	d["stil"] = String(Settings.look)
	d["fps"] = int(Engine.get_frames_per_second())
	var player := tree.get_first_node_in_group("player") as Player
	if player == null or player.camera == null:
		return d
	var cam := player.camera
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z.normalized()
	d["pos"] = _v(player.global_position)
	d["auge"] = _v(from)
	d["blick"] = _v(dir)
	d["blick_grad"] = [snappedf(rad_to_deg(atan2(dir.x, -dir.z)), 0.1), snappedf(rad_to_deg(asin(clampf(dir.y, -1.0, 1.0))), 0.1)]
	d["im_haus"] = Cabin.is_inside(player.global_position)
	# nächster Ort der Karte + Lage in dessen eigenen Koordinaten
	var best := ""
	var best_d := INF
	var places: Dictionary = WorldMap.places()
	for id: String in places:
		var pp: Vector2 = places[id]["pos"]
		var dd := Vector2(from.x, from.z).distance_to(pp)
		if dd < best_d:
			best_d = dd
			best = id
	if best != "":
		d["ort"] = best
		d["ort_name"] = String(places[best].get("name", best))
		d["ort_abstand"] = snappedf(best_d, 0.1)
		var root := tree.current_scene.get_node_or_null("Places/" + best) as Node3D
		if root:
			d["ort_lokal"] = _v(root.to_local(player.global_position))
	# Blickstrahl: fester Körper
	var space := cam.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * LOOK_RANGE, 0xFFFFFFFF, [player.get_rid()])
	q.collide_with_areas = false
	var hit: Dictionary = space.intersect_ray(q)
	if not hit.is_empty():
		d["koerper"] = {"pfad": _path(tree, hit["collider"] as Node), "punkt": _v(hit["position"]),
				"abstand": snappedf(from.distance_to(hit["position"]), 0.01)}
	# Blickstrahl: sichtbare Teile (auch ohne festen Körper – Schilder, Deko)
	d["sichtbar"] = looked_at(tree, from, dir, player)
	# worauf E gerade wirken würde
	if player.current_interactable and is_instance_valid(player.current_interactable):
		d["ziel"] = {"pfad": _path(tree, player.current_interactable), "hinweis": String(player.current_interactable.get_prompt(player))}
	# worauf man steht
	var down: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
			player.global_position + Vector3(0, 0.5, 0), player.global_position + Vector3(0, -3.0, 0), 0xFFFFFFFF, [player.get_rid()]))
	if not down.is_empty():
		d["boden"] = {"pfad": _path(tree, down["collider"] as Node), "hoehe": snappedf(float(down["position"].y), 0.01),
				"gelaende": snappedf(Terrain.height_at(player.global_position.x, player.global_position.z), 0.01)}
	return d


## Sichtbare Teile entlang des Blicks (Strahl gegen den Kasten jedes Teils), nächstes zuerst.
static func looked_at(tree: SceneTree, from: Vector3, dir: Vector3, skip: Node = null) -> Array:
	var out: Array = []
	for n in tree.current_scene.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree() or (skip and skip.is_ancestor_of(g)):
			continue
		var box: AABB = g.get_aabb()
		if box.size.length() > BIG_PART or box.size.length() < 0.001:
			continue
		var inv := g.global_transform.affine_inverse()
		var lo: Vector3 = inv * from
		if box.has_point(lo):
			continue   # man steht darin (Raumhülle, Sammelnetz)
		var ld: Vector3 = inv.basis * dir
		var p: Variant = box.intersects_ray(lo, ld)
		if p == null:
			continue
		var wp: Vector3 = g.global_transform * (p as Vector3)
		var dist := from.distance_to(wp)
		if dist > LOOK_RANGE or (wp - from).dot(dir) < 0.0:
			continue
		var e := {"pfad": _path(tree, g), "art": g.get_class(), "abstand": snappedf(dist, 0.01),
				"mitte": _v(g.global_transform * box.get_center()), "groesse": _v(box.size * g.global_transform.basis.get_scale())}
		if g is Label3D:
			e["text"] = String((g as Label3D).text).left(60)
			e["leuchtet"] = not (g as Label3D).shaded
		out.append(e)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["abstand"]) < float(b["abstand"]))
	return out.slice(0, LOOK_HITS)


static func build_text() -> String:
	var txt := FileAccess.get_file_as_string("res://data/build.json")
	var j: Variant = JSON.parse_string(txt) if txt != "" else null
	if j is Dictionary:
		return "%s (%s)" % [String(j.get("commit", "?")), String(j.get("date", "?"))]
	return "?"


static func _v(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]


static func _path(tree: SceneTree, n: Node) -> String:
	if n == null:
		return ""
	return String(tree.current_scene.get_path_to(n)) if tree.current_scene.is_ancestor_of(n) else String(n.get_path())


# --- Speichern -------------------------------------------------------------------------------------

static func count() -> int:
	var n := 0
	var dir := DirAccess.open(DIR)
	if dir:
		for f in dir.get_files():
			if f.begins_with("fehler_") and f.ends_with(".jpg"):
				n = maxi(n, int(f.trim_prefix("fehler_").trim_suffix(".jpg")))
	# Berichte ohne Bild (Tests) zählen über die Textdatei
	var txt := FileAccess.get_file_as_string(LOG) if FileAccess.file_exists(LOG) else ""
	return maxi(n, txt.count("\n=== Fehler "))


## Schreibt einen Bericht, liefert seine Nummer.
static func save_report(info: Dictionary, text: String, image: Image = null) -> int:
	DirAccess.make_dir_recursive_absolute(DIR)
	var nr := count() + 1
	info["nr"] = nr
	info["text"] = text
	if image:
		if image.get_width() > MAX_WIDTH:
			image.resize(MAX_WIDTH, int(round(image.get_height() * float(MAX_WIDTH) / image.get_width())), Image.INTERPOLATE_BILINEAR)
		image.save_jpg("%s/fehler_%03d.jpg" % [DIR, nr], 0.86)
		info["bild"] = "fehler_%03d.jpg" % nr
	var lines: PackedStringArray = []
	lines.append("")
	lines.append("=== Fehler %d === %s" % [nr, String(info.get("zeit", ""))])
	lines.append("Was: %s" % (text if text != "" else "(kein Text)"))
	lines.append("Wo: %s, %s m von der Ortsmitte · Tag %s, %s Uhr · %s · Stand %s" % [String(info.get("ort_name", "?")),
			str(info.get("ort_abstand", "?")), str(info.get("tag", "?")), String(info.get("uhr", "?")), String(info.get("wetter", "")), String(info.get("build", "?"))])
	var seen: Array = info.get("sichtbar", [])
	if not seen.is_empty():
		lines.append("Angeschaut: %s" % String((seen[0] as Dictionary).get("pfad", "")))
	lines.append("JSON: " + JSON.stringify(info))
	var f := FileAccess.open(LOG, FileAccess.READ_WRITE) if FileAccess.file_exists(LOG) else FileAccess.open(LOG, FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_string("\n".join(lines) + "\n")
		f.close()
	return nr


## Packt Text + Bilder in eine Datei zum Hochladen. Liefert die Zahl der Berichte.
static func pack() -> int:
	var dir := DirAccess.open(DIR)
	if dir == null:
		return 0
	var zip := ZIPPacker.new()
	if zip.open(ZIP) != OK:
		return 0
	var n := 0
	for f in dir.get_files():
		if f == "fehler.zip":
			continue
		zip.start_file(f)
		zip.write_file(FileAccess.get_file_as_bytes(DIR + "/" + f))
		zip.close_file()
		if f.ends_with(".jpg"):
			n += 1
	zip.close()
	return n


## Ordner im Datei-Fenster zeigen (nicht im Browser).
static func open_folder() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	pack()
	OS.shell_open(ProjectSettings.globalize_path(DIR))


## Alle Berichte löschen (nach dem Abschicken).
static func clear() -> void:
	var dir := DirAccess.open(DIR)
	if dir == null:
		return
	for f in dir.get_files():
		dir.remove(f)
