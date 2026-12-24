class_name LiveWorld
extends Node3D
## Lebendige Welt (Christian 18.12.2026: „Wenn man, ohne die Maus zu bewegen, in eine Richtung schaut, soll dort etwas
## vor sich gehen“). Alles billig: wenige Teilchen um den Spieler und eine Bildschicht.
##   – der Kopf bewegt sich ganz leicht (Atem, Schwanken; mehr bei Angst)
##   – Nebelschwaden ziehen mit dem Wind durch den Wald
##   – Schnee weht über den Boden und rieselt von den Ästen
##   – Vögel ziehen über den Himmel, nachts wandert selten ein Licht
##   – Gegenlicht: Sonne im Bild gibt Schein und Linsenflecken (RetroFilter.set_flare)
## Werte: data/world/live_world.json.

const PATH := "res://data/world/live_world.json"

## Winzige Drehung der Kamera im Bogenmaß (x = seitlich, y = auf/ab); Player legt sie auf camera.rotation.y/.x
static var head := Vector2.ZERO
static var _data: Dictionary = {}

var _player: Player
var _rng := RandomNumberGenerator.new()
var _t: float = 0.0
var _wisps: CPUParticles3D
var _drift: CPUParticles3D
var _puff: CPUParticles3D
var _puff_t: float = 8.0
var _flock: Node3D
var _flock_vel := Vector3.ZERO
var _flock_t: float = 0.0
var _bird_t: float = 20.0
var _light: MeshInstance3D
var _light_t: float = 0.0
var _light_vel := Vector3.ZERO
var _light_check: float = 30.0
var _glitter: CPUParticles3D
var _treefall: CPUParticles3D
var _flare: float = 0.0
var flare_now: float = 0.0   ## für Tests


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_data = d
	return _data


static func _sec(group: String) -> Dictionary:
	return data().get(group, {})


func _ready() -> void:
	name = "LiveWorld"
	_rng.randomize()
	var w := _sec("wisps")
	_wisps = _particles("Wisps", int(w.get("amount", 16)), 26.0, Vector3(26, 0.9, 26), float(w.get("size_m", 7.0)), Color(0.86, 0.89, 0.93, float(w.get("alpha", 0.075))))
	_wisps.scale_amount_min = 0.6
	_wisps.scale_amount_max = 1.5
	(_wisps.mesh as QuadMesh).material = BreathFog.mist_mat(_soft_dot(), Color(0.86, 0.89, 0.93, float(w.get("alpha", 0.075))), Vector2(0.4, 3.0), 0.6)
	var d := _sec("snow_drift")
	_drift = _particles("SnowDrift", int(d.get("amount", 80)), 2.4, Vector3(15, 0.06, 15), 0.07, Color(0.95, 0.97, 1.0, 0.75))
	_puff = _particles("BranchSnow", 90, 3.4, Vector3(0.7, 0.2, 0.7), 0.06, Color(0.96, 0.97, 1.0, 0.85))
	_puff.one_shot = true
	_puff.explosiveness = 0.75
	_puff.preprocess = 0.0
	_puff.gravity = Vector3(0, -1.5, 0)
	_puff.initial_velocity_max = 0.5
	_puff.damping_min = 0.3
	_puff.damping_max = 0.8
	_puff.scale_amount_min = 0.5
	_puff.scale_amount_max = 1.8
	# Eiskristalle in der Luft und Rieseln aus den Kronen (18.12. abends: „alles statisch“ – deutlicher machen)
	var gl := _sec("glitter")
	_glitter = _particles("Glitter", int(gl.get("amount", 70)), 2.2, Vector3(7, 2.2, 7), 0.016, Color(1.0, 1.0, 1.0, 1.0))
	_glitter.gravity = Vector3(0, -0.12, 0)
	_glitter.spread = 180.0
	_glitter.initial_velocity_min = 0.02
	_glitter.initial_velocity_max = 0.15
	var gm := ((_glitter.mesh as QuadMesh).material as StandardMaterial3D)
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	# blitzt kurz auf statt gleichmäßig zu leuchten
	var blink := Gradient.new()
	blink.offsets = PackedFloat32Array([0.0, 0.42, 0.5, 0.58, 1.0])
	blink.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.05), Color(1, 1, 1, 1), Color(1, 1, 1, 0.05), Color(1, 1, 1, 0)])
	_glitter.color_ramp = blink
	var tf := _sec("tree_fall")
	_treefall = _particles("TreeFall", int(tf.get("amount", 22)), 5.0, Vector3(11, 0.5, 11), 0.03, Color(0.2, 0.17, 0.13, 0.95))
	_treefall.direction = Vector3(0, -1, 0)
	_treefall.spread = 20.0
	_treefall.gravity = Vector3(0, -0.9, 0)
	_treefall.initial_velocity_min = 0.2
	_treefall.initial_velocity_max = 0.6
	_treefall.scale_amount_min = 0.5
	_treefall.scale_amount_max = 1.6
	add_child(LiveMore.new())      # Schwebeflocken, sichtbare Böen, Lichtbahnen im Wald, Krähen (Christian 23.12.)
	add_child(Bats.new())          # Fledermäuse: Dämmerung und Höhle (Christian 23.12.)
	add_child(LiveDetails.new())   # Mücken, Falter, Mäuse, kleine Vögel, Nebelbänke, Rauch, Tropfen, Sternschnuppen


