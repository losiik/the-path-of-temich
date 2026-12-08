shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D skin_albedo : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D skin_roughness : filter_linear_mipmap_anisotropic;
uniform sampler2D skin_metallic : filter_linear_mipmap_anisotropic;
uniform float roughness_factor = 1.0;
uniform float metallic_factor = 1.0;
uniform float normal_strength = 1.0;

void fragment() {
	float repair = COLOR.a;
	ALBEDO = mix(texture(skin_albedo, UV).rgb, COLOR.rgb, repair);
	NORMAL_MAP = mix(texture(skin_normal, UV).rgb, vec3(0.5, 0.5, 1.0), repair);
	NORMAL_MAP_DEPTH = normal_strength;
	ROUGHNESS = mix(texture(skin_roughness, UV).g * roughness_factor, 0.58, repair);
	METALLIC = texture(skin_metallic, UV).b * metallic_factor * (1.0 - repair);
}
