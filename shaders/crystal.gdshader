shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;

uniform sampler2D crystal_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 base_color : source_color = vec3(0.64, 0.32, 0.96);
uniform vec3 glow_color : source_color = vec3(0.76, 0.42, 1.0);
uniform float emission_strength = 0.0; // kept for uniform compatibility

varying float v_height;
varying vec3 v_world_pos;

void vertex() {
	v_height = clamp(VERTEX.y * 0.35 + 0.25, 0.0, 1.0);
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// ZERO self-emission! Deep dark quartz in shadow — dazzling prismatic violet/aqua
	// facet glints and iridescent sheen whenever real light sweeps across it.
	NORMAL_MAP = texture(crystal_normal, UV * 1.6).rgb;
	NORMAL_MAP_DEPTH = 0.65;

	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.2);
	vec3 shift = mix(base_color, glow_color * 1.4, fresnel * 0.85);
	float glint = pow(0.5 + 0.5 * sin(v_world_pos.x * 9.0 + v_world_pos.y * 11.0 + v_world_pos.z * 7.0 + ndv * 14.0), 8.0);

	ALBEDO = mix(base_color * 0.45, shift, v_height) + vec3(0.95, 0.92, 1.0) * glint * 0.45;
	ROUGHNESS = 0.04;
	METALLIC = 0.68 + fresnel * 0.28;
	SPECULAR = 1.0;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.03;
	RIM = 1.0;
	RIM_TINT = 0.9;
	EMISSION = vec3(0.0);
}
