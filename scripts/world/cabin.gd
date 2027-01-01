class_name Cabin
extends Node3D
## Die Blockhütte (GDD 3.3). Grundfläche 12 x 9 m, Eingang nach Süden (+z).
##
## Raumaufteilung (Draufsicht, Norden oben = -z):
##                  +-----------------+
##                  | Büro (Stefanie) |                   z -8 .. -4.5  (Anbau, Keller darunter)
##   +------+-------+-----+-[ ]-+-------+-----------+
##   |Kinder| Schlafzimmer| Vorrat  | Bad       |   z -4.5 .. -1
##   |zimmer+-------------+---------+-----------+
##   |(Anbau)[ ] Wohnzimmer + Küche | Werkstatt |   z -1 .. 4.5   (Dachbodenluke in der Werkstatt)
##   +------+    +----[Tür]---------+-----------+
##   x -9  -6         -1         2           6
## Anbauten, Dachboden und Keller baut CabinRooms (scripts/world/cabin_rooms.gd).
##
## Außen liegen echte Rundholz-Stämme mit Eckköpfen; die Kollision kommt von
## unsichtbaren Wandkörpern, innen sind die Wände mit Brettern verkleidet.

const FLOOR_Y := 0.45
const WALL_H := 2.8
const WALL_TOP := FLOOR_Y + WALL_H
const EXT_T := 0.25
const INT_T := 0.15
const HALF_X := 6.0
const HALF_Z := 4.5
const LOG_R := 0.155
const CLAD := 0.14  ## Abstand der Innenverkleidung von der Wandmitte
const ROOF_RISE := 2.2
## Dachbodenfenster in den Giebeln (über der Decke gemessen)
const ATTIC_WIN_SILL := 0.35
const ATTIC_WIN_H := 0.8
const ATTIC_WIN_W := 1.4   ## Christian 24.11.: doppelt so breit

const WINDOW_NAMES := {
	"WindowLiving": "Wohnzimmerfenster",
	"WindowWorkshopFront": "Werkstattfenster",
	"WindowBedroom": "Schlafzimmerfenster",
	"WindowTechnical": "Badfenster",
	"WindowWorkshopEast": "Werkstattfenster Ost",
	"WindowOffice": "Bürofenster",
	"WindowOfficeWest": "Bürofenster West",
	"WindowKids": "Kinderzimmerfenster",
	"WindowKidsNorth": "Kinderzimmerfenster Nord",
	"WindowAtticWest": "Dachfenster West",
	"WindowAtticEast": "Dachfenster Ost",
}

## Grundriss der Anbauten (Wandmitten): Büro hinter der Speis, Kinderzimmer im Nordwesten
const OFFICE := Rect2(-2.2, -8.0, 5.5, 3.5)    # x -2.2 .. 3.3, z -8 .. -4.5
const KIDS := Rect2(-9.0, -4.5, 3.0, 5.1)      # x -9 .. -6, z -4.5 .. 0.6
## Keller unter Büro und Speis (Wandmitten), Boden auf CELLAR_FLOOR
const CELLAR := Rect2(-0.7, -6.8, 2.4, 4.5)    # x -0.7 .. 1.7, z -6.8 .. -2.3
const CELLAR_FLOOR := -2.1

var front_door: Door
var switches: Dictionary = {}
var _rng := RandomNumberGenerator.new()

# Materialien
var m_logs: Material
var m_wall: Material
var m_floor: Material
var m_stone: Material
var m_stone_dark: Material
var m_beam: Material
var m_wood: Material
var m_wood_dark: Material
var m_table: Material   ## Tischplatten und Werkbank (Foto-Holz im klaren Stil)
var m_iron: Material
var m_fabric: Material


## Für Atmosphäre/Sound: steht ein Punkt in der Hütte (mit Anbauten, Dachboden und Keller)?
static func is_inside(p: Vector3) -> bool:
	var flat := Vector2(p.x, p.z)
	if absf(p.x) < HALF_X and absf(p.z) < HALF_Z and p.y > FLOOR_Y - 0.3 and p.y < WALL_TOP + ROOF_RISE + 0.5:
		return true
	if (OFFICE.has_point(flat) or KIDS.has_point(flat)) and p.y > FLOOR_Y - 0.3 and p.y < WALL_TOP + 0.3:
		return true
	return in_cellar(p)


static func in_cellar(p: Vector3) -> bool:
	return CELLAR.has_point(Vector2(p.x, p.z)) and p.y > CELLAR_FLOOR - 0.4 and p.y < FLOOR_Y - 0.25


## Liegt ein Punkt (Draufsicht) im Grundriss des ganzen Hauses, plus Rand? (für Gegner-Wege, Pflanzen)
static func in_footprint(x: float, z: float, margin: float = 0.0) -> bool:
	var main := Rect2(-HALF_X, -HALF_Z, HALF_X * 2.0, HALF_Z * 2.0)
	for r: Rect2 in [main, OFFICE, KIDS]:
		if r.grow(margin).has_point(Vector2(x, z)):
			return true
	return false


## Steht ein Punkt am Boden (egal welche Höhe) in Hütte, Anbauten oder Schuppen? Für Gegner-Wege draußen –
## is_inside prüft die Höhe ab dem Hüttenboden, ein Punkt auf dem Gelände (y ≈ 0) fiel da durch (Fehler 14.11.:
## Sucher stand im Kinderzimmer).
static func blocks_ground(p: Vector3, margin: float = 0.4) -> bool:
	return in_footprint(p.x, p.z, margin) or ShepherdWagon.blocks(p, margin + 0.55) or (absf(p.x - Shed.ORIGIN.x) < Shed.HALF.x + margin and absf(p.z - Shed.ORIGIN.z) < Shed.HALF.y + margin)


## Gelände unter dem Keller tief absenken (sonst stünde der Boden mitten im Kellerraum).
## Nur Gitterpunkte, die ganz unter Büro/Speis liegen – von außen sieht man davon nichts.
static func cellar_dip(x: float, z: float, h: float) -> float:
	if x > -1.001 and x < 2.001 and z > -7.001 and z < -1.999:
		return minf(h, CELLAR_FLOOR - 0.5)
	return h


func _ready() -> void:
	name = "Cabin"
	_rng.seed = 2024
	m_logs = BuildKit.tex_mat("logs", 1.1)
	m_wall = BuildKit.tex_mat("planks_v", 1.0)
	m_floor = BuildKit.tex_mat("floor", 1.4)
	if Look.smooth and Look.forest_photo:
		# Hüttenboden: Foto-Dielen (Christian 25.11.), eigene Kopie – Werkbank/Schuppen behalten die gezeichneten Bretter
		var wf := (m_floor as StandardMaterial3D).duplicate() as StandardMaterial3D
		wf.albedo_color = Color(0.95, 0.9, 0.85)
		wf.uv1_scale = Vector3(0.5, 0.5, 0.5)   # eine Kachel ≈ 2 m
		Look.apply_photo(wf, "wood_floor")
		m_floor = wf
		# Stämme der Blockhütte und Bretterwand innen: Foto-Texturen (Christian 26.11.)
		var lg := (m_logs as StandardMaterial3D).duplicate() as StandardMaterial3D
		lg.albedo_color = Color(1.0, 0.97, 0.94)
		lg.uv1_scale = Vector3.ONE / 1.6
		Look.apply_photo(lg, "logs")
		m_logs = lg
		var pw := (m_wall as StandardMaterial3D).duplicate() as StandardMaterial3D
		pw.albedo_color = Color(0.92, 0.88, 0.84)
		pw.uv1_scale = Vector3.ONE / 2.4
		Look.apply_photo(pw, "plank_wall")
		m_wall = pw
	m_stone = BuildKit.tex_mat("stone", 0.8)
	m_stone_dark = BuildKit.tex_mat("stone_dark", 0.9)
	m_beam = BuildKit.tex_mat("planks_h", 2.0, Color(0.55, 0.5, 0.48))
	m_wood = BuildKit.tex_mat("planks_h", 0.7)
	m_wood_dark = BuildKit.tex_mat("planks_h", 0.7, Color(0.55, 0.5, 0.48))
	# Möbel im klaren Stil mit Foto-Holz (Christian 26.11., Poly Haven CC0): helles feines Holz für Stühle/Bänke/Rahmen,
	# abgenutzte Tischplatten für Tische und Werkbank
	m_table = Look.photo_mat(m_wood, "furn_table", 0.8, Color(0.86, 0.8, 0.76))
	m_wood = Look.photo_mat(m_wood, "furn_fine", 0.6, Color(0.98, 0.92, 0.84))
	m_wood_dark = Look.photo_mat(m_wood_dark, "furn_fine", 0.6, Color(0.55, 0.45, 0.38))
	m_iron = BuildKit.tex_mat("metal", 0.4, Color(0.55, 0.52, 0.5), 0.55)
	m_fabric = BuildKit.tex_mat("fabric", 0.5)

	_build_shell()
	_build_roof()
	_build_porch()
	_build_openings()
	_build_fireplace()
	_build_lights()
	_build_living_room()
	_build_kitchen()
	_build_bedroom()
	_build_storage()
	_build_bathroom()
	_build_workshop()
	CabinRooms.build(self)   # Büro, Kinderzimmer, Dachboden, Keller
	_build_reflection_probe()
	add_child(HouseUse.new())        # nasse Stiefel, Beschlag beim Kochen (Christian 23.12.)
	add_child(HouseMood.new())       # Licht durch die Fenster, Eisblumen, Eiszapfen, Fliegen, Maus (Christian 23.12.)
	var vigil := CandleVigil.new()   # drei Kerzen im Stubenfenster (29.12.)
	vigil.position = Vector3(0.0, FLOOR_Y + 0.9 + 0.02, HALF_Z - CLAD - 0.09)
	add_child(vigil)
	add_child(HomeIntrusion.new())   # Haustür offen gelassen → Überraschung bei der Rückkehr (Christian 14.12.)
	_build_wear()
	# Staub in der Luft (sichtbar im Licht) und Rauch aus dem Schornstein
	var dust := ParticlesKit.dust(Vector3(HALF_X - 0.4, WALL_H * 0.45, HALF_Z - 0.4))
	dust.position = Vector3(0, FLOOR_Y + WALL_H * 0.5, 0)
	add_child(dust)
	var smoke := ParticlesKit.plume()
	smoke.position = Vector3(-HALF_X - 0.5, WALL_TOP + ROOF_RISE + 1.2, 1.75)
	# raucht nur, wenn im Haus Feuer brennt oder der Ofen noch warm ist; der Wind legt die Fahne um (LiveDetails)
	smoke.preprocess = 0.0
	smoke.emitting = false
	smoke.add_to_group("chimney_smoke")
	add_child(smoke)


# --- Rohbau -------------------------------------------------------------

func _build_shell() -> void:
	BuildKit.box_mm(self, Vector3(-HALF_X - 0.2, 0, -HALF_Z - 0.2), Vector3(HALF_X + 0.2, FLOOR_Y - 0.06, HALF_Z + 0.2), m_stone, true, "Foundation")
	BuildKit.box_mm(self, Vector3(-HALF_X + 0.1, FLOOR_Y - 0.08, -HALF_Z + 0.1), Vector3(HALF_X - 0.1, FLOOR_Y, HALF_Z - 0.1), m_floor, true, "Floor")

	var hz := HALF_Z - EXT_T * 0.5
	# Öffnungen: Vector4(mitte entlang der Wand, breite, unterkante, oberkante)
	var front := [Vector4(3.0, 1.0, 0.0, 2.1), Vector4(6.0, 1.3, 0.9, 2.0), Vector4(10.0, 1.0, 1.0, 1.9)]
	var back := [Vector4(2.5, 1.0, 1.0, 1.9), Vector4(10.5, 0.6, 1.5, 2.0), Vector4(6.5, 0.9, 0.0, 2.05)]  # + Tür Speis → Büro
	var west_door := 4.45   # Tür Wohnzimmer → Kinderzimmer bei z = -0.05 (Abstand vom Wandanfang z = -4.5)
	# Unsichtbare Kollision
	BuildKit.wall(self, Vector2(-HALF_X, HALF_Z), Vector2(HALF_X, HALF_Z), FLOOR_Y, WALL_H, EXT_T, null, front, "WallFront")
	BuildKit.wall(self, Vector2(-HALF_X, -HALF_Z), Vector2(HALF_X, -HALF_Z), FLOOR_Y, WALL_H, EXT_T, null, back, "WallBack")
	BuildKit.wall(self, Vector2(-HALF_X, -hz), Vector2(-HALF_X, hz), FLOOR_Y, WALL_H, EXT_T, null, [Vector4(west_door - (HALF_Z - hz), 0.9, 0.0, 2.05)], "WallWest")
	BuildKit.wall(self, Vector2(HALF_X, -hz), Vector2(HALF_X, hz), FLOOR_Y, WALL_H, EXT_T, null, [Vector4(2.0 + hz, 1.0, 1.0, 1.9)], "WallEast")

	# Außen: Rundholz-Stämme. Vorder-/Rückwand und Seiten um eine halbe Lage versetzt.
	var step := LOG_R * 1.85
	var low := FLOOR_Y - 0.02
	var to_world := func(ops: Array, y_off: float) -> Array:
		var r := []
		for o: Vector4 in ops:
			r.append(Vector4(o.x, o.y, o.z + y_off, o.w + y_off))
		return r
	BuildKit.log_wall(self, Vector2(-HALF_X, HALF_Z), Vector2(HALF_X, HALF_Z), low, WALL_TOP, LOG_R, 0.38, m_logs, to_world.call(front, FLOOR_Y))
	BuildKit.log_wall(self, Vector2(-HALF_X, -HALF_Z), Vector2(HALF_X, -HALF_Z), low, WALL_TOP, LOG_R, 0.38, m_logs, to_world.call(back, FLOOR_Y))
	BuildKit.log_wall(self, Vector2(-HALF_X, -HALF_Z), Vector2(-HALF_X, HALF_Z), low + step * 0.5, WALL_TOP, LOG_R, 0.38, m_logs,
			to_world.call([Vector4(west_door, 0.9, 0.0, 2.05)], FLOOR_Y))
	BuildKit.log_wall(self, Vector2(HALF_X, -HALF_Z), Vector2(HALF_X, HALF_Z), low + step * 0.5, WALL_TOP, LOG_R, 0.38, m_logs,
			to_world.call([Vector4(2.0 + HALF_Z, 1.0, 1.0, 1.9)], FLOOR_Y))

	# Innen: Bretterverkleidung der Außenwände (Öffnungen auf die verschobenen Startpunkte umgerechnet)
	var ix := HALF_X - CLAD
	var iz := HALF_Z - CLAD
	var shift := HALF_X - ix
	var front_in := []
	for o: Vector4 in front:
		front_in.append(Vector4(o.x - shift, o.y, o.z, o.w))
	var back_in := []
	for o: Vector4 in back:
		back_in.append(Vector4(o.x - shift, o.y, o.z, o.w))
	BuildKit.wall(self, Vector2(-ix, iz), Vector2(ix, iz), FLOOR_Y, WALL_H, 0.03, m_wall, front_in, "CladFront")
	BuildKit.wall(self, Vector2(-ix, -iz), Vector2(ix, -iz), FLOOR_Y, WALL_H, 0.03, m_wall, back_in, "CladBack")
	BuildKit.wall(self, Vector2(-ix, -iz), Vector2(-ix, iz), FLOOR_Y, WALL_H, 0.03, m_wall, [Vector4(west_door - (HALF_Z - iz), 0.9, 0.0, 2.05)], "CladWest")
	BuildKit.wall(self, Vector2(ix, -iz), Vector2(ix, iz), FLOOR_Y, WALL_H, 0.03, m_wall, [Vector4(2.0 + iz, 1.0, 1.0, 1.9)], "CladEast")

	# Innenwände
	var px := HALF_X - EXT_T * 0.5
	var pz := HALF_Z - EXT_T * 0.5
	BuildKit.wall(self, Vector2(-px, -1.0), Vector2(px, -1.0), FLOOR_Y, WALL_H, INT_T, m_wall,
			[Vector4(-2.5 + px, 0.9, 0.0, 2.05), Vector4(0.5 + px, 0.9, 0.0, 2.05), Vector4(4.0 + px, 0.9, 0.0, 2.05)], "WallInnerHall")
	BuildKit.wall(self, Vector2(-1.0, -pz), Vector2(-1.0, -1.075), FLOOR_Y, WALL_H, INT_T, m_wall, [], "WallBedStorage")
	BuildKit.wall(self, Vector2(2.0, -pz), Vector2(2.0, -1.075), FLOOR_Y, WALL_H, INT_T, m_wall, [], "WallStorageTech")
	BuildKit.wall(self, Vector2(2.0, -0.925), Vector2(2.0, pz), FLOOR_Y, WALL_H, INT_T, m_wall,
			[Vector4(1.5 + 0.925, 1.0, 0.0, 2.05)], "WallLivingWorkshop")
	# Türzargen der Innentüren
	for x: float in [-2.5, 0.5, 4.0]:
		_door_trim(Vector3(x, FLOOR_Y, -1.0), 0.0, 0.9, 2.05, INT_T)
	_door_trim(Vector3(2.0, FLOOR_Y, 1.5), 90.0, 1.0, 2.05, INT_T)
	# Türen zu den Anbauten (Büro hinter der Speis, Kinderzimmer neben dem Kamin)
	_door_trim(Vector3(0.5, FLOOR_Y, -HALF_Z), 0.0, 0.9, 2.05, 0.36)
	_door_trim(Vector3(-HALF_X, FLOOR_Y, -0.05), 90.0, 0.9, 2.05, 0.36)

	# Decke und Balken – mit Loch für die Dachbodenluke in der Werkstatt; die Decke ist zugleich der Dachboden-Boden
	var ceil_mat := BuildKit.tex_mat("planks_h", 1.2, Color(0.62, 0.58, 0.55))
	var hole := AtticHatch.HOLE
	var pieces := [
		[Vector3(-HALF_X, WALL_TOP, -HALF_Z), Vector3(hole.position.x, WALL_TOP + 0.1, HALF_Z)],
		[Vector3(hole.end.x, WALL_TOP, -HALF_Z), Vector3(HALF_X, WALL_TOP + 0.1, HALF_Z)],
		[Vector3(hole.position.x, WALL_TOP, -HALF_Z), Vector3(hole.end.x, WALL_TOP + 0.1, hole.position.y)],
		[Vector3(hole.position.x, WALL_TOP, hole.end.y), Vector3(hole.end.x, WALL_TOP + 0.1, HALF_Z)]]
	for i in pieces.size():
		BuildKit.box_mm(self, pieces[i][0], pieces[i][1], ceil_mat, true, "Ceiling" if i == 0 else "Ceiling_%d" % i)
	for x: float in [-4.6, -2.2, 0.2, 2.6, 4.9]:
		BuildKit.box(self, Vector3(0.22, 0.24, HALF_Z * 2.0 - 0.3), Vector3(x, WALL_TOP - 0.12, 0), m_beam, false)
	# Fußleisten
	var skirting := BuildKit.tex_mat("planks_h", 1.0, Color(0.5, 0.45, 0.42))
	# Nordwand nur bis zum Bad: dort steht die Vertäfelung genau so weit vor (Christian 14.12.: Flächen flackerten ineinander)
	BuildKit.box_mm(self, Vector3(-ix, FLOOR_Y, -iz + 0.015), Vector3(2.0 + INT_T * 0.5, FLOOR_Y + 0.1, -iz + 0.04), skirting, false)
	BuildKit.box_mm(self, Vector3(-ix + 0.015, FLOOR_Y, -iz), Vector3(-ix + 0.04, FLOOR_Y + 0.1, iz), skirting, false)


