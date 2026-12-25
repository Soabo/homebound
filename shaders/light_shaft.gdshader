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
// Weiches Rauschen aus der Rauschtabelle (Christian 25.12.2026, Bildrate): derselbe Verlauf wie früher aus acht Zufallszahlen je Bildpunkt,
// jetzt EIN Zugriff. Kein sin-Zufall (NVIDIA!), Tabelle: tools/make_lattice_noise.gd, wiederholt sich nach 64 Zellen.
global uniform sampler3D lattice3 : filter_linear, repeat_enable;
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	return textureLod(lattice3, (i + 0.5 + f * f * (3.0 - 2.0 * f)) / 64.0, 0.0).r;
}

void vertex() {
	VERTEX = VERTEX * (1.0 + widen * UV.x) + shaft_dir * shaft_len * UV.x;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float along = smoothstep(0.0, fade_in, UV.x) * pow(1.0 - UV.x, 1.4);
	float across = smoothstep(0.0, 0.38, UV.y) * smoothstep(1.0, 0.62, UV.y);
	float base = strength * along * across;
	if (base < 0.0015) {
		discard;
	}
	// Staub zieht langsam hindurch
	float n = vnoise(wpos * 1.7 + vec3(TIME * 0.05, -TIME * 0.03, TIME * 0.04)) * 0.6 + vnoise(wpos * 5.3 + vec3(0.0, TIME * 0.07, 0.0)) * 0.4;
	float d = length(VERTEX);
	ALBEDO = color.rgb;
	ALPHA = clamp(base * (0.45 + 0.9 * n) * smoothstep(near_fade * 0.3, near_fade * 1.6, d), 0.0, 1.0);
}
