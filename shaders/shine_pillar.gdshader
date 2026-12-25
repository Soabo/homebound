shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
// Der Schein (Christian 25.12.2026): Lichtsäule ohne Quelle. Gezeichnet wird nur die hintere Wand des Zylinders – wer darin steht, ist
// eine dunkle Gestalt vor dem Licht, und auch von innen ist ringsum Licht. Helligkeit = Weg des Blicks durch die Säule (weiche Ränder).
uniform vec4 color : source_color = vec4(0.76, 0.88, 1.0, 1.0);
uniform float strength = 0.0;
uniform float height = 70.0;
varying vec3 wpos;
varying vec3 nrm;

// ganzzahliger Zufall (nie fract(sin()), siehe CLAUDE.md)
float hash3(vec3 p) {
	ivec3 c = ivec3(round(p * 16.0));
	uint h = uint(c.x) * 374761393u + uint(c.y) * 668265263u + uint(c.z) * 2246822519u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = (h ^ (h >> 15u)) * 3266489917u;
	h = h ^ (h >> 16u);
	return float(h & 65535u) / 65535.0;
}
float vnoise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec2 to = wpos.xz - CAMERA_POSITION_WORLD.xz;
	float c = abs(dot(normalize(nrm.xz), normalize(to)));
	float across = pow(clamp(c, 0.0, 1.0), 2.6);
	float up = UV.y;   // CylinderMesh: 0 oben … 0,5 unten (Mantel)
	float h = 1.0 - clamp(up * 2.0, 0.0, 1.0);
	float along = mix(1.0, 0.42, smoothstep(0.0, 0.35, h)) * (1.0 - smoothstep(0.45, 1.0, h));
	// der Schleier steigt langsam, wie der Schnee darin
	float n = vnoise(vec3(wpos.x * 2.6, wpos.y * 0.32 - TIME * 0.22, wpos.z * 2.6)) * 0.65 + vnoise(vec3(wpos.x * 7.0, wpos.y * 1.1 - TIME * 0.5, wpos.z * 7.0)) * 0.35;
	ALBEDO = color.rgb;
	ALPHA = clamp(strength * across * along * (0.55 + 0.7 * n), 0.0, 1.0);
}