## Röhrenmonitor (Christians Modell) auf dem Tisch: pos = Mitte der Unterkante, yaw = Blickrichtung des Bildes
## (0 = +z), depth = Tiefe in m. Gibt Mitte und Größe der Bildfläche zurück (für MonitorStation).
static func crt_monitor(parent: Node3D, n: String, pos: Vector3, yaw: float, depth: float) -> Dictionary:
	var holder := Node3D.new()
	holder.name = n
	holder.position = pos
	holder.rotation_degrees.y = yaw
	parent.add_child(holder)
	VehicleModel.build(holder, "crt_monitor", false)
	var c := VehicleModel.cfg("crt_monitor")
	var s := depth / float(c.get("length", 0.45))   # Datei-Einheiten -> Meter bei dieser Tiefe
	var sc := VehicleModel.size("crt_monitor").z / 1.988 * s
	var scr: Array = c.get("screen", [0.0, 1.1, 0.995, 1.3, 1.1])   # x, y über Unterkante, z vor Mitte, Breite, Höhe
	var local := Vector3(float(scr[0]) * sc, float(scr[1]) * sc, float(scr[2]) * sc + 0.002)
	holder.scale = Vector3.ONE * s
	# Christian 14.12.: Bildröhre flach gemacht (tools/flatten_screen.py), Front leicht nach hinten geneigt → Bild genauso neigen
	return {"center": pos + Basis(Vector3.UP, deg_to_rad(yaw)) * local, "size": Vector2(float(scr[3]), float(scr[4])) * sc,
		"tilt": float(c.get("screen_tilt", 0.0))}


## Radio und Analysegerät: auf einem alten Tisch in der Werkstatt an der Nordwand
## (zwischen Wohnzimmertür und Badtür), weg vom Überwachungsmonitor.
func _build_radio_corner(y: float) -> void:
	var wz := -1.0 + INT_T * 0.5
	var x0 := 2.0 + INT_T * 0.5 + 0.03
	var x1 := 3.42
	var zf := wz + 0.66
	BuildKit.box_mm(self, Vector3(x0, y + 0.72, wz + 0.005), Vector3(x1, y + 0.76, zf), m_table, true, "RadioTable")
	for lx: float in [x0 + 0.05, x1 - 0.05]:
		for lz: float in [wz + 0.05, zf - 0.05]:
			BuildKit.box(self, Vector3(0.05, 0.72, 0.05), Vector3(lx, y + 0.36, lz), m_wood_dark, false)
	BuildKit.box_mm(self, Vector3(x0 + 0.05, y + 0.15, wz + 0.03), Vector3(x1 - 0.05, y + 0.18, zf - 0.03), m_wood_dark, false)
	# Umzugskarton mit Sachen aus der alten Arbeit (W-17) unten im Funktisch
	var box := MovingBox.new()
	box.name = "MovingBox"
	box.position = Vector3(x0 + 0.75, y + 0.18, wz + 0.33)
	add_child(box)
	# Radio steht hinten links, Vorderseite zum Raum (+z); alles Weitere relativ zum Radio
	var radio_node := Radio.new()
	radio_node.name = "Radio"
	radio_node.position = Vector3(x0 + 0.25, y + 0.76, wz + 0.2)
	radio_node.rotation_degrees.y = 90.0
	add_child(radio_node)
	# Christians Modell (10.12.): Front der Datei = +z, Vorderseite des Radio-Knotens = lokal -x → -90° drehen
	var radio_model := VehicleModel.build(radio_node, "radio", false)
	radio_model.name = "RadioModel"
	radio_model.rotation_degrees.y = -90.0
	radio_model.position = Vector3(-0.02, 0, 0)
	BuildKit.cylinder(radio_node, 0.005, 0.35, Vector3(0.125, 0.34, 0.065), m_iron, false, Vector3(15, 0, -20), -1.0, 4)
	# Große Tankanzeige für den Generator im Schuppen, über dem Funktisch
	var gauge := FuelGauge.new()
	gauge.name = "FuelGauge"
	gauge.position = Vector3(2.8, y + 1.6, wz + 0.002)
	add_child(gauge)
	# ein paar Werkstattsachen: Lötkolben, Kabelrolle, Notizblock
	BuildKit.cylinder(self, 0.06, 0.05, Vector3(x1 - 0.35, y + 0.785, zf - 0.14), BuildKit.color_mat(Color(0.15, 0.15, 0.15)), false, Vector3.ZERO, -1.0, 10)
	BuildKit.box(self, Vector3(0.15, 0.01, 0.2), Vector3(x0 + 0.62, y + 0.765, zf - 0.13), BuildKit.color_mat(Color(0.9, 0.88, 0.8)), false, Vector3(0, 12, 0))


const FRONT_DOOR_W := 1.0

## Linke Kante der Haustür-Öffnung (Angel). Tür, Zarge und Schwelle rechnen alle von hier.
static func front_door_x() -> float:
	return -3.5


func _door_trim(pos: Vector3, rot_y: float, w: float, h: float, wall_t: float) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = rot_y
	add_child(n)
	var d := wall_t + 0.04
	# Zarge ragt 1 cm in die Öffnung, damit ihre Innenfläche nicht genau auf der Wandfläche liegt (Flimmern)
	BuildKit.box(n, Vector3(0.08, h + 0.08, d), Vector3(-w * 0.5 - 0.03, h * 0.5 + 0.04, 0), m_wood_dark, false)
	BuildKit.box(n, Vector3(0.08, h + 0.08, d), Vector3(w * 0.5 + 0.03, h * 0.5 + 0.04, 0), m_wood_dark, false)
	BuildKit.box(n, Vector3(w + 0.16, 0.1, d), Vector3(0, h + 0.04, 0), m_wood_dark, false)


func _build_roof() -> void:
	var shingles := BuildKit.tex_mat("shingles", 1.3)
	var overhang := 0.7
	var slope := ROOF_RISE / HALF_Z
	var angle := rad_to_deg(atan(slope))
	var run := HALF_Z + overhang
	var length := run / cos(atan(slope))
	var center_z := run * 0.5
	var center_y := WALL_TOP + ROOF_RISE - center_z * slope + 0.25
	var roof_len := HALF_X * 2.0 + overhang * 2.0
	for side: float in [1.0, -1.0]:
		# fest: unter dem Dach liegt der Dachboden
		BuildKit.box(self, Vector3(roof_len, 0.2, length), Vector3(0, center_y, center_z * side), shingles, true, Vector3(angle * side, 0, 0))
		# Traufbrett
		var eave_y := WALL_TOP + ROOF_RISE - run * slope + 0.18
		BuildKit.box(self, Vector3(roof_len + 0.05, 0.22, 0.06), Vector3(0, eave_y, run * side), m_wood_dark, false, Vector3(angle * side, 0, 0))
		# Ortgangbretter an den Giebelseiten
		for x: float in [-roof_len * 0.5, roof_len * 0.5]:
			BuildKit.box(self, Vector3(0.06, 0.28, length), Vector3(x, center_y - 0.04, center_z * side), m_wood_dark, false, Vector3(angle * side, 0, 0))
	# Innen (Dachboden): Bretterschalung unter den Schindeln, dazu ein paar Sparren
	var lining := BuildKit.tex_mat("planks_h", 1.4, Color(0.55, 0.48, 0.42))
	var in_len := HALF_Z / cos(atan(slope))
	for side: float in [1.0, -1.0]:
		var ly := WALL_TOP + ROOF_RISE * 0.5 + 0.25 - 0.13
		BuildKit.box(self, Vector3(HALF_X * 2.0 - 0.3, 0.03, in_len), Vector3(0, ly, HALF_Z * 0.5 * side), lining, false, Vector3(angle * side, 0, 0))
		for rx: float in [-4.6, -2.2, 0.2, 2.6, 4.9]:
			BuildKit.box(self, Vector3(0.1, 0.12, in_len), Vector3(rx, ly - 0.07, HALF_Z * 0.5 * side), m_beam, false, Vector3(angle * side, 0, 0))
	# Firstbalken als Stamm
	BuildKit.cylinder(self, 0.16, roof_len + 0.1, Vector3(0, WALL_TOP + ROOF_RISE + 0.32, 0), m_logs, false, Vector3(0, 0, 90), -1.0, 8)
	# Giebel aus kürzer werdenden Stämmen, dahinter eine Bretterfüllung – mit je einem Dachbodenfenster (West/Ost)
	var win_lo := WALL_TOP + ATTIC_WIN_SILL
	var win_hi := win_lo + ATTIC_WIN_H
	var win_half := ATTIC_WIN_W * 0.5
	for sx: float in [-HALF_X, HALF_X]:
		var y := WALL_TOP + LOG_R
		while y < WALL_TOP + ROOF_RISE:
			var half := HALF_Z * (1.0 - (y - WALL_TOP) / ROOF_RISE) + 0.15
			if y > win_lo - LOG_R * 0.6 and y < win_hi + LOG_R * 0.6:
				# Lage am Fenster unterbrechen
				for zs: float in [-1.0, 1.0]:
					var a := win_half + 0.02
					BuildKit.cylinder(self, LOG_R * 0.95, half - a, Vector3(sx, y, zs * (a + half) * 0.5), m_logs, false, Vector3(90, 0, 0), -1.0, 8)
			else:
				BuildKit.cylinder(self, LOG_R * 0.95, half * 2.0, Vector3(sx, y, 0), m_logs, false, Vector3(90, 0, 0), -1.0, 8)
			y += LOG_R * 1.85
		# Bretterfüllung in waagrechten Streifen, am Fenster ausgespart
		var px := sx - signf(sx) * 0.12
		var sy := 0.0
		while sy < ROOF_RISE - 0.05:
			var top := minf(sy + 0.1, ROOF_RISE)
			var hw := HALF_Z * (1.0 - top / ROOF_RISE)
			var y0 := WALL_TOP + sy
			var y1 := WALL_TOP + top
			if y1 > win_lo and y0 < win_hi:
				for zs: float in [-1.0, 1.0]:
					BuildKit.box_mm(self, Vector3(px - 0.025, y0, zs * win_half), Vector3(px + 0.025, y1, zs * hw), m_wall, false)
			else:
				BuildKit.box_mm(self, Vector3(px - 0.025, y0, -hw), Vector3(px + 0.025, y1, hw), m_wall, false)
			sy = top
		# fest, damit man auf dem Dachboden nicht hinausläuft
		BuildKit.collider_box(self, Vector3(0.12, ROOF_RISE, HALF_Z * 2.0), Vector3(sx - signf(sx) * 0.15, WALL_TOP + ROOF_RISE * 0.5, 0))
		var gw := CabinWindow.new()
		gw.name = "WindowAtticWest" if sx < 0.0 else "WindowAtticEast"
		gw.window_name = WINDOW_NAMES[gw.name]
		gw.width = ATTIC_WIN_W
		gw.height = ATTIC_WIN_H
		gw.wall_thickness = 0.34
		gw.position = Vector3(sx, win_lo, 0.0)
		gw.rotation_degrees.y = -90.0 if sx < 0.0 else 90.0
		add_child(gw)
		# Dachfenster sind kein Zugang für die Kreatur von unten (der Dachboden-Weg läuft über ThreatDirector "attic")
		gw.remove_from_group("entry_point")
		gw.add_to_group("attic_window")
	# Schornstein mit Abdeckplatte
	var cx0 := -HALF_X - 0.85
	var cx1 := -HALF_X - 0.15
	BuildKit.box_mm(self, Vector3(cx0, 0, 1.15), Vector3(cx1, WALL_TOP + ROOF_RISE + 1.0, 2.35), m_stone, true, "Chimney")
	BuildKit.box_mm(self, Vector3(cx0 - 0.08, WALL_TOP + ROOF_RISE + 1.0, 1.07), Vector3(cx1 + 0.08, WALL_TOP + ROOF_RISE + 1.1, 2.43), m_stone_dark, false)
	BuildKit.box_mm(self, Vector3(cx0 + 0.15, WALL_TOP + ROOF_RISE + 1.1, 1.45), Vector3(cx1 - 0.15, WALL_TOP + ROOF_RISE + 1.12, 2.05), BuildKit.color_mat(Color(0.03, 0.03, 0.03)), false)


const PORCH_ROOF := Vector3(7.2, 0.12, 2.6)
const PORCH_ROOF_AT := Vector3(-2.2, WALL_TOP - 0.52, 5.85)

## Untere Vorderkante des Vordachs (Hütten-Raum): dort hängen Eiszapfen und tropft es
static func porch_edge() -> AABB:
	var a := atan(0.5 / 2.4)
	var y := PORCH_ROOF_AT.y - PORCH_ROOF.z * 0.5 * sin(a) - PORCH_ROOF.y * 0.5 * cos(a) + 0.015
	var z := PORCH_ROOF_AT.z + PORCH_ROOF.z * 0.5 * cos(a) - PORCH_ROOF.y * 0.5 * sin(a) - 0.01
	return AABB(Vector3(PORCH_ROOF_AT.x - PORCH_ROOF.x * 0.5, y, z), Vector3(PORCH_ROOF.x, 0, 0))


