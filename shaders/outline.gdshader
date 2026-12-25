shader_type spatial;
// Full-screen quad in front of the camera. Draws dark lines on depth steps and
// thin light lines on raised edges, one low-res pixel wide.
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 line_color : source_color = vec3(0.02, 0.05, 0.055);
uniform vec3 edge_color : source_color = vec3(0.65, 0.95, 0.92);

void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// The browser version. That renderer has no picture of the surface directions,
// so they are worked out from the depth of the neighbouring pixels.
vec3 place(vec2 uv, mat4 inv) {
	vec4 v = inv * vec4(vec3(uv, texture(depth_tex, uv).r) * 2.0 - 1.0, 1.0);
	return v.xyz / v.w;
}
vec3 flatter(vec3 a, vec3 b) { return abs(a.z) < abs(b.z) ? a : b; }

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	vec3 p = place(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 l = place(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 r = place(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	vec3 u = place(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	vec3 b = place(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float d = -p.z;
	vec3 h = flatter(p - l, r - p);
	vec3 v = flatter(p - u, b - p);
	float facing = clamp(abs(normalize(cross(h, v)).z), 0.12, 1.0);
	float nearest = -max(max(l.z, r.z), max(u.z, b.z));
	float furthest = -min(min(l.z, r.z), min(u.z, b.z));
	float outline = step(0.045 * d / facing * 0.55 + 0.012, d - nearest);
	// Raised edge: the surface turns by a lot here, and this pixel stands out towards the camera.
	float turn_h = step(0.35, 1.0 - dot(normalize(cross(p - l, v)), normalize(cross(r - p, v)))) * step(l.z + r.z, 2.0 * p.z);
	float turn_v = step(0.35, 1.0 - dot(normalize(cross(h, p - u)), normalize(cross(h, b - p)))) * step(u.z + b.z, 2.0 * p.z);
	float edge = max(turn_h, turn_v) * step(furthest - d, 0.03 * d);
	float fade = 1.0 - smoothstep(7.0, 14.0, d);
	ALBEDO = outline > 0.5 ? line_color : edge_color;
	ALPHA = outline > 0.5 ? 0.88 : edge * 0.07 * fade;
}
#else
uniform sampler2D normal_tex : hint_normal_roughness_texture, repeat_disable, filter_nearest;

float dist(vec2 uv, mat4 inv) {
	float d = texture(depth_tex, uv).r;
	vec4 v = inv * vec4(uv * 2.0 - 1.0, d, 1.0);
	return -v.z / v.w;
}
vec3 norm(vec2 uv) { return texture(normal_tex, uv).xyz * 2.0 - 1.0; }

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float d = dist(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 n = normalize(norm(SCREEN_UV) + 1e-5);
	vec2 o[4] = { vec2(px.x, 0.0), vec2(-px.x, 0.0), vec2(0.0, px.y), vec2(0.0, -px.y) };
	float outline = 0.0;
	float edge = 0.0;
	// Surfaces seen at a grazing angle change depth quickly, so allow more there.
	float facing = clamp(abs(n.z), 0.12, 1.0);
	for (int i = 0; i < 4; i++) {
		float dn = dist(SCREEN_UV + o[i], INV_PROJECTION_MATRIX);
		vec3 nn = normalize(norm(SCREEN_UV + o[i]) + 1e-5);
		outline = max(outline, step(0.045 * d / facing * 0.55 + 0.012, d - dn));
		float raised = step(abs(dn - d), 0.03 * d) * step(0.35, 1.0 - dot(n, nn)) * step(0.0, dot(n - nn, vec3(1.0)));
		edge = max(edge, raised);
	}
	float fade = 1.0 - smoothstep(7.0, 14.0, d);
	ALBEDO = outline > 0.5 ? line_color : edge_color;
	ALPHA = outline > 0.5 ? 0.88 : edge * 0.07 * fade;
}
#endif
