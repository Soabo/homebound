// Einfarbiger, leicht fleckiger Lack für Modelle ohne brauchbare Farbtextur (Christians Segway: fast schwarz).
// Reifen = Teile unten an den Seiten (Datei-Einheiten, Modellraum) bleiben schwarz.
shader_type spatial;

uniform vec3 body : source_color = vec3(0.5);
uniform float tire_x = 0.4;   // |x| ab hier = Rad
uniform float tire_y = -0.3;  // y bis hier = Rad
varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

float h(vec3 p) { return fract(sin(dot(floor(p), vec3(12.9898, 78.233, 37.719))) * 43758.5453); }

void fragment() {
	float tire = step(tire_x, abs(lpos.x)) * step(lpos.y, tire_y);
	float n = h(lpos * 40.0) * 0.06 - 0.03;
	vec3 col = mix(body + n, vec3(0.025), tire);
	ALBEDO = col;
	ROUGHNESS = mix(0.45, 0.9, tire);
	METALLIC = mix(0.25, 0.0, tire);
}
