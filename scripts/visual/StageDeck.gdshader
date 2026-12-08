shader_type spatial;
render_mode unshaded;

uniform vec4 surface_color : source_color = vec4(0.92, 0.94, 0.98, 1.0);
uniform vec4 side_color : source_color = vec4(0.30, 0.40, 0.59, 1.0);
uniform vec4 accent_color : source_color = vec4(0.30, 0.72, 0.97, 1.0);
uniform float panel_length = 1.12;
uniform float detail_style = 0.0;

varying vec3 local_position;
varying vec3 local_normal;

void vertex() {
	local_position = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	float cell = local_position.x / panel_length;
	float joint_distance = min(fract(cell + 0.5), 1.0 - fract(cell + 0.5));
	float joint = 1.0 - smoothstep(0.009, 0.009 + max(fwidth(cell), 0.003), joint_distance);
	float band_width = min(0.22, fwidth(UV.y) * 1.2);
	// BoxMesh uses a 3×2 atlas. Repeat across each face before laying in the fascia strip.
	float face_y = fract(UV.y * 2.0);
	float strip = smoothstep(0.09 - band_width, 0.09 + band_width, face_y)
		* (1.0 - smoothstep(0.16 - band_width, 0.16 + band_width, face_y));
	vec3 top = surface_color.rgb * (1.0 - 0.11 * joint);
	vec3 side = mix(side_color.rgb, accent_color.rgb, strip * (0.64 + 0.12 * detail_style));
	side *= 1.0 - 0.15 * joint;
	float top_face = step(0.6, local_normal.y);
	ALBEDO = mix(side, top, top_face);
}
