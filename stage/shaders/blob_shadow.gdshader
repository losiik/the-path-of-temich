// Мягкое пятно тени под ногами бойца. Режим умножения: затемняет землю предсказуемо.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mul, shadows_disabled;

uniform float opacity : hint_range(0.0, 1.0) = 0.75;

void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float mask = 1.0 - smoothstep(0.1, 1.0, d);
	ALBEDO = mix(vec3(1.0), vec3(1.0 - opacity), mask);
}
