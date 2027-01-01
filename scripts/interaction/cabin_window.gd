class_name CabinWindow
extends Interactable
## Fenster mit Rahmen, Sprossen und Glas. Ursprung = Mitte der Unterkante,
## lokales -z zeigt nach innen (GDD 7.3).
##
## Zustände: intakt → gesprungen → zerbrochen. Mit 2 Brettern kann man es
## von innen verbarrikadieren; Kreaturen müssen dann erst die Bretter zerlegen.

@export var width: float = 1.0
@export var height: float = 0.9
@export var wall_thickness: float = 0.25
@export var window_name: String = "Fenster"

var health: float = 60.0
var max_health: float = 60.0
var barricade: float = 0.0
var max_barricade: float = 120.0

var _glass: MeshInstance3D
var _glass_body: StaticBody3D
var _cracks: Node3D
var _shards: Node3D
var _jagged: MeshInstance3D  ## Glaszacken, die nach dem Zerbrechen im Rahmen stecken bleiben
var _boards: Array[MeshInstance3D] = []
var _board_body: StaticBody3D
var _handprints: int = 0
## Mit Stoff verhängt (Christian 12.12.): niemand sieht hinein (auch der Lichtstrahl des Suchers nicht), man selbst sieht
## aber auch nicht hinaus. [R] verhängen / abnehmen. Reißt mit, wenn Scheibe und Bretter kaputt sind.
var covered: bool = false
var _cloth: Node3D
var _cloth_body: StaticBody3D


