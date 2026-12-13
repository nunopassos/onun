shader_type spatial;
uniform float clearing = 24.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz;
	float n = noise(p * 0.35) * 0.6 + noise(p * 1.7) * 0.3 + noise(p * 7.0) * 0.1;
	vec3 grass = mix(vec3(0.05, 0.08, 0.04), vec3(0.09, 0.12, 0.05), n);
	vec3 dirt = mix(vec3(0.13, 0.10, 0.07), vec3(0.20, 0.15, 0.10), n);
	float r = length(p) + (noise(p * 0.5) - 0.5) * 6.0;
	float t = smoothstep(clearing, clearing - 6.0, r);
	// worn paths from the entrance
	ALBEDO = mix(grass, dirt, t);
	ROUGHNESS = 0.95;
}
