// Corte estilo Commandos 2/3:
//  · "ojo de buey": lo que tapa a cada comando (muros, techos) se calcula en pantalla y se abre;
//  · corte de edificio: con un comando adentro, todo lo que pasa de cierta altura en la caja
//    del edificio desaparece y los muros cortados muestran su sección rayada.
global uniform vec4 corte_a;          // xyz: comando 1 · w: radio del ojo de buey (0 = apagado)
global uniform vec4 corte_b;          // ídem comando 2
global uniform vec4 corte_c;          // bajo el cursor del mouse
global uniform vec4 corte_caja;       // xmin, zmin, xmax, zmax del edificio cortado
global uniform float corte_altura;    // altura del corte (alto = sin corte)
global uniform float vista_subsuelo;  // 1 = se ve el subsuelo; de la superficie queda el plano

// Distancia (en metros de pantalla) al borde del ojo de buey: negativa adentro.
float ojo_de_buey(vec4 c, vec3 fv, mat4 vista, vec3 pm) {
	if (c.w <= 0.0 || pm.y < c.y + 0.3) {
		return 100.0;
	}
	vec3 cv = (vista * vec4(c.xyz, 1.0)).xyz;
	if (fv.z < cv.z + 0.35) {
		return 100.0;
	}
	// solo lo que está entre la cámara y el personaje: la fachada que tiene detrás queda entera
	vec2 adelante = -vec2(vista[0].z, vista[2].z);
	if (dot(pm.xz - c.xz, adelante) > 0.45 * length(adelante)) {
		return 100.0;
	}
	vec2 d = fv.xy - (cv.xy + vec2(0.0, 0.7));
	// borde apenas irregular, como papel recortado a mano
	float a = atan(d.y, d.x);
	return length(d) - c.w * (1.0 + 0.018 * sin(a * 7.0 + c.w) + 0.012 * sin(a * 13.0));
}

