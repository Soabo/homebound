shader_type canvas_item;
// Augenblick von früher (MemoryMoment, Christian 29.12.2026): die Welt wird weich und golden, Lichtflecken treiben, der Rand versinkt.
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float cold : hint_range(0.0, 1.0) = 0.0;   // kippt am Ende ins Fahle (ab Phase 4)
uniform float t = 0.0;
uniform float aspect = 1.6;

uint h2(uvec2 v) {
	v = v * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v ^= v >> 16u;
	return v.x + v.y * 1664525u;
}

float rnd(int a, int b) {
	return float(h2(uvec2(uint(a), uint(b))) & 0xffffu) / 65535.0;
}

void fragment() {
	vec3 sharp = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	vec3 soft = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7854;
		soft += textureLod(screen_tex, SCREEN_UV + vec2(cos(a), sin(a) * aspect) * 0.012 * amount, 4.0).rgb;
	}
	soft /= 8.0;
	float l = dot(soft, vec3(0.3, 0.55, 0.15));
	vec3 gold = mix(vec3(0.16, 0.085, 0.035), vec3(0.66, 0.46, 0.24), clamp(l * 1.2 + 0.16, 0.0, 1.0));
	vec3 pale = mix(vec3(0.02, 0.03, 0.04), vec3(0.5, 0.58, 0.6), clamp(l * 0.8 + 0.04, 0.0, 1.0));
	vec3 c = mix(gold, pale, cold);
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	// warmes Licht von schräg oben
	c += vec3(1.0, 0.68, 0.32) * 0.3 * (1.0 - cold) * smoothstep(1.1, 0.0, distance(p, vec2(0.45, -0.55)));
	// treibende Lichtflecken
	for (int i = 0; i < 16; i++) {
		vec2 q = vec2(rnd(i, 1), rnd(i, 2)) - 0.5;
		q.y = fract(q.y + 0.5 - t * (0.006 + 0.012 * rnd(i, 3))) - 0.5;
		q.x += sin(t * 0.3 + float(i)) * 0.02;
		float r = 0.02 + 0.055 * rnd(i, 4);
		float d = distance(p, q * vec2(aspect, 1.0) * 1.1);
		c += vec3(1.0, 0.75, 0.42) * 0.09 * (1.0 - cold) * smoothstep(r, r * 0.8, d) * (0.6 + 0.4 * sin(t * 0.7 + float(i) * 2.1));
	}
	c *= 1.0 - smoothstep(0.35, 1.05, length(p)) * 0.85;
	COLOR = vec4(mix(sharp, c, amount), 1.0);
}
