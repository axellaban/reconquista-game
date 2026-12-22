// Mancha de luz que una ventana encendida tira sobre la calle: los cuadros del vidrio,
// estirados y borrosos. Solo suma luz, por eso se funde con el piso mojado.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform float vista_subsuelo;
uniform vec4 color : source_color = vec4(1.0, 0.62, 0.28, 1.0);
uniform float fuerza = 0.34;
uniform float fase = 0.0;

float vidrio(vec2 q, float b) {
	vec2 g = vec2(abs(q.x), q.y);
	float marco = smoothstep(0.0, b, g.x - 0.03) * smoothstep(0.0, b, 0.5 - g.x);
	float fila = abs(fract(q.y * 3.0) - 0.5);
	return marco * smoothstep(0.0, b * 1.6, 0.5 - fila - 0.02);
}

void fragment() {
	// UV.y: 0 contra el muro, 1 lejos. La mancha se abre y se desdibuja al alejarse.
	float l = UV.y;
	float ancho = mix(0.42, 1.0, l);
	vec2 q = vec2((UV.x - 0.5) / ancho, l);
	float b = mix(0.03, 0.28, l);
	float v = vidrio(q, b);
	float halo = smoothstep(0.75, 0.0, length(vec2((UV.x - 0.5) * 1.5, l * 0.85)));
	float titila = 0.92 + 0.08 * sin(TIME * 7.0 + fase) * sin(TIME * 3.1 + fase * 2.0);
	ALBEDO = color.rgb * fuerza * titila * (v * 0.75 + 0.45) * halo * (1.0 - vista_subsuelo);
}
