shader_type spatial;
render_mode cull_back, diffuse_lambert_wrap, specular_schlick_ggx;

// UV.x wraps around the canal (0..1), UV.y runs along it in world units.
// UV2.x = normalised depth (0 entrance .. 1 eardrum), UV2.y = flare (0 canal .. 1 outer ear)
uniform sampler2D pores_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D veins_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D mottle_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D wrinkle_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D flake_tex : filter_linear_mipmap, repeat_enable;

uniform vec3 skin_outer : source_color = vec3(0.86, 0.62, 0.52);
uniform vec3 skin_canal : source_color = vec3(0.90, 0.60, 0.52);
uniform vec3 skin_deep : source_color = vec3(0.78, 0.42, 0.38);
uniform float age : hint_range(0.0, 1.0) = 0.3;
uniform float inflamed : hint_range(0.0, 1.0) = 0.0;
uniform float wet : hint_range(0.0, 1.0) = 0.6;

varying float v_depth;
varying float v_flare;

void vertex() {
	v_depth = UV2.x;
	v_flare = UV2.y;
}

void fragment() {
	vec2 uv = UV;
	float pores = texture(pores_tex, uv * vec2(5.0, 4.0)).r;
	float pores_fine = texture(pores_tex, uv * vec2(13.0, 11.0) + 0.37).r;
	float mottle = texture(mottle_tex, uv * vec2(1.5, 0.8)).r;
	float vein = texture(veins_tex, uv * vec2(2.0, 1.6)).r;
	float vein2 = texture(veins_tex, uv * vec2(4.5, 3.4) + 0.5).r;

	vec3 col = mix(skin_canal, skin_deep, smoothstep(0.1, 1.0, v_depth));
	col = mix(col, skin_outer, v_flare);
	// blotchy, slightly uneven tone
	col *= mix(0.86, 1.08, mottle);
	col = mix(col, col * vec3(1.05, 0.88, 0.85), smoothstep(0.55, 0.8, mottle) * 0.6);
	// pores: tiny darker dots
	float pdot = smoothstep(0.22, 0.04, pores) * 0.45 + smoothstep(0.14, 0.02, pores_fine) * 0.3;
	col *= 1.0 - pdot * (0.6 + age * 0.6);
	// capillaries, stronger deeper and with irritation
	float vmask = smoothstep(0.035, 0.0, vein) * 0.55 + smoothstep(0.02, 0.0, vein2) * 0.35;
	vmask *= mix(0.35, 1.0, v_depth) * (1.0 - v_flare * 0.8) * (0.7 + inflamed);
	col = mix(col, vec3(0.62, 0.10, 0.12), clamp(vmask, 0.0, 0.8));
	// age: sallow, a bit darker, dry flaky patches
	col = mix(col, col * vec3(0.95, 0.88, 0.74), age * 0.5);
	float flakes = texture(flake_tex, uv * vec2(3.0, 2.5)).r;
	float dry = smoothstep(0.78, 0.92, flakes) * smoothstep(0.4, 0.7, mottle) * age * (1.0 - v_depth * 0.6);
	col = mix(col, vec3(0.93, 0.86, 0.74), dry * 0.7);
	// irritation
	col = mix(col, col * vec3(1.15, 0.6, 0.58), inflamed * smoothstep(0.35, 0.8, mottle));

	ALBEDO = col;
	vec3 n1 = texture(detail_nrm, uv * vec2(6.0, 5.0)).rgb * 2.0 - 1.0;
	vec3 n2 = texture(wrinkle_nrm, uv * vec2(2.0, 3.5)).rgb * 2.0 - 1.0;
	n2.xy *= age * 0.7 + 0.08;
	vec3 n = normalize(vec3(n1.xy + n2.xy, n1.z * n2.z));
	NORMAL_MAP = n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.7 + age * 0.4;
	float w = wet * (1.0 - dry) * (0.6 + 0.4 * mottle);
	ROUGHNESS = mix(0.62, 0.18, w);
	SPECULAR = 0.55;
	CLEARCOAT = w * 0.7;
	CLEARCOAT_ROUGHNESS = 0.12;
	// a whisper of warm emission fakes light scattering through skin
	EMISSION = col * vec3(0.10, 0.025, 0.02) * (1.0 - v_flare);
	BACKLIGHT = vec3(0.6, 0.15, 0.1);
}
