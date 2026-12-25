class_name GlassFurnace
extends Node3D
## Der Ofen in der letzten Glashütte (Christian 25.12.2026: man lässt das Wesen selbst frei). Darin steht ein Klumpen zähes Glas, groß wie
## ein kauernder Mensch, mit dunklen Knochen; vorn steckt eine Linse. Um sie zu lösen, muss man nachlegen (das Glas wird weich) oder die
## Glut herausziehen (es wird spröde) – beides ist falsch. Hat man die Linse und schaut einen Moment nicht hin, knackt es: Der Klumpen ist
## offen und leer. Barfüßige Abdrücke führen hinaus, erst bis auf den Boden geschmolzen, nach zwanzig Metern nur noch kalt, dann keine mehr.
## Man sieht nichts davon geschehen, und niemand sagt etwas dazu. Danach darf der Gläserne jagen (GlassDirector).

enum Stage { STILL, WORKING, READY, TAKEN, OPEN }

const WAIT_HOURS := 0.75          ## so lange braucht der Ofen
const UNSEEN_SECONDS := 1.6       ## so lange darf man nicht hinsehen
const PRINT_DAYS := 2.5

var stage: Stage = Stage.STILL
var hot := true                   ## nachgelegt (true) oder ausgeräumt (false)
var ready_at := 0.0
var opened_at := -1.0
var _glow := 0.45
var _lump: MeshInstance3D
var _lump_mat: ShaderMaterial
var _bones: Node3D
var _lens: Node3D
var _shell: Node3D
var _light: OmniLight3D
var _embers: StandardMaterial3D
var _smoke: CPUParticles3D
var _unseen := 0.0
var _check := 0.0
var _prints: Array[Node3D] = []
var _todo: Array = []             ## Abdrücke, die noch ungesehen erscheinen müssen


func _ready() -> void:
	add_to_group("persistent")
	add_to_group("heat_source")
	_build()
	GameState.restore(self)
	_apply()


func persist_key() -> String:
	return str(get_path())


func get_state() -> Dictionary:
	return {"stage": stage, "hot": hot, "ready": ready_at, "opened": opened_at}


func set_state(s: Dictionary) -> void:
	stage = int(s.get("stage", 0)) as Stage
	hot = bool(s.get("hot", true))
	ready_at = float(s.get("ready", 0.0))
	opened_at = float(s.get("opened", -1.0))


## Wärmt die Hütte (heat_source), solange er nicht ausgeräumt ist.
func heat_at(pos: Vector3) -> float:
	if stage != Stage.STILL and not hot:
		return 0.0
	var q := (get_parent() as Node3D).to_local(pos) if get_parent() is Node3D else pos
	return 0.5 if absf(q.x) < 4.5 and absf(q.z) < 3.5 and q.y > -0.5 and q.y < 3.0 else 0.0


func hours_left() -> float:
	return 24.0 if stage == Stage.STILL or hot else 0.0


# --- Aufbau -------------------------------------------------------------------------------------------------

