shader_type spatial;
render_mode diffuse_toon, specular_toon;

// Two-band cel shading + rim. Used by every hero/enemy/boss/deck material.
// Clarity rules (MM11 / Dual Override target): flat readable bands, no blown-out whites,
// and "deck" mode gives platforms a bright walkable top, gold trim lip and cool shaded face.

uniform vec4 albedo_color : source_color = vec4(0.95, 0.96, 0.98, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;
uniform vec4 shadow_tint : source_color = vec4(0.55, 0.64, 0.80, 1.0);
uniform vec4 rim_color : source_color = vec4(0.55, 0.92, 1.0, 1.0);
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.55;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_strength : hint_range(0.0, 4.0) = 0.0;
// Caps lit value so pearl-white surfaces keep their form instead of clipping to pure white.
uniform float highlight_cap : hint_range(0.5, 1.5) = 0.80;

// Suit recolour (Crescent only): her texture is five flat zones, so each is picked by colour.
// Skin and the cyan energy parts are never touched.
uniform bool suit = false;
uniform vec4 suit_accent : source_color = vec4(1.0, 0.2, 0.2, 1.0);
uniform vec4 suit_shell : source_color = vec4(1.0);
uniform vec4 suit_base : source_color = vec4(0.05, 0.05, 0.08, 1.0);

// Deck (platform) mode
uniform bool deck = false;
uniform vec4 deck_top : source_color = vec4(0.70, 0.73, 0.80, 1.0);
uniform vec4 deck_face : source_color = vec4(0.62, 0.66, 0.76, 1.0);
uniform vec4 deck_face_low : source_color = vec4(0.30, 0.35, 0.48, 1.0);
uniform vec4 deck_trim : source_color = vec4(0.86, 0.62, 0.20, 1.0);
uniform float deck_trim_width : hint_range(0.0, 0.5) = 0.16;
// District surface art (assets/textures/stage-surfaces), mapped in world space so it runs
// seamlessly across platforms of any size. Tinted by the deck face/top colours to keep mid values.
uniform sampler2D deck_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_deck_texture = false;
uniform float deck_tex_meters = 2.4;

varying vec3 world_normal;
varying vec3 world_pos;

void vertex() {
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = albedo_color.rgb;
	if (use_texture) {
		base *= texture(albedo_texture, UV).rgb;
	}
	if (suit) {
		float hi = max(base.r, max(base.g, base.b));
		float lo = min(base.r, min(base.g, base.b));
		float sat = (hi - lo) / max(hi, 0.001);
		// Thresholds are for the values GL Compatibility samples (display-referred, not linear).
		// Skin leads with red too, but its saturation is ~0.5 against ~0.73 for the red panels.
		float red = smoothstep(0.60, 0.68, sat) * step(0.30, hi) * step(base.g, base.r * 0.55) * step(base.b, base.r * 0.55);
		float white = smoothstep(0.70, 0.80, lo);
		float dark = 1.0 - smoothstep(0.20, 0.32, hi);
		base = mix(base, suit_accent.rgb * hi, red);
		base = mix(base, suit_shell.rgb * hi, white);
		base = mix(base, suit_base.rgb, dark);
	}
	vec3 emit = emission_color.rgb * emission_strength;
	if (deck) {
		vec3 surf = vec3(1.0);
		if (use_deck_texture) {
			vec2 suv = (abs(world_normal.y) > 0.5 ? world_pos.xz : vec2(world_pos.x + world_pos.z, -world_pos.y)) / deck_tex_meters;
			surf = texture(deck_texture, suv).rgb;
		}
		if (world_normal.y > 0.5) {
			base = deck_top.rgb * surf;
		} else if (world_normal.y < -0.5) {
			base = deck_face_low.rgb * 0.8 * surf;
		} else {
			// BoxMesh faces occupy half the UV height each; v runs top->bottom per face.
			float v = fract(UV.y * 2.0);
			base = mix(deck_face.rgb, deck_face_low.rgb, smoothstep(0.2, 1.0, v)) * surf;
			if (v < deck_trim_width) {
				base = deck_trim.rgb;
			}
		}
	}
	ALBEDO = base;
	ROUGHNESS = 0.7;
	SPECULAR = deck ? 0.0 : 0.5;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	EMISSION = emit + (deck ? vec3(0.0) : rim_color.rgb * fresnel * rim_strength);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.04, 0.04, ndl);
	vec3 lit = mix(shadow_tint.rgb, vec3(highlight_cap), band);
	DIFFUSE_LIGHT += ALBEDO * lit * LIGHT_COLOR * ATTENUATION;
}