func _ready() -> void:
	add_to_group("entry_point")
	var cfg := ThreatDirector.config
	if cfg:
		max_health = cfg.window_health
		max_barricade = cfg.barricade_health
	health = max_health
	# Christian 15.12.: Rahmen/Laibung und Fensterbank feiner (Foto-Holz statt der groben gezeichneten Bretter)
	var frame := Look.photo_mat(BuildKit.tex_mat("planks_h", 0.6, Color(0.6, 0.55, 0.5)), "furn_fine", 0.5, Color(0.62, 0.52, 0.42))
	var f := 0.07
	var d := wall_thickness + 0.04
	BuildKit.box(self, Vector3(width, f, d), Vector3(0, f * 0.5, 0), frame, false)
	BuildKit.box(self, Vector3(width, f, d), Vector3(0, height - f * 0.5, 0), frame, false)
	BuildKit.box(self, Vector3(f, height, d), Vector3(-width * 0.5 + f * 0.5, height * 0.5, 0), frame, false)
	BuildKit.box(self, Vector3(f, height, d), Vector3(width * 0.5 - f * 0.5, height * 0.5, 0), frame, false)
	BuildKit.box(self, Vector3(0.035, height - f * 2.0, 0.05), Vector3(0, height * 0.5, 0), frame, false)
	BuildKit.box(self, Vector3(width - f * 2.0, 0.035, 0.05), Vector3(0, height * 0.5, 0), frame, false)
	BuildKit.box(self, Vector3(width + 0.12, 0.04, 0.22), Vector3(0, -0.02, -wall_thickness * 0.5 - 0.06),
			Look.photo_mat(BuildKit.tex_mat("planks_h", 0.8), "furn_table", 0.8, Color(0.8, 0.7, 0.58)), false)

	_glass = BuildKit.box(self, Vector3(width - f * 2.0, height - f * 2.0, 0.012),
			Vector3(0, height * 0.5, 0), BuildKit.glass_mat(), false)
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glass_body = _make_body(Vector3(width - f * 2.0, height - f * 2.0, 0.05), Vector3(0, height * 0.5, 0))
	_glass_body.add_to_group("see_through")   # Glas: Gegner sehen hindurch (Stealth.line_clear)

	# Risse (unsichtbar, bis das Glas beschädigt ist): gemaltes Bild mit feinen Sprüngen (Christian 01.01.2027), leicht = ein Einschlag,
	# stark = zwei. Jedes Fenster spiegelt/dreht es anders.
	_cracks = Node3D.new()
	_cracks.name = "Cracks"
	add_child(_cracks)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(window_name) + int(width * 1000)
	var flip := Vector2(-1.0 if rng.randf() < 0.5 else 1.0, -1.0 if rng.randf() < 0.5 else 1.0)
	for k in 2:
		var cq := QuadMesh.new()
		cq.size = Vector2(width - f * 2.0, height - f * 2.0)
		var cm := StandardMaterial3D.new()
		cm.albedo_texture = load("res://assets/textures/gen/glass_crack_%d.png" % (k + 1))
		cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cm.cull_mode = BaseMaterial3D.CULL_DISABLED
		cm.roughness = 0.25
		cm.metallic_specular = 0.8
		cm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var ci := MeshInstance3D.new()
		ci.name = "Crack%d" % (k + 1)
		ci.mesh = cq
		ci.material_override = cm
		ci.position = Vector3(0, height * 0.5, 0.0075)
		ci.scale = Vector3(flip.x, flip.y, 1)
		ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cracks.add_child(ci)
	_cracks.visible = false

	_jagged = _build_jagged(rng, f)
	_jagged.visible = false
	# Scherben auf der Fensterbank
	_shards = Node3D.new()
	add_child(_shards)
	for i in 7:
		BuildKit.box(_shards, Vector3(rng.randf_range(0.04, 0.12), 0.004, rng.randf_range(0.03, 0.08)),
				Vector3(rng.randf_range(-width * 0.4, width * 0.4), 0.005, -wall_thickness * 0.5 - rng.randf_range(0.0, 0.12)),
				BuildKit.glass_mat(), false, Vector3(0, rng.randf() * 180.0, 0))
	_shards.visible = false

	# Bretter der Barrikade (innen)
	var board_mat := Look.photo_mat(BuildKit.tex_mat("planks_h", 1.0, Color(1.2, 1.15, 1.0)), "furn_fine", 1.0, Color(0.95, 0.9, 0.8))
	for i in 3:
		var y := height * (0.22 + i * 0.28)
		var b := BuildKit.box(self, Vector3(width + 0.25, 0.16, 0.035), Vector3(0, y, -wall_thickness * 0.5 - 0.05),
				board_mat, false, Vector3(0, 0, rng.randf_range(-9, 9)))
		b.visible = false
		_boards.append(b)
	_board_body = _make_body(Vector3(width + 0.2, height, 0.06), Vector3(0, height * 0.5, -wall_thickness * 0.5 - 0.05))
	_set_body(_board_body, false)

	_build_cloth()

	# Unsichtbare Fläche zum Anvisieren (auch wenn das Glas weg ist)
	var aim := Area3D.new()
	var acs := CollisionShape3D.new()
	var ashape := BoxShape3D.new()
	ashape.size = Vector3(width, height, wall_thickness + 0.1)
	acs.shape = ashape
	acs.position = Vector3(0, height * 0.5, 0)
	aim.add_child(acs)
	add_child(aim)
	add_to_group("persistent")
	GameState.restore(self)
	_update_visuals()


