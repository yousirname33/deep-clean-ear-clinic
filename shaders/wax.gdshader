shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec3 color_a : source_color = vec3(0.95, 0.68, 0.18);
uniform vec3 color_b : source_color = vec3(0.55, 0.30, 0.06);
uniform float glossy : hint_range(0.0, 1.0) = 0.8;
uniform float crust : hint_range(0.0, 1.0) = 0.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform float softness : hint_range(0.0, 1.0) = 0.5;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
// stretch toward a pull point (object space)
uniform vec3 pull_dir = vec3(0.0);
uniform float pull_amount = 0.0;
uniform float suck = 0.0;
// tool contact: dent where the instrument presses in, jelly sway, cracks in hard wax
uniform vec3 press_pos = vec3(0.0, 9.0, 0.0);
uniform float press_amt = 0.0;
uniform vec3 jiggle = vec3(0.0);
uniform float crack = 0.0;

varying vec3 v_obj;
varying float v_dent;

void vertex() {
	v_obj = VERTEX;
	vec3 nrm = normalize(VERTEX + vec3(0.0, 1e-4, 0.0));
	// dent under the tool with a soft bulge ring around it (volume is pushed aside)
	float pd = length(VERTEX - press_pos);
	float dent = exp(-pd * pd / 0.18) * press_amt;
	float ring = exp(-pd * pd / 0.7) * press_amt;
	VERTEX -= nrm * dent * 0.55;
	VERTEX += nrm * ring * 0.14 * softness;
	v_dent = dent;
	// jelly: the free top of the blob sways more than its base on the skin
	float h = smoothstep(-0.7, 1.0, VERTEX.y);
	VERTEX += jiggle * h * h;
	// pulling: the side facing the tool stretches out into a gooey neck; base stays put
	vec3 pd_n = normalize(pull_dir + vec3(1e-4));
	float side = max(dot(nrm, pd_n), 0.0);
	float neck = pow(side, mix(1.2, 3.5, softness));
	VERTEX += pull_dir * neck * pull_amount;
	// necking: the stretched part gets thinner
	VERTEX -= (nrm - pd_n * dot(nrm, pd_n)) * neck * pull_amount * 0.35 * softness;
	VERTEX *= 1.0 - suck * 0.85;
}

void fragment() {
	vec2 uv = v_obj.xz * 0.35 + v_obj.y * 0.2;
	float n = texture(noise_tex, uv).r;
	float n2 = texture(noise_tex, uv * 2.3 + 0.4).r;
	float n3 = texture(noise_tex, uv * 1.4 + vec2(0.31, 0.77)).r;
	// depth: thick translucent core is darker and richer, thin edges glow
	vec3 col = mix(color_b, color_a, 0.3 + 0.55 * smoothstep(0.2, 0.9, n));
	col = mix(col, col * 0.5, smoothstep(0.6, 0.9, n2) * (0.25 + crust * 0.75));
	// marbled streaks in soft wax
	col = mix(col, color_a * 1.15, smoothstep(0.48, 0.5, n3) * smoothstep(0.54, 0.52, n3) * softness * 0.6);
	// cracks open up in hard wax as you lever it
	float cr = 1.0 - smoothstep(0.0, 0.012 + crack * 0.03, abs(n3 - 0.5));
	col = mix(col, col * 0.18, cr * crack);
	// the pressed spot thins out and lets more light through
	col = mix(col, color_a * 1.2, clamp(v_dent * 1.4, 0.0, 1.0) * softness * 0.5);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = col;
	EMISSION = color_a * (fres * 0.12 + 0.025) * softness * (1.0 - crust * 0.7);
	BACKLIGHT = color_a * (0.25 + 0.55 * softness) * (1.0 - crust);
	NORMAL_MAP = texture(noise_nrm, uv * 3.0).rgb;
	NORMAL_MAP_DEPTH = 0.06 + crust * 0.7 * (1.0 - wetness * 0.6) + cr * crack * 0.8;
	float g = clamp(glossy * (1.0 - crust * 0.8) + wetness * 0.6 + softness * 0.15, 0.0, 1.0);
	ROUGHNESS = mix(0.8, 0.05, g);
	SPECULAR = 0.65;
	CLEARCOAT = g * 0.9;
	CLEARCOAT_ROUGHNESS = 0.06;
}
