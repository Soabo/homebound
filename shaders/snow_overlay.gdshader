shader_type spatial;
render_mode cull_back, blend_mix, depth_draw_never;
// Schnee und Raureif auf Dächern, Felsen, liegenden Stämmen, Autos (als zweiter Durchgang, next_pass, über dem eigentlichen Material).
// Nur nach oben zeigende Flächen; dünne Decken fleckig, volle Decken geschlossen.
// Christian 24.12.2026: „harte Vierecke … bitte weicher“ – vorher Würfelzellen mit harter Kante, jetzt weiches Rauschen und halb
// durchsichtiger Rand. Das Material braucht dafür render_priority < 0 (SnowCover): sonst läge der Schnee vor Nebel und Rauch.
global uniform float snow;
global uniform float frost;
uniform float hold = 1.0;

varying vec3 wn;
varying vec3 wp;

void vertex() {
	// Christian 17.12.: In Sammel-Netzen (MultiMesh) fehlt die Streckung des einzelnen Stamms in MODEL_NORMAL_MATRIX –
	// schlanke Stämme galten dann als „oben“ und waren ganz weiß. Darum die Normale aus MODEL_MATRIX selbst (wie bark.gdshader).
	wn = normalize(transpose(inverse(mat3(MODEL_MATRIX))) * NORMAL);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX += NORMAL * 0.012;
}

// Ganzzahl-Zufall: siehe ground.gdshader (sin-Zufall reißt auf NVIDIA an den Zellgrenzen auf)
// Weiches Rauschen aus der Rauschtabelle (Christian 25.12.2026, Bildrate): derselbe Verlauf wie früher aus acht Zufallszahlen je Bildpunkt,
// jetzt EIN Zugriff. Kein sin-Zufall (NVIDIA!), Tabelle: tools/make_lattice_noise.gd, wiederholt sich nach 64 Zellen.
global uniform sampler3D lattice3 : filter_linear, repeat_enable;
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	return textureLod(lattice3, (i + 0.5 + f * f * (3.0 - 2.0 * f)) / 64.0, 0.0).r;
}

void fragment() {
	vec3 n3 = normalize(wn);
	float fine = vnoise(wp * 23.0);
	float mid = vnoise(wp * 6.5);
	float big = vnoise(wp * 1.7 + 5.0);
	float field = big * 0.42 + mid * 0.38 + fine * 0.20;
	// steilere Stellen halten weniger – die Kante folgt so der Form statt einem Muster
	float cover = clamp(snow * hold * smoothstep(0.30, 0.85, n3.y) * 1.3, 0.0, 1.0);
	float edge = mix(0.88, 0.02, cover);
	float lay = smoothstep(edge - 0.02, edge + 0.20, field) * smoothstep(0.0, 0.12, cover);
	// Reif: ein durchscheinender, feinkörniger Hauch
	float rime = frost * smoothstep(0.05, 0.7, n3.y) * (0.35 + 0.65 * mid) * (0.55 + 0.45 * fine) * 0.42;
	float a = max(lay * 0.97, rime);
	if (a < 0.01) {
		discard;
	}
	float k = lay / max(a, 0.001);
	ALBEDO = mix(vec3(0.78, 0.82, 0.88), vec3(0.88, 0.905, 0.95) * (0.93 + fine * 0.09), clamp(k, 0.0, 1.0));
	ALPHA = a;
	ROUGHNESS = 0.8;
	SPECULAR = 0.35;
}
