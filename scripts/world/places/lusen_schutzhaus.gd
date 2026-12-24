class_name LusenSchutzhaus
extends RefCounted
## Lusenschutzhaus (Christian 14.12.2026: „neu und mit Liebe gestalten“). Ilse Rankl lebt allein hier oben und macht
## niemandem auf – man hört sie nur über Funk (Kanal 7). Zweistöckige Berghütte: Erdgeschoss aus Granit, Obergeschoss
## aus Holz mit Balkon, grüne Fensterläden, Schindeldach mit weitem Überstand, Kamin raucht, hinter den Vorhängen warmes
## Licht und durch einen Spalt das glimmende Funkgerät. Davor Terrasse mit Granitmauer und Logbuch-Tisch (Notiz
## ilse_logbuch), Tür zu (Inspect „Door“, Merker ilse_knocked). Holzschuppe „WoodShed“ (Funde Food/RadioParts/Wood),
## Funkmast mit Abspannung, Materialseilbahn-Bergstation, Brunnentrog mit Eiszapfen, Wetterhütte, Wegweiser,
## Hörnerschlitten, Briefkasten „I. Rankl“, Blockmeer und Gipfelkreuz am Lusengipfel.
## Lokal: +z = Hüttenfront (bergauf zum Gipfel), -z = Rückseite (talwärts, Seilbahn).

const HX := 4.5
const HZ := 3.5
const GROUND_H := 2.7
const UPPER_H := 2.4
const RISE := 2.3


static func build(root: Node3D) -> void:
	root.rotation_degrees.y = 150.0
	var h := _house(root)
	_terrace(root, h)
	_shed(root)
	_antenna(root, h)
	_cableway(root)
	_yard(root)
	_summit(root)


static func _g(root: Node3D, x: float, z: float) -> float:
	return PlaceKit.ground(root, x, z)


# --- Haus --------------------------------------------------------------------------------------------

