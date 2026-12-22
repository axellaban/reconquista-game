// Anillo de ruido: muestra hasta dónde se oye un sonido.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

uniform vec4 color : source_color = vec4(0.95, 0.85, 0.4, 1.0);
uniform float radio = 5.0;       // en metros: la línea mide lo mismo en un silbido que en una explosión
uniform float progreso = 0.0;   // 0..1 a lo largo de la vida del anillo

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float frente = progreso;
	float anillo = smoothstep(0.16, 0.05, abs(r - frente) * radio) ;
	float relleno = step(r, 1.0) * 0.05 * (1.0 - progreso);
	float borde_final = smoothstep(0.09, 0.03, (1.0 - r) * radio) * 0.4;
	ALBEDO = color.rgb;
	ALPHA = clamp((anillo * 0.8 + relleno + borde_final) * (1.0 - progreso * 0.7), 0.0, 1.0) * step(r, 1.0);
}
