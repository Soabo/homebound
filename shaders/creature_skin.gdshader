// Haut der Kreatur (Christian 08.12.: „besser bemalen“). Blass, feucht, dünnhäutig.
// Eckpunktfarbe aus tools/bake_body_masks.py (Profil creature): r = Vertiefung (1 = frei), g = Finger-/Zehenspitzen,
// b = Brust/Bauch, a = Schädelkuppel. Muster dreiseitig im Modellraum (liegt am Körper).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D skin_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 3.5;                 // Wiederholungen je Einheit der Modelldatei
uniform float net_contrast = 0.55;
uniform float mottle_scale = 4.0;
uniform vec3 back_tint : source_color = vec3(0.5, 0.53, 0.5);    // Rücken/Außenseiten: grau-grünlich
uniform vec3 front_tint : source_color = vec3(0.92, 0.9, 0.85);  // Brust/Bauch: blasser, wärmer
uniform vec3 dome_tint : source_color = vec3(0.98, 0.96, 0.93);  // Schädelkuppel: fast durchscheinend hell
uniform vec3 tip_color : source_color = vec3(0.2, 0.19, 0.19);   // Finger-/Zehenspitzen
uniform vec3 crease_color : source_color = vec3(0.45, 0.3, 0.3); // Furchen: rötlich, dünne Haut
uniform vec3 vein_color : source_color = vec3(0.36, 0.38, 0.52);
uniform float vein_amount = 0.6;         // Adern auf der Kuppel (am Körper ein Drittel davon)
uniform float vein_scale = 9.0;
uniform float cavity_dark = 0.3;
uniform vec3 backlight_color : source_color = vec3(0.55, 0.16, 0.1); // Licht von hinten schimmert rot durch

varying vec3 o_pos;
varying vec3 o_nrm;

void vertex() {
	o_pos = VERTEX;
	o_nrm = NORMAL;
}

vec4 tri(sampler2D tex, vec3 w, float sc) {
	vec3 p = o_pos * sc;
	return texture(tex, p.zy) * w.x + texture(tex, p.xz) * w.y + texture(tex, p.xy) * w.z;
}

// stark verkleinerte Stufe = örtlicher Mittelwert (für den Ausgleich großer Flecken)
vec4 tri_lod(sampler2D tex, vec3 w, float sc, float lod) {
	vec3 p = o_pos * sc;
	return textureLod(tex, p.zy, lod) * w.x + textureLod(tex, p.xz, lod) * w.y + textureLod(tex, p.xy, lod) * w.z;
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// verästelte Adern: schmale Täler zweier Rauschlagen
float veins(vec3 p) {
	float a = 1.0 - abs(vnoise(p) * 2.0 - 1.0);
	float b = 1.0 - abs(vnoise(p * 2.3 + 7.1) * 2.0 - 1.0);
	return smoothstep(0.9, 0.985, a) + smoothstep(0.93, 0.99, b) * 0.5;
}

void fragment() {
	vec3 w = pow(abs(normalize(o_nrm)), vec3(2.0));
	w /= (w.x + w.y + w.z);
	vec3 tex = tri(skin_color, w, tile).rgb;
	// Die Vorlage hat ein grobes dunkles Kreuzmuster: großflächige Helligkeit ausgleichen, nur das feine Netz bleibt
	vec3 low = tri_lod(skin_color, w, tile, 5.5).rgb;
	tex = clamp(tex / max(low, vec3(0.05)) * 0.5, 0.0, 1.0);
	float lum = dot(tex, vec3(0.299, 0.587, 0.114));
	tex = mix(vec3(lum), tex, 0.6);           // weniger bunt
	tex = mix(vec3(0.5), tex, net_contrast);  // Netz weniger grell
	float cav = COLOR.r;
	float tips = smoothstep(0.2, 1.0, COLOR.g);
	float front = COLOR.b;
	float dome = COLOR.a;
	vec3 tint = mix(back_tint, front_tint, front);
	tint = mix(tint, dome_tint, dome);
	vec3 skin = tex * tint * 1.0;
	// leichte, weiche Flecken wie bei dünner Haut (statt gleichförmig)
	skin *= 0.82 + 0.3 * vnoise(o_pos * mottle_scale);
	// Furchen dunkler und rötlich
	skin = mix(skin * crease_color * 1.6, skin, mix(cavity_dark, 1.0, cav));
	// Adern
	float v = veins(o_pos * vein_scale) * vein_amount * mix(0.3, 1.0, dome) * (1.0 - tips);
	skin = mix(skin, skin * vein_color * 1.4, clamp(v, 0.0, 1.0));
	// Finger und Zehen laufen dunkel aus
	skin = mix(skin, tip_color * (0.7 + 0.6 * tex), tips * 0.85);
	ALBEDO = skin;
	float r = tri(skin_rough, w, tile).g;
	ROUGHNESS = mix(0.32 + 0.3 * r, 0.6, tips);   // feucht glänzend, Spitzen matter
	SPECULAR = 0.55;
	NORMAL_MAP = tri(skin_normal, w, tile).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	BACKLIGHT = backlight_color * (0.1 + 0.25 * dome + 0.4 * tips) * cav;
	RIM = 0.22;
	RIM_TINT = 0.4;
}
