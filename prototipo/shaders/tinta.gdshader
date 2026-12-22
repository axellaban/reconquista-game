// Pasada de pantalla sobre la geometría ya pintada (antes de conos, humo y lluvia):
//  · tinta: la pluma sigue los bordes de los OBJETOS, que se leen en la profundidad
//    (nunca la textura); con cámara ortográfica un plano tiene segunda derivada cero;
//  · oclusión: rincones, zócalos y pies de los personajes acumulan sombra.
shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 3;   // el follaje queda sin rayar por dentro

uniform sampler2D prof : hint_depth_texture, filter_nearest, repeat_disable;
uniform float tinta = 0.0;         // sin contorno dibujado: el volumen lo da la luz
uniform float oclusion = 1.0;
uniform float radio = 0.55;        // metros
uniform float alto_vista = 26.0;   // metros que entran en el alto de la pantalla

const float TAU_ = 6.2831853;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float metros_hasta(vec2 uv, mat4 inv) {
	float d = textureLod(prof, uv, 0.0).r;
	vec4 v = inv * vec4(uv * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float d0 = metros_hasta(SCREEN_UV, INV_PROJECTION_MATRIX);
	float mpp = d0 * 2.0 / PROJECTION_MATRIX[1][1] * px.y;            // metros por píxel a esa distancia
	// ----- tinta
	float g = clamp(VIEWPORT_SIZE.y / 900.0, 0.8, 2.0) * mix(1.25, 0.85, smoothstep(12.0, 34.0, alto_vista));
	vec2 o = px * g;
	float dl = metros_hasta(SCREEN_UV - vec2(o.x, 0.0), INV_PROJECTION_MATRIX);
	float dr = metros_hasta(SCREEN_UV + vec2(o.x, 0.0), INV_PROJECTION_MATRIX);
	float du = metros_hasta(SCREEN_UV - vec2(0.0, o.y), INV_PROJECTION_MATRIX);
	float dd = metros_hasta(SCREEN_UV + vec2(0.0, o.y), INV_PROJECTION_MATRIX);
	float lx = dl + dr - 2.0 * d0;
	float ly = du + dd - 2.0 * d0;
	// la segunda derivada en metros, relativa al tamaño del píxel: escalones y aristas
	float paso = mpp * g;
	float lap = max(abs(lx), abs(ly));
	float escalon = smoothstep(0.10, 0.34, lap);                       // un objeto delante de otro
	float arista = smoothstep(0.55, 1.5, lap / paso) * 0.55;           // dos caras que se juntan
	// solo del lado de atrás en los escalones: la línea no come al objeto
	float trazo = max(escalon * (max(lx, ly) > 0.02 ? 0.65 : 1.0), arista);
	trazo *= mix(1.0, 0.45, smoothstep(24.0, 46.0, alto_vista));
	// ----- oclusión ambiental
	// pendiente del plano de este píxel (metros de profundidad por metro de pantalla)
	vec2 pend = vec2(abs(dl - d0) < abs(dr - d0) ? d0 - dl : dr - d0,
			abs(du - d0) < abs(dd - d0) ? d0 - du : dd - d0) / paso;
	pend = clamp(pend, vec2(-4.0), vec2(4.0));
	float coseno = 1.0 / sqrt(1.0 + dot(pend, pend));
	float r_px = clamp(radio / mpp, 3.0, 70.0);
	float giro = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) * TAU_;
	float oc = 0.0;
	const int N = 18;
	for (int i = 0; i < N; i++) {
		float t = (float(i) + 0.5) / float(N);
		float a = giro + t * TAU_ * 3.0;
		vec2 q = round(vec2(cos(a), sin(a)) * t * r_px);     // al centro del píxel: sin esto un plano liso se sombrea solo
		float dz = d0 - metros_hasta(SCREEN_UV + q * px, INV_PROJECTION_MATRIX);  // >0: algo más cerca de la cámara
		vec2 qm = q * mpp;
		// altura de la muestra sobre el plano de este píxel
		float h = (dz + dot(pend, qm)) * coseno;
		float l = length(vec2(length(qm), dz)) + 0.03;
		oc += clamp(h / l - 0.14, 0.0, 1.0) * smoothstep(radio * 3.0, radio, abs(dz));
	}
	oc = clamp(oc / float(N) * 1.7 * oclusion, 0.0, 0.8);
	float cielo = step(400.0, d0);
	trazo *= 1.0 - cielo;
	oc *= 1.0 - cielo;
	// mezcla normal (no multiplicativa): el renderizador compatible guarda la escena escalada
	// y multiplicar la oscurecería entera
	float t = clamp(trazo * tinta, 0.0, 1.0) * 0.86;
	float o_ = oc * 0.82;
	ALBEDO = mix(vec3(0.012, 0.010, 0.022), vec3(0.02, 0.012, 0.012), t / max(t + o_, 0.001));
	ALPHA = 1.0 - (1.0 - t) * (1.0 - o_);
}
