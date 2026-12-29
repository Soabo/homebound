// Haut des Suchers (Christian 09.12.: echtes Modell). Grau-beige, ausgemergelt, rötliche Furchen, dunkle Finger.
// Eckpunktfarbe aus tools/bake_body_masks.py (Profil seeker): r = Vertiefung (1 = frei), g = Finger-/Zehenspitzen,
// b = Brust/Bauch, a = Augenspalt (dunkelrotes Fleisch mit vielen kleinen leuchtenden Augen). Muster dreiseitig im Modellraum.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D skin_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float pos_scale = 1.0;          // Netz-Raum → Maßstab der Modelldatei (Skelettraum des Körpers ist ~100fach)
uniform float tile = 3.5;                 // Wiederholungen je Einheit der Modelldatei
uniform float net_contrast = 0.55;
uniform float mottle_scale = 4.0;
uniform vec3 back_tint : source_color = vec3(0.6, 0.57, 0.5);     // Rücken/Außenseiten: grau-beige
uniform vec3 front_tint : source_color = vec3(0.74, 0.69, 0.62);  // Brust/Bauch: etwas heller
uniform vec3 slit_flesh : source_color = vec3(0.2, 0.045, 0.06); // Fleisch im Augenspalt
uniform vec3 eye_color : source_color = vec3(0.55, 0.9, 1.0);   // die vielen kleinen Augen
uniform float eye_glow = 1.2;            // Leuchtkraft (Seeker setzt sie wie früher emission_energy)
uniform float eyes_out = 0.0;            // 0 = alle Augen offen, 1 = alle erloschen (eins nach dem anderen, in zufälliger Reihenfolge)
uniform float eye_scale = 62.0;          // Größe der Augen (größer = kleinere Augen)
uniform vec3 tip_color : source_color = vec3(0.3, 0.2, 0.2);     // Finger-/Zehenspitzen: rötlich-dunkel
uniform vec3 crease_color : source_color = vec3(0.45, 0.3, 0.3); // Furchen: rötlich, dünne Haut
uniform vec3 vein_color : source_color = vec3(0.36, 0.38, 0.52);
uniform float vein_amount = 0.35;        // Adern am Körper
uniform float vein_scale = 9.0;
uniform float cavity_dark = 0.3;
uniform vec3 backlight_color : source_color = vec3(0.4, 0.12, 0.08); // Licht von hinten schimmert rot durch

varying vec3 o_pos;
varying vec3 o_nrm;

void vertex() {
	o_pos = VERTEX * pos_scale;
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

// runde Augen unterschiedlicher Größe: je Zelle ein Auge mit zufälliger Lage und Größe (manche Zellen leer)
float eye_cells(vec3 p) {
	vec3 c = floor(p);
	float best = 0.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) for (int z = -1; z <= 1; z++) {
		vec3 cell = c + vec3(float(x), float(y), float(z));
		float h = hash(cell);
		if (h < 0.35 || hash(cell + 12.7) < eyes_out) continue;
		vec3 ctr = cell + vec3(hash(cell + 1.7), hash(cell + 3.1), hash(cell + 5.3)) * 0.6 + 0.2;
		float r = mix(0.18, 0.42, hash(cell + 9.2));
		best = max(best, smoothstep(r, r * 0.75, distance(p, ctr)));
	}
	return best;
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
	float slit = smoothstep(0.15, 0.6, COLOR.a);
	float dome = 0.0;
	vec3 tint = mix(back_tint, front_tint, front);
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
	// Augenspalt: dunkles Fleisch, darin runde Augen unterschiedlicher Größe
	float eyes = max(eye_cells(o_pos * eye_scale), eye_cells(o_pos * eye_scale * 1.7 + 5.1) * 0.9) * smoothstep(0.4, 0.9, slit);
	skin = mix(skin, slit_flesh * (0.7 + 0.5 * tex), slit);
	skin = mix(skin, eye_color * 0.7, eyes);
	ALBEDO = skin;
	// Aus der Ferne wären die Augen kleiner als ein Bildpunkt: dann glimmt der ganze Spalt
	float away = smoothstep(2.5, 9.0, length(VERTEX));
	EMISSION = eye_color * mix(eyes, slit * 0.55 * (1.0 - eyes_out), away) * eye_glow * (1.0 + away);
	float r = tri(skin_rough, w, tile).g;
	ROUGHNESS = mix(mix(0.4 + 0.3 * r, 0.65, tips), 0.15, slit);   // Spalt nass glänzend
	SPECULAR = 0.55;
	NORMAL_MAP = tri(skin_normal, w, tile).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	BACKLIGHT = backlight_color * (0.1 + 0.25 * dome + 0.4 * tips) * cav;
	RIM = 0.22;
	RIM_TINT = 0.4;
}
