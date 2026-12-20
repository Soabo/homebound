class_name TrailCamMount
extends Interactable
## Die eigene Wildkamera am Tor (Christian 20.12.2026): hängt an einem Pfosten neben der Zufahrt. E = Karte auslesen,
## R halten = abnehmen (gibt das Bauteil „trail_cam“, das man überall wieder aufstellen kann). Logik: TrailCams.

var _vis: Node3D
var _body: StaticBody3D


func _ready() -> void:
	_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.3, 1.4, 0.3)
	cs.shape = sh
	cs.position = Vector3(0, 0.7, 0)
	_body.add_child(cs)
	add_child(_body)
	rebuild()


## Linse (Blick nach +z)
func lens() -> Transform3D:
	return global_transform * Transform3D(Basis(), Vector3(0, 1.12, 0.1))


func rebuild() -> void:
	if _vis:
		_vis.queue_free()
	_vis = Node3D.new()
	add_child(_vis)
	var post := Look.photo_mat(BuildKit.tex_mat("logs", 0.8), "logs", 1.0, Color(0.6, 0.52, 0.44))
	BuildKit.cylinder(_vis, 0.06, 1.35, Vector3(0, 0.675, 0), post, false, Vector3.ZERO, 0.055, 8)
	var taken := TrailCams.current != null and TrailCams.current.home_taken
	(_body.get_child(0) as CollisionShape3D).disabled = taken
	if taken:
		# nur der Gurt hängt noch
		BuildKit.box(_vis, Vector3(0.13, 0.03, 0.13), Vector3(0, 1.1, 0), BuildKit.color_mat(Color(0.1, 0.1, 0.08), 0.9), false)
		return
	build_camera(_vis, Vector3(0, 1.12, 0.06))


## Das Kameragehäuse (auch für das Bauteil): Tarnfarbe, Linse, Infrarot-Feld, Gurt. pos = Mitte, Blick +z.
static func build_camera(parent: Node3D, pos: Vector3) -> void:
	var camo := BuildKit.color_mat(Color(0.2, 0.24, 0.16), 0.9)
	var dark := BuildKit.color_mat(Color(0.05, 0.05, 0.05), 0.4)
	BuildKit.box(parent, Vector3(0.12, 0.17, 0.07), pos, camo, false)
	BuildKit.box(parent, Vector3(0.05, 0.04, 0.072), pos + Vector3(0.02, -0.04, 0), BuildKit.color_mat(Color(0.3, 0.26, 0.16), 0.9), false)
	BuildKit.cylinder(parent, 0.022, 0.012, pos + Vector3(0, 0.03, 0.038), dark, false, Vector3(90, 0, 0), -1.0, 10)
	BuildKit.box(parent, Vector3(0.08, 0.035, 0.006), pos + Vector3(0, -0.03, 0.036), BuildKit.color_mat(Color(0.12, 0.02, 0.02), 0.2), false)
	BuildKit.box(parent, Vector3(0.15, 0.03, 0.15), pos + Vector3(0, 0.0, -0.06), BuildKit.color_mat(Color(0.1, 0.1, 0.08), 0.9), false)


func get_prompt(_p: Node) -> String:
	var t := TrailCams.current
	if t == null or t.home_taken:
		return ""
	var n := t.pending("home")
	if n > 0:
		return "[E] Wildkamera – Karte auslesen (%d neue%s)" % [n, "s Bild" if n == 1 else " Bilder"]
	return "[E] Wildkamera – Bilder ansehen"


func interact(_p: Node) -> void:
	var t := TrailCams.current
	if t and not t.home_taken:
		t.read_cam("home", String(TrailCams.data()["home"].get("name", "Tor")), lens())


func get_secondary_prompt(_p: Node) -> String:
	var t := TrailCams.current
	return "" if t == null or t.home_taken else "[R halten] Abnehmen und mitnehmen"


func dismantle_hold() -> bool:
	return TrailCams.current != null and not TrailCams.current.home_taken


func secondary_interact(_p: Node) -> void:
	var t := TrailCams.current
	if t == null or t.home_taken:
		return
	if Inventory.add("trail_cam", 1) <= 0:
		EventBus.notify("Dafür ist kein Platz mehr.", 2.0)
		return
	if t.pending("home") > 0:
		EventBus.notify("Erst die Karte auslesen.", 2.0)
		Inventory.remove("trail_cam", 1)
		return
	t.home_taken = true
	EventBus.notify("Wildkamera abgenommen. Ich kann sie woanders aufstellen.", 3.0)
	SoundBank.play_at(self, "pickup", global_position + Vector3(0, 1.1, 0), -4.0)
	rebuild()
