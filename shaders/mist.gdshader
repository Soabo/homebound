shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;
// Dunst: Atem, Schwaden, Nebelbänke (Christian 24.12.2026: „Das Licht bleibt auf offener Stelle manchmal ganz hell an diversen Punkten …
// Nebel-Sprite“). Die Flecken standen einen halben Meter vor der Uhr-Lampe und wurden dadurch zu grellen Lichtbällen. Hier wird
// Licht gestaucht: nah an einer Lampe wird Dunst nie heller als `lit_max`, im Mondlicht bleibt er wie bisher.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(0.9, 0.93, 0.97, 1.0);
uniform float lit_max = 0.30;
uniform float near_from = 0.1;       // so nah vor dem Auge ist er noch unsichtbar (m) …
uniform float near_to = 0.34;        // … und ab hier voll da
uniform float soft = 0.0;            // weich in Boden und Wände übergehen (m, 0 = aus)
uniform bool keep_scale = false;     // Teilchengröße (scale_amount) beachten
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

void vertex() {
	mat4 w = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float a = INSTANCE_CUSTOM.x;
	w = w * mat4(vec4(cos(a), -sin(a), 0.0, 0.0), vec4(sin(a), cos(a), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	if (keep_scale) {
		w = w * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
				vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	}
	MODELVIEW_MATRIX = VIEW_MATRIX * w;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec4 t = texture(tex, UV) * COLOR * tint;
	ALBEDO = t.rgb;
	float a = t.a * smoothstep(near_from, near_to, length(VERTEX));
	if (soft > 0.0) {
		float d = textureLod(depth_tex, SCREEN_UV, 0.0).r;
		vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
		p.xyz /= p.w;
		a *= clamp((VERTEX.z - p.z) / soft, 0.0, 1.0);
	}
	ALPHA = a;
	ROUGHNESS = 1.0;
}

void light() {
	// Dunst streut in alle Richtungen: kein Winkel, dafür eine Obergrenze je Lampe
	vec3 c = LIGHT_COLOR * ATTENUATION / PI * 0.5;
	float l = max(max(c.r, c.g), c.b);
	DIFFUSE_LIGHT += c / (1.0 + l / lit_max);
}
