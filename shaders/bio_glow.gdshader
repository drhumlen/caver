shader_type spatial;
render_mode cull_back, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.08, 0.20, 0.28);
uniform vec3 glow_color : source_color = vec3(0.18, 0.92, 0.86);
uniform float pulse_speed = 1.5;
uniform float phase = 0.0;
uniform float intensity = 0.0; // kept for uniform compatibility

void fragment() {
	// ZERO self-emission! Wet velvet pearlescent caps that gleam under headlamps/glowsticks.
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndv, 2.0);
	ALBEDO = mix(base_color, glow_color * 1.15, rim * 0.82);
	ROUGHNESS = 0.16;
	METALLIC = 0.32 + rim * 0.28;
	SPECULAR = 1.0;
	CLEARCOAT = 0.95;
	CLEARCOAT_ROUGHNESS = 0.06;
	RIM = 1.0;
	RIM_TINT = 0.88;
	EMISSION = vec3(0.0);
}
