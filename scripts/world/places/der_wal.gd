class_name DerWal
extends RefCounted
## „Der Wal“ (Christian 14.12.2026: „mit viel Liebe“). Ein riesiges, lebendes Schiff, das mit der Nase voran in den Hang
## gerutscht ist. Der Rumpf ist ein Leib: Schuppenplatten, Stachelkamm auf dem Rücken, Furchen am Bauch, leuchtende Nähte,
## Dampf aus den Atemlöchern – er atmet langsam. Das Heck ist aufgerissen (ausgefranster Rand, hängende Hautlappen), man geht
## hinein: Rippen wie in einem Brustkorb, feuchter Boden, Kokons an den Wänden (einige leer und aufgerissen), ganz hinten das
## pochende Herz und davor in seiner Wiege der Schläfer („Sleeper“). Funde „Hull/Inner“ (Cells, Hull) wie bisher.
## Draußen: Schleifspur (Furche mit Erdwällen, geknickte Bäume, verbrannte Flecken, Adern im Boden), etwas ist herausgekrochen
## (leuchtende Spur in den Wald), Lager von ReZort (Absperrung, Scheinwerfer, Laptop, Probenkisten, Bohrgerät im Rumpf,
## leerer Schutzanzug, eingefallenes Zelt, Vermessung), tote Krähen.
## Lokal: Rumpfachse von der Nase (Hang im Osten-Südosten) zum offenen Heck (Nordwesten), Weg kommt von Nordwesten.

const L := 52.0         ## Rumpflänge
const R := 9.0          ## größter Radius
const SINK := 1.6       ## Rumpfmitte liegt so weit unter dem Boden
const CENTER := Vector2(6.0, 4.0)
const YAW := 155.0      ## lokale +x (offenes Heck) zeigt nach Nordwesten


static func build(root: Node3D) -> void:
	var hull := Node3D.new()
	hull.name = "Hull"
	hull.position = Vector3(CENTER.x, PlaceKit.ground(root, CENTER.x, CENTER.y) - SINK, CENTER.y)
	hull.rotation_degrees.y = YAW
	root.add_child(hull)
	var body := Node3D.new()
	body.name = "Body"
	hull.add_child(body)
	var skin := _skin_mat()
	_hull_mesh(body, skin)
	_plates_and_spines(body)
	_seams(body)
	_tear(body, skin)
	_ribs(body)
	var vents := _vents(body)
	_breathe(body, vents)
	_floor(root, hull)
	_walls(root, hull)
	_heart(root, hull)
	_pods(root, hull)
	_sleeper(root, hull)
	_inner(root, hull)
	_furrow(root, hull)
	_crawl_trail(root, hull)
	_camp(root)
	_cordon(root)
	_crows(root)


# --- Form des Rumpfs ---------------------------------------------------------------------------------

## Radius bei t (0 = Nase, 1 = offenes Heck): runder Kopf, langer Leib, zum Heck schmaler.
static func radius(t: float) -> float:
	var a := clampf(t / 0.32, 0.0, 1.0)
	var head := sqrt(1.0 - pow(1.0 - a, 2.0))
	var tail := 1.0 - 0.3 * smoothstep(0.45, 1.0, t)
	return R * (0.2 + 0.8 * head) * tail


## Riss am Heck: je Winkel unterschiedlich tief (ausgefranster Rand).
static func tear(phi: float) -> float:
	return maxf(0.2, 1.3 + 1.0 * sin(3.0 * phi + 0.7) + 0.6 * sin(7.0 * phi + 2.0) + 0.4 * sin(13.0 * phi))


## Punkt auf der Haut (Rumpf-lokal). phi: 0 = Seite +z, PI/2 = Rücken, -PI/2 = Bauch.
static func point(t: float, phi: float, torn := true) -> Vector3:
	var len_t := L - (tear(phi) if torn else 0.0)
	var x := -L * 0.5 + t * len_t
	var r := radius(t)
	var rh := r
	var rv := r * 0.92
	var s := sin(phi)
	if s < -0.3:
		var g := 1.0 + 0.025 * sin(phi * 30.0)
		rh *= g
		rv *= g
	var bump := 1.0 + 0.03 * sin(x * 1.3 + phi * 3.0)
	var y := rv * s * bump + r * 0.1 * exp(-pow((phi - PI * 0.5) / 0.3, 2.0))
	return Vector3(x, y, rh * cos(phi) * bump)


static func _normal(t: float, phi: float) -> Vector3:
	var p := point(t, phi)
	return Vector3(0, p.y, p.z).normalized()


## Halbe Breite des Innenraums in Höhe y (Rumpf-lokal) bei t.
static func half_width(t: float, y: float) -> float:
	var r := radius(t)
	var rv := r * 0.92
	return r * sqrt(maxf(0.0, 1.0 - pow(y / rv, 2.0)))


## Boden unter einem Rumpf-Punkt (in Rumpf-Koordinaten y).
static func floor_y(root: Node3D, hull: Node3D, x: float, z: float) -> float:
	var p := hull.transform * Vector3(x, 0, z)
	return PlaceKit.ground(root, p.x, p.z) - hull.position.y


