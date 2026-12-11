// Стелющийся туман: вертикальные карточки у земли с бегущим шумом.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear;
uniform vec3 fog_color : source_color = vec3(0.55, 0.66, 0.82);
uniform float density : hint_range(0.0, 1.0) = 0.22;
uniform vec2 scroll = vec2(0.012, 0.0);
uniform float phase = 0.0;

void fragment() {
	float n1 = texture(noise_tex, UV * vec2(2.2, 0.7) + TIME * scroll + phase).r;
	float n2 = texture(noise_tex, UV * vec2(1.1, 0.45) - TIME * scroll * 0.6 + phase * 1.7).r;
	float n = smoothstep(0.25, 0.85, n1 * n2 * 2.2);
	// UV.y: 0 сверху, 1 снизу. Плотнее у земли, к самой земле плавно гаснет:
	// иначе на стыке карточки с землёй видна жёсткая линия.
	float v = smoothstep(0.0, 0.6, UV.y) * smoothstep(1.0, 0.7, UV.y);
	float h = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	ALBEDO = fog_color;
	ALPHA = clamp(n * density * v * h, 0.0, 1.0);
}
