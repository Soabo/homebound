shader_type spatial;
render_mode cull_disabled;
// Pflanzen im Wind: Gras, Farn, Büsche, Laubkronen und Nadel-Etagen wiegen sich.
// Wind kommt aus den globalen Werten (Wind-Knoten, scripts/world/wind.gd):
//   wind_strength 0..1, wind_dir (Richtung), wind_time (Uhr des Windes),
//   rustle = Ort + Stärke eines Raschelns (etwas bewegt sich im Gebüsch), wetness = nass vom Regen.
// Die Böen laufen als Wellen über den Wald – dieselbe Formel rechnet Wind.gust_at() für den Klang.

global uniform float wind_strength;
global uniform vec2 wind_dir;
global uniform float wind_time;
global uniform vec4 rustle;
global uniform float wetness;
// Spätherbst: Schnee bleibt oben auf Nadeln/Kronen liegen (snow_hold), niedrige Pflanzen versinken darin (snow_bury),
// Raureif überzieht alles mit einem weißen Hauch.
global uniform float snow;
global uniform float frost;
uniform float snow_hold = 0.8;
uniform float snow_bury = 0.0;

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool use_alpha = true;
uniform float alpha_cut = 0.5;
uniform bool triplanar = false;
uniform float tex_scale = 1.0;
// Ausschlag in Metern bei vollem Wind, ab welcher Höhe (lokal) voll, wie starr (1 = ganzes Teil bewegt sich gleich)
uniform float sway = 0.12;
uniform float height_ref = 1.0;
uniform float rigid = 0.0;
uniform float flutter = 0.03;

varying vec3 wpos;
varying vec3 wnrm;

float gust(vec2 p) {
	float a = sin(dot(p, wind_dir) * 0.045 - wind_time * 0.6);
	float b = sin(dot(p, vec2(-wind_dir.y, wind_dir.x)) * 0.021 + wind_time * 0.17);
	return clamp(0.5 + 0.38 * a + 0.22 * b, 0.0, 1.0);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = mix(clamp(VERTEX.y / height_ref, 0.0, 1.6), 1.0, rigid);
	float g = gust(origin.xz);
	float s = wind_strength * (0.3 + g * 1.1);
	float phase = dot(origin.xz, vec2(0.37, 0.71));
	vec2 side = vec2(-wind_dir.y, wind_dir.x);
	vec2 bend = wind_dir * s * (0.55 + 0.45 * sin(wind_time * 1.6 + phase));
	bend += side * s * 0.25 * sin(wind_time * 2.3 + phase * 1.7);
	// Rascheln: in der Nähe zittert und wackelt alles heftig
	float rd = distance(origin.xz, rustle.xz);
	float r = rustle.w * (1.0 - smoothstep(0.6, 3.2, rd)) * step(abs(origin.y - rustle.y), 6.0);
	bend += vec2(sin(wind_time * 21.0 + phase * 5.0), cos(wind_time * 17.0 + phase * 3.0)) * r * 0.5;
	vec3 off = vec3(bend.x, 0.0, bend.y) * sway * h;
	off += vec3(sin(wind_time * 9.0 + wp.x * 3.1), 0.0, cos(wind_time * 8.0 + wp.z * 2.7)) * flutter * (s + r) * h;
	off.y -= length(bend) * sway * h * 0.15;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
	VERTEX.y *= 1.0 - snow * snow_bury;
	wpos = wp;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Weiches Wertrauschen (statt Würfelzellen – die gaben blockige Schneeflecken, Christian 09.12.)
float hash3(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void fragment() {
	vec4 tex;
	if (triplanar) {
		vec3 n = abs(wnrm);
		n /= (n.x + n.y + n.z);
		vec3 p = wpos * tex_scale;
		tex = texture(albedo_tex, p.zy) * n.x + texture(albedo_tex, p.xz) * n.y + texture(albedo_tex, p.xy) * n.z;
	} else {
		tex = texture(albedo_tex, UV * tex_scale);
	}
	vec3 col = tex.rgb * COLOR.rgb * tint.rgb * mix(1.0, 0.78 + 0.22 * snow, wetness);
	float n = vnoise(wpos * 3.1) * 0.6 + vnoise(wpos * 9.0) * 0.4;
	float patches = vnoise(wpos * 0.9 + vec3(7.3, 1.1, 3.7));
	float up = wnrm.y * (FRONT_FACING ? 1.0 : -1.0);
	// Schnee nur auf nach oben gewandten Stellen, in weichen, teils angetauten Flecken; Blattstruktur scheint durch
	float cap = snow * snow_hold * smoothstep(0.2, 0.75, up * 0.85 + (n - 0.5) * 0.55);
	cap *= smoothstep(0.25, 0.6, patches + snow * 0.25);
	float lum = dot(tex.rgb, vec3(0.33));
	vec3 snow_col = vec3(0.82, 0.85, 0.9) * (0.82 + 0.25 * lum) * (0.92 + 0.08 * n);
	col = mix(col, snow_col, clamp(cap, 0.0, 0.85));
	col = mix(col, vec3(0.72, 0.76, 0.82), frost * 0.3 * (0.4 + 0.6 * n));
	ALBEDO = col;
	if (use_alpha) {
		// ferne Verkleinerungen verlieren Deckung (feine Farnfiedern, Halme lösten sich auf) → Alpha mit der Stufe anheben
		vec2 px = fwidth(UV * tex_scale) * vec2(textureSize(albedo_tex, 0));
		ALPHA = clamp(tex.a * (1.0 + 0.32 * max(log2(max(max(px.x, px.y), 0.001)), 0.0)), 0.0, 1.0);
		ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	}
	ROUGHNESS = mix(1.0, 0.5, wetness);
	SPECULAR = mix(0.25, 0.5, wetness);
}