func _make_body(size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = pos
	body.add_child(cs)
	add_child(body)
	return body


func _set_body(body: StaticBody3D, enabled: bool) -> void:
	for c in body.get_children():
		(c as CollisionShape3D).set_deferred("disabled", not enabled)


# --- Interaktion --------------------------------------------------------

func get_prompt(_player: Node) -> String:
	var state := "intakt"
	if health <= 0.0:
		state = "zerbrochen"
	elif health < max_health:
		state = "gesprungen"
	if barricade > 0.0:
		state += ", verbarrikadiert (%d%%)" % int(barricade / max_barricade * 100.0)
	var t := "%s – %s" % [window_name, state]
	if can_glaze():
		t += "\n[E] Neue Scheibe einsetzen (1 Fensterscheibe – du hast %d)" % Inventory.count(PANE)
	return t


const PANE := "window_pane"


## Gesprungenes oder zerbrochenes Glas tauschen (Christian 01.01.2027: sonst wären gleich am Anfang mehrere Fenster „weg“).
func can_glaze() -> bool:
	return health < max_health and barricade <= 0.0


func interact(_player: Node) -> void:
	if can_glaze():
		glaze()


func glaze() -> bool:
	if not can_glaze():
		return false
	if not Inventory.remove(PANE, 1):
		EventBus.notify("Dafür brauche ich eine Fensterscheibe. Im Schuppen lehnen noch welche.", 3.5)
		return false
	var was_broken := health <= 0.0
	health = max_health
	_handprints = 0
	for c in _glass.get_children():
		if String(c.name).begins_with("Handprint"):
			c.queue_free()
	Tasks.flag("window_glazed")
	SoundBank.play_at(self, "glass_crack" if was_broken else "place", global_position + Vector3(0, height * 0.5, 0), -8.0, 1.5)
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		if is_inside_tree():
			SoundBank.hammer_series(self, global_position + Vector3(0, height * 0.5, 0), 2))
	_update_visuals()
	return true


## Verbarrikadieren geht seit 25.11. nur mit Brettern in der Hand (Linksklick, BuildController).
## [R] = mit Stoff verhängen / Stoff abnehmen (Christian 12.12.).
func get_secondary_prompt(_player: Node) -> String:
	if String(DataDB.item(Inventory.equipped()).get("hand", "")) == "build":
		return ""   # mit Brettern/Bauteilen in der Hand gehört R dem Bauen
	if covered:
		return "[R] Stoff abnehmen"
	var n := Supplies.config.window_cloth
	return "[R] Mit Stoff verhängen (%d Stoff – du hast %d)" % [n, Cloth.total()]


## Was Bretter in der Hand hier tun würden ("" = nichts).
func board_prompt() -> String:
	if barricade <= 0.0 and not _may_board():
		return ""   # heile Fenster erst nach der ersten unruhigen Nacht (Christian)
	if barricade >= max_barricade:
		return ""
	var cost := board_cost()
	var what := "Verbarrikadieren" if barricade <= 0.0 else "Barrikade auf 100 %% ausbessern"
	return "%s  (%d Bretter + %d Nägel – du hast %d / %d)" % [what, cost.x, cost.y, Inventory.count("planks"), Inventory.count("nails")]


## Eine zerbrochene Scheibe darf man immer zunageln (31.12.: ein Fenster ist beim Einzug kaputt).
func _may_board() -> bool:
	return health <= 0.0 or Research.blueprints.has("bp_secure")


## Kosten (Bretter, Nägel) bis 100 %: volle Barrikade = 2 Bretter + 4 Nägel, teilweise kaputt = anteilig
## weniger (Christian 28.11.), aufgerundet, mindestens 1 Brett + 1 Nagel.
func board_cost() -> Vector2i:
	var missing := clampf(1.0 - barricade / max_barricade, 0.0, 1.0)
	return Vector2i(maxi(1, ceili(2.0 * missing - 0.001)), maxi(1, ceili(4.0 * missing - 0.001)))


func secondary_interact(_player: Node) -> void:
	toggle_cloth()


## Von außen heruntergerissen (Belagerung): der Stoff ist weg.
func tear_cloth() -> void:
	if not covered:
		return
	covered = false
	SoundBank.play_at(self, "rustle", global_position + Vector3(0, height * 0.5, 0), 0.0, 0.8)
	Fx.burst(get_tree().current_scene, global_position + Vector3(0, height * 0.5, 0), "dust", -global_transform.basis.z)
	_update_visuals()


