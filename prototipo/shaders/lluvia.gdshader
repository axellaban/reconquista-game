// Lluvia: agujas de agua que caen inclinadas por el viento. Todo pasa en la placa de video.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_add;

global uniform sampler2D mapa_cielo : filter_nearest, repeat_disable;
global uniform vec4 mapa_caja;
global uniform float vista_azotea;
global uniform float vista_subsuelo;
global uniform float lluvia;
global uniform float moderno;
uniform vec3 centro;
uniform float radio = 24.0;

varying float claro;

void vertex() {
	vec4 s = INSTANCE_CUSTOM;
	float fuerte = clamp((lluvia - 1.0) / 0.7, 0.0, 1.0);
	float vel = mix(11.0, 19.0, fuerte) * (0.85 + 0.3 * s.w);
	float alto = 13.0;
	float y = alto - mod(TIME * vel + s.z * alto * 7.0, alto);
	vec3 caida = normalize(vec3(mix(0.07, 0.20, fuerte), -1.0, 0.05));
	// la nube de gotas queda fija en el mundo y se repite alrededor de la cámara
	vec2 q = s.xy * radio * 2.0 - caida.xz / caida.y * y;
	q = centro.xz + mod(q - centro.xz + radio, radio * 2.0) - radio;
	vec3 p = vec3(q.x, y, q.y);
	float vale = step(s.w, mix(0.38, 1.0, fuerte)) * step(0.01, lluvia) * (1.0 - vista_subsuelo);
	vec2 m = (q - mapa_caja.xy) / (mapa_caja.zw - mapa_caja.xy);
	if (y < 4.0 && m.x > 0.0 && m.x < 1.0 && m.y > 0.0 && m.y < 1.0 && textureLod(mapa_cielo, m, 0.0).r < 0.5) {
		vale = 0.0;       // adentro de las casas no llueve, aunque les falte el techo a la vista
	}
	float largo = mix(0.40, 0.95, fuerte) * (0.7 + 0.6 * s.x);
	vec3 der = normalize(cross(caida, INV_VIEW_MATRIX[2].xyz));
	vec3 pos = p + der * VERTEX.x * mix(1.0, 0.62, moderno) * mix(0.018, 0.024, fuerte) * vale - caida * VERTEX.y * largo * vale;
	claro = mix(1.0, 0.6, moderno) * mix(0.26, 0.36, fuerte) * (0.5 + 0.7 * s.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(pos, 1.0);
}

void fragment() {
	ALBEDO = vec3(0.70, 0.78, 0.95);
	// las agujas finitas de lejos extrapolan las UV en el antialias: sin el tope restaban luz (rayitas negras)
	vec2 q = clamp(UV, 0.0, 1.0);
	ALPHA = clamp(claro * smoothstep(0.0, 0.4, q.y) * (1.0 - smoothstep(0.75, 1.0, q.y)) * (1.0 - abs(q.x * 2.0 - 1.0) * 0.6), 0.0, 1.0);
}
