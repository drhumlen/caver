shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.06, 0.14, 0.18);
uniform vec3 tip_color : source_color = vec3(0.18, 0.90, 0.84);
uniform float sway_amount = 0.08;
uniform float sway_speed = 1.1;
uniform float glow_intensity = 1.0; // kept for uniform compatibility
uniform float pulse_speed = 0.95;
uniform float phase = 0.0;

varying float v_height;
varying vec3 v_local_pos;

void vertex() {
	v_height = clamp(VERTEX.y * 0.55, 0.0, 1.0);
	v_local_pos = VERTEX;
	float t = TIME * sway_speed + phase;
	VERTEX.x += sin(t + VERTEX.y * 2.2) * sway_amount * v_height * v_height;
	VERTEX.z += cos(t * 0.85 + VERTEX.x * 2.0) * sway_amount * 0.7 * v_height * v_height;
}

void fragment() {
	// ZERO self-emission! Purely dark in darkness — bursts into wet pearlescent
	// iridescence the instant a headlamp or glowstick hits it.
	float ndv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.0);
	float shimmer = 0.5 + 0.5 * sin(v_local_pos.x * 24.0 + v_local_pos.y * 18.0 + TIME * 0.9 + phase);
	vec3 irid = mix(tip_color, vec3(0.95, 0.82, 1.0), fresnel * 0.65 + shimmer * 0.25);

	ALBEDO = mix(base_color, irid * 1.25, v_height * 0.75 + fresnel * 0.55);
	METALLIC = 0.38 + fresnel * 0.35;
	ROUGHNESS = 0.14 + (1.0 - shimmer) * 0.12;
	SPECULAR = 1.0;
	CLEARCOAT = 0.95;
	CLEARCOAT_ROUGHNESS = 0.08;
	RIM = 0.9;
	RIM_TINT = 0.85;
	EMISSION = vec3(0.0);
}
