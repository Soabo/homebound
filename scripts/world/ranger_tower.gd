class_name RangerTower
extends Node3D
## Verlassener Hochsitz des Försters R. W. im Norden (Phase 8, Erkundung).
## Vier Pfosten, Plattform in gut 4 m Höhe mit Geländer und Dach, Leiter zum Hochklettern.
## Oben: Tagebuch, Revierkarte mit den drei Vermessungspunkten, ein paar Vorräte.

## Ein paar Meter neben dem Nordweg (Christian 14.11.: stand vorher mitten auf dem Weg)
const SITE := Vector3(7.2, 0.0, -81.2)
const DECK := 4.2


static func is_near(x: float, z: float, radius: float) -> bool:
	return Vector2(x - SITE.x, z - SITE.z).length() < radius


const MAP_IMAGE := "res://assets/textures/house/wendt_map.jpg"


func _ready() -> void:
	name = "RangerTower"
	position = Vector3(SITE.x, Terrain.height_at(SITE.x, SITE.z), SITE.z)
	rotation_degrees.y = 15.0
	# Christian 14.12.: im klaren Stil Foto-Holz (Rundholz, sägeraue Bretter) statt der gezeichneten Texturen
	var logs := Look.photo_mat(BuildKit.tex_mat("logs", 0.5, Color(0.85, 0.8, 0.75)), "logs", 1.0, Color(0.78, 0.72, 0.66))
	var planks := Look.photo_mat(BuildKit.tex_mat("planks_h", 0.8, Color(0.85, 0.8, 0.72)), "plank_wall", 2.0, Color(0.8, 0.76, 0.7))
	var boards := Look.photo_mat(BuildKit.tex_mat("planks_v", 0.8, Color(0.8, 0.75, 0.68)), "plank_wall_v", 2.0, Color(0.76, 0.72, 0.66))
	# Pfosten leicht schräg nach innen, mit Querstreben
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			# vorne kürzer, hinten länger: Pfosten enden genau unter dem schrägen Dach
			var ph := DECK + (2.15 if sz > 0.0 else 2.6)
			BuildKit.cylinder(self, 0.12, ph, Vector3(sx * 1.35, ph * 0.5 - 0.3, sz * 1.35), logs, true, Vector3(sz * -3.0, 0, sx * 3.0), 0.1, 8)
	# Kreuzstreben: auf jeder Seite zwei Kreuze, jeweils genau von Pfosten zu Pfosten
	var levels := [0.5, 2.3, DECK - 0.15]
	for face in 4:
		# Ecken der Seite (sx, sz) und Richtung nach außen
		var c: Array = [[Vector2(-1, 1), Vector2(1, 1)], [Vector2(1, 1), Vector2(1, -1)],
				[Vector2(1, -1), Vector2(-1, -1)], [Vector2(-1, -1), Vector2(-1, 1)]][face]
		var out := Vector3((c[0].x + c[1].x) * 0.5, 0, (c[0].y + c[1].y) * 0.5).normalized() * 0.1
		for k in 2:
			var a0 := _leg_point(c[0].x, c[0].y, levels[k]) + out
			var b0 := _leg_point(c[1].x, c[1].y, levels[k]) + out
			var a1 := _leg_point(c[0].x, c[0].y, levels[k + 1]) + out
			var b1 := _leg_point(c[1].x, c[1].y, levels[k + 1]) + out
			_beam(a0, b1, logs)
			_beam(b0, a1, logs)
		# waagrechter Riegel unter der Plattform
		_beam(_leg_point(c[0].x, c[0].y, DECK - 0.15) + out, _leg_point(c[1].x, c[1].y, DECK - 0.15) + out, logs)
	# Plattform
	BuildKit.box(self, Vector3(3.0, 0.12, 3.0), Vector3(0, DECK, 0), planks, true)
	# Brüstung aus Brettern an drei Seiten, vorne (+z, Leiter) offen mit zwei kurzen Handläufen.
	# Bretter laufen jeweils entlang ihrer Seite; Ecken überlappen nicht.
	var wall_h := 0.95
	# Rückwand bis unters Dach (dort hängt die Revierkarte), Seiten nur brusthoch
	var back_h := 2.3
	BuildKit.box(self, Vector3(2.9, back_h, 0.04), Vector3(0, DECK + 0.06 + back_h * 0.5, -1.47), boards, true)
	for side: Array in [[Vector3(1.47, 0, 0), 90.0], [Vector3(-1.47, 0, 0), 90.0]]:
		var at: Vector3 = side[0]
		BuildKit.box(self, Vector3(2.9, wall_h, 0.04), at + Vector3(0, DECK + 0.06 + wall_h * 0.5, 0), boards, true, Vector3(0, side[1], 0))
		# Handlauf oben
		BuildKit.box(self, Vector3(3.0, 0.06, 0.1), at + Vector3(0, DECK + 0.06 + wall_h + 0.03, 0), planks, false, Vector3(0, side[1], 0))
	for s: float in [-1.0, 1.0]:
		BuildKit.box(self, Vector3(0.95, 0.06, 0.08), Vector3(s * 1.0, DECK + 0.98, 1.47), planks, true)
		BuildKit.box(self, Vector3(0.06, 0.9, 0.06), Vector3(s * 0.52, DECK + 0.51, 1.47), logs, false)
	# Dach: Pultdach auf vier Stützen, fest (man kann nicht hindurchspringen)
	var roof_y := DECK + 2.25
	BuildKit.box(self, Vector3(3.6, 0.08, 3.6), Vector3(0, roof_y, 0), BuildKit.tex_mat("shingles", 1.0), true, Vector3(10, 0, 0))
	BuildKit.box(self, Vector3(3.0, 0.1, 3.0), Vector3(0, roof_y - 0.12, 0), planks, true, Vector3(10, 0, 0))
	# Leiter auf der Vorderseite (+z)
	for s: float in [-1.0, 1.0]:
		BuildKit.box(self, Vector3(0.07, DECK + 1.0, 0.07), Vector3(s * 0.3, (DECK + 1.0) * 0.5, 1.62), logs, false)
	for k in 12:
		BuildKit.box(self, Vector3(0.6, 0.05, 0.05), Vector3(0, 0.3 + k * 0.36, 1.62), logs, false)
	var ladder := TowerLadder.new()
	ladder.name = "Ladder"
	ladder.bottom = Vector3(0, 0.1, 2.3)
	ladder.top = Vector3(0, DECK + 0.1, 0.9)
	add_child(ladder)
	# Oben: Kiste mit Vorräten, Tagebuch, Karte an der Rückwand
	var crate := BuildKit.tex_mat("planks_h", 0.4, Color(1.0, 0.95, 0.85))
	BuildKit.box(self, Vector3(0.6, 0.35, 0.4), Vector3(0.9, DECK + 0.24, -1.0), crate, true)
	_pickup("TowerFood", "food", 2, Vector3(0.75, DECK + 0.42, -1.0))
	_pickup("TowerBattery", "battery", 1, Vector3(1.05, DECK + 0.42, -1.0))
	_pickup("TowerWater", "water", 1, Vector3(-0.9, DECK + 0.06, -1.05))
	# Georg Wendts Diktiergerät und sein alter Laptop (Forschung: Aufnahmen, Auswertungsplatz)
	_pickup("TowerDictaphone", "dictaphone", 1, Vector3(0.35, DECK + 0.06, 0.55))
	_pickup("TowerLaptop", "old_laptop", 1, Vector3(-0.85, DECK + 0.06, -0.35))
	# Georg Wendts Fallen-Anleitung (Bauplan: Bärenfalle + Kleintierschlinge)
	PlaceKit.blueprint(self, "bp_traps", "Fallen-Anleitung", Vector3(0.25, DECK + 0.07, -1.05))
	var diary := ResearchNote.new()
	diary.name = "TowerDiary"
	diary.note_id = "ranger_note2"
	diary.anchor = Vector3(-0.6, DECK + 0.06, 0.4)
	add_child(diary)
	# Revierkarte an der Rückwand (nach innen gewandt)
	# Christian 17.12.: Wendts Forstkarte (Bild assets/textures/house/wendt_map.jpg) mit den drei eingekreisten Orten
	var map_mat := StandardMaterial3D.new()
	map_mat.albedo_texture = load(MAP_IMAGE)
	map_mat.roughness = 0.95
	map_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var map_quad := MeshInstance3D.new()
	map_quad.name = "WendtMap"
	var qm := QuadMesh.new()
	qm.size = Vector2(0.84, 0.84 * 1160.0 / 1440.0)
	map_quad.mesh = qm
	map_quad.material_override = map_mat
	map_quad.position = Vector3(0, DECK + 1.3, -1.423)
	add_child(map_quad)
	var map := ResearchNote.new()
	map.name = "TowerMap"
	map.note_id = "ranger_map"
	map.anchor = Vector3(0, DECK + 1.1, -1.3)
	map.hide_paper = true
	add_child(map)
	# Wendts Kontrollrunde: Blatt unter der Karte (führt zu den Meldekästen, Story-Spur)
	BuildKit.box(self, Vector3(0.21, 0.28, 0.008), Vector3(0.55, DECK + 1.15, -1.425), BuildKit.color_mat(Color(0.88, 0.86, 0.8), 0.9), false)
	BuildKit.box(self, Vector3(0.03, 0.03, 0.006), Vector3(0.55, DECK + 1.27, -1.42), BuildKit.color_mat(Color(0.75, 0.1, 0.08)), false)
	var round_note := ResearchNote.new()
	round_note.name = "TowerRound"
	round_note.note_id = "wendt_runde"
	round_note.anchor = Vector3(0.55, DECK + 1.0, -1.3)
	round_note.hide_paper = true
	add_child(round_note)
	_details()
	_blind()


