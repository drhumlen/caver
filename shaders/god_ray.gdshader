shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, fog_disabled;

uniform vec3 beam_color : source_color = vec3(0.55, 0.92, 1.0);
uniform float intensity = 0.18;

void fragment() {
	float v = UV.y; // 0 = top, 1 = bottom
	float fade_ends = smoothstep(0.0, 0.16, v) * smoothstep(1.0, 0.12, v);
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge_fade = pow(ndv, 1.85);
	float shimmer = 0.72 + 0.28 * sin(UV.x * 24.0 + TIME * 0.45) * cos(v * 9.0 - TIME * 0.35);
	float alpha = fade_ends * edge_fade * shimmer * intensity;
	ALBEDO = beam_color * alpha;
	ALPHA = alpha;
}
