shader_type spatial;
render_mode diffuse_burley;
// Haut der Hände (HandRig) mit allem, was daran hängen bleibt (HandGrime, Christian 23.12.2026: „dreckige Hände etc.“).
// masks: r Schmutz (gleichmäßig verteilt: Schwelle = Anteil der Haut), g Blutspritzer, b Falten und Nagelränder, a Tropfen/Flecken.
// COLOR.r: Stellen, die in der Kälte rot werden (Fingerkuppen, Knöchel).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D masks : filter_linear_mipmap_anisotropic;
uniform vec3 tint = vec3(0.86, 0.82, 0.80);
uniform float dirt = 0.0;
uniform float soot = 0.0;
uniform float blood = 0.0;
uniform float blood_dry = 0.0;   // 0 frisch … 1 eingetrocknet
uniform float slime = 0.0;       // Gewebe des Organismus
uniform float wet = 0.0;
uniform float cold = 0.0;

float cover(float amount, float m, float soft) {   // Anteil amount der Haut bedeckt
	return smoothstep(1.0 - amount - soft, 1.0 - amount + soft, m) * smoothstep(0.0, 0.06, amount);
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb * tint;
	vec4 m = texture(masks, UV);
	float rough = 0.62;
	float spec = 0.35;
	// Kälte: blasse Haut, rote Kuppen und Knöchel
	col = mix(col, col * vec3(0.97, 0.95, 1.0), cold * 0.6);
	col = mix(col, col * vec3(1.12, 0.66, 0.64), cold * COLOR.r * 0.8);
	// Erde: dünner Schleier, darüber Flecken; in Falten und an den Nagelrändern sitzt sie zuerst und am längsten
	float line = m.b * smoothstep(0.0, 0.22, dirt);
	float patch_ = cover(dirt * 0.80, m.r * 0.8 + m.a * 0.2, 0.26);
	float d = clamp(max(patch_ * mix(0.30, 0.95, smoothstep(0.1, 0.8, m.a)) * mix(0.5, 0.95, dirt), line * 0.9) + dirt * 0.20, 0.0, 0.94);
	col = mix(col, mix(vec3(0.036, 0.020, 0.010), vec3(0.085, 0.048, 0.024), m.a), d);
	rough = mix(rough, 0.92, d);
	// Ruß: weich verwischt, fast schwarz
	float s = clamp(cover(soot * 0.8, 1.0 - m.g * 0.6 - m.a * 0.4, 0.28) * 0.72 + m.b * smoothstep(0.0, 0.3, soot) * 0.5, 0.0, 0.88);
	col = mix(col, vec3(0.018, 0.017, 0.017), s);
	rough = mix(rough, 0.85, s);
	// Gewebe: zäh, violett schimmernd
	float g = cover(slime * 0.45, m.r * 0.45 + m.g * 0.35 + m.a * 0.2, 0.07);
	col = mix(col, mix(vec3(0.012, 0.007, 0.014), vec3(0.050, 0.026, 0.058), m.a), g * mix(0.65, 0.95, m.a));
	rough = mix(rough, 0.16, g);
	spec = mix(spec, 0.7, g);
	// Blut: frisch rot und glänzend, trocken braun und matt, zuletzt nur noch in den Falten
	// satte Stellen, daneben dünn verschmiert
	float core = cover(blood * 0.34, m.g * 0.85 + m.a * 0.15, 0.05);
	float smear = cover(blood * 0.75, m.g * 0.7 + m.a * 0.3, 0.22) * mix(0.15, 0.55, m.a);
	float b = clamp(max(max(core, smear), m.b * smoothstep(0.05, 0.3, blood) * 0.75), 0.0, 1.0);
	col = mix(col, mix(vec3(0.085, 0.0025, 0.002), vec3(0.030, 0.0065, 0.004), blood_dry), b * 0.9);
	rough = mix(rough, mix(0.24, 0.8, blood_dry), core);
	// Nässe: dunkler, glänzend, Tropfen
	col *= mix(1.0, 0.80, wet);
	float beads = smoothstep(0.80, 0.90, m.a) * smoothstep(0.25, 0.8, wet);
	rough = mix(rough, 0.30, wet * 0.85);
	rough = mix(rough, 0.05, beads);
	spec = mix(spec, 0.6, wet);
	ALBEDO = col;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0 + d * 0.5;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
