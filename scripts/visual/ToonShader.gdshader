shader_type spatial;
render_mode diffuse_toon, specular_toon;

uniform vec4 albedo_color : source_color = vec4(0.95, 0.96, 0.98, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.64, 0.80, 1.0);
uniform vec4 rim_color : source_color = vec4(0.55, 0.92, 1.0, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.55;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength : hint_range(0.0, 4.0) = 0.0;

void fragment() {
	ALBEDO = albedo_color.rgb;
	ROUGHNESS = 0.7;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	EMISSION = emission_color.rgb * emission_strength + rim_color.rgb * fresnel * rim_strength;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.04, 0.04, ndl);
	vec3 lit = mix(shadow_tint.rgb, vec3(1.0), band);
	DIFFUSE_LIGHT += ALBEDO * lit * LIGHT_COLOR * ATTENUATION;
}
