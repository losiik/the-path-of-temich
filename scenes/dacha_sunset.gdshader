shader_type sky;

uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;

void sky() {
	// Match the sun in evening.hdr (pixel 1254, 484 of 2048 × 1024) to the garden light.
	vec3 sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(0.95, 0.16, -0.3));
	float azimuth = atan(EYEDIR.x, -EYEDIR.z) - atan(sun.x, -sun.z);
	float height = max(EYEDIR.y, 0.0);
	float sun_height = asin(clamp(sun.y, 0.0, 1.0));
	float offset = (sun_height - radians(4.92)) / PI;
	vec2 uv = vec2(0.612305 + azimuth / TAU, SKY_COORDS.y + offset * (1.0 - smoothstep(0.3, 0.95, height)));
	vec3 sky = texture(panorama, vec2(uv.x, clamp(uv.y, 0.001, 0.999))).rgb;
	float horizon = exp(-height * 3.8);
	float west = max(dot(EYEDIR, sun), 0.0);
	float clouds = smoothstep(0.64, 1.5, sky.r);
	vec3 tint = mix(vec3(0.60, 0.65, 0.90), vec3(1.47, 0.73, 0.45), horizon);
	tint += vec3(0.46, 0.045, -0.15) * clouds * exp(-height * 1.7);
	vec3 glow = vec3(0.91, 0.29, 0.085) * pow(west, 9.0) * horizon;
	COLOR = 0.49 * sky * tint + glow;
}
