shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.06, 0.16, 0.24);
uniform vec3 tip_color : source_color = vec3(0.16, 0.96, 0.88);
uniform float sway_amount = 0.08;
uniform float sway_speed = 1.1;
uniform float glow_intensity = 1.05;
uniform float pulse_speed = 0.95;
uniform float phase = 0.0;

varying float v_height;

void vertex() {
	v_height = clamp(VERTEX.y * 0.55, 0.0, 1.0);
	float t = TIME * sway_speed + phase;
	VERTEX.x += sin(t + VERTEX.y * 2.2) * sway_amount * v_height * v_height;
	VERTEX.z += cos(t * 0.85 + VERTEX.x * 2.0) * sway_amount * 0.7 * v_height * v_height;
}

void fragment() {
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.2);
	float pulse = 0.76 + 0.24 * sin(TIME * pulse_speed + phase + v_height * 2.4);
	// Subtle organic polyp speckle
	float polyp = 0.85 + 0.15 * sin(VERTEX.x * 28.0) * cos(VERTEX.z * 28.0 + VERTEX.y * 24.0);

	vec3 col = mix(base_color, tip_color * 0.75, v_height);
	ALBEDO = col;
	ROUGHNESS = 0.42;
	SPECULAR = 0.55;
	EMISSION = tip_color * (0.22 + v_height * 0.85 + fresnel * 0.95) * glow_intensity * pulse * polyp;
}
