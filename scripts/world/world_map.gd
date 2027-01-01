class_name WorldMap
extends RefCounted
## Die große Welt (ca. 2,2 x 2,2 km) – Berge, Seen, Mulden, Moor, Lichtungen, Orte und Wege.
## Inhalte: data/world/map.json. Alles statisch, damit Gelände, Wald und Orte dieselben Daten abfragen.
## Das Tal rund um die Hütte (Radius ~95 m) bleibt dabei genau wie vorher.

const PATH := "res://data/world/map.json"
## Wege-Raster für schnelle Abstandsabfragen
const BUCKET := 40.0
## Ab hier mischt sich die große Landschaft ins Tal
const VALLEY_INNER := 95.0
const VALLEY_OUTER := 280.0
const TRAIL_KINDS := ["path", "track", "asphalt"]

static var _data: Dictionary = {}
static var _places: Dictionary = {}      ## id -> {name, pos: Vector2, ring, clear, flat, base}
static var _lakes: Array = []            ## {id, name, pos: Vector2, r, depth, level}
## Stauseen hinter einem Damm (map.json „dam_lakes“), folgen dem Bach: {id, name, place, rise, width, depth, z_dam, z_up, level}
static var _dams: Array = []
static var _basins: Array = []           ## {pos, r, depth, steep, base}
static var _bogs: Array = []             ## {pos, r, base, pools: [Vector3(x, z, r)]}
static var _mountains: Array = []        ## {pos, r, h}
static var _clearings: Array = []        ## {pos, r}
## Bayerwald-Landschaft (map.json „landscape“): Totholz-Flächen, Granit-Blockmeere, Schachten (Hochweiden)
static var _deadwood: Array = []         ## {pos, r, dead, young}
static var _blockfields: Array = []      ## {pos, r, big}
static var _schachten: Array = []        ## {id, name, pos, r, trees}
static var _cuts: Array = []             ## Einschnitte für Tunnel: {pos, half: Vector2, yaw, place}
static var _segments: Array = []         ## [a: Vector2, b: Vector2, half_w, kind, Weg-Kennung]
static var _buckets: Dictionary = {}     ## Vector2i -> PackedInt32Array
static var _cable_segs: Array = []       ## Kabeltrassen (Story): [a: Vector2, b: Vector2, lo: Vector2, hi: Vector2]
static var _noise: FastNoiseLite
static var _ready_flag: bool = false
## Raster für Landschaftsformen: Vector2i -> {"places": [...], "lakes": [...], ...}
const CELL := 64.0
static var _cells: Dictionary = {}
static var _empty := {"places": [], "clearings": [], "lakes": [], "bogs": [], "basins": [], "mountains": []}