static func _house(root: Node3D) -> Node3D:
	var h := Node3D.new()
	h.name = "Hut"
	h.position = PlaceKit.on_ground(root, 0, 0, 0.15)
	root.add_child(h)
	var stone := PlaceKit.mat("stone")
	var logs := PlaceKit.mat("wood_h")
	BuildKit.box(h, Vector3(HX * 2.0 + 0.5, 1.6, HZ * 2.0 + 0.5), Vector3(0, -0.8, 0), PlaceKit.mat("stone_dark"), true)
	# Erdgeschoss aus Granit: kleine Fenster, Tür vorn (bleibt zu)
	var t := 0.45
	var gf := [Vector4(1.6, 0.9, 1.0, 2.0), Vector4(4.5, 1.1, 0.0, 2.1), Vector4(7.4, 0.9, 1.0, 2.0)]
	var gb := [Vector4(2.5, 0.9, 1.0, 2.0), Vector4(6.5, 0.9, 1.0, 2.0)]
	var gs := [Vector4(3.5, 0.9, 1.0, 2.0)]
	var walls := {
		"Front": [BuildKit.wall(h, Vector2(-HX, HZ), Vector2(HX, HZ), 0.0, GROUND_H, t, stone, gf, "Front"), gf],
		"Back": [BuildKit.wall(h, Vector2(HX, -HZ), Vector2(-HX, -HZ), 0.0, GROUND_H, t, stone, gb, "Back"), gb],
		"Left": [BuildKit.wall(h, Vector2(-HX, -HZ), Vector2(-HX, HZ), 0.0, GROUND_H, t, stone, gs, "Left"), gs],
		"Right": [BuildKit.wall(h, Vector2(HX, HZ), Vector2(HX, -HZ), 0.0, GROUND_H, t, stone, gs, "Right"), gs],
	}
	# Obergeschoss aus Holz
	var uf := [Vector4(1.8, 1.0, 0.0, 2.0), Vector4(4.5, 1.0, 0.8, 1.9), Vector4(7.2, 1.0, 0.8, 1.9)]
	var ub := [Vector4(2.5, 0.9, 0.8, 1.8), Vector4(6.5, 0.9, 0.8, 1.8)]
	var us := [Vector4(3.5, 0.9, 0.8, 1.8)]
	var upper := {
		"UFront": [BuildKit.wall(h, Vector2(-HX, HZ), Vector2(HX, HZ), GROUND_H, UPPER_H, 0.2, logs, uf, "UFront"), uf],
		"UBack": [BuildKit.wall(h, Vector2(HX, -HZ), Vector2(-HX, -HZ), GROUND_H, UPPER_H, 0.2, logs, ub, "UBack"), ub],
		"ULeft": [BuildKit.wall(h, Vector2(-HX, -HZ), Vector2(-HX, HZ), GROUND_H, UPPER_H, 0.2, logs, us, "ULeft"), us],
		"URight": [BuildKit.wall(h, Vector2(HX, HZ), Vector2(HX, -HZ), GROUND_H, UPPER_H, 0.2, logs, us, "URight"), us],
	}
	BuildKit.box(h, Vector3(HX * 2.0 + 0.1, 0.22, HZ * 2.0 + 0.1), Vector3(0, GROUND_H - 0.02, 0), PlaceKit.mat("wood_old"), false)
	BuildKit.box(h, Vector3(HX * 2.0 - 0.6, 0.06, HZ * 2.0 - 0.6), Vector3(0, 0.03, 0), PlaceKit.mat("wood_h"), false)
	# Fenster mit Läden und Vorhängen, dahinter warmes Licht
	var curtain := PlaceDetail.col(Color(0.7, 0.25, 0.18), 0.9)
	curtain.emission_enabled = true
	curtain.emission = Color(0.55, 0.28, 0.12)
	curtain.emission_energy_multiplier = 0.45
	var green := PlaceDetail.col(Color(0.16, 0.34, 0.2), 0.7)
	var white := PlaceDetail.col(Color(0.9, 0.9, 0.86), 0.7)
	var i := 0
	for dict: Dictionary in [walls, upper]:
		for key: String in dict:
			var w: Node3D = dict[key][0]
			var wt := t if dict == walls else 0.2
			for o: Vector4 in dict[key][1]:
				if o.z < 0.01:
					continue
				PlaceDetail.window(w, Vector3(o.x, o.z, 0), 0.0, o.y, o.w - o.z, wt, "rect", Color(0.4, 0.42, 0.38, 0.45), "furn", 1, dict == walls and key == "Back", "stone")
				# Vorhang: am Fenster neben der Tür einen Spalt offen
				var gap := key == "Front" and absf(o.x - 1.6) < 0.1
				for s: float in [-1.0, 1.0]:
					var cw := o.y * (0.3 if gap else 0.5)
					BuildKit.box(w, Vector3(cw, o.w - o.z - 0.1, 0.01), Vector3(o.x + s * (o.y * 0.5 - cw * 0.5), (o.z + o.w) * 0.5, -wt * 0.5 - 0.04), curtain, false)
				# grüne Läden mit weißem Rand und eingesägtem Herz
				for s: float in [-1.0, 1.0]:
					var sh := Node3D.new()
					sh.position = Vector3(o.x + s * (o.y * 0.5 + 0.02), o.z, wt * 0.5 + 0.03)
					sh.rotation_degrees.y = s * -(150.0 if (i % 5 != 2) else 100.0)
					w.add_child(sh)
					BuildKit.box(sh, Vector3(o.y * 0.5, o.w - o.z, 0.04), Vector3(-s * o.y * 0.25, (o.w - o.z) * 0.5, 0), green, false)
					BuildKit.box(sh, Vector3(o.y * 0.5 + 0.02, 0.05, 0.045), Vector3(-s * o.y * 0.25, 0.1, 0), white, false)
					BuildKit.box(sh, Vector3(o.y * 0.5 + 0.02, 0.05, 0.045), Vector3(-s * o.y * 0.25, o.w - o.z - 0.1, 0), white, false)
					BuildKit.box(sh, Vector3(0.06, 0.05, 0.05), Vector3(-s * o.y * 0.25, (o.w - o.z) * 0.62, 0), PlaceDetail.col(Color(0.06, 0.05, 0.04)), false, Vector3(0, 0, 45))
				i += 1
	var warm := OmniLight3D.new()
	warm.light_color = Color(1.0, 0.7, 0.4)
	warm.light_energy = 1.2
	warm.omni_range = 6.0
	warm.shadow_enabled = false
	warm.light_volumetric_fog_energy = 0.0
	warm.position = Vector3(-1.5, 1.6, 1.0)
	h.add_child(warm)
	# Durch den Spalt: Funktisch (hoch, unterm Fenster) mit Ilses Funkgerät (Anzeige glimmt grün), Hocker, Tasse, Kerze
	var ty := 1.02
	BuildKit.box(h, Vector3(1.2, 0.06, 0.6), Vector3(-2.9, ty, 2.85), PlaceKit.mat("table"), false)
	for sx: float in [-0.55, 0.55]:
		BuildKit.box(h, Vector3(0.06, ty, 0.06), Vector3(-2.9 + sx, ty * 0.5, 2.85), PlaceKit.mat("table"), false)
	BuildKit.box(h, Vector3(0.45, 0.2, 0.3), Vector3(-2.9, ty + 0.13, 2.8), PlaceDetail.col(Color(0.15, 0.15, 0.14), 0.5, 0.4), false)
	var disp := BuildKit.emissive_mat(Color(0.3, 1.0, 0.4), 1.6)
	BuildKit.box(h, Vector3(0.16, 0.05, 0.005), Vector3(-2.95, ty + 0.16, 2.955), disp, false)
	PlacesDay.label(h, "K 7", Vector3(-2.95, ty + 0.16, 2.96), 18, Color(0.5, 1.0, 0.6)).pixel_size = 0.002
	BuildKit.box(h, Vector3(0.12, 0.2, 0.06), Vector3(-2.5, ty + 0.13, 2.85), PlaceDetail.col(Color(0.1, 0.1, 0.1), 0.5), false, Vector3(0, 0, 70))   # Mikrofon
	BuildKit.cylinder(h, 0.04, 0.09, Vector3(-3.3, ty + 0.07, 2.95), PlaceDetail.col(Color(0.85, 0.82, 0.75), 0.6), false, Vector3.ZERO, 0.045, 10)
	PlaceDetail.candle(h, Vector3(-3.4, ty + 0.03, 2.7), 0.12, true, false)
	BuildKit.cylinder(h, 0.18, 0.7, Vector3(-2.9, 0.35, 2.2), PlaceKit.mat("furn"), false, Vector3.ZERO, -1.0, 12)
	var gl := OmniLight3D.new()
	gl.light_color = Color(0.4, 1.0, 0.5)
	gl.light_energy = 0.25
	gl.omni_range = 1.2
	gl.shadow_enabled = false
	gl.position = Vector3(-2.95, ty + 0.25, 3.0)
	h.add_child(gl)
	# Haustür: schwere Bretter, Eisenbänder, bleibt zu; Zettel am Rahmen
	var door := Node3D.new()
	door.name = "DoorLeaf"
	door.position = Vector3(0.0, 0.0, HZ - 0.05)
	h.add_child(door)
	var oak := PlaceKit.mat("cabinet")
	BuildKit.box(door, Vector3(1.05, 2.08, 0.08), Vector3(0, 1.04, 0), oak, true)
	for k in 4:
		BuildKit.box(door, Vector3(0.012, 2.0, 0.01), Vector3(-0.39 + k * 0.26, 1.04, 0.045), PlaceDetail.col(Color(0.12, 0.08, 0.05)), false)
	for y: float in [0.35, 1.75]:
		BuildKit.box(door, Vector3(0.8, 0.06, 0.015), Vector3(-0.1, y, 0.05), PlaceDetail.col(Color(0.08, 0.08, 0.08), 0.5, 0.6), false)
	BuildKit.box(door, Vector3(0.05, 0.25, 0.03), Vector3(0.38, 1.05, 0.06), PlaceDetail.col(Color(0.08, 0.08, 0.08), 0.5, 0.6), false)
	BuildKit.box(door, Vector3(0.12, 0.16, 0.003), Vector3(0.62, 1.45, 0.07), PlaceKit.mat("paper"), false, Vector3(0, 0, -6))
	var knock := PlaceKit.inspect(h, "Door", "[E] Anklopfen", "Niemand öffnet. Hinter der Tür rauscht leise ein Funkgerät. Ein Zettel am Rahmen: »Aufgmacht werd ned. Bloß übern Funk – Kanal 7. I.«", Vector3(0, 0, HZ + 0.3), Vector3(1.2, 2.0, 0.5))
	knock.done_flag = "ilse_knocked"
	# Laterne neben der Tür (brennt), Granitstufe, Fußabstreifer
	PlaceDetail.lamp(h, Vector3(-0.9, 2.15, HZ + t * 0.5), "wall", true, 0.0, Color(1.0, 0.75, 0.45), 0.7, 5.0)
	BuildKit.box(h, Vector3(1.6, 0.18, 0.6), Vector3(0, -0.06, HZ + 0.5), PlaceKit.mat("stone"), true)
	for k in 6:
		BuildKit.box(h, Vector3(0.6, 0.02, 0.03), Vector3(0, 0.04, HZ + 0.32 + k * 0.06), PlaceDetail.col(Color(0.1, 0.1, 0.1), 0.6, 0.5), false)
	# Balkon im Obergeschoss vorn mit ausgesägten Brettern, Blumenkästen, Wäsche
	var wood := PlaceKit.mat("wood_old")
	BuildKit.box(h, Vector3(HX * 2.0 + 0.2, 0.12, 1.3), Vector3(0, GROUND_H + 0.05, HZ + 0.65), PlaceKit.mat("wood_h"), true)
	for k in 3:
		BuildKit.box(h, Vector3(0.16, 0.2, 1.4), Vector3(-3.6 + k * 3.6, GROUND_H - 0.12, HZ + 0.6), wood, false)
	for k in 46:
		var x := -HX + 0.1 + k * 0.196
		var board := BuildKit.box(h, Vector3(0.16, 0.95, 0.03), Vector3(x, GROUND_H + 0.6, HZ + 1.27), wood, false)
		if k % 2 == 1:
			BuildKit.box(board, Vector3(0.07, 0.12, 0.035), Vector3(0, 0.15, 0), PlaceDetail.col(Color(0.06, 0.05, 0.04)), false, Vector3(0, 0, 45))
	BuildKit.box(h, Vector3(HX * 2.0 + 0.2, 0.08, 0.12), Vector3(0, GROUND_H + 1.1, HZ + 1.27), wood, true)
	for sx: float in [-HX, HX]:
		BuildKit.box(h, Vector3(0.04, 0.95, 1.3), Vector3(sx, GROUND_H + 0.6, HZ + 0.65), wood, false)
	for k in 2:
		BuildKit.box(h, Vector3(1.2, 0.2, 0.22), Vector3(-2.6 + k * 5.2, GROUND_H + 1.25, HZ + 1.38), wood, false)
		for j in 6:
			BuildKit.cylinder(h, 0.008, 0.22, Vector3(-3.1 + k * 5.2 + j * 0.2, GROUND_H + 1.45, HZ + 1.38), PlaceDetail.col(Color(0.35, 0.27, 0.18)), false, Vector3(j * 9.0 - 20.0, 0, 0), 0.002, 4)
	PlaceDetail.cable(h, Vector3(-HX + 0.3, GROUND_H + 2.1, HZ + 1.2), Vector3(-0.8, GROUND_H + 2.1, HZ + 1.2), 0.15, 0.004, Color(0.85, 0.85, 0.8))
	for k in 3:
		BuildKit.box(h, Vector3(0.35, 0.5 if k != 1 else 0.3, 0.01), Vector3(-3.6 + k * 0.9, GROUND_H + 1.72, HZ + 1.2), PlaceDetail.col([Color(0.75, 0.7, 0.6), Color(0.35, 0.3, 0.5), Color(0.6, 0.15, 0.12)][k], 0.9), false)
	# Dach: Satteldach, First von vorn nach hinten, weiter Überstand, Schindeln; Holzgiebel mit Schild
	var top := GROUND_H + UPPER_H
	var ang := rad_to_deg(atan2(RISE, HX))
	var slope := sqrt(HX * HX + RISE * RISE) + 0.9
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(h, Vector3(slope, 0.14, HZ * 2.0 + 2.6), Vector3(sx * (HX * 0.5 + 0.4), top + RISE * 0.5 - 0.15, 0.5), PlaceKit.mat("shingles"), true, Vector3(0, 0, -sx * ang))
		var ex := sx * (HX + 0.85)
		BuildKit.box(h, Vector3(0.04, 0.2, HZ * 2.0 + 2.6), Vector3(ex, top - 0.42, 0.5), wood, false)
		PlaceDetail.gutter(h, Vector3(ex + sx * 0.05, top - 0.5, -HZ - 0.8), Vector3(ex + sx * 0.05, top - 0.5, HZ + 1.8), 0.0, "rust", Vector3(sx * 0.3, 0, 0))
	BuildKit.box(h, Vector3(0.3, 0.12, HZ * 2.0 + 2.7), Vector3(0, top + RISE + 0.02, 0.5), wood, false)
	for sz: float in [-1.0, 1.0]:
		BuildKit.gable(h, HX * 2.0, RISE, 0.2, Vector3(0, top, sz * (HZ - 0.1)), 0.0, logs)
		for sx: float in [-1.0, 1.0]:
			BuildKit.box(h, Vector3(slope, 0.24, 0.05), Vector3(sx * (HX * 0.5 + 0.4), top + RISE * 0.5 - 0.15, sz * (HZ + 0.3) + (1.3 if sz > 0 else -0.5)), wood, false, Vector3(0, 0, -sx * ang))
	var gsign := PlaceDetail.sign(h, "", Vector3(0, top + 0.75, HZ + 0.02), Vector2(2.6, 0.7), 0.0, Color(0.45, 0.32, 0.2), Color(0.95, 0.9, 0.75), 8)
	var gl2 := PlacesDay.label(gsign, "LUSENSCHUTZHAUS\n1373 m", Vector3(0, 0, 0.012), 64, Color(0.95, 0.9, 0.75))
	gl2.pixel_size = 0.0042
	# Kamin mit Rauch
	BuildKit.box(h, Vector3(0.6, 1.8, 0.6), Vector3(1.6, top + RISE * 0.6, -1.2), PlaceKit.mat("stone"), false)
	BuildKit.box(h, Vector3(0.8, 0.08, 0.8), Vector3(1.6, top + RISE * 0.6 + 0.95, -1.2), PlaceKit.mat("rust"), false)
	h.add_child(_smoke(Vector3(1.6, top + RISE * 0.6 + 1.1, -1.2)))
	# Holzstoß an der linken Hauswand unter dem Dach
	for row in 7:
		for k in 10:
			PlaceDetail.log_piece(h, 0.08, 0.4, Vector3(-HX - 0.35, 0.12 + row * 0.15, -2.5 + k * 0.18 + (row % 2) * 0.09), Vector3(0, 0, 90))
	return h


