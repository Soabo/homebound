class_name Look
extends RefCounted
## Grafikstil (Christian 25.11.: „zu pixelig und zu klötzchenhaft“).
##   retro = wie bisher: grobe Bildpunkte, wenige Farbstufen, Pixel-Texturen, scharfe Kistenkanten
##   klar  = volle Auflösung, weich gefilterte Texturen, abgeschrägte Kanten an allen Kisten, rundere Zylinder
## Wird beim Programmstart aus den Einstellungen gesetzt (Settings.look) – die Welt baut sich danach mit dem
## passenden Stil. Ein Wechsel im Menü wirkt für Texturen und Kanten erst beim nächsten Laden.

## Foto-Waldboden im klaren Stil (Befehlszeile -- --no-photo-floor schaltet ihn ab, für Vergleichsbilder)
static var forest_photo: bool = not ("--no-photo-floor" in OS.get_cmdline_user_args())
static var smooth := false

static var _bevel_cache: Dictionary = {}
static var _patched := false


static func set_style(style: String) -> void:
	smooth = style == "klar"


## Texturfilter für alle Materialien mit Pixel-Texturen
static func tex_filter() -> BaseMaterial3D.TextureFilter:
	return BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if smooth else BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS


## Filter-Angabe für Shader-Texte (Gelände, Pflanzen, Wasser)
static func shader_code(code: String) -> String:
	if not smooth:
		return code
	return code.replace("filter_nearest_mipmap", "filter_linear_mipmap_anisotropic")


## Shader-Dateien mit Pixel-Filter auf den gewählten Stil umstellen (einmal vor dem Weltaufbau).
static func patch_shaders() -> void:
	if _patched or not smooth:
		return
	_patched = true
	for p in ["res://shaders/ground.gdshader", "res://shaders/foliage.gdshader", "res://shaders/water.gdshader"]:
		var sh := load(p) as Shader
		if sh:
			sh.code = shader_code(sh.code)


## Zylinder-/Kugelunterteilung: im klaren Stil runder (bewusst eckige Formen mit ≤ 4 Seiten bleiben)
static func segments(n: int) -> int:
	if smooth and n >= 5:
		return maxi(n, 14)
	return n


## Kiste mit abgeschrägten Kanten (nur klarer Stil). Gleiche Maße teilen sich ein Netz.
static func bevel_box(size: Vector3) -> Mesh:
	var mn := minf(size.x, minf(size.y, size.z))
	var b := clampf(mn * 0.14, 0.0, 0.022)
	var key := "%d_%d_%d" % [roundi(size.x * 1000.0), roundi(size.y * 1000.0), roundi(size.z * 1000.0)]
	if _bevel_cache.has(key):
		return _bevel_cache[key]
	var h := size * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Hauptflächen (je Achse und Seite), eingerückt um b an den Rändern
	for ax in 3:
		var u := (ax + 1) % 3
		var v := (ax + 2) % 3
		for s: float in [-1.0, 1.0]:
			var pts: Array[Vector3] = []
			for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[ax] = s * h[ax]
				p[u] = c.x * (h[u] - b)
				p[v] = c.y * (h[v] - b)
				pts.append(p)
			var n := Vector3.ZERO
			n[ax] = s
			HandKit.quad_flat(st, pts[0], pts[1], pts[2], pts[3], n)
	# Kantenschrägen: 12 Kanten, jeweils entlang einer Achse
	for ax in 3:
		var u := (ax + 1) % 3
		var v := (ax + 2) % 3
		for su: float in [-1.0, 1.0]:
			for sv: float in [-1.0, 1.0]:
				var q: Array[Vector3] = []
				for e: float in [-1.0, 1.0]:
					var a := Vector3.ZERO
					a[ax] = e * (h[ax] - b)
					a[u] = su * h[u]
					a[v] = sv * (h[v] - b)
					var c2 := Vector3.ZERO
					c2[ax] = e * (h[ax] - b)
					c2[u] = su * (h[u] - b)
					c2[v] = sv * h[v]
					q.append(a)
					q.append(c2)
				var n := Vector3.ZERO
				n[u] = su
				n[v] = sv
				HandKit.quad_flat(st, q[0], q[2], q[3], q[1], n.normalized())
	# Ecken: 8 kleine Dreiecke
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var a := Vector3(sx * h.x, sy * (h.y - b), sz * (h.z - b))
				var c3 := Vector3(sx * (h.x - b), sy * h.y, sz * (h.z - b))
				var d := Vector3(sx * (h.x - b), sy * (h.y - b), sz * h.z)
				var n := Vector3(sx, sy, sz).normalized()
				HandKit.tri(st, a, c3, d, n, n, n)
	var mesh := st.commit()
	_bevel_cache[key] = mesh
	return mesh


