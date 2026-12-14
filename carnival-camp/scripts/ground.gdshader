shader_type spatial;
uniform float clearing = 22.0;
uniform float path_angle = 3.578; // entrance direction (205 degrees)

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz;
	float big = noise(p * 0.06);
	float n = noise(p * 0.35) * 0.55 + noise(p * 1.7) * 0.3 + noise(p * 7.0) * 0.15;
	vec3 grass = mix(vec3(0.045, 0.075, 0.035), vec3(0.11, 0.14, 0.055), n);
	grass = mix(grass, vec3(0.10, 0.09, 0.05), smoothstep(0.55, 0.8, big) * 0.6); // dry patches
	vec3 dirt = mix(vec3(0.16, 0.12, 0.08), vec3(0.24, 0.18, 0.12), n);
	dirt = mix(dirt, vec3(0.09, 0.07, 0.05), smoothstep(0.6, 0.9, noise(p * 0.9)) * 0.5); // damp spots
	float r = length(p) + (noise(p * 0.5) - 0.5) * 5.0;
	float t = smoothstep(clearing, clearing - 5.0, r);
	// worn path from the entrance gap out into the field
	vec2 dir = vec2(sin(path_angle), cos(path_angle));
	float along = dot(p, dir);
	float across = abs(dot(p, vec2(dir.y, -dir.x))) + (noise(p * 0.4) - 0.5) * 1.6;
	float path = smoothstep(2.2, 1.0, across) * step(0.0, along) * smoothstep(70.0, 40.0, along);
	t = max(t, path * 0.85);
	// ash ring round the fire
	float fire = smoothstep(2.6, 1.0, length(p));
	vec3 col = mix(grass, dirt, t);
	col = mix(col, vec3(0.05, 0.045, 0.04), fire);
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
