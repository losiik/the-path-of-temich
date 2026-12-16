shader_type spatial;

uniform sampler2D grain : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec2 sides;
varying float height_in_meat;

void vertex() {
	height_in_meat = VERTEX.y;
}

void fragment() {
	float cook = mix(sides.x, sides.y, smoothstep(-0.027, 0.027, height_in_meat));
	vec3 marbling = texture(grain, UV).rgb;
	float fat = smoothstep(0.65, 0.84, marbling.g);
	vec3 raw = mix(vec3(0.44, 0.105, 0.068), vec3(0.74, 0.34, 0.24), marbling.r);
	raw = mix(raw, vec3(0.76, 0.54, 0.37), fat * 0.72);
	vec3 crust = mix(vec3(0.19, 0.05, 0.021), vec3(0.54, 0.234, 0.065), marbling.r);
	crust *= mix(0.44, 1.05, smoothstep(0.19, 0.74, marbling.b));
	vec3 charred = mix(vec3(0.037, 0.023, 0.018), vec3(0.145, 0.074, 0.031), marbling.r);
	vec3 flesh = mix(raw, crust, smoothstep(0.22, 0.78, cook));
	flesh = mix(flesh, charred, smoothstep(0.95, 1.23, cook + (0.50 - marbling.b) * 0.19));
	ALBEDO = flesh * COLOR.rgb;
	ROUGHNESS = mix(0.57, 0.93, smoothstep(0.15, 1.12, cook));
	SPECULAR = 0.24;
}