func _build_porch() -> void:
	# Gred (Etappe 5 Waldlerhaus): Granitplatten statt Holzdielen, darunter dunkle Fugen
	var deck := BuildKit.tex_mat("stone", 0.9, Color(1.15, 1.13, 1.1))
	var joint := BuildKit.tex_mat("stone_dark", 0.6, Color(0.55, 0.55, 0.55))
	var z0 := HALF_Z + 0.2
	BuildKit.box_mm(self, Vector3(-5.6, FLOOR_Y - 0.08, z0), Vector3(1.2, FLOOR_Y, 6.6), joint, true, "PorchDeck")
	WaldlerHouse.gred(self, -5.6, 1.2, z0, 6.6)
	# Türschwelle (Christian 28.11.): Eichenbalken füllt die Lücke zwischen Dielen (bis z 4,4) und Gred (ab z 4,7)
	var sill_mat: Material = m_floor
	# 18.12.: bis unter beide Türpfosten (vorher 2 cm zu kurz gedacht – neben dem rechten Pfosten sah man durch ein Loch aufs Fundament)
	# 20.12.: DAS war der Grund, warum das Loch nie wegging: Die Tür hängt bei x −3,5 und geht nach RECHTS auf – die Öffnung
	# reicht von −3,5 bis −2,5. Die Schwelle lag aber um −3,5 herum (−4,24 … −2,76): rechts blieben 26 cm offen.
	# Jetzt aus der Türlage gerechnet, 14 cm unter beide Pfosten.
	var door_x0 := front_door_x()
	BuildKit.box_mm(self, Vector3(door_x0 - 0.14, FLOOR_Y - 0.12, HALF_Z - 0.14), Vector3(door_x0 + FRONT_DOOR_W + 0.14, FLOOR_Y, z0 + 0.02), sill_mat, true, "DoorSill")
	BuildKit.box_mm(self, Vector3(-5.6, 0, z0), Vector3(1.2, FLOOR_Y - 0.08, 6.5), m_stone, true)
	# Treppe: sichtbare Stufen, darunter eine unsichtbare Rampe zum Hochlaufen
	BuildKit.box_mm(self, Vector3(-4.0, 0, 6.6), Vector3(-2.0, 0.3, 7.05), deck, false)
	BuildKit.box_mm(self, Vector3(-4.0, 0, 7.05), Vector3(-2.0, 0.15, 7.5), deck, false)
	var ramp_len := sqrt(1.3 * 1.3 + FLOOR_Y * FLOOR_Y)
	var ramp_angle := rad_to_deg(atan(FLOOR_Y / 1.3))
	BuildKit.collider_box(self, Vector3(2.0, 0.1, ramp_len), Vector3(-3.0, FLOOR_Y * 0.5 - 0.05, 7.25), Vector3(ramp_angle, 0, 0))
	# Pfosten aus Rundholz, Geländer
	var post_top := WALL_TOP - 0.62
	for x: float in [-5.4, -4.15, -1.85, 1.0]:
		BuildKit.cylinder(self, 0.1, post_top - FLOOR_Y, Vector3(x, (FLOOR_Y + post_top) * 0.5, 6.4), m_logs, true, Vector3.ZERO, 0.09, 8)
	for span: Vector2 in [Vector2(-5.4, -4.15), Vector2(-1.85, 1.0)]:
		var mid := (span.x + span.y) * 0.5
		var len := span.y - span.x
		BuildKit.cylinder(self, 0.05, len, Vector3(mid, FLOOR_Y + 0.9, 6.4), m_logs, false, Vector3(0, 0, 90), -1.0, 6)
		BuildKit.collider_box(self, Vector3(len, 0.9, 0.1), Vector3(mid, FLOOR_Y + 0.45, 6.4))
		var n := int(len / 0.35)
		for i in n:
			BuildKit.box(self, Vector3(0.05, 0.85, 0.05), Vector3(span.x + 0.2 + i * (len - 0.4) / maxf(n - 1, 1), FLOOR_Y + 0.45, 6.4), m_wood, false)
	var roof_angle := rad_to_deg(atan(0.5 / 2.4))
	BuildKit.box(self, PORCH_ROOF, PORCH_ROOF_AT, BuildKit.tex_mat("shingles", 1.3), true, Vector3(roof_angle, 0, 0), "PorchRoof")   # Christian 17.12.: fest (man sprang hinein)
	BuildKit.box(self, Vector3(7.0, 0.16, 0.16), Vector3(-2.2, post_top + 0.02, 6.4), m_beam, false)
	# Sitzbank an der Hauswand
	_porch_bench()
	WaldlerHouse.door_signs(self)
	# Feuerholz auf der Veranda – Christians Holzstapel-Modell (15.12., vorher Zylinder), Stirnseite zum Hof
	var porch_wood := Node3D.new()
	porch_wood.name = "PorchWoodStack"
	porch_wood.position = Vector3(-5.3, FLOOR_Y, 5.6)
	porch_wood.rotation_degrees.y = 90.0
	porch_wood.scale = Vector3.ONE * 0.7
	add_child(porch_wood)
	VehicleModel.build(porch_wood, "woodstack", false)
	BuildKit.collider_box(self, Vector3(0.9, 0.8, 1.4), Vector3(-5.3, FLOOR_Y + 0.4, 5.5))


## Gartenbank auf der Veranda als eigener Knoten (nachts kann sie woanders stehen).
func _porch_bench() -> void:
	var bench := Node3D.new()
	bench.name = "PorchBench"
	add_child(bench)
	# Sitzfläche aus Latten, vier kräftige Beine mit Querstreben, Rückenlehne und Armlehnen
	var bz0 := 4.8
	var bz1 := 5.22
	for i in 4:
		var z := bz0 + 0.02 + i * 0.1
		BuildKit.box_mm(bench, Vector3(-1.5, FLOOR_Y + 0.42, z), Vector3(0.6, FLOOR_Y + 0.465, z + 0.085), m_wood, false)
	BuildKit.collider_box(bench, Vector3(2.1, 0.47, 0.42), Vector3(-0.45, FLOOR_Y + 0.235, (bz0 + bz1) * 0.5))
	# Hinsetzen: Blick vom Haus weg in den Garten (wandert mit, wenn die Bank nachts versetzt wird)
	var seat := Seat.new()
	seat.name = "Seat"
	seat.label = "Bank"
	seat.spot = Vector3(-0.45, FLOOR_Y, bz1 + 0.12)
	seat.facing = Vector3(0, 0, 1)
	seat.eye = 1.12
	seat.area_size = Vector3(2.0, 0.5, 0.45)
	seat.area_offset = Vector3(-0.45, FLOOR_Y + 0.5, (bz0 + bz1) * 0.5)
	bench.add_child(seat)
	for x: float in [-1.42, 0.52]:
		for z: float in [bz0 + 0.04, bz1 - 0.04]:
			BuildKit.box_mm(bench, Vector3(x - 0.04, FLOOR_Y, z - 0.04), Vector3(x + 0.04, FLOOR_Y + 0.42, z + 0.04), m_wood_dark, false)
		BuildKit.box_mm(bench, Vector3(x - 0.03, FLOOR_Y + 0.12, bz0), Vector3(x + 0.03, FLOOR_Y + 0.17, bz1), m_wood_dark, false)
		# Armlehne mit Stütze vorn
		BuildKit.box_mm(bench, Vector3(x - 0.04, FLOOR_Y + 0.465, bz1 - 0.08), Vector3(x + 0.04, FLOOR_Y + 0.68, bz1), m_wood_dark, false)
		BuildKit.box_mm(bench, Vector3(x - 0.05, FLOOR_Y + 0.68, bz0 - 0.04), Vector3(x + 0.05, FLOOR_Y + 0.72, bz1 + 0.02), m_wood, false)
	BuildKit.box_mm(bench, Vector3(-1.38, FLOOR_Y + 0.12, (bz0 + bz1) * 0.5 - 0.025), Vector3(0.48, FLOOR_Y + 0.16, (bz0 + bz1) * 0.5 + 0.025), m_wood_dark, false)
	# Rückenlehne: zwei Pfosten, drei Latten
	for x: float in [-1.42, 0.52]:
		BuildKit.box_mm(bench, Vector3(x - 0.04, FLOOR_Y + 0.42, bz0 - 0.02), Vector3(x + 0.04, FLOOR_Y + 0.95, bz0 + 0.05), m_wood_dark, false)
	for k in 3:
		var y := FLOOR_Y + 0.56 + k * 0.13
		BuildKit.box_mm(bench, Vector3(-1.4, y, bz0 - 0.01), Vector3(0.5, y + 0.08, bz0 + 0.03), m_wood, false)


func _build_openings() -> void:
	front_door = Door.new()
	front_door.name = "FrontDoor"
	front_door.door_name = "Haustür"
	front_door.width = FRONT_DOOR_W
	front_door.height = 2.08
	front_door.thickness = 0.07
	front_door.lockable = true
	front_door.open_sign = 1.0
	front_door.position = Vector3(front_door_x(), FLOOR_Y, HALF_Z)
	add_child(front_door)
	front_door.make_entry()
	front_door.add_peephole()
	_door_trim(Vector3(front_door_x() + FRONT_DOOR_W * 0.5, FLOOR_Y, HALF_Z), 0.0, FRONT_DOOR_W, 2.1, 0.36)

	# Fenster (GDD 18.2: zwei zerstörbare Fenster im Wohnbereich – Schaden folgt später)
	_window("WindowLiving", Vector3(0.0, FLOOR_Y + 0.9, HALF_Z), 0.0, 1.3, 1.1)
	_window("WindowWorkshopFront", Vector3(4.0, FLOOR_Y + 1.0, HALF_Z), 0.0, 1.0, 0.9)
	_window("WindowBedroom", Vector3(-3.5, FLOOR_Y + 1.0, -HALF_Z), 180.0, 1.0, 0.9)
	_window("WindowTechnical", Vector3(4.5, FLOOR_Y + 1.5, -HALF_Z), 180.0, 0.6, 0.5)
	_window("WindowWorkshopEast", Vector3(HALF_X, FLOOR_Y + 1.0, 2.0), 90.0, 1.0, 0.9)
	# Fensterläden außen
	_shutters(Vector3(0.0, FLOOR_Y + 0.9, HALF_Z + 0.2), 0.0, 1.3, 1.1)
	_shutters(Vector3(4.0, FLOOR_Y + 1.0, HALF_Z + 0.2), 0.0, 1.0, 0.9)
	_shutters(Vector3(-3.5, FLOOR_Y + 1.0, -HALF_Z - 0.2), 180.0, 1.0, 0.9)
	# Vorhänge innen
	_curtains(Vector3(0.0, FLOOR_Y + 2.15, HALF_Z - CLAD - 0.08), 0.0, 1.3, Look.photo_mat(BuildKit.tex_mat("fabric", 0.6, Color(1.5, 1.3, 0.95)), "fab_curtain", 0.6, Color(1.0, 0.92, 0.85)), "WindowLiving")
	_curtains(Vector3(-3.5, FLOOR_Y + 2.05, -HALF_Z + CLAD + 0.08), 180.0, 1.0, Look.photo_mat(BuildKit.tex_mat("fabric_red", 0.6), "fab_curtain", 0.6), "WindowBedroom")


func _window(node_name: String, pos: Vector3, rot_y: float, w: float, h: float) -> void:
	var win := CabinWindow.new()
	win.name = node_name
	win.window_name = WINDOW_NAMES.get(node_name, "Fenster")
	win.width = w
	win.height = h
	win.wall_thickness = 0.34
	win.position = pos
	win.rotation_degrees.y = rot_y
	add_child(win)


func _shutters(pos: Vector3, rot_y: float, w: float, h: float) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = rot_y
	add_child(n)
	var mat := BuildKit.tex_mat("planks_v", 0.6, Color(0.55, 0.6, 0.5))
	for side: float in [-1.0, 1.0]:
		var x := side * (w * 0.5 + w * 0.25 + 0.06)
		BuildKit.box(n, Vector3(w * 0.5, h + 0.1, 0.04), Vector3(x, h * 0.5, 0.0), mat, false, Vector3(0, side * 8.0, 0))
		BuildKit.box(n, Vector3(w * 0.45, 0.06, 0.02), Vector3(x, h * 0.25, 0.03), m_wood_dark, false)
		BuildKit.box(n, Vector3(w * 0.45, 0.06, 0.02), Vector3(x, h * 0.75, 0.03), m_wood_dark, false)


func _curtains(rod_pos: Vector3, rot_y: float, w: float, mat: Material, window_node: String = "") -> void:
	var n := CurtainDraft.new()
	n.name = "Curtain_" + window_node
	n.window_path = NodePath("../" + window_node)
	n.position = rod_pos
	n.rotation_degrees.y = rot_y
	add_child(n)
	BuildKit.cylinder(n, 0.015, w + 0.6, Vector3.ZERO, m_iron, false, Vector3(0, 0, 90), -1.0, 6)
	for side: float in [-1.0, 1.0]:
		for f in 3:
			var x := side * (w * 0.5 + 0.05 + f * 0.09)
			# Drehpunkt an der Stange, damit der Stoff unten ausschwingt
			var pivot := Node3D.new()
			pivot.position = Vector3(x, 0.0, -0.02 + (f % 2) * 0.03)
			n.add_child(pivot)
			BuildKit.box(pivot, Vector3(0.1, 1.4, 0.02), Vector3(0, -0.72, 0), mat, false)
			n.panels.append(pivot)
	# Stoff schwingt: Muster am Vorhang festmachen (sonst „schwimmt“ es beim Wehen)
	BuildKit.localize_materials(n)
	# Vorhang lässt sich zu Stoff zerreißen (Christian 12.12., house.json cloth_sources), danach ist das Fenster nackt
	var src := String({"WindowLiving": "curtain_living", "WindowBedroom": "curtain_bedroom"}.get(window_node, ""))
	if src != "":
		var spot := ClothSpot.new()
		spot.name = "CurtainCloth_" + window_node
		spot.source = src
		for side: float in [-1.0, 1.0]:
			spot.areas.append([Vector3(side * (w * 0.5 + 0.14), -0.72, 0.0), Vector3(0.3, 1.4, 0.12)])
		for pv in n.panels:
			spot.hide_nodes.append(pv)
		n.add_child(spot)


# --- Abnutzung: ausgetretene Laufwege, Flecken, Wasserränder, Ruß --------

static var _stain_tex: Texture2D

static func stain_texture() -> Texture2D:
	if _stain_tex:
		return _stain_tex
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new()
	nz.seed = 77
	nz.frequency = 0.045
	nz.fractal_octaves = 4
	for y in 128:
		for x in 128:
			var d := Vector2(x - 63.5, y - 63.5).length() / 64.0
			var n := nz.get_noise_2d(x, y) * 0.5 + 0.5
			var a := clampf((1.0 - d) * 1.6 - 0.35 + (n - 0.5) * 0.9, 0.0, 1.0)
			# dunklerer Rand wie bei eingetrockneten Flecken
			var rim := clampf(1.0 - absf(a - 0.25) * 5.0, 0.0, 1.0) * 0.35
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a * 0.55 + rim, 0.0, 1.0)))
	_stain_tex = ImageTexture.create_from_image(img)
	return _stain_tex


## Knarrende Dielen (Schleichen): etwas hellere, lose Bretter mit zwei Nagelköpfen – man lernt, sie zu meiden.
## Breite einer Diele im Foto-Hüttenboden (WoodFloor041: 16 Dielen je 2-m-Kachel)
const PLANK_W := 0.125


func _build_creaky_boards() -> void:
	var board := BuildKit.tex_mat("planks_h", 1.0, Color(0.78, 0.7, 0.6))
	var nail := BuildKit.color_mat(Color(0.2, 0.19, 0.18), 0.5)
	# Foto-Dielen (klarer Stil): die Dielen laufen in z-Richtung, 16 je 2 m → lose Bretter genauso ausrichten, auf eine
	# Diele einrasten und mit demselben Foto (nur heller) belegen – sonst liegt ein fremdes Brett quer darüber (Christian 26.11.)
	var photo := m_floor is StandardMaterial3D and (m_floor as StandardMaterial3D).normal_texture != null
	if photo:
		board = (m_floor as StandardMaterial3D).duplicate() as StandardMaterial3D
		(board as StandardMaterial3D).albedo_color = Color(1.25, 1.18, 1.1)
	var i := 0
	for b: Dictionary in Stealth.boards():
		var attic := bool(b.get("attic", false))
		var top := WALL_TOP + 0.1 if attic else FLOOR_Y
		var c := Vector3(float(b["x"]), top + 0.003, float(b["z"]))
		var size := Vector3(1.1, 0.006 if photo else 0.012, 0.15)
		var nail_off := [Vector3(-0.46, 0.006, 0.0), Vector3(0.46, 0.006, 0.0)]
		if photo and not attic:
			c.x = (floor(c.x / PLANK_W) + 0.5) * PLANK_W
			size = Vector3(PLANK_W - 0.004, 0.006, 1.1)
			nail_off = [Vector3(0, 0.005, -0.46), Vector3(0, 0.005, 0.46)]
		var bx := BuildKit.box(self, size, c, board if (photo and not attic) or not photo else BuildKit.tex_mat("planks_h", 1.0, Color(0.78, 0.7, 0.6)), false)
		bx.name = "CreakyBoard_%d" % i
		for o: Vector3 in nail_off:
			BuildKit.box(self, Vector3(0.02, 0.006, 0.02), c + o, nail, false)
		i += 1


func _stain(pos: Vector3, size: Vector3, col: Color, rot_deg: Vector3 = Vector3.ZERO, n: String = "") -> Decal:
	var d := Decal.new()
	if n != "":
		d.name = n
	d.texture_albedo = stain_texture()
	d.modulate = col
	d.size = size
	d.position = pos
	d.rotation_degrees = rot_deg
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.cull_mask = 1
	add_child(d)
	return d