## Stoff aufhängen bzw. abnehmen. true = hat geklappt.
func toggle_cloth() -> bool:
	var n := Supplies.config.window_cloth
	if covered:
		covered = false
		Inventory.add(Cloth.DIRTY, n)
		SoundBank.play_at(self, "rustle", global_position + Vector3(0, height * 0.5, 0), -6.0, 1.2)
		_update_visuals()
		return true
	if not Cloth.take(n):
		EventBus.notify("Zum Verhängen brauche ich %d Stück Stoff. Lumpen liegen im Schuppen." % n, 3.0)
		return false
	covered = true
	Tasks.flag("window_covered")
	SoundBank.play_at(self, "rustle", global_position + Vector3(0, height * 0.5, 0), -6.0, 1.0)
	if not Tasks.check("flag:hint_window_cloth"):
		Tasks.flag("hint_window_cloth")
		EventBus.notify("So sieht niemand herein – und ich nicht hinaus.", 4.0)
	_update_visuals()
	return true


## Der Stoff innen vor dem Fenster: leicht gewellt, oben an zwei Nägeln, unten etwas ausgefranst.
func _build_cloth() -> void:
	_cloth = Node3D.new()
	_cloth.name = "Cloth"
	_cloth.position = Vector3(0, 0, -wall_thickness * 0.5 - 0.09)
	add_child(_cloth)
	var w := width + 0.16
	var h := height + 0.1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 10
	var ny := 6
	var rng := RandomNumberGenerator.new()
	rng.seed = int(width * 977 + height * 131)
	var grid: Array = []
	for j in ny + 1:
		var row: Array[Vector3] = []
		var v := float(j) / ny
		for i in nx + 1:
			var u := float(i) / nx
			var x := (u - 0.5) * w
			var y := h - 0.02 - v * h
			if j == ny:
				y += rng.randf_range(0.0, 0.05)   # ausgefranster Saum
			# Falten: hängt zwischen den Nägeln durch, unten mehr Bewegung
			var z := sin(u * PI * 5.0 + 0.7) * 0.012 * (0.4 + v) - sin(u * PI) * 0.01 * v
			if j == 0:
				y -= sin(u * PI) * 0.035
			row.append(Vector3(x, y, z))
		grid.append(row)
	for j in ny:
		for i in nx:
			var a: Vector3 = grid[j][i]
			var b: Vector3 = grid[j][i + 1]
			var c: Vector3 = grid[j + 1][i]
			var d: Vector3 = grid[j + 1][i + 1]
			for q: Vector3 in [a, b, d, a, d, c]:
				st.set_uv(Vector2(q.x / w + 0.5, q.y / h))
				st.add_vertex(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := BuildKit.tex_mat("fabric", 0.35, Color(0.62, 0.58, 0.5), 0.95).duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	_cloth.add_child(mi)
	var nail := BuildKit.color_mat(Color(0.22, 0.21, 0.2), 0.5, 0.6)
	for sx: float in [-1.0, 1.0]:
		BuildKit.cylinder(_cloth, 0.008, 0.02, Vector3(sx * (w * 0.5 - 0.04), h - 0.04, -0.012), nail, false, Vector3(90, 0, 0), -1.0, 6)
	# Sichtsperre: nur für Blicke (Ebene 2), man läuft nicht dagegen
	_cloth_body = StaticBody3D.new()
	_cloth_body.collision_layer = 2
	_cloth_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(w, h, 0.03)
	cs.shape = sh
	cs.position = Vector3(0, h * 0.5, 0)
	_cloth_body.add_child(cs)
	_cloth.add_child(_cloth_body)


## Bretter annageln – immer bis 100 %. true = hat geklappt.
func board_up() -> bool:
	if barricade <= 0.0 and not _may_board():
		return false
	if barricade >= max_barricade:
		return false
	var cost := board_cost()
	if not Inventory.remove_all({"planks": cost.x, "nails": cost.y}):
		EventBus.notify("Du brauchst %d Bretter und %d Nägel. Nägel gibt es an der Werkbank." % [cost.x, cost.y], 3.0)
		return false
	var fresh := barricade <= 0.0
	barricade = max_barricade
	Tasks.flag("barricaded")
	SoundBank.hammer_series(self, global_position + Vector3(0, height * 0.5, 0), 4 if fresh else 2 + cost.x)
	EventBus.noise_made.emit(global_position, 12.0)
	_update_visuals()
	return true


# --- Zugang für Kreaturen ----------------------------------------------

func entry_name() -> String:
	return name


## Wo eine Kreatur draußen vor dem Fenster steht.
func outside_point() -> Vector3:
	return to_global(Vector3(0, 0, 0.75))


func inside_point() -> Vector3:
	return to_global(Vector3(0, 0, -0.9))


func is_breached() -> bool:
	return health <= 0.0 and barricade <= 0.0


func strength() -> float:
	return maxf(health, 0.0) + barricade


## Nächtliches Prüfen (HouseGuard): erst lockern sich die Bretter, sonst bekommt die Scheibe Risse, irgendwann bricht sie.
## true = es hat etwas gelitten. loud = false: im Schlaf oder während man fort ist.
func wear(boards: float, glass: float, loud: bool) -> bool:
	var pos := global_position + Vector3(0, height * 0.5, 0)
	var sound := ""
	if barricade > 0.0:
		barricade = maxf(barricade - boards, 0.0)
		sound = "wood_crack" if barricade > 0.0 else "plank_break"
	elif health > 0.0:
		health = maxf(health - glass, 0.0)
		if health < 3.0:
			health = 0.0
		sound = "glass_crack" if health > 0.0 else "glass_break"
	else:
		return false
	if loud:
		SoundBank.play_at(self, sound, pos, 0.0)
	_update_visuals()
	return true


func receive_hit(damage: float) -> void:
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	if pl and pl.global_position.distance_to(global_position) < 7.0:
		EventBus.screen_shake.emit(0.3)
	var pos := global_position + Vector3(0, height * 0.5, 0)
	if health > 0.0:
		var before := health
		health = maxf(health - damage, 0.0)
		if health <= 0.0:
			SoundBank.play_at(self, "glass_break", pos, 6.0)
			Fx.burst(get_tree().current_scene, pos, "glass", -global_transform.basis.z, 1.5)
			# Scherben rieseln nach
			get_tree().create_timer(0.35).timeout.connect(func() -> void:
				if is_inside_tree():
					SoundBank.play_at(self, "glass_crack", pos + Vector3(0, -0.4, 0), -4.0, 1.4))
			EventBus.noise_made.emit(pos, 25.0)
		elif before >= max_health:
			SoundBank.play_at(self, "glass_crack", pos, 0.0)
		else:
			SoundBank.play_at(self, "knock", pos, -2.0, 1.3)
	elif barricade > 0.0:
		barricade = maxf(barricade - damage, 0.0)
		SoundBank.play_at(self, "plank_break", pos, 0.0)
		Fx.burst(get_tree().current_scene, pos, "wood", -global_transform.basis.z)
		if barricade <= 0.0:
			SoundBank.play_at(self, "fence_break", pos, 2.0)
	# Scheibe und Bretter weg: der Stoff wird mit hineingerissen
	if covered and health <= 0.0 and barricade <= 0.0:
		covered = false
		Fx.burst(get_tree().current_scene, pos, "dust", -global_transform.basis.z)
	_update_visuals()


## Spitze Glasreste an den Rändern jeder der vier Scheiben (Dreiecke, Basis am Rahmen, Spitze nach innen).
func _build_jagged(rng: RandomNumberGenerator, f: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_w := width * 0.5 - f
	var bar := 0.0175
	var panes := [
		[Vector2(-half_w, f), Vector2(-bar, height * 0.5 - bar)], [Vector2(bar, f), Vector2(half_w, height * 0.5 - bar)],
		[Vector2(-half_w, height * 0.5 + bar), Vector2(-bar, height - f)], [Vector2(bar, height * 0.5 + bar), Vector2(half_w, height - f)]]
	for pane: Array in panes:
		var lo: Vector2 = pane[0]
		var hi: Vector2 = pane[1]
		var corners := [lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)]
		var center := (lo + hi) * 0.5
		for e in 4:
			var a: Vector2 = corners[e]
			var b: Vector2 = corners[(e + 1) % 4]
			var t := 0.0
			while t < 0.98:
				var t2 := minf(t + rng.randf_range(0.18, 0.4), 1.0)
				var p0 := a.lerp(b, t)
				var p1 := a.lerp(b, t2)
				var mid := p0.lerp(p1, rng.randf_range(0.3, 0.7))
				var tip := mid + (center - mid).normalized() * rng.randf_range(0.03, 0.16)
				if rng.randf() < 0.8:
					for v: Vector2 in [p0, p1, tip]:
						st.set_normal(Vector3(0, 0, 1))
						st.add_vertex(Vector3(v.x, v.y, 0.0))
				t = t2
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.7, 0.8, 0.85, 0.35)
	m.roughness = 0.1
	m.metallic_specular = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _update_visuals() -> void:
	_glass.visible = health > 0.0
	_jagged.visible = health <= 0.0
	_set_body(_glass_body, health > 0.0)
	_cracks.visible = health > 0.0 and health < max_health
	(_cracks.get_node("Crack1") as Node3D).visible = health >= max_health * 0.5
	(_cracks.get_node("Crack2") as Node3D).visible = health < max_health * 0.5
	_shards.visible = health <= 0.0
	var boards := 0
	if barricade > 0.0:
		boards = clampi(int(ceil(barricade / max_barricade * 3.0)), 1, 3)
	for i in _boards.size():
		_boards[i].visible = i < boards
	_set_body(_board_body, barricade > 0.0)
	if _cloth:
		_cloth.visible = covered
		_set_body(_cloth_body, covered)