static func _skin_mat() -> StandardMaterial3D:
	var m := (BuildKit.tex_mat("alien_skin", 3.0, Color(0.36, 0.34, 0.42), 0.35) as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.rim_enabled = true
	m.rim = 0.25
	m.rim_tint = 0.6
	return m


static func _hull_mesh(body: Node3D, skin: Material) -> void:
	var ns := 64
	var na := 56
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array = []
	for i in ns + 1:
		var row: Array = []
		var t := float(i) / ns
		for j in na + 1:
			var phi := TAU * j / na - PI * 0.5
			row.append(point(t, phi))
		grid.append(row)
	for i in ns:
		for j in na:
			var a: Vector3 = grid[i][j]
			var b: Vector3 = grid[i + 1][j]
			var c: Vector3 = grid[i][j + 1]
			var d: Vector3 = grid[i + 1][j + 1]
			var uv_a := Vector2(a.x / 3.0, float(j) / na * R * TAU / 3.0)
			var uv_b := Vector2(b.x / 3.0, uv_a.y)
			var uv_c := Vector2(c.x / 3.0, float(j + 1) / na * R * TAU / 3.0)
			var uv_d := Vector2(d.x / 3.0, uv_c.y)
			for pair: Array in [[a, uv_a], [c, uv_c], [b, uv_b], [b, uv_b], [c, uv_c], [d, uv_d]]:
				st.set_uv(pair[1])
				st.add_vertex(pair[0])
	st.index()
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.name = "Skin"
	mi.mesh = st.commit()
	mi.material_override = skin
	body.add_child(mi)
	# Christian 26.12.: Man lief durch die Außenhaut. Feste Form = die Haut selbst, von beiden Seiten (am Rumpf, nicht am atmenden Leib)
	var solid := StaticBody3D.new()
	solid.name = "SkinSolid"
	var cs := CollisionShape3D.new()
	var shape := mi.mesh.create_trimesh_shape()
	shape.backface_collision = true
	cs.shape = shape
	solid.add_child(cs)
	body.get_parent().add_child(solid)
	# Die Nase ist innen massiv: vor der Abschlusswand gibt es keinen Raum – wer vom Hang her hineingeriet, kam nicht mehr heraus (Orts-Prüfer 27.12.)
	var pts := PackedVector3Array()
	for i in 13:
		for j in 24:
			pts.append(point(0.29 * i / 12.0, TAU * j / 24.0) * Vector3(1.0, 0.97, 0.97))
	var fill := ConvexPolygonShape3D.new()
	fill.points = pts
	var fs := CollisionShape3D.new()
	fs.name = "NoseFill"
	fs.shape = fill
	solid.add_child(fs)
	# Nasenkappe (die Nase steckt im Hang)
	BuildKit.sphere(body, 1.9, Vector3(-L * 0.5 + 0.4, 0, 0), skin, Vector3(1.2, 1.0, 1.0), 16)


## Schuppenplatten auf dem Rücken und Stachelkamm (je ein MultiMesh).
static func _plates_and_spines(body: Node3D) -> void:
	var plates := MultiMesh.new()
	plates.transform_format = MultiMesh.TRANSFORM_3D
	var pm := BoxMesh.new()
	pm.size = Vector3(1.7, 0.14, 1.2)
	plates.mesh = pm
	var xf: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7171
	var t := 0.06
	while t < 0.9:
		for k in range(-4, 5):
			var phi := PI * 0.5 + k * 0.22 + (0.11 if int(t * 40.0) % 2 == 0 else 0.0)
			var p := point(t, phi)
			var n := _normal(t, phi)
			var bx := (Vector3.RIGHT - n * n.dot(Vector3.RIGHT)).normalized()
			var bz := bx.cross(n)
			var s := radius(t) / R * rng.randf_range(0.8, 1.1)
			var basis := Basis(bx, n, bz).rotated(bz, deg_to_rad(-9.0)).scaled_local(Vector3(s, 1.0, s))
			xf.append(Transform3D(basis, p + n * 0.05))
		t += 0.028
	plates.instance_count = xf.size()
	for i in xf.size():
		plates.set_instance_transform(i, xf[i])
	var pmi := MultiMeshInstance3D.new()
	pmi.name = "Plates"
	pmi.multimesh = plates
	pmi.material_override = PlaceDetail.col(Color(0.2, 0.18, 0.23), 0.35, 0.3)
	body.add_child(pmi)
	# Stachelkamm, nach hinten (zum Heck) geneigt
	var spines := MultiMesh.new()
	spines.transform_format = MultiMesh.TRANSFORM_3D
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.28
	cm.height = 2.0
	cm.radial_segments = 8
	spines.mesh = cm
	var sx: Array[Transform3D] = []
	t = 0.1
	while t < 0.86:
		var p := point(t, PI * 0.5)
		var h := (0.6 + 1.2 * sin(t * PI)) * rng.randf_range(0.7, 1.2)
		var basis := Basis(Vector3(0, 0, 1), deg_to_rad(-35.0)).scaled(Vector3(1.0, h, 1.0))
		sx.append(Transform3D(basis, p + basis.y * 1.0 - Vector3(0, 0.2, 0)))
		t += 0.035
	spines.instance_count = sx.size()
	for i in sx.size():
		spines.set_instance_transform(i, sx[i])
	var smi := MultiMeshInstance3D.new()
	smi.name = "Spines"
	smi.multimesh = spines
	smi.material_override = PlaceDetail.col(Color(0.62, 0.58, 0.52), 0.45)
	body.add_child(smi)
	# Wucherungen an den Flanken (wie Seepocken)
	var warts := MultiMesh.new()
	warts.transform_format = MultiMesh.TRANSFORM_3D
	var sm := SphereMesh.new()
	sm.radius = 0.3
	sm.height = 0.45
	sm.radial_segments = 8
	sm.rings = 5
	warts.mesh = sm
	var wx: Array[Transform3D] = []
	for i in 90:
		var wt := rng.randf_range(0.15, 0.85)
		var phi := (0.12 if i % 2 == 0 else PI - 0.12) + rng.randf_range(-0.35, 0.35)
		var p := point(wt, phi)
		var n := _normal(wt, phi)
		var s := rng.randf_range(0.5, 1.6)
		wx.append(Transform3D(Basis.looking_at(n).scaled_local(Vector3(s, s, s * 0.6)), p))
	warts.instance_count = wx.size()
	for i in wx.size():
		warts.set_instance_transform(i, wx[i])
	var wmi := MultiMeshInstance3D.new()
	wmi.name = "Warts"
	wmi.multimesh = warts
	wmi.material_override = PlaceDetail.col(Color(0.3, 0.27, 0.3), 0.6)
	body.add_child(wmi)


## Leuchtende Nähte längs des Leibs und quer über die Flanken.
static func _seams(body: Node3D) -> void:
	var glow := BuildKit.emissive_mat(Color(0.5, 0.32, 1.0), 0.9)
	for phi: float in [PI * 0.5 - 1.15, PI * 0.5 + 1.15, -0.55, PI + 0.55]:
		var pts := PackedVector3Array()
		var t := 0.06
		while t < 0.92:
			pts.append(point(t, phi) + _normal(t, phi) * 0.06)
			t += 0.02
		HandKit.tube(body, pts, 0.045, glow, 5)
	for k in 7:
		var t := 0.2 + k * 0.09
		var pts := PackedVector3Array()
		for j in 13:
			var phi := -0.2 + j * (PI + 0.4) / 12.0
			pts.append(point(t, phi) + _normal(t, phi) * 0.05)
		HandKit.tube(body, pts, 0.03, glow, 4)


## Ausgefranster Rand am Heck (Wulst) und hängende Hautlappen.
static func _tear(body: Node3D, skin: Material) -> void:
	var rim := PackedVector3Array()
	for j in 65:
		var phi := TAU * j / 64.0 - PI * 0.5
		rim.append(point(1.0, phi))
	var dark := PlaceDetail.col(Color(0.22, 0.12, 0.2), 0.35)
	HandKit.tube(body, rim, 0.32, dark, 6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for k in 9:
		var phi := rng.randf_range(0.2, PI - 0.2)
		var p := point(1.0, phi)
		var flap := Node3D.new()
		flap.position = p
		flap.rotation_degrees = Vector3(rng.randf_range(-20, 20), rng.randf_range(-30, 30), -90.0 + rng.randf_range(-25, 25))
		body.add_child(flap)
		var w := rng.randf_range(0.6, 1.4)
		var hgt := rng.randf_range(1.4, 3.0)
		HandKit.extrude(flap, PackedVector2Array([Vector2(-w, 0), Vector2(w, 0), Vector2(w * 0.5, hgt * 0.6), Vector2(0.1, hgt), Vector2(-w * 0.6, hgt * 0.5)]), 0.05, skin)


## Rippen innen (wie ein Brustkorb), nur in der begehbaren Hälfte.
static func _ribs(body: Node3D) -> void:
	var bone := PlaceDetail.col(Color(0.36, 0.31, 0.29), 0.5)
	var t := 0.42
	while t < 0.97:
		var pts := PackedVector3Array()
		for j in 17:
			var phi := -0.4 + j * (PI + 0.8) / 16.0
			var p := point(t, phi, false)
			pts.append(Vector3(p.x, p.y * 0.93, p.z * 0.93))
		HandKit.tube(body, pts, 0.17, bone, 6)
		t += 0.048


## Atemlöcher auf dem Rücken mit Dampf.
static func _vents(body: Node3D) -> Array:
	var out: Array = []
	for t: float in [0.22, 0.36, 0.5]:
		var p := point(t, PI * 0.5 - 0.35)
		var ring := BuildKit.cylinder(body, 0.55, 0.3, p + Vector3(0, 0.08, 0), PlaceDetail.col(Color(0.18, 0.1, 0.16), 0.3), false, Vector3.ZERO, 0.4, 14)
		var _u := ring
		BuildKit.cylinder(body, 0.38, 0.32, p + Vector3(0, 0.1, 0), BuildKit.emissive_mat(Color(0.45, 0.25, 0.8), 0.6), false, Vector3.ZERO, -1.0, 12)
		var steam := CPUParticles3D.new()
		steam.position = p + Vector3(0, 0.3, 0)
		steam.amount = 18
		steam.lifetime = 4.0
		steam.direction = Vector3(0, 1, 0)
		steam.spread = 12.0
		steam.initial_velocity_min = 0.6
		steam.initial_velocity_max = 1.2
		steam.gravity = Vector3(0.15, 0.05, 0)
		steam.scale_amount_min = 0.8
		steam.scale_amount_max = 1.8
		var q := QuadMesh.new()
		q.size = Vector2(1.0, 1.0)
		var sm := StandardMaterial3D.new()
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		sm.albedo_color = Color(0.8, 0.78, 0.85, 0.16)
		sm.albedo_texture = _puff_texture()
		sm.vertex_color_use_as_albedo = true
		q.material = sm
		steam.mesh = q
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1, 1, 1, 0.0))
		ramp.add_point(0.2, Color(1, 1, 1, 1.0))
		ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0.0))
		steam.color_ramp = ramp
		body.add_child(steam)
		out.append(steam)
	return out