# --- Ausguck (Christian 23.12.2026) -------------------------------------------------------------------------------

static var _tower: RangerTower


func _enter_tree() -> void:
	_tower = self


func _exit_tree() -> void:
	if _tower == self:
		_tower = null


## Steht dieser Punkt oben hinter dem gespannten Tuch? (Tarnung wie im Gebüsch, solange man still ist und kein Licht macht)
static func blind_covers(p: Vector3) -> bool:
	if _tower == null or not PlaceWork.all.has("hochsitz") or (PlaceWork.all["hochsitz"] as PlaceWork).step < 1:
		return false
	var q := _tower.to_local(p)
	return absf(q.x) < 1.5 and absf(q.z) < 1.5 and q.y > DECK - 0.3 and q.y < DECK + 2.0


## Höhere Brüstung mit Sehschlitz und Tuch, Wendts Spektiv auf dem Stativ. Ablauf: PlaceWork „hochsitz“.
func _blind() -> void:
	var boards := PlaceKit.mat("wood_old")
	var cloth := PlaceKit.mat("canvas")
	var blind := Node3D.new()
	blind.name = "Blind"
	add_child(blind)
	for sx: float in [-1.0, 1.0]:
		for k in 3:
			BuildKit.box(blind, Vector3(0.03, 0.14, 2.86), Vector3(sx * 1.44, DECK + 1.1 + k * 0.15, 0), boards, false, Vector3((k % 2) * 0.8 - 0.4, 0, 0))
		# Tuch von oben bis auf Augenhöhe, Schlitz dazwischen
		BuildKit.box(blind, Vector3(0.012, 0.36, 2.8), Vector3(sx * 1.43, DECK + 1.9, 0), cloth, false, Vector3(0, 0, sx * 3.0))
		BuildKit.box(blind, Vector3(0.95, 0.52, 0.03), Vector3(sx * 1.0, DECK + 1.26, 1.45), boards, false)
		BuildKit.box(blind, Vector3(0.95, 0.42, 0.012), Vector3(sx * 1.0, DECK + 1.82, 1.44), cloth, false)
		BuildKit.box(blind, Vector3(0.95, 0.5, 0.02), Vector3(sx * 1.0, DECK + 0.62, 1.46), cloth, false)
	# Spektiv: liegt unter der Bank, später auf dem Stativ an der Westseite
	var lying := Node3D.new()
	lying.name = "ScopeLying"
	lying.position = Vector3(0.35, DECK + 0.11, -1.2)
	lying.rotation_degrees = Vector3(0, 78, 0)
	add_child(lying)
	_spotting_scope(lying)
	var stand := Node3D.new()
	stand.name = "ScopeStand"
	stand.position = Vector3(-1.02, DECK + 0.06, 0.55)
	add_child(stand)
	var metal := PlaceDetail.col(Color(0.12, 0.13, 0.12), 0.5, 0.5)
	for k in 3:
		var a := TAU * k / 3.0 + 0.4
		BuildKit.beam_between(stand, Vector3(0, 1.28, 0), Vector3(cos(a) * 0.28, 0, sin(a) * 0.28), 0.022, metal)
	var tube := Node3D.new()
	tube.position = Vector3(0, 1.38, 0)
	tube.rotation_degrees = Vector3(-4, 90, 0)   # schaut nach Westen über die Hütte ins Tal
	stand.add_child(tube)
	_spotting_scope(tube)
	var work := PlaceWork.add(self, "BlindWork", "hochsitz", Vector3(-1.15, DECK + 0.95, -0.2), Vector3(0.45, 0.75, 1.0))
	var look := Lookout.new()
	look.name = "Lookout"
	look.position = stand.position + Vector3(0, 1.05, 0)
	add_child(look)
	Shelter.add(self, AABB(Vector3(-1.5, DECK - 0.1, -1.5), Vector3(3.0, 2.4, 3.0)), "hochsitz")
	var apply := func() -> void:
		blind.visible = work.step >= 1
		lying.visible = not work.is_done()
		stand.visible = work.is_done()
		PlaceBenefits.set_active(look, work.is_done())
	work.changed.connect(apply)
	apply.call()


