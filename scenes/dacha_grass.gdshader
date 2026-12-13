shader_type spatial;
render_mode cull_disabled, specular_disabled;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float ripple = sin(dot(root.xz, vec2(1.3, 0.55)) + TIME * 1.64);
	float breath = sin(dot(root.xz, vec2(-0.45, 0.81)) + TIME * 0.91);
	float sway = UV.y * UV.y * (0.014 + 0.029 * ripple + 0.018 * breath);
	VERTEX += (vec3(0.78, 0.0, 0.26) * mat3(MODEL_MATRIX)) * sway;
	VERTEX.y *= 0.9;
	float tuft = fract(sin(dot(root.xz, vec2(27.137, 8.32))) * 1361.28);
	float patch = 0.5 + 0.5 * sin(root.x * 2.41 + sin(root.z * 1.68) * 2.13);
	COLOR.rgb *= mix(0.29, 1.12, tuft) * mix(0.58, 1.02, patch);
	COLOR.rgb *= vec3(1.08, 1.0, 0.39) * mix(0.28, 1.55, UV.y * UV.y);
	COLOR.rgb *= mix(0.82, 2.5, smoothstep(0.88, 1.0, tuft) * UV.y);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.13, 1.0, 0.01, 0.0)).xyz);
	BACKLIGHT = COLOR.rgb * vec3(0.27, 0.22, 0.09);
	ROUGHNESS = 0.87;
}