## Langsames Atmen: der Leib hebt und senkt sich, beim Ausatmen stärker Dampf.
static func _breathe(body: Node3D, vents: Array) -> void:
	var tw := body.create_tween().set_loops()
	tw.tween_property(body, "scale", Vector3(1.0, 1.03, 1.03), 4.5).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		for v: CPUParticles3D in vents:
			if is_instance_valid(v):
				v.initial_velocity_max = 2.2)
	tw.tween_property(body, "scale", Vector3(1.0, 0.985, 0.99), 4.5).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		for v: CPUParticles3D in vents:
			if is_instance_valid(v):
				v.initial_velocity_max = 1.0)


# --- Innenraum ---------------------------------------------------------------------------------------

## Feuchter, dunkler Boden innen (folgt dem Gelände) mit leuchtenden Lachen.
static func _floor(root: Node3D, hull: Node3D) -> void:
	var t0 := 0.3
	var nx := 36
	var nz := 10
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for i in nx + 1:
		var t := lerpf(t0, 0.985, float(i) / nx)
		var x := -L * 0.5 + t * (L - 0.4)
		var fy0 := floor_y(root, hull, x, 0.0)
		var hw := half_width(t, fy0) + 0.3
		var row: Array = []
		for j in nz + 1:
			var z := lerpf(-hw, hw, float(j) / nz)
			row.append(Vector3(x, floor_y(root, hull, x, z) + 0.04, z))
		pts.append(row)
	for i in nx:
		for j in nz:
			var a: Vector3 = pts[i][j]
			var b: Vector3 = pts[i + 1][j]
			var c: Vector3 = pts[i][j + 1]
			var d: Vector3 = pts[i + 1][j + 1]
			for v: Vector3 in [a, b, c, b, d, c]:
				st.set_uv(Vector2(v.x, v.z) * 0.3)
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Floor"
	mi.mesh = st.commit()
	mi.material_override = PlaceDetail.col(Color(0.12, 0.07, 0.11), 0.22, 0.1)
	hull.add_child(mi)
	var glow := BuildKit.emissive_mat(Color(0.42, 0.26, 0.8), 0.35)
	var rng := RandomNumberGenerator.new()
	rng.seed = 919
	for k in 6:
		var t := rng.randf_range(0.36, 0.95)
		var x := -L * 0.5 + t * L
		var z := rng.randf_range(-3.0, 3.0)
		BuildKit.cylinder(hull, rng.randf_range(0.2, 0.5), 0.01, Vector3(x, floor_y(root, hull, x, z) + 0.06, z), glow, false, Vector3.ZERO, -1.0, 12).scale = Vector3(1.0, 1.0, rng.randf_range(0.5, 1.0))


## Unsichtbare Wände innen (man bleibt im Leib), am Ende vor dem Herz ein Abschluss.
static func _walls(root: Node3D, hull: Node3D) -> void:
	var segs := 10
	for s: float in [-1.0, 1.0]:
		for i in segs:
			var ta := lerpf(0.3, 1.0, float(i) / segs)
			var tb := lerpf(0.3, 1.0, float(i + 1) / segs)
			var xa := -L * 0.5 + ta * L
			var xb := -L * 0.5 + tb * L
			var ya := floor_y(root, hull, xa, 0.0)
			var yb := floor_y(root, hull, xb, 0.0)
			var a := Vector3(xa, ya, s * (half_width(ta, ya + 1.0) + 0.2))
			var b := Vector3(xb, yb, s * (half_width(tb, yb + 1.0) + 0.2))
			var d := b - a
			var mid := (a + b) * 0.5
			BuildKit.collider_box(hull, Vector3(d.length() + 0.4, 8.0, 0.6), mid + Vector3(0, 3.5, 0), Vector3(0, -rad_to_deg(atan2(d.z, d.x)), 0))
	var xe := -L * 0.5 + 0.3 * L
	BuildKit.collider_box(hull, Vector3(0.8, 8.0, 16.0), Vector3(xe - 0.4, floor_y(root, hull, xe, 0.0) + 3.5, 0))


