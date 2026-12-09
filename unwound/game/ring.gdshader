// Countdown ring above a running machine. Always faces the camera.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float progress : hint_range(0.0, 1.0) = 1.0;
uniform vec4 color : source_color = vec4(1.0, 0.7, 0.25, 1.0);

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float r = length(p);
	float t = fract(atan(p.x, p.y) / (2.0 * PI));
	float ring = smoothstep(0.66, 0.70, r) * (1.0 - smoothstep(0.93, 0.97, r));
	float filled = step(t, progress);
	ALBEDO = mix(vec3(0.12, 0.14, 0.2), color.rgb * 2.0, filled);
	ALPHA = ring * mix(0.45, 1.0, filled);
}
