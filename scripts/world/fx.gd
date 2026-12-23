class_name Fx
extends RefCounted
## Kleine Partikel-Effekte (einmalige Schübe): Holzspäne, Steinsplitter, Funken, Erde, Glas, Staub.
## Fx.burst(parent, Position, Art, Richtung) – räumt sich selbst wieder auf.

const KINDS := {
	# Farbe(n), Anzahl, Größe, Tempo, Lebenszeit, Schwerkraft, leuchtend
	"wood": {"colors": [Color(0.72, 0.55, 0.34), Color(0.88, 0.75, 0.52), Color(0.45, 0.32, 0.2)], "amount": 16, "size": Vector3(0.035, 0.008, 0.02), "speed": Vector2(1.5, 3.5), "life": 0.9, "gravity": 9.0},
	"stone": {"colors": [Color(0.55, 0.55, 0.53), Color(0.7, 0.69, 0.66), Color(0.4, 0.4, 0.4)], "amount": 12, "size": Vector3(0.025, 0.02, 0.025), "speed": Vector2(1.2, 3.0), "life": 0.8, "gravity": 12.0},
	"metal": {"colors": [Color(1.0, 0.75, 0.3), Color(1.0, 0.55, 0.15), Color(1.0, 0.9, 0.6)], "amount": 18, "size": Vector3(0.006, 0.006, 0.05), "speed": Vector2(3.0, 6.0), "life": 0.35, "gravity": 6.0, "glow": true},
	"dirt": {"colors": [Color(0.32, 0.24, 0.16), Color(0.42, 0.34, 0.22), Color(0.3, 0.38, 0.2)], "amount": 12, "size": Vector3(0.03, 0.02, 0.03), "speed": Vector2(1.0, 2.5), "life": 0.7, "gravity": 12.0},
	"glass": {"colors": [Color(0.75, 0.85, 0.9), Color(0.9, 0.95, 1.0)], "amount": 22, "size": Vector3(0.03, 0.003, 0.02), "speed": Vector2(1.5, 3.5), "life": 1.0, "gravity": 10.0},
	"dust": {"colors": [Color(0.6, 0.56, 0.5, 0.6), Color(0.7, 0.66, 0.6, 0.5)], "amount": 10, "size": Vector3(0.05, 0.05, 0.05), "speed": Vector2(0.3, 0.9), "life": 1.2, "gravity": -0.3},
	# Wucherung (Christian 12.12.): feuchte, dunkelviolette Fetzen, dazwischen leuchtende Tropfen und Sporenstaub
	"growth": {"colors": [Color(0.28, 0.22, 0.3), Color(0.45, 0.32, 0.5), Color(0.2, 0.17, 0.2)], "amount": 22, "size": Vector3(0.045, 0.025, 0.04), "speed": Vector2(1.6, 3.8), "life": 1.0, "gravity": 11.0},
	"growth_glow": {"colors": [Color(0.8, 0.55, 1.0), Color(0.6, 0.9, 0.7)], "amount": 10, "size": Vector3(0.018, 0.018, 0.018), "speed": Vector2(1.0, 2.6), "life": 0.8, "gravity": 7.0, "glow": true},
	"spores": {"colors": [Color(0.7, 0.6, 0.8, 0.55), Color(0.55, 0.7, 0.55, 0.45)], "amount": 14, "size": Vector3(0.06, 0.06, 0.06), "speed": Vector2(0.3, 1.0), "life": 1.6, "gravity": -0.2},
	"water": {"colors": [Color(0.6, 0.75, 0.85, 0.7), Color(0.8, 0.9, 1.0, 0.6)], "amount": 14, "size": Vector3(0.02, 0.02, 0.02), "speed": Vector2(1.0, 2.2), "life": 0.6, "gravity": 9.0},
}


static func burst(parent: Node, pos: Vector3, kind: String, normal: Vector3 = Vector3.UP, scale: float = 1.0) -> void:
	if parent == null or not parent.is_inside_tree() or not KINDS.has(kind):
		return
	HandGrime.on_burst(kind, pos, scale)   # bleibt an den Händen hängen, wenn es direkt vor einem passiert
	var d: Dictionary = KINDS[kind]
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = maxi(2, int(float(d["amount"]) * scale))
	p.lifetime = float(d["life"])
	p.local_coords = false
	var mesh := BoxMesh.new()
	mesh.size = d["size"]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.8
	if d.get("glow", false):
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if (d["colors"][0] as Color).a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = m
	p.mesh = mesh
	# zufällige Farbe je Teilchen aus der Palette
	var g := Gradient.new()
	var cols: Array = d["colors"]
	var offs := PackedFloat32Array()
	var cs := PackedColorArray()
	for i in cols.size():
		offs.append(float(i) / maxf(cols.size() - 1, 1))
		cs.append(cols[i])
	g.offsets = offs
	g.colors = cs
	p.color_initial_ramp = g
	# im Flug ausblenden
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	p.direction = normal.normalized() if normal.length() > 0.01 else Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = (d["speed"] as Vector2).x
	p.initial_velocity_max = (d["speed"] as Vector2).y
	p.gravity = Vector3(0, -float(d["gravity"]), 0)
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	p.particle_flag_rotate_y = true
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	p.damping_min = 0.5
	p.damping_max = 1.5
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	parent.get_tree().create_timer(p.lifetime + 0.3).timeout.connect(p.queue_free)