## Das Herz: großer, pochender Sack am Ende des Gangs, Adern laufen an den Wänden zum Heck.
static func _heart(root: Node3D, hull: Node3D) -> void:
	var x := -L * 0.5 + 0.315 * L
	var fy := floor_y(root, hull, x, 0.0)
	var heart := Node3D.new()
	heart.name = "Heart"
	heart.position = Vector3(x, fy + 2.0, 0)
	hull.add_child(heart)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.12, 0.28)
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = Color(0.55, 0.25, 0.9)
	mat.emission_energy_multiplier = 0.6
	mat.rim_enabled = true
	mat.rim = 0.5
	BuildKit.sphere(heart, 1.6, Vector3.ZERO, mat, Vector3(0.9, 1.15, 1.0), 20)
	for k in 3:
		BuildKit.sphere(heart, 0.7, Vector3(0.4, 0.9 - k * 0.9, (k - 1) * 0.9), mat, Vector3(0.8, 1.0, 0.8), 12)
	var vein_dark := PlaceDetail.col(Color(0.2, 0.08, 0.18), 0.3)
	var vein_glow := BuildKit.emissive_mat(Color(0.55, 0.3, 1.0), 1.1)
	for k in 8:
		var s := -1.0 if k % 2 == 0 else 1.0
		var hgt := 0.6 + (k / 2) * 1.1
		var pts := PackedVector3Array([heart.position + Vector3(0.6, hgt - 2.0 + 0.6, s * 0.8)])
		var t := 0.34
		while t < 0.95:
			var xx := -L * 0.5 + t * L
			var yy := fy + hgt + sin(t * 23.0 + k) * 0.35
			pts.append(Vector3(xx, yy, s * (half_width(t, yy) * 0.9 - 0.1)))
			t += 0.05
		HandKit.tube(hull, pts, 0.07 if k < 4 else 0.05, vein_glow if k % 3 == 0 else vein_dark, 5)
	var light := OmniLight3D.new()
	light.light_color = Color(0.62, 0.42, 1.0)
	light.light_energy = 1.2
	light.omni_range = 16.0
	light.shadow_enabled = false
	light.light_volumetric_fog_energy = 0.0
	light.position = Vector3(2.5, 0.5, 0)
	heart.add_child(light)
	# Pochen: zweimal schnell, Pause
	var tw := heart.create_tween().set_loops()
	tw.tween_property(heart, "scale", Vector3(1.08, 1.1, 1.08), 0.18)
	tw.parallel().tween_property(mat, "emission_energy_multiplier", 1.6, 0.18)
	tw.parallel().tween_property(light, "light_energy", 2.0, 0.18)
	tw.tween_property(heart, "scale", Vector3.ONE, 0.22)
	tw.parallel().tween_property(mat, "emission_energy_multiplier", 0.6, 0.22)
	tw.parallel().tween_property(light, "light_energy", 1.2, 0.22)
	tw.tween_property(heart, "scale", Vector3(1.05, 1.06, 1.05), 0.15)
	tw.tween_property(heart, "scale", Vector3.ONE, 0.25)
	tw.tween_interval(1.6)
	SoundBank.attach_loop(heart, "organism_pulse", -2.0, 30.0, 0.0)


## Kokons an beiden Wänden – geschlossen mit dunklem Umriss drin, oder aufgerissen und leer.
static func _pods(root: Node3D, hull: Node3D) -> void:
	var membrane := StandardMaterial3D.new()
	membrane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	membrane.albedo_color = Color(0.55, 0.42, 0.6, 0.55)
	membrane.roughness = 0.15
	membrane.emission_enabled = true
	membrane.emission = Color(0.35, 0.18, 0.5)
	membrane.emission_energy_multiplier = 0.4
	membrane.cull_mode = BaseMaterial3D.CULL_DISABLED
	var inside := PlaceDetail.col(Color(0.06, 0.04, 0.06), 0.6)
	var goo := BuildKit.emissive_mat(Color(0.45, 0.3, 0.9), 0.7)
	var k := 0
	for t: float in [0.45, 0.57, 0.69, 0.81]:
		for s: float in [-1.0, 1.0]:
			var x := -L * 0.5 + t * L
			var fy := floor_y(root, hull, x, 0.0)
			var z := s * (half_width(t, fy + 1.0) - 1.1)
			var pod := Node3D.new()
			pod.name = "Pod%d" % k
			pod.position = Vector3(x, floor_y(root, hull, x, z) + 1.0, z)
			pod.rotation_degrees = Vector3(s * -14.0, 0, 0)
			hull.add_child(pod)
			var torn := k in [1, 4, 6]
			if torn:
				# leere, aufgerissene Hülle: nur die hintere Hälfte + Lappen, Lache davor
				var shell := BuildKit.sphere(pod, 0.75, Vector3(0, 0, s * 0.15), membrane, Vector3(1.0, 1.6, 0.55), 14)
				var _u := shell
				for f in 3:
					var fl := Node3D.new()
					fl.position = Vector3((f - 1) * 0.45, -0.6, -s * 0.2)
					fl.rotation_degrees = Vector3(s * 70.0, (f - 1) * 25.0, 0)
					pod.add_child(fl)
					HandKit.extrude(fl, PackedVector2Array([Vector2(-0.25, 0), Vector2(0.25, 0), Vector2(0.05, 0.8)]), 0.02, membrane)
				BuildKit.cylinder(hull, 0.8, 0.01, Vector3(x, floor_y(root, hull, x, z * 0.7) + 0.07, z * 0.7), goo, false, Vector3.ZERO, -1.0, 12)
			else:
				BuildKit.sphere(pod, 0.75, Vector3.ZERO, membrane, Vector3(1.0, 1.6, 1.0), 16)
				BuildKit.sphere(pod, 0.42, Vector3(0, -0.1, 0), inside, Vector3(0.9, 1.6, 0.8), 10)
			# Stränge zur Decke
			for f in 3:
				var top := point(t, PI * 0.5 - s * (0.6 + f * 0.15), false) * 0.9
				HandKit.tube(hull, PackedVector3Array([pod.position + Vector3(0, 1.1, 0), (pod.position + top) * 0.5 + Vector3(f * 0.3, -0.4, 0), top]), 0.04, inside, 4)
			k += 1


