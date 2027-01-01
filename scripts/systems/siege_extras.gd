class_name SiegeExtras
extends Node3D
## Christian 17.12.: In Belagerungsnächten sind draußen im Wald weitere Wesen zu erkennen – 2–3 Manipulatoren am Waldrand
## und Drohnen, die weit über den Bäumen kreisen. Nur Kulisse: keine Gruppen (keine Fotos, kein Diktiergerät, kein Steckbrief,
## keine Angst-/Gefahr-Abfragen), keine Geräusche, keine Kollision. Kind der SiegeNight – verschwindet mit ihr.
## Christian 28.12.: dazu Wesen, die man vom Fenster aus sieht (Kreatur, Sucher, Zerfleischer, Huscher): Sie ziehen in wenigen Metern
## vorbei, bleiben manchmal stehen und schauen zum Haus. Werte: ThreatConfig siege_walker*.

const MANIP_DISTANCE := Vector2(42.0, 70.0)    ## Abstand der Manipulatoren von der Hütte
const DRONE_DISTANCE := Vector2(55.0, 95.0)    ## Kreisbahn der Drohnen um die Hütte
const DRONE_HEIGHT := Vector2(16.0, 26.0)      ## über dem Gelände
const MOVE_EVERY := Vector2(50.0, 110.0)       ## Manipulatoren wechseln ungesehen die Stelle

var _rng := RandomNumberGenerator.new()
var _manips: Array = []      ## [{node, anim, t}]
var _drones: Array = []      ## [{node, blink, r, a, speed, h}]
var _t := 0.0
var _walkers: Array = []     ## [{node: DayFigure, state: wait|walk|look, t, from, to, speed, look_at, fade}]
static var _rim: ShaderMaterial


func _ready() -> void:
	name = "SiegeExtras"
	_rng.randomize()
	for i in _rng.randi_range(2, 3):
		_add_manipulator()
	for i in _rng.randi_range(1, 2):
		_add_drone()
	_update_drones(0.0)
	var kinds := ["creature", "seeker", "scurrier"]
	if Story.phase >= 2:
		kinds.append("mauler")
	kinds.shuffle()
	for i in mini(ThreatDirector.config.siege_walkers, kinds.size()):
		var f := deco_figure(self, kinds[i])
		f.name = "Walker%d" % i
		f.visible = false
		_walkers.append({"node": f, "state": "wait", "t": _rng.randf_range(4.0, 14.0) + i * 9.0, "fade": 0.0})


## Nur das Aussehen eines Wesens, mit einem Hauch Licht am Umriss, damit man es im Dunkeln gerade so erkennt.
static func deco_figure(parent: Node, what: String) -> DayFigure:
	var f := DayFigure.new()
	f.what = what
	f.mode = "deco"
	f.conf = {"fear": {"chance": 0.0, "drain_chance": 0.0}}
	parent.add_child(f)
	f.set_process(false)
	for n: Node in [f] + f.find_children("*", "", true, false):
		for g in n.get_groups():
			if not String(g).begins_with("_"):
				n.remove_from_group(g)
	darken(f)
	return f


