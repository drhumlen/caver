shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Procedural multi-layered realistic flickering campfire/torch flame.
// Uses rising warped fBM tongues, white-hot core, golden mid-body, deep orange edge,
// and smoky crimson tips with organic soft alpha fade.

uniform float time_offset : hint_range(0.0, 100.0) = 0.0;
uniform float intensity : hint_range(0.5, 4.0) = 2.6;
uniform vec3 core_color : source_color = vec3(1.0, 0.94, 0.72);
uniform vec3 mid_color : source_color = vec3(1.0, 0.56, 0.12);
uniform vec3 tip_color : source_color = vec3(0.85, 0.16, 0.02);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p = rot * p * 2.05;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	// UV: x in [0,1], y in [0,1] where y=0 is TOP of flame quad, y=1 is BASE
	vec2 uv = UV;
	float y_up = 1.0 - uv.y; // 0 at base -> 1 at tip
	float cx = (uv.x - 0.5) * 2.0; // -1..1

	float t = TIME * 3.1 + time_offset;
	// Rising turbulent wind warp stronger toward the tip
	float warp_x = (fbm(vec2(uv.x * 2.4, y_up * 2.6 - t * 1.15)) - 0.5) * (0.28 + 0.95 * y_up);
	float sway = sin(t * 2.2 + y_up * 4.5) * 0.14 * y_up * y_up;
	float px = cx + warp_x + sway;

	// Natural teardrop envelope tapering sharply to flickering licking tongues at top
	float width = mix(0.68, 0.04, pow(y_up, 0.78)) * (0.85 + 0.35 * fbm(vec2(y_up * 2.0 - t, time_offset)));
	float body = 1.0 - smoothstep(width * 0.35, max(width, 0.02), abs(px));

	// Vertical base round-off & ragged rising tongue erosion
	float base_mask = smoothstep(0.0, 0.16, y_up);
	float tongue_n = fbm(vec2(px * 2.6, y_up * 3.4 - t * 1.65));
	float tip_mask = smoothstep(1.0, 0.32, y_up + (tongue_n - 0.45) * 0.52);

	float flame = clamp(body * base_mask * tip_mask, 0.0, 1.0);
	flame = pow(flame, 1.15);

	// Hot blue-white base / pale yellow heart -> vibrant amber -> crimson tip
	float core_zone = smoothstep(0.55, 0.95, flame) * smoothstep(0.62, 0.08, y_up);
	vec3 col = mix(tip_color, mid_color, smoothstep(0.05, 0.55, flame * (1.1 - y_up * 0.65)));
	col = mix(col, core_color, core_zone);
	// Subtle realistic incandescent flicker
	float flick = 0.88 + 0.12 * sin(t * 5.7) * cos(t * 9.3 + time_offset);

	ALBEDO = col * intensity * flick;
	ALPHA = flame * 0.96;
}