## Altes Spektiv (Blick nach −z, Okular bei +z), etwa 38 cm lang
static func _spotting_scope(n: Node3D) -> void:
	var green := PlaceDetail.col(Color(0.16, 0.22, 0.15), 0.55, 0.2)
	var black := PlaceDetail.col(Color(0.05, 0.05, 0.05), 0.5, 0.3)
	BuildKit.cylinder(n, 0.045, 0.2, Vector3(0, 0, -0.11), green, false, Vector3(90, 0, 0), 0.038, 14)
	BuildKit.cylinder(n, 0.05, 0.05, Vector3(0, 0, -0.22), black, false, Vector3(90, 0, 0), -1.0, 14)
	BuildKit.cylinder(n, 0.036, 0.003, Vector3(0, 0, -0.246), BuildKit.color_mat(Color(0.12, 0.16, 0.22), 0.05, 0.6), false, Vector3(90, 0, 0), -1.0, 14)
	BuildKit.cylinder(n, 0.03, 0.12, Vector3(0, 0, 0.05), green, false, Vector3(90, 0, 0), -1.0, 12)
	BuildKit.cylinder(n, 0.024, 0.06, Vector3(0, 0, 0.13), black, false, Vector3(90, 0, 0), 0.028, 12)
	BuildKit.box(n, Vector3(0.03, 0.05, 0.08), Vector3(0, -0.055, -0.05), black, false)


