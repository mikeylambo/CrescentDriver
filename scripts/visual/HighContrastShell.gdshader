shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, world_vertex_coords;

// Outline shell: pushed out in world space (width ignores model scale), then slid straight away from
// the camera. It keeps its place on screen but sits behind the body, so only the silhouette shows,
// even on dense character meshes with overlapping layers.
uniform vec4 shell_color : source_color = vec4(1.0, 0.3, 0.05, 1.0);
uniform float width = 0.045;
uniform float push_back = 0.6;
uniform bool from_center = false;

void vertex() {
	vec3 dir = from_center ? VERTEX - NODE_POSITION_WORLD : NORMAL;
	VERTEX += normalize(dir + vec3(0.0001)) * width;
	VERTEX += normalize(VERTEX - CAMERA_POSITION_WORLD) * push_back;
}

void fragment() {
	ALBEDO = shell_color.rgb;
}