func _exit_tree() -> void:
	head = Vector2.ZERO


func _soft_dot() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


func _particles(n: String, amount: int, life: float, box: Vector3, size: float, col: Color) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = n
	p.amount = maxi(1, amount)
	p.lifetime = life
	p.preprocess = life
	p.emitting = false
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = box
	p.direction = Vector3(1, 0, 0)
	p.spread = 25.0
	p.gravity = Vector3.ZERO
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.albedo_texture = _soft_dot()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# sanft kommen und gehen
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	p.color_ramp = ramp
	add_child(p)
	return p


func _process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player") as Player
		if _player == null:
			return
	_t += delta
	var pp := _player.global_position
	var cam := _player.camera
	var outside := not Cabin.is_inside(pp) and not Shed.is_inside(pp) and not RootChamber.is_inside(pp)
	var wind := Wind.current
	var wdir := Vector3(wind.dir.x, 0, wind.dir.y).normalized() if wind else Vector3(1, 0, 0)
	var ws := wind.at(pp) if wind else 0.2
	_update_head(delta)
	_update_wisps(pp, outside, wdir, ws)
	_update_snow(delta, pp, cam, outside, wdir, ws)
	_update_birds(delta, pp, outside)
	_update_night_light(delta, pp, outside)
	_update_flare(delta, cam, outside)
	_update_air(pp, cam, outside, wdir, ws)


# --- Kopf ----------------------------------------------------------------------------------

func _update_head(_delta: float) -> void:
	var c := _sec("head_idle")
	var fear := _player.fear.level if _player.fear else 0.0
	var k := 1.0 + fear * float(c.get("fear_extra", 1.0))
	var breath := deg_to_rad(float(c.get("breath_deg", 0.16)))
	var drift := deg_to_rad(float(c.get("drift_deg", 0.28)))
	if GameState.dead or EventBus.sleeping:
		head = head.lerp(Vector2.ZERO, 0.1)
		return
	# Atem (Blick hebt und senkt sich, schneller bei Angst) + langsames Schwanken des Körpers
	var rate := 1.15 + fear * 1.6
	head = Vector2(
		(sin(_t * 0.41) + sin(_t * 0.23 + 1.7) * 0.6) * drift,
		sin(_t * rate) * breath * k + sin(_t * 0.31 + 0.6) * drift * 0.4)


# --- Nebelschwaden -----------------------------------------------------------------------------

func _update_wisps(pp: Vector3, outside: bool, wdir: Vector3, ws: float) -> void:
	var c := _sec("wisps")
	var night := TimeManager.is_night()
	var h := TimeManager.hour
	var w := WorldState.weather
	# viel bei Nacht, Dämmerung, Nebel, Schnee und nach Regen – am hellen Tag nur ein Hauch
	var dusk := h < 9.5 or h > 15.0
	var share := 1.0 if (night or dusk or w == "fog" or w == "snow" or WorldState.wetness > 0.4) else float(c.get("day_share", 0.35))
	if w == "storm" or w == "rain":
		share *= 0.4
	_wisps.emitting = outside and int(c.get("amount", 16)) > 0
	_wisps.color = Color(1, 1, 1, clampf(share, 0.05, 1.0))   # weniger = durchsichtiger (CPU-Teilchen kennen keinen Mengenregler)
	_wisps.global_position = Vector3(pp.x, Terrain.height_at(pp.x, pp.z) + 1.1, pp.z)
	var sp := float(c.get("speed", 0.45)) * (0.5 + ws)
	_wisps.direction = wdir
	_wisps.initial_velocity_min = sp * 0.5
	_wisps.initial_velocity_max = sp


# --- Schnee: Verwehungen am Boden, Rieseln von den Ästen ----------------------------------------------

