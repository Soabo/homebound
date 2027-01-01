class_name SupplyProps
extends Node3D
## Fundstücke für die Selbstversorgung und die drei Überwachungskameras zum Selbst-Einbauen:
##  Kamera 1 unter der Werkbank (unteres Brett), Kamera 2 auf dem Esstisch, Kamera 3 oben auf dem Kleiderschrank,
##  leere Flaschen auf der Küchenarbeitsplatte, Samen und Motoröl im Schuppenregal, Gießkanne bei den Hochbeeten.
## Alle Positionen in Weltkoordinaten (Hütte im Ursprung).

## Alte Kühlbox mit den Blechdosen, im Wald westlich vom Grundstück
const COOLER_XZ := Vector2(-27.0, -7.5)

var _y := Cabin.FLOOR_Y


func _ready() -> void:
	name = "SupplyProps"
	_camera_box("Camera1Box", "camera_1", 1, Vector3(5.45, _y + 0.245, 0.75), 90.0)
	_camera_box("Camera2Box", "camera_2", 2, Vector3(-0.25, _y + 0.76, 2.05), 20.0)
	# Kamera 3 auf der Kiste gleich rechts in der Speis (Christian 25.11., vorher auf dem Schlafzimmerschrank)
	_camera_box("Camera3Box", "camera_3", 3, Vector3(1.47, _y + 0.8, -1.6), 10.0)
	_bottles(Vector3(-0.95, _y + 0.92, -0.925 + 0.32))   # neben der Spüle, die Dosen weiter rechts (nicht ineinander)
	var so := Shed.ORIGIN
	_seed_packet("SeedsRadish", "seeds_radish", so + Vector3(1.62, 0.98, -1.05), Color(0.85, 0.2, 0.3))
	# Wintergemüse für den Folientunnel (Christian 24.11.): Feldsalat und Winterspinat statt Karotten und Kartoffeln
	_seed_packet("SeedsLettuce", "seeds_lettuce", so + Vector3(1.62, 0.98, -0.75), Color(0.45, 0.75, 0.2))
	_seed_packet("SeedsSpinach", "seeds_spinach", so + Vector3(1.62, 0.98, -0.45), Color(0.15, 0.45, 0.15))
	_oil_can("MotorOil", so + Vector3(1.62, 0.43, 0.35))
	_spark_plug("SparePlug", so + Vector3(1.62, 0.43, -0.35))
	_watering_can("WateringCan", Vector3(-8.95, 0.0, 9.3))   # am Rand des östlichen Hochbeets, von der Hütte aus gleich zu sehen
	_cooler_box("CoolerCans", COOLER_XZ)
	# Vier ausgespülte leere Dosen neben der Spüle (Christian 14.11.)
	var cz := -1.0 + Cabin.INT_T * 0.5
	var kc := _pickup("KitchenCans", "cans", 4, 2, Vector3(0.36, 0.14, 0.2), Vector3(-0.38, Cabin.FLOOR_Y + 0.92, cz + 0.32))
	empty_cans(kc, Vector3(-0.38, Cabin.FLOOR_Y + 0.92, cz + 0.32), 4)


