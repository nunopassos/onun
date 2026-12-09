// Simple painterly toon shader for the Unwound greybox.
// Three stepped light bands, a coloured rim, a little world-space paint noise,
// and a "frozen" control that drains colour into a blue-grey.
shader_type spatial;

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
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 fc = frozen_tint.rgb * (0.2 + l * 0.75);
	ALBEDO = mix(c, fc, frozen);

	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	rim = smoothstep(0.6, 0.7, rim);
	vec3 rimc = mix(rim_color.rgb, vec3(0.42, 0.5, 0.68), frozen);
	EMISSION = rimc * rim * rim_strength
			+ glow.rgb * glow_energy * (1.0 - frozen)
			+ flash_color.rgb * flash;
}

void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	float band = ndl < 0.06 ? (LIGHT_IS_DIRECTIONAL ? 0.12 : 0.0) : (ndl < 0.4 ? 0.5 : 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * band / PI;
}
