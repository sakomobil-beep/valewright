shader_type spatial;
render_mode diffuse_lambert;
// Einfaches Material, das im Nebel des Krieges verschwindet (Felsen, Grenzpfähle)
uniform vec4 albedo : source_color = vec4(0.55, 0.53, 0.5, 1.0);
uniform bool use_instance_color = false;
uniform bool rocky = false;   // Felsen: fleckige Oberfläche, dunkler Fuß, helle Kanten oben
global uniform sampler2D fog_tex : filter_nearest;
global uniform float fog_size;
varying float fogv;
varying vec3 wp;
varying float ly;
float rhash(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float rnoise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); vec3 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(rhash(i), rhash(i + vec3(1, 0, 0)), u.x), mix(rhash(i + vec3(0, 1, 0)), rhash(i + vec3(1, 1, 0)), u.x), u.y),
		mix(mix(rhash(i + vec3(0, 0, 1)), rhash(i + vec3(1, 0, 1)), u.x), mix(rhash(i + vec3(0, 1, 1)), rhash(i + vec3(1, 1, 1)), u.x), u.y), u.z);
}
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
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	fogv = texture(fog_tex, o.xz / fog_size + 0.5).r;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ly = VERTEX.y;
}
void fragment() {
	if (fogv < 0.5) { discard; }
	vec3 c = use_instance_color ? COLOR.rgb : albedo.rgb;
	if (rocky) {
		float n = rnoise(wp * 2.2) * 0.6 + rnoise(wp * 7.0) * 0.4;
		c *= 0.80 + 0.36 * n;                                   // fleckig
		c *= mix(0.72, 1.08, smoothstep(0.0, 0.55, ly));         // Fuß dunkler (feucht, Moos), oben heller
		float crack = smoothstep(0.47, 0.5, rnoise(wp * vec3(3.5, 1.2, 3.5) + 9.0)) * (1.0 - smoothstep(0.5, 0.53, rnoise(wp * vec3(3.5, 1.2, 3.5) + 9.0)));
		c *= 1.0 - 0.35 * crack;                                 // feine Risse
		c *= cloud_shade(wp.xz);
		c = mix(c, c * vec3(0.78, 0.92, 0.66), (1.0 - smoothstep(0.0, 0.22, ly)) * 0.5);   // Moos am Fuß
	}
	ALBEDO = c;
	ROUGHNESS = 1.0;
}
