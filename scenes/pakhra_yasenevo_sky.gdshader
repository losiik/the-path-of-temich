shader_type sky;

uniform sampler2D clouds : source_color, filter_linear, repeat_disable;

void sky() {
	float angle = atan(EYEDIR.x, -EYEDIR.z);
	float altitude = asin(clamp(EYEDIR.y, -1.0, 1.0));
	vec2 uv = vec2(0.5 + angle * 0.37, 0.99 - altitude * 1.86);
	vec3 sky_color = texture(clouds, uv).rgb;
	COLOR = mix(sky_color, vec3(0.44, 0.55, 0.64), 1.0 - smoothstep(-0.05, 0.04, altitude));
}
