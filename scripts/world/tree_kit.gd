class_name TreeKit
extends RefCounted
## Baumarten für Tal (`Forest`) und großen Wald (`WildForest`): Fichte, Kiefer, Buche, Birke, alter Laubbaum,
## abgestorbener Baum (Dürrständer) und Jungwuchs (junge Fichte, junger Laubbaum, ohne Kollision).
## Bayerwald (Etappe 3): dazu tote Fichten auf Totholzflächen („snag“, silbergrau, Aststummel, oft abgebrochene Spitze),
## alte Hutebuchen auf den Schachten („hute“, kurzer dicker Stamm, riesige Krone) und Spirken im Filz („bog_pine“).
## Ein Baum ist ein Dictionary {x, z, g, kind, h, r, yaw, seed}; `build` legt seine Teile in `Parts` ab.
## Wie oft welche Art wächst (nach Höhe, Nähe zum Wasser, Waldrand) steht in WorldConfig (forest_*).

const KINDS := ["spruce", "pine", "beech", "birch", "leaf", "dead"]

## Teile eines Waldstücks, je Material ein MultiMesh.
class Parts:
	extends RefCounted
	var trunks: Array[Transform3D] = []      ## Rinde braun (Fichte, Kiefer, Laubbaum, Äste)
	var trunk_cols: Array[Color] = []
	var birch: Array[Transform3D] = []       ## Birkenrinde
	var birch_cols: Array[Color] = []
	var smooth: Array[Transform3D] = []      ## Buchenrinde
	var smooth_cols: Array[Color] = []
	var pine: Array[Transform3D] = []        ## Kiefernrinde (Kiefer, Spirke) – eigenes Foto im klaren Stil
	var pine_cols: Array[Color] = []
	var dead: Array[Transform3D] = []        ## totes Holz (Dürrständer, Borkenkäfer-Fichten)
	var dead_cols: Array[Color] = []
	var cones: Array[Transform3D] = []       ## Nadel-Etagen
	var cone_cols: Array[Color] = []
	var crowns: Array[Transform3D] = []      ## Laubbüschel
	var crown_cols: Array[Color] = []
	var saplings: Array[Transform3D] = []    ## Dickicht aus jungen Fichten/Tannen
	var sapling_cols: Array[Color] = []
	var copper: Array[Transform3D] = []      ## junge Buchen mit Winterlaub
	var copper_cols: Array[Color] = []
	## Kleinteile am Baum (Wurzelstücke, Aststummel) je Rinde – eigenes, einfaches Netz, ohne Schatten, nur aus der Nähe
	## (Bildrate 23.12.: im Tal waren das 50 000 Stück, die überall und viermal in die Schatten gezeichnet wurden)
	var twigs := {"bark": [[] as Array[Transform3D], [] as Array[Color]], "smooth": [[] as Array[Transform3D], [] as Array[Color]],
		"pine": [[] as Array[Transform3D], [] as Array[Color]], "dead": [[] as Array[Transform3D], [] as Array[Color]]}


static var _cfg: WorldConfig
static var _root_mesh: CylinderMesh


## Netz für Wurzelstücke und Aststummel: sechs Seiten, ohne Deckel (12 statt 60 Dreiecke).
static func root_mesh() -> CylinderMesh:
	if _root_mesh == null:
		_root_mesh = CylinderMesh.new()
		_root_mesh.top_radius = 0.55
		_root_mesh.bottom_radius = 1.0
		_root_mesh.height = 1.0
		_root_mesh.radial_segments = 6
		_root_mesh.rings = 0
		_root_mesh.cap_top = false
		_root_mesh.cap_bottom = false
	return _root_mesh

## Rinde je Art (Christian 17.12.: eigene Fotos für Fichte, Kiefer, Buche, Birke, Totholz).
## [gezeichnete Textur, Foto-Satz, Kachel waagrecht m, Kachel senkrecht m]
const BARKS := {
	"bark": ["bark", "bark_spruce", 1.0, 1.4],
	"pine": ["bark", "bark_pine", 1.1, 1.1],
	"smooth": ["smooth_bark", "bark_beech", 1.0, 1.45],
	"birch": ["birch_bark", "bark_birch", 1.0, 1.0],
	"dead": ["bark", "bark_dead", 0.5, 1.0],
}


## Rindenmaterial (dreiseitig in Weltkoordinaten, Shader shaders/bark.gdshader). Im klaren Stil das Foto – dann ohne
## Eckpunktfarbe (die Fotos haben ihre Farbe). Christian 17.12.: Das eingebaute „World Triplanar“ streckte die Rinde im
## Sammel-Netz zu senkrechten Streifen – darum eigener Shader, der Lage und Richtung erst im Fragment bestimmt.
static var _bark_cache: Dictionary = {}

