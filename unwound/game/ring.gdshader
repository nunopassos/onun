// Countdown ring above a running machine. Always faces the camera.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_test_disabled;

uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform vec4 color : source_color = vec4(1.0, 0.7, 0.25, 1.0);
uniform float alpha = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float r = length(p);
	float t = fract(atan(p.x, p.y) / (2.0 * PI));
	float ring = smoothstep(0.62, 0.67, r) * (1.0 - smoothstep(0.93, 0.98, r));
	float filled = step(t, progress);
	// little notches every 1/12, like a clock face
	float notch = step(0.985, fract(t * 12.0 + 0.0075));
	vec3 col = mix(vec3(0.1, 0.12, 0.18), color.rgb * 2.2, filled);
	col = mix(col, vec3(0.05), notch * 0.8);
	ALBEDO = col;
	ALPHA = ring * mix(0.5, 1.0, filled) * alpha;
}
