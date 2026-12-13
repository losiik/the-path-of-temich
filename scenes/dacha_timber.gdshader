shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Keep the board proportions and grain from the primitive mesh UVs.
// The source timber is a dark varnish; use its figure on warmer pine boards.
uniform sampler2D boards : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 pine : source_color;
uniform float bounce = 0.075;

void fragment() {
	vec3 wood = texture(boards, UV.yx * vec2(0.82, 0.48)).rgb;
	float grain = smoothstep(0.11, 0.54, sqrt(wood.r));
	float knot = smoothstep(0.015, 0.24, sqrt(wood.g));
	vec3 base = pine * (0.50 + 0.58 * grain + 0.18 * knot);
	ALBEDO = base;
	ROUGHNESS = 0.68 - 0.15 * grain;
	SPECULAR = 0.28;
	EMISSION = base * vec3(1.0, 0.77, 0.55) * bounce;
}
