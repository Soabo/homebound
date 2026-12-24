shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque;
// Bach und Seen: fließt (Bach) bzw. kräuselt sich im Wind (Seen), spiegelt den Himmel (je flacher der Blick,
// desto mehr), glitzert in der Sonne, Schaum an den Ufern des Bachs, Ringe von Regentropfen.
global uniform float wind_strength;
global uniform vec2 wind_dir;
global uniform float wind_time;
global uniform float wetness;
global uniform float snow;
global uniform float ice;           // Eis 0..1 (WorldState.ice)

uniform sampler2D water_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(0.65, 0.78, 0.72, 0.85);
uniform float flow = 0.0;          // Fließgeschwindigkeit (0 = See)
uniform float rain = 0.0;          // Regen 0..1 (Ringe)
// Eis (Christian 23.12.2026): UV2.x = Abstand vom Rand der Wasserfläche (m), UV2.y = so weit reicht das Eis bei ice = 1 (0 = friert nie).
// Löcher (IceWorld): wo jemand hineinwatet oder Wasser holt, bricht das Eis in Schollen und friert langsam wieder zu.
uniform vec4 holes[24];             // x, z, Radius, offen 0..1
uniform int hole_count = 0;

varying vec3 wpos;
varying vec2 shore;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore = UV2;
}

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

// Schollenmuster: xy = Mitte der Zelle, z = Abstand zur Nachbarzelle (0 = Riss)
vec3 floes(vec2 p) {
	vec2 i = floor(p);
	float d1 = 9.0;
	float d2 = 9.0;
	vec2 c = p;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 q = i + vec2(float(x), float(y));
			vec2 s = q + 0.5 + (vec2(h2(q), h2(q + 19.7)) - 0.5) * 0.85;
			float d = distance(p, s);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				c = s;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec3(c, d2 - d1);
}

