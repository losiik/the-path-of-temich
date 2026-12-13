shader_type spatial;
render_mode cull_disabled, world_vertex_coords, specular_disabled;

uniform float brightness = 1.0;
varying vec2 wall;

void vertex() {
	wall = VERTEX.xy;
}

float hash(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1027, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float grain(vec2 st) {
	vec2 p = floor(st);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(st));
	return mix(mix(hash(p), hash(p + vec2(1,0)), f.x),
		mix(hash(p + vec2(0,1)), hash(p + vec2(1,1)), f.x), f.y);
}

void fragment() {
	// Diffused light behind the drapes. Same two colour stops as in Blender.
	float h = wall.y > 2.8 ? (wall.y - 3.22) / 1.56 : (wall.y - 0.93) / 1.11;
	vec3 light = mix(vec3(0.42, 0.097, 0.012), vec3(1.0, 0.559, 0.221), smoothstep(0.1, 0.85, h));
	float d = grain(wall * 3.9) * 0.54 + grain(wall * 7.7) * 0.29 + grain(wall * 15.4) * 0.17;
	vec3 shade = mix(vec3(0.098, 0.114, 0.156), vec3(1.1, 1.02, 0.92), smoothstep(0.27, 0.74, d));
	EMISSION = light * shade * brightness;
	ALBEDO = vec3(0.042, 0.021, 0.014);
	ROUGHNESS = 0.8;
}
