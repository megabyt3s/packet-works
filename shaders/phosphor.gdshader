shader_type canvas_item;
// Glass of the handheld tablet: dark phosphor screen with fine lines and a moving refresh bar.
uniform vec4 base : source_color = vec4(0.035, 0.09, 0.09, 1.0);
uniform float motion = 1.0;
void fragment() {
	vec2 c = UV - 0.5;
	float v = 1.0 - dot(c, c) * 0.9;
	float bar = smoothstep(0.85, 1.0, sin((UV.y - TIME * 0.12 * motion) * 6.2831853)) * 0.02 * motion;
	float grid = step(0.94, fract(UV.x * 40.0)) * 0.012 + step(0.94, fract(UV.y * 40.0)) * 0.012;
	COLOR = vec4(base.rgb * v + vec3(0.3, 1.0, 0.9) * (bar + grid), 1.0);
}
