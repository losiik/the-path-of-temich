shader_type spatial;

uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paths : filter_linear_mipmap, repeat_disable;
varying vec2 lawn_uv;

void vertex() {
	lawn_uv = VERTEX.xz;
}

void fragment() {
	vec2 grid = vec2(107.0, 189.0);
	vec2 yard = (lawn_uv - vec2(-9.85, 3.515)) / vec2(17.7, -31.215);
	vec2 sample_uv = (yard * (grid - vec2(1.0)) + 0.5) / grid;
	vec3 blades = texture(grass, UV).rgb;
	vec3 dirt = texture(soil, UV).rgb;
	vec3 patch = texture(grass, UV * 0.25 + vec2(0.24, 0.18)).rgb;
	float grit = texture(soil, UV * 2.8).r;
	float mask = texture(paths, sample_uv).r;
	float edge = smoothstep(0.17, 0.84, mask + clamp((grit - 0.16) * 1.55, -0.22, 0.26));
	vec3 moss = (blades * 0.76 + patch * 0.24) * vec3(0.27, 0.235, 0.15);
	moss = mix(moss, dirt * 0.31, 0.21);
	ALBEDO = mix(moss, dirt * vec3(0.72, 0.64, 0.56), edge);
	NORMAL_MAP = texture(soil_normal, UV).rgb;
	NORMAL_MAP_DEPTH = mix(0.33, 0.85, edge);
	ROUGHNESS = mix(0.94, 0.56, edge);
	SPECULAR = 0.24;
}
