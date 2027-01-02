class_name PaperArt
extends RefCounted
## Kleine Zeichnungen auf den Blättern (PaperSheet.art): Kinderzeichnungen, Haarspange, Polaroid, Wendts Dreieck.


static func height(kind: String, width: float) -> float:
	match kind:
		"spange": return width * 0.4
		"polaroid": return width * 0.62
	return width * 0.56


static func draw(c: Control, kind: String, r: Rect2) -> void:
	match kind:
		"haus": _house(c, r, false)
		"haus2": _house(c, r, true)
		"see": _lake(c, r)
		"spange": _clip(c, r)
		"polaroid": _polaroid(c, r)
		"dreieck": _triangle(c, r)
		"karte": _map(c, r)


## Wachsmalkreide: mehrere zittrige, halb deckende Striche übereinander
static func _wax(c: Control, pts: Array, col: Color, w: float) -> void:
	for k in 3:
		var p := PackedVector2Array()
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var n := maxi(2, int(a.distance_to(b) / (w * 1.6)))
			for j in n:
				var q := a.lerp(b, float(j) / n)
				var s := q.x * 0.9 + q.y * 1.7 + k * 41.0
				p.append(q + Vector2(sin(s * 0.37), cos(s * 0.53)) * w * 0.28)
		p.append(pts[-1])
		if p.size() > 1:
			c.draw_polyline(p, Color(col, 0.5), w * (1.0 - k * 0.2), true)


static func _hatch(c: Control, r: Rect2, col: Color, w: float, slant: float = 0.4) -> void:
	var pts: Array = []
	var n := int(r.size.x / (w * 1.25))
	for i in n + 1:
		var x := r.position.x + r.size.x * i / maxf(n, 1.0)
		pts.append(Vector2(x, r.position.y if i % 2 == 0 else r.end.y) + Vector2(slant * w, 0))
	_wax(c, pts, col, w)


static func _ring(c: Control, m: Vector2, rad: float, col: Color, w: float, squash: float = 1.0) -> void:
	var pts: Array = []
	for i in 19:
		var a := TAU * i / 18.0
		pts.append(m + Vector2(cos(a), sin(a) * squash) * rad)
	_wax(c, pts, col, w)


static func _man(c: Control, foot: Vector2, h: float, col: Color, w: float, arms: float = 0.25) -> void:
	_ring(c, foot + Vector2(0, -h * 0.87), h * 0.13, col, w)
	_wax(c, [foot + Vector2(0, -h * 0.74), foot + Vector2(0, -h * 0.32)], col, w)
	_wax(c, [foot + Vector2(-h * 0.13, 0), foot + Vector2(0, -h * 0.32), foot + Vector2(h * 0.13, 0)], col, w)
	_wax(c, [foot + Vector2(-h * arms, -h * 0.5), foot + Vector2(0, -h * 0.66), foot + Vector2(h * arms, -h * 0.5)], col, w)


static func _tree(c: Control, foot: Vector2, h: float, w: float) -> void:
	_wax(c, [foot, foot + Vector2(0, -h * 0.25)], Color(0.42, 0.26, 0.14), w * 2.0)
	for k in 3:
		var y := -h * (0.2 + k * 0.25)
		var b := h * (0.24 - k * 0.055)
		_wax(c, [foot + Vector2(-b, y), foot + Vector2(0, y - h * 0.34), foot + Vector2(b, y), foot + Vector2(-b, y)], Color(0.13, 0.42, 0.2), w)
		_hatch(c, Rect2(foot + Vector2(-b * 0.45, y - h * 0.14), Vector2(b * 0.9, h * 0.13)), Color(0.2, 0.52, 0.24), w)


