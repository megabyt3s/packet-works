shader_type canvas_item;
// Blocky pixel wipe used between screens.
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 tint : source_color = vec4(0.03, 0.06, 0.066, 1.0);
const float B[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };
void fragment() {
	ivec2 p = ivec2(SCREEN_UV * vec2(80.0, 45.0));
	float t = (B[(p.x % 4) + (p.y % 4) * 4] + 0.5) / 16.0;
	float k = progress * 1.5 - (1.0 - SCREEN_UV.y) * 0.5;
	COLOR = vec4(tint.rgb, step(t, k));
}
