shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, shadows_disabled, fog_disabled;
// Der Gläserne (Christian 25.12.2026): ein Körper aus klarem, dickem Glas. Zu sehen ist nur, was hinter ihm liegt – verzogen. Steht er still,
// fällt er kaum auf; bewegt er sich (move), Nebel oder Schneetreiben (haze) zeigen den Umriss. Beim Angriff wird er milchig (milk), nach einem
// Treffer läuft Blut in ihm hinunter (blood). Sprünge von der Fackel bleiben (cracks). Leuchtet nie selbst.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float move = 0.0;
uniform float haze = 0.0;
uniform float milk = 0.0;
uniform float blood = 0.0;
uniform float cracks = 0.0;
uniform float fade = 1.0;
uniform float pos_scale = 1.0;     // Modelleinheit → Meter
uniform float ribs_on = 1.0;       // 0: das Modell hat eigene Rippen, Augenhöhlen, Zähne (Mulden stehen in COLOR.r, tools/bake_vertex_ao.py)
varying vec3 rest;                 // Ort in der Ruhehaltung (CUSTOM0), damit Muster am Körper kleben

float h3(vec3 p) {
	ivec3 c = ivec3(round(p * 16.0));
	uint h = uint(c.x) * 374761393u + uint(c.y) * 668265263u + uint(c.z) * 2246822519u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = (h ^ (h >> 15u)) * 3266489917u;
	h = h ^ (h >> 16u);
	return float(h & 65535u) / 65535.0;
}
float vn(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	rest = CUSTOM0.xyz * pos_scale;
}

void fragment() {
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.5);
	float seen = clamp(max(move, haze), 0.0, 1.0);
	float dist = max(-VERTEX.z, 1.0);
	// Brechung: am Rand am stärksten; stehend nur ein Hauch
	vec2 wob = vec2(vn(rest * 7.0), vn(rest * 7.0 + 11.0)) - 0.5;
	vec2 off = (NORMAL.xy * (0.25 + 0.75 * (1.0 - ndv)) + wob * 0.7) * mix(0.05, 0.42, seen) / (dist * 0.55 + 1.0);
	off.x *= VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
	vec3 behind = textureLod(screen_tex, clamp(SCREEN_UV - vec2(off.x, -off.y), vec2(0.002), vec2(0.998)), haze * 1.5 + milk * 3.0).rgb;
	// Nadeln, Laub und Gras fehlen im Bildschirmbild (werden danach gezeichnet, 29.12. entdeckt): dort echt durchscheinen lassen statt schwarz
	vec3 raw = textureLod(screen_tex, clamp(SCREEN_UV - vec2(off.x, -off.y), vec2(0.002), vec2(0.998)), 0.0).rgb;
	float have = step(0.0004, raw.r + raw.g + raw.b);
	// Knochen: der dunkle Kern in der Mitte jedes Glieds, im Brustkorb als Rippen
	float core = smoothstep(0.80, 0.985, ndv);
	float chest = smoothstep(1.12, 1.2, rest.y) * (1.0 - smoothstep(1.62, 1.7, rest.y));
	float ribs = smoothstep(0.35, 0.8, abs(sin(rest.y * 52.0 + abs(rest.x) * 16.0)));
	float pit = clamp((1.0 - COLOR.r) * 1.5, 0.0, 1.0);
	float bone = mix(core, max(core * 0.25, ribs * smoothstep(0.35, 0.8, ndv)), chest * ribs_on) * (0.10 + 0.32 * seen);
	float through = (1.0 - bone) * (1.0 - rim * (0.05 + 0.32 * seen)) * (1.0 - pit * (0.06 + 0.6 * seen));
	vec3 glass = behind * through * have;
	// Blut: dünne Adern, die langsam nach unten laufen
	float v = abs(vn(vec3(rest.x * 16.0, rest.y * 5.0 + TIME * 0.35, rest.z * 16.0)) * 2.0 - 1.0);
	float vein = (1.0 - smoothstep(0.04, 0.2, v)) * smoothstep(0.35, 0.8, ndv) * blood;
	// Sprünge
	float c1 = abs(vn(rest * 9.0 + 3.0) * 2.0 - 1.0);
	float c2 = abs(vn(rest * 21.0 + 7.0) * 2.0 - 1.0);
	float where = smoothstep(1.0 - cracks * 0.55, 1.05 - cracks * 0.55, vn(rest * 2.6 + 5.0));
	float crack = max(1.0 - smoothstep(0.0, 0.05, c1), 0.6 * (1.0 - smoothstep(0.0, 0.07, c2))) * where * step(0.01, cracks);
	float cloudy = clamp(milk * (0.75 + 0.35 * vn(rest * 5.0)) + milk * rim * 0.3, 0.0, 0.97);
	vec3 body = mix(vec3(0.72, 0.78, 0.8), vec3(0.5, 0.56, 0.58), bone * 2.2);
	body *= mix(1.0, 0.05, smoothstep(0.05, 0.85, pit));
	ALBEDO = mix(body * cloudy, vec3(0.16, 0.004, 0.006), vein * 0.9) + vec3(0.55, 0.62, 0.66) * crack;
	EMISSION = glass * (1.0 - cloudy) * (1.0 - vein * 0.85) * (1.0 - crack * 0.5);
	ROUGHNESS = mix(0.07, 0.38, cloudy);
	SPECULAR = mix(0.12 + 0.5 * seen, 0.6, milk);
	ALPHA = fade * mix(max(1.0 - through, max(cloudy, max(vein * 0.9, crack * 0.6))), 1.0, have);
}
