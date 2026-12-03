shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Bäume: Vertexfarben (sRGB) × Instanzfarbe, Kronen wiegen leicht im Wind
global uniform sampler2D fog_tex : filter_nearest;
global uniform float fog_size;
varying float fogv;
varying float cloudv;
// Wolkenschatten ziehen langsam über das Land (Kingman, 02.12.)
// Zufall ohne sin() und mit kleinen Zahlen (Muster wiederholt sich alle 256 Felder): sin() mit großen Werten
// wird auf der Grafikkarte ungenau und erzeugte nach längerer Spielzeit schräge Streifen übers Bild (Kingman, 03.12.)
global uniform vec4 cloud_off;   // Wolken-Verschiebung je Ebene, im Spiel genau gerechnet und auf 256 begrenzt (main.gd)
float cl_hash(vec2 p) {
	p = mod(p, 256.0);
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float cl_noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(cl_hash(i), cl_hash(i + vec2(1, 0)), u.x), mix(cl_hash(i + vec2(0, 1)), cl_hash(i + vec2(1, 1)), u.x), u.y);
}
float cloud_shade(vec2 p) {
	vec2 q = p * 0.011;
	float n = cl_noise(q + cloud_off.xy) * 0.62 + cl_noise(q * 2.3 + cloud_off.zw) * 0.38;
	return 1.0 - 0.2 * smoothstep(0.50, 0.70, n);
}
void vertex() {
	vec3 fo = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	fogv = texture(fog_tex, fo.xz / fog_size + 0.5).r;
	cloudv = cloud_shade(fo.xz);
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// ganzer Baum neigt sich in Böen (je höher, desto mehr), dazu zittern die Blätter
	float k = max(VERTEX.y - 1.0, 0.0);
	float gust = sin(dot(w.xz, vec2(0.05, 0.08)) - TIME * 0.45) * 0.5 + 0.5;
	float s = sin(TIME * 1.3 + w.x * 0.2 + w.z * 0.15) * (0.6 + gust * 0.8);
	VERTEX.x += s * k * k * 0.006 + s * k * 0.02;
	VERTEX.z += s * k * k * 0.004 + s * k * 0.012;
	float leaf = step(1.6, VERTEX.y);
	vec3 lv = VERTEX * 6.0;
	VERTEX += leaf * vec3(sin(TIME * 7.0 + lv.x + lv.y), sin(TIME * 8.3 + lv.z + lv.x) * 0.6, cos(TIME * 6.1 + lv.y + lv.z)) * 0.025 * (0.5 + gust);
}
void fragment() {
	if (fogv < 0.5) { discard; }
	// max(…, 0): an Kanten kann die Farbe bei Kantenglättung knapp unter 0 geraten – pow() davon ergibt einen ungültigen
	// Bildpunkt, den Tiefenschärfe und Leuchten (Stufe „Maximum“) zu schwarzen Kästchen mit Lichthof aufblasen
	vec3 c = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * 1.2;
	c *= cloudv;
	ALBEDO = c;
	// Himmelslicht wie im Browser (HemisphereLight): Schattenseiten nicht schwarz
	EMISSION = c * 0.35;
	ROUGHNESS = 0.9;
}
