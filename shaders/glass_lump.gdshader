shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled, blend_mix;
// Zähes Glas im Ofen: durchsichtig, zum Rand hin dicker und grüner, von innen glühend. hot 0 = kalt, 1 = weich.
uniform float hot = 0.45;
uniform float opacity = 0.1;
varying vec3 opos;

void vertex() {
	opos = VERTEX;
	// weiches Glas sackt und atmet kaum merklich
	VERTEX += NORMAL * sin(TIME * 0.7 + VERTEX.y * 5.0) * 0.004 * smoothstep(0.3, 1.0, hot);
}

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 cold = vec3(0.16, 0.26, 0.2);
	vec3 glow = mix(vec3(0.9, 0.22, 0.04), vec3(1.0, 0.62, 0.22), hot);
	ALBEDO = mix(cold, vec3(0.16, 0.09, 0.045), hot);
	EMISSION = glow * hot * (0.05 + 0.55 * f + 0.02 * sin(opos.y * 9.0 + TIME * 0.4));
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
	ALPHA = clamp(opacity + f * 0.62, 0.0, 0.95);
}
