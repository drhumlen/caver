shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float submerged : hint_range(0.0, 1.0) = 0.0;
uniform float depth_norm : hint_range(0.0, 1.0) = 0.0;
uniform float low_o2 : hint_range(0.0, 1.0) = 0.0;
uniform float splash_flash : hint_range(0.0, 1.0) = 0.0;
uniform float blackout : hint_range(0.0, 1.0) = 0.0;
uniform float silt_haze : hint_range(0.0, 1.0) = 0.0;
uniform float halocline_blur : hint_range(0.0, 1.0) = 0.0;
uniform vec3 tint_shallow : source_color = vec3(0.58, 0.96, 1.0);
uniform vec3 tint_mid : source_color = vec3(0.28, 0.68, 0.94);
uniform vec3 tint_deep : source_color = vec3(0.16, 0.34, 0.64);
uniform vec3 silt_tint_fx : source_color = vec3(0.08, 0.08, 0.06);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 center = uv - vec2(0.5);
	float dist = length(center);

	// Gentle underwater optical ripple distortion + surreal oily mixing swirl inside halocline layers!
	if (submerged > 0.001) {
		float wave_x = sin(uv.y * 22.0 + TIME * 2.2) * 0.0022;
		float wave_y = cos(uv.x * 18.0 - TIME * 1.8) * 0.0018;
		if (halocline_blur > 0.005) {
			wave_x += sin(uv.y * 46.0 + uv.x * 18.0 + TIME * 3.8) * 0.0075 * halocline_blur;
			wave_y += cos(uv.x * 40.0 - uv.y * 14.0 - TIME * 3.1) * 0.0062 * halocline_blur;
		}
		uv = clamp(uv + vec2(wave_x, wave_y) * submerged, vec2(0.002), vec2(0.998));
	}

	vec3 col = texture(screen_tex, uv).rgb;
	if (halocline_blur > 0.005 && submerged > 0.001) {
		// Soft salt/freshwater mixing blur (like oil swirling across your mask)
		vec2 o1 = vec2(0.0045, 0.0025) * halocline_blur;
		vec2 o2 = vec2(-0.0032, 0.0052) * halocline_blur;
		vec3 b1 = texture(screen_tex, clamp(uv + o1, vec2(0.002), vec2(0.998))).rgb;
		vec3 b2 = texture(screen_tex, clamp(uv + o2, vec2(0.002), vec2(0.998))).rgb;
		vec3 b3 = texture(screen_tex, clamp(uv - o1 * 1.2, vec2(0.002), vec2(0.998))).rgb;
		col = mix(col, (col + b1 + b2 + b3) * 0.25, halocline_blur * 0.58);
	}

	if (submerged > 0.001) {
		// Depth-based color absorption driven by cave theme
		vec3 abs_col = depth_norm < 0.5
			? mix(tint_shallow, tint_mid, depth_norm * 2.0)
			: mix(tint_mid, tint_deep, (depth_norm - 0.5) * 2.0);
		col *= mix(vec3(1.0), abs_col, submerged * (0.42 + 0.32 * depth_norm));

		// Pressure-tightening mask vignette that closes in subtly as depth climbs!
		float vig_start = mix(0.36, 0.22, depth_norm);
		float vig = smoothstep(vig_start, 0.86, dist);
		vec3 vig_col = mix(vec3(0.008, 0.08, 0.14), vec3(0.002, 0.010, 0.042), depth_norm);
		col = mix(col, vig_col, vig * (0.42 + 0.36 * depth_norm) * submerged);
	}

	// Splash droplet sheen flash on crossing waterline
	col = mix(col, vec3(0.65, 0.95, 1.0), splash_flash * 0.38);

	// Very faint subtle softness only at peak silt-out; primary effect is real 3D volumetric fog & particles!
	if (silt_haze > 0.65) {
		float edge_silt = smoothstep(0.65, 1.0, silt_haze) * 0.14;
		col = mix(col, silt_tint_fx, edge_silt);
	}

	// Low-oxygen warning pulse vignette
	if (low_o2 > 0.01) {
		float pulse = 0.55 + 0.45 * sin(TIME * 5.2);
		float edge = smoothstep(0.25, 0.78, dist);
		col = mix(col, vec3(0.55, 0.04, 0.06), edge * low_o2 * pulse * 0.68);
	}

	// Blackout fade on O2 depletion
	col *= (1.0 - blackout);

	COLOR = vec4(col, 1.0);
}
