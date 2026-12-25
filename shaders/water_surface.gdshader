shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform sampler2D water_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;

uniform vec3 shallow_color : source_color = vec3(0.08, 0.56, 0.62);
uniform vec3 deep_color : source_color = vec3(0.015, 0.11, 0.19);
uniform vec3 sky_window_color : source_color = vec3(0.55, 0.93, 1.0);
uniform float wave_speed = 0.035;
uniform float wave_scale = 0.16;
uniform vec3 cenote_center = vec3(0.0, 0.0, 0.0);

varying vec3 v_world_pos;

void vertex() {
	float t = TIME;
	float w = sin(VERTEX.x * 0.45 + t * 1.3) * 0.035 + cos(VERTEX.z * 0.52 - t * 1.05) * 0.03;
	VERTEX.y += w;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv1 = v_world_pos.xz * wave_scale + vec2(TIME * wave_speed, TIME * wave_speed * 0.6);
	vec2 uv2 = v_world_pos.xz * (wave_scale * 1.55) + vec2(-TIME * wave_speed * 0.72, TIME * wave_speed * 0.85);
	vec3 n1 = texture(water_normal, uv1).rgb * 2.0 - 1.0;
	vec3 n2 = texture(water_normal, uv2).rgb * 2.0 - 1.0;
	vec3 tn = normalize(vec3((n1.xy + n2.xy) * 0.55, 1.0));
	// Convert flat-surface tangent normal into world normal
	vec3 wn = normalize(vec3(tn.x, 1.0, tn.y));
	if (!FRONT_FACING) {
		wn = -wn;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	// Distance to sunlit cenote pool for brightness modulation
	float cenote_dist = length(v_world_pos.xz - cenote_center.xz);
	float sun_factor = 1.0 - smoothstep(4.0, 26.0, cenote_dist);

	vec3 cam_pos = CAMERA_POSITION_WORLD;
	vec3 view_dir = normalize(cam_pos - v_world_pos);
	float ndv = clamp(dot(wn, view_dir), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.6);

	vec2 refract_uv = SCREEN_UV + tn.xy * 0.025;
	vec3 bg = texture(screen_tex, clamp(refract_uv, vec2(0.002), vec2(0.998))).rgb;

	if (FRONT_FACING) {
		// Looking DOWN at water surface from air
		float raw_depth = texture(depth_tex, SCREEN_UV).r;
		vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
		vec4 view_pos = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
		view_pos.xyz /= view_pos.w;
		float water_depth = max(-view_pos.z + VERTEX.z, 0.0);
		float absorb = 1.0 - exp(-water_depth * 0.24);

		vec3 tint = mix(shallow_color, deep_color, clamp(absorb, 0.0, 1.0));
		tint *= mix(0.28, 1.15, sun_factor);

		// Crisp shoreline shimmer
		float foam = smoothstep(0.32, 0.0, water_depth) * (0.5 + 0.5 * (n1.x + n2.y));

		vec3 refracted = mix(bg, tint, clamp(absorb * 0.85 + 0.14, 0.0, 0.94));
		vec3 refl_sky = mix(vec3(0.05, 0.16, 0.24), vec3(0.55, 0.88, 0.98), sun_factor);
		vec3 final_col = mix(refracted, refl_sky, fresnel * 0.78);
		final_col += vec3(0.72, 0.94, 0.98) * foam * (0.18 + 0.35 * sun_factor);

		ALBEDO = final_col;
		ROUGHNESS = 0.05;
		SPECULAR = 0.85;
		METALLIC = 0.08;
		EMISSION = vec3(0.04, 0.22, 0.28) * sun_factor * 0.35;
		ALPHA = clamp(0.68 + fresnel * 0.3 + absorb * 0.25, 0.65, 0.97);
	} else {
		// Looking UP from UNDERWATER -> Snell's Window!
		float critical_cos = 0.66; // ~48.6° critical angle for water->air
		float window = smoothstep(critical_cos - 0.14, critical_cos + 0.12, ndv + (n1.x + n2.y) * 0.04);
		vec3 window_col = mix(bg * vec3(0.72, 0.98, 1.0), sky_window_color, 0.32 + 0.45 * sun_factor);
		vec3 tir_col = mix(vec3(0.015, 0.09, 0.14), vec3(0.05, 0.24, 0.32), sun_factor) + bg * 0.18;
		vec3 final_col = mix(tir_col, window_col, window);

		// Shimmering rim around Snell's window
		float rim = exp(-pow((ndv - critical_cos) * 11.0, 2.0)) * (0.55 + 0.45 * sun_factor);
		final_col += vec3(0.42, 0.96, 1.0) * rim * 0.65;

		ALBEDO = final_col * 0.25;
		EMISSION = final_col * (0.35 + 0.95 * sun_factor * window + rim * 0.35);
		ROUGHNESS = 0.08;
		SPECULAR = 0.9;
		ALPHA = 0.9;
	}
}
