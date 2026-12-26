shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

uniform sampler2D water_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

uniform float wave_speed = 0.022;
uniform float wave_scale = 0.22;
uniform float radius = 14.0;
uniform float refract_strength = 0.032;
uniform vec3 layer_tint : source_color = vec3(0.42, 0.72, 0.78);

varying vec3 v_world_pos;
varying vec2 v_local_xz;

void vertex() {
	float t = TIME;
	float w = sin(VERTEX.x * 0.42 + t * 0.9) * 0.08 + cos(VERTEX.z * 0.38 - t * 0.72) * 0.07;
	VERTEX.y += w;
	v_local_xz = VERTEX.xz;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Soft radial falloff so edges melt seamlessly inside dark cave rock
	float r_norm = length(v_local_xz) / max(radius, 0.1);
	float edge_fade = 1.0 - smoothstep(0.55, 1.0, r_norm);
	if (edge_fade <= 0.005) {
		discard;
	}

	vec2 uv1 = v_world_pos.xz * wave_scale + vec2(TIME * wave_speed, TIME * wave_speed * 0.52);
	vec2 uv2 = v_world_pos.xz * (wave_scale * 1.48) + vec2(-TIME * wave_speed * 0.65, TIME * wave_speed * 0.78);
	vec3 n1 = texture(water_normal, uv1).rgb * 2.0 - 1.0;
	vec3 n2 = texture(water_normal, uv2).rgb * 2.0 - 1.0;
	vec3 tn = normalize(vec3((n1.xy + n2.xy) * 0.62, 1.0));
	vec3 wn = normalize(vec3(tn.x, 1.0, tn.y));
	if (!FRONT_FACING) {
		wn = -wn;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	vec3 view_dir = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float ndv = clamp(abs(dot(wn, view_dir)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.8);

	// Surreal oily density-layer refraction of whatever lies behind/below
	vec2 shift = tn.xy * refract_strength * (0.55 + fresnel * 1.35);
	vec3 bg_sharp = texture(screen_tex, clamp(SCREEN_UV + shift, vec2(0.002), vec2(0.998))).rgb;
	vec3 bg_blur = texture(screen_tex, clamp(SCREEN_UV - shift * 0.6, vec2(0.002), vec2(0.998)), 2.2).rgb;
	vec3 bg = mix(bg_sharp, bg_blur, clamp(0.28 + fresnel * 0.45, 0.0, 0.72));

	// Zero self-emission! Pure refracted glassy sheen responding to real light
	vec3 sheen = mix(bg, bg * layer_tint * 1.35 + layer_tint * 0.04, clamp(0.25 + fresnel * 0.55, 0.0, 0.85));
	ALBEDO = sheen;
	EMISSION = vec3(0.0);
	ROUGHNESS = 0.08;
	SPECULAR = 0.82;
	METALLIC = 0.14;
	ALPHA = edge_fade * clamp(0.22 + fresnel * 0.52, 0.0, 0.72);
}
