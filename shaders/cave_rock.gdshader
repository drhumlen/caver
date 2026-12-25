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

// Seed-driven biome / theme uniforms
uniform vec3 rock_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float moss_amount = 0.85;
uniform float snow_amount = 0.0;
uniform float ice_amount = 0.0;
uniform vec3 silt_tint : source_color = vec3(0.42, 0.40, 0.33);

// Light-reactive underwater mysterious shimmer (ZERO self-glow in darkness!)
uniform float shimmer_strength = 0.0;
uniform int shimmer_pattern = 0; // 0=voronoi cells, 1=ripple rings, 2=prism lattice, 3=spiral veins
uniform vec3 shimmer_color_a : source_color = vec3(0.12, 0.95, 0.88);
uniform vec3 shimmer_color_b : source_color = vec3(0.58, 0.36, 1.0);
uniform float shimmer_scale = 0.68;
uniform float shimmer_seed = 0.0;

// Biome centers (kept synced with cave_sdf.gd)
uniform vec3 cenote_center = vec3(0.0, 2.0, 0.0);
uniform vec3 bio_center = vec3(-8.0, -49.5, -50.0);
uniform vec3 crystal_center = vec3(24.0, -2.0, -32.0);
uniform vec3 vault_center = vec3(37.0, -15.0, -11.0);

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

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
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

// Fast 3D Voronoi edge distance for mysterious crystalline/cellular underwater patterns
float voronoi_edge(vec3 p) {
	vec3 n = floor(p);
	vec3 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int k = -1; k <= 1; k++) {
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec3 g = vec3(float(i), float(j), float(k));
				vec3 o = hash33(n + g);
				vec3 r = g + o - f;
				float d = dot(r, r);
				if (d < d1) {
					d2 = d1;
					d1 = d;
				} else if (d < d2) {
					d2 = d;
				}
			}
		}
	}
	return sqrt(d2) - sqrt(d1);
}