## [E] durchs Spektiv schauen (Text: ValleyWatch.lookout)
class Lookout extends Interactable:
	func _ready() -> void:
		var area := Area3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.6, 0.6, 0.6)
		cs.shape = sh
		cs.position = Vector3(0, 0.3, 0)
		area.add_child(cs)
		add_child(area)

	func get_prompt(_p: Node) -> String:
		return "[E] Durchs Spektiv ins Tal schauen"

	func interact(_p: Node) -> void:
		if ValleyWatch.current:
			EventBus.notify(ValleyWatch.current.lookout(TimeManager.get_total_hours()), 6.0)


## Lebendige Orte: Sitzbrett mit Kissen, Thermoskanne, Patronenschachtel-Dose als Aschenbecher, Geweih am Pfosten,
## Schild „Jagdliche Einrichtung“, Salzlecke und Futterraufe in Sichtweite, Laub und Zweige.
func _details() -> void:
	var wood := PlaceKit.mat("wood_old")
	BuildKit.box(self, Vector3(1.8, 0.05, 0.35), Vector3(0, DECK + 0.5, -1.2), wood, false)
	for sx: float in [-0.8, 0.8]:
		BuildKit.box(self, Vector3(0.06, 0.45, 0.3), Vector3(sx, DECK + 0.28, -1.2), wood, false)
	BuildKit.box(self, Vector3(0.45, 0.06, 0.32), Vector3(-0.3, DECK + 0.55, -1.2), PlaceKit.mat("cloth"), false)
	BuildKit.cylinder(self, 0.045, 0.3, Vector3(0.62, DECK + 0.675, -1.2), PlaceDetail.col(Color(0.15, 0.3, 0.2), 0.4, 0.5), false, Vector3.ZERO, -1.0, 10)
	BuildKit.cylinder(self, 0.04, 0.03, Vector3(-1.47, DECK + 1.085, -0.4), PlaceKit.mat("rust"), false, Vector3.ZERO, -1.0, 10)
	# Geweih am Pfosten (Christians Modell 11.12.): aufgerichtet, Schädel unten am Brett
	var ant := Vector3(-0.62, DECK + 1.85, -1.44)
	BuildKit.box(self, Vector3(0.22, 0.28, 0.03), ant, wood, false)
	var trophy := Node3D.new()
	trophy.name = "Antler"
	trophy.position = ant + Vector3(0, 0.13, 0.02)
	trophy.basis = Basis(Vector3(0, 0, 1), PI) * Basis(Vector3(1, 0, 0), PI * 0.5) * Basis.from_scale(Vector3.ONE * 0.62)
	add_child(trophy)
	VehicleModel.build(trophy, "antler", false)
	# Wendts Whiteboard an der Rückwand rechts oben, grau und verschmiert (Christian 11.12.: etwas dunkler)
	PropMeshes.whiteboard(self, Vector3(0.88, DECK + 1.78, -1.448), 0.0, 0.6, false, 0.55)
	var sp := Vector3(1.9, 0, 2.6)
	BuildKit.box(self, Vector3(0.08, 1.3, 0.08), sp + Vector3(0, 0.65, 0), wood, true)
	PlaceDetail.sign(self, "Jagdliche Einrichtung\nBetreten verboten!\nRevier Finsterau", sp + Vector3(0, 1.15, 0.05), Vector2(0.45, 0.3), 0.0, Color(0.92, 0.9, 0.82), Color(0.25, 0.15, 0.05), 24)
	# Salzlecke und Futterraufe auf der Lichtung vor dem Hochsitz (+z)
	var sl := Vector3(-3.0, 0, 9.0)
	sl.y = _gy(sl.x, sl.z)
	BuildKit.cylinder(self, 0.08, 1.6, sl + Vector3(0, 0.6, 0), PlaceKit.mat("bark"), true, Vector3.ZERO, 0.07, 8)
	BuildKit.box(self, Vector3(0.18, 0.12, 0.18), sl + Vector3(0, 1.45, 0), PlaceDetail.col(Color(0.82, 0.78, 0.72), 0.8), false)
	var fr := Vector3(3.0, 0, 11.0)
	fr.y = _gy(fr.x, fr.z)
	_feeding_rack(fr)
	_wendt_corner()