static func _smoke(at: Vector3) -> CPUParticles3D:
	var smoke := CPUParticles3D.new()
	smoke.position = at
	smoke.amount = 28
	smoke.lifetime = 7.0
	smoke.direction = Vector3(0.2, 1, 0)
	smoke.spread = 12.0
	smoke.initial_velocity_min = 0.4
	smoke.initial_velocity_max = 0.8
	smoke.gravity = Vector3(0.2, 0.05, 0)
	smoke.scale_amount_min = 0.6
	smoke.scale_amount_max = 1.6
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.62, 0.62, 0.64, 0.22)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.material = smat
	smoke.mesh = sm
	return smoke


# --- Terrasse ----------------------------------------------------------------------------------------

## Granitterrasse vor dem Haus mit Brüstung; gestapelte Bänke unter Plane, ein Tisch mit Ilses Logbuch, Hausbank an
## der Wand, Schild „Bewirtschaftung eingestellt“, Fußspuren zur Holzschuppe.
static func _terrace(root: Node3D, h: Node3D) -> void:
	var paving := PlaceKit.mat("paving")
	BuildKit.box(h, Vector3(HX * 2.0 + 2.0, 0.2, 4.2), Vector3(0, -0.08, HZ + 2.3), paving, true)
	var stone := PlaceKit.mat("stone")
	for s: Array in [[Vector3(-HX - 1.0, 0, HZ + 4.35), Vector3(-1.0, 0, HZ + 4.35)], [Vector3(1.0, 0, HZ + 4.35), Vector3(HX + 1.0, 0, HZ + 4.35)],
			[Vector3(-HX - 1.0, 0, HZ + 0.4), Vector3(-HX - 1.0, 0, HZ + 4.35)], [Vector3(HX + 1.0, 0, HZ + 0.4), Vector3(HX + 1.0, 0, HZ + 4.35)]]:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var w := BuildKit.box(h, Vector3(0.4, 0.75, (b - a).length() + 0.4), (a + b) * 0.5 + Vector3(0, 0.35, 0), stone, true)
		w.rotation.y = atan2(b.x - a.x, b.z - a.z)
	# Logbuch-Tisch (Notiz) mit Bank
	var tp := Vector3(2.6, 0.02, HZ + 2.0)
	PlaceDetail.table(h, tp, Vector3(1.4, 0.75, 0.7), "wood_old")
	for sz: float in [-0.65, 0.65]:
		BuildKit.box(h, Vector3(1.4, 0.05, 0.28), tp + Vector3(0, 0.45, sz), PlaceKit.mat("wood_old"), true)
		for bx: float in [-0.55, 0.55]:
			BuildKit.box(h, Vector3(0.06, 0.45, 0.24), tp + Vector3(bx, 0.21, sz), PlaceKit.mat("wood_old"), false)
	PlaceKit.note(h, "ilse_logbuch", tp + Vector3(0, 0.78, 0))
	BuildKit.box(h, Vector3(0.28, 0.04, 0.36), tp + Vector3(0, 0.78, 0), PlaceDetail.col(Color(0.2, 0.25, 0.4), 0.8), false, Vector3(0, 15, 0))
	BuildKit.box(h, Vector3(0.3, 0.003, 0.25), tp + Vector3(0.35, 0.77, 0.1), PlaceKit.mat("paper"), false)
	BuildKit.cylinder(h, 0.035, 0.12, tp + Vector3(-0.4, 0.82, 0.1), PlaceDetail.col(Color(0.35, 0.36, 0.38), 0.4, 0.5), false, Vector3.ZERO, -1.0, 10)   # Thermoskanne
	# gestapelte Tische und Bänke unter einer Plane
	var stack := Vector3(-3.0, 0.02, HZ + 2.6)
	for k in 4:
		BuildKit.box(h, Vector3(2.0, 0.06, 0.7), stack + Vector3(0, 0.75 + k * 0.08, 0), PlaceKit.mat("wood_old"), false)
	for sx: float in [-0.9, 0.9]:
		BuildKit.box(h, Vector3(0.06, 0.75, 0.6), stack + Vector3(sx, 0.375, 0), PlaceKit.mat("wood_old"), false)
	var tarp := PlaceDetail.col(Color(0.25, 0.35, 0.5), 0.8)
	SnowCover.register(tarp)
	BuildKit.box(h, Vector3(2.2, 0.03, 1.0), stack + Vector3(0, 1.1, 0), tarp, true)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(h, Vector3(0.03, 0.8, 1.0), stack + Vector3(sx * 1.1, 0.72, 0), tarp, false, Vector3(0, 0, sx * 6.0))
	# Hausbank an der Wand
	BuildKit.box(h, Vector3(2.0, 0.06, 0.4), Vector3(-2.6, 0.45, HZ + 0.45), PlaceKit.mat("wood_old"), true)
	for sx: float in [-0.8, 0.8]:
		BuildKit.box(h, Vector3(0.08, 0.45, 0.35), Vector3(-2.6 + sx, 0.225, HZ + 0.45), PlaceKit.mat("wood_old"), false)
	for sx: float in [-0.08, 0.08]:
		BuildKit.box(h, Vector3(0.1, 0.28, 0.27), Vector3(-1.4 + sx, 0.17, HZ + 0.4), PlaceDetail.col(Color(0.15, 0.12, 0.1), 0.8), false)   # Bergschuhe
	PlaceDetail.sign(h, "BEWIRTSCHAFTUNG EINGESTELLT\nKein Ausschank · Keine Übernachtung\nNotruf: Funk Kanal 7", Vector3(1.32, 1.7, HZ + 0.24), Vector2(1.1, 0.42), 0.0, Color(0.95, 0.95, 0.92), Color(0.6, 0.08, 0.06), 20)
	# Fußspuren von der Tür zur Holzschuppe (frisch – sie war heute draußen)
	var dark := PlaceDetail.col(Color(0.25, 0.27, 0.3, 0.7), 0.9)
	dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var a := Vector2(0.4, HZ + 1.0)
	var b := Vector2(6.4, -1.0)
	for k in 14:
		var p := a.lerp(b, k / 13.0) + Vector2(0.15 if k % 2 == 0 else -0.15, 0).rotated(-atan2(b.y - a.y, b.x - a.x))
		var hp := root.to_local(h.to_global(Vector3(p.x, 0, p.y)))
		BuildKit.box(root, Vector3(0.11, 0.005, 0.28), Vector3(hp.x, _g(root, hp.x, hp.z) + 0.03, hp.z), dark, false, Vector3(0, rad_to_deg(atan2(b.x - a.x, b.y - a.y)), 0))


