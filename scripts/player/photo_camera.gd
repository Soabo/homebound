class_name PhotoCamera
extends Node
## Alte Digitalkamera (Christian 08.12.: „wie vor etwa 20 Jahren“): Linksklick = Foto mit Blitz.
## - Das Foto sieht, was die Überwachungskameras sehen: Der Wechselbalg zeigt darauf seine wahre Gestalt.
## - Wer auf dem Foto ist, bekommt im Steckbrief ein eigenes Foto (Merker photo_<id>).
## - Der Blitz blendet: Kreatur weicht zurück, Zerfleischer flieht, Wechselbalg wird kurz enttarnt.
##   Aber er ist hell und laut: Sucher und Drohne werden aufmerksam, alle Wesen hören das Auslösen.
## Christian 13.12.: Stefanies alte Kamera – Akku defekt (2–3 Fotos pro Ladung), laden nur am Ladegerät in Stefanies
## Büro (CameraCharger, ~2 Spielstunden bis voll), Speicher nur 12 Fotos; beim Ansehen löscht zweimal [R] ein Foto.
## Steckbrief-Fotos werden extra abgelegt (best), damit Löschen sie nicht mitnimmt.
## Akku, Ladegerät und Fotos liegen im Spielstand von Supplies („camera“). Werte: data/player/camera.tres.

const CONFIG_PATH := "res://data/player/camera.tres"
## Christian 20.12.: Nur was wirklich da ist, kommt aufs Bild. Erscheinungen (die Kreatur, die im Blitz verschwindet, sobald man
## hinsieht; Gestalten am Tag) zählen nicht als Foto UND sind auf dem Bild nicht zu sehen – die Stelle ist leer.
const ILLUSION_GROUPS := ["apparition", "day_figure"]
const SUBJECT_GROUPS := {"glassman": "glass", "shine": "shine", "collector": "collector", "scurrier": "scurrier", "creature": "creature", "mauler": "mauler", "seeker": "seeker",
	"changeling": "changeling", "drone": "drone", "manipulator": "manipulator", "axe_target": "organism", "schellenbalg": "schellenbalg"}

static var _cfg: CameraConfig
static var battery: float = -1.0            ## Akku in Prozent (-1 = noch nie gesetzt → start_battery)
static var docked: bool = true               ## steckt im Ladegerät in Stefanies Büro
static var dock_since: float = 0.0           ## seit dieser Spielzeit (TimeManager.get_total_hours) im Ladegerät
static var dock_from: float = 0.0            ## Akkustand beim Einstecken
static var photos: Array = []                ## [{file, day, hour, subjects}]
static var best: Dictionary = {}             ## Steckbrief-Fotos: Wesen-ID → {file, day}
static var last_image: Image                 ## letztes Foto (für das Kamera-Display)
static var _shot_msec: int = -100000


static func cfg() -> CameraConfig:
	if _cfg == null:
		_cfg = load(CONFIG_PATH) as CameraConfig
		if _cfg == null:
			_cfg = CameraConfig.new()
	return _cfg


static func _now() -> float:
	return TimeManager.get_total_hours() if TimeManager else 0.0


static func get_state() -> Dictionary:
	return {"battery": battery_now(), "docked": docked, "dock_since": dock_since, "dock_from": dock_from,
		"photos": photos.duplicate(true), "best": best.duplicate(true)}


static func set_state(s: Dictionary) -> void:
	photos = (s.get("photos", []) as Array).duplicate(true)
	best = (s.get("best", {}) as Dictionary).duplicate(true)
	if s.has("battery"):
		battery = float(s["battery"])
		docked = bool(s.get("docked", false))
		dock_since = float(s.get("dock_since", _now()))
		dock_from = float(s.get("dock_from", battery))
	elif s.has("charge"):
		# alter Spielstand (Batterien): noch nie benutzt = liegt wohl noch im Büro (das Ladegerät prüft den Rucksack)
		var old := int(s["charge"])
		docked = old < 0
		battery = 60.0 if old != 0 else 0.0
		dock_from = battery
		dock_since = _now()
	else:
		# neues Spiel: steckt im Ladegerät und lädt
		battery = cfg().start_battery
		docked = true
		dock_from = battery
		dock_since = _now()
	# alte Spielstände: Steckbrief-Fotos aus der Fotoliste übernehmen
	for p: Dictionary in photos:
		for id: String in (p.get("subjects", []) as Array):
			if not best.has(id):
				best[id] = {"file": String(p["file"]), "day": int(p.get("day", 1))}
	last_image = null
	if not photos.is_empty():
		last_image = load_photo(String(photos[-1]["file"]))


## Akkustand jetzt (im Ladegerät steigt er mit der Spielzeit)
static func battery_now() -> float:
	if battery < 0.0:
		battery = cfg().start_battery
	if docked:
		var gain := (_now() - dock_since) / maxf(0.01, cfg().charge_hours) * 100.0
		return clampf(dock_from + maxf(gain, 0.0), 0.0, 100.0)
	return battery


