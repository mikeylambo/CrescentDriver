shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, blend_mix;

// Full-screen depth-edge ink lines: one silhouette outline for every hero, enemy, boss and deck.
// Cheap, renderer-agnostic (GL Compatibility), and keeps the foreground crisp against painted backdrops.

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec4 ink_color : source_color = vec4(0.06, 0.07, 0.12, 1.0);
uniform float thickness = 1.5;
uniform float edge_threshold = 0.08;
uniform float max_distance = 40.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float lin_depth(vec2 uv, mat4 inv_proj) {
	float d = texture(depth_tex, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 px = thickness / VIEWPORT_SIZE;
	float c = lin_depth(SCREEN_UV, INV_PROJECTION_MATRIX);
	float n = min(min(lin_depth(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX), lin_depth(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX)),
		min(lin_depth(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX), lin_depth(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX)));
	// Edge where a nearer surface borders a farther one (relative jump), only for foreground.
	float near = min(c, n);
	float jump = (c - n) / max(near, 0.001);
	float edge = step(edge_threshold, jump) * step(near, max_distance);
	ALBEDO = ink_color.rgb;
	ALPHA = edge * ink_color.a;
}
