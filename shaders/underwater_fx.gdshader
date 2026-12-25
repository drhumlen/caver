shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float submerged : hint_range(0.0, 1.0) = 0.0;
uniform float depth_norm : hint_range(0.0, 1.0) = 0.0;
uniform float low_o2 : hint_range(0.0, 1.0) = 0.0;
uniform float splash_flash : hint_range(0.0, 1.0) = 0.0;
uniform float blackout : hint_range(0.0, 1.0) = 0.0;
uniform float silt_haze : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 center = uv - vec2(0.5);
	float dist = length(center);

	// Gentle underwater optical ripple distortion
	if (submerged > 0.001) {
		float wave_x = sin(uv.y * 22.0 + TIME * 2.2) * 0.0022;
		float wave_y = cos(uv.x * 18.0 - TIME * 1.8) * 0.0018;
		uv = clamp(uv + vec2(wave_x, wave_y) * submerged, vec2(0.002), vec2(0.998));
	}

	vec3 col = texture(screen_tex, uv).rgb;

	if (submerged > 0.001) {
		// Depth-based color absorption: shallow turquoise -> deep cobalt -> abyssal indigo
		vec3 shallow_abs = vec3(0.58, 0.96, 1.0);
		vec3 mid_abs = vec3(0.28, 0.68, 0.94);
		vec3 deep_abs = vec3(0.16, 0.34, 0.64);
		vec3 abs_col = depth_norm < 0.5
			? mix(shallow_abs, mid_abs, depth_norm * 2.0)
			: mix(mid_abs, deep_abs, (depth_norm - 0.5) * 2.0);
		col *= mix(vec3(1.0), abs_col, submerged * (0.42 + 0.32 * depth_norm));

		// Pressure-tightening mask vignette that closes in subtly as depth climbs!
		float vig_start = mix(0.36, 0.22, depth_norm);
		float vig = smoothstep(vig_start, 0.86, dist);
		vec3 vig_col = mix(vec3(0.008, 0.08, 0.14), vec3(0.002, 0.010, 0.042), depth_norm);
		col = mix(col, vig_col, vig * (0.42 + 0.36 * depth_norm) * submerged);
	}

	// Splash droplet sheen flash on crossing waterline
	col = mix(col, vec3(0.65, 0.95, 1.0), splash_flash * 0.38);

	// Murky silt-out mudder clouding vision when floor/walls are provoked!
	if (silt_haze > 0.005) {
		float swirl = 0.5 + 0.5 * sin(uv.x * 7.5 + TIME * 0.65 + sin(uv.y * 5.0 - TIME * 0.42) * 1.4);
		float n_haze = 0.65 + 0.35 * sin(uv.y * 12.0 - TIME * 0.5 + uv.x * 4.0);
		vec3 mud_col = mix(vec3(0.07, 0.08, 0.06), vec3(0.16, 0.14, 0.09), swirl * n_haze);
		float haze_amt = silt_haze * (0.42 + 0.34 * swirl);
		col = mix(col, mud_col, clamp(haze_amt, 0.0, 0.72));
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