static func battery_text() -> String:
	return "%d %%" % int(round(battery_now()))


## In das Ladegerät stecken / herausnehmen
static func dock() -> void:
	battery = battery_now()
	dock_from = battery
	dock_since = _now()
	docked = true


static func undock() -> void:
	battery = battery_now()
	docked = false


static func storage_full() -> bool:
	return photos.size() >= cfg().max_photos


static func storage_text() -> String:
	return "%d/%d" % [photos.size(), cfg().max_photos]


## Foto löschen (Ansehen-Modus). Steckbrief-Fotos bleiben, weil sie extra abgelegt sind.
static func delete_photo(i: int) -> bool:
	if i < 0 or i >= photos.size():
		return false
	var p: Dictionary = photos.pop_at(i)
	var file := String(p.get("file", ""))
	var keep := false
	for id: String in best:
		if String(best[id]["file"]) == file:
			keep = true
	if not keep and file != "" and FileAccess.file_exists(file):
		DirAccess.remove_absolute(file)
	last_image = load_photo(String(photos[-1]["file"])) if not photos.is_empty() else null
	return true


static func ready_to_shoot() -> bool:
	return Time.get_ticks_msec() - _shot_msec >= int(cfg().cooldown * 1000.0)


## Ordner der Fotos dieses Speicherplatzes
static func photo_dir() -> String:
	var slot := int(GameState.slot) if "slot" in GameState else -1
	return "user://photos/" + ("test" if slot < 0 else "slot_%d" % slot) + "/"


static func load_photo(file: String) -> Image:
	if file == "" or not FileAccess.file_exists(file):
		return null
	var img := Image.load_from_file(file)
	return img


## Steckbrief-Foto dieses Wesens (bleibt auch, wenn man das Foto in der Kamera löscht), sonst "".
static func photo_of(subject: String) -> String:
	if best.has(subject):
		return String(best[subject]["file"])
	return ""


## Tag des Steckbrief-Fotos (für den Datumsstempel), sonst -1
static func photo_day_of(subject: String) -> int:
	return int(best[subject].get("day", -1)) if best.has(subject) else -1


## Foto machen. `player` = Spieler, `parent` = Knoten im Baum (für Licht und Bildrechnung). Rückgabe: Liste der Wesen auf dem Bild.
static func shoot(player: Player, parent: Node) -> Array:
	if not ready_to_shoot():
		return []
	_shot_msec = Time.get_ticks_msec()
	if docked:
		undock()   # sie ist offensichtlich in der Hand (Tests, alte Spielstände)
	var c := cfg()
	if storage_full():
		SoundBank.play_ui(parent, "switch", -10.0, 0.8)
		EventBus.notify("Speicher voll (%s). Rechtsklick halten zum Ansehen – [R] zweimal löscht ein Foto." % storage_text(), 3.5)
		return []
	if battery_now() < c.min_battery:
		SoundBank.play_ui(parent, "switch", -10.0, 0.8)
		EventBus.notify("Die Kamera piept nur – Akku leer (%s). Laden kann ich sie nur in Stefanies Büro." % battery_text(), 3.5)
		return []
	battery = maxf(0.0, battery_now() - randf_range(c.shot_cost_min, c.shot_cost_max))
	var cam := player.camera
	# Blitz
	var flash := OmniLight3D.new()
	flash.light_energy = c.flash_energy
	flash.omni_range = c.flash_light_range
	flash.light_color = Color(0.92, 0.95, 1.0)
	flash.shadow_enabled = false
	flash.light_volumetric_fog_energy = 0.0
	parent.get_tree().current_scene.add_child(flash)
	flash.global_position = cam.global_position + (-cam.global_transform.basis.z) * 0.3
	var tw := flash.create_tween()
	tw.tween_interval(0.06)
	tw.tween_property(flash, "light_energy", 0.0, 0.12)
	tw.tween_callback(flash.queue_free)
	SoundBank.play_ui(parent, "shutter", -2.0)
	EventBus.noise_made.emit(player.global_position, c.noise_radius)
	# Wer ist auf dem Bild – und wen trifft der Blitz?
	var subjects := []
	var origin := cam.global_position
	var fwd := -cam.global_transform.basis.z
	for g: String in SUBJECT_GROUPS:
		for n in parent.get_tree().get_nodes_in_group(g):
			if not (n is Node3D) or not (n as Node3D).is_visible_in_tree():
				continue
			var node := n as Node3D
			var point := _aim_point(node, g)
			var to := point - origin
			var d := to.length()
			if d > c.photo_range or d < 0.3 or fwd.dot(to / d) < cos(deg_to_rad(c.photo_cone_deg)):
				continue
			if not Bestiary.player_sees(node, point, c.photo_range, cos(deg_to_rad(c.photo_cone_deg))):
				continue
			var id: String = SUBJECT_GROUPS[g]
			if not subjects.has(id):
				subjects.append(id)
			if d <= c.flash_range and node.has_method("on_camera_flash"):
				node.call("on_camera_flash", origin)
	# Erscheinungen: der Blitz vertreibt sie wie bisher, aufs Bild kommen sie nicht
	var hidden: Array = []
	for g: String in ILLUSION_GROUPS:
		for n in parent.get_tree().get_nodes_in_group(g):
			if not (n is Node3D) or hidden.has(n) or n.is_in_group("creature") and not n.is_in_group("apparition"):
				continue
			var node := n as Node3D
			if node.visible:
				hidden.append(node)
			var d := node.global_position.distance_to(origin)
			if g == "apparition" and d <= c.flash_range and node.has_method("on_camera_flash") \
					and fwd.dot((_aim_point(node, "apparition") - origin).normalized()) > cos(deg_to_rad(c.photo_cone_deg)):
				node.call("on_camera_flash", origin)
	# Bild rechnen (eigene Kamera: sieht die wahre Gestalt des Wechselbalgs, keine Hände)
	_capture(cam, parent, subjects, hidden)
	for id: String in subjects:
		Bestiary.note("photo_" + id)
	if subjects.is_empty():
		EventBus.notify("Foto gemacht. Akku %s · Speicher %s" % [battery_text(), storage_text()], 2.0)
	else:
		var names := []
		for id: String in subjects:
			names.append(String(Bestiary.entry(id).get("name", id)))
		EventBus.notify("Hab's auf dem Bild: %s." % ", ".join(names), 3.0)
	if not Tasks.flags.has("hint_cam_review"):
		Tasks.flag("hint_cam_review")
		EventBus.notify("Rechtsklick halten: Fotos ansehen, Mausrad blättert, [R] zweimal löscht.", 3.5)
	return subjects