func _build_wear() -> void:
	var y := FLOOR_Y
	_build_creaky_boards()
	var trail := Color(0.32, 0.26, 0.18, 0.55)
	# Laufweg von der Haustür in den Wohnraum und zur Küche (ausgetretenes Holz)
	_stain(Vector3(-3.5, y, 3.6), Vector3(1.1, 0.3, 1.6), trail)
	_stain(Vector3(-2.6, y, 2.6), Vector3(1.0, 0.3, 1.5), trail, Vector3(0, 35, 0))
	_stain(Vector3(-1.2, y, 1.9), Vector3(1.2, 0.3, 1.3), Color(0.32, 0.26, 0.18, 0.4), Vector3(0, 70, 0))
	# Schmutz an der Schwelle, Fußmatten-Rand
	_stain(Vector3(-3.5, y, 4.15), Vector3(1.3, 0.3, 0.6), Color(0.22, 0.18, 0.12, 0.7))
	# Ruß und Asche vor dem Kamin
	_stain(Vector3(-4.6, y, 1.75), Vector3(0.9, 0.3, 1.4), Color(0.08, 0.07, 0.06, 0.6))
	# Alte Wasserflecken auf dem Boden (Küche) und unter dem Werkbank-Fenster
	_stain(Vector3(-1.4, y, -0.15), Vector3(0.8, 0.3, 0.6), Color(0.3, 0.27, 0.2, 0.45), Vector3(0, 20, 0))
	_stain(Vector3(5.3, y, 2.0), Vector3(0.8, 0.3, 0.9), Color(0.28, 0.24, 0.17, 0.5))
	# Wasserränder an der Decke-Wand-Kante (undichtes Dach) und Schimmelschatten in einer Ecke
	_stain(Vector3(HALF_X - CLAD - 0.02, y + WALL_H - 0.35, -1.2), Vector3(0.3, 0.9, 1.3), Color(0.35, 0.3, 0.2, 0.45), Vector3(0, 0, 90))
	_stain(Vector3(-HALF_X + CLAD + 0.02, y + 0.35, -HALF_Z + CLAD + 0.4), Vector3(0.3, 0.8, 0.9), Color(0.18, 0.22, 0.15, 0.45), Vector3(0, 0, 90))


# --- Kamin --------------------------------------------------------------

func _build_fireplace() -> void:
	var y := FLOOR_Y
	# Kachelofen statt Steinkamin (Etappe 5 Waldlerhaus): Körper, Kacheln, Ofenbank, Ofenstange
	WaldlerHouse.kachelofen(self)
	var fire := Fireplace.new()
	fire.name = "Fireplace"
	fire.position = Vector3(-5.6, y + 0.12, 1.75)
	add_child(fire)
	# Holzkorb
	var basket := WoodBasket.new()
	basket.name = "WoodBasket"
	basket.position = Vector3(-5.35, y, 0.5)   # dicht an der Wand neben dem Kamin – der Weg zum Couchtisch bleibt frei
	add_child(basket)
	# Auf dem Ofengesims: Familienfoto (GDD 3.1), Krug, Kerzen
	var ledge: float = y + WaldlerHouse.OVEN_BODY_H + 0.1
	_photo(Vector3(-5.06, ledge, 2.3), 90.0, 0.16, 0.12).add_to_group("family_photo")
	VehicleModel.prop(self, "beer_mug", Vector3(-5.04, ledge, 1.2), 0.9)
	for z: float in [1.75, 1.9]:
		BuildKit.cylinder(self, 0.025, 0.12 + (z - 1.75), Vector3(-5.04, ledge + 0.06 + (z - 1.75) * 0.5, z), BuildKit.color_mat(Color(0.9, 0.86, 0.75)), false, Vector3.ZERO, -1.0, 12)
		WaxKit.runs(self, Vector3(-5.04, ledge, z), 0.025, 0.12 + (z - 1.75), BuildKit.color_mat(Color(0.9, 0.86, 0.75)), int(z * 100.0), 0.7)


# --- Licht --------------------------------------------------------------

func _build_lights() -> void:
	# Christian 24.12.: keine Leuchte mehr über der Couch, dafür die andere genau über dem Esstisch (Tischmitte -0,2 | 2,05).
	# Sie beleuchtet jetzt die ganze Stube (Stärke der alten Hauptleuchte), über der Couch bleiben die beiden Wandlaternen.
	var dining := _lamp(Vector3(-0.2, WALL_TOP, 2.05), 1.6, 8.5, true, "farm")
	var lantern_a := _lantern(Vector3(-HALF_X + CLAD + 0.02, FLOOR_Y + 1.85, 0.68), 90.0)
	var lantern_b := _lantern(Vector3(-HALF_X + CLAD + 0.02, FLOOR_Y + 1.85, 2.9), 90.0)
	var bedroom := _lamp(Vector3(-3.5, WALL_TOP, -2.75), 1.0, 5.5, true, "farm")
	var storage := _lamp(Vector3(0.5, WALL_TOP, -2.75), 0.8, 4.0, false)
	var tech := _lamp(Vector3(4.0, WALL_TOP, -2.75), 1.0, 5.0, true)
	var workshop := _lamp(Vector3(4.0, WALL_TOP, 1.75), 1.3, 6.5, true)
	var porch := Lamp.new()
	porch.style = "lantern"
	porch.energy = 1.5
	porch.light_range = 9.0
	porch.position = Vector3(-4.0, FLOOR_Y + 2.0, HALF_Z + 0.2)
	add_child(porch)

	var inside_front := HALF_Z - CLAD - 0.03
	var hall_back := -1.0 - INT_T * 0.5 - 0.012
	_switch("living", "Licht Wohnzimmer", Vector3(-3.8, FLOOR_Y + 1.25, inside_front), 180.0, [dining, lantern_a, lantern_b])
	_switch("porch", "Licht Gred", Vector3(-4.05, FLOOR_Y + 1.25, inside_front), 180.0, [porch])
	_switch("bedroom", "Licht Schlafzimmer", Vector3(-1.75, FLOOR_Y + 1.25, hall_back), 180.0, [bedroom])
	_switch("storage", "Licht Vorratsraum", Vector3(1.3, FLOOR_Y + 1.25, hall_back), 180.0, [storage])
	_switch("tech", "Licht Bad", Vector3(4.75, FLOOR_Y + 1.25, hall_back), 180.0, [tech])
	# auf der Nordseite des Türstocks – südlich steht das Bretterregal davor (Christian 25.11.)
	_switch("workshop", "Licht Werkstatt", Vector3(2.0 + INT_T * 0.5 + 0.012, FLOOR_Y + 1.25, 0.65), 90.0, [workshop])


func _lamp(pos: Vector3, energy: float, light_range: float, shadow: bool, lamp_style: String = "ceiling") -> Lamp:
	var lamp := Lamp.new()
	lamp.style = lamp_style
	lamp.position = pos
	lamp.energy = energy
	lamp.light_range = light_range
	lamp.casts_shadow = shadow
	add_child(lamp)
	return lamp


func _lantern(pos: Vector3, rot_y: float) -> Lamp:
	var lamp := Lamp.new()
	lamp.style = "lantern"
	lamp.energy = 0.7
	lamp.light_range = 4.5
	lamp.casts_shadow = false
	lamp.position = pos
	lamp.rotation_degrees.y = rot_y
	add_child(lamp)
	return lamp


func _switch(key: String, label: String, pos: Vector3, rot_y: float, lamps: Array) -> void:
	var sw := LightSwitch.new()
	sw.name = "Switch_" + key
	sw.room_name = label
	for l: Lamp in lamps:
		sw.lamps.append(l)
	sw.position = pos
	sw.rotation_degrees.y = rot_y
	add_child(sw)
	switches[key] = sw


# --- Wohnzimmer ---------------------------------------------------------