## Foto-Texturen (Christian 25.11.) für Materialien im klaren Stil: Farbe + Normalen + Rauheit.
## Sätze: "rock" = Fels (Felsbrocken, Granit, Höhle), "wood_floor" = Hüttenboden. Gibt true zurück, wenn gesetzt.
const PHOTO_SETS := {
	"rock": "res://assets/textures/ground/rock_",
	"wood_floor": "res://assets/textures/ground/wood_floor_",
	"logs": "res://assets/textures/ground/logs_",
	"furn_fine": "res://assets/textures/ground/furn_fine_",
	# gleiche Fotos, nur das Orange herausgenommen (Christian 23.12., tools/textures_gen2.py „oak“)
	"furn_table": "res://assets/textures/gen/oak_top_",
	"furn_cabinet": "res://assets/textures/gen/oak_",
	"furn_painted": "res://assets/textures/ground/furn_painted_",
	# Stoffe (Christian 27.11., Poly Haven CC0): Couch, Bettwäsche, Vorhänge, Säcke, Kinderbett, Wolldecke
	"fab_couch": "res://assets/textures/ground/fab_couch_",
	"fab_bed": "res://assets/textures/ground/fab_bed_",
	"fab_curtain": "res://assets/textures/ground/fab_curtain_",
	"fab_sack": "res://assets/textures/ground/fab_sack_",
	"fab_kids": "res://assets/textures/ground/fab_kids_",
	"fab_blanket": "res://assets/textures/ground/fab_blanket_",
	# Orte (27.11.): Kalkputz, Wellblech, Beton, Rost, Holzschindeln, Kies
	"plaster": "res://assets/textures/gen/plaster_",
	"corrugated": "res://assets/textures/ground/corrugated_",
	"concrete": "res://assets/textures/ground/concrete_",
	"rust": "res://assets/textures/ground/rust_",
	"shingles_wood": "res://assets/textures/ground/shingles_wood_",
	"gravel": "res://assets/textures/ground/gravel_",
	"gred": "res://assets/textures/ground/gred_",
	"plank_wall": "res://assets/textures/ground/plank_wall_",
	"plank_wall_v": "res://assets/textures/ground/plank_wall_v_",
	# Rinde (Christian 17.12.)
	"bark_spruce": "res://assets/textures/ground/bark_spruce_",
	"bark_pine": "res://assets/textures/ground/bark_pine_",
	"bark_beech": "res://assets/textures/ground/bark_beech_",
	"bark_birch": "res://assets/textures/ground/bark_birch_",
	"bark_dead": "res://assets/textures/ground/bark_dead_",
	# Ersatz für die 64-px-Pixeltexturen (Christian 23.12., tools/textures_gen2.py)
	"metal": "res://assets/textures/gen/metal_",
	"fab_plain": "res://assets/textures/gen/fab_plain_",
	"cardboard": "res://assets/textures/gen/cardboard_",
	"fab_plaid": "res://assets/textures/gen/fab_plaid_",
	"moss": "res://assets/textures/gen/moss_",
	"soil": "res://assets/textures/gen/soil_",
	"masonry": "res://assets/textures/gen/masonry_",
	"log_end": "res://assets/textures/gen/log_end_",
	"alien_skin": "res://assets/textures/gen/alien_skin_",
	"oak": "res://assets/textures/gen/oak_",
	"oak_top": "res://assets/textures/gen/oak_top_",
	"rug": "res://assets/textures/gen/rug_",
}

