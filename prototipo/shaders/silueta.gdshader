// Silueta de una unidad tapada por un muro: se dibuja solo donde algo la tapa
// (prueba de profundidad invertida): relleno translúcido y canto encendido.
shader_type spatial;
render_mode unshaded, skip_vertex_transform, depth_test_inverted, depth_draw_never, cull_back, blend_mix, fog_disabled, shadows_disabled;
// donde ya se ve un personaje (él mismo u otro) no se dibuja: solo lo tapado por un edificio
stencil_mode read, compare_not_equal, 2;

global uniform float vista_subsuelo;
global uniform float cine;           // 1 en las cinemáticas: ahí no se marca a nadie
uniform float margen = 0.5;          // cuánto más cerca tiene que estar lo que lo tapa (un jinete: que no cuente su caballo)
uniform vec4 tinta : source_color = vec4(0.85, 0.2, 0.15, 0.55);

void vertex() {
	// se adelanta medio metro hacia la cámara: así no se raya a sí misma (un brazo
	// delante del pecho), solo aparece cuando la tapa un muro de verdad
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	VERTEX.z += margen;
}

void fragment() {
	if ((INV_VIEW_MATRIX * vec4(VERTEX - vec3(0.0, 0.0, margen), 1.0)).y < 0.0) {
		discard;       // lo que ya bajó por la trampilla no se marca a través del piso
	}
	float borde = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	ALBEDO = tinta.rgb * mix(0.55, 1.25, borde);
	ALPHA = tinta.a * mix(0.42, 1.25, borde) * (1.0 - vista_subsuelo) * (1.0 - cine);     // en el túnel nada tapa
}