func _update_snow(delta: float, pp: Vector3, cam: Camera3D, outside: bool, wdir: Vector3, ws: float) -> void:
	var d := _sec("snow_drift")
	var sp: Array = d.get("speed", [2.4, 5.0])
	var blowing := outside and WorldState.snow >= float(d.get("from_snow", 0.22)) and ws >= float(d.get("from_wind", 0.3))
	_drift.emitting = blowing
	if blowing:
		# ein Stück gegen den Wind versetzt, damit die Schleier durchs Bild ziehen
		var at := pp - wdir * 6.0
		_drift.global_position = Vector3(at.x, Terrain.height_at(pp.x, pp.z) + 0.1, at.z)
		_drift.direction = (wdir + Vector3(0, 0.04, 0)).normalized()
		_drift.spread = 9.0
		_drift.initial_velocity_min = float(sp[0]) * (0.6 + ws)
		_drift.initial_velocity_max = float(sp[1]) * (0.6 + ws)
		_drift.color = Color(1, 1, 1, clampf(ws * 1.4, 0.3, 1.0))
	var b := _sec("branch_snow")
	_puff_t -= delta
	if _puff_t <= 0.0:
		var ev: Array = b.get("every_seconds", [7, 22])
		_puff_t = _rng.randf_range(float(ev[0]), float(ev[1]))
		if outside and WorldState.snow >= float(b.get("from_snow", 0.3)):
			var dist: Array = b.get("distance", [7, 24])
			var hgt: Array = b.get("height", [5, 9])
			var fwd := -cam.global_transform.basis.z
			fwd.y = 0.0
			fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
			var at2 := pp + fwd.rotated(Vector3.UP, _rng.randf_range(-0.8, 0.8)) * _rng.randf_range(float(dist[0]), float(dist[1]))
			# nur, wo auch Bäume stehen (nicht auf dem Hof, nicht auf Lichtungen)
			if Vector2(at2.x, at2.z).length() > 24.0 and Stealth.canopy(at2) > 0.3:
				_puff.global_position = Vector3(at2.x, Terrain.height_at(at2.x, at2.z) + _rng.randf_range(float(hgt[0]), float(hgt[1])), at2.z)
				_puff.restart()
				_puff.emitting = true


# --- Luft: Eiskristalle, Rieseln aus den Kronen -------------------------------------------------------------

func _update_air(pp: Vector3, cam: Camera3D, outside: bool, wdir: Vector3, ws: float) -> void:
	var w := WorldState.weather
	var day := not TimeManager.is_night()
	var fwd := -cam.global_transform.basis.z
	# Eiskristalle: am Tag, wenn Schnee liegt und es nicht gerade schneit oder stürmt
	_glitter.emitting = outside and day and int(_sec("glitter").get("amount", 70)) > 0 \
		and WorldState.snow >= float(_sec("glitter").get("from_snow", 0.2)) and w != "storm" and w != "rain" and w != "fog"
	_glitter.global_position = cam.global_position + fwd * 5.0
	# Rieseln: nur unter Bäumen, immer – bei Wind mehr zur Seite
	_treefall.emitting = outside and int(_sec("tree_fall").get("amount", 22)) > 0 and Stealth.canopy(pp) > 0.3
	_treefall.global_position = Vector3(pp.x, pp.y + 6.5, pp.z) + fwd * 3.0 - wdir * ws * 3.0
	_treefall.gravity = Vector3(wdir.x * ws * 0.8, -0.9, wdir.z * ws * 0.8)


func air_on() -> Array:
	return [_glitter.emitting, _treefall.emitting]


# --- Vögel -----------------------------------------------------------------------------------

func _update_birds(delta: float, pp: Vector3, outside: bool) -> void:
	var c := _sec("birds")
	if _flock != null:
		_flock_t -= delta
		_flock.global_position += _flock_vel * delta
		var i := 0
		for b in _flock.get_children():
			# Flügelschlag: jeder etwas anders
			(b as Node3D).scale.x = 0.35 + 0.65 * absf(sin(_t * (6.0 + float(i % 3)) + float(i) * 1.3))
			i += 1
		if _flock_t <= 0.0:
			_flock.queue_free()
			_flock = null
		return
	_bird_t -= delta
	if _bird_t > 0.0:
		return
	var ev: Array = c.get("every_seconds", [45, 130])
	_bird_t = _rng.randf_range(float(ev[0]), float(ev[1]))
	if not outside or TimeManager.is_night() or WorldState.weather == "storm":
		return
	# still, wenn die Natur gerade schweigt (etwas ist da)
	for n in get_tree().current_scene.get_children():
		if n is NatureAmbience and (n as NatureAmbience).silence_level() > 0.5:
			return
	var cnt: Array = c.get("count", [4, 9])
	var hgt: Array = c.get("height", [35, 70])
	var dist: Array = c.get("distance", [70, 150])
	var speed := float(c.get("speed", 9.5))
	var ang := _rng.randf() * TAU
	var mid := pp + Vector3(cos(ang), 0, sin(ang)) * _rng.randf_range(float(dist[0]), float(dist[1]))
	var dir := Vector3(-sin(ang), 0, cos(ang)).rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5))
	_flock = Node3D.new()
	_flock.name = "Flock"
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.03, 0.03, 0.035)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in _rng.randi_range(int(cnt[0]), int(cnt[1])):
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.95, 0.22)
		q.orientation = PlaneMesh.FACE_Y
		mi.mesh = q
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# lockere Kette hintereinander
		mi.position = -dir * float(i) * _rng.randf_range(1.6, 2.6) + Vector3(_rng.randf_range(-2.0, 2.0), _rng.randf_range(-1.2, 1.2), _rng.randf_range(-2.0, 2.0))
		_flock.add_child(mi)
	add_child(_flock)
	var travel := float(dist[1]) * 1.6
	_flock.global_position = mid - dir * travel * 0.5 + Vector3(0, Terrain.height_at(pp.x, pp.z) - pp.y + pp.y + _rng.randf_range(float(hgt[0]), float(hgt[1])), 0)
	_flock.rotation.y = atan2(-dir.z, dir.x)   # Flügel quer zur Flugrichtung
	_flock_vel = dir * speed
	_flock_t = travel / speed


