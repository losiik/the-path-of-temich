shader_type canvas_item;

uniform vec2 tile_size = vec2(200.0, 250.0);
uniform vec2 crop_size = vec2(1.0);
uniform vec2 crop_origin = vec2(0.0);
uniform vec4 rim : source_color = vec4(0.68, 0.53, 0.29, 1.0);
uniform float rim_width = 2.0;
uniform float radius = 8.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 edge = abs((UV - vec2(0.5)) * tile_size) - (tile_size * 0.5 - radius);
	float distance_to_rim = length(max(edge, vec2(0.0))) + min(max(edge.x, edge.y), 0.0) - radius;
	vec4 photo = texture(TEXTURE, crop_origin + UV * crop_size);
	float inside = 1.0 - smoothstep(-rim_width - 0.65, -rim_width + 0.65, distance_to_rim);
	COLOR = mix(rim, photo, inside) * tint;
	COLOR.a *= 1.0 - smoothstep(-0.65, 0.65, distance_to_rim);
}