# --- Holzschuppe ------------------------------------------------------------------------------------

## Pultdach-Holzschuppe neben dem Haus (Knoten WoodShed, Funde wie bisher), Solarpaneel auf dem Dach, Hackstock mit Axt-Spur,
## Schneeschaufel, Hörnerschlitten mit Holz.
static func _shed(root: Node3D) -> void:
	var s := Node3D.new()
	s.name = "WoodShed"
	s.position = PlaceKit.on_ground(root, 7.2, -1.5)
	s.rotation_degrees.y = 90.0
	root.add_child(s)
	var wood := PlaceKit.mat("wood_old")
	BuildKit.box(s, Vector3(2.6, 0.08, 2.2), Vector3(0, 0.04, 0), PlaceKit.mat("wood_h"), true)
	for sx: float in [-1.25, 1.25]:
		for sz: float in [-1.05, 1.05]:
			BuildKit.box(s, Vector3(0.12, 2.2 if sz < 0 else 1.8, 0.12), Vector3(sx, (2.2 if sz < 0 else 1.8) * 0.5, sz), wood, true)
	for sx: float in [-1.0, 1.0]:
		var side := BuildKit.box(s, Vector3(0.04, 1.8, 2.1), Vector3(sx * 1.3, 0.9, 0), PlaceKit.mat("wood"), true)
		var _u := side
	BuildKit.box(s, Vector3(2.6, 2.0, 0.04), Vector3(0, 1.0, -1.1), PlaceKit.mat("wood"), true)
	BuildKit.box(s, Vector3(3.0, 0.08, 2.7), Vector3(0, 2.06, 0.05), PlaceKit.mat("tin"), true, Vector3(10.5, 0, 0))   # hinten hoch, vorn tief wie die Pfosten
	BuildKit.box(s, Vector3(1.0, 0.04, 0.6), Vector3(0.6, 2.32, -0.3), PlaceDetail.col(Color(0.08, 0.12, 0.25), 0.15, 0.6), false, Vector3(30, 0, 0))   # Solarpaneel
	for k in 4:
		BuildKit.box(s, Vector3(0.01, 0.045, 0.6), Vector3(0.2 + k * 0.27, 2.33, -0.3), PlaceDetail.col(Color(0.7, 0.7, 0.72)), false, Vector3(30, 0, 0))
	PlaceDetail.cable(s, Vector3(0.6, 2.1, -0.6), Vector3(1.3, 0.5, -1.0), 0.1, 0.008)
	# Holz gestapelt bis unters Dach
	for row in 8:
		for k in 9:
			PlaceDetail.log_piece(s, 0.1, 0.45, Vector3(-1.05 + k * 0.24 + (row % 2) * 0.1, 0.17 + row * 0.17, -0.75), Vector3(90, 0, 0))
	PlaceKit.loot(s, "Food", "food", 2, Vector3(-0.8, 0.09, 0.55), "cans")
	PlaceKit.loot(s, "RadioParts", "radio_parts", 1, Vector3(0.1, 0.09, 0.55), "case")
	PlaceKit.loot(s, "Wood", "wood", 6, Vector3(0.9, 0.09, 0.4), "logs", 2)
	# Hackstock vor der Schuppe, Schneeschaufel, Hörnerschlitten
	var hs := Vector3(0, 0, 2.2)
	BuildKit.cylinder(s, 0.32, 0.6, hs + Vector3(0, 0.3, 0), PlaceKit.mat("bark"), true, Vector3.ZERO, -1.0, 12)
	BuildKit.cylinder(s, 0.3, 0.02, hs + Vector3(0, 0.61, 0), PlaceDetail.col(Color(0.75, 0.62, 0.45), 0.8), false, Vector3.ZERO, -1.0, 12)
	var shovel := Node3D.new()
	shovel.position = Vector3(1.36, 0, 0.6)
	shovel.rotation_degrees = Vector3(0, 90, 12)
	s.add_child(shovel)
	BuildKit.cylinder(shovel, 0.02, 1.3, Vector3(0, 0.9, 0), wood, false, Vector3.ZERO, -1.0, 6)
	BuildKit.box(shovel, Vector3(0.5, 0.4, 0.03), Vector3(0, 0.2, 0.0), PlaceDetail.col(Color(0.15, 0.3, 0.6), 0.5), false)
	var sled := Node3D.new()
	sled.position = Vector3(-2.2, 0, 1.6)
	sled.rotation_degrees.y = 20.0
	s.add_child(sled)
	for sx: float in [-0.35, 0.35]:
		HandKit.tube(sled, PackedVector3Array([Vector3(sx, 0.05, -1.0), Vector3(sx, 0.05, 0.8), Vector3(sx, 0.4, 1.15), Vector3(sx, 0.85, 1.05)]), 0.035, wood, 6)
		for k in 3:
			BuildKit.box(sled, Vector3(0.05, 0.3, 0.05), Vector3(sx, 0.2, -0.7 + k * 0.6), wood, false)
	BuildKit.box(sled, Vector3(0.8, 0.04, 1.6), Vector3(0, 0.36, -0.1), wood, false)
	for k in 6:
		PlaceDetail.log_piece(sled, 0.08, 0.7, Vector3(-0.25 + (k % 3) * 0.25, 0.46 + (k / 3) * 0.15, -0.1), Vector3(90, 0, 0))


