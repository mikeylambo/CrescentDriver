shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, blend_mix, depth_draw_never;

// Time Attack ghost: pale see-through silhouette with a brighter edge.
uniform vec4 tint : source_color = vec4(0.22, 0.52, 1.0, 1.0);

void fragment() {
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	ALBEDO = tint.rgb;
	ALPHA = mix(0.42, 0.95, edge);
}
