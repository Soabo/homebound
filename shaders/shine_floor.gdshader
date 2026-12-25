shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Licht des Scheins am Boden: hellt auf, was dort wirklich liegt (Bild hinter der Fläche), dazu ein Hauch eigener Farbe.
// shape 0 = runder Fleck unter der Säule, 1 = Fenster (Kreuzsprosse, bei Brettern nur Ritzen), 2 = Spalt unter einer Tür.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform vec4 color : source_color = vec4(0.62, 0.75, 1.0, 1.0);
uniform float strength = 0.0;
uniform int shape = 0;
uniform float slits = 0.0;
uniform vec3 c0; uniform vec3 c1; uniform vec3 c2; uniform vec3 c3;   // Ecken (Welt), nur shape 1 und 2
uniform float soft = 0.06;

void vertex() {
	if (shape > 0) {
		vec3 w = mix(mix(c0, c1, UV.x), mix(c3, c2, UV.x), UV.y);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	}
}

float edge(float v, float s) {
	return smoothstep(0.0, s, v) * smoothstep(1.0, 1.0 - s, v);
}

void fragment() {
	float m;
	if (shape == 0) {
		float r = length(UV - vec2(0.5)) * 2.0;
		m = 1.0 - smoothstep(0.42, 1.0, r);
		m *= m;
	} else if (shape == 1) {
		m = edge(UV.x, soft) * edge(UV.y, soft);
		m *= smoothstep(0.012, 0.045, abs(UV.x - 0.5)) * smoothstep(0.012, 0.045, abs(UV.y - 0.5));
		// verbarrikadiert: nur schmale Streifen zwischen den drei Brettern
		float s = max(max(1.0 - smoothstep(0.015, 0.05, abs(UV.y - 0.36)), 1.0 - smoothstep(0.015, 0.05, abs(UV.y - 0.64))), 1.0 - smoothstep(0.02, 0.07, abs(UV.y - 0.96)));
		m = mix(m, edge(UV.x, soft) * s, slits);
	} else {
		m = edge(UV.x, 0.16) * pow(1.0 - UV.y, 1.8);
	}
	vec3 behind = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	ALBEDO = behind * 2.2 * color.rgb + color.rgb * 0.16;
	ALPHA = clamp(strength * m, 0.0, 1.0);
}
