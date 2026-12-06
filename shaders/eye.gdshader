shader_type spatial;
uniform vec3 iris : source_color = vec3(0.3, 0.18, 0.08);
uniform float age = 0.3;
varying vec3 lp;
void vertex() { lp = normalize(VERTEX); }
void fragment() {
	float d = acos(clamp(lp.z, -1.0, 1.0));
	vec3 white = mix(vec3(0.92, 0.9, 0.86), vec3(0.88, 0.8, 0.7), age);
	white = mix(white, vec3(0.85, 0.45, 0.42), smoothstep(0.9, 1.5, d) * 0.4);
	float ang = atan(lp.y, lp.x);
	vec3 ir = iris * (0.75 + 0.35 * sin(ang * 40.0) * 0.5 + 0.2 * smoothstep(0.4, 0.2, d));
	vec3 c = mix(ir, white, smoothstep(0.43, 0.47, d));
	c = mix(vec3(0.02), c, smoothstep(0.14, 0.17, d));
	ALBEDO = c;
	ROUGHNESS = 0.05;
	SPECULAR = 0.8;
	CLEARCOAT = 1.0;
}