static func bark_mat(which: String) -> ShaderMaterial:
	if _bark_cache.has(which):
		return _bark_cache[which]
	var d: Array = BARKS.get(which, BARKS["bark"])
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/bark.gdshader")
	var photo := Look.smooth and Look.forest_photo and Look.PHOTO_SETS.has(String(d[1]))
	if photo:
		var base := String(Look.PHOTO_SETS[String(d[1])])
		m.set_shader_parameter("albedo_tex", load(base + "color.jpg"))
		m.set_shader_parameter("normal_tex", load(base + "normal.jpg"))
		m.set_shader_parameter("rough_tex", load(base + "rough.jpg"))
		m.set_shader_parameter("has_normal", true)
		m.set_shader_parameter("has_rough", true)
		m.set_shader_parameter("use_vertex_color", false)
		m.set_shader_parameter("tint", {"dead": Color(0.92, 0.9, 0.88), "pine": Color(0.82, 0.76, 0.74)}.get(which, Color(0.95, 0.95, 0.95)))
		m.set_shader_parameter("tile", Vector2(float(d[2]), float(d[3])))
		m.set_shader_parameter("rough_value", 1.0)
		m.set_shader_parameter("plates", {"bark": 0.22, "dead": 0.35}.get(which, 0.0))
		m.set_shader_parameter("moss", {"bark": 0.3, "smooth": 0.35, "dead": 0.6, "pine": 0.3}.get(which, 0.0))
		m.set_shader_parameter("lichen", {"smooth": 0.1, "bark": 0.0}.get(which, 0.0))
		m.set_shader_parameter("foot_moss", {"smooth": 1.0, "bark": 0.55, "birch": 0.5}.get(which, 0.0))
		m.set_shader_parameter("moss_tex", load("res://assets/textures/ground/bark_moss.jpg"))
		m.set_shader_parameter("snow_side", {"birch": 0.7}.get(which, 1.0))
	else:
		var t := 1.5 if which in ["bark", "pine", "dead"] else (1.6 if which == "smooth" else 1.2)
		m.set_shader_parameter("albedo_tex", TextureFactory.get_texture(String(d[0])))
		m.set_shader_parameter("tile", Vector2(t, t))
	_bark_cache[which] = m
	return m


static func cfg() -> WorldConfig:
	if _cfg == null:
		_cfg = load("res://data/world/world_state.tres") as WorldConfig
	return _cfg


## Art für einen Platz: roll 0..1, g = Höhe, wet = 0..1 (nah am Bach/See), edge = 0..1 (Lichtung/Waldrand).
## beech = Buchenbestand 0..1 (WorldMap.beech_at), −1 = Durchschnitt.
static func pick_kind(roll: float, g: float, wet: float, edge: float, beech: float = -1.0) -> String:
	var c := cfg()
	var high := smoothstep(40.0, 90.0, g)
	var w := {
		"spruce": c.forest_spruce + 0.4 * high,
		"pine": c.forest_pine + 0.1 * high,
		"beech": c.forest_beech * (1.0 - high),
		"birch": (c.forest_birch + 0.25 * wet + 0.15 * edge) * (1.0 - 0.7 * high),
		"leaf": c.forest_leaf * (1.0 - high),
		"dead": c.forest_dead,
	}
	if beech >= 0.0:
		w["beech"] *= lerpf(c.beech_outside, c.beech_stand_boost, beech)
		w["spruce"] *= lerpf(1.1, 0.5, beech)
	var total := 0.0
	for k: String in KINDS:
		total += float(w[k])
	var acc := 0.0
	for k: String in KINDS:
		acc += float(w[k]) / total
		if roll <= acc:
			return k
	return "spruce"


## Höhe und Stammdicke je Art (size 0..1).
static func make(x: float, z: float, g: float, kind: String, size: float, yaw: float, seed_value: int) -> Dictionary:
	var h := 0.0
	var r := 0.0
	match kind:
		"spruce": h = lerpf(12.0, 23.0, size); r = lerpf(0.2, 0.38, size)
		"pine": h = lerpf(13.0, 21.0, size); r = lerpf(0.22, 0.34, size)
		"beech": h = lerpf(14.0, 21.0, size); r = lerpf(0.32, 0.52, size)
		"birch": h = lerpf(9.0, 15.0, size); r = lerpf(0.11, 0.19, size)
		"leaf": h = lerpf(8.0, 12.0, size); r = lerpf(0.2, 0.38, size)
		"dead": h = lerpf(7.0, 14.0, size); r = lerpf(0.16, 0.3, size)
		"snag": h = lerpf(11.0, 19.0, size); r = lerpf(0.2, 0.34, size)
		"hute": h = lerpf(17.0, 23.0, size); r = lerpf(0.75, 1.05, size)
		"bog_pine": h = lerpf(3.5, 7.5, size); r = lerpf(0.08, 0.14, size)
		"young_spruce": h = lerpf(1.1, 3.4, size); r = 0.0
		"young_thicket": h = lerpf(0.8, 2.7, size * size); r = 0.0
		"young_leaf": h = lerpf(1.4, 3.2, size); r = 0.035
	h *= lerpf(1.0, 0.6, smoothstep(100.0, 150.0, g))
	return {"x": x, "z": z, "g": g, "kind": kind, "h": h, "r": r, "yaw": yaw, "seed": seed_value}


