// Cono de visión pintado como una aguada sobre el suelo.
// UV.x = distancia normalizada al guardia (0..1) · UV.y = ángulo (0..1).
// La zona cercana (donde se ve incluso a quien va agachado) es lisa; la lejana va rayada.
// Donde no hay luz el cono se apaga: ahí ven mucho menos.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;

global uniform sampler2D mapa_luz : filter_linear, repeat_disable;
global uniform vec4 mapa_caja;
global uniform float vista_azotea;
global uniform float vista_subsuelo;
global uniform float cine;
global uniform float dia;
global uniform sampler2D mapa_orilla : filter_linear, repeat_disable;
uniform vec4 color : source_color = vec4(0.45, 0.75, 0.35, 1.0);
uniform float cerca = 0.5;     // proporción del alcance que es zona cercana
uniform float opacidad = 0.55;
uniform float presencia = 1.0;
uniform float alerta = 0.0;    // 0..1: la sospecha llena el cono desde el guardia

varying vec3 pos_mundo;

void vertex() {
	pos_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (dia > 0.5 && pos_mundo.y < 1.0) {
		// sobre el río baja hasta el agua: así pasa por debajo del piso de los botes
		vec2 m = (pos_mundo.xz - mapa_caja.xy) / (mapa_caja.zw - mapa_caja.xy);
		VERTEX.y -= 0.29 * smoothstep(0.2, 1.1, textureLod(mapa_orilla, m, 0.0).r * 16.0 - 8.0);
	}
}

void fragment() {
	// cada nivel muestra solo lo que se vigila en ese nivel
	bool arriba = pos_mundo.y > 2.0;
	if (cine > 0.5 || vista_subsuelo > 0.5 || (arriba && vista_azotea < 0.5)) {
		discard;
	}
	float d = UV.x;
	float w = fwidth(d) + 0.0001;
	float luz = texture(mapa_luz, (pos_mundo.xz - mapa_caja.xy) / (mapa_caja.zw - mapa_caja.xy)).r;
	float visto = mix(0.42, 1.0, smoothstep(0.08, 0.5, luz));
	float a = opacidad;
	if (d > cerca) {
		// apenas teñida, con una trama muy fina en diagonal: ahí agachado no te ven
		float q = (pos_mundo.x - pos_mundo.z * 0.35) * 2.2;
		float fw = clamp(fwidth(q), 0.001, 0.6);
		float raya = 1.0 - smoothstep(0.10, 0.10 + fw, abs(fract(q) - 0.5));
		a *= mix(0.36, 0.56, raya * (1.0 - smoothstep(0.25, 0.5, fw)));
		a *= mix(1.0, 0.45, smoothstep(cerca, 1.0, d));      // se va apagando con la distancia
	}
	// la vista barre el terreno: un frente suave que sale del soldado, no una mancha quieta
	float barrido = fract(d - TIME * 0.22);
	a *= mix(0.62, 1.0, pow(barrido, 5.0)) * mix(1.0, 0.72, smoothstep(0.0, cerca, d));
	a *= visto;
	// contorno: el límite de la zona cercana y el final del alcance se leen de un vistazo
	float borde = (1.0 - smoothstep(0.0, 0.003 + w, abs(d - cerca))) * 0.7;
	borde = max(borde, smoothstep(0.992 - w, 0.996, d));
	float lado = min(UV.y, 1.0 - UV.y) * d;
	borde = max(borde, 1.0 - smoothstep(0.0, 0.0015 + w, lado));
	a = max(a, borde * 0.42);
	a *= smoothstep(0.0, 0.06, d);
	a *= arriba ? 1.0 : mix(1.0, 0.35, vista_azotea);
	vec3 c = mix(vec3(dot(color.rgb, vec3(0.33))), color.rgb, 0.72) * mix(0.75, 1.1, luz);
	// la sospecha avanza como una marea roja
	float marea = smoothstep(alerta + 0.02, alerta - 0.02, d) * step(0.02, alerta);
	c = mix(c, vec3(1.0, 0.3, 0.12), marea * 0.75);
	a = max(a, marea * 0.5);
	ALBEDO = c;
	ALPHA = clamp(a, 0.0, 0.9) * presencia;
}
