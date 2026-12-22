// Llama de antorcha: tarjeta que mira a la cámara, con lenguas que suben y un corazón casi blanco.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform sampler2D macro : repeat_enable, filter_linear_mipmap;
global uniform float vista_subsuelo;
uniform float abajo = 0.0;       // 1: es una vela del túnel

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);      // y: 0 en la base, 1 en la punta
	float fase = MODEL_MATRIX[3].x * 0.37;
	float n = texture(macro, vec2(UV.x * 0.25 + fase, UV.y * 0.22 + TIME * 0.55)).r - 0.5;
	float n2 = texture(macro, vec2(UV.x * 0.6 + fase, UV.y * 0.5 + TIME * 1.1)).g - 0.5;
	p.x += (n * 1.3 + n2 * 0.7) * p.y;
	float ancho = 0.62 * sqrt(clamp(p.y * 5.0, 0.0, 1.0)) * pow(clamp(1.0 - p.y, 0.0, 1.0), 0.8);
	float f = smoothstep(ancho, ancho * 0.25, abs(p.x)) * smoothstep(0.0, 0.06, p.y);
	float nucleo = smoothstep(ancho * 0.55, 0.0, abs(p.x)) * smoothstep(0.75, 0.1, p.y);
	ALBEDO = (vec3(1.0, 0.30, 0.05) * f * 1.3 + vec3(1.0, 0.72, 0.32) * nucleo * 1.6) * (abajo > 0.5 ? 1.0 : 1.0 - vista_subsuelo);
}
