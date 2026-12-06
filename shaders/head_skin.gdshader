shader_type spatial;
render_mode cull_back;

uniform sampler2D pores_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D mottle_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D wrinkle_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D hair_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 skin : source_color = vec3(0.85, 0.62, 0.52);
uniform vec3 hair_color : source_color = vec3(0.2, 0.13, 0.08);
uniform float age = 0.3;      // 0 young .. 1 very old
uniform float male = 1.0;
uniform float hair_amount = 1.0; // scalp coverage (baldness for old men)
uniform float stubble = 0.0;
uniform vec3 shirt : source_color = vec3(0.2, 0.3, 0.45);
uniform vec3 ear_pos = vec3(-0.07, -0.015, -0.075);

varying vec3 lp;
varying vec3 ln;
varying float v_oil;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

float tri(sampler2D t, vec3 p, vec3 n, float s) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return texture(t, p.yz * s).r * w.x + texture(t, p.xz * s).r * w.y + texture(t, p.xy * s).r * w.z;
}

vec3 tri_n(sampler2D t, vec3 p, vec3 n, float s) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	return (texture(t, p.yz * s).rgb * w.x + texture(t, p.xz * s).rgb * w.y + texture(t, p.xy * s).rgb * w.z) * 2.0 - 1.0;
}

