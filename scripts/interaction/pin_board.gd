class_name PinBoard
extends Interactable
## Die Pinnwand in der Stube (Christian 02.01.2027: „Post-its … Journal“), an der Wand über dem Schreibtisch. Wichtige Funde heftet
## Christian selbst an, wenn er davorsteht; der rote Faden verbindet, was zusammengehört, der gelbe Zettel sagt, was als Nächstes ansteht.
## Plätze, Fäden und Fragen: data/story/pinboard.json. Das Bild auf dem Brett ist dieselbe Zeichnung wie groß (PinBoardView).

const WIDTH := 1.5
const HEIGHT := WIDTH * 1000.0 / 1760.0
## Neu zeichnen nur, wenn der Spieler das Brett überhaupt sehen kann
const NEAR := 14.0

static var current: PinBoard

var pinned: Array = []         ## angeheftete Notizen
var hinted := false            ## „hänge ich an die Pinnwand“ schon gedacht
var picture: StandardMaterial3D
var _dirty := true
var _busy := false
var _painted := ""
var _t := 0.0


func _ready() -> void:
	name = "PinBoard"
	current = self
	add_to_group("persistent")
	# Brett steht senkrecht, Bild nach lokal +z
	var wood := Look.photo_mat(BuildKit.tex_mat("planks_h", 1.0), "furn_fine", 0.6, Color(0.5, 0.38, 0.28))
	var w := WIDTH * 0.5
	var h := HEIGHT * 0.5
	for s: float in [-1.0, 1.0]:
		BuildKit.box(self, Vector3(WIDTH + 0.08, 0.04, 0.035), Vector3(0, s * (h + 0.02), 0.0175), wood, false)
		BuildKit.box(self, Vector3(0.04, HEIGHT, 0.035), Vector3(s * (w + 0.02), 0, 0.0175), wood, false)
	picture = StandardMaterial3D.new()
	picture.albedo_texture = load("res://assets/ui/cork.jpg")
	picture.roughness = 0.95
	picture.metallic_specular = 0.2
	picture.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var q := MeshInstance3D.new()
	q.name = "Picture"
	var m := QuadMesh.new()
	m.size = Vector2(WIDTH, HEIGHT)
	q.mesh = m
	q.material_override = picture
	q.position.z = 0.02
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(q)
	var area := Area3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(WIDTH, HEIGHT, 0.06)
	cs.shape = sh
	cs.position.z = 0.03
	area.add_child(cs)
	add_child(area)
	Story.steps_changed.connect(_mark_dirty)
	Tasks.changed.connect(_mark_dirty)


func _exit_tree() -> void:
	if current == self:
		current = null


func _mark_dirty() -> void:
	_dirty = true


## Gefundenes, das an die Wand gehört, aber noch nicht hängt (in der Reihenfolge der Funde)
func waiting() -> Array:
	var pins: Dictionary = PinBoardView.cfg().get("pins", {})
	return Research.notes.filter(func(id: String) -> bool: return pins.has(id) and not pinned.has(id))


func get_prompt(_p: Node) -> String:
	var n := waiting().size()
	if n == 0:
		return "[E] Pinnwand ansehen"
	return "[E] Pinnwand – %s anheften" % ("neuen Fund" if n == 1 else "%d neue Funde" % n)


func interact(_p: Node) -> void:
	get_tree().call_group("research_menu", "open_board", take_waiting())


## Alles Wartende gilt als angeheftet; gibt zurück, was neu ist
func take_waiting() -> Array:
	var w := waiting()
	pinned.append_array(w)
	_dirty = _dirty or not w.is_empty()
	return w


func _process(delta: float) -> void:
	_t -= delta
	if not _dirty or _busy or _t > 0.0:
		return
	_t = 1.0
	# Tasks.changed kommt oft: nur malen, wenn sich am Brett wirklich etwas ändert
	var s := str([pinned, PinBoardView.lead().get("id", ""), Story.hinted.size(), PinBoardView.home_lines()])
	if s == _painted:
		_dirty = false
		return
	var p := get_tree().get_first_node_in_group("player") as Node3D
	if p != null and p.global_position.distance_to(global_position) > NEAR:
		return
	_painted = s
	repaint()


## Brett neu zeichnen: einmal in ein Bild, mit Verkleinerungsstufen, damit es aus der Ferne nicht flimmert
func repaint() -> void:
	_dirty = false
	if DisplayServer.get_name() == "headless":
		return
	_busy = true
	var vp := SubViewport.new()
	vp.size = Vector2i(PinBoardView.SIZE)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.disable_3d = true
	vp.process_mode = Node.PROCESS_MODE_ALWAYS
	var v := PinBoardView.new()
	vp.add_child(v)
	add_child(vp)
	v.build(pinned)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if is_instance_valid(vp):
		var img := vp.get_texture().get_image()
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			picture.albedo_texture = ImageTexture.create_from_image(img)
		vp.queue_free()
	_busy = false


func persist_key() -> String:
	return str(get_path())


func get_state() -> Dictionary:
	return {"pinned": pinned.duplicate(), "hinted": hinted}


func set_state(s: Dictionary) -> void:
	pinned = (s.get("pinned", []) as Array).duplicate()
	hinted = bool(s.get("hinted", false))
	_dirty = true
