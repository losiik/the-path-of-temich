shader_type spatial;
render_mode cull_disabled, specular_disabled, world_vertex_coords;

uniform sampler2D diffuse_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D coverage : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 tint = vec3(1.0);
uniform bool packed_alpha = false;
uniform bool opaque_shoot = false;
uniform float wind = 0.012;
uniform float cutoff = 0.33;
// Min + max UV of the sampled subregion. Avoid bleeding between atlas islands.
uniform vec4 tile = vec4(0.0);
varying vec3 overall_normal;
varying float shade;

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 offset = VERTEX - base;
	vec3 outward = normalize(vec3(offset.x, 0.58, offset.z) + vec3(0.001));
	overall_normal = normalize(outward * 0.73 + vec3(0.0, 0.48, 0.0));
	float wav = dot(VERTEX.xz, vec2(0.86, 0.49));
	float gust = sin(wav + TIME * 1.65) + 0.32 * sin(TIME * 3.82 + VERTEX.z + VERTEX.y * 3.45);
	VERTEX.xz += vec2(1.0, 0.32) * wind * gust * smoothstep(0.0, 1.7, offset.y);
	float patch = sin(wav * 2.2 + offset.y * 4.2 + sin(VERTEX.x * 6.9 - VERTEX.z * 5.3));
	float variation = fract(sin(dot(base.xz, vec2(12.99, 18.29))) * 415.817);
	// Occlusion inside a crown and in the denser woodland beyond the fence.
	float rim = smoothstep(0.22, 2.9, length(offset.xz) + 0.17 * offset.y);
	float outside = step(1.0, max(abs(base.x + 1.0) / 8.85, abs(base.z + 12.08) / 15.6));
	shade = (0.67 + 0.41 * variation + 0.23 * patch) * mix(0.25, 0.94, rim);
	shade *= mix(1.0, 0.34, outside) * mix(0.5, 1.0, smoothstep(0.0, 2.0, offset.y));
}

void fragment() {
	vec4 texel = texture(diffuse_map, UV);
	float mask = packed_alpha ? texel.a : texture(coverage, UV).r;
	if (tile.z > 0.0) {
		vec2 local = (UV - tile.xy) / (tile.zw - tile.xy);
		vec2 d = min(local, 1.0 - local);
		mask *= smoothstep(0.005, 0.082, min(d.x, d.y));
	}
	ALPHA = opaque_shoot ? 1.0 : mask;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	vec3 soft = mat3(VIEW_MATRIX) * overall_normal;
	NORMAL = normalize(mix(soft, NORMAL, 0.36));
	ALBEDO = texel.rgb * shade * tint;
	ALBEDO *= vec3(1.02, 0.96, 0.82);
	BACKLIGHT = ALBEDO * vec3(0.4, 0.45, 0.22);
	ROUGHNESS = 0.93;
}
