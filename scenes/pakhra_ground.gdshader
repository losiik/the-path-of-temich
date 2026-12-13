shader_type spatial;
render_mode cull_disabled;

uniform vec4 base_color : source_color = vec4(0.31, 0.3, 0.29, 1.0);
uniform vec4 patch_color : source_color = vec4(0.19, 0.19, 0.19, 1.0);
uniform float texture_scale = 1.0;
uniform float pavement_detail = 0.0;
varying vec3 world_position;

float hash_at(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}

float noise_at(vec2 point) {
	vec2 cell = floor(point);
	vec2 weight = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(mix(hash_at(cell), hash_at(cell + vec2(1.0, 0.0)), weight.x),
		mix(hash_at(cell + vec2(0.0, 1.0)), hash_at(cell + vec2(1.0, 1.0)), weight.x), weight.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 point = world_position.xz * texture_scale;
	float patches = noise_at(point * 0.55) * 0.50 + noise_at(point * 2.7) * 0.24;
	float grains = noise_at(point * 17.0) * 0.18 + noise_at(point * 55.0) * 0.08;
	ALBEDO = mix(base_color.rgb, patch_color.rgb, patches) * (0.85 + grains);
	if (pavement_detail > 0.0) {
		float detail_fade = 1.0 - smoothstep(0.05, 0.25, length(fwidth(point)));
		float aggregate = noise_at(point * 32.0) + noise_at(point * 79.0) * 0.35;
		float seams = 1.0 - smoothstep(0.014, 0.039, abs(fract(point.y * 0.23 + noise_at(point * 0.43) * 0.14) - 0.5));
		float breaks = smoothstep(0.58, 0.72, noise_at(point * 0.37));
		ALBEDO *= 1.0 + pavement_detail * detail_fade * ((aggregate - 0.62) * 0.42 - seams * breaks * 0.34);
	}
	ROUGHNESS = 0.93;
}
