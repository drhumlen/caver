shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D caustics_tex : hint_default_black, filter_linear_mipmap, repeat_enable;

uniform float triplanar_scale = 0.24;
uniform float detail_scale = 0.86;
uniform float normal_strength = 1.45;
uniform float water_level = 0.0;

// Biome centers (kept synced with cave_sdf.gd)
uniform vec3 cenote_center = vec3(0.0, 2.0, 0.0);
uniform vec3 bio_center = vec3(-8.0, -30.0, -50.0);
uniform vec3 crystal_center = vec3(24.0, -2.0, -32.0);
uniform vec3 vault_center = vec3(38.0, -16.0, -10.0);

// Global sonar ping wave
uniform vec3 sonar_origin = vec3(0.0);
uniform float sonar_radius = -10.0;
uniform float sonar_strength = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_nrm;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0,0,0));
	float n100 = hash31(i + vec3(1,0,0));
	float n010 = hash31(i + vec3(0,1,0));
	float n110 = hash31(i + vec3(1,1,0));
	float n001 = hash31(i + vec3(0,0,1));
	float n101 = hash31(i + vec3(1,0,1));
	float n011 = hash31(i + vec3(0,1,1));
	float n111 = hash31(i + vec3(1,1,1));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

vec3 triplanar_blend(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	return w / (w.x + w.y + w.z + 1e-5);
}

vec4 sample_triplanar(sampler2D tex, vec3 p, vec3 w) {
	vec4 x = texture(tex, p.zy);
	vec4 y = texture(tex, p.xz);
	vec4 z = texture(tex, p.xy);
	return x * w.x + y * w.y + z * w.z;
}

