shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

uniform vec3 color_a : source_color = vec3(0.95, 0.68, 0.18);
uniform vec3 color_b : source_color = vec3(0.55, 0.30, 0.06);
uniform float glossy : hint_range(0.0, 1.0) = 0.8;
uniform float crust : hint_range(0.0, 1.0) = 0.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
// stretch toward a pull point (object space)
uniform vec3 pull_dir = vec3(0.0);
uniform float pull_amount = 0.0;
uniform float suck = 0.0;

varying vec3 v_obj;

void vertex() {
	v_obj = VERTEX;
	float side = max(dot(normalize(VERTEX), normalize(pull_dir + vec3(1e-4))), 0.0);
	VERTEX += pull_dir * pow(side, 2.0) * pull_amount;
	VERTEX *= 1.0 - suck * 0.85;
}

void fragment() {
	vec2 uv = v_obj.xz * 0.35 + v_obj.y * 0.2;
	float n = texture(noise_tex, uv).r;
	float n2 = texture(noise_tex, uv * 2.3 + 0.4).r;
	vec3 col = mix(color_b, color_a, 0.35 + 0.5 * smoothstep(0.2, 0.9, n));
	col = mix(col, col * 0.55, smoothstep(0.6, 0.9, n2) * (0.3 + crust * 0.7));
	// rim/fresnel glow imitates light scattering inside translucent wax
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = col;
	EMISSION = color_a * fres * 0.08 * (1.0 - crust);
	BACKLIGHT = color_a * 0.5 * (1.0 - crust);
	NORMAL_MAP = texture(noise_nrm, uv * 3.0).rgb;
	NORMAL_MAP_DEPTH = 0.08 + crust * 0.7;
	float g = clamp(glossy * (1.0 - crust * 0.8) + wetness * 0.5, 0.0, 1.0);
	ROUGHNESS = mix(0.75, 0.08, g);
	SPECULAR = 0.6;
	CLEARCOAT = g * 0.8;
	CLEARCOAT_ROUGHNESS = 0.1;
}