static func is_young(t: Dictionary) -> bool:
	return String(t["kind"]).begins_with("young")


## Teile eines Baums anlegen. lod 2 = nah (voll), 1 = fern (wenige Teile). body: Kollision (nur große Bäume).
static func build(t: Dictionary, lod: int, p: Parts, body: StaticBody3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(t["seed"])
	var x: float = t["x"]
	var z: float = t["z"]
	var g: float = t["g"]
	var h: float = t["h"]
	var r: float = t["r"]
	var yaw: float = t["yaw"]
	var kind := String(t["kind"])
	var near := lod == 2
	match kind:
		"spruce":
			var th := h * 0.85
			_trunk(p.trunks, p.trunk_cols, x, z, g, r, th, yaw, rng, 0.04, Color(0.9, 0.85, 0.8).lerp(Color(1.15, 1.05, 0.95), rng.randf()))
			var green := Color(0.06, 0.13, 0.07).lerp(Color(0.11, 0.18, 0.09), rng.randf())
			# Christians Fotos 01.01.: Im Bestand sind die Stämme unten kahl, die grüne Krone beginnt erst weit oben (Waldrand: Äste bis unten)
			var low := rng.randf_range(0.12, 0.22)
			var bare := rng.randf() < cfg().bare_spruce_share and float(t.get("open", 0.0)) < 0.5
			if bare:
				low = rng.randf_range(0.30, 0.48)
			_fir(p, x, z, g, h, yaw, rng, green, (7 if bare else 9) if near else 3, rng.randf_range(0.125, 0.165), low, near)
			if bare and near:
				_dead_twigs(p, x, z, g, h * 0.08, h * (low + 0.06), r, rng)
		"pine":
			var th := h * 0.86
			_trunk(p.pine, p.pine_cols, x, z, g, r, th, yaw, rng, 0.05, Color(1.3, 0.92, 0.66) * rng.randf_range(0.9, 1.05))
			# Schirmkrone: wenige flache, breite Nadel-Etagen ganz oben
			var green := Color(0.07, 0.12, 0.08).lerp(Color(0.1, 0.16, 0.09), rng.randf())
			var layers := 5 if near else 2
			var crown_r := h * rng.randf_range(0.13, 0.17)
			for i in layers:
				var f := float(i) / maxf(layers - 1, 1)
				var lr := crown_r * lerpf(1.0, 0.45, f) * rng.randf_range(0.85, 1.15)
				var lh := h * (0.09 if near else 0.14)
				var cy := g + lerpf(h * 0.68, h * 0.93, f)
				var off := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)) * (1.0 - f)
				p.cones.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), yaw + i * 1.1, rng.randf_range(-0.12, 0.12))).scaled(Vector3(lr, lh, lr)),
						Vector3(x, cy, z) + off))
				var col := green * lerpf(0.85, 1.15, f)
				col.a = 1.0
				p.cone_cols.append(col)
		"beech":
			var th := h * 0.56
			_trunk(p.smooth, p.smooth_cols, x, z, g, r, th, yaw, rng, 0.03, Color(1.15, 1.12, 1.0) * rng.randf_range(0.9, 1.15))
			if bare_crowns():
				_bare_beech(p, x, z, g, h, th, r, yaw, rng, near)
				return _foot(t, near, p, body, rng)
			_crown(p, x, z, g + th - 0.2, rng, 15 if near else 4, Vector2(2.6, 3.9), Vector3(3.1, 2.2, 3.1),
					Color(0.6, 0.82, 0.45), Color(0.78, 0.9, 0.5), near)
		"birch":
			var th := h * 0.8
			_trunk(p.birch, p.birch_cols, x, z, g, r, th, yaw, rng, 0.1, Color(0.86, 0.83, 0.76) * rng.randf_range(0.9, 1.05))
			# schmale, hohe Krone aus kleinen hellen Büscheln
			var count := 9 if near else 3
			for i in count:
				var f := float(i) / maxf(count - 1, 1)
				var off := Vector3(rng.randf_range(-1.3, 1.3), lerpf(-h * 0.35, h * 0.12, f), rng.randf_range(-1.3, 1.3))
				var s := rng.randf_range(1.3, 2.1) * (1.0 if near else 1.5)
				p.crowns.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))).scaled(Vector3(s, s * 1.2, s)),
						Vector3(x, g + th, z) + off))
				var lc := (Color(0.95, 0.72, 0.68) if bare_crowns() else Color(0.95, 1.08, 0.62)) * rng.randf_range(0.85, 1.1)
				lc.a = 1.0
				p.crown_cols.append(lc)
		"leaf":
			var th := h * 0.62
			_trunk(p.trunks, p.trunk_cols, x, z, g, r, th, yaw, rng, 0.04, Color(0.9, 0.85, 0.8).lerp(Color(1.15, 1.05, 0.95), rng.randf()))
			_crown(p, x, z, g + th - 0.4, rng, 9 if near else 3, Vector2(2.2, 3.4), Vector3(1.8, 1.4, 1.8),
					Color(0.6, 0.72, 0.5), Color(0.85, 0.95, 0.62), near)
		"dead":
			var th := h * 0.78
			var grey := Color(0.72, 0.7, 0.68) * rng.randf_range(0.85, 1.05)
			_trunk(p.dead, p.dead_cols, x, z, g, r, th, yaw, rng, 0.06, grey)
			# kahle Äste
			for i in (rng.randi_range(3, 6) if near else 2):
				var ay := g + th * rng.randf_range(0.35, 0.85)
				var ang := rng.randf() * TAU
				var tilt := rng.randf_range(0.7, 1.15)
				var len := rng.randf_range(1.2, 2.8) * (h / 12.0)
				var b := Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, tilt)
				var mid := Vector3(x, ay, z) + b * Vector3(0, len * 0.5, 0)
				p.dead.append(Transform3D(b.scaled_local(Vector3(r * 0.22, len, r * 0.22)), mid))
				p.dead_cols.append(grey)
		"snag":
			# tote Fichte nach dem Borkenkäfer: silbergrau, Rinde in Fetzen, viele kurze Aststummel; jede dritte ohne Spitze
			var broken := rng.randf() < 0.35
			var th := h * (rng.randf_range(0.55, 0.75) if broken else 0.95)
			var grey := Color(0.82, 0.8, 0.78) * rng.randf_range(0.85, 1.08)
			_trunk(p.dead, p.dead_cols, x, z, g, r, th, yaw, rng, 0.05, grey)
			var stubs := rng.randi_range(9, 16) if near else 3
			for i in stubs:
				var f := rng.randf_range(0.3, 0.97)
				var ay := g + th * f - 0.3
				var len := rng.randf_range(0.4, 1.6) * (1.0 - f * 0.6) * (h / 15.0)
				var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(1.6, 2.1))
				p.dead.append(Transform3D(b.scaled_local(Vector3(r * 0.12, len, r * 0.12)), Vector3(x, ay, z) + b * Vector3(0, len * 0.5, 0)))
				p.dead_cols.append(grey * 0.92)
			if broken and near:
				# Bruchstück liegt daneben
				var ang := rng.randf() * TAU
				var fall := h - th
				var bb := Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, PI * 0.5 - 0.06)
				var dir := bb * Vector3.UP
				p.dead.append(Transform3D(bb.scaled_local(Vector3(r * 0.75, fall, r * 0.75)),
						Vector3(x, g + 0.15, z) + dir * (fall * 0.5 + r * 2.0)))
				p.dead_cols.append(grey * 0.8)
		"hute":
			# alte Hutebuche auf der Weide: kurzer, dicker Stamm, drei starke Äste, breite niedrige Krone
			var th := h * 0.32
			var bark := Color(1.05, 1.03, 0.95) * rng.randf_range(0.85, 1.0)
			_trunk(p.smooth, p.smooth_cols, x, z, g, r, th, yaw, rng, 0.02, bark)
			for i in 3:
				var ang := yaw + TAU * i / 3.0 + rng.randf_range(-0.4, 0.4)
				var tilt := rng.randf_range(0.45, 0.8)
				var len := h * rng.randf_range(0.3, 0.42)
				var b := Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, tilt)
				p.smooth.append(Transform3D(b.scaled_local(Vector3(r * 0.45, len, r * 0.45)), Vector3(x, g + th - 0.5, z) + b * Vector3(0, len * 0.5, 0)))
				var sc := bark * 0.95
				sc.a = 1.0
				p.smooth_cols.append(sc)
			_crown(p, x, z, g + th + h * 0.25, rng, 24 if near else 7, Vector2(3.4, 5.0), Vector3(6.5, 3.0, 6.5),
					Color(0.6, 0.82, 0.45), Color(0.78, 0.9, 0.5), near)
		"bog_pine":
			# Spirke im Filz: niedrige, krumme Kiefer mit kleiner Krone
			var th := h * 0.8
			_trunk(p.pine, p.pine_cols, x, z, g, r, th, yaw, rng, 0.14, Color(1.1, 0.85, 0.65) * rng.randf_range(0.85, 1.0))
			var green := Color(0.06, 0.11, 0.07).lerp(Color(0.09, 0.14, 0.08), rng.randf())
			for i in (4 if near else 2):
				var f := float(i) / 3.0
				var lr := h * 0.22 * lerpf(1.0, 0.4, f) * rng.randf_range(0.8, 1.2)
				p.cones.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), yaw + i, rng.randf_range(-0.2, 0.2))).scaled(Vector3(lr, h * 0.12, lr)),
						Vector3(x + rng.randf_range(-0.3, 0.3), g + lerpf(h * 0.45, h * 0.88, f), z + rng.randf_range(-0.3, 0.3))))
				var col := green * lerpf(0.9, 1.15, f)
				col.a = 1.0
				p.cone_cols.append(col)
		"young_thicket":
			# Dickicht: dicht stehende, bis zum Boden grüne Jungfichten – wenige Etagen, weil es viele sind
			# (eigenes, lichtes Netz mit Astquirlen: ein Stück je Bäumchen)
			var green := Color(0.78, 0.86, 0.80).lerp(Color(1.05, 1.08, 0.86), rng.randf())
			var wide := h * rng.randf_range(0.85, 1.15)
			p.saplings.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), yaw, rng.randf_range(-0.05, 0.05))).scaled(Vector3(wide, h, wide)), Vector3(x, g - 0.03, z)))
			green.a = 1.0
			p.sapling_cols.append(green)
		"young_spruce":
			var green := Color(0.08, 0.15, 0.08).lerp(Color(0.13, 0.21, 0.1), rng.randf())
			_fir(p, x, z, g - 0.05, h, yaw, rng, green, 5 if near else 2, rng.randf_range(0.2, 0.26), 0.05, near)
		"young_leaf":
			_trunk(p.trunks, p.trunk_cols, x, z, g, 0.035, h * 0.8, yaw, rng, 0.08, Color(1.0, 0.9, 0.8))
			if bare_crowns():
				# junge Buchen behalten ihr kupferfarbenes Laub den ganzen Winter
				var tiers := 4 if near else 1
				for i in tiers:   # flache, waagrechte Zweige in Etagen – jede mittig am Stämmchen, sonst schwebt sie (Christian 01.01.2027)
					var up := lerpf(0.42, 0.8, (i + 0.5) / tiers) if near else 0.62
					var cs := rng.randf_range(0.75, 1.1) * lerpf(1.1, 0.62, (i + 0.5) / tiers)
					if near:
						for k in 3:   # die Ästchen, an denen das Laub hängt
							var len := cs * rng.randf_range(0.7, 0.95)
							var tb := Basis(Vector3.UP, yaw + i * 1.3 + k * TAU / 3.0) * Basis(Vector3.RIGHT, rng.randf_range(1.3, 1.5))
							(p.twigs["bark"][0] as Array[Transform3D]).append(Transform3D(tb.scaled_local(Vector3(0.011, len, 0.011)), Vector3(x, g + h * up - 0.06, z) + tb * Vector3(0, len * 0.5, 0)))
							(p.twigs["bark"][1] as Array[Color]).append(Color(0.62, 0.58, 0.54))
					p.copper.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(cs, cs * 0.34, cs)), Vector3(x + rng.randf_range(-0.06, 0.06), g + h * up, z + rng.randf_range(-0.06, 0.06))))
					var cc := Color(1.0, 0.62, 0.42) * rng.randf_range(0.8, 1.1)
					cc.a = 1.0
					p.copper_cols.append(cc)
			else:
				_crown(p, x, z, g + h * 0.75, rng, 3 if near else 1, Vector2(0.7, 1.15), Vector3(0.6, 0.5, 0.6),
						Color(0.7, 0.88, 0.5), Color(0.9, 1.0, 0.6), near)
	_foot(t, near, p, body, rng)


