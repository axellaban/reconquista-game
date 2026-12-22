// Halo de un farol en el aire húmedo: disco que mira a la cámara, con la garúa brillando.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform float vista_subsuelo;
uniform float abajo = 0.0;
uniform vec4 color : source_color = vec4(1.0, 0.68, 0.34, 1.0);
uniform float fuerza = 0.5;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz) * INV_VIEW_MATRIX[0].xyz, 0.0), vec4(length(MODEL_MATRIX[1].xyz) * INV_VIEW_MATRIX[1].xyz, 0.0),
			vec4(length(MODEL_MATRIX[2].xyz) * INV_VIEW_MATRIX[2].xyz, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float h = pow(max(0.0, 1.0 - r), 2.2) * 0.55 + pow(max(0.0, 1.0 - r * 3.2), 2.0) * 0.9;
	float a = atan(p.y, p.x);
	h *= 1.0 + 0.12 * sin(a * 6.0 + TIME * 0.4) * smoothstep(0.1, 0.5, r);
	ALBEDO = color.rgb * h * fuerza * (abajo > 0.5 ? 1.0 : 1.0 - vista_subsuelo);
}
