shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// Hauch von Mondlicht am Umriss (Christian 28.12.2026): Wesen draußen in der Belagerungsnacht heben sich gerade so vom Dunkel ab.
uniform vec3 tint = vec3(0.34, 0.42, 0.55);
uniform float strength = 0.05;
uniform float base = 0.12;   // Anteil auf der ganzen Fläche, sonst nur Kante

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.2);
	ALBEDO = tint * strength * (base + rim * (1.0 - base));
}