## Kahle Laubkronen (nur im klaren Stil, dort gibt es das gezeichnete Gezweig)
static func bare_crowns() -> bool:
	return Look.smooth and Look.forest_photo


## Buche im Winter: der Stamm teilt sich in steil aufstrebende Äste, daran Fächer aus feinem, rötlichem Gezweig.
static func _bare_beech(p: Parts, x: float, z: float, g: float, h: float, th: float, r: float, yaw: float, rng: RandomNumberGenerator, near: bool) -> void:
	var fork := Vector3(x, g + th - 0.5, z)
	var n := rng.randi_range(4, 5) if near else 3
	for i in n:
		var ang := yaw + TAU * i / float(n) + rng.randf_range(-0.35, 0.35)
		var tilt := rng.randf_range(0.14, 0.5) if i > 0 else 0.05
		var len := (h - th) * rng.randf_range(0.55, 0.8)
		var b := Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, tilt)
		var low := Vector3(0, -th * rng.randf_range(0.0, 0.22), 0)   # nicht alle Äste aus einem Punkt
		var tip := fork + low + b * Vector3(0, len, 0)
		if near:
			p.smooth.append(Transform3D(b.scaled_local(Vector3(r * 0.42, len, r * 0.42)), fork + low + b * Vector3(0, len * 0.5, 0)))
			p.smooth_cols.append(Color(0.95, 0.93, 0.88))
		for k in (2 if near else 1):
			var s := (h - th) * rng.randf_range(0.62, 0.82) * (1.0 if near else 1.35)
			var at := tip.lerp(fork + low, 0.1 + 0.35 * k)
			var lean := Basis(Vector3.UP, ang + k * 2.1) * Basis(Vector3.RIGHT, tilt * 1.3 + rng.randf_range(-0.1, 0.25))
			_twig_fan(p, at + lean * Vector3(0, s * 0.42, 0), lean, s, rng)


