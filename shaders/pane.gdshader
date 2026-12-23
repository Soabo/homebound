shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
// Fensterscheibe bei Wetter (Christian 23.12.2026): Eisblumen wachsen bei Frost vom Rand herein, Regentropfen laufen herab.
uniform sampler2D frost_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float frost_amount = 0.0;
uniform float rain_amount = 0.0;
uniform float aspect = 1.2;
float h2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec4 f = texture(frost_tex, UV);
	// je mehr Frost, desto dünnere Stellen werden sichtbar
	float ice = smoothstep(1.0 - frost_amount, 1.25 - frost_amount * 0.6, f.a) * f.a * step(0.01, frost_amount);
	float drops = 0.0;
	if (rain_amount > 0.01) {
		vec2 uv = UV * vec2(aspect, 1.0);
		for (int k = 0; k < 2; k++) {
			float s = k == 0 ? 11.0 : 19.0;
			float col = floor(uv.x * s);
			float r = h2(vec2(col, float(k) * 7.0));
			float y = uv.y * 3.0 - TIME * (0.05 + 0.22 * r) * (0.4 + 0.6 * step(0.5, fract(TIME * 0.13 + r * 5.0))) + r * 9.0;
			vec2 c = vec2(fract(uv.x * s) - 0.5 + sin(y * 3.0 + r * 6.0) * 0.18, fract(y) - 0.8);
			float drop = smoothstep(0.17, 0.05, length(c * vec2(1.0, 2.6)));
			float trail = smoothstep(0.09, 0.0, abs(c.x)) * smoothstep(-0.8, 0.0, c.y) * step(c.y, 0.0) * 0.3;
			drops += (drop + trail) * step(r, rain_amount) ;
		}
	}
	ALBEDO = mix(vec3(0.75, 0.82, 0.88), f.rgb, step(0.02, ice));
	ALPHA = clamp(ice * 0.85 + drops * 0.22, 0.0, 0.92);
	ROUGHNESS = mix(0.05, 0.75, clamp(ice * 2.0, 0.0, 1.0));
	SPECULAR = 0.6;
}
