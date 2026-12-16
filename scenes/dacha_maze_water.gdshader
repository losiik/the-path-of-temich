shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform vec2 ripple_at = vec2(-999.0);
uniform float ripple_age = 2.0;
varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = world_xz;
	float wave_a = sin(dot(p, vec2(16.0, 7.0)) - TIME * 1.8);
	float wave_b = cos(dot(p, vec2(7.0, -21.0)) + TIME * 2.1);
	float distance_to_step = distance(p, ripple_at);
	float ring = sin(distance_to_step * 49.0 - ripple_age * 27.0)
		* exp(-abs(distance_to_step - ripple_age * 0.62) * 14.0)
		* max(1.0 - ripple_age, 0.0);
	float edge = smoothstep(0.0, 0.31, COLOR.a);
	float sparkle = pow(max(wave_a * 0.48 + wave_b * 0.52, 0.0), 9.0);
	float fresnel = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.7);
	ALBEDO = mix(vec3(0.05, 0.075, 0.064), vec3(0.19, 0.225, 0.20), fresnel * 0.55);
	ROUGHNESS = 0.29;
	SPECULAR = 0.74;
	NORMAL_MAP = vec3(0.5 + wave_a * 0.050 + ring * 0.06, 0.5 + wave_b * 0.049, 1.0);
	NORMAL_MAP_DEPTH = 0.63;
	EMISSION = vec3(0.16, 0.18, 0.15) * (sparkle * 0.14 + max(ring, 0.0) * 0.26);
	ALPHA = edge * (0.50 + fresnel * 0.24);
}