# --- Funk --------------------------------------------------------------------------------------------

## Funkmast hinter dem Haus: Gittermast mit Richtantenne (Yagi), Dipol, roter Warnleuchte und drei Abspannseilen;
## das Kabel läuft in ein Fenster im Obergeschoss.
static func _antenna(root: Node3D, h: Node3D) -> void:
	var p := PlaceKit.on_ground(root, -5.8, -4.2)
	var m := Node3D.new()
	m.name = "RadioMast"
	m.position = p
	root.add_child(m)
	var steel := PlaceKit.mat("metal")
	BuildKit.box(m, Vector3(0.7, 0.3, 0.7), Vector3(0, 0.15, 0), PlaceKit.mat("concrete"), true)
	for k in 3:
		var a := TAU * k / 3.0
		BuildKit.cylinder(m, 0.03, 12.0, Vector3(cos(a) * 0.2, 6.0, sin(a) * 0.2), steel, k == 0, Vector3.ZERO, 0.015, 6)
	for y in range(1, 12):
		for k in 3:
			var a := TAU * k / 3.0
			var b := TAU * (k + 1) / 3.0
			BuildKit.beam_between(m, Vector3(cos(a) * 0.2, y, sin(a) * 0.2), Vector3(cos(b) * 0.2, y + 0.9, sin(b) * 0.2), 0.015, steel)
	var yagi := Node3D.new()
	yagi.position = Vector3(0, 11.0, 0)
	yagi.rotation_degrees.y = 40.0
	m.add_child(yagi)
	BuildKit.box(yagi, Vector3(0.04, 0.04, 2.4), Vector3(0, 0, 0.6), steel, false)
	for k in 7:
		BuildKit.box(yagi, Vector3(1.2 - k * 0.08, 0.02, 0.02), Vector3(0, 0, -0.4 + k * 0.33), steel, false)
	BuildKit.box(m, Vector3(1.8, 0.03, 0.03), Vector3(0, 12.0, 0), steel, false)
	BuildKit.box(m, Vector3(0.14, 0.14, 0.14), Vector3(0, 12.1, 0), BuildKit.emissive_mat(Color(1, 0.12, 0.05), 2.0), false)
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		var an := Vector3(cos(a) * 6.0, _g(root, p.x + cos(a) * 6.0, p.z + sin(a) * 6.0) - p.y, sin(a) * 6.0)
		PlaceDetail.cable(m, Vector3(0, 9.0, 0), an, 0.15, 0.008, Color(0.4, 0.4, 0.4))
		BuildKit.box(m, Vector3(0.3, 0.2, 0.3), an + Vector3(0, 0.05, 0), PlaceKit.mat("concrete"), false)
	var win := root.to_local(h.to_global(Vector3(-HX + 0.1, GROUND_H + 1.3, -HZ + 0.1)))
	PlaceDetail.cable(root, p + Vector3(0, 3.0, 0), win, 0.4, 0.012)


