// Noche de julio encapotada: nubes con la luna atrás y el resplandor bajo de la ciudad en el horizonte.
shader_type sky;

global uniform float lluvia;
global uniform sampler2D macro : repeat_enable, filter_linear_mipmap;

void sky() {
	vec3 d = EYEDIR;
	float alto = max(d.y, 0.0);
	vec2 p = d.xz / (alto + 0.22);
	float n = texture(macro, p * 0.11).g * 0.62 + texture(macro, p * 0.31).b * 0.38;
	float nube = smoothstep(0.30, 0.72, n);
	vec3 luna = normalize(vec3(-0.35, 0.79, 0.50));
	float c = max(dot(d, luna), 0.0);
	vec3 fondo = mix(vec3(0.078, 0.098, 0.140), vec3(0.030, 0.043, 0.074), smoothstep(0.0, 0.7, alto));
	vec3 col = fondo * mix(1.35, 0.72, nube);
	col += vec3(0.50, 0.60, 0.80) * (pow(c, 9.0) * 0.20 + pow(c, 70.0) * 0.9) * mix(1.0, 0.35, nube);
	col += vec3(0.11, 0.060, 0.026) * pow(1.0 - alto, 9.0);
	col = d.y < 0.0 ? mix(vec3(0.050, 0.050, 0.058), col, smoothstep(-0.12, 0.0, d.y)) : col;
	COLOR = col * mix(1.0, 0.8, clamp(lluvia - 1.0, 0.0, 1.0));
}
