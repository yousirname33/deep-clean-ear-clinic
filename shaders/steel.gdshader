shader_type spatial;
render_mode specular_schlick_ggx, cull_back;
// Stylized surgical steel: fake environment reflection of the warm canal plus a bright
// studio highlight band, so instruments read as polished metal even in the dark canal.
uniform vec3 tint : source_color = vec3(0.82, 0.84, 0.88);
uniform float env_k = 0.55;
uniform float brushed = 0.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	float ndv = clamp(dot(n, VIEW), 0.0, 1.0);
	float f = pow(1.0 - ndv, 2.0);
	vec3 r = reflect(-VIEW, n);
	vec3 env = mix(vec3(0.42, 0.14, 0.1), vec3(1.0, 0.86, 0.78), smoothstep(-0.35, 0.7, r.y));
	env += smoothstep(0.82, 0.97, r.y * 0.5 + 0.5) * vec3(1.4, 1.35, 1.3);
	env += smoothstep(0.9, 1.0, abs(r.x)) * 0.5;
	ALBEDO = tint * 0.22;
	ROUGHNESS = 0.18 + brushed * 0.2;
	SPECULAR = 0.9;
	EMISSION = env * tint * env_k * (0.45 + 0.75 * f);
}
