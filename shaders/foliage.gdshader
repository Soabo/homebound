shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// Pflanzen im Wind: Gras, Farn, Büsche, Laubkronen und Nadel-Etagen wiegen sich.
// Wind kommt aus den globalen Werten (Wind-Knoten, scripts/world/wind.gd):
//   wind_strength 0..1, wind_dir (Richtung), wind_time (Uhr des Windes),
//   rustle = Ort + Stärke eines Raschelns (etwas bewegt sich im Gebüsch), wetness = nass vom Regen.
// Die Böen laufen als Wellen über den Wald – dieselbe Formel rechnet Wind.gust_at() für den Klang.

global uniform float wind_strength;
global uniform vec2 wind_dir;
global uniform float wind_time;
global uniform vec4 rustle;
global uniform float wetness;
// Spätherbst: Schnee bleibt oben auf Nadeln/Kronen liegen (snow_hold), niedrige Pflanzen versinken darin (snow_bury),
// Raureif überzieht alles mit einem weißen Hauch.
global uniform float snow;
global uniform float frost;
global uniform float snow_load;       // Schneelast auf Fichten (Wind): schüttelt der Wind sie ab, werden auch die Nadeln dunkler
uniform float load_share = 0.0;
// Karten-Pflanzen (Farn, Gras, Laub, Heidelbeere): Schnee in kleinen Häubchen oben auf den Blättern statt einer grauen Fläche
uniform float dabs = 0.0;
uniform float dabs_height = 0.0;     // 1 = „oben“ aus der Höhe am Modell statt aus dem Bild (Büsche, Keimlinge)
uniform float pad_view = 42.0;       // bis hierher (m) tragen echte Polster (SnowPads) den Schnee, erst dahinter die Nadeln selbst
uniform float snow_hold = 0.8;
uniform float snow_bury = 0.0;

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool use_alpha = true;
uniform float sky_normal = 0.35;       // so weit neigt sich die Beleuchtung der Karten nach oben
uniform float glow_through = 0.45;     // Durchscheinen im Gegenlicht (0 = aus)
uniform float alpha_cut = 0.5;
uniform float mip_gain = 0.32;         // so viel Deckung bekommen ferne Verkleinerungen dazu (feines Gezweig: wenig, sonst wird die Krone eine Kugel)
uniform bool triplanar = false;
uniform float tex_scale = 1.0;
// Ausschlag in Metern bei vollem Wind, ab welcher Höhe (lokal) voll, wie starr (1 = ganzes Teil bewegt sich gleich)
uniform float sway = 0.12;
uniform float height_ref = 1.0;
uniform float rigid = 0.0;
uniform float flutter = 0.03;
// Unterholz (Undergrowth): am Rand des Umkreises wächst/schrumpft jede Pflanze weich (0 = aus)
uniform float fade_end = 0.0;
uniform float fade_len = 8.0;

varying vec3 wpos;
varying vec3 wnrm;
varying float hgt;

