// Объёмные травинки перед задником. Цвет каждой травинки берётся из референса
// в точке её корня, поэтому трава совпадает с нарисованным газоном.
shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;

uniform sampler2D bg_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform mat4 projector_vp;
uniform float exposure : hint_range(0.0, 3.0) = 1.0;
uniform float base_dark : hint_range(0.0, 1.0) = 0.45;
uniform float tip_bright : hint_range(0.5, 2.0) = 1.25;
uniform float wind_strength : hint_range(0.0, 0.2) = 0.035;
uniform float wind_speed : hint_range(0.0, 5.0) = 1.4;

varying vec3 root_color;
varying float blade_t;

vec3 sample_bg(vec3 wp) {
	vec4 clip = projector_vp * vec4(wp, 1.0);
	vec2 ndc = clip.xy / clip.w;
	return textureLod(bg_tex, vec2(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5), 1.5).rgb;
}

void vertex() {
	blade_t = UV.y; // 0 = корень, 1 = кончик (так строит grass_field.gd)
	vec3 root = MODEL_MATRIX[3].xyz;
	float seed = fract(sin(dot(root.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float w = sin(TIME * wind_speed + root.x * 0.7 + root.z * 0.4 + seed * 6.283)
			+ 0.5 * sin(TIME * wind_speed * 2.3 + root.x * 1.9 + seed * 3.0);
	VERTEX.x += w * wind_strength * blade_t * blade_t;
	VERTEX.z += w * wind_strength * 0.4 * blade_t * blade_t;
	root_color = sample_bg(root);
}

void fragment() {
	ALBEDO = root_color * mix(base_dark, tip_bright, blade_t) * exposure;
}