# --- Materialseilbahn -------------------------------------------------------------------------------

## Bergstation der Materialseilbahn hinter dem Haus: offener Holzunterstand, große Seilscheibe, Lastkorb, zwei Seile
## laufen talwärts über eine Stütze und verschwinden im Nebel.
static func _cableway(root: Node3D) -> void:
	var p := PlaceKit.on_ground(root, 1.0, -8.0)
	var st := Node3D.new()
	st.name = "Cableway"
	st.position = p
	root.add_child(st)
	var wood := PlaceKit.mat("wood_old")
	for sx: float in [-1.4, 1.4]:
		for sz: float in [-1.2, 1.2]:
			BuildKit.box(st, Vector3(0.18, 2.8, 0.18), Vector3(sx, 1.4, sz), wood, true)
	BuildKit.box(st, Vector3(3.4, 0.1, 3.0), Vector3(0, 2.88, 0), PlaceKit.mat("tin"), true, Vector3(2.5, 0, 0))
	BuildKit.box(st, Vector3(3.0, 0.15, 2.6), Vector3(0, 0.6, 0), PlaceKit.mat("wood_h"), true)
	var steel := PlaceDetail.col(Color(0.35, 0.36, 0.36), 0.4, 0.7)
	var wheel := Node3D.new()
	wheel.position = Vector3(0, 1.7, -0.6)
	wheel.rotation_degrees.x = 90.0
	st.add_child(wheel)
	HandKit.tube(wheel, HandKit.arc(Vector3.ZERO, 0.7, 0, 360, 20, Vector3.RIGHT, Vector3.UP), 0.05, steel, 6, Vector3(0, 0, 1))
	for k in 5:
		BuildKit.beam_between(wheel, Vector3.ZERO, Vector3(cos(k * TAU / 5.0) * 0.7, sin(k * TAU / 5.0) * 0.7, 0), 0.04, steel)
	BuildKit.box(st, Vector3(0.8, 0.5, 0.6), Vector3(-0.9, 0.95, 0.6), PlaceDetail.col(Color(0.3, 0.4, 0.3), 0.6, 0.3), false)   # Motor
	PlacesDay.label(st, "MATERIALSEILBAHN\nKeine Personenbeförderung!", Vector3(0, 2.4, 1.32), 26, Color(0.7, 0.08, 0.06))
	# Lastkorb am Seil, leer
	var basket := Node3D.new()
	basket.position = Vector3(0, 0.9, -2.2)
	st.add_child(basket)
	BuildKit.box(basket, Vector3(1.0, 0.5, 0.8), Vector3.ZERO, PlaceDetail.col(Color(0.45, 0.47, 0.46), 0.4, 0.6), false)
	BuildKit.box(basket, Vector3(0.04, 1.3, 0.04), Vector3(0, 0.9, 0), steel, false)
	# Seile talwärts (lokal -z), eine Stütze nach 30 m, Ende im Nebel
	var stop := Vector3(1.0, 0, -42.0)
	var sp := Vector3(stop.x, _g(root, stop.x, stop.z), stop.z)
	var tower := Node3D.new()
	tower.position = sp
	root.add_child(tower)
	for sx: float in [-0.6, 0.6]:
		BuildKit.beam_between(tower, Vector3(sx * 2.0, 0, 0), Vector3(sx * 0.6, 7.0, 0), 0.14, steel)
	BuildKit.box(tower, Vector3(2.0, 0.15, 0.3), Vector3(0, 7.0, 0), steel, false)
	var far := Vector3(1.0, sp.y - 40.0, -110.0)
	for sx: float in [-0.35, 0.35]:
		var a := p + Vector3(sx, 1.9, -0.6)
		var m := sp + Vector3(sx, 7.1, 0)
		PlaceDetail.cable(root, a, m, 0.8, 0.012, Color(0.25, 0.25, 0.25))
		PlaceDetail.cable(root, m, far + Vector3(sx, 0, 0), 2.5, 0.012, Color(0.25, 0.25, 0.25))


