// Финальная обработка кадра: сплит-тонинг (холодные тени, тёплые света), виньетка, зерно.
// ColorRect на весь экран внутри CanvasLayer, который выше 3D и ниже HUD.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.5;
uniform float vignette_start : hint_range(0.0, 1.0) = 0.45;
uniform float vignette_end : hint_range(0.0, 1.5) = 1.05;
uniform float grain : hint_range(0.0, 0.2) = 0.03;
uniform vec3 shadow_tint : source_color = vec3(0.85, 0.95, 1.12);
uniform vec3 highlight_tint : source_color = vec3(1.08, 1.0, 0.9);
uniform float tone_amount : hint_range(0.0, 1.0) = 0.35;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
	vec3 toned = c * mix(shadow_tint, highlight_tint, smoothstep(0.1, 0.7, lum));
	c = mix(c, toned, tone_amount);

	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 p = (SCREEN_UV - 0.5) * vec2(aspect, 1.0);
	float d = length(p) / length(vec2(0.5 * aspect, 0.5));
	c *= 1.0 - smoothstep(vignette_start, vignette_end, d) * vignette_strength;

	c += (hash(SCREEN_UV * 1000.0 + fract(TIME) * 37.0) - 0.5) * grain;
	COLOR = vec4(c, 1.0);
}