## Rehfutterraufe (Christian 14.12.: „schön machen“): vier Rundholzpfosten mit Rinde und Kopfbändern, Satteldach aus Schindeln
## mit Windbrettern und Firstbrett, darunter die V-förmige Heuraufe aus Rundstäben, prall mit Heu gefüllt (Halme stehen heraus),
## seitlich zwei Futtertröge, Heu am Boden, Rehspuren.
func _feeding_rack(fr: Vector3) -> void:
	var rack := Node3D.new()
	rack.name = "FeedingRack"
	rack.position = fr
	rack.rotation_degrees.y = 200.0     # Raufe zeigt mit der Breitseite zum Hochsitz
	add_child(rack)
	var bark := PlaceKit.mat("bark")
	var wood := PlaceKit.mat("wood_old")
	var board := PlaceKit.mat("wood")
	var hay := PlaceDetail.col(Color(0.6, 0.5, 0.28), 1.0)
	var hay_dark := PlaceDetail.col(Color(0.45, 0.38, 0.2), 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var hx := 1.15
	var hz := 0.75
	var eave := 1.7
	var ridge := 2.45
	# Pfosten: jeder steht auf seinem eigenen Boden
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var lp := Vector3(sx * hx, 0, sz * hz)
			var w := rack.global_transform * lp if rack.is_inside_tree() else lp
			var gy := (Terrain.height_at(w.x, w.z) - rack.global_position.y) if rack.is_inside_tree() else 0.0
			var hgt := eave - gy + 0.25
			BuildKit.cylinder(rack, 0.075, hgt, Vector3(lp.x, gy + hgt * 0.5 - 0.15, lp.z), bark, true, Vector3.ZERO, 0.065, 9)
			# Kopfbänder schräg zum Rähm
			BuildKit.beam_between(rack, Vector3(lp.x, eave - 0.45, lp.z), Vector3(lp.x - sx * 0.35, eave, lp.z), 0.05, wood)
	# Rähm (Längsbalken oben) und Querbalken
	for sz: float in [-1.0, 1.0]:
		BuildKit.box(rack, Vector3(hx * 2.0 + 0.4, 0.12, 0.12), Vector3(0, eave, sz * hz), wood, false)
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(rack, Vector3(0.1, 0.1, hz * 2.0 + 0.2), Vector3(sx * hx, eave + 0.1, 0), wood, false)
		BuildKit.gable(rack, hz * 2.0 + 0.5, ridge - eave - 0.06, 0.04, Vector3(sx * (hx + 0.02), eave + 0.06, 0), 90.0, board)
	# Dach: Schindeln, Überstand, Windbretter, Firstbrett
	var roof := PlaceKit.mat("shingles")
	var rise := ridge - eave
	var run := hz + 0.45
	var slope := sqrt(run * run + rise * rise) + 0.05
	var ang := rad_to_deg(atan2(rise, run))
	for sz: float in [-1.0, 1.0]:
		BuildKit.box(rack, Vector3(hx * 2.0 + 0.9, 0.06, slope), Vector3(0, eave + rise * 0.5 + 0.08, sz * run * 0.5), roof, false, Vector3(sz * ang, 0, 0))
		for sx: float in [-1.0, 1.0]:
			BuildKit.box(rack, Vector3(0.04, 0.16, slope), Vector3(sx * (hx + 0.46), eave + rise * 0.5 + 0.06, sz * run * 0.5), board, false, Vector3(sz * ang, 0, 0))
	BuildKit.box(rack, Vector3(hx * 2.0 + 0.95, 0.06, 0.24), Vector3(0, ridge + 0.13, 0), wood, false)
	# Heuraufe: V aus Rundstäben zwischen zwei Brett-Seitenteilen
	var top_y := 1.5
	var bot_y := 0.72
	var top_w := 0.5
	for sx: float in [-1.0, 1.0]:
		var side := Node3D.new()
		side.position = Vector3(sx * (hx - 0.12), 0, 0)
		side.rotation_degrees.y = 90.0
		rack.add_child(side)
		HandKit.extrude(side, PackedVector2Array([Vector2(-top_w - 0.06, top_y + 0.04), Vector2(top_w + 0.06, top_y + 0.04), Vector2(0.08, bot_y - 0.06), Vector2(-0.08, bot_y - 0.06)]), 0.025, board)
	var n := 16
	for k in n:
		var x := lerpf(-hx + 0.2, hx - 0.2, (k + 0.5) / n)
		for sz: float in [-1.0, 1.0]:
			BuildKit.beam_between(rack, Vector3(x, top_y, sz * top_w), Vector3(x, bot_y, sz * 0.06), 0.017, wood)
	for sz: float in [-1.0, 1.0]:
		BuildKit.box(rack, Vector3(hx * 2.0 - 0.15, 0.06, 0.06), Vector3(0, top_y, sz * top_w), wood, false)
	BuildKit.box(rack, Vector3(hx * 2.0 - 0.15, 0.05, 0.14), Vector3(0, bot_y - 0.02, 0), wood, false)
	# Heu im V: Füllung + herausstehende Halme
	var fill := Node3D.new()
	fill.rotation_degrees.y = 90.0
	rack.add_child(fill)
	var hay_mesh := HandKit.extrude(fill, PackedVector2Array([Vector2(-top_w + 0.04, top_y - 0.02), Vector2(-0.2, top_y + 0.14), Vector2(0.15, top_y + 0.17), Vector2(top_w - 0.04, top_y - 0.02), Vector2(0.03, bot_y + 0.04), Vector2(-0.03, bot_y + 0.04)]), hx - 0.18, hay)
	var _h := hay_mesh
	for k in 70:
		var x := rng.randf_range(-hx + 0.25, hx - 0.25)
		var t := rng.randf()
		var sz := -1.0 if k % 2 == 0 else 1.0
		var y := lerpf(top_y + 0.05, bot_y + 0.1, t * 0.8)
		var z := sz * lerpf(top_w, 0.06, t * 0.8)
		var len := rng.randf_range(0.12, 0.32)
		BuildKit.box(rack, Vector3(0.012, len, 0.012), Vector3(x, y, z + sz * len * 0.25), hay if k % 3 else hay_dark, false, Vector3(sz * rng.randf_range(30, 70), rng.randf() * 40.0, rng.randf_range(-25, 25)))
	# Futtertröge an beiden Seiten
	for sz: float in [-1.0, 1.0]:
		var tz := sz * 0.55
		BuildKit.box(rack, Vector3(hx * 2.0 - 0.1, 0.04, 0.34), Vector3(0, 0.5, tz), board, true)
		BuildKit.box(rack, Vector3(hx * 2.0 - 0.1, 0.18, 0.03), Vector3(0, 0.58, tz + sz * 0.17), board, false)
		BuildKit.box(rack, Vector3(hx * 2.0 - 0.1, 0.1, 0.03), Vector3(0, 0.54, tz - sz * 0.17), board, false)
		for k in 22:
			BuildKit.box(rack, Vector3(0.012, 0.012, rng.randf_range(0.15, 0.3)), Vector3(rng.randf_range(-hx + 0.15, hx - 0.15), 0.535, tz + rng.randf_range(-0.1, 0.1)), hay, false, Vector3(rng.randf_range(-15, 15), rng.randf() * 180.0, 0))
	for sx: float in [-1.0, 1.0]:
		BuildKit.box(rack, Vector3(0.05, 0.5, 0.05), Vector3(sx * (hx - 0.12), 0.25, 0.55), wood, false)
		BuildKit.box(rack, Vector3(0.05, 0.5, 0.05), Vector3(sx * (hx - 0.12), 0.25, -0.55), wood, false)
	BuildKit.collider_box(rack, Vector3(hx * 2.0, 1.0, 1.2), Vector3(0, 1.0, 0))
	# Heu am Boden, Rehspuren rundum
	var ground := func(lx: float, lz: float) -> float:
		if not rack.is_inside_tree():
			return 0.0
		var w := rack.global_transform * Vector3(lx, 0, lz)
		return Terrain.height_at(w.x, w.z) - rack.global_position.y
	for k in 30:
		var lx := rng.randf_range(-1.4, 1.4)
		var lz := rng.randf_range(-1.1, 1.1)
		BuildKit.box(rack, Vector3(0.012, 0.012, rng.randf_range(0.15, 0.35)), Vector3(lx, ground.call(lx, lz) + 0.02, lz), hay, false, Vector3(0, rng.randf() * 180.0, 0))
	var hoof := PlaceDetail.col(Color(0.1, 0.09, 0.08), 0.9)
	for trail in 3:
		var a := rng.randf() * TAU
		var dir := Vector2(cos(a), sin(a))
		for k in 9:
			var c := Vector2(0, 0.9 * (-1.0 if trail % 2 == 0 else 1.0)) + dir * (0.8 + k * 0.45) + dir.orthogonal() * (0.08 if k % 2 == 0 else -0.08)
			for hp: float in [-0.025, 0.025]:
				var q := c + dir.orthogonal() * hp
				BuildKit.box(rack, Vector3(0.025, 0.004, 0.06), Vector3(q.x, ground.call(q.x, q.y) + 0.03, q.y), hoof, false, Vector3(0, rad_to_deg(atan2(dir.x, dir.y)), 0))


## Mittelpunkt des Pfostens (sx, sz) auf Höhe y – die Pfosten stehen leicht schräg.
func _leg_point(sx: float, sz: float, y: float) -> Vector3:
	var ph := DECK + (2.15 if sz > 0.0 else 2.6)
	var center := Vector3(sx * 1.35, ph * 0.5 - 0.3, sz * 1.35)
	var axis := Basis.from_euler(Vector3(deg_to_rad(sz * -3.0), 0, deg_to_rad(sx * 3.0))) * Vector3.UP
	return center + axis * ((y - center.y) / axis.y)


## Rundholz von a nach b.
func _beam(a: Vector3, b: Vector3, mat: Material) -> void:
	var mi := BuildKit.cylinder(self, 0.055, a.distance_to(b), (a + b) * 0.5, mat, false, Vector3.ZERO, -1.0, 6)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x, y, x.cross(y).normalized())


