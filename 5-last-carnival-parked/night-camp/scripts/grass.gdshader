shader_type spatial;
render_mode cull_disabled;
uniform float dawn = 0.0;

varying float h;
void vertex() {
	h = UV.y; // 0 at the root, 1 at the tip
	vec3 wp = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sway = sin(TIME * 1.3 + wp.x * 0.25 + wp.z * 0.18) * 0.5 + sin(TIME * 2.7 + wp.x * 0.7) * 0.2;
	VERTEX.x += sway * 0.12 * h * h;
	VERTEX.z += sway * 0.06 * h * h;
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec3 root = vec3(0.03, 0.05, 0.02);
	vec3 tip = mix(vec3(0.12, 0.17, 0.06), vec3(0.20, 0.22, 0.09), COLOR.r);
	ALBEDO = mix(root, tip, h);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
}
