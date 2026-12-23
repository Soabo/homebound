shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Lodernde Flamme (Christian 23.12.2026, statt des orangen Kegels): eine Fläche, die sich um die Hochachse zum Betrachter dreht.
uniform float seed = 0.0;
uniform float energy = 3.0;
uniform float tongues = 1.0;   // 1 = Lagerfeuer (mehrere Zungen), 0 = ruhige Kerze

float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 sc = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 to = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	vec3 z = normalize(vec3(to.x, 0.0001, to.z));
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), z));
	mat4 m = mat4(vec4(x * sc.x, 0.0), vec4(0.0, sc.y, 0.0, 0.0), vec4(z * sc.z, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

void fragment() {
	float y = 1.0 - UV.y;            // 0 unten … 1 oben
	float t = TIME * 1.7 + seed * 13.0;
	float n = vn(vec2(UV.x * 5.0 + seed, y * 3.2 - t * 2.2)) * 0.6 + vn(vec2(UV.x * 11.0 - seed, y * 7.0 - t * 3.6)) * 0.4;
	float x = (UV.x - 0.5) * 2.0 + (n - 0.5) * y * 0.9 + sin(t * 1.3 + y * 4.0) * 0.10 * y;
	// Umriss: unten bauchig, oben spitz; mehrere Zungen
	float w = mix(0.62, 0.0, pow(y, 1.25)) * smoothstep(-0.02, 0.10, y);
	w *= 1.0 + tongues * 0.55 * (vn(vec2(UV.x * 4.0 + seed * 3.0, t * 0.9)) - 0.35);
	float body = 1.0 - smoothstep(w * 0.35, w + 0.02, abs(x));
	float heat = clamp(body * (1.25 - y * 0.85) - (n * 0.55) * (0.25 + y * 0.9), 0.0, 1.0);
	vec3 c = mix(vec3(0.75, 0.10, 0.01), vec3(1.0, 0.42, 0.06), smoothstep(0.05, 0.4, heat));
	c = mix(c, vec3(1.0, 0.72, 0.28), smoothstep(0.45, 1.05, heat));
	ALBEDO = c * energy;
	ALPHA = smoothstep(0.02, 0.30, heat) * 0.92;
}
