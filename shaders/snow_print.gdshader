shader_type spatial;
// Abdruck im Schnee (Christian 23.12.2026: „besser und schöner“): Das Bild des Abdrucks (Deckkraft = Tiefe) wird als echte Mulde
// gezeichnet – beim Hinsehen verschieben sich Wände und Boden (Parallaxe), die Kanten fangen Licht und Schatten, außen herum liegt
// ein kleiner Wulst aus verdrängtem Schnee. Wo kaum Schnee liegt, wird daraus ein dunkler Tritt in der Erde.
// print_tex deckt die ganze Fläche ab (Bild + Rand für den Wulst).
// COLOR (je Abdruck): r = Tiefe (0..1), g = Erde schaut durch (0..1), b = Zufall, a = Stärke (verblasst/zugeschneit).
render_mode cull_disabled, depth_draw_never;

global uniform float snow;
uniform sampler2D print_tex : filter_linear_mipmap, repeat_disable;
uniform vec2 size_m = vec2(0.13, 0.31);   // Größe des Bildes in Metern
uniform float grow = 1.6;                 // so viel größer ist die Fläche (Platz für den Wulst)
uniform float depth_m = 0.055;

varying vec3 ax;
varying vec3 az;
varying vec3 up;
varying vec3 wpos;

// Ganzzahl-Zufall (Christian 24.12.: harte Vierecke/Kreuz im Eis): fract(sin(dot(…))) rechnet auf NVIDIA für dieselbe Gitterecke aus zwei
// Nachbarzellen nicht exakt dasselbe – dann reißt weiches Rauschen an den Zellgrenzen auf. Nie wieder sin-Zufall für Rauschen über Zellen.
float vhash(vec2 p) {
	ivec2 c = ivec2(round(p * 16.0));
	uint h = uint(c.x) * 374761393u + uint(c.y) * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = h ^ (h >> 16u);
	return float(h & 65535u) / 65535.0;
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(vhash(i), vhash(i + vec2(1.0, 0.0)), u.x), mix(vhash(i + vec2(0.0, 1.0)), vhash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	mat3 m = mat3(MODEL_MATRIX);
	ax = normalize(m[0]);
	az = normalize(m[2]);
	up = normalize(m[1]);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Bild: r = Profil, g = weiche Mulde, b = Wulst (vorgerechnet von tools/tracks_gen.py, schon mit Rand)
float dent(vec2 uv) {
	vec4 t = textureLod(print_tex, uv, 0.0);
	return t.g * 0.84 + t.r * 0.16;
}
float rim_at(vec2 uv) {
	return textureLod(print_tex, uv, 0.0).b;
}

void fragment() {
	float strength = COLOR.a;
	float deep = depth_m * mix(0.35, 1.0, COLOR.r) * mix(0.35, 1.0, strength);
	vec3 v = normalize(CAMERA_POSITION_WORLD - wpos);
	vec2 metres = size_m * grow;
	float dist = distance(CAMERA_POSITION_WORLD, wpos);
	vec2 uv = UV;
	float d = 0.0;
	// Mulde: dem Blick nach unten folgen, bis er auf Schnee trifft (nur nah)
	if (dist < 14.0) {
		vec2 slide = -vec2(dot(v, ax), dot(v, az)) / max(abs(dot(v, up)), 0.28) * deep / metres;
		const float N = 9.0;
		float prev = 0.0;
		for (float i = 1.0; i <= N; i++) {
			float t = i / N;
			float h = dent(UV + slide * t);
			if (h < t) {
				float before = prev - (t - 1.0 / N);
				float after = t - h;
				d = (t - 1.0 / N) + (1.0 / N) * clamp(before / max(before + after, 0.0001), 0.0, 1.0);
				break;
			}
			prev = h;
			d = t;
		}
		uv = UV + slide * d;
	}
	float h0 = dist < 14.0 ? dent(uv) : dot(texture(print_tex, uv).rg, vec2(0.16, 0.84));
	float rim = texture(print_tex, uv).b * (1.0 - smoothstep(0.05, 0.45, h0));
	// Neigung der Oberfläche (Mulde runter, Wulst hoch)
	vec2 e = vec2(0.02, 0.02 * metres.x / metres.y);
	float hx = dent(uv + vec2(e.x, 0.0)) - dent(uv - vec2(e.x, 0.0));
	float hy = dent(uv + vec2(0.0, e.y)) - dent(uv - vec2(0.0, e.y));
	float rx = rim_at(uv + vec2(e.x * 2.0, 0.0)) - rim_at(uv - vec2(e.x * 2.0, 0.0));
	float ry = rim_at(uv + vec2(0.0, e.y * 2.0)) - rim_at(uv - vec2(0.0, e.y * 2.0));
	vec2 grad = vec2(hx / (2.0 * e.x * metres.x), hy / (2.0 * e.y * metres.y)) * deep
			- vec2(rx / (4.0 * e.x * metres.x), ry / (4.0 * e.y * metres.y)) * deep * 0.35 * (1.0 - h0);
	grad *= 0.62 / (1.0 + length(grad) * 0.55);   // steile Wände nicht überzeichnen (sonst leuchten sie gegen die Sonne)
	vec3 n = normalize(ax * grad.x + az * grad.y + up);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// Liegt hier geschlossener Schnee? (dieselbe Rechnung wie im Boden-Shader)
	float patches = vnoise(wpos.xz * 0.18) * 0.6 + vnoise(wpos.xz * 0.9) * 0.3 + 0.05;
	float cover = smoothstep(0.86 - snow * 1.6, 1.14 - snow * 1.6, patches);
	float crumbs = vnoise(uv * metres * 90.0 + COLOR.b * 37.0);
	vec3 white = vec3(0.86, 0.885, 0.93) * (0.94 + 0.08 * crumbs);
	vec3 packed = mix(vec3(0.40, 0.46, 0.60), vec3(0.54, 0.60, 0.73), crumbs * 0.6);
	vec3 earth = vec3(0.17, 0.135, 0.10) * (0.7 + 0.5 * crumbs);
	vec3 bottom = mix(packed, earth, clamp(COLOR.g * (0.45 + 0.8 * crumbs), 0.0, 0.9));
	vec3 col = mix(white, bottom, smoothstep(0.15, 0.75, h0));
	float tread = textureLod(print_tex, uv, 0.0).r;
	col *= 1.0 - (0.34 * smoothstep(0.2, 0.9, h0) + 0.16 * d + 0.12 * tread * h0) * strength;             // unten kommt weniger Licht an
	col = mix(earth * 0.55, col, cover);
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.8, cover);
	SPECULAR = 0.3;
	float body = smoothstep(0.03, 0.30, max(h0, d));
	ALPHA = clamp(max(body, rim * 0.75 * cover), 0.0, 1.0) * smoothstep(0.0, 0.35, strength) * mix(0.75, 1.0, cover);
}