## Christian 23.12.2026 („ob noch irgendwo grobe Texturen verwendet werden“): Jede alte Pixeltextur bekommt im klaren Stil einen
## Foto-Satz. Je Art: [Satz, mittlere Farbe der Pixeltextur, mittlere Farbe des Fotos, Kachel = Wiederholung × Faktor, mindestens m].
## Der Farbstich wird aus beiden Mittelfarben umgerechnet – so behält jedes Ding seine gewohnte Farbe.
const STAND_IN := {
	"planks_h": ["oak_top", Color8(106, 69, 40), Color8(139, 102, 76), 1.4, 0.8],
	"planks_v": ["oak", Color8(109, 72, 41), Color8(132, 97, 69), 1.3, 0.8],
	"planks_h_big": ["plank_wall", Color8(106, 69, 40), Color8(134, 108, 77), 2.0, 2.0],
	"planks_v_big": ["plank_wall_v", Color8(109, 72, 41), Color8(134, 108, 77), 2.0, 2.0],
	"floor": ["wood_floor", Color8(97, 65, 39), Color8(91, 74, 56), 1.6, 1.6],
	"logs": ["logs", Color8(103, 70, 41), Color8(109, 89, 77), 1.4, 0.8],
	"bark": ["bark_spruce", Color8(66, 51, 39), Color8(147, 141, 133), 1.0, 0.6],
	"stone": ["rock", Color8(92, 88, 82), Color8(130, 128, 120), 1.6, 0.8],
	"stone_dark": ["rock", Color8(66, 61, 57), Color8(130, 128, 120), 1.6, 0.8],
	"stone_big": ["masonry", Color8(98, 94, 88), Color8(110, 107, 99), 1.7, 1.0],
	"stone_dark_big": ["masonry", Color8(68, 63, 59), Color8(110, 107, 99), 1.7, 1.0],
	"concrete": ["concrete", Color8(110, 108, 103), Color8(148, 149, 143), 3.0, 1.5],
	"shingles": ["shingles_wood", Color8(64, 57, 46), Color8(93, 81, 70), 0.9, 0.9],
	"fabric": ["fab_plain", Color8(105, 105, 90), Color8(135, 135, 131), 1.0, 0.4],
	"fabric_red": ["fab_plain", Color8(113, 34, 29), Color8(135, 135, 131), 1.0, 0.4],
	"cardboard": ["cardboard", Color8(105, 105, 90), Color8(168, 142, 107), 2.0, 0.5],
	"blanket": ["fab_plaid", Color8(74, 57, 61), Color8(69, 44, 50), 1.0, 0.5],
	"rug": ["rug", Color8(100, 70, 58), Color8(110, 83, 72), 1.0, 1.0],
	"metal": ["metal", Color8(72, 67, 66), Color8(147, 142, 139), 2.0, 0.8],
	"grass_ground": ["soil", Color8(238, 238, 231), Color8(159, 157, 152), 1.6, 0.9],
	"moss": ["moss", Color8(63, 89, 34), Color8(64, 88, 32), 1.5, 0.6],
	"alien_skin": ["alien_skin", Color8(132, 139, 130), Color8(126, 132, 123), 1.0, 0.5],
}
## Leichter Schmutz und Abrieb auf einfarbig Gestrichenem (Christian 23.12.) – am Objekt festgemacht, schwimmt also nicht.
static func grime(m: StandardMaterial3D) -> void:
	if not smooth or not forest_photo or m.albedo_color.a < 0.99:
		return
	m.albedo_texture = load("res://assets/textures/gen/grime.jpg")
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE / 2.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


## Ab dieser Wiederholung (m) ist es eine große Fläche: Bretterwand statt Möbelholz, Mauerwerk statt Einzelstein.
const BIG_FROM := {"planks_h": 0.95, "planks_v": 0.95, "stone": 0.65, "stone_dark": 0.65}


## Gibt einem Material mit Pixeltextur (Art, Wiederholung in m) den passenden Foto-Satz. true = ersetzt.
static func dress(m: StandardMaterial3D, kind: String, repeat_m: float) -> bool:
	if not smooth or not forest_photo or m == null:
		return false
	var key := kind
	if BIG_FROM.has(kind) and repeat_m >= float(BIG_FROM[kind]):
		key = kind + "_big"
	if not STAND_IN.has(key):
		return false
	var d: Array = STAND_IN[key]
	var tint := m.albedo_color
	var rough := m.roughness
	if not apply_photo(m, String(d[0])):
		return false
	var a: Color = d[1]
	var b: Color = d[2]
	# Bilder sind sRGB, Farbstiche rechnet die Engine linear
	a = a.srgb_to_linear()
	b = b.srgb_to_linear()
	var t := tint.srgb_to_linear()
	m.albedo_color = Color(t.r * a.r / b.r, t.g * a.g / b.g, t.b * a.b / b.b, tint.a).linear_to_srgb()
	m.normal_scale = 0.7
	m.uv1_scale = Vector3.ONE / maxf(repeat_m * float(d[3]), float(d[4]))
	if kind == "metal":
		m.roughness = clampf(rough * 1.35, 0.35, 1.0)
	return true


## Kopie eines Materials mit Foto-Satz (nur im klaren Stil; sonst bleibt es das gezeichnete Material).
## tile_m = Kachelgröße in Metern (Materialien von tex_mat sind dreiseitig in Weltkoordinaten projiziert), tint = Farbe darüber.
static func photo_mat(base: Material, set_name: String, tile_m: float, tint: Color = Color.WHITE) -> Material:
	if not smooth or not forest_photo or not (base is StandardMaterial3D) or not PHOTO_SETS.has(set_name):
		return base
	var m := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.albedo_color = tint
	m.uv1_scale = Vector3.ONE / tile_m
	apply_photo(m, set_name)
	m.normal_scale = 0.5   # Möbel: Holzporen nur andeuten, sonst wirkt es wie Pressspan
	return m


static func apply_photo(m: StandardMaterial3D, set_name: String) -> bool:
	if not smooth or not forest_photo or m == null or not PHOTO_SETS.has(set_name):
		return false
	var base := String(PHOTO_SETS[set_name])
	m.albedo_texture = load(base + "color.jpg")
	m.normal_enabled = true
	m.normal_texture = load(base + "normal.jpg")
	m.normal_scale = 1.0
	m.roughness_texture = load(base + "rough.jpg")
	m.roughness = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return true
