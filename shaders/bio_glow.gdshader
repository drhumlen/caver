shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.08, 0.22, 0.34);
uniform vec3 glow_color : source_color = vec3(0.08, 0.98, 0.86);
uniform float pulse_speed = 1.5;
uniform float phase = 0.0;
uniform float intensity = 2.0;

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.0);
	float pulse = 0.72 + 0.28 * sin(TIME * pulse_speed + phase);
	ALBEDO = base_color;
	ROUGHNESS = 0.38;
	EMISSION = glow_color * (0.45 + rim * 1.15) * intensity * pulse;
}
