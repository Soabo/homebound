// Wasserstrahl aus dem Hahn (Christian 29.12.2026): glatt oben, unten unruhig und in Fäden, mit laufenden Glanzlichtern.
shader_type spatial;
render_mode blend_mix, cull_back, shadows_disabled, depth_draw_never;

uniform vec4 tint : source_color = vec4(0.78, 0.88, 0.94, 0.42);
uniform float flow = 1.0;
varying float down;

float wave(vec2 p) {
	return sin(p.x * 3.0 + p.y * 34.0) * 0.5 + sin(p.x * 5.0 - p.y * 57.0 + 1.7) * 0.3 + sin(p.x * 2.0 + p.y * 91.0) * 0.2;
}

void vertex() {
	down = 1.0 - UV.y;   // 1 = am Hahn
	float a = atan(VERTEX.z, VERTEX.x);
	float w = wave(vec2(a, VERTEX.y + TIME * 1.9));
	float loose = smoothstep(0.75, 0.0, down);
	VERTEX.xz *= (1.0 + w * mix(0.05, 0.3, loose)) * mix(0.35, 1.0, flow);
	VERTEX.x += sin(TIME * 7.0 + VERTEX.y * 20.0) * 0.0012 * loose;
}

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float streak = smoothstep(0.35, 0.95, wave(vec2(UV.x * 12.0, UV.y * 0.35 - TIME * 1.9)) * 0.5 + 0.5);
	ALBEDO = mix(tint.rgb, vec3(1.0), streak * 0.5);
	ALPHA = clamp(tint.a * (0.35 + 0.9 * fres) + streak * 0.28, 0.0, 0.85) * smoothstep(0.0, 0.15, flow);
	ROUGHNESS = 0.04;
	SPECULAR = 0.8;
}
