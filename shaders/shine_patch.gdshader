shader_type spatial;
render_mode depth_draw_never, cull_back;
// Wo der Schein stand, liegt kein Schnee mehr: kreisrunder Fleck Waldboden, am Rand ein nasser Saum. Ohne Schnee unsichtbar.
global uniform float snow;
uniform sampler2DArray photo_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray photo_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float fade = 1.0;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	vec3 col = texture(photo_col, vec3(wpos.xz / 2.6, 0.0)).rgb;
	float wet = smoothstep(0.55, 0.95, r);
	ALBEDO = col * mix(1.0, 0.6, wet);
	NORMAL_MAP = texture(photo_nrm, vec3(wpos.xz / 2.6, 0.0)).rgb;
	ROUGHNESS = mix(0.95, 0.45, wet);
	// bewusst ein sauberer Kreis – nur 6 cm weicher Rand
	ALPHA = (1.0 - smoothstep(0.93, 1.0, r)) * smoothstep(0.12, 0.3, snow) * fade;
}
