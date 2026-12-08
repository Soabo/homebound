// Haut des Zerfleischers (Christian 08.12.: Augen, Hörner, Bauch sichtbar machen).
// Eckpunktfarbe aus tools/bake_body_masks.py: r = Vertiefung (1 = frei), g = Dünne (Horn/Kralle/Zahn, 1 = Spitze),
// b = Bauch, a = Maulinneres. Muster dreiseitig im Modellraum (liegt am Körper).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D skin_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skin_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile = 6.0;              // Wiederholungen je Einheit der Modelldatei
uniform float desaturate = 0.55;       // weniger fleckig/bunt
uniform float contrast = 0.65;
uniform vec3 back_tint : source_color = vec3(0.36, 0.34, 0.33);
uniform vec3 belly_tint : source_color = vec3(0.95, 0.8, 0.66);
uniform vec3 horn_dark : source_color = vec3(0.045, 0.04, 0.036);
uniform vec3 horn_tip : source_color = vec3(0.66, 0.6, 0.48);
uniform vec3 gum : source_color = vec3(0.3, 0.035, 0.04);
uniform float cavity_dark = 0.28;      // Helligkeit in tiefen Furchen
uniform float rim_amount = 0.16;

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

void fragment() {
	vec3 w = pow(abs(normalize(o_nrm)), vec3(2.0));
	w /= (w.x + w.y + w.z);
	vec3 tex = tri(skin_color, w, tile).rgb;
	float lum = dot(tex, vec3(0.299, 0.587, 0.114));
	tex = mix(tex, vec3(lum), desaturate);
	tex = mix(vec3(0.2), tex, contrast);   // Fugen weniger grell
	float cav = COLOR.r;
	float horn = smoothstep(0.1, 0.4, COLOR.g);
	float tip = smoothstep(0.72, 1.0, COLOR.g);
	float mouth = COLOR.a;
	vec3 skin = tex * mix(back_tint, belly_tint, COLOR.b) * 2.0;
	skin *= mix(cavity_dark, 1.0, cav);
	// Horn: dunkel, glatt, zur Spitze heller wie alter Knochen
	vec3 hornc = mix(horn_dark, horn_tip, tip) * (0.8 + 0.4 * lum) * mix(0.55, 1.0, cav);
	vec3 alb = mix(skin, hornc, horn);
	alb = mix(alb, gum * mix(0.35, 1.0, cav), mouth);
	ALBEDO = alb;
	float r = tri(skin_rough, w, tile).g;
	ROUGHNESS = mix(mix(0.55 + 0.4 * r, 0.22, horn), 0.18, mouth);
	SPECULAR = mix(0.45, 0.6, horn);
	vec3 n = tri(skin_normal, w, tile).rgb;
	NORMAL_MAP = mix(n, vec3(0.5, 0.5, 1.0), horn * 0.85);
	NORMAL_MAP_DEPTH = 1.1;
	RIM = rim_amount;
	RIM_TINT = 0.5;
}
