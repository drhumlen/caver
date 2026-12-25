shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.008, 0.018, 0.048);
uniform vec3 horizon_color : source_color = vec3(0.026, 0.068, 0.112);
uniform vec3 aurora_a : source_color = vec3(0.08, 0.78, 0.50);
uniform vec3 aurora_b : source_color = vec3(0.10, 0.48, 0.86);
uniform vec3 aurora_c : source_color = vec3(0.42, 0.20, 0.78);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// Smooth periodic 2D wave turbulence (C-infinity smooth, zero grid seams!)
float wave_noise(vec2 p) {
	float v = 0.0;
	v += sin(p.x * 1.13 + sin(p.y * 0.87 + 1.4)) * 0.50;
	v += sin(p.x * 2.17 - p.y * 1.63 + 2.1) * 0.28;
	v += sin(p.x * 4.31 + p.y * 3.07 - 0.8) * 0.14;
	v += sin(p.x * 7.89 - p.y * 5.41 + 3.2) * 0.08;
	return v * 0.5 + 0.5;
}

// Soft vertical aurora curtain ribbon rendered in seamless 3D sky coordinates (zero wrap seam!)
float aurora_curtain(vec3 dir, float t, float base_el, float az_freq, float phase, float tilt) {
	float az = atan(dir.x, dir.z);
	// Use normalized horizontal direction + exact integer harmonics of az so -PI == +PI seamlessly!
	vec2 hdir = normalize(dir.xz + vec2(1e-5, 1e-5));
	float warp = wave_noise(hdir * az_freq + vec2(t * 0.07 + phase, dir.y * 1.6 - t * 0.04));
	float crest = base_el + sin(az * az_freq + phase + t * 0.09) * 0.11 + (warp - 0.5) * 0.20 + sin(az + tilt) * 0.07;

	// Asymmetric vertical curtain profile: crisp lower edge fading softly high upward!
	float dy = dir.y - crest;
	float lower_fade = smoothstep(-0.08, 0.04, dy);
	float upper_fade = exp(-max(dy, 0.0) * 5.2);
	float curtain = lower_fade * upper_fade;

	// Gentle vertical shimmering rays along the curtain using exact integer harmonics (zero seam!)
	float f1 = round(az_freq * 8.0);
	float f2 = round(az_freq * 14.0);
	float rays = 0.62 + 0.38 * sin(az * f1 + warp * 5.0 - t * 0.35 + phase);
	float rays2 = 0.72 + 0.28 * sin(az * f2 - warp * 3.5 + t * 0.22);
	return curtain * rays * rays2;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, 0.0, 1.0);

	// Rich serene midnight starlight gradient
	vec3 col = mix(horizon_color, zenith_color, pow(up, 0.52));

	if (dir.y > -0.02) {
		float sky_mask = smoothstep(-0.02, 0.06, dir.y);

		// Multi-scale crisp twinkling stars
		vec2 s_uv = dir.xz / (max(dir.y, 0.0) + 0.30);
		vec2 g1 = floor(s_uv * 38.0);
		vec2 f1 = fract(s_uv * 38.0) - 0.5;
		float r1 = hash21(g1);
		if (r1 > 0.915) {
			vec2 off = (vec2(hash21(g1 + 7.1), hash21(g1 + 19.3)) - 0.5) * 0.64;
			float d = length(f1 - off);
			float tw = 0.72 + 0.28 * sin(TIME * (1.4 + r1 * 2.8) + r1 * 48.0);
			float star = smoothstep(0.11, 0.0, d) * tw;
			vec3 sc = mix(vec3(0.88, 0.94, 1.0), vec3(1.0, 0.90, 0.74), hash21(g1 + 31.7));
			col += sc * star * 1.85 * smoothstep(0.01, 0.16, dir.y);
		}

		// Secondary finer starfield
		vec2 g2 = floor(s_uv * 82.0);
		vec2 f2 = fract(s_uv * 82.0) - 0.5;
		float r2 = hash21(g2 + 53.0);
		if (r2 > 0.935) {
			float d2 = length(f2);
			float tw2 = 0.65 + 0.35 * sin(TIME * (1.8 + r2 * 2.4) + r2 * 60.0);
			col += vec3(0.76, 0.88, 1.0) * smoothstep(0.13, 0.0, d2) * tw2 * 0.90 * smoothstep(0.02, 0.22, dir.y);
		}

		// Subtle milky-sky atmospheric veil
		float milky = exp(-pow(abs(dir.x * 0.6 + dir.z * 0.4 + 0.12), 2.0) * 5.0) * smoothstep(0.03, 0.32, dir.y);
		col += vec3(0.018, 0.042, 0.075) * milky;

		// Layered silky emerald / cyan / violet northern-lights curtains wrapping the sky
		float t = TIME;
		float c1 = aurora_curtain(dir, t, 0.24, 2.0, 0.4, 0.6);
		float c2 = aurora_curtain(dir, t * 0.82, 0.44, 3.0, 2.1, -0.8);
		float c3 = aurora_curtain(dir, t * 0.70, 0.32, 1.0, 3.8, 1.9);

		vec3 col1 = mix(aurora_a, aurora_b, smoothstep(0.22, 0.68, dir.y));
		vec3 col2 = mix(aurora_b, aurora_c, smoothstep(0.32, 0.82, dir.y));
		vec3 col3 = mix(aurora_a, aurora_c, smoothstep(0.26, 0.78, dir.y));

		vec3 aurora = col1 * c1 * 0.78 + col2 * c2 * 0.56 + col3 * c3 * 0.48;
		col += aurora * sky_mask;
	}

	if (dir.y < 0.0) {
		col = mix(horizon_color * 0.55, vec3(0.006, 0.014, 0.026), clamp(-dir.y * 3.5, 0.0, 1.0));
	}

	COLOR = col;
}
