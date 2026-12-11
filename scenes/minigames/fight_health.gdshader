shader_type canvas_item;
render_mode unshaded;

uniform float health : hint_range(0.0, 1.0) = 1.0;
uniform float trail : hint_range(0.0, 1.0) = 1.0;
uniform bool mirrored = false;

float grain(vec2 p) {
	vec3 a = fract(vec3(p.xyx) * 0.1031);
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(i), grain(i + vec2(1.0, 0.0)), f.x),
		mix(grain(i + vec2(0.0, 1.0)), grain(i + 1.0), f.x), f.y);
}

void fragment() {
	float x = mirrored ? 1.0 - UV.x : UV.x;
	float y = UV.y;
	float skew = 0.038;
	float left = skew * y;
	float right = 1.0 - skew + skew * y;
	float inside = smoothstep(left, left + 0.002, x) * (1.0 - smoothstep(right - 0.002, right, x));
	float span = (x - left) / (right - left);
	float vertical = min(y, 1.0 - y);
	vec3 cold = mix(vec3(0.026, 0.050, 0.086), vec3(0.09, 0.134, 0.191), 1.0 - smoothstep(0.0, 0.25, vertical));
	float ripple = noise(vec2(x * 47.0 - TIME * 0.8, y * 4.5 + TIME * 0.35));
	float detail = noise(vec2(x * 135.0 + ripple * 2.3 - TIME * 1.25, y * 13.0));
	float fire = clamp(ripple * 0.63 + detail * 0.39 + 0.17 * y, 0.0, 1.0);
	vec3 hot = mix(vec3(0.76, 0.058, 0.006), vec3(1.0, 0.62, 0.036), fire);
	float rim = 1.0 - smoothstep(0.035, 0.18 + 0.07 * ripple, vertical);
	float sparks = smoothstep(0.77, 0.94, noise(vec2(x * 219.0 - TIME * 2.1, y * 18.0))) * fire;
	hot = mix(hot, vec3(1.0, 0.95, 0.57), max(rim * 0.95, sparks));
	float previous = (1.0 - smoothstep(trail - 0.002, trail + 0.002, span)) * step(0.001, trail);
	float filled = (1.0 - smoothstep(health - 0.002, health + 0.002, span)) * step(0.001, health);
	vec3 damage = mix(vec3(0.35, 0.05, 0.026), vec3(0.91, 0.27, 0.08), 0.22 + 0.51 * rim);
	COLOR = vec4(mix(mix(cold, damage, previous), hot, filled), inside);
}