static func _twig_fan(p: Parts, at: Vector3, b: Basis, s: float, rng: RandomNumberGenerator) -> void:
	p.crowns.append(Transform3D(b.scaled_local(Vector3(s, s, s)), at))
	var c := Color(0.92, 0.86, 0.8).lerp(Color(1.15, 1.0, 0.9), rng.randf())
	c.a = 1.0
	p.crown_cols.append(c)


static var _sapling: ArrayMesh


## Junge Tanne, 1 m hoch: fünf Astquirle aus Zweigkarten, dazwischen sieht man hindurch, oben der Leittrieb (Christians Foto 01.01.2027)
static func sapling_mesh() -> ArrayMesh:
	if _sapling:
		return _sapling
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for w in 6:
		var f := float(w) / 5.0
		var y := lerpf(0.08, 0.84, f)
		var r := lerpf(0.52, 0.17, f)
		for i in 6:
			var a := TAU * (float(i) / 6.0 + 0.5 * (w % 2) * 0.2) + w * 0.7 + rng.randf_range(-0.15, 0.15)
			var out := Vector3(cos(a), 0, sin(a))
			var roll := rng.randf_range(-0.5, 0.5)
			var side := (Vector3(-sin(a), 0, cos(a)) * cos(roll) + Vector3.UP * sin(roll))
			var long := r * rng.randf_range(0.85, 1.15)
			var hw := long * 0.40
			var p0 := Vector3(0, y, 0)
			var p1 := Vector3(0, y + long * rng.randf_range(0.05, 0.38), 0) + out * long
			for q: Array in [[0, -1], [1, -1], [1, 1], [0, -1], [1, 1], [0, 1]]:
				var tip: bool = q[0] == 1
				st.set_color(Color(1, 1, 1) * lerpf(0.42, 0.85, f) * (1.35 if tip else 0.7))
				st.set_normal((Vector3.UP + out * 0.5).normalized())
				st.set_uv(Vector2(0.985 if tip else 0.0, 0.375 + float(q[1]) * 0.245))
				st.add_vertex((p1 if tip else p0) + side * float(q[1]) * hw)
	for k in 2:   # Leittrieb
		var side := Vector3(1, 0, 0) if k == 0 else Vector3(0, 0, 1)
		for q: Array in [[0, -1], [1, -1], [1, 1], [0, -1], [1, 1], [0, 1]]:
			st.set_color(Color(1, 1, 1) * 1.1)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(float(q[0]) * 0.985, 0.885 + float(q[1]) * 0.05))
			st.add_vertex(Vector3(0, lerpf(0.0, 1.06, float(q[0])), 0) + side * float(q[1]) * 0.05)
	_sapling = st.commit()
	return _sapling


