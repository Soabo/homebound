class_name PhotoCamera
extends Node
## Alte Digitalkamera (Christian 08.12.: „wie vor etwa 20 Jahren“): Linksklick = Foto mit Blitz.
## - Das Foto sieht, was die Überwachungskameras sehen: Der Wechselbalg zeigt darauf seine wahre Gestalt.
## - Wer auf dem Foto ist, bekommt im Steckbrief ein eigenes Foto (Merker photo_<id>).
## - Der Blitz blendet: Kreatur weicht zurück, Zerfleischer flieht, Wechselbalg wird kurz enttarnt.
##   Aber er ist hell und laut: Sucher und Drohne werden aufmerksam, alle Wesen hören das Auslösen.
## Ladung und Fotos liegen im Spielstand von Supplies („camera“). Werte: data/player/camera.tres.

const CONFIG_PATH := "res://data/player/camera.tres"
const SUBJECT_GROUPS := {"creature": "creature", "apparition": "creature", "mauler": "mauler", "seeker": "seeker",
	"changeling": "changeling", "drone": "drone", "manipulator": "manipulator", "axe_target": "organism"}

static var _cfg: CameraConfig
static var charge: int = -1                 ## verbleibende Fotos (-1 = noch nie gefunden → start_charge)
static var photos: Array = []                ## [{file, day, hour, subjects}]
static var last_image: Image                 ## letztes Foto (für das Kamera-Display)
static var _shot_msec: int = -100000


static func cfg() -> CameraConfig:
	if _cfg == null:
		_cfg = load(CONFIG_PATH) as CameraConfig
		if _cfg == null:
			_cfg = CameraConfig.new()
	return _cfg


static func get_state() -> Dictionary:
	return {"charge": charge, "photos": photos.duplicate(true)}


static func set_state(s: Dictionary) -> void:
	charge = int(s.get("charge", -1))
	photos = (s.get("photos", []) as Array).duplicate(true)
	last_image = null
	if not photos.is_empty():
		last_image = load_photo(String(photos[-1]["file"]))


static func shots_left() -> int:
	return cfg().start_charge if charge < 0 else charge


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


## Neuestes Foto, auf dem dieses Wesen zu sehen ist (für den Steckbrief), sonst "".
static func photo_of(subject: String) -> String:
	for i in range(photos.size() - 1, -1, -1):
		if (photos[i]["subjects"] as Array).has(subject):
			return String(photos[i]["file"])
	return ""


## Foto machen. `player` = Spieler, `parent` = Knoten im Baum (für Licht und Bildrechnung). Rückgabe: Liste der Wesen auf dem Bild.
static func shoot(player: Player, parent: Node) -> Array:
	if not ready_to_shoot():
		return []
	_shot_msec = Time.get_ticks_msec()
	if shots_left() <= 0:
		if Inventory.count("aa_batteries") > 0:
			Inventory.remove("aa_batteries", 1)
			charge = cfg().shots_per_battery
			SoundBank.play_ui(parent, "switch", -8.0, 1.2)
			EventBus.notify("Neue Batterien eingelegt.", 2.0)
		else:
			SoundBank.play_ui(parent, "switch", -10.0, 0.8)
			EventBus.notify("Die Kamera piept nur. Die Batterien sind leer – Mignon-Batterien (AA) bräuchte ich.", 3.0)
			return []
	charge = shots_left() - 1
	var c := cfg()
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
	# Bild rechnen (eigene Kamera: sieht die wahre Gestalt des Wechselbalgs, keine Hände)
	_capture(cam, parent, subjects)
	for id: String in subjects:
		Bestiary.note("photo_" + id)
	if subjects.is_empty():
		EventBus.notify("Foto gemacht. (%d übrig)" % charge, 1.5)
	else:
		var names := []
		for id: String in subjects:
			names.append(String(Bestiary.entry(id).get("name", id)))
		EventBus.notify("Hab's auf dem Bild: %s." % ", ".join(names), 3.0)
	if not Tasks.flags.has("hint_cam_review"):
		Tasks.flag("hint_cam_review")
		EventBus.notify("Rechtsklick halten: Fotos ansehen, Mausrad blättert.", 3.5)
	return subjects


## Wohin zielt man bei diesem Wesen (Kopf/Mitte)?
static func _aim_point(n: Node3D, group: String) -> Vector3:
	match group:
		"creature", "apparition":
			return n.global_position + Vector3(0, CreatureModel.eye_height() * 0.8, 0)
		"mauler":
			return n.global_position + Vector3(0, 1.2, 0)
		"seeker":
			return n.global_position + Vector3(0, 2.0, 0)
		"manipulator":
			return n.global_position + Vector3(0, 2.0, 0)
		"changeling":
			return n.global_position + Vector3(0, 0.8, 0)
		"axe_target":
			return n.global_position + Vector3(0, 0.5, 0)
	return n.global_position


static func _capture(cam: Camera3D, parent: Node, subjects: Array) -> void:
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
	await RenderingServer.frame_post_draw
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
	while photos.size() > c.max_photos:
		var old: Dictionary = photos.pop_front()
		if FileAccess.file_exists(String(old["file"])):
			DirAccess.remove_absolute(String(old["file"]))
	Bestiary.changed.emit()


## Datumsstempel wie bei alten Digitalkameras (orange, unten rechts)
static func stamp(day: int) -> String:
	var dt := TimeManager.date_of(day)
	return "%02d %02d '%02d" % [int(dt["day"]), int(dt["month"]), int(dt["year"]) % 100]