static func _house(c: Control, r: Rect2, fifth: bool) -> void:
	var u := r.size.y
	var w := maxf(u * 0.014, 1.4)
	var g := r.position.y + u * 0.9
	var m := r.position.x + r.size.x * 0.5
	_hatch(c, Rect2(r.position.x, g, r.size.x, u * 0.07), Color(0.3, 0.6, 0.25), w * 1.4)
	if fifth:
		# hinter dem Haus, größer als die Bäume: dünn, viele Punkte, wo die Augen sein müssten
		var x := m + u * 0.2
		var dark := Color(0.1, 0.1, 0.12)
		for k in 2:
			_wax(c, [Vector2(x + k * u * 0.012, g - u * 0.3), Vector2(x - u * 0.01, g - u * 0.72)], dark, w * 1.5)
		_ring(c, Vector2(x - u * 0.01, g - u * 0.79), u * 0.07, dark, w * 1.3, 1.25)
		_wax(c, [Vector2(x - u * 0.3, g - u * 0.33), Vector2(x - u * 0.24, g - u * 0.6), Vector2(x, g - u * 0.66), Vector2(x + u * 0.25, g - u * 0.56), Vector2(x + u * 0.33, g - u * 0.1)], dark, w * 1.3)
		for k in 11:
			c.draw_circle(Vector2(x - u * 0.01, g - u * 0.79) + Vector2(sin(k * 2.4), cos(k * 2.4) * 1.2) * u * 0.014 * sqrt(float(k)), w * 0.75, dark)
	else:
		_ring(c, Vector2(m + u * 0.3, r.position.y + u * 0.15), u * 0.08, Color(0.95, 0.72, 0.1), w * 1.4)
		for k in 8:
			var a := TAU * k / 8.0
			var s := Vector2(m + u * 0.3, r.position.y + u * 0.15)
			_wax(c, [s + Vector2(cos(a), sin(a)) * u * 0.1, s + Vector2(cos(a), sin(a)) * u * 0.145], Color(0.95, 0.72, 0.1), w)
	for t: Array in [[-0.78, 0.72], [-0.52, 0.55], [0.6, 0.6], [0.82, 0.76]]:
		_tree(c, Vector2(m + u * float(t[0]), g), u * float(t[1]), w)
	var h := Rect2(m - u * 0.24, g - u * 0.3, u * 0.42, u * 0.3)
	c.draw_rect(h, Color(1.0, 0.98, 0.93))
	_hatch(c, h.grow(-w), Color(0.66, 0.43, 0.24), w * 1.2)
	_wax(c, [h.position, h.position + Vector2(h.size.x, 0), h.end, h.position + Vector2(0, h.size.y), h.position], Color(0.4, 0.24, 0.12), w * 1.2)
	_wax(c, [h.position + Vector2(-u * 0.05, 0), h.position + Vector2(h.size.x * 0.5, -u * 0.2), h.position + Vector2(h.size.x + u * 0.05, 0), h.position + Vector2(-u * 0.05, 0)], Color(0.75, 0.2, 0.15), w * 1.6)
	c.draw_rect(Rect2(h.position + Vector2(u * 0.05, u * 0.07), Vector2(u * 0.09, u * 0.09)), Color(0.98, 0.85, 0.35))
	c.draw_rect(Rect2(h.position + Vector2(h.size.x - u * 0.15, u * 0.11), Vector2(u * 0.09, u * 0.19)), Color(0.33, 0.2, 0.12))
	# Papa, Mama, Lena, Ben mit dem Bären
	var cols := [Color(0.15, 0.3, 0.65), Color(0.75, 0.2, 0.3), Color(0.85, 0.45, 0.1), Color(0.2, 0.5, 0.25)]
	for k in 4:
		var f := Vector2(m - u * 0.56 + k * u * 0.135 + (u * 0.0 if k < 2 else u * 0.02), g + u * 0.07)
		_man(c, f, u * [0.27, 0.25, 0.19, 0.14][k], cols[k], w)
		if k == 3:
			_ring(c, f + Vector2(u * 0.05, -u * 0.065), u * 0.018, Color(0.5, 0.3, 0.15), w)


static func _lake(c: Control, r: Rect2) -> void:
	var u := r.size.y
	var w := maxf(u * 0.014, 1.4)
	var g := r.position.y + u * 0.72
	_hatch(c, Rect2(r.position.x + u * 0.35, g + u * 0.04, r.size.x - u * 0.7, u * 0.2), Color(0.25, 0.5, 0.8), w * 1.6)
	for t: Array in [[0.08, 0.62], [0.2, 0.5], [0.9, 0.66]]:
		_tree(c, Vector2(r.position.x + r.size.x * float(t[0]), g), u * float(t[1]), w)
	_man(c, Vector2(r.position.x + r.size.x * 0.76, g), u * 0.7, Color(0.06, 0.06, 0.08), w * 2.2, 0.17)
	c.draw_circle(Vector2(r.position.x + r.size.x * 0.76, g - u * 0.61), u * 0.085, Color(0.06, 0.06, 0.08, 0.9))
	for k in 7:
		_man(c, Vector2(r.position.x + r.size.x * (0.27 + k * 0.055), g + u * (0.02 if k % 2 == 0 else -0.01)), u * 0.13, Color.from_hsv(k * 0.13, 0.75, 0.7), w * 0.8)


