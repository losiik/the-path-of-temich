shader_type canvas_item;
render_mode unshaded;

uniform sampler2D game_screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;

void fragment() {
	vec3 blurred = textureLod(game_screen, SCREEN_UV, 3.4).rgb;
	COLOR = vec4(mix(blurred, vec3(0.060, 0.050, 0.042), 0.54), 1.0);
}
