// Cono de visión pintado como una aguada sobre el suelo.
// UV.x = distancia normalizada al guardia (0..1). La zona cercana (donde se ve
// incluso a quien va agachado) es lisa; la lejana va rayada.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

uniform vec4 color : source_color = vec4(0.45, 0.75, 0.35, 1.0);
uniform float cerca = 0.5;     // proporción del alcance que es zona cercana
uniform float opacidad = 0.55;

varying vec3 pos_mundo;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float ruido(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = UV.x;
	float a = opacidad;
	if (d > cerca) {
		float rayas = step(0.5, fract((pos_mundo.x + pos_mundo.z) * 1.6));
		a *= mix(0.35, 0.8, rayas);
	}
	// borde de aguada: más pigmento cerca del final del alcance
	a *= mix(0.85, 1.25, smoothstep(0.75, 1.0, d));
	a *= mix(0.75, 1.15, ruido(pos_mundo.xz * 2.5));
	a *= smoothstep(1.0, 0.94, d);
	ALBEDO = color.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
