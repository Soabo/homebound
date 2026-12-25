shader_type canvas_item;
// Retro-Bildfilter: grobe Pixel, begrenzte Farbstufen mit Bayer-Dithering,
// Vignette und Filmkorn. Liegt als Vollbild-Ebene über der 3D-Welt, unter dem HUD.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float pixel_size = 3.0;
uniform float color_levels = 56.0;
uniform float dither_strength = 0.45;
uniform float vignette_strength = 0.3;
uniform float grain_strength = 0.018;
uniform float enabled = 1.0;
// 1 = Retro (grobe Pixel + Farbstufen), 0 = klarer Stil: nur Vignette und feines Korn
uniform float pixelate = 1.0;
// Blick der Kreatur ins Hirn (0 = nichts, 1 = volle Stärke): Wabern, Doppelbilder, Farbsäume, Rot und Dunkel
uniform float mind = 0.0;
// Farbabstimmung je Tageszeit (DayNightEnvironment): Farbe multiplizieren, Schatten anheben, Sättigung, Kontrast
uniform vec3 grade_tint = vec3(1.0);
uniform vec3 grade_lift = vec3(0.0);
uniform float grade_sat = 1.0;
uniform float grade_contrast = 1.0;
// Getrennte Farbtöne für dunkle und helle Bildteile (ColorMood: Tageszeit, drinnen, Orte)
uniform vec3 tone_shadow = vec3(1.0);
uniform vec3 tone_light = vec3(1.0);
// Dichte Atmosphäre (Christian 18.12.), alle drei kosten nur ein paar Rechenschritte je Bildpunkt:
// dark_grain = langsam wanderndes Korn in dunklen Bildteilen, edge_fear = Rand unscharf + farblos bei Angst,
// drain = dem ganzen Bild geht die Farbe aus (ein Wesen ist in der Nähe)
uniform float dark_grain = 0.0;
uniform float edge_fear = 0.0;
uniform float drain = 0.0;
// Gegenlicht: Sonne im Bild → weicher Schein, ein paar Linsenflecken (flare = 0 aus, flare_uv = Ort der Sonne im Bild)
uniform float flare = 0.0;
uniform float flare_ghosts = 0.35;
uniform vec2 flare_uv = vec2(0.5, 0.2);
uniform vec3 flare_color = vec3(1.0, 0.86, 0.66);