float gust(vec2 p) {
	float a = sin(dot(p, wind_dir) * 0.045 - wind_time * 0.6);
	float b = sin(dot(p, vec2(-wind_dir.y, wind_dir.x)) * 0.021 + wind_time * 0.17);
	return clamp(0.5 + 0.38 * a + 0.22 * b, 0.0, 1.0);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = mix(clamp(VERTEX.y / height_ref, 0.0, 1.6), 1.0, rigid);
	float g = gust(origin.xz);
	float s = wind_strength * (0.3 + g * 1.1);
	float phase = dot(origin.xz, vec2(0.37, 0.71));
	vec2 side = vec2(-wind_dir.y, wind_dir.x);
	vec2 bend = wind_dir * s * (0.55 + 0.45 * sin(wind_time * 1.6 + phase));
	bend += side * s * 0.25 * sin(wind_time * 2.3 + phase * 1.7);
	// Rascheln: in der Nähe zittert und wackelt alles heftig
	float rd = distance(origin.xz, rustle.xz);
	float r = rustle.w * (1.0 - smoothstep(0.6, 3.2, rd)) * step(abs(origin.y - rustle.y), 6.0);
	bend += vec2(sin(wind_time * 21.0 + phase * 5.0), cos(wind_time * 17.0 + phase * 3.0)) * r * 0.5;
	vec3 off = vec3(bend.x, 0.0, bend.y) * sway * h;
	off += vec3(sin(wind_time * 9.0 + wp.x * 3.1), 0.0, cos(wind_time * 8.0 + wp.z * 2.7)) * flutter * (s + r) * h;
	off.y -= length(bend) * sway * h * 0.15;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * off;
	VERTEX.y *= 1.0 - snow * snow_bury;
	if (fade_end > 0.0) {
		VERTEX *= 1.0 - smoothstep(fade_end - fade_len, fade_end, distance(origin.xz, CAMERA_POSITION_WORLD.xz));
	}
	hgt = clamp(VERTEX.y / max(height_ref, 0.01), 0.0, 1.0);
	wpos = wp;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

// Weiches Wertrauschen (statt Würfelzellen – die gaben blockige Schneeflecken, Christian 09.12.)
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

void fragment() {
	vec4 tex;
	if (triplanar) {
		vec3 n = abs(wnrm);
		n /= (n.x + n.y + n.z);
		vec3 p = wpos * tex_scale;
		tex = texture(albedo_tex, p.zy) * n.x + texture(albedo_tex, p.xz) * n.y + texture(albedo_tex, p.xy) * n.z;
	} else {
		tex = texture(albedo_tex, UV * tex_scale);
	}
	float alpha = 1.0;
	if (use_alpha) {
		// ferne Verkleinerungen verlieren Deckung (feine Farnfiedern, Halme lösten sich auf) → Alpha mit der Stufe anheben
		vec2 px = fwidth(UV * tex_scale) * vec2(textureSize(albedo_tex, 0));
		alpha = clamp(tex.a * (1.0 + mip_gain * max(log2(max(max(px.x, px.y), 0.001)), 0.0)), 0.0, 1.0);
		if (alpha < alpha_cut * 0.45) {
			discard;   // Lücken gleich verwerfen, alles Weitere kostet nur
		}
	}
	vec3 col = tex.rgb * COLOR.rgb * tint.rgb * mix(1.0, 0.78 + 0.22 * snow, wetness);
	float up = wnrm.y * (FRONT_FACING ? 1.0 : -1.0);
	if (snow + frost > 0.004) {
		// Schnee nur auf nach oben gewandten Stellen, in weichen, teils angetauten Flecken; Blattstruktur scheint durch
		float n = vnoise(wpos * 3.1) * 0.6 + vnoise(wpos * 9.0) * 0.4;
		float patches = vnoise(wpos * 0.9 + vec3(7.3, 1.1, 3.7));
		float cap = snow * mix(1.0, 0.35 + 0.65 * snow_load, load_share) * snow_hold * smoothstep(0.2, 0.75, up * 0.85 + (n - 0.5) * 0.55);
		cap *= smoothstep(0.25, 0.6, patches + snow * 0.25);
		if (load_share > 0.0) {
			cap *= mix(0.10, 1.0, smoothstep(pad_view - 14.0, pad_view, distance(wpos, CAMERA_POSITION_WORLD)));
		}
		if (dabs > 0.0) {
			// oben im Bild mehr, unten kaum; kleine Klümpchen mit klarer Kante, auf beiden Seiten gleich
			float clump = vnoise(wpos * vec3(21.0, 32.0, 21.0)) * 0.58 + vnoise(wpos * 55.0) * 0.42;
			float top = mix(1.0 - clamp(UV.y, 0.0, 1.0), hgt * (0.35 + 0.9 * abs(wnrm.y)), dabs_height);
			cap = snow_hold * smoothstep(0.0, 0.10, clump + top * 0.20 - mix(1.0, 0.56, snow * dabs));
		}
		float lum = dot(tex.rgb, vec3(0.33));
		vec3 snow_col = mix(vec3(0.82, 0.85, 0.9) * (0.82 + 0.25 * lum) * (0.92 + 0.08 * n), vec3(0.88, 0.9, 0.94), dabs);
		col = mix(col, snow_col, clamp(cap, 0.0, mix(0.85, 0.95, dabs)));
		col = mix(col, vec3(0.72, 0.76, 0.82), frost * 0.3 * (0.4 + 0.6 * n));
	}
	ALBEDO = col;
	// Ränder der Blätter weich über die Kantenglättung (MSAA) statt hart ausgestanzt: ruhigeres Bild beim Gehen.
	// IMMER alle Werte setzen (Christian 26.12.: „durchsichtige Büsche“): Ohne eigenen Wert nimmt die Engine Schwelle 1,0 und macht daraus
	// genau 50 % Deckung. Pflanzen ohne Lochmuster (Büsche, Kronenkerne): Schwelle und Rand 0 = voll deckend.
	ALPHA = alpha;
	ALPHA_SCISSOR_THRESHOLD = use_alpha ? alpha_cut : 0.0;
	ALPHA_ANTIALIASING_EDGE = use_alpha ? 0.3 : 0.0;
	ALPHA_TEXTURE_COORDINATE = UV * tex_scale * vec2(textureSize(albedo_tex, 0));
	// Christian 25.12.: Rückseiten der Blattkarten waren pechschwarz. Beide Seiten bekommen dieselbe, leicht zum Himmel geneigte Normale,
	// und tiefe Sonne scheint durch dünne Blätter und Nadeln hindurch.
	vec3 nn = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL = normalize(mix(nn, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, sky_normal));
	BACKLIGHT = col * glow_through;
	ROUGHNESS = mix(1.0, 0.5, wetness);
	SPECULAR = mix(0.25, 0.5, wetness);
}
