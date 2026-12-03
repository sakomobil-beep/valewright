shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Gras: feine Halme mit Farbverlauf (unten dunkel, Spitze hell), Windböen laufen als Wellen über die Wiese
// (hellere Wellenkämme), Halme weichen Siedlern aus. Blumen nutzen denselben Shader.
uniform float strength = 0.22;
uniform bool gradient = true;
uniform vec4 pushers[16];
// weiches Ausblenden um den aktuellen Kamera-Mittelpunkt (läuft jedes Bild mit → kein Nachladen am Rand)
uniform vec2 fade_center = vec2(0.0);
uniform float fade_near = 32.0;
uniform float fade_far = 42.0;   // xz = Position, w = Radius (0 = leer)
global uniform sampler2D fog_tex : filter_nearest;
global uniform float fog_size;
global uniform sampler2D trail_tex : filter_linear;   // Trampelpfade: dort bleibt das Gras niedrig
global uniform float trail_size;
varying float fogv;
varying float hk;
varying float crest;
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
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = max(VERTEX.y, 0.0);
	hk = clamp(VERTEX.y / 0.45, 0.0, 1.0);
	float fs = 1.0 - smoothstep(fade_near, fade_far, length(fo.xz - fade_center));
	vec2 trg = texture(trail_tex, fo.xz / trail_size + 0.5).rg;
	fs *= 1.0 - 0.92 * smoothstep(0.06, 0.45, trg.r);
	fs *= 1.0 - smoothstep(0.15, 0.4, trg.g);   // kein Gras im Pflaster
	VERTEX *= fs;
	k *= fs;
	// große Böen-Wellen in Windrichtung + kleines Zittern
	vec2 wd = normalize(vec2(1.0, 0.45));
	float wave = sin(dot(fo.xz, wd) * 0.22 - TIME * 1.9) * 0.5 + 0.5;
	wave = wave * wave;
	float gust = sin(dot(fo.xz, vec2(0.05, 0.08)) - TIME * 0.45) * 0.5 + 0.5;
	float flutter = sin(TIME * 4.3 + w.x * 1.7 + w.z * 1.3) * 0.25;
	float bend = (0.25 + wave * (0.9 + gust * 0.8) + flutter) * strength * k;
	crest = wave * gust;
	vec3 off = vec3(wd.x, 0.0, wd.y) * bend;
	// Siedlern ausweichen
	for (int i = 0; i < 16; i++) {
		vec4 p = pushers[i];
		if (p.w <= 0.0) continue;
		vec2 d = fo.xz - p.xy;
		float dl = length(d);
		if (dl < p.w) {
			float f = 1.0 - dl / p.w;
			off.xz += normalize(d + vec2(0.001)) * f * 0.55 * k;
			off.y -= f * 0.35 * k;
		}
	}
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * off);
}
void fragment() {
	if (fogv < 0.5) { discard; }
	vec3 c = COLOR.rgb;
	if (gradient) {
		c *= mix(0.82, 1.1, hk);   // weicher Verlauf (vorher 0.62–1.15: dunkle Halmfüße flimmerten auf hellem Boden)
		c = mix(c, c * 1.25 + vec3(0.03, 0.04, 0.0), crest * hk * 0.6);   // Glanz auf den Wellenkämmen
	}
	ALBEDO = c * cloudv;
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.22) * hk;
}
