// Rinde für Baumstämme (Christian 17.12.): dreiseitige Projektion in Weltkoordinaten, aber im Fragment gerechnet.
// Das eingebaute „World Triplanar“ wählte bei gestreckten, verjüngten Stämmen im Sammel-Netz (MultiMesh) die Draufsicht
// für die Seitenflächen – die Rinde lief dann als senkrechte Streifen den ganzen Stamm hinunter.
shader_type spatial;
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_normal = false;
uniform bool has_rough = false;
uniform bool use_vertex_color = true;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 tile = vec2(0.9, 0.9);   // Meter je Bild: x quer, y längs
uniform float normal_strength = 0.8;
uniform float rough_value = 0.95;
uniform int debug_mode = 0;
uniform float fade_end = 0.0;   // Unterholz: am Rand des Umkreises weich einwachsen (0 = aus)
uniform float fade_len = 8.0;

varying vec3 v_wn;

void vertex() {
	if (fade_end > 0.0) {
		VERTEX *= 1.0 - smoothstep(fade_end - fade_len, fade_end, distance(MODEL_MATRIX[3].xz, CAMERA_POSITION_WORLD.xz));
	}
	// Weltnormale mit der richtigen Matrix (gestreckte Stämme: sonst zeigt die Seitenfläche fast nach oben)
	// MODEL_NORMAL_MATRIX enthält im Sammel-Netz die Streckung des einzelnen Stamms nicht – darum selbst rechnen
	v_wn = normalize(transpose(inverse(mat3(MODEL_MATRIX))) * NORMAL);
}

vec4 tri(sampler2D t, vec3 wp, vec3 w) {
	vec4 a = texture(t, vec2(wp.z / tile.x, -wp.y / tile.y));
	vec4 b = texture(t, wp.xz / tile.x);
	vec4 c = texture(t, vec2(wp.x / tile.x, -wp.y / tile.y));
	return a * w.x + b * w.y + c * w.z;
}

void fragment() {
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize(v_wn);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	vec3 w = pow(abs(wn), vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.0001);
	vec3 col = tri(albedo_tex, wp, w).rgb * tint.rgb;
	if (use_vertex_color) {
		col *= COLOR.rgb;
	}
	ALBEDO = col;
	if (debug_mode == 1) { ALBEDO = fract(wp); }
	if (debug_mode == 2) { ALBEDO = w; }
	ROUGHNESS = has_rough ? tri(rough_tex, wp, w).r * rough_value : rough_value;
	if (has_normal) {
		NORMAL_MAP = tri(normal_tex, wp, w).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
}
