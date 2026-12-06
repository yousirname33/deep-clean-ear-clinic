shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D fiber_tex : filter_linear_mipmap, repeat_enable;
uniform float age = 0.3;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float fib = texture(fiber_tex, vec2(a * 0.6, r * 0.25)).r;
	vec3 base = mix(vec3(0.62, 0.6, 0.6), vec3(0.5, 0.42, 0.4), smoothstep(0.2, 1.0, r));
	base = mix(base, vec3(0.78, 0.66, 0.6), age * 0.4);
	base *= 0.9 + fib * 0.15;
	// malleus handle: a pale streak from centre up and back
	vec2 m = vec2(-0.12, -0.55);
	float t = clamp(dot(p, m) / dot(m, m), 0.0, 1.0);
	float dm = length(p - m * t);
	base = mix(base, vec3(0.98, 0.9, 0.72), smoothstep(0.06, 0.02, dm) * 0.8);
	// annulus: darker vascular ring
	base = mix(base, vec3(0.6, 0.3, 0.28), smoothstep(0.82, 0.98, r) * 0.7);
	// cone of light
	vec2 c = vec2(0.42, 0.55);
	float along = dot(p, normalize(c));
	float perp = abs(dot(p, vec2(-normalize(c).y, normalize(c).x)));
	float cone = smoothstep(0.05, 0.75, along) * smoothstep(0.08 + along * 0.18, 0.02, perp) * smoothstep(0.95, 0.75, along);
	ALBEDO = base;
	EMISSION = vec3(1.0) * cone * 0.35;
	ROUGHNESS = 0.25;
	SPECULAR = 0.7;
	if (r > 1.0) discard;
	ALBEDO *= 0.8;
	ROUGHNESS = 0.18;
}
