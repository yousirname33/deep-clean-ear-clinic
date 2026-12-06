shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float radius = 0.47;
uniform vec2 center = vec2(0.5, 0.45);
uniform float aspect = 0.4615;
uniform float distort = 0.12;
uniform float pain = 0.0;
uniform float time_s = 0.0;
float rand(vec2 c) { return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - center;
	d.y /= aspect;
	float r = length(d) / radius;
	// barrel distortion like a wide otoscope lens
	vec2 duv = center + (uv - center) * (1.0 - distort * r * r);
	vec3 col;
	col.r = texture(screen_tex, center + (duv - center) * 1.006).r;
	col.g = texture(screen_tex, duv).g;
	col.b = texture(screen_tex, center + (duv - center) * 0.994).b;
	float vig = smoothstep(1.0, 0.55, r);
	col *= mix(0.25, 1.0, vig);
	col = mix(col, col * vec3(1.0, 0.3, 0.3), pain * smoothstep(0.5, 1.0, r));
	col += (rand(uv * 900.0 + time_s) - 0.5) * 0.025;
	float inside = smoothstep(1.0, 0.985, r);
	// metal ring
	float ring = smoothstep(1.0, 1.005, r) * smoothstep(1.035, 1.02, r);
	vec3 ringc = mix(vec3(0.35), vec3(0.85), 0.5 + 0.5 * sin(atan(d.y, d.x) * 2.0 + 0.8));
	vec3 bg = vec3(0.045, 0.04, 0.05);
	COLOR = vec4(mix(bg, col, inside) + ringc * ring, 1.0);
}
