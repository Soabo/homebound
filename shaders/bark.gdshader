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

uniform float plates = 0.0;    // senkrechte Borkenplatten (Fichte), dunkle Furchen dazwischen
uniform float moss = 0.0;      // Moos und Flechten auf der Nordseite
uniform float lichen = 0.0;    // helle Krustenflechten (Buche: weißlich-graue Flecken, Christians Fotos 01.01.2027)
uniform float foot_moss = 0.0; // Moosfuß: unten am Stamm grün, auf einer Seite höher hinauf
uniform sampler2D moss_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // Christians Foto: hängendes Moos
uniform float snow_side = 0.0; // angewehter Schnee auf der Wetterseite
global uniform float snow;
global uniform float wetness;
// Rauschtabelle: siehe foliage.gdshader
global uniform sampler3D lattice3 : filter_linear, repeat_enable;
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	return textureLod(lattice3, (i + 0.5 + f * f * (3.0 - 2.0 * f)) / 64.0, 0.0).r;
}

varying vec3 v_wn;
varying float v_up;            // Höhe über dem Stammfuß (m)

void vertex() {
	if (fade_end > 0.0) {
		VERTEX *= 1.0 - smoothstep(fade_end - fade_len, fade_end, distance(MODEL_MATRIX[3].xz, CAMERA_POSITION_WORLD.xz));
	}
	v_up = (VERTEX.y + 0.5) * length(MODEL_MATRIX[1].xyz) - 0.3 + 100.0 * step(MODEL_MATRIX[1].y, 0.9 * length(MODEL_MATRIX[1].xyz));
	// Weltnormale mit der richtigen Matrix (gestreckte Stämme: sonst zeigt die Seitenfläche fast nach oben)
	// MODEL_NORMAL_MATRIX enthält im Sammel-Netz die Streckung des einzelnen Stamms nicht – darum selbst rechnen
	v_wn = normalize(transpose(inverse(mat3(MODEL_MATRIX))) * NORMAL);
}

vec4 tri(sampler2D t, vec3 wp, vec3 w) {
	// nur Seiten lesen, die man sieht (am Stamm meist eine statt drei)
	vec4 s = vec4(0.0);
	if (w.x > 0.01) { s += texture(t, vec2(wp.z / tile.x, -wp.y / tile.y)) * w.x; }
	if (w.y > 0.01) { s += texture(t, wp.xz / tile.x) * w.y; }
	if (w.z > 0.01) { s += texture(t, vec2(wp.x / tile.x, -wp.y / tile.y)) * w.z; }
	return s / max(dot(w, step(vec3(0.01), w)), 0.001);
}

vec3 tri_at(sampler2D t, vec3 q, vec3 w) {
	vec3 s = vec3(0.0);
	if (w.x > 0.01) { s += texture(t, vec2(q.z, -q.y)).rgb * w.x; }
	if (w.y > 0.01) { s += texture(t, q.xz).rgb * w.y; }
	if (w.z > 0.01) { s += texture(t, vec2(q.x, -q.y)).rgb * w.z; }
	return s / max(dot(w, step(vec3(0.01), w)), 0.001);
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
	// Christian 25.12.: Fichtenrinde sah aus wie Kies – jetzt mit Borkenplatten, Moos und Schnee
	float seen = 1.0 - smoothstep(25.0, 60.0, -VERTEX.z);   // Feines nur aus der Nähe
	if (plates > 0.0) {
		float warp = vnoise(wp * vec3(2.3, 1.1, 2.3)) * 1.6;
		float p1 = abs(vnoise(wp * vec3(13.0, 2.1, 13.0) + warp) * 2.0 - 1.0);
		float p2 = abs(vnoise(wp * vec3(27.0, 6.5, 27.0) + 9.0) * 2.0 - 1.0);
		float furrow = smoothstep(0.0, 0.30, p1) * mix(1.0, smoothstep(0.0, 0.22, p2), 0.55);
		col *= mix(1.0, mix(0.42, 1.12, furrow), plates * mix(0.35, 1.0, seen));
	}
	if (moss > 0.0) {
		float mn = vnoise(wp * vec3(3.1, 1.2, 3.1)) * 0.6 + vnoise(wp * 17.0) * 0.4;
		float mo = smoothstep(0.52, 0.74, mn + (-wn.z) * 0.17 + wn.y * 0.3) * moss;
		col = mix(col, vec3(0.075, 0.105, 0.032) * (0.6 + 0.9 * mn), mo * 0.8);
	}
	if (lichen > 0.0) {
		float la = vnoise(wp * vec3(2.1, 1.3, 2.1)) * 0.5 + vnoise(wp * vec3(7.0, 5.0, 7.0)) * 0.3 + vnoise(wp * 23.0) * 0.2;
		float spots = smoothstep(0.66, 0.74, vnoise(wp * 15.0 + 7.0)) * seen;
		float li = max(smoothstep(0.50, 0.60, la), spots * 0.8) * lichen;
		col = mix(col, vec3(0.50, 0.52, 0.48) * (0.75 + 0.5 * vnoise(wp * 31.0)), li * 0.62);
	}
	float moss_cover = 0.0;
	if (foot_moss > 0.0 && v_up < 4.0) {
		float fn = vnoise(wp * vec3(5.0, 3.0, 5.0)) * 0.6 + vnoise(wp * 19.0) * 0.4;
		float side = dot(wn.xz, normalize(vec2(-0.5, -0.85)));
		vec3 mt = tri_at(moss_tex, wp / 0.62, w);
		float tuft = clamp(dot(mt, vec3(4.5, 5.5, 1.0)), 0.0, 1.0);
		float fm = smoothstep(0.0, 0.42, (0.62 + 0.38 * side) * (0.2 + 1.3 * fn) + 0.10 - v_up * 0.62 + (tuft - 0.5) * 0.35) * foot_moss;
		col = mix(col, mt * (0.75 + 0.5 * fn), fm);
		moss_cover = fm;
	}
	col *= mix(1.0, 0.66, wetness * 0.8);
	if (snow_side > 0.0 && snow > 0.15) {
		// vom Westwind angeklebt: Streifen auf einer Seite, dicker nach Schneefall
		float sn = vnoise(wp * vec3(4.0, 1.6, 4.0)) * 0.55 + vnoise(wp * vec3(23.0, 9.0, 23.0)) * 0.45;
		float side = dot(wn, normalize(vec3(-0.85, 0.25, 0.45)));
		col = mix(col, vec3(0.84, 0.87, 0.92), smoothstep(0.0, 0.16, side * 0.62 + sn * 0.55 + snow * 0.32 - 0.92) * snow_side);
	}
	ALBEDO = col;
	if (debug_mode == 1) { ALBEDO = fract(wp); }
	if (debug_mode == 2) { ALBEDO = w; }
	ROUGHNESS = has_rough ? tri(rough_tex, wp, w).r * rough_value : rough_value;
	if (has_normal) {
		NORMAL_MAP = tri(normal_tex, wp, w).rgb;
		NORMAL_MAP_DEPTH = normal_strength * (1.0 - 0.7 * moss_cover);
	}
}