## Abdruck einer dreifingrigen, langen Hand außen auf dem Glas (GDD 7.5 / Phase 5).
func add_handprint() -> void:
	if health <= 0.0 or _handprints >= 3:
		return
	_handprints += 1
	# Christian 25.12.: statt heller Klötzchen eine echte, dreifingrige Hand – fettig, blass, mit verwischter Spur nach unten
	hand_material()
	var hand := Node3D.new()
	hand.name = "Handprint_%d" % _handprints
	# jede Hand sitzt in einer eigenen Scheibe, nicht auf der Sprosse
	var side := -1.0 if _handprints % 2 == 1 else 1.0
	hand.position = Vector3(side * width * randf_range(0.17, 0.24), height * randf_range(-0.28, -0.2) + (height * 0.45 if _handprints == 3 else 0.0), 0.013)
	hand.rotation_degrees.z = randf_range(-16, 16)
	_glass.add_child(hand)
	for k in 2:
		var q := QuadMesh.new()
		q.size = Vector2(0.135, 0.195) if k == 0 else Vector2(0.14, 0.27)
		var mi := MeshInstance3D.new()
		mi.name = "Print" if k == 0 else "Smear"
		mi.mesh = q
		mi.material_override = _hand_mat if k == 0 else _smear_mat
		mi.position = Vector3(0, -0.05 * k, 0.001 * k)
		mi.scale.x = side   # linke und rechte Hand
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hand.add_child(mi)


static var _hand_mat: StandardMaterial3D
static var _smear_mat: StandardMaterial3D


static func hand_material() -> StandardMaterial3D:
	if _hand_mat == null:
		_hand_mat = StandardMaterial3D.new()
		_hand_mat.albedo_texture = load("res://assets/textures/tracks/creature_hand.png")
		_hand_mat.albedo_color = Color(0.62, 0.68, 0.68, 0.34)
		_hand_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_hand_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_hand_mat.roughness = 0.55
		_smear_mat = _hand_mat.duplicate() as StandardMaterial3D
		_smear_mat.albedo_color.a = 0.1
	return _hand_mat


func persist_key() -> String:
	return str(get_path())


func get_state() -> Dictionary:
	return {"health": health, "barricade": barricade, "covered": covered}


func set_state(s: Dictionary) -> void:
	health = float(s.get("health", health))
	barricade = float(s.get("barricade", barricade))
	covered = bool(s.get("covered", false))
	if is_inside_tree() and _glass:
		_update_visuals()