static func ensure() -> void:
	if _ready_flag:
		return
	_ready_flag = true
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		push_error("map.json fehlt")
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	_data = parsed if parsed is Dictionary else {}
	_noise = FastNoiseLite.new()
	_noise.seed = 4242
	_noise.frequency = 0.0016
	_noise.fractal_octaves = 4
	for m: Dictionary in _data.get("mountains", []):
		_mountains.append({"pos": _v2(m["pos"]), "r": float(m["r"]), "h": float(m["h"]), "name": m.get("name", "")})
	for c: Dictionary in _data.get("clearings", []):
		_clearings.append({"pos": _v2(c["pos"]), "r": float(c["r"])})
	# Marterl am Wegrand (Christian 20.12.): ringsum keine Bäume
	var mt: Dictionary = _data.get("marterl", {})
	for e: Dictionary in mt.get("list", []):
		_clearings.append({"pos": _v2(e["pos"]), "r": float(mt.get("clear", 2.6))})
	var land: Dictionary = _data.get("landscape", {})
	for d: Dictionary in land.get("deadwood", []):
		_deadwood.append({"name": d.get("name", ""), "pos": _v2(d["pos"]), "r": float(d["r"]), "dead": float(d.get("dead", 0.4)), "young": float(d.get("young", 0.5))})
	for b: Dictionary in land.get("blockfields", []):
		_blockfields.append({"name": b.get("name", ""), "pos": _v2(b["pos"]), "r": float(b["r"]), "big": float(b.get("big", 1.0))})
	for s: Dictionary in land.get("schachten", []):
		var sp := _v2(s["pos"])
		_schachten.append({"id": s["id"], "name": s.get("name", ""), "pos": sp, "r": float(s["r"]), "trees": int(s.get("trees", 3))})
		# Schachten sind baumfreie Weiden – im Wald wie eine Lichtung
		_clearings.append({"pos": sp, "r": float(s["r"])})
	# Orte (Position evtl. an Straße oder Bach gebunden)
	for p: Dictionary in _data.get("places", []):
		var pos := _resolve_pos(p)
		_places[p["id"]] = {"id": p["id"], "name": p.get("name", p["id"]), "pos": pos, "ring": p.get("ring", "near"),
			"clear": float(p.get("clear", 0)), "flat": float(p.get("flat", 0)), "base": NAN,
			"drop": float(p.get("drop", 0))}
	for l: Dictionary in _data.get("lakes", []):
		_lakes.append({"id": l["id"], "name": l.get("name", ""), "pos": _resolve_pos(l), "r": float(l["r"]), "depth": float(l["depth"]), "level": NAN,
			"stream": l.has("stream_z")})
	for l: Dictionary in _data.get("dam_lakes", []):
		_dams.append({"id": l["id"], "name": l.get("name", ""), "place": l["place"], "rise": float(l["rise"]),
			"width": float(l["half_width"]), "depth": float(l["depth"]), "z_dam": float(_places[l["place"]]["pos"].y),
			"z_up": NAN, "level": NAN})
	for b: Dictionary in _data.get("basins", []):
		_basins.append({"id": b["id"], "pos": _resolve_pos(b), "r": float(b["r"]), "depth": float(b["depth"]), "steep": float(b.get("steep", 0.4)), "base": NAN,
			"want_ramps": bool(b.get("ramps", false)), "ramp_slope": float(b.get("ramp_slope", 0.28)), "ramps": []})
	for b: Dictionary in _data.get("bogs", []):
		var pools: Array = []
		for q: Array in b.get("pools", []):
			pools.append(Vector3(float(q[0]), float(q[1]), float(q[2])))
		_bogs.append({"id": b["id"], "pos": _v2(b["pos"]), "r": float(b["r"]), "pools": pools, "base": NAN})
	for c: Dictionary in _data.get("cuts", []):
		_cuts.append({"pos": _v2(c["pos"]), "half": _v2(c["half"]), "yaw": deg_to_rad(float(c.get("yaw", 0.0))), "place": c.get("place", ""),
			"drop": float(c.get("floor_drop", 0.0))})   # floor_drop: Boden tiefer als die Ortsfläche (Stollen im Granitbruch)
		# Christian 20.12.: Im Tunnel wuchsen Bäume, Büsche und Farn (der Wald pflanzt auf den Boden – und der liegt im
		# Einschnitt auf der Tunnelsohle). Darum den ganzen Einschnitt wie eine Lichtung freihalten.
		var ch := _v2(c["half"])
		var cdir := Vector2(1, 0).rotated(deg_to_rad(float(c.get("yaw", 0.0))))
		var cs := -ch.x
		while cs <= ch.x + 0.01:
			_clearings.append({"pos": _v2(c["pos"]) + cdir * cs, "r": ch.y + 2.0})
			cs += 3.0
	# Formen ins Raster einsortieren (Einflussradius)
	_meander_trails()
	_basin_ramps()
	for id: String in _places:
		var p: Dictionary = _places[id]
		_insert("places", p, p["pos"], maxf(float(p["flat"]) * 1.8, float(p["clear"]) * 1.25))
	# Rastplätze (Christian 26.12.: „Lagerfeuer steht im Baum … sieht nicht aus wie ein Rastplatz“): eben und ringsum frei von Bäumen
	for r: Dictionary in _data.get("rest_spots", []):
		var rp := {"id": "rest_" + String(r["id"]), "pos": _v2(r["pos"]), "flat": float(r.get("flat", 5.0)), "clear": float(r.get("clear", 7.0)), "base": NAN}
		_insert("places", rp, rp["pos"], 9.0)
	for c: Dictionary in _clearings:
		_insert("clearings", c, c["pos"], float(c["r"]) * 1.1)
	for l: Dictionary in _lakes:
		_insert("lakes", l, l["pos"], float(l["r"]) * 1.6)
	for b: Dictionary in _bogs:
		_insert("bogs", b, b["pos"], float(b["r"]) * 1.4)
	for b: Dictionary in _basins:
		var reach := float(b["r"]) * 1.25
		for rp: Array in b["ramps"]:
			reach = maxf(reach, float(rp[3]) + 6.0)
		_insert("basins", b, b["pos"], reach)
	for m: Dictionary in _mountains:
		_insert("mountains", m, m["pos"], float(m["r"]))
	# Kabeltrassen von ReZort (Story-Faden): eine schmale Schneise im Wald
	_cable_segs.clear()
	for c: Dictionary in _data.get("cables", []):
		var cp: Array = c["pts"]
		for i in cp.size() - 1:
			var a := _v2(cp[i])
			var b := _v2(cp[i + 1])
			_cable_segs.append([a, b, Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * 4.0, Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * 4.0])
	# Wege in ein Raster einsortieren
	for t: Dictionary in _data.get("trails", []):
		var pts: Array = t["pts"]
		var hw := float(t.get("w", 2.0)) * 0.5
		var kind := TRAIL_KINDS.find(t.get("kind", "path"))
		for i in pts.size() - 1:
			var a := _v2(pts[i])
			var b := _v2(pts[i + 1])
			var idx := _segments.size()
			_segments.append([a, b, hw, kind, String(t["id"])])
			var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * 24.0
			var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * 24.0
			for bx in range(int(floorf(lo.x / BUCKET)), int(floorf(hi.x / BUCKET)) + 1):
				for bz in range(int(floorf(lo.y / BUCKET)), int(floorf(hi.y / BUCKET)) + 1):
					var key := Vector2i(bx, bz)
					var arr: PackedInt32Array = _buckets.get(key, PackedInt32Array())
					arr.append(idx)
					_buckets[key] = arr