void fragment() {
	vec3 flat_n = NORMAL;
	vec2 uv = UV;
	vec2 drift = flow > 0.0 ? vec2(0.0, -wind_time * flow) : wind_dir * wind_time * 0.02 * (0.3 + wind_strength);
	vec4 a = texture(water_tex, uv + drift);
	vec4 b = texture(water_tex, uv * 1.7 + drift * 1.4 + vec2(0.31, 0.17));
	float l = dot(a.rgb + b.rgb, vec3(0.33)) * 0.5;
	// Wellen-Normale aus der Helligkeit der beiden Schichten
	vec2 dn = vec2(a.r - b.g, a.g - b.r) * (0.35 + wind_strength * 0.4 + flow * 2.0);
	// Regentropfen: kleine Ringe, die aufgehen
	if (rain > 0.01) {
		vec2 cell = floor(uv * 6.0);
		vec2 f = fract(uv * 6.0) - 0.5 - (vec2(h2(cell), h2(cell + 7.0)) - 0.5) * 0.6;
		float t = fract(wind_time * 0.9 + h2(cell + 3.0));
		float ring = smoothstep(0.04, 0.0, abs(length(f) - t * 0.45)) * (1.0 - t);
		dn += f * ring * 2.0 * rain;
	}
	NORMAL = normalize(NORMAL + (TANGENT * dn.x + BINORMAL * dn.y) * 0.6);
	// Schaum am Bachufer (Farbe der Eckpunkte: Alpha = Nähe zum Ufer)
	float foam = flow > 0.0 ? smoothstep(0.55, 1.0, COLOR.a + (l - 0.5) * 0.6) : 0.0;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(color.rgb * (0.55 + l * 0.6), vec3(0.85, 0.9, 0.9), foam * 0.7);
	ALPHA = clamp(color.a * 0.85 + fres * 0.25 + foam * 0.3, 0.0, 1.0);
	ROUGHNESS = mix(0.06, 0.35, foam);
	METALLIC = 0.0;
	SPECULAR = 0.9;
	if (ice > 0.01 && shore.y > 0.0) {
		vec2 p = wpos.xz;
		float n = vn(p * 0.4) * 0.6 + vn(p * 1.7) * 0.3 + vn(p * 6.0) * 0.1;
		float grown = shore.y * ice * (0.45 + 1.1 * n) - shore.x;      // > 0: hier liegt Eis (m vom offenen Rand)
		if (grown > -0.12) {
			vec3 f = floes(p * 2.7);
			vec2 mid = f.xy / 2.7;
			float open = 0.0;
			float near_hole = 0.0;
			for (int i = 0; i < hole_count; i++) {
				float d = distance(mid, holes[i].xy);
				float r = holes[i].z * holes[i].w;
				open = max(open, step(d, r));
				near_hole = max(near_hole, (1.0 - smoothstep(r, r + 0.9, distance(p, holes[i].xy))) * holes[i].w);
			}
			// im Loch schwimmen einzelne kleinere Schollen
			float floating = step(0.62, h2(floor(f.xy * 31.0))) * step(0.16, f.z);
			float sheet = smoothstep(0.0, 0.03, grown) * mix(1.0, floating, open);
			float thick = clamp(grown / max(shore.y * 0.45, 0.25), 0.0, 1.0) * mix(1.0, 0.35, open);
			// klares dunkles Eis am offenen Rand, zum Ufer hin weiß und dicker; Luftblasen, lange Risse, Schneeanflug
			vec3 clear_ice = ALBEDO * 0.55 + vec3(0.05, 0.07, 0.08);
			vec3 white_ice = vec3(0.60, 0.69, 0.75) * (0.88 + 0.2 * n);
			float frosty = smoothstep(0.15, 0.95, thick * 0.62 + (vn(p * 0.75 + 21.0) - 0.45) * 0.75 + (vn(p * 2.3 + 11.0) - 0.45) * 0.45);
			vec3 ic = mix(clear_ice, white_ice, frosty);
			float bubbles = smoothstep(0.78, 0.9, vn(p * 19.0)) * smoothstep(0.5, 0.75, vn(p * 1.3 + 5.0));
			vec3 big = floes(p * 0.42 + (vec2(vn(p * 1.1), vn(p * 1.1 + 40.0)) - 0.5) * 0.5);
			float crack = (1.0 - smoothstep(0.004, 0.022, big.z)) * 0.7 * step(0.25, thick);
			crack = max(crack, (1.0 - smoothstep(0.0, 0.05, f.z)) * near_hole * (1.0 - open));
			ic = mix(ic, vec3(0.80, 0.87, 0.91), clamp(crack + bubbles * 0.45, 0.0, 0.85));
			float lip = 1.0 - smoothstep(0.0, 0.07, abs(grown - 0.035));
			ic = mix(ic, vec3(0.78, 0.85, 0.89), lip * 0.6 * (1.0 - open));
			float dust = snow * smoothstep(0.58, 0.74, vn(p * 0.55 + 3.0) * 0.6 + n * 0.35 + thick * 0.18 + snow * 0.14) * (1.0 - open) * (1.0 - near_hole * 0.8);
			ic = mix(ic, vec3(0.86, 0.89, 0.94), dust);
			ALBEDO = mix(ALBEDO, ic, sheet);
			ALPHA = mix(ALPHA, clamp(0.72 + thick * 0.27 + dust, 0.0, 1.0), sheet);
			ROUGHNESS = mix(ROUGHNESS, mix(mix(0.07, 0.38, frosty), 0.9, dust), sheet);
			SPECULAR = mix(SPECULAR, mix(0.8, 0.3, dust), sheet);
			vec3 rough_n = normalize(flat_n + (TANGENT * (vn(p * 3.1) - 0.5) + BINORMAL * (vn(p * 3.1 + 9.0) - 0.5)) * 0.10);
			NORMAL = normalize(mix(NORMAL, rough_n, sheet));
		}
	}
}
