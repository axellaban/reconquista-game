// Corte de edificio: con un comando adentro, todo lo que pasa de cierta altura en la caja
// del edificio desaparece y los muros cortados muestran su sección rayada.
global uniform vec4 corte_caja;       // xmin, zmin, xmax, zmax del edificio cortado
global uniform float corte_altura;    // altura del corte (alto = sin corte)
global uniform float vista_subsuelo;  // 1 = se ve el subsuelo; de la superficie queda el plano

// Vista por nivel. Los dos edificios jugables se abren como casa de muñecas: al que está del lado de
// la cámara se le bajan los muros enteros; al de enfrente solo se le levanta el techo y conserva la fachada.
global uniform vec4 corte_ed_a;       // xmin, zmin, xmax, zmax
global uniform vec4 corte_ed_b;
global uniform vec4 corte_ed_alt;     // altura de los muros a y b · altura a la que se levanta el techo a y b
global uniform float vista_azotea;    // 1 = se miran las azoteas; lo de abajo queda en penumbra

bool en_caja(vec4 c, vec2 p, float m) {
	return p.x > c.x - m && p.x < c.z + m && p.y > c.y - m && p.y < c.w + m;
}

bool corte_nivel(vec3 p, float extra) {
	return (en_caja(corte_ed_a, p.xz, 0.78) && p.y > corte_ed_alt.x + extra)
			|| (en_caja(corte_ed_b, p.xz, 0.78) && p.y > corte_ed_alt.y + extra)
			|| (en_caja(corte_ed_a, p.xz, -0.98) && p.y > corte_ed_alt.z)
			|| (en_caja(corte_ed_b, p.xz, -0.98) && p.y > corte_ed_alt.w);
}

// Qué tan apagado queda un punto cuando se miran las azoteas.
float penumbra_nivel(vec3 p) {
	bool azotea = p.y > 3.4 && (en_caja(corte_ed_a, p.xz, 0.6) || en_caja(corte_ed_b, p.xz, 0.6));
	return azotea ? 0.0 : vista_azotea;
}
