shader_type spatial;
render_mode world_vertex_coords, cull_disabled;

uniform sampler2D bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D branches : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
varying vec3 axis;

void vertex() {
	world = VERTEX;
	axis = NORMAL;
}

void fragment() {
	// A continuous coat of bark across the trunk's separate atlas islands.
	vec3 w = pow(abs(normalize(axis)), vec3(4.0));
	w /= max(w.x + w.y + w.z, 0.0001);
	vec3 p = world * vec3(1.67, 1.15, 1.67);
	vec3 grain = texture(bark, p.zy).rgb * w.x + texture(bark, p.xz).rgb * w.y
		+ texture(bark, p.xy).rgb * w.z;
	float branch = smoothstep(1.8, 3.25, world.y);
	vec3 wood = mix(grain, texture(branches, UV).rgb, branch * 0.7);
	ALBEDO = wood * vec3(0.94, 0.88, 0.81) * mix(0.47, 1.0, smoothstep(0.0, 0.47, world.y));
	ROUGHNESS = 0.88;
	SPECULAR = 0.19;
}
