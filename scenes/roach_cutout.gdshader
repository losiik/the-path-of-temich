shader_type canvas_item;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	float darkest = min(pixel.r, min(pixel.g, pixel.b));
	float opacity = 1.0 - smoothstep(0.71, 0.985, darkest);
	COLOR = tint * vec4(pixel.rgb, pixel.a * opacity);
}
