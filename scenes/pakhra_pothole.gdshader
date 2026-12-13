shader_type spatial;
render_mode cull_disabled;

void fragment() {
	vec2 point = (UV - vec2(0.5)) * 2.0;
	float angle = atan(point.y, point.x);
	float distance_from_center = length(point * vec2(1.0, 1.12));
	float lip = 0.665 + sin(angle * 5.0 + 1.7) * 0.082 + sin(angle * 9.0) * 0.047;
	float edge = distance_from_center - lip;
	float crack = step(0.985, sin(angle * 9.0 + distance_from_center * 4.0));
	if (edge > 0.17 + crack * 0.075) {
		discard;
	}
	float grit = fract(sin(dot(floor(point * 94.0), vec2(137.9, 67.3))) * 41758.5);
	vec3 pool = mix(vec3(0.021, 0.024, 0.033), vec3(0.115, 0.124, 0.145),
		smoothstep(-0.2, 0.41, point.y) * 0.55);
	vec3 broken_asphalt = mix(vec3(0.20, 0.16, 0.126), vec3(0.40, 0.35, 0.30), grit);
	vec3 pavement = mix(vec3(0.29, 0.27, 0.30), vec3(0.39, 0.37, 0.37), grit);
	vec3 color = mix(pool, broken_asphalt, smoothstep(-0.10, 0.042, edge));
	color = mix(color, pavement, smoothstep(0.06, 0.14, edge));
	ALBEDO = color * (1.0 - crack * smoothstep(0.0, 0.08, edge) * 0.56);
	ROUGHNESS = mix(0.34, 0.98, smoothstep(-0.08, 0.07, edge));
}
