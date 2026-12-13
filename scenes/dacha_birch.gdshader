shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 trunk;

void vertex() {
	trunk = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = vec2(trunk.x * 0.83 + trunk.z * 0.52, trunk.y);
	vec3 bark = texture(grain, uv).rgb;
	float marks = texture(grain, uv * vec2(1.65, 6.7)).r;
	float dark = smoothstep(0.027, 0.071, marks + bark.r * 0.15);
	float scar = texture(grain, uv * vec2(3.2, 1.45)).r;
	dark *= smoothstep(0.018, 0.046, scar + marks * 0.075);
	float base = smoothstep(0.05, 0.85, trunk.y + bark.g * 2.0);
	ALBEDO = mix(bark * 0.25, vec3(0.5, 0.49, 0.47) * (0.47 + 2.1 * bark.r), dark * (0.27 + base * 0.73));
	ROUGHNESS = 0.94;
}
