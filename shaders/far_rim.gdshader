shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
// Gestalten draußen in der Belagerungsnacht (Christian 28.12.2026, dunkler 01.01.2027: „man soll nur erkennen, dass da jemand ist“):
// Die ganze Figur wird fast schwarz zugedeckt – auch wenn die Lampe sie trifft –, am Umriss bleibt ein Hauch Mondlicht.
uniform vec3 tint = vec3(0.34, 0.42, 0.55);
uniform float strength = 0.05;
uniform float dark : hint_range(0.0, 1.0) = 0.93;

void fragment() {
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.6);
	ALBEDO = tint * strength * rim;
	ALPHA = dark;
}