## Eine Gestalt bis auf den Umriss schwärzen
static func darken(f: Node3D) -> void:
	if _rim == null:
		_rim = ShaderMaterial.new()
		_rim.shader = load("res://shaders/far_rim.gdshader")
	_rim.set_shader_parameter("strength", ThreatDirector.config.siege_walker_rim)
	_rim.set_shader_parameter("dark", ThreatDirector.config.siege_walker_dark)
	for g in f.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).material_overlay = _rim
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _update_walkers(delta: float) -> void:
	for w: Dictionary in _walkers:
		var f := w["node"] as DayFigure
		if f.visible and f._seeker and f._seeker._anim:
			f._seeker._anim.advance(delta)   # sein Abspieler läuft von Hand – ohne das glitt er mit stillen Beinen vorbei (01.01.2027)
		w["t"] = float(w["t"]) - delta
		match String(w["state"]):
			"wait":
				if float(w["t"]) <= 0.0:
					w["t"] = 3.0
					var way := pick_way()
					if way.is_empty():
						continue
					w.merge(way, true)
					w["state"] = "walk"
					w["looked"] = _rng.randf() < 0.45   # schon entschieden: bleibt nicht stehen
					var fast := _rng.randf() < (0.8 if f.what == "scurrier" else 0.25)
					w["speed"] = _rng.randf_range(4.0, 5.2) if fast else _rng.randf_range(1.3, 2.1)
					f.position = w["from"]
					var d: Vector3 = w["to"] - w["from"]
					f.rotation.y = atan2(-d.x, -d.z)
					f._clip("run" if fast else "walk", float(w["speed"]))
					f.visible = true
			"walk":
				var to: Vector3 = w["to"]
				var left := Vector2(to.x - f.position.x, to.z - f.position.z).length()
				var all := Vector2(to.x - (w["from"] as Vector3).x, to.z - (w["from"] as Vector3).z).length()
				w["fade"] = move_toward(float(w["fade"]), 1.0 if left > 1.8 * maxf(float(w["speed"]) * 0.5, 1.0) else 0.0, delta * 1.1)
				f._run(to - f.position, float(w["speed"]), delta)
				if not bool(w["looked"]) and left < all * 0.5:
					w["looked"] = true
					w["state"] = "look"
					w["t"] = _rng.randf_range(3.0, 8.0)
					f._clip("crouch" if _rng.randf() < 0.4 else "idle")
				elif left < 0.4:
					f.visible = false
					w["fade"] = 0.0
					w["state"] = "wait"
					w["t"] = _rng.randf_range(ThreatDirector.config.siege_walker_wait.x, ThreatDirector.config.siege_walker_wait.y)
			"look":
				f._face_dir((w["look_at"] as Vector3) - f.position, delta, 2.5)
				if float(w["t"]) <= 0.0:
					w["state"] = "walk"
					f._clip("run" if float(w["speed"]) > 3.0 else "walk", float(w["speed"]))
		if f.visible:
			for g in f.find_children("*", "GeometryInstance3D", true, false):
				(g as GeometryInstance3D).transparency = 1.0 - float(w["fade"])


## Ein Weg quer vor einem Fenster – am liebsten vor dem, durch das der Spieler gerade schaut. {} = gerade keiner frei.
func pick_way() -> Dictionary:
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null or not Cabin.is_inside(pl.global_position):
		return {}   # wer draußen ist, hat echte Sorgen
	var cam := pl.camera.global_transform
	var wins: Array = []
	for n in get_tree().get_nodes_in_group("entry_point"):
		var win := n as CabinWindow
		if win == null or win.covered:
			continue
		var to := win.global_position - cam.origin
		var score := to.length() * (0.4 if (-cam.basis.z).dot(to.normalized()) > 0.6 else 1.0) + _rng.randf() * 3.0
		wins.append([score, win])
	wins.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var space := get_world_3d().direct_space_state
	var reach: Vector2 = ThreatDirector.config.siege_walker_distance
	for e: Array in wins.slice(0, 4):
		var win := e[1] as CabinWindow
		var out := win.outside_point() - win.inside_point()
		out.y = 0.0
		out = out.normalized()
		var side := Vector3(out.z, 0, -out.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
		for attempt in 6:
			var mid := win.outside_point() + out * _rng.randf_range(reach.x, reach.y)
			var bend := out * _rng.randf_range(-1.5, 1.5)
			var a := _free_until(space, mid, -side + bend * 0.1)
			var b := _free_until(space, mid, side + bend * 0.1)
			if a.distance_to(b) < 9.0 or _cuts_house(a, b):
				continue
			return {"from": a, "to": b, "look_at": win.global_position}
	return {}


## Beide Enden sind frei, die gerade Linie dazwischen kann trotzdem eine Ecke von Hütte, Schuppen oder Wagen schneiden.
func _cuts_house(a: Vector3, b: Vector3) -> bool:
	var steps := ceili(a.distance_to(b) / 0.4)
	for i in steps + 1:
		if Cabin.blocks_ground(a.lerp(b, float(i) / steps), 0.6):
			return true
	return false


## So weit (höchstens 17 m) kommt man von `p` in Richtung `d`, ohne gegen Zaun, Baum, Haus oder Wasser zu laufen.
func _free_until(space: PhysicsDirectSpaceState3D, p: Vector3, d: Vector3) -> Vector3:
	d = d.normalized()
	var at := Vector3(p.x, Terrain.height_at(p.x, p.z), p.z)
	if Cabin.blocks_ground(at, 1.2):
		return at
	for i in 11:
		var n := at + d * 1.5
		n.y = Terrain.height_at(n.x, n.z)
		if Cabin.blocks_ground(n, 1.2) or Terrain.water_level_at(n.x, n.z) > n.y - 0.05 or absf(n.y - at.y) > 1.2:
			break
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.8, 0), n + d * 0.9 + Vector3(0, 0.8, 0))
		if not space.intersect_ray(q).is_empty():
			break
		at = n
	return at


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
	_update_walkers(delta)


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
