shader_type spatial;
// Entstellte Gestalt für Zweifel-Momente (Christian 20.12.2026: Wendt „ein wenig entstellen“): der Kopf sitzt verdreht auf dem
// Hals, die Gestalt ist blass und ausgezehrt gestreckt. Alles oberhalb von neck_y (Modellmaß) dreht sich um die Hochachse.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform float neck_y = 0.62;        // Höhe des Halses im Modell (Datei-Maß)
uniform float neck_soft = 0.035;     // Übergang
uniform float twist = 2.6;          // Drehung des Kopfes (Bogenmaß)
uniform float tilt = 0.35;          // Kopf zur Seite gekippt
uniform float stretch = 0.06;       // Hals gelängt
uniform float pale = 0.75;          // 0 = Farbe wie Vorlage, 1 = grau
uniform float dark = 0.7;           // Helligkeit

void vertex() {
	float k = smoothstep(neck_y - neck_soft, neck_y + neck_soft, VERTEX.y);
	float a = twist * k;
	float c = cos(a);
	float s = sin(a);
	vec3 v = VERTEX;
	v.xz = vec2(c * v.x + s * v.z, -s * v.x + c * v.z);
	// zur Seite kippen (um die Halsmitte) und den Hals längen
	float t = tilt * k;
	float y = v.y - neck_y;
	v.x += sin(t) * y;
	v.y = neck_y + cos(t) * y + stretch * k;
	VERTEX = v;
	vec3 n = NORMAL;
	n.xz = vec2(c * n.x + s * n.z, -s * n.x + c * n.z);
	NORMAL = n;
}

void fragment() {
	vec3 col = texture(albedo_tex, UV).rgb;
	float g = dot(col, vec3(0.3, 0.55, 0.15));
	col = mix(col, vec3(g) * vec3(0.92, 1.0, 0.98), pale) * dark;
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
