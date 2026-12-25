shader_type canvas_item;
// Scanlines, soft corners and a faint colour fringe over the whole game. Can be switched off.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float roll = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = dot(c, c);
	vec2 off = c * r * 0.004 * amount;
	vec3 col = vec3(texture(screen, uv + off).r, texture(screen, uv).g, texture(screen, uv - off).b);
	float line = 0.5 + 0.5 * cos(FRAGCOORD.y * 2.0943951);
	col *= 1.0 - 0.10 * amount * line;
	col += vec3(0.010, 0.022, 0.022) * roll * smoothstep(0.92, 1.0, sin((uv.y + TIME * 0.09) * 6.2831853));
	col *= 1.0 - smoothstep(0.16, 0.62, r) * 0.6 * amount;
	COLOR = vec4(col * (1.0 + 0.05 * amount), 1.0);
}