## Stefanies Haarspange: blau, verrostet, kleiner Silberstern
static func _clip(c: Control, r: Rect2) -> void:
	var m := r.get_center()
	var l := r.size.x * 0.27
	var h := l * 0.17
	var body := PackedVector2Array()
	for i in 25:
		var a := TAU * i / 24.0
		body.append(m + Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.6) * l, sin(a) * h - cos(a) * h * 0.1).rotated(-0.16))
	var sh := PackedVector2Array()
	for p in body:
		sh.append(p + Vector2(l * 0.03, l * 0.06))
	c.draw_colored_polygon(sh, Color(0, 0, 0, 0.28))
	c.draw_colored_polygon(body, Color(0.16, 0.32, 0.58))
	c.draw_polyline(body, Color(0.07, 0.15, 0.3), l * 0.02, true)
	c.draw_line(m + Vector2(-l * 0.8, -h * 0.4).rotated(-0.16), m + Vector2(l * 0.75, -h * 0.42).rotated(-0.16), Color(0.55, 0.72, 0.92, 0.7), l * 0.022, true)
	for k in 9:   # Rost
		var q := m + Vector2(sin(k * 3.7) * l * 0.9, cos(k * 2.3) * h * 0.6).rotated(-0.16)
		c.draw_circle(q, l * (0.02 + 0.016 * absf(sin(k * 5.1))), Color(0.48, 0.24, 0.1, 0.75))
	var star := PackedVector2Array()
	for i in 10:
		var a := TAU * i / 10.0 - PI * 0.5
		star.append(m + Vector2(l * 0.5, -l * 0.08) + Vector2(cos(a), sin(a)) * l * (0.19 if i % 2 == 0 else 0.08))
	c.draw_colored_polygon(star, Color(0.8, 0.82, 0.84))
	star.append(star[0])
	c.draw_polyline(star, Color(0.4, 0.42, 0.45), l * 0.016, true)


## Ausgeblichenes Foto: flacher Bau mit Zaun hinter dunklem Gebüsch
static func _polaroid(c: Control, r: Rect2) -> void:
	var w := r.size.x
	var h := r.size.y
	var o := r.position
	for i in 20:
		c.draw_rect(Rect2(o + Vector2(0, h * 0.62 * i / 20.0), Vector2(w, h * 0.62 / 20.0 + 1.0)), Color(0.66, 0.72, 0.7).lerp(Color(0.88, 0.86, 0.74), i / 19.0))
	for i in 30:   # Waldrand
		var x := o.x + w * i / 29.0
		var t := h * (0.2 + 0.12 * absf(sin(i * 2.3)))
		c.draw_colored_polygon(PackedVector2Array([Vector2(maxf(x - w * 0.03, o.x), o.y + h * 0.62), Vector2(x, o.y + h * 0.62 - t), Vector2(minf(x + w * 0.03, r.end.x), o.y + h * 0.62)]), Color(0.3, 0.38, 0.31))
	c.draw_rect(Rect2(o + Vector2(0, h * 0.6), Vector2(w, h * 0.4)), Color(0.5, 0.5, 0.38))
	c.draw_rect(Rect2(o + Vector2(w * 0.3, h * 0.4), Vector2(w * 0.45, h * 0.24)), Color(0.72, 0.71, 0.65))
	c.draw_rect(Rect2(o + Vector2(w * 0.28, h * 0.37), Vector2(w * 0.49, h * 0.045)), Color(0.38, 0.38, 0.37))
	c.draw_rect(Rect2(o + Vector2(w * 0.46, h * 0.47), Vector2(w * 0.07, h * 0.17)), Color(0.25, 0.27, 0.28))
	for k in 3:
		c.draw_rect(Rect2(o + Vector2(w * (0.34 + k * 0.05 + (0.15 if k == 2 else 0.0)), h * 0.47), Vector2(w * 0.035, h * 0.06)), Color(0.2, 0.24, 0.26))
	c.draw_line(o + Vector2(w * 0.69, h * 0.37), o + Vector2(w * 0.69, h * 0.12), Color(0.3, 0.3, 0.3), w * 0.006, true)
	for k in 15:   # Zaun
		c.draw_line(o + Vector2(w * k / 14.0, h * 0.52), o + Vector2(w * k / 14.0, h * 0.72), Color(0.28, 0.28, 0.26, 0.8), w * 0.005, true)
	for k in 3:
		c.draw_line(o + Vector2(0, h * (0.54 + k * 0.07)), o + Vector2(w, h * (0.54 + k * 0.07)), Color(0.28, 0.28, 0.26, 0.5), w * 0.003, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 14
	for i in 420:   # Gebüsch ganz vorn: links und rechts hoch, in der Mitte frei
		var x := rng.randf()
		var rise := 0.1 + 0.62 * pow(absf(x - 0.5) * 2.0, 2.4)
		var p := o + Vector2(w * x, h * (1.0 - rise * sqrt(rng.randf())))
		var l := h * rng.randf_range(0.025, 0.05)
		p = p.clamp(o + Vector2.ONE * l, r.end - Vector2.ONE * l)
		var a := rng.randf() * TAU
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(cos(a), sin(a)) * l, p + Vector2(-sin(a), cos(a)) * l * 0.4, p - Vector2(cos(a), sin(a)) * l, p + Vector2(sin(a), -cos(a)) * l * 0.4]),
				Color(0.1, 0.14, 0.08, 0.8).lerp(Color(0.25, 0.31, 0.16, 0.8), rng.randf()))
	c.draw_rect(r, Color(0.9, 0.7, 0.35, 0.13))
	c.draw_rect(r, Color(0.15, 0.13, 0.1, 0.6), false, 2.0)