func _build() -> void:
	var brick := PlaceKit.mat("masonry_dark")
	var iron := PlaceKit.mat("rust")
	# Trommel aus neun Wandstücken, vorn offen (Öffnung ab 0,62 m)
	const N := 9
	const R := 1.18
	const OPEN := 54.0            # Öffnungswinkel vorn (Grad)
	for k in N:
		var step := (360.0 - OPEN) / (N - 1)
		var a := 0.0 if k == 0 else deg_to_rad(OPEN * 0.5 + step * (k - 0.5))
		var p := Vector3(sin(a) * R, 0, cos(a) * R)
		var w := 2.0 * R * tan(deg_to_rad((OPEN if k == 0 else step) * 0.5)) + (0.0 if k == 0 else 0.16)
		if k == 0:
			BuildKit.box(self, Vector3(w + 0.2, 0.6, 0.34), p + Vector3(0, 0.3, 0), brick, false, Vector3(0, 0, 0))
			# Bogen über der Öffnung
			BuildKit.box(self, Vector3(w + 0.24, 0.24, 0.36), p + Vector3(0, 1.68, 0), brick, false)
			BuildKit.box(self, Vector3(w + 0.16, 0.05, 0.46), p + Vector3(0, 0.625, 0.03), iron, false)
			continue
		BuildKit.box(self, Vector3(w, 1.8, 0.34), p + Vector3(0, 0.9, 0), brick, false, Vector3(0, rad_to_deg(a), 0))
	# Kuppel außen, dunkle Kammer innen
	var prof := PackedVector2Array()
	for k in 9:
		var t := k / 8.0 * PI * 0.5
		prof.append(Vector2(maxf(cos(t) * 1.34, 0.02), 1.78 + sin(t) * 0.72))
	BuildKit.lathe(self, prof, Vector3.ZERO, brick)
	BuildKit.cylinder(self, 1.05, 0.05, Vector3(0, 0.6, 0), PlaceDetail.col(Color(0.12, 0.08, 0.06), 1.0), false, Vector3.ZERO, -1.0, 20)
	var soot := StandardMaterial3D.new()
	soot.albedo_color = Color(0.07, 0.05, 0.045)
	soot.roughness = 1.0
	soot.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ceil := BuildKit.cylinder(self, 1.05, 0.04, Vector3(0, 1.8, 0), soot, false, Vector3.ZERO, -1.0, 20)
	ceil.name = "ChamberTop"
	# Eisenbänder, Schlot bis übers Dach
	for y: float in [0.45, 1.62]:
		HandKit.tube(self, HandKit.arc(Vector3(0, y, 0), 1.4, 24.0, 336.0, 30, Vector3.BACK, Vector3.RIGHT), 0.022, iron, 6, Vector3.UP)
	BuildKit.box(self, Vector3(0.72, 3.9, 0.72), Vector3(0, 4.1, -0.25), brick, false)
	BuildKit.box(self, Vector3(0.9, 0.12, 0.9), Vector3(0, 6.05, -0.25), PlaceKit.mat("stone"), false)
	# Rauch: Man sieht ihn vom Weg aus, bevor man die Hütte sieht. Niemand hat Feuer gemacht.
	_smoke = ParticlesKit.plume(36, 9.0)
	_smoke.name = "Smoke"
	_smoke.position = Vector3(0, 6.2, -0.25)
	_smoke.visibility_range_end = 220.0
	_smoke.gravity = Vector3(0.1, 0.12, 0.05)
	add_child(_smoke)
	# Schürloch unten mit Eisentür, Glut dahinter
	_embers = StandardMaterial3D.new()
	_embers.albedo_color = Color(0.2, 0.05, 0.02)
	_embers.emission_enabled = true
	_embers.emission = Color(1.0, 0.32, 0.06)
	_embers.emission_energy_multiplier = 1.0
	var hole := BuildKit.box(self, Vector3(0.42, 0.24, 0.04), Vector3(0, 0.26, R + 0.165), _embers, false)
	hole.name = "Embers"
	for k in 5:
		BuildKit.box(self, Vector3(0.022, 0.26, 0.03), Vector3(-0.17 + k * 0.085, 0.26, R + 0.19), iron, false)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(self, Vector3(0.05, 0.36, 0.05), Vector3(sx * 0.24, 0.26, R + 0.19), iron, false)
	for y: float in [0.1, 0.42]:
		BuildKit.box(self, Vector3(0.53, 0.05, 0.05), Vector3(0, y, R + 0.19), iron, false)
	# Glutbett in der Kammer (Ring um den Klumpen)
	var ash := PlaceDetail.col(Color(0.1, 0.085, 0.08), 1.0)
	BuildKit.cylinder(self, 0.98, 0.03, Vector3(0, 0.63, 0), ash, false, Vector3.ZERO, -1.0, 20)
	var bed := Node3D.new()
	bed.name = "EmberBed"
	add_child(bed)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1721
	for k in 120:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.95
		var at := Vector3(sin(a) * r, 0.645 + rng.randf() * 0.02, cos(a) * r)
		var glowing := rng.randf() < 0.42
		var c := BuildKit.box(bed, Vector3(rng.randf_range(0.03, 0.09), rng.randf_range(0.02, 0.05), rng.randf_range(0.03, 0.07)), at, _embers if glowing else ash, false,
				Vector3(rng.randf_range(-20, 20), rng.randf() * 360.0, rng.randf_range(-20, 20)))
		if glowing:
			c.name = "Coal%d" % k
	_light = OmniLight3D.new()
	_light.name = "FurnaceLight"
	_light.light_color = Color(1.0, 0.5, 0.2)
	_light.omni_range = 5.5
	_light.shadow_enabled = false
	_light.light_volumetric_fog_energy = 0.0
	_light.position = Vector3(0, 1.15, R + 0.35)
	add_child(_light)
	BuildKit.collider_box(self, Vector3(2.5, 2.4, 2.5), Vector3(0, 1.2, 0))
	_build_lump()
	_build_shell()
	var fire := Use.new()
	fire.name = "FireDoor"
	fire.furnace = self
	fire.part = "fire"
	fire.box = Vector3(0.9, 0.5, 0.4)
	fire.position = Vector3(0, 0.27, R + 0.3)
	add_child(fire)
	var glass := Use.new()
	glass.name = "Lump"
	glass.furnace = self
	glass.part = "glass"
	glass.box = Vector3(0.95, 0.95, 0.4)
	glass.position = Vector3(0, 1.12, R + 0.3)
	add_child(glass)