vec3 unpack_normal_triplanar(sampler2D ntex, vec3 p, vec3 w, vec3 world_n) {
	vec3 nx = texture(ntex, p.zy).rgb * 2.0 - 1.0;
	vec3 ny = texture(ntex, p.xz).rgb * 2.0 - 1.0;
	vec3 nz = texture(ntex, p.xy).rgb * 2.0 - 1.0;
	// Whiteout blend in world space
	nx = vec3(0.0, nx.y, nx.x * sign(world_n.x));
	ny = vec3(ny.x, 0.0, ny.y * sign(world_n.y));
	nz = vec3(nz.x * sign(world_n.z), nz.y, 0.0);
	return normalize(world_n + (nx * w.x + ny * w.y + nz * w.z) * normal_strength);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(v_world_nrm);
	vec3 wp = v_world_pos;
	vec3 w = triplanar_blend(wn);

	// Dual-scale triplanar sampling to break tiling completely with rich micro-detail
	vec3 alb_macro = sample_triplanar(albedo_tex, wp * triplanar_scale, w).rgb;
	vec3 alb_detail = sample_triplanar(albedo_tex, wp * detail_scale + vec3(0.37, 0.71, 0.19), w).rgb;
	vec3 alb_micro = sample_triplanar(albedo_tex, wp * 1.95 + vec3(0.13, 0.57, 0.81), w).rgb;
	vec3 albedo = mix(alb_macro, alb_macro * alb_detail * 2.05, 0.48);
	albedo = mix(albedo, albedo * alb_micro * 2.0, 0.22);

	float rough = mix(
		sample_triplanar(rough_tex, wp * triplanar_scale, w).r,
		sample_triplanar(rough_tex, wp * detail_scale, w).r,
		0.45
	);
	float ao = sample_triplanar(ao_tex, wp * triplanar_scale, w).r;

	// Sedimentary strata bands warped by 3D noise
	float n_macro = noise3(wp * 0.09);
	float n_med = noise3(wp * 0.24 + vec3(5.2, 1.3, 8.7));
	float strata_y = wp.y * 1.45 + n_macro * 2.8 + n_med * 0.65;
	float strata = 0.5 + 0.5 * sin(strata_y * 2.3);
	float dark_band = smoothstep(0.68, 0.92, sin(strata_y * 0.9 + 1.1) * 0.5 + 0.5);
	albedo *= mix(vec3(0.84, 0.88, 0.92), vec3(1.18, 1.09, 0.94), strata);
	albedo = mix(albedo, albedo * vec3(0.58, 0.55, 0.52), dark_band * 0.45);

	// Cenote lush moss on upward-facing surfaces above waterline near entrance
	float dist_cenote = length(wp.xz - cenote_center.xz);
	float cenote_mask = (1.0 - smoothstep(7.0, 22.0, dist_cenote)) * smoothstep(water_level + 0.35, water_level + 2.4, wp.y);
	float moss_slope = smoothstep(0.32, 0.78, wn.y);
	float moss_noise = smoothstep(0.34, 0.72, n_med * 0.7 + n_macro * 0.3);
	float moss = cenote_mask * moss_slope * moss_noise;
	vec3 moss_col = mix(vec3(0.11, 0.24, 0.09), vec3(0.24, 0.39, 0.14), n_macro);
	albedo = mix(albedo, moss_col, moss * 0.88);
	rough = mix(rough, 0.92, moss * 0.8);

	// Sandy silt accumulation on flat submerged floors
	float silt_mask = smoothstep(0.55, 0.88, wn.y) * smoothstep(water_level + 0.1, water_level - 1.8, wp.y);
	vec3 silt_col = mix(vec3(0.36, 0.35, 0.29), vec3(0.50, 0.47, 0.39), n_med);
	albedo = mix(albedo, silt_col, silt_mask * 0.58);

	// Biome tinting for visual identity & navigation landmarks
	float crystal_mask = 1.0 - smoothstep(8.0, 24.0, length(wp - crystal_center));
	albedo = mix(albedo, albedo * vec3(0.86, 0.82, 1.08), crystal_mask * 0.55);

	float vault_mask = 1.0 - smoothstep(6.0, 18.0, length(wp - vault_center));
	albedo = mix(albedo, albedo * vec3(1.16, 0.96, 0.74), vault_mask * 0.55);

	float bio_mask = 1.0 - smoothstep(10.0, 26.0, length(wp - bio_center));
	albedo = mix(albedo, albedo * vec3(0.68, 0.86, 1.08), bio_mask * 0.5);

	// Subtle cool tint deepening with underwater depth
	float depth = max(water_level - wp.y, 0.0);
	float depth_t = smoothstep(0.0, 34.0, depth);
	albedo = mix(albedo, albedo * vec3(0.76, 0.90, 1.05), depth_t * 0.45);

	// Wetness darkening & glossy water-film roughness near & below waterline
	float wet = 1.0 - smoothstep(water_level - 0.1, water_level + 1.5, wp.y);
	// Also dampness drips in upper caves
	float damp = max(wet, 0.25 * (1.0 - cenote_mask) * smoothstep(0.45, 0.8, n_macro));
	albedo *= mix(1.0, 0.50, wet);
	rough = mix(rough, 0.16 + n_med * 0.14, damp * 0.84);
	float specular_amt = mix(0.48, 0.82, wet);

	// World-space perturbed normal (crisp multi-scale wet karst detail under headlamp!)
	vec3 world_n_macro = unpack_normal_triplanar(normal_tex, wp * triplanar_scale, w, wn);
	vec3 world_n_fine = unpack_normal_triplanar(normal_tex, wp * detail_scale, w, wn);
	vec3 final_wn = normalize(mix(world_n_macro, world_n_fine, 0.48));
	NORMAL = normalize((VIEW_MATRIX * vec4(final_wn, 0.0)).xyz);

	// Emission accumulator
	vec3 emit = vec3(0.0);

	// Animated underwater caustics (projected from above)
	if (wp.y < water_level) {
		vec2 c_uv1 = wp.xz * 0.11 + vec2(TIME * 0.025, TIME * 0.017) + wp.y * 0.018;
		vec2 c_uv2 = wp.xz * 0.15 - vec2(TIME * 0.021, -TIME * 0.029) - wp.y * 0.012;
		float c1 = texture(caustics_tex, c_uv1).r;
		float c2 = texture(caustics_tex, c_uv2).r;
		float caust = pow(clamp(c1 * 0.65 + c2 * 0.65, 0.0, 1.0), 1.6);

		// Ghost-faint moonlit caustics right beneath the cenote skylight only
		float sun_cone = 1.0 - smoothstep(3.5, 13.0, dist_cenote);
		float shallow_fade = 1.0 - smoothstep(0.0, 10.0, depth);
		float up_facing = smoothstep(-0.2, 0.8, wn.y);
		vec3 caustic_sun = vec3(0.22, 0.65, 0.82) * caust * sun_cone * shallow_fade * up_facing * 0.085;

		// Whisper-faint shimmer in Crystal Cathedral pool
		float cry_pool = (1.0 - smoothstep(4.0, 12.0, length(wp.xz - crystal_center.xz))) * (1.0 - smoothstep(0.0, 10.0, depth));
		vec3 caustic_cry = vec3(0.45, 0.32, 0.85) * caust * cry_pool * up_facing * 0.04;

		emit += caustic_sun + caustic_cry;
	}

	// Bioluminescent mineral veins in the deep grotto
	if (bio_mask > 0.01) {
		float vein_field = abs(sin(wp.x * 0.55 + n_macro * 4.0) * cos(wp.z * 0.48 + n_med * 3.5));
		float veins = smoothstep(0.84, 0.98, 1.0 - vein_field);
		float pulse = 0.7 + 0.3 * sin(TIME * 1.4 + wp.x * 0.35 + wp.z * 0.25);
		vec3 bio_col = mix(vec3(0.05, 0.95, 0.85), vec3(0.28, 0.45, 1.0), n_macro);
		emit += bio_col * veins * bio_mask * pulse * 0.28;
	}

	// Subtle quartz sparkle in Crystal Cathedral
	if (crystal_mask > 0.01) {
		float spk = pow(noise3(wp * 5.2), 10.0) * crystal_mask;
		emit += vec3(0.82, 0.55, 1.0) * spk * 0.52;
	}

	// Global acoustic sonar ping sweep
	if (sonar_strength > 0.005 && sonar_radius > 0.0) {
		float d = length(wp - sonar_origin);
		float ring = exp(-abs(d - sonar_radius) * 0.75);
		float trail = smoothstep(sonar_radius - 14.0, sonar_radius, d) * (1.0 - smoothstep(sonar_radius, sonar_radius + 1.0, d));
		float topo_y = pow(0.5 + 0.5 * cos(wp.y * 3.14159 * 1.5), 16.0);
		float topo_x = pow(0.5 + 0.5 * cos(wp.x * 1.2), 20.0);
		float topo_z = pow(0.5 + 0.5 * cos(wp.z * 1.2), 20.0);
		float grid = max(topo_y, max(topo_x, topo_z) * 0.45);
		vec3 ping_col = mix(vec3(0.10, 0.92, 1.0), vec3(0.35, 1.0, 0.78), smoothstep(water_level - 10.0, water_level + 4.0, wp.y));
		emit += ping_col * (ring * 1.45 + trail * grid * 1.15) * sonar_strength;
	}

	ALBEDO = albedo;
	ROUGHNESS = clamp(rough, 0.14, 0.96);
	SPECULAR = specular_amt;
	METALLIC = 0.0;
	AO = mix(1.0, ao, 0.75);
	AO_LIGHT_AFFECT = 0.55;
	EMISSION = emit;
}
