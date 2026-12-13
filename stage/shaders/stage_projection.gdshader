// Проекция картинки-референса на геометрию сцены (camera projection mapping).
// В покое камера видит картинку 1:1. При панораме земля и задник дают честный параллакс.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D bg_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform mat4 projector_vp;
uniform float exposure : hint_range(0.0, 3.0) = 1.0;
// Тёплые источники (окна, крыльцо) становятся ярче 1.0 и ловятся glow.
uniform float warm_boost : hint_range(0.0, 8.0) = 2.0;
uniform float warm_flicker : hint_range(0.0, 0.3) = 0.03;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 clip = projector_vp * vec4(world_pos, 1.0);
	vec2 ndc = clip.xy / clip.w;
	vec2 uv = vec2(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5);
	vec3 c = texture(bg_tex, uv).rgb;
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	float warm = smoothstep(0.05, 0.3, c.r - c.b) * smoothstep(0.12, 0.5, lum);
	float flick = 1.0 + warm_flicker * sin(TIME * 7.3) * sin(TIME * 3.1 + 1.7);
	ALBEDO = c * exposure + c * warm * warm_boost * flick;
}