## Der Schläfer: zusammengekauert in einer Wiege aus Hautblättern vor dem Herz (wie bisher eine schlafende Kreatur).
static func _sleeper(root: Node3D, hull: Node3D) -> void:
	var x := -L * 0.5 + 0.4 * L
	var fy := floor_y(root, hull, x, 0.0)
	var cradle := Node3D.new()
	cradle.name = "Cradle"
	cradle.position = Vector3(x, fy, 0)
	hull.add_child(cradle)
	var petal := PlaceDetail.col(Color(0.3, 0.18, 0.28), 0.3)
	for k in 9:
		var a := TAU * k / 9.0
		var p := Node3D.new()
		p.position = Vector3(cos(a) * 1.1, 0.05, sin(a) * 1.1)
		p.rotation_degrees = Vector3(0, -rad_to_deg(a) - 90.0, 0)
		cradle.add_child(p)
		var leaf := Node3D.new()
		leaf.rotation_degrees.x = -35.0
		p.add_child(leaf)
		HandKit.extrude(leaf, PackedVector2Array([Vector2(-0.45, 0), Vector2(0.45, 0), Vector2(0.3, 0.9), Vector2(0, 1.3), Vector2(-0.3, 0.9)]), 0.04, petal)
	BuildKit.cylinder(cradle, 1.2, 0.12, Vector3(0, 0.06, 0), BuildKit.emissive_mat(Color(0.4, 0.22, 0.75), 0.5), false, Vector3.ZERO, -1.0, 16)
	var sleeper := Node3D.new()
	sleeper.name = "Sleeper"
	sleeper.position = Vector3(x, fy + 0.1, 0)
	sleeper.rotation_degrees.y = 90.0
	hull.add_child(sleeper)
	CreatureModel.pose_crouch(Creature.build_model(sleeper))
	var light := OmniLight3D.new()
	light.light_color = Color(0.5, 0.35, 0.95)
	light.light_energy = 0.5
	light.omni_range = 6.0
	light.shadow_enabled = false
	light.light_volumetric_fog_energy = 0.0
	light.position = Vector3(x + 1.5, fy + 2.5, 0)
	hull.add_child(light)


## Funde nahe am Riss (fester Name „Inner“, gehört zum Spielstand).
static func _inner(root: Node3D, hull: Node3D) -> void:
	var x := L * 0.32
	var inner := Node3D.new()
	inner.name = "Inner"
	inner.position = Vector3(x, floor_y(root, hull, x, 0.0) + 0.05, 0)
	hull.add_child(inner)
	PlaceKit.loot(inner, "Cells", "energy_cell", 2, Vector3(0, 0, 1.5), "cell")
	PlaceKit.loot(inner, "Hull", "hull_sample", 1, Vector3(-2.0, 0, -1.8), "alien")


static func _g2(root: Node3D, x: float, z: float) -> float:
	return PlaceKit.ground(root, x, z)


## Weicher runder Fleck für Dampf.
static func _puff_texture() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64
	return tex


# --- Draußen ------------------------------------------------------------------------------------------

## Band auf dem Gelände von a nach b (Ortskoordinaten), folgt dem Boden.
static func strip(root: Node3D, a: Vector2, b: Vector2, w0: float, w1: float, mat: Material, lift: float = 0.05) -> MeshInstance3D:
	var d := b - a
	var n := Vector2(-d.y, d.x).normalized()
	var steps := maxi(2, int(d.length() / 1.5))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for i in steps + 1:
		var f := float(i) / steps
		var c := a + d * f
		var w := lerpf(w0, w1, f) * 0.5
		var row: Array = []
		for j in 5:
			var q := c + n * lerpf(-w, w, j / 4.0)
			row.append(Vector3(q.x, PlaceKit.ground(root, q.x, q.y) + lift, q.y))
		rows.append(row)
	for i in steps:
		for j in 4:
			var p0: Vector3 = rows[i][j]
			var p1: Vector3 = rows[i + 1][j]
			var p2: Vector3 = rows[i][j + 1]
			var p3: Vector3 = rows[i + 1][j + 1]
			# Vorderseite oben: in Godot zeigt (v1 - v0) × (v2 - v0) bei Vorderseiten nach unten
			var tris := [p0, p2, p1, p1, p2, p3]
			if (p2 - p0).cross(p1 - p0).y > 0.0:
				tris = [p0, p1, p2, p1, p3, p2]
			for v: Vector3 in tris:
				st.set_uv(Vector2(v.x, v.z) * 0.3)
				st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	root.add_child(mi)
	return mi


static func _to_root(hull: Node3D, x: float, z: float) -> Vector2:
	var p := hull.transform * Vector3(x, 0, z)
	return Vector2(p.x, p.z)


