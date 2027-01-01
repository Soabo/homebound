shader_type spatial;
// Gelände: Waldboden-Textur, auf Wegen Erde/Kies. Die Farbe kommt aus den Eckpunkten (Terrain.ground_color),
// der Alpha-Wert der Eckpunkte sagt, wie viel Weg hier ist (1 = kein Weg, 0 = mitten auf dem Weg).
// Nach Regen (globaler Wert wetness): Boden dunkler und feucht glänzend, auf Wegen bilden sich Pfützen.
// Laub- und Nadelstreu als zweites, grobes Muster.
// Spätherbst (globale Werte snow, frost aus WorldState): Schneedecke auf flachen Stellen – dünn noch fleckig, auf Wegen
// zertreten und grauer –, Raureif am Morgen als weißlicher Hauch mit Glitzern.
global uniform float wetness;
global uniform float snow;
global uniform float frost;
global uniform float ice;           // gefrorene Pfützen auf den Wegen (IceWorld.puddle_at rechnet dasselbe nach)

varying vec3 wnrm;
varying vec2 leaf_v;   // Buchenlaub 0..1, Graben 0..1 (Terrain.leaf_info)
varying vec3 wpos;

// weiches Rauschen (Wert-Rauschen) für Schneeflecken – ohne Pixelkanten
// Ganzzahl-Zufall (Christian 24.12.: harte Vierecke/Kreuz im Eis): fract(sin(dot(…))) rechnet auf NVIDIA für dieselbe Gitterecke aus zwei
// Nachbarzellen nicht exakt dasselbe – dann reißt weiches Rauschen an den Zellgrenzen auf. Nie wieder sin-Zufall für Rauschen über Zellen.
float vhash(vec2 p) {
	ivec2 c = ivec2(round(p * 16.0));
	uint h = uint(c.x) * 374761393u + uint(c.y) * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = h ^ (h >> 16u);
	return float(h & 65535u) / 65535.0;
}
// Weiches Rauschen aus der Rauschtabelle (siehe foliage.gdshader)
global uniform sampler2D lattice2 : filter_linear, repeat_enable;
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	return textureLod(lattice2, (i + 0.5 + f * f * (3.0 - 2.0 * f)) / 256.0, 0.0).r;
}

// Ganzzahl-Zufall für die Pfützenform: rechnet auf Grafikkarte und Prozessor exakt gleich (IceWorld.puddle_at)
float ihash(ivec2 c) {
	uint h = uint(c.x) * 374761393u + uint(c.y) * 668265263u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	h = h ^ (h >> 16u);
	return float(h & 65535u) / 65535.0;
}
float inoise(vec2 p) {
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(ihash(i), ihash(i + ivec2(1, 0)), u.x), mix(ihash(i + ivec2(0, 1)), ihash(i + ivec2(1, 1)), u.x), u.y);
}
float hollow_at(vec2 p) {
	return inoise(p * 0.21) * 0.58 + inoise(p * 0.63 + 17.0) * 0.30 + inoise(p * 2.3 + 5.0) * 0.12;
}

void vertex() {
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	leaf_v = UV2;
}

uniform sampler2D grass_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D path_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D litter_tex : source_color, filter_nearest_mipmap, repeat_enable;
// Foto-Boden (nur klarer Grafikstil, Terrain setzt photo = 1). Sechs Lagen in einem Texturstapel (assets/textures/ground):
// 0 Waldboden (Moos + Fichtennadeln), 1 Boden/Wiese, 2 Fels, 3 Bachbett-Kiesel, 4 Weg (Schotter), 5 Schnee, 6 Buchenlaub.
// Lagen 1–5 sind auf mittlere Helligkeit gebracht und werden wie die alten Texturen mit der Eckpunktfarbe getönt.
uniform float photo = 0.0;
uniform sampler2DArray photo_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray photo_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 layer_meters = vec4(2.6, 3.0, 4.0, 1.6);   // Kachelgröße in m: Waldboden, Boden, Fels, Bachbett
uniform vec2 layer_meters2 = vec2(2.2, 2.5);            // Weg, Schnee
uniform float leaf_meters = 1.15;   // Christians Foto vom 01.01.2027
uniform float floor_gain = 0.85;         // Helligkeit Waldboden gegenüber der alten Textur
uniform float layer_gain = 1.05;         // Helligkeit der übrigen Lagen
uniform vec3 floor_ref = vec3(0.11, 0.12, 0.06);   // Waldboden-Farbe aus Terrain.ground_color
uniform vec3 bed_ref = vec3(0.22, 0.2, 0.16);      // Bachbett-Farbe aus Terrain.ground_color

