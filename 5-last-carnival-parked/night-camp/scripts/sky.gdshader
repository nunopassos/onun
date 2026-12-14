shader_type sky;
uniform float dawn : hint_range(0.0, 1.0) = 0.0;
uniform vec3 moon_dir = vec3(0.45, 0.42, -0.79);
uniform vec3 sun_dir = vec3(-0.2, 0.05, 0.98);

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }

void sky() {
	vec3 night_top = vec3(0.004, 0.006, 0.025);
	vec3 night_hor = vec3(0.04, 0.03, 0.08);
	vec3 dawn_top = vec3(0.16, 0.24, 0.45);
	vec3 dawn_hor = vec3(0.95, 0.55, 0.32);
	float d2 = dawn * dawn;
	vec3 top = mix(night_top, dawn_top, d2);
	vec3 hor = mix(night_hor, dawn_hor, d2);
	// the dawn glow sits on the sunrise side
	float side = max(dot(normalize(EYEDIR.xz), normalize(sun_dir.xz)), 0.0);
	hor = mix(night_hor, hor, mix(0.35, 1.0, side));
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 col = mix(hor, top, pow(h, 0.45));
	// stars fade out as dawn comes
	vec3 cell = floor(EYEDIR * 260.0);
	float s = hash(cell);
	if (s > 0.9965 && EYEDIR.y > 0.05) {
		float tw = 0.6 + 0.4 * sin(TIME * (1.0 + s * 3.0) + s * 40.0);
		col += vec3(0.9, 0.9, 1.0) * (s - 0.9965) * 320.0 * tw * smoothstep(0.05, 0.3, EYEDIR.y) * (1.0 - dawn);
	}
	float d = dot(normalize(EYEDIR), normalize(moon_dir));
	col += vec3(1.0, 0.95, 0.8) * smoothstep(0.9993, 0.9996, d) * 3.0 * (1.0 - d2 * 0.7);
	col += vec3(0.5, 0.5, 0.7) * pow(max(d, 0.0), 300.0) * 0.6 * (1.0 - dawn);
	if (EYEDIR.y < 0.0) col = hor * 0.35;
	COLOR = col;
}
