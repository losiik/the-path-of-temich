shader_type spatial;
render_mode unshaded, shadows_disabled, cull_back;

uniform sampler2D reflection_view : filter_linear, repeat_disable;
uniform vec2 mirror_center;
uniform vec2 mirror_size;
uniform vec3 mirror_horizontal = vec3(1.0, 0.0, 0.0);
varying vec2 mirror_position;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mirror_position = vec2(dot(world, mirror_horizontal), world.y);
}

void fragment() {
	vec2 reflection_uv = vec2(0.5) - (mirror_position - mirror_center) / mirror_size;
	ALBEDO = texture(reflection_view, reflection_uv).rgb;
}