// Eine Lage ohne sichtbare Kachelwiederholung: zwei Maßstäbe, der zweite gedreht, großes Rauschen mischt.
// Christian 25.12.2026 (Bildrate): Lagen werden nur gelesen, wo man sie sieht. Bewusst texture() in der Verzweigung (nicht textureGrad, das
// verschmierte flach einfallende Flächen): Ungenau kann das nur an der Grenze werden, und dort zählt die Lage unter 1 %.
vec3 layer_col(float i, float meters, vec2 p, float blend) {
	vec3 a = texture(photo_col, vec3(p / meters, i)).rgb;
	if (blend < 0.01) {
		return a;
	}
	vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / (meters * 1.7) + vec2(0.31, 0.77);
	return mix(a, texture(photo_col, vec3(q, i)).rgb, blend * 0.6);
}
vec3 layer_nrm(float i, float meters, vec2 p) {
	return texture(photo_nrm, vec3(p / meters, i)).rgb;
}

void fragment() {
	vec3 grass = texture(grass_tex, UV).rgb;
	vec3 path = texture(path_tex, UV * 1.5).rgb;
	// Rand ausfransen: grobes Rauschen aus dem Alpha-Kanal der Wegtextur
	float noise = texture(path_tex, UV * 0.31).a;
	float big = texture(path_tex, UV * 0.07 + vec2(0.37, 0.11)).a;
	float amount = 1.0 - COLOR.a;
	float m = smoothstep(0.38, 0.62, amount + (noise - 0.5) * 0.55);
	// Streu (Laub, Nadeln, Zweige) fleckig auf dem Waldboden, nicht auf dem Weg
	vec4 litter = texture(litter_tex, UV * 1.3);
	float lm = smoothstep(0.45, 0.75, big) * litter.a * (1.0 - m);
	vec3 ground = mix(grass, litter.rgb * 1.6, lm * 0.7);
	vec3 col = COLOR.rgb * mix(ground, path, m);
	float fw = 0.0;
	float lw = 0.0;      // Anteil Laub
	float leaf_l = 0.0;  // Helligkeit des Blatts an dieser Stelle
	vec3 fnrm = vec3(0.5, 0.5, 1.0);
	float frough = 1.0;
	vec3 snow_tex = vec3(1.0);
	vec3 snow_nrm = vec3(0.5, 0.5, 1.0);
	if (photo > 0.5) {
		vec2 p = wpos.xz;
		float blend = smoothstep(0.3, 0.7, vnoise(p * 0.11));
		vec3 c = COLOR.rgb;
		// Zonen aus der Eckpunktfarbe: Fels (grau, hell), Bachbett, Waldboden, sonst Boden/Wiese
		float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
		float rock = (1.0 - smoothstep(0.03, 0.07, sat)) * smoothstep(0.24, 0.32, (c.r + c.g + c.b) / 3.0);
		float bed = (1.0 - smoothstep(0.02, 0.05, distance(c, bed_ref))) * (1.0 - rock);
		fw = (1.0 - smoothstep(0.025, 0.075, distance(c, floor_ref))) * (1.0 - rock) * (1.0 - bed);
		float meadow = 1.0 - rock - bed - fw;
		vec3 detail = vec3(0.0);
		vec3 n = vec3(0.0);
		vec3 floor_c = vec3(0.0);
		// Christian 25.12.2026 (Bildrate): früher wurden immer alle sechs Lagen doppelt gelesen (bis zu 24 Zugriffe je Bildpunkt)
		if (m < 0.995) {
			if (meadow > 0.004) {
				detail += layer_col(1.0, layer_meters.y, p, blend) * meadow;
				n += layer_nrm(1.0, layer_meters.y, p) * meadow;
			}
			if (rock > 0.004) {
				detail += layer_col(2.0, layer_meters.z, p, blend) * rock;
				n += layer_nrm(2.0, layer_meters.z, p) * rock;
			}
			if (bed > 0.004) {
				detail += layer_col(3.0, layer_meters.w, p, blend) * bed;
				n += layer_nrm(3.0, layer_meters.w, p) * bed;
			}
			if (fw > 0.004) {
				floor_c = layer_col(0.0, layer_meters.x, p, blend);
				n += layer_nrm(0.0, layer_meters.x, p) * fw;
			}
		}
		vec3 path_ph = vec3(0.0);
		vec3 path_n = vec3(0.5, 0.5, 1.0);
		if (m > 0.005) {
			path_ph = layer_col(4.0, layer_meters2.x, p, blend);
			path_n = layer_nrm(4.0, layer_meters2.x, p);
		}
		col = c * mix(detail * layer_gain, path_ph * layer_gain, m);
		// Waldboden: eigenes Foto, nur getönt (Großflecken), wie zuvor
		vec3 tint = clamp(c / floor_ref, vec3(0.6), vec3(1.4));
		col = mix(col, floor_c * tint * floor_gain, fw * (1.0 - m));
		fnrm = mix(n, path_n, m);
		frough = mix(0.97 * meadow + 0.85 * rock + 0.8 * bed + 0.95 * fw, 0.92, m);
		// Buchenlaub: dichter Teppich mit ausgefransten Rändern, einzelne Blätter wehen auf den Weg
		if (leaf_v.x > 0.02) {
			float drift = vnoise(p * 0.55) * 0.55 + vnoise(p * 2.7) * 0.25 + vnoise(p * 11.0) * 0.20;
			lw = smoothstep(0.50, 0.62, leaf_v.x * 1.05 + (drift - 0.5) * 0.75 - m * 0.62) * (1.0 - rock) * (1.0 - bed) * smoothstep(0.5, 0.72, wnrm.y);
			if (lw > 0.004) {
				vec3 leaf_c = layer_col(6.0, leaf_meters, p, blend);
				leaf_l = dot(leaf_c, vec3(0.33));
				leaf_c *= (0.62 + 0.45 * vnoise(p * 0.3 + 3.0)) * mix(1.0, 0.72, leaf_v.y);
				col = mix(col, leaf_c, lw);
				fnrm = mix(fnrm, layer_nrm(6.0, leaf_meters, p), lw);
				frough = mix(frough, 0.78, lw);
			}
		}
		col *= 1.0 - 0.28 * leaf_v.y * (1.0 - lw);   // Grabensohle: feuchte Erde
		fw = 1.0;   // ab hier: Stärke der Normalen (alle Lagen haben welche)
		if (snow > 0.004) {
			snow_tex = layer_col(5.0, layer_meters2.y, p, blend);
			snow_nrm = layer_nrm(5.0, layer_meters2.y, p);
		}
	}
	// Pfützen: in Senken des Wegs (Rauschen), nur wenn nass
	// Pfützen: größer auf dem Weg, bei sehr nassem Boden auch kleine in Senken daneben
	float hollow = noise * 0.6 + big * 0.5;
	float puddle = smoothstep(0.55, 0.64, hollow) * m * smoothstep(0.3, 0.8, wetness);
	float dip = 0.0;
	if (photo > 0.5 && (wetness > 0.25 || ice > 0.2)) {
		// klarer Stil: runde, weiche Pfützen statt der Form aus der alten Pixeltextur (Christian 23.12.)
		dip = hollow_at(wpos.xz) * smoothstep(0.94, 0.985, wnrm.y);   // am Hang steht kein Wasser
		hollow = dip - 0.05;
		puddle = smoothstep(0.55, 0.64, hollow) * smoothstep(0.4, 0.7, amount) * smoothstep(0.3, 0.8, wetness);
	}
	puddle = max(puddle, smoothstep(0.7, 0.76, hollow) * (1.0 - m) * smoothstep(0.7, 1.0, wetness) * 0.8);
	col *= mix(1.0, 0.58, wetness * 0.85);
	// Wasserfläche: dunkel, spiegelt flach einfallend den hellen Himmel (Fresnel)
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 water = col * 0.3 + vec3(0.02, 0.025, 0.03) + vec3(0.32, 0.36, 0.42) * fres * 0.9;
	// Schnee: ab einer Decke von ~0,6 geschlossen, darunter Flecken (große Rauschmuster), nur auf flachem Boden
	float flat_ground = smoothstep(0.55, 0.85, wnrm.y);
	float patches = vnoise(wpos.xz * 0.18) * 0.6 + vnoise(wpos.xz * 0.9) * 0.3 + noise * 0.1;
	patches += (vnoise(wpos.xz * 3.7) - 0.5) * 0.10;   // Rand leicht ausgefranst
	float cover = smoothstep(0.86 - snow * 1.6, 1.14 - snow * 1.6, patches) * flat_ground;
	// Im Laub liegt dünner Schnee nur zwischen und auf einzelnen Blättern (kleine Splitter), nicht als Fläche; im Graben und am Weg bleibt er länger
	if (lw > 0.01) {
		float chips = vnoise(wpos.xz * 9.0) * 0.5 + vnoise(wpos.xz * 27.0) * 0.35 + (0.3 - leaf_l) * 0.5;
		float thin = smoothstep(0.50, 0.62, chips + (patches - 0.5) * 0.9 + snow * 0.9 - 0.30) * flat_ground * smoothstep(0.02, 0.1, snow);
		cover = mix(cover, mix(thin * 0.85, cover, smoothstep(0.3, 0.55, snow)), lw);
	}
	cover *= mix(1.0, 0.7, m * smoothstep(0.3, 1.0, snow));   // Wege: zertreten, Erde schaut durch
	// Milcheis: weiße Ringe, wo das Wasser unter dem Eis weggesackt ist; der Schnee ist hier weggeweht
	float slab = 0.0;
	if (ice > 0.2) {
		slab = smoothstep(0.62, 0.645, dip) * smoothstep(0.55, 0.75, amount) * smoothstep(0.25, 0.6, ice) * (1.0 - smoothstep(0.25, 0.6, wetness));
	}
	cover *= 1.0 - slab * 0.8;
	puddle *= 1.0 - max(cover, slab);
	col = mix(col, water, puddle);
	vec3 snow_col = vec3(0.9, 0.92, 0.96) * (0.92 + litter.a * 0.1) * mix(1.0, 0.82, m) * mix(vec3(1.0), snow_tex / 0.93, photo);
	col = mix(col, snow_col, cover);
	if (slab > 0.001) {
		float deep = smoothstep(0.63, 0.78, dip);
		float rings = smoothstep(0.30, 0.48, abs(fract(dip * 34.0 + (vnoise(wpos.xz * 2.0) - 0.5) * 0.5) - 0.5));
		vec3 pane = mix(vec3(0.50, 0.57, 0.62), vec3(0.14, 0.17, 0.18), clamp(deep * 0.95 + 0.1, 0.0, 0.9));
		pane = mix(pane, vec3(0.80, 0.85, 0.89), rings * 0.55 * (0.4 + 0.6 * vnoise(wpos.xz * 1.1)));
		pane = mix(pane, vec3(0.86, 0.89, 0.94), snow * 0.55 * smoothstep(0.5, 0.75, vnoise(wpos.xz * 1.7 + 4.0)));
		col = mix(col, pane, slab * 0.92);
	}
	// Raureif: weißlicher Hauch auf Gras und Streu (nicht unter Schnee), feines Glitzern
	float rime = frost * (1.0 - cover) * (0.55 + 0.45 * flat_ground) * mix(1.0, 0.5, m);
	vec3 rimed = col * 0.55 + vec3(0.36, 0.38, 0.42) * (0.8 + noise * 0.4);
	col = mix(col, rimed, rime * 0.55 * (0.5 + 0.5 * step(0.45, noise)));
	// Glitzern: winzige Körnchen (vorher ganze 11-cm-Quadrate – Christian 24.12.: helle Vierecke im Schnee), nur aus der Nähe
	vec2 gp = wpos.xz * 26.0;
	vec2 gc = floor(gp);
	vec2 gm = gc + 0.25 + 0.5 * vec2(vhash(gc + 3.0), vhash(gc + 11.0));
	float glint = step(0.93, vhash(gc)) * (1.0 - smoothstep(0.06, 0.24, distance(gp, gm))) * (1.0 - smoothstep(5.0, 11.0, distance(wpos, CAMERA_POSITION_WORLD)));
	ALBEDO = col;
	if (photo > 0.5) {
		NORMAL_MAP = mix(fnrm, snow_nrm, cover);
		NORMAL_MAP_DEPTH = (1.0 - max(puddle, slab * 0.92)) * mix(1.1, 0.8, cover);
	}
	float base_rough = mix(1.0, frough, fw);
	ROUGHNESS = mix(mix(mix(base_rough, 0.6, wetness), 0.04, puddle), 0.75, max(cover, rime) * 0.7);
	ROUGHNESS = mix(ROUGHNESS, 0.16, slab * 0.9);
	SPECULAR = mix(0.5, 0.9, max(max(puddle, slab), wetness * 0.3)) + glint * max(cover, rime) * 0.5;
	METALLIC = 0.0;
}
