shader_type canvas_item;
// Hintergrund hinter Menüs (Kingman 04.12.): Spielwelt weichgezeichnet und abgedunkelt.
// left_fade > 0: nur links (Hauptmenü) – voll bis left_fade, dann weich auslaufend.
uniform sampler2D scr : hint_screen_texture, filter_linear;
uniform float dim = 0.0;   // Abdunkeln macht gameui.gd mit einer eigenen Fläche
uniform float radius = 3.0;
uniform float left_fade = 0.0;
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * radius;
	vec3 c = vec3(0.0);
	float w = 0.0;
	for (int i = -3; i <= 3; i++) {
		for (int j = -3; j <= 3; j++) {
			float k = exp(-float(i * i + j * j) / 8.0);
			c += texture(scr, SCREEN_UV + vec2(float(i), float(j)) * px).rgb * k;
			w += k;
		}
	}
	c /= w;
	float m = 1.0;
	if (left_fade > 0.0) {
		m = 1.0 - smoothstep(left_fade, left_fade + 0.3, UV.x);
	}
	COLOR = vec4(mix(c, vec3(0.012, 0.008, 0.004), dim), m);   // dunkles Braun (linearer Farbraum)
}
