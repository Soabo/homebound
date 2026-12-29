// Getarnte Haut des Zerfleischers (Christian 29.12.2026: „getarnt, und man sieht ihn erst auf ein paar Metern“). Wie bei einem Tintenfisch:
// Jede Hautzelle nimmt die Farbe dessen an, was hinter ihm liegt, aber grob und einen Hauch daneben. Steht er still, geht er im Wald auf;
// bewegt er sich (move), kommen die Zellen nicht nach. camo 1 → 0: Zelle für Zelle kippt zurück in die echte Haut, Krallen und Maul zuerst.
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, fog_disabled, shadows_disabled;

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D skin_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 6.0;
uniform float to_m = 3.0;          // Einheiten der Modelldatei → Meter
uniform float camo = 1.0;
uniform float move = 0.0;
varying vec3 o_pos;
varying vec3 o_nrm;

float h3(ivec3 c) {
	uint h = uint(c.x) * 374761393u + uint(c.y) * 668265263u + uint(c.z) * 2246822519u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = (h ^ (h >> 15u)) * 3266489917u;
	return float((h ^ (h >> 16u)) & 65535u) / 65535.0;
}

// nächste Zelle: x = Abstand zur Grenze, yzw = Zufall der Zelle
vec4 cell(vec3 p) {
	ivec3 b = ivec3(floor(p));
	vec3 f = fract(p);
	float d1 = 9.0; float d2 = 9.0; ivec3 id = b;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		ivec3 o = ivec3(x, y, z);
		vec3 q = vec3(o) + 0.5 + 0.38 * (vec3(h3(b + o), h3(b + o + 71), h3(b + o + 143)) - 0.5) * 2.0 - f;
		float d = dot(q, q);
		if (d < d1) { d2 = d1; d1 = d; id = b + o; } else if (d < d2) { d2 = d; }
	}
	return vec4(sqrt(d2) - sqrt(d1), h3(id + 11), h3(id + 29), h3(id + 53));
}

void vertex() {
	o_pos = VERTEX;
	o_nrm = NORMAL;
}

vec4 tri(sampler2D tex, vec3 w, float sc) {
	vec3 p = o_pos * sc;
	return texture(tex, p.zy) * w.x + texture(tex, p.xz) * w.y + texture(tex, p.xy) * w.z;
}

void fragment() {
	vec4 c = cell(o_pos * to_m * 13.0);
	float dist = max(-VERTEX.z, 1.0);
	float cav = COLOR.r;
	float horn = smoothstep(0.1, 0.4, COLOR.g);
	// Tarnung: Hintergrund, je Zelle ein wenig versetzt
	vec2 off = (c.yz - 0.5) * mix(0.05, 0.16, move) / (dist * 0.35 + 1.0);
	off += NORMAL.xy * vec2(-1.0, 1.0) * mix(0.02, 0.05, move) / (dist * 0.35 + 1.0);
	off.x *= VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
	vec3 behind = textureLod(screen_tex, clamp(SCREEN_UV + off, vec2(0.002), vec2(0.998)), 0.0).rgb;
	// Nadeln, Laub und Gras fehlen im Bildschirmbild (sie werden danach gezeichnet) und wären schwarze Löcher: dort durchscheinen lassen
	float have = step(0.0004, behind.r + behind.g + behind.b);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float form = mix(0.9, 1.0, cav) * mix(0.9 - 0.14 * move, 1.0, smoothstep(0.0, 0.45, ndv));
	float dim = form * (0.95 + 0.05 * c.w) * mix(1.0, 0.86, (1.0 - smoothstep(0.0, 0.08, c.x)) * (0.35 + 0.65 * move));
	behind *= dim;
	// Haut (wie mauler_skin, vereinfacht)
	vec3 w = pow(abs(normalize(o_nrm)), vec3(2.0));
	w /= (w.x + w.y + w.z);
	vec3 tex = tri(skin_color, w, tile).rgb;
	float lum = dot(tex, vec3(0.299, 0.587, 0.114));
	tex = mix(vec3(0.2), mix(tex, vec3(lum), 0.55), 0.65);
	vec3 skin = tex * mix(vec3(0.107, 0.095, 0.089), vec3(0.89, 0.604, 0.393), COLOR.b) * 2.0 * mix(0.28, 1.0, cav);
	skin = mix(skin, mix(vec3(0.004), vec3(0.39, 0.32, 0.2), smoothstep(0.72, 1.0, COLOR.g)) * (0.8 + 0.4 * lum), horn);
	skin = mix(skin, vec3(0.073, 0.003, 0.003) * cav, COLOR.a);
	// welche Zellen schon gekippt sind; Krallen, Hörner und Maul sind die ersten und die letzten
	float k = clamp(camo * 1.5 - 0.25 - max(horn, COLOR.a) * 0.3 * (1.0 - camo), -0.25, 1.25);
	float hid = smoothstep(c.w - 0.13, c.w + 0.13, k);
	ALBEDO = skin * (1.0 - hid);
	EMISSION = behind * hid;
	ROUGHNESS = mix(mix(0.75, 0.25, horn), 0.9, hid);
	SPECULAR = 0.5 * (1.0 - hid) + 0.04 * move;
	ALPHA = mix(1.0, mix(1.0 - dim, 1.0, have), hid);
	NORMAL_MAP = mix(tri(skin_normal, w, tile).rgb, vec3(0.5, 0.5, 1.0), max(horn * 0.85, hid));
}
