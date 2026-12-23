shader_type spatial;
render_mode cull_back;
// Schneepolster auf den Fichtenästen (Christian 23.12.2026). Liegt knapp über den Ast-Karten (Forest._fir_card_mesh) und bewegt sich
// genau wie sie (gleiche Windformel wie foliage.gdshader – dort geändert = hier ändern!).
// Jeder Ast hat seine eigene Schwelle (COLOR.r + Baum): Mit sinkender Last (snow_load) wird ein Ast nach dem anderen kahl.

global uniform float wind_strength;
global uniform vec2 wind_dir;
global uniform float wind_time;
global uniform float wetness;
global uniform float snow_load;

uniform sampler2D pad_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float sway = 0.22;
uniform float rigid = 0.55;
uniform float flutter = 0.025;
uniform float view = 42.0;        // ab hier (m) schmelzen die Polster weich aus dem Bild

varying float keep;
varying vec3 wpos;

float gust(vec2 p) {
	float a = sin(dot(p, wind_dir) * 0.045 - wind_time * 0.6);
	float b = sin(dot(p, vec2(-wind_dir.y, wind_dir.x)) * 0.021 + wind_time * 0.17);
	return clamp(0.5 + 0.38 * a + 0.22 * b, 0.0, 1.0);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = mix(clamp(VERTEX.y, 0.0, 1.6), 1.0, rigid);
	float s = wind_strength * (0.3 + gust(origin.xz) * 1.1);
	float phase = dot(origin.xz, vec2(0.37, 0.71));
	vec2 side = vec2(-wind_dir.y, wind_dir.x);
	vec2 bend = wind_dir * s * (0.55 + 0.45 * sin(wind_time * 1.6 + phase)) + side * s * 0.25 * sin(wind_time * 2.3 + phase * 1.7);
	vec3 off = vec3(bend.x, 0.0, bend.y) * sway * h;
	off += vec3(sin(wind_time * 9.0 + wp.x * 3.1), 0.0, cos(wind_time * 8.0 + wp.z * 2.7)) * flutter * s * h;
	off.y -= length(bend) * sway * h * 0.15;
	float need = fract(COLOR.r * 7.31 + fract(sin(dot(origin, vec3(12.98, 41.23, 78.71))) * 4375.85));
	keep = smoothstep(need - 0.04, need + 0.14, snow_load * 1.12);
	keep *= 1.0 - smoothstep(view - 12.0, view, distance(origin, CAMERA_POSITION_WORLD));
	if (keep <= 0.001) {
		VERTEX = vec3(0.0);   // ganz weg: keine Fläche zu zeichnen
	} else {
		VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
		VERTEX.y -= (1.0 - keep) * 0.05;
	}
	// gestreckte Astebenen: Normale selbst rechnen (steht in MODEL_NORMAL_MATRIX nicht drin)
	vec3 wn = normalize(transpose(inverse(mat3(MODEL_MATRIX))) * NORMAL);
	wpos = wp;
	NORMAL = normalize(inverse(MODEL_NORMAL_MATRIX) * wn);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 t = texture(pad_tex, UV);
	vec2 px = fwidth(UV) * vec2(textureSize(pad_tex, 0));
	ALPHA = clamp(t.a * (1.0 + 0.3 * max(log2(max(max(px.x, px.y), 0.001)), 0.0)), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = mix(0.98, 0.4, keep);
	float crumbs = hash(floor(wpos.xz * 60.0) + floor(wpos.y * 60.0));
	ALBEDO = t.rgb * vec3(0.90, 0.92, 0.96) * (0.97 + 0.05 * crumbs) * mix(1.0, 0.85, wetness);
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	BACKLIGHT = vec3(0.10, 0.12, 0.16);
}
