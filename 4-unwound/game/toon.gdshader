// Painterly toon shader for Unwound.
// Three stepped light bands, a coloured rim, a little world-space paint noise,
// and a "frozen" control that drains colour into a cold tint.
// Colour floods back in around wound machines: each machine writes a sphere
// (xyz = centre, w = radius) into one of the global flood0..flood3 uniforms.
shader_type spatial;

global uniform vec4 flood0;
global uniform vec4 flood1;
global uniform vec4 flood2;
global uniform vec4 flood3;

uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_tex = false;
uniform float frozen : hint_range(0.0, 1.0) = 0.0;
uniform vec4 frozen_tint : source_color = vec4(0.5, 0.58, 0.78, 1.0);
uniform vec4 glow : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float glow_energy = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0, 0.62, 0.18, 1.0);
uniform float flash = 0.0;
uniform vec4 rim_color : source_color = vec4(0.35, 0.8, 0.85, 1.0);
uniform float rim_strength = 0.35;
uniform float grain = 0.08;
// big soft patches of darker dirt and pale sand (used on the ground)
uniform float patch_amount = 0.0;
uniform vec4 patch_color : source_color = vec4(0.6, 0.42, 0.3, 1.0);
uniform vec4 patch_color2 : source_color = vec4(0.88, 0.76, 0.56, 1.0);

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Isotropic in the ground plane (so the flood edge doesn't streak on flat ground).
float edge_noise(vec3 p) {
	return vnoise(p.xz * 0.85 + vec2(p.y * 0.6, -p.y * 0.4)) * 0.6
			+ vnoise(p.xz * 2.1 + vec2(13.7 - p.y * 0.9, 5.3 + p.y * 0.7)) * 0.4;
}

// 1 inside the flood sphere, 0 outside, with a ragged painterly edge.
float flood_mask(vec4 f, vec3 p, float n, inout float edge) {
	if (f.w <= 0.01) {
		return 0.0;
	}
	float d = distance(p, f.xyz) + (n - 0.5) * 1.4;
	float e = 1.0 - smoothstep(0.0, 0.4, abs(d - f.w + 0.35));
	edge = max(edge, e * smoothstep(0.3, 1.2, f.w));
	return 1.0 - smoothstep(f.w - 0.9, f.w, d);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = albedo.rgb;
	if (use_tex) {
		c *= texture(albedo_tex, UV).rgb;
	}
	// brush-like blotches: two octaves of value noise, stretched a little
	float n = vnoise(wpos.xz * vec2(1.1, 0.7) + wpos.y * 0.9) * 0.65
			+ vnoise(wpos.zy * 2.7 + wpos.x * 1.3) * 0.35;
	c *= 1.0 + (n - 0.5) * grain * 2.0;
	if (patch_amount > 0.0) {
		float pa = vnoise(wpos.xz * 0.11) * 0.7 + vnoise(wpos.xz * 0.37 + 9.1) * 0.3;
		float pb = vnoise(wpos.xz * 0.16 + 31.0);
		c = mix(c, patch_color.rgb * (0.9 + n * 0.2), smoothstep(0.5, 0.72, pa) * patch_amount);
		c = mix(c, patch_color2.rgb * (0.9 + n * 0.2), smoothstep(0.62, 0.8, pb) * patch_amount * 0.8);
	}

	float en = edge_noise(wpos);
	float edge = 0.0;
	float fm = flood_mask(flood0, wpos, en, edge);
	fm = max(fm, flood_mask(flood1, wpos, en, edge));
	fm = max(fm, flood_mask(flood2, wpos, en, edge));
	fm = max(fm, flood_mask(flood3, wpos, en, edge));
	float fz = frozen * (1.0 - fm);

	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 fc = mix(frozen_tint.rgb * (0.16 + l * 0.78), c * 0.55, 0.12);
	// a touch more saturation where colour has come back, so it really pops
	vec3 warm = mix(vec3(l), c, 1.0 + 0.1 * fm * frozen);
	ALBEDO = mix(warm, fc, fz);

	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	rim = smoothstep(0.6, 0.7, rim);
	vec3 rimc = mix(rim_color.rgb, vec3(0.4, 0.48, 0.7), fz);
	EMISSION = rimc * rim * rim_strength
			+ glow.rgb * glow_energy * (1.0 - fz)
			+ flash_color.rgb * flash
			+ vec3(1.0, 0.62, 0.25) * edge * frozen * 0.1;
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	if (LIGHT_IS_DIRECTIONAL) {
		// moonlight: three hard toon bands
		ndl *= ATTENUATION;
		float band = ndl < 0.06 ? 0.12 : (ndl < 0.4 ? 0.5 : 1.0);
		DIFFUSE_LIGHT += LIGHT_COLOR * band / PI;
	} else {
		// lamps and machine glows: soft pools, two gentle steps on the facing
		float facing = smoothstep(0.0, 0.25, ndl) * 0.6 + smoothstep(0.35, 0.6, ndl) * 0.4;
		DIFFUSE_LIGHT += LIGHT_COLOR * facing * ATTENUATION / PI;
	}
}
