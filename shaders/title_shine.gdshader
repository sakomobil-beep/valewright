shader_type canvas_item;
// Lichtstreif, der einmal schräg über den goldenen Titel läuft (Valewright-Intro)
uniform float pos = -1.0;
void fragment() {
	float x = FRAGCOORD.x * SCREEN_PIXEL_SIZE.x - FRAGCOORD.y * SCREEN_PIXEL_SIZE.y * 0.18;
	float b = smoothstep(0.07, 0.0, abs(x - pos));
	COLOR.rgb += vec3(1.0, 0.96, 0.82) * b * 0.85;
}