# --- Hof ---------------------------------------------------------------------------------------------

## Brunnentrog aus Granit (zugefroren, Eiszapfen am Rohr), Wetterhütte, gelbe Wegweiser, Briefkasten „I. Rankl“,
## Vogelhäuschen, gekreuzte Ski an der Wand, Windrad, Granitblöcke.
static func _yard(root: Node3D) -> void:
	var tp := PlaceKit.on_ground(root, 6.2, 3.6)
	var trough := Node3D.new()
	trough.name = "Trough"
	trough.position = tp
	trough.rotation_degrees.y = 90.0
	root.add_child(trough)
	BuildKit.box(trough, Vector3(1.8, 0.7, 0.8), Vector3(0, 0.35, 0), PlaceKit.mat("stone"), true)
	BuildKit.box(trough, Vector3(1.6, 0.02, 0.6), Vector3(0, 0.6, 0), PlaceDetail.col(Color(0.75, 0.85, 0.9), 0.1, 0.2), false)   # Eis
	BuildKit.box(trough, Vector3(0.15, 1.3, 0.15), Vector3(-0.95, 0.65, 0), PlaceKit.mat("wood_old"), false)
	HandKit.tube(trough, PackedVector3Array([Vector3(-0.95, 1.1, 0), Vector3(-0.6, 1.1, 0), Vector3(-0.5, 1.05, 0)]), 0.025, PlaceKit.mat("metal"), 6)
	var ice := PlaceDetail.col(Color(0.85, 0.92, 0.98, 0.8), 0.05, 0.1)
	ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for k in 4:
		BuildKit.cylinder(trough, 0.02 - k * 0.003, 0.25 + k * 0.08, Vector3(-0.55 + k * 0.03, 0.95 - k * 0.04, (k % 2) * 0.02), ice, false, Vector3.ZERO, 0.002, 6)
	# Wetterhütte (Ilses Messungen)
	var wp := PlaceKit.on_ground(root, -7.5, 4.5)
	for sx: float in [-0.3, 0.3]:
		for sz: float in [-0.3, 0.3]:
			BuildKit.box(root, Vector3(0.06, 1.2, 0.06), wp + Vector3(sx, 0.6, sz), PlaceKit.mat("white"), false)
	BuildKit.box(root, Vector3(0.8, 0.7, 0.8), wp + Vector3(0, 1.55, 0), PlaceKit.mat("white"), true)
	BuildKit.box(root, Vector3(0.95, 0.06, 0.95), wp + Vector3(0, 1.95, 0), PlaceKit.mat("white"), false, Vector3(8, 0, 0))
	# Wegweiser (gelbe Schilder)
	var sp := PlaceKit.on_ground(root, 3.8, 8.8)
	BuildKit.cylinder(root, 0.05, 2.6, sp + Vector3(0, 1.3, 0), PlaceKit.mat("metal"), true, Vector3.ZERO, -1.0, 8)
	var signs := [["Lusengipfel  0:15 h", 30.0], ["Waldhäuser  1:45 h", 200.0], ["Finsterau  3:00 h", 250.0], ["Rachel  4:30 h", 120.0]]
	for k in signs.size():
		var yaw: float = signs[k][1]
		var sg := PlaceDetail.sign(root, String(signs[k][0]), sp + Vector3(0, 2.3 - k * 0.22, 0), Vector2(0.9, 0.18), yaw, Color(0.95, 0.8, 0.15), Color(0.1, 0.1, 0.1), 26)
		sg.position += Vector3(0.45, 0, 0).rotated(Vector3.UP, deg_to_rad(yaw))
	PlaceDetail.sign(root, "Lusenschutzhaus 1373 m", sp + Vector3(0, 2.62, 0.06), Vector2(0.9, 0.16), 0.0, Color(0.95, 0.95, 0.92), Color(0.1, 0.1, 0.1), 24)
	# Briefkasten
	var mb := PlaceKit.on_ground(root, -2.6, 9.0)
	BuildKit.box(root, Vector3(0.08, 1.1, 0.08), mb + Vector3(0, 0.55, 0), PlaceKit.mat("wood_old"), true)
	BuildKit.box(root, Vector3(0.35, 0.25, 0.25), mb + Vector3(0, 1.2, 0), PlaceDetail.col(Color(0.85, 0.65, 0.1), 0.5, 0.3), false)
	PlaceDetail.sign(root, "I. Rankl", mb + Vector3(0, 1.2, 0.13), Vector2(0.2, 0.06), 0.0, Color(0.95, 0.95, 0.9), Color(0.1, 0.1, 0.1), 20, false)
	# Vogelhäuschen auf Pfahl
	var bh := PlaceKit.on_ground(root, 5.6, 6.8)
	BuildKit.box(root, Vector3(0.07, 1.5, 0.07), bh + Vector3(0, 0.75, 0), PlaceKit.mat("wood_old"), false)
	BuildKit.box(root, Vector3(0.45, 0.04, 0.4), bh + Vector3(0, 1.52, 0), PlaceKit.mat("wood_old"), false)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(root, Vector3(0.3, 0.03, 0.5), bh + Vector3(s * 0.12, 1.82, 0), PlaceKit.mat("shingles"), false, Vector3(0, 0, -s * 35.0))
	BuildKit.box(root, Vector3(0.3, 0.03, 0.3), bh + Vector3(0, 1.56, 0), PlaceDetail.col(Color(0.6, 0.5, 0.3), 0.9), false)
	for c in 4:
		BuildKit.box(root, Vector3(0.025, 0.28, 0.025), bh + Vector3(-0.17 if c % 2 == 0 else 0.17, 1.66, -0.15 if c < 2 else 0.15), PlaceKit.mat("wood_old"), false)
	# Windrad (klein, auf Mast)
	var wt := PlaceKit.on_ground(root, 9.0, -5.0)
	BuildKit.cylinder(root, 0.05, 5.0, wt + Vector3(0, 2.5, 0), PlaceKit.mat("metal"), true, Vector3.ZERO, 0.03, 8)
	var rotor := Node3D.new()
	rotor.position = wt + Vector3(0, 5.0, 0.15)
	root.add_child(rotor)
	BuildKit.box(rotor, Vector3(0.12, 0.12, 0.35), Vector3(0, 0, -0.15), PlaceKit.mat("white"), false)
	for k in 3:
		BuildKit.box(rotor, Vector3(0.08, 0.8, 0.02), Vector3(sin(k * TAU / 3.0) * 0.4, cos(k * TAU / 3.0) * 0.4, 0.04), PlaceKit.mat("white"), false, Vector3(0, 0, -k * 120.0))
	# Blockmeer: Granitblöcke rund um die Hütte (nicht auf den Wegen)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1373
	for k in 26:
		var a := rng.randf() * TAU
		var d := rng.randf_range(11.0, 20.0)
		var q := Vector2(cos(a), sin(a)) * d
		if absf(q.x - 1.0) < 3.0 and q.y < 0.0:
			continue   # Seilbahn-Schneise frei lassen
		var r := rng.randf_range(0.5, 1.6)
		var g := _g(root, q.x, q.y)
		var mesh := PropMeshes.rock(r * 0.7, k % 3)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = PlaceKit.mat("rock")
		mi.position = Vector3(q.x, g + r * 0.25, q.y)
		mi.rotation.y = rng.randf() * TAU
		mi.scale = Vector3(r, r * 0.8, r * rng.randf_range(0.8, 1.2))
		root.add_child(mi)
		if r > 0.9:
			BuildKit.collider_box(root, Vector3(r * 1.6, r * 1.1, r * 1.6), mi.position + Vector3(0, r * 0.1, 0))


