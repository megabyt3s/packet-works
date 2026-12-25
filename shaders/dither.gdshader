shader_type canvas_item;
// Limits the 3D picture to a few shades per channel with a 4x4 dither, like an old console.
uniform float levels = 18.0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 flash_color : source_color = vec3(1.0, 0.36, 0.36);

const float B[16] = { 0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0 };

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	ivec2 p = ivec2(UV * size);
	vec3 c = texture(TEXTURE, UV).rgb;
	c = mix(c, flash_color, flash * 0.35);
	// Night grade: shadows lean teal, highlights stay warm.
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c += vec3(-0.012, 0.012, 0.016) * (1.0 - smoothstep(0.0, 0.5, l));
	float t = (B[(p.x % 4) + (p.y % 4) * 4] + 0.5) / 16.0 - 0.5;
	vec3 q = floor(c * levels + 0.5 + t * strength) / levels;
	COLOR = vec4(clamp(q, 0.0, 1.0), 1.0);
}
