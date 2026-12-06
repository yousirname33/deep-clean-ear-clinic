shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

uniform sampler2D hair_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D fur_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D mottle_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 hair_color : source_color = vec3(0.2, 0.13, 0.08);
uniform float age = 0.3;
uniform float male = 1.0;
uniform float hair_amount = 1.0;
uniform float hair_len = 0.008;
uniform float layer = 0.0;  // 0..1
uniform vec3 ear_pos = vec3(-0.07, -0.015, -0.075);
uniform vec3 comb = vec3(0.0, -0.4, -0.6); // direction hair lies

varying vec3 lp;
varying vec3 ln;
varying float mask;

float scalp_mask(vec3 p) {
	float ax = abs(p.x);
	float hl_front = 0.062 + age * male * 0.035;
	float hairline = mix(0.032, hl_front, smoothstep(0.02, 0.05, p.z));
	hairline = mix(hairline, -0.012 - male * 0.018, smoothstep(0.0, -0.04, p.z));
	hairline = mix(hairline, -0.075, smoothstep(-0.07, -0.13, p.z));
	float ear_gap = smoothstep(0.022, 0.014, length(vec2((p.y - ear_pos.y - 0.004) * 0.75, p.z - ear_pos.z + 0.004))) * smoothstep(0.045, 0.065, ax);
	float scalp = smoothstep(-0.002, 0.016, p.y - hairline) * (1.0 - ear_gap);
	float crown = smoothstep(0.075, 0.1, p.y) * smoothstep(-0.09, 0.0, p.z) * (1.0 - hair_amount);
	return scalp * (1.0 - crown);
}

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	mask = scalp_mask(VERTEX);
	float l = hair_len * layer * mask;
	VERTEX += NORMAL * l + normalize(comb) * l * layer * 0.8;
}

float tri(sampler2D t, vec3 p, vec3 n, float s) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return texture(t, p.yz * s).r * w.x + texture(t, p.xz * s).r * w.y + texture(t, p.xy * s).r * w.z;
}

void fragment() {
	float edge_n = tri(mottle_tex, lp, ln, 7.0);
	if (mask < 0.04 + 0.3 * edge_n) discard;
	float d = tri(fur_tex, lp, ln, 150.0);           // 0 at a hair's centre
	float strands = tri(hair_tex, lp, ln, 90.0);
	float clump = tri(mottle_tex, lp, ln, 12.0);
	float thick = mix(0.55, 0.22, layer) * mix(0.65, 1.0, hair_amount) * mix(0.25, 1.0, smoothstep(0.08, 0.85, mask)) * (0.9 + clump * 0.2);
	if (d > thick) discard;
	vec3 hc = mix(hair_color, vec3(0.6, 0.58, 0.56), smoothstep(0.35, 0.9, age) * (0.7 + 0.3 * strands));
	ALBEDO = hc * (0.45 + 0.65 * layer) * (0.85 + clump * 0.3);
	ALBEDO *= mix(0.8, 1.15, strands);
	ROUGHNESS = 0.62;
	SPECULAR = 0.2;
}