## Fleckerlteppich (Christian 14.12.: „Teppich im Wohnzimmer schöner“): gewebter Flickenteppich wie in alten Waldlerhäusern,
## Querstreifen aus Stoffresten (Textur tools/rug_texture.py), leicht gewölbte Kanten, Fransen an den Enden. Kette läuft in z.
func _fleckerl_rug(a: Vector3, b: Vector3) -> void:
	var rug := Node3D.new()
	rug.name = "Rug"
	add_child(rug)
	var size := Vector3(b.x - a.x, 0.012, b.z - a.z)
	rug.position = Vector3((a.x + b.x) * 0.5, a.y, (a.z + b.z) * 0.5)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/house/rug_fleckerl_color.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://assets/textures/house/rug_fleckerl_normal.jpg")
	m.normal_scale = 0.8
	m.albedo_color = Color(0.78, 0.74, 0.7)   # alt und ausgeblichen, nicht zu bunt
	m.roughness = 1.0
	m.texture_filter = Look.tex_filter()
	var top := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	top.mesh = bm
	top.material_override = m
	top.position.y = size.y * 0.5
	rug.add_child(top)
	# Kanten: eingeschlagener Rand, etwas dicker
	var edge := BuildKit.color_mat(Color(0.32, 0.1, 0.08), 0.95)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(rug, Vector3(0.03, 0.016, size.z), Vector3(sx * (size.x * 0.5 - 0.012), 0.008, 0), edge, false)
	# Fransen an beiden Enden (Kettfäden, leicht ungleich)
	var fringe := BuildKit.color_mat(Color(0.62, 0.57, 0.48), 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1903
	var tassels := MultiMesh.new()
	tassels.transform_format = MultiMesh.TRANSFORM_3D
	var tm := BoxMesh.new()
	tm.size = Vector3(0.012, 0.004, 1.0)
	tassels.mesh = tm
	var n := int(size.x / 0.04)
	tassels.instance_count = n * 2
	var k := 0
	for sz: float in [-1.0, 1.0]:
		for i in n:
			var len := rng.randf_range(0.05, 0.08)
			var x := -size.x * 0.5 + 0.02 + i * (size.x - 0.04) / maxf(n - 1, 1)
			var basis := Basis(Vector3.UP, rng.randf_range(-0.18, 0.18)).scaled_local(Vector3(1, 1, len))
			tassels.set_instance_transform(k, Transform3D(basis, Vector3(x, 0.002, sz * (size.z * 0.5 + len * 0.5 - 0.005))))
			k += 1
	var tmi := MultiMeshInstance3D.new()
	tmi.multimesh = tassels
	tmi.material_override = fringe
	rug.add_child(tmi)


func _build_living_room() -> void:
	var y := FLOOR_Y
	_fleckerl_rug(Vector3(-4.6, y, 0.6), Vector3(-2.4, y, 2.9))
	_sofa(Vector3(-2.5, y, 1.75), 90.0)
	var couch := Couch.new()
	couch.name = "Couch"
	add_child(couch)
	# näher zur Haustür (Christian 25.11.): zwischen Stuhl und Kachelofen/Ofenbank passt man jetzt durch;
	# weiter nach Osten geht nicht – sonst schlägt die offene Haustür an den Stuhl
	_rocking_chair(Vector3(-4.05, y, 3.45), 140.0)
	# Versteck direkt hinter dem Schaukelstuhl (Christian 24.11.): geduckt in der Ecke, Blick über die Lehne
	var behind := HideSpot.new()
	behind.name = "HideBehindChair"
	behind.style = "open"
	behind.label = "Hinter dem Schaukelstuhl"
	behind.position = Vector3(-4.53, y, 4.0)
	behind.rotation_degrees.y = 140.0
	behind.eye = 0.82
	behind.crouch_drop = 0.2
	behind.move = Vector2(0.22, 0.06)
	behind.exit_dir = Vector3(1, 0, 0.36)   # nach Nordwesten hinaus, zwischen Ofenbank und Schaukelstuhl
	behind.exit_dist = 0.3
	behind.area_size = Vector3(0.9, 1.0, 0.6)
	behind.area_center = Vector3(0, 0.5, 0)
	add_child(behind)
	# Couchtisch mit Becher und Buch
	# schmal genug, dass man zwischen Tisch und Couch und zwischen Tisch und Kamin/Holzkorb durchgehen kann
	BuildKit.box_mm(self, Vector3(-4.15, y + 0.38, 1.3), Vector3(-3.75, y + 0.44, 2.2), m_table, true, "CoffeeTable")
	for p: Vector2 in [Vector2(-4.09, 1.36), Vector2(-3.81, 1.36), Vector2(-4.09, 2.14), Vector2(-3.81, 2.14)]:
		BuildKit.box_mm(self, Vector3(p.x - 0.03, y, p.y - 0.03), Vector3(p.x + 0.03, y + 0.38, p.y + 0.03), m_wood_dark, false)
	# (Becher und Buch gehören zu InsideChanges – sie wandern nachts)
	# Bücherregal
	_shelf(Vector3(-5.7, y, -0.92), Vector3(-4.4, y + 1.9, -0.55), 4, true)
	# Esstisch – kleiner Tisch für zwei, gegenüber gedeckt (GDD 3.1). Steht vom Fenster weg, damit man hinaussehen kann.
	_table(Vector3(-0.55, y, 1.5), Vector3(0.15, y + 0.76, 2.6))
	for p: Vector3 in [Vector3(-0.2, 0, 1.75), Vector3(-0.2, 0, 2.35)]:
		VehicleModel.prop(self, "plate", Vector3(p.x, y + 0.765, p.z), p.z)
		BuildKit.box(self, Vector3(0.015, 0.005, 0.16), Vector3(p.x + 0.17, y + 0.773, p.z), m_iron, false)
	for gz: float in [1.6, 2.5]:
		VehicleModel.prop(self, "water_glass", Vector3(-0.42 if gz < 2.0 else 0.02, y + 0.76, gz))
	_chair(Vector3(-0.2, y, 1.15), 0.0)
	_chair(Vector3(-0.2, y, 2.95), 180.0)
	# Kinderzeichnung an der Wand
	var paper := BuildKit.color_mat(Color(0.92, 0.9, 0.84), 0.9)
	var dz := -1.0 + INT_T * 0.5 + 0.006
	BuildKit.box_mm(self, Vector3(-4.2, y + 1.35, dz), Vector3(-3.8, y + 1.65, dz + 0.004), paper, false)
	BuildKit.box_mm(self, Vector3(-4.15, y + 1.38, dz + 0.004), Vector3(-3.85, y + 1.43, dz + 0.006), BuildKit.color_mat(Color(0.2, 0.55, 0.2)), false)
	BuildKit.box_mm(self, Vector3(-4.08, y + 1.43, dz + 0.004), Vector3(-3.96, y + 1.56, dz + 0.006), BuildKit.color_mat(Color(0.8, 0.25, 0.2)), false)
	BuildKit.box_mm(self, Vector3(-3.94, y + 1.55, dz + 0.004), Vector3(-3.88, y + 1.61, dz + 0.007), BuildKit.color_mat(Color(0.95, 0.8, 0.1)), false)
	# Schreibtisch mit altem Röhrenmonitor und Radio – später die Überwachungsstation (GDD 7.5)
	BuildKit.box_mm(self, Vector3(1.2, y + 0.7, 3.0), Vector3(1.925, y + 0.76, 4.25), m_table, true, "Desk")
	BuildKit.box_mm(self, Vector3(1.25, y, 3.05), Vector3(1.9, y + 0.7, 3.45), m_wood_dark, true)
	BuildKit.box_mm(self, Vector3(1.85, y, 4.15), Vector3(1.9, y + 0.7, 4.2), m_wood_dark, false)
	# Christians Röhrenmonitor (11.12., vehicles.json crt_monitor), Bild nach -x zum Stuhl
	var crt := crt_monitor(self, "Monitor", Vector3(1.66, y + 0.76, 3.625), -90.0, 0.5)
	BuildKit.box_mm(self, Vector3(1.35, y + 0.76, 3.98), Vector3(1.7, y + 0.78, 4.2), BuildKit.color_mat(Color(0.2, 0.2, 0.2)), false)
	_chair(Vector3(0.85, y, 3.6), 90.0)
	var station := MonitorStation.new()
	station.name = "MonitorStation"
	station.screen_center = crt["center"]
	station.screen_size = crt["size"]
	station.screen_tilt = crt["tilt"]
	add_child(station)
	_build_radio_corner(y)
	WaldlerHouse.herrgottswinkel(self)
	# Wanduhr
	var clock := Node3D.new()
	clock.position = Vector3(-1.4, y + 2.1, HALF_Z - CLAD - 0.03)
	add_child(clock)
	BuildKit.cylinder(clock, 0.17, 0.04, Vector3.ZERO, m_wood_dark, false, Vector3(90, 0, 0), -1.0, 14)
	BuildKit.cylinder(clock, 0.14, 0.01, Vector3(0, 0, -0.022), BuildKit.color_mat(Color(0.88, 0.86, 0.8)), false, Vector3(90, 0, 0), -1.0, 14)
	BuildKit.box(clock, Vector3(0.012, 0.1, 0.005), Vector3(0.02, 0.04, -0.03), BuildKit.color_mat(Color(0.05, 0.05, 0.05)), false, Vector3(0, 0, -30))
	BuildKit.box(clock, Vector3(0.012, 0.07, 0.005), Vector3(-0.025, -0.01, -0.03), BuildKit.color_mat(Color(0.05, 0.05, 0.05)), false, Vector3(0, 0, 110))
	# Pflanzen in Tontöpfen
	_plant(Vector3(-6.5, y, -1.5), 1.0)   # im Kinderzimmer an der Hauswand
	_plant(Vector3(0.95, y, 4.1), 0.8)
	_plant(Vector3(-5.5, y, 4.0), 1.2)


func _build_kitchen() -> void:
	var y := FLOOR_Y
	var z0 := -1.0 + INT_T * 0.5
	var counter := BuildKit.tex_mat("planks_v", 0.7, Color(0.45, 0.42, 0.4))
	# Unterschrank und Arbeitsplatte mit Ausschnitt für das Becken (x sx0..sx1, z sz0..sz1)
	var sx0 := -1.735
	var sx1 := -1.165
	var sz0 := z0 + 0.115
	var sz1 := z0 + 0.525
	BuildKit.collider_box(self, Vector3(1.85, 0.92, 0.61), Vector3(-1.025, y + 0.46, z0 + 0.305))
	BuildKit.box_mm(self, Vector3(-1.95, y, z0 + 0.55), Vector3(-0.1, y + 0.86, z0 + 0.6), counter, false, "Counter")
	BuildKit.box_mm(self, Vector3(-1.95, y, z0), Vector3(sx0, y + 0.86, z0 + 0.55), counter, false)
	BuildKit.box_mm(self, Vector3(sx1, y, z0), Vector3(-0.1, y + 0.86, z0 + 0.55), counter, false)
	for b: Array in [[-1.98, sx0, z0, z0 + 0.63], [sx1, -0.07, z0, z0 + 0.63], [sx0, sx1, z0, sz0], [sx0, sx1, sz1, z0 + 0.63]]:
		BuildKit.box_mm(self, Vector3(b[0], y + 0.86, b[2]), Vector3(b[1], y + 0.92, b[3]), m_wood, false)
	for x: float in [-1.5, -1.0, -0.55]:
		BuildKit.box(self, Vector3(0.012, 0.6, 0.01), Vector3(x, y + 0.45, z0 + 0.605), BuildKit.color_mat(Color(0.12, 0.1, 0.08)), false)
	# eine durchgehende Deckfläche, sonst sieht man die Fugen der vier Stücke
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ty := y + 0.9206
	var fz := z0 + 0.6306
	for q: Array in [[-1.976, sx0, z0, fz], [sx1, -0.074, z0, fz], [sx0, sx1, z0, sz0], [sx0, sx1, sz1, fz]]:
		st.set_normal(Vector3.UP)
		for p: Vector3 in [Vector3(q[0], ty, q[2]), Vector3(q[1], ty, q[2]), Vector3(q[1], ty, q[3]), Vector3(q[0], ty, q[2]), Vector3(q[1], ty, q[3]), Vector3(q[0], ty, q[3])]:
			st.add_vertex(p)
	st.set_normal(Vector3.BACK)
	for p: Vector3 in [Vector3(-1.976, ty, fz), Vector3(-0.074, ty, fz), Vector3(-0.074, y + 0.861, fz), Vector3(-1.976, ty, fz), Vector3(-0.074, y + 0.861, fz), Vector3(-1.976, y + 0.861, fz)]:
		st.add_vertex(p)
	var cover := MeshInstance3D.new()
	cover.name = "WorktopCover"
	cover.mesh = st.commit()
	cover.material_override = m_wood
	add_child(cover)
	# Emaillebecken mit Messinghahn (Christian 29.12.)
	var basin := SinkBasin.new()
	basin.name = "KitchenSink"
	basin.position = Vector3(-1.45, y + 0.92, z0 + 0.32)
	add_child(basin)
	var tap := WaterSource.new()
	tap.name = "KitchenTap"
	tap.label = "Wasserhahn"
	tap.clean = true
	tap.contaminable = true
	tap.sound = "faucet"
	# der Hahn tropft leise vor sich hin
	if SoundBank.has_recording("drip"):
		var drip := AudioStreamPlayer3D.new()
		drip.name = "TapDrip"
		drip.stream = SoundBank.get_sound("drip")
		drip.position = Vector3(-1.45, y + 0.95, z0 + 0.2)
		drip.volume_db = -22.0
		drip.unit_size = 1.2
		drip.max_distance = 8.0
		drip.autoplay = true
		add_child(drip)
	tap.effect = basin
	tap.anchor = Vector3(-1.45, y + 0.8, z0 + 0.3)
	tap.collider_size = Vector3(0.6, 0.4, 0.45)
	add_child(tap)
	# Holzofen mit Rohr
	var iron_dark := BuildKit.tex_mat("metal", 0.4, Color(0.4, 0.38, 0.36), 0.5)
	BuildKit.box_mm(self, Vector3(1.0, y, z0 + 0.05), Vector3(1.75, y + 0.8, z0 + 0.6), iron_dark, true, "Stove")
	BuildKit.box_mm(self, Vector3(0.98, y + 0.8, z0 + 0.03), Vector3(1.77, y + 0.84, z0 + 0.62), iron_dark, false)
	BuildKit.box_mm(self, Vector3(1.1, y + 0.2, z0 + 0.6), Vector3(1.45, y + 0.5, z0 + 0.62), BuildKit.color_mat(Color(0.1, 0.09, 0.09), 0.4), false)
	for i in 2:
		BuildKit.cylinder(self, 0.11, 0.01, Vector3(1.2 + i * 0.35, y + 0.845, z0 + 0.32), BuildKit.color_mat(Color(0.08, 0.08, 0.08)), false, Vector3.ZERO, -1.0, 10)
	BuildKit.cylinder(self, 0.07, WALL_TOP - y - 0.84, Vector3(1.6, (y + 0.84 + WALL_TOP) * 0.5, z0 + 0.2), iron_dark, false, Vector3.ZERO, -1.0, 8)
	BuildKit.cylinder(self, 0.14, 0.12, Vector3(1.3, y + 0.9, z0 + 0.3), iron_dark, false, Vector3.ZERO, 0.12, 10)
	var stove := CookStove.new()
	stove.name = "CookStove"
	stove.anchor = Vector3(1.375, y + 0.84, z0 + 0.32)
	stove.door_center = Vector3(1.275, y + 0.35, z0 + 0.626)
	add_child(stove)
	# Hängende Stange mit Pfannen, Kräutern und Würsten (wie in einer Jagdhütte)
	var rack_y := WALL_TOP - 0.62
	BuildKit.cylinder(self, 0.02, 1.9, Vector3(-1.02, rack_y, z0 + 0.35), m_iron, false, Vector3(0, 0, 90), -1.0, 6)
	for x: float in [-1.85, -0.2]:
		BuildKit.box(self, Vector3(0.008, 0.62, 0.008), Vector3(x, rack_y + 0.31, z0 + 0.35), m_iron, false)
	var dark_meat := BuildKit.color_mat(Color(0.25, 0.1, 0.08), 0.7)
	var herb := BuildKit.color_mat(Color(0.3, 0.38, 0.18), 1.0)
	var pan := BuildKit.tex_mat("metal", 0.3, Color(0.5, 0.48, 0.46), 0.4)
	for i in 7:
		var x := -1.8 + i * 0.26
		BuildKit.box(self, Vector3(0.006, 0.12, 0.006), Vector3(x, rack_y - 0.06, z0 + 0.35), m_iron, false)
		match i % 3:
			0:
				BuildKit.cylinder(self, 0.035, 0.35, Vector3(x, rack_y - 0.3, z0 + 0.35), dark_meat, false, Vector3(0, 0, 4), 0.03, 6)
			1:
				BuildKit.cylinder(self, 0.06, 0.25, Vector3(x, rack_y - 0.25, z0 + 0.35), herb, false, Vector3(180, 0, 0), 0.015, 6)
			2:
				BuildKit.cylinder(self, 0.13, 0.025, Vector3(x, rack_y - 0.28, z0 + 0.36), pan, false, Vector3(90, 0, 0), -1.0, 10)
				BuildKit.box(self, Vector3(0.025, 0.18, 0.01), Vector3(x, rack_y - 0.09, z0 + 0.36), pan, false)


func _sofa(pos: Vector3, rot_y: float) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = rot_y
	add_child(n)
	var fabric := Look.photo_mat(BuildKit.tex_mat("fabric", 0.5), "fab_couch", 0.5)
	var leg := m_wood_dark
	# Lokale Achsen: Sitzfläche entlang x, Front zeigt nach -z
	BuildKit.box_mm(n, Vector3(-0.85, 0.1, -0.45), Vector3(0.85, 0.32, 0.45), fabric, true)
	for i in 3:
		BuildKit.box_mm(n, Vector3(-0.8 + i * 0.54, 0.32, -0.42), Vector3(-0.28 + i * 0.54, 0.46, 0.2), fabric, false)
	BuildKit.box_mm(n, Vector3(-0.85, 0.32, 0.18), Vector3(0.85, 0.9, 0.45), fabric, false)
	for x: float in [-0.92, 0.92]:
		BuildKit.box_mm(n, Vector3(x - 0.1, 0.1, -0.45), Vector3(x + 0.1, 0.55, 0.45), fabric, false)
		BuildKit.cylinder(n, 0.12, 0.9, Vector3(x, 0.58, 0.0), fabric, false, Vector3(90, 0, 0), -1.0, 8)
	for p: Vector2 in [Vector2(-0.95, -0.4), Vector2(0.95, -0.4), Vector2(-0.95, 0.4), Vector2(0.95, 0.4)]:
		BuildKit.box_mm(n, Vector3(p.x - 0.03, 0, p.y - 0.03), Vector3(p.x + 0.03, 0.1, p.y + 0.03), leg, false)
	# Kissen (Christian 10.12.: liegen jetzt richtig): stehen auf dem Sitzpolster (Oberkante 0,46) und lehnen
	# nach hinten an der Rückenlehne (Vorderseite z 0,18) – positive Drehung um x kippt die Oberkante nach hinten
	BuildKit.box(n, Vector3(0.38, 0.36, 0.12), Vector3(-0.55, 0.635, 0.085), BuildKit.tex_mat("blanket", 0.3), false, Vector3(14, 8, 0))
	BuildKit.box(n, Vector3(0.36, 0.34, 0.12), Vector3(0.58, 0.625, 0.085), BuildKit.tex_mat("fabric_red", 0.3), false, Vector3(14, -10, 3))
	# Wolldecke über der Lehne: liegt oben auf und hängt vorn und hinten ein Stück herunter
	var plaid := Look.photo_mat(BuildKit.tex_mat("blanket", 0.5), "fab_blanket", 0.5)
	BuildKit.box_mm(n, Vector3(-0.2, 0.9, 0.16), Vector3(0.42, 0.915, 0.47), plaid, false)
	BuildKit.box_mm(n, Vector3(-0.2, 0.62, 0.162), Vector3(0.42, 0.915, 0.178), plaid, false)
	BuildKit.box_mm(n, Vector3(-0.2, 0.7, 0.452), Vector3(0.42, 0.915, 0.468), plaid, false)


func _rocking_chair(pos: Vector3, rot_y: float) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = rot_y
	add_child(n)
	var w := m_wood_dark
	# Kufen aus drei Segmenten
	for x: float in [-0.25, 0.25]:
		for s in 3:
			var z := -0.3 + s * 0.3
			BuildKit.box(n, Vector3(0.04, 0.04, 0.32), Vector3(x, 0.04 + absf(s - 1) * 0.03, z), w, false, Vector3((s - 1) * -12.0, 0, 0))
		BuildKit.box(n, Vector3(0.04, 0.38, 0.04), Vector3(x, 0.25, -0.2), w, false)
		BuildKit.box(n, Vector3(0.04, 0.38, 0.04), Vector3(x, 0.25, 0.2), w, false)
		BuildKit.box(n, Vector3(0.05, 0.04, 0.5), Vector3(x, 0.66, -0.02), w, false)
		BuildKit.box(n, Vector3(0.04, 0.26, 0.04), Vector3(x, 0.55, 0.22), w, false)
	BuildKit.box_mm(n, Vector3(-0.27, 0.42, -0.24), Vector3(0.27, 0.46, 0.24), m_wood, true)
	# Lehne hinten (gegenüber den vorderen Armlehnstützen), leicht nach hinten geneigt
	var back := Node3D.new()
	back.position = Vector3(0, 0.44, -0.26)
	back.rotation_degrees.x = -14   # Christian 26.11.: oben nach hinten (+x kippte sie nach vorn über den Sitz)
	n.add_child(back)
	for i in 5:
		BuildKit.box(back, Vector3(0.06, 0.7, 0.025), Vector3(-0.2 + i * 0.1, 0.35, 0), m_wood, false)
	BuildKit.box(back, Vector3(0.56, 0.08, 0.04), Vector3(0, 0.72, 0), w, false)


func _plant(pos: Vector3, s: float) -> void:
	var pot := BuildKit.color_mat(Color(0.55, 0.3, 0.18), 0.9)
	BuildKit.cylinder(self, 0.16 * s, 0.32 * s, pos + Vector3(0, 0.16 * s, 0), pot, true, Vector3.ZERO, 0.21 * s, 10)
	BuildKit.cylinder(self, 0.2 * s, 0.03, pos + Vector3(0, 0.32 * s, 0), BuildKit.color_mat(Color(0.18, 0.12, 0.08)), false, Vector3.ZERO, -1.0, 10)
	var leaf := BuildKit.cutout_mat("fern")
	for i in 3:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.7, 0.7) * s
		qm.material = leaf
		q.mesh = qm
		q.position = pos + Vector3(0, 0.32 * s + 0.33 * s, 0)
		q.rotation_degrees.y = i * 60.0
		add_child(q)


# --- Schlafzimmer -------------------------------------------------------

func _build_bedroom() -> void:
	var y := FLOOR_Y
	var bed := Bed.new()
	bed.name = "Bed"
	bed.position = Vector3(-5.82, y, -4.32)
	add_child(bed)
	BuildKit.box_mm(self, Vector3(-4.2, y, -2.3), Vector3(-2.6, y + 0.012, -1.3), BuildKit.tex_mat("rug", 1.6), false)
	# Nachttisch mit Kerze und Familienbild
	BuildKit.box_mm(self, Vector3(-4.3, y + 0.5, -4.33), Vector3(-3.92, y + 0.55, -3.88), m_wood, true)
	BuildKit.box_mm(self, Vector3(-4.28, y, -4.31), Vector3(-3.94, y + 0.5, -3.9), m_wood_dark, false)
	BuildKit.box(self, Vector3(0.012, 0.012, 0.06), Vector3(-4.11, y + 0.4, -3.89), m_iron, false)
	_photo(Vector3(-4.2, y + 0.55, -4.22), 0.0, 0.16, 0.13)
	BuildKit.cylinder(self, 0.03, 0.1, Vector3(-4.0, y + 0.6, -4.05), BuildKit.color_mat(Color(0.9, 0.86, 0.75)), false, Vector3.ZERO, -1.0, 12)
	WaxKit.runs(self, Vector3(-4.0, y + 0.55, -4.05), 0.03, 0.1, BuildKit.color_mat(Color(0.9, 0.86, 0.75)), 5, 0.85)
	# Kleiderschrank – Versteck: Tür geht zur Wand hin auf, Sehschlitz auf Augenhöhe
	var wardrobe := HideSpot.new()
	wardrobe.name = "Wardrobe"
	wardrobe.style = "wardrobe"
	wardrobe.label = "Kleiderschrank"
	wardrobe.cloth_source = "stefanie_clothes"
	wardrobe.size = Vector3(1.0, 2.05, 0.86)   # tief genug, dass man selbst hineingehen kann
	wardrobe.hinge_right = true
	wardrobe.anchor = Vector3(0, 0.07, -0.1)
	wardrobe.eye = HideSpot.EYE
	wardrobe.position = Vector3(-1.6, y, -3.92)
	add_child(wardrobe)
	# Der letzte Raum (Christian 01.01.2027): Tür, die man abschließen, und Kommode, die man davorschieben kann
	var room_door := RoomDoor.new()
	room_door.name = "BedroomDoor"
	room_door.door_name = "Schlafzimmertür"
	room_door.width = 0.9
	room_door.height = 2.04
	room_door.thickness = 0.05
	room_door.open_angle_deg = 94.0
	room_door.position = Vector3(-2.95, y, -1.0)
	var dresser := PushDresser.new()
	dresser.name = "Dresser"
	dresser.door = room_door
	room_door.dresser = dresser
	add_child(room_door)
	add_child(dresser)
	# Ungeöffnetes Geburtstagsgeschenk (GDD 3.1) – Christians Geschenk-Modell (20.12.), sonst die alte Kiste
	if ResourceLoader.exists(String(VehicleModel.cfg("gift_green").get("file", ""))):
		var gift := Node3D.new()
		gift.name = "Gift"
		gift.position = Vector3(-1.46, y, -1.49)
		gift.rotation_degrees.y = 18.0
		add_child(gift)
		VehicleModel.build(gift, "gift_green", false)
		BuildKit.collider_box(gift, Vector3(0.3, 0.2, 0.3), Vector3(0, 0.1, 0))
	else:
		BuildKit.box_mm(self, Vector3(-1.62, y, -1.65), Vector3(-1.3, y + 0.28, -1.33), BuildKit.color_mat(Color(0.65, 0.12, 0.14), 0.6), true, "Gift")
		var ribbon := BuildKit.color_mat(Color(0.95, 0.78, 0.2), 0.4)
		BuildKit.box_mm(self, Vector3(-1.49, y, -1.66), Vector3(-1.43, y + 0.285, -1.32), ribbon, false)
		BuildKit.box_mm(self, Vector3(-1.63, y, -1.52), Vector3(-1.29, y + 0.285, -1.46), ribbon, false)
		BuildKit.sphere(self, 0.05, Vector3(-1.46, y + 0.3, -1.49), ribbon, Vector3(1.2, 0.6, 1.2), 6)
	# Bens Geschenk „Für Papa“ – nur ansehen, geöffnet wird es erst im Ende „Gehört“ (Christian 25.11.)
	var gift_look := PlaceInspect.new()
	gift_look.name = "GiftLook"
	gift_look.prompt = "[E] Bens Geschenk ansehen"
	gift_look.text = "„Für Papa“, in Bens krakeliger Schrift. Er hatte es auf dem Schoß, die ganze Fahrt. Die Kanzlei hat es mir geschickt, ungeöffnet. Ich bringe es nicht über mich, es aufzumachen. Noch nicht."
	gift_look.area_size = Vector3(0.45, 0.4, 0.45)
	gift_look.position = Vector3(-1.46, y + 0.15, -1.49)
	add_child(gift_look)
	# Kleiderhaken mit Jacke
	var hz := -1.0 - INT_T * 0.5
	BuildKit.box_mm(self, Vector3(-5.6, y + 1.6, hz - 0.03), Vector3(-4.6, y + 1.7, hz), m_wood_dark, false)
	BuildKit.box(self, Vector3(0.4, 0.75, 0.08), Vector3(-5.2, y + 1.25, hz - 0.07), BuildKit.tex_mat("fabric", 0.4, Color(0.7, 0.85, 0.75)), false, Vector3(4, 0, 0))