## Dürre, leicht hängende Äste am kahlen Stammstück
static func _dead_twigs(p: Parts, x: float, z: float, g: float, from: float, to: float, r: float, rng: RandomNumberGenerator) -> void:
	for i in rng.randi_range(9, 15):
		var len := lerpf(0.25, 1.25, pow(rng.randf(), 1.6))
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(1.45, 1.95))
		(p.twigs["bark"][0] as Array[Transform3D]).append(Transform3D(b.scaled_local(Vector3(0.012, len, 0.012)),
				Vector3(x, g + rng.randf_range(from, to), z) + b * Vector3(0, len * 0.5 + r * 0.5, 0)))
		(p.twigs["bark"][1] as Array[Color]).append(Color(0.55, 0.52, 0.49))


## Stammfuß, Wurzeln und Körper eines Baums
static func _foot(t: Dictionary, near: bool, p: Parts, body: StaticBody3D, rng: RandomNumberGenerator) -> void:
	var x: float = t["x"]
	var z: float = t["z"]
	var g: float = t["g"]
	var h: float = t["h"]
	var r: float = t["r"]
	var yaw: float = t["yaw"]
	var kind := String(t["kind"])
	# Wurzelanläufe am Stammfuß (nur nah) und dürre Aststummel unten an Fichten
	if near and r > 0.15 and kind != "birch":
		var smooth_bark := kind == "beech" or kind == "hute"
		var bark_col := Color(1.1, 1.08, 1.0) if smooth_bark else (Color(0.8, 0.78, 0.76) if kind == "snag" else Color(0.85, 0.8, 0.75))
		var arr := p.smooth if smooth_bark else (p.dead if kind == "snag" or kind == "dead" else (p.pine if kind == "pine" or kind == "bog_pine" else p.trunks))
		var cols := p.smooth_cols if smooth_bark else (p.dead_cols if kind == "snag" or kind == "dead" else (p.pine_cols if kind == "pine" or kind == "bog_pine" else p.trunk_cols))
		# Christian 09.12.: Wurzeln authentischer – jede Wurzel biegt vom Stammfuß in einer Kurve auf den Boden,
		# läuft dann flach und dünner werdend am Hang entlang und taucht ab; manche teilen sich.
		var n := rng.randi_range(4, 6)
		# Stammfuß wird nach unten breiter (Wurzelhals), damit die Wurzeln nicht wie angesteckt wirken
		_root_seg(arr, cols, Vector3(x, g - 0.15, z), Vector3(x, g + r * 2.2, z), r * 1.3, bark_col, rng)
		var tw: Array = p.twigs["smooth" if smooth_bark else ("dead" if kind == "snag" or kind == "dead" else ("pine" if kind == "pine" or kind == "bog_pine" else "bark"))]
		arr = tw[0]
		cols = tw[1]
		for i in n:
			var a := yaw + TAU * float(i) / float(n) + rng.randf_range(-0.35, 0.35)
			var d1 := Vector3(cos(a), 0, sin(a))
			var p0 := Vector3(x, g + r * rng.randf_range(1.2, 1.8), z) + d1 * r * 0.25
			var p1 := Vector3(x, 0, z) + d1 * r * rng.randf_range(1.5, 1.9)
			p1.y = Terrain.height_at(p1.x, p1.z) + r * 0.12
			_root_seg(arr, cols, p0, p1, r * 0.7, bark_col, rng)
			# Christian 17.12.: Wurzeln öfter verästelt – der flache Lauf besteht aus kurzen, leicht geschwungenen Stücken,
			# an den Knicken zweigen Seitenwurzeln ab (die sich selbst noch einmal teilen können), am Ende oft eine Gabel.
			_root_run(arr, cols, p1 - (p1 - p0).normalized() * r * 0.2, a + rng.randf_range(-0.4, 0.4),
					r * rng.randf_range(2.8, 5.0), r * 0.42, r, 0, bark_col, rng)
	if near and kind == "spruce":
		for i in rng.randi_range(3, 6):
			var a := rng.randf() * TAU
			var ay := g + h * rng.randf_range(0.12, 0.3)
			var len := rng.randf_range(0.4, 1.0)
			var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, rng.randf_range(1.3, 1.7))
			(p.twigs["bark"][0] as Array[Transform3D]).append(Transform3D(b.scaled_local(Vector3(0.025, len, 0.025)), Vector3(x, ay, z) + b * Vector3(0, len * 0.5, 0)))
			(p.twigs["bark"][1] as Array[Color]).append(Color(0.6, 0.56, 0.52))
	if body and r > 0.06:
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = r * 1.05
		shape.height = 4.0
		cs.shape = shape
		cs.position = Vector3(x, g + 1.8, z)
		body.add_child(cs)