## Fensterscheiben, hintereinander angelehnt (n Stück zum Mitnehmen). yaw: wohin sie sich lehnen (0 = nach -z)
static func panes(parent: Node3D, n: String, amount: int, at: Vector3, yaw: float) -> ItemPickup:
	var p := ItemPickup.new()
	p.name = n
	p.item_id = "window_pane"
	p.amount = amount
	p.per_take = 1
	p.position = at
	p.rotation_degrees.y = yaw
	p.collider_size = Vector3(0.62, 0.46, 0.3)
	p.collider_offset = Vector3(0, 0.23, 0)
	parent.add_child(p)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.62, 0.76, 0.74, 0.34)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.06
	glass.metallic_specular = 0.8
	var edge := BuildKit.color_mat(Color(0.3, 0.55, 0.48), 0.2)
	var paper := BuildKit.color_mat(Color(0.62, 0.52, 0.38), 0.95)
	for i in amount:
		var g := Node3D.new()
		g.name = "Pane%d" % i
		g.position = Vector3(0, 0, 0.1 - i * 0.045)
		g.rotation_degrees.x = -13.0
		p.add_child(g)
		BuildKit.box(g, Vector3(0.58, 0.44, 0.005), Vector3(0, 0.22, 0), glass, false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for y: float in [0.003, 0.437]:
			BuildKit.box(g, Vector3(0.58, 0.006, 0.006), Vector3(0, y, 0), edge, false)
		for x: float in [-0.287, 0.287]:
			BuildKit.box(g, Vector3(0.006, 0.44, 0.006), Vector3(x, 0.22, 0), edge, false)
			BuildKit.box(g, Vector3(0.05, 0.05, 0.012), Vector3(x * 0.92, 0.415, 0), paper, false)
		p.visuals.append(g)
	return p


## Leere Blechdosen als sichtbare Teile eines Fundstücks (eine Dose je Stück, teils umgekippt).
static func empty_cans(p: ItemPickup, at: Vector3, n: int, seed_value: int = 7) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in n:
		var off := Vector3(-0.12 + (i % 2) * 0.1 + rng.randf_range(-0.02, 0.02), 0, -0.05 + (i / 2) * 0.09 + rng.randf_range(-0.02, 0.02))
		var c := HandItems.can_body(p, at + off, 0.0375, 0.108, "empty")
		c.rotation.y = rng.randf() * TAU
		var lie := rng.randf() < 0.3
		if lie and i == n - 1:
			# Christian 26.11.: liegende Dose ragte in die Nachbardose und mit dem Falz in den Tisch –
			# nur die letzte darf liegen, quer, etwas abseits, Falz (Radius × 1,03) liegt auf
			c.rotation = Vector3(PI * 0.5, PI * 0.5, 0.0)
			c.position = at + Vector3(0.1, 0.0375 * 1.03 + 0.001, off.z) - Vector3(0.054, 0, 0)
		p.visuals.append(c)


func _pickup(n: String, item: String, amount: int, per_take: int, collider: Vector3, at: Vector3) -> ItemPickup:
	var p := ItemPickup.new()
	p.name = n
	p.item_id = item
	p.amount = amount
	p.per_take = per_take
	p.collider_size = collider
	p.collider_offset = at + Vector3(0, collider.y * 0.5, 0)
	add_child(p)
	return p


## Überwachungskamera im Karton mit großer Nummer auf dem Deckel.
func _camera_box(n: String, item: String, number: int, at: Vector3, yaw: float) -> void:
	var p := _pickup(n, item, 1, 1, Vector3(0.44, 0.3, 0.32), at)
	var v := Node3D.new()
	p.add_child(v)
	v.position = at
	v.rotation_degrees.y = yaw
	var card := BuildKit.tex_mat("cardboard", 0.3, Color(1.45, 1.2, 0.85))
	var card_in := BuildKit.tex_mat("cardboard", 0.3, Color(1.2, 0.98, 0.7))
	# offener Karton (Christian 14.12.): Boden, Wände, vier aufgeklappte Laschen, Klebeband-Reste, Polster
	var bx := 0.42
	var bz := 0.28
	var bh := 0.14
	BuildKit.box(v, Vector3(bx, 0.008, bz), Vector3(0, 0.004, 0), card, false)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(v, Vector3(bx, bh, 0.008), Vector3(0, bh * 0.5, s * bz * 0.5), card, false)
		BuildKit.box(v, Vector3(0.008, bh, bz), Vector3(s * bx * 0.5, bh * 0.5, 0), card, false)
		# Laschen: lange Seiten weit offen, kurze Seiten halb
		var f1 := Node3D.new()
		v.add_child(f1)
		f1.position = Vector3(0, bh, s * bz * 0.5)
		f1.rotation_degrees.x = s * 118.0
		BuildKit.box(f1, Vector3(bx * 0.98, 0.006, bz * 0.48), Vector3(0, 0, -s * bz * 0.24), card_in, false)
		var f2 := Node3D.new()
		v.add_child(f2)
		f2.position = Vector3(s * bx * 0.5, bh, 0)
		f2.rotation_degrees.z = -s * (100.0 + number * 6.0)
		BuildKit.box(f2, Vector3(bx * 0.36, 0.006, bz * 0.96), Vector3(-s * bx * 0.18, 0, 0), card_in, false)
	BuildKit.box(v, Vector3(0.05, 0.002, bz * 0.9), Vector3(-bx * 0.5 + 0.02, bh + 0.001, 0), BuildKit.color_mat(Color(0.75, 0.6, 0.35), 0.3), false, Vector3(0, 0, 60))
	# Schaumstoff-Polster unten
	BuildKit.box(v, Vector3(bx * 0.92, 0.03, bz * 0.88), Vector3(0, 0.023, 0), BuildKit.color_mat(Color(0.82, 0.82, 0.8), 0.95), false)
	# Christians Überwachungskamera, leicht schräg im Karton
	if ResourceLoader.exists(SecurityCamera.MODEL_HEAD):
		var cam := (load("res://assets/models/props/security_camera.glb") as PackedScene).instantiate() as Node3D
		v.add_child(cam)
		var sc := 0.155
		cam.scale = Vector3.ONE * sc
		cam.rotation_degrees = Vector3(0, 90.0 + number * 7.0, 0)
		cam.position = Vector3(0.0, 0.038 + 0.707 * sc, 0.0)
	# Nummer auf einem Klebeschild an der Kartonwand
	BuildKit.box(v, Vector3(0.08, 0.07, 0.002), Vector3(0.1, bh * 0.55, bz * 0.5 + 0.005), BuildKit.color_mat(Color(0.95, 0.85, 0.3)), false)
	var lab := Label3D.new()
	lab.shaded = true   # bemalt, leuchtet nachts nicht
	lab.text = str(number)
	lab.font_size = 96
	lab.pixel_size = 0.0011
	lab.modulate = Color(0.1, 0.1, 0.1)
	lab.outline_size = 0
	lab.position = Vector3(0.1, bh * 0.55, bz * 0.5 + 0.007)
	v.add_child(lab)
	p.visuals.append(v)


func _bottles(at: Vector3) -> void:
	var p := _pickup("EmptyBottles", "bottle_empty", 3, 1, Vector3(0.45, 0.3, 0.2), at)
	for i in 3:
		var b := Node3D.new()
		p.add_child(b)
		var bp := at + Vector3(-0.14 + i * 0.14, 0, 0)
		PropMeshes.water_bottle(b, bp, i * 2.1)   # Christians Flasche (25.12.), leer
		p.visuals.append(b)


func _seed_packet(n: String, item: String, at: Vector3, col: Color) -> void:
	var p := _pickup(n, item, 6, 6, Vector3(0.2, 0.18, 0.2), at)
	var v := Node3D.new()
	p.add_child(v)
	var paper := BuildKit.color_mat(Color(0.92, 0.88, 0.75), 0.9)
	for k in 3:
		var pk := BuildKit.box(v, Vector3(0.09, 0.13, 0.012), at + Vector3(0, 0.065, -0.04 + k * 0.035), paper, false, Vector3(-8, 0, 0))
		BuildKit.box(pk, Vector3(0.07, 0.06, 0.002), Vector3(0, 0.0, 0.007), BuildKit.color_mat(col, 0.8), false)
	p.visuals.append(v)


func _oil_can(n: String, at: Vector3) -> void:
	var p := _pickup(n, "motor_oil", 1, 1, Vector3(0.22, 0.3, 0.16), at)
	var v := Node3D.new()
	p.add_child(v)
	BuildKit.box(v, Vector3(0.16, 0.22, 0.08), at + Vector3(0, 0.11, 0), BuildKit.color_mat(Color(0.75, 0.6, 0.1), 0.5, 0.2), false)
	BuildKit.cylinder(v, 0.02, 0.04, at + Vector3(0.05, 0.24, 0), BuildKit.color_mat(Color(0.1, 0.1, 0.1)), false, Vector3.ZERO, -1.0, 8)
	BuildKit.box(v, Vector3(0.1, 0.08, 0.002), at + Vector3(0, 0.11, 0.041), BuildKit.color_mat(Color(0.15, 0.15, 0.15)), false)
	p.visuals.append(v)


## Eine Ersatz-Zündkerze im Schuppenregal (weitere: Motorblöcke/Traktorteile im Wald, Bootshaus am Schwarzen See).
func _spark_plug(n: String, at: Vector3) -> void:
	var p := _pickup(n, "spark_plug", 1, 1, Vector3(0.16, 0.12, 0.12), at)
	var v := Node3D.new()
	p.add_child(v)
	BuildKit.box(v, Vector3(0.1, 0.05, 0.06), at + Vector3(0, 0.025, 0), BuildKit.color_mat(Color(0.75, 0.2, 0.15), 0.6), false)
	BuildKit.cylinder(v, 0.008, 0.07, at + Vector3(0.0, 0.07, 0), BuildKit.color_mat(Color(0.9, 0.9, 0.88), 0.3), false, Vector3.ZERO, -1.0, 6)
	p.visuals.append(v)


## Freihalten für Bäume/Felsen um die Kühlbox.
static func near_cooler(x: float, z: float, r: float) -> bool:
	return Vector2(x, z).distance_to(COOLER_XZ) < r


## Alte Kühlbox im Wald westlich vom Grundstück: hat jemand verloren, schon halb im Gras eingewachsen.
## Darin die leeren Blechdosen (gibt es im Haus nicht).
func _cooler_box(n: String, xz: Vector2) -> void:
	var g := Terrain.height_at(xz.x, xz.y)
	var at := Vector3(xz.x, g - 0.06, xz.y)   # etwas eingesunken
	var yaw := 28.0
	var root := Node3D.new()
	root.name = n + "Box"
	root.position = at
	root.rotation_degrees = Vector3(3.0, yaw, -4.0)   # steht schief im Boden
	add_child(root)
	var shell := BuildKit.color_mat(Color(0.62, 0.66, 0.6), 0.75)     # verblichenes Blau-Grau
	var dirt := BuildKit.color_mat(Color(0.3, 0.27, 0.2), 1.0)
	var white := BuildKit.color_mat(Color(0.78, 0.77, 0.72), 0.8)
	# Wanne (offen, man sieht hinein): Boden + vier Wände
	BuildKit.box(root, Vector3(0.56, 0.03, 0.36), Vector3(0, 0.015, 0), white, false)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(root, Vector3(0.6, 0.32, 0.03), Vector3(0, 0.16, s * 0.19), shell, false)
		BuildKit.box(root, Vector3(0.03, 0.32, 0.38), Vector3(s * 0.29, 0.16, 0), shell, false)
	# Griffe und Deckel, der halb offen zur Seite gekippt am Scharnier hängt
	for s: float in [-1.0, 1.0]:
		BuildKit.box(root, Vector3(0.03, 0.04, 0.16), Vector3(s * 0.315, 0.27, 0), white, false)
	BuildKit.box(root, Vector3(0.62, 0.04, 0.4), Vector3(0, 0.36, -0.33), shell, false, Vector3(-62.0, 0, 0))
	# Dreck und Laub am Rand
	BuildKit.box(root, Vector3(0.66, 0.05, 0.44), Vector3(0, 0.01, 0), dirt, false)
	# fester Körper
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.6, 0.32, 0.38)
	cs.shape = sh
	cs.position = Vector3(0, 0.16, 0)
	body.add_child(cs)
	root.add_child(body)
	# Gras wächst um und über die Kanten
	var grass := BuildKit.color_mat(Color(0.32, 0.42, 0.18), 0.95)
	var grass2 := BuildKit.color_mat(Color(0.42, 0.48, 0.22), 0.95)
	var r := RandomNumberGenerator.new()
	r.seed = 4711
	for k in 34:
		var a := r.randf() * TAU
		var d := r.randf_range(0.2, 0.5)
		var p := Vector3(cos(a) * d * 1.3, 0.0, sin(a) * d)
		var h := r.randf_range(0.18, 0.42)
		BuildKit.box(root, Vector3(0.012, h, 0.035), p + Vector3(0, h * 0.5, 0), grass if k % 2 == 0 else grass2, false,
				Vector3(r.randf_range(-25, 25), r.randf() * 180.0, r.randf_range(-25, 25)))
	# Inhalt: Blechdosen (verschwinden beim Mitnehmen)
	var p := _pickup(n, "cans", 8, 4, Vector3(0.62, 0.4, 0.42), at)
	p.label = "Blechdosen (alte Kühlbox)"
	var tin := BuildKit.tex_mat("metal", 0.2, Color(1.3, 1.25, 1.15), 0.5)
	for i in 4:
		var v := Node3D.new()
		p.add_child(v)
		var off := Basis.from_euler(Vector3(0, deg_to_rad(yaw), 0)) * Vector3(-0.17 + i * 0.11, 0.0, (i % 2) * 0.08 - 0.04)
		BuildKit.cylinder(v, 0.037, 0.11, at + off + Vector3(0, 0.09, 0), tin, false, Vector3(0 if i < 3 else 80.0, 0, 0), -1.0, 9)
		p.visuals.append(v)


func _watering_can(n: String, at: Vector3) -> void:
	var g := Terrain.height_at(at.x, at.z)
	var pos := Vector3(at.x, g, at.z)
	var p := _pickup(n, "watering_can", 1, 1, Vector3(0.5, 0.4, 0.3), pos)
	# dieselbe Kanne wie in der Hand
	var v := HandItems.place(p, "watering_can", pos, 120.0)
	HandItems.can_level(v.get_child(0), 0.0)
	p.visuals.append(v)
