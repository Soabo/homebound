shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// Fensterscheibe bei Wetter (Christian 23.12.2026): Eisblumen wachsen bei Frost vom Rand herein, Regentropfen laufen herab.
uniform sampler2D frost_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float frost_amount = 0.0;
uniform float rain_amount = 0.0;
uniform float aspect = 1.2;
// Beschlag (Christian 23.12.2026, HouseUse): kocht etwas auf dem Herd, laufen die Scheiben an; Tropfen ziehen klare Bahnen hinein.
uniform float fog_amount = 0.0;
uniform float seed = 0.0;
uniform sampler2D hand_tex : filter_linear_mipmap, repeat_disable;
uniform vec2 ghost = vec2(0.0);          // Der Gläserne: Mitte (UV x), Stärke – dort wachsen keine Eisblumen
uniform vec4 hand = vec4(0.0);          // Mitte (UV), halbe Größe (UV-Höhe), Stärke
// Ganzzahl-Zufall (Christian 24.12.: harte Vierecke/Kreuz im Eis): fract(sin(dot(…))) rechnet auf NVIDIA für dieselbe Gitterecke aus zwei
// Nachbarzellen nicht exakt dasselbe – dann reißt weiches Rauschen an den Zellgrenzen auf. Nie wieder sin-Zufall für Rauschen über Zellen.
float h2(vec2 p) {
	ivec2 c = ivec2(round(p * 16.0));
	uint h = uint(c.x) * 374761393u + uint(c.y) * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = h ^ (h >> 16u);
	return float(h & 65535u) / 65535.0;
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h2(i), h2(i + vec2(1.0, 0.0)), u.x), mix(h2(i + vec2(0.0, 1.0)), h2(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec4 f = texture(frost_tex, UV);
	// je mehr Frost, desto dünnere Stellen werden sichtbar
	float ice = smoothstep(1.0 - frost_amount, 1.25 - frost_amount * 0.6, f.a) * f.a * step(0.01, frost_amount);
	if (ghost.y > 0.01) {
		// Kopf und Schultern, etwas zu lang und schief
		vec2 g = (UV - vec2(ghost.x, 0.0)) * vec2(aspect, 1.0);
		float head = length((g - vec2(0.012, 0.36)) * vec2(1.0, 0.66)) - 0.095;
		float neck = max(abs(g.x + 0.004) - 0.034, abs(g.y - 0.55) - 0.12);
		float body = length((g - vec2(-0.01, 1.02)) * vec2(1.0, 0.78)) - 0.3;
		float d = min(min(head, neck), body) + (vn(UV * 26.0) - 0.5) * 0.035;
		ice *= 1.0 - ghost.y * (1.0 - smoothstep(-0.02, 0.03, d)) * 0.93;
		// ringsum steht der Reif dicht, dadurch liest sich die Form
		float edge = smoothstep(-0.01, 0.05, d) * (1.0 - smoothstep(0.06, 0.34, d));
		ice = max(ice, ghost.y * edge * (0.25 + 0.6 * f.a + 0.35 * vn(UV * 40.0)) * smoothstep(0.2, 0.6, frost_amount));
	}
	float drops = 0.0;
	if (rain_amount > 0.01) {
		vec2 uv = UV * vec2(aspect, 1.0);
		for (int k = 0; k < 2; k++) {
			float s = k == 0 ? 11.0 : 19.0;
			float col = floor(uv.x * s);
			float r = h2(vec2(col, float(k) * 7.0));
			float y = uv.y * 3.0 - TIME * (0.05 + 0.22 * r) * (0.4 + 0.6 * step(0.5, fract(TIME * 0.13 + r * 5.0))) + r * 9.0;
			vec2 c = vec2(fract(uv.x * s) - 0.5 + sin(y * 3.0 + r * 6.0) * 0.18, fract(y) - 0.8);
			float drop = smoothstep(0.17, 0.05, length(c * vec2(1.0, 2.6)));
			float trail = smoothstep(0.09, 0.0, abs(c.x)) * smoothstep(-0.8, 0.0, c.y) * step(c.y, 0.0) * 0.3;
			drops += (drop + trail) * step(r, rain_amount) ;
		}
	}
	float mist = 0.0;
	float beads = 0.0;
	if (fog_amount > 0.01) {
		vec2 p = UV * vec2(aspect, 1.0) + seed * 7.0;
		float n = vn(p * 3.0) * 0.6 + vn(p * 9.0) * 0.4;
		vec2 q = abs(UV - 0.5) * 2.0;
		float rim = max(q.x * q.x, q.y * q.y);
		// unten und am Rahmen ist das Glas am kältesten: dort beginnt es
		mist = smoothstep(0.30, 0.95, fog_amount * 1.35 + (n - 0.5) * 0.45 + UV.y * 0.22 + rim * 0.22 - 0.16);
		// Tropfen, die herabgelaufen sind: schmale klare Bahnen, unten hängt der Tropfen
		for (int k = 0; k < 2; k++) {
			float s = k == 0 ? 7.0 : 12.0;
			float x = UV.x * aspect * s + seed * 3.0;
			float c = floor(x);
			float r = h2(vec2(c, float(k) * 13.0 + floor(seed * 50.0)));
			float from = 0.05 + 0.5 * h2(vec2(c, 5.0 + float(k)));
			float len = clamp((fog_amount - 0.35 - r * 0.35) * 2.2, 0.0, 0.9);
			float slow = fract(TIME * (0.006 + 0.010 * r) + r * 7.0);
			float to = from + len * (0.35 + 0.65 * slow);
			float dx = fract(x) - 0.5 + sin(UV.y * 9.0 + r * 20.0) * 0.10;
			float run = smoothstep(0.09, 0.03, abs(dx)) * smoothstep(from, from + 0.04, UV.y) * step(UV.y, to) * step(0.01, len);
			mist *= 1.0 - run * 0.85;
			beads += smoothstep(0.17, 0.06, length(vec2(dx, (UV.y - to) * s * 0.55))) * step(0.01, len);
		}
		if (hand.w > 0.01) {
			vec2 hv = (UV - hand.xy) / (hand.z * 2.0) * vec2(aspect, 1.0) + 0.5;
			vec2 inside = step(vec2(0.0), hv) * step(hv, vec2(1.0));
			float palm = textureLod(hand_tex, hv, 0.0).a * inside.x * inside.y;
			// unter den Fingern läuft es herunter
			float below = textureLod(hand_tex, vec2(hv.x, 0.62), 0.0).a * step(0.55, hv.y) * step(hv.y, 1.35) * step(0.0, hv.x) * step(hv.x, 1.0) * step(0.72, vn(vec2(hv.x * 24.0, 1.0)));
			mist *= 1.0 - clamp(palm + below * 0.6, 0.0, 1.0) * hand.w * 0.92;
		}
	}
	ALBEDO = mix(mix(vec3(0.75, 0.82, 0.88), vec3(0.78, 0.83, 0.86), step(0.02, mist)), f.rgb, step(0.02, ice));
	ALPHA = clamp(ice * 0.85 + drops * 0.22 + mist * 0.52 + beads * 0.25 * fog_amount, 0.0, 0.92);
	ROUGHNESS = mix(0.05, 0.75, clamp(max(ice, mist) * 2.0, 0.0, 1.0));
	SPECULAR = 0.6;
}
