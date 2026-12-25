shader_type spatial;
render_mode unshaded, shadows_disabled;
// Röhrenmonitor ohne Signal: schwarz-weißes Rauschen, Zeilen, ein langsam wandernder heller Balken (Christian 25.12.2026).
uniform float level = 0.42;

// Ganzzahl-Zufall (nie fract(sin())): sonst harte Muster auf NVIDIA
float rnd(uvec3 c) {
	uint h = c.x * 374761393u + c.y * 668265263u + c.z * 2246822519u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = (h ^ (h >> 15u)) * 3266489917u;
	return float((h ^ (h >> 16u)) & 65535u) / 65535.0;
}

void fragment() {
	uint t = uint(TIME * 25.0);
	vec2 px = floor(UV * vec2(210.0, 150.0));
	float n = rnd(uvec3(uint(px.x), uint(px.y), t));
	float run = rnd(uvec3(uint(px.x / 5.0), uint(px.y), t + 7u));   // kurze waagrechte Striche
	float v = mix(n, run, 0.35);
	v = v * v * 1.25;
	float bar = smoothstep(0.12, 0.0, abs(fract(UV.y + TIME * 0.11) - 0.5) - 0.02);
	v = v * (0.8 + 0.35 * bar) + 0.03;
	v *= 0.82 + 0.18 * sin(UV.y * 150.0 * 3.14159);
	vec2 q = UV - 0.5;
	v *= 1.0 - dot(q, q) * 1.3;
	ALBEDO = vec3(v * 0.96, v, v * 1.03) * level;
}