## Wohin zielt man bei diesem Wesen (Kopf/Mitte)?
static func _aim_point(n: Node3D, group: String) -> Vector3:
	match group:
		"creature", "apparition":
			return n.global_position + Vector3(0, CreatureModel.eye_height() * 0.8, 0)
		"mauler":
			return n.global_position + Vector3(0, 1.2, 0)
		"scurrier":
			return n.global_position + Vector3(0, 0.5, 0)
		"shine":
			return n.global_position + Vector3(0, 2.5, 0) if n is ShinePillar else (n as ShineHouse).aim
		"collector":
			return n.global_position + Vector3(0, 3.2, 0)
		"seeker":
			return n.global_position + Vector3(0, 2.0, 0)
		"manipulator":
			return n.global_position + Vector3(0, 2.0, 0)
		"schellenbalg":
			return n.global_position + Vector3(0, 1.5, 0)
		"changeling":
			return n.global_position + Vector3(0, 0.8, 0)
		"axe_target":
			return n.global_position + Vector3(0, 0.5, 0)
	return n.global_position


static func _capture(cam: Camera3D, parent: Node, subjects: Array, hidden: Array = []) -> void:
	var c := cfg()
	var vp := SubViewport.new()
	vp.size = c.photo_size
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.world_3d = cam.get_world_3d()
	var pc := Camera3D.new()
	pc.cull_mask = (cam.cull_mask & ~PlayerHands.HANDS_LAYER & ~Changeling.MASK_LAYER) | (1 << (Surveillance.PHANTOM_LAYER - 1))
	pc.fov = cam.fov * 0.9
	pc.near = cam.near
	pc.far = cam.far
	vp.add_child(pc)
	parent.add_child(vp)
	pc.global_transform = cam.global_transform
	pc.current = true
	# Manchmal steht auf dem Bild jemand, der nicht da war (nur diese Kamera sieht ihn)
	var guest: Node3D = Unease.current.photo_guest(cam, subjects) if Unease.current else null
	for h in hidden:
		if is_instance_valid(h):
			(h as Node3D).visible = false
	await RenderingServer.frame_post_draw
	for h in hidden:
		if is_instance_valid(h) and not (h as Node).is_queued_for_deletion():
			(h as Node3D).visible = true
	if is_instance_valid(guest):
		guest.queue_free()
	if not is_instance_valid(vp):
		return
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null:
		return
	img.convert(Image.FORMAT_RGB8)
	last_image = img
	DirAccess.make_dir_recursive_absolute(photo_dir())
	var file := photo_dir() + "foto_%d_%d.jpg" % [TimeManager.day, Time.get_ticks_msec()]
	img.save_jpg(file, 0.82)
	photos.append({"file": file, "day": TimeManager.day, "hour": TimeManager.hour, "subjects": subjects.duplicate()})
	# Steckbrief-Foto extra ablegen (bleibt, auch wenn man es in der Kamera löscht)
	for id: String in subjects:
		var bf := photo_dir() + "steckbrief_%s.jpg" % id
		img.save_jpg(bf, 0.82)
		best[id] = {"file": bf, "day": TimeManager.day}
	Bestiary.changed.emit()


## Datumsstempel wie bei alten Digitalkameras (orange, unten rechts)
static func stamp(day: int) -> String:
	var dt := TimeManager.date_of(day)
	return "%02d %02d '%02d" % [int(dt["day"]), int(dt["month"]), int(dt["year"]) % 100]