## Flacher Wurzellauf am Gelände entlang: `steps` geschwungene Stücke ab `start` in Richtung `ang`, Gesamtlänge `len`,
## Anfangsradius `t`; zweigt an den Knicken ab (Tiefe `depth` 0 = Hauptwurzel, 1 = Seitenwurzel, 2 = feine Wurzel).
static func _root_run(arr: Array[Transform3D], cols: Array[Color], start: Vector3, ang: float, len: float, t: float, r: float,
		depth: int, col: Color, rng: RandomNumberGenerator) -> void:
	var steps := 3 if depth == 0 else 2
	var step_len := len / float(steps)
	var pos := start
	var th := t
	for i in steps:
		ang += rng.randf_range(-0.32, 0.32)
		var nxt := pos + Vector3(cos(ang), 0, sin(ang)) * step_len * rng.randf_range(0.85, 1.15)
		var f := float(i + 1) / float(steps)
		# erst knapp über dem Boden, zum Ende hin taucht sie ab
		nxt.y = Terrain.height_at(nxt.x, nxt.z) + r * lerpf(0.06, -0.2, f) * (1.0 if depth == 0 else 0.6)
		_root_seg(arr, cols, pos, nxt, th, col, rng)
		var end_t := th * 0.72
		# Seitenwurzel an diesem Knick
		var branch_chance := [0.6, 0.38, 0.0][mini(depth, 2)] as float
		if i < steps - 1 and depth < 2 and rng.randf() < branch_chance:
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			_root_run(arr, cols, nxt, ang + side * rng.randf_range(0.55, 1.1), len * rng.randf_range(0.45, 0.7) * (1.0 - f * 0.4),
					th * 0.55, r, depth + 1, col, rng)
		pos = nxt - (nxt - pos).normalized() * th * 0.3   # Stücke überlappen leicht
		th = end_t
	# am Ende der Hauptwurzel oft eine Gabel aus zwei feinen Ausläufern
	if depth == 0 and rng.randf() < 0.45:
		for side: float in [-1.0, 1.0]:
			var tip := pos + Vector3(cos(ang + side * 0.5), 0, sin(ang + side * 0.5)) * len * rng.randf_range(0.18, 0.3)
			tip.y = Terrain.height_at(tip.x, tip.z) - r * 0.15
			_root_seg(arr, cols, pos, tip, th * 0.6, col, rng)