## Wege bekommen sanfte Bögen: jedes lange Teilstück wird in ~14-m-Schritte geteilt und quer versetzt.
## Die Wegpunkte aus map.json bleiben genau erhalten (Kreuzungen, Wegweiser, Stege), im Tal (r < 120 m),
## an Orten, Rastplätzen und Wegweisern bleibt der Weg gerade. Stärke: map.json trail_kit „meander“ (m) je Art.
static func _meander_trails() -> void:
	var kit: Dictionary = _data.get("trail_kit", {})
	var amp_kind: Dictionary = kit.get("meander", {"path": 6.0, "track": 3.5, "asphalt": 0.0})
	var calm: Array = []   # [Vector2, Radius]
	for id: String in _places:
		calm.append([_places[id]["pos"], maxf(float(_places[id]["clear"]), float(_places[id]["flat"])) + 8.0])
	for r: Dictionary in _data.get("rest_spots", []):
		calm.append([_v2(r["pos"]), 14.0])
	for e: Dictionary in (_data.get("marterl", {}) as Dictionary).get("list", []):
		calm.append([_v2(e["on"]), 14.0])   # am Marterl bleibt der Weg, wo er gezeichnet ist
	for sg: Dictionary in _data.get("signs", []):
		if sg.has("pos"):
			calm.append([_v2(sg["pos"]), 10.0])
	for t: Dictionary in _data.get("trails", []):
		var amp := float(amp_kind.get(String(t.get("kind", "path")), 0.0))
		if amp <= 0.0:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(String(t.get("id", "")))
		var pts: Array = t["pts"]
		var out: Array = [pts[0]]
		for i in pts.size() - 1:
			var a := _v2(pts[i])
			var b := _v2(pts[i + 1])
			var seg := a.distance_to(b)
			if seg < 30.0:
				out.append(pts[i + 1])
				continue
			var dir := (b - a) / seg
			var right := Vector2(-dir.y, dir.x)
			var n := int(seg / 14.0)
			var waves := maxf(1.0, round(seg / 70.0))
			var ph1 := rng.randf() * TAU
			var ph2 := rng.randf() * TAU
			var flip := -1.0 if rng.randf() < 0.5 else 1.0
			for k in range(1, n):
				var tt := float(k) / float(n)
				var base := a.lerp(b, tt)
				var w := sin(tt * PI) * (0.75 * sin(tt * PI * waves + ph1) * flip + 0.25 * sin(tt * PI * waves * 2.3 + ph2))
				# im Tal, an Orten, Rastplätzen, Wegweisern gerade
				var fade := smoothstep(115.0, 150.0, base.length())
				for c: Array in calm:
					fade = minf(fade, smoothstep(float(c[1]), float(c[1]) + 20.0, base.distance_to(c[0])))
				var q := base + right * amp * w * fade
				out.append([snappedf(q.x, 0.1), snappedf(q.y, 0.1)])
			out.append(pts[i + 1])
		t["pts"] = out


## Rampen in steile Mulden (Granitbruch, Christian 10.12.: Wege waren zu steil): wo ein Weg den Rand kreuzt,
## wird eine flache Rampe in die Wand geschnitten. Richtung = von der Mitte zum Kreuzungspunkt.
static func _basin_ramps() -> void:
	for b: Dictionary in _basins:
		if not b["want_ramps"]:
			continue
		var c: Vector2 = b["pos"]
		var br: float = b["r"]
		for t: Dictionary in _data.get("trails", []):
			var pts: Array = t["pts"]
			var hw := float(t.get("w", 2.0)) * 0.5
			for i in pts.size() - 1:
				var a := _v2(pts[i])
				var e := _v2(pts[i + 1])
				var steps := maxi(1, int(a.distance_to(e) / 2.0))
				for k in steps:
					var p0 := a.lerp(e, float(k) / steps)
					var p1 := a.lerp(e, float(k + 1) / steps)
					if (p0.distance_to(c) - br) * (p1.distance_to(c) - br) <= 0.0:
						var dir := (p0 - c).normalized()
						# Rampe beginnt innen am Boden und endet dort, wo sie das natürliche Gelände mit der
						# gewünschten Steigung erreicht (der Bruch liegt am Hang – außen ist es oft viel höher)
						var floor_h := _basin_base(b) - float(b["depth"])
						var r0 := br * lerpf(0.95, 0.55, 1.0 - float(b["steep"])) - 6.0
						var r_end := br * 3.0
						var h_end := _base_at(c.x + dir.x * r_end, c.y + dir.y * r_end)
						var r := br
						while r < br * 3.0:
							var hr := _base_at(c.x + dir.x * r, c.y + dir.y * r)
							if hr - floor_h <= float(b["ramp_slope"]) * (r - r0):
								r_end = r
								h_end = hr
								break
							r += 2.0
						(b["ramps"] as Array).append([dir, hw + 1.5, r0, r_end, h_end])


static func _insert(kind: String, item: Dictionary, c: Vector2, r: float) -> void:
	if r <= 0.0:
		return
	for cx in range(int(floorf((c.x - r) / CELL)), int(floorf((c.x + r) / CELL)) + 1):
		for cz in range(int(floorf((c.y - r) / CELL)), int(floorf((c.y + r) / CELL)) + 1):
			var key := Vector2i(cx, cz)
			if not _cells.has(key):
				_cells[key] = {"places": [], "clearings": [], "lakes": [], "bogs": [], "basins": [], "mountains": []}
			(_cells[key][kind] as Array).append(item)


static func _cell(x: float, z: float) -> Dictionary:
	return _cells.get(Vector2i(int(floorf(x / CELL)), int(floorf(z / CELL))), _empty)