## Kauernde Gestalt aus dunklen Knochen in einem Klumpen Glas.
func _build_lump() -> void:
	_lump = BuildKit.sphere(self, 0.5, Vector3(0, 1.17, 0.45), null, Vector3(0.82, 1.0, 0.78), 28)
	_lump.name = "GlassLump"
	# Hafen: der dicke Tontiegel, in dem es sitzt
	var clay := Look.photo_mat(PlaceKit.mat("mud"), "rock", 0.8, Color(0.5, 0.36, 0.28))
	BuildKit.lathe(self, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.34, 0.0), Vector2(0.45, 0.12), Vector2(0.47, 0.3), Vector2(0.45, 0.33), Vector2(0.39, 0.32), Vector2(0.37, 0.24)]), Vector3(0, 0.64, 0.45), clay)
	_lump_mat = ShaderMaterial.new()
	_lump_mat.shader = load("res://shaders/glass_lump.gdshader")
	_lump.material_override = _lump_mat
	_lump.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bones = Node3D.new()
	_bones.name = "Bones"
	_bones.position = Vector3(0, 1.17, 0.45)
	_bones.rotation_degrees = Vector3(0, 38, 0)
	add_child(_bones)
	bones(_bones)
	_lens = Node3D.new()
	_lens.name = "Lens"
	_lens.position = Vector3(0.13, 1.06, 0.82)
	_lens.rotation_degrees = Vector3(-8, 6, 0)
	add_child(_lens)
	var clear := StandardMaterial3D.new()
	clear.albedo_color = Color(0.62, 0.78, 0.86, 0.16)
	clear.rim_enabled = true
	clear.rim = 1.0
	clear.rim_tint = 0.2
	clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.roughness = 0.02
	clear.metallic_specular = 1.0
	clear.emission_enabled = true
	clear.emission = Color(1.0, 0.86, 0.62)
	clear.emission_energy_multiplier = 0.03
	clear.render_priority = 2
	BuildKit.sphere(_lens, 0.06, Vector3.ZERO, clear, Vector3(1, 1, 0.32), 20)
	var ring := StandardMaterial3D.new()   # geschliffener Rand
	ring.albedo_color = Color(0.72, 0.84, 0.86)
	ring.roughness = 0.15
	HandKit.tube(_lens, HandKit.arc(Vector3.ZERO, 0.06, 0.0, 360.0, 28, Vector3.UP, Vector3.RIGHT), 0.0032, ring, 6)


