shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec3 cone_color : source_color = vec3(0.75, 0.94, 1.0);
uniform float intensity = 0.09;

void fragment() {
	float v = UV.y;
	float fade = smoothstep(0.0, 0.08, v) * pow(1.0 - v, 2.2);
	float ndv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = pow(ndv, 2.1);
	float a = fade * edge * intensity;
	ALBEDO = cone_color * a;
	ALPHA = a;
}
