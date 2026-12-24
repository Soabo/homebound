shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Nasse Fensterscheibe im Intro (Christian 24.12.2026: Regen gehört nach draußen): stehende Perlen und herablaufende Tropfen,
// die das Bild dahinter wirklich brechen; die Lichter draußen verschwimmen. Was durch die Scheibe zu sehen sein soll, muss undurchsichtig sein.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec2 size = vec2(1.3, 1.3);     // Scheibe in Metern
uniform float seed = 0.0;
uniform float blur = 0.9;
uniform float strength = 0.045;
uniform vec3 tint : source_color = vec3(0.86, 0.92, 1.0);

vec3 h3(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973) + seed * 0.17);
	q += dot(q, q.yzx + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

// stehende Perlen: xy = Versatz zur Mitte, z = Maske
vec3 beads(vec2 p, float cell, float t) {
	vec2 g = p / cell;
	vec2 id = floor(g);
	vec3 r = h3(id + 7.0);
	vec2 d = fract(g) - 0.5 - (r.xy - 0.5) * 0.55;
	float life = fract(t * 0.045 + r.z);
	float rad = mix(0.08, 0.34, r.x * r.x) * smoothstep(0.0, 0.12, life) * smoothstep(1.0, 0.7, life);
	d.y *= 0.82;
	return vec3(d, smoothstep(rad, rad * 0.55, length(d)) * step(0.35, r.y));
}

// laufende Tropfen: ruckeln in Bahnen herunter und lassen eine Spur aus kleinen Perlen; w = freigewischte Bahn
vec4 runners(vec2 p, vec2 cell, float t) {
	vec2 g = p / cell;
	float col = floor(g.x);
	float cr = h3(vec2(col, 3.0)).x;
	g.y += t * (0.22 + 0.3 * cr) + cr * 17.0;
	vec2 id = vec2(col, floor(g.y));
	vec3 r = h3(id);
	vec2 f = fract(g) - vec2(0.5, 0.0);
	float w = p.y / cell.y * 6.0 + r.x * 6.0;
	float x = (r.x - 0.5) * 0.5 + sin(w + sin(w * 0.7)) * 0.12;
	float s = fract(t * 0.35 + r.z);
	float y = 0.16 + 0.68 * (smoothstep(0.0, 0.85, s) * smoothstep(1.0, 0.85, s));
	vec2 d = (f - vec2(x, y)) * cell / 0.0085;
	d.y *= d.y > 0.0 ? 0.55 : 1.0;          // oben spitz auslaufend
	float drop = smoothstep(1.0, 0.6, length(d)) * step(0.3, r.y);
	float above = smoothstep(y - 0.02, y + 0.02, f.y);
	float trail = smoothstep(0.0075, 0.002, abs(f.x - x) * cell.x) * above * smoothstep(1.0, y, f.y) * step(0.3, r.y);
	vec2 dd = vec2((f.x - x) * cell.x, (fract(f.y * 9.0) - 0.5) * cell.y / 9.0) / 0.0036;
	float small = smoothstep(1.0, 0.5, length(dd)) * above * smoothstep(1.0, y, f.y) * step(0.3, r.y);
	return vec4(drop > 0.01 ? d * 0.5 : dd * 0.4, max(drop, small), trail);
}

void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y) * size;
	float t = mod(TIME, 3600.0);
	vec3 a = beads(p, 0.017, t);
	vec3 b = beads(p + 3.7, 0.031, t * 0.7);
	vec4 c = runners(p, vec2(0.052, 0.30), t);
	vec4 d = runners(p * 1.0 + 1.9, vec2(0.083, 0.42), t * 0.8);
	float wiped = clamp(c.w + d.w, 0.0, 1.0);
	a.z *= 1.0 - wiped;
	b.z *= 1.0 - wiped;
	vec2 n = a.xy * a.z + b.xy * b.z * 1.3 + c.xy * c.z + d.xy * d.z;
	float m = clamp(max(max(a.z, b.z), max(c.z, d.z)), 0.0, 1.0);
	vec2 uv = SCREEN_UV - vec2(n.x, -n.y) * strength * 2.0;
	float lod = blur * (1.0 - m * 0.75) * (1.0 - wiped * 0.7);
	// fünf Proben, damit die Lichter weich verschwimmen statt in Kästchen
	vec2 o = exp2(lod) * 0.75 / VIEWPORT_SIZE;
	vec3 col = textureLod(screen_tex, clamp(uv, vec2(0.001), vec2(0.999)), lod).rgb * 0.28;
	col += textureLod(screen_tex, clamp(uv + o, vec2(0.001), vec2(0.999)), lod).rgb * 0.18;
	col += textureLod(screen_tex, clamp(uv - o, vec2(0.001), vec2(0.999)), lod).rgb * 0.18;
	col += textureLod(screen_tex, clamp(uv + vec2(o.x, -o.y), vec2(0.001), vec2(0.999)), lod).rgb * 0.18;
	col += textureLod(screen_tex, clamp(uv + vec2(-o.x, o.y), vec2(0.001), vec2(0.999)), lod).rgb * 0.18;
	// Rand der Tropfen dunkler, oben ein kleiner Glanz
	col *= mix(1.0, 0.72 + 0.5 * smoothstep(-0.3, 0.3, n.y), m);
	col += m * smoothstep(0.12, 0.34, n.y) * 0.018;
	ALBEDO = col * tint;
}