static func bones(p: Node3D) -> void:
	var m := PlaceDetail.col(Color(0.035, 0.028, 0.026), 0.9)
	# Schädel, zu lang nach hinten, Kinn auf den Knien
	BuildKit.sphere(p, 0.092, Vector3(0, 0.27, 0.11), m, Vector3(0.86, 1.05, 1.5), 14).rotation_degrees.x = 24.0
	BuildKit.box(p, Vector3(0.085, 0.03, 0.1), Vector3(0, 0.185, 0.2), m, false, Vector3(28, 0, 0))
	# Wirbelsäule im Bogen, Rippen
	var sp := PackedVector3Array()
	for k in 9:
		var a := deg_to_rad(-62.0 + k * 17.0)
		sp.append(Vector3(0, sin(a) * 0.3 - 0.02, -cos(a) * 0.24 + 0.03))
	HandKit.loft(p, sp, PackedVector2Array([Vector2(0.024, 0.024)]), m, 7)
	for k in 6:
		var c: Vector3 = sp[3] .lerp(sp[7], k / 5.0)
		for s: float in [-1.0, 1.0]:
			var pts := PackedVector3Array()
			for j in 6:
				var a := deg_to_rad(5.0 + j * 27.0)
				pts.append(c + Vector3(sin(a) * 0.125 * s, -j * 0.012, (1.0 - cos(a)) * 0.095))
			HandKit.loft(p, pts, PackedVector2Array([Vector2(0.0085, 0.0085), Vector2(0.005, 0.005)]), m, 5)
	# lange Arme um die Beine, Beine angezogen
	for s: float in [-1.0, 1.0]:
		var sh := Vector3(0.13 * s, 0.17, 0.0)
		var el := Vector3(0.24 * s, -0.08, 0.13)
		var wr := Vector3(0.05 * s, -0.17, 0.29)
		HandKit.loft(p, PackedVector3Array([sh, sh.lerp(el, 0.5) + Vector3(0.012 * s, 0, 0), el]), PackedVector2Array([Vector2(0.019, 0.019), Vector2(0.012, 0.012), Vector2(0.018, 0.018)]), m, 6)
		HandKit.loft(p, PackedVector3Array([el, wr]), PackedVector2Array([Vector2(0.015, 0.015), Vector2(0.01, 0.01)]), m, 6)
		for f in 4:
			HandKit.loft(p, PackedVector3Array([wr, wr + Vector3(-0.05 * s, 0.018 - f * 0.018, 0.03), wr + Vector3(-0.13 * s, 0.03 - f * 0.024, 0.0)]), PackedVector2Array([Vector2(0.006, 0.006), Vector2(0.002, 0.002)]), m, 5)
		var hip := Vector3(0.07 * s, -0.28, -0.05)
		var kn := Vector3(0.1 * s, 0.09, 0.23)
		var an := Vector3(0.06 * s, -0.34, 0.17)
		HandKit.loft(p, PackedVector3Array([hip, kn]), PackedVector2Array([Vector2(0.024, 0.024), Vector2(0.02, 0.02)]), m, 7)
		HandKit.loft(p, PackedVector3Array([kn, an]), PackedVector2Array([Vector2(0.021, 0.021), Vector2(0.013, 0.013)]), m, 7)
		HandKit.loft(p, PackedVector3Array([an, an + Vector3(0.0, -0.03, 0.1)]), PackedVector2Array([Vector2(0.016, 0.012), Vector2(0.008, 0.006)]), m, 6)


## Danach: eine aufgebrochene Schale, innen glatt, Scherben auf dem Boden davor.
func _build_shell() -> void:
	_shell = Node3D.new()
	_shell.name = "OpenShell"
	_shell.position = Vector3(0, 1.17, 0.45)
	add_child(_shell)
	var m := PlacesGlass.forest_glass(0.5).duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rng := RandomNumberGenerator.new()
	rng.seed = 1904
	var glass := SurfaceTool.new()
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := SurfaceTool.new()
	rim.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Schale von einem zackigen Bruchrand (hinten hoch, vorn tief) bis zum Boden; am Rand ein schmaler weißer Splitterstreifen
	const NU := 72
	const NV := 14
	var edge: Array[float] = []
	for i in NU:
		var front := 0.5 + 0.5 * cos(TAU * i / NU)
		var jag := rng.randf_range(-0.16, 0.16) if i % 2 == 0 else rng.randf_range(-0.05, 0.05)
		edge.append(lerpf(0.72, 1.62, smoothstep(0.1, 0.85, front)) + jag + (rng.randf_range(-0.34, -0.2) if i % 9 == 4 else 0.0))
	var pt := func(i: int, v: float) -> Vector3:
		var u := TAU * i / NU
		return Vector3(sin(v) * sin(u) * 0.41, cos(v) * 0.5, sin(v) * cos(u) * 0.39)
	for i in NU:
		var e0 := edge[i]
		var e1 := edge[(i + 1) % NU]
		for j in NV + 1:
			var st := rim if j == 0 else glass
			var t0 := 0.0 if j == 0 else 0.03 + 0.97 * (j - 1) / NV
			var t1 := 0.03 if j == 0 else 0.03 + 0.97 * j / NV
			var a: Vector3 = pt.call(i, lerpf(e0, PI, t0))
			var b: Vector3 = pt.call(i + 1, lerpf(e1, PI, t0))
			var d: Vector3 = pt.call(i, lerpf(e0, PI, t1))
			var e: Vector3 = pt.call(i + 1, lerpf(e1, PI, t1))
			for q: Vector3 in [a, b, d, b, e, d]:
				st.set_normal(q.normalized())
				st.add_vertex(q)
	var frosty := m.duplicate() as StandardMaterial3D
	frosty.albedo_color = Color(0.82, 0.92, 0.88, 0.85)
	frosty.roughness = 0.35
	for part: Array in [["Shell", glass, m], ["ShellRim", rim, frosty]]:
		var mi := MeshInstance3D.new()
		mi.name = part[0]
		mi.mesh = (part[1] as SurfaceTool).commit()
		mi.material_override = part[2]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_shell.add_child(mi)
	for k in 34:
		var a := rng.randf_range(-1.1, 1.1)
		var r := rng.randf_range(0.25, 1.5)
		BuildKit.box(_shell, Vector3(rng.randf_range(0.02, 0.12), 0.007, rng.randf_range(0.02, 0.1)), Vector3(sin(a) * r, -1.135 + rng.randf() * 0.004, 1.0 + cos(a) * r), m, false,
				Vector3(rng.randf_range(-5, 5), rng.randf() * 360.0, rng.randf_range(-5, 5)))