# --- Vorratsraum, Technik, Werkstatt -----------------------------------

func _build_storage() -> void:
	var y := FLOOR_Y
	# Regal an der linken Wand (West), damit man zur Bürotür im Norden durchgehen kann
	var sx := -1.0 + INT_T * 0.5 + 0.02
	var scx := sx + 0.22   # Mitte des Regals
	_shelf(Vector3(sx, y, -4.3), Vector3(sx + 0.45, y + 2.1, -1.55), 5, false)
	var colors := [Color(0.6, 0.5, 0.3), Color(0.4, 0.45, 0.3), Color(0.7, 0.3, 0.2), Color(0.5, 0.5, 0.55), Color(0.75, 0.7, 0.55)]
	for level in 5:
		var sy := y + 0.05 + level * (2.05 / 5.0)
		var z := -4.25 + 0.02
		var z_end := -1.55 - 0.06   # Seitenbrett nicht berühren
		while z < z_end:
			var c: Color = colors[_rng.randi() % colors.size()]
			var round := _rng.randf() < 0.5
			var w := 0.1 if round else _rng.randf_range(0.15, 0.3)
			var h := 0.13 if round else _rng.randf_range(0.12, 0.3)
			# Platz für die beschrifteten Kisten (Konserven, Wasser) auf der mittleren Ebene freihalten
			if level == 2 and _overlaps(z, z + w, -3.86, -3.34) :
				z = -3.34 + 0.03
				continue
			if level == 2 and _overlaps(z, z + w, -2.86, -2.44):
				z = -2.44 + 0.03
				continue
			if z + w > z_end:
				break
			# Höhe nicht über das nächste Brett hinaus (Abstand 0,41 m)
			h = minf(h, 0.33)
			if round:
				BuildKit.cylinder(self, 0.05, h, Vector3(scx, sy + h * 0.5, z + 0.05), BuildKit.color_mat(c, 0.5, 0.3), false, Vector3.ZERO, -1.0, 8)
			else:
				BuildKit.box(self, Vector3(0.3, h, w), Vector3(scx, sy + h * 0.5, z + w * 0.5), BuildKit.color_mat(c), false)
			z += w + 0.04
	# Vorräte zum Mitnehmen: Konserven, Wasserflaschen, leere Dosen
	# Konserven in einer Kiste mit "FOOD"-Etikett, Wasserflaschen in einer Kiste mit Tropfen-Symbol
	var food := _crate_pickup("FoodShelf", "food", 6, 1, Vector3(scx, y + 0.9, -3.6), Vector3(0.27, 0.08, 0.44), "food", Vector3(1, 0, 0))
	food.restock = true   # Vorrat: Konserven lassen sich wieder hineinstellen
	food.label = "Konservenkiste"
	for i in 6:
		var c := Node3D.new()
		food.add_child(c)
		Icons.food_can(c, Vector3(scx - 0.06 + (i / 3) * 0.12, y + 0.915, -3.6 - 0.14 + (i % 3) * 0.14))
		food.visuals.append(c)
	var water := _crate_pickup("WaterBottles", "water", 4, 1, Vector3(scx, y + 0.9, -2.65), Vector3(0.26, 0.08, 0.36), "water", Vector3(1, 0, 0))
	water.restock = true  # Vorrat: volle Wasserflaschen lassen sich wieder hineinstellen
	water.label = "Wasserkiste"
	for i in 4:
		var b := Node3D.new()
		water.add_child(b)
		var bp := Vector3(scx - 0.055 + (i / 2) * 0.11, y + 0.915, -2.65 - 0.08 + (i % 2) * 0.16)
		PropMeshes.water_bottle(b, bp, i * 1.7, 0.78)   # Christians Flasche (25.12.), gefüllt
		water.visuals.append(b)
	# Leere Blechdosen gibt es nicht mehr im Haus – sie liegen in der alten Kühlbox im Wald (SupplyProps._cooler_box)
	# (Die Säcke stehen jetzt im Keller)
	var crate := BuildKit.tex_mat("planks_h", 0.5, Color(1.1, 1.05, 0.95))
	BuildKit.box_mm(self, Vector3(1.1, y, -1.9), Vector3(1.8, y + 0.45, -1.3), crate, true)
	BuildKit.box_mm(self, Vector3(1.2, y + 0.45, -1.85), Vector3(1.75, y + 0.8, -1.35), crate, true)


## Badezimmer (früher Technikraum; der Generator steht jetzt im Schuppen).
## Wanne unter dem hohen Fenster, Toilette, Waschbecken mit Spiegelschrank, Handtuchhalter.
func _build_bathroom() -> void:
	var y := FLOOR_Y
	var x0 := 2.0 + INT_T * 0.5
	var x1 := HALF_X - CLAD
	var z0 := -HALF_Z + CLAD
	var z1 := -1.0 - INT_T * 0.5
	var stone := BuildKit.tex_mat("stone", 0.45, Color(1.05, 1.0, 0.95))
	var wood := BuildKit.tex_mat("planks_v", 0.5, Color(0.85, 0.68, 0.5))
	var dark_wood := BuildKit.tex_mat("planks_h", 0.5, Color(0.6, 0.45, 0.32))
	var porcelain := BuildKit.color_mat(Color(0.9, 0.88, 0.82), 0.25, 0.05)
	var chrome := BuildKit.color_mat(Color(0.72, 0.5, 0.3), 0.3, 0.9)  # Messing/Kupfer statt Chrom
	var iron := BuildKit.color_mat(Color(0.15, 0.14, 0.13), 0.6, 0.6)
	# rustikal: Holzvertäfelung halbhoch mit Abschlussleiste, Holzboden bleibt
	# Vertäfelung ein paar Zentimeter vor der Wand, aber nicht hinter der Dusche (dort ist Stein);
	# Leiste dünner als die Steinwand, damit sich keine Flächen überlagern
	var pt := 0.04
	var sw0 := 0.95
	for wall: Array in [[Vector3(x0, y, z0 + sw0), Vector3(x0 + pt, y + 1.1, z1)], [Vector3(x1 - pt, y, z0), Vector3(x1, y + 1.1, z1)],
			[Vector3(x0 + sw0, y, z0), Vector3(x1, y + 1.1, z0 + pt)]]:
		BuildKit.box_mm(self, wall[0], wall[1], wood, false)
	BuildKit.box_mm(self, Vector3(x0, y + 1.1, z0 + sw0), Vector3(x0 + pt + 0.02, y + 1.14, z1), dark_wood, false)
	BuildKit.box_mm(self, Vector3(x1 - pt - 0.02, y + 1.1, z0), Vector3(x1, y + 1.14, z1), dark_wood, false)
	BuildKit.box_mm(self, Vector3(x0 + sw0, y + 1.1, z0), Vector3(x1, y + 1.14, z0 + pt + 0.02), dark_wood, false)
	# Dusche in der Ecke hinten links: Natursteinwände, Holzrost, Kupferrohr mit großem Brausekopf
	var shower := Node3D.new()
	shower.name = "Shower"
	add_child(shower)
	var sw := 0.95
	BuildKit.box_mm(shower, Vector3(x0, y, z0), Vector3(x0 + 0.07, y + 2.0, z0 + sw), stone, false)
	BuildKit.box_mm(shower, Vector3(x0, y, z0), Vector3(x0 + sw, y + 2.0, z0 + 0.07), stone, false)
	BuildKit.box_mm(shower, Vector3(x0, y, z0), Vector3(x0 + sw, y + 0.06, z0 + sw), stone, false)
	BuildKit.box_mm(shower, Vector3(x0 + sw - 0.06, y, z0), Vector3(x0 + sw, y + 0.1, z0 + sw), stone, false)
	BuildKit.box_mm(shower, Vector3(x0, y, z0 + sw - 0.06), Vector3(x0 + sw, y + 0.1, z0 + sw), stone, false)
	for k in 7:
		var lx := x0 + 0.1 + k * 0.11
		BuildKit.box_mm(shower, Vector3(lx, y + 0.065, z0 + 0.08), Vector3(lx + 0.08, y + 0.09, z0 + sw - 0.08), dark_wood, false)
	var px := x0 + 0.5
	BuildKit.cylinder(shower, 0.014, 1.95, Vector3(px, y + 0.98, z0 + 0.09), chrome, false, Vector3.ZERO, -1.0, 8)
	BuildKit.cylinder(shower, 0.014, 0.4, Vector3(px, y + 1.95, z0 + 0.29), chrome, false, Vector3(90, 0, 0), -1.0, 8)
	BuildKit.cylinder(shower, 0.13, 0.04, Vector3(px, y + 1.92, z0 + 0.49), chrome, false, Vector3.ZERO, 0.07, 14)
	for sx: float in [-1.0, 1.0]:
		# Drehräder warm/kalt
		BuildKit.cylinder(shower, 0.045, 0.02, Vector3(px + sx * 0.12, y + 1.05, z0 + 0.1), iron, false, Vector3(90, 0, 0), -1.0, 6)
		BuildKit.box(shower, Vector3(0.08, 0.012, 0.012), Vector3(px + sx * 0.12, y + 1.05, z0 + 0.115), iron, false)
	BuildKit.box(shower, Vector3(0.28, 0.03, 0.03), Vector3(px, y + 1.05, z0 + 0.09), chrome, false)
	# Leinenvorhang an zwei Eisenstangen – Versteck (Christian 24.11.): [E] hinein, Vorhang wird zugezogen
	BuildKit.cylinder(shower, 0.01, sw, Vector3(x0 + sw * 0.5, y + 2.0, z0 + sw), iron, false, Vector3(0, 0, 90), -1.0, 6)
	BuildKit.cylinder(shower, 0.01, sw, Vector3(x0 + sw, y + 2.0, z0 + sw * 0.5), iron, false, Vector3(90, 0, 0), -1.0, 6)
	var curtain := HideSpot.new()
	curtain.name = "HideShower"
	curtain.style = "curtain"
	curtain.label = "Dusche"
	curtain.size = Vector3(sw, 2.0, sw)
	curtain.position = Vector3(x0 + sw * 0.5, y, z0 + sw * 0.5)
	curtain.anchor = Vector3(-0.05, 0.08, -0.08)
	curtain.eye = 1.58
	curtain.move = Vector2(0.15, 0.12)
	curtain.exit_dist = 0.55
	curtain.area_size = Vector3(sw, 1.9, sw)
	curtain.area_center = Vector3(0, 1.0, 0)
	add_child(curtain)
	# Seife auf einer Steinablage, Holzschemel, Zinkeimer
	BuildKit.box(shower, Vector3(0.12, 0.03, 0.1), Vector3(x0 + 0.13, y + 1.2, z0 + 0.6), stone, false)
	BuildKit.box(shower, Vector3(0.07, 0.025, 0.045), Vector3(x0 + 0.13, y + 1.23, z0 + 0.6), BuildKit.color_mat(Color(0.75, 0.68, 0.45), 0.6), false)
	BuildKit.cylinder(self, 0.16, 0.04, Vector3(x0 + 1.25, y + 0.42, z0 + 0.35), dark_wood, true, Vector3.ZERO, -1.0, 10)
	for k in 3:
		var ang := k * TAU / 3.0
		BuildKit.cylinder(self, 0.018, 0.42, Vector3(x0 + 1.25 + cos(ang) * 0.1, y + 0.2, z0 + 0.35 + sin(ang) * 0.1), dark_wood, false, Vector3(sin(ang) * 6.0, 0, -cos(ang) * 6.0), -1.0, 5)
	BuildKit.cylinder(self, 0.14, 0.3, Vector3(x0 + 1.25, y + 0.15, z0 + 0.85), BuildKit.tex_mat("metal", 0.3, Color(1.1, 1.1, 1.08), 0.6), false, Vector3.ZERO, 0.12, 12)
	# Toilette an der Westwand
	var wc := Node3D.new()
	wc.name = "Toilet"
	wc.position = Vector3(x0 + 0.42, y, -2.1)
	add_child(wc)
	BuildKit.lathe(wc, PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.14, 0.0), Vector2(0.17, 0.25), Vector2(0.21, 0.4), Vector2(0.0, 0.4)]),
			Vector3(0.05, 0, 0), porcelain, 14)
	BuildKit.cylinder(wc, 0.21, 0.03, Vector3(0.05, 0.42, 0), BuildKit.color_mat(Color(0.95, 0.95, 0.93), 0.3), false, Vector3.ZERO, -1.0, 16)
	BuildKit.box_mm(wc, Vector3(-0.36, 0.38, -0.2), Vector3(-0.18, 0.78, 0.2), porcelain, false)
	BuildKit.box(wc, Vector3(0.06, 0.02, 0.03), Vector3(-0.27, 0.8, 0.08), chrome, false)
	BuildKit.collider_box(wc, Vector3(0.5, 0.45, 0.45), Vector3(0.0, 0.22, 0))
	# Klopapierhalter
	BuildKit.cylinder(self, 0.055, 0.1, Vector3(x0 + 0.09, y + 0.65, -1.65), BuildKit.color_mat(Color(0.97, 0.97, 0.95)), false, Vector3(0, 0, 90), -1.0, 10)
	# Waschbecken an der Ostwand mit Spiegelschrank
	var sz := -2.3
	BuildKit.collider_box(self, Vector3(0.54, 0.86, 0.6), Vector3(x1 - 0.27, y + 0.43, sz))
	var wash := SinkBasin.new()
	wash.name = "BathSink"
	wash.size = Vector2(0.6, 0.5)
	wash.depth = 0.12
	wash.skirt = 0.17
	wash.spout = Vector3(0, 0.12, -0.08)
	wash.chrome = true
	wash.position = Vector3(x1 - 0.29, y + 0.85, sz)   # vor der Holzverkleidung
	wash.rotation_degrees.y = -90.0
	add_child(wash)
	BuildKit.box_mm(self, Vector3(x1 - 0.52, y, sz - 0.28), Vector3(x1, y + 0.7, sz + 0.28), dark_wood, false, "SinkCabinet")
	for dz: float in [-0.14, 0.14]:
		BuildKit.box(self, Vector3(0.02, 0.05, 0.03), Vector3(x1 - 0.53, y + 0.62, sz + dz), iron, false)
	# auch hier kann man trinken (gleiche Leitung wie in der Küche)
	var bath_tap := WaterSource.new()
	bath_tap.name = "BathTap"
	bath_tap.label = "Wasserhahn"
	bath_tap.clean = true
	bath_tap.contaminable = true
	bath_tap.sound = "faucet"
	bath_tap.effect = wash
	bath_tap.anchor = Vector3(x1 - 0.25, y + 0.85, sz)
	bath_tap.collider_size = Vector3(0.45, 0.35, 0.55)
	add_child(bath_tap)
	var mirror := BuildKit.color_mat(Color(0.55, 0.6, 0.62), 0.04, 1.0)
	BuildKit.cylinder(self, 0.3, 0.04, Vector3(x1 - 0.02, y + 1.5, sz), dark_wood, false, Vector3(0, 0, 90), -1.0, 20)
	BuildKit.cylinder(self, 0.25, 0.01, Vector3(x1 - 0.045, y + 1.5, sz), mirror, false, Vector3(0, 0, 90), -1.0, 20)
	# Zahnputzbecher, Seife auf einem Brettchen neben dem Spiegel
	BuildKit.box_mm(self, Vector3(x1 - 0.13, y + 1.14, sz - 0.52), Vector3(x1, y + 1.165, sz - 0.3), dark_wood, false)
	BuildKit.cylinder(self, 0.03, 0.09, Vector3(x1 - 0.07, y + 1.21, sz - 0.35), BuildKit.color_mat(Color(0.4, 0.6, 0.75), 0.3), false, Vector3.ZERO, -1.0, 8)
	BuildKit.box(self, Vector3(0.08, 0.03, 0.05), Vector3(x1 - 0.07, y + 1.18, sz - 0.45), BuildKit.color_mat(Color(0.9, 0.75, 0.55), 0.5), false)
	# Handtuchhalter mit Handtuch an der Flurwand (die Ostwand gehört später dem Labor), Badematte
	BuildKit.cylinder(self, 0.012, 0.6, Vector3(3.0, y + 1.1, z1 - 0.06), chrome, false, Vector3(0, 0, 90), -1.0, 6)
	BuildKit.box(self, Vector3(0.45, 0.55, 0.03), Vector3(3.0, y + 0.85, z1 - 0.075), BuildKit.tex_mat("fabric", 0.3, Color(1.5, 1.2, 1.0)), false)
	BuildKit.box_mm(self, Vector3(x0 + 0.2, y + 0.002, z0 + 1.0), Vector3(x0 + 0.9, y + 0.012, z0 + 1.45), BuildKit.tex_mat("rug", 0.6, Color(0.9, 0.75, 0.6)), false)
	# Wäschekorb in der Ecke
	BuildKit.cylinder(self, 0.2, 0.5, Vector3(x1 - 0.3, y + 0.25, -1.45), BuildKit.tex_mat("logs", 0.25, Color(1.3, 1.15, 0.9)), true, Vector3.ZERO, 0.17, 12)
	# Labor (Forschung 2.0): erscheint, sobald Christian den Waschtisch umbaut
	var lab := Lab.new()
	lab.name = "Lab"
	add_child(lab)


