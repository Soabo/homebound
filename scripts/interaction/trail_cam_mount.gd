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
	if TrailCams.current:
		TrailCams.current.sync_heads.call_deferred()


## Das Kameragehäuse (auch für das Bauteil): Tarnfarbe, Linse, Infrarot-Feld, Gurt. pos = Mitte, Blick +z.
## Alles hängt an „CamHead“ (Drehpunkt = Pfosten), damit es verdreht oder zerschlagen werden kann. radio = mit Antenne
static func build_camera(holder: Node3D, at: Vector3, radio: bool = false) -> void:
	var parent := Node3D.new()
	parent.name = "CamHead"
	parent.position = Vector3(at.x, at.y, at.z - 0.06)
	holder.add_child(parent)
	var pos := Vector3(0, 0, 0.06)
	var camo := BuildKit.color_mat(Color(0.2, 0.24, 0.16), 0.9)
	var dark := BuildKit.color_mat(Color(0.05, 0.05, 0.05), 0.4)
	BuildKit.box(parent, Vector3(0.12, 0.17, 0.07), pos, camo, false)
	BuildKit.box(parent, Vector3(0.05, 0.04, 0.072), pos + Vector3(0.02, -0.04, 0), BuildKit.color_mat(Color(0.3, 0.26, 0.16), 0.9), false)
	BuildKit.cylinder(parent, 0.022, 0.012, pos + Vector3(0, 0.03, 0.038), dark, false, Vector3(90, 0, 0), -1.0, 10)
	BuildKit.box(parent, Vector3(0.08, 0.035, 0.006), pos + Vector3(0, -0.03, 0.036), BuildKit.color_mat(Color(0.12, 0.02, 0.02), 0.2), false)
	BuildKit.box(parent, Vector3(0.15, 0.03, 0.15), pos + Vector3(0, 0.0, -0.06), BuildKit.color_mat(Color(0.1, 0.1, 0.08), 0.9), false)
	if radio:
		BuildKit.cylinder(parent, 0.006, 0.2, pos + Vector3(0.05, 0.17, -0.01), dark, false, Vector3(0, 0, -6), 0.004, 6)
		BuildKit.box(parent, Vector3(0.05, 0.03, 0.03), pos + Vector3(0.045, 0.075, -0.03), dark, false)
	# eingeschlagen: dunkles Loch statt der Linse, Splitter, ein Draht hängt heraus
	var sm := Node3D.new()
	sm.name = "Smashed"
	sm.visible = false
	parent.add_child(sm)
	var hole := BuildKit.color_mat(Color(0.01, 0.01, 0.01), 1.0)
	BuildKit.box(sm, Vector3(0.075, 0.07, 0.012), pos + Vector3(0.004, 0.022, 0.036), hole, false, Vector3(0, 0, 24))
	var shard := BuildKit.color_mat(Color(0.5, 0.55, 0.58), 0.1, 0.2)
	for k in 5:
		BuildKit.box(sm, Vector3(0.014, 0.03, 0.002), pos + Vector3(cos(k * 1.3) * 0.036, 0.022 + sin(k * 1.3) * 0.034, 0.046), shard, false, Vector3(k * 14 - 20, 20, k * 74))
	var wire := BuildKit.color_mat(Color(0.5, 0.08, 0.05), 0.6)
	BuildKit.cylinder(sm, 0.0025, 0.11, pos + Vector3(-0.01, -0.03, 0.05), wire, false, Vector3(14, 0, 8), -1.0, 5)


func get_prompt(_p: Node) -> String:
	var t := TrailCams.current
	if t == null or t.home_taken:
		return ""
	return t.prompt_for("home")


func interact(_p: Node) -> void:
	var t := TrailCams.current
	if t and not t.home_taken:
		t.use("home")


func get_secondary_prompt(_p: Node) -> String:
	var t := TrailCams.current
	return "" if t == null or t.home_taken else "[R halten] Abnehmen und mitnehmen"


func dismantle_hold() -> bool:
	return TrailCams.current != null and not TrailCams.current.home_taken


func secondary_interact(_p: Node) -> void:
	var t := TrailCams.current
	if t == null or t.home_taken:
		return
	if bool((t.faults.get("home", {}) as Dictionary).get("broken", false)):
		EventBus.notify("Die ist hinüber. Erst flicken.", 2.0)
		return
	if Inventory.add("trail_cam", 1) <= 0:
		EventBus.notify("Dafür ist kein Platz mehr.", 2.0)
		return
	if t.pending("home") > 0:
		EventBus.notify("Erst die Karte auslesen.", 2.0)
		Inventory.remove("trail_cam", 1)
		return
	t.home_taken = true
	t.faults.erase("home")
	EventBus.notify("Wildkamera abgenommen. Ich kann sie woanders aufstellen.", 3.0)
	SoundBank.play_at(self, "pickup", global_position + Vector3(0, 1.1, 0), -4.0)
	rebuild()