# --- Bedienen --------------------------------------------------------------------------------------------------

func prompt_for(part: String) -> String:
	if part == "fire":
		if stage == Stage.STILL:
			return "[E] Nachlegen   (Holz %d/3)" % mini(Inventory.count("wood"), 3)
		return ""
	match stage:
		Stage.STILL:
			return "[E] In den Ofen schauen"
		Stage.WORKING:
			return "[E] Nach der Linse sehen"
		Stage.READY:
			return "[E] Linse herausnehmen"
	return ""


func use(part: String, secondary: bool) -> void:
	if part == "fire":
		if stage != Stage.STILL:
			return
		if not secondary:
			if Inventory.count("wood") < 3:
				EventBus.notify("Dafür brauche ich drei Scheit Holz.", 3.0)
				return
			Inventory.remove("wood", 3)
			SoundBank.play_at(self, "collect_stone", global_position + Vector3(0, 0.3, 1.2), -6.0, 0.8)
		else:
			SoundBank.play_at(self, "clatter", global_position + Vector3(0, 0.3, 1.2), -8.0, 0.8)
		start(not secondary)
		return
	match stage:
		Stage.STILL:
			Tasks.flag("glass_lump_seen")
			EventBus.notify("Vorn im Glas steckt eine Linse, klar wie Wasser. Das Glas ist zäh, sie sitzt fest. Heißer würde es weich. Kalt würde es spröde.", 7.0)
		Stage.WORKING:
			EventBus.notify("Wird schon weicher. Noch nicht." if hot else "Es knistert beim Abkühlen. Noch nicht.", 3.5)
		Stage.READY:
			take()


## Nachlegen (warm = true) oder Glut herausziehen
func start(warm: bool) -> void:
	hot = warm
	stage = Stage.WORKING
	ready_at = TimeManager.get_total_hours() + WAIT_HOURS
	_apply()


func take() -> void:
	stage = Stage.TAKEN
	_unseen = 0.0
	Inventory.add("clear_lens", 1)
	SoundBank.play_ui(self, "pickup", -4.0)
	EventBus.notify("Glaslinse. Vor der Uhrlampe reicht das Licht viel weiter.", 5.0)
	_apply()


# --- Ablauf ----------------------------------------------------------------------------------------------------

func _apply() -> void:
	var open := stage == Stage.OPEN
	_lump.visible = not open
	_bones.visible = not open
	_shell.visible = open
	_lens.visible = stage < Stage.TAKEN
	if open and _prints.is_empty() and _todo.is_empty():
		_plan_prints()


func _goal_glow() -> float:
	if stage == Stage.STILL:
		return 0.45
	return 0.95 if hot else 0.03


func _process(delta: float) -> void:
	_glow = move_toward(_glow, _goal_glow(), delta * 0.03)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var far := cam.global_position.distance_to(global_position)
	_smoke.emitting = _glow > 0.12 and far < 230.0
	if far > 90.0:
		return
	var flick := 1.0 + 0.06 * sin(Time.get_ticks_msec() * 0.004) + 0.04 * sin(Time.get_ticks_msec() * 0.011)
	_lump_mat.set_shader_parameter("hot", _glow)
	_embers.emission_energy_multiplier = 1.7 * _glow * flick
	_light.light_energy = 2.0 * _glow * flick
	_light.visible = _light.light_energy > 0.03
	_check -= delta
	if stage == Stage.WORKING and TimeManager.get_total_hours() >= ready_at:
		stage = Stage.READY
	elif stage == Stage.TAKEN:
		_watch(delta)
	elif stage == Stage.OPEN and _check <= 0.0:
		_check = 0.25
		_place_prints()


func _seen(p: Vector3) -> bool:
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null:
		return false
	return pl.camera.is_position_in_frustum(p) and (Unease.current == null or Unease.current.sees(p, 60.0))


