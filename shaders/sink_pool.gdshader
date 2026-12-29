// Wasser, das sich im Becken sammelt: Ringe um die Stelle, an der der Strahl auftrifft (UV-Mitte = hit).
shader_type spatial;
render_mode blend_mix, cull_back, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.62, 0.74, 0.78, 0.35);
uniform vec2 hit = vec2(0.0, -0.05);   // Meter
uniform float flow = 1.0;
varying vec2 p;

void vertex() {
	p = VERTEX.xz;
}

void fragment() {
	vec2 d = p - hit;
	float r = length(d);
	float amp = flow * exp(-r * 9.0) * smoothstep(0.004, 0.02, r);
	float slope = cos(r * 210.0 - TIME * 26.0) * amp + 0.10 * sin(p.x * 60.0 + TIME * 3.0) * sin(p.y * 52.0 - TIME * 2.3) * (0.3 + flow);
	vec3 n = normalize(vec3(d.x / max(r, 0.001) * slope * 0.5, 1.0, d.y / max(r, 0.001) * slope * 0.5));
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(n, 0.0)).xyz);
	float froth = sin(d.x * 310.0 + TIME * 11.0) * sin(d.y * 270.0 - TIME * 13.0) + sin((d.x + d.y) * 190.0 - TIME * 17.0) * 0.6;
	float foam = flow * smoothstep(0.034, 0.004, r + 0.006 * froth) * (0.75 + 0.2 * froth);
	ALBEDO = mix(tint.rgb, vec3(0.95, 0.98, 1.0), foam * 0.7);
	ALPHA = clamp(tint.a + foam * 0.45 + 0.35 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0), 0.0, 0.9);
	ROUGHNESS = 0.03;
	SPECULAR = 0.7;
}
