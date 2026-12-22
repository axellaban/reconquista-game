shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Bocanadas de fuego que se enfrían y quedan en humo. Para CPUParticles3D: INSTANCE_CUSTOM.y es la edad.
uniform float calor = 1.0;        // 1 fuego que termina en humo, 0 solo humo
uniform vec3 humo : source_color = vec3(0.10, 0.09, 0.085);
uniform float densidad = 1.0;
varying float edad;
varying float semilla;

float azar(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(azar(i), azar(i + vec2(1, 0)), f.x), mix(azar(i + vec2(0, 1)), azar(i + vec2(1, 1)), f.x), f.y);
}
float nube(vec2 p) {
	return ruido(p) * 0.5 + ruido(p * 2.1 + 3.7) * 0.27 + ruido(p * 4.3 + 9.1) * 0.15 + ruido(p * 8.7 + 1.3) * 0.08;
}

void vertex() {
	edad = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	semilla = fract(INSTANCE_CUSTOM.x * 0.159 + INSTANCE_CUSTOM.z);
	float s = length(MODEL_MATRIX[0].xyz);
	mat4 m = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	float a = semilla * 6.28 + edad * (semilla - 0.5) * 1.6;
	mat2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	VERTEX.xy = r * VERTEX.xy * s;
	MODELVIEW_MATRIX = VIEW_MATRIX * m;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	float n = nube(q * 1.7 + vec2(semilla * 37.0, semilla * 91.0 - edad * 0.9));
	float cuerpo = smoothstep(1.0, 0.25, d + (n - 0.5) * 1.1);
	float come = smoothstep(edad * 0.85 - 0.12, edad * 0.85 + 0.22, n + 0.12);      // se deshilacha al envejecer
	float a = cuerpo * come * smoothstep(1.0, 0.65, edad) * densidad;
	float t = calor * clamp(1.35 - edad * 3.4 + (n - 0.5) * 1.5 - d * 0.35, 0.0, 1.0);
	vec3 llama = mix(vec3(0.75, 0.07, 0.01), vec3(1.0, 0.42, 0.06), smoothstep(0.05, 0.45, t));
	llama = mix(llama, vec3(1.0, 0.88, 0.55), smoothstep(0.45, 0.95, t));
	float luz = 0.75 + 0.7 * (n - 0.35) - q.y * 0.18;
	vec3 h = humo * COLOR.rgb * luz + vec3(0.25, 0.09, 0.02) * calor * smoothstep(0.55, 0.1, edad) * n;
	float f = smoothstep(0.02, 0.22, t);
	ALBEDO = mix(h * a, llama * (0.8 + t * 1.6) * a, f);
	ALPHA = a * mix(1.0, 0.55, f * t);
}