void fragment() {
	vec3 p = lp;
	float ax = abs(p.x);
	float pores = tri(pores_tex, p, ln, 18.0);
	float mottle = tri(mottle_tex, p, ln, 2.5);
	vec3 col = skin * mix(0.9, 1.06, mottle);
	// warm, flushed areas: ears, nose, cheeks
	float earm = smoothstep(0.03, 0.01, length(vec3(ax, p.y, p.z) - vec3(abs(ear_pos.x), ear_pos.y, ear_pos.z)));
	float nose = smoothstep(0.03, 0.0, length(p - vec3(0.0, -0.03, 0.095)));
	float cheek = smoothstep(0.035, 0.0, length(vec3(ax, p.y, p.z) - vec3(0.042, -0.035, 0.06)));
	col = mix(col, col * vec3(1.06, 0.86, 0.84), clamp(earm * 0.35 + nose * 0.35 + cheek * 0.3, 0.0, 1.0));
	// lips
	float lips = smoothstep(0.012, 0.004, abs(p.y + 0.068)) * smoothstep(0.03, 0.02, ax) * step(0.07, p.z);
	col = mix(col, col * vec3(0.95, 0.62, 0.6), lips * 0.75);
	// age spots and sallowness
	col = mix(col, col * vec3(0.98, 0.92, 0.82), age * 0.35);
	float spots = smoothstep(0.7, 0.78, tri(mottle_tex, p + 3.1, ln, 9.0)) * age * age;
	col = mix(col, col * vec3(0.8, 0.68, 0.56), spots * 0.35);
	col *= 1.0 - smoothstep(0.2, 0.05, pores) * 0.12;

	// eyebrows
	float brow_y = 0.017 - age * 0.003 + ax * 0.12;
	float brow = smoothstep(0.006, 0.002, abs(p.y - brow_y)) * smoothstep(0.006, 0.012, ax) * smoothstep(0.056, 0.045, ax) * step(0.04, p.z);
	float hairs = tri(hair_tex, p * vec3(1.0, 4.0, 1.0), ln, 30.0);
	vec3 brow_col = mix(hair_color, vec3(0.7, 0.68, 0.65), age * 0.8);
	col = mix(col, brow_col, brow * smoothstep(0.35, 0.6, hairs) * 0.9);

	// scalp hair: hairline depends on how far forward/back we are
	float hl_front = 0.062 + age * male * 0.035;
	float hairline = mix(0.032, hl_front, smoothstep(0.02, 0.05, p.z));
	hairline = mix(hairline, -0.012 - male * 0.018, smoothstep(0.0, -0.04, p.z));
	hairline = mix(hairline, -0.075, smoothstep(-0.07, -0.13, p.z));
	float ear_gap = smoothstep(0.022, 0.014, length(vec2((p.y - ear_pos.y - 0.004) * 0.75, p.z - ear_pos.z + 0.004))) * smoothstep(0.045, 0.065, ax);
	float hl_n = tri(mottle_tex, p, ln, 14.0) * 0.012;
	float scalp = smoothstep(-0.004, 0.02, p.y - hairline - hl_n + 0.004) * (1.0 - ear_gap);
	// male pattern baldness on top
	float crown = smoothstep(0.075, 0.1, p.y) * smoothstep(-0.09, 0.0, p.z) * (1.0 - hair_amount);
	scalp *= 1.0 - crown;
	float strand = tri(hair_tex, p * vec3(1.0, 1.0, 3.0), ln, 22.0);
	vec3 hc = mix(hair_color, vec3(0.72, 0.7, 0.68), smoothstep(0.35, 0.9, age));
	float cover = scalp * (0.3 + 0.45 * hair_amount) * mix(0.75, 1.0, strand);
	col = mix(col, hc * 0.75, cover);
	// stubble
	float jaw = smoothstep(-0.04, -0.07, p.y) * step(0.0, p.z + 0.04) * (1.0 - lips) * stubble;
	col = mix(col, col * 0.62 + hair_color * 0.1, jaw * smoothstep(0.4, 0.7, tri(pores_tex, p + 1.7, ln, 40.0)) * 0.7);

	// clothing on the shoulders
	float neckline = -0.165 - smoothstep(0.03, 0.0, ax) * smoothstep(0.0, 0.06, p.z) * 0.05;
	float cloth = smoothstep(0.0, -0.006, p.y - neckline);
	float weave = tri(pores_tex, p, ln, 60.0);
	col = mix(col, shirt * (0.85 + weave * 0.2), cloth);
	ALBEDO = col * 0.84;
	vec3 n1 = tri_n(detail_nrm, p, ln, 14.0);
	vec3 n2 = tri_n(wrinkle_nrm, p * vec3(1.0, 3.0, 1.0), ln, 5.0) * (age * 0.55);
	// forehead creases for older patients
	float fh = smoothstep(0.03, 0.05, p.y) * smoothstep(0.1, 0.07, p.y) * step(0.05, p.z) * age;
	vec3 crease = vec3(0.0, sin(p.y * 700.0) * 0.25 * fh, 0.0);
	NORMAL_MAP = normalize(vec3(n1.xy * 0.45 + n2.xy + crease.xy, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	ROUGHNESS = mix(mix(0.48, 0.75, cover), 0.9, cloth) - nose * 0.12 + age * 0.06;
	float tz = smoothstep(0.03, 0.0, ax) * step(0.03, p.z) * smoothstep(-0.07, 0.0, p.y);
	ROUGHNESS -= tz * 0.12;
	ROUGHNESS += (1.0 - pores) * 0.08;
	SPECULAR = 0.4;
	BACKLIGHT = vec3(0.55, 0.2, 0.12) * (0.3 + earm * 0.8);
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap = 0.4;
	float d = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	float sh = ATTENUATION;
	// fake subsurface: warm red bleed at the light terminator and into shadow edges
	float band = smoothstep(0.0, 0.35, d) * (1.0 - smoothstep(0.35, 0.8, d));
	vec3 sss = vec3(0.9, 0.28, 0.18) * band * 0.45;
	vec3 diff = vec3(d * d * (3.0 - 2.0 * d)) * mix(vec3(0.75, 0.45, 0.4), vec3(1.0), ATTENUATION) * ATTENUATION + sss * (0.4 + 0.6 * sh);
	DIFFUSE_LIGHT += diff * LIGHT_COLOR / PI * 0.68;
	vec3 H = normalize(VIEW + LIGHT);
	float ndh = max(dot(NORMAL, H), 0.0);
	float r = clamp(ROUGHNESS, 0.05, 1.0);
	float a2 = r * r * r * r;
	float dn = ndh * ndh * (a2 - 1.0) + 1.0;
	float ggx = a2 / (PI * dn * dn);
	float fres = 0.028 + 0.972 * pow(1.0 - max(dot(VIEW, H), 0.0), 5.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * ggx * fres * max(ndl, 0.0) * 0.25;
}
