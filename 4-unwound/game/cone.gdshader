// Visible beam of the Lamplighter drone's searchlight: additive, fades along
// its length and towards its silhouette edges.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.75, 0.88, 1.0, 1.0);
uniform float intensity = 0.22;

void fragment() {
	float along = clamp(1.0 - UV.y, 0.0, 1.0);    // 0 at the lamp end, 1 at the far end
	float facing = pow(abs(dot(NORMAL, VIEW)), 1.6);
	float fade = (1.0 - smoothstep(0.55, 1.0, along)) * smoothstep(0.0, 0.08, along);
	ALBEDO = color.rgb;
	ALPHA = intensity * facing * fade;
}
