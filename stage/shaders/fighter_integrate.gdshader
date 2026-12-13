// Вписывает фото-спрайт бойца в ночную сцену:
// ночной тон, яркость газона под ногами, контровой свет луны, тёплый отсвет крыльца, тень у ног.
// Ставится как material_override на Sprite3D / AnimatedSprite3D.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;

// Godot сам передаёт сюда текущий кадр спрайта при material_override.
uniform sampler2D texture_albedo : source_color, filter_linear;
// Прямоугольник текущего кадра в атласе (UV: x0, y0, x1, y1). Ставит fighter_lighting.gd.
// Нужен, чтобы контровой свет не брал пиксели соседних кадров атласа.
uniform vec4 region_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform float alpha_cut : hint_range(0.0, 1.0) = 0.5;

uniform vec3 night_tint : source_color = vec3(0.70, 0.78, 0.92);
uniform float saturation : hint_range(0.0, 1.5) = 0.8;
uniform float contrast : hint_range(0.5, 1.5) = 1.08;
uniform float light_level : hint_range(0.0, 2.0) = 1.0; // ставит fighter_lighting.gd

// Контровой свет луны. Направление в мировых осях: x вправо по экрану, y вверх.
uniform vec3 rim_color : source_color = vec3(0.62, 0.78, 1.0);
uniform float rim_strength : hint_range(0.0, 4.0) = 1.1;
// Толщина контура в метрах мира: не зависит от разрешения спрайта.
uniform float rim_width_m : hint_range(0.002, 0.05) = 0.012;
uniform vec2 rim_dir = vec2(0.8, 0.6);

// Тёплый отсвет от крыльца/окон.
uniform vec3 warm_color : source_color = vec3(1.0, 0.62, 0.32);
uniform float warm_strength : hint_range(0.0, 2.0) = 0.0; // ставит fighter_lighting.gd
uniform vec2 warm_dir = vec2(-0.9, 0.2);

// Затемнение ног в траве.
uniform float feet_shadow_height = 0.45;
uniform float feet_shadow_strength : hint_range(0.0, 1.0) = 0.45;

varying float world_y;
varying vec2 world_xy;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_y = wp.y;
	world_xy = wp.xy;
}

// Альфа кадра; за пределами текущего кадра атласа считается прозрачной.
float alpha_at(vec2 uv) {
	if (uv.x < region_uv.x || uv.y < region_uv.y || uv.x > region_uv.z || uv.y > region_uv.w) {
		return 0.0;
	}
	return texture(texture_albedo, uv).a;
}

// Насколько пиксель лежит на краю силуэта со стороны dir_world.
// world_to_uv переводит смещение в метрах мира в смещение UV (работает при flip_h и любом масштабе).
float edge_toward(vec2 uv, vec2 dir_world, mat2 world_to_uv, float a) {
	vec2 step_uv = world_to_uv * (normalize(dir_world) * rim_width_m);
	float a1 = alpha_at(uv + step_uv * 0.5);
	float a2 = alpha_at(uv + step_uv);
	return clamp(a - 0.5 * (a1 + a2), 0.0, 1.0);
}

void fragment() {
	vec4 tx = texture(texture_albedo, UV);

	// COLOR = modulate спрайта (мигание при ударе).
	vec3 c = tx.rgb * COLOR.rgb;
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(l), c, saturation);
	c = (c - 0.18) * contrast + 0.18;
	c = max(c, vec3(0.0)) * night_tint * light_level;
	c *= mix(1.0 - feet_shadow_strength, 1.0, smoothstep(0.0, feet_shadow_height, world_y));

	mat2 duv = mat2(dFdx(UV), dFdy(UV));
	mat2 dp = mat2(dFdx(world_xy), dFdy(world_xy));
	mat2 world_to_uv = duv * inverse(dp);
	float rim = edge_toward(UV, rim_dir, world_to_uv, tx.a);
	float warm = edge_toward(UV, warm_dir, world_to_uv, tx.a);
	c += rim_color * rim * rim_strength * (0.5 + 0.5 * light_level);
	c += warm_color * warm * warm_strength;

	ALBEDO = c;
	ALPHA = tx.a * COLOR.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
}
