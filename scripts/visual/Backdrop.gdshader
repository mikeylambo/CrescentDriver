shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;

// One backdrop layer. mode 0 = district art, 1 = sky gradient with drifting cloud bands,
// 2 = procedural skyline silhouette (placeholder until per-layer art exists).
// "Calm" grades every layer down so the play layer — drawn constructs, enemies, Crescent — wins:
// desaturate, compress contrast toward the sky haze, dim. layer_calm scales it per layer.
uniform int mode = 0;
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = true;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_drift = vec2(0.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
// Sky paintings do not tile: mirror every other repeat so the drift never shows a hard edge.
uniform bool mirror_x = false;
// Skylines are cross-faded into themselves at the tile edges, which shows as a smudge. Skip that
// strip on both sides; mirroring then meets clean art with clean art.
uniform float edge_skip = 0.0;
uniform float calm : hint_range(0.0, 1.0) = 1.0;
uniform float mute : hint_range(0.0, 1.0) = 0.0; // Focus drawing: step the scenery back
uniform float layer_calm = 1.0;
uniform float calm_desat = 0.45;
uniform float calm_contrast = 0.70;
uniform float calm_dim = 0.88;
uniform vec3 calm_haze : source_color = vec3(0.72, 0.80, 0.92);
uniform vec4 sky_top : source_color = vec4(0.36, 0.56, 0.86, 1.0);
uniform vec4 sky_bottom : source_color = vec4(0.84, 0.90, 0.98, 1.0);
uniform vec4 silhouette : source_color = vec4(0.30, 0.38, 0.55, 0.55);
uniform float seed = 1.0;
uniform float skyline_height = 0.35;
uniform float lights = 0.6;

float hash(float n) { return fract(sin(n * 127.1 + seed * 311.7) * 43758.5453); }

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset + uv_drift * TIME;
	vec4 c;
	if (mode == 1) {
		c = mix(sky_top, sky_bottom, smoothstep(0.0, 1.0, UV.y));
		float band = sin(uv.x * 9.0 + sin(uv.x * 3.1) * 2.0) * 0.5 + 0.5;
		float clouds = smoothstep(0.62, 0.95, band) * smoothstep(0.75, 0.45, UV.y) * smoothstep(0.1, 0.35, UV.y);
		c.rgb = mix(c.rgb, vec3(1.0), clouds * 0.35);
		c.a = 1.0;
	} else if (mode == 2) {
		float cols = 46.0;
		float id = floor(uv.x * cols);
		float hgt = skyline_height * (0.35 + 0.65 * hash(id)) * (0.75 + 0.25 * sin(id * 0.37));
		float spire = step(0.86, hash(id + 7.0)) * 0.12 * skyline_height * (1.0 - abs(fract(uv.x * cols) - 0.5) * 2.0);
		float top = 1.0 - hgt - spire;
		float inside = step(top, UV.y);
		c = vec4(silhouette.rgb, silhouette.a * inside);
		// Sparse window lights twinkle so the layer reads as a living city, never as noise.
		vec2 cell = vec2(fract(uv.x * cols * 4.0), fract(UV.y * 60.0));
		float win = step(0.92, hash(id * 13.0 + floor(UV.y * 60.0) + floor(uv.x * cols * 4.0) * 0.1));
		float tw = 0.6 + 0.4 * sin(TIME * 1.3 + id * 2.0);
		float lit = win * step(0.3, cell.x) * step(cell.x, 0.7) * step(0.3, cell.y) * step(cell.y, 0.7) * step(top + 0.02, UV.y);
		c.rgb = mix(c.rgb, vec3(1.0, 0.86, 0.55), lit * lights * tw);
	} else {
		// Textures repeat sideways only. Keep clear of the top/bottom rows, or filtering wraps the
		// opaque bottom row onto the transparent top as a thin line across the sky.
		float mx = 1.0 - abs(mod(uv.x / (1.0 - 2.0 * edge_skip), 2.0) - 1.0);
		vec2 suv = vec2(mirror_x ? mix(edge_skip, 1.0 - edge_skip, mx) : uv.x, clamp(uv.y, 0.006, 0.994));
		c = use_texture ? texture(albedo_texture, suv) : vec4(1.0);
	}
	c *= tint;
	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	vec3 g = mix(c.rgb, vec3(l), calm_desat);
	g = mix(calm_haze, g, calm_contrast);
	g *= calm_dim;
	ALBEDO = mix(c.rgb, g, clamp(calm * layer_calm, 0.0, 1.0));
	ALBEDO = mix(ALBEDO, vec3(dot(ALBEDO, vec3(0.299, 0.587, 0.114))) * vec3(0.62, 0.68, 0.80), mute);
	ALPHA = c.a;
}
