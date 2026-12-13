shader_type sky;
uniform vec3 top : source_color = vec3(0.01, 0.015, 0.05);
uniform vec3 horizon : source_color = vec3(0.10, 0.07, 0.16);
uniform vec3 moon_dir = vec3(0.45, 0.42, -0.79);

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }

void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 col = mix(horizon, top, pow(h, 0.45));
	// stars
	vec3 cell = floor(EYEDIR * 260.0);
	float s = hash(cell);
	if (s > 0.9965 && EYEDIR.y > 0.05) {
		float tw = 0.6 + 0.4 * sin(TIME * (1.0 + s * 3.0) + s * 40.0);
		col += vec3(0.9, 0.9, 1.0) * (s - 0.9965) * 320.0 * tw * smoothstep(0.05, 0.3, EYEDIR.y);
	}
	// moon
	float d = dot(normalize(EYEDIR), normalize(moon_dir));
	col += vec3(1.0, 0.95, 0.8) * smoothstep(0.9993, 0.9996, d) * 3.0;
	col += vec3(0.5, 0.5, 0.7) * pow(max(d, 0.0), 300.0) * 0.6;
	if (EYEDIR.y < 0.0) col = horizon * 0.4;
	COLOR = col;
}
