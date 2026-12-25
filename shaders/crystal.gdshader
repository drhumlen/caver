shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;

uniform sampler2D crystal_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 base_color : source_color = vec3(0.64, 0.32, 0.96);
uniform vec3 glow_color : source_color = vec3(0.76, 0.42, 1.0);
uniform float emission_strength = 1.6;

varying float v_height;

void vertex() {
	v_height = clamp(VERTEX.y * 0.35 + 0.25, 0.0, 1.0);
}

void fragment() {
	vec3 n_map = texture(crystal_normal, UV * 1.5).rgb * 2.0 - 1.0;
	NORMAL_MAP = texture(crystal_normal, UV * 1.5).rgb;
	NORMAL_MAP_DEPTH = 0.55;

	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.8);
	float pulse = 0.85 + 0.15 * sin(TIME * 1.6 + v_height * 4.0 + n_map.x * 2.0);

	ALBEDO = mix(base_color * 0.55, base_color * 1.35, v_height);
	ROUGHNESS = 0.08;
	METALLIC = 0.18;
	SPECULAR = 0.95;
	EMISSION = glow_color * (0.35 + v_height * 0.65 + fresnel * 1.2) * emission_strength * pulse;
}