func _pickup(n: String, item: String, amount: int, at: Vector3) -> void:
	var p := ItemPickup.new()
	p.name = n
	p.item_id = item
	p.amount = amount
	p.per_take = amount
	p.collider_size = Vector3(0.3, 0.2, 0.3)
	p.collider_offset = at + Vector3(0, 0.1, 0)
	add_child(p)
	var v := Node3D.new()
	p.add_child(v)
	match item:
		"food":
			Icons.food_can(v, at, 0.042, 0.11)
		"water":
			PropMeshes.water_bottle(v, at, 0.0, 0.78)
		"battery":
			VehicleModel.prop(v, "car_battery", at, 0.3)
		"old_laptop":
			var dark := BuildKit.color_mat(Color(0.12, 0.12, 0.13), 0.5)
			BuildKit.box(v, Vector3(0.34, 0.025, 0.24), at + Vector3(0, 0.012, 0), dark, false)
			BuildKit.box(v, Vector3(0.34, 0.22, 0.015), at + Vector3(0, 0.12, -0.115), dark, false, Vector3(-15, 0, 0))
		"dictaphone":
			HandItems.place(v, "dictaphone", at, 30.0, true)
		_:
			BuildKit.box(v, Vector3(0.12, 0.08, 0.07), at + Vector3(0, 0.04, 0), BuildKit.color_mat(Color(0.15, 0.15, 0.15)), false)
	p.visuals.append(v)