## Klumpen, die auseinanderfliegen, auf dem Boden liegen bleiben und dann einschrumpfen (zerfallende Wucherung).
## Fliegen nur gegen Gelände/Bauten (stören den Spieler nicht), räumen sich selbst auf.
static func lumps(parent: Node, center: Vector3, mat: Material, count: int = 6, size: float = 0.18, life: float = 2.6) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	for k in count:
		var b := RigidBody3D.new()
		b.collision_layer = 0
		b.collision_mask = 1
		b.mass = 2.0
		b.linear_damp = 0.4
		b.angular_damp = 1.0
		var r := size * randf_range(0.55, 1.25)
		var sq := Vector3(randf_range(0.8, 1.4), randf_range(0.55, 0.9), randf_range(0.8, 1.3))
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = r * 0.75
		cs.shape = sh
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 2.0
		sm.radial_segments = 10
		sm.rings = 6
		mi.mesh = sm
		mi.scale = sq
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_child(mi)
		parent.add_child(b)
		var a := TAU * (float(k) + randf() * 0.6) / float(count)
		b.global_position = center + Vector3(cos(a) * 0.25, 0.15 + randf() * 0.25, sin(a) * 0.25)
		b.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		b.linear_velocity = Vector3(cos(a), 0, sin(a)) * randf_range(1.6, 3.4) + Vector3(0, randf_range(2.2, 4.0), 0)
		b.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		# liegen bleiben, zucken, dann einschrumpfen und weg
		var stay := life * randf_range(0.8, 1.2)
		var tw := b.create_tween()
		tw.tween_interval(stay)
		tw.tween_property(mi, "scale", sq * 0.05, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			if is_instance_valid(b):
				Fx.burst(b.get_parent(), b.global_position, "spores", Vector3.UP, 0.4)
				b.queue_free())


## Bruchstücke eines zerschnittenen Gegenstands (Christian 17.12.: Schrott/Stoff mit der Blechschere zerfällt in kleine Teile).
## Flache Stücke im Material des Gegenstands, fliegen ein Stück, bleiben liegen, sinken dann ins Laub. Nur gegen Gelände.
static func debris(parent: Node, center: Vector3, mats: Array, count: int = 10, size: float = 0.12, life: float = 3.0, cloth: bool = false) -> Array:
	var made: Array = []
	if parent == null or not parent.is_inside_tree() or mats.is_empty():
		return made
	for k in count:
		var b := RigidBody3D.new()
		b.name = "Debris%d" % k
		b.collision_layer = 0
		b.collision_mask = 1
		b.mass = 0.6
		b.linear_damp = 1.2 if cloth else 0.3
		b.angular_damp = 2.0 if cloth else 0.8
		var dim := Vector3(size * randf_range(0.6, 1.5), size * (0.06 if cloth else randf_range(0.08, 0.3)), size * randf_range(0.4, 1.1))
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(dim.x, maxf(dim.y, 0.02), dim.z)
		cs.shape = sh
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = dim
		mi.mesh = bm
		mi.material_override = mats[k % mats.size()]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_child(mi)
		parent.add_child(b)
		var a := TAU * (float(k) + randf() * 0.7) / float(count)
		b.global_position = center + Vector3(cos(a) * 0.3, randf_range(0.05, 0.4), sin(a) * 0.3)
		b.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		var up := randf_range(1.0, 2.2) if cloth else randf_range(1.8, 3.6)
		b.linear_velocity = Vector3(cos(a), 0, sin(a)) * randf_range(0.6, 1.6 if cloth else 2.6) + Vector3(0, up, 0)
		b.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
		var tw := b.create_tween()
		tw.tween_interval(life * randf_range(0.8, 1.25))
		tw.tween_property(mi, "scale", Vector3(1, 1, 1) * 0.05, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			if is_instance_valid(b):
				b.queue_free())
		made.append(b)
	return made


## Alle sichtbaren Materialien unter einem Knoten (für Bruchstücke im passenden Aussehen).
static func materials_of(n: Node, limit: int = 6) -> Array:
	var out: Array = []
	var stack: Array = [n]
	while not stack.is_empty() and out.size() < limit:
		var c: Node = stack.pop_back()
		stack.append_array(c.get_children())
		if c is MeshInstance3D and (c as MeshInstance3D).visible:
			var mi := c as MeshInstance3D
			var m: Material = mi.material_override
			if m == null and mi.mesh and mi.mesh.get_surface_count() > 0:
				m = mi.get_active_material(0)
			if m and not out.has(m):
				out.append(m)
	return out


## Welche Partikel passen zu einem gesammelten Material?
static func kind_for_item(item_id: String) -> String:
	match item_id:
		"wood", "planks", "branches": return "wood"
		"stone", "rock": return "stone"
		"scrap", "electronics", "battery", "nails": return "metal"
		"water": return "water"
	return "dust"