## Schleifspur hinter dem Heck: Furche, aufgeworfene Erdwälle, geknickte Bäume, verbrannte Flecken, Adern im Boden.
static func _furrow(root: Node3D, hull: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5656
	var a := _to_root(hull, L * 0.45, 0.0)
	var b := _to_root(hull, L * 0.5 + 30.0, 0.0)
	var mud := PlaceDetail.col(Color(0.1, 0.08, 0.06), 0.95)
	var furrow := strip(root, a, b, 13.0, 7.0, mud, 0.04)
	furrow.name = "Furrow"
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	var soil := PlaceDetail.col(Color(0.17, 0.13, 0.09), 1.0)
	SnowCover.register(soil)
	for k in 26:
		var f := rng.randf()
		var side := -1.0 if k % 2 == 0 else 1.0
		var c := a.lerp(b, f) + n * side * lerpf(7.0, 4.0, f) + n * side * rng.randf_range(0.0, 1.2)
		var s := rng.randf_range(0.8, 1.8)
		BuildKit.sphere(root, s, PlaceKit.on_ground(root, c.x, c.y, -s * 0.45), soil, Vector3(rng.randf_range(1.2, 2.2), 0.55, 1.0), 8).rotation_degrees.y = rad_to_deg(atan2(d.x, d.y))
	# Brocken und Hautfetzen in der Furche
	var skin := BuildKit.tex_mat("alien_skin", 3.0, Color(0.36, 0.34, 0.42), 0.35)
	for k in 12:
		var c := a.lerp(b, rng.randf()) + n * rng.randf_range(-4.0, 4.0)
		BuildKit.box(root, Vector3(rng.randf_range(0.6, 1.8), 0.08, rng.randf_range(0.5, 1.3)), PlaceKit.on_ground(root, c.x, c.y, 0.1), skin, false, Vector3(rng.randf_range(-25, 25), rng.randf() * 360.0, rng.randf_range(-25, 25)))
	# geknickte Bäume an beiden Rändern: Stumpf + umgeworfener Stamm, in Fahrtrichtung
	var bark := PlaceKit.mat("bark")
	for k in 10:
		var side := -1.0 if k % 2 == 0 else 1.0
		var c := a.lerp(b, 0.15 + k * 0.085) + n * side * rng.randf_range(8.0, 11.0)
		var p := PlaceKit.on_ground(root, c.x, c.y)
		var h := rng.randf_range(0.8, 2.6)
		BuildKit.cylinder(root, 0.24, h, p + Vector3(0, h * 0.5, 0), bark, true, Vector3.ZERO, 0.2, 8)
		for s in 4:
			BuildKit.box(root, Vector3(0.06, rng.randf_range(0.2, 0.5), 0.12), p + Vector3(cos(s * 1.6) * 0.16, h + 0.1, sin(s * 1.6) * 0.16), PlaceDetail.col(Color(0.75, 0.62, 0.45)), false, Vector3(rng.randf_range(-20, 20), s * 40.0, rng.randf_range(-20, 20)))
		var fall := (n * side).rotated(side * rng.randf_range(-0.5, 0.2))
		var trunk_len := rng.randf_range(7.0, 12.0)
		var tip := Vector2(p.x, p.z) + fall * trunk_len
		var tp := PlaceKit.on_ground(root, tip.x, tip.y, 0.25)
		BuildKit.beam_between(root, p + Vector3(0, h * 0.8, 0), tp, 0.36, bark)
		for br in 4:
			var bp := (p + Vector3(0, h, 0)).lerp(tp, 0.45 + br * 0.13)
			BuildKit.beam_between(root, bp, bp + Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(0.3, 1.0), rng.randf_range(-1.2, 1.2)), 0.07, bark)
	# verbrannte Flecken und Adern im Boden, vom Rumpf aus
	var burnt := PlaceDetail.col(Color(0.05, 0.045, 0.04, 0.55), 1.0)
	burnt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for k in 16:
		var c := a.lerp(b, rng.randf()) + n * rng.randf_range(-12.0, 12.0)
		var r := rng.randf_range(1.0, 2.4)
		if absf(_g2(root, c.x + r, c.y) - _g2(root, c.x - r, c.y)) > 0.3 or absf(_g2(root, c.x, c.y + r) - _g2(root, c.x, c.y - r)) > 0.3:
			continue
		BuildKit.cylinder(root, r, 0.02, PlaceKit.on_ground(root, c.x, c.y, 0.03), burnt, false, Vector3.ZERO, -1.0, 12)
	var vein := PlaceDetail.col(Color(0.25, 0.2, 0.3), 0.5)
	var vglow := BuildKit.emissive_mat(Color(0.55, 0.35, 1.0), 0.7)
	for k in 9:
		var ang := TAU * k / 9.0 + 0.3
		var pts := PackedVector3Array()
		for s in 7:
			var r := 9.0 + s * 3.5
			pts.append(PlaceKit.on_ground(root, CENTER.x + cos(ang + sin(s) * 0.15) * r, CENTER.y + sin(ang + sin(s) * 0.15) * r, 0.06))
		HandKit.tube(root, pts, 0.09, vglow if k % 3 == 0 else vein, 5)