static func _contours(c: Control, r: Rect2) -> void:
	c.draw_rect(r, Color(0.83, 0.87, 0.72))
	for k in 9:
		var pts := PackedVector2Array()
		for i in 41:
			var x := r.size.x * i / 40.0
			pts.append(r.position + Vector2(x, clampf(r.size.y * (0.06 + k * 0.115) + sin(x / r.size.x * 7.0 + k * 0.6) * r.size.y * 0.05, 0.0, r.size.y)))
		c.draw_polyline(pts, Color(0.55, 0.42, 0.25, 0.4), maxf(r.size.y * 0.004, 1.0), true)
	c.draw_rect(r, Color(0.35, 0.33, 0.25, 0.7), false, 2.0)


static func _hut(c: Control, p: Vector2, s: float) -> void:
	c.draw_rect(Rect2(p - Vector2(s, s * 0.6), Vector2(s * 2.0, s * 1.2)), Color(0.15, 0.13, 0.12))
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-s * 1.3, -s * 0.5), p + Vector2(0, -s * 1.5), p + Vector2(s * 1.3, -s * 0.5)]), Color(0.15, 0.13, 0.12))


static func _name(c: Control, p: Vector2, t: String, s: float, col: Color) -> void:
	if s >= 9.0:
		c.draw_string(PaperSheet.sheet_font("wendt"), p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(s), col)


## Wendts Revierkarte: Krater im Nordwesten, Säulen weit im Westen, Höhle im Nordosten, in der Mitte die Hütte
static func _triangle(c: Control, r: Rect2) -> void:
	_contours(c, r)
	var w := maxf(r.size.y * 0.012, 1.5)
	var pen := Color(0.22, 0.22, 0.25)
	var a := r.position + r.size * Vector2(0.36, 0.25)
	var b := r.position + r.size * Vector2(0.15, 0.82)
	var d := r.position + r.size * Vector2(0.8, 0.31)
	_wax(c, [a, b, d, a], pen, w * 0.7)
	for p: Vector2 in [a, b, d]:
		_ring(c, p, r.size.y * 0.07, Color(0.72, 0.14, 0.1), w)
	var m := r.position + r.size * Vector2(0.42, 0.47)
	_hut(c, m, r.size.y * 0.035)
	var s := r.size.y * 0.115
	_name(c, a + Vector2(-s * 1.2, -s * 0.8), "Krater", s, pen)
	_name(c, b + Vector2(-s * 0.4, s * 1.5), "die Säulen", s, pen)
	_name(c, d + Vector2(-s * 1.6, s * 1.55), "die alte Höhle", s, pen)
	_name(c, m + Vector2(s * 0.1, -s * 0.6), "die Hütte", s, pen)
	for k in 2:
		_wax(c, [m + Vector2(s * 0.3, s * (-0.42 + k * 0.13)), m + Vector2(s * 2.5, s * (-0.45 + k * 0.13))], Color(0.72, 0.14, 0.1), w * 0.8)


## Kartenausschnitt aus Stefanies Mappe: Messpunkt 4 liegt genau auf der Hütte
static func _map(c: Control, r: Rect2) -> void:
	_contours(c, r)
	var w := maxf(r.size.y * 0.012, 1.5)
	var m := r.get_center()
	_hut(c, m, r.size.y * 0.04)
	_ring(c, m + Vector2(0, -r.size.y * 0.02), r.size.y * 0.15, Color(0.8, 0.2, 0.1), w * 1.3)
	_ring(c, m + Vector2(2, -r.size.y * 0.02), r.size.y * 0.165, Color(0.8, 0.2, 0.1), w)
	var s := r.size.y * 0.09
	if s >= 9.0:
		c.draw_string(PaperSheet.sheet_font("firma"), m + Vector2(r.size.y * 0.2, -r.size.y * 0.06), "Messpunkt 4", HORIZONTAL_ALIGNMENT_LEFT, -1, int(s), Color(0.1, 0.1, 0.1))
		c.draw_string(PaperSheet.sheet_font("stefanie"), m + Vector2(r.size.y * 0.2, r.size.y * 0.1), "= unser Haus", HORIZONTAL_ALIGNMENT_LEFT, -1, int(s * 1.05), Color(0.13, 0.16, 0.36))
