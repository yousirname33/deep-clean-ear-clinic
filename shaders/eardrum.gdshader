shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D fiber_tex : filter_linear_mipmap, repeat_enable;
uniform float age = 0.3;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float fib = texture(fiber_tex, vec2(a * 0.6, r * 0.25)).r;
	vec3 base = mix(vec3(0.5, 0.47, 0.5), vec3(0.42, 0.3, 0.3), smoothstep(0.2, 1.0, r));
	base = mix(base, vec3(0.78, 0.66, 0.6), age * 0.4);
	base *= 0.9 + fib * 0.15;
	// malleus handle: a pale streak from centre up and back
	vec2 m = vec2(-0.12, -0.55);
	float t = clamp(dot(p, m) / dot(m, m), 0.0, 1.0);
	float dm = length(p - m * t);
	base = mix(base, vec3(0.9, 0.82, 0.68), smoothstep(0.06, 0.02, dm) * 0.75);
	// fine vessels running along the handle and in from the rim
	float ves = smoothstep(0.012, 0.0, abs(dm - 0.07 - fib * 0.02)) * (1.0 - t * 0.5);
	ves += smoothstep(0.55, 0.6, fib) * smoothstep(0.6, 0.95, r) * 0.6;
	base = mix(base, vec3(0.6, 0.12, 0.1), clamp(ves, 0.0, 1.0) * 0.55);
	// annulus: darker vascular ring
	base = mix(base, vec3(0.6, 0.3, 0.28), smoothstep(0.82, 0.98, r) * 0.7);
	// cone of light
	vec2 c = vec2(0.42, 0.55);
	float along = dot(p, normalize(c));
	float perp = abs(dot(p, vec2(-normalize(c).y, normalize(c).x)));
	float cone = smoothstep(0.05, 0.75, along) * smoothstep(0.08 + along * 0.18, 0.02, perp) * smoothstep(0.95, 0.75, along);
	ALBEDO = base;
	EMISSION = vec3(1.0, 0.97, 0.92) * cone * 0.22 + vec3(0.06, 0.05, 0.06) * (1.0 - r);
	ROUGHNESS = 0.25;
	SPECULAR = 0.7;
	if (r > 1.0) discard;
	ALBEDO *= 0.55;
	ROUGHNESS = 0.12;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.05;
	BACKLIGHT = vec3(0.35, 0.18, 0.16);
}
