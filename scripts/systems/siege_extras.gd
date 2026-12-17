class_name SiegeExtras
extends Node3D
## Christian 17.12.: In Belagerungsnächten sind draußen im Wald weitere Wesen zu erkennen – 2–3 Manipulatoren am Waldrand
## und Drohnen, die weit über den Bäumen kreisen. Nur Kulisse: keine Gruppen (keine Fotos, kein Diktiergerät, kein Steckbrief,
## keine Angst-/Gefahr-Abfragen), keine Geräusche, keine Kollision. Kind der SiegeNight – verschwindet mit ihr.

const MANIP_DISTANCE := Vector2(42.0, 70.0)    ## Abstand der Manipulatoren von der Hütte
const DRONE_DISTANCE := Vector2(55.0, 95.0)    ## Kreisbahn der Drohnen um die Hütte
const DRONE_HEIGHT := Vector2(16.0, 26.0)      ## über dem Gelände
const MOVE_EVERY := Vector2(50.0, 110.0)       ## Manipulatoren wechseln ungesehen die Stelle

var _rng := RandomNumberGenerator.new()
var _manips: Array = []      ## [{node, anim, t}]
var _drones: Array = []      ## [{node, blink, r, a, speed, h}]
var _t := 0.0


func _ready() -> void:
	name = "SiegeExtras"
	_rng.randomize()
	for i in _rng.randi_range(2, 3):
		_add_manipulator()
	for i in _rng.randi_range(1, 2):
		_add_drone()
	_update_drones(0.0)


func _add_manipulator() -> void:
	var cfg := ManipulatorConfig.get_default()
	var root := Node3D.new()
	root.name = "FarFigure%d" % _manips.size()
	add_child(root)
	var anim: AnimationPlayer = null
	if ResourceLoader.exists(Manipulator.MODEL_PATH):
		var model := (load(Manipulator.MODEL_PATH) as PackedScene).instantiate() as Node3D
		model.scale = Vector3.ONE * cfg.model_height / Manipulator.FILE_HEIGHT
		model.rotation_degrees.y = 180.0
		root.add_child(model)
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var base := g.mesh.surface_get_material(0) as StandardMaterial3D
			if base:
				var m := base.duplicate() as StandardMaterial3D
				m.emission_enabled = true
				m.emission = Color(0.42, 0.5, 0.46)
				m.emission_texture = base.albedo_texture
				m.emission_energy_multiplier = cfg.glow_energy
				g.material_override = m
		var aps := model.find_children("*", "AnimationPlayer", true, false)
		if aps.size() > 0:
			anim = aps[0] as AnimationPlayer
			if anim.has_animation(cfg.clip_idle):
				anim.get_animation(cfg.clip_idle).loop_mode = Animation.LOOP_LINEAR
				anim.play(cfg.clip_idle)
				anim.seek(_rng.randf() * maxf(anim.current_animation_length, 0.1), true)
	else:
		# ohne Modelldatei: ein dürrer, blasser Umriss
		BuildKit.cylinder(root, 0.12, cfg.model_height, Vector3(0, cfg.model_height * 0.5, 0), BuildKit.emissive_mat(Color(0.5, 0.55, 0.5), 0.3), false)
	_manips.append({"node": root, "anim": anim, "t": _rng.randf_range(MOVE_EVERY.x, MOVE_EVERY.y)})
	_place(root)


## Irgendwo am Waldrand, Blick zur Hütte.
func _place(n: Node3D) -> void:
	for attempt in 12:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(MANIP_DISTANCE.x, MANIP_DISTANCE.y)
		var x := cos(a) * d
		var z := sin(a) * d
		if Terrain.water_level_at(x, z) > Terrain.height_at(x, z) - 0.2:
			continue
		n.position = Vector3(x, Terrain.height_at(x, z), z)
		n.look_at(Vector3(0, n.position.y, 0), Vector3.UP)
		return


func _add_drone() -> void:
	var root := Node3D.new()
	root.name = "FarDrone%d" % _drones.size()
	add_child(root)
	var hull := CrashSite.hull_material()
	if VehicleModel.cfg("drone").has("file") and ResourceLoader.exists(String(VehicleModel.cfg("drone")["file"])):
		var m := VehicleModel.build(root, "drone", false)
		m.rotation_degrees.y = 180.0
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = hull
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	BuildKit.sphere(root, 0.14, Vector3(0, -0.1, 0), CrashSite.glow_material(), Vector3(1.0, 0.6, 1.0), 10)
	var blink := BuildKit.emissive_mat(Color(1.0, 0.2, 0.15), 3.0)
	for k in 4:
		var a := TAU * k / 4.0
		BuildKit.sphere(root, 0.05, Vector3(cos(a) * 0.7, 0.0, sin(a) * 0.7), blink, Vector3.ONE, 6)
	# schwacher Suchkegel nach unten – ohne Schatten und ohne Volumennebel (Grafiktreiber-Abstürze 27.11./10.12.)
	var spot := SpotLight3D.new()
	spot.rotation_degrees.x = -90.0
	spot.spot_angle = 14.0
	spot.spot_range = 40.0
	spot.light_energy = 2.0
	spot.light_color = Color(0.75, 0.95, 1.0)
	spot.shadow_enabled = false
	spot.light_volumetric_fog_energy = 0.0
	root.add_child(spot)
	_drones.append({"node": root, "blink": blink, "r": _rng.randf_range(DRONE_DISTANCE.x, DRONE_DISTANCE.y),
			"a": _rng.randf() * TAU, "speed": _rng.randf_range(0.03, 0.06) * (1.0 if _rng.randf() < 0.5 else -1.0),
			"h": _rng.randf_range(DRONE_HEIGHT.x, DRONE_HEIGHT.y)})


func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	for m: Dictionary in _manips:
		var n := m["node"] as Node3D
		m["t"] = float(m["t"]) - delta
		if float(m["t"]) <= 0.0 and not _looked_at(cam, n.global_position + Vector3(0, 2.0, 0)):
			m["t"] = _rng.randf_range(MOVE_EVERY.x, MOVE_EVERY.y)
			_place(n)
	_update_drones(delta)


func _update_drones(delta: float) -> void:
	for d: Dictionary in _drones:
		var n := d["node"] as Node3D
		d["a"] = float(d["a"]) + float(d["speed"]) * delta
		var a := float(d["a"])
		var r := float(d["r"]) + sin(_t * 0.2 + a) * 6.0
		var x := cos(a) * r
		var z := sin(a) * r
		n.position = Vector3(x, Terrain.height_at(x, z) + float(d["h"]) + sin(_t * 0.7) * 0.6, z)
		n.rotation.y = -a
		(d["blink"] as StandardMaterial3D).emission_energy_multiplier = 4.0 if fmod(_t + a, 1.0) < 0.12 else 0.2


static func _looked_at(cam: Camera3D, p: Vector3) -> bool:
	if cam == null:
		return false
	return (-cam.global_transform.basis.z).dot((p - cam.global_position).normalized()) > 0.6
