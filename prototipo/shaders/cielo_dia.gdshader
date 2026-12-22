// Mañana de agosto sobre el río: celeste lavado, nubes altas y la bruma clara del horizonte.
shader_type sky;

global uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
uniform vec3 sol = vec3(0.55, 0.62, -0.55);

void sky() {
	vec3 d = EYEDIR;
	float alto = max(d.y, 0.0);
	vec2 p = d.xz / (alto + 0.16);
	float n = texture(macro, p * 0.055 + TIME * 0.0006).g * 0.62 + texture(macro, p * vec2(0.17, 0.11)).b * 0.38;
	float nube = smoothstep(0.46, 0.80, n) * smoothstep(0.02, 0.22, alto);
	float c = max(dot(d, normalize(sol)), 0.0);
	vec3 col = mix(vec3(0.74, 0.79, 0.80), vec3(0.17, 0.36, 0.66), pow(smoothstep(0.0, 0.85, alto), 0.62));
	col = mix(col, vec3(0.95, 0.93, 0.90) * mix(0.82, 1.08, smoothstep(0.55, 0.9, n)), nube * 0.85);
	col += vec3(1.0, 0.80, 0.52) * (pow(c, 6.0) * 0.20 + pow(c, 90.0) * 0.8) + vec3(1.0, 0.92, 0.78) * smoothstep(0.9993, 0.9997, c) * 12.0;
	col = d.y < 0.0 ? mix(vec3(0.30, 0.26, 0.20), col, smoothstep(-0.10, 0.0, d.y)) : col;
	COLOR = col;
}