func flock_active() -> bool:
	return _flock != null


# --- Nachts: ein Licht, das wandert ----------------------------------------------------------------

func _update_night_light(delta: float, pp: Vector3, outside: bool) -> void:
	var c := _sec("night_light")
	if _light != null:
		_light_t -= delta
		# manchmal bleibt es stehen
		var pause := sin(_t * 0.21) > 0.72
		if not pause:
			_light.global_position += _light_vel * delta
		if _light_t <= 0.0 or not TimeManager.is_night():
			_light.queue_free()
			_light = null
		return
	_light_check -= delta
	if _light_check > 0.0:
		return
	_light_check = 20.0
	if not outside or not TimeManager.is_night() or WorldState.weather != "clear":
		return
	if _rng.randf() >= float(c.get("chance_per_minute", 0.1)) / 3.0:
		return
	_light = MeshInstance3D.new()
	_light.name = "NightLight"
	var s := SphereMesh.new()
	s.radius = 1.1
	s.height = 2.2
	s.radial_segments = 8
	s.rings = 4
	_light.mesh = s
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.85, 0.92, 1.0)
	m.disable_fog = true
	_light.material_override = m
	_light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_light)
	var ang := _rng.randf() * TAU
	_light.global_position = pp + Vector3(cos(ang) * 700.0, _rng.randf_range(300.0, 520.0), sin(ang) * 700.0)
	_light_vel = Vector3(-sin(ang), 0, cos(ang)).rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * _rng.randf_range(7.0, 14.0)
	var sec: Array = c.get("seconds", [40, 80])
	_light_t = _rng.randf_range(float(sec[0]), float(sec[1]))


# --- Gegenlicht ------------------------------------------------------------------------------

func _update_flare(delta: float, cam: Camera3D, outside: bool) -> void:
	var c := _sec("flare")
	var rf := get_tree().get_first_node_in_group("retro_filter") as RetroFilter
	var dn := DayNightEnvironment.current
	if rf == null or dn == null or dn.sun == null:
		return
	var want := 0.0
	var uv := Vector2(0.5, 0.2)
	var strength := float(c.get("strength", 0.55))
	if strength > 0.0 and dn.sun.visible and dn.sun.light_energy > 0.08 and not TimeManager.is_night():
		var to_sun := dn.sun.global_transform.basis.z
		var far := cam.global_position + to_sun * 500.0
		if to_sun.y > -0.02 and not cam.is_position_behind(far):
			var vp := cam.get_viewport().get_visible_rect().size
			uv = cam.unproject_position(far) / vp
			# auch knapp außerhalb des Bildes scheint sie noch herein
			var off := maxf(maxf(-uv.x, uv.x - 1.0), maxf(-uv.y, uv.y - 1.0))
			var in_view := clampf(1.0 - off / 0.25, 0.0, 1.0)
			if in_view > 0.0:
				var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + to_sun * 260.0)
				q.exclude = [_player.get_rid()]
				var hit := cam.get_world_3d().direct_space_state.intersect_ray(q)
				var open := hit.is_empty() or (hit["collider"] as Node).is_in_group("see_through")
				if open:
					# Wolken und Wetter nehmen sie weg; drinnen kommt sie nur durchs Fenster
					want = strength * in_view * clampf(dn.sun.light_energy / 1.3, 0.0, 1.0) * (1.0 if outside else 0.7)
	_flare = move_toward(_flare, want, delta * (1.6 if want > _flare else 3.0))
	flare_now = _flare
	rf.set_flare(uv, _flare, float(c.get("ghosts", 0.35)), dn.sun.light_color.lerp(Color(1, 0.9, 0.75), 0.5))