func _gy(x: float, z: float) -> float:
	# Der Hochsitz steht gedreht: die Stelle erst in Weltkoordinaten umrechnen (18.12.: vorher ohne Drehung → am Hang
	# schwebten Zweige, Salzlecke, Stäbe oder steckten im Boden)
	if not is_inside_tree():
		return 0.0
	var w := to_global(Vector3(x, 0, z))
	return Terrain.height_at(w.x, w.z) - global_position.y


## Christian 14.12. („mit Liebe“): Wendts Ecke unter dem Hochsitz. Holzstapel unter einer Plane, Benzinkanister,
## Fahrrad mit Gepäckträger an den Pfosten gelehnt, Sitzkissen auf der Leiter vergessen, Wildkamera an der Fichte
## gegenüber (aufgebrochen), Schussschneise mit rot-weißen Markierungsstäben, abgeschnittene Fichtenzweige als Pirschpfad.
func _wendt_corner() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8121
	var wood := PlaceKit.mat("wood_old")
	# Christian 17.12.: Holzunterstand (Pultdach aus Brettern mit Plane, vier Rundholzpfosten) statt Plane auf dem Holz
	var wp := Vector3(-2.6, _gy(-2.6, -0.9), -0.9)
	var shelter := Node3D.new()
	shelter.name = "WoodShelter"
	shelter.position = wp
	add_child(shelter)
	var post_m := PlaceKit.mat("bark")
	var roof_lo := 1.25
	var roof_hi := 1.6
	for c: Vector2 in [Vector2(-0.95, -0.5), Vector2(0.95, -0.5), Vector2(-0.95, 0.5), Vector2(0.95, 0.5)]:
		var h := (roof_hi if c.y < 0.0 else roof_lo) + 0.15 - (_gy(wp.x + c.x, wp.z + c.y) - wp.y)
		var gy := _gy(wp.x + c.x, wp.z + c.y) - wp.y
		BuildKit.cylinder(shelter, 0.05, h, Vector3(c.x, gy + h * 0.5 - 0.15, c.y), post_m, true, Vector3.ZERO, 0.045, 7)
	# Pfetten und Pultdach (hinten hoch, vorn niedrig)
	for zz: float in [-0.5, 0.5]:
		BuildKit.box(shelter, Vector3(2.15, 0.08, 0.08), Vector3(0, (roof_hi if zz < 0.0 else roof_lo), zz), wood, false)
	var slope := rad_to_deg(atan2(roof_hi - roof_lo, 1.0))
	for k in 9:
		BuildKit.box(shelter, Vector3(0.24, 0.025, 1.35), Vector3(-1.0 + k * 0.25, (roof_hi + roof_lo) * 0.5 + 0.06, 0.0), wood, false, Vector3(slope, 0, 0))
	var tarp := PlaceDetail.col(Color(0.16, 0.24, 0.16), 0.8)
	tarp.cull_mode = BaseMaterial3D.CULL_DISABLED
	BuildKit.box(shelter, Vector3(1.7, 0.01, 1.2), Vector3(0.1, (roof_hi + roof_lo) * 0.5 + 0.085, 0.0), tarp, false, Vector3(slope, 0, 3))
	for sx: float in [-0.7, 0.75]:
		BuildKit.sphere(shelter, 0.07, Vector3(sx, (roof_hi + roof_lo) * 0.5 + 0.13, 0.15), PlaceKit.mat("stone"), Vector3(1.2, 0.7, 1.0), 6)
	# Rückwand aus Schwartlingen, Unterlage aus zwei Balken, darauf das Holz
	for k in 5:
		BuildKit.box(shelter, Vector3(1.95, 0.2, 0.025), Vector3(0, 0.15 + k * 0.24, -0.53), wood, false, Vector3(0, 0, (k % 2) * 1.5 - 0.7))
	for zz: float in [-0.25, 0.2]:
		BuildKit.box(shelter, Vector3(1.9, 0.08, 0.08), Vector3(0, 0.04, zz), wood, false)
	# Christian 27.12.: die Scheite schwebten einzeln nebeneinander – jetzt dicht an dicht, jede Lage liegt in den Mulden der unteren,
	# zwei Reihen hintereinander, damit der Stapel auf beiden Balken aufliegt
	const WR := 0.078
	var stack: Array[Transform3D] = []
	for row in 5:
		for k in 11 - row % 2:
			for back in 2:
				stack.append(PropMeshes.firewood_xf(Vector3(-0.82 + k * WR * 2.1 + (row % 2) * WR * 1.05, 0.08 + WR + row * WR * 1.76, 0.17 - back * 0.4 + rng.randf_range(-0.015, 0.015)),
						0.39, WR, rng.randf() * 180.0, 90.0))
	PropMeshes.firewood_stack(shelter, stack)
	var sb := StaticBody3D.new()
	sb.name = "WoodShelterBody"
	shelter.add_child(sb)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(2.0, 0.85, 0.9)
	cs.shape = bx
	cs.position = Vector3(0, 0.42, -0.05)
	sb.add_child(cs)
	# Benzinkanister
	var kp := Vector3(-1.5, _gy(-1.5, 0.5), 0.5)
	BuildKit.box(self, Vector3(0.18, 0.34, 0.3), kp + Vector3(0, 0.17, 0), PlaceDetail.col(Color(0.18, 0.3, 0.16), 0.5, 0.3), true, Vector3(0, 25, 0))
	BuildKit.cylinder(self, 0.025, 0.05, kp + Vector3(0.0, 0.37, 0.08), PlaceDetail.col(Color(0.1, 0.1, 0.1)), false, Vector3(0, 0, 0), -1.0, 8)
	# Fahrrad (Christians Modell 17.12.) unter dem Hochsitz an den Pfosten gelehnt
	var bike := Node3D.new()
	bike.name = "WendtBike"
	bike.position = Vector3(1.75, _gy(1.75, 0.0), 0.0)
	bike.rotation_degrees = Vector3(11, 90, 0)
	add_child(bike)
	VehicleModel.build(bike, "bicycle")
	BuildKit.collider_box(bike, Vector3(0.3, 0.9, 1.5), Vector3(0, 0.45, 0))
	# (Sitzkissen an der Leiter entfernt – es schwebte vor der Sprosse, Christian 18.12.)
	# Wildkamera an einem Baumstamm gegenüber, Deckel offen
	var tp := Vector3(-4.5, _gy(-4.5, 6.0), 6.0)
	BuildKit.cylinder(self, 0.2, 4.0, tp + Vector3(0, 2.0, 0), PlaceKit.mat("bark"), true, Vector3.ZERO, 0.16, 10)
	var cam := Node3D.new()
	cam.position = tp + Vector3(0.12, 1.3, -0.17)
	cam.rotation_degrees.y = 210.0
	add_child(cam)
	var camo := PlaceDetail.col(Color(0.28, 0.26, 0.18), 0.8)
	BuildKit.box(cam, Vector3(0.11, 0.16, 0.08), Vector3.ZERO, camo, false)
	BuildKit.cylinder(cam, 0.022, 0.02, Vector3(0, 0.02, -0.045), PlaceDetail.col(Color(0.05, 0.05, 0.06), 0.2), false, Vector3(90, 0, 0), -1.0, 10)
	BuildKit.box(cam, Vector3(0.1, 0.15, 0.015), Vector3(-0.09, 0, 0.04), camo, false, Vector3(0, -70, 0))
	HandKit.tube(self, HandKit.arc(tp + Vector3(0, 1.3, 0), 0.215, 0, 360, 16, Vector3.RIGHT, Vector3.BACK), 0.01, PlaceDetail.col(Color(0.15, 0.15, 0.12)), 4)
	PlaceKit.inspect(self, "TrailCamLook", "[E] Wildkamera ansehen",
			"Wendts Wildkamera. Jemand hat sie aufgebrochen, die Speicherkarte fehlt. Die Linse ist von innen beschlagen, als hätte etwas ganz nah davor geatmet.",
			cam.position, Vector3(0.6, 0.6, 0.6))
	# Schussschneise: rot-weiße Stäbe in einer Linie zur Lichtung
	# Christian 17.12.: standen quer über dem Weg zum Hochsitz – jetzt seitlich nach Osten, nie auf einem Weg
	for k in 5:
		var z := 2.5 + k * 2.6
		var x := 6.5 + k * 1.9
		var wpos := to_global(Vector3(x, 0, z))
		if Forest.on_trail(wpos.x, wpos.z, 1.2):
			continue
		var y := _gy(x, z)
		for h in 4:
			BuildKit.cylinder(self, 0.018, 0.25, Vector3(x, y + 0.125 + h * 0.25, z), PlaceDetail.col(Color(0.85, 0.1, 0.08) if h % 2 == 0 else Color(0.92, 0.9, 0.86)),
					false, Vector3.ZERO, -1.0, 6)
	# Pirschpfad: abgeschnittene Fichtenzweige am Boden, damit es nicht knackt
	var twig := PlaceDetail.col(Color(0.1, 0.18, 0.1), 1.0)
	for k in 16:
		var z := 2.6 - k * 0.7
		var x := 0.2 + sin(k * 0.6) * 0.4 - 0.2
		# liegt am Hang an: Neigung aus den Höhen an beiden Enden des Zweigs
		var yaw := rng.randf_range(-40.0, 40.0)
		var ax := Vector3(cos(deg_to_rad(yaw)), 0, -sin(deg_to_rad(yaw))) * 0.27
		var h0 := _gy(x - ax.x, z - 4.0 - ax.z)
		var h1 := _gy(x + ax.x, z - 4.0 + ax.z)
		BuildKit.box(self, Vector3(0.55, 0.03, 0.22), Vector3(x, (h0 + h1) * 0.5 + 0.025, z - 4.0), twig, false, Vector3(0, yaw, rad_to_deg(atan2(h1 - h0, 0.54))))
