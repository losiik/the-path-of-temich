shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D lawn : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lawn_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D lawn_arm : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth_arm : repeat_enable, filter_linear_mipmap_anisotropic;

varying vec2 world_xz;

float random_cell(vec2 p) {
	vec3 a = fract(p.xyx * 0.1031);
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float soft_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(random_cell(i), random_cell(i+vec2(1.0,0.0)), f.x),
		mix(random_cell(i+vec2(0.0,1.0)), random_cell(i+1.0), f.x), f.y);
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = world_xz;
	vec2 g = p * 0.91;
	vec2 e = vec2(p.x*0.77+p.y*0.13, p.y*0.74-p.x*0.16);
	float macro = soft_noise(p*0.78);
	float patch = soft_noise(p*3.1 + 12.0);
	float wear = (1.0 - smoothstep(0.08, 1.4, abs(p.y-1.10))) *
		(1.0 - smoothstep(3.9, 5.7, abs(p.x)));
	float footpath = (1.0 - smoothstep(0.12, 0.52, abs(p.x + 0.21 - 0.22*sin(p.y*1.1)))) *
		(1.0 - smoothstep(-1.7, 1.7, p.y));
	float dirt = clamp(wear*(0.14 + 0.52*patch) + footpath*0.55 + smoothstep(0.74, 0.98, macro)*0.43, 0.0, 0.87);
	vec3 grass_texel = texture(lawn,g).rgb;
	float grey = dot(grass_texel, vec3(0.24, 0.67, 0.09));
	vec3 grass = mix(grass_texel, vec3(grey), 0.39) * vec3(0.61, 0.66, 0.54);
	vec3 soil = texture(earth,e).rgb * vec3(0.71, 0.65, 0.58);
	vec3 arm = mix(texture(lawn_arm,g).rgb, texture(earth_arm,e).rgb, dirt);
	ALBEDO = mix(grass,soil,dirt) * mix(0.63, 1.08, macro);
	NORMAL_MAP = normalize(mix(texture(lawn_normal,g).rgb*2.0-1.0,
		texture(earth_normal,e).rgb*2.0-1.0,dirt))*0.5+0.5;
	NORMAL_MAP_DEPTH = 0.41;
	ROUGHNESS = clamp(arm.g * 0.85 + 0.18, 0.65, 1.0);
	AO = max(arm.r, 0.49);
	SPECULAR = 0.19;
}
