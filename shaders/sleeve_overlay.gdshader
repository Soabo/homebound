shader_type spatial;
render_mode depth_draw_never, blend_mix;
// Was am Ärmel hängt (HandGrime): Schneeflocken oben, dunkle nasse Stellen, Erde und Blut an der Manschette. Liegt als dünne Schicht über dem Stoff.
uniform float snow = 0.0;
uniform float wet = 0.0;
uniform float dirt = 0.0;
uniform float blood = 0.0;
varying vec3 op;
varying float up;

float h3(vec3 p) { p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3)); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	op = VERTEX;
	up = (MODEL_NORMAL_MATRIX * NORMAL).y;
	VERTEX += NORMAL * 0.0005;
}

void fragment() {
	float n = vn(op * 60.0) * 0.6 + vn(op * 170.0) * 0.4;
	float film = clamp(smoothstep(0.75 - wet * 0.95, 1.05 - wet * 0.95, n) * wet, 0.0, 1.0);
	float cuff = 1.0 - smoothstep(0.05, 0.19, op.z);
	float fine = vn(op * 700.0);
	float dd = smoothstep(0.86 - dirt * 0.42, 1.12 - dirt * 0.42, n * 0.85 + cuff * 0.28) * smoothstep(0.05, 0.4, dirt) * mix(0.35, 1.0, fine);
	float bl = smoothstep(0.80 - blood * 0.12, 0.90 - blood * 0.12, vn(op * 85.0 + 7.0) * 0.72 + vn(op * 240.0) * 0.12 + cuff * 0.18) * smoothstep(0.1, 0.4, blood);
	float flakes = smoothstep(0.84 - snow * 0.30, 0.90 - snow * 0.30, vn(op * 850.0) * 0.62 + vn(op * 130.0) * 0.38) * smoothstep(-0.1, 0.6, up) * smoothstep(0.0, 0.15, snow);
	vec3 col = vec3(0.012, 0.016, 0.014);
	float a = film * 0.52;
	col = mix(col, vec3(0.060, 0.036, 0.020), dd); a = max(a, dd * 0.72);
	col = mix(col, vec3(0.040, 0.004, 0.003), bl); a = max(a, bl * 0.8);
	col = mix(col, vec3(0.70, 0.75, 0.82), flakes); a = max(a, flakes);
	ALBEDO = col;
	ALPHA = a;
	ROUGHNESS = mix(0.45, 0.85, max(flakes, dd));
	SPECULAR = 0.35;
}
