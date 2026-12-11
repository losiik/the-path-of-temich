// Невидимая плоскость, на которой видны только тени от луны.
// Кладётся на землю поверх задника (y = 0.003). У DirectionalLight3D ставь shadow_opacity = 1.0,
// силу тени регулируй здесь через strength.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadow_to_opacity, specular_disabled;

uniform float strength : hint_range(0.0, 1.0) = 0.8;
uniform vec3 shadow_color : source_color = vec3(0.0, 0.01, 0.03);

void fragment() {
	ALBEDO = shadow_color;
	ALPHA = strength;
}