## Lusengipfel: Gipfelkreuz aus Holz auf dem höchsten Block, Gipfelbuch-Kasten, Blockmeer.
static func _summit(root: Node3D) -> void:
	var p := Vector2(18.0, 16.0)
	var best := p
	var best_h := -INF
	for k in 25:
		var q := p + Vector2((k % 5) - 2, (k / 5) - 2) * 2.0
		var gh := _g(root, q.x, q.y)
		if gh > best_h:
			best_h = gh
			best = q
	var base := Vector3(best.x, best_h, best.y)
	var cross := Node3D.new()
	cross.name = "SummitCross"
	cross.position = base
	cross.rotation_degrees.y = 200.0
	root.add_child(cross)
	for k in 4:
		var r := 1.4 - k * 0.25
		var mi := MeshInstance3D.new()
		mi.mesh = PropMeshes.rock(r * 0.7, k % 3)
		mi.material_override = PlaceKit.mat("rock")
		mi.position = Vector3((k % 2) * 1.2 - 0.6, -0.3 + k * 0.05, (k / 2) * 1.1 - 0.5)
		mi.scale = Vector3(r, r * 0.7, r)
		cross.add_child(mi)
	BuildKit.collider_box(cross, Vector3(2.6, 1.2, 2.4), Vector3(0, 0.1, 0))
	var wood := PlaceKit.mat("wood_old")
	BuildKit.box(cross, Vector3(0.22, 5.5, 0.22), Vector3(0, 3.2, 0), wood, true)
	BuildKit.box(cross, Vector3(2.4, 0.22, 0.22), Vector3(0, 4.6, 0), wood, false)
	BuildKit.box(cross, Vector3(0.5, 0.35, 0.04), Vector3(0, 4.6, 0.14), PlaceDetail.col(Color(0.75, 0.6, 0.25), 0.3, 0.8), false)   # Christus-Plakette
	for s: float in [-1.0, 1.0]:
		BuildKit.box(cross, Vector3(0.24, 0.24, 0.24), Vector3(s * 1.25, 4.6, 0), PlaceDetail.col(Color(0.7, 0.55, 0.2), 0.3, 0.8), false)
	BuildKit.box(cross, Vector3(0.3, 0.25, 0.2), Vector3(0, 1.6, 0.22), PlaceDetail.col(Color(0.35, 0.36, 0.38), 0.4, 0.6), false)   # Gipfelbuch
	PlacesDay.label(cross, "LUSEN 1373 m", Vector3(0, 1.95, 0.13), 30, Color(0.95, 0.9, 0.75))