## Ein Wurzelstück von a nach b (Radius t am Anfang, das Stammnetz verjüngt sich zum Ende hin).
static func _root_seg(arr: Array[Transform3D], cols: Array[Color], a: Vector3, b: Vector3, t: float, col: Color, rng: RandomNumberGenerator) -> void:
	var v := b - a
	var len := v.length()
	if len < 0.01:
		return
	var vy := v / len
	var bx := vy.cross(Vector3.UP)
	bx = bx.normalized() if bx.length() > 0.01 else Vector3.RIGHT
	var bz := bx.cross(vy).normalized()
	var basis := Basis(bx, vy, bz).scaled_local(Vector3(t, len * 1.08, t * 0.8))   # lokal skalieren, etwas flach
	arr.append(Transform3D(basis, (a + b) * 0.5))
	var c := col * rng.randf_range(0.85, 1.05)
	c.a = 1.0
	cols.append(c)


static func _trunk(arr: Array[Transform3D], cols: Array[Color], x: float, z: float, g: float, r: float, th: float, yaw: float,
		rng: RandomNumberGenerator, lean: float, col: Color) -> void:
	arr.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-lean, lean), yaw, rng.randf_range(-lean, lean))).scaled(Vector3(r, th, r)),
			Vector3(x, g + th * 0.5 - 0.3, z)))
	col.a = 1.0
	cols.append(col)


## Viele überlappende, schlanke Kegel ergeben die typische Fichtenform.
static func _fir(p: Parts, x: float, z: float, g: float, h: float, yaw: float, rng: RandomNumberGenerator, green: Color,
		layers: int, crown_f: float, bottom_f: float, near: bool) -> void:
	var crown_r := h * crown_f
	var bottom := h * bottom_f
	for i in layers:
		var fr := float(i) / float(maxi(layers - 1, 1))
		var lr := crown_r * lerpf(1.0, 0.18, fr) * rng.randf_range(0.9, 1.1)
		var lh := h * (lerpf(0.3, 0.2, fr) if near else lerpf(0.45, 0.35, fr))
		var cy := g + lerpf(bottom, h * 0.92, fr) + lh * 0.5
		var col := green * lerpf(0.8, 1.2, fr)
		col.a = 1.0
		var tilt := Vector3(rng.randf_range(-0.06, 0.06), yaw + i * 0.7, rng.randf_range(-0.06, 0.06))
		p.cones.append(Transform3D(Basis.from_euler(tilt).scaled(Vector3(lr, lh, lr)), Vector3(x, cy - lh * 0.5, z)))
		p.cone_cols.append(col)


static func _crown(p: Parts, x: float, z: float, top: float, rng: RandomNumberGenerator, count: int, size: Vector2, spread: Vector3,
		c0: Color, c1: Color, near: bool) -> void:
	if bare_crowns():
		# kahl: weniger, aufrechte Fächer
		for i in maxi(roundi(count * 0.5), 1):
			var at := Vector3(x, top, z) + Vector3(rng.randf_range(-spread.x, spread.x), rng.randf_range(-spread.y * 0.6, spread.y), rng.randf_range(-spread.z, spread.z)) * 0.8
			_twig_fan(p, at, Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.25, 0.25))), rng.randf_range(size.x, size.y) * (1.15 if near else 1.5), rng)
		return
	for i in count:
		var off := Vector3(rng.randf_range(-spread.x, spread.x), rng.randf_range(-spread.y * 0.8, spread.y), rng.randf_range(-spread.z, spread.z))
		var s := rng.randf_range(size.x, size.y) * (1.0 if near else 1.4)
		var rot := Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), rng.randf() * TAU, rng.randf_range(-0.4, 0.4)))
		p.crowns.append(Transform3D(rot.scaled(Vector3(s, s, s)), Vector3(x, top, z) + off * (1.0 if near else 0.6)))
		var lc := c0.lerp(c1, rng.randf()) * rng.randf_range(0.85, 1.12)
		lc.a = 1.0
		p.crown_cols.append(lc)