## Sobald man einen Moment nicht hinsieht, ist es passiert.
func _watch(delta: float) -> void:
	var pl := get_tree().get_first_node_in_group("player") as Player
	if pl == null or EventBus.sleeping:
		return
	var c := _lump.global_position
	if pl.camera.is_position_in_frustum(c) or pl.camera.is_position_in_frustum(c + Vector3(0, 0.5, 0)):
		if _seen(c + global_basis.z * 0.45) or pl.global_position.distance_to(c) < 4.0:
			_unseen = 0.0
			return
	_unseen += delta
	if _unseen >= UNSEEN_SECONDS:
		release()


func release() -> void:
	if stage == Stage.OPEN:
		return
	stage = Stage.OPEN
	opened_at = TimeManager.get_total_hours()
	SoundBank.play_at(self, "glass_break", _lump.global_position, 4.0, 0.7, 8.0)
	SoundBank.play_at(self, "glass_crack", _lump.global_position, 2.0, 0.6, 8.0)
	Tasks.flag("glass_released")
	if GlassDirector.current:
		GlassDirector.current.on_released()
	_apply()
	print("[Glashütte] der Klumpen ist offen")


# --- Die Spur hinaus --------------------------------------------------------------------------------------------------

## Weg aus der Tür und dann vom Pfad weg in den Wald. Jeder Abdruck erscheint erst, wenn gerade niemand hinsieht.
func _plan_prints() -> void:
	if opened_at < 0.0 or TimeManager.get_total_hours() - opened_at > PRINT_DAYS * 24.0:
		return
	var root := get_parent().get_parent() as Node3D
	var hut := get_parent() as Node3D
	var pts: Array[Vector3] = []
	var from := hut.position + Vector3(0, 0, 4.6)
	var a := from
	var dir := Vector3(-0.25, 0, 1).normalized()
	for i in 34:
		pts.append(a)
		dir = dir.rotated(Vector3.UP, -0.055 if i > 3 else 0.0)
		a += dir * 0.72
	for i in pts.size():
		var d := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := Vector3(d.z, 0, -d.x) * (0.11 if i % 2 == 0 else -0.11)
		var p := root.to_global(pts[i] + side)
		var melt := 1.0 - smoothstep(0.0, 28.0, float(i))
		_todo.append([p, atan2(-d.x, -d.z) + root.global_rotation.y, melt, i % 2 == 0])


func _place_prints() -> void:
	if _todo.is_empty():
		return
	var rest: Array = []
	for t: Array in _todo:
		var p: Vector3 = t[0]
		p.y = Terrain.height_at(p.x, p.z)
		if _seen(p + Vector3(0, 0.05, 0)):
			rest.append(t)
			continue
		_prints.append(_print_mesh(p, t[1], t[2], t[3]))
	_todo = rest


func _print_mesh(p: Vector3, yaw: float, melt: float, left: bool) -> Node3D:
	var g := SnowTracks.ground(p)
	var up: Vector3 = g[1]
	var pm := PlaneMesh.new()
	var len := 0.33 * lerpf(1.0, 1.3, melt)
	pm.size = Vector2(len * 0.46, len)
	var mi := MeshInstance3D.new()
	mi.name = "HotPrint"
	mi.mesh = pm
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/melt_print.gdshader")
	m.set_shader_parameter("print_tex", load("res://assets/textures/tracks/barefoot.png"))
	m.set_shader_parameter("photo_col", load("res://assets/textures/ground/ground_color_array.jpg"))
	m.set_shader_parameter("melt", melt)
	m.render_priority = -18
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 45.0
	add_child(mi)
	mi.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(-1.0 if left else 1.0, 1, 1)), Vector3(p.x, float(g[0]), p.z) + up * 0.024)
	return mi


## Zwei Stellen zum Bedienen: Schürloch (E nachlegen, R Glut herausziehen) und das Glas in der Öffnung.
class Use extends Interactable:
	var furnace: GlassFurnace
	var part := ""
	var box := Vector3.ONE

	func _ready() -> void:
		var area := Area3D.new()
		area.monitoring = false
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = box
		cs.shape = sh
		area.add_child(cs)
		add_child(area)

	func get_prompt(_player: Node) -> String:
		return furnace.prompt_for(part)

	func get_secondary_prompt(_player: Node) -> String:
		return "[R] Glut herausziehen" if part == "fire" and furnace.stage == Stage.STILL else ""

	func interact(_player: Node) -> void:
		furnace.use(part, false)

	func secondary_interact(_player: Node) -> void:
		furnace.use(part, true)
