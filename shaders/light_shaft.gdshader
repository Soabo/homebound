shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Lichtbahn (Christian 23.12.2026): mehrere hauchdünne Scheiben, die sich zu einem weichen Lichtkegel addieren.
// UV.x = 0 an der Quelle … 1 am Ende, UV.y = quer. Die Bahn wird aus der Quelle heraus in Richtung shaft_dir (lokal) gezogen.
uniform vec3 shaft_dir = vec3(0.0, -1.0, 0.0);
uniform float shaft_len = 3.0;
uniform vec4 color : source_color = vec4(1.0, 0.9, 0.7, 1.0);
uniform float strength = 0.0;
uniform float near_fade = 0.7;      // so nah vor der Kamera blendet sie weg (m)
uniform float widen = 0.12;         // wird zum Ende hin etwas breiter
uniform float fade_in = 0.06;        // Anteil, über den sie an der Quelle einblendet (Wald: weich aus der Krone)
varying vec3 wpos;

// Ganzzahl-Zufall (Christian 24.12.: harte Vierecke/Kreuz im Eis): fract(sin(dot(…))) rechnet auf NVIDIA für dieselbe Gitterecke aus zwei
// Nachbarzellen nicht exakt dasselbe – dann reißt weiches Rauschen an den Zellgrenzen auf. Nie wieder sin-Zufall für Rauschen über Zellen.
float hash3(vec3 p) {
	ivec3 c = ivec3(round(p * 16.0));
	uint h = uint(c.x) * 374761393u + uint(c.y) * 668265263u + uint(c.z) * 2246822519u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = (h ^ (h >> 15u)) * 3266489917u;
	h = h ^ (h >> 16u);
	return float(h & 65535u) / 65535.0;
}
float vnoise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	VERTEX = VERTEX * (1.0 + widen * UV.x) + shaft_dir * shaft_len * UV.x;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float along = smoothstep(0.0, fade_in, UV.x) * pow(1.0 - UV.x, 1.4);
	float across = smoothstep(0.0, 0.22, UV.y) * smoothstep(1.0, 0.78, UV.y);
	// Staub zieht langsam hindurch
	float n = vnoise(wpos * 1.7 + vec3(TIME * 0.05, -TIME * 0.03, TIME * 0.04)) * 0.6 + vnoise(wpos * 5.3 + vec3(0.0, TIME * 0.07, 0.0)) * 0.4;
	float d = length(VERTEX);
	ALBEDO = color.rgb;
	ALPHA = clamp(strength * along * across * (0.45 + 0.9 * n) * smoothstep(near_fade * 0.3, near_fade * 1.6, d), 0.0, 1.0);
}
