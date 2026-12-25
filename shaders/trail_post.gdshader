shader_type spatial;
// Wegpfosten (Christians Modell 25.12.2026): Das rote Band des Modells bekommt die Farbe des Wanderwegs (Farbe je Pfosten aus dem
// Sammel-Netz), der weiße Streifen und das Holz bleiben. Oben liegt Schnee.
global uniform float snow;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wn;

void vertex() {
	wn = normalize(transpose(inverse(mat3(MODEL_MATRIX))) * NORMAL);
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float red = smoothstep(0.22, 0.42, c.r - max(c.g, c.b));
	vec3 paint = COLOR.rgb * clamp(c.r * 1.25, 0.25, 1.0);
	c = mix(c, paint, red);
	float lay = smoothstep(0.75, 0.95, normalize(wn).y) * smoothstep(0.05, 0.4, snow);
	ALBEDO = mix(c, vec3(0.86, 0.89, 0.94), lay);
	ROUGHNESS = mix(0.85, 0.8, lay);
	SPECULAR = 0.3;
}
