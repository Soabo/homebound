shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// Nasse Abdrücke und kleine Lachen auf dem Boden drinnen (HouseUse, Christian 23.12.2026): dunkel, glänzend, trocknen vom Rand her.
// COLOR (je Abdruck): r = Schneereste (1 = frisch), g = Zufall, b = Schmutz, der nach dem Trocknen bleibt, a = nass (0..1).
uniform sampler2D print_tex : filter_linear_mipmap, repeat_disable;   // Tiefenbild wie bei den Schneespuren (r Profil, g Umriss)
uniform bool puddle = false;
uniform float strength = 1.0;
varying vec3 wpos;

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

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float wet = COLOR.a * strength;
	float body;
	if (puddle) {
		float a = atan(UV.y - 0.5, UV.x - 0.5);
		float r = length(UV - 0.5) * 2.0;
		float lobes = vn(vec2(cos(a), sin(a)) * 1.6 + COLOR.g * 40.0) * 0.55 + vn(vec2(cos(a), sin(a)) * 4.0 + COLOR.g * 90.0) * 0.18;
		body = 1.0 - smoothstep(-0.03, 0.03, r - (0.38 + lobes) * mix(0.55, 1.0, wet));
	} else {
		vec4 t = texture(print_tex, UV);
		// frisch läuft es zu einem ganzen Fuß zusammen, beim Trocknen bleibt das Profil
		body = mix(t.r, t.g, smoothstep(0.35, 1.0, wet));
		body *= smoothstep(0.75 - wet * 0.9, 1.05 - wet * 0.9, vn(wpos.xz * 55.0) * 0.5 + body * 0.55);
	}
	float lumps = puddle ? 0.0 : smoothstep(0.60, 0.70, vn(wpos.xz * 210.0 + COLOR.g * 9.0) * 0.62 + vn(wpos.xz * 47.0) * 0.38) * texture(print_tex, UV).b * smoothstep(0.0, 0.5, COLOR.r);
	float film = clamp(body * wet, 0.0, 1.0);
	float dirt = (puddle ? 0.0 : texture(print_tex, UV).r) * COLOR.b * (1.0 - film);
	vec3 col = mix(vec3(0.045, 0.036, 0.028), vec3(0.004), smoothstep(0.0, 0.3, film));
	ALBEDO = mix(col, vec3(0.82, 0.86, 0.92), lumps);
	ALPHA = clamp(max(max(pow(film, 0.7) * 0.78, dirt * 0.5), lumps), 0.0, 1.0);
	ROUGHNESS = mix(mix(0.8, 0.10, film), 0.8, lumps);
	SPECULAR = mix(0.3, 0.5, film);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);   // gespiegelte linke Abdrücke sonst falsch beleuchtet
}