static func _v2(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


static func _resolve_pos(p: Dictionary) -> Vector2:
	var off := _v2(p["offset"]) if p.has("offset") else Vector2.ZERO
	if p.has("road_z"):
		var z := float(p["road_z"])
		return Vector2(Terrain.road_x_at(z), z) + off
	if p.has("stream_z"):
		var z := float(p["stream_z"])
		return Vector2(Terrain.stream_x_at(z), z) + off
	return _v2(p["pos"])


static func data() -> Dictionary:
	ensure()
	return _data


static func half_size() -> float:
	ensure()
	return float(_data.get("half_size", 1150))


static func limit() -> float:
	ensure()
	return float(_data.get("limit", 1100))


static func places() -> Dictionary:
	ensure()
	return _places


static func place_pos(id: String) -> Vector2:
	ensure()
	return _places[id]["pos"] if _places.has(id) else Vector2.ZERO


## Weltposition eines Ortes (auf dem Boden).
static func place_point(id: String) -> Vector3:
	var p := place_pos(id)
	return Vector3(p.x, Terrain.height_at(p.x, p.y), p.y)


static func lakes() -> Array:
	ensure()
	return _lakes


static func bogs() -> Array:
	ensure()
	return _bogs


static func mountains() -> Array:
	ensure()
	return _mountains


static func segments() -> Array:
	ensure()
	return _segments


# --- Höhe ------------------------------------------------------------------

## Große Landschaft: weite Hügel, Bach- und Straßental, Berge, Anstieg am Rand.
## Im Tal um die Hütte 0 (dort gilt das alte Gelände).
static func macro_height(x: float, z: float) -> float:
	ensure()
	var r := Vector2(x, z).length()
	var mask := smoothstep(VALLEY_INNER, VALLEY_OUTER, r)
	if mask <= 0.0:
		return 0.0
	var n := _noise.get_noise_2d(x, z) * 0.5 + 0.5
	var h := pow(n, 1.6) * 38.0
	# Bach und Straße laufen in einem flachen Tal
	var corridor := smoothstep(14.0, 170.0, Terrain.stream_distance(x, z))
	if z > 16.0:
		corridor = minf(corridor, smoothstep(10.0, 150.0, Terrain.road_distance(x, z)))
	h *= lerpf(0.12, 1.0, corridor)
	# Das Gelände fällt von Norden nach Süden – der Bach fließt nach Süden
	h += -z * (0.025 if z < 0.0 else 0.018)
	for m: Dictionary in _cell(x, z)["mountains"]:
		var d := (m["pos"] as Vector2).distance_to(Vector2(x, z))
		var mr: float = m["r"]
		if d < mr:
			var t := 1.0 - d / mr
			var ridge := 0.85 + 0.3 * (_noise.get_noise_2d(x * 3.1 + 500.0, z * 3.1) * 0.5 + 0.5)
			h += float(m["h"]) * t * t * (3.0 - 2.0 * t) * ridge * lerpf(0.4, 1.0, corridor)
	# Am Kartenrand steigt das Land an (außer dort, wo Bach und Straße hinausführen)
	var edge := maxf(absf(x), absf(z))
	h += smoothstep(930.0, 1120.0, edge) * 80.0 * corridor
	return h * mask


## Orte einebnen, Seen, Mulden und Moor eintiefen. base = Höhe ohne diese Formen.
static func shape_height(x: float, z: float, base: float) -> float:
	ensure()
	var h := base
	var q := Vector2(x, z)
	if q.length() < VALLEY_INNER - 10.0:
		return h
	var cell := _cell(x, z)
	for p: Dictionary in cell["places"]:
		var fr: float = p["flat"]
		if fr <= 0.0:
			continue
		var d := (p["pos"] as Vector2).distance_to(q)
		if d < fr * 1.8:
			var w := 1.0 - smoothstep(fr, fr * 1.8, d)
			h = lerpf(h, _place_base(p), w)
	for b: Dictionary in cell["bogs"]:
		var d := (b["pos"] as Vector2).distance_to(q)
		var br: float = b["r"]
		if d < br * 1.4:
			var w := 1.0 - smoothstep(br * 0.7, br * 1.4, d)
			h = lerpf(h, _bog_base(b), w)
			for pool: Vector3 in b["pools"]:
				var pd := Vector2(pool.x, pool.y).distance_to(q)
				if pd < pool.z:
					h -= 1.1 * (1.0 - smoothstep(pool.z * 0.4, pool.z, pd))
	for b: Dictionary in cell["basins"]:
		var d := (b["pos"] as Vector2).distance_to(q)
		var br: float = b["r"]
		if d < br * 1.25:
			var base_h := _basin_base(b)
			var edge := lerpf(0.95, 0.55, 1.0 - float(b["steep"]))
			var w := 1.0 - smoothstep(br * edge, br * 1.05, d)
			var rim := 1.0 - smoothstep(br * 1.0, br * 1.25, d)
			# Rand leicht angeglichen, innen flacher Boden
			h = lerpf(h, maxf(h, base_h), rim * 0.4)
			h = lerpf(h, base_h - float(b["depth"]), w)
		# Rampen: vom Boden gleichmäßig bis über den Rand hinaus ansteigend (reichen weiter als die Mulde)
		if not (b["ramps"] as Array).is_empty():
			var base_h := _basin_base(b)
			for rp: Array in b["ramps"]:
				var rel := q - (b["pos"] as Vector2)
				var along := rel.dot(rp[0])
				var across := absf(rel.cross(rp[0]))
				var rw: float = rp[1]
				if along < 0.0 or across > rw + 4.0:
					continue
				var r0: float = rp[2]
				var r1: float = rp[3]
				if along > r1 + 2.0:
					continue
				var ramp := lerpf(base_h - float(b["depth"]), float(rp[4]), clampf((along - r0) / maxf(r1 - r0, 1.0), 0.0, 1.0))
				var cw := 1.0 - smoothstep(rw, rw + 4.0, across)
				# Rampe = gleichmäßige Fläche: schneidet in die Wand und füllt Mulden auf
				cw *= smoothstep(r0 - 3.0, r0, along)
				h = lerpf(h, ramp, cw)
	for c: Dictionary in _cuts:
		var rel := (q - (c["pos"] as Vector2)).rotated(-float(c["yaw"]))
		var hf: Vector2 = c["half"]
		if absf(rel.x) < hf.x + 1.0 and absf(rel.y) < hf.y + 1.0:
			var floor_h := _place_base(_places[c["place"]]) - 0.05 - float(c["drop"])
			var w := (1.0 - smoothstep(hf.x, hf.x + 1.0, absf(rel.x))) * (1.0 - smoothstep(hf.y, hf.y + 1.0, absf(rel.y)))
			h = lerpf(h, minf(h, floor_h), w)
	for l: Dictionary in cell["lakes"]:
		var d := (l["pos"] as Vector2).distance_to(q)
		var lr: float = l["r"]
		if d < lr * 1.6:
			var level := lake_level(l)
			# Ufer: nie unter dem Wasserspiegel außerhalb des Sees
			var bank := level + 0.5
			var shore := 1.0 - smoothstep(lr, lr * 1.6, d)
			h = lerpf(h, maxf(h, bank), shore)
			if d < lr * 1.05:
				var t := clampf(d / lr, 0.0, 1.05)
				var bottom := level - float(l["depth"]) * (1.0 - t * t)
				var w := 1.0 - smoothstep(0.85, 1.05, t)
				h = lerpf(h, minf(h, bottom), w)
	return h


static func _base_at(x: float, z: float) -> float:
	return Terrain._raw_height_unshaped(x, z)


static func _place_base(p: Dictionary) -> float:
	if is_nan(float(p["base"])):
		var c: Vector2 = p["pos"]
		# drop: Fläche tiefer in den Hang setzen (Tunnelportal: sonst eine Steilwand auf dem Weg hinauf)
		p["base"] = _base_at(c.x, c.y) - float(p.get("drop", 0.0))
	return p["base"]


static func _bog_base(b: Dictionary) -> float:
	if is_nan(float(b["base"])):
		var c: Vector2 = b["pos"]
		b["base"] = _base_at(c.x, c.y) - 0.3
	return b["base"]


static func _basin_base(b: Dictionary) -> float:
	if is_nan(float(b["base"])):
		var c: Vector2 = b["pos"]
		b["base"] = _base_at(c.x, c.y)
	return b["base"]


static func lake_level(l: Dictionary) -> float:
	if is_nan(float(l["level"])) and l.get("stream", false):
		# See am Bach: Spiegel = Wasser am Bachanfang (Quellsee) bzw. am unteren Ende (Stausee mitten im Bach)
		var c0: Vector2 = l["pos"]
		var sz := Terrain.STREAM_START
		if absf(c0.y - Terrain.STREAM_START) > float(l["r"]) * 2.0:
			sz = c0.y + float(l["r"]) * 1.05
		l["level"] = _base_at(Terrain.stream_x_at(sz), sz) - 1.1 + Terrain.WATER_LEVEL + 0.05
	if is_nan(float(l["level"])):
		var c: Vector2 = l["pos"]
		# Wasserspiegel: tiefster Punkt am Rand, damit der See nirgends überläuft
		var lowest := INF
		for k in 16:
			var a := TAU * k / 16.0
			var p := c + Vector2(cos(a), sin(a)) * float(l["r"]) * 1.15
			lowest = minf(lowest, _base_at(p.x, p.y))
		l["level"] = minf(lowest, _base_at(c.x, c.y)) - 0.6
	return l["level"]


# --- Stauseen (Damm am Bach) ---------------------------------------------------

static func dam_lakes() -> Array:
	ensure()
	for l: Dictionary in _dams:
		_dam_prepare(l)
	return _dams


## Spiegel und oberes Ende einmal ausrechnen (Bachbett hängt nicht vom Stausee ab).
static func _dam_prepare(l: Dictionary) -> void:
	if not is_nan(float(l["level"])):
		return
	var zd: float = l["z_dam"]
	var level := Terrain.stream_bed_height(zd) + float(l["rise"])
	var z := zd
	while z > zd - 300.0 and Terrain.stream_bed_height(z) + Terrain.WATER_LEVEL < level:
		z -= 0.5
	l["level"] = level
	l["z_up"] = z


static func dam_level(l: Dictionary) -> float:
	_dam_prepare(l)
	return l["level"]


## Halbe Breite des Stausees bei z auf einer Seite (side -1 = West, +1 = Ost). 0 = außerhalb (in z).
static func dam_half_width(l: Dictionary, z: float, side: float) -> float:
	_dam_prepare(l)
	var zu: float = l["z_up"]
	var zd: float = l["z_dam"]
	if z < zu or z > zd:
		return 0.0
	var t := (z - zu) / maxf(zd - zu, 1.0)
	var w := lerpf(1.3, float(l["width"]), smoothstep(0.0, 0.45, t))
	# Buchten am Ufer, zum Damm hin gerade (dort schließt die Mauer an)
	var wob := 0.13 * sin(z * 0.29 + side * 1.9) + 0.07 * sin(z * 0.77 + side * 0.6)
	return w * (1.0 + wob * smoothstep(0.1, 0.4, t) * (1.0 - smoothstep(0.82, 0.97, t)))


## Abstand vom Ufer (negativ = im Wasser), INF weit weg.
static func dam_edge(l: Dictionary, x: float, z: float) -> float:
	_dam_prepare(l)
	if z < float(l["z_up"]) - 8.0 or z > float(l["z_dam"]) + 8.0:
		return INF
	var sd := x - Terrain.stream_x_at(z)
	if absf(sd) > float(l["width"]) * 1.4 + 10.0:
		return INF
	var zc := clampf(z, float(l["z_up"]), float(l["z_dam"]))
	var hw := dam_half_width(l, zc, signf(sd) if sd != 0.0 else 1.0)
	var e := absf(sd) - hw
	# oberhalb/unterhalb: Abstand in z dazu
	if z < float(l["z_up"]):
		e = maxf(e, float(l["z_up"]) - z)
	elif z > float(l["z_dam"]):
		e = maxf(e, z - float(l["z_dam"]))
	return e


## Wasserspiegel des Stausees hier oder -INF.
static func dam_water(x: float, z: float) -> float:
	for l: Dictionary in _dams:
		if z <= float(l["z_dam"]) and dam_edge(l, x, z) < 0.3:
			return dam_level(l)
	return -INF


## Gelände am Stausee formen (nach dem Bacheinschnitt, Terrain.height_at): Seegrund, Ufer über dem Spiegel,
## daneben ein flacher Wall, der ins Gelände ausläuft (auch ein Stück unterhalb des Damms).
static func dam_shape(x: float, z: float, h: float) -> float:
	ensure()
	for l: Dictionary in _dams:
		var e := dam_edge(l, x, z)
		if e > 9.0 or z < float(l["z_up"]):
			continue
		var level := dam_level(l)
		var zd: float = l["z_dam"]
		if z > zd:
			# unterhalb des Damms: nur der Wall seitlich, der Bach läuft frei heraus
			var sd := absf(x - Terrain.stream_x_at(z))
			if sd < float(l["width"]):
				continue
			var w := (1.0 - smoothstep(0.0, 7.0, z - zd)) * (1.0 - smoothstep(3.0, 9.0, sd - float(l["width"])))
			h = lerpf(h, maxf(h, level + 0.45), w)
			continue
		if e < 0.0:
			var zu: float = l["z_up"]
			var t := clampf((z - zu) / maxf(zd - zu, 1.0), 0.0, 1.0)
			var sd := x - Terrain.stream_x_at(z)
			var hw := maxf(dam_half_width(l, z, signf(sd) if sd != 0.0 else 1.0), 0.5)
			var u := clampf(absf(sd) / hw, 0.0, 1.0)
			var bottom := level - 0.35 - float(l["depth"]) * (1.0 - u * u) * smoothstep(0.0, 0.4, t)
			h = minf(h, bottom)
		elif e < 2.5:
			# Uferböschung: vom Wasser bis knapp über den Spiegel
			var lo := lerpf(level - 0.35, level + 0.45, smoothstep(0.0, 2.5, e))
			h = maxf(lo, minf(h, lo + 0.25 + e * 0.9))
		else:
			h = lerpf(maxf(h, level + 0.45), h, smoothstep(2.5, 9.0, e))
	return h


# --- Wasser, Moor ----------------------------------------------------------

## Wasserspiegel an dieser Stelle (Seen, Moortümpel) oder -INF.
static func water_level(x: float, z: float) -> float:
	ensure()
	var q := Vector2(x, z)
	var cell := _cell(x, z)
	for l: Dictionary in cell["lakes"]:
		if (l["pos"] as Vector2).distance_to(q) < float(l["r"]) * 1.02:
			return lake_level(l)
	var dl := dam_water(x, z)
	if dl > -INF:
		return dl
	for b: Dictionary in cell["bogs"]:
		if (b["pos"] as Vector2).distance_to(q) < float(b["r"]) * 1.2:
			for pool: Vector3 in b["pools"]:
				if Vector2(pool.x, pool.y).distance_to(q) < pool.z * 0.9:
					return _bog_base(b) - 0.25
	return -INF


## Mulden: (Anteil 0..1, Art) – Art 0 = Steinbruch (Fels), 1 = Stausee (Schlamm).
static func basin_info(x: float, z: float) -> Vector2:
	ensure()
	var q := Vector2(x, z)
	for b: Dictionary in _cell(x, z)["basins"]:
		var d := (b["pos"] as Vector2).distance_to(q)
		var br: float = b["r"]
		if d < br * 1.05:
			return Vector2(1.0 - smoothstep(br * 0.8, br * 1.05, d), 0.0 if b["id"] == "steinbruch" else 1.0)
	return Vector2.ZERO


## 0..1: wie stark man hier im Moor einsinkt (Stege zählen nicht – das prüft der Spieler selbst).
static func bog_factor(x: float, z: float) -> float:
	ensure()
	var q := Vector2(x, z)
	var f := 0.0
	for b: Dictionary in _cell(x, z)["bogs"]:
		var d := (b["pos"] as Vector2).distance_to(q)
		f = maxf(f, 1.0 - smoothstep(float(b["r"]) * 0.6, float(b["r"]) * 1.05, d))
	return f


# --- Wege ------------------------------------------------------------------

## Abstand zum nächsten Weg (vom Wegrand aus, negativ = auf dem Weg) und Art (0 path, 1 track, 2 asphalt).
static func trail_info(x: float, z: float) -> Vector2:
	ensure()
	var key := Vector2i(int(floorf(x / BUCKET)), int(floorf(z / BUCKET)))
	if not _buckets.has(key):
		return Vector2(INF, -1)
	var q := Vector2(x, z)
	var best := INF
	var kind := -1
	for idx in _buckets[key]:
		var s: Array = _segments[idx]
		var d := _seg_dist(q, s[0], s[1]) - float(s[2])
		if d < best:
			best = d
			kind = s[3]
	return Vector2(best, kind)


## Fahrweg neben diesem Punkt (für die Gräben): x = Abstand vom Rand (INF = keiner), y = Seite (−1/1), z = Abstand zum nächsten ANDEREN Weg.
static func track_side(x: float, z: float) -> Vector3:
	var key := Vector2i(int(floorf(x / BUCKET)), int(floorf(z / BUCKET)))
	if not _buckets.has(key):
		return Vector3(INF, 0, INF)
	var q := Vector2(x, z)
	var best := INF
	var which: Array = []
	for idx in _buckets[key]:
		var s: Array = _segments[idx]
		var d := _seg_dist(q, s[0], s[1]) - float(s[2])
		if int(s[3]) == 1 and d < best:
			best = d
			which = s
	if which.is_empty():
		return Vector3(INF, 0, INF)
	var other := INF
	for idx in _buckets[key]:
		var s: Array = _segments[idx]
		if s[4] != which[4]:
			other = minf(other, _seg_dist(q, s[0], s[1]) - float(s[2]))
	var along: Vector2 = which[1] - which[0]
	return Vector3(best, signf(along.cross(q - (which[0] as Vector2))), other)


## 1 mitten in einem Ort (Lichtung), läuft nach außen auf 0 aus.
static func place_near(x: float, z: float) -> float:
	var q := Vector2(x, z)
	var f := 0.0
	for p: Dictionary in _cell(x, z)["places"]:
		var r := maxf(maxf(float(p["clear"]), float(p.get("flat", 0.0))), 6.0)
		f = maxf(f, 1.0 - smoothstep(r, r + 8.0, (p["pos"] as Vector2).distance_to(q)))
	return f


static var _spots: Array[Vector2] = []


## Was am Wegrand steht und ebenen Boden braucht (Marterl, Wegweiser, Rastplätze): dort kein Graben
static func roadside_spots() -> Array[Vector2]:
	if _spots.is_empty():
		var found: Array[Vector2] = []
		for e: Dictionary in (data().get("marterl", {}) as Dictionary).get("list", []) + data().get("signs", []) + data().get("rest_spots", []):
			if e.has("pos"):
				found.append(Vector2(float(e["pos"][0]), float(e["pos"][1])))
		_spots = found
	return _spots


# --- Buchenbestände und Dickicht (Christians Waldfotos 01.01.2027) -----------------------------------------

static var _stand: FastNoiseLite
static var _thick: FastNoiseLite


static func _ensure_stands() -> void:
	if _stand == null:
		_stand = FastNoiseLite.new()
		_stand.seed = 2027
		_stand.frequency = 0.0105
		_stand.fractal_octaves = 2
		_thick = FastNoiseLite.new()
		_thick.seed = 401
		_thick.frequency = 0.03
		_thick.fractal_octaves = 2


## 0..1: Buchenbestand – hier stehen viele Buchen, und der Boden ist voll von ihrem Laub. Oben am Berg hört er auf.
static func beech_at(x: float, z: float, h: float) -> float:
	_ensure_stands()
	return smoothstep(-0.12, 0.2, _stand.get_noise_2d(x, z)) * (1.0 - smoothstep(45.0, 90.0, h))


## 0..1: Dickicht aus jungen Fichten (Naturverjüngung), in dichten Gruppen
static func thicket_at(x: float, z: float) -> float:
	_ensure_stands()
	return smoothstep(0.06, 0.22, _thick.get_noise_2d(x, z))


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Abstand zur nächsten Kabeltrasse (INF, wenn weiter als ~4 m weg).
static func cable_distance(x: float, z: float) -> float:
	ensure()
	var q := Vector2(x, z)
	var best := INF
	for s: Array in _cable_segs:
		var lo: Vector2 = s[2]
		var hi: Vector2 = s[3]
		if q.x < lo.x or q.y < lo.y or q.x > hi.x or q.y > hi.y:
			continue
		best = minf(best, _seg_dist(q, s[0], s[1]))
	return best


# --- Bäume -----------------------------------------------------------------

## 0..1: Wie dicht hier Wald wächst (0 = Lichtung, Weg, See, Ort).
## near_trail = false: Wege nicht beachten (Unterholz reicht bis an den Wegrand)
static func tree_density(x: float, z: float, h: float, near_trail: bool = true) -> float:
	ensure()
	var q := Vector2(x, z)
	var dens := 1.0
	var ti := trail_info(x, z)
	if near_trail:
		if ti.x < 1.6:
			return 0.0
		dens *= smoothstep(1.6, 4.0, ti.x)
	# Kabeltrasse: schmale Schneise
	var cd := cable_distance(x, z)
	if cd < 1.3:
		return 0.0
	dens *= smoothstep(1.3, 3.0, cd)
	var cell := _cell(x, z)
	for p: Dictionary in cell["places"]:
		var cr: float = p["clear"]
		if cr > 0.0:
			var d := (p["pos"] as Vector2).distance_to(q)
			if d < cr:
				return 0.0
			dens *= smoothstep(cr, cr * 1.25, d) if d < cr * 1.25 else 1.0
	for c: Dictionary in cell["clearings"]:
		var d := (c["pos"] as Vector2).distance_to(q)
		if d < float(c["r"]):
			return 0.0
	for l: Dictionary in cell["lakes"]:
		if (l["pos"] as Vector2).distance_to(q) < float(l["r"]) * 1.15:
			return 0.0
	for l: Dictionary in _dams:
		var e := dam_edge(l, x, z)
		if e < 2.5:
			return 0.0
		if e < 6.0:
			dens *= smoothstep(2.5, 6.0, e)
	for b: Dictionary in cell["bogs"]:
		var d := (b["pos"] as Vector2).distance_to(q)
		if d < float(b["r"]):
			dens *= 0.18   # Spirken (niedrige Moorkiefern) stehen locker im Filz
	for b: Dictionary in cell["basins"]:
		if (b["pos"] as Vector2).distance_to(q) < float(b["r"]) * 1.05:
			return 0.0
	# Über der Baumgrenze nur noch vereinzelt
	dens *= 1.0 - smoothstep(110.0, 150.0, h) * 0.9
	return dens


# --- Bayerwald-Landschaft ------------------------------------------------------------

## Totholz (Borkenkäfer): Anteil toter Fichten hier (0..1) und Faktor für Jungwuchs (x = dead, y = young).
static func deadwood_at(x: float, z: float) -> Vector2:
	ensure()
	var q := Vector2(x, z)
	var best := Vector2.ZERO
	for d: Dictionary in _deadwood:
		var dist := (d["pos"] as Vector2).distance_to(q)
		var r: float = d["r"]
		if dist < r:
			var f := 1.0 - smoothstep(r * 0.55, r, dist)
			best = Vector2(maxf(best.x, float(d["dead"]) * f), maxf(best.y, float(d["young"]) * f))
	return best


## Granit-Blockmeer: 0..1 (Mitte = viele große Blöcke), dazu Blockgröße (x = Stärke, y = Größe).
static func blockfield_at(x: float, z: float) -> Vector2:
	ensure()
	var q := Vector2(x, z)
	var best := Vector2.ZERO
	for b: Dictionary in _blockfields:
		var dist := (b["pos"] as Vector2).distance_to(q)
		var r: float = b["r"]
		if dist < r:
			var f := 1.0 - smoothstep(r * 0.5, r, dist)
			if f > best.x:
				best = Vector2(f, float(b["big"]))
	return best


static func schachten() -> Array:
	ensure()
	return _schachten


static func deadwood_areas() -> Array:
	ensure()
	return _deadwood


static func blockfields() -> Array:
	ensure()
	return _blockfields


## Anteil Latschen im Filz (map.json landscape.latschen)
static func latschen_share() -> float:
	ensure()
	return float((_data.get("landscape", {}) as Dictionary).get("latschen", 0.5))


## Lichtungen/Orte/Moor: Wiese statt Waldboden (0..1).
static func meadow(x: float, z: float) -> float:
	ensure()
	var q := Vector2(x, z)
	var m := 0.0
	var cell := _cell(x, z)
	for c: Dictionary in cell["clearings"]:
		m = maxf(m, 1.0 - smoothstep(float(c["r"]) * 0.7, float(c["r"]) * 1.1, (c["pos"] as Vector2).distance_to(q)))
	for p: Dictionary in cell["places"]:
		var cr: float = p["clear"]
		if cr > 0.0:
			m = maxf(m, 1.0 - smoothstep(cr * 0.6, cr * 1.05, (p["pos"] as Vector2).distance_to(q)))
	return m


## Steht q in einem Tunnel-Einschnitt? Liefert {dir: Laufrichtung zum Portal hin (Vector2), pos, half} oder {}.
## (Christian 20.12.: Im Tunnel kam die Meute der Belagerungsnacht nie an – sie stand oben auf dem Berg.)
static func cut_at(q: Vector2) -> Dictionary:
	ensure()
	for c: Dictionary in _cuts:
		var rel := (q - (c["pos"] as Vector2)).rotated(-float(c["yaw"]))
		var hf: Vector2 = c["half"]
		if absf(rel.x) < hf.x + 1.0 and absf(rel.y) < hf.y + 1.0:
			var axis := Vector2(1, 0).rotated(float(c["yaw"]))
			var place_pos: Vector2 = (_places[c["place"]] as Dictionary)["pos"]
			var to_portal := axis if (place_pos - (c["pos"] as Vector2)).dot(axis) > 0.0 else -axis
			return {"dir": to_portal, "pos": c["pos"], "half": hf}
	return {}
