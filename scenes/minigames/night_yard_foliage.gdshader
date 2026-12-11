shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D foliage : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool cutout = false;
uniform float grass = 1.0;
uniform vec3 foliage_tint = vec3(1.0);
varying vec3 tint;

void vertex() {
	vec2 world = MODEL_MATRIX[3].xz + VERTEX.xz;
	float gust = sin(dot(world, vec2(0.42, 0.69)) + TIME * 1.17);
	float small = sin(dot(world, vec2(2.51, 1.82)) - TIME * 1.96);
	float movement = mix(smoothstep(2.1, 5.9, VERTEX.y) * 0.043,
		smoothstep(0.01, 0.135, VERTEX.y) * 0.025, grass);
	VERTEX.xz += vec2(1.0, 0.44) * movement * (gust + small * 0.19);
	tint = mix(COLOR.rgb * vec3(0.87, 0.94, 0.81), COLOR.rgb * vec3(0.88, 1.03, 0.75), grass) * foliage_tint;
}

void fragment() {
	vec4 tex = texture(foliage, UV);
	if (cutout && tex.a < 0.48) {
		discard;
	}
	if (grass > 0.5 && max(tex.g, max(tex.r, tex.b)) < 0.012) {
		discard;
	}
	ALBEDO = tex.rgb * tint;
	BACKLIGHT = tex.rgb * 0.13;
	ROUGHNESS = 0.86;
	SPECULAR = 0.18;
}