// Mysterious underwater shimmering pattern mask (returns intensity 0..1 & color mix 0..1)
vec2 eval_shimmer_pattern(vec3 wp, float t) {
	vec3 p = wp * shimmer_scale + vec3(shimmer_seed, shimmer_seed * 0.43, -shimmer_seed * 0.71);
	if (shimmer_pattern == 0) {
		// Fine jewel-like Voronoi cellular filigree
		float e = voronoi_edge(p);
		float web = smoothstep(0.082, 0.010, e);
		float pulse = 0.72 + 0.28 * sin(t * 1.15 + dot(wp, vec3(0.45, 0.3, -0.35)));
		return vec2(clamp(web * pulse, 0.0, 1.0), 0.5 + 0.5 * sin(p.x * 0.7 + p.y * 0.9 - t * 0.5));
	} else if (shimmer_pattern == 1) {
		// Sacred concentric ripple interference rings
		float w1 = sin(length(p.xz) * 2.8 + p.y * 1.6 - t * 0.75);
		float w2 = sin(length(p.xy + vec2(2.3, -1.7)) * 2.4 - t * 0.58);
		float ring = pow(max(0.5 + 0.5 * (w1 * w2), 0.0), 10.0);
		float fine = pow(max(0.5 + 0.5 * sin((p.x + p.y - p.z) * 3.8 + t * 0.6), 0.0), 14.0);
		return vec2(clamp(ring * 1.0 + fine * 0.45, 0.0, 1.0), 0.5 + 0.5 * w1);
	} else if (shimmer_pattern == 2) {
		// Crystalline frost / prism diamond lattice
		vec3 fp = abs(fract(p * 0.85) - 0.5);
		float d = min(abs(fp.x - fp.y), min(abs(fp.y - fp.z), abs(fp.z - fp.x)));
		float facets = smoothstep(0.042, 0.006, d);
		float glint = smoothstep(0.66, 0.96, noise3(p * 3.6 + t * 0.22));
		return vec2(clamp(facets * 0.88 + glint * 0.48, 0.0, 1.0), fract(noise3(p * 1.6) + t * 0.06));
	} else {
		// Delicate swirling biomineral spiral strata veins
		float warp = noise3(p * 0.9) * 3.2;
		float v1 = abs(sin(p.y * 2.2 + warp + sin(p.x * 0.9 - p.z * 0.8) * 1.6));
		float v2 = abs(cos(p.x * 1.7 + p.z * 1.5 - warp * 0.85 + t * 0.20));
		float vein = smoothstep(0.10, 0.012, v1) * 0.82 + smoothstep(0.08, 0.010, v2) * 0.58;
		return vec2(clamp(vein, 0.0, 1.0), 0.5 + 0.5 * sin(warp * 2.0 + t * 0.45));
	}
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

	// Apply per-seed biome rock tint!
	albedo *= rock_tint;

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

	// Cenote / outside lush moss (driven by theme moss_amount)
	float dist_cenote = length(wp.xz - cenote_center.xz);
	float dist_out = length(wp.xz - vec2(0.0, 28.0));
	float surface_zone = max(1.0 - smoothstep(7.0, 22.0, dist_cenote), 1.0 - smoothstep(10.0, 24.0, dist_out));
	float cenote_mask = surface_zone * smoothstep(water_level + 0.35, water_level + 2.4, wp.y);
	float moss_slope = smoothstep(0.32, 0.78, wn.y);
	float moss_noise = smoothstep(0.30, 0.70, n_med * 0.7 + n_macro * 0.3);
	float moss = cenote_mask * moss_slope * moss_noise * moss_amount;
	vec3 moss_col = mix(vec3(0.14, 0.34, 0.11), vec3(0.32, 0.52, 0.18), n_macro);
	albedo = mix(albedo, moss_col, moss * 0.90);
	rough = mix(rough, 0.92, moss * 0.8);

	// Snow accumulation on upward-facing dry surfaces in cold/glacial caves!
	if (snow_amount > 0.01) {
		float snow_zone = max(
			1.0 - smoothstep(12.0, 28.0, dist_out),
			1.0 - smoothstep(6.0, 18.0, dist_cenote)
		);
		float dry_mask = smoothstep(water_level + 0.25, water_level + 1.8, wp.y);
		float snow_slope = smoothstep(0.35, 0.78, wn.y);
		float snow_patch = smoothstep(0.22, 0.65, n_med * 0.6 + n_macro * 0.4 + 0.18 * snow_amount);
		float snow = snow_zone * dry_mask * snow_slope * snow_patch * snow_amount;
		vec3 snow_col = mix(vec3(0.68, 0.78, 0.88), vec3(0.92, 0.96, 1.0), n_med);
		albedo = mix(albedo, snow_col, snow * 0.94);
		rough = mix(rough, 0.72, snow * 0.85);
	}

	// Frosty translucent ice glaze coating walls & ceilings in cold caves!
	if (ice_amount > 0.01) {
		float ice_patch = smoothstep(0.36, 0.74, n_macro * 0.6 + n_med * 0.4) * ice_amount;
		float upper_ice = max(smoothstep(-0.3, 0.7, -wn.y) * 0.6, smoothstep(water_level - 4.0, water_level + 6.0, wp.y) * 0.55);
		float ice_mask = clamp(ice_patch * (0.45 + upper_ice), 0.0, 1.0);
		vec3 ice_col = mix(vec3(0.46, 0.70, 0.90), vec3(0.74, 0.90, 1.0), n_med);
		albedo = mix(albedo, ice_col, ice_mask * 0.58);
		rough = mix(rough, 0.07, ice_mask * 0.92);
	}

	// Sandy / mineral silt accumulation on flat submerged floors
	float silt_mask = smoothstep(0.55, 0.88, wn.y) * smoothstep(water_level + 0.1, water_level - 1.8, wp.y);
	vec3 silt_col = mix(silt_tint * 0.84, silt_tint * 1.18, n_med);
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
	float damp = max(wet, 0.25 * (1.0 - cenote_mask) * smoothstep(0.45, 0.8, n_macro));
	albedo *= mix(1.0, 0.50, wet);
	rough = mix(rough, 0.16 + n_med * 0.14, damp * 0.84);
	float specular_amt = mix(0.48, 0.82, wet);

	// World-space perturbed normal (crisp multi-scale wet karst detail under headlamp!)
	vec3 world_n_macro = unpack_normal_triplanar(normal_tex, wp * triplanar_scale, w, wn);
	vec3 world_n_fine = unpack_normal_triplanar(normal_tex, wp * detail_scale, w, wn);
	vec3 final_wn = normalize(mix(world_n_macro, world_n_fine, 0.48));
	NORMAL = normalize((VIEW_MATRIX * vec4(final_wn, 0.0)).xyz);

	// Emission accumulator (ONLY active sonar ping emits; rock itself is never self-lit!)
	vec3 emit = vec3(0.0);
	float metallic_glint = 0.0;

	// Reflective mineral veins in the deep grotto (zero glow on their own — sparkle in real light!)
	if (bio_mask > 0.01) {
		float vein_field = abs(sin(wp.x * 0.55 + n_macro * 4.0) * cos(wp.z * 0.48 + n_med * 3.5));
		float veins = smoothstep(0.84, 0.98, 1.0 - vein_field) * bio_mask;
		vec3 vein_tint = mix(vec3(0.28, 0.88, 0.86), vec3(0.42, 0.58, 0.96), n_macro);
		albedo = mix(albedo, vein_tint, veins * 0.65);
		rough = mix(rough, 0.06, veins * 0.95);
		metallic_glint = max(metallic_glint, veins * 0.92);
	}

	// Reflective quartz flecks in Crystal Cathedral (catch headlamp/glowstick highlights!)
	if (crystal_mask > 0.01) {
		float spk = smoothstep(0.68, 0.92, noise3(wp * 5.2)) * crystal_mask;
		albedo = mix(albedo, vec3(0.84, 0.66, 1.0), spk * 0.72);
		rough = mix(rough, 0.04, spk * 0.95);
		metallic_glint = max(metallic_glint, spk * 0.96);
	}

	// Underwater shimmer pattern makes etched ridges glossy/metallic so real lights flash across them!
	if (shimmer_strength > 0.01 && wp.y < water_level - 0.15) {
		float sub_fade = smoothstep(water_level - 0.15, water_level - 1.6, wp.y);
		vec2 sp = eval_shimmer_pattern(wp, TIME);
		float m = sp.x * sub_fade * clamp(shimmer_strength, 0.0, 1.0);
		vec3 sc = mix(shimmer_color_a, shimmer_color_b, sp.y);
		albedo = mix(albedo, sc * 0.35, m * 0.28);
		rough = mix(rough, 0.06, m * 0.88);
		metallic_glint = max(metallic_glint, m * 0.72);
		specular_amt = max(specular_amt, mix(specular_amt, 1.0, m));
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
	ROUGHNESS = clamp(rough, 0.04, 0.96);
	SPECULAR = specular_amt;
	METALLIC = metallic_glint;
	AO = mix(1.0, ao, 0.75);
	AO_LIGHT_AFFECT = 0.55;
	EMISSION = emit;
}

void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	float att = ATTENUATION;
	// Standard PBR diffuse (Godot 4 multiplies DIFFUSE_LIGHT by ALBEDO automatically!)
	DIFFUSE_LIGHT += LIGHT_COLOR * ndl * att * (1.0 / PI);

	vec3 h = normalize(LIGHT + VIEW);
	float ndh = max(dot(NORMAL, h), 0.0);
	float shininess = mix(64.0, 8.0, ROUGHNESS * ROUGHNESS);
	float spec = pow(ndh, shininess) * SPECULAR_AMOUNT * (0.04 + 0.48 * pow(1.0 - max(dot(VIEW, h), 0.0), 4.0));
	SPECULAR_LIGHT += LIGHT_COLOR * min(spec, 0.65) * ndl * att * 0.65;

	// Vivid retro-reflective iridescent shimmer UNDERWATER — STRICTLY zero in darkness!
	if (shimmer_strength > 0.01 && att > 0.001 && ndl > 0.001 && v_world_pos.y < water_level - 0.15) {
		float sub_fade = smoothstep(water_level - 0.15, water_level - 1.6, v_world_pos.y);
		vec2 sp = eval_shimmer_pattern(v_world_pos, TIME);
		float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		float fresnel = pow(1.0 - ndv, 2.5);
		float iri_t = clamp(sp.y + fresnel * 0.55 + 0.2 * sin(TIME * 0.9 + dot(v_world_pos, vec3(0.3, 0.2, 0.4))), 0.0, 1.0);
		vec3 iri_col = mix(shimmer_color_a, shimmer_color_b, iri_t);
		// Shimmer sparkles vividly in jewel tones where headlamp or glowstick hits — no white blowout!
		float flare = sp.x * sub_fade * shimmer_strength * att * ndl * (0.20 + 0.85 * fresnel + 0.55 * pow(ndh, 14.0));
		SPECULAR_LIGHT += iri_col * LIGHT_COLOR * min(flare * 0.52, 1.65);
	}
}
