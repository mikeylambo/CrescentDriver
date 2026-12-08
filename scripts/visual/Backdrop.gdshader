shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled;

// Parallax backdrop. "Calm" grades the art down so the play layer — drawn constructs,
// enemies, Crescent — always wins: desaturate, compress contrast toward a cool sky haze, dim.
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap;
uniform bool use_texture = true;
uniform vec4 tint : source_color = vec4(1.0);
uniform float calm : hint_range(0.0, 1.0) = 1.0;
uniform float calm_desat = 0.45;
uniform float calm_contrast = 0.70;
uniform float calm_dim = 0.88;
uniform vec3 calm_haze : source_color = vec3(0.72, 0.80, 0.92);

void fragment() {
	vec4 c = use_texture ? texture(albedo_texture, UV) : vec4(1.0);
	c *= tint;
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 g = mix(c.rgb, vec3(l), calm_desat);
	g = mix(calm_haze, g, calm_contrast);
	g *= calm_dim;
	ALBEDO = mix(c.rgb, g, calm);
	ALPHA = c.a;
}