## Tragbarer Stromerzeuger im Rohrrahmen: Motor mit Kühlrippen und Seilzugstarter, Lichtmaschine,
## Auspufftopf mit Hitzeschutz, roter Tank mit Deckel und Anzeige, Bedienfeld mit Steckdosen.
static func generator_model(gen: Node3D, y: float) -> void:
	var red := BuildKit.tex_mat("metal", 0.4, Color(1.9, 0.5, 0.35), 0.45)
	var red_dark := BuildKit.tex_mat("metal", 0.4, Color(1.3, 0.32, 0.22), 0.5)
	var tube := BuildKit.tex_mat("metal", 0.3, Color(0.35, 0.35, 0.37), 0.35)
	var engine := BuildKit.tex_mat("metal", 0.3, Color(0.55, 0.55, 0.56), 0.5)
	var engine_dark := BuildKit.color_mat(Color(0.12, 0.12, 0.13), 0.6, 0.4)
	var black := BuildKit.color_mat(Color(0.05, 0.05, 0.05), 0.7)
	var chrome := BuildKit.color_mat(Color(0.75, 0.75, 0.78), 0.25, 0.9)
	var x0 := 4.02
	var x1 := 5.38
	var z0 := -4.18
	var z1 := -3.48
	# Rohrrahmen: vier Pfosten, obere und untere Holme, Gummifüße
	for x: float in [x0, x1]:
		for z: float in [z0, z1]:
			BuildKit.cylinder(gen, 0.022, 0.7, Vector3(x, y + 0.45, z), tube, false, Vector3.ZERO, -1.0, 8)
			BuildKit.cylinder(gen, 0.04, 0.05, Vector3(x, y + 0.025, z), black, false, Vector3.ZERO, -1.0, 8)
		for h: float in [0.1, 0.8]:
			BuildKit.cylinder(gen, 0.022, z1 - z0, Vector3(x, y + h, (z0 + z1) * 0.5), tube, false, Vector3(90, 0, 0), -1.0, 8)
	for z: float in [z0, z1]:
		for h: float in [0.1, 0.8]:
			BuildKit.cylinder(gen, 0.022, x1 - x0, Vector3((x0 + x1) * 0.5, y + h, z), tube, false, Vector3(0, 0, 90), -1.0, 8)
	BuildKit.box_mm(gen, Vector3(x0 + 0.03, y + 0.1, z0 + 0.03), Vector3(x1 - 0.03, y + 0.13, z1 - 0.03), engine_dark, false)
	# Motorblock mit schräg stehendem Zylinderkopf und Kühlrippen
	BuildKit.box_mm(gen, Vector3(4.12, y + 0.13, -4.05), Vector3(4.72, y + 0.42, -3.62), engine, false)
	var head := Node3D.new()
	head.position = Vector3(4.3, y + 0.5, -3.84)
	head.rotation_degrees.z = 25
	gen.add_child(head)
	BuildKit.box(head, Vector3(0.2, 0.18, 0.26), Vector3.ZERO, engine, false)
	for k in 6:
		BuildKit.box(head, Vector3(0.26, 0.012, 0.32), Vector3(0, -0.07 + k * 0.03, 0), engine, false)
	BuildKit.cylinder(head, 0.025, 0.06, Vector3(0, 0.12, 0), black, false, Vector3.ZERO, -1.0, 8)  # Zündkerzenstecker
	# Seilzugstarter vorn, mit T-Griff
	BuildKit.cylinder(gen, 0.13, 0.06, Vector3(4.42, y + 0.3, -3.59), red_dark, false, Vector3(90, 0, 0), -1.0, 18)
	BuildKit.cylinder(gen, 0.05, 0.02, Vector3(4.42, y + 0.3, -3.555), black, false, Vector3(90, 0, 0), -1.0, 12)
	BuildKit.box(gen, Vector3(0.11, 0.025, 0.025), Vector3(4.42, y + 0.3, -3.53), black, false)
	# Luftfilterkasten seitlich
	BuildKit.box_mm(gen, Vector3(4.06, y + 0.25, -3.95), Vector3(4.13, y + 0.45, -3.7), black, false)
	# Lichtmaschine: liegender Zylinder mit Lüftungsschlitzen
	BuildKit.cylinder(gen, 0.17, 0.46, Vector3(4.97, y + 0.32, -3.85), engine, false, Vector3(0, 0, 90), -1.0, 20)
	for k in 5:
		BuildKit.cylinder(gen, 0.172, 0.012, Vector3(4.8 + k * 0.08, y + 0.32, -3.85), engine_dark, false, Vector3(0, 0, 90), -1.0, 20)
	BuildKit.cylinder(gen, 0.17, 0.03, Vector3(5.21, y + 0.32, -3.85), red_dark, false, Vector3(0, 0, 90), -1.0, 20)
	# Auspufftopf hinten mit gelochtem Hitzeschutz
	BuildKit.cylinder(gen, 0.075, 0.42, Vector3(4.45, y + 0.5, -4.1), engine_dark, false, Vector3(0, 0, 90), -1.0, 14)
	BuildKit.box_mm(gen, Vector3(4.24, y + 0.52, -4.17), Vector3(4.66, y + 0.6, -4.05), chrome, false)
	for k in 6:
		BuildKit.box_mm(gen, Vector3(4.27 + k * 0.065, y + 0.6, -4.15), Vector3(4.3 + k * 0.065, y + 0.602, -4.07), black, false)
	BuildKit.cylinder(gen, 0.02, 0.08, Vector3(4.22, y + 0.5, -4.1), black, false, Vector3(0, 0, 90), -1.0, 8)
	# Tank: rot, mit abgerundeten Kanten, Tankdeckel und Füllstandsanzeige
	BuildKit.box_mm(gen, Vector3(4.12, y + 0.62, -4.08), Vector3(5.28, y + 0.79, -3.55), red, false, "Tank")
	BuildKit.box_mm(gen, Vector3(4.16, y + 0.79, -4.04), Vector3(5.24, y + 0.815, -3.59), red, false)
	for z: float in [-4.08, -3.55]:
		BuildKit.cylinder(gen, 0.03, 1.12, Vector3(4.7, y + 0.79, z + (0.03 if z < -4.0 else -0.03)), red, false, Vector3(0, 0, 90), -1.0, 10)
	BuildKit.box_mm(gen, Vector3(4.12, y + 0.59, -4.08), Vector3(5.28, y + 0.62, -3.55), red_dark, false)
	BuildKit.cylinder(gen, 0.065, 0.035, Vector3(4.55, y + 0.83, -3.82), black, false, Vector3.ZERO, -1.0, 16)
	BuildKit.cylinder(gen, 0.07, 0.01, Vector3(4.55, y + 0.815, -3.82), chrome, false, Vector3.ZERO, -1.0, 16)
	for k in 4:
		BuildKit.box(gen, Vector3(0.012, 0.02, 0.1), Vector3(4.55, y + 0.86, -3.82), black, false, Vector3(0, k * 45.0, 0))
	BuildKit.cylinder(gen, 0.045, 0.012, Vector3(4.95, y + 0.82, -3.75), BuildKit.color_mat(Color(0.85, 0.85, 0.8), 0.3), false, Vector3.ZERO, -1.0, 14)
	BuildKit.box(gen, Vector3(0.006, 0.004, 0.035), Vector3(4.95, y + 0.828, -3.76), black, false, Vector3(0, 30, 0))
	# Bedienfeld vorn rechts: Steckdosen, Sicherungsschalter, Betriebsstundenzähler
	BuildKit.box_mm(gen, Vector3(4.82, y + 0.17, -3.53), Vector3(5.34, y + 0.56, -3.49), engine_dark, false)
	for k in 2:
		var sx := 4.92 + k * 0.17
		BuildKit.cylinder(gen, 0.055, 0.02, Vector3(sx, y + 0.27, -3.48), black, false, Vector3(90, 0, 0), -1.0, 16)
		for hx: float in [-0.018, 0.018]:
			BuildKit.box(gen, Vector3(0.008, 0.008, 0.01), Vector3(sx + hx, y + 0.27, -3.47), chrome, false)
	BuildKit.box(gen, Vector3(0.05, 0.03, 0.02), Vector3(4.92, y + 0.44, -3.475), BuildKit.color_mat(Color(0.7, 0.1, 0.08), 0.5), false)
	BuildKit.box(gen, Vector3(0.08, 0.04, 0.012), Vector3(5.24, y + 0.47, -3.48), BuildKit.color_mat(Color(0.85, 0.85, 0.8), 0.3), false)
	Icons.decal(gen, "fuel", 0.14, Vector3(4.8, y + 0.7, -3.545), Vector3(0, 0, 1))
	Icons.decal(gen, "power", 0.1, Vector3(5.1, y + 0.44, -3.485), Vector3(0, 0, 1))


## Werkzeugwand: Lochplatte mit Rahmen, daran Hammer, Säge, Schraubenschlüssel, Schraubenzieher, Zange, Seil.
func _tool_wall(fz: float, y: float) -> void:
	var board := BuildKit.tex_mat("planks_v", 0.6, Color(1.25, 1.12, 0.95))
	var frame := m_wood_dark
	var steel := BuildKit.color_mat(Color(0.62, 0.63, 0.66), 0.35, 0.85)
	var rust := BuildKit.tex_mat("metal", 0.3, Color(1.1, 0.85, 0.7), 0.6)
	var handle := BuildKit.tex_mat("logs", 0.3, Color(1.3, 1.1, 0.85))
	var red := BuildKit.color_mat(Color(0.65, 0.12, 0.08), 0.5)
	var yellow := BuildKit.color_mat(Color(0.8, 0.62, 0.1), 0.5)
	var hole := BuildKit.color_mat(Color(0.12, 0.09, 0.07), 0.9)
	var x0 := 2.15
	var x1 := 3.4
	var z := fz - 0.03
	BuildKit.box_mm(self, Vector3(x0, y + 0.95, z), Vector3(x1, y + 2.05, fz), board, false, "Pegboard")
	for k in 2:
		BuildKit.box_mm(self, Vector3(x0 - 0.03, y + 0.93 + k * 1.12, z - 0.01), Vector3(x1 + 0.03, y + 0.97 + k * 1.12, fz), frame, false)
		BuildKit.box_mm(self, Vector3(x0 - 0.03 + k * (x1 - x0 + 0.02), y + 0.93, z - 0.01), Vector3(x0 + 0.01 + k * (x1 - x0 + 0.02), y + 2.09, fz), frame, false)
	# Lochraster
	for ix in 11:
		for iy in 9:
			BuildKit.box(self, Vector3(0.012, 0.012, 0.004), Vector3(x0 + 0.08 + ix * 0.11, y + 1.03 + iy * 0.115, z - 0.001), hole, false)
	var f := z - 0.025  # Ebene der Werkzeuge
	# Hammer (Kopf oben, Stiel nach unten)
	# Christians Hammer-Modell (15.12.), wie in der Hand: Stiel nach unten, Bahn nach links
	var wall_hammer := HandItems.build(self, "hammer")
	wall_hammer.position = Vector3(2.3, y + 1.55, f - 0.01)
	wall_hammer.rotation_degrees = Vector3(0, 90, 0)
	# Fuchsschwanz-Säge: Blatt schmal zulaufend, Griff
	var saw := Node3D.new()
	saw.position = Vector3(2.62, y + 1.48, f)
	saw.rotation_degrees.z = -8
	add_child(saw)
	BuildKit.box(saw, Vector3(0.1, 0.42, 0.004), Vector3(0, -0.02, 0), steel, false)
	BuildKit.box(saw, Vector3(0.06, 0.1, 0.004), Vector3(0.02, -0.26, 0), steel, false)
	for t in 14:
		BuildKit.box(saw, Vector3(0.01, 0.012, 0.004), Vector3(-0.055, -0.21 + t * 0.03, 0), steel, false, Vector3(0, 0, 45))
	BuildKit.box(saw, Vector3(0.11, 0.13, 0.03), Vector3(0, 0.24, 0), handle, false)
	BuildKit.box(saw, Vector3(0.05, 0.06, 0.035), Vector3(0, 0.25, 0), hole, false)
	# Schraubenschlüssel in drei Größen
	for k in 3:
		var wx := 2.86 + k * 0.07
		var ln := 0.16 + k * 0.04
		BuildKit.box(self, Vector3(0.022, ln, 0.01), Vector3(wx, y + 1.72 - ln * 0.5, f), steel, false)
		BuildKit.box(self, Vector3(0.045, 0.035, 0.01), Vector3(wx, y + 1.73, f), steel, false)
		BuildKit.box(self, Vector3(0.015, 0.02, 0.012), Vector3(wx, y + 1.745, f), board, false)
		BuildKit.cylinder(self, 0.02, 0.01, Vector3(wx, y + 1.72 - ln, f), steel, false, Vector3(90, 0, 0), -1.0, 10)
	# Schraubenzieher mit bunten Griffen
	for k in 4:
		var sx := 3.12 + k * 0.06
		BuildKit.cylinder(self, 0.016, 0.1, Vector3(sx, y + 1.74, f), red if k % 2 == 0 else yellow, false, Vector3.ZERO, 0.013, 8)
		BuildKit.cylinder(self, 0.004, 0.13 + k * 0.02, Vector3(sx, y + 1.625 - k * 0.01, f), steel, false, Vector3.ZERO, -1.0, 6)
	# Zange
	for side: float in [-1.0, 1.0]:
		BuildKit.box(self, Vector3(0.018, 0.17, 0.012), Vector3(2.92 + side * 0.025, y + 1.24, f), red, false, Vector3(0, 0, side * 6.0))
		BuildKit.box(self, Vector3(0.015, 0.07, 0.012), Vector3(2.92 + side * 0.006, y + 1.36, f), steel, false, Vector3(0, 0, -side * 4.0))
	# Seilrolle an einem Haken
	var rope := BuildKit.tex_mat("fabric", 0.2, Color(1.6, 1.35, 0.9))
	BuildKit.lathe(self, PackedVector2Array([Vector2(0.09, -0.03), Vector2(0.13, -0.035), Vector2(0.15, 0.0), Vector2(0.13, 0.035), Vector2(0.09, 0.03), Vector2(0.08, 0.0)]),
			Vector3(3.2, y + 1.25, f - 0.02), rope, 16, Vector3(90, 0, 0))
	BuildKit.box(self, Vector3(0.012, 0.06, 0.04), Vector3(3.2, y + 1.37, f + 0.01), steel, false)
	# Blechschere unter dem Hammer – zum Mitnehmen
	var snips := ItemPickup.new()
	snips.name = "TinSnips"
	snips.item_id = "tin_snips"
	snips.amount = 1
	snips.collider_size = Vector3(0.2, 0.42, 0.1)
	snips.collider_offset = Vector3(2.3, y + 1.2, f - 0.03)
	add_child(snips)
	var sv := PlayerHands.snips_model(snips)
	sv.position = Vector3(2.3, y + 1.25, f - 0.03)
	sv.rotation_degrees = Vector3(0, 0, 180)
	snips.visuals.append(sv)
	BuildKit.box(self, Vector3(0.01, 0.01, 0.05), Vector3(2.3, y + 1.46, z - 0.02), rust, false)
	# Werkzeughaken
	for hx: float in [2.3, 2.62, 2.92, 3.2]:
		BuildKit.box(self, Vector3(0.01, 0.01, 0.05), Vector3(hx, y + 1.9 if hx < 2.5 else y + 1.71, z - 0.02), rust, false)


