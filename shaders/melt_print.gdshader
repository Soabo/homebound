shader_type spatial;
render_mode depth_draw_never, cull_back;
// Heiße Fußspur (Der Gläserne, 25.12.2026): der Schnee ist bis auf den Boden geschmolzen. melt 1 = tief und nass, 0 = kaum noch eine Mulde.
global uniform float snow;
uniform sampler2D print_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2DArray photo_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float melt = 1.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = texture(print_tex, UV).a;
	// geschmolzen: der Umriss läuft weich nach außen
	float wide = textureLod(print_tex, UV, 3.0).a;
	float m = smoothstep(0.12, 0.5, mix(d, max(d, wide), melt));
	vec3 col = texture(photo_col, vec3(wpos.xz / 2.6, 0.0)).rgb * 0.3;
	vec3 slush = vec3(0.42, 0.47, 0.52);
	ALBEDO = mix(slush, col, smoothstep(0.35, 0.85, melt));
	ROUGHNESS = mix(0.6, 0.25, melt);
	ALPHA = m * smoothstep(0.1, 0.25, snow) * mix(0.4, 1.0, melt);
}