## Etwas ist herausgekrochen: leuchtende Tropfen und zwei Schleifrillen vom Riss weg in den Wald.
static func _crawl_trail(root: Node3D, hull: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 313
	var glow := BuildKit.emissive_mat(Color(0.5, 0.32, 1.0), 1.0)
	var groove := PlaceDetail.col(Color(0.07, 0.05, 0.06), 0.4)
	var start := _to_root(hull, L * 0.48, -2.0)
	var pts: Array[Vector2] = [start]
	var dir := (_to_root(hull, L * 0.5 + 10.0, -14.0) - start).normalized()
	var p := start
	for k in 14:
		dir = dir.rotated(rng.randf_range(-0.25, 0.3))
		p += dir * 2.2
		pts.append(p)
	for k in pts.size() - 1:
		var a := pts[k]
		var b := pts[k + 1]
		var n := (b - a).normalized().orthogonal()
		for s: float in [-0.35, 0.35]:
			BuildKit.beam_between(root, PlaceKit.on_ground(root, a.x + n.x * s, a.y + n.y * s, 0.03), PlaceKit.on_ground(root, b.x + n.x * s, b.y + n.y * s, 0.03), 0.06, groove)
		if k % 2 == 0:
			BuildKit.cylinder(root, rng.randf_range(0.08, 0.2), 0.01, PlaceKit.on_ground(root, a.x + rng.randf_range(-0.4, 0.4), a.y + rng.randf_range(-0.4, 0.4), 0.05), glow, false, Vector3.ZERO, -1.0, 8)


## Lager der Untersucher von ReZort, verlassen: Scheinwerfer auf den Riss gerichtet (einer brennt noch), Aggregat, Laptop
## mit Messkurve, Probenkisten, Kühlbox, Bohrgerät mit Schlauch in die Flanke, leerer Schutzanzug, eingefallenes Zelt, Vermessung.
static func _camp(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2626
	var target := PlaceKit.on_ground(root, -14.0, -6.0, 2.0)
	# Scheinwerfer auf Stativen
	for k in 2:
		var lp := PlaceKit.on_ground(root, -2.0 - k * 9.0, 12.0 + k * 1.5)
		for s in 3:
			var a := TAU * s / 3.0
			BuildKit.beam_between(root, lp + Vector3(0, 2.4, 0), lp + Vector3(cos(a) * 0.8, 0, sin(a) * 0.8), 0.025, PlaceKit.mat("metal"))
		var head := Node3D.new()
		# lokal ausrichten – look_at_from_position setzt Weltkoordinaten (die Scheinwerfer schwebten sonst im Garten der Hütte)
		var hp := lp + Vector3(0, 2.5, 0)
		head.transform = Transform3D(Basis.looking_at(target - hp, Vector3.UP), hp)
		root.add_child(head)
		BuildKit.box(head, Vector3(0.55, 0.42, 0.2), Vector3.ZERO, PlaceDetail.col(Color(0.15, 0.15, 0.15), 0.4, 0.5), false)
		var lens := BuildKit.emissive_mat(Color(1.0, 0.95, 0.85), 2.2 if k == 0 else 0.0)
		BuildKit.box(head, Vector3(0.46, 0.34, 0.01), Vector3(0, 0, -0.105), lens, false)
		if k == 0:
			var spot := SpotLight3D.new()
			spot.light_color = Color(1.0, 0.95, 0.85)
			spot.light_energy = 3.0
			spot.spot_range = 30.0
			spot.spot_angle = 22.0
			spot.shadow_enabled = false
			spot.light_volumetric_fog_energy = 0.0
			head.add_child(spot)
			RasthausWaldblick._flicker(head, [lens], spot, 3.0, 0.03, 616)
		PlaceDetail.cable(root, lp + Vector3(0, 2.3, 0), PlaceKit.on_ground(root, 4.0, 16.0, 0.4), 0.3, 0.012)
	# Aggregat (aus), Kraftstoffkanister
	var gp := PlaceKit.on_ground(root, 4.0, 16.0)
	BuildKit.box(root, Vector3(1.4, 0.8, 0.8), gp + Vector3(0, 0.4, 0), PlaceDetail.col(Color(0.85, 0.5, 0.1), 0.5, 0.3), true, Vector3(0, 20, 0))
	BuildKit.box(root, Vector3(0.3, 0.42, 0.18), gp + Vector3(1.1, 0.21, 0.3), PlaceKit.mat("red"), false, Vector3(0, -10, 0))
	# Klapptisch mit Laptop (Messkurve), Thermoskanne, Notizen, umgekippter Stuhl
	var tp := PlaceKit.on_ground(root, -6.0, 16.0)
	var table := PlaceDetail.table(root, tp, Vector3(1.6, 0.74, 0.75), "metal", 15.0)
	var lap := Node3D.new()
	lap.position = Vector3(0.1, 0.76, 0)
	table.add_child(lap)
	BuildKit.box(lap, Vector3(0.36, 0.02, 0.25), Vector3.ZERO, PlaceDetail.col(Color(0.12, 0.12, 0.13), 0.4), false)
	BuildKit.box(lap, Vector3(0.36, 0.24, 0.015), Vector3(0, 0.12, -0.13), PlaceDetail.col(Color(0.12, 0.12, 0.13), 0.4), false, Vector3(-12, 0, 0))
	var scr := BuildKit.box(lap, Vector3(0.32, 0.2, 0.002), Vector3(0, 0.12, -0.121), BuildKit.emissive_mat(Color(0.12, 0.3, 0.2), 1.0), false, Vector3(-12, 0, 0))
	var _s := scr
	var screen_text := PlacesDay.label(lap, "PULS 7,4 /min ↑\nSIGNAL MP-W  ▲▲▲\nAKKU 4 %", Vector3(0, 0.13, -0.118), 22, Color(0.5, 1.0, 0.6))
	screen_text.pixel_size = 0.0012
	screen_text.rotation_degrees.x = -12.0
	BuildKit.cylinder(table, 0.045, 0.3, Vector3(-0.55, 0.91, 0.15), PlaceDetail.col(Color(0.2, 0.35, 0.6), 0.3, 0.6), false, Vector3.ZERO, -1.0, 10)
	BuildKit.box(table, Vector3(0.22, 0.01, 0.3), Vector3(-0.3, 0.765, 0.1), PlaceKit.mat("paper"), false, Vector3(0, 20, 0))
	PlaceDetail.chair(root, tp + Vector3(0.4, 0, 0.9), 200.0, "metal", true)
	# Probenkisten und Kühlbox mit Biogefahr-Zeichen
	for k in 4:
		var cp := PlaceKit.on_ground(root, -10.0 + k * 0.75, 18.0 + (k % 2) * 0.3)
		BuildKit.box(root, Vector3(0.6, 0.35, 0.42), cp + Vector3(0, 0.18, 0), PlaceDetail.col(Color(0.85, 0.85, 0.82), 0.5), k == 0, Vector3(0, k * 12.0, 0))
		PlaceDetail.sign(root, "RZ · PROBE %02d" % (k + 3), cp + Vector3(0, 0.25, 0) + Vector3(0, 0, 0.222).rotated(Vector3.UP, deg_to_rad(k * 12.0)), Vector2(0.32, 0.08), k * 12.0, Color(0.85, 0.85, 0.82), Color(0.7, 0.1, 0.08), 40, false)
	var cb := PlaceKit.on_ground(root, -11.5, 15.5)
	BuildKit.box(root, Vector3(0.7, 0.45, 0.45), cb + Vector3(0, 0.23, 0), PlaceDetail.col(Color(0.9, 0.85, 0.2), 0.4), true, Vector3(0, -25, 0))
	PlaceDetail.sign(root, "☣ BIOGEFAHR", cb + Vector3(0, 0.3, 0.24), Vector2(0.4, 0.12), -25.0, Color(0.9, 0.85, 0.2), Color(0.05, 0.05, 0.05), 50, false)
	# Bohrgerät: Dreibein mit Rohr schräg in die Flanke, Schlauch zum Fass, es tropft leuchtend
	var hull_side := PlaceKit.on_ground(root, 0.5, 10.0)
	for s in 3:
		var a := TAU * s / 3.0
		BuildKit.beam_between(root, hull_side + Vector3(0, 3.0, 0), hull_side + Vector3(cos(a) * 1.3, 0, sin(a) * 1.3), 0.04, PlaceDetail.col(Color(0.8, 0.45, 0.1), 0.5, 0.4))
	var drill_end := PlaceKit.on_ground(root, 2.4, 6.6, 1.8)
	BuildKit.beam_between(root, hull_side + Vector3(0, 2.9, 0), drill_end, 0.06, PlaceKit.mat("metal"))
	var barrel_p := PlaceKit.on_ground(root, -1.5, 12.5)
	PlaceDetail.barrel(root, barrel_p, "blue")
	HandKit.tube(root, PackedVector3Array([drill_end + Vector3(-0.3, -0.4, 0.4), drill_end.lerp(barrel_p, 0.5) + Vector3(0, -1.2, 0), barrel_p + Vector3(0, 0.95, 0)]), 0.04, PlaceDetail.col(Color(0.15, 0.15, 0.15), 0.6), 5)
	BuildKit.cylinder(root, 0.5, 0.01, PlaceKit.on_ground(root, 2.0, 7.4, 0.05), BuildKit.emissive_mat(Color(0.5, 0.32, 1.0), 1.0), false, Vector3.ZERO, -1.0, 12)
	# leerer Schutzanzug, flach im Schnee, Helm mit Sichtscheibe daneben
	var suit := Node3D.new()
	suit.name = "HazmatSuit"
	suit.position = PlaceKit.on_ground(root, -9.0, 8.0, 0.08)
	suit.rotation_degrees.y = 40.0
	root.add_child(suit)
	var orange := PlaceDetail.col(Color(0.9, 0.45, 0.1), 0.7)
	BuildKit.box(suit, Vector3(0.5, 0.1, 0.7), Vector3.ZERO, orange, false)
	for s: float in [-1.0, 1.0]:
		BuildKit.cylinder(suit, 0.08, 0.8, Vector3(s * 0.15, 0, 0.75), orange, false, Vector3(90, 0, s * 8.0), -1.0, 8)
		BuildKit.cylinder(suit, 0.07, 0.65, Vector3(s * 0.45, 0, -0.1), orange, false, Vector3(90, s * 50.0, 0), -1.0, 8)
	BuildKit.sphere(root, 0.17, PlaceKit.on_ground(root, -10.1, 7.2, 0.15), orange, Vector3(1.0, 0.9, 1.1), 10)
	BuildKit.box(root, Vector3(0.2, 0.12, 0.02), PlaceKit.on_ground(root, -10.0, 7.06, 0.17), PlaceDetail.col(Color(0.2, 0.25, 0.3), 0.05, 0.5), false, Vector3(0, 30, 0))
	# Stiefelspuren, die beim Anzug enden
	for k in 9:
		var c := Vector2(-2.0, 14.0).lerp(Vector2(-8.6, 8.3), k / 8.0) + Vector2(0.18 if k % 2 == 0 else -0.18, 0)
		BuildKit.box(root, Vector3(0.12, 0.004, 0.28), PlaceKit.on_ground(root, c.x, c.y, 0.07), PlaceDetail.col(Color(0.08, 0.07, 0.06)), false, Vector3(0, 45, 0))
	# eingefallenes Zelt
	var tent := TentModel.build(root, Vector3(2.15, 1.3, 2.2), {"name": "CampTent", "torn": true, "guys": false})
	tent.position = PlaceKit.on_ground(root, -14.0, 17.0)
	# an den Hang gelegt (stand mit einer Seite in der Luft)
	var tn := Vector3(PlaceKit.ground(root, -15.0, 17.0) - PlaceKit.ground(root, -13.0, 17.0), 2.0, PlaceKit.ground(root, -14.0, 16.0) - PlaceKit.ground(root, -14.0, 18.0)).normalized()
	tent.basis = Basis(Quaternion(Vector3.UP, tn)) * Basis(Vector3.UP, deg_to_rad(30.0))
	# Vermessung: Stativ mit gelbem Gerät, rot-weiße Fluchtstäbe
	var th := PlaceKit.on_ground(root, 12.0, 18.0)
	for s in 3:
		var a := TAU * s / 3.0 + 0.4
		BuildKit.beam_between(root, th + Vector3(0, 1.45, 0), th + Vector3(cos(a) * 0.5, 0, sin(a) * 0.5), 0.02, PlaceDetail.col(Color(0.65, 0.5, 0.25), 0.6))
	BuildKit.box(root, Vector3(0.2, 0.26, 0.16), th + Vector3(0, 1.6, 0), PlaceDetail.col(Color(0.95, 0.8, 0.1), 0.4), false, Vector3(0, 155, 0))
	for k in 3:
		var sp := PlaceKit.on_ground(root, 16.0 + k * 2.5, 12.0 - k * 4.0)
		for s in 4:
			BuildKit.cylinder(root, 0.02, 0.5, sp + Vector3(0, 0.25 + s * 0.5, 0), PlaceKit.mat("red" if s % 2 == 0 else "white"), false, Vector3(0, 0, 4), -1.0, 6)
	# Sperrschild am Weg
	var sp2 := PlaceKit.on_ground(root, -22.0, -12.0)
	var stand := Node3D.new()   # Pfosten, Tafel und Logo zusammen gedreht (Tafel stand quer zu ihren Pfosten)
	stand.name = "WarnSign"
	stand.position = sp2
	stand.rotation_degrees.y = 300.0
	root.add_child(stand)
	for s: float in [-0.7, 0.7]:
		BuildKit.box(stand, Vector3(0.08, 2.3, 0.08), Vector3(s, 0.75, 0), PlaceKit.mat("metal"), true)
	var warn := PlaceDetail.sign(stand, "SPERRGEBIET\nReZort Industries · Messfeld W\nBetreten verboten – Lebensgefahr", Vector3(0, 1.6, 0.06), Vector2(1.7, 0.7), 0.0, Color(0.95, 0.95, 0.92), Color(0.7, 0.08, 0.05), 40)
	var _w := warn
	# Firmenlogo klein und flach auf dem Schild (Christian 26.12.: hing riesig darüber und war nicht als Logo zu erkennen)
	AussenstelleMP4._logo(stand, Vector3(-0.68, 1.78, 0.105), 0.1, Color(0.12, 0.3, 0.2))
	PlaceDetail.litter(root, Vector3(-4, 0, 14), 9.0, 2601, 30, ["paper", "twig", "stone"], func(x: float, z: float) -> float: return PlaceKit.ground(root, x, z) + 0.02)


## Absperrung: Pfähle mit rot-weißem Band rund um den Rumpf, an einigen Stellen gerissen.
static func _cordon(root: Node3D) -> void:
	var tape := Color(0.9, 0.1, 0.08)
	var n := 12
	for k in n:
		var a := TAU * k / n
		var b := TAU * (k + 1) / n
		var p1 := PlaceKit.on_ground(root, CENTER.x + cos(a) * 31.0, CENTER.y + sin(a) * 26.0, 0.9)
		var p2 := PlaceKit.on_ground(root, CENTER.x + cos(b) * 31.0, CENTER.y + sin(b) * 26.0, 0.9)
		BuildKit.box(root, Vector3(0.05, 1.0, 0.05), p1 - Vector3(0, 0.45, 0), PlaceKit.mat("metal"), false)
		if k % 4 != 1 and absf(p1.y - p2.y) < 6.0:
			PlaceDetail.cable(root, p1, p2, 0.5, 0.014, tape)
		elif k % 4 == 1:
			PlaceDetail.cable(root, p1, p1.lerp(p2, 0.3) - Vector3(0, 0.85, 0), 0.1, 0.014, tape)


## Tote Krähen rund um den Rumpf.
static func _crows(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 999
	var black := PlaceDetail.col(Color(0.03, 0.03, 0.04), 0.5)
	for k in 7:
		var a := rng.randf() * TAU
		var r := rng.randf_range(12.0, 22.0)
		var c := PlaceKit.on_ground(root, CENTER.x + cos(a) * r, CENTER.y + sin(a) * r, 0.06)
		var bird := Node3D.new()
		bird.position = c
		bird.rotation_degrees = Vector3(0, rng.randf() * 360.0, 90.0 if k % 2 == 0 else 0.0)
		root.add_child(bird)
		BuildKit.sphere(bird, 0.12, Vector3.ZERO, black, Vector3(0.8, 0.6, 1.4), 8)
		BuildKit.sphere(bird, 0.07, Vector3(0, 0.03, 0.18), black, Vector3.ONE, 8)
		for s: float in [-1.0, 1.0]:
			BuildKit.box(bird, Vector3(0.3, 0.01, 0.16), Vector3(s * 0.2, -0.02, -0.02), black, false, Vector3(0, s * 20.0, s * 10.0))