func _build_workshop() -> void:
	var y := FLOOR_Y
	var ex := HALF_X - CLAD
	# Werkbank an der Ostwand, nördlich vom Fenster (das Fenster bleibt frei)
	BuildKit.box_mm(self, Vector3(5.1, y + 0.82, -0.85), Vector3(ex, y + 0.92, 1.35), Look.photo_mat(BuildKit.tex_mat("floor", 0.8, Color(1.15, 1.1, 1.0)), "furn_table", 0.8, Color(0.82, 0.76, 0.72)), true, "Workbench")
	for z: float in [-0.75, 0.25, 1.25]:
		BuildKit.box_mm(self, Vector3(5.15, y, z - 0.05), Vector3(5.8, y + 0.82, z + 0.05), m_wood_dark, true)
	BuildKit.box_mm(self, Vector3(5.15, y + 0.2, -0.75), Vector3(5.8, y + 0.24, 1.25), m_wood, false)
	BuildKit.box_mm(self, Vector3(5.2, y + 0.92, -0.65), Vector3(5.45, y + 1.04, -0.35), m_iron, false, "Vise")
	# Truhe zum Lagern an der Vorderwand unter der Werkzeugwand
	var chest := StorageChest.new()
	chest.name = "StorageChest"
	chest.position = Vector3(2.78, y, HALF_Z - CLAD - 0.3)
	chest.rotation_degrees.y = 180.0
	add_child(chest)
	# Werkbank zum Herstellen (Crafting)
	var bench := Workbench.new()
	bench.name = "WorkbenchStation"
	bench.anchor = Vector3(5.5, y + 0.92, 0.25)
	add_child(bench)
	# Nagelkiste (Christians Modell 22.12.) ganz am rechten Rand der Werkbank. Das Feld der Werkbank (Workbench) endet davor
	# bei z = 0,95, damit man beim Anvisieren die Kiste nimmt und nicht das Herstellen öffnet.
	var nails := ItemPickup.new()
	nails.name = "NailBox"
	nails.item_id = "nails"
	nails.amount = 24
	nails.per_take = 12
	nails.collider_size = Vector3(0.4, 0.26, 0.3)
	nails.collider_offset = Vector3(5.42, y + 1.05, 1.2)
	add_child(nails)
	var nail_box := VehicleModel.build(nails, "nail_box", false)
	nail_box.position = Vector3(5.42, y + 0.92, 1.2)
	nail_box.rotation_degrees.y = 4.0
	nails.visuals.append(nail_box)
	# Säge, Hammer, Hobel auf der Werkbank
	BuildKit.box(self, Vector3(0.12, 0.01, 0.6), Vector3(5.5, y + 0.93, 0.3), BuildKit.tex_mat("metal", 0.3, Color(1.4, 1.4, 1.4), 0.3), false, Vector3(0, 10, 0))
	BuildKit.box(self, Vector3(0.1, 0.05, 0.15), Vector3(5.3, y + 0.95, 0.72), m_wood, false)
	var bench_hammer := HandItems.build(self, "hammer")
	bench_hammer.position = Vector3(5.38, y + 0.945, -0.12)
	bench_hammer.rotation_degrees = Vector3(-90, 40, 90)
	BuildKit.box(self, Vector3(0.08, 0.08, 0.25), Vector3(5.62, y + 0.96, 0.72), m_wood_dark, false)
	# Werkzeugwand an der Vorderwand links vom Werkstattfenster (nicht über einer Tür!)
	_tool_wall(HALF_Z - CLAD - 0.015, y)
	# Bretterstapel an der Westwand, Sägebock an der Ostwand – die Fenster bleiben frei
	# Bretterlager: Kragarmregal, jedes Brett sichtbar, mit R auffüllbar (PlankRack, Christian 23.11.)
	var rack := PlankRack.new()
	rack.name = "PlankPile"   # alter Name bleibt – der Spielstand kennt ihn
	rack.wall_x = 2.13
	rack.z_from = 2.2
	rack.z_to = 3.8
	rack.floor_y = y
	add_child(rack)
	# Holzlager an der Ostwand (Christian 26.11., statt des Sägebocks): bis zu 20 Scheite, [E] nehmen, [R] einlagern
	var store := WoodStore.new()
	store.name = "WoodStore"
	store.position = Vector3(HALF_X - LOG_R - WoodStore.DEPTH - 0.01, y, 3.1)
	add_child(store)
	# Hackklotz in der Ecke neben der Werkbank (das Deko-Beil ist weg – Christian 25.11., die echte Axt liegt im Garten)
	BuildKit.cylinder(self, 0.22, 0.45, Vector3(5.45, y + 0.225, 3.95), BuildKit.tex_mat("bark", 0.5), true, Vector3.ZERO, -1.0, 12)


func _build_reflection_probe() -> void:
	var probe := _probe("InteriorProbe", AABB(Vector3(-HALF_X, FLOOR_Y, -HALF_Z), Vector3(HALF_X * 2.0, WALL_H, HALF_Z * 2.0)))
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.32, 0.25, 0.18)
	probe.ambient_color_energy = 1.0
	probe.add_to_group("interior_probe")
	# Anbauten, Dachboden, Keller (Christian 30.12.2026: Dort spiegelte Metall und Glas den Himmel statt des Zimmers, das Stuhlkreuz im Büro
	# leuchtete grün). Nur Spiegelung – das Grundlicht dieser Räume bleibt, wie es war.
	var rooms := {
		"OfficeProbe": AABB(Vector3(OFFICE.position.x, FLOOR_Y, OFFICE.position.y), Vector3(OFFICE.size.x, WALL_H, OFFICE.size.y)),
		"KidsProbe": AABB(Vector3(KIDS.position.x, FLOOR_Y, KIDS.position.y), Vector3(KIDS.size.x, WALL_H, KIDS.size.y)),
		"AtticProbe": AABB(Vector3(-HALF_X, WALL_TOP + 0.05, -HALF_Z), Vector3(HALF_X * 2.0, ROOF_RISE, HALF_Z * 2.0)),
		"CellarProbe": AABB(Vector3(CELLAR.position.x, CELLAR_FLOOR, CELLAR.position.y), Vector3(CELLAR.size.x, FLOOR_Y - 0.1 - CELLAR_FLOOR, CELLAR.size.y)),
	}
	for n: String in rooms:
		var r := _probe(n, rooms[n])
		r.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		r.blend_distance = 0.15
		r.add_to_group("room_probe")


func _probe(n: String, room: AABB) -> ReflectionProbe:
	var probe := ReflectionProbe.new()
	probe.name = n
	probe.size = room.size
	probe.position = room.get_center()
	probe.interior = true
	probe.box_projection = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)
	return probe


# --- Möbel-Helfer -------------------------------------------------------

## Stapel zum Aufheben: mehrere kleine Kisten/Dosen als Anzeige, wie viel noch da ist.
func _pickup(n: String, item: String, amount: int, per_take: int, at: Vector3, box_size: Vector3, mat: Material) -> ItemPickup:
	var p := ItemPickup.new()
	p.name = n
	p.item_id = item
	p.amount = amount
	p.per_take = per_take
	p.collider_size = box_size + Vector3(0.1, 0.1, 0.1)
	p.collider_offset = at + Vector3(0, box_size.y * 0.5, 0)
	add_child(p)
	var parts := 4
	for i in parts:
		var w := box_size.x / parts
		p.visuals.append(BuildKit.box(p, Vector3(w * 0.85, box_size.y, box_size.z), at + Vector3(-box_size.x * 0.5 + w * (i + 0.5), box_size.y * 0.5, 0), mat, false))
	return p


## Kiste mit Etikett als Vorrat zum Mitnehmen. Die Kiste ist das erste sichtbare Teil
## (verschwindet erst, wenn alles weg ist); der Inhalt wird vom Aufrufer als weitere Teile angehängt.
func _crate_pickup(n: String, item: String, amount: int, per_take: int, at: Vector3, box_size: Vector3,
		label_kind: String, facing: Vector3) -> ItemPickup:
	var p := ItemPickup.new()
	p.name = n
	p.item_id = item
	p.amount = amount
	p.per_take = per_take
	p.collider_size = box_size + Vector3(0.1, 0.22, 0.1)
	p.collider_offset = at + Vector3(0, 0.11, 0)
	add_child(p)
	var crate := Node3D.new()
	p.add_child(crate)
	var card := BuildKit.tex_mat("cardboard", 0.3, Color(1.45, 1.2, 0.85))
	var hx := box_size.x * 0.5
	var hz := box_size.z * 0.5
	BuildKit.box_mm(crate, at + Vector3(-hx, 0, -hz), at + Vector3(hx, 0.012, hz), card, false)
	for side: float in [-1.0, 1.0]:
		BuildKit.box_mm(crate, at + Vector3(-hx, 0, side * hz - 0.006), at + Vector3(hx, box_size.y, side * hz + 0.006), card, false)
		BuildKit.box_mm(crate, at + Vector3(side * hx - 0.006, 0, -hz), at + Vector3(side * hx + 0.006, box_size.y, hz), card, false)
	var f := facing.normalized()
	var face := at + Vector3(f.x * (hx + 0.007), box_size.y * 0.5, f.z * (hz + 0.007))
	Icons.decal(crate, label_kind, minf(maxf(box_size.x, box_size.z) * 0.8, 0.22), face + Vector3(0, 0.02, 0), f)
	p.visuals.append(crate)
	return p


## Roter Benzinkanister zum Aufheben (auch vom Schuppen genutzt).
static func fuel_can(parent: Node, pos: Vector3, rot_y: float = 0.0, node_name: String = "FuelCan") -> ItemPickup:
	var p := ItemPickup.new()
	p.name = node_name
	p.item_id = "fuel_can"
	p.amount = 1
	p.collider_size = Vector3(0.4, 0.5, 0.3)
	p.collider_offset = Vector3(0, 0.25, 0)
	p.position = pos
	p.rotation_degrees.y = rot_y
	parent.add_child(p)
	var can := BuildKit.tex_mat("metal", 0.3, Color(1.8, 0.5, 0.35), 0.5)
	var body := BuildKit.box(p, Vector3(0.35, 0.42, 0.2), Vector3(0, 0.21, 0), can, false)
	p.visuals.append(body)
	# geprägtes X auf beiden Seiten, Schweißnaht rundum
	for zs: float in [-1.0, 1.0]:
		for a: float in [52.0, -52.0]:
			BuildKit.box(body, Vector3(0.44, 0.022, 0.01), Vector3(0, 0, zs * 0.102), can, false, Vector3(0, 0, a))
		Icons.decal(body, "fuel", 0.24, Vector3(0, 0.0, zs * 0.108), Vector3(0, 0, zs))
	BuildKit.box(body, Vector3(0.36, 0.43, 0.012), Vector3(0, 0, 0), can, false)
	# Dreifach-Griff oben, Ausguss mit Verschluss an der Ecke
	BuildKit.box(body, Vector3(0.22, 0.03, 0.05), Vector3(-0.03, 0.29, 0), can, false)
	for x: float in [-0.13, -0.03, 0.07]:
		BuildKit.box(body, Vector3(0.025, 0.08, 0.04), Vector3(x, 0.25, 0), can, false)
	BuildKit.cylinder(body, 0.03, 0.06, Vector3(0.13, 0.24, 0), can, false, Vector3(0, 0, -25), -1.0, 8)
	BuildKit.cylinder(body, 0.034, 0.03, Vector3(0.145, 0.28, 0), BuildKit.color_mat(Color(0.1, 0.1, 0.1)), false, Vector3(0, 0, -25), -1.0, 8)
	return p


func _table(from: Vector3, to: Vector3) -> void:
	BuildKit.box_mm(self, Vector3(from.x, to.y - 0.05, from.z), to, m_table, true)
	for p: Vector2 in [Vector2(from.x + 0.08, from.z + 0.08), Vector2(to.x - 0.08, from.z + 0.08),
			Vector2(from.x + 0.08, to.z - 0.08), Vector2(to.x - 0.08, to.z - 0.08)]:
		BuildKit.cylinder(self, 0.045, to.y - 0.05 - from.y, Vector3(p.x, (from.y + to.y - 0.05) * 0.5, p.y), m_wood_dark, true, Vector3.ZERO, 0.035, 6)


func _chair(pos: Vector3, rot_y: float) -> void:
	var chair := Node3D.new()
	chair.position = pos
	chair.rotation_degrees.y = rot_y
	add_child(chair)
	BuildKit.box_mm(chair, Vector3(-0.21, 0.42, -0.21), Vector3(0.21, 0.46, 0.21), m_wood, true)
	for x: float in [-0.18, 0.18]:
		BuildKit.box_mm(chair, Vector3(x - 0.025, 0.46, -0.21), Vector3(x + 0.025, 0.98, -0.17), m_wood_dark, false)
	for yy: float in [0.68, 0.9]:
		BuildKit.box_mm(chair, Vector3(-0.18, yy - 0.04, -0.205), Vector3(0.18, yy + 0.04, -0.18), m_wood, false)
	for p: Vector2 in [Vector2(-0.18, -0.18), Vector2(0.18, -0.18), Vector2(-0.18, 0.18), Vector2(0.18, 0.18)]:
		BuildKit.box_mm(chair, Vector3(p.x - 0.022, 0, p.y - 0.022), Vector3(p.x + 0.022, 0.42, p.y + 0.022), m_wood_dark, false)


static func _overlaps(a0: float, a1: float, b0: float, b1: float) -> bool:
	return a0 < b1 and b0 < a1


func _shelf(from: Vector3, to: Vector3, levels: int, books: bool) -> void:
	var lo := Vector3(minf(from.x, to.x), from.y, minf(from.z, to.z))
	var hi := Vector3(maxf(from.x, to.x), to.y, maxf(from.z, to.z))
	# Seitenwände an die Enden der langen Seite (Regal an Ost-/Westwand ist in z lang)
	var along_z := (hi.z - lo.z) > (hi.x - lo.x)
	if along_z:
		BuildKit.box_mm(self, Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z + 0.04), m_wood_dark, true)
		BuildKit.box_mm(self, Vector3(lo.x, lo.y, hi.z - 0.04), Vector3(hi.x, hi.y, hi.z), m_wood_dark, true)
	else:
		BuildKit.box_mm(self, Vector3(lo.x, lo.y, lo.z), Vector3(lo.x + 0.04, hi.y, hi.z), m_wood_dark, true)
		BuildKit.box_mm(self, Vector3(hi.x - 0.04, lo.y, lo.z), Vector3(hi.x, hi.y, hi.z), m_wood_dark, true)
	var a0 := lo.z if along_z else lo.x
	var a1 := hi.z if along_z else hi.x
	var depth := (hi.x - lo.x) if along_z else (hi.z - lo.z)
	for i in levels:
		var sy := lo.y + 0.05 + i * ((hi.y - lo.y - 0.05) / float(levels))
		# Böden sitzen zwischen den Seiten (24.12.: ihre Enden lagen in derselben Ebene wie die Seitenwand und schimmerten durch)
		if along_z:
			BuildKit.box_mm(self, Vector3(lo.x + 0.004, sy - 0.03, lo.z + 0.03), Vector3(hi.x - 0.004, sy, hi.z - 0.03), m_wood, true)
		else:
			BuildKit.box_mm(self, Vector3(lo.x + 0.03, sy - 0.03, lo.z + 0.004), Vector3(hi.x - 0.03, sy, hi.z - 0.004), m_wood, true)
		if books:
			var t := a0 + 0.06
			while t < a1 - 0.12:
				var w := _rng.randf_range(0.03, 0.07)
				var h := _rng.randf_range(0.18, 0.3)
				var c := Color.from_hsv(_rng.randf(), _rng.randf_range(0.3, 0.6), _rng.randf_range(0.2, 0.45))
				var tilt := _rng.randf_range(-8, 8) if _rng.randf() < 0.15 else 0.0
				if along_z:
					BuildKit.box(self, Vector3(depth * 0.8, h, w), Vector3((lo.x + hi.x) * 0.5, sy + h * 0.5, t + w * 0.5), BuildKit.color_mat(c), false, Vector3(tilt, 0, 0))
				else:
					BuildKit.box(self, Vector3(w, h, depth * 0.8), Vector3(t + w * 0.5, sy + h * 0.5, (lo.z + hi.z) * 0.5), BuildKit.color_mat(c), false, Vector3(0, 0, tilt))
				t += w + 0.006
				if _rng.randf() < 0.08:
					t += 0.15


func _photo(pos: Vector3, rot_y: float, w: float, h: float) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	p.rotation_degrees.y = rot_y
	add_child(p)
	BuildKit.box(p, Vector3(w, h, 0.015), Vector3(0, h * 0.5, 0), BuildKit.color_mat(Color(0.2, 0.15, 0.1), 0.6), false, Vector3(-12, 0, 0))
	BuildKit.box(p, Vector3(w * 0.78, h * 0.72, 0.004), Vector3(0, h * 0.5, 0.009), BuildKit.color_mat(Color(0.55, 0.5, 0.42), 0.4), false, Vector3(-12, 0, 0))
	return p
