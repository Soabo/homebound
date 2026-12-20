shader_type canvas_item;
// Wildkamera-Bild (Christian 20.12.2026): Schwarzweiß wie eine Infrarot-Nachtaufnahme – hart, körnig, dunkle Ecken.
uniform float seed = 0.0;
uniform float gain = 1.5;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float g = dot(c, vec3(0.35, 0.5, 0.15));
	g = pow(clamp(g * gain, 0.0, 1.0), 1.25);
	// Blitz: Mitte hell, Rand fällt ab
	vec2 d = UV - vec2(0.5, 0.52);
	g *= clamp(1.25 - dot(d, d) * 2.6, 0.0, 1.0);
	// Korn und Zeilen
	vec2 px = floor(UV * vec2(640.0, 480.0));
	g += (hash(px + seed * 13.0) - 0.5) * 0.11;
	g *= 0.96 + 0.04 * sin(px.y * 3.14159);
	COLOR = vec4(vec3(clamp(g, 0.0, 1.0)) * vec3(0.94, 1.0, 0.95), 1.0);
}