const float BAYER[16] = float[16](
	0.0, 8.0, 2.0, 10.0,
	12.0, 4.0, 14.0, 6.0,
	3.0, 11.0, 1.0, 9.0,
	15.0, 7.0, 13.0, 5.0
);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// Ganzzahl-Zufall (Christian 24.12.: harte Vierecke/Kreuz im Eis): fract(sin(dot(…))) rechnet auf NVIDIA für dieselbe Gitterecke aus zwei
// Nachbarzellen nicht exakt dasselbe – dann reißt weiches Rauschen an den Zellgrenzen auf. Nie wieder sin-Zufall für Rauschen über Zellen.
float ihash(vec2 p) {
	ivec2 c = ivec2(round(p * 16.0));
	uint h = uint(c.x) * 374761393u + uint(c.y) * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = h ^ (h >> 16u);
	return float(h & 65535u) / 65535.0;
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(ihash(i), ihash(i + vec2(1.0, 0.0)), f.x), mix(ihash(i + vec2(0.0, 1.0)), ihash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 cell = floor(FRAGCOORD.xy / (pixelate > 0.5 ? pixel_size : 1.0));
	if (enabled > 0.5 && pixelate > 0.5) {
		vec2 px = SCREEN_PIXEL_SIZE * pixel_size;
		uv = (floor(SCREEN_UV / px) + 0.5) * px;
	}
	vec3 c;
	if (mind > 0.001) {
		float m = mind * mind;
		// Wabern: das Bild schwimmt in Wellen
		vec2 w = vec2(sin(SCREEN_UV.y * 18.0 + TIME * 6.0), cos(SCREEN_UV.x * 14.0 + TIME * 4.7)) * 0.012 * m;
		w += vec2(sin(TIME * 23.0), cos(TIME * 19.0)) * 0.004 * m * step(0.8, fract(TIME * 0.9));
		vec2 u = uv + w;
		// Farbsäume und ein nachziehendes Doppelbild
		float ca = 0.012 * m + 0.002 * smoothstep(0.0, 0.15, mind);   // Grundsaum blendet mit ein (sprang sonst bei kleinstem Rest voll an)
		vec2 dir = normalize(SCREEN_UV - 0.5 + vec2(0.0001));
		c.r = textureLod(screen_tex, u + dir * ca, 0.0).r;
		c.g = textureLod(screen_tex, u, 0.0).g;
		c.b = textureLod(screen_tex, u - dir * ca, 0.0).b;
		vec3 ghost = textureLod(screen_tex, u + vec2(sin(TIME * 2.3), cos(TIME * 1.7)) * 0.03 * m, 0.0).rgb;
		c = mix(c, ghost, 0.35 * m);
	} else {
		c = textureLod(screen_tex, uv, 0.0).rgb;
	}
	// Sehen am Rand: nur die Bildmitte bleibt scharf
	float edge_w = 0.0;
	if (edge_fear > 0.01) {
		vec2 ev = (SCREEN_UV - 0.5) * vec2(1.0, 0.8);
		edge_w = smoothstep(0.2, 0.62, length(ev)) * edge_fear;
		vec2 r = vec2(0.0045, 0.0045 * (SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x)) * edge_w;
		vec3 b = textureLod(screen_tex, uv + r, 0.0).rgb + textureLod(screen_tex, uv - r, 0.0).rgb
			+ textureLod(screen_tex, uv + vec2(r.x, -r.y) * 1.7, 0.0).rgb + textureLod(screen_tex, uv + vec2(-r.x, r.y) * 1.7, 0.0).rgb;
		c = mix(c, b * 0.25, clamp(edge_w * 1.6, 0.0, 1.0));
	}
	// Farbabstimmung wie bei einem Film
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(lum), c, grade_sat);
	// Kontrast über die Helligkeit mit weichem Fuß (Christian 25.12.): Die gerade Rechnung schnitt nachts Rot und Grün ganz ab –
	// übrig blieb knalliges Blau, und alles Dunkle lief zu.
	float l0 = clamp(dot(c, vec3(0.299, 0.587, 0.114)), 0.0001, 1.0);
	float l1 = l0 < 0.5 ? 0.5 * pow(l0 * 2.0, grade_contrast) : 1.0 - 0.5 * pow(2.0 - l0 * 2.0, grade_contrast);
	c *= l1 / l0;
	c = c * grade_tint + grade_lift * (1.0 - clamp(lum * 2.0, 0.0, 1.0));
	float tl = clamp(dot(c, vec3(0.299, 0.587, 0.114)), 0.0, 1.0);
	vec3 tone = mix(vec3(1.0), tone_shadow, 1.0 - smoothstep(0.05, 0.5, tl)) * mix(vec3(1.0), tone_light, smoothstep(0.25, 0.8, tl));
	c *= tone / max(dot(tone, vec3(0.299, 0.587, 0.114)), 0.001);   // nur Farbton, gleiche Helligkeit
	c = max(c, vec3(0.0));
	// Farbe entziehen: Rand bei Angst, das ganze Bild bei einem Wesen in der Nähe (leicht kalt)
	float takeaway = clamp(edge_w * 0.75 + drain, 0.0, 0.92);
	if (takeaway > 0.001) {
		float l2 = dot(c, vec3(0.299, 0.587, 0.114));
		c = mix(c, vec3(l2) * mix(vec3(1.0), vec3(0.93, 0.98, 1.05), drain), takeaway);
	}
	// Die Dunkelheit arbeitet: wo es fast schwarz ist, wandern langsam Flecken – wie das Rauschen der eigenen Augen
	if (dark_grain > 0.001) {
		float l3 = dot(c, vec3(0.299, 0.587, 0.114));
		float dm = smoothstep(0.11, 0.0, l3) * dark_grain;
		if (dm > 0.001) {
			// 18.12. abends (Christian: „zu dominant, sieht nicht gut aus“): kein feines Muster mehr, nur noch wenige große,
			// sehr schwache Wolken, die langsam ziehen
			vec2 q = FRAGCOORD.xy * (7.0 * SCREEN_PIXEL_SIZE.y);
			float n1 = vnoise(q * 0.6 + vec2(TIME * 0.05, -TIME * 0.03));
			float n2 = vnoise(q * 1.3 - vec2(TIME * 0.07, TIME * 0.045));
			float blob = smoothstep(0.42, 0.95, n1 * 0.6 + n2 * 0.4);
			c += vec3(0.9, 0.92, 1.0) * dm * blob * 0.014;
		}
	}
	if (flare > 0.003) {
		float asp = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
		vec2 fd = (SCREEN_UV - flare_uv) * vec2(asp, 1.0);
		float fl = length(fd);
		// Schein um die Sonne + flacher Streifen
		float glow = exp(-fl * fl * 26.0) * 0.55 + exp(-fl * 5.5) * 0.16;
		glow += exp(-abs(fd.y) * 60.0) * exp(-abs(fd.x) * 2.6) * 0.12;
		// Linsenflecken auf der Linie durch die Bildmitte
		vec2 axis = vec2(0.5) - flare_uv;
		float gh = 0.0;
		vec2 g1 = (SCREEN_UV - (flare_uv + axis * 0.55)) * vec2(asp, 1.0);
		vec2 g2 = (SCREEN_UV - (flare_uv + axis * 1.35)) * vec2(asp, 1.0);
		vec2 g3 = (SCREEN_UV - (flare_uv + axis * 1.9)) * vec2(asp, 1.0);
		gh += smoothstep(0.035, 0.028, length(g1)) * 0.09;
		gh += smoothstep(0.075, 0.06, length(g2)) * 0.05;
		gh += smoothstep(0.02, 0.012, length(g3)) * 0.12;
		c += flare_color * flare * glow + vec3(0.7, 0.9, 1.0) * flare * flare_ghosts * gh;
		// Gegenlicht nimmt etwas Kontrast
		c = mix(c, c * 0.92 + flare_color * 0.05, flare * 0.5);
	}
	if (enabled > 0.5) {
		int bi = int(mod(cell.x, 4.0)) + int(mod(cell.y, 4.0)) * 4;
		if (pixelate > 0.5) {
			float d = (BAYER[bi] / 16.0 - 0.5) * dither_strength;
			c = floor(c * color_levels + d + 0.5) / color_levels;
		}
		vec2 v = SCREEN_UV - 0.5;
		c *= 1.0 - dot(v, v) * vignette_strength * 1.6;
		float g = hash(cell + vec2(floor(TIME * 18.0) * 3.7, 0.0)) - 0.5;
		c += g * grain_strength * (pixelate > 0.5 ? 1.0 : 0.7);
	}
	if (mind > 0.001) {
		float m = mind;
		vec2 v2 = SCREEN_UV - 0.5;
		float edge = clamp(dot(v2, v2) * 3.2, 0.0, 1.0);
		// Rand wird dunkel und blutrot, das Bild pulsiert
		float pulse = 0.5 + 0.5 * sin(TIME * (5.0 + m * 6.0));
		c = mix(c, c * vec3(1.15, 0.35, 0.35), m * 0.55);
		c *= 1.0 - edge * m * (0.6 + 0.3 * pulse);
		// Rauschen und kurze Aussetzer
		float n = hash(floor(FRAGCOORD.xy / 2.0) + vec2(TIME * 61.0, TIME * 17.0));
		c += (n - 0.5) * 0.25 * m;
		c *= 1.0 - step(0.97, fract(TIME * 1.3 + n * 0.02)) * m * 0.7;
	}
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
