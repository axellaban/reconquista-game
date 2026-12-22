// Silueta de una unidad tapada por un muro: se dibuja solo donde algo la tapa
// (prueba de profundidad invertida), rayada como un dibujo a tinta.
shader_type spatial;
render_mode unshaded, skip_vertex_transform, depth_test_inverted, depth_draw_never, cull_back, blend_mix, fog_disabled, shadows_disabled;
// donde ya se ve un personaje (él mismo u otro) no se dibuja: solo lo tapado por un edificio
stencil_mode read, compare_not_equal, 2;

global uniform float vista_subsuelo;
global uniform float cine;           // 1 en las cinemáticas: ahí no se marca a nadie
uniform vec4 tinta : source_color = vec4(0.85, 0.2, 0.15, 0.55);

void vertex() {
	// se adelanta medio metro hacia la cámara: así no se raya a sí misma (un brazo
	// delante del pecho), solo aparece cuando la tapa un muro de verdad
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	VERTEX.z += 0.5;
}

void fragment() {
	float raya = step(0.5, fract((FRAGCOORD.x - FRAGCOORD.y) / 5.0));
	float borde = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	ALBEDO = tinta.rgb;
	ALPHA = tinta.a * mix(0.45, 1.0, max(raya, borde)) * (1.0 - vista_subsuelo) * (1.0 - cine);     // en el túnel nada tapa
}
