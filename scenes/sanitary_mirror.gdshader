shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;

uniform sampler2D reflection_view : filter_linear, repeat_disable;
uniform vec2 mirror_center;
uniform vec2 mirror_size;
varying vec2 world_xy;

void vertex() {
	world_xy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xy;
}

void fragment() {
	vec2 reflection_uv = vec2(0.5) - (world_xy - mirror_center) / mirror_size;
	ALBEDO = texture(reflection_view, reflection_uv).rgb;
}
